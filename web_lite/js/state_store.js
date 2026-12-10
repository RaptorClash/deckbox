/**
 * StateStore — Reactive client match state store
 * Handles message envelopes, monotonic sequence ordering, deep-clone snapshots,
 * and pub/sub listener notification.
 */

export class StateStore {
  constructor(initialState = {}) {
    this._listeners = new Set();
    this._state = {
      matchId: null,
      seq: 0,
      status: 'idle', // 'idle' | 'waiting' | 'in_progress' | 'round_over' | 'match_over'
      topDiscard: null,
      recentDiscards: [],
      tableLayoutMode: 'pile_scatter',
      activeColor: null,
      activeSide: 'light',
      pendingPenaltyDraws: 0,
      rulesBook: null,
      drawPileCount: 0,
      direction: 1, // 1 (clockwise) or -1 (counter-clockwise)
      turnSeat: 0,
      activePlayer: null,
      players: [],
      myPlayerId: null,
      mySeat: null,
      myHand: [],
      isMyTurn: false,
      lobbyState: {
        phase: 'lobby',
        gameId: 'uno',
        gameName: 'Alle Ablegen!',
        deckName: 'Standard 108',
        mode: '',
        rulesSummary: [],
        roster: [],
        roundResults: []
      },
      ...initialState
    };
  }

  getState() {
    // Return deep cloned snapshot to preserve immutability
    return JSON.parse(JSON.stringify(this._state));
  }

  subscribe(listener) {
    if (typeof listener !== 'function') {
      throw new TypeError('Subscriber listener must be a function');
    }
    this._listeners.add(listener);
    return () => {
      this._listeners.delete(listener);
    };
  }

  applyMessage(message) {
    if (!message || typeof message !== 'object') {
      return { success: false, error: 'INVALID_MESSAGE_ENVELOPE' };
    }

    const { type, seq, payload } = message;

    if (!type || typeof type !== 'string') {
      return { success: false, error: 'MISSING_MESSAGE_TYPE' };
    }

    if (typeof seq !== 'number') {
      return { success: false, error: 'INVALID_SEQUENCE_NUMBER' };
    }

    // Sequence check: drop stale or duplicate messages if sequence is not newer
    if (seq <= this._state.seq && this._state.seq > 0) {
      return { success: false, error: 'STALE_SEQUENCE_DROPPED', droppedSeq: seq };
    }

    if (!payload || typeof payload !== 'object') {
      return { success: false, error: 'INVALID_MESSAGE_PAYLOAD' };
    }

    const prevState = this.getState();
    let updated = false;

    if (type === 'PUBLIC_STATE_UPDATE') {
      this._applyPublicUpdate(payload, seq);
      updated = true;
    } else if (type === 'PLAYER_VIEW_UPDATE') {
      this._applyPlayerViewUpdate(payload, seq);
      updated = true;
    } else if (type === 'STATUS_UPDATE') {
      this._state.seq = seq;
      if (payload.status) this._state.status = payload.status;
      updated = true;
    } else if (type === 'LOBBY_STATE_UPDATE') {
      this._applyLobbyStateUpdate(payload, seq);
      updated = true;
    } else {
      return { success: false, error: 'UNKNOWN_MESSAGE_TYPE' };
    }

    if (updated) {
      const newState = this.getState();
      this._notifyListeners(newState, prevState);
      return { success: true, newState };
    }

    return { success: false, error: 'NO_UPDATE_APPLIED' };
  }

  _applyPublicUpdate(payload, seq) {
    this._state.seq = seq;
    if (payload.match_id !== undefined) this._state.matchId = payload.match_id;
    if (payload.status !== undefined) this._state.status = payload.status;
    if (payload.top_discard !== undefined) {
      this._state.topDiscard = payload.top_discard;
      if (!Array.isArray(payload.recent_discards)) {
        this._state.recentDiscards = payload.top_discard ? [payload.top_discard] : [];
      }
      if (payload.active_color === undefined) {
        this._state.activeColor = null;
      }
    }
    if (Array.isArray(payload.recent_discards)) {
      this._state.recentDiscards = payload.recent_discards.filter(Boolean).slice(-5);
    }
    if (payload.table_layout_mode !== undefined) {
      this._state.tableLayoutMode = String(payload.table_layout_mode || 'pile_scatter');
    }
    if (payload.active_color !== undefined) this._state.activeColor = payload.active_color || null;
    if (payload.active_side !== undefined) this._state.activeSide = payload.active_side;
    if (payload.pending_penalty_draws !== undefined) {
      this._state.pendingPenaltyDraws = Math.max(0, Number(payload.pending_penalty_draws) || 0);
    }
    if (payload.rules_book !== undefined) {
      const rb = payload.rules_book;
      this._state.rulesBook = (rb && typeof rb === 'object' && !Array.isArray(rb) && Object.keys(rb).length > 0)
        ? structuredClone(rb)
        : null;
    }
    if (payload.draw_pile_count !== undefined) this._state.drawPileCount = payload.draw_pile_count;
    if (payload.direction !== undefined) this._state.direction = payload.direction;
    if (payload.turn_seat !== undefined) this._state.turnSeat = payload.turn_seat;
    if (Array.isArray(payload.players)) {
      this._state.players = payload.players.filter(Boolean).map(p => ({
        seat: p.seat,
        name: p.name,
        cardCount: p.card_count ?? p.cardCount ?? 0,
        calledUno: Boolean(p.called_uno ?? p.calledUno),
        id: p.id || null,
        visibleBacks: Array.isArray(p.visible_backs)
          ? p.visible_backs
              .filter(b => b && typeof b === 'object')
              .map(b => ({
                color: String(b.color ?? 'wild'),
                value: String(b.value ?? ''),
                side: String(b.side ?? 'dark')
              }))
          : []
      }));
    }

    this._computeActivePlayer();
    this._computeIsMyTurn();
  }

