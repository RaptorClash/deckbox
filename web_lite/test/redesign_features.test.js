/**
 * Web-Lite Redesign Test Suite (WP5)
 * Covers:
 * - StateStore: rulesBook, pendingPenaltyDraws, activeSide, and anti-leak per-player visibleBacks
 * - CardRenderer: Flip! Dark colors/symbols/actions, large-hand density classes, renderMiniBack
 * - UI Helpers: modular rulebook modal population & Flip! full opponent backs grid
 *
 * Command: node --test web_lite/test/redesign_features.test.js
 */

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { setupGlobalDOM } from './mock_dom.js';

setupGlobalDOM();

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const { StateStore } = await import(pathToFileURL(path.resolve(__dirname, '../js/state_store.js')).href);
const { CardRenderer } = await import(pathToFileURL(path.resolve(__dirname, '../js/card_renderer.js')).href);

const uiHelpersPath = path.resolve(__dirname, '../js/ui_helpers.js');

describe('Web-Lite Redesign Features (WP5)', () => {
  describe('StateStore Flip! Backs, Penalty & Modular Rulebook', () => {
    it('1. Defaults rulesBook to null, pendingPenaltyDraws to 0, activeSide to light', () => {
      const store = new StateStore();
      const s = store.getState();

      assert.equal(s.rulesBook, null);
      assert.equal(s.pendingPenaltyDraws, 0);
      assert.equal(s.activeSide, 'light');
    });

    it('2. Stores non-empty rulesBook, pendingPenaltyDraws, activeSide and sanitizes visibleBacks', () => {
      const store = new StateStore();
      store.applyMessage({
        v: 1,
        type: 'PUBLIC_STATE_UPDATE',
        seq: 1,
        payload: {
          match_id: 'flip-match-1',
          status: 'in_progress',
          active_side: 'dark',
          pending_penalty_draws: 5,
          rules_book: {
            title: 'UNO',
            quickstart: ['Match color or symbol'],
            special_cards: [{ name: '+5', desc: 'Draw 5' }],
            modes: ['Flip!'],
            house_rules: ['Stacking']
          },
          turn_seat: 1,
          players: [
            {
              seat: 0,
              name: 'Alice',
              card_count: 2,
              called_uno: false,
              visible_backs: [
                { color: 'pink', value: 'draw_five', side: 'dark', id: 'secret-1', uid: 'u-1' },
                { color: 'teal', value: '7', side: 'dark', id: 'secret-2' }
              ],
              hand: [{ id: 'leak-hand' }]
            }
          ]
        }
      });

      const s = store.getState();
      assert.equal(s.activeSide, 'dark');
      assert.equal(s.pendingPenaltyDraws, 5);
      assert.equal(s.rulesBook?.title, 'UNO');
      assert.equal(s.players[0].visibleBacks.length, 2);
      assert.deepEqual(s.players[0].visibleBacks[0], { color: 'pink', value: 'draw_five', side: 'dark' });
      assert.equal(s.players[0].visibleBacks[0].id, undefined);
      assert.equal(s.players[0].visibleBacks[0].uid, undefined);
      assert.equal(s.players[0].hand, undefined);
    });

    it('3. Normalizes empty rules_book {} to null so empty rulebooks stay hidden', () => {
      const store = new StateStore();
      store.applyMessage({
        v: 1,
        type: 'PUBLIC_STATE_UPDATE',
        seq: 1,
        payload: {
          match_id: 'empty-rules-match',
          rules_book: {},
          players: []
        }
      });

      assert.equal(store.getState().rulesBook, null);
    });

    it('3b. Stores recentDiscards with synced placement metadata and falls back to topDiscard', () => {
      const store = new StateStore();
      assert.deepEqual(store.getState().recentDiscards, []);

      store.applyMessage({
        v: 1,
        type: 'PUBLIC_STATE_UPDATE',
        seq: 1,
        payload: {
          match_id: 'scatter-1',
          top_discard: { color: 'blue', value: '5', placement: { norm_x: 0.14, norm_y: -0.05, yaw_deg: 9.5 } },
          recent_discards: [
            { color: 'red', value: '5', placement: { norm_x: -0.08, norm_y: 0.04, yaw_deg: -6.0 } },
            { color: 'blue', value: '5', placement: { norm_x: 0.14, norm_y: -0.05, yaw_deg: 9.5 } }
          ],
          players: []
        }
      });

      const s = store.getState();
      assert.equal(s.recentDiscards.length, 2);
      assert.equal(s.recentDiscards[1].placement.norm_x, 0.14);
      assert.equal(s.recentDiscards[1].placement.yaw_deg, 9.5);
    });
  });

  describe('CardRenderer Flip! Dark Support, Mini-Backs & Large-Hand Scaling', () => {
    const renderer = new CardRenderer();

    it('4. Renders Flip! Dark colors with distinct colorblind symbols and new action labels', () => {
      const darkCards = [
        { id: 'd1', color: 'pink', value: 'draw_five' },
        { id: 'd2', color: 'teal', value: 'skip_everyone' },
        { id: 'd3', color: 'purple', value: 'discard_all' },
        { id: 'd4', color: 'orange', value: 'flip' },
        { id: 'd5', color: 'wild', value: 'draw_six' },
        { id: 'd6', color: 'wild', value: 'draw_ten' }
      ];

      const els = darkCards.map(c => renderer.renderCard(c));
      assert.equal(els[0].classList.contains('card--pink'), true);
      assert.equal(els[1].classList.contains('card--teal'), true);
      assert.equal(els[2].classList.contains('card--purple'), true);
      assert.equal(els[3].classList.contains('card--orange'), true);

      assert.equal(els[0].textContent.includes('+5'), true);
      assert.equal(els[1].textContent.includes('⏭'), true);
      assert.equal(els[2].textContent.includes('ALL'), true);
      assert.equal(els[3].textContent.includes('🔄'), true);
      assert.equal(els[4].textContent.includes('+6'), true);
      assert.equal(els[5].textContent.includes('+10'), true);
    });

    it('5. Applies hand--normal, hand--dense (>=10) and hand--massive (>=18) classes on large hands', () => {
      const doc = globalThis.document;
      const container = doc.createElement('div');

      const makeHand = (n) => Array.from({ length: n }, (_, i) => ({ id: `c-${i}`, color: 'red', value: String(i % 10) }));

      renderer.renderHand(makeHand(5), container);
      assert.equal(container.classList.contains('hand--normal'), true);
      assert.equal(container.classList.contains('hand--dense'), false);
      assert.equal(container.classList.contains('hand--massive'), false);

      renderer.renderHand(makeHand(14), container);
      assert.equal(container.classList.contains('hand--dense'), true);
      assert.equal(container.classList.contains('hand--normal'), false);
      assert.equal(container.classList.contains('hand--massive'), false);

      renderer.renderHand(makeHand(24), container);
      assert.equal(container.classList.contains('hand--massive'), true);
      assert.equal(container.classList.contains('hand--dense'), false);
      assert.equal(container.classList.contains('hand--normal'), false);
    });

    it('6. renderMiniBack creates Flip! mini-back element with ZERO data-card-id', () => {
      assert.equal(typeof renderer.renderMiniBack, 'function');
      const el = renderer.renderMiniBack({ color: 'pink', value: 'draw_five', side: 'dark', id: 'should-not-leak' });

      assert.equal(el.classList.contains('card--mini-back'), true);
      assert.equal(el.classList.contains('card--pink'), true);
      assert.equal(el.hasAttribute('data-card-id'), false);
      assert.equal(el.textContent.includes('+5'), true);
    });
  });

  describe('UI Helpers (Modular Rulebook & Full Flip! Backs Grid)', () => {
    it('7. ui_helpers.js exports renderRulesBookContent and renderFlipBacksGrid', async () => {
      assert.equal(fs.existsSync(uiHelpersPath), true, 'web_lite/js/ui_helpers.js must exist');
      const { renderRulesBookContent, renderFlipBacksGrid } = await import(pathToFileURL(uiHelpersPath).href);

      const doc = globalThis.document;
      const rulesBox = doc.createElement('div');

      assert.equal(renderRulesBookContent(rulesBox, null), false);
      assert.equal(rulesBox.children.length, 0);

      const populated = renderRulesBookContent(rulesBox, {
        title: 'UNO Flip!',
        quickstart: ['Match active side', 'Play Flip to switch'],
        special_cards: [{ name: '+5', desc: 'Target draws 5' }],
        modes: ['Flip! Light / Dark'],
        house_rules: ['7-0 Swap']
      });
      assert.equal(populated, true);
      assert.equal(rulesBox.textContent.includes('UNO Flip!'), true);
      assert.equal(rulesBox.textContent.includes('+5'), true);
      assert.equal(rulesBox.textContent.includes('7-0 Swap'), true);

      const gridBox = doc.createElement('div');
      const backs = Array.from({ length: 22 }, (_, i) => ({
        color: i % 2 === 0 ? 'pink' : 'teal',
        value: i % 5 === 0 ? 'draw_five' : String(i % 10),
        side: 'dark'
      }));
      const count = renderFlipBacksGrid(gridBox, backs, new CardRenderer());
      assert.equal(count, 22);
      assert.equal(gridBox.children.length, 22);
      assert.equal(gridBox.querySelectorAll('[data-card-id]').length, 0);
    });

    it('8. sortHand supports original, playable, and color modes cleanly', async () => {
      const { sortHand } = await import(pathToFileURL(uiHelpersPath).href);
      assert.equal(typeof sortHand, 'function');

      const hand = [
        { id: 'c1', color: 'yellow', value: '9' },
        { id: 'c2', color: 'blue', value: '2' },
        { id: 'c3', color: 'blue', value: 'skip' },
        { id: 'c4', color: 'wild', value: 'wild' }
      ];
      const playableSet = new Set(['c2', 'c4']);

      const orig = sortHand(hand, 'original', (c) => playableSet.has(c.id));
      assert.deepEqual(orig.map((c) => c.id), ['c1', 'c2', 'c3', 'c4']);

      const playFirst = sortHand(hand, 'playable', (c) => playableSet.has(c.id));
      assert.deepEqual(playFirst.slice(0, 2).map((c) => c.id), ['c2', 'c4']);

      const byColor = sortHand(hand, 'color', (c) => playableSet.has(c.id));
      assert.deepEqual(byColor.map((c) => c.id), ['c2', 'c3', 'c1', 'c4']);
    });

    it('9. buildWebSocketUrl resolves single-port host /ws and explicit ws fallback', async () => {
      const { buildWebSocketUrl } = await import(pathToFileURL(uiHelpersPath).href);
      assert.equal(typeof buildWebSocketUrl, 'function');

      assert.equal(
        buildWebSocketUrl({ protocol: 'https:', host: 'try.cloudflare.com', hostname: 'try.cloudflare.com', port: '' }, '', true),
        'wss://try.cloudflare.com/ws'
      );
      assert.equal(
        buildWebSocketUrl({ protocol: 'http:', host: '192.168.1.10:8080', hostname: '192.168.1.10', port: '8080' }, '', true),
        'ws://192.168.1.10:8080/ws'
      );
      assert.equal(
        buildWebSocketUrl({ protocol: 'http:', host: '192.168.1.10:8080', hostname: '192.168.1.10', port: '8080' }, '8081', false),
        'ws://192.168.1.10:8081/ws'
      );
    });

    it('10. web_lite index.html removes #role-selector and includes lobby screen & mobile controls', () => {
      const htmlPath = path.resolve(path.dirname(uiHelpersPath), '..', 'index.html');
      const html = fs.readFileSync(htmlPath, 'utf8');
      assert.equal(html.includes('id="role-selector"'), false, '#role-selector must be removed from game HUD');
      assert.equal(html.includes('id="lobby-screen"'), true, '#lobby-screen must exist');
      assert.equal(html.includes('id="mobile-reaction-bar"'), true, '#mobile-reaction-bar must exist');
      assert.equal(html.includes('id="btn-toggle-swipe"'), true, '#btn-toggle-swipe must exist');
    });
  });
});
