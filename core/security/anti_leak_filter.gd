# anti_leak_filter.gd
# Host-Authoritative Anti-Leak State Projection Filter
class_name AntiLeakFilter
extends RefCounted

const TablePlacementPolicyScript = preload("res://core/visuals/table_placement_policy.gd")

static func _sanitize_public_card(raw_card: Variant) -> Dictionary:
	if not (raw_card is Dictionary) or raw_card.is_empty():
		return {}
	var card: Dictionary = raw_card
	var out: Dictionary = {
		"color": str(card.get("color", "")),
		"value": str(card.get("value", ""))
	}
	if card.has("name"):
		out["name"] = str(card["name"])
	if card.has("action"):
		out["action"] = card["action"]
	if card.has("chosen_color"):
		out["chosen_color"] = card["chosen_color"]
	if card.has("placement") and card["placement"] is Dictionary:
		var clean_pl := TablePlacementPolicyScript.sanitize_placement(card["placement"])
		if not clean_pl.is_empty():
			out["placement"] = clean_pl
	return out

## Projects the public table state for shared displays / spectators / broadcasts.
## Guarantees ZERO leaks of hidden draw pile ordering, upcoming cards, or player hands.
static func filter_public_state(game: Object) -> Dictionary:
	var match_id = str(game.get("match_id")) if game.get("match_id") != null else ""
	var status = str(game.get("status")) if game.get("status") != null else "in_progress"

	var draw_count = 0
	if game.has_method("get_draw_pile_count"):
		draw_count = game.get_draw_pile_count()
	elif "draw_pile" in game and game.draw_pile is Array:
		draw_count = game.draw_pile.size()

	var turn_seat = 0
	if "current_turn_seat" in game:
		turn_seat = game.current_turn_seat
	elif "turn_seat" in game:
		turn_seat = game.turn_seat
	elif "active_seat" in game:
		turn_seat = game.active_seat

	var direction = 1
	if "direction" in game:
		direction = game.direction

	var raw_top = {}
	if game.has_method("get_top_discard"):
		raw_top = game.get_top_discard()
	elif "top_discard" in game and game.top_discard != null:
		raw_top = game.top_discard
	elif "discard_pile" in game and game.discard_pile is Array and game.discard_pile.size() > 0:
		raw_top = game.discard_pile.back()

	var sanitized_top := _sanitize_public_card(raw_top)

	var recent_discards: Array[Dictionary] = []
	if "discard_pile" in game and game.discard_pile is Array:
		var pile_arr: Array = game.discard_pile
		var start_idx := maxi(0, pile_arr.size() - 5)
		for idx in range(start_idx, pile_arr.size()):
			var sc := _sanitize_public_card(pile_arr[idx])
			if not sc.is_empty():
				recent_discards.append(sc)
	elif not sanitized_top.is_empty():
		recent_discards.append(sanitized_top.duplicate(true))

	var table_layout_mode := "pile_scatter"
	if game.has_method("get_table_placement_config"):
		var cfg = game.get_table_placement_config()
		if cfg is Dictionary:
			table_layout_mode = str(cfg.get("mode", "pile_scatter"))

	var is_flip_mode := false
	if "rules_config" in game and game.rules_config is Dictionary:
		is_flip_mode = bool(game.rules_config.get("expansion_flip", false))
	var current_side := "light"
	if "active_side" in game:
		var s := str(game.active_side).to_lower()
		if s == "dark" or s == "light":
			current_side = s
	var opp_side := "dark" if current_side == "light" else "light"
	var opp_color_key := opp_side + "_color"
	var opp_val_key := opp_side + "_value"

	var player_summaries: Array[Dictionary] = []
	if "players" in game and game.players is Array:
		for p in game.players:
			if p is Dictionary:
				var p_id = str(p.get("player_id", ""))
				var raw_p_hand: Array = []
				var card_count = 0
				if "player_hands" in game and game.player_hands is Dictionary and game.player_hands.has(p_id):
					raw_p_hand = game.player_hands[p_id]
					card_count = raw_p_hand.size()
				elif "hands" in game and game.hands is Dictionary and game.hands.has(p_id):
					raw_p_hand = game.hands[p_id]
					card_count = raw_p_hand.size()
				elif game.has_method("get_player_card_count"):
					card_count = game.get_player_card_count(p_id)
				elif p.has("card_count"):
					card_count = int(p.get("card_count", 0))

				var summary = {
					"seat": int(p.get("seat", 0)),
					"name": str(p.get("name", "")),
					"card_count": int(card_count),
					"called_uno": bool(p.get("called_uno", false)),
					"uno_catchable": bool(p.get("uno_catchable", false)),
					"is_bot": bool(p.get("is_bot", false)),
					"eliminated": bool(p.get("eliminated", false))
				}
				if is_flip_mode:
					var backs: Array[Dictionary] = []
					for hc in raw_p_hand:
						if hc is Dictionary:
							var bc := str(hc.get(opp_color_key, "wild"))
							var bv := str(hc.get(opp_val_key, ""))
							if bv.is_empty():
								bv = str(hc.get("value", ""))
							backs.append({
								"color": bc,
								"value": bv,
								"side": opp_side
							})
					summary["visible_backs"] = backs
				player_summaries.append(summary)

	var pub_state = {
		"match_id": match_id,
		"game_id": game.get_game_id() if game.has_method("get_game_id") else "",
		"status": status,
		"draw_pile_count": int(draw_count),
		"top_discard": sanitized_top,
		"recent_discards": recent_discards,
		"table_layout_mode": table_layout_mode,
		"turn_seat": int(turn_seat),
		"current_turn_seat": int(turn_seat),
		"direction": int(direction),
		"players": player_summaries
	}

	if "active_color" in game and not str(game.active_color).is_empty():
		pub_state["active_color"] = str(game.active_color)
	if "pending_penalty_draws" in game:
		pub_state["pending_penalty_draws"] = int(game.pending_penalty_draws)
	if "active_side" in game:
		pub_state["active_side"] = str(game.active_side)
	if "mercy_hand_limit" in game:
		pub_state["mercy_hand_limit"] = int(game.mercy_hand_limit)
	if game.has_method("get_rules_book"):
		var rb = game.get_rules_book()
		if rb is Dictionary and not rb.is_empty():
			pub_state["rules_book"] = rb.duplicate(true)
	if game.has_method("get_extra_public_state"):
		var extra_pub = game.get_extra_public_state()
		if extra_pub is Dictionary:
			for k in extra_pub.keys():
				pub_state[k] = extra_pub[k]

	return pub_state

