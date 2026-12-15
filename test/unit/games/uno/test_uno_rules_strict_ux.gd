extends GutTest

const UnoCartridgeScript = preload("res://games/uno/uno_cartridge.gd")
const UnoBotAiScript = preload("res://games/uno/uno_bot_ai.gd")
const AntiLeakFilterScript = preload("res://core/security/anti_leak_filter.gd")
const RadialColorWheelScript = preload("res://games/uno/ui/radial_color_wheel.gd")
const CardTextureGenScript = preload("res://core/visuals/card_texture_generator.gd")
const TurnFuseBorderPath := "res://games/uno/ui/turn_fuse_border.gd"

func _make_players(count: int = 3) -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for i in range(count):
		arr.append({
			"player_id": "p%d" % i,
			"seat": i,
			"name": "Player %d" % i,
			"is_bot": (i > 0)
		})
	return arr

func test_jump_in_only_allowed_out_of_turn_and_never_on_own_turn() -> void:
	var game = UnoCartridgeScript.new()
	game.init_match("m_ji_strict", _make_players(3), { "jump_in": true }, 42)
	game.start_round()
	game.debug_set_state({
		"top_discard": { "id": "top", "color": "blue", "value": "6" },
		"active_seat": 0,
		"direction": 1,
		"player_hands": {
			"p0": [
				{ "id": "p0_b6", "uid": "p0_b6", "color": "blue", "value": "6" },
				{ "id": "p0_r1", "uid": "p0_r1", "color": "red", "value": "1" }
			],
			"p1": [
				{ "id": "p1_b6", "uid": "p1_b6", "color": "blue", "value": "6" },
				{ "id": "p1_g2", "uid": "p1_g2", "color": "green", "value": "2" }
			],
			"p2": [
				{ "id": "p2_y3", "uid": "p2_y3", "color": "yellow", "value": "3" }
			]
		}
	})

	# Active turn player (p0) must NOT get Jump-In prompt or be able to Jump-In on own turn
	assert_eq(game.get_jump_in_cards("p0").size(), 0, "Active player must NOT see Jump-In cards on own turn")
	var own_ji: Dictionary = game.handle_action("p0", { "type": "ACTION_JUMP_IN", "card_id": "p0_b6" })
	assert_false(own_ji.get("success", true), "Jump-In action on own turn must be rejected")

	# Inactive player p1 holding identical card DOES see Jump-In only for their own card
	var p1_ji: Array = game.get_jump_in_cards("p1")
	assert_eq(p1_ji.size(), 1, "Out-of-turn p1 holding identical Blue 6 must see 1 Jump-In card")
	assert_eq(str(p1_ji[0].get("id", "")), "p1_b6")
	assert_eq(game.get_jump_in_cards("p2").size(), 0, "p2 without matching card must see 0 Jump-In cards")

	var view_p0: Dictionary = AntiLeakFilterScript.filter_player_view(game, "p0")
	var view_p1: Dictionary = AntiLeakFilterScript.filter_player_view(game, "p1")
	assert_eq(view_p0.get("jump_in_card_ids", []), [], "Active player view must have empty jump_in_card_ids")
	assert_eq(view_p1.get("jump_in_card_ids", []), ["p1_b6"], "Out-of-turn p1 view must list own Jump-In card ID")

func test_plus_four_challenge_cleared_when_stacking_plus_card() -> void:
	var game = UnoCartridgeScript.new()
	game.init_match("m_chal_stack", _make_players(3), {
		"stacking_draw_two": true,
		"stacking_draw_four": true
	}, 99)
	game.start_round()
	game.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"active_seat": 0,
		"direction": 1,
		"player_hands": {
			"p0": [
				{ "id": "p0_r7", "uid": "p0_r7", "color": "red", "value": "7" },
				{ "id": "p0_w4", "uid": "p0_w4", "color": "wild", "value": "wild_draw_four" }
			],
			"p1": [
				{ "id": "p1_w4", "uid": "p1_w4", "color": "wild", "value": "wild_draw_four" },
				{ "id": "p1_b2", "uid": "p1_b2", "color": "blue", "value": "2" }
			],
			"p2": [
				{ "id": "p2_g3", "uid": "p2_g3", "color": "green", "value": "3" }
			]
		}
	})

	# P0 plays +4 -> P1's turn, P1 can challenge
	var r0: Dictionary = game.handle_action("p0", { "type": "ACTION_PLAY_CARD", "card_id": "p0_w4", "chosen_color": "green" })
	assert_true(r0.get("success", false))
	assert_eq(game.current_turn_seat, 1)
	assert_true(game.can_challenge_plus_four("p1"), "Victim P1 on their turn can challenge +4")
	assert_false(game.can_challenge_plus_four("p0"), "Offender P0 cannot challenge")
	assert_false(game.can_challenge_plus_four("p2"), "Out-of-turn P2 cannot challenge")

	# P1 stacks another +4 on top -> clears previous challenge immediately!
	var r1: Dictionary = game.handle_action("p1", { "type": "ACTION_PLAY_CARD", "card_id": "p1_w4", "chosen_color": "blue" })
	assert_true(r1.get("success", false))
	assert_eq(game.current_turn_seat, 2)
	assert_false(game.can_challenge_plus_four("p1"), "After P1 stacks +4, P1 must no longer see Challenge")
	assert_false(game.can_challenge_plus_four("p2"), "After stacking another + card, previous +4 challenge is cleared")

