import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { setupGlobalDOM } from './mock_dom.js';

setupGlobalDOM();

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const WEB_DIR = path.resolve(__dirname, '..');
const helpers = await import(pathToFileURL(path.join(WEB_DIR, 'js/ui_helpers.js')).href);
const { ActionDispatcher } = await import(pathToFileURL(path.join(WEB_DIR, 'js/action_dispatcher.js')).href);

describe('Web-Lite Parity: 13-Language i18n, 4-Theme Sync, Popover, Podium & Turn Ping', () => {
  it('1. resolves locale priority: local override > host locale > navigator.language > en', () => {
    assert.equal(typeof helpers.resolveLocale, 'function');
    assert.equal(helpers.resolveLocale({ override: 'fr', hostLang: 'de', navLang: 'es-ES' }), 'fr');
    assert.equal(helpers.resolveLocale({ override: 'auto', hostLang: 'ja', navLang: 'de-DE' }), 'ja');
    assert.equal(helpers.resolveLocale({ override: '', hostLang: '', navLang: 'zh-TW' }), 'zh-Hant');
    assert.equal(helpers.resolveLocale({ override: '', hostLang: '', navLang: 'zh-CN' }), 'zh-Hans');
    assert.equal(helpers.resolveLocale({ override: '', hostLang: '', navLang: 'xx-YY' }), 'en');
  });

  it('2. translates strings with parameter interpolation and fallback chain', () => {
    assert.equal(typeof helpers.createI18n, 'function');
    const i18n = helpers.createI18n({
      en: { web_lite: { turn_player: '{player} is up!', ping_label: 'Turn Ping' } },
      de: { web_lite: { turn_player: '{player} ist am Zug' } }
    });
    i18n.setLocale('de');
    assert.equal(i18n.t('web_lite.turn_player', { player: 'Mia' }), 'Mia ist am Zug');
    assert.equal(i18n.t('web_lite.ping_label'), 'Turn Ping', 'Falls back to English when missing in active locale');
    assert.equal(i18n.t('missing.unknown.key'), 'missing.unknown.key');
  });

  it('3. syncs all 4 DeckBox themes cleanly and respects localStorage override', () => {
    assert.equal(typeof helpers.normalizeThemeId, 'function');
    assert.equal(typeof helpers.applyTheme, 'function');
    for (const id of ['warm_slate', 'daylight', 'midnight', 'emerald_felt']) {
      assert.equal(helpers.normalizeThemeId(id), id);
    }
    assert.equal(helpers.normalizeThemeId('invalid_theme'), 'warm_slate');

    const root = globalThis.document.createElement('div');
    helpers.applyTheme('emerald_felt', root);
    assert.equal(root.getAttribute('data-theme'), 'emerald_felt');

    const styleCss = fs.readFileSync(path.join(WEB_DIR, 'css/style.css'), 'utf8');
    for (const id of ['warm_slate', 'daylight', 'midnight', 'emerald_felt']) {
      assert.match(styleCss, new RegExp(`\\[data-theme=["']${id}["']\\]`), `style.css must style [data-theme="${id}"]`);
    }
  });

  it('4. cleans header into #settings-popover while preserving #btn-toggle-swipe & #btn-toggle-vibrate and full data-i18n', () => {
    const html = fs.readFileSync(path.join(WEB_DIR, 'index.html'), 'utf8');
    assert.match(html, /id="btn-settings-popover"/);
    assert.match(html, /id="settings-popover"/);
    assert.match(html, /id="select-language"/);
    assert.match(html, /id="select-theme"/);
    assert.match(html, /id="btn-toggle-swipe"/);
    assert.match(html, /id="btn-toggle-vibrate"/);
    assert.match(html, /id="btn-toggle-ping"/);
    assert.match(html, /id="btn-toggle-colorblind"/);
    assert.match(html, /id="swipe-onboarding-hint"/);
    assert.match(html, /id="btn-rematch-ready"/);
    assert.match(html, /data-i18n=/);
    // Ensure old hardcoded German/English mix in header/picker is replaced by data-i18n
    assert.doesNotMatch(html, />Swipe: An</);
    assert.doesNotMatch(html, />▲ Red</);
  });

  it('5. renders Podium, Highlights, Series Standings & dispatches ACTION_REMATCH_READY', () => {
    const doc = globalThis.document;
    const refs = {
      phaseBadgeEl: doc.createElement('span'),
      gameEl: doc.createElement('h2'),
      deckEl: doc.createElement('strong'),
      modeEl: doc.createElement('strong'),
      rulesEl: doc.createElement('div'),
      rosterEl: doc.createElement('div'),
      resultsEl: doc.createElement('div'),
      resultsCardEl: doc.createElement('div'),
      podiumEl: doc.createElement('div'),
      highlightsEl: doc.createElement('div'),
      rematchStatusEl: doc.createElement('div')
    };

    helpers.renderLobbyScreen(refs, {
      phase: 'round_over',
      gameName: 'Alle Ablegen!',
      deckName: 'Standard 108',
      mode: 'lan_host',
      rulesSummary: ['+2 Stapeln'],
      roster: [{ client_id: 'ws_1', name: 'Lukas', role: 'player' }],
      roundSummary: {
        standings: [
          { rank: 1, player_id: 'ws_1', name: 'Lukas', remaining_cards: 0, round_points: 90, series_wins: 2, series_points: 180 },
          { rank: 2, player_id: 'p0', name: 'Host', remaining_cards: 3, round_points: 0, series_wins: 1, series_points: 50 }
        ],
        highlights: [{ icon: '⚡', title: 'Blitz-Zug', player_name: 'Lukas', detail: '1.2s' }],
        rematch_status: { ready_count: 1, total_count: 2 }
      }
    }, 'ws_1');

    assert.equal(refs.resultsCardEl.hidden, false);
    assert.equal(refs.podiumEl.children.length, 2);
    assert.match(refs.highlightsEl.textContent, /Lukas/);
    assert.match(refs.resultsEl.textContent, /180/);
    assert.match(refs.rematchStatusEl.textContent, /1\s*\/\s*2/);

    const sent = [];
    const dispatcher = new ActionDispatcher({
      transport: { send: (msg) => sent.push(msg) },
      playerId: 'ws_1',
      getState: () => ({})
    });
    const res = dispatcher.dispatchRematchReady(true);
    assert.equal(res.success, true);
    assert.equal(sent[0].type, 'ACTION_REMATCH_READY');
    assert.equal(sent[0].payload.ready, true);
  });

  it('6. handles one-time swipe onboarding hint and safe WebAudio turn ping', () => {
    assert.equal(typeof helpers.shouldShowSwipeHint, 'function');
    assert.equal(typeof helpers.dismissSwipeHint, 'function');
    assert.equal(typeof helpers.playTurnPing, 'function');

    const mem = new Map();
    const storage = {
      getItem: (k) => (mem.has(k) ? mem.get(k) : null),
      setItem: (k, v) => mem.set(k, String(v))
    };
    assert.equal(helpers.shouldShowSwipeHint(storage), true);
    helpers.dismissSwipeHint(storage);
    assert.equal(helpers.shouldShowSwipeHint(storage), false);

    // Silent when disabled or missing AudioContext
    assert.equal(helpers.playTurnPing({ enabled: false, AudioCtx: null }), false);
    assert.equal(helpers.playTurnPing({ enabled: true, AudioCtx: null }), false);

    let oscCount = 0;
    class FakeAudioCtx {
      constructor() { this.currentTime = 0; this.destination = {}; }
      createOscillator() {
        oscCount++;
        return { type: 'sine', frequency: { setValueAtTime() {} }, connect() {}, start() {}, stop() {} };
      }
      createGain() {
        return { gain: { setValueAtTime() {}, exponentialRampToValueAtTime() {} }, connect() {} };
      }
    }
    assert.equal(helpers.playTurnPing({ enabled: true, AudioCtx: FakeAudioCtx }), true);
    assert.equal(oscCount, 2, 'Turn ping must play a subtle 2-tone chime');
  });
});
