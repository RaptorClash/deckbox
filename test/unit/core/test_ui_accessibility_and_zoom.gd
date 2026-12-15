# test_ui_accessibility_and_zoom.gd
# TDD Test Suite: ProfileService Accessibility/Audio/Zoom Persistence & DeckBoxUITheme Focus Styles
extends GutTest

const UI_THEME_PATH = "res://core/visuals/deckbox_ui_theme.gd"
const PROFILE_SVC_PATH = "res://core/profile/profile_service.gd"

var _test_dir := "user://test_ui_accessibility_zoom"

func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_test_dir))

func after_each() -> void:
	var gdir := ProjectSettings.globalize_path(_test_dir)
	if DirAccess.dir_exists_absolute(gdir):
		var d := DirAccess.open(gdir)
		if d != null:
			for f in d.get_files():
				d.remove(f)
			DirAccess.remove_absolute(gdir)

func test_profile_service_accessibility_and_audio_defaults() -> void:
	var svc_cls = load(PROFILE_SVC_PATH)
	var svc = svc_cls.new()
	svc.set_storage_path(_test_dir + "/profile.json")

	var def_p: Dictionary = svc.create_default_profile("CouchPlayer")
	assert_eq(float(def_p.get("ui_scale", -1.0)), 1.0, "Default ui_scale must be 1.0")
	assert_false(bool(def_p.get("reduced_motion", true)), "Default reduced_motion must be false")
	assert_false(bool(def_p.get("sfx_muted", true)), "Default sfx_muted must be false")
	assert_false(bool(def_p.get("music_muted", true)), "Default music_muted must be false")
	assert_between(float(def_p.get("sfx_volume", -1.0)), 0.0, 1.0)
	assert_between(float(def_p.get("music_volume", -1.0)), 0.0, 1.0)

func test_profile_service_ui_scale_adversarial_normalization() -> void:
	var svc_cls = load(PROFILE_SVC_PATH)
	assert_eq(svc_cls.normalize_ui_scale(1.0), 1.0)
	assert_eq(svc_cls.normalize_ui_scale(1.15), 1.15)
	assert_eq(svc_cls.normalize_ui_scale(1.30), 1.30)
	assert_eq(svc_cls.normalize_ui_scale(1.149), 1.15, "Near 1.15 should snap or normalize cleanly")
	assert_eq(svc_cls.normalize_ui_scale(-5.0), 1.0, "Negative ui_scale must fall back to 1.0")
	assert_eq(svc_cls.normalize_ui_scale(0.0), 1.0, "Zero ui_scale must fall back to 1.0")
	assert_eq(svc_cls.normalize_ui_scale(99.0), 1.0, "Out-of-range ui_scale must fall back to 1.0")
	assert_eq(svc_cls.normalize_ui_scale("invalid"), 1.0, "Non-numeric string must fall back to 1.0")
	assert_eq(svc_cls.normalize_ui_scale(NAN), 1.0, "NaN must fall back to 1.0")
	assert_eq(svc_cls.normalize_ui_scale(null), 1.0, "Null must fall back to 1.0")

func test_profile_service_migration_and_volume_clamping() -> void:
	var svc_cls = load(PROFILE_SVC_PATH)
	var svc = svc_cls.new()
	svc.set_storage_path(_test_dir + "/profile.json")

	var legacy := {
		"schema_version": 1,
		"player_id": "tv-host-01",
		"display_name": "LivingRoom",
		"sfx_volume": 4.2,
		"music_volume": -0.8,
		"ui_scale": 9.9,
		"custom_extra": "preserve_me"
	}
	var migrated: Dictionary = svc.migrate_schema(legacy)
	assert_eq(float(migrated.get("ui_scale", 0.0)), 1.0)
	assert_false(bool(migrated.get("reduced_motion", true)))
	assert_false(bool(migrated.get("sfx_muted", true)))
	assert_false(bool(migrated.get("music_muted", true)))
	assert_eq(float(migrated.get("sfx_volume", -1.0)), 1.0, "sfx_volume > 1 must clamp to 1.0")
	assert_eq(float(migrated.get("music_volume", -1.0)), 0.0, "music_volume < 0 must clamp to 0.0")
	assert_eq(str(migrated.get("custom_extra", "")), "preserve_me", "Migration must preserve extra keys")

	# Persist valid updated settings
	migrated["ui_scale"] = 1.30
	migrated["reduced_motion"] = true
	migrated["sfx_muted"] = true
	migrated["music_muted"] = true
	assert_true(svc.save_profile(migrated))

	var svc2 = svc_cls.new()
	svc2.set_storage_path(_test_dir + "/profile.json")
	var reloaded: Dictionary = svc2.load_profile()
	assert_eq(float(reloaded.get("ui_scale", 0.0)), 1.30)
	assert_true(bool(reloaded.get("reduced_motion", false)))
	assert_true(bool(reloaded.get("sfx_muted", false)))
	assert_true(bool(reloaded.get("music_muted", false)))

func test_deckbox_ui_theme_make_focus_style_for_all_palettes() -> void:
	var theme_cls = load(UI_THEME_PATH)
	for style_id in theme_cls.get_available_styles():
		var pal: Dictionary = theme_cls.get_palette(style_id)
		var focus_sb: StyleBoxFlat = theme_cls.make_focus_style(style_id, 12)
		assert_not_null(focus_sb, "make_focus_style must return StyleBoxFlat for %s" % style_id)
		assert_gte(focus_sb.border_width_left, 2, "Focus style must have >= 2px visible border")
		assert_gte(focus_sb.border_width_top, 2)
		assert_eq(focus_sb.corner_radius_top_left, 12)
		assert_eq(focus_sb.border_color, pal["accent"], "Focus border must use palette accent color")
		assert_gt(focus_sb.border_color.a, 0.9, "Focus border must be opaque/high-contrast")

		var th: Theme = theme_cls.create_theme(style_id)
		var th_focus: StyleBoxFlat = th.get_stylebox("focus", "Button") as StyleBoxFlat
		assert_not_null(th_focus)
		assert_gte(th_focus.border_width_left, 2, "Theme Button focus stylebox must have >= 2px border")
		assert_eq(th_focus.border_color, pal["accent"])

	var btn := Button.new()
	add_child_autofree(btn)
	theme_cls.apply_primary_button(btn, "midnight")
	var btn_focus := btn.get_theme_stylebox("focus") as StyleBoxFlat
	assert_not_null(btn_focus, "apply_primary_button must attach focus stylebox")
	assert_gte(btn_focus.border_width_left, 2)
