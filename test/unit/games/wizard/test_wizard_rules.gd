# test_wizard_rules.gd
# TDD Test Suite: Official Wizard Rules (60-card deck, follow-suit, trick winner, scoring)
extends GutTest

const RULES_PATH = "res://games/wizard/wizard_rules.gd"

func test_build_deck_has_exact_60_wizard_cards() -> void:
	var rules = load(RULES_PATH)
	assert_not_null(rules, "WizardRules script must exist")
	var deck: Array = rules.build_deck()
	assert_eq(deck.size(), 60, "Wizard deck must have exactly 60 cards")

	var counts_by_color := { "blue": 0, "green": 0, "red": 0, "yellow": 0, "wild": 0 }
	var wizard_count := 0
	var jester_count := 0
	var seen_ids := {}

	for c in deck:
		var cid := str(c.get("id", ""))
		assert_false(cid.is_empty(), "Every card must have a non-empty id")
		assert_false(seen_ids.has(cid), "Card IDs must be unique: %s" % cid)
		seen_ids[cid] = true
		var col := str(c.get("color", ""))
		var val := str(c.get("value", ""))
		assert_true(counts_by_color.has(col), "Unexpected card color: %s" % col)
		counts_by_color[col] += 1
		if val == "wizard":
			wizard_count += 1
		elif val == "jester":
			jester_count += 1
		else:
			var num := int(val)
			assert_gte(num, 1)
			assert_lte(num, 13)

	assert_eq(counts_by_color["blue"], 13)
	assert_eq(counts_by_color["green"], 13)
	assert_eq(counts_by_color["red"], 13)
	assert_eq(counts_by_color["yellow"], 13)
	assert_eq(wizard_count, 4)
	assert_eq(jester_count, 4)

func test_total_rounds_by_player_count_and_modes() -> void:
	var rules = load(RULES_PATH)
	assert_eq(int(rules.compute_total_rounds(3, "full", 10)), 20)
	assert_eq(int(rules.compute_total_rounds(4, "full", 10)), 15)
	assert_eq(int(rules.compute_total_rounds(5, "full", 10)), 12)
	assert_eq(int(rules.compute_total_rounds(6, "full", 10)), 10)
	assert_eq(int(rules.compute_total_rounds(4, "short_10", 10)), 10)
	assert_eq(int(rules.compute_total_rounds(4, "fast_5", 10)), 5)
	assert_eq(int(rules.compute_total_rounds(6, "custom", 99)), 10, "Custom rounds must clamp to max 60/players")
	assert_eq(int(rules.compute_total_rounds(4, "custom", -3)), 1, "Custom rounds must clamp to min 1")

func test_follow_suit_and_special_card_rules() -> void:
	var rules = load(RULES_PATH)
	var hand := [
		{ "id": "b5", "color": "blue", "value": "5" },
		{ "id": "r10", "color": "red", "value": "10" },
		{ "id": "wiz", "color": "wild", "value": "wizard" },
		{ "id": "jes", "color": "wild", "value": "jester" }
	]

	# Lead suit is blue: must play blue, wizard, or jester (NOT red)
	var trick_blue := [{ "player_id": "p0", "seat": 0, "card": { "color": "blue", "value": "9" } }]
	assert_true(bool(rules.is_card_playable(hand[0], hand, trick_blue)))
	assert_false(bool(rules.is_card_playable(hand[1], hand, trick_blue)), "Cannot play red when holding blue lead suit")
	assert_true(bool(rules.is_card_playable(hand[2], hand, trick_blue)), "Wizard is always playable")
	assert_true(bool(rules.is_card_playable(hand[3], hand, trick_blue)), "Jester is always playable")

	# Lead is Jester followed by Red: Red becomes lead suit
	var trick_jester_red := [
		{ "player_id": "p0", "seat": 0, "card": { "color": "wild", "value": "jester" } },
		{ "player_id": "p1", "seat": 1, "card": { "color": "red", "value": "4" } }
	]
	assert_false(bool(rules.is_card_playable(hand[0], hand, trick_jester_red)), "Must follow red after jester + red")
	assert_true(bool(rules.is_card_playable(hand[1], hand, trick_jester_red)))

	# Lead is Wizard: NO follow-suit requirement for the rest of the trick
	var trick_wiz := [
		{ "player_id": "p0", "seat": 0, "card": { "color": "wild", "value": "wizard" } },
		{ "player_id": "p1", "seat": 1, "card": { "color": "blue", "value": "13" } }
	]
	assert_true(bool(rules.is_card_playable(hand[1], hand, trick_wiz)), "Wizard-led trick has no follow-suit restriction")

	# Empty or invalid card is never playable
	assert_false(bool(rules.is_card_playable({}, hand, [])))

