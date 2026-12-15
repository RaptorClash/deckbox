# test_main_menu_redesign.gd
# TDD Test Suite: Mockup Sidebar App-Shell, 5-Item Navigation, 4 Settings Subtabs, In-Scene Modals & Rulebook
extends GutTest

const MAIN_MENU_PATH = "res://scenes/main_hub/main_menu.tscn"

func test_five_item_navigation_and_legacy_tab_compatibility() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	# Left sidebar shell & 5 clean visible navigation items
	assert_not_null(menu.get_node_or_null("HubShell/SidebarPanel"), "Mockup left SidebarPanel must exist")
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

func test_sidebar_theme_swatches_settings_subtabs_and_topbar_modals() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	# Sidebar ThemeMiniBox removed; UserChip kept cleanly at bottom
	var theme_mini = menu.get_node_or_null("HubShell/SidebarPanel/SidebarMargin/SidebarVBox/SidebarFooter/ThemeMiniBox")
	assert_null(theme_mini, "ThemeMiniBox quick UI-color picker must be removed from SidebarFooter")
	var user_chip = menu.get_node_or_null("HubShell/SidebarPanel/SidebarMargin/SidebarVBox/SidebarFooter/UserChip")
	assert_not_null(user_chip, "UserChip must remain in SidebarFooter")

	# 4 clean Settings subtabs + Swipe-Throw toggle + visible TURN/Tunnel info card + Audio sliders
	assert_true(menu.select_tab("settings"))
	var subtab_bar = menu.get_node_or_null("HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsSubtabs")
	assert_not_null(subtab_bar, "Settings must expose 4 pill subtabs matching mockup")
	assert_eq(subtab_bar.get_child_count(), 4)
	assert_true(menu.has_method("select_settings_subtab"))
	assert_true(menu.select_settings_subtab("audio"))
	assert_not_null(menu.master_slider, "Settings Audio subtab must host MasterSlider")
	assert_true(menu.select_settings_subtab("controls"))
	assert_not_null(menu.swipe_throw_check, "Settings Controls subtab must expose swipe_throw_check")
	assert_true(menu.select_settings_subtab("network"))
	var turn_info_card = menu.get_node_or_null("HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabNetwork/NetCard/NetVBox/TurnProvidersInfoCard")
	assert_not_null(turn_info_card, "Settings Network subtab must expose free TURN & Tunnel info card")
	assert_true(turn_info_card.visible, "TURN & Tunnel info card must be visible by default")
	assert_true(menu.select_settings_subtab("design"))

	# TopBar Join & External Module Modals
	assert_true(menu.select_tab("play"))
	var join_modal = menu.get_node_or_null("JoinGameModal")
	var mod_modal = menu.get_node_or_null("ExternalModuleModal")
	assert_not_null(join_modal, "JoinGameModal overlay must exist")
	assert_not_null(mod_modal, "ExternalModuleModal overlay must exist")
	assert_false(join_modal.visible)
	assert_false(mod_modal.visible)

	menu.open_join_modal()
	assert_true(join_modal.visible)
	menu.close_modals()
	assert_false(join_modal.visible)

	menu.open_external_module_modal()
	assert_true(mod_modal.visible)
	menu.close_modals()
	assert_false(mod_modal.visible)

func test_spiele_hero_last_selected_and_all_games_in_grid() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	assert_not_null(menu.games_grid.get_node_or_null("AlleAblegenCard"), "AlleAblegenCard must be listed in GamesGrid alongside all games")
	assert_not_null(menu.games_grid.get_node_or_null("WizardCard"), "WizardCard must be listed in GamesGrid")
	assert_not_null(menu.games_grid.get_node_or_null("DoppelkopfCard"), "DoppelkopfCard must be listed in GamesGrid")

	# Hero card displays last_selected_game (defaults to uno)
	assert_true(menu.has_method("refresh_hero_card"))
	assert_eq(menu.get_hero_game_id(), "uno")
	menu.select_game("uno")
	assert_eq(str(menu._profile_svc.get_profile().get("last_selected_game", "")), "uno")

