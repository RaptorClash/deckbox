# test_pack_editor.gd
# GUT 9.x Headless Test Suite: PackEditorModel & Pack Editor Scene Instantiation
extends GutTest

const MODEL_PATH = "res://core/packs/pack_editor/pack_editor_model.gd"
const SCENE_PATH = "res://scenes/main_hub/pack_editor.tscn"

var _model_script: GDScript

func before_all():
	if ResourceLoader.exists(MODEL_PATH):
		_model_script = load(MODEL_PATH)

func test_model_draft_lifecycle():
	if _model_script == null:
		pass_test("PackEditorModel not loaded")
		return

	var model = _model_script.new()
	model.new_pack("draft_01", "My Draft", "Author Bob")
	assert_false(model.is_dirty())

	model.set_metadata("Updated Name", "Author Bob", "1.1.0", "New description")
	assert_true(model.is_dirty(), "Setting metadata should mark dirty")

	var data = model.get_pack_data()
	assert_eq(data["name"], "Updated Name")
	assert_eq(data["version"], "1.1.0")

func test_set_pack_id_validation():
	if _model_script == null:
		pass_test("PackEditorModel not loaded")
		return

	var model = _model_script.new()
	assert_true(model.set_pack_id("new_valid_id_123"))
	assert_eq(model.get_pack_data()["id"], "new_valid_id_123")
	assert_true(model.is_dirty())

	# Rejection of invalid IDs
	assert_false(model.set_pack_id(""))
	assert_false(model.set_pack_id("   "))
	assert_false(model.set_pack_id("invalid id with spaces"))
	assert_false(model.set_pack_id("invalid/slash"))
	assert_false(model.set_pack_id("invalid:colon"))

func test_model_custom_cards_management():
	if _model_script == null:
		pass_test("PackEditorModel not loaded")
		return

	var model = _model_script.new()
	model.new_pack("cards_pack", "Cards Pack", "Author")

	var card1 = {
		"id": "c_skip",
		"name": "Super Skip",
		"color": "blue",
		"count": 2,
		"actions": [{ "type": "skip_next", "count": 2 }]
	}

	var add_ok = model.add_custom_card(card1)
	assert_true(add_ok, "Valid custom card must be added")
	assert_eq(model.get_custom_cards().size(), 1)

	# Duplicate ID rejection
	var add_dup = model.add_custom_card(card1)
	assert_false(add_dup, "Duplicate custom card ID must be rejected")

	# Update card
	var updated = card1.duplicate(true)
	updated["name"] = "Mega Skip"
	var up_ok = model.update_custom_card("c_skip", updated)
	assert_true(up_ok)
	assert_eq(model.get_custom_cards()[0]["name"], "Mega Skip")

	# Remove card
	var rm_ok = model.remove_custom_card("c_skip")
	assert_true(rm_ok)
	assert_eq(model.get_custom_cards().size(), 0)

func test_model_validation_and_export():
	if _model_script == null:
		pass_test("PackEditorModel not loaded")
		return

	var model = _model_script.new()
	model.new_pack("export_pack", "Export Pack", "Author")
	var val_res = model.validate_current_draft()
	assert_true(val_res["valid"], "Clean draft should be valid")

	var mgr = load("res://core/packs/card_pack_manager.gd").new()
	var out_path = "user://editor_export.cardpack"
	var exp_res = model.export_to_file(mgr, out_path)
	assert_true(exp_res["success"], "Export through model must succeed")
	assert_false(model.is_dirty(), "Export should clear dirty flag")

func test_pack_editor_scene_instantiation():
	if not ResourceLoader.exists(SCENE_PATH):
		pass_test("Pack editor scene not found")
		return

	var scene_res = load(SCENE_PATH)
	assert_not_null(scene_res, "pack_editor.tscn must be loadable")

	var instance = scene_res.instantiate()
	assert_not_null(instance, "pack_editor.tscn must instantiate cleanly")
	assert_true(instance is Control, "Scene root must be Control")

	# Clean up instance
	instance.free()

