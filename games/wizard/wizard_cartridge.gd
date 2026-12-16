# wizard_cartridge.gd
# Full Deterministic Game Cartridge for Zauber-Stiche (Wizard, 3-6 Players)
class_name WizardCartridge
extends "res://core/cartridge/game_cartridge.gd"

const WizardRulesScript = preload("res://games/wizard/wizard_rules.gd")
const WizardHouseRulesScript = preload("res://games/wizard/wizard_house_rules.gd")
const WizardBotAiScript = preload("res://games/wizard/wizard_bot_ai.gd")
const TablePlacementPolicyScript = preload("res://core/visuals/table_placement_policy.gd")

const PHASE_CHOOSING_TRUMP := "choosing_trump"
const PHASE_BIDDING := "bidding"
const PHASE_PLAYING_TRICK := "playing_trick"
const PHASE_TRICK_RESOLVE := "trick_resolve"
const PHASE_ROUND_SUMMARY := "round_summary"
const PHASE_MATCH_OVER := "match_over"

var house_rules: RefCounted = null
var bot_ai: RefCounted = null

var phase: String = PHASE_BIDDING
var round_number: int = 1
var total_rounds: int = 15
var dealer_seat: int = 0
var trick_leader_seat: int = 0
var trick_number: int = 1

var trump_card: Dictionary = {}
var trump_suit: String = ""
var current_trick: Array[Dictionary] = []
var winning_trick_index: int = -1
var last_trick_winner_seat: int = -1

var bids: Dictionary = {} # player_id -> int (-1 if not submitted)
var tricks_won: Dictionary = {} # player_id -> int
var scores: Dictionary = {} # player_id -> int
var scoreboard_rounds: Array[Dictionary] = []

var table_layout_mode: String = TablePlacementPolicyScript.MODE_TRICK_SLOTS

func _init() -> void:
	house_rules = WizardHouseRulesScript.new()
	bot_ai = WizardBotAiScript.new()

func get_game_id() -> String:
	return "wizard"

func get_display_name() -> String:
	return "Zauber-Stiche"

func get_min_players() -> int:
	return 3

func get_max_players() -> int:
	return 6

func get_default_rules() -> Dictionary:
	return WizardHouseRulesScript.get_defaults()

func get_table_placement_config() -> Dictionary:
	return {
		"mode": table_layout_mode,
		"player_count": players.size()
	}

func set_table_layout_mode(mode: String) -> void:
	if mode == TablePlacementPolicyScript.MODE_TRICK_ROW:
		table_layout_mode = TablePlacementPolicyScript.MODE_TRICK_ROW
	else:
		table_layout_mode = TablePlacementPolicyScript.MODE_TRICK_SLOTS

func get_rules_book() -> Dictionary:
	return {
		"game_id": "wizard",
		"title": "rules.wizard.title",
		"quickstart": [
			{ "title": "rules.wizard.qs1_title", "desc": "rules.wizard.qs1_desc" },
			{ "title": "rules.wizard.qs2_title", "desc": "rules.wizard.qs2_desc" },
			{ "title": "rules.wizard.qs3_title", "desc": "rules.wizard.qs3_desc" },
			{ "title": "rules.wizard.qs4_title", "desc": "rules.wizard.qs4_desc" }
		],
		"special_cards": [
			{ "id": "wizard", "badge": "W", "color": "wild", "title": "rules.wizard.card_wiz_title", "desc": "rules.wizard.card_wiz_desc" },
			{ "id": "jester", "badge": "N", "color": "blue", "title": "rules.wizard.card_jes_title", "desc": "rules.wizard.card_jes_desc" },
			{ "id": "trump", "badge": "★", "color": "yellow", "title": "rules.wizard.card_trump_title", "desc": "rules.wizard.card_trump_desc" }
		],
		"modes": [
			{ "title": "rules.wizard.mode_rounds_title", "desc": "rules.wizard.mode_rounds_desc" },
			{ "title": "rules.wizard.mode_scoring_title", "desc": "rules.wizard.mode_scoring_desc" }
		],
		"house_rules": [
			{ "title": "rules.wizard.hr_forbidden_title", "desc": "rules.wizard.hr_forbidden_desc" },
			{ "title": "rules.wizard.hr_special_order_title", "desc": "rules.wizard.hr_special_order_desc" },
			{ "title": "rules.wizard.hr_secret_blind_title", "desc": "rules.wizard.hr_secret_blind_desc" },
			{ "title": "rules.wizard.hr_trump_variants_title", "desc": "rules.wizard.hr_trump_variants_desc" }
		]
	}

