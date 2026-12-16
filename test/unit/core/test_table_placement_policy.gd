# test_table_placement_policy.gd
# TDD Test Suite: Extensible Table Placement Policy, Swipe Throw Physics & Anti-Leak Recent Discards
extends GutTest

const POLICY_PATH = "res://core/visuals/table_placement_policy.gd"
const CARTRIDGE_PATH = "res://core/cartridge/game_cartridge.gd"
const UNO_CARTRIDGE_PATH = "res://games/uno/uno_cartridge.gd"
const FILTER_PATH = "res://core/security/anti_leak_filter.gd"

func test_sanitize_throw_vector_clamps_and_handles_adversarial_inputs() -> void:
	var policy = load(POLICY_PATH)
	assert_not_null(policy, "TablePlacementPolicy script must exist")

	# Valid swipe
	var clean_ok: Dictionary = policy.sanitize_throw_vector({
		"dx": 0.75,
		"dy": 0.5,
		"speed": 0.85,
		"spin": -0.4,
		"is_swipe": true
	})
	assert_almost_eq(float(clean_ok["dx"]), 0.75, 0.001)
	assert_almost_eq(float(clean_ok["dy"]), 0.5, 0.001)
	assert_almost_eq(float(clean_ok["speed"]), 0.85, 0.001)
	assert_almost_eq(float(clean_ok["spin"]), -0.4, 0.001)
	assert_true(bool(clean_ok["is_swipe"]))

	# Extreme out-of-range & NaN / Inf values
	var clean_bad: Dictionary = policy.sanitize_throw_vector({
		"dx": 999.0,
		"dy": -99.0,
		"speed": -5.0,
		"spin": NAN,
		"is_swipe": true
	})
	assert_almost_eq(float(clean_bad["dx"]), 1.0, 0.001)
	assert_almost_eq(float(clean_bad["dy"]), -1.0, 0.001)
	assert_almost_eq(float(clean_bad["speed"]), 0.0, 0.001)
	assert_almost_eq(float(clean_bad["spin"]), 0.0, 0.001)

	# Empty dict defaults safely
	var clean_empty: Dictionary = policy.sanitize_throw_vector({})
	assert_false(bool(clean_empty["is_swipe"]))
	assert_almost_eq(float(clean_empty["dx"]), 0.0, 0.001)

