/**
 * ui_helpers.js — Pure DOM rendering, i18n, theme & feedback helpers for DeckBox Web-Lite
 */

export const SUPPORTED_LOCALES = [
  'de', 'en', 'es', 'fr', 'it', 'ja', 'ko', 'nl', 'pl', 'pt', 'ru', 'zh-Hans', 'zh-Hant'
];

export const SUPPORTED_THEMES = ['warm_slate', 'daylight', 'midnight', 'emerald_felt'];

const SWIPE_HINT_STORAGE_KEY = 'deckbox_swipe_hint_dismissed';

export function resolveLocale({ override = '', hostLang = '', navLang = '' } = {}) {
  const pick = (raw) => {
    if (!raw || typeof raw !== 'string') return '';
    const clean = raw.trim();
    if (!clean || clean.toLowerCase() === 'auto') return '';
    if (SUPPORTED_LOCALES.includes(clean)) return clean;
    const lower = clean.toLowerCase();
    if (lower.startsWith('zh-hant') || lower.startsWith('zh-tw') || lower.startsWith('zh-hk')) return 'zh-Hant';
    if (lower.startsWith('zh')) return 'zh-Hans';
    const base = lower.split(/[-_]/)[0];
    if (SUPPORTED_LOCALES.includes(base)) return base;
    return '';
  };
  return pick(override) || pick(hostLang) || pick(navLang) || 'en';
}

function lookupKey(dict, key) {
  if (!dict || typeof dict !== 'object' || !key) return undefined;
  if (Object.prototype.hasOwnProperty.call(dict, key) && typeof dict[key] === 'string') {
    return dict[key];
  }
  const parts = String(key).split('.');
  let cur = dict;
  for (const p of parts) {
    if (cur && typeof cur === 'object' && Object.prototype.hasOwnProperty.call(cur, p)) {
      cur = cur[p];
    } else {
      return undefined;
    }
  }
  return typeof cur === 'string' ? cur : undefined;
}

export function createI18n(initialBundles = {}) {
  const bundles = { ...initialBundles };
  let locale = 'en';

  const setLocale = (next) => {
    locale = SUPPORTED_LOCALES.includes(next) ? next : resolveLocale({ navLang: next });
    return locale;
  };
  const getLocale = () => locale;
  const setBundle = (lang, dict) => {
    if (lang && dict && typeof dict === 'object') {
      bundles[lang] = dict;
    }
  };
  const t = (key, params = {}) => {
    let raw = lookupKey(bundles[locale], key);
    if (raw === undefined) raw = lookupKey(bundles.en, key);
    if (raw === undefined) raw = lookupKey(bundles.de, key);
    if (raw === undefined) return String(key);
    return String(raw).replace(/\{(\w+)\}/g, (_m, k) => (params[k] !== undefined ? String(params[k]) : `{${k}}`));
  };
  return { setLocale, getLocale, setBundle, t };
}

export function applyI18nToDom(root, tFn) {
  if (!root || typeof tFn !== 'function' || typeof root.querySelectorAll !== 'function') return;
  const textEls = root.querySelectorAll('[data-i18n]');
  for (const el of textEls) {
    const key = el.getAttribute('data-i18n');
    if (key) el.textContent = tFn(key);
  }
  const phEls = root.querySelectorAll('[data-i18n-placeholder]');
  for (const el of phEls) {
    const key = el.getAttribute('data-i18n-placeholder');
    if (key) el.setAttribute('placeholder', tFn(key));
  }
}

export function normalizeThemeId(themeId) {
  const clean = typeof themeId === 'string' ? themeId.trim().toLowerCase() : '';
  return SUPPORTED_THEMES.includes(clean) ? clean : 'warm_slate';
}

export function applyTheme(themeId, rootEl) {
  const norm = normalizeThemeId(themeId);
  if (rootEl && typeof rootEl.setAttribute === 'function') {
    rootEl.setAttribute('data-theme', norm);
  }
  return norm;
}

export function shouldShowSwipeHint(storage) {
  try {
    if (!storage || typeof storage.getItem !== 'function') return true;
    return storage.getItem(SWIPE_HINT_STORAGE_KEY) !== '1';
  } catch (_) {
    return true;
  }
}

export function dismissSwipeHint(storage) {
  try {
    if (storage && typeof storage.setItem === 'function') {
      storage.setItem(SWIPE_HINT_STORAGE_KEY, '1');
    }
  } catch (_) {}
}