func init_match(p_match_id: String, p_players: Array[Dictionary], p_rules: Dictionary = {}, p_seed: int = 0) -> void:
	super.init_match(p_match_id, p_players, p_rules, p_seed)
	house_rules = WizardHouseRulesScript.new(p_rules)
	rules_config = house_rules.to_dict()
	bot_ai = WizardBotAiScript.new()

	var p_count := clampi(players.size(), 3, 6)
	total_rounds = WizardRulesScript.compute_total_rounds(p_count, house_rules.round_mode, house_rules.custom_rounds)
	round_number = 1
	dealer_seat = 0
	trick_leader_seat = posmod(dealer_seat + 1, maxi(1, players.size()))
	trick_number = 1
	trump_card = {}
	trump_suit = ""
	current_trick = []
	winning_trick_index = -1
	last_trick_winner_seat = -1
	scoreboard_rounds = []

	bids = {}
	tricks_won = {}
	scores = {}
	for p in players:
		var pid := str(p.get("player_id", ""))
		bids[pid] = -1
		tricks_won[pid] = 0
		scores[pid] = 0

	phase = PHASE_BIDDING

func start_round() -> void:
	round_over = false
	match_over = false
	status = "in_progress"
	trick_number = 1
	current_trick = []
	winning_trick_index = -1
	last_trick_winner_seat = -1
	discard_pile = []
	active_color = ""

	for p in players:
		var pid := str(p.get("player_id", ""))
		player_hands[pid] = []
		bids[pid] = -1
		tricks_won[pid] = 0

	draw_pile = WizardRulesScript.build_deck()
	_shuffle_draw_pile()

	var deal_start := posmod(dealer_seat + 1, maxi(1, players.size()))
	for _c in range(round_number):
		for offset in range(players.size()):
			var seat := posmod(deal_start + offset, players.size())
			var p := get_player_by_seat(seat)
			var pid := str(p.get("player_id", ""))
			if not pid.is_empty() and draw_pile.size() > 0:
				player_hands[pid].append(draw_pile.pop_back())

	# Sort hands deterministically for clean UX (only when not blind R1)
	for pid in player_hands.keys():
		_sort_hand(player_hands[pid])

	trump_card = {}
	trump_suit = ""
	if not house_rules.no_trump_game and draw_pile.size() > 0:
		trump_card = draw_pile.pop_back()
		var t_val := str(trump_card.get("value", ""))
		var t_col := str(trump_card.get("color", ""))
		if t_val == "wizard":
			phase = PHASE_CHOOSING_TRUMP
			current_turn_seat = dealer_seat
		elif t_val == "jester":
			trump_suit = ""
			phase = PHASE_BIDDING
			current_turn_seat = posmod(dealer_seat + 1, players.size())
		elif t_col in WizardRulesScript.SUITS:
			trump_suit = t_col
			active_color = trump_suit
			phase = PHASE_BIDDING
			current_turn_seat = posmod(dealer_seat + 1, players.size())
		else:
			phase = PHASE_BIDDING
			current_turn_seat = posmod(dealer_seat + 1, players.size())
	else:
		phase = PHASE_BIDDING
		current_turn_seat = posmod(dealer_seat + 1, players.size())

	trick_leader_seat = posmod(dealer_seat + 1, maxi(1, players.size()))

