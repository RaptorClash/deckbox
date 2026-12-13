# scenes/components/rules_book_dialog.gd
# In-Scene Glassmorphic Modular Cartridge Rulebook Modal (Responsive, Zero-Clipping, Mockup-Aligned)
class_name RulesBookDialog
extends Control

const I18nScript = preload("res://core/i18n/i18n_service.gd")
const UIThemeScript = preload("res://core/visuals/deckbox_ui_theme.gd")

var title: String = "Spielregeln"
var header_label: Label
var tabs: TabContainer
var quickstart_container: VBoxContainer
var special_cards_container: GridContainer
var card_detail_title: Label
var card_detail_desc: Label
var modes_container: VBoxContainer
var house_rules_container: VBoxContainer

var _backdrop: ColorRect
var _modal_card: PanelContainer
var _badge_pill: PanelContainer
var _badge_lbl: Label
var _close_btn: Button
var _subtab_bar: HFlowContainer
var _subtab_btns: Array[Button] = []
var _detail_panel: PanelContainer
var _special_cards_data: Array = []
var _special_card_buttons: Array[Button] = []
var _active_lang: String = ""
var _active_style: String = "warm_slate"

const CARD_SWATCH_COLORS: Dictionary = {
	"red": Color(0.86, 0.24, 0.24, 1.0),
	"blue": Color(0.20, 0.52, 0.90, 1.0),
	"green": Color(0.19, 0.68, 0.38, 1.0),
	"yellow": Color(0.92, 0.72, 0.14, 1.0),
	"wild": Color(0.16, 0.18, 0.24, 1.0),
	"dark": Color(0.24, 0.12, 0.36, 1.0),
	"pink": Color(0.88, 0.24, 0.58, 1.0),
	"teal": Color(0.10, 0.70, 0.68, 1.0),
	"purple": Color(0.54, 0.24, 0.84, 1.0),
	"orange": Color(0.92, 0.44, 0.12, 1.0)
}

func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 120
	_build_ui()

func popup_centered(_minsize: Vector2i = Vector2i.ZERO) -> void:
	apply_responsive_layout()
	visible = true

