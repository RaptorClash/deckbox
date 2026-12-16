/**
 * Wizard Client Test Suite (Web-Lite)
 * Tests StateStore Wizard state projection, ActionDispatcher Wizard actions & validation,
 * and CardRenderer 10..13, wizard, jester, winning highlight, and blind round 1 rendering.
 *
 * Command: node --test web_lite/test/wizard_client.test.js
 */

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { setupGlobalDOM } from './mock_dom.js';
import { StateStore } from '../js/state_store.js';
import { ActionDispatcher } from '../js/action_dispatcher.js';
import { CardRenderer } from '../js/card_renderer.js';

setupGlobalDOM();

describe('Web-Lite Wizard Support', () => {
  it('1. StateStore projects Wizard fields, currentTrick, winningTrickIndex, scoreboard & trickLayoutMode', () => {
    const store = new StateStore();
    assert.equal(store.getState().wizardTrickLayout, 'row');

    store.setWizardTrickLayout('slots');
    assert.equal(store.getState().wizardTrickLayout, 'slots');
    store.setWizardTrickLayout('row');
    assert.equal(store.getState().wizardTrickLayout, 'row');

    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 5,
      payload: {
        game_id: 'wizard',
        status: 'in_progress',
        phase: 'playing_trick',
        round_number: 3,
        total_rounds: 15,
        trick_number: 2,
        dealer_seat: 1,
        trump_suit: 'blue',
        trump_card: { color: 'blue', value: '9' },
        lead_suit: 'red',
        winning_trick_index: 1,
        current_trick: [
          { seat: 0, player_id: 'p0', player_name: 'Alice', play_index: 0, is_winning: false, card: { color: 'red', value: '12' } },
          { seat: 1, player_id: 'p1', player_name: 'Bob', play_index: 1, is_winning: true, card: { color: 'wild', value: 'wizard' } }
        ],
        scoreboard: {
          rounds: [{ round: 1, entries: { p0: { bid: 1, won: 1, delta: 30, total: 30 } } }],
          totals: { p0: 30, p1: -10 }
        },
        forbidden_bid: 2,
        blind_first_round: false,
        opponent_visible_cards: {},
        my_player_id: 'p0',
        my_seat: 0,
        turn_seat: 0,
        my_hand: [
          { id: 'r5', color: 'red', value: '5', playable: true },
          { id: 'g11', color: 'green', value: '11', playable: false }
        ]
      }
    });

    const st = store.getState();
    assert.equal(st.gameId, 'wizard');
    assert.equal(st.phase, 'playing_trick');
    assert.equal(st.roundNumber, 3);
    assert.equal(st.totalRounds, 15);
    assert.equal(st.trumpSuit, 'blue');
    assert.equal(st.winningTrickIndex, 1);
    assert.equal(st.currentTrick.length, 2);
    assert.equal(st.currentTrick[1].is_winning, true);
    assert.equal(st.scoreboard.rounds.length, 1);
    assert.equal(st.forbiddenBid, 2);
    assert.equal(st.myHand[0].playable, true);
    assert.equal(st.myHand[1].playable, false);
  });

  it('2. ActionDispatcher supports Wizard actions and skips UNO wild color requirement in wizard mode', () => {
    const sent = [];
    const transport = { send: (msg) => sent.push(msg) };
    let state = {
      gameId: 'wizard',
      phase: 'playing_trick',
      isMyTurn: true,
      myHand: [
        { id: 'wiz_1', color: 'wild', value: 'wizard', playable: true },
        { id: 'b4', color: 'blue', value: '4', playable: false }
      ]
    };

    const dispatcher = new ActionDispatcher({
      transport,
      playerId: 'p0',
      getState: () => state
    });

    // Playing a Wizard card in wizard gameId must NOT require chosenColor
    const playWiz = dispatcher.dispatchPlayCard('wiz_1', null, { dx: 0.5, dy: 0.8, speed: 0.9, spin: 0.3, is_swipe: true });
    assert.equal(playWiz.success, true);
    assert.equal(sent[0].type, 'ACTION_PLAY_CARD');
    assert.equal(sent[0].payload.card_id, 'wiz_1');
    assert.equal(sent[0].payload.throw_vector.is_swipe, true);

    // Unplayable follow-suit card rejected
    const playBad = dispatcher.dispatchPlayCard('b4');
    assert.equal(playBad.success, false);
    assert.equal(playBad.error, 'CARD_NOT_PLAYABLE');

    // Wizard-specific dispatches
    const bidRes = dispatcher.dispatchSubmitBid(2);
    assert.equal(bidRes.success, true);
    assert.equal(sent[1].type, 'ACTION_SUBMIT_BID');
    assert.equal(sent[1].payload.bid, 2);

    const trumpRes = dispatcher.dispatchChooseTrump('green');
    assert.equal(trumpRes.success, true);
    assert.equal(sent[2].type, 'ACTION_CHOOSE_TRUMP');
    assert.equal(sent[2].payload.chosen_color, 'green');

    assert.equal(dispatcher.dispatchNextTrick().success, true);
    assert.equal(sent[3].type, 'ACTION_NEXT_TRICK');
    assert.equal(dispatcher.dispatchNextRound().success, true);
    assert.equal(sent[4].type, 'ACTION_NEXT_ROUND');
  });

  it('3. CardRenderer renders 10..13, wizard, jester, winning highlight, and blind_own cards', () => {
    const renderer = new CardRenderer();

    const c13 = renderer.renderCard({ id: 'b13', color: 'blue', value: '13', playable: true });
    assert.equal(c13.getAttribute('data-value'), '13');
    assert.match(c13.textContent, /13/);

    const wiz = renderer.renderCard({ id: 'w1', color: 'wild', value: 'wizard', playable: true }, { isWinning: true, gameId: 'wizard', cardSkin: 'wizard_parchment' });
    assert.equal(wiz.classList.contains('card--wizard'), true);
    assert.equal(wiz.classList.contains('card--winning'), true);
    assert.notEqual(wiz.querySelector('.card__winning-crown'), null);
    assert.notEqual(wiz.querySelector('.card__wizard-svg'), null);

    const jes = renderer.renderCard({ id: 'j1', color: 'wild', value: 'jester', playable: true });
    assert.equal(jes.classList.contains('card--jester'), true);

    // Blind Round 1 own card: masked but playable (no color/value leaked!)
    const blind = renderer.renderCard({ id: 'blind_1', masked: true, blind_own: true, playable: true });
    assert.equal(blind.classList.contains('card--masked'), true);
    assert.equal(blind.classList.contains('card--blind-own'), true);
    assert.equal(blind.classList.contains('card--playable'), true);
    assert.equal(blind.getAttribute('data-color'), null);
    assert.equal(blind.getAttribute('data-value'), null);
  });

  it('4. StateStore syncs cardSkin from server payload and supports local Wizard skin switching', () => {
    const store = new StateStore();
    store.applyMessage({
      v: 1,
      type: 'PLAYER_VIEW_UPDATE',
      seq: 8,
      payload: {
        game_id: 'wizard',
        card_skin: 'wizard_arcane',
        status: 'in_progress',
        phase: 'playing_trick',
        my_player_id: 'p0',
        my_seat: 0,
        my_hand: []
      }
    });
    assert.equal(store.getState().cardSkin, 'wizard_arcane');
    store.setCardSkin('wizard_royal');
    assert.equal(store.getState().cardSkin, 'wizard_royal');
  });

  it('5. createWizardTrickStackEl renders accurate mini trick stack & bid status classes', async () => {
    const uiHelpers = await import('../js/ui_helpers.js');
    assert.equal(typeof uiHelpers.createWizardTrickStackEl, 'function');

    const exact = uiHelpers.createWizardTrickStackEl(2, 2);
    assert.equal(exact.classList.contains('wizard-trick-stack--exact'), true);
    assert.equal(exact.querySelectorAll('.wizard-trick-pip').length, 2);

    const over = uiHelpers.createWizardTrickStackEl(8, 3);
    assert.equal(over.classList.contains('wizard-trick-stack--over'), true);
    assert.equal(over.querySelectorAll('.wizard-trick-pip').length, 6);
    assert.match(over.textContent, /8\/3/);

    const zero = uiHelpers.createWizardTrickStackEl(0, 1);
    assert.equal(zero.classList.contains('wizard-trick-stack--under'), true);
    assert.equal(zero.querySelectorAll('.wizard-trick-pip').length, 0);
  });
});
