# test_responsive_layout_bounds.gd
# TDD Red-Green-Refactor Suite: Responsive Layout Bounds, Zero Clipping & Reflow Across All Viewports
extends GutTest

const MAIN_MENU_PATH = "res://scenes/main_hub/main_menu.tscn"
const PACK_EDITOR_PATH = "res://scenes/main_hub/pack_editor.tscn"
const PROFILE_PATH = "res://scenes/main_hub/profile.tscn"
const STATS_PATH = "res://scenes/main_hub/stats.tscn"
const UNO_GAME_PATH = "res://games/uno/ui/uno_game.tscn"
const RULES_DIALOG_SCRIPT = preload("res://scenes/components/rules_book_dialog.gd")
const I18N_SCRIPT = preload("res://core/i18n/i18n_service.gd")

func _resize_ctrl(ctrl: Control, sz: Vector2) -> void:
	ctrl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ctrl.set_deferred("size", sz)
	ctrl.size = sz
	if ctrl.has_method("apply_responsive_layout"):
		ctrl.apply_responsive_layout(sz)
	elif ctrl.has_method("apply_responsive_hud"):
		ctrl.apply_responsive_hud(sz)
	await get_tree().process_frame
	await get_tree().process_frame

func test_main_menu_tabs_fit_without_horizontal_overflow_across_viewports() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)
	await get_tree().process_frame

	var content_stack: Control = menu.get_node("HubShell/WorkspaceVBox/ContentMargin/ContentStack")
	var sidebar: PanelContainer = menu.get_node("HubShell/SidebarPanel")

	for vp in [Vector2(900, 620), Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1080)]:
		await _resize_ctrl(menu, vp)
		var avail_w := content_stack.size.x
		assert_gt(avail_w, 200.0, "ContentStack must have positive width at %s" % vp)

		# Sidebar adapts cleanly on compact viewports
		if vp.x < 1040.0:
			assert_lte(sidebar.size.x, 204.0, "Sidebar must narrow on compact viewport %s" % vp)
		else:
			assert_lte(sidebar.size.x, 252.0, "Sidebar width must stay reasonable on %s" % vp)

		for tab_id in ["play", "friends", "pack_editor", "profile", "stats", "settings", "updater"]:
			assert_true(menu.select_tab(tab_id))
			await get_tree().process_frame
			var tab_node: Control = menu._tabs_map[tab_id]
			assert_lte(
				tab_node.get_combined_minimum_size().x,
				avail_w + 2.0,
				"Tab '%s' min width must not exceed ContentStack width at %s" % [tab_id, vp]
			)

		# Check all 4 Settings subtabs too
		assert_true(menu.select_tab("settings"))
		var subtab_names := {
			"design": "SubtabDesign",
			"audio": "SubtabAudio",
			"controls": "SubtabControls",
			"network": "SubtabNetwork"
		}
		for sub_id in subtab_names.keys():
			assert_true(menu.select_settings_subtab(sub_id))
			await get_tree().process_frame
			var sub_panel: Control = menu.get_node("HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/%s" % subtab_names[sub_id])
			assert_lte(
				sub_panel.get_combined_minimum_size().x,
				avail_w + 2.0,
				"Settings subtab '%s' min width must not overflow at %s" % [sub_id, vp]
			)

func test_main_menu_responsive_reflow_friends_settings_and_modals() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)
	await get_tree().process_frame

	# Friends empty-state label must wrap and expand cleanly (no horizontal push)
	menu.select_tab("friends")
	var friends_list_box: VBoxContainer = menu.friends_list_box
	if friends_list_box.get_child_count() > 0:
		var first_child := friends_list_box.get_child(0)
		var lbl: Label = first_child as Label if first_child is Label else first_child.find_child("*", true, false) as Label
		if lbl != null:
			assert_ne(lbl.autowrap_mode, TextServer.AUTOWRAP_OFF, "Friends empty-state label must wrap")
			assert_true((lbl.size_flags_horizontal & Control.SIZE_EXPAND_FILL) != 0, "Friends empty-state label must expand fill")

	var friends_cols: BoxContainer = menu.get_node("HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns")
	var design_split: BoxContainer = menu.get_node("HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit")
	var theme_grid: Control = menu.get_node("HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/ThemeCardsPanel/ThemeVBox/ThemeCardsGrid")
	var net_tab: BoxContainer = menu.get_node("HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabNetwork")

	await _resize_ctrl(menu, Vector2(900, 620))
	assert_true(friends_cols.vertical, "FriendsColumns must stack vertically below 1040px")
	assert_true(design_split.vertical, "DesignSplit must stack vertically below 1040px")
	assert_true(net_tab.vertical, "SubtabNetwork must stack vertically below 1040px")
	assert_true(theme_grid is GridContainer, "ThemeCardsGrid must be a GridContainer for responsive wrapping")
	if theme_grid is GridContainer:
		assert_eq(theme_grid.columns, 2, "ThemeCardsGrid must switch to 2 columns on compact viewport")

	# Modals must clamp within 900x620 viewport
	var join_card: Control = menu.get_node("JoinGameModal/Center/Card")
	var mod_card: Control = menu.get_node("ExternalModuleModal/Center/Card")
	var help_card: Control = menu.get_node("ModHelpOverlay")
	assert_lte(join_card.get_combined_minimum_size().x, 900.0 - 32.0, "JoinModal must fit 900px width")
	assert_lte(mod_card.get_combined_minimum_size().x, 900.0 - 32.0, "ExternalModuleModal must fit 900px width")
	assert_lte(help_card.size.x, 900.0 - 32.0, "ModHelpOverlay must fit 900px width")

	await _resize_ctrl(menu, Vector2(1280, 720))
	assert_false(friends_cols.vertical, "FriendsColumns must sit side-by-side at 1280px")
	assert_false(design_split.vertical, "DesignSplit must sit side-by-side at 1280px")
	if theme_grid is GridContainer:
		assert_eq(theme_grid.columns, 4, "ThemeCardsGrid must use 4 columns at 1280px")

