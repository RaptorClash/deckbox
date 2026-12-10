# test_rules_book_dialog.gd
# TDD Test Suite: In-Scene Glassmorphic Modular Cartridge RulesBookDialog Component
extends GutTest

const DIALOG_PATH = "res://scenes/components/rules_book_dialog.gd"
const UNO_CARTRIDGE_PATH = "res://games/uno/uno_cartridge.gd"

func test_rules_book_dialog_is_in_scene_overlay_and_renders_uno_rules() -> void:
	var dlg_cls = load(DIALOG_PATH)
	assert_not_null(dlg_cls, "RulesBookDialog script must exist")
	var dlg = dlg_cls.new()
	add_child_autofree(dlg)

	assert_true(dlg is Control, "RulesBookDialog must be an in-scene Control overlay (not native OS AcceptDialog)")
	assert_false(dlg is Window, "RulesBookDialog must not use native Window frame")

	var uno = load(UNO_CARTRIDGE_PATH).new()
	var rb: Dictionary = uno.get_rules_book()
	assert_true(dlg.open_for_rules(rb, "de"), "open_for_rules must succeed for non-empty rules_book")
	assert_true(dlg.visible, "Dialog must become visible")
	assert_gt(dlg.special_cards_container.get_child_count(), 0, "Special cards must be populated")

	# Every special card button must expand cleanly inside its 4-column grid cell (no horizontal clipping)
	for child in dlg.special_cards_container.get_children():
		if child is Control:
			assert_eq(child.size_flags_horizontal, Control.SIZE_EXPAND_FILL, "Special card tile must expand uniformly inside grid")

	# Selecting a special card updates detail title & description
	dlg.select_special_card(0)
	assert_false(dlg.card_detail_title.text.is_empty(), "Card detail title must be populated")
	assert_false(dlg.card_detail_desc.text.is_empty(), "Card detail description must be populated")

func test_rules_book_dialog_supports_custom_plain_text_cartridge_rules() -> void:
	var dlg = load(DIALOG_PATH).new()
	add_child_autofree(dlg)

	var custom_rb := {
		"game_id": "custom_skatt",
		"title": "Custom Kartenspiel Regeln",
		"quickstart": [{ "title": "Ablauf", "desc": "Stiche sammeln und Punkte zählen." }],
		"special_cards": [{ "id": "trump", "badge": "J", "color": "blue", "title": "Bube", "desc": "Höchster Trumpf im Spiel." }]
	}
	assert_true(dlg.open_for_rules(custom_rb, "de"))
	assert_true(dlg.title.contains("Custom Kartenspiel Regeln") or dlg.header_label.text.contains("Custom Kartenspiel Regeln"))
	assert_eq(dlg.special_cards_container.get_child_count(), 1)
	dlg.select_special_card(0)
	assert_eq(dlg.card_detail_title.text, "Bube")

func test_rules_book_dialog_rejects_empty_rules_gracefully() -> void:
	var dlg = load(DIALOG_PATH).new()
	add_child_autofree(dlg)
	assert_false(dlg.open_for_rules({}, "de"), "Empty rules_book must return false and stay hidden")
	assert_false(dlg.visible)
