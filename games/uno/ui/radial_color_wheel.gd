# games/uno/ui/radial_color_wheel.gd
# Interactive 4-Quadrant Radial Wild Color Wheel Overlay (Light Side & UNO Flip Dark Side)
class_name RadialColorWheel
extends Control

signal color_selected(color_name: String)
signal canceled

const LIGHT_QUADRANTS: Array[Dictionary] = [
	{ "id": "red",    "name": "ROT",    "sym": "▲", "label": "ROT ▲",    "color": Color(0.92, 0.22, 0.20), "color_dark": Color(0.62, 0.09, 0.10), "start": PI,        "end": PI * 1.5 },
	{ "id": "blue",   "name": "BLAU",   "sym": "◆", "label": "BLAU ◆",   "color": Color(0.16, 0.50, 0.96), "color_dark": Color(0.06, 0.24, 0.62), "start": PI * 1.5,  "end": TAU },
	{ "id": "green",  "name": "GRÜN",   "sym": "●", "label": "GRÜN ●",   "color": Color(0.16, 0.74, 0.36), "color_dark": Color(0.06, 0.42, 0.18), "start": 0.0,       "end": PI * 0.5 },
	{ "id": "yellow", "name": "GELB",   "sym": "★", "label": "GELB ★",   "color": Color(0.98, 0.78, 0.12), "color_dark": Color(0.76, 0.50, 0.02), "start": PI * 0.5,  "end": PI }
]

const DARK_QUADRANTS: Array[Dictionary] = [
	{ "id": "pink",   "name": "PINK",   "sym": "▲", "label": "PINK ▲",   "color": Color(0.95, 0.24, 0.60), "color_dark": Color(0.60, 0.08, 0.35), "start": PI,        "end": PI * 1.5 },
	{ "id": "teal",   "name": "TÜRKIS", "sym": "◆", "label": "TÜRKIS ◆", "color": Color(0.10, 0.80, 0.78), "color_dark": Color(0.04, 0.46, 0.48), "start": PI * 1.5,  "end": TAU },
	{ "id": "purple", "name": "LILA",   "sym": "●", "label": "LILA ●",   "color": Color(0.62, 0.26, 0.94), "color_dark": Color(0.34, 0.10, 0.60), "start": 0.0,       "end": PI * 0.5 },
	{ "id": "orange", "name": "ORANGE", "sym": "★", "label": "ORANGE ★", "color": Color(0.98, 0.50, 0.12), "color_dark": Color(0.72, 0.26, 0.02), "start": PI * 0.5,  "end": PI }
]

const INNER_R: float = 52.0
const OUTER_R: float = 162.0

var is_dark_side: bool = false
var reduced_motion: bool = false
var _hovered_id: String = ""
var _open_anim: float = 1.0

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func set_dark_side(dark: bool) -> void:
	is_dark_side = dark
	queue_redraw()

func get_active_quadrants() -> Array[Dictionary]:
	return DARK_QUADRANTS if is_dark_side else LIGHT_QUADRANTS

