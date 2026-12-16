# test_card_texture_generator.gd
# GUT 9.x Headless Test Suite: Procedural Card Texture Generator & 3D Material Slots
extends GutTest

const CARD_TEX_GEN_PATH = "res://core/visuals/card_texture_generator.gd"
const CARD_MESH_PATH = "res://assets/3d/card_rounded.glb"

var _gen_script: GDScript

func before_all() -> void:
	if ResourceLoader.exists(CARD_TEX_GEN_PATH):
		_gen_script = load(CARD_TEX_GEN_PATH)

func test_classic_arcade_front_and_back_textures() -> void:
	assert_not_null(_gen_script, "CardTextureGenerator script must exist")
	var sample_cards = [
		{ "id": "r0", "color": "red", "value": "0" },
		{ "id": "b7", "color": "blue", "value": "7" },
		{ "id": "g_skip", "color": "green", "value": "skip" },
		{ "id": "y_rev", "color": "yellow", "value": "reverse" },
		{ "id": "r_d2", "color": "red", "value": "draw_two" },
		{ "id": "w", "color": "wild", "value": "wild" },
		{ "id": "w4", "color": "wild", "value": "wild_draw_four" }
	]

	for card in sample_cards:
		var tex = _gen_script.get_card_front_texture(card, "classic_arcade", true)
		assert_not_null(tex, "Front texture must not be null for %s" % card["id"])
		assert_true(tex is ImageTexture, "Must return ImageTexture")
		assert_gte(tex.get_width(), 128, "Front texture width must be >= 128")
		assert_gte(tex.get_height(), 180, "Front texture height must be >= 180")

		var img: Image = tex.get_image()
		var corner_col = img.get_pixel(4, 4)
		var body_col = img.get_pixel(16, 80)
		var center_col = img.get_pixel(img.get_width() / 2, img.get_height() / 2)
		assert_false(corner_col == body_col and body_col == center_col, "Texture for %s must have distinct visual regions, not flat color" % card["id"])

	var back_tex = _gen_script.get_card_back_texture("classic_arcade")
	assert_not_null(back_tex, "Classic back texture must not be null")
	assert_gte(back_tex.get_width(), 128)
	var back_img: Image = back_tex.get_image()
	assert_ne(back_img.get_pixel(16, 16), back_img.get_pixel(back_img.get_width() / 2, back_img.get_height() / 2), "Back texture must render center logo distinct from background")

func test_minimal_dark_skin_textures() -> void:
	assert_not_null(_gen_script, "CardTextureGenerator script must exist")
	var card = { "id": "b5", "color": "blue", "value": "5" }
	var tex_classic = _gen_script.get_card_front_texture(card, "classic_arcade", true)
	var tex_minimal = _gen_script.get_card_front_texture(card, "minimal_dark", true)
	assert_not_null(tex_minimal, "Minimal dark texture must generate")

	var img_c = tex_classic.get_image()
	var img_m = tex_minimal.get_image()
	# Classic border is bright white; Minimal dark body/border is dark slate
	assert_ne(img_c.get_pixel(4, 4), img_m.get_pixel(4, 4), "Classic Arcade and Minimal Dark skins must differ visually")

	var back_classic = _gen_script.get_card_back_texture("classic_arcade")
	var back_minimal = _gen_script.get_card_back_texture("minimal_dark")
	assert_ne(back_classic.get_image().get_pixel(24, 24), back_minimal.get_image().get_pixel(24, 24), "Card backs must differ between skins")

func test_custom_card_and_adversarial_inputs() -> void:
	assert_not_null(_gen_script, "CardTextureGenerator script must exist")
	var custom_card = {
		"id": "tornado_1",
		"name": "Tornado",
		"color": "wild",
		"value": "custom",
		"actions": [{ "type": "swap_hands" }]
	}
	var tex_custom = _gen_script.get_card_front_texture(custom_card, "classic_arcade", false)
	assert_not_null(tex_custom, "Custom card texture must generate cleanly")

	var empty_tex = _gen_script.get_card_front_texture({}, "unknown_skin", true)
	assert_not_null(empty_tex, "Empty card / unknown skin must safely fall back without null or crash")

