# test_wizard_cartridge.gd
# TDD Test Suite: WizardCartridge Lifecycle, Phases, House Rules, Serialization & Edge Cases
extends GutTest

const CARTRIDGE_PATH = "res://games/wizard/wizard_cartridge.gd"

func _make_players(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(count):
		out.append({
			"player_id": "p%d" % i,
			"name": "Player %d" % i,
			"seat": i,
			"is_bot": false,
			"reconnect_token": "tok_%d" % i
		})
	return out

func test_full_match_3_to_6_players_fast_mode() -> void:
	var script = load(CARTRIDGE_PATH)
	assert_not_null(script, "WizardCartridge script must exist")

	for p_count in [3, 4, 5, 6]:
		var game = script.new()
		assert_eq(game.get_game_id(), "wizard")
		assert_eq(game.get_min_players(), 3)
		assert_eq(game.get_max_players(), 6)

		game.init_match("m_%d" % p_count, _make_players(p_count), { "round_mode": "fast_5" }, 100 + p_count)
		game.start_round()
		assert_eq(int(game.total_rounds), 5)

		var guard := 0
		while not game.is_match_over() and guard < 2000:
			guard += 1
			var pub: Dictionary = game.get_public_state()
			var phase := str(pub.get("phase", ""))
			var active_id: String = game.get_active_player_id()

			match phase:
				"choosing_trump":
					var res: Dictionary = game.handle_action(active_id, { "type": "ACTION_CHOOSE_TRUMP", "chosen_color": "blue" })
					assert_true(bool(res.get("success", false)))
				"bidding":
					var pv: Dictionary = game.get_player_view(active_id)
					var forb := int(pv.get("forbidden_bid", -1))
					var bid := 1 if forb == 0 else 0
					var res: Dictionary = game.handle_action(active_id, { "type": "ACTION_SUBMIT_BID", "bid": bid })
					assert_true(bool(res.get("success", false)))
				"playing_trick":
					var pv: Dictionary = game.get_player_view(active_id)
					var hand: Array = pv.get("hand", [])
					var chosen_id := ""
					for c in hand:
						if bool(c.get("playable", false)):
							chosen_id = str(c.get("id", ""))
							break
					assert_false(chosen_id.is_empty(), "Active player must always have at least 1 playable card")
					var res: Dictionary = game.handle_action(active_id, {
						"type": "ACTION_PLAY_CARD",
						"card_id": chosen_id,
						"throw_vector": { "dx": 0.4, "dy": 0.7, "speed": 0.8, "spin": 0.2, "is_swipe": true }
					})
					assert_true(bool(res.get("success", false)))
				"trick_resolve":
					var res: Dictionary = game.handle_action(active_id, { "type": "ACTION_NEXT_TRICK" })
					assert_true(bool(res.get("success", false)))
				"round_summary":
					var res: Dictionary = game.handle_action(active_id, { "type": "ACTION_NEXT_ROUND" })
					assert_true(bool(res.get("success", false)))
				_:
					fail_test("Unexpected phase: %s" % phase)

		assert_true(game.is_match_over(), "%d-player match must complete within guard limit" % p_count)
		var final_pub: Dictionary = game.get_public_state()
		assert_eq(int(final_pub.get("scoreboard", {}).get("rounds", []).size()), 5)

func test_forbidden_bid_sum_blocks_exact_sum_for_last_bidder() -> void:
	var game = load(CARTRIDGE_PATH).new()
	game.init_match("m_forb", _make_players(3), { "forbidden_bid_sum": true, "no_trump_game": true }, 55)
	game.start_round()
	assert_eq(game.phase, "bidding")

	# Round 1: dealer is seat 0, so bidding order is p1 -> p2 -> p0
	assert_eq(game.get_active_player_id(), "p1")
	assert_true(bool(game.handle_action("p1", { "type": "ACTION_SUBMIT_BID", "bid": 0 }).get("success", false)))
	assert_true(bool(game.handle_action("p2", { "type": "ACTION_SUBMIT_BID", "bid": 0 }).get("success", false)))

	# Last bidder p0 cannot bid 1 (0+0+1 == 1 == round_number)
	var pv_p0: Dictionary = game.get_player_view("p0")
	assert_eq(int(pv_p0.get("forbidden_bid", -1)), 1)
	var bad_res: Dictionary = game.handle_action("p0", { "type": "ACTION_SUBMIT_BID", "bid": 1 })
	assert_false(bool(bad_res.get("success", true)), "Forbidden bid must be rejected")
	var good_res: Dictionary = game.handle_action("p0", { "type": "ACTION_SUBMIT_BID", "bid": 0 })
	assert_true(bool(good_res.get("success", false)))
	assert_eq(game.phase, "playing_trick")

func test_wizard_trump_and_allow_none_and_secret_bidding() -> void:
	var game = load(CARTRIDGE_PATH).new()
	game.init_match("m_wiz", _make_players(3), {
		"wizard_trump_allow_none": true,
		"secret_bidding": true,
		"forbidden_bid_sum": true # conflicted with secret_bidding -> ignored
	}, 12)
	game.debug_setup_round(1, 0, { "id": "w_trump", "color": "wild", "value": "wizard" }, {
		"p0": [{ "id": "p0_b5", "color": "blue", "value": "5" }],
		"p1": [{ "id": "p1_r9", "color": "red", "value": "9" }],
		"p2": [{ "id": "p2_g2", "color": "green", "value": "2" }]
	})
	assert_eq(game.phase, "choosing_trump")
	assert_eq(game.get_active_player_id(), "p0")

	# Non-dealer rejected
	assert_false(bool(game.handle_action("p1", { "type": "ACTION_CHOOSE_TRUMP", "chosen_color": "red" }).get("success", true)))
	# Dealer picks "none" (allowed by house rule)
	assert_true(bool(game.handle_action("p0", { "type": "ACTION_CHOOSE_TRUMP", "chosen_color": "none" }).get("success", false)))
	assert_eq(game.trump_suit, "")
	assert_eq(game.phase, "bidding")

	# Secret bidding: players can submit in any order simultaneously
	assert_true(bool(game.handle_action("p2", { "type": "ACTION_SUBMIT_BID", "bid": 1 }).get("success", false)))
	assert_true(bool(game.handle_action("p0", { "type": "ACTION_SUBMIT_BID", "bid": 0 }).get("success", false)))
	# Duplicate bid rejected
	assert_false(bool(game.handle_action("p0", { "type": "ACTION_SUBMIT_BID", "bid": 1 }).get("success", true)))
	# Final bid reveals all and starts playing_trick
	assert_true(bool(game.handle_action("p1", { "type": "ACTION_SUBMIT_BID", "bid": 0 }).get("success", false)))
	assert_eq(game.phase, "playing_trick")

func test_serialize_deserialize_and_timeout_and_rules_book() -> void:
	var game = load(CARTRIDGE_PATH).new()
	game.init_match("m_ser", _make_players(4), { "round_mode": "short_10" }, 99)
	game.start_round()

	if game.phase == "choosing_trump":
		game.handle_action(game.get_active_player_id(), { "type": "ACTION_CHOOSE_TRUMP", "chosen_color": "green" })

	var snap: Dictionary = game.serialize_state()
	var restored = load(CARTRIDGE_PATH).new()
	assert_true(restored.deserialize_state(snap))
	assert_eq(restored.match_id, "m_ser")
	assert_eq(restored.round_number, game.round_number)
	assert_eq(restored.phase, game.phase)

	# Timeout automatically advances turn cleanly
	var before_active: String = restored.get_active_player_id()
	var t_res: Dictionary = restored.handle_timeout()
	assert_true(bool(t_res.get("success", false)))
	assert_ne(restored.get_active_player_id(), before_active)

	var rb: Dictionary = game.get_rules_book()
	assert_eq(str(rb.get("game_id", "")), "wizard")
	assert_gt(rb.get("quickstart", []).size(), 0)
	assert_gt(rb.get("special_cards", []).size(), 0)
	assert_gt(rb.get("house_rules", []).size(), 0)
