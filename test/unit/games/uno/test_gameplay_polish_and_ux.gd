# test_gameplay_polish_and_ux.gd
# Strict TDD Suite for 11 UX, Rules, Quality & Sync Polish Requirements
extends GutTest

const UNO_GAME_SCENE = "res://games/uno/ui/uno_game.tscn"
const UNO_CARTRIDGE_PATH = "res://games/uno/uno_cartridge.gd"
const ANTI_LEAK_PATH = "res://core/security/anti_leak_filter.gd"
const TABLE_THEME_SCENE = "res://scenes/tables/arcade_ps5.tscn"

# 1. Item 9: +2 / +4 / +6 / +10 penalty draws MUST NOT trigger draw_to_match
func test_penalty_draws_ignore_draw_to_match_rule() -> void:
	var UnoCartridge = load(UNO_CARTRIDGE_PATH)
	var players: Array[Dictionary] = [
		{ "player_id": "p0", "seat": 0, "name": "Alice", "is_bot": false },
		{ "player_id": "p1", "seat": 1, "name": "Bob", "is_bot": false }
	]

	# Case A: Stacking enabled -> p0 has pending_penalty_draws = 4 and accepts draw
	var cart_stack = UnoCartridge.new()
	cart_stack.init_match("m_pen_stack", players, {
		"draw_to_match": true,
		"stacking_draw_two": true,
		"stacking_draw_four": true
	}, 42)
	cart_stack.start_round()

	# Draw pile filled with NON-matching green cards (top discard is red 5)
	var non_matching_pile: Array = []
	for i in range(15):
		non_matching_pile.append({ "id": "nm_%d" % i, "uid": "nm_%d" % i, "color": "green", "value": "9" })

	cart_stack.debug_set_state({
		"top_discard": { "id": "top_r5", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"pending_penalty_draws": 4,
		"last_penalty_step": 4,
		"draw_pile": non_matching_pile,
		"player_hands": {
			"p0": [{ "id": "h0", "uid": "h0", "color": "blue", "value": "1" }],
			"p1": [{ "id": "h1", "uid": "h1", "color": "blue", "value": "2" }]
		}
	})

	var res_a = cart_stack.handle_action("p0", { "type": "ACTION_DRAW_CARD" })
	assert_true(res_a.get("success", false), "Accepting +4 penalty draw must succeed")
	assert_eq(cart_stack.get_player_card_count("p0"), 1 + 4, "With draw_to_match ON, +4 penalty must draw EXACTLY 4 cards, not draw until matching")
	assert_eq(cart_stack.pending_penalty_draws, 0)

	# Case B: Stacking OFF -> playing draw_two must draw ONLY 2 cards for next player
	var cart_imm = UnoCartridge.new()
	cart_imm.init_match("m_pen_imm", players, {
		"draw_to_match": true,
		"stacking_draw_two": false,
		"stacking_draw_four": false
	}, 42)
	cart_imm.start_round()
	cart_imm.debug_set_state({
		"top_discard": { "id": "top_r5", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"draw_pile": non_matching_pile,
		"player_hands": {
			"p0": [{ "id": "r_d2", "uid": "r_d2", "color": "red", "value": "draw_two" }, { "id": "h0b", "uid": "h0b", "color": "blue", "value": "3" }],
			"p1": [{ "id": "h1b", "uid": "h1b", "color": "blue", "value": "4" }]
		}
	})

	var res_b = cart_imm.handle_action("p0", { "type": "ACTION_PLAY_CARD", "card_id": "r_d2" })
	assert_true(res_b.get("success", false))
	assert_eq(cart_imm.get_player_card_count("p1"), 1 + 2, "Immediate +2 with draw_to_match ON must draw EXACTLY 2 cards")

	# Verify immediate penalty emits PENALTY_DRAWN with victim seat & count for animations
	var has_pen_ev := false
	for ev in res_b.get("events", []):
		if ev is Dictionary and ev.get("type") == "PENALTY_DRAWN" and int(ev.get("count", 0)) == 2 and int(ev.get("seat", -1)) == 1:
			has_pen_ev = true
			break
	assert_true(has_pen_ev, "Immediate penalty draw must emit PENALTY_DRAWN with count and seat")

# 2. Items 4, 5, 11: Out-of-turn playability, disabled buttons, own-only penalty label, cannot-play hint
func test_turn_gating_buttons_penalty_and_cannot_play_indicator() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)

	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"view_mode": "hybrid_25d",
		"bot_speed": "instant"
	})

	game.cartridge.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"current_turn_seat": 1,
		"pending_penalty_draws": 4,
		"last_penalty_step": 4,
		"player_hands": {
			"p0": [
				{ "id": "p0_red", "uid": "p0_red", "color": "red", "value": "7" },
				{ "id": "p0_blue", "uid": "p0_blue", "color": "blue", "value": "9" }
			],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "yellow", "value": "2" }]
		}
	})
	game.refresh_display()

	# Not our turn -> cards NOT playable, buttons disabled, NO penalty prompt on our button
	assert_true(game.draw_pile_btn.disabled, "Draw button must be disabled when not player's turn")
	assert_true(game.uno_call_btn.disabled, "LETZTE! button must be disabled when not player's turn")
	assert_false(game.penalty_label.visible, "Penalty label must NOT imply local player has to draw when it's seat 1's turn")
	assert_false("+4" in game.draw_pile_btn.text, "Draw button must NOT show '+4' penalty when it's another player's turn")

	for child in game.hand_cards_layer.get_children():
		if child is BaseButton:
			assert_true(child.disabled, "Own hand cards must NOT be playable/enabled when it is not your turn")

	# Now our turn, with pending_penalty_draws = 4 and NO counter card
	game.cartridge.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"pending_penalty_draws": 4,
		"last_penalty_step": 4,
		"player_hands": {
			"p0": [
				{ "id": "p0_blue", "uid": "p0_blue", "color": "blue", "value": "9" }
			],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "yellow", "value": "2" }]
		}
	})
	game.refresh_display()

	assert_false(game.draw_pile_btn.disabled, "Draw button must be enabled on player's turn")
	assert_true(game.uno_call_btn.disabled, "LETZTE! button must be disabled when holding 1 unplayable card")
	assert_true(game.penalty_label.visible, "Penalty label must be visible when local player has to draw")
	assert_true("+4" in game.draw_pile_btn.text, "Draw button must show +4 penalty when local player has to draw")
	assert_not_null(game.turn_hint_panel, "Turn/cannot-play indicator panel must exist")
	assert_true(game.turn_hint_panel.visible, "Cannot-play indicator must be visible when local player has no playable cards on their turn")

	# On own turn with 2 cards & >=1 playable card -> LETZTE! button is enabled
	game.cartridge.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"pending_penalty_draws": 0,
		"player_hands": {
			"p0": [
				{ "id": "p0_red", "uid": "p0_red", "color": "red", "value": "7" },
				{ "id": "p0_blue", "uid": "p0_blue", "color": "blue", "value": "9" }
			],
			"p1": [{ "id": "p1_1", "uid": "p1_1", "color": "yellow", "value": "2" }]
		}
	})
	game.refresh_display()
	assert_false(game.uno_call_btn.disabled, "LETZTE! button must be enabled on player's turn with 2 cards and >=1 playable")

