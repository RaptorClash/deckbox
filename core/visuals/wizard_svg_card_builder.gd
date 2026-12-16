# core/visuals/wizard_svg_card_builder.gd
# High-Resolution (512x720) Procedural SVG Vector Card Renderer for Zauber-Stiche (Wizard)
# Uses pure SVG <path> vector glyphs (no <text> font dependency) rasterized via Godot ThorVG.
class_name WizardSvgCardBuilder
extends RefCounted

const TEX_W: int = 512
const TEX_H: int = 720

const VALID_SKINS: Array[String] = ["wizard_parchment", "wizard_arcane", "wizard_royal"]
const VALID_SUITS: Array[String] = ["red", "blue", "green", "yellow", "wild"]

# Normalized 100x140 stroke-ready / filled vector glyph paths for crisp rank & corner labels
const GLYPH_PATHS: Dictionary = {
	"0": "M50,12 C74,12 88,34 88,70 C88,106 74,128 50,128 C26,128 12,106 12,70 C12,34 26,12 50,12 Z M50,32 C37,32 31,46 31,70 C31,94 37,108 50,108 C63,108 69,94 69,70 C69,46 63,32 50,32 Z",
	"1": "M58,12 L58,110 L78,110 L78,128 L24,128 L24,110 L40,110 L40,42 L22,52 L16,36 L44,12 Z",
	"2": "M16,42 C18,22 33,12 53,12 C74,12 87,25 87,44 C87,62 75,74 52,92 L38,108 L88,108 L88,128 L14,128 L14,110 L45,78 C62,62 68,54 68,44 C68,35 61,29 51,29 C40,29 34,36 33,47 Z",
	"3": "M18,32 C26,18 39,12 54,12 C74,12 86,23 86,39 C86,52 78,61 66,65 C81,69 89,80 89,95 C89,115 73,128 50,128 C33,128 21,121 14,108 L29,96 C34,105 41,110 51,110 C62,110 70,103 70,93 C70,82 61,76 46,76 L38,76 L38,59 L46,59 C60,59 67,52 67,42 C67,34 60,29 50,29 C41,29 35,34 31,42 Z",
	"4": "M55,12 L74,12 L74,82 L90,82 L90,100 L74,100 L74,128 L55,128 L55,100 L12,100 L12,83 L55,12 Z M55,41 L32,82 L55,82 Z",
	"5": "M22,12 L84,12 L84,31 L39,31 L36,54 C42,51 48,49 55,49 C76,49 90,64 90,87 C90,113 73,128 49,128 C32,128 20,121 13,108 L29,96 C34,105 41,110 50,110 C62,110 70,101 70,88 C70,74 62,66 49,66 C41,66 35,69 30,74 L17,68 Z",
	"6": "M78,24 L65,37 C60,31 55,29 48,29 C35,29 29,43 29,63 C35,56 44,52 54,52 C74,52 89,67 89,89 C89,113 73,128 50,128 C24,128 11,109 11,72 C11,34 25,12 50,12 C62,12 71,16 78,24 Z M50,69 C39,69 31,77 31,89 C31,102 39,110 50,110 C62,110 69,102 69,89 C69,77 62,69 50,69 Z",
	"7": "M14,12 L88,12 L88,28 L46,128 L25,128 L64,31 L14,31 Z",
	"8": "M50,12 C70,12 83,23 83,40 C83,52 76,61 65,66 C79,71 87,82 87,96 C87,116 72,128 50,128 C28,128 13,116 13,96 C13,82 21,71 35,66 C24,61 17,52 17,40 C17,23 30,12 50,12 Z M50,29 C40,29 34,34 34,42 C34,51 41,57 50,57 C59,57 66,51 66,42 C66,34 60,29 50,29 Z M50,74 C39,74 32,82 32,93 C32,104 39,111 50,111 C61,111 68,104 68,93 C68,82 61,74 50,74 Z",
	"9": "M22,116 L35,103 C40,109 45,111 52,111 C65,111 71,97 71,77 C65,84 56,88 46,88 C26,88 11,73 11,51 C11,27 27,12 50,12 C76,12 89,31 89,68 C89,106 75,128 50,128 C38,128 29,124 22,116 Z M50,71 C61,71 69,63 69,51 C69,38 61,30 50,30 C38,30 31,38 31,51 C31,63 38,71 50,71 Z",
	"Z": "M16,14 L86,14 L86,32 L38,108 L86,108 L86,128 L14,128 L14,110 L62,34 L16,34 Z",
	"N": "M16,128 L16,14 L35,14 L67,90 L67,14 L85,14 L85,128 L66,128 L34,51 L34,128 Z",
	"W": "M8,14 L27,14 L38,90 L50,30 L62,30 L74,90 L85,14 L104,14 L84,128 L65,128 L56,68 L47,128 L28,128 Z",
	"?": "M26,44 C26,24 38,12 54,12 C72,12 84,23 84,41 C84,56 76,65 62,74 C56,78 54,83 54,92 L54,97 L38,97 L38,90 C38,77 43,69 54,61 C62,55 66,50 66,41 C66,33 61,28 53,28 C45,28 41,34 40,46 Z M38,108 L56,108 L56,128 L38,128 Z"
}