func test_call_uno_strict_two_card_playable_gate_and_must_play_lock() -> void:
	var game = UnoCartridgeScript.new()
	game.init_match("m_uno_gate", _make_players(3), {}, 12)
	game.start_round()

	# Case 1: 3 cards -> cannot call LETZTE!
	game.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"active_seat": 0,
		"player_hands": {
			"p0": [
				{ "id": "a", "uid": "a", "color": "red", "value": "1" },
				{ "id": "b", "uid": "b", "color": "blue", "value": "2" },
				{ "id": "c", "uid": "c", "color": "green", "value": "3" }
			],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "red", "value": "9" }],
			"p2": [{ "id": "p2_1", "uid": "p2_1", "color": "yellow", "value": "4" }]
		}
	})
	assert_false(game.can_call_uno("p0"), "Cannot call LETZTE! with 3 cards")
	assert_false(game.handle_action("p0", { "type": "ACTION_CALL_UNO" }).get("success", true), "ACTION_CALL_UNO must fail with 3 cards")

	# Case 2: 2 cards, NEITHER playable -> cannot call LETZTE!
	game.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"active_seat": 0,
		"player_hands": {
			"p0": [
				{ "id": "b2", "uid": "b2", "color": "blue", "value": "2" },
				{ "id": "g3", "uid": "g3", "color": "green", "value": "3" }
			],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "red", "value": "9" }],
			"p2": [{ "id": "p2_1", "uid": "p2_1", "color": "yellow", "value": "4" }]
		}
	})
	assert_false(game.can_call_uno("p0"), "Cannot call LETZTE! when holding 2 unplayable cards")

	# Case 3: 2 cards with 1 playable card, NOT p0's turn -> cannot call LETZTE!
	game.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"active_seat": 1,
		"player_hands": {
			"p0": [
				{ "id": "r2", "uid": "r2", "color": "red", "value": "2" },
				{ "id": "g3", "uid": "g3", "color": "green", "value": "3" }
			],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "red", "value": "9" }],
			"p2": [{ "id": "p2_1", "uid": "p2_1", "color": "yellow", "value": "4" }]
		}
	})
	assert_false(game.can_call_uno("p0"), "Cannot call LETZTE! out of turn")

	# Case 4: p0's turn, 2 cards with 1 playable -> allowed, then MUST play (draw blocked!)
	game.current_turn_seat = 0
	assert_true(game.can_call_uno("p0"), "Must allow LETZTE! on own turn with 2 cards and >=1 playable")
	var call_res: Dictionary = game.handle_action("p0", { "type": "ACTION_CALL_UNO" })
	assert_true(call_res.get("success", false))
	assert_true(bool(game.player_map["p0"].get("must_play_after_uno", false)), "must_play_after_uno must be set")

	var draw_after: Dictionary = game.handle_action("p0", { "type": "ACTION_DRAW_CARD" })
	assert_false(draw_after.get("success", true), "Cannot draw after calling LETZTE! — must play a card!")

	var play_after: Dictionary = game.handle_action("p0", { "type": "ACTION_PLAY_CARD", "card_id": "r2" })
	assert_true(play_after.get("success", false), "Playing card after LETZTE! succeeds")
	assert_false(bool(game.player_map["p0"].get("must_play_after_uno", true)), "must_play_after_uno resets after playing")