func debug_setup_round(p_round: int, p_dealer_seat: int, p_trump_card: Dictionary, p_hands: Dictionary) -> void:
	round_number = clampi(p_round, 1, total_rounds)
	dealer_seat = posmod(p_dealer_seat, maxi(1, players.size()))
	round_over = false
	status = "in_progress"
	trick_number = 1
	current_trick = []
	winning_trick_index = -1
	last_trick_winner_seat = -1
	discard_pile = []

	for p in players:
		var pid := str(p.get("player_id", ""))
		player_hands[pid] = p_hands.get(pid, []).duplicate(true)
		bids[pid] = -1
		tricks_won[pid] = 0

	trump_card = p_trump_card.duplicate(true)
	trump_suit = ""
	active_color = ""
	if not house_rules.no_trump_game and not trump_card.is_empty():
		var t_val := str(trump_card.get("value", ""))
		var t_col := str(trump_card.get("color", ""))
		if t_val == "wizard":
			phase = PHASE_CHOOSING_TRUMP
			current_turn_seat = dealer_seat
			trick_leader_seat = posmod(dealer_seat + 1, players.size())
			return
		elif t_col in WizardRulesScript.SUITS:
			trump_suit = t_col
			active_color = trump_suit

	phase = PHASE_BIDDING
	current_turn_seat = posmod(dealer_seat + 1, maxi(1, players.size()))
	trick_leader_seat = current_turn_seat

func _sort_hand(hand: Array) -> void:
	var col_order := { "blue": 0, "green": 1, "red": 2, "yellow": 3, "wild": 4 }
	hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca := int(col_order.get(str(a.get("color", "wild")), 4))
		var cb := int(col_order.get(str(b.get("color", "wild")), 4))
		if ca != cb:
			return ca < cb
		var va := str(a.get("value", ""))
		var vb := str(b.get("value", ""))
		var na := 100 if va == "wizard" else (-1 if va == "jester" else int(va))
		var nb := 100 if vb == "wizard" else (-1 if vb == "jester" else int(vb))
		return na < nb
	)

func is_card_playable(card: Dictionary) -> bool:
	var pid := get_active_player_id()
	return is_card_playable_for_player(pid, card)

func is_card_playable_for_player(player_id: String, card: Dictionary) -> bool:
	if phase != PHASE_PLAYING_TRICK:
		return false
	if player_id != get_active_player_id():
		return false
	var hand: Array = player_hands.get(player_id, [])
	return WizardRulesScript.is_card_playable(card, hand, current_trick)

func should_mask_own_hand(player_id: String) -> bool:
	if not house_rules.blind_first_round or round_number != 1:
		return false
	if phase in [PHASE_ROUND_SUMMARY, PHASE_MATCH_OVER]:
		return false
	# Once the player already played their only card in blind round 1, hand is empty anyway
	return player_hands.get(player_id, []).size() > 0

func _all_bids_submitted() -> bool:
	for p in players:
		var pid := str(p.get("player_id", ""))
		if int(bids.get(pid, -1)) < 0:
			return false
	return true

func _count_submitted_bids() -> int:
	var cnt := 0
	for p in players:
		var pid := str(p.get("player_id", ""))
		if int(bids.get(pid, -1)) >= 0:
			cnt += 1
	return cnt

func _get_forbidden_bid_for_player(player_id: String) -> int:
	if phase != PHASE_BIDDING:
		return -1
	if not house_rules.effective_forbidden_bid_sum:
		return -1
	if player_id != get_active_player_id():
		return -1
	if _count_submitted_bids() != players.size() - 1:
		return -1
	var submitted: Array = []
	for p in players:
		var pid := str(p.get("player_id", ""))
		var b := int(bids.get(pid, -1))
		if b >= 0:
			submitted.append(b)
	return WizardRulesScript.compute_forbidden_bid(round_number, submitted)

func _sanitize_trump_card_public() -> Dictionary:
	if trump_card.is_empty():
		return {}
	return {
		"color": str(trump_card.get("color", "")),
		"value": str(trump_card.get("value", ""))
	}

func _sanitize_trick_public() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(current_trick.size()):
		var entry: Dictionary = current_trick[i]
		var c: Dictionary = entry.get("card", {})
		var clean_c := {
			"color": str(c.get("color", "")),
			"value": str(c.get("value", ""))
		}
		if c.has("placement") and c["placement"] is Dictionary:
			var clean_pl := TablePlacementPolicyScript.sanitize_placement(c["placement"])
			if not clean_pl.is_empty():
				clean_c["placement"] = clean_pl
		out.append({
			"seat": int(entry.get("seat", 0)),
			"player_id": str(entry.get("player_id", "")),
			"player_name": str(entry.get("player_name", "")),
			"play_index": int(entry.get("play_index", i)),
			"is_winning": (i == winning_trick_index),
			"card": clean_c
		})
	return out

