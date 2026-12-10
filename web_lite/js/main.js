/**
 * main.js — DeckBox Lite Web Client Bootstrap Coordinator
 * Handles URL parsing, WebSocket networking, reactive state binding, and DOM event wiring.
 */

import { StateStore } from './state_store.js';
import { CardRenderer } from './card_renderer.js';
import { ActionDispatcher } from './action_dispatcher.js';
import { RoleController } from './role_controller.js';
import { renderRulesBookContent, renderFlipBacksGrid, sortHandPlayableFirst } from './ui_helpers.js';

class WebSocketTransport {
  constructor(url, onMessage, onOpen, onClose) {
    this.url = url;
    this.onMessage = onMessage;
    this.onOpen = onOpen;
    this.onClose = onClose;
    this.ws = null;
    this.connected = false;
    this._reconnectAttempts = 0;
    this._connect();
  }

  _connect() {
    try {
      this.ws = new WebSocket(this.url);
      this.ws.onopen = () => {
        this.connected = true;
        this._reconnectAttempts = 0;
        if (this.onOpen) this.onOpen();
      };
      this.ws.onmessage = (event) => {
        try {
          const data = JSON.parse(event.data);
          if (this.onMessage) this.onMessage(data);
        } catch (e) {
          console.error('Failed to parse WebSocket JSON frame:', e);
        }
      };
      this.ws.onclose = (event) => {
        this.connected = false;
        if (this.onClose) this.onClose(event);
        this._scheduleReconnect();
      };
      this.ws.onerror = (err) => {
        console.warn('WebSocket connection error:', err);
      };
    } catch (e) {
      console.warn('WebSocket initialization exception:', e);
      this._scheduleReconnect();
    }
  }

  _scheduleReconnect() {
    const delay = Math.min(1000 * Math.pow(1.5, this._reconnectAttempts), 10000);
    this._reconnectAttempts++;
    setTimeout(() => {
      this._connect();
    }, delay);
  }

  send(data) {
    if (this.ws && this.ws.readyState === WebSocket.OPEN) {
      this.ws.send(JSON.stringify(data));
      return true;
    }
    console.warn('WebSocket send failed: socket not open');
    return false;
  }
}