static func _sanitize_skin(skin: String) -> String:
	var s := skin.strip_edges().to_lower()
	return s if s in VALID_SKINS else "wizard_parchment"

static func _sanitize_suit(col_name: String) -> String:
	var c := col_name.strip_edges().to_lower()
	return c if c in VALID_SUITS else "wild"

static func _sanitize_value(val_name: String) -> String:
	var v := val_name.strip_edges().to_lower()
	if v in ["wizard", "jester"]:
		return v
	for i in range(0, 14):
		if v == str(i):
			return v
	return "?"

static func _skin_theme(skin: String) -> Dictionary:
	match _sanitize_skin(skin):
		"wizard_arcane":
			return {
				"outer": "#14182E",
				"bg_top": "#151A34",
				"bg_bot": "#090B17",
				"panel_top": "#1B2242",
				"panel_bot": "#0D1124",
				"frame_gold": "#F4C44E",
				"frame_dim": "#6D4AFF",
				"ink": "#F8FAFC",
				"ink_stroke": "#070914",
				"back_top": "#23124A",
				"back_bot": "#080A14",
				"back_accent": "#C084FC",
				"back_sub": "#38BDF8",
				"suits": {
					"red": { "main": "#FB3748", "hi": "#FF8A95", "lo": "#991B1B", "pill": "#3A111D" },
					"blue": { "main": "#2E90FA", "hi": "#7CC4FF", "lo": "#1E40AF", "pill": "#102344" },
					"green": { "main": "#22D37A", "hi": "#7CF2B5", "lo": "#15803D", "pill": "#0D2B22" },
					"yellow": { "main": "#FBBF24", "hi": "#FDE68A", "lo": "#B45309", "pill": "#33220B" },
					"wild": { "main": "#A855F7", "hi": "#E9D5FF", "lo": "#581C87", "pill": "#22103E" }
				}
			}
		"wizard_royal":
			return {
				"outer": "#FAF7F0",
				"bg_top": "#FFFFFF",
				"bg_bot": "#EFECE3",
				"panel_top": "#F8F5EC",
				"panel_bot": "#E8E1D0",
				"frame_gold": "#C59428",
				"frame_dim": "#1E293B",
				"ink": "#0F172A",
				"ink_stroke": "#FFFFFF",
				"back_top": "#881320",
				"back_bot": "#4B0912",
				"back_accent": "#F3CE68",
				"back_sub": "#1E3A8A",
				"suits": {
					"red": { "main": "#DC2626", "hi": "#F87171", "lo": "#7F1D1D", "pill": "#DC2626" },
					"blue": { "main": "#1D4ED8", "hi": "#60A5FA", "lo": "#1E3A8A", "pill": "#1D4ED8" },
					"green": { "main": "#15803D", "hi": "#4ADE80", "lo": "#14532D", "pill": "#15803D" },
					"yellow": { "main": "#D97706", "hi": "#FBBF24", "lo": "#78350F", "pill": "#D97706" },
					"wild": { "main": "#6D28D9", "hi": "#C4B5FD", "lo": "#3B0764", "pill": "#4C1D95" }
				}
			}
		_: # wizard_parchment
			return {
				"outer": "#D6AF56",
				"bg_top": "#FBF3DE",
				"bg_bot": "#E6D3A7",
				"panel_top": "#F6E9C8",
				"panel_bot": "#DEC690",
				"frame_gold": "#C48F28",
				"frame_dim": "#6E4D19",
				"ink": "#291A0B",
				"ink_stroke": "#FBF3DE",
				"back_top": "#1A3568",
				"back_bot": "#0B1630",
				"back_accent": "#F4CA58",
				"back_sub": "#60A5FA",
				"suits": {
					"red": { "main": "#C82323", "hi": "#F26B5B", "lo": "#7A1212", "pill": "#B91C1C" },
					"blue": { "main": "#1A56C4", "hi": "#60A5FA", "lo": "#0F2F73", "pill": "#1D4ED8" },
					"green": { "main": "#187D3E", "hi": "#4ADE80", "lo": "#0E4A24", "pill": "#15803D" },
					"yellow": { "main": "#D48806", "hi": "#FCD34D", "lo": "#854D0E", "pill": "#B45309" },
					"wild": { "main": "#7C3AED", "hi": "#DDD6FE", "lo": "#4C1D95", "pill": "#5B21B6" }
				}
			}

