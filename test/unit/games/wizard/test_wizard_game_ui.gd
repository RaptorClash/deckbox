# test_wizard_game_ui.gd
# TDD Test Suite: WizardGame 3D Table Scene, Trick Side-by-Side Layouts, Swipe Throw & Block der Wahrheit
extends GutTest

const WIZARD_SCENE_PATH = "res://games/wizard/ui/wizard_game.tscn"

func test_wizard_game_ui_lifecycle_layout_toggle_and_trick_play() -> void:
	var packed = load(WIZARD_SCENE_PATH)
	assert_not_null(packed, "wizard_game.tscn must exist")
	if packed == null:
		return

	var game = packed.instantiate()
	add_child_autofree(game)
	assert_not_null(game.cartridge)
	assert_eq(game.cartridge.get_game_id(), "wizard")

	game.configure_match({
		"mode": "solo",
		"player_count": 4,
		"bot_speed": "instant",
		"rules": {
			"round_mode": "fast_5",
			"no_trump_game": true,
			"forbidden_bid_sum": true
		}
	})

	# Default layout in desktop app is trick_slots; player can switch to trick_row and back
	assert_eq(game.get_trick_layout_mode(), "trick_slots")
	game.set_trick_layout_mode("trick_row")
	assert_eq(game.get_trick_layout_mode(), "trick_row")
	assert_eq(game.cartridge.table_layout_mode, "trick_row")
	game.set_trick_layout_mode("trick_slots")
	assert_eq(game.get_trick_layout_mode(), "trick_slots")

	# Verify swipe throw vector builder works
	var swipe_tv: Dictionary = game._build_throw_vector_from_delta(Vector2(110.0, -140.0), 160)
	assert_true(bool(swipe_tv.get("is_swipe", false)))
	assert_gt(float(swipe_tv.get("dx", 0.0)), 0.4)

	# Verify Block der Wahrheit (scoreboard) opens cleanly
	assert_true(game.open_scoreboard_dialog())
	assert_true(game.is_scoreboard_dialog_visible())
	game.close_scoreboard_dialog()

	# Verify rules book opens
	assert_true(game.open_active_game_rules())

	# Complete bidding & play a card in round 1
	var guard := 0
	while game.cartridge.phase == "bidding" and guard < 10:
		guard += 1
		var pid: String = game.cartridge.get_active_player_id()
		if pid == game.current_player_id:
			var pv_bid: Dictionary = game.cartridge.get_player_view(pid)
			var forb: int = int(pv_bid.get("forbidden_bid", -1))
			game._on_bid_button_pressed(1 if forb == 0 else 0)
			break
		else:
			game._run_bot_turns_sync()

	assert_eq(game.cartridge.phase, "playing_trick")
	if game.cartridge.get_active_player_id() == game.current_player_id:
		var pv: Dictionary = game.cartridge.get_player_view(game.current_player_id)
		var hand: Array = pv.get("hand", [])
		assert_gt(hand.size(), 0)
		var card_d: Dictionary = hand[0]
		game._on_card_pressed(str(card_d.get("id", "")), card_d, swipe_tv)

	assert_true(game.cartridge.scoreboard_rounds.size() >= 1 or game.cartridge.current_trick.size() >= 1 or game.cartridge.phase == "round_summary")

