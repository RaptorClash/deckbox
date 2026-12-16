/**
 * CardRenderer — DOM card generator with colorblind geometric symbols
 * and anti-leak masked card protection.
 */

export const COLOR_SYMBOLS = {
  red: { name: 'Triangle', char: '▲', shape: 'triangle' },
  blue: { name: 'Diamond', char: '◆', shape: 'diamond' },
  green: { name: 'Circle', char: '●', shape: 'circle' },
  yellow: { name: 'Star', char: '★', shape: 'star' },
  pink: { name: 'Triangle', char: '▲', shape: 'triangle' },
  teal: { name: 'Diamond', char: '◆', shape: 'diamond' },
  purple: { name: 'Circle', char: '●', shape: 'circle' },
  orange: { name: 'Star', char: '★', shape: 'star' },
  wild: { name: 'Wild', char: '✱', shape: 'wild' }
};

export const WIZARD_SKIN_IDS = ['wizard_parchment', 'wizard_arcane', 'wizard_royal'];

export const WIZARD_SUIT_GLYPHS = {
  red: '🔥',
  blue: '💧',
  green: '🌿',
  yellow: '⚡',
  wild: '✦'
};

export const WIZARD_SUIT_SVGS = {
  red: '<svg class="card__wizard-svg" viewBox="0 0 64 64" aria-hidden="true"><path d="M32 4C40 16 52 25 52 40C52 52 43 60 32 60C21 60 12 52 12 40C12 28 20 18 26 14C25 22 29 26 31 28C29 19 30 11 32 4Z" fill="#ef4444" stroke="#7f1d1d" stroke-width="2.5"/><path d="M33 20C38 28 43 34 43 42C43 50 38 55 32 55C26 55 21 50 21 42C21 35 26 29 30 26C30 30 32 33 34 34C33 28 33 24 33 20Z" fill="#fca5a5"/><ellipse cx="32" cy="45" rx="5" ry="7" fill="#fef08a"/></svg>',
  blue: '<svg class="card__wizard-svg" viewBox="0 0 64 64" aria-hidden="true"><path d="M32 5C40 19 52 31 52 43C52 53 43 60 32 60C21 60 12 53 12 43C12 31 24 19 32 5Z" fill="#2563eb" stroke="#1e3a8a" stroke-width="2.5"/><path d="M32 9C26 21 17 32 17 42C17 50 23 56 31 57Z" fill="#60a5fa" opacity="0.6"/><ellipse cx="26" cy="39" rx="3.5" ry="7" transform="rotate(-18 26 39)" fill="#e0f2fe"/></svg>',
  green: '<svg class="card__wizard-svg" viewBox="0 0 64 64" aria-hidden="true"><path d="M32 6C46 15 53 28 51 42C49 54 40 59 32 60C24 59 15 54 13 42C11 28 18 15 32 6Z" fill="#16a34a" stroke="#14532d" stroke-width="2.5"/><path d="M32 10L32 60M32 25L42 18M32 33L21 26M32 41L43 34" stroke="#fde047" stroke-width="2.5" stroke-linecap="round" fill="none"/></svg>',
  yellow: '<svg class="card__wizard-svg" viewBox="0 0 64 64" aria-hidden="true"><polygon points="36,5 18,34 31,34 25,59 47,29 34,29" fill="#f59e0b" stroke="#78350f" stroke-width="2.5" stroke-linejoin="round"/><polygon points="34,13 24,31 34,31 30,50 41,31 32,31" fill="#fef08a"/></svg>',
  wild: '<svg class="card__wizard-svg" viewBox="0 0 64 64" aria-hidden="true"><polygon points="32,6 38,24 56,32 38,40 32,58 26,40 8,32 26,24" fill="#a855f7" stroke="#fde047" stroke-width="2.5" stroke-linejoin="round"/></svg>'
};

