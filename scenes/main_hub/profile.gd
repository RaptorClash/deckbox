# scenes/main_hub/profile.gd
# Unified Profil & Statistik screen with top Identity Banner + Statistik & Profil/Backups subtabs.
class_name ProfileScreen extends Control

signal back_requested
signal profile_saved(profile: Dictionary)

const ProfileServiceScript = preload("res://core/profile/profile_service.gd")
const BackupServiceScript = preload("res://core/profile/backup_service.gd")
const UIThemeScript = preload("res://core/visuals/deckbox_ui_theme.gd")
const I18nServiceScript = preload("res://core/i18n/i18n_service.gd")

const AVATAR_ENTRIES: Array = [
	["avatar_default_01", "🦊"],
	["avatar_panda", "🐼"],
	["avatar_lion", "🦁"],
	["avatar_dragon", "🐉"],
	["avatar_joker", "🃏"],
	["avatar_crown", "👑"],
	["avatar_bot", "🤖"],
	["avatar_star", "🌟"]
]

var _profile_svc: RefCounted
var _backup_svc: RefCounted
var _active_style: String = "warm_slate"
var _active_subtab: String = "stats"

@onready var identity_banner: PanelContainer = $VBoxContainer/IdentityBanner
@onready var avatar_option: OptionButton = $VBoxContainer/IdentityBanner/BannerRow/AvatarOption
@onready var name_input: LineEdit = $VBoxContainer/IdentityBanner/BannerRow/IdentityCol/NameRow/NameEdit
@onready var uuid_badge_label: Label = $VBoxContainer/IdentityBanner/BannerRow/IdentityCol/UuidRow/UuidBadgeLbl
@onready var settings_hint_label: Label = $VBoxContainer/IdentityBanner/BannerRow/IdentityCol/UuidRow/SettingsHintLbl
@onready var save_btn: Button = $VBoxContainer/IdentityBanner/BannerRow/SaveButton
@onready var subtab_stats_btn: Button = $VBoxContainer/SubtabsRow/SubtabStatsBtn
@onready var subtab_profile_btn: Button = $VBoxContainer/SubtabsRow/SubtabProfileBtn
@onready var status_pill: PanelContainer = $VBoxContainer/SubtabsRow/StatusPill
@onready var status_label: Label = $VBoxContainer/SubtabsRow/StatusPill/StatusLabel
@onready var stats_subtab: Control = $VBoxContainer/SubtabStack/StatsSubtab
@onready var backup_subtab: PanelContainer = $VBoxContainer/SubtabStack/BackupSubtab
@onready var import_path_edit: LineEdit = $VBoxContainer/SubtabStack/BackupSubtab/BackupScroll/Margin/VBox/ImportRow/ImportPathEdit

func _ready() -> void:
	_profile_svc = ProfileServiceScript.new()
	var prof = _profile_svc.load_profile()
	_backup_svc = BackupServiceScript.new()
	_init_avatar_options()
	_configure_embedded_stats()
	apply_ui_style(str(prof.get("ui_style", "warm_slate")))
	load_current_profile()
	apply_language()
	select_subtab("stats")
	resized.connect(apply_responsive_layout)
	apply_responsive_layout()

func apply_responsive_layout(target_size: Vector2 = Vector2.ZERO) -> void:
	var vp := target_size if (target_size.x > 0.0 and target_size.y > 0.0) else size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1020.0, 620.0)
	var is_narrow := vp.x < 760.0
	var banner_row := get_node_or_null("VBoxContainer/IdentityBanner/BannerRow") as BoxContainer
	if banner_row != null:
		banner_row.vertical = is_narrow
	var import_row := get_node_or_null("VBoxContainer/SubtabStack/BackupSubtab/BackupScroll/Margin/VBox/ImportRow") as BoxContainer
	if import_row != null:
		import_row.vertical = is_narrow
	var json_row := get_node_or_null("VBoxContainer/SubtabStack/BackupSubtab/BackupScroll/Margin/VBox/SettingsJsonRow") as BoxContainer
	if json_row != null:
		json_row.vertical = is_narrow
	if stats_subtab != null and stats_subtab.has_method("apply_responsive_layout"):
		stats_subtab.apply_responsive_layout(Vector2(vp.x, maxf(200.0, vp.y - 140.0)))