func test_wizard_players_roster_remote_join_and_table_role() -> void:
	var packed = load(WIZARD_SCENE_PATH)
	assert_not_null(packed)
	var game = packed.instantiate()
	add_child_autofree(game)

	# Regression: main_menu.gd passes players_roster (not players) and colorblind_mode
	game.configure_match({
		"mode": "solo",
		"bot_speed": "instant",
		"colorblind_mode": false,
		"card_skin": "classic_arcade",
		"players_roster": [
			{ "player_id": "p0", "seat": 0, "name": "Host", "is_bot": false, "is_remote": false },
			{ "player_id": "ws_1", "seat": 1, "name": "HandyPlayer", "is_bot": false, "is_remote": true },
			{ "player_id": "p2", "seat": 2, "name": "Bot 1", "is_bot": true, "is_remote": false }
		],
		"rules": { "round_mode": "fast_5", "no_trump_game": true }
	})

	assert_false(game.colorblind_mode, "colorblind_mode option must be honored")
	assert_eq(game.active_card_skin, "wizard_parchment", "Wizard must default UNO skin to wizard_parchment")
	assert_true(game.cartridge.player_map.has("ws_1"), "Remote lobby player ws_1 must be in cartridge player_map")
	assert_eq(str(game.cartridge.player_map["ws_1"].get("name", "")), "HandyPlayer")

	# Advance bots until ws_1's bidding turn and execute remote action
	var guard := 0
	while game.cartridge.phase == "bidding" and game.cartridge.get_active_player_id() != "ws_1" and guard < 6:
		guard += 1
		var act_id: String = game.cartridge.get_active_player_id()
		if act_id == "p0":
			game._on_bid_button_pressed(0)
		else:
			game._run_bot_turns_sync()
	if game.cartridge.phase == "bidding" and game.cartridge.get_active_player_id() == "ws_1":
		var rem_res: Dictionary = game.execute_remote_player_action("ws_1", "ACTION_SUBMIT_BID", { "bid": 1 })
		assert_true(bool(rem_res.get("success", false)), "Remote player action must succeed in Wizard round")

	# TV Table role with zero local humans must not crash
	game.configure_match({
		"mode": "lan_host",
		"view_mode": "table_role",
		"bot_speed": "instant",
		"players_roster": [
			{ "player_id": "ws_10", "seat": 0, "name": "Phone1", "is_bot": false, "is_remote": true },
			{ "player_id": "p1", "seat": 1, "name": "Bot 1", "is_bot": true, "is_remote": false },
			{ "player_id": "p2", "seat": 2, "name": "Bot 2", "is_bot": true, "is_remote": false }
		]
	})
	assert_true(game.cartridge.player_map.has("ws_10"))

func test_wizard_3d_trick_piles_styled_scoreboard_and_i18n_switch() -> void:
	var I18nSvc = preload("res://core/i18n/i18n_service.gd")
	var prev_lang: String = I18nSvc.get_active_language()
	I18nSvc.set_language("de")

	var packed = load(WIZARD_SCENE_PATH)
	var game = packed.instantiate()
	add_child_autofree(game)
	game.configure_match({
		"mode": "solo",
		"player_count": 3,
		"bot_speed": "instant",
		"rules": { "round_mode": "fast_5", "no_trump_game": true }
	})

	assert_not_null(game.trick_piles_3d_root, "3D trick_piles_3d_root must exist on Wizard table")
	assert_eq(game.trick_piles_3d_root.get_child_count(), 0, "Initially 0 trick piles before any tricks are won")

	# Award tricks directly to seat 0 (local) and seat 1 (opponent) and sync display
	game.cartridge.tricks_won["p0"] = 2
	game.cartridge.tricks_won["p1"] = 1
	game.refresh_display()
	assert_eq(game.trick_piles_3d_root.get_child_count(), 2, "Should spawn 3D trick pile anchors for both local player and opponent")
	var total_packets := 0
	for holder in game.trick_piles_3d_root.get_children():
		total_packets += holder.get_child_count()
	assert_eq(total_packets, 3, "Total 3D trick packets must equal 2 + 1 = 3")

	# Block der Wahrheit must be a styled Control overlay (not OS AcceptDialog)
	assert_true(game.open_scoreboard_dialog())
	assert_true(game.is_scoreboard_dialog_visible())
	assert_true(game._scoreboard_overlay != null and game._scoreboard_overlay is Control, "Scoreboard must use styled Control overlay")
	game.close_scoreboard_dialog()
	assert_false(game.is_scoreboard_dialog_visible())

	# Language switch to English must update HUD labels without German leftovers
	I18nSvc.set_language("en")
	game.apply_language()
	assert_false("Runde" in game.active_color_label.text, "Round label must translate out of German in EN mode")
	assert_false("Ansage" in game.turn_label.text and "Trumpfwahl" in game.turn_label.text)

	I18nSvc.set_language(prev_lang)