func get_extra_public_state() -> Dictionary:
	var hide_bids: bool = bool(house_rules.secret_bidding) and phase == PHASE_BIDDING and not _all_bids_submitted()
	var enriched_players: Array[Dictionary] = []
	for p in players:
		var pid := str(p.get("player_id", ""))
		var raw_bid := int(bids.get(pid, -1))
		enriched_players.append({
			"player_id": pid,
			"seat": int(p.get("seat", 0)),
			"name": str(p.get("name", "")),
			"card_count": player_hands.get(pid, []).size(),
			"is_bot": bool(p.get("is_bot", false)),
			"has_bid": raw_bid >= 0,
			"bid": -1 if hide_bids else raw_bid,
			"tricks_won": int(tricks_won.get(pid, 0)),
			"score": int(scores.get(pid, 0))
		})

	return {
		"game_id": "wizard",
		"phase": phase,
		"round_number": round_number,
		"total_rounds": total_rounds,
		"trick_number": trick_number,
		"dealer_seat": dealer_seat,
		"trick_leader_seat": trick_leader_seat,
		"trump_suit": trump_suit,
		"trump_card": _sanitize_trump_card_public(),
		"lead_suit": WizardRulesScript.determine_lead_suit(current_trick),
		"current_trick": _sanitize_trick_public(),
		"winning_trick_index": winning_trick_index,
		"last_trick_winner_seat": last_trick_winner_seat,
		"secret_bidding_active": hide_bids,
		"blind_first_round": house_rules.blind_first_round and round_number == 1,
		"house_rules": house_rules.to_dict(),
		"manual_trick_advance": house_rules.manual_trick_advance,
		"wizard_trump_allow_none": house_rules.effective_wizard_trump_allow_none,
		"scoreboard": {
			"rounds": scoreboard_rounds.duplicate(true),
			"totals": scores.duplicate(true)
		},
		"players": enriched_players,
		"round_over": round_over,
		"match_over": match_over,
		"round_results": round_results.duplicate(true)
	}

func get_extra_player_view(player_id: String) -> Dictionary:
	var opp_vis: Dictionary = {}
	if house_rules.blind_first_round and round_number == 1 and phase in [PHASE_CHOOSING_TRUMP, PHASE_BIDDING, PHASE_PLAYING_TRICK]:
		for p in players:
			var pid := str(p.get("player_id", ""))
			if pid == player_id:
				continue
			var h: Array = player_hands.get(pid, [])
			if h.size() > 0 and h[0] is Dictionary:
				opp_vis[str(int(p.get("seat", 0)))] = {
					"color": str(h[0].get("color", "")),
					"value": str(h[0].get("value", ""))
				}

	return {
		"my_bid": int(bids.get(player_id, -1)),
		"my_tricks_won": int(tricks_won.get(player_id, 0)),
		"my_score": int(scores.get(player_id, 0)),
		"forbidden_bid": _get_forbidden_bid_for_player(player_id),
		"opponent_visible_cards": opp_vis
	}

func handle_action(player_id: String, action: Dictionary) -> Dictionary:
	if not player_map.has(player_id):
		return { "success": false, "error": "Unknown player: %s" % player_id }

	var action_type := str(action.get("type", ""))
	var player: Dictionary = player_map[player_id]
	var seat := int(player.get("seat", -1))

	match action_type:
		"ACTION_CHOOSE_TRUMP":
			return _handle_choose_trump(player_id, seat, action)
		"ACTION_SUBMIT_BID":
			return _handle_submit_bid(player_id, seat, action)
		"ACTION_PLAY_CARD":
			return _handle_play_card_wizard(player_id, seat, action)
		"ACTION_NEXT_TRICK":
			return _handle_next_trick()
		"ACTION_NEXT_ROUND":
			return _handle_next_round()
		_:
			return { "success": false, "error": "Unhandled action type: %s" % action_type }

