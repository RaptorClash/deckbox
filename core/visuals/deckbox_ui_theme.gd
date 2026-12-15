# core/visuals/deckbox_ui_theme.gd
# Global Multi-Style Design System & Mockup-Aligned UI Theme Builder for DeckBox
class_name DeckBoxUITheme
extends RefCounted

const STYLE_IDS: Array[String] = ["warm_slate", "daylight", "midnight", "emerald_felt"]

const COL_GLASS_BG := Color(0.055, 0.075, 0.135, 0.84)
const COL_GLASS_SURFACE := Color(0.085, 0.115, 0.20, 0.90)
const COL_BORDER_CYAN := Color(0.28, 0.72, 1.0, 0.38)
const COL_BORDER_GOLD := Color(0.98, 0.78, 0.24, 0.85)
const COL_BTN_NORMAL := Color(0.11, 0.15, 0.26, 0.92)
const COL_BTN_HOVER := Color(0.17, 0.24, 0.39, 0.96)
const COL_BTN_PRESSED := Color(0.08, 0.11, 0.20, 0.98)
const COL_TEXT_PRIMARY := Color(0.94, 0.96, 1.0, 1.0)
const COL_TEXT_MUTED := Color(0.68, 0.75, 0.88, 1.0)

const STYLE_PALETTES: Dictionary = {
	"warm_slate": {
		"bg": Color(0.071, 0.078, 0.102, 1.0),
		"sidebar_bg": Color(0.090, 0.102, 0.133, 1.0),
		"surface": Color(0.114, 0.129, 0.169, 0.97),
		"surface_2": Color(0.145, 0.165, 0.216, 0.97),
		"surface_hover": Color(0.176, 0.200, 0.263, 0.99),
		"modal_bg": Color(0.102, 0.118, 0.157, 0.99),
		"border": Color(1.0, 1.0, 1.0, 0.09),
		"border_strong": Color(0.925, 0.725, 0.337, 0.52),
		"text_primary": Color(0.957, 0.945, 0.918, 1.0),
		"text_secondary": Color(0.710, 0.690, 0.651, 1.0),
		"text_muted": Color(0.498, 0.482, 0.451, 1.0),
		"accent": Color(0.898, 0.663, 0.235, 1.0),
		"accent_soft": Color(0.898, 0.663, 0.235, 0.16),
		"accent_ink": Color(0.090, 0.078, 0.051, 1.0),
		"accent_2": Color(0.345, 0.706, 0.820, 1.0),
		"accent_2_soft": Color(0.345, 0.706, 0.820, 0.16),
		"good": Color(0.286, 0.745, 0.525, 1.0),
		"good_soft": Color(0.286, 0.745, 0.525, 0.16),
		"warn": Color(0.910, 0.553, 0.310, 1.0),
		"danger": Color(0.894, 0.361, 0.361, 1.0),
		"btn_normal": Color(0.145, 0.165, 0.216, 0.97),
		"btn_hover": Color(0.176, 0.200, 0.263, 0.99),
		"btn_pressed": Color(0.106, 0.122, 0.161, 0.99)
	},
	"daylight": {
		"bg": Color(0.957, 0.937, 0.902, 1.0),
		"sidebar_bg": Color(0.922, 0.894, 0.847, 1.0),
		"surface": Color(1.0, 1.0, 1.0, 0.98),
		"surface_2": Color(0.965, 0.945, 0.914, 0.98),
		"surface_hover": Color(0.937, 0.910, 0.863, 1.0),
		"modal_bg": Color(1.0, 0.992, 0.976, 0.99),
		"border": Color(0.165, 0.141, 0.110, 0.12),
		"border_strong": Color(0.788, 0.400, 0.208, 0.55),
		"text_primary": Color(0.141, 0.129, 0.110, 1.0),
		"text_secondary": Color(0.353, 0.325, 0.286, 1.0),
		"text_muted": Color(0.541, 0.506, 0.459, 1.0),
		"accent": Color(0.788, 0.400, 0.196, 1.0),
		"accent_soft": Color(0.788, 0.400, 0.196, 0.13),
		"accent_ink": Color(1.0, 1.0, 1.0, 1.0),
		"accent_2": Color(0.133, 0.482, 0.408, 1.0),
		"accent_2_soft": Color(0.133, 0.482, 0.408, 0.13),
		"good": Color(0.129, 0.549, 0.365, 1.0),
		"good_soft": Color(0.129, 0.549, 0.365, 0.14),
		"warn": Color(0.780, 0.463, 0.141, 1.0),
		"danger": Color(0.780, 0.259, 0.259, 1.0),
		"btn_normal": Color(0.965, 0.945, 0.914, 0.98),
		"btn_hover": Color(0.922, 0.894, 0.847, 1.0),
		"btn_pressed": Color(0.875, 0.839, 0.784, 1.0)
	},
	"midnight": {
		"bg": Color(0.031, 0.051, 0.102, 1.0),
		"sidebar_bg": Color(0.047, 0.075, 0.141, 1.0),
		"surface": Color(0.067, 0.106, 0.192, 0.97),
		"surface_2": Color(0.090, 0.141, 0.259, 0.97),
		"surface_hover": Color(0.118, 0.184, 0.329, 0.99),
		"modal_bg": Color(0.059, 0.094, 0.173, 0.99),
		"border": Color(0.529, 0.765, 1.0, 0.14),
		"border_strong": Color(0.357, 0.753, 0.973, 0.56),
		"text_primary": Color(0.933, 0.961, 1.0, 1.0),
		"text_secondary": Color(0.635, 0.722, 0.859, 1.0),
		"text_muted": Color(0.424, 0.518, 0.671, 1.0),
		"accent": Color(0.357, 0.753, 0.973, 1.0),
		"accent_soft": Color(0.357, 0.753, 0.973, 0.16),
		"accent_ink": Color(0.024, 0.071, 0.141, 1.0),
		"accent_2": Color(0.957, 0.725, 0.259, 1.0),
		"accent_2_soft": Color(0.957, 0.725, 0.259, 0.16),
		"good": Color(0.247, 0.831, 0.596, 1.0),
		"good_soft": Color(0.247, 0.831, 0.596, 0.15),
		"warn": Color(0.957, 0.643, 0.259, 1.0),
		"danger": Color(1.0, 0.420, 0.478, 1.0),
		"btn_normal": Color(0.090, 0.141, 0.259, 0.97),
		"btn_hover": Color(0.118, 0.184, 0.329, 0.99),
		"btn_pressed": Color(0.059, 0.094, 0.176, 0.99)
	},
	"emerald_felt": {
		"bg": Color(0.051, 0.114, 0.090, 1.0),
		"sidebar_bg": Color(0.063, 0.141, 0.110, 1.0),
		"surface": Color(0.082, 0.180, 0.141, 0.97),
		"surface_2": Color(0.110, 0.239, 0.188, 0.97),
		"surface_hover": Color(0.141, 0.294, 0.235, 0.99),
		"modal_bg": Color(0.075, 0.161, 0.125, 0.99),
		"border": Color(0.949, 0.894, 0.776, 0.11),
		"border_strong": Color(0.878, 0.722, 0.361, 0.54),
		"text_primary": Color(0.965, 0.945, 0.894, 1.0),
		"text_secondary": Color(0.718, 0.796, 0.741, 1.0),
		"text_muted": Color(0.498, 0.604, 0.533, 1.0),
		"accent": Color(0.878, 0.722, 0.361, 1.0),
		"accent_soft": Color(0.878, 0.722, 0.361, 0.17),
		"accent_ink": Color(0.090, 0.078, 0.039, 1.0),
		"accent_2": Color(0.455, 0.831, 0.659, 1.0),
		"accent_2_soft": Color(0.455, 0.831, 0.659, 0.15),
		"good": Color(0.369, 0.831, 0.604, 1.0),
		"good_soft": Color(0.369, 0.831, 0.604, 0.16),
		"warn": Color(0.910, 0.624, 0.298, 1.0),
		"danger": Color(0.894, 0.400, 0.400, 1.0),
		"btn_normal": Color(0.110, 0.239, 0.188, 0.97),
		"btn_hover": Color(0.141, 0.294, 0.235, 0.99),
		"btn_pressed": Color(0.075, 0.165, 0.129, 0.99)
	}
}