func apply_responsive_layout(target_size: Vector2 = Vector2.ZERO) -> void:
	var vp := target_size if (target_size.x > 0.0 and target_size.y > 0.0) else size
	if vp.x <= 0.0 or vp.y <= 0.0:
		var root_vp := get_viewport()
		vp = root_vp.get_visible_rect().size if root_vp != null else Vector2(1280.0, 720.0)
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var modal_w := clampf(vp.x - 48.0, 280.0, 840.0)
	var modal_h := clampf(vp.y - 48.0, 280.0, 600.0)
	if _modal_card != null:
		_modal_card.custom_minimum_size = Vector2(modal_w, modal_h)
	if tabs != null:
		tabs.custom_minimum_size = Vector2(0.0, maxf(160.0, modal_h - 170.0))
	if special_cards_container != null:
		special_cards_container.columns = 4 if modal_w >= 680.0 else (3 if modal_w >= 480.0 else 2)

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.03, 0.06, 0.74)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			hide()
	)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_modal_card = PanelContainer.new()
	_modal_card.custom_minimum_size = Vector2(780, 520)
	_modal_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_modal_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_modal_card)
	resized.connect(apply_responsive_layout)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	_modal_card.add_child(root)

	# Header Row: Badge + Title on Left, Close Button on Right
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root.add_child(hdr)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	hdr.add_child(title_col)

	_badge_pill = PanelContainer.new()
	_badge_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_badge_lbl = Label.new()
	_badge_lbl.text = "MODULARES REGELBUCH"
	_badge_lbl.add_theme_font_size_override("font_size", 11)
	_badge_pill.add_child(_badge_lbl)
	title_col.add_child(_badge_pill)

	header_label = Label.new()
	header_label.add_theme_font_size_override("font_size", 22)
	title_col.add_child(header_label)

	_close_btn = Button.new()
	_close_btn.text = "✕ Schließen"
	_close_btn.custom_minimum_size = Vector2(110, 36)
	_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_btn.pressed.connect(hide)
	hdr.add_child(_close_btn)

	# Custom Pill Subtab Bar
	_subtab_bar = HFlowContainer.new()
	_subtab_bar.add_theme_constant_override("h_separation", 8)
	_subtab_bar.add_theme_constant_override("v_separation", 6)
	root.add_child(_subtab_bar)

	for i in range(4):
		var tb := Button.new()
		tb.pressed.connect(_select_tab.bind(i))
		_subtab_bar.add_child(tb)
		_subtab_btns.append(tb)

	# Internal TabContainer (tabs_visible = false, controlled by pill subtabs)
	tabs = TabContainer.new()
	tabs.tabs_visible = false
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(0, 260)
	tabs.clip_contents = true
	root.add_child(tabs)

	# Tab 1: Quickstart
	var qs_scroll := ScrollContainer.new()
	qs_scroll.name = "QuickstartTab"
	qs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	quickstart_container = VBoxContainer.new()
	quickstart_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quickstart_container.add_theme_constant_override("separation", 10)
	qs_scroll.add_child(quickstart_container)
	tabs.add_child(qs_scroll)

	# Tab 2: Special Cards (4-column uniform grid + docked detail card below)
	var sc_vbox := VBoxContainer.new()
	sc_vbox.name = "SpecialCardsTab"
	sc_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_vbox.add_theme_constant_override("separation", 12)

	var sc_scroll := ScrollContainer.new()
	sc_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	special_cards_container = GridContainer.new()
	special_cards_container.columns = 4
	special_cards_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	special_cards_container.add_theme_constant_override("h_separation", 10)
	special_cards_container.add_theme_constant_override("v_separation", 10)
	sc_scroll.add_child(special_cards_container)
	sc_vbox.add_child(sc_scroll)

	_detail_panel = PanelContainer.new()
	_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var detail_v := VBoxContainer.new()
	detail_v.add_theme_constant_override("separation", 4)
	card_detail_title = Label.new()
	card_detail_title.add_theme_font_size_override("font_size", 16)
	card_detail_desc = Label.new()
	card_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_v.add_child(card_detail_title)
	detail_v.add_child(card_detail_desc)
	_detail_panel.add_child(detail_v)
	sc_vbox.add_child(_detail_panel)
	tabs.add_child(sc_vbox)

	# Tab 3: Modes
	var m_scroll := ScrollContainer.new()
	m_scroll.name = "ModesTab"
	m_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modes_container = VBoxContainer.new()
	modes_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modes_container.add_theme_constant_override("separation", 10)
	m_scroll.add_child(modes_container)
	tabs.add_child(m_scroll)

	# Tab 4: House Rules
	var hr_scroll := ScrollContainer.new()
	hr_scroll.name = "HouseRulesTab"
	hr_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	house_rules_container = VBoxContainer.new()
	house_rules_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	house_rules_container.add_theme_constant_override("separation", 10)
	hr_scroll.add_child(house_rules_container)
	tabs.add_child(hr_scroll)

	_apply_modal_styles("warm_slate")

func _apply_modal_styles(style_id: String) -> void:
	_active_style = UIThemeScript.normalize_style_id(style_id)
	var pal := UIThemeScript.get_palette(_active_style)
	theme = UIThemeScript.create_theme(_active_style)
	if _modal_card != null:
		_modal_card.add_theme_stylebox_override("panel", UIThemeScript.make_modal_panel(_active_style, 24))
	if _badge_pill != null:
		_badge_pill.add_theme_stylebox_override("panel", UIThemeScript.make_badge_pill(pal["accent_soft"], Color.TRANSPARENT))
	if _badge_lbl != null:
		_badge_lbl.add_theme_color_override("font_color", pal["accent"])
	if _close_btn != null:
		UIThemeScript.apply_ghost_button(_close_btn, _active_style)
	if _detail_panel != null:
		_detail_panel.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(_active_style, false, 14))
	if card_detail_desc != null:
		card_detail_desc.add_theme_color_override("font_color", pal["text_secondary"])
	var empty_tab_panel := StyleBoxEmpty.new()
	if tabs != null:
		tabs.add_theme_stylebox_override("panel", empty_tab_panel)
	_refresh_subtab_button_styles()

func _select_tab(idx: int) -> void:
	if tabs == null or idx < 0 or idx >= 4:
		return
	if tabs.is_tab_hidden(idx):
		return
	tabs.current_tab = idx
	_refresh_subtab_button_styles()

func _refresh_subtab_button_styles() -> void:
	if tabs == null:
		return
	for i in range(_subtab_btns.size()):
		var b := _subtab_btns[i]
		b.visible = not tabs.is_tab_hidden(i)
		if i == tabs.current_tab:
			UIThemeScript.apply_primary_button(b, _active_style)
		else:
			UIThemeScript.apply_secondary_button(b, _active_style)

func _tr(text_or_key: String) -> String:
	return I18nScript.t(text_or_key, {}, _active_lang)

func _clear_container(c: Node) -> void:
	for child in c.get_children():
		c.remove_child(child)
		child.queue_free()