func _handle_choose_trump(player_id: String, seat: int, action: Dictionary) -> Dictionary:
	if phase != PHASE_CHOOSING_TRUMP:
		return { "success": false, "error": "Not in choosing_trump phase" }
	if seat != dealer_seat:
		return { "success": false, "error": "Only the dealer can choose trump" }

	var chosen := str(action.get("chosen_color", "")).strip_edges().to_lower()
	if chosen == "none":
		if not house_rules.effective_wizard_trump_allow_none:
			return { "success": false, "error": "Choosing 'none' trump is disabled" }
		trump_suit = ""
		active_color = ""
	elif chosen in WizardRulesScript.SUITS:
		trump_suit = chosen
		active_color = chosen
	else:
		return { "success": false, "error": "Invalid trump color: %s" % chosen }

	phase = PHASE_BIDDING
	current_turn_seat = posmod(dealer_seat + 1, players.size())
	return {
		"success": true,
		"events": [{ "type": "TRUMP_CHOSEN", "player_id": player_id, "trump_suit": trump_suit }]
	}

func _handle_submit_bid(player_id: String, seat: int, action: Dictionary) -> Dictionary:
	if phase != PHASE_BIDDING:
		return { "success": false, "error": "Not in bidding phase" }

	if int(bids.get(player_id, -1)) >= 0:
		return { "success": false, "error": "Bid already submitted" }

	if not house_rules.secret_bidding and seat != current_turn_seat:
		return { "success": false, "error": "Not your turn to bid" }

	if not action.has("bid"):
		return { "success": false, "error": "Missing bid value" }
	var bid := int(action.get("bid", -1))
	if bid < 0 or bid > round_number:
		return { "success": false, "error": "Bid out of range (0..%d)" % round_number }

	var forb := _get_forbidden_bid_for_player(player_id)
	if forb >= 0 and bid == forb:
		return { "success": false, "error": "Forbidden bid %d: total bids cannot equal %d" % [bid, round_number] }

	bids[player_id] = bid
	var events: Array[Dictionary] = [{
		"type": "BID_SUBMITTED",
		"player_id": player_id,
		"seat": seat,
		"secret": house_rules.secret_bidding
	}]

	if _all_bids_submitted():
		phase = PHASE_PLAYING_TRICK
		current_turn_seat = trick_leader_seat
		events.append({ "type": "BIDDING_COMPLETE", "round_number": round_number })
	elif not house_rules.secret_bidding:
		current_turn_seat = posmod(current_turn_seat + 1, players.size())
	else:
		# Advance turn pointer to next player who hasn't bid yet (for bots & timeouts)
		for offset in range(1, players.size() + 1):
			var cand_seat := posmod(seat + offset, players.size())
			var cand_p := get_player_by_seat(cand_seat)
			var cand_pid := str(cand_p.get("player_id", ""))
			if int(bids.get(cand_pid, -1)) < 0:
				current_turn_seat = cand_seat
				break

	return { "success": true, "events": events }

func _handle_play_card_wizard(player_id: String, seat: int, action: Dictionary) -> Dictionary:
	if phase != PHASE_PLAYING_TRICK:
		return { "success": false, "error": "Not in playing_trick phase" }
	if seat != current_turn_seat:
		return { "success": false, "error": "Not your turn" }

	var card_id := str(action.get("card_id", action.get("uid", "")))
	var hand: Array = player_hands.get(player_id, [])
	var card_idx := -1
	var target_card: Dictionary = {}
	for i in range(hand.size()):
		var c: Dictionary = hand[i]
		if str(c.get("id", "")) == card_id or str(c.get("uid", "")) == card_id:
			card_idx = i
			target_card = c
			break

	if card_idx == -1:
		return { "success": false, "error": "Card not in hand" }
	if not WizardRulesScript.is_card_playable(target_card, hand, current_trick):
		return { "success": false, "error": "Must follow lead suit" }

	hand.remove_at(card_idx)
	var play_idx := current_trick.size()
	var pl_cfg := {
		"mode": table_layout_mode,
		"player_count": players.size(),
		"play_index": play_idx
	}
	var placement := TablePlacementPolicyScript.compute_placement(pl_cfg, action.get("throw_vector", {}), rng, seat)
	var card_copy := target_card.duplicate(true)
	card_copy["placement"] = placement

	current_trick.append({
		"seat": seat,
		"player_id": player_id,
		"player_name": str(player_map[player_id].get("name", "")),
		"play_index": play_idx,
		"card": card_copy
	})
	discard_pile.append(card_copy)

	var win_res := WizardRulesScript.determine_trick_winner(current_trick, trump_suit, house_rules.to_dict())
	winning_trick_index = int(win_res.get("winner_index", 0))

	var events: Array[Dictionary] = [{
		"type": "CARD_PLAYED",
		"player_id": player_id,
		"seat": seat,
		"card_id": card_id,
		"card": { "color": str(card_copy.get("color", "")), "value": str(card_copy.get("value", "")) },
		"placement": placement,
		"winning_trick_index": winning_trick_index
	}]

	if current_trick.size() >= players.size():
		phase = PHASE_TRICK_RESOLVE
		last_trick_winner_seat = int(win_res.get("winner_seat", seat))
		current_turn_seat = last_trick_winner_seat
		events.append({
			"type": "TRICK_COMPLETE",
			"winner_player_id": str(win_res.get("winner_player_id", "")),
			"winner_seat": last_trick_winner_seat
		})
	else:
		current_turn_seat = posmod(current_turn_seat + 1, players.size())

	return { "success": true, "events": events }

