# test_main_menu_redesign.gd
# TDD Test Suite: 5-Item Navigation, Persistent UI Styles, Wizard/Manual Setup & Implemented-Only Rulebook
extends GutTest

const MAIN_MENU_PATH = "res://scenes/main_hub/main_menu.tscn"

func test_five_item_navigation_and_legacy_tab_compatibility() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	# Visible top bar shows 5 clean items
	assert_true(menu.play_tab_btn.visible)
	assert_true(menu.packs_tab_btn.visible)
	assert_true(menu.friends_tab_btn.visible)
	assert_true(menu.profile_tab_btn.visible)
	assert_true(menu.settings_tab_btn.visible)
	assert_false(menu.stats_tab_btn.visible, "Stats merged into Profil & Statistik nav item")
	assert_false(menu.updater_tab_btn.visible, "Updater integrated into Settings nav item")

	# All 7 programmatic tab IDs remain functional
	for tab_id in ["play", "friends", "pack_editor", "profile", "stats", "settings", "updater"]:
		assert_true(menu.select_tab(tab_id), "select_tab('%s') must still succeed" % tab_id)

func test_ui_style_switching_and_persistence() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	assert_true(menu.has_method("set_ui_style"))
	assert_not_null(menu.ui_style_option)
	assert_gte(menu.ui_style_option.item_count, 4)
	menu.set_ui_style("emerald_felt", true)
	assert_eq(str(menu._profile_svc.get_profile().get("ui_style", "")), "emerald_felt")
	menu.set_ui_style("daylight", false)
	assert_eq(menu.active_ui_style, "daylight")

func test_rules_button_shown_only_for_implemented_games_with_rules() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	var uno_rules_btn = menu.alle_ablegen_card.get_node_or_null("CardBox/ActionRow/UnoRulesBtn")
	assert_not_null(uno_rules_btn, "Alle Ablegen! card must have a Rules button")

	var wizard_card = menu.games_grid.get_node_or_null("WizardCard")
	var doko_card = menu.games_grid.get_node_or_null("DoppelkopfCard")
	assert_null(wizard_card.find_child("*Rules*", true, false), "Unimplemented Wizard must NOT have rules button")
	assert_null(doko_card.find_child("*Rules*", true, false), "Unimplemented Doppelkopf must NOT have rules button")

	menu.select_game("uno")
	assert_true(menu.open_selected_game_rules(), "Selected UNO game must open RulesBookDialog")
	assert_true(menu._rules_dialog.visible)

	menu.select_game("base_cartridge")
	assert_false(menu.open_selected_game_rules(), "Cartridge without rules must not open empty dialog")
