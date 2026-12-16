/**
 * main.js — DeckBox Lite Web Client Bootstrap Coordinator
 * Handles URL parsing, WebSocket networking, reactive state binding, and DOM event wiring.
 */

import { StateStore } from './state_store.js';
import { CardRenderer } from './card_renderer.js';
import { ActionDispatcher, canActOnCard } from './action_dispatcher.js';
import { RoleController } from './role_controller.js';
import { renderRulesBookContent, renderFlipBacksGrid, sortHand, buildWebSocketUrl, renderLobbyScreen, createWizardTrickStackEl } from './ui_helpers.js';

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
  let isSinglePort = false;

  if (typeof fetch === 'function') {
    try {
      const resp = await fetch('/api/room', { cache: 'no-store' });
      if (resp && resp.ok) {
        const meta = await resp.json();
        if (meta) {
          isSinglePort = Boolean(meta.single_port);
          if (!roomCode && meta.room_code) roomCode = String(meta.room_code);
          if (!initialRole && meta.role) initialRole = String(meta.role);
          if (!wsPortParam && meta.ws_port) wsPortParam = String(meta.ws_port);
        }
      }
    } catch (_err) {
      // Ignore auto-discovery errors and fall back to Join Modal / URL params
    }
  }

  if (!initialRole) initialRole = 'spectator';
  const storedName = localStorage.getItem('deckbox_player_name') || '';
  const playerName = urlParams.get('name') || storedName || ('Spieler_' + Math.floor(Math.random() * 900 + 100));
  const reconnectToken = urlParams.get('token') || '';

  const displayRoomEl = document.getElementById('display-room-code');
  if (displayRoomEl) displayRoomEl.textContent = roomCode || '----';

  const statusIndicatorEl = document.getElementById('connection-status');
  const appRoot = document.getElementById('deckbox-app');

  const stateStore = new StateStore();
  const cardRenderer = new CardRenderer();

  let transport = null;
  let actionDispatcher = null;
  let roleController = null;
  let chosenWildCardId = null;
  let pendingWildThrowVector = null;
  const SORT_MODES = ['original', 'playable', 'color'];
  let sortModeIndex = 0;
  let swipeThrowEnabled = localStorage.getItem('deckbox_swipe_throw') !== 'false';
  let vibrateEnabled = localStorage.getItem('deckbox_vibrate') !== 'false';
  let handGridMode = localStorage.getItem('deckbox_hand_grid') === 'true';
  let prevIsMyTurn = false;
  let toastTimer = null;
  let skipOverlayTimer = null;
  let wakeLockSentinel = null;
  const prevCardCounts = new Map();
  const recentDrawAnimatedAt = new Map();
  let drawBadgeTimer = null;
  let turnTimerLimit = 0;
  let turnTimerRemaining = 0;
  let turnTimerLastSyncMs = 0;

  function updateTurnTimerUI() {
    const pill = document.getElementById('turn-timer-pill');
    const txt = document.getElementById('turn-timer-text');
    const fill = document.getElementById('turn-timer-fill');
    const turnBannerEl = document.getElementById('turn-banner');
    const activeChipEl = document.querySelector('.opponent-chip--active');
    if (!pill || !txt || !fill) return;
    const state = stateStore.getState();
    const isBotActive = Boolean(state.activePlayer && state.activePlayer.isBot);
    if (turnTimerLimit <= 0 || state.status !== 'in_progress') {
      pill.classList.add('turn-timer-pill--hidden');
      if (turnBannerEl) {
        turnBannerEl.classList.remove('turn-fuse--active');
        turnBannerEl.style.removeProperty('--fuse-pct');
      }
      if (activeChipEl) {
        activeChipEl.classList.remove('turn-fuse--active');
        activeChipEl.style.removeProperty('--fuse-pct');
      }
      return;
    }
    pill.classList.remove('turn-timer-pill--hidden');
    const elapsed = (Date.now() - turnTimerLastSyncMs) / 1000;
    const rem = Math.max(0, turnTimerRemaining - elapsed);
    const secs = Math.max(0, Math.ceil(rem));
    const pct = Math.max(0, Math.min(100, (rem / turnTimerLimit) * 100));
    txt.textContent = `⏱ ${secs}s`;
    fill.style.width = `${pct.toFixed(1)}%`;
    pill.classList.toggle('turn-timer-pill--warn', secs <= 10 && secs > 5);
    pill.classList.toggle('turn-timer-pill--danger', secs <= 5);

    const fuseCol = secs <= 5 ? '#ff4d4d' : (secs <= 10 ? '#ffd166' : '#38d399');
    const fuseRatio = isBotActive ? 0 : pct;
    for (const target of [turnBannerEl, activeChipEl]) {
      if (!target) continue;
      target.classList.toggle('turn-fuse--active', !isBotActive);
      target.style.setProperty('--fuse-pct', `${fuseRatio.toFixed(1)}%`);
      target.style.setProperty('--fuse-color', fuseCol);
    }
  }
  setInterval(updateTurnTimerUI, 250);

  function showMobileToast(msg) {
    const toastEl = document.getElementById('mobile-toast');
    if (!toastEl || !msg) return;
    toastEl.textContent = String(msg);
    toastEl.hidden = false;
    if (toastTimer) clearTimeout(toastTimer);
    toastTimer = setTimeout(() => {
      toastEl.hidden = true;
    }, 2100);
  }

  async function ensureWakeLock() {
    try {
      if (wakeLockSentinel || !navigator.wakeLock || typeof navigator.wakeLock.request !== 'function') return;
      wakeLockSentinel = await navigator.wakeLock.request('screen');
      if (wakeLockSentinel) {
        wakeLockSentinel.addEventListener('release', () => { wakeLockSentinel = null; });
      }
    } catch (_) {}
  }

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
      chip.setAttribute('data-seat', String(p.seat));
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

      if (state.gameId === 'wizard') {
        const stackEl = createWizardTrickStackEl(
          p.tricksWon ?? 0,
          p.bid ?? -1,
          Boolean(state.secretBiddingActive && p.hasBid)
        );
        badges.appendChild(stackEl);
      } else {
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
      }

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

  function showSkipOverlay(playerName) {
    const overlay = document.getElementById('skip-overlay');
    const nameEl = document.getElementById('skip-overlay-name');
    if (!overlay || !nameEl) return;
    nameEl.textContent = `${playerName || 'Spieler'} setzt aus!`;
    overlay.hidden = false;
    overlay.classList.remove('skip-overlay--animate');
    void overlay.offsetWidth;
    overlay.classList.add('skip-overlay--animate');
    if (skipOverlayTimer) clearTimeout(skipOverlayTimer);
    skipOverlayTimer = setTimeout(() => {
      overlay.hidden = true;
      overlay.classList.remove('skip-overlay--animate');
    }, 2200);
  }

  function animateStaggeredDraws(seat, count, state) {
    const doc = globalThis.document;
    const body = doc && doc.body;
    const deckEl = doc && doc.getElementById('draw-deck-container');
    if (!body || !deckEl || typeof deckEl.getBoundingClientRect !== 'function') return;

    const isSelf = (state && state.mySeat !== null && state.mySeat !== undefined && Number(seat) === Number(state.mySeat));
    const targetEl = isSelf
      ? doc.getElementById('hand-container')
      : (doc.querySelector(`.opponent-chip[data-seat="${seat}"]`) || doc.getElementById('opponents-strip'));
    if (!targetEl || typeof targetEl.getBoundingClientRect !== 'function') return;

    recentDrawAnimatedAt.set(Number(seat), Date.now());
    const fromRect = deckEl.getBoundingClientRect();
    const toRect = targetEl.getBoundingClientRect();
    const startX = fromRect.left + fromRect.width * 0.5 - 24;
    const startY = fromRect.top + fromRect.height * 0.5 - 34;
    const endX = toRect.left + toRect.width * 0.5 - 24;
    const endY = toRect.top + toRect.height * 0.5 - 34;

    if (!isSelf && targetEl.classList) {
      targetEl.classList.add('opponent-chip--draw-pulse');
      setTimeout(() => targetEl.classList.remove('opponent-chip--draw-pulse'), 650);
    }

    const badgeEl = doc.getElementById('draw-counter-badge');
    const total = Math.min(Math.max(1, Number(count) || 1), 10);
    if (badgeEl && total >= 2) {
      if (drawBadgeTimer) clearTimeout(drawBadgeTimer);
      badgeEl.textContent = `+1 / ${total}`;
      badgeEl.hidden = false;
    }

    for (let i = 0; i < total; i++) {
      setTimeout(() => {
        if (badgeEl && total >= 2) {
          badgeEl.textContent = `+${i + 1} / ${total}`;
        }
        const cardFly = doc.createElement('div');
        cardFly.className = 'card card--back flying-draw-card';
        cardFly.style.left = `${startX}px`;
        cardFly.style.top = `${startY}px`;
        const logo = doc.createElement('span');
        logo.className = 'card__back-logo';
        logo.textContent = 'DeckBox';
        cardFly.appendChild(logo);
        body.appendChild(cardFly);

        requestAnimationFrame(() => {
          const dx = endX - startX + (i - (total - 1) * 0.5) * 6;
          const dy = endY - startY;
          cardFly.style.transform = `translate(${dx}px, ${dy}px) scale(${isSelf ? 1.0 : 0.62}) rotate(${(i % 2 === 0 ? 1 : -1) * 8}deg)`;
          cardFly.style.opacity = '0.22';
        });

        setTimeout(() => {
          if (cardFly.parentNode) cardFly.parentNode.removeChild(cardFly);
        }, 440);
      }, i * 230);
    }

    if (badgeEl && total >= 2) {
      drawBadgeTimer = setTimeout(() => {
        badgeEl.hidden = true;
      }, (total - 1) * 230 + 650);
    }
  }

  function openChallengeRevealModal(ev) {
    const modal = document.getElementById('challenge-reveal-modal');
    const titleEl = document.getElementById('challenge-reveal-title');
    const subEl = document.getElementById('challenge-reveal-subtitle');
    const cardsEl = document.getElementById('challenge-reveal-cards');
    if (!modal || !cardsEl) return;

    const won = Boolean(ev.challenge_won);
    const offender = String(ev.offender_name || ev.offender_id || 'Spieler');
    const challenger = String(ev.challenger_name || ev.challenger_id || 'Herausforderer');
    const pen = Number(ev.penalty_applied || 4);

    if (titleEl) {
      titleEl.textContent = won
        ? `🕵️ Bluff entlarvt! ${offender} zieht +${pen}`
        : `❌ Kein Bluff! ${challenger} zieht +${pen}`;
    }
    if (subEl) {
      subEl.textContent = `Aufgedeckte Hand von ${offender} (spielbare Alternativen sind gold markiert):`;
    }

    cardsEl.replaceChildren();
    const hand = Array.isArray(ev.offender_hand) ? ev.offender_hand : [];
    for (const cData of hand) {
      if (!cData || typeof cData !== 'object') continue;
      const guilty = Boolean(cData.could_have_played);
      const slot = document.createElement('div');
      slot.className = 'challenge-card-slot';
      if (guilty) slot.classList.add('challenge-card-slot--guilty');
      else slot.classList.add('challenge-card-slot--innocent');

      const cardEl = cardRenderer.renderCard(cData, { isPlayable: guilty });
      slot.appendChild(cardEl);

      if (guilty) {
        const badge = document.createElement('span');
        badge.className = 'challenge-guilty-badge';
        badge.textContent = '✓ Spielbar!';
        slot.appendChild(badge);
      }
      cardsEl.appendChild(slot);
    }

    openDialog(modal);
  }

  function playCardWithThrow(card, state, throwVector = null) {
    if (!card) return;
    if (!canActOnCard(state, card)) {
      if (state.status === 'round_over' || state.status === 'match_over') {
        showMobileToast('Runde ist beendet.');
      } else if (!state.isMyTurn) {
        showMobileToast('Du bist nicht am Zug.');
      } else {
        showMobileToast('Diese Karte passt nicht.');
      }
      return;
    }
    if (state.gameId === 'wizard') {
      actionDispatcher.dispatchPlayCard(card.id, null, throwVector);
      return;
    }
    if (card.color === 'wild') {
      chosenWildCardId = card.id;
      pendingWildThrowVector = throwVector;
      syncWildColorPicker(state.activeSide);
      openDialog(document.getElementById('color-picker-modal'));
    } else {
      actionDispatcher.dispatchPlayCard(card.id, null, throwVector);
    }
  }

  function attachSwipeHandlers(handContainer, cardsToRender, state) {
    if (!swipeThrowEnabled) return;
    const cardEls = handContainer.querySelectorAll('.card--playable');
    const discardEl = document.getElementById('discard-pile-container');

    cardEls.forEach((el) => {
      const cid = el.getAttribute('data-card-id');
      const cardObj = cardsToRender.find((c) => c && String(c.id) === cid);
      if (!cardObj || !canActOnCard(state, cardObj)) return;

      let startX = 0;
      let startY = 0;
      let startTime = 0;
      let activePointerId = null;
      let dragging = false;
      let dragPortal = null;

      const cleanupDrag = () => {
        el.classList.remove('card--dragging', 'card--drag-origin');
        if (discardEl) discardEl.classList.remove('discard--drop-active');
        if (dragPortal && dragPortal.parentNode) {
          dragPortal.parentNode.removeChild(dragPortal);
        }
        dragPortal = null;
      };

      el.addEventListener('pointerdown', (e) => {
        if (e.button !== undefined && e.button !== 0) return;
        activePointerId = e.pointerId ?? 1;
        startX = e.clientX;
        startY = e.clientY;
        startTime = performance.now();
        dragging = false;
        if (typeof el.setPointerCapture === 'function' && e.pointerId !== undefined) {
          try { el.setPointerCapture(e.pointerId); } catch (_) {}
        }
      });

      el.addEventListener('pointermove', (e) => {
        if (activePointerId === null || (e.pointerId !== undefined && e.pointerId !== activePointerId)) return;
        const dxPx = e.clientX - startX;
        const dyPx = e.clientY - startY;
        if (!dragging && Math.hypot(dxPx, dyPx) > 10 && (dyPx < -5 || Math.abs(dyPx) >= Math.abs(dxPx) * 0.65)) {
          dragging = true;
          const rect = el.getBoundingClientRect();
          dragPortal = el.cloneNode(true);
          dragPortal.classList.remove('card--drag-origin');
          dragPortal.classList.add('card--drag-portal');
          dragPortal.style.left = `${rect.left}px`;
          dragPortal.style.top = `${rect.top}px`;
          dragPortal.style.width = `${rect.width}px`;
          dragPortal.style.height = `${rect.height}px`;
          document.body.appendChild(dragPortal);
          el.classList.add('card--drag-origin');
          if (discardEl) discardEl.classList.add('discard--drop-active');
        }
        if (dragging && dragPortal) {
          const tilt = Math.max(-22, Math.min(22, dxPx * 0.1));
          dragPortal.style.transform = `translate(${dxPx}px, ${dyPx}px) rotate(${tilt}deg) scale(1.08)`;
        }
      });

      const finishPointer = (e, cancelled = false) => {
        if (activePointerId === null || (e.pointerId !== undefined && e.pointerId !== activePointerId)) return;
        const clientX = e.clientX ?? startX;
        const clientY = e.clientY ?? startY;
        const dxPx = clientX - startX;
        const dyPx = clientY - startY;
        const dt = Math.max(0.04, (performance.now() - startTime) / 1000);
        const wasDragging = dragging;
        const portalRef = dragPortal;

        activePointerId = null;
        dragging = false;
        dragPortal = null;
        el.classList.remove('card--dragging', 'card--drag-origin');
        if (discardEl) discardEl.classList.remove('discard--drop-active');

        if (cancelled || !wasDragging) {
          if (portalRef && portalRef.parentNode) portalRef.parentNode.removeChild(portalRef);
          return;
        }

        const vel = Math.hypot(dxPx, dyPx) / dt;
        let overDiscard = false;
        if (discardEl && typeof discardEl.getBoundingClientRect === 'function') {
          const dRect = discardEl.getBoundingClientRect();
          overDiscard = clientY <= dRect.bottom + 48;
        }
        const isUpwardSwipe = (dyPx <= -40 || (dyPx <= -18 && vel >= 420) || (overDiscard && dyPx <= -16));
        if (isUpwardSwipe) {
          el.dataset.swipeHandled = '1';
          if (portalRef && discardEl && typeof discardEl.getBoundingClientRect === 'function') {
            const pRect = portalRef.getBoundingClientRect();
            const dRect = discardEl.getBoundingClientRect();
            const flyDx = (dRect.left + dRect.width * 0.5) - (pRect.left + pRect.width * 0.5);
            const flyDy = (dRect.top + dRect.height * 0.5) - (pRect.top + pRect.height * 0.5);
            portalRef.classList.add('card--drag-portal-fly');
            portalRef.style.transform = `translate(${dxPx + flyDx}px, ${dyPx + flyDy}px) rotate(${Math.max(-14, Math.min(14, dxPx * 0.06))}deg) scale(0.92)`;
            portalRef.style.opacity = '0.2';
            setTimeout(() => {
              if (portalRef.parentNode) portalRef.parentNode.removeChild(portalRef);
            }, 220);
          } else if (portalRef && portalRef.parentNode) {
            portalRef.parentNode.removeChild(portalRef);
          }

          const throwVec = {
            dx: Math.max(-1, Math.min(1, dxPx / 160)),
            dy: Math.max(0, Math.min(1, -dyPx / 220)),
            speed: Math.max(0, Math.min(1, vel / 1200)),
            spin: Math.max(-1, Math.min(1, dxPx / 200)),
            is_swipe: true
          };
          playCardWithThrow(cardObj, state, throwVec);
        } else {
          cleanupDrag();
          if (portalRef && portalRef.parentNode) portalRef.parentNode.removeChild(portalRef);
        }
      };

      el.addEventListener('pointerup', (e) => finishPointer(e, false));
      el.addEventListener('pointercancel', (e) => finishPointer(e, true));
    });
  }

  function renderMyHand(state) {
    const handContainer = document.getElementById('hand-container');
    if (!handContainer || roleController.getRole() !== 'player') return;
    const mode = SORT_MODES[sortModeIndex] || 'original';
    const cardsToRender = sortHand(state.myHand, mode, (c) => Boolean(c && c.playable));

    handContainer.classList.toggle('hand-tray--waiting', !state.isMyTurn);
    handContainer.classList.toggle('hand-tray--grid', handGridMode);
    handContainer.classList.toggle('hand-tray--compact', !handGridMode && cardsToRender.length >= 8);

    cardRenderer.renderHand(cardsToRender, handContainer, {
      gameId: state.gameId,
      cardSkin: state.cardSkin,
      onClick: (card, e) => {
        const el = e && e.currentTarget;
        if (el && el.dataset && el.dataset.swipeHandled === '1') {
          delete el.dataset.swipeHandled;
          return;
        }
        playCardWithThrow(card, state, { is_swipe: false });
      }
    });
    attachSwipeHandlers(handContainer, cardsToRender, state);
  }
  const clientSenderId = sessionStorage.getItem('deckbox_sender_id') || ('web_' + Math.floor(Math.random() * 900000 + 100000));
  sessionStorage.setItem('deckbox_sender_id', clientSenderId);
  let joinSeq = 1;

  const wsUrl = buildWebSocketUrl(window.location, wsPortParam, isSinglePort);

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
          }
          ensureWakeLock();
        } else if (payload.status === 'REJECTED_VERSION_MISMATCH' || payload.status === 'REJECTED_PROTOCOL_MISMATCH') {
          setStatus('Version Mismatch', 'status--error');
          alert(`Version mismatch: Host is on ${payload.host_version || 'different version'}`);
        } else {
          setStatus('Rejected', 'status--error');
        }
      } else if (message.type === 'LOBBY_PREFS_REJECTED') {
        showMobileToast('Rollenänderung im laufenden Zug gesperrt.');
      } else if (message.type === 'MATCH_EVENT') {
        const ev = message.payload || {};
        if (ev.type === 'CARD_DRAWN_EVENT') {
          animateStaggeredDraws(ev.seat, ev.count, stateStore.getState());
        } else if (ev.type === 'PLAYER_SKIPPED_EVENT') {
          showSkipOverlay(ev.skipped_name || 'Spieler');
        } else if (ev.type === 'PLUS_FOUR_CHALLENGE_REVEAL') {
          openChallengeRevealModal(ev);
        } else if (ev.type === 'TURN_TIMER_SYNC') {
          turnTimerLimit = Math.max(0, Number(ev.limit || 0));
          turnTimerRemaining = Math.max(0, Number(ev.remaining || 0));
          turnTimerLastSyncMs = Date.now();
          updateTurnTimerUI();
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

  const lobbyNameInput = document.getElementById('lobby-name-input');
  const lobbyRoleSelect = document.getElementById('lobby-role-select');
  if (lobbyNameInput) lobbyNameInput.value = playerName;
  if (lobbyRoleSelect) lobbyRoleSelect.value = initialRole;

  const btnToggleSwipe = document.getElementById('btn-toggle-swipe');
  const syncToggleButtons = () => {
    if (btnToggleSwipe) btnToggleSwipe.textContent = swipeThrowEnabled ? 'Swipe: An' : 'Swipe: Aus';
    const btnVibrate = document.getElementById('btn-toggle-vibrate');
    if (btnVibrate) btnVibrate.textContent = vibrateEnabled ? 'Vib: An' : 'Vib: Aus';
  };
  syncToggleButtons();

  if (btnToggleSwipe) {
    btnToggleSwipe.addEventListener('click', () => {
      swipeThrowEnabled = !swipeThrowEnabled;
      localStorage.setItem('deckbox_swipe_throw', swipeThrowEnabled ? 'true' : 'false');
      syncToggleButtons();
      renderMyHand(stateStore.getState());
    });
  }

  const btnToggleVibrate = document.getElementById('btn-toggle-vibrate');
  if (btnToggleVibrate) {
    btnToggleVibrate.addEventListener('click', () => {
      vibrateEnabled = !vibrateEnabled;
      localStorage.setItem('deckbox_vibrate', vibrateEnabled ? 'true' : 'false');
      syncToggleButtons();
    });
  }

  // Subscribe state store updates to UI elements
  stateStore.subscribe((state) => {
    if (state.isMyTurn && !prevIsMyTurn && vibrateEnabled && typeof navigator.vibrate === 'function') {
      try { navigator.vibrate(25); } catch (_) {}
    }
    prevIsMyTurn = Boolean(state.isMyTurn);

    // Sync authoritative role assigned by Host via LOBBY_STATE_UPDATE
    const myCid = actionDispatcher?.playerId || clientSenderId;
    const myMember = (state.lobbyState?.roster || []).find(m => m && m.client_id === myCid);
    if (myMember && myMember.role && myMember.role !== roleController.getRole()) {
      roleController.setRole(myMember.role, { playerId: myCid });
    }

    // Sync Lobby Screen visibility (pre-round & between-round)
    const lobbyEl = document.getElementById('lobby-screen');
    if (lobbyEl) {
      const lobbyPhase = state.lobbyState?.phase || 'lobby';
      const showLobby = (lobbyPhase === 'lobby' || lobbyPhase === 'round_over' || state.status === 'waiting' || state.status === 'round_over');
      lobbyEl.classList.toggle('lobby-screen--hidden', !showLobby);
      if (showLobby) {
        renderLobbyScreen({
          phaseBadgeEl: document.getElementById('lobby-phase-badge'),
          gameEl: document.getElementById('lobby-game-name'),
          deckEl: document.getElementById('lobby-deck-name'),
          modeEl: document.getElementById('lobby-mode-name'),
          rulesEl: document.getElementById('lobby-rules-chips'),
          rosterEl: document.getElementById('lobby-roster-list'),
          resultsEl: document.getElementById('lobby-results-list'),
          resultsCardEl: document.getElementById('lobby-results-card')
        }, state.lobbyState || { phase: 'lobby' }, actionDispatcher?.playerId || clientSenderId);
      }
    }

    // Sync Mobile Reaction Bar (Jump-In, Catch UNO, Challenge +4)
    const reactionBar = document.getElementById('mobile-reaction-bar');
    const btnJumpIn = document.getElementById('btn-jump-in');
    const btnCatchUno = document.getElementById('btn-catch-uno');
    const btnChallenge4 = document.getElementById('btn-challenge-plus4');
    if (reactionBar && btnJumpIn && btnCatchUno && btnChallenge4) {
      const top = state.topDiscard;
      const jumpCard = (!state.isMyTurn && top && roleController.getRole() === 'player')
        ? (state.myHand || []).find(c => {
            if (!c) return false;
            if (Array.isArray(state.jumpInCardIds)) {
              return state.jumpInCardIds.includes(String(c.id));
            }
            return c.color !== 'wild' && c.color === top.color && c.value === top.value;
          })
        : null;
      const catchTarget = (state.players || []).find(
        p => p && p.seat !== state.mySeat && p.cardCount === 1 && !p.calledUno && (p.unoCatchable !== false)
      );
      const canChallenge = Boolean(state.isMyTurn && state.canChallengePlusFour);

      btnJumpIn.hidden = !jumpCard;
      btnJumpIn.dataset.cardId = jumpCard ? String(jumpCard.id) : '';
      if (jumpCard) {
        const jcInfo = COLOR_LABELS_DE[String(jumpCard.color || '').toLowerCase()];
        const jcCol = jcInfo ? jcInfo.label : String(jumpCard.color || '').toUpperCase();
        const jcVal = String(jumpCard.value || '').toUpperCase();
        btnJumpIn.textContent = `⚡ Dazwischen! (${jcCol} ${jcVal})`;
      } else {
        btnJumpIn.textContent = '⚡ Dazwischen!';
      }
      btnCatchUno.hidden = !catchTarget;
      btnCatchUno.dataset.targetId = catchTarget ? String(catchTarget.id || catchTarget.seat) : '';
      btnChallenge4.hidden = !canChallenge;
      reactionBar.hidden = !(jumpCard || catchTarget || canChallenge);
    }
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
      if (state.isMyTurn && draws > 0) {
        penaltyBannerEl.textContent = `⚠️ Strafe für dich: +${draws} Karten`;
        penaltyBannerEl.classList.remove('penalty-banner--hidden');
      } else {
        penaltyBannerEl.textContent = '';
        penaltyBannerEl.classList.add('penalty-banner--hidden');
      }
    }

    // Detect card-count draws if no dedicated MATCH_EVENT already triggered
    if (Array.isArray(state.players) && state.status === 'in_progress') {
      const now = Date.now();
      for (const p of state.players) {
        const seatNum = Number(p.seat);
        const curCnt = Number(p.cardCount ?? 0);
        if (prevCardCounts.has(seatNum)) {
          const prevCnt = prevCardCounts.get(seatNum);
          const lastAnim = recentDrawAnimatedAt.get(seatNum) || 0;
          if (curCnt > prevCnt && (now - lastAnim) > 450) {
            animateStaggeredDraws(seatNum, curCnt - prevCnt, state);
          }
        }
        prevCardCounts.set(seatNum, curCnt);
      }
    }

    // Cannot-play / Waiting status indicator + draw pile emphasis
    const hintEl = document.getElementById('hand-status-hint');
    const btnDrawEl = document.getElementById('btn-draw');
    const playableCount = Array.isArray(state.myHand)
      ? state.myHand.filter(c => Boolean(c && c.playable)).length
      : 0;
    const drawsForHint = Number(state.pendingPenaltyDraws || 0);
    if (hintEl) {
      if (roleController.getRole() !== 'player' || state.status !== 'in_progress') {
        hintEl.textContent = '';
        hintEl.className = 'hand-status-hint hand-status-hint--hidden';
      } else if (!state.isMyTurn) {
        hintEl.textContent = '⏳ Warte auf deinen Zug...';
        hintEl.className = 'hand-status-hint hand-status-hint--waiting';
      } else if (state.mustPlayAfterUno) {
        hintEl.textContent = '🔥 LETZTE! gerufen — bitte jetzt deine Karte legen!';
        hintEl.className = 'hand-status-hint hand-status-hint--warn';
      } else if (playableCount === 0 && drawsForHint > 0) {
        hintEl.textContent = `⚠️ Keine Konterkarte — bitte Strafe (+${drawsForHint}) ziehen!`;
        hintEl.className = 'hand-status-hint hand-status-hint--danger';
      } else if (playableCount === 0) {
        hintEl.textContent = '🚫 Keine passende Karte — bitte Karte ziehen!';
        hintEl.className = 'hand-status-hint hand-status-hint--warn';
      } else {
        hintEl.textContent = '';
        hintEl.className = 'hand-status-hint hand-status-hint--hidden';
      }
    }
    if (btnDrawEl) {
      btnDrawEl.classList.toggle('btn--draw-highlight', Boolean(state.isMyTurn && playableCount === 0 && state.status === 'in_progress'));
    }

    const isWizard = (state.gameId === 'wizard');
    const btnWizardSkin = document.getElementById('btn-wizard-skin');
    const btnWizardSkin = document.getElementById('btn-wizard-skin');
  if (btnWizardSkin) {
    const WIZARD_SKINS = ['wizard_parchment', 'wizard_arcane', 'wizard_royal'];
    btnWizardSkin.addEventListener('click', () => {
      const cur = stateStore.getState().cardSkin;
      const idx = WIZARD_SKINS.indexOf(cur);
      const next = WIZARD_SKINS[(idx + 1) % WIZARD_SKINS.length];
      stateStore.setCardSkin(next);
    });
  }
  const btnWizardLayout = document.getElementById('btn-wizard-layout');
    const btnWizardBlock = document.getElementById('btn-wizard-block');
    if (btnWizardSkin) {
      btnWizardSkin.classList.toggle('btn-header-icon--hidden', !isWizard);
      const skinLabels = {
        wizard_parchment: '🎴 Pergament',
        wizard_arcane: '🎴 Arcane',
        wizard_royal: '🎴 Edel'
      };
      btnWizardSkin.textContent = skinLabels[state.cardSkin] || '🎴 Pergament';
    }
    if (btnWizardLayout) {
      btnWizardLayout.classList.toggle('btn-header-icon--hidden', !isWizard);
      btnWizardLayout.textContent = state.wizardTrickLayout === 'slots' ? '◯ Kreis' : '▤ Reihe';
    }
    if (btnWizardBlock) {
      btnWizardBlock.classList.toggle('btn-header-icon--hidden', !isWizard);
    }
    const btnUnoEl = document.getElementById('btn-uno');
    if (btnUnoEl) btnUnoEl.hidden = isWizard;
    if (btnDrawEl) btnDrawEl.hidden = isWizard;

    if (!isWizard) {
      const tp = document.getElementById('wizard-trump-picker');
      const bb = document.getElementById('wizard-bid-bar');
      const nt = document.getElementById('wizard-next-trick-bar');
      if (tp) tp.hidden = true;
      if (bb) bb.hidden = true;
      if (nt) nt.hidden = true;
    }

    // 2. Discard Pile (UNO stack OR Wizard Side-by-Side Trick)
    const discardContainer = document.getElementById('discard-pile-container');
    if (discardContainer && !isWizard) {
      const stack = Array.isArray(state.recentDiscards) && state.recentDiscards.length > 0
        ? state.recentDiscards.slice(-5)
        : (state.topDiscard ? [state.topDiscard] : []);
      if (stack.length > 0) {
        discardContainer.replaceChildren();
        const stackWrap = document.createElement('div');
        stackWrap.classList.add('discard-stack');
        stack.forEach((cData, idx) => {
          const isTop = idx === stack.length - 1;
          const cardEl = cardRenderer.renderCard(cData, {
            isPlayable: false,
            chosenColor: isTop ? (state.activeColor || '') : ''
          });
          cardEl.classList.add('discard-stack__card', isTop ? 'discard-stack__card--top' : 'discard-stack__card--under');
          cardEl.style.zIndex = String(idx + 1);
          const pl = cData && cData.placement ? cData.placement : {};
          const nx = Number.isFinite(Number(pl.norm_x)) ? Number(pl.norm_x) : 0;
          const ny = Number.isFinite(Number(pl.norm_y)) ? Number(pl.norm_y) : 0;
          const yaw = Number.isFinite(Number(pl.yaw_deg)) ? Number(pl.yaw_deg) : 0;
          const pxX = Math.round(nx * 72);
          const pxY = Math.round(ny * 92);
          cardEl.style.transform = `translate(${pxX}px, ${pxY}px) rotate(${yaw.toFixed(1)}deg)`;
          stackWrap.appendChild(cardEl);
        });
        discardContainer.appendChild(stackWrap);
      }
    }

    // 3. Draw Pile Deck
    const drawDeckContainer = document.getElementById('draw-deck-container');
    if (drawDeckContainer) {
      cardRenderer.renderDeck(state.drawPileCount, drawDeckContainer, { gameId: state.gameId, cardSkin: state.cardSkin });
      drawDeckContainer.classList.toggle('deck-area--can-draw', Boolean(state.isMyTurn && roleController.getRole() === 'player'));
    }

    if (isWizard) {
      renderWizardTableExtensions(state);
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
    const sortLabels = {
      original: '🔀 Reihenfolge',
      playable: '✨ Spielbare',
      color: '🎨 Farbe'
    };
    btnSortPlayable.textContent = sortLabels[SORT_MODES[sortModeIndex]];
    btnSortPlayable.addEventListener('click', () => {
      sortModeIndex = (sortModeIndex + 1) % SORT_MODES.length;
      const mode = SORT_MODES[sortModeIndex];
      btnSortPlayable.textContent = sortLabels[mode];
      btnSortPlayable.classList.toggle('btn--sort-active', mode !== 'original');
      renderMyHand(stateStore.getState());
    });
  }

  const btnHandLayout = document.getElementById('btn-hand-layout');
  if (btnHandLayout) {
    const syncLayoutBtn = () => {
      btnHandLayout.textContent = handGridMode ? '📏 Reihe' : '▦ Raster';
      btnHandLayout.classList.toggle('btn--sort-active', handGridMode);
    };
    syncLayoutBtn();
    btnHandLayout.addEventListener('click', () => {
      handGridMode = !handGridMode;
      localStorage.setItem('deckbox_hand_grid', handGridMode ? 'true' : 'false');
      syncLayoutBtn();
      renderMyHand(stateStore.getState());
    });
  }

  const btnCloseChallengeReveal = document.getElementById('btn-close-challenge-reveal');
  if (btnCloseChallengeReveal) {
    btnCloseChallengeReveal.addEventListener('click', () => closeDialog(document.getElementById('challenge-reveal-modal')));
  }

  const lobbyPrefsForm = document.getElementById('lobby-prefs-form');
  if (lobbyPrefsForm) {
    lobbyPrefsForm.addEventListener('submit', (e) => {
      e.preventDefault();
      const nextName = lobbyNameInput ? lobbyNameInput.value.trim() : playerName;
      const nextRole = lobbyRoleSelect ? lobbyRoleSelect.value : 'player';
      if (nextName) localStorage.setItem('deckbox_player_name', nextName);
      actionDispatcher.dispatchUpdateLobbyPrefs(nextName || playerName, nextRole);
      showMobileToast('Anfrage an Host gesendet.');
    });
  }

  const btnJumpIn = document.getElementById('btn-jump-in');
  if (btnJumpIn) {
    btnJumpIn.addEventListener('click', () => {
      const cid = btnJumpIn.dataset.cardId;
      if (cid) actionDispatcher.dispatchJumpIn(cid);
    });
  }
  const btnCatchUno = document.getElementById('btn-catch-uno');
  if (btnCatchUno) {
    btnCatchUno.addEventListener('click', () => {
      const tid = btnCatchUno.dataset.targetId;
      if (tid) actionDispatcher.dispatchCatchUno(tid);
    });
  }
  const btnChallenge4 = document.getElementById('btn-challenge-plus4');
  if (btnChallenge4) {
    btnChallenge4.addEventListener('click', () => {
      actionDispatcher.dispatchChallengePlusFour();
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

  function renderWizardTableExtensions(state) {
    const activeColorEl = document.getElementById('active-color-pill');
    if (activeColorEl) {
      const info = COLOR_LABELS_DE[String(state.trumpSuit || '').toLowerCase()];
      const trumpTxt = info ? `${info.sym} ${info.label}` : 'Kein Trumpf';
      activeColorEl.textContent = `R${state.roundNumber}/${state.totalRounds} · ${trumpTxt} · Stich ${state.trickNumber}`;
    }

    // Side-by-Side Trick Arena (Default: trick-row; toggleable to trick-slots)
    const discardContainer = document.getElementById('discard-pile-container');
    if (discardContainer) {
      discardContainer.replaceChildren();
      const trick = Array.isArray(state.currentTrick) ? state.currentTrick : [];
      const wrap = document.createElement('div');
      wrap.classList.add(state.wizardTrickLayout === 'slots' ? 'trick-slots' : 'trick-row');
      const pCount = Math.max(3, (state.players || []).length);
      const mySeat = Number(state.mySeat ?? 0);

      trick.forEach((entry, idx) => {
        if (!entry || !entry.card) return;
        const isWinning = (idx === state.winningTrickIndex) || Boolean(entry.is_winning);
        const slot = document.createElement('div');
        slot.classList.add('trick-slot');
        if (isWinning) slot.classList.add('trick-slot--winning');

        const cardEl = cardRenderer.renderCard(entry.card, { isPlayable: false, isWinning, gameId: state.gameId, cardSkin: state.cardSkin });
        const pl = entry.card.placement || {};
        const yaw = Number.isFinite(Number(pl.yaw_deg)) ? Number(pl.yaw_deg) : 0;
        cardEl.style.transform = `rotate(${yaw.toFixed(1)}deg)`;
        slot.appendChild(cardEl);

        const lbl = document.createElement('span');
        lbl.classList.add('trick-slot__name');
        lbl.textContent = entry.player_name || `P${entry.seat}`;
        slot.appendChild(lbl);

        if (state.wizardTrickLayout === 'slots') {
          const rel = ((Number(entry.seat ?? idx) - mySeat) % pCount + pCount) % pCount;
          const ang = Math.PI * 0.5 + (rel * Math.PI * 2) / pCount;
          slot.style.position = 'absolute';
          slot.style.left = `${50 + Math.cos(ang) * 34}%`;
          slot.style.top = `${50 + Math.sin(ang) * 34}%`;
          slot.style.transform = 'translate(-50%, -50%)';
        }
        wrap.appendChild(slot);
      });
      discardContainer.appendChild(wrap);
    }

    // Flipped Trump Card next to Draw Deck
    const drawDeckContainer = document.getElementById('draw-deck-container');
    if (drawDeckContainer && state.trumpCard) {
      const trumpWrap = document.createElement('div');
      trumpWrap.className = 'wizard-trump-preview';
      const tCardEl = cardRenderer.renderCard(state.trumpCard, { isPlayable: false, gameId: state.gameId, cardSkin: state.cardSkin });
      trumpWrap.appendChild(tCardEl);
      drawDeckContainer.appendChild(trumpWrap);
    }

    const isPlayer = roleController.getRole() === 'player';
    const tp = document.getElementById('wizard-trump-picker');
    if (tp) {
      tp.hidden = !(isPlayer && state.isMyTurn && state.phase === 'choosing_trump');
      const noneBtn = document.getElementById('btn-trump-none');
      if (noneBtn) noneBtn.hidden = !state.wizardTrumpAllowNone;
    }

    const bb = document.getElementById('wizard-bid-bar');
    if (bb) {
      const allowSecret = state.secretBiddingActive && state.myBid < 0;
      const showBid = isPlayer && state.phase === 'bidding' && (state.isMyTurn || allowSecret);
      bb.hidden = !showBid;
      if (showBid) {
        const btnsEl = document.getElementById('wizard-bid-buttons');
        const hintEl = document.getElementById('wizard-bid-hint');
        if (btnsEl) {
          btnsEl.replaceChildren();
          for (let b = 0; b <= state.roundNumber; b++) {
            const bBtn = document.createElement('button');
            bBtn.type = 'button';
            bBtn.className = 'btn-bid-num';
            bBtn.textContent = String(b);
            if (b === state.forbiddenBid) {
              bBtn.disabled = true;
              bBtn.classList.add('btn-bid-num--forbidden');
            } else {
              bBtn.addEventListener('click', () => actionDispatcher.dispatchSubmitBid(b));
            }
            btnsEl.appendChild(bBtn);
          }
        }
        if (hintEl) {
          hintEl.textContent = state.forbiddenBid >= 0
            ? `Ansage ${state.forbiddenBid} verboten (Summe ≠ ${state.roundNumber})`
            : (state.secretBiddingActive ? 'Verdeckte Ansage: Alle wählen gleichzeitig.' : '');
        }
      }
    }

    const nt = document.getElementById('wizard-next-trick-bar');
    if (nt) {
      const showNextTrick = (state.phase === 'trick_resolve' && state.manualTrickAdvance);
      const showNextRound = (state.phase === 'round_summary');
      nt.hidden = !(showNextTrick || showNextRound);
      const wLbl = document.getElementById('wizard-trick-winner-lbl');
      const bNextT = document.getElementById('btn-wizard-next-trick');
      const bNextR = document.getElementById('btn-wizard-next-round');
      if (bNextT) bNextT.hidden = !showNextTrick;
      if (bNextR) bNextR.hidden = !showNextRound;
      if (wLbl) {
        if (showNextTrick) {
          const wp = (state.players || []).find(p => p.seat === state.lastTrickWinnerSeat);
          wLbl.textContent = `👑 ${wp ? wp.name : 'Spieler'} gewinnt den Stich!`;
        } else if (showNextRound) {
          wLbl.textContent = `Runde ${state.roundNumber}/${state.totalRounds} beendet!`;
        }
      }
    }
  }

  function renderWizardBlockModal(state) {
    const body = document.getElementById('wizard-block-body');
    if (!body) return;
    body.replaceChildren();
    const table = document.createElement('table');
    table.className = 'wizard-block-table';
    const thead = document.createElement('thead');
    const hdrRow = document.createElement('tr');
    const thR = document.createElement('th');
    thR.textContent = 'Runde';
    hdrRow.appendChild(thR);
    const players = state.players || [];
    for (const p of players) {
      const th = document.createElement('th');
      th.textContent = `${p.name} (${p.score ?? 0})`;
      hdrRow.appendChild(th);
    }
    thead.appendChild(hdrRow);
    table.appendChild(thead);

    const tbody = document.createElement('tbody');
    const rounds = state.scoreboard?.rounds || [];
    for (const r of rounds) {
      const tr = document.createElement('tr');
      const tdR = document.createElement('td');
      tdR.textContent = `R${r.round}`;
      tr.appendChild(tdR);
      for (const p of players) {
        const pid = p.id || `p${p.seat}`;
        const ent = (r.entries && r.entries[pid]) || {};
        const td = document.createElement('td');
        const d = Number(ent.delta ?? 0);
        td.textContent = `${ent.won ?? 0}/${ent.bid ?? 0} (${d >= 0 ? '+' : ''}${d}) → ${ent.total ?? 0}`;
        td.className = d > 0 ? 'block-cell--pos' : 'block-cell--neg';
        tr.appendChild(td);
      }
      tbody.appendChild(tr);
    }
    table.appendChild(tbody);
    body.appendChild(table);
  }

  const btnWizardSkin = document.getElementById('btn-wizard-skin');
  if (btnWizardSkin) {
    const WIZARD_SKINS = ['wizard_parchment', 'wizard_arcane', 'wizard_royal'];
    btnWizardSkin.addEventListener('click', () => {
      const cur = stateStore.getState().cardSkin;
      const idx = WIZARD_SKINS.indexOf(cur);
      const next = WIZARD_SKINS[(idx + 1) % WIZARD_SKINS.length];
      stateStore.setCardSkin(next);
    });
  }
  const btnWizardLayout = document.getElementById('btn-wizard-layout');
  if (btnWizardLayout) {
    btnWizardLayout.addEventListener('click', () => {
      const cur = stateStore.getState().wizardTrickLayout;
      stateStore.setWizardTrickLayout(cur === 'slots' ? 'row' : 'slots');
    });
  }
  const btnWizardBlock = document.getElementById('btn-wizard-block');
  if (btnWizardBlock) {
    btnWizardBlock.addEventListener('click', () => {
      renderWizardBlockModal(stateStore.getState());
      openDialog(document.getElementById('wizard-block-modal'));
    });
  }
  const btnCloseWizardBlock = document.getElementById('btn-close-wizard-block');
  if (btnCloseWizardBlock) {
    btnCloseWizardBlock.addEventListener('click', () => closeDialog(document.getElementById('wizard-block-modal')));
  }
  const btnWizardNextTrick = document.getElementById('btn-wizard-next-trick');
  if (btnWizardNextTrick) {
    btnWizardNextTrick.addEventListener('click', () => actionDispatcher.dispatchNextTrick());
  }
  const btnWizardNextRound = document.getElementById('btn-wizard-next-round');
  if (btnWizardNextRound) {
    btnWizardNextRound.addEventListener('click', () => actionDispatcher.dispatchNextRound());
  }
  document.querySelectorAll('.btn-trump-pick').forEach((btn) => {
    btn.addEventListener('click', () => {
      const t = btn.getAttribute('data-trump');
      if (t) actionDispatcher.dispatchChooseTrump(t);
    });
  });
  const drawDeckEl = document.getElementById('draw-deck-container');
  if (drawDeckEl) {
    drawDeckEl.addEventListener('click', () => {
      if (roleController.getRole() !== 'player') return;
      const curState = stateStore.getState();
      if (curState.isMyTurn) {
        actionDispatcher.dispatchDrawCard();
      } else {
        showMobileToast('Du bist nicht am Zug.');
      }
    });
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
        actionDispatcher.dispatchPlayCard(chosenWildCardId, color, pendingWildThrowVector);
        chosenWildCardId = null;
        pendingWildThrowVector = null;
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
