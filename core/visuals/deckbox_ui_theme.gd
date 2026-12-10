# core/visuals/deckbox_ui_theme.gd
# Global Multi-Style Design System & Console-Grade UI Theme Builder for DeckBox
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
		"surface": Color(0.114, 0.129, 0.169, 0.94),
		"surface_2": Color(0.145, 0.165, 0.216, 0.96),
		"border": Color(1.0, 1.0, 1.0, 0.11),
		"border_strong": Color(0.90, 0.66, 0.24, 0.78),
		"text_primary": Color(0.957, 0.945, 0.918, 1.0),
		"text_muted": Color(0.710, 0.690, 0.651, 1.0),
		"accent": Color(0.898, 0.663, 0.235, 1.0),
		"accent_ink": Color(0.090, 0.078, 0.051, 1.0),
		"btn_normal": Color(0.149, 0.169, 0.220, 0.94),
		"btn_hover": Color(0.196, 0.224, 0.290, 0.98),
		"btn_pressed": Color(0.106, 0.122, 0.161, 0.98)
	},
	"daylight": {
		"bg": Color(0.957, 0.937, 0.902, 1.0),
		"surface": Color(0.996, 0.988, 0.973, 0.96),
		"surface_2": Color(0.922, 0.894, 0.847, 0.98),
		"border": Color(0.165, 0.141, 0.110, 0.14),
		"border_strong": Color(0.788, 0.400, 0.196, 0.72),
		"text_primary": Color(0.141, 0.129, 0.110, 1.0),
		"text_muted": Color(0.353, 0.325, 0.286, 1.0),
		"accent": Color(0.788, 0.400, 0.196, 1.0),
		"accent_ink": Color(1.0, 1.0, 1.0, 1.0),
		"btn_normal": Color(0.933, 0.906, 0.859, 0.98),
		"btn_hover": Color(0.894, 0.859, 0.800, 1.0),
		"btn_pressed": Color(0.835, 0.796, 0.729, 1.0)
	},
	"midnight": {
		"bg": Color(0.031, 0.051, 0.102, 1.0),
		"surface": Color(0.067, 0.106, 0.192, 0.94),
		"surface_2": Color(0.090, 0.141, 0.259, 0.96),
		"border": Color(0.529, 0.765, 1.0, 0.18),
		"border_strong": Color(0.357, 0.753, 0.973, 0.80),
		"text_primary": Color(0.933, 0.961, 1.0, 1.0),
		"text_muted": Color(0.635, 0.722, 0.859, 1.0),
		"accent": Color(0.357, 0.753, 0.973, 1.0),
		"accent_ink": Color(0.024, 0.071, 0.141, 1.0),
		"btn_normal": Color(0.094, 0.145, 0.263, 0.95),
		"btn_hover": Color(0.137, 0.212, 0.373, 0.98),
		"btn_pressed": Color(0.059, 0.094, 0.176, 0.98)
	},
	"emerald_felt": {
		"bg": Color(0.051, 0.114, 0.090, 1.0),
		"surface": Color(0.082, 0.180, 0.141, 0.94),
		"surface_2": Color(0.110, 0.239, 0.188, 0.96),
		"border": Color(0.949, 0.894, 0.776, 0.14),
		"border_strong": Color(0.878, 0.722, 0.361, 0.78),
		"text_primary": Color(0.965, 0.945, 0.894, 1.0),
		"text_muted": Color(0.718, 0.796, 0.741, 1.0),
		"accent": Color(0.878, 0.722, 0.361, 1.0),
		"accent_ink": Color(0.090, 0.078, 0.039, 1.0),
		"btn_normal": Color(0.110, 0.239, 0.188, 0.94),
		"btn_hover": Color(0.149, 0.310, 0.247, 0.98),
		"btn_pressed": Color(0.075, 0.165, 0.129, 0.98)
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
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func make_pill_button(
	bg_color: Color = COL_BTN_NORMAL,
	border_color: Color = COL_BORDER_CYAN,
	corner_radius: int = 12,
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
	bg_color: Color = Color(0.92, 0.48, 0.14, 0.96),
	border_color: Color = COL_BORDER_GOLD,
	corner_radius: int = 14
) -> StyleBoxFlat:
	var sb = make_pill_button(bg_color, border_color, corner_radius, 20, 12)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(bg_color.r, bg_color.g, bg_color.b, 0.35)
	sb.shadow_size = 10
	return sb

static func make_badge_style(accent: Color = Color(0.28, 0.78, 1.0, 0.65), is_active: bool = false) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.88) if not is_active else Color(0.12, 0.17, 0.28, 0.96)
	sb.border_color = COL_BORDER_GOLD if is_active else accent
	sb.set_border_width_all(2 if is_active else 1)
	sb.set_corner_radius_all(14)
	if is_active:
		sb.shadow_color = Color(COL_BORDER_GOLD.r, COL_BORDER_GOLD.g, COL_BORDER_GOLD.b, 0.45)
		sb.shadow_size = 10
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

static func create_theme(style_id: String = "warm_slate") -> Theme:
	var pal := get_palette(style_id)
	var theme = Theme.new()

	var surface: Color = pal["surface"]
	var surface_2: Color = pal["surface_2"]
	var border: Color = pal["border"]
	var border_strong: Color = pal["border_strong"]
	var text_prim: Color = pal["text_primary"]
	var text_muted: Color = pal["text_muted"]
	var accent: Color = pal["accent"]
	var btn_n: Color = pal["btn_normal"]
	var btn_h: Color = pal["btn_hover"]
	var btn_p: Color = pal["btn_pressed"]

	# Panels
	theme.set_stylebox("panel", "PanelContainer", make_glass_panel(surface, border, 16, 14))
	theme.set_stylebox("panel", "TabContainer", make_glass_panel(surface_2, border, 14, 12))

	# Buttons
	var btn_norm = make_pill_button(btn_n, border, 12, 16, 9)
	var btn_hover = make_pill_button(btn_h, border_strong, 12, 16, 9)
	var btn_press = make_pill_button(btn_p, accent, 12, 16, 9)
	var btn_dis = make_pill_button(Color(btn_n.r, btn_n.g, btn_n.b, 0.45), Color(border.r, border.g, border.b, 0.25), 12, 16, 9)
	var btn_focus = make_pill_button(Color(0, 0, 0, 0), accent, 12, 16, 9)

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
	var list_panel = make_glass_panel(surface, border_strong, 12, 8)
	theme.set_stylebox("panel", "ItemList", list_panel)
	theme.set_stylebox("panel", "PopupMenu", list_panel)
	theme.set_color("font_color", "ItemList", text_prim)
	theme.set_color("font_color", "PopupMenu", text_prim)
	theme.set_color("font_hover_color", "PopupMenu", accent)

	return theme
