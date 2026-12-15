# core/visuals/table_placement_policy.gd
# Extensible Per-Game Table Placement Policy & Clamped Swipe Throw Physics
class_name TablePlacementPolicy
extends RefCounted

const MODE_PILE_SCATTER := "pile_scatter"
const MODE_TRICK_SLOTS := "trick_slots"

const MAX_OFFSET_X: float = 0.042
const MAX_OFFSET_Z: float = 0.032
const MAX_NORM_X: float = 0.24
const MAX_NORM_Y: float = 0.18
const MAX_YAW_DEG: float = 22.0

static func _safe_float(val: Variant, fallback: float = 0.0) -> float:
	if val is int or val is float:
		var f := float(val)
		if is_nan(f) or is_inf(f):
			return fallback
		return f
	return fallback

static func sanitize_throw_vector(raw_throw: Variant) -> Dictionary:
	if not (raw_throw is Dictionary) or raw_throw.is_empty():
		return {
			"dx": 0.0,
			"dy": 0.0,
			"speed": 0.0,
			"spin": 0.0,
			"is_swipe": false
		}
	var d: Dictionary = raw_throw
	var is_swipe := bool(d.get("is_swipe", false))
	var dx := clampf(_safe_float(d.get("dx", 0.0)), -1.0, 1.0)
	var dy := clampf(_safe_float(d.get("dy", 0.0)), -1.0, 1.0)
	var speed := clampf(_safe_float(d.get("speed", 0.0)), 0.0, 1.0)
	var spin := clampf(_safe_float(d.get("spin", 0.0)), -1.0, 1.0)
	return {
		"dx": dx,
		"dy": dy,
		"speed": speed,
		"spin": spin,
		"is_swipe": is_swipe
	}

static func sanitize_placement(raw_placement: Variant) -> Dictionary:
	if not (raw_placement is Dictionary) or raw_placement.is_empty():
		return {}
	var p: Dictionary = raw_placement
	var mode := str(p.get("mode", MODE_PILE_SCATTER))
	if mode != MODE_PILE_SCATTER and mode != MODE_TRICK_SLOTS:
		mode = MODE_PILE_SCATTER
	return {
		"mode": mode,
		"x": clampf(_safe_float(p.get("x", 0.0)), -MAX_OFFSET_X, MAX_OFFSET_X),
		"z": clampf(_safe_float(p.get("z", 0.0)), -MAX_OFFSET_Z, MAX_OFFSET_Z),
		"norm_x": clampf(_safe_float(p.get("norm_x", 0.0)), -MAX_NORM_X, MAX_NORM_X),
		"norm_y": clampf(_safe_float(p.get("norm_y", 0.0)), -MAX_NORM_Y, MAX_NORM_Y),
		"yaw_deg": clampf(_safe_float(p.get("yaw_deg", 0.0)), -MAX_YAW_DEG, MAX_YAW_DEG),
		"curve_x": clampf(_safe_float(p.get("curve_x", 0.0)), -0.25, 0.25),
		"arc_height": clampf(_safe_float(p.get("arc_height", 0.24)), 0.12, 0.45),
		"flight_spin": clampf(_safe_float(p.get("flight_spin", 0.0)), -45.0, 45.0),
		"is_swipe": bool(p.get("is_swipe", false))
	}

static func compute_placement(policy_config: Dictionary, raw_throw: Variant, rng: RandomNumberGenerator = null, seat_idx: int = 0) -> Dictionary:
	var mode := str(policy_config.get("mode", MODE_PILE_SCATTER))
	var tv := sanitize_throw_vector(raw_throw)
	var r := rng
	if r == null:
		r = RandomNumberGenerator.new()
		r.randomize()

	if mode == MODE_TRICK_SLOTS:
		# Reserved hook for trick-taking games (e.g., Doppelkopf / Zauber-Stiche)
		var slot_angle := float(seat_idx % 4) * 90.0
		var slot_rad := deg_to_rad(slot_angle)
		var radius := 0.055
		return {
			"mode": MODE_TRICK_SLOTS,
			"seat_slot": seat_idx,
			"x": sin(slot_rad) * radius,
			"z": cos(slot_rad) * radius,
			"norm_x": clampf(sin(slot_rad) * 0.24, -MAX_NORM_X, MAX_NORM_X),
			"norm_y": clampf(cos(slot_rad) * 0.18, -MAX_NORM_Y, MAX_NORM_Y),
			"yaw_deg": clampf(r.randf_range(-5.0, 5.0), -MAX_YAW_DEG, MAX_YAW_DEG),
			"curve_x": 0.0,
			"arc_height": 0.24,
			"flight_spin": 0.0,
			"is_swipe": bool(tv["is_swipe"])
		}

	# Default: pile_scatter (Alle Ablegen!)
	var x: float = 0.0
	var z: float = 0.0
	var yaw_deg: float = 0.0
	var curve_x: float = 0.0
	var arc_height: float = 0.24
	var flight_spin: float = 0.0

	if bool(tv["is_swipe"]):
		var dx: float = tv["dx"]
		var dy: float = tv["dy"]
		var spd: float = tv["speed"]
		var spn: float = tv["spin"]
		var reach := 0.45 + 0.55 * spd
		x = clampf(dx * MAX_OFFSET_X * reach + r.randf_range(-0.005, 0.005), -MAX_OFFSET_X, MAX_OFFSET_X)
		z = clampf(-dy * MAX_OFFSET_Z * 0.48 + r.randf_range(-0.007, 0.007), -MAX_OFFSET_Z, MAX_OFFSET_Z)
		yaw_deg = clampf(dx * 12.0 + spn * 10.0 + r.randf_range(-3.0, 3.0), -MAX_YAW_DEG, MAX_YAW_DEG)
		curve_x = clampf(dx * 0.18 * (0.5 + 0.5 * spd), -0.22, 0.22)
		arc_height = clampf(0.22 + spd * 0.14, 0.20, 0.38)
		flight_spin = clampf(dx * 18.0 + spn * 22.0, -40.0, 40.0)
	else:
		# Click or Bot play: subtle organic scatter so stack never looks laser-aligned
		x = r.randf_range(-0.015, 0.015)
		z = r.randf_range(-0.011, 0.011)
		yaw_deg = r.randf_range(-10.5, 10.5)
		curve_x = r.randf_range(-0.035, 0.035)
		arc_height = 0.24
		flight_spin = yaw_deg * 0.6

	var norm_x := clampf(snappedf((x / MAX_OFFSET_X) * MAX_NORM_X, 0.0001), -MAX_NORM_X, MAX_NORM_X)
	var norm_y := clampf(snappedf((z / MAX_OFFSET_Z) * MAX_NORM_Y, 0.0001), -MAX_NORM_Y, MAX_NORM_Y)

	return {
		"mode": MODE_PILE_SCATTER,
		"x": clampf(snappedf(x, 0.0001), -MAX_OFFSET_X, MAX_OFFSET_X),
		"z": clampf(snappedf(z, 0.0001), -MAX_OFFSET_Z, MAX_OFFSET_Z),
		"norm_x": norm_x,
		"norm_y": norm_y,
		"yaw_deg": clampf(snappedf(yaw_deg, 0.01), -MAX_YAW_DEG, MAX_YAW_DEG),
		"curve_x": snappedf(curve_x, 0.0001),
		"arc_height": snappedf(arc_height, 0.001),
		"flight_spin": snappedf(flight_spin, 0.01),
		"is_swipe": bool(tv["is_swipe"])
	}