func _populate_text_cards(container: VBoxContainer, items: Array) -> void:
	_clear_container(container)
	var pal := UIThemeScript.get_palette(_active_style)
	for item in items:
		if item is Dictionary:
			var panel := PanelContainer.new()
			panel.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(_active_style, false, 14))
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", 4)
			var t_lbl := Label.new()
			t_lbl.text = _tr(str(item.get("title", "")))
			t_lbl.add_theme_font_size_override("font_size", 15)
			var d_lbl := Label.new()
			d_lbl.text = _tr(str(item.get("desc", "")))
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.add_theme_color_override("font_color", pal["text_secondary"])
			vb.add_child(t_lbl)
			vb.add_child(d_lbl)
			panel.add_child(vb)
			container.add_child(panel)

func open_for_rules(rules_book: Dictionary, lang_override: String = "", ui_style: String = "warm_slate") -> bool:
	if not (rules_book is Dictionary) or rules_book.is_empty():
		hide()
		return false

	_active_lang = lang_override
	_apply_modal_styles(ui_style)

	var resolved_title := _tr(str(rules_book.get("title", "ui.rules.title")))
	title = resolved_title
	header_label.text = resolved_title

	var tab_titles := [
		_tr("ui.rules.tab_quickstart"),
		_tr("ui.rules.tab_cards"),
		_tr("ui.rules.tab_modes"),
		_tr("ui.rules.tab_houserules")
	]
	for i in range(4):
		tabs.set_tab_title(i, tab_titles[i])
		if i < _subtab_btns.size():
			_subtab_btns[i].text = tab_titles[i]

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
	_special_card_buttons.clear()
	_clear_container(special_cards_container)
	card_detail_title.text = ""
	card_detail_desc.text = ""

	var pal := UIThemeScript.get_palette(_active_style)
	for i in range(_special_cards_data.size()):
		var entry = _special_cards_data[i]
		if not (entry is Dictionary):
			continue
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 108)
		btn.add_theme_stylebox_override("normal", UIThemeScript.make_soft_panel(_active_style, false, 10))
		btn.add_theme_stylebox_override("hover", UIThemeScript.make_soft_panel(_active_style, true, 10))
		btn.add_theme_stylebox_override("pressed", UIThemeScript.make_soft_panel(_active_style, true, 10))

		var tile_v := VBoxContainer.new()
		tile_v.set_anchors_preset(Control.PRESET_FULL_RECT)
		tile_v.alignment = BoxContainer.ALIGNMENT_CENTER
		tile_v.add_theme_constant_override("separation", 6)
		tile_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tile_v)

		var col_key := str(entry.get("color", "wild")).to_lower()
		var swatch: Color = CARD_SWATCH_COLORS.get(col_key, CARD_SWATCH_COLORS["wild"])
		var mini_card := PanelContainer.new()
		mini_card.custom_minimum_size = Vector2(46, 56)
		mini_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mini_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_card.add_theme_stylebox_override("panel", UIThemeScript.make_pill_button(swatch, Color(1, 1, 1, 0.85), 8, 6, 4))
		var mini_lbl := Label.new()
		mini_lbl.text = str(entry.get("badge", "✦"))
		mini_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mini_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mini_lbl.add_theme_font_size_override("font_size", 15)
		mini_lbl.add_theme_color_override("font_color", Color(0.12, 0.09, 0.02, 1.0) if col_key == "yellow" else Color.WHITE)
		mini_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_card.add_child(mini_lbl)
		tile_v.add_child(mini_card)

		var name_lbl := Label.new()
		name_lbl.text = _tr(str(entry.get("title", "")))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", pal["text_primary"])
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile_v.add_child(name_lbl)

		btn.pressed.connect(select_special_card.bind(i))
		special_cards_container.add_child(btn)
		_special_card_buttons.append(btn)

	if _special_cards_data.size() > 0:
		select_special_card(0)

	for idx in range(4):
		if not tabs.is_tab_hidden(idx):
			tabs.current_tab = idx
			break
	_refresh_subtab_button_styles()
	apply_responsive_layout()

	visible = true
	return true

func select_special_card(index: int) -> void:
	if index < 0 or index >= _special_cards_data.size():
		return
	var entry = _special_cards_data[index]
	if entry is Dictionary:
		card_detail_title.text = _tr(str(entry.get("title", "")))
		card_detail_desc.text = _tr(str(entry.get("desc", "")))
	for i in range(_special_card_buttons.size()):
		var b := _special_card_buttons[i]
		b.add_theme_stylebox_override("normal", UIThemeScript.make_soft_panel(_active_style, i == index, 10))