static func render_front_image(col_name: String, val_name: String, skin: String = "wizard_parchment", colorblind: bool = true, chosen_col: String = "") -> Image:
	var s_skin := _sanitize_skin(skin)
	var s_col := _sanitize_suit(col_name)
	var s_chosen := _sanitize_suit(chosen_col) if not chosen_col.strip_edges().is_empty() else ""
	var eff_col := s_chosen if (s_col == "wild" and not s_chosen.is_empty() and s_chosen != "wild") else s_col
	var s_val := _sanitize_value(val_name)

	var svg := _build_front_svg(eff_col, s_val, s_skin, colorblind)
	return _rasterize_svg(svg, s_skin)

static func render_back_image(skin: String = "wizard_parchment") -> Image:
	var s_skin := _sanitize_skin(skin)
	var svg := _build_back_svg(s_skin)
	return _rasterize_svg(svg, s_skin)

static func _rasterize_svg(svg: String, skin: String) -> Image:
	var img := Image.new()
	var err := img.load_svg_from_string(svg, 1.0)
	if err != OK or img.is_empty():
		var fallback := Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGBA8)
		fallback.fill(Color.html(_skin_theme(skin)["bg_top"]))
		return fallback
	if img.get_width() != TEX_W or img.get_height() != TEX_H:
		img.resize(TEX_W, TEX_H, Image.INTERPOLATE_LANCZOS)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img

static func _corner_label(val_name: String) -> String:
	if val_name == "wizard":
		return "Z"
	if val_name == "jester":
		return "N"
	return val_name

static func _build_glyph_group(text: String, x: float, y: float, target_h: float, fill: String, stroke: String = "", stroke_w: float = 0.0, rotate_180_pivot: Vector2 = Vector2(-1.0, -1.0)) -> String:
	var scale := target_h / 140.0
	var advance := 102.0 * scale
	var parts: PackedStringArray = []
	var transform_prefix := ""
	if rotate_180_pivot.x >= 0.0:
		transform_prefix = "<g transform=\"rotate(180 %.2f %.2f)\">" % [rotate_180_pivot.x, rotate_180_pivot.y]
	var stroke_attr := "" if stroke.is_empty() or stroke_w <= 0.0 else " stroke=\"%s\" stroke-width=\"%.2f\" stroke-linejoin=\"round\" paint-order=\"stroke fill\"" % [stroke, stroke_w / maxf(0.1, scale)]
	for i in range(text.length()):
		var ch := text.substr(i, 1).to_upper()
		var path_d: String = GLYPH_PATHS.get(ch, GLYPH_PATHS["?"])
		var gx := x + float(i) * advance
		parts.append("<g transform=\"translate(%.2f %.2f) scale(%.4f)\"><path d=\"%s\" fill=\"%s\"%s/></g>" % [gx, y, scale, path_d, fill, stroke_attr])
	var body := "".join(parts)
	if not transform_prefix.is_empty():
		return transform_prefix + body + "</g>"
	return body

static func _glyph_text_width(text: String, target_h: float) -> float:
	if text.is_empty():
		return 0.0
	var scale := target_h / 140.0
	return (float(text.length() - 1) * 102.0 + 96.0) * scale

static func _build_cb_shape_svg(suit: String, cx: float, cy: float, r: float, fill: String, stroke: String) -> String:
	match suit:
		"red":
			var p1 := "%.1f,%.1f" % [cx, cy - r]
			var p2 := "%.1f,%.1f" % [cx + r * 0.92, cy + r * 0.82]
			var p3 := "%.1f,%.1f" % [cx - r * 0.92, cy + r * 0.82]
			return "<polygon points=\"%s %s %s\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2.5\" stroke-linejoin=\"round\"/>" % [p1, p2, p3, fill, stroke]
		"blue":
			var d1 := "%.1f,%.1f" % [cx, cy - r]
			var d2 := "%.1f,%.1f" % [cx + r * 0.82, cy]
			var d3 := "%.1f,%.1f" % [cx, cy + r]
			var d4 := "%.1f,%.1f" % [cx - r * 0.82, cy]
			return "<polygon points=\"%s %s %s %s\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2.5\" stroke-linejoin=\"round\"/>" % [d1, d2, d3, d4, fill, stroke]
		"green":
			return "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"%.1f\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2.5\"/>" % [cx, cy, r * 0.84, fill, stroke]
		"yellow":
			var pts := PackedStringArray()
			for k in range(8):
				var ang := -PI * 0.5 + float(k) * (PI * 0.25)
				var rad := r if (k % 2 == 0) else r * 0.42
				pts.append("%.1f,%.1f" % [cx + cos(ang) * rad, cy + sin(ang) * rad])
			return "<polygon points=\"%s\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2.2\" stroke-linejoin=\"round\"/>" % [" ".join(pts), fill, stroke]
		_:
			return "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"%.1f\" fill=\"none\" stroke=\"%s\" stroke-width=\"4.5\"/>" % [cx, cy, r * 0.72, fill]

