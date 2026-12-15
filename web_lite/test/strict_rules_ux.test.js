import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { setupGlobalDOM } from './mock_dom.js';

setupGlobalDOM();

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const stateStoreMod = await import(pathToFileURL(path.resolve(__dirname, '../js/state_store.js')).href);
const roleCtrlMod = await import(pathToFileURL(path.resolve(__dirname, '../js/role_controller.js')).href);
const cardRenMod = await import(pathToFileURL(path.resolve(__dirname, '../js/card_renderer.js')).href);

const StateStore = stateStoreMod.StateStore || stateStoreMod.default;
const RoleController = roleCtrlMod.RoleController || roleCtrlMod.default;
const CardRenderer = cardRenMod.CardRenderer || cardRenMod.default;

describe('Strict UNO Rules & UX Polish (Web-Lite)', () => {
  it('1. Gates #btn-uno strictly on 2 cards with >=1 playable on own turn & blocks #btn-draw after LETZTE!', () => {
    const root = globalThis.document.createElement('div');
    const store = new StateStore();
    const ctrl = new RoleController({ rootElement: root, stateStore: store, initialRole: 'spectator' });
    ctrl.setRole('player', { playerId: 'p0' });

    const btnUno = root.querySelector('#btn-uno');
    const btnDraw = root.querySelector('#btn-draw');

    // 3 cards on own turn -> #btn-uno must be disabled
    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 1,
      payload: {
        match_id: 'm1',
        status: 'in_progress',
        my_player_id: 'p0',
        my_seat: 0,
        turn_seat: 0,
        can_call_uno: false,
        must_play_after_uno: false,
        my_hand: [
          { id: 'c1', color: 'red', value: '1', playable: true },
          { id: 'c2', color: 'red', value: '2', playable: true },
          { id: 'c3', color: 'blue', value: '3', playable: false }
        ],
        players: [{ seat: 0, name: 'Ich', card_count: 3 }]
      }
    });
    assert.equal(btnUno.disabled, true, '#btn-uno must be disabled with 3 cards');
    assert.equal(btnDraw.disabled, false, '#btn-draw enabled before calling LETZTE!');

    // 2 cards with playable card on own turn -> #btn-uno enabled
    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 2,
      payload: {
        match_id: 'm1',
        status: 'in_progress',
        my_player_id: 'p0',
        my_seat: 0,
        turn_seat: 0,
        can_call_uno: true,
        must_play_after_uno: false,
        my_hand: [
          { id: 'c1', color: 'red', value: '1', playable: true },
          { id: 'c3', color: 'blue', value: '3', playable: false }
        ],
        players: [{ seat: 0, name: 'Ich', card_count: 2 }]
      }
    });
    assert.equal(btnUno.disabled, false, '#btn-uno enabled with 2 cards and >=1 playable');

    // After calling LETZTE! -> must_play_after_uno = true disables #btn-draw and #btn-uno
    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 3,
      payload: {
        match_id: 'm1',
        status: 'in_progress',
        my_player_id: 'p0',
        my_seat: 0,
        turn_seat: 0,
        can_call_uno: false,
        must_play_after_uno: true,
        my_hand: [
          { id: 'c1', color: 'red', value: '1', playable: true },
          { id: 'c3', color: 'blue', value: '3', playable: false }
        ],
        players: [{ seat: 0, name: 'Ich', card_count: 2, called_uno: true }]
      }
    });
    assert.equal(btnUno.disabled, true, '#btn-uno disabled after already calling LETZTE!');
    assert.equal(btnDraw.disabled, true, '#btn-draw must be disabled after calling LETZTE! (must play)');
  });

  it('2. Adapts discarded Wild card visual classes to chosenColor', () => {
    const renderer = new CardRenderer();
    const wildChosen = renderer.renderCard(
      { color: 'wild', value: 'wild_draw_four', chosen_color: 'green' },
      { isPlayable: false }
    );
    assert.ok(wildChosen.classList.contains('card--wild-chosen'), 'Wild card with chosen_color must get card--wild-chosen');
    assert.ok(wildChosen.classList.contains('card--chosen-green'), 'Wild card must adapt to card--chosen-green');
    assert.equal(wildChosen.getAttribute('data-chosen-color'), 'green');
  });

  it('3. Tracks unoCatchable & jumpInCardIds in StateStore and gates +4 Challenge strictly without stale fallback', () => {
    const store = new StateStore();
    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 1,
      payload: {
        match_id: 'm2',
        status: 'in_progress',
        my_player_id: 'p0',
        my_seat: 0,
        turn_seat: 1,
        can_challenge_plus_four: false,
        jump_in_card_ids: ['j1'],
        my_hand: [{ id: 'j1', color: 'red', value: '5' }],
        players: [
          { seat: 0, name: 'Ich', card_count: 1, called_uno: false, uno_catchable: false },
          { seat: 1, name: 'Bot', card_count: 1, called_uno: false, uno_catchable: false }
        ]
      }
    });
    const st = store.getState();
    assert.deepEqual(st.jumpInCardIds, ['j1']);
    assert.equal(st.players[1].unoCatchable, false);

    const mainSrc = fs.readFileSync(path.resolve(__dirname, '../js/main.js'), 'utf8');
    assert.doesNotMatch(mainSrc, /Number\(state\.pendingPenaltyDraws \|\| 0\) >= 4/, 'Stale +4 Challenge fallback ignoring stack/turn must be removed');
    assert.match(mainSrc, /--fuse-pct/, 'Active player fuse timer CSS property must be updated in main.js');
  });
});