func test_3d_card_material_generation_and_caching() -> void:
	assert_not_null(_gen_script, "CardTextureGenerator script must exist")
	var card_scene = load(CARD_MESH_PATH)
	assert_not_null(card_scene, "card_rounded.glb must load")
	var card_inst = card_scene.instantiate()
	add_child_autofree(card_inst)

	var card_data = { "id": "g4", "color": "green", "value": "4" }
	_gen_script.apply_card_materials_to_mesh(card_inst, card_data, "classic_arcade", true, true)

	var mesh_inst: MeshInstance3D = _find_mesh(card_inst)
	assert_not_null(mesh_inst, "Card mesh instance must exist")
	var mat_front = mesh_inst.get_surface_override_material(0)
	var mat_back = mesh_inst.get_surface_override_material(1)
	assert_true(mat_front is StandardMaterial3D, "Surface 0 (Front) must have StandardMaterial3D")
	assert_true(mat_back is StandardMaterial3D, "Surface 1 (Back) must have StandardMaterial3D")
	assert_not_null(mat_front.albedo_texture, "Front material must have generated albedo_texture")
	assert_not_null(mat_back.albedo_texture, "Back material must have generated albedo_texture")

	# Masked card face_up=false should hide face on surface 0
	_gen_script.apply_card_materials_to_mesh(card_inst, { "masked": true }, "classic_arcade", true, false)
	var masked_front = mesh_inst.get_surface_override_material(0)
	assert_eq(masked_front.albedo_texture, _gen_script.get_card_back_texture("classic_arcade"), "Masked card must never show a front texture on surface 0")

func test_flip_dual_sided_3d_card_materials_and_neutral_back() -> void:
	assert_not_null(_gen_script, "CardTextureGenerator script must exist")
	var card_scene = load(CARD_MESH_PATH)
	var card_inst = card_scene.instantiate()
	add_child_autofree(card_inst)

	var light_card = { "id": "b_d2", "color": "blue", "value": "draw_two" }
	var dark_opp_card = { "color": "teal", "value": "draw_five" }
	_gen_script.apply_card_materials_to_mesh(card_inst, light_card, "classic_arcade", true, true, dark_opp_card)

	var mesh_inst: MeshInstance3D = _find_mesh(card_inst)
	assert_not_null(mesh_inst)
	var mat_front = mesh_inst.get_surface_override_material(0)
	var mat_back = mesh_inst.get_surface_override_material(1)
	assert_eq(mat_front.albedo_texture, _gen_script.get_card_front_texture(light_card, "classic_arcade", true))
	assert_eq(mat_back.albedo_texture, _gen_script.get_card_front_texture(dark_opp_card, "classic_arcade", true), "Flip! card back surface must render opposite Flip side texture instead of classic back")

	# Masked opponent/draw-pile card in Flip! mode renders opposite Flip side texture on front/back
	_gen_script.apply_card_materials_to_mesh(card_inst, { "masked": true }, "classic_arcade", true, false, dark_opp_card)
	var flip_masked_mat = mesh_inst.get_surface_override_material(0)
	assert_eq(flip_masked_mat.albedo_texture, _gen_script.get_card_front_texture(dark_opp_card, "classic_arcade", true), "Flip! masked card must show opposite side texture")
	assert_ne(flip_masked_mat.albedo_texture, _gen_script.get_card_back_texture("classic_arcade"), "Flip! masked card must not show classic back")

func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var f = _find_mesh(c)
		if f != null:
			return f
	return null

