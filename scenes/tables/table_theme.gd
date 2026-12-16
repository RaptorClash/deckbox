# scenes/tables/table_theme.gd
# Base controller for dynamic N-player 3D table scenes supporting quality presets, view modes, and card anchors.
class_name TableTheme
extends Node3D

@export var theme_id: String = "arcade_ps5"
@export var theme_display_name: String = "Arcade PS5"

@onready var draw_pile_anchor: Marker3D = $Anchors/DrawPileAnchor
@onready var discard_pile_anchor: Marker3D = $Anchors/DiscardPileAnchor
@onready var seats_container: Node3D = $Anchors/Seats
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var key_light: DirectionalLight3D = $Lighting/KeyLight
@onready var table_mesh: Node3D = $TableMesh
@onready var camera_3d: Camera3D = $Camera3D

const LocationEnvBuilderScript = preload("res://core/visuals/location_environment_builder.gd")
var active_location_id: String = "cozy_house"

var _active_quality_preset: String = "high"

func apply_location_environment(location_id: String) -> void:
	var clean_id := location_id.strip_edges().to_lower()
	if clean_id.is_empty():
		clean_id = "cozy_house"
	active_location_id = clean_id
	LocationEnvBuilderScript.apply_to_table(self, active_location_id)
	apply_quality_preset(_active_quality_preset)

var _total_players: int = 4
var _scale_xz: float = 1.0
var _scale_x: float = 1.0
var _scale_z: float = 1.0
var _view_mode: String = "full_3d"
var _is_table_role: bool = false

func _ready() -> void:
	_hide_baked_center_rings()
	apply_quality_preset("high")
	configure_for_player_count(_total_players, _view_mode, _is_table_role)

func _hide_baked_center_rings() -> void:
	for ring_name in ["ArcadeCenterZone", "CozyCenterRing", "CleanCenterRing"]:
		var node := find_child(ring_name, true, false)
		if node is Node3D:
			node.visible = false

func apply_quality_preset(preset: String) -> void:
	var p = preset.to_lower().strip_edges()
	if not (p in ["low", "medium", "high"]):
		p = "high"
	_active_quality_preset = p

	var lighting_node := get_node_or_null("Lighting")
	var backdrop_node := get_node_or_null("LocationBackdrop3D")
	var toggle_extra_lights := func(root_n: Node, show_lights: bool, allow_shadows: bool) -> void:
		if root_n == null:
			return
		for ch in root_n.get_children():
			if ch is Light3D and ch != key_light:
				ch.visible = show_lights
				ch.shadow_enabled = allow_shadows and show_lights

	match p:
		"low":
			if key_light:
				key_light.shadow_enabled = false
			toggle_extra_lights.call(lighting_node, false, false)
			toggle_extra_lights.call(backdrop_node, false, false)
			if world_env and world_env.environment:
				var env := world_env.environment
				env.glow_enabled = false
				env.ssao_enabled = false
				env.fog_enabled = false
				env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		"medium":
			if key_light:
				key_light.shadow_enabled = true
				key_light.shadow_blur = 1.2
			toggle_extra_lights.call(lighting_node, true, false)
			toggle_extra_lights.call(backdrop_node, true, false)
			if world_env and world_env.environment:
				var env := world_env.environment
				env.glow_enabled = true
				env.glow_hdr_threshold = 1.35
				env.glow_intensity = 0.18
				env.glow_bloom = 0.02
				env.ssao_enabled = false
				env.fog_enabled = true
				env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		"high", _:
			if key_light:
				key_light.shadow_enabled = true
				key_light.shadow_blur = 2.2
			toggle_extra_lights.call(lighting_node, true, false)
			toggle_extra_lights.call(backdrop_node, true, false)
			if world_env and world_env.environment:
				var env := world_env.environment
				env.glow_enabled = true
				env.glow_hdr_threshold = 1.35
				env.glow_intensity = 0.30
				env.glow_bloom = 0.04
				env.ssao_enabled = true
				env.ssao_radius = 0.8
				env.ssao_intensity = 1.35
				env.fog_enabled = true
				env.tonemap_mode = Environment.TONE_MAPPER_ACES

