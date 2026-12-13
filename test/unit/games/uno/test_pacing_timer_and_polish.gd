# test_pacing_timer_and_polish.gd
# Strict TDD Suite: Balanced High-Quality Glow, Upgraded Radial Color Wheel,
# Console Draw Pacing + Live Counter, Fair Remote Human Jump-In Bot Pause & Turn Timer
extends GutTest

const UNO_GAME_SCENE = "res://games/uno/ui/uno_game.tscn"
const UNO_CARTRIDGE_PATH = "res://games/uno/uno_cartridge.gd"
const RADIAL_WHEEL_PATH = "res://games/uno/ui/radial_color_wheel.gd"
const ANIMATOR_PATH = "res://core/visuals/card_flight_animator.gd"

func test_high_quality_glow_does_not_overexpose_cards() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)
	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"quality": "high",
		"bot_speed": "instant"
	})

	var t = game.active_table_3d
	assert_not_null(t)
	var env: Environment = t.world_env.environment
	assert_true(env.glow_enabled, "High quality keeps subtle glow enabled")
	assert_true(env.ssao_enabled, "High quality keeps SSAO enabled")
	assert_gte(env.glow_hdr_threshold, 1.25, "Glow HDR threshold must protect white card borders from blowing out")
	assert_lte(env.glow_intensity, 0.40, "Glow intensity must stay subtle and crisp")
	assert_lte(env.glow_bloom, 0.08, "Glow bloom must not wash out card numbers")

func test_upgraded_radial_color_wheel_labels_and_selection() -> void:
	var WheelScript = load(RADIAL_WHEEL_PATH)
	var wheel = WheelScript.new()
	add_child_autofree(wheel)

	var light_q: Array = wheel.LIGHT_QUADRANTS
	assert_eq(light_q.size(), 4)
	var ids: Array[String] = []
	for q in light_q:
		ids.append(str(q.get("id", "")))
		assert_has(q, "sym", "Each quadrant should provide a colorblind symbol")
		assert_has(q, "color_dark", "Each quadrant should provide gradient shading")
		assert_has(q, "name", "Each quadrant should provide clean display name")
	assert_has(ids, "red")
	assert_has(ids, "blue")
	assert_has(ids, "green")
	assert_has(ids, "yellow")

	var selected := []
	wheel.color_selected.connect(func(c: String): selected.append(c))
	wheel.open_wheel()
	wheel.choose_color("blue")
	assert_eq(selected, ["blue"])

func test_console_pacing_and_remote_human_reaction_pause() -> void:
	var AnimScript = load(ANIMATOR_PATH)
	var anim = AnimScript.new()
	add_child_autofree(anim)
	anim.set_speed_mode("normal")
	assert_gte(anim.get_flight_duration(), 0.34, "Normal card flight should feel deliberate like console UNO")
	assert_gte(anim.get_bot_delay(), 1.0, "Normal bot delay should give humans breathing room")

	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)
	var players: Array[Dictionary] = [
		{ "player_id": "p0", "seat": 0, "name": "Host", "is_bot": false, "is_remote": false },
		{ "player_id": "web_1", "seat": 1, "name": "Handy", "is_bot": false, "is_remote": true },
		{ "player_id": "bot_2", "seat": 2, "name": "Bot 2", "is_bot": true, "is_remote": false }
	]
	game.configure_match({
		"mode": "lan_host",
		"player_count": 3,
		"players": players,
		"bot_speed": "normal",
		"rules": { "jump_in": true }
	})

	game.cartridge.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"current_turn_seat": 2,
		"player_hands": {
			"p0": [{ "id": "p0_1", "uid": "p0_1", "color": "blue", "value": "9" }],
			"web_1": [{ "id": "w_ji", "uid": "w_ji", "color": "red", "value": "5" }],
			"bot_2": [{ "id": "b_1", "uid": "b_1", "color": "red", "value": "8" }]
		}
	})
	game.refresh_display()

	assert_true(game._has_any_human_reaction_opportunity(), "Remote mobile Jump-In card must pause bot turns")
	assert_gte(game._compute_next_bot_delay(), 2.4, "Bot must wait long enough for remote player to tap Jump-In")
	assert_not_null(game.draw_counter_panel, "Draw counter overlay panel must exist for multi-card draws")
	assert_not_null(game.draw_counter_label, "Draw counter overlay label must exist")

