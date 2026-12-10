# test_uno_game_rules_and_flip_backs.gd
# TDD Test Suite: Active-Game Rulebook, Flip! Visible Opponent Backs Inspect Popup, UI Style & Large Hand Scaling
extends GutTest

const UNO_GAME_SCENE = "res://games/uno/ui/uno_game.tscn"

func test_uno_game_rules_button_and_ui_style() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)

	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"ui_style": "emerald_felt",
		"bot_speed": "instant"
	})

	assert_eq(game.active_ui_style, "emerald_felt")
	assert_not_null(game.rules_btn, "TopRightControls must expose a ? Regeln button")
	assert_true(game.rules_btn.visible, "Rules button must be visible when active cartridge has rules")
	assert_true(game.open_active_game_rules(), "open_active_game_rules() must open RulesBookDialog for UNO")
	assert_true(game._rules_dialog.visible)

func test_flip_opponent_backs_render_and_inspect_all_24_cards() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)

	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"view_mode": "full_3d",
		"rules": { "expansion_flip": true }
	})

	var big_opp_hand: Array = []
	for i in range(24):
		big_opp_hand.append({
			"id": "opp_%d" % i, "uid": "opp_%d" % i,
			"color": "red", "value": str(i % 9),
			"light_color": "red", "light_value": str(i % 9),
			"dark_color": "teal", "dark_value": str((i + 2) % 9)
		})

	game.cartridge.debug_set_state({
		"active_side": "light",
		"top_discard": { "id": "top", "color": "red", "value": "5", "light_color": "red", "light_value": "5", "dark_color": "pink", "dark_value": "5" },
		"player_hands": {
			"p0": [{ "id": "p0_1", "uid": "p0_1", "color": "red", "value": "7", "light_color": "red", "light_value": "7", "dark_color": "pink", "dark_value": "7" }],
			"p1": big_opp_hand
		}
	})
	game.refresh_display()

	# 3D opponent fan shows visible cards (up to fan capacity >= 16)
	var fan_1 = game.opponent_hands_3d_root.get_node_or_null("SeatFan_1")
	assert_not_null(fan_1, "Opponent 3D fan must exist")
	assert_gte(fan_1.get_child_count(), 16, "Flip! 3D seat fan must show generous number of opponent backs")

	# Inspect popup displays ALL 24 visible opposite-side cards
	assert_true(game.open_opponent_flip_backs(1), "Clicking opponent badge in Flip! mode must open all visible backs")
	assert_true(game._flip_backs_dialog.visible)
	assert_eq(game._flip_backs_grid.get_child_count(), 24, "Inspect popup must show ALL 24 visible opposite-side cards")

func test_large_25d_hand_24_cards_stays_playable_and_bounded() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)

	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"view_mode": "clean_25d"
	})

	var my_big_hand: Array = []
	for i in range(24):
		my_big_hand.append({ "id": "my_%d" % i, "uid": "my_%d" % i, "color": "blue", "value": str(i % 9) })

	game.cartridge.debug_set_state({
		"top_discard": { "id": "top", "color": "blue", "value": "1" },
		"current_turn_seat": 0,
		"player_hands": { "p0": my_big_hand, "p1": [{ "id": "b1", "uid": "b1", "color": "red", "value": "2" }] }
	})
	game.refresh_display()

	assert_eq(game.hand_cards_layer.get_child_count(), 24, "All 24 cards must be rendered in 2.5D hand")
	var first_c = game.hand_cards_layer.get_child(0) as Control
	var last_c = game.hand_cards_layer.get_child(23) as Control
	assert_gt(last_c.position.x, first_c.position.x, "Cards must fan horizontally left-to-right without collapsing")