export function playTurnPing({ enabled = false, AudioCtx = null } = {}) {
  if (!enabled || typeof AudioCtx !== 'function') return false;
  try {
    const ctx = new AudioCtx();
    if (typeof ctx.resume === 'function' && ctx.state === 'suspended') {
      ctx.resume().catch(() => {});
    }
    const now = Number(ctx.currentTime || 0);
    const notes = [587.33, 880.0]; // D5 -> A5 subtle chime
    notes.forEach((freq, idx) => {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, now + idx * 0.09);
      gain.gain.setValueAtTime(0.08, now + idx * 0.09);
      gain.gain.exponentialRampToValueAtTime(0.001, now + idx * 0.09 + 0.16);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now + idx * 0.09);
      osc.stop(now + idx * 0.09 + 0.18);
    });
    return true;
  } catch (_) {
    return false;
  }
}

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
export function renderLobbyScreen(refs, lobbyState, localClientId = '', tFn = null) {
  if (!refs || !lobbyState) return;
  const { gameEl, deckEl, modeEl, rulesEl, rosterEl, resultsEl, resultsCardEl, phaseBadgeEl, podiumEl, highlightsEl, rematchStatusEl } = refs;
  const doc = globalThis.document;
  if (!doc) return;
  const tr = typeof tFn === 'function' ? tFn : (k, _p) => k;

  if (phaseBadgeEl) {
    phaseBadgeEl.textContent = lobbyState.phase === 'round_over'
      ? (tr('web_lite.lobby_phase_over') !== 'web_lite.lobby_phase_over' ? tr('web_lite.lobby_phase_over') : 'Rundenende • Lobby')
      : (tr('web_lite.lobby_phase_wait') !== 'web_lite.lobby_phase_wait' ? tr('web_lite.lobby_phase_wait') : 'Warteraum • Lobby');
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
    const summary = lobbyState.roundSummary && typeof lobbyState.roundSummary === 'object' ? lobbyState.roundSummary : null;
    const summaryStandings = summary && Array.isArray(summary.standings) ? summary.standings : [];
    const results = Array.isArray(lobbyState.roundResults) ? lobbyState.roundResults : [];
    const showResults = lobbyState.phase === 'round_over' && (summaryStandings.length > 0 || results.length > 0);
    resultsCardEl.hidden = !showResults;
    clearElement(resultsEl);
    if (podiumEl) clearElement(podiumEl);
    if (highlightsEl) clearElement(highlightsEl);
    if (rematchStatusEl) rematchStatusEl.textContent = '';

    if (showResults) {
      if (summaryStandings.length > 0) {
        if (podiumEl) {
          const topThree = summaryStandings.slice(0, 3);
          const ordered = topThree.length >= 3 ? [topThree[1], topThree[0], topThree[2]] : topThree;
          for (const entry of ordered) {
            const rank = Number(entry.rank || 1);
            const pod = doc.createElement('div');
            pod.className = `podium-step podium-step--r${rank}`;
            const medal = doc.createElement('span');
            medal.className = 'podium-step__medal';
            medal.textContent = rank === 1 ? '🥇' : (rank === 2 ? '🥈' : '🥉');
            const nameEl = doc.createElement('strong');
            nameEl.className = 'podium-step__name';
            nameEl.textContent = String(entry.name || '');
            const ptsEl = doc.createElement('span');
            ptsEl.className = 'podium-step__pts';
            ptsEl.textContent = `+${Number(entry.round_points || 0)}`;
            pod.appendChild(medal);
            pod.appendChild(nameEl);
            pod.appendChild(ptsEl);
            podiumEl.appendChild(pod);
          }
        }
        if (highlightsEl && Array.isArray(summary.highlights)) {
          for (const hl of summary.highlights) {
            const chip = doc.createElement('span');
            chip.className = 'lobby-rule-chip';
            chip.textContent = `${hl.icon || '✨'} ${hl.title || ''}: ${hl.player_name || ''} (${hl.detail || ''})`;
            highlightsEl.appendChild(chip);
          }
        }
        for (const entry of summaryStandings) {
          const row = doc.createElement('div');
          row.className = 'lobby-result-row';
          if (Number(entry.rank) === 1 || entry.is_winner) row.classList.add('lobby-result-row--winner');
          const nameSpan = doc.createElement('strong');
          nameSpan.textContent = `#${Number(entry.rank || 1)} ${entry.name || ''}`;
          const scoreSpan = doc.createElement('span');
          scoreSpan.textContent = `${Number(entry.remaining_cards || 0)} 🃏 · 🏆 ${Number(entry.series_wins || 0)} (${Number(entry.series_points || 0)} Pkt)`;
          row.appendChild(nameSpan);
          row.appendChild(scoreSpan);
          resultsEl.appendChild(row);
        }
        if (rematchStatusEl && summary.rematch_status) {
          const rc = Number(summary.rematch_status.ready_count || 0);
          const tc = Number(summary.rematch_status.total_count || 0);
          rematchStatusEl.textContent = `${rc} / ${tc}`;
        }
      } else {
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