## Projects the private player view for the requesting player.
## Includes requesting player's real cards with playability flags,
## while strictly masking all opponents as dummy tokens: [{ "masked": true }].
static func filter_player_view(game: Object, player_id: String) -> Dictionary:
	var view = filter_public_state(game)
	view["my_player_id"] = player_id

	var my_seat = -1
	if "players" in game and game.players is Array:
		for p in game.players:
			if p is Dictionary and str(p.get("player_id", "")) == player_id:
				my_seat = int(p.get("seat", -1))
				break
	var turn_seat_i := int(view.get("turn_seat", -1))
	view["my_seat"] = my_seat
	view["is_my_turn"] = (my_seat >= 0 and my_seat == turn_seat_i)
	if game.has_method("can_challenge_plus_four"):
		view["can_challenge_plus_four"] = bool(game.can_challenge_plus_four(player_id))
	else:
		view["can_challenge_plus_four"] = false
	if game.has_method("can_call_uno"):
		view["can_call_uno"] = bool(game.can_call_uno(player_id))
	else:
		view["can_call_uno"] = false
	var my_p_dict: Dictionary = {}
	if "players" in game and game.players is Array:
		for p in game.players:
			if p is Dictionary and str(p.get("player_id", "")) == player_id:
				my_p_dict = p
				break
	view["must_play_after_uno"] = bool(my_p_dict.get("must_play_after_uno", false))
	var ji_ids: Array[String] = []
	if game.has_method("get_jump_in_cards"):
		for jc in game.get_jump_in_cards(player_id):
			if jc is Dictionary:
				var jid := str(jc.get("id", jc.get("uid", "")))
				if not jid.is_empty():
					ji_ids.append(jid)
	view["jump_in_card_ids"] = ji_ids

	var raw_hand: Array = []
	if game.has_method("get_player_hand"):
		raw_hand = game.get_player_hand(player_id)
	elif "player_hands" in game and game.player_hands is Dictionary:
		raw_hand = game.player_hands.get(player_id, [])
	elif "hands" in game and game.hands is Dictionary:
		raw_hand = game.hands.get(player_id, [])

	var mask_own_hand := false
	if game.has_method("should_mask_own_hand"):
		mask_own_hand = bool(game.should_mask_own_hand(player_id))

	var sanitized_hand: Array[Dictionary] = []
	for card in raw_hand:
		if card is Dictionary:
			var card_id = str(card.get("id", card.get("uid", "")))
			var card_uid = str(card.get("uid", card.get("id", "")))
			var is_playable = false
			if game.has_method("is_card_playable_for_player"):
				is_playable = bool(game.is_card_playable_for_player(player_id, card))
			elif game.has_method("is_card_playable"):
				is_playable = game.is_card_playable(card)

			if mask_own_hand:
				sanitized_hand.append({
					"id": card_id,
					"uid": card_uid,
					"masked": true,
					"blind_own": true,
					"playable": bool(is_playable)
				})
				continue

			var clean_card = {
				"id": card_id,
				"uid": card_uid,
				"color": str(card.get("color", "")),
				"value": str(card.get("value", "")),
				"playable": bool(is_playable)
			}
			if card.has("name"):
				clean_card["name"] = str(card["name"])
			if card.has("is_custom"):
				clean_card["is_custom"] = bool(card["is_custom"])
			if card.has("custom_id"):
				clean_card["custom_id"] = str(card["custom_id"])
			if card.has("action"):
				clean_card["action"] = card["action"]
			if card.has("actions"):
				clean_card["actions"] = card["actions"]
			if card.has("custom_action"):
				clean_card["custom_action"] = card["custom_action"]
			if card.has("texture_path"):
				clean_card["texture_path"] = card["texture_path"]
			if card.has("face_texture"):
				clean_card["face_texture"] = card["face_texture"]
			sanitized_hand.append(clean_card)

	view["hand"] = sanitized_hand
	view["my_hand"] = sanitized_hand

	var opponent_hands: Dictionary = {}
	if "players" in game and game.players is Array:
		for p in game.players:
			if p is Dictionary:
				var p_id = str(p.get("player_id", ""))
				if p_id != player_id:
					var opp_seat = int(p.get("seat", 0))
					var opp_count = 0
					if game.has_method("get_player_card_count"):
						opp_count = game.get_player_card_count(p_id)
					elif "player_hands" in game and game.player_hands is Dictionary and game.player_hands.has(p_id):
						opp_count = game.player_hands[p_id].size()
					elif "hands" in game and game.hands is Dictionary and game.hands.has(p_id):
						opp_count = game.hands[p_id].size()
					elif p.has("card_count"):
						opp_count = int(p.get("card_count", 0))

					var tokens: Array[Dictionary] = []
					for _i in range(opp_count):
						tokens.append({ "masked": true })
					opponent_hands["seat_%d" % opp_seat] = tokens

	view["opponent_hands"] = opponent_hands
	if game.has_method("get_extra_player_view"):
		var extra_pv = game.get_extra_player_view(player_id)
		if extra_pv is Dictionary:
			for k in extra_pv.keys():
				view[k] = extra_pv[k]
	return view