func _handle_next_trick() -> Dictionary:
	if phase != PHASE_TRICK_RESOLVE:
		return { "success": false, "error": "Not in trick_resolve phase" }

	var win_res := WizardRulesScript.determine_trick_winner(current_trick, trump_suit, house_rules.to_dict())
	var winner_pid := str(win_res.get("winner_player_id", ""))
	var winner_seat := int(win_res.get("winner_seat", 0))

	if not winner_pid.is_empty():
		tricks_won[winner_pid] = int(tricks_won.get(winner_pid, 0)) + 1

	current_trick = []
	winning_trick_index = -1

	var events: Array[Dictionary] = [{
		"type": "TRICK_AWARDED",
		"winner_player_id": winner_pid,
		"winner_seat": winner_seat
	}]

	var any_cards_left := false
	for p in players:
		var pid := str(p.get("player_id", ""))
		if player_hands.get(pid, []).size() > 0:
			any_cards_left = true
			break

	if any_cards_left:
		trick_number += 1
		trick_leader_seat = winner_seat
		current_turn_seat = winner_seat
		phase = PHASE_PLAYING_TRICK
		return { "success": true, "events": events }

	# Round finished -> score all players & record Block der Wahrheit
	var round_entry := {
		"round": round_number,
		"trump_suit": trump_suit,
		"entries": {}
	}
	var hr_dict: Dictionary = house_rules.to_dict()
	var best_pid := ""
	var best_score := -999999

	for p in players:
		var pid := str(p.get("player_id", ""))
		var b := int(bids.get(pid, 0))
		var w := int(tricks_won.get(pid, 0))
		var delta := WizardRulesScript.calculate_round_score(b, w, hr_dict)
		var new_total := int(scores.get(pid, 0)) + delta
		scores[pid] = new_total
		round_entry["entries"][pid] = {
			"bid": b,
			"won": w,
			"delta": delta,
			"total": new_total
		}
		if new_total > best_score:
			best_score = new_total
			best_pid = pid

	scoreboard_rounds.append(round_entry)
	round_over = true
	var winner_p: Dictionary = player_map.get(best_pid, {})
	round_results = {
		"round_number": round_number,
		"winner_player_id": best_pid,
		"winner_seat": int(winner_p.get("seat", 0)),
		"scores": scores.duplicate(true)
	}

	if round_number >= total_rounds:
		phase = PHASE_MATCH_OVER
		match_over = true
		status = "match_over"
	else:
		phase = PHASE_ROUND_SUMMARY

	events.append({
		"type": "ROUND_SCORED",
		"round_number": round_number,
		"match_over": match_over,
		"round_entry": round_entry
	})
	return { "success": true, "events": events }