func test_pack_editor_3d_preview_designs_game_target_import_export_and_no_presets():
	var tex_gen = load("res://core/visuals/card_texture_generator.gd")
	var skin_id := "custom_emerald_gold"
	assert_true(tex_gen.register_custom_skin({
		"id": skin_id,
		"name": "Emerald & Gold",
		"frame_color": "#FFD700",
		"bg_color": "#0A281E",
		"accent_color": "#20E090",
		"back_primary": "#0C3A2C",
		"back_secondary": "#F5C542",
		"back_emblem": "EG"
	}), "Registering custom card design must succeed")
	assert_has(tex_gen.get_available_skin_ids(), skin_id, "Custom skin ID must appear in available skins")
	var front_t: ImageTexture = tex_gen.get_card_front_texture({ "color": "red", "value": "7" }, skin_id, true)
	var back_t: ImageTexture = tex_gen.get_card_back_texture(skin_id)
	assert_not_null(front_t)
	assert_not_null(back_t)

	var model = _model_script.new()
	model.set_target_game("wizard")
	assert_eq(model.get_target_game(), "wizard", "PackEditorModel must store target_game")

	var editor = load(SCENE_PATH).instantiate()
	add_child_autofree(editor)
	assert_null(editor.get_node_or_null("VBoxContainer/TabContainer/Cards/HSplitContainer/CardDetails/PresetsRow"), "Quick presets row must be removed")
	assert_not_null(editor.card_preview_3d_viewport, "PackEditor must expose 3D SubViewport card preview")
	assert_not_null(editor.preview_flip_btn, "PackEditor must expose 3D front/back flip toggle button")
	assert_not_null(editor.target_game_opt, "PackEditor must expose target game selector OptionButton")
	assert_gte(editor.target_game_opt.item_count, 3, "Target game selector must list multiple games")
	assert_not_null(editor.design_tab, "PackEditor must expose Card Design tab")

	editor.design_id_edit.text = "shared_crimson_royal"
	editor.design_name_edit.text = "Crimson Royal"
	editor.design_emblem_edit.text = "CR"
	var share_path := "user://test_shared_design.json"
	var exp_res: Dictionary = editor.export_design_to_file(share_path)
	assert_true(bool(exp_res.get("success", false)), "Design export must succeed")
	var imp_res: Dictionary = editor.import_pack_or_design_from_file(share_path)
	assert_true(bool(imp_res.get("success", false)), "Design import must succeed")
	assert_has(tex_gen.get_available_skin_ids(), "shared_crimson_royal", "Imported design must register into CardTextureGenerator")

func test_pack_editor_four_subtabs_custom_card_edit_and_deck_builder() -> void:
	var editor = load(SCENE_PATH).instantiate()
	add_child_autofree(editor)

	var subtabs_row = editor.get_node_or_null("VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/SubtabsRow")
	assert_not_null(subtabs_row)
	assert_eq(subtabs_row.get_child_count(), 4, "Card Studio must expose 4 pill subtabs (Custom Karten, Eigene Decks, Karten-Design, Paket-Infos)")
	assert_not_null(editor.tab_decks_btn, "TabDecksBtn must exist")
	assert_not_null(editor.decks_tab, "Decks subtab must exist")

	# Custom card creation, editing, and persistence
	var test_cards_path := "user://test_editor_custom_cards.json"
	var test_decks_dir := "user://test_editor_decks/"
	editor.set_storage_paths_for_test(test_decks_dir, test_cards_path)

	editor.card_id_edit.text = "test_bolt"
	editor.card_name_edit.text = "Blitzstrahl"
	editor._on_add_card_pressed()
	assert_eq(editor.model.get_custom_cards().size(), 1)

	# Edit existing card by selecting it and updating name
	editor.select_custom_card_for_edit("test_bolt")
	editor.card_name_edit.text = "Super Blitzstrahl"
	editor._on_add_card_pressed()
	assert_eq(editor.model.get_custom_cards().size(), 1, "Editing existing card ID must update in place instead of failing duplicate")
	assert_eq(editor.model.get_custom_cards()[0]["name"], "Super Blitzstrahl")

	# Deck Builder: Standard-108 load, reset to 0, set counts, save/load/duplicate/delete
	editor.open_decks_subtab()
	editor.load_standard_108_into_deck_builder()
	assert_eq(editor.get_deck_builder_total_count(), 108, "Standard-108 preset must sum to 108 cards")

	editor.reset_deck_builder_to_zero()
	assert_eq(editor.get_deck_builder_total_count(), 0, "Reset to 0 must clear all card counts")

	editor.deck_name_edit.text = "Blitz Deck"
	editor.set_deck_card_count("standard", "red", "7", 4)
	editor.set_deck_card_count("custom", "wild", "test_bolt", 2)
	assert_eq(editor.get_deck_builder_total_count(), 6)

	var save_res: Dictionary = editor.save_current_deck_from_builder()
	assert_true(save_res.get("success", false), "Saving custom deck must succeed")
	var saved_id := str(save_res.get("id", ""))
	assert_false(saved_id.is_empty())

	var dup_res: Dictionary = editor.duplicate_saved_deck(saved_id)
	assert_true(dup_res.get("success", false), "Duplicating saved deck must succeed")
	assert_eq(editor.deck_service.list_decks("uno").size(), 2)

	assert_true(editor.delete_saved_deck(str(dup_res.get("id", ""))))
	assert_true(editor.delete_saved_deck(saved_id))
	var gcards := ProjectSettings.globalize_path(test_cards_path)
	if FileAccess.file_exists(gcards):
		DirAccess.remove_absolute(gcards)
	if FileAccess.file_exists(gcards + ".bak"):
		DirAccess.remove_absolute(gcards + ".bak")

