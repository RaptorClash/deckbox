# scenes/components/rules_book_dialog.gd
# Reusable Modular Cartridge Rulebook Dialog (Displays ONLY the provided game's rules_book)
class_name RulesBookDialog
extends AcceptDialog

const I18nScript = preload("res://core/i18n/i18n_service.gd")
const UIThemeScript = preload("res://core/visuals/deckbox_ui_theme.gd")

var header_label: Label
var tabs: TabContainer
var quickstart_container: VBoxContainer
var special_cards_container: GridContainer
var card_detail_title: Label
var card_detail_desc: Label
var modes_container: VBoxContainer
var house_rules_container: VBoxContainer

var _special_cards_data: Array = []
var _active_lang: String = ""

const CARD_SWATCH_COLORS: Dictionary = {
	"red": Color(0.86, 0.22, 0.22, 1.0),
	"blue": Color(0.18, 0.50, 0.90, 1.0),
	"green": Color(0.18, 0.68, 0.36, 1.0),
	"yellow": Color(0.92, 0.72, 0.14, 1.0),
	"wild": Color(0.16, 0.18, 0.24, 1.0),
	"dark": Color(0.24, 0.12, 0.36, 1.0),
	"pink": Color(0.88, 0.24, 0.58, 1.0),
	"teal": Color(0.10, 0.70, 0.68, 1.0),
	"purple": Color(0.54, 0.24, 0.84, 1.0),
	"orange": Color(0.92, 0.44, 0.12, 1.0)
}

func _init() -> void:
	title = "Spielregeln"
	min_size = Vector2i(740, 520)
	_build_ui()

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	header_label = Label.new()
	header_label.add_theme_font_size_override("font_size", 20)
	root.add_child(header_label)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(680, 400)
	root.add_child(tabs)

	# Tab 1: Quickstart
	var qs_scroll := ScrollContainer.new()
	qs_scroll.name = "QuickstartTab"
	quickstart_container = VBoxContainer.new()
	quickstart_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quickstart_container.add_theme_constant_override("separation", 8)
	qs_scroll.add_child(quickstart_container)
	tabs.add_child(qs_scroll)

	# Tab 2: Special Cards
	var sc_vbox := VBoxContainer.new()
	sc_vbox.name = "SpecialCardsTab"
	sc_vbox.add_theme_constant_override("separation", 10)
	var sc_scroll := ScrollContainer.new()
	sc_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	special_cards_container = GridContainer.new()
	special_cards_container.columns = 4
	special_cards_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	special_cards_container.add_theme_constant_override("h_separation", 8)
	special_cards_container.add_theme_constant_override("v_separation", 8)
	sc_scroll.add_child(special_cards_container)
	sc_vbox.add_child(sc_scroll)

	var detail_panel := PanelContainer.new()
	var detail_v := VBoxContainer.new()
	detail_v.add_theme_constant_override("separation", 4)
	card_detail_title = Label.new()
	card_detail_title.add_theme_font_size_override("font_size", 16)
	card_detail_desc = Label.new()
	card_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_v.add_child(card_detail_title)
	detail_v.add_child(card_detail_desc)
	detail_panel.add_child(detail_v)
	sc_vbox.add_child(detail_panel)
	tabs.add_child(sc_vbox)

	# Tab 3: Modes
	var m_scroll := ScrollContainer.new()
	m_scroll.name = "ModesTab"
	modes_container = VBoxContainer.new()
	modes_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modes_container.add_theme_constant_override("separation", 8)
	m_scroll.add_child(modes_container)
	tabs.add_child(m_scroll)

	# Tab 4: House Rules
	var hr_scroll := ScrollContainer.new()
	hr_scroll.name = "HouseRulesTab"
	house_rules_container = VBoxContainer.new()
	house_rules_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	house_rules_container.add_theme_constant_override("separation", 8)
	hr_scroll.add_child(house_rules_container)
	tabs.add_child(hr_scroll)