func _handle_next_round() -> Dictionary:
	if phase == PHASE_MATCH_OVER:
		return { "success": false, "error": "Match is already over" }
	if phase != PHASE_ROUND_SUMMARY:
		return { "success": false, "error": "Not in round_summary phase" }

	round_number += 1
	dealer_seat = posmod(dealer_seat + 1, players.size())
	start_round()
	return {
		"success": true,
		"events": [{ "type": "ROUND_STARTED", "round_number": round_number, "dealer_seat": dealer_seat }]
	}

func handle_timeout() -> Dictionary:
	var active_id := get_active_player_id()
	if active_id.is_empty():
		return { "success": false, "error": "No active player" }
	var act := get_bot_action(active_id, "normal")
	var res := handle_action(active_id, act)
	var events: Array[Dictionary] = [{ "type": "TURN_TIMEOUT", "player_id": active_id }]
	events.append_array(res.get("events", []))
	return { "success": bool(res.get("success", false)), "events": events }

func get_bot_action(player_id: String, difficulty: String = "tactical") -> Dictionary:
	var view := get_player_view(player_id)
	match phase:
		PHASE_CHOOSING_TRUMP:
			var col: String = bot_ai.choose_trump(view, house_rules.effective_wizard_trump_allow_none, difficulty)
			return { "type": "ACTION_CHOOSE_TRUMP", "chosen_color": col }
		PHASE_BIDDING:
			var b: int = bot_ai.choose_bid(view, difficulty)
			return { "type": "ACTION_SUBMIT_BID", "bid": b }
		PHASE_PLAYING_TRICK:
			var cid: String = bot_ai.choose_card(view, difficulty)
			return { "type": "ACTION_PLAY_CARD", "card_id": cid }
		PHASE_TRICK_RESOLVE:
			return { "type": "ACTION_NEXT_TRICK" }
		PHASE_ROUND_SUMMARY:
			return { "type": "ACTION_NEXT_ROUND" }
		_:
			return { "type": "ACTION_NEXT_ROUND" }

func serialize_state() -> Dictionary:
	var base := super.serialize_state()
	base["phase"] = phase
	base["round_number"] = round_number
	base["total_rounds"] = total_rounds
	base["dealer_seat"] = dealer_seat
	base["trick_leader_seat"] = trick_leader_seat
	base["trick_number"] = trick_number
	base["trump_card"] = trump_card.duplicate(true)
	base["trump_suit"] = trump_suit
	base["current_trick"] = current_trick.duplicate(true)
	base["winning_trick_index"] = winning_trick_index
	base["last_trick_winner_seat"] = last_trick_winner_seat
	base["bids"] = bids.duplicate(true)
	base["tricks_won"] = tricks_won.duplicate(true)
	base["scores"] = scores.duplicate(true)
	base["scoreboard_rounds"] = scoreboard_rounds.duplicate(true)
	base["table_layout_mode"] = table_layout_mode
	return base

func deserialize_state(data: Dictionary) -> bool:
	if not super.deserialize_state(data):
		return false
	house_rules = WizardHouseRulesScript.new(rules_config)
	phase = str(data.get("phase", PHASE_BIDDING))
	round_number = int(data.get("round_number", 1))
	total_rounds = int(data.get("total_rounds", 15))
	dealer_seat = int(data.get("dealer_seat", 0))
	trick_leader_seat = int(data.get("trick_leader_seat", 0))
	trick_number = int(data.get("trick_number", 1))
	trump_card = data.get("trump_card", {}).duplicate(true)
	trump_suit = str(data.get("trump_suit", ""))
	current_trick = []
	for item in data.get("current_trick", []):
		if item is Dictionary:
			current_trick.append(item.duplicate(true))
	winning_trick_index = int(data.get("winning_trick_index", -1))
	last_trick_winner_seat = int(data.get("last_trick_winner_seat", -1))
	bids = data.get("bids", {}).duplicate(true)
	tricks_won = data.get("tricks_won", {}).duplicate(true)
	scores = data.get("scores", {}).duplicate(true)
	scoreboard_rounds = []
	for r_item in data.get("scoreboard_rounds", []):
		if r_item is Dictionary:
			scoreboard_rounds.append(r_item.duplicate(true))
	set_table_layout_mode(str(data.get("table_layout_mode", TablePlacementPolicyScript.MODE_TRICK_SLOTS)))
	return true