export const WIZARD_CHARACTER_SVGS = {
  wizard: '<svg class="card__wizard-svg card__wizard-svg--hero" viewBox="0 0 64 64" aria-hidden="true"><circle cx="32" cy="32" r="27" fill="#311068" stroke="#facc15" stroke-width="2.5"/><path d="M35 8L18 38L48 38Z" fill="#7c3aed" stroke="#fde047" stroke-width="2" stroke-linejoin="round"/><ellipse cx="32" cy="39" rx="22" ry="5" fill="#4c1d95" stroke="#fde047" stroke-width="2"/><circle cx="17" cy="40" r="5" fill="#38bdf8" stroke="#e0f2fe" stroke-width="1.5"/><line x1="12" y1="56" x2="17" y2="43" stroke="#facc15" stroke-width="2.5" stroke-linecap="round"/><circle cx="34" cy="23" r="2.2" fill="#fef08a"/></svg>',
  jester: '<svg class="card__wizard-svg card__wizard-svg--hero" viewBox="0 0 64 64" aria-hidden="true"><polygon points="32,6 56,32 32,58 8,32" fill="#0f172a" stroke="#facc15" stroke-width="2.5" stroke-linejoin="round"/><path d="M32 28Q24 14 14 19Q21 25 24 34Z" fill="#0ea5e9" stroke="#facc15" stroke-width="1.8"/><path d="M32 28Q40 14 50 19Q43 25 40 34Z" fill="#ef4444" stroke="#facc15" stroke-width="1.8"/><rect x="20" y="33" width="24" height="5" rx="2.5" fill="#facc15"/><circle cx="14" cy="19" r="3.2" fill="#fde047"/><circle cx="50" cy="19" r="3.2" fill="#fde047"/></svg>'
};

export const VALUE_LABELS = {
  '0': '0', '1': '1', '2': '2', '3': '3', '4': '4',
  '5': '5', '6': '6', '7': '7', '8': '8', '9': '9',
  '10': '10', '11': '11', '12': '12', '13': '13',
  'wizard': '🧙',
  'jester': '🃏',
  'skip': '⊘',
  'skip_everyone': '⏭',
  'reverse': '⇄',
  'draw_two': '+2',
  'draw_five': '+5',
  'draw_six': '+6',
  'draw_ten': '+10',
  'discard_all': 'ALL',
  'flip': '🔄',
  'wild': 'W',
  'wild_draw_four': '+4'
};

export class CardRenderer {
  constructor(options = {}) {
    this.options = {
      enableColorblindSymbols: true,
      cardBackAsset: 'assets/card_back.svg',
      ...options
    };
  }

