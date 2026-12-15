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

func test_out_of_turn_and_unplayable_card_never_opens_wild_wheel() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)

	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"view_mode": "clean_25d",
		"bot_speed": "instant",
		"swipe_throw_enabled": false
	})
	assert_false(game.swipe_throw_enabled, "uno_game must respect swipe_throw_enabled=false option")

	var wild_card := { "id": "w_1", "uid": "w_1", "color": "wild", "value": "wild" }
	var bad_red := { "id": "r_3", "uid": "r_3", "color": "red", "value": "3" }
	game.cartridge.debug_set_state({
		"top_discard": { "id": "top", "color": "blue", "value": "5" },
		"current_turn_seat": 1,
		"player_hands": {
			"p0": [wild_card, bad_red],
			"p1": [{ "id": "b_9", "uid": "b_9", "color": "blue", "value": "9" }]
		}
	})
	game.refresh_display()

	# Out of turn: Wild wheel MUST NOT open
	assert_false(game._can_local_player_act_on_card(wild_card), "Out-of-turn card must be blocked")
	game._on_card_pressed("w_1", wild_card)
	assert_false(game.color_wheel.visible, "Wild color wheel must NEVER open out of turn")

	# On turn, unplayable non-matching card must be blocked
	game.cartridge.debug_set_state({ "current_turn_seat": 0 })
	game.refresh_display()
	var my_view: Dictionary = game.cartridge.get_player_view("p0")
	var hand: Array = my_view.get("hand", [])
	assert_false(game._can_local_player_act_on_card(hand[1]), "Unplayable red 3 on blue 5 must be blocked")

	# On turn, playable Wild card opens color wheel cleanly
	assert_true(game._can_local_player_act_on_card(hand[0]), "Playable Wild on turn must be allowed")
	game._on_card_pressed("w_1", hand[0])
	assert_true(game.color_wheel.visible, "Playable Wild on turn must open color wheel")

func test_single_sleek_3d_direction_ring_and_between_rounds_lobby_button() -> void:
	var game = load(UNO_GAME_SCENE).instantiate()
	add_child_autofree(game)

	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"theme": "arcade_ps5",
		"bot_speed": "instant"
	})

	# Baked static table center ring must be hidden or removed
	var static_ring = game.active_table_3d.find_child("ArcadeCenterZone", true, false)
	if static_ring != null:
		assert_false(static_ring.visible, "Baked static ArcadeCenterZone must be hidden when runtime ring is active")

	# Runtime DirectionRing3D must exist with zero SphereMesh orbs and include chevron wedges
	assert_not_null(game.direction_ring_3d)
	var orb_count := 0
	for ch in game.direction_ring_3d.get_children():
		if ch is MeshInstance3D and ch.mesh is SphereMesh:
			orb_count += 1
	assert_eq(orb_count, 0, "Sleek DirectionRing3D must NOT use clunky SphereMesh orbs")
	assert_gte(game.direction_ring_3d.get_child_count(), 5, "Sleek ring + 4..6 directional chevron wedges expected")

	# RoundOverOverlay must expose ManageLobbyBtn
	var manage_btn = game.round_over_overlay.get_node_or_null("RoundBox/Actions/ManageLobbyBtn")
	assert_not_null(manage_btn, "RoundOverOverlay must expose 'Rollen & Lobby verwalten' button")
