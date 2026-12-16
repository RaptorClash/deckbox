/**
 * ui_helpers.js — Pure DOM rendering helpers for DeckBox Web-Lite
 * Handles modular host-synced rulebooks, Flip! opposite-side grids,
 * and large-hand playable-first sorting.
 */

function clearElement(el) {
  if (!el) return;
  while (el.children && el.children.length > 0) {
    el.removeChild(el.children[0]);
  }
  if ('textContent' in el && (!el.children || el.children.length === 0)) {
    el.textContent = '';
  }
}

/**
 * Populates a container with the active game's rules_book dictionary.
 * Returns false if no valid rules_book content is present.
 * @param {HTMLElement} container
 * @param {Object|null} rulesBook
 * @returns {boolean}
 */
export function renderRulesBookContent(container, rulesBook) {
  if (!container) return false;
  clearElement(container);

  if (!rulesBook || typeof rulesBook !== 'object') {
    return false;
  }

  const quickstart = Array.isArray(rulesBook.quickstart) ? rulesBook.quickstart : [];
  const specialCards = Array.isArray(rulesBook.special_cards) ? rulesBook.special_cards : [];
  const modes = Array.isArray(rulesBook.modes) ? rulesBook.modes : [];
  const houseRules = Array.isArray(rulesBook.house_rules) ? rulesBook.house_rules : [];
  const titleText = typeof rulesBook.title === 'string' ? rulesBook.title.trim() : '';

  const hasAnyContent =
    Boolean(titleText) ||
    quickstart.length > 0 ||
    specialCards.length > 0 ||
    modes.length > 0 ||
    houseRules.length > 0;

  if (!hasAnyContent) {
    return false;
  }

  const doc = globalThis.document;

  if (titleText) {
    const titleEl = doc.createElement('h4');
    titleEl.className = 'rules-section-title';
    titleEl.textContent = titleText;
    container.appendChild(titleEl);
  }

  const addBulletSection = (heading, items) => {
    if (!items.length) return;
    const sec = doc.createElement('section');
    sec.className = 'rules-section';

    const h = doc.createElement('h5');
    h.className = 'rules-heading';
    h.textContent = heading;
    sec.appendChild(h);

    const list = doc.createElement('ul');
    list.className = 'rules-list';
    for (const entry of items) {
      const li = doc.createElement('li');
      li.textContent = String(entry ?? '');
      list.appendChild(li);
    }
    sec.appendChild(list);
    container.appendChild(sec);
  };

  addBulletSection('Schnellstart', quickstart);

  if (specialCards.length > 0) {
    const sec = doc.createElement('section');
    sec.className = 'rules-section';

    const h = doc.createElement('h5');
    h.className = 'rules-heading';
    h.textContent = 'Sonderkarten';
    sec.appendChild(h);

    const cardsWrap = doc.createElement('div');
    cardsWrap.className = 'rules-cards-grid';
    for (const sc of specialCards) {
      if (!sc || typeof sc !== 'object') continue;
      const row = doc.createElement('div');
      row.className = 'rules-card-row';

      const nameEl = doc.createElement('strong');
      nameEl.className = 'rules-card-name';
      nameEl.textContent = String(sc.name ?? '');

      const descEl = doc.createElement('span');
      descEl.className = 'rules-card-desc';
      descEl.textContent = String(sc.desc ?? '');

      row.appendChild(nameEl);
      row.appendChild(descEl);
      cardsWrap.appendChild(row);
    }
    sec.appendChild(cardsWrap);
    container.appendChild(sec);
  }

  addBulletSection('Modi', modes);
  addBulletSection('Hausregeln', houseRules);

  return true;
}

/**
 * Renders ALL visible opposite-side Flip! cards of an opponent into a container.
 * @param {HTMLElement} container
 * @param {Array<Object>} visibleBacks
 * @param {Object} cardRenderer
 * @returns {number}
 */
