# turn_fuse_border.gd
# Animated UNO-style burning fuse perimeter ("Zündschnur") around active player badges/pills
class_name TurnFuseBorder
extends Control

var progress: float = 1.0
var active: bool = false
var corner_radius: float = 16.0
var line_width: float = 3.2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 5

func set_fuse_progress(p_progress: float, p_active: bool = true) -> void:
	var clamped := clampf(p_progress, 0.0, 1.0)
	if absf(clamped - progress) < 0.002 and p_active == active:
		return
	progress = clamped
	active = p_active
	visible = p_active
	queue_redraw()

func _draw() -> void:
	if not active or size.x < 8.0 or size.y < 8.0:
		return
	var pts := _build_rounded_rect_loop(Rect2(Vector2(1.5, 1.5), size - Vector2(3.0, 3.0)), minf(corner_radius, minf(size.x, size.y) * 0.45))
	if pts.size() < 4:
		return

	# Background track
	draw_polyline(pts, Color(0.15, 0.20, 0.30, 0.55), line_width, false)
	if progress <= 0.005:
		return

	# Compute cumulative lengths along closed perimeter loop
	var total_len := 0.0
	var seg_lens: Array[float] = []
	for i in range(pts.size() - 1):
		var seg := pts[i].distance_to(pts[i + 1])
		seg_lens.append(seg)
		total_len += seg
	if total_len <= 1.0:
		return

	var target_len := total_len * progress
	var fuse_pts := PackedVector2Array()
	fuse_pts.append(pts[0])
	var accum := 0.0
	var tip := pts[0]
	for i in range(seg_lens.size()):
		var seg := seg_lens[i]
		if accum + seg <= target_len:
			fuse_pts.append(pts[i + 1])
			accum += seg
			tip = pts[i + 1]
		else:
			var t := (target_len - accum) / maxf(0.001, seg)
			tip = pts[i].lerp(pts[i + 1], t)
			fuse_pts.append(tip)
			break

	var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.014)
	var fuse_col := Color(0.28, 0.90, 0.55, 0.96)
	if progress <= 0.25:
		fuse_col = Color(1.0, 0.28, 0.24, 0.85 + 0.15 * pulse)
	elif progress <= 0.50:
		fuse_col = Color(1.0, 0.76, 0.20, 0.96)

	if fuse_pts.size() >= 2:
		draw_polyline(fuse_pts, Color(fuse_col.r, fuse_col.g, fuse_col.b, 0.32), line_width + 3.5, false)
		draw_polyline(fuse_pts, fuse_col, line_width, false)

	# Glowing spark at the burning tip
	var spark_r := 4.8 + (1.8 * pulse if progress <= 0.25 else 0.7 * pulse)
	draw_circle(tip, spark_r + 3.5, Color(fuse_col.r, fuse_col.g, fuse_col.b, 0.35))
	draw_circle(tip, spark_r, Color(1.0, 0.95, 0.72, 1.0))

static func _build_rounded_rect_loop(rect: Rect2, r: float) -> PackedVector2Array:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.position.x + rect.size.x
	var y1 := rect.position.y + rect.size.y
	var cx := (x0 + x1) * 0.5
	var pts := PackedVector2Array()
	var steps := 5

	# Start top-center -> top-right -> bottom-right -> bottom-left -> top-left -> back to top-center
	pts.append(Vector2(cx, y0))
	pts.append(Vector2(x1 - r, y0))
	for i in range(1, steps + 1):
		var a := -PI * 0.5 + (PI * 0.5) * (float(i) / float(steps))
		pts.append(Vector2(x1 - r + cos(a) * r, y0 + r + sin(a) * r))
	pts.append(Vector2(x1, y1 - r))
	for i in range(1, steps + 1):
		var a := 0.0 + (PI * 0.5) * (float(i) / float(steps))
		pts.append(Vector2(x1 - r + cos(a) * r, y1 - r + sin(a) * r))
	pts.append(Vector2(x0 + r, y1))
	for i in range(1, steps + 1):
		var a := PI * 0.5 + (PI * 0.5) * (float(i) / float(steps))
		pts.append(Vector2(x0 + r + cos(a) * r, y1 - r + sin(a) * r))
	pts.append(Vector2(x0, y0 + r))
	for i in range(1, steps + 1):
		var a := PI + (PI * 0.5) * (float(i) / float(steps))
		pts.append(Vector2(x0 + r + cos(a) * r, y0 + r + sin(a) * r))
	pts.append(Vector2(cx, y0))
	return pts