static func get_available_styles() -> Array[String]:
	return STYLE_IDS.duplicate()

static func normalize_style_id(style_id: String) -> String:
	var clean := style_id.strip_edges().to_lower()
	if STYLE_PALETTES.has(clean):
		return clean
	return "warm_slate"

static func get_palette(style_id: String = "warm_slate") -> Dictionary:
	var norm := normalize_style_id(style_id)
	return STYLE_PALETTES[norm].duplicate()

static func make_glass_panel(
	bg_color: Color = COL_GLASS_BG,
	border_color: Color = COL_BORDER_CYAN,
	corner_radius: int = 16,
	pad: int = 14
) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(corner_radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func make_pill_button(
	bg_color: Color = COL_BTN_NORMAL,
	border_color: Color = COL_BORDER_CYAN,
	corner_radius: int = 10,
	pad_x: int = 16,
	pad_y: int = 9
) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

static func make_accent_button(
	bg_color: Color = Color(0.898, 0.663, 0.235, 1.0),
	border_color: Color = Color(1.0, 0.85, 0.45, 0.65),
	corner_radius: int = 10
) -> StyleBoxFlat:
	var sb = make_pill_button(bg_color, border_color, corner_radius, 18, 10)
	sb.set_border_width_all(1)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.24)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	return sb

