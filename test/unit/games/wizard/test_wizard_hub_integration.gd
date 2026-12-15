# test_wizard_hub_integration.gd
# TDD Test Suite: MainMenuHub Wizard Gallery Card, 3-6 Player Clamping, Live Conflict Banner & Match Launch
extends GutTest

const MAIN_MENU_PATH = "res://scenes/main_hub/main_menu.tscn"

func test_main_menu_wizard_gallery_setup_and_conflict_banner() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)
	var prev_last_game := str(menu._profile_svc.get_profile().get("last_selected_game", "uno")) if menu._profile_svc != null else "uno"

	var wiz_btn: Button = menu.get_node_or_null("HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/GamesGrid/WizardCard/CardBox/SoonBtn")
	assert_not_null(wiz_btn, "WizardCard select button must exist")
	assert_false(wiz_btn.disabled, "WizardCard button must be enabled now that Wizard is playable")

	assert_true(menu.select_game("wizard"))
	assert_not_null(menu._wizard_rules_panel)
	assert_true(menu._wizard_rules_panel.visible, "Wizard house rules panel must be visible when wizard is selected")
	assert_eq(int(menu.player_count_spin.min_value), 3)
	assert_eq(int(menu.player_count_spin.max_value), 6)

	# Conflict detection live in Setup UI
	assert_false(menu._wizard_conflict_banner.visible)
	menu._wizard_rule_checks["secret_bidding"].button_pressed = true
	menu._wizard_rule_checks["forbidden_bid_sum"].button_pressed = true
	assert_true(menu._wizard_conflict_banner.visible, "Conflict banner must appear when secret_bidding & forbidden_bid_sum are combined")

	var opts: Dictionary = menu._gather_match_options()
	assert_eq(str(opts.get("game_id", "")), "wizard")
	assert_gte(int(opts.get("player_count", 0)), 3)
	assert_lte(int(opts.get("player_count", 0)), 6)
	assert_true(bool(opts.get("rules", {}).get("secret_bidding", false)))

	# Launch Wizard match in MainMenuHub
	opts["bot_speed"] = "instant"
	assert_true(menu.start_uno_match(opts))
	assert_not_null(menu._active_uno_view)
	assert_eq(menu._active_uno_view.cartridge.get_game_id(), "wizard")
	menu._on_match_back_requested()
	if menu._profile_svc != null:
		menu._profile_svc.update_profile({ "last_selected_game": "uno" if prev_last_game == "wizard" else prev_last_game })