func test_turn_timeout_random_plays_card_with_auto_wild_or_draws() -> void:
	var UnoCartridge = load(UNO_CARTRIDGE_PATH)
	var players: Array[Dictionary] = [
		{ "player_id": "p0", "seat": 0, "name": "Alice", "is_bot": false },
		{ "player_id": "p1", "seat": 1, "name": "Bob", "is_bot": false }
	]

	# Case 1: Only a Wild card is playable -> plays it AND selects a valid color automatically
	var cart1 = UnoCartridge.new()
	cart1.init_match("m_to_wild", players, {}, 123)
	cart1.start_round()
	cart1.debug_set_state({
		"top_discard": { "id": "top_r5", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"player_hands": {
			"p0": [
				{ "id": "b1", "uid": "b1", "color": "blue", "value": "1" },
				{ "id": "w1", "uid": "w1", "color": "wild", "value": "wild" }
			],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "green", "value": "2" }]
		}
	})
	var r1: Dictionary = cart1.handle_turn_timeout_random()
	assert_true(r1.get("success", false), "Timeout random play with wild card must succeed")
	assert_eq(str(r1.get("auto_action", "")), "play")
	assert_eq(cart1.get_player_card_count("p0"), 1, "Wild card must be played out of hand")
	assert_has(["red", "blue", "green", "yellow"], cart1.active_color, "Timeout Wild play must automatically pick a valid color")
	assert_eq(cart1.current_turn_seat, 1)

	# Case 2: Playable matching card -> plays a matching card
	var cart2 = UnoCartridge.new()
	cart2.init_match("m_to_match", players, {}, 456)
	cart2.start_round()
	cart2.debug_set_state({
		"top_discard": { "id": "top_r5", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"player_hands": {
			"p0": [
				{ "id": "b1", "uid": "b1", "color": "blue", "value": "1" },
				{ "id": "r8", "uid": "r8", "color": "red", "value": "8" }
			],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "green", "value": "2" }]
		}
	})
	var r2: Dictionary = cart2.handle_turn_timeout_random()
	assert_true(r2.get("success", false))
	assert_eq(str(r2.get("auto_action", "")), "play")
	assert_eq(str(cart2.get_top_discard().get("id", "")), "r8")

	# Case 3: No playable cards -> draws automatically
	var cart3 = UnoCartridge.new()
	cart3.init_match("m_to_draw", players, {}, 789)
	cart3.start_round()
	cart3.debug_set_state({
		"top_discard": { "id": "top_r5", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"player_hands": {
			"p0": [{ "id": "b1", "uid": "b1", "color": "blue", "value": "1" }],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "green", "value": "2" }]
		}
	})
	var r3: Dictionary = cart3.handle_turn_timeout_random()
	assert_true(r3.get("success", false))
	assert_eq(str(r3.get("auto_action", "")), "draw")
	assert_eq(cart3.get_player_card_count("p0"), 2)
	assert_eq(cart3.current_turn_seat, 1)

func test_uno_game_turn_timer_panel_and_expiry_triggers_auto_move() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)
	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"bot_speed": "instant",
		"turn_time_limit": 15
	})

	assert_almost_eq(game.turn_time_limit_sec, 15.0, 0.01)
	assert_not_null(game.turn_timer_panel, "Turn timer HUD panel must exist")
	game.refresh_display()
	assert_true(game.turn_timer_panel.visible, "Turn timer HUD panel must be visible when turn_time_limit > 0")

	game.cartridge.debug_set_state({
		"top_discard": { "id": "top_r5", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"player_hands": {
			"p0": [{ "id": "r9", "uid": "r9", "color": "red", "value": "9" }],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "green", "value": "2" }]
		}
	})
	game._on_turn_time_expired()
	assert_true(game.cartridge.is_round_over(), "Auto-playing p0's last playable card on timeout wins cleanly")