func test_match_setup_deck_selector_and_tunnel_controls() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	assert_not_null(menu.deck_option, "MatchSetup must expose Deck-Auswahl OptionButton")
	assert_gte(menu.deck_option.item_count, 1, "DeckOption must contain at least Standard-Deck")
	assert_not_null(menu.tunnel_toggle_btn, "Lobby must expose Internet-Tunnel button")
	assert_not_null(menu.tunnel_url_edit, "Lobby must expose manual tunnel URL input")

	# Test custom deck integration into _gather_match_options
	var test_decks_dir := "user://test_hub_decks/"
	menu._deck_svc.set_storage_dir(test_decks_dir)
	menu._deck_svc.save_deck({
		"id": "hub_test_deck",
		"name": "Hub Blitz",
		"target_game": "uno",
		"card_skin": "minimal_dark",
		"cards": [{ "kind": "standard", "color": "red", "value": "7", "count": 10 }]
	})
	menu.select_game("uno")
	menu._refresh_deck_option()
	var found_idx := -1
	for i in range(menu.deck_option.item_count):
		if str(menu.deck_option.get_item_metadata(i)) == "hub_test_deck":
			found_idx = i
			break
	assert_gt(found_idx, 0, "Saved custom deck must appear in Match Setup deck_option")
	menu.deck_option.select(found_idx)
	var opts: Dictionary = menu._gather_match_options()
	assert_eq(opts.get("card_skin"), "minimal_dark", "Custom deck card_skin must override match card_skin")
	assert_eq(opts.get("rules", {}).get("custom_deck_cards", []).size(), 10, "Custom deck cards must expand into match rules")
	menu._deck_svc.delete_deck("hub_test_deck")

	# Manual tunnel URL updates QR / serve URL
	menu.start_lan_host(0, 0)
	menu.apply_manual_tunnel_url("https://demo-hub.trycloudflare.com")
	assert_eq(menu._last_host_info.get("join_url"), "https://demo-hub.trycloudflare.com")
	menu.stop_lan_host()

func test_friends_tab_clean_code_and_styled_cards() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	assert_not_null(menu.copy_friend_code_btn, "Friends tab must expose Copy Friend Code button")
	assert_not_null(menu.paste_friend_code_btn, "Friends tab must expose Paste from Clipboard button")
	if menu.my_friend_payload_edit != null:
		assert_false(menu.my_friend_payload_edit.visible, "Raw JSON payload text field must not be exposed visibly in Friends tab")
	assert_true("-" in menu.my_uuid_label.text, "Short readable Friend-ID must be displayed cleanly")

func test_unified_profile_and_stats_screen() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)

	var prof = menu.profile_tab
	assert_not_null(prof, "ProfileScreen must exist")
	assert_true(prof.has_method("select_subtab"), "ProfileScreen must support select_subtab('stats'|'profile')")
	assert_not_null(prof.get_node_or_null("VBoxContainer/IdentityBanner"), "Top Player Identity Banner must exist")
	assert_null(prof.get_node_or_null("VBoxContainer/TabContainer/Identity/Grid/ThemeOption"), "Duplicate ThemeOption must be removed from ProfileScreen")
	assert_null(prof.get_node_or_null("VBoxContainer/TabContainer/Identity/Grid/QualityOption"), "Duplicate QualityOption must be removed from ProfileScreen")

	assert_true(menu.select_tab("stats"))
	assert_true(prof.visible, "select_tab('stats') must display unified Profile & Stats view")
	assert_eq(prof.get_active_subtab(), "stats", "select_tab('stats') must open Statistik subtab")
	assert_true(menu.select_tab("profile"))
	assert_eq(prof.get_active_subtab(), "profile", "select_tab('profile') must open Profil & Backups subtab")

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

func test_footer_update_badge_and_stats_empty_state() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)
	assert_not_null(menu.update_footer_badge, "Sidebar footer must expose UpdateFooterBadge pill")
	assert_true(menu.update_footer_badge.visible)
	menu.update_footer_badge.pressed.emit()
	assert_eq(menu._active_tab_id, "updater", "Clicking UpdateFooterBadge must navigate to updater view")

	var stats_scene = load("res://scenes/main_hub/stats.tscn").instantiate()
	add_child_autofree(stats_scene)
	stats_scene._stats_svc._data = { "summary": {}, "games": {}, "opponents": {} }
	stats_scene.refresh_stats()
	var empty_banner = stats_scene.find_child("EmptyStatsBanner", true, false)
	assert_not_null(empty_banner, "StatsScreen must create EmptyStatsBanner")
	assert_true(empty_banner.visible, "EmptyStatsBanner must be visible when 0 matches exist")