static func make_badge_style(accent: Color = Color(0.28, 0.78, 1.0, 0.65), is_active: bool = false) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.90) if not is_active else Color(0.12, 0.17, 0.28, 0.96)
	sb.border_color = COL_BORDER_GOLD if is_active else accent
	sb.set_border_width_all(2 if is_active else 1)
	sb.set_corner_radius_all(14)
	if is_active:
		sb.shadow_color = Color(COL_BORDER_GOLD.r, COL_BORDER_GOLD.g, COL_BORDER_GOLD.b, 0.40)
		sb.shadow_size = 10
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

# --- Mockup-Aligned Style Factories ---

static func make_sidebar_panel(style_id: String = "warm_slate") -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal["sidebar_bg"]
	sb.border_color = pal["border"]
	sb.border_width_right = 1
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb

static func make_topbar_panel(style_id: String = "warm_slate") -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var sb := StyleBoxFlat.new()
	var bg_c: Color = pal["bg"]
	sb.bg_color = Color(bg_c.r, bg_c.g, bg_c.b, 0.92)
	sb.border_color = pal["border"]
	sb.border_width_bottom = 1
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb

static func make_nav_button_style(style_id: String = "warm_slate", is_active: bool = false, is_hover: bool = false) -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	if is_active:
		sb.bg_color = pal["accent_soft"]
		sb.border_color = pal["border_strong"]
		sb.set_border_width_all(1)
	elif is_hover:
		sb.bg_color = pal["surface_hover"]
		sb.border_color = Color.TRANSPARENT
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color.TRANSPARENT
	return sb

static func make_card_panel(style_id: String = "warm_slate", highlighted: bool = false, pad: int = 20) -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var border_col: Color = pal["border_strong"] if highlighted else pal["border"]
	var sb := make_glass_panel(pal["surface"], border_col, 20, pad)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.16 if style_id == "daylight" else 0.34)
	sb.shadow_size = 16
	return sb