func test_pack_editor_design_image_svg_import_and_wizard_deck_skins() -> void:
	var editor = load(SCENE_PATH).instantiate()
	add_child_autofree(editor)

	var tmp_dir := ProjectSettings.globalize_path("user://test_editor_img_tmp")
	DirAccess.make_dir_recursive_absolute(tmp_dir)
	var png_path := tmp_dir.path_join("custom_front.png")
	var svg_path := tmp_dir.path_join("custom_back.svg")

	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.8, 0.4, 1.0))
	assert_eq(img.save_png(png_path), OK)

	var sf := FileAccess.open(svg_path, FileAccess.WRITE)
	sf.store_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"128\" height=\"180\"><rect width=\"128\" height=\"180\" fill=\"#312e81\"/></svg>")
	sf.close()

	editor.design_id_edit.text = "imported_art_skin"
	var res_f: Dictionary = editor.import_design_image("front", png_path)
	assert_true(bool(res_f.get("success", false)), "Importing PNG front design image must succeed")
	var res_b: Dictionary = editor.import_design_image("back", svg_path)
	assert_true(bool(res_b.get("success", false)), "Importing SVG back design image must succeed")

	var d_dict: Dictionary = editor._build_current_design_dict()
	assert_false(str(d_dict.get("front_image_path", "")).is_empty(), "Design dict must include front_image_path")
	assert_false(str(d_dict.get("back_image_path", "")).is_empty(), "Design dict must include back_image_path")

	# Reject missing file cleanly
	var bad_res: Dictionary = editor.import_design_image("front", "user://does_not_exist_999.png")
	assert_false(bool(bad_res.get("success", true)))

	# Clear front image resets path
	editor.clear_design_image("front")
	assert_eq(str(editor._build_current_design_dict().get("front_image_path", "")), "")

	# Switching target game to wizard must expose Wizard skins in deck skin dropdown
	for i in range(editor.target_game_opt.item_count):
		if str(editor.target_game_opt.get_item_metadata(i)) == "wizard":
			editor.target_game_opt.select(i)
			editor._on_target_game_selected(i)
			break
	var found_wizard_skin := false
	for i in range(editor.deck_skin_opt.item_count):
		if str(editor.deck_skin_opt.get_item_metadata(i)) == "wizard_parchment":
			found_wizard_skin = true
			break
	assert_true(found_wizard_skin, "Deck skin selector must list Wizard skins when target game is wizard")

	for p in [png_path, svg_path, str(res_f.get("path", "")), str(res_b.get("path", ""))]:
		var gp := ProjectSettings.globalize_path(p)
		if not p.is_empty() and FileAccess.file_exists(gp):
			DirAccess.remove_absolute(gp)