func test_all_tables_widen_for_more_players_steeper_camera_and_trick_readability() -> void:
	for theme_scene_path in [
		"res://scenes/tables/arcade_ps5.tscn",
		"res://scenes/tables/cozy_wood.tscn",
		"res://scenes/tables/clean_25d.tscn"
	]:
		var tbl = load(theme_scene_path).instantiate()
		add_child_autofree(tbl)
		tbl.configure_for_player_count(3, "full_3d", false)
		var s3: Vector2 = tbl.get_table_scale_xz()
		tbl.configure_for_player_count(6, "full_3d", false)
		var s6: Vector2 = tbl.get_table_scale_xz()
		assert_gt(s6.x, s3.x, "%s must widen horizontally for 6 players vs 3" % theme_scene_path)
		assert_gt(s6.x, s6.y, "%s must grow wider in X than Z (pub->dining table)" % theme_scene_path)
		assert_almost_eq(tbl.table_mesh.scale.x, s6.x, 0.001)
		assert_almost_eq(tbl.table_mesh.scale.z, s6.y, 0.001)

		var cam: Camera3D = tbl.get_camera()
		assert_not_null(cam)
		var cam_offset: Vector3 = cam.position - Vector3(0.0, 0.74, 0.04)
		var elev_deg := rad_to_deg(atan2(cam_offset.y, cam_offset.z))
		assert_gt(elev_deg, 45.0, "%s full_3d camera elevation must be steeper (>45 deg) for center readability" % theme_scene_path)

	var packed = load(WIZARD_SCENE_PATH)
	var game = packed.instantiate()
	add_child_autofree(game)
	game.configure_match({
		"mode": "solo",
		"player_count": 4,
		"bot_speed": "instant",
		"view_mode": "full_3d",
		"rules": { "round_mode": "fast_5", "no_trump_game": false, "blind_first_round": true }
	})

	# Inject 2 cards into current_trick and blind opponent card, then refresh
	game.cartridge.phase = "playing_trick"
	var mock_trick: Array[Dictionary] = [
		{
			"seat": 0,
			"player_id": "p0",
			"play_index": 0,
			"card": { "id": "r10", "color": "red", "value": "10" }
		},
		{
			"seat": 1,
			"player_id": "p1",
			"play_index": 1,
			"is_winning": true,
			"card": { "id": "wiz_1", "color": "wild", "value": "wizard" }
		}
	]
	game.cartridge.current_trick = mock_trick
	game.cartridge.round_number = 1
	game.refresh_display()

	# Trick cards must be scaled >= 2.35 for clear readability
	var trick_cards_found := 0
	for ch in game.trick_cards_3d_root.get_children():
		if not (ch is MeshInstance3D):
			trick_cards_found += 1
			assert_gte(ch.scale.x, 2.35, "Trick cards must be enlarged (>= 2.35) in 3D center")
	assert_eq(trick_cards_found, 2)

	# Player tags must appear for every card in the current trick (not only the winning card)
	assert_eq(game.trick_winner_tag_layer.get_child_count(), 2, "Every trick card must get a projected player tag in trick_winner_tag_layer")

	# Blind round 1 opponent card must be enlarged & angled toward camera
	assert_gt(game.opponent_hands_3d_root.get_child_count(), 0)
	var opp_holder: Node3D = game.opponent_hands_3d_root.get_child(0)
	assert_gt(opp_holder.get_child_count(), 0)
	var opp_card: Node3D = opp_holder.get_child(0)
	assert_gte(opp_card.scale.x, 2.2, "Blind round 1 opponent visible card must be enlarged (>= 2.2)")