static func _build_suit_emblem_svg(suit: String, cx: float, cy: float, r: float, suit_pal: Dictionary, gold: String) -> String:
	var main_c: String = suit_pal["main"]
	var hi_c: String = suit_pal["hi"]
	var lo_c: String = suit_pal["lo"]
	var s := r / 100.0
	var inner := ""
	match suit:
		"red": # Layered Arcane Flame
			inner = (
				"<path d=\"M0,-102 C22,-64 62,-32 62,18 C62,62 34,94 0,94 C-34,94 -62,62 -62,18 C-62,-22 -36,-54 -20,-68 C-22,-42 -10,-28 -4,-22 C-10,-52 -8,-78 0,-102 Z\" fill=\"%s\" stroke=\"%s\" stroke-width=\"5\" stroke-linejoin=\"round\"/>" % [main_c, lo_c]
				+ "<path d=\"M2,-56 C18,-26 36,-4 36,24 C36,50 20,72 0,72 C-20,72 -36,50 -36,24 C-36,0 -20,-22 -6,-34 C-6,-18 2,-10 8,-6 C2,-26 2,-42 2,-56 Z\" fill=\"%s\"/>" % hi_c
				+ "<ellipse cx=\"0\" cy=\"34\" rx=\"16\" ry=\"24\" fill=\"#FEF08A\" opacity=\"0.92\"/>"
			)
		"blue": # Faceted Crystal Tidal Droplet
			inner = (
				"<path d=\"M0,-102 C24,-54 64,-12 64,30 C64,68 36,96 0,96 C-36,96 -64,68 -64,30 C-64,-12 -24,-54 0,-102 Z\" fill=\"%s\" stroke=\"%s\" stroke-width=\"5\" stroke-linejoin=\"round\"/>" % [main_c, lo_c]
				+ "<path d=\"M0,-90 C-18,-48 -46,-10 -46,28 C-46,56 -26,78 -2,82 L0,-90 Z\" fill=\"%s\" opacity=\"0.55\"/>" % hi_c
				+ "<ellipse cx=\"-18\" cy=\"18\" rx=\"11\" ry=\"24\" transform=\"rotate(-18 -18 18)\" fill=\"#E0F2FE\" opacity=\"0.85\"/>"
				+ "<circle cx=\"20\" cy=\"48\" r=\"9\" fill=\"#BAE6FD\" opacity=\"0.7\"/>"
			)
		"green": # Ornate Emerald Leaf with Veins
			inner = (
				"<path d=\"M0,-100 C46,-70 68,-26 62,22 C56,64 26,86 0,88 C-26,86 -56,64 -62,22 C-68,-26 -46,-70 0,-100 Z\" fill=\"%s\" stroke=\"%s\" stroke-width=\"5\" stroke-linejoin=\"round\"/>" % [main_c, lo_c]
				+ "<path d=\"M0,-92 C-34,-64 -48,-24 -44,20 C-40,54 -18,74 0,78 Z\" fill=\"%s\" opacity=\"0.42\"/>" % hi_c
				+ "<path d=\"M0,-82 L0,104 M0,-30 L32,-52 M0,-6 L-34,-28 M0,18 L36,-4 M0,42 L-32,20\" stroke=\"%s\" stroke-width=\"6\" stroke-linecap=\"round\" fill=\"none\"/>" % gold
			)
		"yellow": # Storm Bolt & Sunburst Crest
			inner = (
				"<polygon points=\"0,-104 18,-56 64,-74 44,-28 96,-14 48,14 78,58 28,46 18,98 -8,52 -56,78 -40,28 -94,16 -46,-14 -72,-62 -20,-48\" fill=\"%s\" opacity=\"0.35\"/>" % hi_c
				+ "<polygon points=\"14,-98 -44,4 -2,4 -22,98 48,-12 4,-12\" fill=\"%s\" stroke=\"%s\" stroke-width=\"5.5\" stroke-linejoin=\"round\"/>" % [main_c, lo_c]
				+ "<polygon points=\"8,-74 -26,-4 6,-4 -8,68 32,-6 -2,-6\" fill=\"#FEF08A\" opacity=\"0.78\"/>"
			)
		_:
			inner = "<circle cx=\"0\" cy=\"0\" r=\"72\" fill=\"%s\" stroke=\"%s\" stroke-width=\"6\"/>" % [main_c, gold]
	return "<g transform=\"translate(%.2f %.2f) scale(%.4f)\">%s</g>" % [cx, cy, s, inner]

