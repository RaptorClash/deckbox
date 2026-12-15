/**
 * ActionDispatcher — Client-side action validation and WebSocket envelope framing.
 * Enforces in-flight locking and turn validation rules.
 */

export function canActOnCard(state, card) {
  if (!state || !card || typeof card !== 'object') return false;
  if (state.status === 'round_over' || state.status === 'match_over') return false;
  if (!state.isMyTurn) return false;
  if (card.playable === false) return false;
  return true;
}

export class ActionDispatcher {
  constructor({ transport, playerId, getState }) {
    if (!transport || typeof transport.send !== 'function') {
      throw new Error('Transport with a send() method is required');
    }
    if (!playerId || typeof playerId !== 'string') {
      throw new Error('Valid playerId string is required');
    }
    if (typeof getState !== 'function') {
      throw new Error('getState function is required');
    }

    this.transport = transport;
    this.playerId = playerId;
    this.getState = getState;
    this.seq = 1;
    this._inFlight = false;
  }

  frameEnvelope(type, payload = {}) {
    return {
      v: 1,
      type,
      seq: this.seq++,
      sender: this.playerId,
      timestamp: Math.floor(Date.now() / 1000),
      payload
    };
  }

  validatePlayCard(cardId, chosenColor = null) {
    const state = this.getState();

    if (!state.isMyTurn) {
      return { valid: false, error: 'NOT_MY_TURN' };
    }

    const card = (state.myHand || []).find(c => c.id === cardId);
    if (!card) {
      return { valid: false, error: 'CARD_NOT_IN_HAND' };
    }

    if (state.gameId === 'wizard') {
      if (card.playable === false) {
        return { valid: false, error: 'CARD_NOT_PLAYABLE' };
      }
      return { valid: true, card };
    }

    // Check playability
    const isWild = (card.color === 'wild');
    if (!isWild && state.topDiscard) {
      const effectiveColor = state.activeColor || state.topDiscard.color;
      const colorMatch = (card.color === effectiveColor);
      const valueMatch = (card.value !== undefined && card.value === state.topDiscard.value);
      if (!colorMatch && !valueMatch) {
        return { valid: false, error: 'CARD_NOT_PLAYABLE' };
      }
    }

    // If wild, must select valid color
    if (isWild) {
      const validColors = (state.activeSide === 'dark')
        ? ['pink', 'teal', 'purple', 'orange']
        : ['red', 'blue', 'green', 'yellow'];
      if (!chosenColor || typeof chosenColor !== 'string') {
        return { valid: false, error: 'MISSING_CHOSEN_COLOR' };
      }
      if (!validColors.includes(chosenColor.toLowerCase())) {
        return { valid: false, error: 'INVALID_CHOSEN_COLOR' };
      }
    }

    return { valid: true, card };
  }

  sanitizeThrowVector(rawThrow) {
    if (!rawThrow || typeof rawThrow !== 'object') return null;
    const clamp = (v, min, max) => {
      const n = Number(v);
      if (!Number.isFinite(n)) return 0;
      return Math.max(min, Math.min(max, n));
    };
    return {
      dx: clamp(rawThrow.dx, -1, 1),
      dy: clamp(rawThrow.dy, -1, 1),
      speed: clamp(rawThrow.speed, 0, 1),
      spin: clamp(rawThrow.spin, -1, 1),
      is_swipe: Boolean(rawThrow.is_swipe)
    };
  }

  dispatchPlayCard(cardId, chosenColor = null, throwVector = null) {
    if (this._inFlight) {
      return { success: false, error: 'ACTION_IN_FLIGHT' };
    }

    const validation = this.validatePlayCard(cardId, chosenColor);
    if (!validation.valid) {
      return { success: false, error: validation.error };
    }

    this._inFlight = true;
    try {
      const payload = {
        card_id: cardId,
        chosen_color: chosenColor ? chosenColor.toLowerCase() : null
      };
      const cleanThrow = this.sanitizeThrowVector(throwVector);
      if (cleanThrow) {
        payload.throw_vector = cleanThrow;
      }
      const envelope = this.frameEnvelope('ACTION_PLAY_CARD', payload);

      this.transport.send(envelope);
      return { success: true, message: envelope };
    } finally {
      this._inFlight = false;
    }
  }

