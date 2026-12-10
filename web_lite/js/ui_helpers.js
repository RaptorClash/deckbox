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