  renderCard(card, renderOptions = {}) {
    const doc = globalThis.document;
    const cardEl = doc.createElement('div');
    cardEl.classList.add('card');

    // Handle null or invalid card object
    if (!card || typeof card !== 'object') {
      cardEl.classList.add('card--unknown');
      cardEl.textContent = '?';
      return cardEl;
    }

    const rawSkin = String(renderOptions.cardSkin || '').trim().toLowerCase();
    const isWizardDeck = renderOptions.gameId === 'wizard' || WIZARD_SKIN_IDS.includes(rawSkin);
    const wizardSkin = isWizardDeck
      ? (WIZARD_SKIN_IDS.includes(rawSkin) ? rawSkin : 'wizard_parchment')
      : '';

    // Masked opponent card handling (strict anti-leak)
    if (card.masked === true || card.masked === 'true' || card.masked === 1) {
      cardEl.classList.add('card--masked', 'card--back');
      if (isWizardDeck) {
        cardEl.classList.add('card--wizard-deck', `card--skin-${wizardSkin}`);
      }
      if (card.blind_own === true) {
        cardEl.classList.add('card--blind-own');
        if (card.id) cardEl.setAttribute('data-card-id', String(card.id));
        const blindPlayable = Boolean(card.playable || renderOptions.isPlayable);
        if (blindPlayable) {
          cardEl.classList.add('card--playable');
          cardEl.setAttribute('role', 'button');
          cardEl.setAttribute('tabindex', '0');
          cardEl.setAttribute('aria-disabled', 'false');
          if (typeof renderOptions.onClick === 'function') {
            cardEl.addEventListener('click', (e) => renderOptions.onClick(card, e));
          }
        }
      } else {
        cardEl.setAttribute('role', 'img');
      }
      cardEl.setAttribute('aria-label', 'Card (Face Down)');

      const backLogo = doc.createElement('div');
      backLogo.classList.add('card__back-logo');
      backLogo.textContent = card.blind_own === true ? '?' : (isWizardDeck ? '✦' : 'DeckBox');
      cardEl.appendChild(backLogo);

      // NEVER attach color or value attributes to masked cards
      return cardEl;
    }

    const color = String(card.color || 'wild').toLowerCase();
    const rawChosen = String(card.chosen_color || renderOptions.chosenColor || '').toLowerCase();
    const chosenColor = (color === 'wild' && rawChosen && rawChosen !== 'wild' && COLOR_SYMBOLS[rawChosen]) ? rawChosen : '';
    const rawValue = String(card.value ?? 'unknown');
    // Sanitize value to prevent HTML injection
    const sanitizedValue = rawValue.replace(/[<>"'&]/g, '');
    const displayLabel = VALUE_LABELS[sanitizedValue] || sanitizedValue;
    const symbolInfo = COLOR_SYMBOLS[chosenColor || color] || COLOR_SYMBOLS.wild;

    // Visual classes
    cardEl.classList.add(`card--${color}`);
    if (isWizardDeck) {
      cardEl.classList.add('card--wizard-deck', `card--skin-${wizardSkin}`);
    }
    if (chosenColor) {
      cardEl.classList.add('card--wild-chosen', `card--chosen-${chosenColor}`);
      cardEl.setAttribute('data-chosen-color', chosenColor);
    }
    cardEl.classList.add(`card--val-${sanitizedValue}`);
    if (sanitizedValue === 'wizard') cardEl.classList.add('card--wizard');
    if (sanitizedValue === 'jester') cardEl.classList.add('card--jester');
    if (renderOptions.isWinning) {
      cardEl.classList.add('card--winning');
      const crown = doc.createElement('span');
      crown.classList.add('card__winning-crown');
      crown.setAttribute('aria-label', 'Leading card');
      crown.textContent = '👑';
      cardEl.appendChild(crown);
    }

    // Data attributes
    if (card.id) {
      cardEl.setAttribute('data-card-id', String(card.id));
    }
    cardEl.setAttribute('data-color', color);
    cardEl.setAttribute('data-value', sanitizedValue);

    // Playable / Disabled states
    const isPlayable = Boolean(card.playable || renderOptions.isPlayable);
    if (isPlayable) {
      cardEl.classList.add('card--playable');
      cardEl.setAttribute('role', 'button');
      cardEl.setAttribute('tabindex', '0');
      cardEl.setAttribute('aria-disabled', 'false');

      if (typeof renderOptions.onClick === 'function') {
        cardEl.addEventListener('click', (e) => {
          renderOptions.onClick(card, e);
        });
      }
    } else {
      cardEl.classList.add('card--disabled');
      cardEl.setAttribute('role', 'img');
      cardEl.setAttribute('tabindex', '-1');
      cardEl.setAttribute('aria-disabled', 'true');
    }

    // Accessibility label with colorblind geometric symbol name
    const colorCap = color.charAt(0).toUpperCase() + color.slice(1);
    const ariaText = color === 'wild'
      ? `${sanitizedValue === 'wild_draw_four' ? 'Wild Draw Four' : 'Wild'}`
      : `${colorCap} ${sanitizedValue} (${symbolInfo.name})`;
    cardEl.setAttribute('aria-label', ariaText);

    // Corner badges with geometric symbol
    const suitKey = chosenColor || color;
    const suitGlyph = isWizardDeck ? (WIZARD_SUIT_GLYPHS[suitKey] || '✦') : '';
    const suitSvg = isWizardDeck ? (WIZARD_SUIT_SVGS[suitKey] || WIZARD_SUIT_SVGS.wild) : '';
    const heroSvg = isWizardDeck ? (WIZARD_CHARACTER_SVGS[sanitizedValue] || suitSvg) : '';
    const cornerTop = this._createCornerBadge(displayLabel, symbolInfo, 'top-left', suitGlyph, suitSvg);
    const centerDisplay = this._createCenterDisplay(displayLabel, symbolInfo, color, suitGlyph, heroSvg);
    const cornerBottom = this._createCornerBadge(displayLabel, symbolInfo, 'bottom-right', suitGlyph, suitSvg);

    cardEl.appendChild(cornerTop);
    cardEl.appendChild(centerDisplay);
    cardEl.appendChild(cornerBottom);

    return cardEl;
  }

  _createCornerBadge(label, symbolInfo, position, suitGlyph = '', suitSvg = '') {
    const doc = globalThis.document;
    const badge = doc.createElement('div');
    badge.classList.add('card__badge', `card__badge--${position}`);

    const valSpan = doc.createElement('span');
    valSpan.classList.add('card__val');
    valSpan.textContent = label;
    badge.appendChild(valSpan);

    if (suitSvg) {
      const wizSym = doc.createElement('span');
      wizSym.classList.add('card__wizard-suit');
      wizSym.setAttribute('aria-hidden', 'true');
      wizSym.innerHTML = suitSvg;
      badge.appendChild(wizSym);
    } else if (suitGlyph) {
      const wizSym = doc.createElement('span');
      wizSym.classList.add('card__wizard-suit');
      wizSym.setAttribute('aria-hidden', 'true');
      wizSym.textContent = suitGlyph;
      badge.appendChild(wizSym);
    }

    if (this.options.enableColorblindSymbols) {
      const symSpan = doc.createElement('span');
      symSpan.classList.add('card__symbol', `symbol-${symbolInfo.shape}`);
      symSpan.setAttribute('aria-hidden', 'true');
      symSpan.textContent = symbolInfo.char;
      badge.appendChild(symSpan);
    }

    return badge;
  }

  _createCenterDisplay(label, symbolInfo, color, suitGlyph = '', heroSvg = '') {
    const doc = globalThis.document;
    const center = doc.createElement('div');
    center.classList.add('card__center');

    if (heroSvg) {
      const wizCrest = doc.createElement('span');
      wizCrest.classList.add('card__wizard-crest');
      wizCrest.setAttribute('aria-hidden', 'true');
      wizCrest.innerHTML = heroSvg;
      center.appendChild(wizCrest);
    } else if (suitGlyph) {
      const wizCrest = doc.createElement('span');
      wizCrest.classList.add('card__wizard-crest');
      wizCrest.setAttribute('aria-hidden', 'true');
      wizCrest.textContent = suitGlyph;
      center.appendChild(wizCrest);
    }

    const mainVal = doc.createElement('span');
    mainVal.classList.add('card__main-val');
    mainVal.textContent = label;
    center.appendChild(mainVal);

    if (this.options.enableColorblindSymbols) {
      const symBig = doc.createElement('span');
      symBig.classList.add('card__center-symbol', `symbol-${symbolInfo.shape}`);
      symBig.setAttribute('aria-hidden', 'true');
      symBig.textContent = symbolInfo.char;
      center.appendChild(symBig);
    }

    return center;
  }

  renderHand(cards, container, options = {}) {
    if (!container) return;
    container.replaceChildren();

    container.classList.remove('hand--empty', 'hand--normal', 'hand--dense', 'hand--massive');
    if (!Array.isArray(cards) || cards.length === 0) {
      container.classList.add('hand--empty');
      return;
    }

    if (cards.length >= 18) {
      container.classList.add('hand--massive');
    } else if (cards.length >= 10) {
      container.classList.add('hand--dense');
    } else {
      container.classList.add('hand--normal');
    }

    for (const card of cards) {
      const cardEl = this.renderCard(card, options);
      container.appendChild(cardEl);
    }
  }

  renderMiniBack(back) {
    const doc = globalThis.document;
    const el = doc.createElement('div');
    const color = String(back?.color || 'wild').toLowerCase();
    const rawValue = String(back?.value ?? '?').replace(/[<>"'&]/g, '');
    const displayLabel = VALUE_LABELS[rawValue] || rawValue;
    const symbolInfo = COLOR_SYMBOLS[color] || COLOR_SYMBOLS.wild;

    el.classList.add('card--mini-back', `card--${color}`);
    el.setAttribute('aria-label', `${color} ${displayLabel}`.trim());

    const valSpan = doc.createElement('span');
    valSpan.classList.add('mini-back__val');
    valSpan.textContent = displayLabel;
    el.appendChild(valSpan);

    const symSpan = doc.createElement('span');
    symSpan.classList.add('mini-back__sym', `symbol-${symbolInfo.shape}`);
    symSpan.setAttribute('aria-hidden', 'true');
    symSpan.textContent = symbolInfo.char;
    el.appendChild(symSpan);

    return el;
  }

  renderDeck(count, container, renderOptions = {}) {
    if (!container) return;
    container.replaceChildren();

    const doc = globalThis.document;
    const deckEl = doc.createElement('div');
    deckEl.classList.add('deck-stack');

    const rawSkin = String(renderOptions.cardSkin || '').trim().toLowerCase();
    const isWizardDeck = renderOptions.gameId === 'wizard' || WIZARD_SKIN_IDS.includes(rawSkin);
    const wizardSkin = isWizardDeck
      ? (WIZARD_SKIN_IDS.includes(rawSkin) ? rawSkin : 'wizard_parchment')
      : '';

    if (count <= 0) {
      deckEl.classList.add('deck-stack--depleted');
      deckEl.setAttribute('aria-label', 'Draw Pile (Empty)');
      const label = doc.createElement('span');
      label.textContent = 'Empty';
      deckEl.appendChild(label);
    } else {
      deckEl.setAttribute('aria-label', `Draw Pile (${count} cards)`);
      const back = doc.createElement('div');
      back.classList.add('card', 'card--back');
      if (isWizardDeck) {
        back.classList.add('card--wizard-deck', `card--skin-${wizardSkin}`);
      }
      back.textContent = isWizardDeck ? '✦' : 'DeckBox';
      deckEl.appendChild(back);

      const countBadge = doc.createElement('span');
      countBadge.classList.add('deck-stack__count');
      countBadge.textContent = String(count);
      deckEl.appendChild(countBadge);
    }

    container.appendChild(deckEl);
  }
}

export default CardRenderer;
