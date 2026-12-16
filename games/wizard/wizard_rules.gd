# wizard_rules.gd
# Pure Deterministic Official Rules Engine for Zauber-Stiche (Wizard)
class_name WizardRules
extends RefCounted

const SUITS: Array[String] = ["blue", "green", "red", "yellow"]

static func build_deck() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	var seq := 0
	for suit in SUITS:
		for val in range(1, 14):
			seq += 1
			var cid := "wiz_%s_%d_%d" % [suit, val, seq]
			deck.append({
				"id": cid,
				"uid": cid,
				"color": suit,
				"value": str(val)
			})
	for i in range(4):
		seq += 1
		var wid := "wiz_wizard_%d_%d" % [i + 1, seq]
		deck.append({
			"id": wid,
			"uid": wid,
			"color": "wild",
			"value": "wizard"
		})
	for i in range(4):
		seq += 1
		var jid := "wiz_jester_%d_%d" % [i + 1, seq]
		deck.append({
			"id": jid,
			"uid": jid,
			"color": "wild",
			"value": "jester"
		})
	return deck

static func compute_total_rounds(player_count: int, round_mode: String = "full", custom_rounds: int = 10) -> int:
	var pc := clampi(player_count, 3, 6)
	var max_rounds := 60 / pc
	match round_mode:
		"short_10":
			return mini(10, max_rounds)
		"fast_5":
			return mini(5, max_rounds)
		"custom":
			return clampi(custom_rounds, 1, max_rounds)
		_:
			return max_rounds

static func _extract_card(entry: Variant) -> Dictionary:
	if entry is Dictionary:
		if entry.has("card") and entry["card"] is Dictionary:
			return entry["card"]
		return entry
	return {}

static func determine_lead_suit(trick_cards: Array) -> String:
	if trick_cards.is_empty():
		return ""
	var first_card := _extract_card(trick_cards[0])
	if str(first_card.get("value", "")) == "wizard":
		return ""
	for entry in trick_cards:
		var c := _extract_card(entry)
		var val := str(c.get("value", ""))
		var col := str(c.get("color", ""))
		if val == "jester":
			continue
		if col in SUITS:
			return col
		if val == "wizard":
			return ""
	return ""

static func is_card_playable(card: Variant, hand: Array, trick_cards: Array) -> bool:
	if not (card is Dictionary) or card.is_empty():
		return false
	var val := str(card.get("value", ""))
	var col := str(card.get("color", ""))
	if val == "wizard" or val == "jester":
		return true

	var lead_suit := determine_lead_suit(trick_cards)
	if lead_suit.is_empty():
		return true
	if col == lead_suit:
		return true

	for h_card in hand:
		if h_card is Dictionary:
			var h_val := str(h_card.get("value", ""))
			var h_col := str(h_card.get("color", ""))
			if h_val != "wizard" and h_val != "jester" and h_col == lead_suit:
				return false
	return true

static func determine_trick_winner(trick_cards: Array, trump_suit: String = "", house_rules: Dictionary = {}) -> Dictionary:
	if trick_cards.is_empty():
		return { "winner_index": -1, "winner_player_id": "", "winner_seat": -1, "winning_card": {} }

	var wizard_last_wins := bool(house_rules.get("wizard_last_wins", false))
	var jester_last_wins := bool(house_rules.get("jester_last_wins", false))

	var wizard_idx := -1
	var best_trump_idx := -1
	var best_trump_val := -1
	var best_lead_idx := -1
	var best_lead_val := -1
	var jester_idx := -1

	var lead_suit := determine_lead_suit(trick_cards)
	var valid_trump := trump_suit in SUITS

	for i in range(trick_cards.size()):
		var c := _extract_card(trick_cards[i])
		var val_str := str(c.get("value", ""))
		var col := str(c.get("color", ""))

		if val_str == "wizard":
			if wizard_idx == -1 or wizard_last_wins:
				wizard_idx = i
			continue

		if val_str == "jester":
			if jester_idx == -1 or jester_last_wins:
				jester_idx = i
			continue

		var num := int(val_str)
		if valid_trump and col == trump_suit:
			if num > best_trump_val:
				best_trump_val = num
				best_trump_idx = i
		elif not lead_suit.is_empty() and col == lead_suit:
			if num > best_lead_val:
				best_lead_val = num
				best_lead_idx = i

	var win_idx := 0
	if wizard_idx != -1:
		win_idx = wizard_idx
	elif best_trump_idx != -1:
		win_idx = best_trump_idx
	elif best_lead_idx != -1:
		win_idx = best_lead_idx
	elif jester_idx != -1:
		win_idx = jester_idx

	var win_entry: Variant = trick_cards[win_idx]
	var win_pid := ""
	var win_seat := win_idx
	if win_entry is Dictionary:
		win_pid = str(win_entry.get("player_id", ""))
		if win_entry.has("seat"):
			win_seat = int(win_entry.get("seat", win_idx))

	return {
		"winner_index": win_idx,
		"winner_player_id": win_pid,
		"winner_seat": win_seat,
		"winning_card": _extract_card(win_entry).duplicate(true)
	}

static func calculate_round_score(bid: int, tricks_won: int, house_rules: Dictionary = {}) -> int:
	var b := maxi(0, bid)
	var w := maxi(0, tricks_won)
	if b == w:
		if b == 0 and bool(house_rules.get("double_zero_bonus", false)):
			return 40
		return 20 + (10 * w)
	return -10 * absi(b - w)

static func compute_forbidden_bid(round_number: int, bids_so_far: Array) -> int:
	var total := 0
	for b in bids_so_far:
		total += int(b)
	var rem := round_number - total
	if rem >= 0 and rem <= round_number:
		return rem
	return -1