export function renderFlipBacksGrid(container, visibleBacks, cardRenderer) {
  if (!container) return 0;
  clearElement(container);

  if (!Array.isArray(visibleBacks) || visibleBacks.length === 0 || !cardRenderer) {
    const doc = globalThis.document;
    const empty = doc.createElement('p');
    empty.className = 'flip-backs-empty';
    empty.textContent = 'Keine Flip!-Rückseiten sichtbar.';
    container.appendChild(empty);
    return 0;
  }

  for (const back of visibleBacks) {
    const mini = cardRenderer.renderMiniBack(back);
    container.appendChild(mini);
  }

  return visibleBacks.length;
}

/**
 * Returns a copy of cards sorted with playable cards first.
 * @param {Array<Object>} hand
 * @param {(card: Object) => boolean} isPlayable
 * @returns {Array<Object>}
 */
export function sortHandPlayableFirst(hand, isPlayable) {
  if (!Array.isArray(hand)) return [];
  if (typeof isPlayable !== 'function') return [...hand];
  return [...hand].sort((a, b) => {
    const pa = isPlayable(a) ? 0 : 1;
    const pb = isPlayable(b) ? 0 : 1;
    return pa - pb;
  });
}

const COLOR_SORT_ORDER = {
  red: 0,
  blue: 1,
  green: 2,
  yellow: 3,
  pink: 4,
  teal: 5,
  orange: 6,
  purple: 7,
  wild: 8
};

/**
 * Sorts cards using one of 3 modes: 'original', 'playable', or 'color'.
 * @param {Array<Object>} hand
 * @param {'original'|'playable'|'color'} mode
 * @param {(card: Object) => boolean} [isPlayable]
 * @returns {Array<Object>}
 */
export function sortHand(hand, mode = 'playable', isPlayable = null) {
  if (!Array.isArray(hand)) return [];
  if (mode === 'original') return [...hand];
  if (mode === 'playable') return sortHandPlayableFirst(hand, isPlayable);
  if (mode === 'color') {
    return [...hand].sort((a, b) => {
      const ca = COLOR_SORT_ORDER[String(a?.color || 'wild')] ?? 9;
      const cb = COLOR_SORT_ORDER[String(b?.color || 'wild')] ?? 9;
      if (ca !== cb) return ca - cb;
      return String(a?.value ?? '').localeCompare(String(b?.value ?? ''), undefined, { numeric: true });
    });
  }
  return [...hand];
}

/**
 * Builds the WebSocket URL for single-port (/ws on host) or legacy explicit ws port.
 * @param {{ protocol?: string, host?: string, hostname?: string, port?: string }} locationObj
 * @param {string} [wsParam]
 * @param {boolean} [singlePort]
 * @returns {string}
 */
export function buildWebSocketUrl(locationObj = {}, wsParam = '', singlePort = false) {
  const wsProto = locationObj.protocol === 'https:' ? 'wss:' : 'ws:';
  const host = String(locationObj.host || '');
  const hostname = String(locationObj.hostname || 'localhost');
  if (singlePort && host) {
    return `${wsProto}//${host}/ws`;
  }
  if (wsParam) {
    return `${wsProto}//${hostname}:${wsParam}/ws`;
  }
  if (host) {
    return `${wsProto}//${host}/ws`;
  }
  return `${wsProto}//${hostname}:8081/ws`;
}

/**
 * Renders the pre-round / between-round Lobby Screen DOM safely.
 * @param {Object} refs
 * @param {Object} lobbyState
 * @param {string} [localClientId]
 */
