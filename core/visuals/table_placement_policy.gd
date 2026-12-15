# core/visuals/table_placement_policy.gd
# Extensible Per-Game Table Placement Policy & Clamped Swipe Throw Physics
class_name TablePlacementPolicy
extends RefCounted

const MODE_PILE_SCATTER := "pile_scatter"
const MODE_TRICK_SLOTS := "trick_slots"
const MODE_TRICK_ROW := "trick_row"

const MAX_OFFSET_X: float = 0.042
const MAX_OFFSET_Z: float = 0.032
const MAX_NORM_X: float = 0.24
const MAX_NORM_Y: float = 0.18
const MAX_YAW_DEG: float = 22.0

const MAX_TRICK_OFFSET_X: float = 0.36
const MAX_TRICK_OFFSET_Z: float = 0.24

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
	if mode != MODE_PILE_SCATTER and mode != MODE_TRICK_SLOTS and mode != MODE_TRICK_ROW:
		mode = MODE_PILE_SCATTER
	var is_trick_mode := (mode == MODE_TRICK_SLOTS or mode == MODE_TRICK_ROW)
	var lim_x := MAX_TRICK_OFFSET_X if is_trick_mode else MAX_OFFSET_X
	var lim_z := MAX_TRICK_OFFSET_Z if is_trick_mode else MAX_OFFSET_Z
	var lim_nx := 1.0 if is_trick_mode else MAX_NORM_X
	var lim_ny := 1.0 if is_trick_mode else MAX_NORM_Y
	var out := {
		"mode": mode,
		"x": clampf(_safe_float(p.get("x", 0.0)), -lim_x, lim_x),
		"z": clampf(_safe_float(p.get("z", 0.0)), -lim_z, lim_z),
		"norm_x": clampf(_safe_float(p.get("norm_x", 0.0)), -lim_nx, lim_nx),
		"norm_y": clampf(_safe_float(p.get("norm_y", 0.0)), -lim_ny, lim_ny),
		"yaw_deg": clampf(_safe_float(p.get("yaw_deg", 0.0)), -MAX_YAW_DEG, MAX_YAW_DEG),
		"curve_x": clampf(_safe_float(p.get("curve_x", 0.0)), -0.25, 0.25),
		"arc_height": clampf(_safe_float(p.get("arc_height", 0.24)), 0.12, 0.45),
		"flight_spin": clampf(_safe_float(p.get("flight_spin", 0.0)), -45.0, 45.0),
		"is_swipe": bool(p.get("is_swipe", false))
	}
	if p.has("seat_slot"):
		out["seat_slot"] = clampi(int(p.get("seat_slot", 0)), 0, 15)
	if p.has("play_index"):
		out["play_index"] = clampi(int(p.get("play_index", 0)), 0, 15)
	return out