func _configure_embedded_stats() -> void:
	if stats_subtab == null:
		return
	var back_b := stats_subtab.get_node_or_null("VBoxContainer/HeaderPanel/Header/BackButton")
	if back_b != null:
		back_b.visible = false
	var hdr_p := stats_subtab.get_node_or_null("VBoxContainer/HeaderPanel")
	if hdr_p != null:
		hdr_p.visible = false

func _init_avatar_options() -> void:
	if avatar_option == null:
		return
	avatar_option.clear()
	for i in range(AVATAR_ENTRIES.size()):
		avatar_option.add_item(AVATAR_ENTRIES[i][1], i)
		avatar_option.set_item_metadata(i, AVATAR_ENTRIES[i][0])

static func get_avatar_emoji(avatar_id: String) -> String:
	for entry in AVATAR_ENTRIES:
		if entry[0] == avatar_id:
			return entry[1]
	return "🦊"

func select_subtab(sub_id: String) -> bool:
	var key := sub_id.strip_edges().to_lower()
	if not (key in ["stats", "profile"]):
		return false
	_active_subtab = key
	if stats_subtab != null:
		stats_subtab.visible = (key == "stats")
		if key == "stats" and stats_subtab.has_method("refresh_stats"):
			stats_subtab.refresh_stats()
	if backup_subtab != null:
		backup_subtab.visible = (key == "profile")
	_refresh_subtab_buttons()
	return true

func get_active_subtab() -> String:
	return _active_subtab

func refresh_stats() -> void:
	if stats_subtab != null and stats_subtab.has_method("refresh_stats"):
		stats_subtab.refresh_stats()

func _refresh_subtab_buttons() -> void:
	if subtab_stats_btn != null:
		if _active_subtab == "stats":
			UIThemeScript.apply_primary_button(subtab_stats_btn, _active_style)
		else:
			UIThemeScript.apply_secondary_button(subtab_stats_btn, _active_style)
	if subtab_profile_btn != null:
		if _active_subtab == "profile":
			UIThemeScript.apply_primary_button(subtab_profile_btn, _active_style)
		else:
			UIThemeScript.apply_secondary_button(subtab_profile_btn, _active_style)

func apply_ui_style(style_id: String) -> void:
	_active_style = UIThemeScript.normalize_style_id(style_id)
	theme = UIThemeScript.create_theme(_active_style)
	var pal := UIThemeScript.get_palette(_active_style)
	if identity_banner != null:
		identity_banner.add_theme_stylebox_override("panel", UIThemeScript.make_card_panel(_active_style, false, 16))
	if backup_subtab != null:
		backup_subtab.add_theme_stylebox_override("panel", UIThemeScript.make_card_panel(_active_style, false, 16))
	if settings_hint_label != null:
		settings_hint_label.add_theme_color_override("font_color", pal["text_secondary"])
	if uuid_badge_label != null:
		uuid_badge_label.add_theme_color_override("font_color", pal["accent"])
	if save_btn != null:
		UIThemeScript.apply_primary_button(save_btn, _active_style)
	var exp_btn = get_node_or_null("VBoxContainer/SubtabStack/BackupSubtab/BackupScroll/Margin/VBox/ExportBtn")
	if exp_btn is Button:
		UIThemeScript.apply_primary_button(exp_btn, _active_style)
	if stats_subtab != null and stats_subtab.has_method("apply_ui_style"):
		stats_subtab.apply_ui_style(_active_style)
	_refresh_subtab_buttons()

func apply_language() -> void:
	if save_btn != null:
		save_btn.text = I18nServiceScript.t("profile.save")
	if stats_subtab != null and stats_subtab.has_method("apply_language"):
		stats_subtab.apply_language()

func _select_meta(opt: OptionButton, val: String) -> void:
	if opt == null:
		return
	for i in range(opt.item_count):
		if str(opt.get_item_metadata(i)) == val:
			opt.select(i)
			return