func _tr(text_or_key: String) -> String:
	return I18nScript.t(text_or_key, {}, _active_lang)

func _clear_container(c: Node) -> void:
	for child in c.get_children():
		c.remove_child(child)
		child.queue_free()

func _populate_text_cards(container: VBoxContainer, items: Array) -> void:
	_clear_container(container)
	for item in items:
		if item is Dictionary:
			var panel := PanelContainer.new()
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", 4)
			var t_lbl := Label.new()
			t_lbl.text = _tr(str(item.get("title", "")))
			t_lbl.add_theme_font_size_override("font_size", 15)
			var d_lbl := Label.new()
			d_lbl.text = _tr(str(item.get("desc", "")))
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(t_lbl)
			vb.add_child(d_lbl)
			panel.add_child(vb)
			container.add_child(panel)

func open_for_rules(rules_book: Dictionary, lang_override: String = "", ui_style: String = "warm_slate") -> bool:
	if not (rules_book is Dictionary) or rules_book.is_empty():
		hide()
		visible = false
		return false

	_active_lang = lang_override
	theme = UIThemeScript.create_theme(ui_style)

	var resolved_title := _tr(str(rules_book.get("title", "ui.rules.title")))
	title = resolved_title
	header_label.text = resolved_title

	tabs.set_tab_title(0, _tr("ui.rules.tab_quickstart"))
	tabs.set_tab_title(1, _tr("ui.rules.tab_cards"))
	tabs.set_tab_title(2, _tr("ui.rules.tab_modes"))
	tabs.set_tab_title(3, _tr("ui.rules.tab_houserules"))

	var qs: Array = rules_book.get("quickstart", []) if rules_book.get("quickstart") is Array else []
	var sc: Array = rules_book.get("special_cards", []) if rules_book.get("special_cards") is Array else []
	var md: Array = rules_book.get("modes", []) if rules_book.get("modes") is Array else []
	var hr: Array = rules_book.get("house_rules", []) if rules_book.get("house_rules") is Array else []

	_populate_text_cards(quickstart_container, qs)
	_populate_text_cards(modes_container, md)
	_populate_text_cards(house_rules_container, hr)

	tabs.set_tab_hidden(0, qs.is_empty())
	tabs.set_tab_hidden(1, sc.is_empty())
	tabs.set_tab_hidden(2, md.is_empty())
	tabs.set_tab_hidden(3, hr.is_empty())

	_special_cards_data = sc.duplicate(true)
	_clear_container(special_cards_container)
	card_detail_title.text = ""
	card_detail_desc.text = ""

	for i in range(_special_cards_data.size()):
		var entry = _special_cards_data[i]
		if not (entry is Dictionary):
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(148, 72)
		btn.text = "%s\n%s" % [str(entry.get("badge", "✦")), _tr(str(entry.get("title", "")))]
		var col_key := str(entry.get("color", "wild")).to_lower()
		var swatch: Color = CARD_SWATCH_COLORS.get(col_key, CARD_SWATCH_COLORS["wild"])
		var sb := UIThemeScript.make_pill_button(swatch, Color(1, 1, 1, 0.72), 10, 10, 8)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_color_override("font_color", Color(0.12, 0.09, 0.02, 1.0) if col_key == "yellow" else Color.WHITE)
		btn.pressed.connect(select_special_card.bind(i))
		special_cards_container.add_child(btn)

	if _special_cards_data.size() > 0:
		select_special_card(0)

	# Switch to first visible tab
	for idx in range(4):
		if not tabs.is_tab_hidden(idx):
			tabs.current_tab = idx
			break

	if DisplayServer.get_name().to_lower().contains("headless"):
		visible = true
	else:
		popup_centered()
		visible = true
	return true

func select_special_card(index: int) -> void:
	if index < 0 or index >= _special_cards_data.size():
		return
	var entry = _special_cards_data[index]
	if entry is Dictionary:
		card_detail_title.text = _tr(str(entry.get("title", "")))
		card_detail_desc.text = _tr(str(entry.get("desc", "")))