static func _compute_swipe_flight_params(tv: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	if bool(tv["is_swipe"]):
		var dx: float = tv["dx"]
		var spd: float = tv["speed"]
		var spn: float = tv["spin"]
		return {
			"yaw_deg": clampf(dx * 8.0 + spn * 6.0 + r.randf_range(-2.5, 2.5), -14.0, 14.0),
			"curve_x": clampf(dx * 0.18 * (0.5 + 0.5 * spd), -0.22, 0.22),
			"arc_height": clampf(0.22 + spd * 0.14, 0.20, 0.38),
			"flight_spin": clampf(dx * 18.0 + spn * 22.0, -40.0, 40.0)
		}
	var base_yaw := r.randf_range(-6.0, 6.0)
	return {
		"yaw_deg": base_yaw,
		"curve_x": r.randf_range(-0.03, 0.03),
		"arc_height": 0.24,
		"flight_spin": base_yaw * 0.6
	}

static func compute_placement(policy_config: Dictionary, raw_throw: Variant, rng: RandomNumberGenerator = null, seat_idx: int = 0) -> Dictionary:
	var mode := str(policy_config.get("mode", MODE_PILE_SCATTER))
	var tv := sanitize_throw_vector(raw_throw)
	var r := rng
	if r == null:
		r = RandomNumberGenerator.new()
		r.randomize()

	if mode == MODE_TRICK_SLOTS:
		var p_count := clampi(int(policy_config.get("player_count", 4)), 3, 6)
		var slot_idx := posmod(seat_idx, p_count)
		var slot_angle := float(slot_idx) * (360.0 / float(p_count))
		var slot_rad := deg_to_rad(slot_angle)
		var radius := 0.135
		var flight := _compute_swipe_flight_params(tv, r)
		var jx := r.randf_range(-0.008, 0.008) + (float(tv["dx"]) * 0.008 if bool(tv["is_swipe"]) else 0.0)
		var jz := r.randf_range(-0.006, 0.006) + (-float(tv["dy"]) * 0.006 if bool(tv["is_swipe"]) else 0.0)
		var x := clampf(sin(slot_rad) * radius + jx, -MAX_TRICK_OFFSET_X, MAX_TRICK_OFFSET_X)
		var z := clampf(cos(slot_rad) * radius + jz, -MAX_TRICK_OFFSET_Z, MAX_TRICK_OFFSET_Z)
		return {
			"mode": MODE_TRICK_SLOTS,
			"seat_slot": slot_idx,
			"x": snappedf(x, 0.0001),
			"z": snappedf(z, 0.0001),
			"norm_x": clampf(snappedf(x / 0.20, 0.0001), -1.0, 1.0),
			"norm_y": clampf(snappedf(z / 0.20, 0.0001), -1.0, 1.0),
			"yaw_deg": clampf(snappedf(float(flight["yaw_deg"]), 0.01), -MAX_YAW_DEG, MAX_YAW_DEG),
			"curve_x": snappedf(float(flight["curve_x"]), 0.0001),
			"arc_height": snappedf(float(flight["arc_height"]), 0.001),
			"flight_spin": snappedf(float(flight["flight_spin"]), 0.01),
			"is_swipe": bool(tv["is_swipe"])
		}

	if mode == MODE_TRICK_ROW:
		var p_count := clampi(int(policy_config.get("player_count", 4)), 3, 6)
		var play_idx := clampi(int(policy_config.get("play_index", seat_idx)), 0, p_count - 1)
		var spacing := 0.095 if p_count <= 5 else 0.082
		var base_x := (float(play_idx) - float(p_count - 1) * 0.5) * spacing
		var flight := _compute_swipe_flight_params(tv, r)
		var jx := r.randf_range(-0.005, 0.005)
		var jz := r.randf_range(-0.007, 0.007) + (-float(tv["dy"]) * 0.008 if bool(tv["is_swipe"]) else 0.0)
		var x := clampf(base_x + jx, -MAX_TRICK_OFFSET_X, MAX_TRICK_OFFSET_X)
		var z := clampf(jz, -MAX_TRICK_OFFSET_Z, MAX_TRICK_OFFSET_Z)
		return {
			"mode": MODE_TRICK_ROW,
			"seat_slot": seat_idx,
			"play_index": play_idx,
			"x": snappedf(x, 0.0001),
			"z": snappedf(z, 0.0001),
			"norm_x": clampf(snappedf(x / 0.30, 0.0001), -1.0, 1.0),
			"norm_y": clampf(snappedf(z / 0.16, 0.0001), -1.0, 1.0),
			"yaw_deg": clampf(snappedf(float(flight["yaw_deg"]), 0.01), -MAX_YAW_DEG, MAX_YAW_DEG),
			"curve_x": snappedf(float(flight["curve_x"]), 0.0001),
			"arc_height": snappedf(float(flight["arc_height"]), 0.001),
			"flight_spin": snappedf(float(flight["flight_spin"]), 0.01),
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