func test_pack_editor_fits_720p_without_top_or_bottom_clipping_and_reflows() -> void:
	var editor = load(PACK_EDITOR_PATH).instantiate()
	add_child_autofree(editor)
	await _resize_ctrl(editor, Vector2(1280, 720))

	var header: Control = editor.get_node("VBoxContainer/HeaderCard")
	var main_cols: BoxContainer = editor.get_node("VBoxContainer/MainColumns")
	var footer: Control = editor.get_node("VBoxContainer/FooterCard")

	assert_gte(header.position.y, 0.0, "PackEditor HeaderCard must never clip above y=0")
	assert_lte(footer.position.y + footer.size.y, 720.0 + 2.0, "PackEditor FooterCard must fit inside 720p height")
	assert_lte(editor.get_node("VBoxContainer").get_combined_minimum_size().x, 1280.0 + 2.0)
	assert_false(main_cols.vertical, "PackEditor MainColumns must be side-by-side at 1280px")

	await _resize_ctrl(editor, Vector2(900, 620))
	assert_true(main_cols.vertical, "PackEditor MainColumns must stack vertically at 900px")
	assert_lte(editor.get_node("VBoxContainer").get_combined_minimum_size().x, 900.0 + 2.0)

func test_profile_and_stats_responsive_layout() -> void:
	var prof = load(PROFILE_PATH).instantiate()
	add_child_autofree(prof)
	for vp in [Vector2(900, 620), Vector2(1280, 720)]:
		await _resize_ctrl(prof, vp)
		assert_lte(prof.get_node("VBoxContainer").get_combined_minimum_size().x, vp.x + 2.0)

	var stats = load(STATS_PATH).instantiate()
	add_child_autofree(stats)
	await _resize_ctrl(stats, Vector2(900, 620))
	var summary: Node = stats.find_child("SummaryRow", true, false)
	assert_true(summary is GridContainer, "Stats SummaryRow must be a responsive GridContainer")
	if summary is GridContainer:
		assert_lte(summary.columns, 3, "SummaryRow must reduce columns on narrow viewport")
	var charts := stats.find_child("ChartsRow", true, false) as BoxContainer
	assert_not_null(charts)
	assert_true(charts.vertical, "Stats ChartsRow must stack vertically on narrow viewport")

	await _resize_ctrl(stats, Vector2(1280, 720))
	if summary is GridContainer:
		assert_eq(summary.columns, 5, "SummaryRow must show 5 KPI columns at 1280px")
	assert_false(charts.vertical, "Stats ChartsRow must be side-by-side at 1280px")

func test_rules_book_dialog_adapts_to_small_viewports() -> void:
	var dlg: Control = RULES_DIALOG_SCRIPT.new()
	add_child_autofree(dlg)
	var uno_cart = load("res://games/uno/uno_cartridge.gd").new()
	dlg.open_for_rules(uno_cart.get_rules_book(), "de", "warm_slate")

	await _resize_ctrl(dlg, Vector2(640, 480))
	assert_lte(dlg._modal_card.custom_minimum_size.x, 640.0 - 32.0, "Rulebook width must clamp inside 640px")
	assert_lte(dlg._modal_card.custom_minimum_size.y, 480.0 - 32.0, "Rulebook height must clamp inside 480px")
	assert_lte(dlg.special_cards_container.columns, 3, "Rulebook cards grid must reduce columns when narrow")

	await _resize_ctrl(dlg, Vector2(1280, 720))
	assert_eq(dlg.special_cards_container.columns, 4, "Rulebook cards grid must use 4 columns on desktop")

func test_uno_game_hud_prevents_topbar_overlap_and_reserves_hand_clearance() -> void:
	var game = load(UNO_GAME_PATH).instantiate()
	add_child_autofree(game)
	for vp in [Vector2(900, 620), Vector2(1280, 720)]:
		await _resize_ctrl(game, vp)
		var top_left: Control = game.get_node("HudLayer/TopLeftBar")
		var top_right: Control = game.get_node("HudLayer/TopRightControls")
		var bottom_right: Control = game.get_node("HudLayer/BottomRightActions")
		assert_lte(
			top_left.position.x + top_left.size.x,
			top_right.position.x + 2.0,
			"TopLeftBar must not overlap TopRightControls at %s" % vp
		)
		assert_lte(
			bottom_right.position.x + bottom_right.size.x,
			vp.x + 2.0,
			"BottomRightActions must stay inside viewport %s" % vp
		)

func test_adversarial_tiny_viewport_and_language_switch_stability() -> void:
	var menu = load(MAIN_MENU_PATH).instantiate()
	add_child_autofree(menu)
	await _resize_ctrl(menu, Vector2(320, 240))
	assert_gte(menu.get_node("HubShell/SidebarPanel").custom_minimum_size.x, 120.0)

	I18N_SCRIPT.set_language("en")
	await _resize_ctrl(menu, Vector2(1280, 720))
	var content_stack: Control = menu.get_node("HubShell/WorkspaceVBox/ContentMargin/ContentStack")
	for tab_id in ["play", "friends", "settings"]:
		menu.select_tab(tab_id)
		await get_tree().process_frame
		var tab_node: Control = menu._tabs_map[tab_id]
		assert_lte(tab_node.get_combined_minimum_size().x, content_stack.size.x + 2.0)
	I18N_SCRIPT.set_language("de")