  validateDrawCard() {
    const state = this.getState();
    if (!state.isMyTurn) {
      return { valid: false, error: 'NOT_MY_TURN' };
    }
    return { valid: true };
  }

  dispatchDrawCard() {
    if (this._inFlight) {
      return { success: false, error: 'ACTION_IN_FLIGHT' };
    }

    const validation = this.validateDrawCard();
    if (!validation.valid) {
      return { success: false, error: validation.error };
    }

    this._inFlight = true;
    try {
      const envelope = this.frameEnvelope('ACTION_DRAW_CARD', {});
      this.transport.send(envelope);
      return { success: true, message: envelope };
    } finally {
      this._inFlight = false;
    }
  }

  dispatchCallUno(targetPlayerId = null) {
    const envelope = this.frameEnvelope('ACTION_CALL_UNO', {
      target_player_id: targetPlayerId || null
    });
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }

  dispatchSendEmote(emoteId) {
    if (!emoteId || typeof emoteId !== 'string') {
      return { success: false, error: 'INVALID_EMOTE_ID' };
    }
    const envelope = this.frameEnvelope('ACTION_SEND_EMOTE', {
      emote_id: emoteId
    });
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }

  dispatchUpdateLobbyPrefs(playerName, requestedRole = 'player') {
    const cleanName = typeof playerName === 'string' ? playerName.trim() : '';
    const allowedRoles = ['player', 'table', 'spectator'];
    const cleanRole = allowedRoles.includes(requestedRole) ? requestedRole : 'player';
    const envelope = this.frameEnvelope('LOBBY_UPDATE_PREFS', {
      player_name: cleanName,
      requested_role: cleanRole
    });
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }

  dispatchCatchUno(targetPlayerId) {
    if (!targetPlayerId) {
      return { success: false, error: 'MISSING_TARGET_PLAYER' };
    }
    return this.dispatchCallUno(targetPlayerId);
  }

  dispatchChallengePlusFour() {
    const envelope = this.frameEnvelope('ACTION_CHALLENGE_PLUS_FOUR', {});
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }

  dispatchJumpIn(cardId) {
    if (!cardId || typeof cardId !== 'string') {
      return { success: false, error: 'INVALID_CARD_ID' };
    }
    const state = this.getState();
    const card = (state.myHand || []).find(c => c.id === cardId);
    if (!card) {
      return { success: false, error: 'CARD_NOT_IN_HAND' };
    }
    const envelope = this.frameEnvelope('ACTION_JUMP_IN', { card_id: cardId });
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }

  dispatchSubmitBid(bid) {
    const n = Number(bid);
    if (!Number.isInteger(n) || n < 0) {
      return { success: false, error: 'INVALID_BID' };
    }
    const envelope = this.frameEnvelope('ACTION_SUBMIT_BID', { bid: n });
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }

  dispatchChooseTrump(chosenColor) {
    if (!chosenColor || typeof chosenColor !== 'string') {
      return { success: false, error: 'INVALID_TRUMP_COLOR' };
    }
    const envelope = this.frameEnvelope('ACTION_CHOOSE_TRUMP', { chosen_color: chosenColor.toLowerCase() });
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }

  dispatchNextTrick() {
    const envelope = this.frameEnvelope('ACTION_NEXT_TRICK', {});
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }

  dispatchNextRound() {
    const envelope = this.frameEnvelope('ACTION_NEXT_ROUND', {});
    this.transport.send(envelope);
    return { success: true, message: envelope };
  }
}

export default ActionDispatcher;
