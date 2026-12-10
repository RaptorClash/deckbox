# test_ui_theme_persistence.gd
# TDD Test Suite: Multi-Theme UI Design System & ProfileService ui_style Persistence
extends GutTest

const UI_THEME_PATH = "res://core/visuals/deckbox_ui_theme.gd"
const PROFILE_SVC_PATH = "res://core/profile/profile_service.gd"

var _test_dir := "user://test_ui_theme_persistence"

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

func test_deckbox_ui_theme_available_styles_and_palettes() -> void:
	var theme_cls = load(UI_THEME_PATH)
	assert_not_null(theme_cls)
	var styles: Array = theme_cls.get_available_styles()
	for s in ["warm_slate", "daylight", "midnight", "emerald_felt"]:
		assert_has(styles, s, "Style '%s' must be supported" % s)

	var day_pal: Dictionary = theme_cls.get_palette("daylight")
	var slate_pal: Dictionary = theme_cls.get_palette("warm_slate")
	assert_gt((day_pal["bg"] as Color).get_luminance(), 0.7, "Daylight theme must have light background")
	assert_lt((slate_pal["bg"] as Color).get_luminance(), 0.2, "Warm Slate theme must have dark background")

func test_deckbox_ui_theme_create_theme_for_all_styles_and_fallback() -> void:
	var theme_cls = load(UI_THEME_PATH)
	for s in ["warm_slate", "daylight", "midnight", "emerald_felt"]:
		var th: Theme = theme_cls.create_theme(s)
		assert_not_null(th, "create_theme('%s') must return Theme" % s)
		assert_true(th.has_stylebox("panel", "PanelContainer"))
		assert_true(th.has_stylebox("normal", "Button"))

	# Fallback for empty / invalid style IDs
	assert_eq(theme_cls.normalize_style_id(""), "warm_slate")
	assert_eq(theme_cls.normalize_style_id("nonexistent_theme_xyz"), "warm_slate")
	var fallback_th: Theme = theme_cls.create_theme("invalid_xyz")
	assert_not_null(fallback_th)

func test_profile_service_ui_style_default_migration_and_persistence() -> void:
	var svc_cls = load(PROFILE_SVC_PATH)
	var svc = svc_cls.new()
	svc.set_storage_path(_test_dir + "/profile.json")

	var def_p: Dictionary = svc.create_default_profile("Marvin")
	assert_eq(str(def_p.get("ui_style", "")), "warm_slate", "Default profile must set ui_style = warm_slate")

	# Non-destructive migration of legacy profile missing ui_style
	var legacy := {
		"schema_version": 1,
		"player_id": "legacy-123",
		"display_name": "LegacyUser",
		"card_skin": "minimal_dark"
	}
	var migrated: Dictionary = svc.migrate_schema(legacy)
	assert_eq(str(migrated.get("ui_style", "")), "warm_slate", "Migration must add ui_style non-destructively")
	assert_eq(str(migrated.get("display_name", "")), "LegacyUser")
	assert_eq(str(migrated.get("card_skin", "")), "minimal_dark")

	# Persist chosen ui_style across save/load
	def_p["ui_style"] = "emerald_felt"
	assert_true(svc.save_profile(def_p))
	var svc2 = svc_cls.new()
	svc2.set_storage_path(_test_dir + "/profile.json")
	var loaded: Dictionary = svc2.load_profile()
	assert_eq(str(loaded.get("ui_style", "")), "emerald_felt", "Saved ui_style must persist across reload")