func open_wheel() -> void:
	_hovered_id = ""
	visible = true
	if is_inside_tree() and not reduced_motion:
		_open_anim = 0.35
		var tw = create_tween()
		tw.tween_method(
			func(v: float):
				_open_anim = v
				queue_redraw(),
			0.35, 1.0, 0.18
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_open_anim = 1.0
	queue_redraw()

func select_direction(dir: Vector2) -> String:
	if dir.length_squared() < 0.04:
		return _hovered_id
	var ang := atan2(dir.y, dir.x)
	if ang < 0.0:
		ang += TAU
	for q in get_active_quadrants():
		if ang >= float(q["start"]) and ang < float(q["end"]):
			_hovered_id = str(q["id"])
			queue_redraw()
			return _hovered_id
	return _hovered_id

func confirm_selected_sector() -> bool:
	if not visible or _hovered_id.is_empty():
		return false
	choose_color(_hovered_id)
	return true

func close_wheel() -> void:
	visible = false
	_hovered_id = ""

func choose_color(color_name: String) -> void:
	var c = color_name.to_lower().strip_edges()
	close_wheel()
	color_selected.emit(c)

func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var center = size * 0.5
	if event is InputEventMouseMotion:
		var prev = _hovered_id
		_hovered_id = _hit_test(event.position - center)
		if prev != _hovered_id:
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit = _hit_test(event.position - center)
		if not hit.is_empty():
			choose_color(hit)
		elif (event.position - center).length() > OUTER_R + 28.0:
			close_wheel()
			canceled.emit()
		accept_event()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_wheel()
		canceled.emit()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_wheel()
		canceled.emit()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		if confirm_selected_sector() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	var d := Vector2.ZERO
	if event.is_action_pressed("ui_left"):
		d.x -= 1.0
	elif event.is_action_pressed("ui_right"):
		d.x += 1.0
	if event.is_action_pressed("ui_up"):
		d.y -= 1.0
	elif event.is_action_pressed("ui_down"):
		d.y += 1.0
	if d != Vector2.ZERO:
		if _hovered_id.is_empty():
			if d.x == 0.0:
				d.x = -0.5 if d.y < 0.0 else 0.5
			if d.y == 0.0:
				d.y = -0.5 if d.x < 0.0 else 0.5
		select_direction(d)
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_LEFT_X or jm.axis == JOY_AXIS_LEFT_Y:
			var stick := Vector2(Input.get_joy_axis(jm.device, JOY_AXIS_LEFT_X), Input.get_joy_axis(jm.device, JOY_AXIS_LEFT_Y))
			if stick.length() >= 0.45:
				select_direction(stick)
				if get_viewport() != null:
					get_viewport().set_input_as_handled()

func _hit_test(delta: Vector2) -> String:
	var dist = delta.length()
	if dist < INNER_R or dist > OUTER_R + 18.0:
		return ""
	var ang = atan2(delta.y, delta.x)
	if ang < 0.0:
		ang += TAU
	for q in get_active_quadrants():
		if ang >= float(q["start"]) and ang < float(q["end"]):
			return str(q["id"])
	return ""

func _draw() -> void:
	if not visible:
		return
	var center := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.06, 0.68))

	var font := ThemeDB.fallback_font
	var outer_base := OUTER_R * _open_anim
	var inner_base := INNER_R * _open_anim

	# Outer dark-glass bezel shadow & ring
	draw_circle(center + Vector2(0.0, 8.0), outer_base + 18.0, Color(0.0, 0.0, 0.0, 0.45))
	draw_circle(center, outer_base + 14.0, Color(0.06, 0.08, 0.13, 0.94))
	draw_arc(center, outer_base + 14.0, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.16), 2.0, true)

	var hovered_col := Color(0.98, 0.78, 0.24, 0.92)
	var hovered_name := "DUNKEL" if is_dark_side else "FARBE"

	for q in get_active_quadrants():
		var qid := str(q["id"])
		var is_hov := (qid == _hovered_id)
		var r_out := outer_base + (12.0 if is_hov else 0.0)
		var r_in := inner_base + 3.0
		var col_top: Color = q["color"]
		var col_bot: Color = q.get("color_dark", col_top.darkened(0.32))
		if is_hov:
			col_top = col_top.lightened(0.16)
			col_bot = col_bot.lightened(0.14)
			hovered_col = col_top
			hovered_name = str(q.get("name", qid.to_upper()))

		var a0 := float(q["start"])
		var a1 := float(q["end"])
		var segs := 32
		var pts := PackedVector2Array()
		var vcols := PackedColorArray()
		for i in range(segs + 1):
			var a := lerpf(a0, a1, float(i) / float(segs))
			pts.append(center + Vector2(cos(a), sin(a)) * r_out)
			vcols.append(col_top)
		for i in range(segs, -1, -1):
			var a := lerpf(a0, a1, float(i) / float(segs))
			pts.append(center + Vector2(cos(a), sin(a)) * r_in)
			vcols.append(col_bot)

		draw_polygon(pts, vcols)
		draw_arc(center, r_out - 2.0, a0, a1, 24, Color(1.0, 1.0, 1.0, 0.45 if is_hov else 0.22), 2.5 if is_hov else 1.5, true)
		var sep_dir := Vector2(cos(a0), sin(a0))
		draw_line(center + sep_dir * r_in, center + sep_dir * outer_base, Color(0.06, 0.08, 0.13, 0.78), 2.0, true)
		if is_hov:
			draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.92), 2.8, true)

		var mid_a := (a0 + a1) * 0.5
		var rad_mid := lerpf(r_in, r_out, 0.52)
		var lbl_pos := center + Vector2(cos(mid_a), sin(mid_a)) * rad_mid
		var sym := str(q.get("sym", "●"))
		var qname := str(q.get("name", str(q["label"])))

		var sym_size := font.get_string_size(sym, HORIZONTAL_ALIGNMENT_CENTER, -1, 24)
		var sym_pos := lbl_pos + Vector2(-sym_size.x * 0.5, -2.0)
		draw_string(font, sym_pos + Vector2(0.0, 1.5), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.0, 0.0, 0.0, 0.45))
		draw_string(font, sym_pos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)

		var name_size := font.get_string_size(qname, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		var name_pos := lbl_pos + Vector2(-name_size.x * 0.5, 16.0)
		draw_string(font, name_pos + Vector2(0.0, 1.5), qname, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.0, 0.0, 0.0, 0.50))
		draw_string(font, name_pos, qname, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 1.0, 1.0, 0.96))

	# Center hub with live hovered preview
	draw_circle(center, inner_base, Color(0.06, 0.08, 0.14, 0.98))
	draw_arc(center, inner_base, 0.0, TAU, 48, hovered_col, 3.5, true)
	var h_size := font.get_string_size(hovered_name, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
	draw_string(font, center - Vector2(h_size.x * 0.5, -h_size.y * 0.32), hovered_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.96, 0.98, 1.0))

	# Clean subtitle hint pill below the wheel
	var hint_txt := "Farbe wählen · ESC zum Abbrechen"
	var hint_sz := font.get_string_size(hint_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
	var hint_rect := Rect2(center.x - hint_sz.x * 0.5 - 14.0, center.y + outer_base + 24.0, hint_sz.x + 28.0, 26.0)
	draw_rect(hint_rect, Color(0.06, 0.08, 0.14, 0.88))
	draw_string(font, Vector2(center.x - hint_sz.x * 0.5, hint_rect.position.y + 18.0), hint_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.84, 0.88, 0.96))