func test_forgotten_uno_grace_expiry_until_back_to_two_cards() -> void:
	var game = UnoCartridgeScript.new()
	game.init_match("m_uno_grace", _make_players(3), {}, 21)
	game.start_round()
	game.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"active_seat": 0,
		"direction": 1,
		"player_hands": {
			"p0": [
				{ "id": "p0_r2", "uid": "p0_r2", "color": "red", "value": "2" },
				{ "id": "p0_g9", "uid": "p0_g9", "color": "green", "value": "9" }
			],
			"p1": [
				{ "id": "p1_r8", "uid": "p1_r8", "color": "red", "value": "8" },
				{ "id": "p1_b4", "uid": "p1_b4", "color": "blue", "value": "4" },
				{ "id": "p1_g5", "uid": "p1_g5", "color": "green", "value": "5" }
			],
			"p2": [
				{ "id": "p2_y1", "uid": "p2_y1", "color": "yellow", "value": "1" },
				{ "id": "p2_b7", "uid": "p2_b7", "color": "blue", "value": "7" }
			]
		}
	})

	# P0 plays down from 2 -> 1 card WITHOUT calling LETZTE!
	assert_true(game.handle_action("p0", { "type": "ACTION_PLAY_CARD", "card_id": "p0_r2" }).get("success", false))
	assert_eq(game.get_player_card_count("p0"), 1)
	assert_eq(game.get_catchable_uno_players("p1").size(), 1, "P0 is immediately catchable after dropping to 1 card")

	# P1 plays a card WITHOUT catching P0 -> P0 got away with it!
	assert_true(game.handle_action("p1", { "type": "ACTION_PLAY_CARD", "card_id": "p1_r8" }).get("success", false))
	assert_eq(game.get_catchable_uno_players("p2").size(), 0, "Once next player acts, P0 is off the hook and no longer catchable")
	var late_catch: Dictionary = game.handle_action("p2", { "type": "ACTION_CATCH_UNO", "target_player_id": "p0" })
	assert_false(late_catch.get("success", true), "Late catch must fail once P0 got away with it")

	# Now P2 plays Red/matches or draws -> still not catchable; force P0 to draw a card (now 2 cards) and play down to 1 again
	game.debug_set_state({
		"top_discard": { "id": "top2", "color": "blue", "value": "3" },
		"active_seat": 0,
		"direction": 1,
		"player_hands": {
			"p0": [
				{ "id": "p0_b1", "uid": "p0_b1", "color": "blue", "value": "1" },
				{ "id": "p0_g9", "uid": "p0_g9", "color": "green", "value": "9" }
			],
			"p1": [{ "id": "p1_b4", "uid": "p1_b4", "color": "blue", "value": "4" }],
			"p2": [{ "id": "p2_b7", "uid": "p2_b7", "color": "blue", "value": "7" }]
		}
	})
	assert_true(game.handle_action("p0", { "type": "ACTION_PLAY_CARD", "card_id": "p0_b1" }).get("success", false))
	assert_eq(game.get_catchable_uno_players("p1").size(), 1, "After going >=2 and dropping to 1 again without LETZTE!, P0 is catchable again")

func test_bot_catch_uno_probability_scales_with_difficulty() -> void:
	var bot_ai = UnoBotAiScript.new()
	assert_true(bot_ai.has_method("should_catch_uno"), "UnoBotAi must expose should_catch_uno(difficulty, rng)")

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var easy_hits := 0
	var norm_hits := 0
	var hard_hits := 0
	for _i in range(100):
		if bot_ai.should_catch_uno("easy", rng):
			easy_hits += 1
		if bot_ai.should_catch_uno("normal", rng):
			norm_hits += 1
		if bot_ai.should_catch_uno("hard", rng):
			hard_hits += 1

	assert_lt(easy_hits, norm_hits, "Easy bots must catch UNO less often than Normal bots")
	assert_lt(norm_hits, hard_hits, "Normal bots must catch UNO less often than Hard bots")
	assert_gte(hard_hits, 80, "Hard bots should catch UNO reliably (>=80%)")

func test_color_wheel_seamless_and_wild_card_chosen_color_texture_and_fuse_border() -> void:
	# 1. Color wheel has zero angular gap in quadrant draw logic
	var src := FileAccess.get_file_as_string("res://games/uno/ui/radial_color_wheel.gd")
	assert_false("+ 0.055" in src, "RadialColorWheel must not leave +0.055 gaps between quadrants")
	assert_false("- 0.055" in src, "RadialColorWheel must not leave -0.055 gaps between quadrants")

	# 2. Wild card texture adapts visually when chosen_color is specified
	CardTextureGenScript.clear_cache()
	var tex_plain: ImageTexture = CardTextureGenScript.get_card_front_texture({ "color": "wild", "value": "wild_draw_four" }, "classic_arcade", true)
	var tex_blue: ImageTexture = CardTextureGenScript.get_card_front_texture({ "color": "wild", "value": "wild_draw_four", "chosen_color": "blue" }, "classic_arcade", true)
	assert_ne(tex_plain.get_rid(), tex_blue.get_rid(), "Wild +4 with chosen_color=blue must generate a distinct texture from plain Wild +4")
	var img_blue: Image = tex_blue.get_image()
	var sample_px: Color = img_blue.get_pixel(24, 90)
	assert_gt(sample_px.b, sample_px.r + 0.35, "Wild card body with chosen_color=blue must visually adapt to blue")

	# 3. TurnFuseBorder control exists and tracks progress
	assert_true(ResourceLoader.exists(TurnFuseBorderPath), "TurnFuseBorder script must exist")
	var FuseScript = load(TurnFuseBorderPath)
	var fuse = FuseScript.new()
	fuse.set_fuse_progress(0.42, true)
	assert_almost_eq(float(fuse.progress), 0.42, 0.001, "TurnFuseBorder must store normalized fuse progress")
	assert_true(bool(fuse.active), "TurnFuseBorder must activate when enabled")
	fuse.free()