static func make_soft_panel(style_id: String = "warm_slate", highlighted: bool = false, pad: int = 14) -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal["accent_soft"] if highlighted else pal["surface_2"]
	sb.border_color = pal["accent"] if highlighted else pal["border"]
	sb.set_border_width_all(2 if highlighted else 1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func make_modal_panel(style_id: String = "warm_slate", pad: int = 24) -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var sb := make_glass_panel(pal["modal_bg"], pal["border_strong"], 22, pad)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 28
	sb.shadow_offset = Vector2(0, 10)
	return sb

static func make_badge_pill(bg_color: Color, border_color: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(1 if border_color.a > 0.01 else 0)
	sb.set_corner_radius_all(999)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

static func make_chip_style(style_id: String = "warm_slate") -> StyleBoxFlat:
	var pal := get_palette(style_id)
	return make_badge_pill(pal["surface_2"], pal["border"])

static func make_primary_button_style(style_id: String = "warm_slate", state: String = "normal") -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var acc: Color = pal["accent"]
	var bg: Color = acc
	if state == "hover":
		bg = acc.lightened(0.08)
	elif state == "pressed":
		bg = acc.darkened(0.10)
	var sb := make_pill_button(bg, Color(1.0, 1.0, 1.0, 0.14), 10, 16, 10)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	return sb

static func make_secondary_button_style(style_id: String = "warm_slate", state: String = "normal") -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var bg: Color = pal["surface_2"]
	var br: Color = pal["border"]
	if state == "hover":
		bg = pal["surface_hover"]
		br = pal["border_strong"]
	elif state == "pressed":
		bg = pal["btn_pressed"]
		br = pal["accent"]
	return make_pill_button(bg, br, 10, 15, 9)

static func make_ghost_button_style(style_id: String = "warm_slate", state: String = "normal") -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var bg: Color = Color(0, 0, 0, 0)
	var br: Color = pal["border"]
	if state == "hover":
		bg = pal["surface_2"]
		br = pal["border_strong"]
	elif state == "pressed":
		bg = pal["surface_hover"]
	return make_pill_button(bg, br, 10, 14, 8)

static func make_focus_style(style_id: String = "warm_slate", corner_radius: int = 10) -> StyleBoxFlat:
	var pal := get_palette(style_id)
	var acc: Color = pal["accent"]
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal["accent_soft"]
	sb.border_color = acc
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(corner_radius)
	sb.shadow_color = Color(acc.r, acc.g, acc.b, 0.25)
	sb.shadow_size = 6
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb

static func apply_primary_button(btn: Button, style_id: String = "warm_slate") -> void:
	if btn == null:
		return
	var pal := get_palette(style_id)
	btn.add_theme_stylebox_override("normal", make_primary_button_style(style_id, "normal"))
	btn.add_theme_stylebox_override("hover", make_primary_button_style(style_id, "hover"))
	btn.add_theme_stylebox_override("pressed", make_primary_button_style(style_id, "pressed"))
	btn.add_theme_stylebox_override("focus", make_focus_style(style_id, 10))
	btn.add_theme_color_override("font_color", pal["accent_ink"])
	btn.add_theme_color_override("font_hover_color", pal["accent_ink"])
	btn.add_theme_color_override("font_pressed_color", pal["accent_ink"])

static func apply_secondary_button(btn: Button, style_id: String = "warm_slate") -> void:
	if btn == null:
		return
	var pal := get_palette(style_id)
	btn.add_theme_stylebox_override("normal", make_secondary_button_style(style_id, "normal"))
	btn.add_theme_stylebox_override("hover", make_secondary_button_style(style_id, "hover"))
	btn.add_theme_stylebox_override("pressed", make_secondary_button_style(style_id, "pressed"))
	btn.add_theme_stylebox_override("focus", make_focus_style(style_id, 10))
	btn.add_theme_color_override("font_color", pal["text_primary"])
	btn.add_theme_color_override("font_hover_color", pal["text_primary"])
	btn.add_theme_color_override("font_pressed_color", pal["accent"])

static func apply_ghost_button(btn: Button, style_id: String = "warm_slate") -> void:
	if btn == null:
		return
	var pal := get_palette(style_id)
	btn.add_theme_stylebox_override("normal", make_ghost_button_style(style_id, "normal"))
	btn.add_theme_stylebox_override("hover", make_ghost_button_style(style_id, "hover"))
	btn.add_theme_stylebox_override("pressed", make_ghost_button_style(style_id, "pressed"))
	btn.add_theme_stylebox_override("focus", make_focus_style(style_id, 10))
	btn.add_theme_color_override("font_color", pal["text_secondary"])
	btn.add_theme_color_override("font_hover_color", pal["text_primary"])
	btn.add_theme_color_override("font_pressed_color", pal["accent"])

static func create_theme(style_id: String = "warm_slate") -> Theme:
	var pal := get_palette(style_id)
	var theme = Theme.new()

	var surface: Color = pal["surface"]
	var surface_2: Color = pal["surface_2"]
	var border: Color = pal["border"]
	var border_strong: Color = pal["border_strong"]
	var text_prim: Color = pal["text_primary"]
	var text_sec: Color = pal["text_secondary"]
	var text_muted: Color = pal["text_muted"]
	var accent: Color = pal["accent"]
	var accent_ink: Color = pal["accent_ink"]
	var btn_n: Color = pal["btn_normal"]
	var btn_h: Color = pal["btn_hover"]
	var btn_p: Color = pal["btn_pressed"]

	# Panels
	theme.set_stylebox("panel", "PanelContainer", make_card_panel(style_id, false, 16))

	# TabContainer (clean pill-style tabs matching mockup)
	theme.set_stylebox("panel", "TabContainer", make_glass_panel(surface, border, 16, 14))
	var tabbar_bg := StyleBoxFlat.new()
	tabbar_bg.bg_color = Color(0, 0, 0, 0)
	theme.set_stylebox("tabbar_background", "TabContainer", tabbar_bg)
	theme.set_stylebox("tab_selected", "TabContainer", make_pill_button(accent, border_strong, 999, 14, 7))
	theme.set_stylebox("tab_hovered", "TabContainer", make_pill_button(pal["surface_hover"], border, 999, 14, 7))
	theme.set_stylebox("tab_unselected", "TabContainer", make_pill_button(surface_2, border, 999, 14, 7))
	theme.set_stylebox("tab_focus", "TabContainer", make_focus_style(style_id, 999))
	theme.set_color("font_selected_color", "TabContainer", accent_ink)
	theme.set_color("font_hovered_color", "TabContainer", text_prim)
	theme.set_color("font_unselected_color", "TabContainer", text_sec)

	# Buttons
	var btn_norm = make_pill_button(btn_n, border, 10, 14, 9)
	var btn_hover = make_pill_button(btn_h, border_strong, 10, 14, 9)
	var btn_press = make_pill_button(btn_p, accent, 10, 14, 9)
	var btn_dis = make_pill_button(Color(btn_n.r, btn_n.g, btn_n.b, 0.45), Color(border.r, border.g, border.b, 0.25), 10, 14, 9)
	var btn_focus = make_focus_style(style_id, 10)

	for ctrl_type in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		theme.set_stylebox("normal", ctrl_type, btn_norm)
		theme.set_stylebox("hover", ctrl_type, btn_hover)
		theme.set_stylebox("pressed", ctrl_type, btn_press)
		theme.set_stylebox("disabled", ctrl_type, btn_dis)
		theme.set_stylebox("focus", ctrl_type, btn_focus)
		theme.set_color("font_color", ctrl_type, text_prim)
		theme.set_color("font_hover_color", ctrl_type, text_prim)
		theme.set_color("font_pressed_color", ctrl_type, accent)
		theme.set_color("font_disabled_color", ctrl_type, text_muted)

	# Inputs
	var input_norm = make_pill_button(surface_2, border, 10, 12, 8)
	var input_focus = make_pill_button(surface, accent, 10, 12, 8)
	for inp_type in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", inp_type, input_norm)
		theme.set_stylebox("focus", inp_type, input_focus)
		theme.set_stylebox("read_only", inp_type, input_norm)
		theme.set_color("font_color", inp_type, text_prim)
		theme.set_color("font_placeholder_color", inp_type, text_muted)

	# Labels & RichText
	theme.set_color("font_color", "Label", text_prim)
	theme.set_color("default_color", "RichTextLabel", text_prim)

	# ItemList & PopupMenu
	var list_panel = make_glass_panel(pal["modal_bg"], border_strong, 14, 10)
	theme.set_stylebox("panel", "ItemList", make_glass_panel(surface_2, border, 12, 8))
	theme.set_stylebox("panel", "PopupMenu", list_panel)
	theme.set_color("font_color", "ItemList", text_prim)
	theme.set_color("font_selected_color", "ItemList", accent)
	theme.set_color("font_color", "PopupMenu", text_prim)
	theme.set_color("font_hover_color", "PopupMenu", accent)

	return theme