func test_determine_trick_winner_official_and_variants() -> void:
	var rules = load(RULES_PATH)

	# 1. First Wizard wins over second Wizard and high trump
	var t_wizards := [
		{ "player_id": "p0", "seat": 0, "card": { "color": "red", "value": "13" } },
		{ "player_id": "p1", "seat": 1, "card": { "color": "wild", "value": "wizard" } },
		{ "player_id": "p2", "seat": 2, "card": { "color": "wild", "value": "wizard" } }
	]
	var w_first: Dictionary = rules.determine_trick_winner(t_wizards, "red", {})
	assert_eq(int(w_first.get("winner_index", -1)), 1)
	assert_eq(str(w_first.get("winner_player_id", "")), "p1")

	# Variant: wizard_last_wins -> second Wizard wins
	var w_last: Dictionary = rules.determine_trick_winner(t_wizards, "red", { "wizard_last_wins": true })
	assert_eq(int(w_last.get("winner_index", -1)), 2)
	assert_eq(str(w_last.get("winner_player_id", "")), "p2")

	# 2. Highest Trump beats higher lead suit
	var t_trump := [
		{ "player_id": "p0", "seat": 0, "card": { "color": "blue", "value": "13" } },
		{ "player_id": "p1", "seat": 1, "card": { "color": "green", "value": "2" } },
		{ "player_id": "p2", "seat": 2, "card": { "color": "green", "value": "7" } }
	]
	var w_trump: Dictionary = rules.determine_trick_winner(t_trump, "green", {})
	assert_eq(int(w_trump.get("winner_index", -1)), 2)

	# 3. Highest Lead Suit beats off-suit 13 when no trump
	var t_lead := [
		{ "player_id": "p0", "seat": 0, "card": { "color": "yellow", "value": "3" } },
		{ "player_id": "p1", "seat": 1, "card": { "color": "blue", "value": "13" } },
		{ "player_id": "p2", "seat": 2, "card": { "color": "yellow", "value": "9" } }
	]
	var w_lead: Dictionary = rules.determine_trick_winner(t_lead, "red", {})
	assert_eq(int(w_lead.get("winner_index", -1)), 2)

	# 4. All Jesters: first jester wins by default; last jester wins with jester_last_wins
	var t_jesters := [
		{ "player_id": "p0", "seat": 0, "card": { "color": "wild", "value": "jester" } },
		{ "player_id": "p1", "seat": 1, "card": { "color": "wild", "value": "jester" } },
		{ "player_id": "p2", "seat": 2, "card": { "color": "wild", "value": "jester" } }
	]
	var w_j_first: Dictionary = rules.determine_trick_winner(t_jesters, "blue", {})
	assert_eq(int(w_j_first.get("winner_index", -1)), 0)
	var w_j_last: Dictionary = rules.determine_trick_winner(t_jesters, "blue", { "jester_last_wins": true })
	assert_eq(int(w_j_last.get("winner_index", -1)), 2)

func test_calculate_round_score() -> void:
	var rules = load(RULES_PATH)
	assert_eq(int(rules.calculate_round_score(0, 0, {})), 20)
	assert_eq(int(rules.calculate_round_score(3, 3, {})), 50)
	assert_eq(int(rules.calculate_round_score(2, 0, {})), -20)
	assert_eq(int(rules.calculate_round_score(1, 4, {})), -30)
	assert_eq(int(rules.calculate_round_score(0, 0, { "double_zero_bonus": true })), 40)
	assert_eq(int(rules.calculate_round_score(2, 2, { "double_zero_bonus": true })), 40)