static func _build_wizard_art_svg(cx: float, cy: float, pal: Dictionary) -> String:
	var gold: String = pal["frame_gold"]
	var suits: Dictionary = pal["suits"]
	var arcane: String = suits["wild"]["main"]
	var arcane_hi: String = suits["wild"]["hi"]
	var rays := PackedStringArray()
	for i in range(12):
		var a := float(i) * (TAU / 12.0)
		var r0 := 112.0
		var r1 := 156.0 if (i % 2 == 0) else 136.0
		rays.append("<line x1=\"%.1f\" y1=\"%.1f\" x2=\"%.1f\" y2=\"%.1f\" stroke=\"%s\" stroke-width=\"%.1f\" stroke-linecap=\"round\" opacity=\"0.65\"/>" % [
			cx + cos(a) * r0, cy + sin(a) * r0,
			cx + cos(a) * r1, cy + sin(a) * r1,
			gold, 4.5 if (i % 2 == 0) else 2.5
		])
	return (
		"".join(rays)
		+ "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"112\" fill=\"url(#wizGlow)\" stroke=\"%s\" stroke-width=\"5\"/>" % [cx, cy, gold]
		+ "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"94\" fill=\"none\" stroke=\"%s\" stroke-width=\"2.5\" stroke-dasharray=\"8 6\"/>" % [cx, cy, arcane_hi]
		# Pointed Wizard Hat + Curved Brim
		+ "<path d=\"M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z\" fill=\"%s\" stroke=\"%s\" stroke-width=\"4\" stroke-linejoin=\"round\"/>" % [cx + 16, cy - 118, cx - 56, cy + 8, cx + 58, cy + 8, arcane, gold]
		+ "<path d=\"M%.1f,%.1f Q%.1f,%.1f %.1f,%.1f\" fill=\"none\" stroke=\"%s\" stroke-width=\"11\" stroke-linecap=\"round\"/>" % [cx - 48, cy - 2, cx, cy - 12, cx + 50, cy - 2, gold]
		+ "<ellipse cx=\"%.1f\" cy=\"%.1f\" rx=\"86\" ry=\"18\" fill=\"%s\" stroke=\"%s\" stroke-width=\"4\"/>" % [cx, cy + 12, suits["wild"]["lo"], gold]
		# Stars on Hat
		+ "<polygon points=\"%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f\" fill=\"#FEF08A\"/>" % [cx + 4, cy - 66, cx + 10, cy - 52, cx + 4, cy - 38, cx - 2, cy - 52]
		+ "<polygon points=\"%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f\" fill=\"#FEF08A\"/>" % [cx - 20, cy - 36, cx - 15, cy - 26, cx - 20, cy - 16, cx - 25, cy - 26]
		# Crystal Staff + Luminous Orb
		+ "<line x1=\"%.1f\" y1=\"%.1f\" x2=\"%.1f\" y2=\"%.1f\" stroke=\"%s\" stroke-width=\"8\" stroke-linecap=\"round\"/>" % [cx - 64, cy + 108, cx - 44, cy + 28, gold]
		+ "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"20\" fill=\"#38BDF8\" stroke=\"#E0F2FE\" stroke-width=\"4\"/>" % [cx - 42, cy + 22]
		+ "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"7\" fill=\"#FFFFFF\" opacity=\"0.9\"/>" % [cx - 47, cy + 16]
		# Bold Z Crest
		+ _build_glyph_group("Z", cx + 6.0, cy + 38.0, 74.0, "#FEF08A", "#1E1B4B", 6.0)
	)

