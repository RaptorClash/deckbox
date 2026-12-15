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