# 3. Item 7: TV Table Mode must NOT be selectable once match has started
func test_tv_table_mode_locked_after_match_started() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)

	game.configure_match({
		"mode": "solo",
		"player_count": 3,
		"view_mode": "full_3d",
		"bot_speed": "instant"
	})

	# Check dropdown does not offer table_role
	for i in range(game.view_mode_option.item_count):
		assert_ne(str(game.view_mode_option.get_item_metadata(i)), "table_role", "TV Table Mode must not appear in in-game view switcher")

	# Direct set_view_mode("table_role") mid-game must be blocked
	game.set_view_mode("table_role")
	assert_ne(game.active_view_mode, "table_role", "Switching into TV Table Mode must be blocked after match started")

	# Cycling view modes must never land on table_role
	for _c in range(6):
		game._on_cycle_view_mode_pressed()
		assert_ne(game.active_view_mode, "table_role", "Cycling view modes mid-game must never select table_role")

# 4. Item 3: Big centered Skip Overlay replaces snackbox
func test_big_skip_overlay_shows_icon_and_player_name() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)

	game.configure_match({
		"mode": "solo",
		"player_count": 3,
		"view_mode": "hybrid_25d",
		"bot_speed": "fast"
	})

	game._trigger_action_feedback([{
		"type": "PLAYER_SKIPPED",
		"skipped_player_id": "p1",
		"skipped_name": "Bot Paula",
		"skipped_seat": 1
	}], 0, { "color": "red", "value": "skip" }, true)

	assert_not_null(game.skip_overlay, "Big SkipOverlay must exist")
	assert_true(game.skip_overlay.visible, "SkipOverlay must become visible on PLAYER_SKIPPED")
	assert_true("Bot Paula" in game.skip_overlay_name_label.text, "SkipOverlay must display skipped player's name")
	assert_false(game.skip_banner_panel.visible, "Old SkipBannerPanel snackbox must stay hidden")

