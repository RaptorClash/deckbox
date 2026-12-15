/**
 * Gameplay Polish & UX Test Suite for Web-Lite
 * Verifies:
 * - Playable cards strictly disabled when !isMyTurn
 * - Draw & LETZTE! buttons disabled when !isMyTurn
 * - Penalty draw text only displayed when player themselves must draw (isMyTurn && pendingPenaltyDraws > 0)
 * - Full-screen drag portal, staggered draw animation, big skip overlay, +4 challenge reveal, large-hand grid, cannot-play hint
 *
 * Command: node --test web_lite/test/gameplay_ux_polish.test.js
 */

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { setupGlobalDOM } from './mock_dom.js';

setupGlobalDOM();

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const stateStoreMod = await import(pathToFileURL(path.resolve(__dirname, '../js/state_store.js')).href);
const roleCtrlMod = await import(pathToFileURL(path.resolve(__dirname, '../js/role_controller.js')).href);

const StateStore = stateStoreMod.StateStore || stateStoreMod.default;
const RoleController = roleCtrlMod.RoleController || roleCtrlMod.default;

describe('Web-Lite Gameplay Polish & UX Contracts', () => {
  it('1. Marks all own cards as NOT playable when it is not my turn (even if color/value matches)', () => {
    const store = new StateStore();
    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 1,
      payload: {
        match_id: 'm-turn-gate',
        status: 'in_progress',
        my_player_id: 'p0',
        my_seat: 0,
        turn_seat: 1,
        top_discard: { id: 'top-r5', color: 'red', value: '5' },
        my_hand: [
          { id: 'c1', color: 'red', value: '7', playable: true },
          { id: 'c2', color: 'wild', value: 'wild', playable: true }
        ],
        players: [
          { seat: 0, name: 'Ich', card_count: 2 },
          { seat: 1, name: 'Bot', card_count: 3 }
        ]
      }
    });

    const s = store.getState();
    assert.equal(s.isMyTurn, false);
    assert.equal(s.myHand[0].playable, false, 'Matching card must NOT be playable out of turn');
    assert.equal(s.myHand[1].playable, false, 'Wild card must NOT be playable out of turn');
  });

  it('2. Disables BOTH #btn-draw and #btn-uno when not my turn, and only shows penalty draw prompt on own turn', () => {
    const root = globalThis.document.createElement('div');
    const store = new StateStore();
    const controller = new RoleController({ rootElement: root, stateStore: store, initialRole: 'spectator' });
    controller.setRole('player', { playerId: 'p0' });

    // Other player faces +4 penalty
    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 1,
      payload: {
        match_id: 'm-btn-gate',
        status: 'in_progress',
        my_player_id: 'p0',
        my_seat: 0,
        turn_seat: 1,
        pending_penalty_draws: 4,
        my_hand: [],
        players: [
          { seat: 0, name: 'Ich', card_count: 2 },
          { seat: 1, name: 'Bot', card_count: 2 }
        ]
      }
    });

    const btnDraw = root.querySelector('#btn-draw');
    const btnUno = root.querySelector('#btn-uno');
    assert.equal(btnDraw.disabled, true, '#btn-draw must be disabled when not my turn');
    assert.equal(btnUno.disabled, true, '#btn-uno (LETZTE!) must be disabled when not my turn');
    assert.doesNotMatch(btnDraw.textContent, /Strafe|\+4/, '#btn-draw must NOT display penalty draw when another player has to draw');

    // Now MY turn facing +4 penalty
    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 2,
      payload: {
        match_id: 'm-btn-gate',
        status: 'in_progress',
        my_player_id: 'p0',
        my_seat: 0,
        turn_seat: 0,
        pending_penalty_draws: 4,
        can_challenge_plus_four: true,
        can_call_uno: true,
        my_hand: [
          { id: 'c1', color: 'blue', value: '3', playable: true },
          { id: 'c2', color: 'red', value: '7', playable: false }
        ],
        players: [
          { seat: 0, name: 'Ich', card_count: 2 },
          { seat: 1, name: 'Bot', card_count: 2 }
        ]
      }
    });

    const s2 = store.getState();
    assert.equal(s2.canChallengePlusFour, true);
    assert.equal(btnDraw.disabled, false);
    assert.equal(btnUno.disabled, false);
    assert.match(btnDraw.textContent, /Strafe.*\+4/i, '#btn-draw must show Strafe (+4) on own turn');
  });

  it('3. HTML, JS, and CSS implement drag portal, staggered draws, skip overlay, +4 reveal modal, hand grid & cannot-play hint', () => {
    const html = fs.readFileSync(path.resolve(__dirname, '../index.html'), 'utf8');
    const mainJs = fs.readFileSync(path.resolve(__dirname, '../js/main.js'), 'utf8');
    const styleCss = fs.readFileSync(path.resolve(__dirname, '../css/style.css'), 'utf8');
    const cardsCss = fs.readFileSync(path.resolve(__dirname, '../css/cards.css'), 'utf8');

    assert.match(html, /id="skip-overlay"/);
    assert.match(html, /id="challenge-reveal-modal"/);
    assert.match(html, /id="hand-status-hint"/);
    assert.match(html, /id="btn-hand-layout"/);

    assert.match(mainJs, /card--drag-portal/, 'Full-screen drag portal must attach clone outside clipped hand tray');
    assert.match(mainJs, /animateStaggeredDraws/, 'Staggered draw animations must exist for self & opponents');
    assert.match(mainJs, /PLAYER_SKIPPED_EVENT/, 'Skip overlay must listen for PLAYER_SKIPPED_EVENT');
    assert.match(mainJs, /PLUS_FOUR_CHALLENGE_REVEAL/, '+4 challenge reveal modal must handle PLUS_FOUR_CHALLENGE_REVEAL');
    assert.match(mainJs, /hand-tray--grid/, 'Large hand layout toggle must switch into grid mode');
    assert.match(mainJs, /could_have_played/, 'Challenge reveal modal must highlight playable alternatives');

    assert.match(styleCss, /#skip-overlay|\.skip-overlay/);
    assert.match(styleCss, /\.hand-tray--grid/);
    assert.match(cardsCss, /\.card--drag-portal[\s\S]*position:\s*fixed/);
  });
});