func load_current_profile() -> void:
	var prof = _profile_svc.get_profile()
	if name_input:
		name_input.text = str(prof.get("display_name", "Player"))
	_select_meta(avatar_option, str(prof.get("avatar_id", "avatar_default_01")))
	if uuid_badge_label != null:
		var uid := str(prof.get("player_id", "")).to_upper()
		uuid_badge_label.text = "ID: %s" % (uid.substr(0, 8) if uid.length() >= 8 else uid)

func save_current_profile() -> void:
	var new_name = name_input.text.strip_edges() if name_input else "Player"
	if new_name.is_empty():
		new_name = "Player"
	var selected_avatar := "avatar_default_01"
	if avatar_option != null and avatar_option.selected >= 0:
		selected_avatar = str(avatar_option.get_item_metadata(avatar_option.selected))

	var ok = _profile_svc.update_profile({
		"display_name": new_name,
		"avatar_id": selected_avatar
	})
	if ok:
		_set_status("Profil gespeichert!", true)
		profile_saved.emit(_profile_svc.get_profile())
	else:
		_set_status("Fehler beim Speichern des Profils.", false)

func export_backup() -> void:
	save_current_profile()
	var path = "user://deckbox_backup_%d.deckbox-backup.zip" % int(Time.get_unix_time_from_system())
	var res = _backup_svc.export_backup(path)
	if res.get("success", false):
		var full_p := ProjectSettings.globalize_path(path)
		if import_path_edit:
			import_path_edit.text = full_p
		_set_status("Backup exportiert!", true)
	else:
		_set_status("Backup fehlgeschlagen: %s" % str(res.get("error")), false)

func import_backup_from_path(source_path: String) -> Dictionary:
	var clean_p := source_path.strip_edges()
	if clean_p.is_empty():
		return { "success": false, "error": "Pfad ist leer" }
	var res: Dictionary = _backup_svc.import_backup(clean_p, "MERGE_OVERWRITE")
	if res.get("success", false):
		_profile_svc.load_profile()
		load_current_profile()
		refresh_stats()
		_set_status("Backup erfolgreich importiert!", true)
		profile_saved.emit(_profile_svc.get_profile())
	else:
		_set_status("Backup-Import fehlgeschlagen: %s" % str(res.get("error", "")), false)
	return res

func _on_import_backup_pressed() -> void:
	var p := import_path_edit.text.strip_edges() if import_path_edit else ""
	if p.ends_with(".json"):
		if _profile_svc.import_settings_json(p):
			load_current_profile()
			_set_status("Einstellungen (.json) importiert!", true)
			profile_saved.emit(_profile_svc.get_profile())
		else:
			_set_status("JSON-Import fehlgeschlagen.", false)
		return
	import_backup_from_path(p)

func _on_export_settings_json_pressed() -> void:
	save_current_profile()
	var p := "user://deckbox_settings_export.json"
	if _profile_svc.export_settings_json(p):
		var full_p := ProjectSettings.globalize_path(p)
		if import_path_edit:
			import_path_edit.text = full_p
		_set_status("Einstellungen exportiert!", true)

func _on_import_settings_json_pressed() -> void:
	var p := import_path_edit.text.strip_edges() if import_path_edit and not import_path_edit.text.strip_edges().is_empty() else "user://deckbox_settings_export.json"
	if _profile_svc.import_settings_json(p):
		load_current_profile()
		_set_status("Einstellungen importiert!", true)
		profile_saved.emit(_profile_svc.get_profile())
	else:
		_set_status("Keine gültige Einstellungs-JSON gefunden.", false)

func _set_status(msg: String, success: bool = true) -> void:
	var pal := UIThemeScript.get_palette(_active_style)
	if status_pill != null:
		status_pill.visible = not msg.is_empty()
		var bg: Color = pal["good_soft"] if success else Color(0.35, 0.10, 0.12, 0.9)
		var border: Color = pal["good"] if success else Color(0.95, 0.35, 0.35, 0.9)
		status_pill.add_theme_stylebox_override("panel", UIThemeScript.make_badge_pill(bg, border))
	if status_label != null:
		status_label.text = msg
		status_label.add_theme_color_override("font_color", pal["good"] if success else Color(1.0, 0.55, 0.55))

func _on_back_pressed() -> void:
	back_requested.emit()

func _on_save_pressed() -> void:
	save_current_profile()