# 5. Item 8: Graphics Quality presets produce distinct rendering settings
func test_desktop_graphics_quality_presets_apply_real_differences() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)
	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"quality": "low",
		"bot_speed": "instant"
	})

	var t = game.active_table_3d
	assert_not_null(t)
	assert_false(t.key_light.shadow_enabled, "Low quality disables key light shadows")
	assert_false(t.world_env.environment.glow_enabled, "Low quality disables glow")
	assert_false(t.world_env.environment.ssao_enabled, "Low quality disables SSAO")
	assert_eq(game.table_viewport.msaa_3d, Viewport.MSAA_DISABLED, "Low quality disables MSAA")
	assert_lt(game.table_viewport.scaling_3d_scale, 0.85, "Low quality lowers 3D render scale")

	game.set_quality_preset("medium")
	assert_true(t.key_light.shadow_enabled, "Medium quality enables shadows")
	assert_true(t.world_env.environment.glow_enabled, "Medium quality enables subtle glow")
	assert_false(t.world_env.environment.ssao_enabled, "Medium quality keeps SSAO off")
	assert_eq(game.table_viewport.msaa_3d, Viewport.MSAA_2X, "Medium quality uses MSAA 2x")

	game.set_quality_preset("high")
	assert_true(t.key_light.shadow_enabled, "High quality enables shadows")
	assert_true(t.world_env.environment.glow_enabled, "High quality enables full glow")
	assert_true(t.world_env.environment.ssao_enabled, "High quality enables SSAO")
	assert_eq(game.table_viewport.msaa_3d, Viewport.MSAA_4X, "High quality uses MSAA 4x")
	assert_almost_eq(game.table_viewport.scaling_3d_scale, 1.0, 0.01, "High quality uses full 1.0 3D render scale")

# 6. Item 10: AntiLeakFilter exposes can_challenge_plus_four & is_my_turn without leaking hands
func test_anti_leak_exposes_challenge_flag_and_turn_flag_safely() -> void:
	var UnoCartridge = load(UNO_CARTRIDGE_PATH)
	var AntiLeak = load(ANTI_LEAK_PATH)
	var cart = UnoCartridge.new()
	var ch_players: Array[Dictionary] = [
		{ "player_id": "p0", "seat": 0, "name": "Alice", "is_bot": false },
		{ "player_id": "p1", "seat": 1, "name": "Bob", "is_bot": false }
	]
	cart.init_match("m_ch_flag", ch_players, { "stacking_draw_four": false }, 77)
	cart.start_round()
	cart.debug_set_state({
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"player_hands": {
			"p0": [
				{ "id": "w4", "uid": "w4", "color": "wild", "value": "wild_draw_four" },
				{ "id": "r9", "uid": "r9", "color": "red", "value": "9" }
			],
			"p1": [
				{ "id": "b1", "uid": "b1", "color": "blue", "value": "1" }
			]
		}
	})

	var play_res = cart.handle_action("p0", { "type": "ACTION_PLAY_CARD", "card_id": "w4", "chosen_color": "blue" })
	assert_true(play_res.get("success", false))

	var view_p1 = AntiLeak.filter_player_view(cart, "p1")
	var view_p0 = AntiLeak.filter_player_view(cart, "p0")
	assert_true(bool(view_p1.get("can_challenge_plus_four", false)), "Victim p1 must see can_challenge_plus_four = true")
	assert_false(bool(view_p0.get("can_challenge_plus_four", true)), "Offender p0 must NOT see can_challenge_plus_four = true")
	assert_false(bool(view_p1.get("is_my_turn", true)), "Skipped victim p1 must have is_my_turn = false")
	assert_true(bool(view_p0.get("is_my_turn", false)), "In 2P classic +4, turn returns to p0")