  _applyLobbyStateUpdate(payload, seq) {
    this._state.seq = seq;
    const prev = this._state.lobbyState || {};
    const phase = typeof payload.phase === 'string' ? payload.phase : (prev.phase || 'lobby');
    this._state.lobbyState = {
      phase,
      gameId: payload.game_id ?? prev.gameId ?? 'uno',
      gameName: payload.game_name ?? prev.gameName ?? 'Alle Ablegen!',
      deckName: payload.deck_name ?? prev.deckName ?? 'Standard 108',
      mode: payload.mode ?? prev.mode ?? '',
      rulesSummary: Array.isArray(payload.rules_summary)
        ? payload.rules_summary.map(String)
        : (prev.rulesSummary || []),
      roster: Array.isArray(payload.roster)
        ? payload.roster.filter(Boolean).map(r => ({
            client_id: String(r.client_id ?? ''),
            name: String(r.name ?? 'Gast'),
            role: String(r.role ?? 'player'),
            requested_role: String(r.requested_role ?? r.role ?? 'player'),
            status: String(r.status ?? 'connected')
          }))
        : (prev.roster || []),
      roundResults: Array.isArray(payload.round_results)
        ? payload.round_results.filter(Boolean).map(res => ({
            seat: res.seat ?? 0,
            name: String(res.name ?? ''),
            score: Number(res.score ?? 0),
            total_score: Number(res.total_score ?? 0),
            won: Boolean(res.won)
          }))
        : (prev.roundResults || [])
    };
    if (phase === 'lobby') {
      this._state.status = 'waiting';
    } else if (phase === 'round_over') {
      this._state.status = 'round_over';
    } else if (phase === 'in_progress' && (this._state.status === 'idle' || this._state.status === 'waiting' || this._state.status === 'round_over')) {
      this._state.status = 'in_progress';
    }
  }

  _applyPlayerViewUpdate(payload, seq) {
    this._applyPublicUpdate(payload, seq);

    if (payload.my_player_id !== undefined) this._state.myPlayerId = payload.my_player_id;
    if (payload.my_seat !== undefined) this._state.mySeat = payload.my_seat;
    if (Array.isArray(payload.my_hand)) {
      this._state.myHand = payload.my_hand.filter(Boolean).map(card => {
        const isPlayable = this._isCardPlayable(card);
        return {
          ...card,
          playable: card.playable !== undefined ? card.playable : isPlayable
        };
      });
    }

    this._computeIsMyTurn();
  }

  _applyLobbyStateUpdate(payload, seq) {
    this._state.seq = seq;
    const prev = this._state.lobbyState || {};
    const phase = typeof payload.phase === 'string' ? payload.phase : (prev.phase || 'lobby');
    this._state.lobbyState = {
      phase,
      gameId: payload.game_id ?? prev.gameId ?? 'uno',
      gameName: payload.game_name ?? prev.gameName ?? 'Alle Ablegen!',
      deckName: payload.deck_name ?? prev.deckName ?? 'Standard 108',
      mode: payload.mode ?? prev.mode ?? '',
      rulesSummary: Array.isArray(payload.rules_summary)
        ? payload.rules_summary.map(String)
        : (prev.rulesSummary || []),
      roster: Array.isArray(payload.roster)
        ? payload.roster.filter(Boolean).map(r => ({
            client_id: String(r.client_id ?? ''),
            name: String(r.name ?? 'Gast'),
            role: String(r.role ?? 'player'),
            requested_role: String(r.requested_role ?? r.role ?? 'player'),
            status: String(r.status ?? 'connected')
          }))
        : (prev.roster || []),
      roundResults: Array.isArray(payload.round_results)
        ? payload.round_results.filter(Boolean).map(res => ({
            seat: res.seat ?? 0,
            name: String(res.name ?? ''),
            score: Number(res.score ?? 0),
            total_score: Number(res.total_score ?? 0),
            won: Boolean(res.won)
          }))
        : (prev.roundResults || [])
    };
    if (phase === 'lobby') {
      this._state.status = 'waiting';
    } else if (phase === 'round_over') {
      this._state.status = 'round_over';
    } else if (phase === 'in_progress' && (this._state.status === 'idle' || this._state.status === 'waiting' || this._state.status === 'round_over')) {
      this._state.status = 'in_progress';
    }
  }

  _computeActivePlayer() {
    const active = this._state.players.find(p => p.seat === this._state.turnSeat);
    this._state.activePlayer = active ? { ...active } : null;
  }

  _computeIsMyTurn() {
    if (this._state.mySeat !== null && this._state.mySeat !== undefined) {
      this._state.isMyTurn = (this._state.turnSeat === this._state.mySeat);
    } else {
      this._state.isMyTurn = false;
    }
  }

  _isCardPlayable(card) {
    if (!this._state.topDiscard) return true;
    if (card.color === 'wild') return true;
    const effectiveColor = this._state.activeColor || this._state.topDiscard.color;
    if (card.color === effectiveColor) return true;
    if (card.value !== undefined && card.value === this._state.topDiscard.value) return true;
    return false;
  }

  _notifyListeners(newState, prevState) {
    for (const listener of this._listeners) {
      try {
        listener(newState, prevState);
      } catch (err) {
        // Prevent listener exceptions from breaking store dispatch
        console.error('StateStore listener error:', err);
      }
    }
  }
}

export default StateStore;