func configure_for_player_count(player_count: int, view_mode: String = "full_3d", is_table_role: bool = false) -> void:
	_total_players = maxi(2, player_count)
	_view_mode = view_mode
	_is_table_role = is_table_role

	# Asymmetric pub-table -> dining-table scaling: grows wider horizontally so players fit comfortably in an oval
	var extra_players := float(maxi(0, _total_players - 3))
	_scale_x = 1.0 + clampf(extra_players * 0.18, 0.0, 2.80)
	_scale_z = 1.0 + clampf(extra_players * 0.11, 0.0, 1.80)
	_scale_xz = (_scale_x + _scale_z) * 0.5
	if table_mesh != null:
		table_mesh.scale = Vector3(_scale_x, 1.0, _scale_z)

	if draw_pile_anchor != null:
		draw_pile_anchor.position = Vector3(-0.145, 0.755, 0.0)
	if discard_pile_anchor != null:
		discard_pile_anchor.position = Vector3(0.145, 0.755, 0.0)

	_update_camera_rig()

func _update_camera_rig() -> void:
	if camera_3d == null:
		return

	var cam_pos: Vector3
	var target: Vector3
	var cam_fov: float = 52.0
	var cam_scale_x := lerpf(1.0, _scale_x, 0.65)
	var cam_scale_z := lerpf(1.0, _scale_z, 0.72)
	var cam_fit := maxf(cam_scale_x * 0.92, cam_scale_z)

	if _is_table_role or _view_mode == "table_role":
		# Symmetric arena view for TV / shared tabletop displays
		cam_pos = Vector3(0.0, 2.40 * cam_fit, 0.42 * cam_fit)
		target = Vector3(0.0, 0.75, 0.0)
		cam_fov = 54.0
	elif _view_mode == "clean_25d":
		# Crisp high-angle 2.5D top-down overview (high readability on smaller screens / Android)
		cam_pos = Vector3(0.0, 2.16 * cam_fit, 0.58 * cam_fit)
		target = Vector3(0.0, 0.75, 0.05)
		cam_fov = 50.0
	elif _view_mode == "hybrid_25d":
		# Slightly higher view leaving clean foreground room for the 2.5D curved hand fan
		cam_pos = Vector3(0.0, 2.04 * cam_fit, 0.96 * cam_fit)
		target = Vector3(0.0, 0.74, 0.08)
		cam_fov = 52.0
	else:
		# Full 3D ergonomic ~50 deg angle: table center & opponent cards clearly readable without top-down switch
		var extra_h := (cam_fit - 1.0) * 0.85
		cam_pos = Vector3(0.0, 1.98 + extra_h, 1.04 * cam_fit)
		target = Vector3(0.0, 0.74, 0.04)
		cam_fov = 52.0

	camera_3d.fov = cam_fov
	var dir = (target - cam_pos).normalized()
	if not dir.is_zero_approx():
		var basis = Basis.looking_at(dir, Vector3.UP)
		camera_3d.transform = Transform3D(basis, cam_pos)

func get_camera() -> Camera3D:
	return camera_3d

func get_table_scale() -> float:
	return _scale_xz

func get_table_scale_xz() -> Vector2:
	return Vector2(_scale_x, _scale_z)

func get_draw_pile_position() -> Vector3:
	return draw_pile_anchor.global_position if (draw_pile_anchor and draw_pile_anchor.is_inside_tree()) else (draw_pile_anchor.position if draw_pile_anchor else Vector3(-0.145, 0.755, 0.0))

func get_discard_pile_position() -> Vector3:
	return discard_pile_anchor.global_position if (discard_pile_anchor and discard_pile_anchor.is_inside_tree()) else (discard_pile_anchor.position if discard_pile_anchor else Vector3(0.145, 0.755, 0.0))

func get_seat_position(seat_index: int, total_players: int = -1, local_seat: int = 0) -> Vector3:
	var count = _total_players if total_players <= 0 else maxi(2, total_players)
	var rel_idx = ((seat_index - local_seat) % count + count) % count
	var angle = PI * 0.5 + float(rel_idx) * TAU / float(count)
	var rx = 0.94 * _scale_x
	var rz = 0.54 * _scale_z
	return Vector3(cos(angle) * rx, 0.755, sin(angle) * rz)