func test_wizard_cards_10_to_13_wizard_and_jester() -> void:
	assert_not_null(_gen_script, "CardTextureGenerator script must exist")
	var wiz_cards = [
		{ "id": "b10", "color": "blue", "value": "10" },
		{ "id": "g11", "color": "green", "value": "11" },
		{ "id": "r12", "color": "red", "value": "12" },
		{ "id": "y13", "color": "yellow", "value": "13" },
		{ "id": "wiz_1", "color": "wild", "value": "wizard" },
		{ "id": "jes_1", "color": "wild", "value": "jester" }
	]
	for skin in ["classic_arcade", "minimal_dark"]:
		var tex_10 = _gen_script.get_card_front_texture(wiz_cards[0], skin, true)
		var tex_13 = _gen_script.get_card_front_texture(wiz_cards[3], skin, true)
		var tex_wiz = _gen_script.get_card_front_texture(wiz_cards[4], skin, true)
		var tex_jes = _gen_script.get_card_front_texture(wiz_cards[5], skin, true)
		for t in [tex_10, tex_13, tex_wiz, tex_jes]:
			assert_not_null(t)
			assert_true(t is ImageTexture)
		# Wizard and Jester must render visually distinct center artwork
		var img_w: Image = tex_wiz.get_image()
		var img_j: Image = tex_jes.get_image()
		var diff_pixels := 0
		for py in range(60, 212, 8):
			for px in range(40, 152, 8):
				if img_w.get_pixel(px, py) != img_j.get_pixel(px, py):
					diff_pixels += 1
		assert_gt(diff_pixels, 15, "Wizard and Jester textures must differ visually in %s" % skin)
		# 10 vs 13 corner digits must differ
		var img_10: Image = tex_10.get_image()
		var tex_b13 = _gen_script.get_card_front_texture({ "id": "b13", "color": "blue", "value": "13" }, skin, true)
		var img_b13: Image = tex_b13.get_image()
		var corner_diffs := 0
		for py in range(18, 46, 2):
			for px in range(18, 60, 2):
				if img_10.get_pixel(px, py) != img_b13.get_pixel(px, py):
					corner_diffs += 1
		assert_gt(corner_diffs, 5, "10 and 13 corner labels must render distinct digits in %s" % skin)

func test_dedicated_wizard_skins_separation_and_distinct_artwork() -> void:
	assert_not_null(_gen_script, "CardTextureGenerator script must exist")
	var wiz_skins: Array[String] = _gen_script.get_available_skin_ids("wizard")
	assert_has(wiz_skins, "wizard_parchment")
	assert_has(wiz_skins, "wizard_arcane")
	assert_has(wiz_skins, "wizard_royal")
	assert_false("classic_arcade" in wiz_skins, "Wizard skin list must not expose UNO classic_arcade skin")
	assert_false("minimal_dark" in wiz_skins, "Wizard skin list must not expose UNO minimal_dark skin")

	# Backward-compatible UNO list still includes UNO skins
	var uno_skins: Array[String] = _gen_script.get_available_skin_ids()
	assert_has(uno_skins, "classic_arcade")
	assert_has(uno_skins, "minimal_dark")

	# Normalize skin defaults UNO skins to wizard_parchment when game_id is wizard
	assert_eq(_gen_script.normalize_skin("classic_arcade", "wizard"), "wizard_parchment")
	assert_eq(_gen_script.normalize_skin("wizard_arcane", "wizard"), "wizard_arcane")

	var red7 := { "id": "r7", "color": "red", "value": "7" }
	var wiz_card := { "id": "wiz_1", "color": "wild", "value": "wizard" }
	var jes_card := { "id": "jes_1", "color": "wild", "value": "jester" }
	var uno_red7_img: Image = _gen_script.get_card_front_texture(red7, "classic_arcade", true).get_image()
	var uno_back_img: Image = _gen_script.get_card_back_texture("classic_arcade").get_image()

	for wskin in ["wizard_parchment", "wizard_arcane", "wizard_royal"]:
		var f_tex = _gen_script.get_card_front_texture(red7, wskin, true)
		var w_tex = _gen_script.get_card_front_texture(wiz_card, wskin, true)
		var j_tex = _gen_script.get_card_front_texture(jes_card, wskin, true)
		var b_tex = _gen_script.get_card_back_texture(wskin)
		assert_not_null(f_tex)
		assert_not_null(w_tex)
		assert_not_null(j_tex)
		assert_not_null(b_tex)
		assert_ne(f_tex.get_image().get_data(), uno_red7_img.get_data(), "Wizard %s front must differ completely from UNO classic_arcade" % wskin)
		assert_ne(b_tex.get_image().get_data(), uno_back_img.get_data(), "Wizard %s back must differ completely from UNO classic_arcade" % wskin)
		assert_ne(w_tex.get_image().get_data(), j_tex.get_image().get_data(), "Wizard and Jester art must differ in %s" % wskin)