static func _build_jester_art_svg(cx: float, cy: float, pal: Dictionary) -> String:
	var gold: String = pal["frame_gold"]
	var suits: Dictionary = pal["suits"]
	var cyan: String = suits["blue"]["main"]
	var crimson: String = suits["red"]["main"]
	return (
		"<polygon points=\"%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f\" fill=\"url(#jesGlow)\" stroke=\"%s\" stroke-width=\"6\" stroke-linejoin=\"round\"/>" % [
			cx, cy - 122, cx + 104, cy, cx, cy + 122, cx - 104, cy, gold
		]
		+ "<polygon points=\"%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f\" fill=\"none\" stroke=\"#BAE6FD\" stroke-width=\"2.5\" stroke-dasharray=\"7 5\"/>" % [
			cx, cy - 104, cx + 88, cy, cx, cy + 104, cx - 88, cy
		]
		# Left & Right Curved Jester Horns
		+ "<path d=\"M%.1f,%.1f Q%.1f,%.1f %.1f,%.1f Q%.1f,%.1f %.1f,%.1f Z\" fill=\"%s\" stroke=\"%s\" stroke-width=\"4\" stroke-linejoin=\"round\"/>" % [
			cx, cy - 12, cx - 32, cy - 72, cx - 78, cy - 52, cx - 48, cy - 28, cx - 32, cy + 8, cyan, gold
		]
		+ "<path d=\"M%.1f,%.1f Q%.1f,%.1f %.1f,%.1f Q%.1f,%.1f %.1f,%.1f Z\" fill=\"%s\" stroke=\"%s\" stroke-width=\"4\" stroke-linejoin=\"round\"/>" % [
			cx, cy - 12, cx + 32, cy - 72, cx + 78, cy - 52, cx + 48, cy - 28, cx + 32, cy + 8, crimson, gold
		]
		+ "<path d=\"M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z\" fill=\"%s\" stroke=\"%s\" stroke-width=\"4\" stroke-linejoin=\"round\"/>" % [
			cx - 22, cy + 4, cx, cy - 68, cx + 22, cy + 4, gold, "#0F172A"
		]
		# Golden Crown Band + Bells
		+ "<rect x=\"%.1f\" y=\"%.1f\" width=\"96\" height=\"16\" rx=\"8\" fill=\"%s\" stroke=\"#0F172A\" stroke-width=\"3\"/>" % [cx - 48, cy + 4, gold]
		+ "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"12\" fill=\"#FDE047\" stroke=\"%s\" stroke-width=\"3\"/>" % [cx - 78, cy - 52, "#78350F"]
		+ "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"12\" fill=\"#FDE047\" stroke=\"%s\" stroke-width=\"3\"/>" % [cx + 78, cy - 52, "#78350F"]
		+ "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"11\" fill=\"#FDE047\" stroke=\"%s\" stroke-width=\"3\"/>" % [cx, cy - 70, "#78350F"]
		# Bold N Crest
		+ _build_glyph_group("N", cx - 26.0, cy + 32.0, 74.0, "#F8FAFC", "#0F172A", 6.0)
	)