func test_pile_scatter_directional_swipe_bias_and_overlap_invariant() -> void:
	var policy = load(POLICY_PATH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	# Right swipe -> positive X landing, positive norm_x, positive curve_x
	var right_p: Dictionary = policy.compute_placement(
		{ "mode": "pile_scatter" },
		{ "dx": 0.9, "dy": 0.7, "speed": 0.85, "spin": 0.5, "is_swipe": true },
		rng,
		0
	)
	assert_eq(str(right_p.get("mode", "")), "pile_scatter")
	assert_gt(float(right_p.get("x", 0.0)), 0.015, "Right swipe must land noticeably right of center")
	assert_gt(float(right_p.get("norm_x", 0.0)), 0.08, "Right swipe norm_x must be positive")
	assert_gt(float(right_p.get("curve_x", 0.0)), 0.05, "Right swipe must produce rightward flight curve")
	assert_true(bool(right_p.get("is_swipe", false)))

	# Left swipe -> negative X landing, negative norm_x, negative curve_x
	var left_p: Dictionary = policy.compute_placement(
		{ "mode": "pile_scatter" },
		{ "dx": -0.9, "dy": 0.7, "speed": 0.85, "spin": -0.5, "is_swipe": true },
		rng,
		0
	)
	assert_lt(float(left_p.get("x", 0.0)), -0.015, "Left swipe must land noticeably left of center")
	assert_lt(float(left_p.get("norm_x", 0.0)), -0.08, "Left swipe norm_x must be negative")
	assert_lt(float(left_p.get("curve_x", 0.0)), -0.05, "Left swipe must produce leftward flight curve")

	# Strict >=50% overlap & bounded yaw invariant across extreme swipes
	for dx_try in [-10.0, -1.0, 0.0, 1.0, 10.0]:
		for dy_try in [-5.0, 0.0, 1.0, 5.0]:
			var p: Dictionary = policy.compute_placement(
				{ "mode": "pile_scatter" },
				{ "dx": dx_try, "dy": dy_try, "speed": 9.0, "spin": dx_try, "is_swipe": true },
				rng,
				0
			)
			assert_lte(absf(float(p["norm_x"])), 0.24, "norm_x must stay within [-0.24, 0.24] for >=50% overlap")
			assert_lte(absf(float(p["norm_y"])), 0.18, "norm_y must stay within [-0.18, 0.18] for >=50% overlap")
			assert_lte(absf(float(p["yaw_deg"])), 22.0, "yaw_deg must stay within [-22, 22]")

func test_click_and_bot_produce_subtle_organic_scatter() -> void:
	var policy = load(POLICY_PATH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001

	var samples: Array[Dictionary] = []
	for i in range(6):
		var p: Dictionary = policy.compute_placement({ "mode": "pile_scatter" }, { "is_swipe": false }, rng, i % 4)
		assert_false(bool(p.get("is_swipe", true)))
		assert_lte(absf(float(p["x"])), 0.018)
		assert_lte(absf(float(p["z"])), 0.015)
		assert_lte(absf(float(p["yaw_deg"])), 12.0)
		samples.append(p)

	# Ensure organic variation (not all identical zeros)
	var distinct_x := {}
	for s in samples:
		distinct_x[snappedf(float(s["x"]), 0.0001)] = true
	assert_gt(distinct_x.size(), 1, "Organic click/bot scatter must vary across cards")

func test_uno_cartridge_attaches_placement_and_anti_leak_projects_recent_discards() -> void:
	var base = load(CARTRIDGE_PATH).new()
	assert_true(base.has_method("get_table_placement_config"))
	assert_eq(str(base.get_table_placement_config().get("mode", "")), "pile_scatter")

	var uno = load(UNO_CARTRIDGE_PATH).new()
	var players: Array[Dictionary] = [
		{ "player_id": "p0", "name": "Alice", "seat": 0, "is_bot": false },
		{ "player_id": "p1", "name": "Bob", "seat": 1, "is_bot": true }
	]
	uno.init_match("m_throw", players, {}, 77)
	uno.start_round()
	uno.debug_set_state({
		"top_discard": { "id": "top_r3", "uid": "top_r3", "color": "red", "value": "3" },
		"current_turn_seat": 0,
		"player_hands": {
			"p0": [
				{ "id": "p0_r7", "uid": "p0_r7", "color": "red", "value": "7" },
				{ "id": "p0_b2", "uid": "p0_b2", "color": "blue", "value": "2" }
			],
			"p1": [{ "id": "secret_p1_b9", "uid": "secret_p1_b9", "color": "blue", "value": "9" }]
		}
	})

	var res: Dictionary = uno.handle_action("p0", {
		"type": "ACTION_PLAY_CARD",
		"card_id": "p0_r7",
		"throw_vector": { "dx": 0.8, "dy": 0.6, "speed": 0.9, "spin": 0.4, "is_swipe": true }
	})
	assert_true(bool(res.get("success", false)))
	var evs: Array = res.get("events", [])
	assert_gt(evs.size(), 0)
	assert_true(evs[0].has("placement"), "CARD_PLAYED event must include synced placement")
	assert_gt(float(evs[0]["placement"].get("norm_x", 0.0)), 0.0)

	var top_card: Dictionary = uno.discard_pile.back()
	assert_true(top_card.has("placement"), "Discarded card must store placement")

	var pub: Dictionary = load(FILTER_PATH).filter_public_state(uno)
	assert_eq(str(pub.get("table_layout_mode", "")), "pile_scatter")
	assert_true(pub["top_discard"].has("placement"), "Public top_discard must expose placement")
	assert_true(pub.has("recent_discards"), "Public state must expose recent_discards stack")
	assert_gte(pub["recent_discards"].size(), 1)
	assert_lte(pub["recent_discards"].size(), 5)

	# Zero leak verification
	var dump := JSON.stringify(pub)
	assert_false(dump.contains("secret_p1_b9"), "Public state must never leak opponent hand card IDs")
	assert_false(dump.contains("p0_r7"), "Public state must strip private card uids/ids from recent_discards")

func test_uno_game_swipe_gesture_and_layered_3d_discard_stack() -> void:
	var uno_scene = load("res://games/uno/ui/uno_game.tscn")
	assert_not_null(uno_scene)
	var game = uno_scene.instantiate()
	add_child_autofree(game)

	# Swipe upward-right builds positive dx swipe vector; tiny tap builds is_swipe = false
	var tap_tv: Dictionary = game._build_throw_vector_from_delta(Vector2(4.0, -3.0), 80)
	assert_false(bool(tap_tv.get("is_swipe", true)))

	var right_swipe_tv: Dictionary = game._build_throw_vector_from_delta(Vector2(140.0, -160.0), 180)
	assert_true(bool(right_swipe_tv.get("is_swipe", false)))
	assert_gt(float(right_swipe_tv.get("dx", 0.0)), 0.5)
	assert_gt(float(right_swipe_tv.get("dy", 0.0)), 0.5)

	# Verify 3D discard stack layers cards with monotonic height & synced placement
	game.configure_match({ "mode": "solo", "player_count": 4, "bot_speed": "instant" })
	game.cartridge.debug_set_state({
		"top_discard": { "id": "t0", "color": "red", "value": "3", "placement": { "x": -0.02, "z": 0.01, "yaw_deg": -8.0 } },
		"active_color": "",
		"current_turn_seat": 0
	})
	game.cartridge.player_hands["p0"] = [
		{ "id": "p0_r5", "uid": "p0_r5", "color": "red", "value": "5" },
		{ "id": "p0_b9", "uid": "p0_b9", "color": "blue", "value": "9" }
	]
	game._play_card("p0_r5", "", { "id": "p0_r5", "color": "red", "value": "5" }, right_swipe_tv)
	var cnt: int = int(game.discard_pile_3d_root.get_child_count())
	assert_gte(cnt, 2, "Discard pile 3D stack must show layered recent cards")
	var under_card: Node3D = game.discard_pile_3d_root.get_child(cnt - 2)
	var top_card: Node3D = game.discard_pile_3d_root.get_child(cnt - 1)
	assert_gt(top_card.position.y, under_card.position.y, "Top card must sit strictly higher than previous card")

func test_trick_slots_supports_3_to_6_players_with_throw_physics() -> void:
	var policy = load(POLICY_PATH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	for p_count in [3, 4, 5, 6]:
		var positions: Array[Vector2] = []
		for seat in range(p_count):
			var pl: Dictionary = policy.compute_placement(
				{ "mode": "trick_slots", "player_count": p_count },
				{ "dx": 0.65, "dy": 0.7, "speed": 0.8, "spin": 0.35, "is_swipe": true },
				rng,
				seat
			)
			assert_eq(str(pl.get("mode", "")), "trick_slots")
			assert_eq(int(pl.get("seat_slot", -1)), seat)
			assert_true(bool(pl.get("is_swipe", false)))
			assert_gt(float(pl.get("arc_height", 0.0)), 0.18)
			assert_ne(float(pl.get("curve_x", 0.0)), 0.0, "Swipe throw must keep flight curve in trick_slots")
			var clean: Dictionary = policy.sanitize_placement(pl)
			assert_eq(str(clean.get("mode", "")), "trick_slots")
			assert_almost_eq(float(clean.get("x", 0.0)), float(pl.get("x", 0.0)), 0.001)
			assert_almost_eq(float(clean.get("z", 0.0)), float(pl.get("z", 0.0)), 0.001)
			positions.append(Vector2(float(pl["x"]), float(pl["z"])))

		# Verify no two seats overlap
		for i in range(p_count):
			for j in range(i + 1, p_count):
				assert_gt(positions[i].distance_to(positions[j]), 0.09, "Seats %d and %d in %d-player trick_slots must be separated" % [i, j, p_count])

func test_trick_row_side_by_side_and_swipe_throw() -> void:
	var policy = load(POLICY_PATH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	assert_eq(policy.MODE_TRICK_ROW, "trick_row")

	var xs: Array[float] = []
	for idx in range(5):
		var pl: Dictionary = policy.compute_placement(
			{ "mode": "trick_row", "player_count": 5, "play_index": idx },
			{ "dx": -0.5, "dy": 0.8, "speed": 0.75, "spin": -0.3, "is_swipe": true },
			rng,
			idx
		)
		assert_eq(str(pl.get("mode", "")), "trick_row")
		assert_eq(int(pl.get("play_index", -1)), idx)
		assert_true(bool(pl.get("is_swipe", false)))
		assert_lte(absf(float(pl.get("z", 0.0))), 0.025, "Row cards stay aligned along horizontal row")
		var clean: Dictionary = policy.sanitize_placement(pl)
		assert_eq(str(clean.get("mode", "")), "trick_row")
		assert_almost_eq(float(clean.get("x", 0.0)), float(pl.get("x", 0.0)), 0.001)
		xs.append(float(pl["x"]))

	for i in range(1, xs.size()):
		assert_gt(xs[i] - xs[i - 1], 0.06, "Row cards must be strictly side-by-side left-to-right")
