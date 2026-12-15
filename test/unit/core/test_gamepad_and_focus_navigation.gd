# test_gamepad_and_focus_navigation.gd
# TDD Test Suite: Couch/TV UI-Zoom, Reduced Motion, Modal Focus Trap/Restore, In-Game Hand Cursor & RadialColorWheel D-Pad
extends GutTest

const MAIN_MENU_PATH = "res://scenes/main_hub/main_menu.tscn"
const UNO_GAME_PATH = "res://games/uno/ui/uno_game.tscn"
const COLOR_WHEEL_PATH = "res://games/uno/ui/radial_color_wheel.gd"

func test_main_menu_ui_scale_reduced_motion_and_modal_focus_restore() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)
	await get_tree().process_frame

	assert_true(menu.has_method("set_ui_scale"))
	assert_true(menu.has_method("set_reduced_motion"))

	assert_eq(menu.set_ui_scale(1.15, true), 1.15)
	assert_eq(float(menu._profile_svc.get_profile().get("ui_scale", 0.0)), 1.15)
	assert_eq(menu.set_ui_scale(1.30, true), 1.30)
	assert_eq(menu.set_ui_scale(-3.0, false), 1.0, "Invalid ui_scale must fall back to 1.0")

	menu.set_reduced_motion(true, true)
	assert_true(menu.active_reduced_motion)
	assert_true(bool(menu._profile_svc.get_profile().get("reduced_motion", false)))
	var opts: Dictionary = menu._gather_match_options()
	assert_true(bool(opts.get("reduced_motion", false)), "reduced_motion must propagate into match options")

	# Modal focus & ui_cancel close
	menu.select_tab("play")
	menu.play_tab_btn.grab_focus()
	await get_tree().process_frame

	menu.open_join_modal()
	assert_true(menu.join_game_modal.visible)
	var focus_in_modal: Control = get_viewport().gui_get_focus_owner()
	assert_not_null(focus_in_modal, "Opening modal must grab focus onto a modal control")
	assert_true(menu.join_game_modal.is_ancestor_of(focus_in_modal), "Focus must move inside JoinGameModal")

	var cancel_ev := InputEventAction.new()
	cancel_ev.action = "ui_cancel"
	cancel_ev.pressed = true
	menu._unhandled_input(cancel_ev)
	assert_false(menu.join_game_modal.visible, "ui_cancel must close open modal")

func test_uno_game_hand_focus_cursor_wrap_clamp_and_confirm() -> void:
	var game = load(UNO_GAME_PATH).instantiate()
	add_child_autofree(game)
	await get_tree().process_frame

	game.configure_match({
		"mode": "solo",
		"player_count": 2,
		"bot_speed": "instant",
		"seed": 42
	})
	game.cartridge.debug_set_state({
		"active_color": "red",
		"top_discard": { "id": "top", "color": "red", "value": "5" },
		"current_turn_seat": 0,
		"player_hands": {
			"p0": [
				{ "id": "c0", "color": "blue", "value": "9" },
				{ "id": "c1", "color": "red", "value": "7" },
				{ "id": "c2", "color": "green", "value": "3" }
			],
			"p1": [
				{ "id": "b0", "color": "yellow", "value": "1" }
			]
		}
	})
	game.refresh_display()

	assert_eq(game.move_hand_focus(1), 0)
	assert_eq(game.move_hand_focus(-1), 2, "Moving left from index 0 must wrap to last card")
	assert_eq(game.move_hand_focus(1), 0, "Moving right from last card must wrap to 0")
	assert_eq(game.move_hand_focus(1), 1, "Index 1 is playable red 7")

	assert_true(game.confirm_focused_hand_card(), "Confirming playable focused card must succeed")
	assert_eq(str(game.cartridge.get_top_discard().get("id", "")), "c1")

	# Clamping when hand shrinks & empty hand safety
	game._focused_hand_index = 99
	assert_eq(game.move_hand_focus(0), 1, "Focus index must clamp to current hand bounds")

	game.cartridge.player_hands["p0"] = []
	assert_eq(game.move_hand_focus(1), -1, "Empty hand must yield -1 focus index")
	assert_false(game.confirm_focused_hand_card(), "Confirming on empty hand must safely return false")

	# Gamepad quick action toggles drawer
	assert_true(game.handle_gamepad_action("toggle_drawer"))
	assert_true(game.quick_drawer.visible)
	assert_true(game.handle_gamepad_action("toggle_drawer"))
	assert_false(game.quick_drawer.visible)

func test_radial_color_wheel_directional_selection_and_confirm() -> void:
	var wheel_script = load(COLOR_WHEEL_PATH)
	var wheel = wheel_script.new()
	add_child_autofree(wheel)
	await get_tree().process_frame

	watch_signals(wheel)
	wheel.set_dark_side(false)
	wheel.open_wheel()
	assert_true(wheel.visible)

	# Quadrants: top-left = red, top-right = blue, bottom-right = green, bottom-left = yellow
	assert_eq(wheel.select_direction(Vector2(-1.0, -1.0)), "red")
	assert_eq(wheel.select_direction(Vector2(1.0, -1.0)), "blue")
	assert_eq(wheel.select_direction(Vector2(1.0, 1.0)), "green")
	assert_eq(wheel.select_direction(Vector2(-1.0, 1.0)), "yellow")

	assert_true(wheel.confirm_selected_sector())
	assert_signal_emitted_with_parameters(wheel, "color_selected", ["yellow"])
	assert_false(wheel.visible)

	# Dark side directional selection
	wheel.set_dark_side(true)
	wheel.open_wheel()
	assert_eq(wheel.select_direction(Vector2(-1.0, -1.0)), "pink")
	assert_true(wheel.confirm_selected_sector())
	assert_signal_emitted_with_parameters(wheel, "color_selected", ["pink"])