static func _build_front_svg(suit: String, val_name: String, skin: String, colorblind: bool) -> String:
	var pal := _skin_theme(skin)
	var suits: Dictionary = pal["suits"]
	var suit_pal: Dictionary = suits.get(suit, suits["wild"])
	var suit_main: String = suit_pal["main"]
	var suit_hi: String = suit_pal["hi"]
	var suit_lo: String = suit_pal["lo"]
	var suit_pill: String = suit_pal["pill"]
	var gold: String = pal["frame_gold"]
	var ink: String = pal["ink"]
	var ink_stroke: String = pal["ink_stroke"]

	var corner := _corner_label(val_name)
	var corner_h := 56.0 if corner.length() <= 1 else 48.0
	var corner_fill := "#FFFFFF" if (skin != "wizard_arcane" or val_name in ["wizard", "jester"]) else suit_hi
	var corner_stroke := suit_lo if skin != "wizard_arcane" else "#05070E"
	if val_name == "wizard":
		corner_fill = "#FEF08A"
		corner_stroke = "#3B0764"
	elif val_name == "jester":
		corner_fill = "#E0F2FE"
		corner_stroke = "#0F172A"

	var defs := (
		"<defs>"
		+ "<linearGradient id=\"cardBg\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">"
		+ "<stop offset=\"0%%\" stop-color=\"%s\"/><stop offset=\"100%%\" stop-color=\"%s\"/>" % [pal["bg_top"], pal["bg_bot"]]
		+ "</linearGradient>"
		+ "<linearGradient id=\"panelBg\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">"
		+ "<stop offset=\"0%%\" stop-color=\"%s\"/><stop offset=\"100%%\" stop-color=\"%s\"/>" % [pal["panel_top"], pal["panel_bot"]]
		+ "</linearGradient>"
		+ "<linearGradient id=\"suitBand\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"0\">"
		+ "<stop offset=\"0%%\" stop-color=\"%s\"/><stop offset=\"50%%\" stop-color=\"%s\"/><stop offset=\"100%%\" stop-color=\"%s\"/>" % [suit_lo, suit_pill, suit_lo]
		+ "</linearGradient>"
		+ "<radialGradient id=\"wizGlow\" cx=\"50%%\" cy=\"45%%\" r=\"55%%\">"
		+ "<stop offset=\"0%%\" stop-color=\"#7C3AED\"/><stop offset=\"70%%\" stop-color=\"#311068\"/><stop offset=\"100%%\" stop-color=\"#19083B\"/>"
		+ "</radialGradient>"
		+ "<radialGradient id=\"jesGlow\" cx=\"50%%\" cy=\"50%%\" r=\"55%%\">"
		+ "<stop offset=\"0%%\" stop-color=\"#0284C7\"/><stop offset=\"100%%\" stop-color=\"#0F172A\"/>"
		+ "</radialGradient>"
		+ "</defs>"
	)

	var border_col: String = suit_main if skin == "wizard_arcane" else pal["frame_dim"]
	var frame := (
		"<rect width=\"512\" height=\"720\" fill=\"%s\"/>" % pal["outer"]
		+ "<rect x=\"14\" y=\"14\" width=\"484\" height=\"692\" rx=\"28\" fill=\"%s\"/>" % border_col
		+ "<rect x=\"22\" y=\"22\" width=\"468\" height=\"676\" rx=\"22\" fill=\"url(#cardBg)\"/>"
		# Top & Bottom High-Contrast Suit Header Ribbons
		+ "<path d=\"M22,44 Q22,22 44,22 L468,22 Q490,22 490,44 L490,104 L22,104 Z\" fill=\"url(#suitBand)\"/>"
		+ "<path d=\"M22,616 L490,616 L490,676 Q490,698 468,698 L44,698 Q22,698 22,676 Z\" fill=\"url(#suitBand)\"/>"
		+ "<rect x=\"22\" y=\"102\" width=\"468\" height=\"5\" fill=\"%s\"/>" % gold
		+ "<rect x=\"22\" y=\"613\" width=\"468\" height=\"5\" fill=\"%s\"/>" % gold
		# Ornate Inner Frame
		+ "<rect x=\"44\" y=\"122\" width=\"424\" height=\"476\" rx=\"20\" fill=\"url(#panelBg)\" stroke=\"%s\" stroke-width=\"4\"/>" % gold
		+ "<rect x=\"54\" y=\"132\" width=\"404\" height=\"456\" rx=\"14\" fill=\"none\" stroke=\"%s\" stroke-width=\"2\" opacity=\"0.55\"/>" % suit_main
	)

	# Filigree Corner Studs
	var studs := ""
	for pt in [Vector2(44, 122), Vector2(468, 122), Vector2(44, 598), Vector2(468, 598)]:
		studs += "<circle cx=\"%.0f\" cy=\"%.0f\" r=\"9\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2.5\"/>" % [pt.x, pt.y, gold, suit_lo]

	# Center Artwork
	var center_art := ""
	var cx := 256.0
	var cy := 360.0
	if val_name == "wizard":
		center_art = _build_wizard_art_svg(cx, cy, pal)
	elif val_name == "jester":
		center_art = _build_jester_art_svg(cx, cy, pal)
	else:
		# Elemental Suit Crest Medallion + Large Rank Number
		var rank_h := 112.0 if val_name.length() <= 1 else 98.0
		var rank_w := _glyph_text_width(val_name, rank_h)
		var rank_fill := suit_main if skin != "wizard_arcane" else suit_hi
		center_art = (
			"<circle cx=\"256\" cy=\"302\" r=\"106\" fill=\"none\" stroke=\"%s\" stroke-width=\"4\" opacity=\"0.85\"/>" % gold
			+ "<circle cx=\"256\" cy=\"302\" r=\"94\" fill=\"%s\" opacity=\"0.12\"/>" % suit_main
			+ _build_suit_emblem_svg(suit, 256.0, 302.0, 82.0, suit_pal, gold)
			+ "<rect x=\"176\" y=\"426\" width=\"160\" height=\"124\" rx=\"18\" fill=\"%s\" stroke=\"%s\" stroke-width=\"3.5\"/>" % [pal["bg_top"], gold]
			+ _build_glyph_group(val_name, 256.0 - rank_w * 0.5, 439.0, rank_h, rank_fill, ink_stroke, 4.0)
		)

	# Corner Rank Badges + Suit Mini Emblems + Optional Colorblind Shapes
	var badges := _build_glyph_group(corner, 38.0, 34.0, corner_h, corner_fill, corner_stroke, 3.5)
	badges += _build_glyph_group(corner, 38.0, 34.0, corner_h, corner_fill, corner_stroke, 3.5, Vector2(256.0, 360.0))

	if suit != "wild":
		var mini_x := 38.0 + _glyph_text_width(corner, corner_h) + 28.0
		badges += _build_suit_emblem_svg(suit, mini_x, 62.0, 22.0, suit_pal, gold)
		badges += _build_suit_emblem_svg(suit, 512.0 - mini_x, 658.0, 22.0, suit_pal, gold)

	if colorblind:
		badges += _build_cb_shape_svg(suit, 452.0, 62.0, 20.0, "#FFFFFF", suit_lo)
		badges += _build_cb_shape_svg(suit, 60.0, 658.0, 20.0, "#FFFFFF", suit_lo)

	return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"512\" height=\"720\" viewBox=\"0 0 512 720\">%s%s%s%s%s</svg>" % [
		defs, frame, studs, center_art, badges
	]

