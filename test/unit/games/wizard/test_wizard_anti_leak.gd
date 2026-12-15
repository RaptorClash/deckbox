# test_wizard_anti_leak.gd
# TDD Test Suite: Anti-Leak Security for Wizard (Hands, Draw Pile, Secret Bids, Blind Round 1)
extends GutTest

const CARTRIDGE_PATH = "res://games/wizard/wizard_cartridge.gd"

func _make_players(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(count):
		out.append({ "player_id": "p%d" % i, "name": "P%d" % i, "seat": i, "is_bot": false })
	return out

func test_public_state_never_leaks_hands_or_draw_pile() -> void:
	var game = load(CARTRIDGE_PATH).new()
	game.init_match("m_leak", _make_players(4), {}, 42)
	game.debug_setup_round(2, 0, { "id": "trump_r7", "color": "red", "value": "7" }, {
		"p0": [{ "id": "secret_p0_w", "color": "wild", "value": "wizard" }, { "id": "secret_p0_b4", "color": "blue", "value": "4" }],
		"p1": [{ "id": "secret_p1_g9", "color": "green", "value": "9" }, { "id": "secret_p1_y1", "color": "yellow", "value": "1" }],
		"p2": [{ "id": "secret_p2_r12", "color": "red", "value": "12" }, { "id": "secret_p2_j", "color": "wild", "value": "jester" }],
		"p3": [{ "id": "secret_p3_b13", "color": "blue", "value": "13" }, { "id": "secret_p3_g3", "color": "green", "value": "3" }]
	})

	var pub_dump := JSON.stringify(game.get_public_state())
	for secret in ["secret_p0_w", "secret_p1_g9", "secret_p2_r12", "secret_p3_b13"]:
		assert_false(pub_dump.contains(secret), "Public state leaked card %s" % secret)

	var pv0: Dictionary = game.get_player_view("p0")
	var pv0_dump := JSON.stringify(pv0)
	assert_true(pv0_dump.contains("secret_p0_w"))
	for opp_secret in ["secret_p1_g9", "secret_p2_r12", "secret_p3_b13"]:
		assert_false(pv0_dump.contains(opp_secret), "Player p0 view leaked opponent card %s" % opp_secret)

func test_secret_bidding_hides_bids_until_all_submitted() -> void:
	var game = load(CARTRIDGE_PATH).new()
	game.init_match("m_sec", _make_players(3), { "secret_bidding": true, "no_trump_game": true }, 88)
	game.start_round()

	game.handle_action("p0", { "type": "ACTION_SUBMIT_BID", "bid": 1 })
	var pub_mid: Dictionary = game.get_public_state()
	var players_mid: Array = pub_mid.get("players", [])
	# p0's bid must be hidden (-1) in public state & p1's view while secret bidding is open
	assert_eq(int(players_mid[0].get("bid", -1)), -1, "Public state must hide secret bid until all players submit")
	assert_true(bool(players_mid[0].get("has_bid", false)), "Public state may show that p0 has locked in a bid")

	var pv1: Dictionary = game.get_player_view("p1")
	assert_eq(int(pv1.get("players", [])[0].get("bid", -1)), -1)
	var pv0: Dictionary = game.get_player_view("p0")
	assert_eq(int(pv0.get("my_bid", -1)), 1, "Player p0 can still see their own secret bid")

	game.handle_action("p1", { "type": "ACTION_SUBMIT_BID", "bid": 0 })
	game.handle_action("p2", { "type": "ACTION_SUBMIT_BID", "bid": 0 })
	var pub_done: Dictionary = game.get_public_state()
	assert_eq(int(pub_done.get("players", [])[0].get("bid", -1)), 1, "Bids must be revealed once all players submit")

func test_blind_first_round_masks_own_hand_and_exposes_only_opponents() -> void:
	var game = load(CARTRIDGE_PATH).new()
	game.init_match("m_blind", _make_players(3), { "blind_first_round": true, "no_trump_game": true }, 7)
	game.debug_setup_round(1, 0, {}, {
		"p0": [{ "id": "blind_p0_b11", "color": "blue", "value": "11" }],
		"p1": [{ "id": "blind_p1_r5", "color": "red", "value": "5" }],
		"p2": [{ "id": "blind_p2_wiz", "color": "wild", "value": "wizard" }]
	})

	var pv0: Dictionary = game.get_player_view("p0")
	var hand0: Array = pv0.get("hand", [])
	assert_eq(hand0.size(), 1)
	assert_true(bool(hand0[0].get("masked", false)), "Own card must be masked in blind round 1")
	assert_false(hand0[0].has("color"), "Masked own card must NOT expose color")
	assert_false(hand0[0].has("value"), "Masked own card must NOT expose value")

	var opp_vis: Dictionary = pv0.get("opponent_visible_cards", {})
	assert_false(opp_vis.has("0"), "Must not expose own card in opponent_visible_cards")
	assert_eq(str(opp_vis.get("1", {}).get("value", "")), "5")
	assert_eq(str(opp_vis.get("2", {}).get("value", "")), "wizard")