export function renderLobbyScreen(refs, lobbyState, localClientId = '') {
  if (!refs || !lobbyState) return;
  const { gameEl, deckEl, modeEl, rulesEl, rosterEl, resultsEl, resultsCardEl, phaseBadgeEl } = refs;
  const doc = globalThis.document;
  if (!doc) return;

  if (phaseBadgeEl) {
    phaseBadgeEl.textContent = lobbyState.phase === 'round_over' ? 'Rundenende • Lobby' : 'Warteraum • Lobby';
  }
  if (gameEl) gameEl.textContent = String(lobbyState.gameName || 'Alle Ablegen!');
  if (deckEl) deckEl.textContent = String(lobbyState.deckName || 'Standard 108');
  if (modeEl) modeEl.textContent = String(lobbyState.mode || 'Standard');

  if (rulesEl) {
    clearElement(rulesEl);
    const rules = Array.isArray(lobbyState.rulesSummary) ? lobbyState.rulesSummary : [];
    for (const rule of rules) {
      const chip = doc.createElement('span');
      chip.className = 'lobby-rule-chip';
      chip.textContent = String(rule);
      rulesEl.appendChild(chip);
    }
  }

  if (resultsCardEl && resultsEl) {
    const results = Array.isArray(lobbyState.roundResults) ? lobbyState.roundResults : [];
    const showResults = lobbyState.phase === 'round_over' && results.length > 0;
    resultsCardEl.hidden = !showResults;
    clearElement(resultsEl);
    if (showResults) {
      for (const r of results) {
        const row = doc.createElement('div');
        row.className = 'lobby-result-row';
        if (r.won) row.classList.add('lobby-result-row--winner');
        const nameSpan = doc.createElement('strong');
        nameSpan.textContent = `${r.won ? '🏆 ' : ''}${r.name}`;
        const scoreSpan = doc.createElement('span');
        scoreSpan.textContent = `${r.total_score ?? r.score ?? 0} Pkt`;
        row.appendChild(nameSpan);
        row.appendChild(scoreSpan);
        resultsEl.appendChild(row);
      }
    }
  }

  if (rosterEl) {
    clearElement(rosterEl);
    const roster = Array.isArray(lobbyState.roster) ? lobbyState.roster : [];
    const roleLabel = (role) => {
      if (role === 'table') return 'Tisch-Ansicht';
      if (role === 'spectator') return 'Zuschauer';
      return 'Spieler';
    };
    for (const member of roster) {
      const item = doc.createElement('div');
      item.className = 'lobby-roster-item';
      if (localClientId && member.client_id === localClientId) {
        item.classList.add('lobby-roster-item--self');
      }
      const nameEl = doc.createElement('span');
      nameEl.className = 'lobby-roster-name';
      nameEl.textContent = member.name || 'Gast';

      const roleBadge = doc.createElement('span');
      roleBadge.className = `lobby-role-badge lobby-role-badge--${member.role || 'player'}`;
      roleBadge.textContent = roleLabel(member.role);

      item.appendChild(nameEl);
      item.appendChild(roleBadge);
      rosterEl.appendChild(item);
    }
  }
}

/**
 * Renders a compact overlapping visual trick pile badge for Wizard players.
 * @param {number} tricksWon
 * @param {number} bid
 * @param {boolean} [secretActive]
 * @returns {HTMLElement}
 */
export function createWizardTrickStackEl(tricksWon, bid, secretActive = false) {
  const doc = globalThis.document;
  const won = Math.max(0, Number(tricksWon) || 0);
  const bNum = Number(bid);
  const hasBid = !secretActive && Number.isFinite(bNum) && bNum >= 0;

  let statusClass = 'wizard-trick-stack--neutral';
  if (hasBid) {
    if (won === bNum) statusClass = 'wizard-trick-stack--exact';
    else if (won > bNum) statusClass = 'wizard-trick-stack--over';
    else statusClass = 'wizard-trick-stack--under';
  }

  const wrap = doc.createElement('div');
  wrap.className = `wizard-trick-stack ${statusClass}`;
  const bidText = secretActive ? '?' : (hasBid ? String(bNum) : '-');
  wrap.setAttribute('aria-label', `Stiche ${won} von ${bidText}`);

  const pipsRow = doc.createElement('div');
  pipsRow.className = 'wizard-trick-pips';
  const visiblePips = Math.min(won, 6);
  for (let i = 0; i < visiblePips; i++) {
    const pip = doc.createElement('span');
    pip.className = 'wizard-trick-pip';
    pipsRow.appendChild(pip);
  }
  wrap.appendChild(pipsRow);

  const label = doc.createElement('span');
  label.className = 'wizard-trick-count';
  label.textContent = `${won}/${bidText}`;
  wrap.appendChild(label);

  return wrap;
}