static func _build_back_svg(skin: String) -> String:
	var pal := _skin_theme(skin)
	var accent: String = pal["back_accent"]
	var sub: String = pal["back_sub"]
	var gold: String = pal["frame_gold"]

	var rays := PackedStringArray()
	for i in range(16):
		var ang := float(i) * (TAU / 16.0)
		var r_end := 178.0 if (i % 2 == 0) else 132.0
		rays.append("<line x1=\"%.1f\" y1=\"%.1f\" x2=\"%.1f\" y2=\"%.1f\" stroke=\"%s\" stroke-width=\"%.1f\" stroke-linecap=\"round\"/>" % [
			256.0 + cos(ang) * 62.0, 360.0 + sin(ang) * 62.0,
			256.0 + cos(ang) * r_end, 360.0 + sin(ang) * r_end,
			accent if (i % 2 == 0) else sub,
			5.0 if (i % 2 == 0) else 3.0
		])

	var w_width := _glyph_text_width("W", 74.0)
	return (
		"<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"512\" height=\"720\" viewBox=\"0 0 512 720\">"
		+ "<defs><radialGradient id=\"backGrad\" cx=\"50%%\" cy=\"50%%\" r=\"65%%\">"
		+ "<stop offset=\"0%%\" stop-color=\"%s\"/><stop offset=\"100%%\" stop-color=\"%s\"/>" % [pal["back_top"], pal["back_bot"]]
		+ "</radialGradient></defs>"
		+ "<rect width=\"512\" height=\"720\" fill=\"%s\"/>" % pal["outer"]
		+ "<rect x=\"18\" y=\"18\" width=\"476\" height=\"684\" rx=\"26\" fill=\"url(#backGrad)\" stroke=\"%s\" stroke-width=\"6\"/>" % gold
		+ "<rect x=\"38\" y=\"38\" width=\"436\" height=\"644\" rx=\"18\" fill=\"none\" stroke=\"%s\" stroke-width=\"3\"/>" % accent
		+ "<rect x=\"50\" y=\"50\" width=\"412\" height=\"620\" rx=\"12\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.8\" stroke-dasharray=\"10 8\"/>" % sub
		# Corner Stars
		+ "<circle cx=\"74\" cy=\"74\" r=\"10\" fill=\"%s\"/><circle cx=\"438\" cy=\"74\" r=\"10\" fill=\"%s\"/>" % [accent, accent]
		+ "<circle cx=\"74\" cy=\"646\" r=\"10\" fill=\"%s\"/><circle cx=\"438\" cy=\"646\" r=\"10\" fill=\"%s\"/>" % [accent, accent]
		# Celestial Compass Mandala
		+ "<circle cx=\"256\" cy=\"360\" r=\"172\" fill=\"none\" stroke=\"%s\" stroke-width=\"4\"/>" % accent
		+ "<circle cx=\"256\" cy=\"360\" r=\"140\" fill=\"none\" stroke=\"%s\" stroke-width=\"3\" stroke-dasharray=\"10 7\"/>" % sub
		+ "".join(rays)
		+ "<circle cx=\"256\" cy=\"360\" r=\"68\" fill=\"%s\" stroke=\"%s\" stroke-width=\"5\"/>" % [pal["back_bot"], gold]
		+ _build_glyph_group("W", 256.0 - w_width * 0.5, 323.0, 74.0, gold, "#05070E", 4.0)
		+ "</svg>"
	)
