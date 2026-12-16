# test_wizard_svg_card_builder.gd
# TDD Test Suite: High-Res 512x720 Vector/SVG Wizard Card Builder
extends GutTest

const BUILDER_PATH := "res://core/visuals/wizard_svg_card_builder.gd"

func test_renders_512x720_front_and_back_for_all_wizard_skins() -> void:
	var builder = load(BUILDER_PATH)
	assert_not_null(builder, "WizardSvgCardBuilder script must exist")
	if builder == null:
		return

	var skins := ["wizard_parchment", "wizard_arcane", "wizard_royal"]
	var suits := ["red", "blue", "green", "yellow"]
	for skin in skins:
		var back_img: Image = builder.render_back_image(skin)
		assert_not_null(back_img, "Back image must not be null for %s" % skin)
		assert_eq(back_img.get_width(), 512, "Wizard back SVG width must be 512")
		assert_eq(back_img.get_height(), 720, "Wizard back SVG height must be 720")
		assert_ne(back_img.get_pixel(8, 8), back_img.get_pixel(256, 360), "Back image must have border distinct from center")

		for suit in suits:
			for val in ["1", "7", "10", "13"]:
				var img: Image = builder.render_front_image(suit, val, skin, true, "")
				assert_not_null(img, "Front image must not be null for %s %s %s" % [skin, suit, val])
				assert_eq(img.get_width(), 512, "Wizard front SVG width must be 512")
				assert_eq(img.get_height(), 720, "Wizard front SVG height must be 720")

		var wiz_img: Image = builder.render_front_image("wild", "wizard", skin, true, "")
		var jes_img: Image = builder.render_front_image("wild", "jester", skin, true, "")
		assert_eq(wiz_img.get_width(), 512)
		assert_eq(wiz_img.get_height(), 720)
		assert_eq(jes_img.get_width(), 512)
		assert_eq(jes_img.get_height(), 720)
		assert_ne(wiz_img.get_data(), jes_img.get_data(), "Wizard and Jester SVGs must differ visually in %s" % skin)

func test_ranks_suits_and_colorblind_shapes_are_visually_distinct() -> void:
	var builder = load(BUILDER_PATH)
	assert_not_null(builder)
	if builder == null:
		return

	var img_10: Image = builder.render_front_image("blue", "10", "wizard_parchment", true, "")
	var img_13: Image = builder.render_front_image("blue", "13", "wizard_parchment", true, "")
	assert_ne(img_10.get_data(), img_13.get_data(), "Rank 10 and 13 must render distinct vector glyphs")

	var img_red: Image = builder.render_front_image("red", "7", "wizard_parchment", true, "")
	var img_green: Image = builder.render_front_image("green", "7", "wizard_parchment", true, "")
	assert_ne(img_red.get_data(), img_green.get_data(), "Red and Green suits must render distinct colors & emblems")

	var img_cb1: Image = builder.render_front_image("yellow", "5", "wizard_arcane", true, "")
	var img_cb0: Image = builder.render_front_image("yellow", "5", "wizard_arcane", false, "")
	assert_ne(img_cb1.get_data(), img_cb0.get_data(), "Colorblind shapes must visually appear when colorblind=true")

func test_adversarial_inputs_do_not_break_svg_xml() -> void:
	var builder = load(BUILDER_PATH)
	assert_not_null(builder)
	if builder == null:
		return

	var weird_img: Image = builder.render_front_image("<script>", "\"><svg/>", "unknown_skin", true, "<bad>")
	assert_not_null(weird_img, "Adversarial XML/value inputs must safely fall back without SVG parse failure")
	assert_eq(weird_img.get_width(), 512)
	assert_eq(weird_img.get_height(), 720)