// Bootstrap on DOMContentLoaded
window.addEventListener('DOMContentLoaded', async () => {
  const urlParams = new URLSearchParams(window.location.search);
  let roomCode = urlParams.get('room') || '';
  let initialRole = urlParams.get('role') || '';
  let wsPortParam = urlParams.get('ws') || '';

  if (!roomCode && typeof fetch === 'function') {
    try {
      const resp = await fetch('/api/room', { cache: 'no-store' });
      if (resp && resp.ok) {
        const meta = await resp.json();
        if (meta && meta.room_code) {
          roomCode = String(meta.room_code);
          if (!initialRole) initialRole = String(meta.role || 'player');
          if (!wsPortParam && meta.ws_port) wsPortParam = String(meta.ws_port);
        }
      }
    } catch (_err) {
      // Ignore auto-discovery errors and fall back to Join Modal
    }
  }

  if (!initialRole) initialRole = 'spectator';
  const playerName = urlParams.get('name') || 'Spieler_' + Math.floor(Math.random() * 900 + 100);
  const reconnectToken = urlParams.get('token') || '';

  const displayRoomEl = document.getElementById('display-room-code');
  if (displayRoomEl) displayRoomEl.textContent = roomCode || '----';

  const statusIndicatorEl = document.getElementById('connection-status');
  const roleSelectEl = document.getElementById('role-selector');
  const appRoot = document.getElementById('deckbox-app');

  const stateStore = new StateStore();
  const cardRenderer = new CardRenderer();

  let transport = null;
  let actionDispatcher = null;
  let roleController = null;
  let chosenWildCardId = null;
  let sortPlayableFirst = false;

  const COLOR_LABELS_DE = {
    red: { label: 'Rot', sym: '▲' },
    blue: { label: 'Blau', sym: '◆' },
    green: { label: 'Grün', sym: '●' },
    yellow: { label: 'Gelb', sym: '★' },
    pink: { label: 'Pink', sym: '▲' },
    teal: { label: 'Türkis', sym: '◆' },
    purple: { label: 'Lila', sym: '●' },
    orange: { label: 'Orange', sym: '★' },
    wild: { label: 'Wunsch', sym: '✱' }
  };

  function openDialog(modal) {
    if (!modal) return;
    if (typeof modal.showModal === 'function') modal.showModal();
    else modal.style.display = 'block';
  }

  function closeDialog(modal) {
    if (!modal) return;
    if (typeof modal.close === 'function') modal.close();
    else modal.style.display = 'none';
  }

  function syncWildColorPicker(activeSide) {
    const grid = document.querySelector('#color-picker-modal .color-grid');
    if (!grid) return;
    const colors = activeSide === 'dark'
      ? ['pink', 'teal', 'purple', 'orange']
      : ['red', 'blue', 'green', 'yellow'];
    grid.replaceChildren();
    for (const c of colors) {
      const info = COLOR_LABELS_DE[c] || { label: c, sym: '●' };
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `btn-color-pick color-pick--${c}`;
      btn.setAttribute('data-color', c);
      btn.setAttribute('aria-label', info.label);
      btn.textContent = `${info.sym} ${info.label}`;
      grid.appendChild(btn);
    }
  }

  function renderOpponentsStrip(state) {
    const strip = document.getElementById('opponents-strip');
    if (!strip) return;
    const players = Array.isArray(state.players) ? state.players : [];
    if (players.length === 0) {
      strip.replaceChildren();
      strip.classList.add('opponents-strip--empty');
      return;
    }

    strip.classList.remove('opponents-strip--empty');
    strip.replaceChildren();

    for (const p of players) {
      const chip = document.createElement('div');
      chip.className = 'opponent-chip';
      if (p.seat === state.turnSeat) chip.classList.add('opponent-chip--active');
      if (state.mySeat !== null && p.seat === state.mySeat) chip.classList.add('opponent-chip--self');

      const topRow = document.createElement('div');
      topRow.className = 'opponent-chip__top';

      const nameEl = document.createElement('span');
      nameEl.className = 'opponent-chip__name';
      nameEl.textContent = p.seat === state.mySeat ? `${p.name} (Du)` : (p.name || `Platz ${p.seat}`);
      topRow.appendChild(nameEl);

      const badges = document.createElement('div');
      badges.className = 'opponent-chip__badges';

      if (p.calledUno || p.cardCount === 1) {
        const unoBadge = document.createElement('span');
        unoBadge.className = 'opponent-chip__uno';
        unoBadge.textContent = 'LETZTE!';
        badges.appendChild(unoBadge);
      }

      const countBadge = document.createElement('span');
      countBadge.className = 'opponent-chip__count';
      countBadge.textContent = `${p.cardCount ?? 0} K.`;
      badges.appendChild(countBadge);

      topRow.appendChild(badges);
      chip.appendChild(topRow);

      // Flip! visible opposite-side backs for opponents
      const backs = Array.isArray(p.visibleBacks) ? p.visibleBacks : [];
      if (backs.length > 0 && p.seat !== state.mySeat) {
        const backsRow = document.createElement('div');
        backsRow.className = 'opponent-chip__backs';
        const previewCount = Math.min(backs.length, 6);
        for (let i = 0; i < previewCount; i++) {
          backsRow.appendChild(cardRenderer.renderMiniBack(backs[i]));
        }

        const inspectBtn = document.createElement('button');
        inspectBtn.type = 'button';
        inspectBtn.className = 'opponent-chip__inspect-btn';
        inspectBtn.textContent = backs.length > previewCount ? `👁 Alle (${backs.length})` : `👁 (${backs.length})`;
        inspectBtn.addEventListener('click', () => {
          const titleEl = document.getElementById('flip-backs-title');
          const gridEl = document.getElementById('flip-backs-grid');
          const flipModal = document.getElementById('flip-backs-modal');
          if (titleEl) titleEl.textContent = `Flip! Rückseiten — ${p.name}`;
          renderFlipBacksGrid(gridEl, backs, cardRenderer);
          openDialog(flipModal);
        });
        backsRow.appendChild(inspectBtn);
        chip.appendChild(backsRow);
      }

      strip.appendChild(chip);
    }
  }

  function renderMyHand(state) {
    const handContainer = document.getElementById('hand-container');
    if (!handContainer || roleController.getRole() !== 'player') return;
    const cardsToRender = sortPlayableFirst
      ? sortHandPlayableFirst(state.myHand, (c) => Boolean(c && c.playable))
      : state.myHand;

    cardRenderer.renderHand(cardsToRender, handContainer, {
      onClick: (card) => {
        if (card.color === 'wild') {
          chosenWildCardId = card.id;
          syncWildColorPicker(state.activeSide);
          openDialog(document.getElementById('color-picker-modal'));
        } else {
          actionDispatcher.dispatchPlayCard(card.id);
        }
      }
    });
  }
  const clientSenderId = sessionStorage.getItem('deckbox_sender_id') || ('web_' + Math.floor(Math.random() * 900000 + 100000));
  sessionStorage.setItem('deckbox_sender_id', clientSenderId);
  let joinSeq = 1;

  // Determine WebSocket URL
  const wsProtocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
  const wsHost = window.location.hostname || 'localhost';
  const wsPort = wsPortParam || 8081;
  const wsUrl = `${wsProtocol}//${wsHost}:${wsPort}/ws`;

  function setStatus(text, className) {
    if (!statusIndicatorEl) return;
    statusIndicatorEl.className = `status-indicator ${className}`;
    const txt = statusIndicatorEl.querySelector('.status-text');
    if (txt) txt.textContent = text;
  }

  function sendJoinRequest(requestedRole) {
    if (!transport || !transport.connected) return;
    const token = reconnectToken || sessionStorage.getItem('deckbox_token') || '';
    transport.send({
      v: 1,
      type: 'JOIN_REQUEST',
      seq: joinSeq++,
      sender: clientSenderId,
      timestamp: Math.floor(Date.now() / 1000),
      payload: {
        app_version: '0.1.0',
        protocol_version: 1,
        rules_hash: '',
        player_name: playerName,
        role: requestedRole,
        reconnect_token: token
      }
    });
  }

  setStatus('Connecting...', 'status--connecting');

  transport = new WebSocketTransport(
    wsUrl,
    // onMessage
    (message) => {
      if (message.type === 'JOIN_RESPONSE') {
        const payload = message.payload || {};
        if (payload.status === 'ACCEPTED') {
          setStatus('Connected', 'status--connected');
          if (payload.reconnect_token) {
            sessionStorage.setItem('deckbox_token', payload.reconnect_token);
          }
          if (payload.role) {
            const resolvedPid = message.recipient || clientSenderId;
            if (actionDispatcher) actionDispatcher.playerId = resolvedPid;
            roleController.setRole(payload.role, { playerId: resolvedPid });
            if (roleSelectEl) roleSelectEl.value = payload.role;
          }
        } else if (payload.status === 'REJECTED_VERSION_MISMATCH' || payload.status === 'REJECTED_PROTOCOL_MISMATCH') {
          setStatus('Version Mismatch', 'status--error');
          alert(`Version mismatch: Host is on ${payload.host_version || 'different version'}`);
        } else {
          setStatus('Rejected', 'status--error');
        }
      } else {
        stateStore.applyMessage(message);
      }
    },
    // onOpen
    () => {
      setStatus('Joining Room...', 'status--connecting');
      sendJoinRequest(initialRole);
    },
    // onClose
    () => {
      setStatus('Disconnected (Reconnecting...)', 'status--error');
    }
  );

  actionDispatcher = new ActionDispatcher({
    transport,
    playerId: clientSenderId,
    getState: () => stateStore.getState()
  });

  roleController = new RoleController({
    rootElement: appRoot,
    stateStore,
    actionDispatcher,
    initialRole: 'spectator'
  });
  roleController.setRole(initialRole, { playerId: clientSenderId });

  if (roleSelectEl) {
    roleSelectEl.value = initialRole;
    roleSelectEl.addEventListener('change', (e) => {
      const nextRole = e.target.value;
      roleController.setRole(nextRole, { playerId: actionDispatcher.playerId });
      sendJoinRequest(nextRole);
    });
  }

  // Subscribe state store updates to UI elements
  stateStore.subscribe((state) => {
    // 0. Header Rulebook button (only visible when active game provides rules_book)
    const btnRules = document.getElementById('btn-rules');
    if (btnRules) {
      const hasRules = Boolean(state.rulesBook && typeof state.rulesBook === 'object' && Object.keys(state.rulesBook).length > 0);
      btnRules.classList.toggle('btn-header-icon--hidden', !hasRules);
    }

    // 0b. Always-visible Opponents Strip & Flip! Backs
    renderOpponentsStrip(state);

    // 1. Turn Banner & Meta Pills
    const turnBannerEl = document.getElementById('turn-banner');
    if (turnBannerEl) {
      if (state.status === 'waiting') {
        turnBannerEl.textContent = 'Warte auf Spieler...';
      } else if (state.isMyTurn) {
        turnBannerEl.textContent = '★ Du bist am Zug! ★';
      } else if (state.activePlayer) {
        turnBannerEl.textContent = `${state.activePlayer.name} ist am Zug`;
      } else {
        turnBannerEl.textContent = 'DeckBox — Alle Ablegen!';
      }
    }

    const activeColorEl = document.getElementById('active-color-pill');
    if (activeColorEl) {
      const effectiveColor = (state.activeColor || state.topDiscard?.color || '').toLowerCase();
      const info = COLOR_LABELS_DE[effectiveColor];
      const sideBadge = state.activeSide === 'dark' ? '🌙 Dark' : '☀️ Light';
      activeColorEl.textContent = info ? `${sideBadge} · ${info.sym} ${info.label}` : sideBadge;
    }

    const penaltyBannerEl = document.getElementById('penalty-banner');
    if (penaltyBannerEl) {
      const draws = Number(state.pendingPenaltyDraws || 0);
      if (draws > 0) {
        penaltyBannerEl.textContent = `⚠️ Zieh-Strafe aktiv: +${draws} Karten`;
        penaltyBannerEl.classList.remove('penalty-banner--hidden');
      } else {
        penaltyBannerEl.textContent = '';
        penaltyBannerEl.classList.add('penalty-banner--hidden');
      }
    }

    // 2. Discard Pile
    const discardContainer = document.getElementById('discard-pile-container');
    if (discardContainer) {
      if (state.topDiscard) {
        discardContainer.replaceChildren();
        const topCardEl = cardRenderer.renderCard(state.topDiscard, { isPlayable: false });
        discardContainer.appendChild(topCardEl);
      }
    }

    // 3. Draw Pile Deck
    const drawDeckContainer = document.getElementById('draw-deck-container');
    if (drawDeckContainer) {
      cardRenderer.renderDeck(state.drawPileCount, drawDeckContainer);
    }

    // 4. Direction Indicator
    const dirIndicator = document.getElementById('direction-indicator');
    if (dirIndicator) {
      dirIndicator.style.transform = `rotate(${state.direction === 1 ? '0deg' : '180deg'})`;
    }

    // 5. Player Hand
    renderMyHand(state);
  });

  // Wire buttons
  const btnSortPlayable = document.getElementById('btn-sort-playable');
  if (btnSortPlayable) {
    btnSortPlayable.addEventListener('click', () => {
      sortPlayableFirst = !sortPlayableFirst;
      btnSortPlayable.classList.toggle('btn--sort-active', sortPlayableFirst);
      renderMyHand(stateStore.getState());
    });
  }

  const btnRules = document.getElementById('btn-rules');
  if (btnRules) {
    btnRules.addEventListener('click', () => {
      const bodyEl = document.getElementById('rules-modal-body');
      const ok = renderRulesBookContent(bodyEl, stateStore.getState().rulesBook);
      if (ok) openDialog(document.getElementById('rules-modal'));
    });
  }

  const btnCloseRules = document.getElementById('btn-close-rules');
  if (btnCloseRules) {
    btnCloseRules.addEventListener('click', () => closeDialog(document.getElementById('rules-modal')));
  }

  const btnCloseFlipBacks = document.getElementById('btn-close-flip-backs');
  if (btnCloseFlipBacks) {
    btnCloseFlipBacks.addEventListener('click', () => closeDialog(document.getElementById('flip-backs-modal')));
  }
  const btnDraw = document.getElementById('btn-draw');
  if (btnDraw) {
    btnDraw.addEventListener('click', () => {
      actionDispatcher.dispatchDrawCard();
    });
  }

  const btnUno = document.getElementById('btn-uno');
  if (btnUno) {
    btnUno.addEventListener('click', () => {
      actionDispatcher.dispatchCallUno();
    });
  }

  // Emotes
  const emoteButtons = document.querySelectorAll('.btn-emote');
  emoteButtons.forEach((btn) => {
    btn.addEventListener('click', () => {
      const emoteId = btn.getAttribute('data-emote');
      if (emoteId) actionDispatcher.dispatchSendEmote(emoteId);
    });
  });

  // Wild Color Picker Modal buttons (delegated so dynamic Light/Dark colors work cleanly)
  const colorPickerGrid = document.querySelector('#color-picker-modal .color-grid');
  if (colorPickerGrid) {
    colorPickerGrid.addEventListener('click', (e) => {
      const btn = e.target && typeof e.target.closest === 'function'
        ? e.target.closest('.btn-color-pick')
        : null;
      if (!btn) return;
      const color = btn.getAttribute('data-color');
      closeDialog(document.getElementById('color-picker-modal'));
      if (chosenWildCardId && color) {
        actionDispatcher.dispatchPlayCard(chosenWildCardId, color);
        chosenWildCardId = null;
      }
    });
  }

  // Join Modal (if no room PIN was specified)
  const joinModal = document.getElementById('join-modal');
  if (!roomCode && joinModal) {
    if (typeof joinModal.showModal === 'function') joinModal.showModal();
    else joinModal.style.display = 'block';

    const joinForm = document.getElementById('join-form');
    if (joinForm) {
      joinForm.addEventListener('submit', (e) => {
        e.preventDefault();
        const pinInput = document.getElementById('input-room-code');
        const nameInput = document.getElementById('input-player-name');
        const roleInput = document.getElementById('input-role');
        const pin = pinInput ? pinInput.value.trim() : '';
        const name = nameInput ? nameInput.value.trim() : '';
        const role = roleInput ? roleInput.value : 'player';
        if (pin) {
          window.location.search = `?room=${encodeURIComponent(pin)}&role=${encodeURIComponent(role)}&name=${encodeURIComponent(name)}`;
        }
      });
    }
  }
});
