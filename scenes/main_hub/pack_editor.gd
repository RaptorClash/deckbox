# pack_editor.gd
# In-App 3D Card & Card-Design Studio with Game Assignment, Explanatory Icons & Import/Export Sharing
extends Control

signal design_saved(skin_id: String)
signal decks_changed()

const PackEditorModelScript = preload("res://core/packs/pack_editor/pack_editor_model.gd")
const DeckServiceScript = preload("res://core/packs/deck_service.gd")
const UnoRulesScript = preload("res://games/uno/uno_rules.gd")
const CardPackManagerScript = preload("res://core/packs/card_pack_manager.gd")
const CardPackSchemaScript = preload("res://core/packs/card_pack_schema.gd")
const CardTextureGenScript = preload("res://core/visuals/card_texture_generator.gd")
const UIThemeScript = preload("res://core/visuals/deckbox_ui_theme.gd")
const CartridgeRegistryScript = preload("res://core/cartridge/cartridge_registry.gd")
const CardMeshScene = preload("res://assets/3d/card_rounded.glb")

const EFFECT_INFO: Array = [
	["draw_cards", "➕🃏 Strafkarten ziehen (+1 bis +20)", "Der gewählte Zielspieler muss X Strafkarten vom Stapel ziehen."],
	["skip_everyone", "⏭🚫 Alle aussetzen (Nochmal dran)", "Überspringt alle Gegner — du bist sofort nochmal am Zug!"],
	["skip_next", "🚫⏭ Spieler überspringen (1–4 Plätze)", "Überspringt die nächsten X Spieler in aktueller Spielrichtung."],
	["reverse", "⇄🔄 Richtung umkehren", "Dreht die Zug-Reihenfolge am Tisch um (im 2-Spieler wie Aussetzen)."],
	["swap_hands", "🤝🃏 Hände tauschen", "Tauscht alle Handkarten mit einem Mitspieler."],
	["discard_color", "🗑🎨 Ganze Farbe abwerfen", "Legt alle Karten dieser Farbe aus deiner Hand auf einmal ab."],
	["negate_penalty", "🛡❌ Strafe abwehren (Schild)", "Blockiert eine laufende +2/+4/+6/+10 Ziehstrafe auf null."],
	["flip_side", "🌓🔄 Seite wechseln (FLIP!)", "Dreht alle Karten & Ablagestapel zwischen Hell und Dunkel um."]
]

var model: RefCounted = null
var pack_manager: RefCounted = null
var deck_service: RefCounted = null

var _preview_card_node: Node3D = null
var _preview_cam: Camera3D = null
var _show_card_back: bool = false
var _spin_angle: float = 0.0
var _target_flip_angle: float = 0.0
var _cur_flip_angle: float = 0.0
var _deck_counts: Dictionary = {} # key -> int
var _deck_spin_map: Dictionary = {} # key -> SpinBox
var _editing_deck_id: String = ""
var _deck_preview_sample: Dictionary = {}
var _design_front_image_path: String = ""
var _design_back_image_path: String = ""
var _design_front_path_lbl: Label = null
var _design_back_path_lbl: Label = null
var _image_file_dialog: FileDialog = null
var _pending_image_slot: String = ""

@onready var status_label: Label = $VBoxContainer/FooterCard/FooterVBox/StatusLabel
@onready var share_path_edit: LineEdit = $VBoxContainer/FooterCard/FooterVBox/SharePathEdit
@onready var target_game_opt: OptionButton = $VBoxContainer/HeaderCard/Header/TargetGameOpt

@onready var tab_cards_btn: Button = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/SubtabsRow/TabCardsBtn
@onready var tab_decks_btn: Button = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/SubtabsRow/TabDecksBtn
@onready var tab_design_btn: Button = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/SubtabsRow/TabDesignBtn
@onready var tab_meta_btn: Button = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/SubtabsRow/TabMetaBtn
@onready var decks_tab: ScrollContainer = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks
@onready var deck_name_edit: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks/DecksVBox/DeckMetaRow/DeckNameEdit
@onready var deck_skin_opt: OptionButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks/DecksVBox/DeckMetaRow/DeckSkinOpt
@onready var deck_total_label: Label = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks/DecksVBox/DeckMetaRow/DeckTotalLabel
@onready var load_standard_108_btn: Button = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks/DecksVBox/DeckActionsRow/LoadStandard108Btn
@onready var reset_deck_zero_btn: Button = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks/DecksVBox/DeckActionsRow/ResetDeckZeroBtn
@onready var save_deck_btn: Button = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks/DecksVBox/DeckActionsRow/SaveDeckBtn
@onready var saved_decks_list: VBoxContainer = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks/DecksVBox/SavedDecksList
@onready var deck_cards_matrix: VBoxContainer = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Decks/DecksVBox/DeckCardsMatrix
@onready var tab_container: TabContainer = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer
@onready var id_input: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Metadata/GridContainer/IdEdit
@onready var name_input: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Metadata/GridContainer/NameEdit
@onready var author_input: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Metadata/GridContainer/AuthorEdit
@onready var version_input: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Metadata/GridContainer/VersionEdit
@onready var desc_input: TextEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Metadata/GridContainer/DescEdit

@onready var card_list: ItemList = $VBoxContainer/MainColumns/CardPreviewPanel/PreviewScroll/PreviewBox/CardList
@onready var card_id_edit: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/CardIdEdit
@onready var card_name_edit: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/CardNameEdit
@onready var card_color_opt: OptionButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/ColorCountRow/CardColorOpt
@onready var card_count_spin: SpinBox = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/ColorCountRow/CardCountSpin
@onready var card_effect_opt: OptionButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/CardEffectOpt
@onready var effect_explain_lbl: Label = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/EffectExplainLbl
@onready var card_power_spin: SpinBox = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/PowerRow/CardPowerSpin
@onready var card_target_opt: OptionButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/PowerRow/CardTargetOpt

@onready var design_tab: MarginContainer = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design
@onready var design_id_edit: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/DesignIdRow/DesignIdEdit
@onready var design_name_edit: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/DesignIdRow/DesignNameEdit
@onready var design_emblem_edit: LineEdit = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/DesignIdRow/DesignEmblemEdit
@onready var frame_color_picker: ColorPickerButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/ColorsGrid/FrameColorPicker
@onready var bg_color_picker: ColorPickerButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/ColorsGrid/BgColorPicker
@onready var accent_color_picker: ColorPickerButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/ColorsGrid/AccentColorPicker
@onready var back_primary_picker: ColorPickerButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/ColorsGrid/BackPrimaryPicker
@onready var back_secondary_picker: ColorPickerButton = $VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/ColorsGrid/BackSecondaryPicker

@onready var card_preview_3d_viewport: SubViewport = $VBoxContainer/MainColumns/CardPreviewPanel/PreviewScroll/PreviewBox/CardPreview3DContainer/CardPreview3DViewport
@onready var preview_flip_btn: Button = $VBoxContainer/MainColumns/CardPreviewPanel/PreviewScroll/PreviewBox/PreviewControlsRow/PreviewFlipBtn
@onready var preview_rotate_check: CheckButton = $VBoxContainer/MainColumns/CardPreviewPanel/PreviewScroll/PreviewBox/PreviewControlsRow/PreviewRotateCheck

var _active_style: String = "warm_slate"

func _ready() -> void:
	var prof_svc = load("res://core/profile/profile_service.gd").new()
	var prof = prof_svc.load_profile()
	apply_ui_style(str(prof.get("ui_style", "warm_slate")))
	model = PackEditorModelScript.new()
	pack_manager = CardPackManagerScript.new()
	deck_service = DeckServiceScript.new()
	_load_persisted_custom_cards()
	_setup_options()
	_setup_design_image_controls()
	_setup_3d_card_stage()
	_wire_deck_builder_signals()
	_sync_ui_from_model()
	_rebuild_deck_builder_ui()
	_update_card_preview()
	resized.connect(apply_responsive_layout)
	apply_responsive_layout()

func apply_responsive_layout(target_size: Vector2 = Vector2.ZERO) -> void:
	var vp := target_size if (target_size.x > 0.0 and target_size.y > 0.0) else size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1020.0, 620.0)
	var main_cols := get_node_or_null("VBoxContainer/MainColumns") as BoxContainer
	if main_cols != null:
		main_cols.vertical = vp.x < 920.0
	var header_box := get_node_or_null("VBoxContainer/HeaderCard/Header") as BoxContainer
	if header_box != null:
		header_box.vertical = vp.x < 680.0
	var preview_cont := get_node_or_null("VBoxContainer/MainColumns/CardPreviewPanel/PreviewScroll/PreviewBox/CardPreview3DContainer") as Control
	if preview_cont != null:
		var min_h := 130.0 if vp.y < 620.0 else (150.0 if vp.y < 800.0 else 200.0)
		preview_cont.custom_minimum_size = Vector2(150.0, min_h)

func set_storage_paths_for_test(decks_dir: String, custom_cards_path: String) -> void:
	if deck_service == null:
		deck_service = DeckServiceScript.new()
	deck_service.set_storage_dir(decks_dir)
	deck_service.set_custom_cards_path(custom_cards_path)
	_load_persisted_custom_cards()
	_sync_ui_from_model()
	_rebuild_deck_builder_ui()

func _load_persisted_custom_cards() -> void:
	if deck_service == null or model == null:
		return
	var saved_cards: Array[Dictionary] = deck_service.load_custom_cards()
	for cc in saved_cards:
		model.add_custom_card(cc)

func _persist_custom_cards() -> void:
	if deck_service != null and model != null:
		deck_service.save_custom_cards(model.get_custom_cards())

func _wire_deck_builder_signals() -> void:
	if card_list != null and not card_list.item_selected.is_connected(_on_card_list_selected):
		card_list.item_selected.connect(_on_card_list_selected)
	if load_standard_108_btn != null and not load_standard_108_btn.pressed.is_connected(load_standard_108_into_deck_builder):
		load_standard_108_btn.pressed.connect(load_standard_108_into_deck_builder)
	if reset_deck_zero_btn != null and not reset_deck_zero_btn.pressed.is_connected(reset_deck_builder_to_zero):
		reset_deck_zero_btn.pressed.connect(reset_deck_builder_to_zero)
	if save_deck_btn != null and not save_deck_btn.pressed.is_connected(save_current_deck_from_builder):
		save_deck_btn.pressed.connect(save_current_deck_from_builder)
	if deck_skin_opt != null and not deck_skin_opt.item_selected.is_connected(_on_deck_skin_selected):
		deck_skin_opt.item_selected.connect(_on_deck_skin_selected)

func apply_ui_style(style_id: String) -> void:
	_active_style = UIThemeScript.normalize_style_id(style_id)
	theme = UIThemeScript.create_theme(_active_style)
	var pal := UIThemeScript.get_palette(_active_style)
	for card_path in [
		"VBoxContainer/HeaderCard",
		"VBoxContainer/MainColumns/EditorLeftPanel",
		"VBoxContainer/MainColumns/CardPreviewPanel",
		"VBoxContainer/FooterCard"
	]:
		var pc = get_node_or_null(card_path)
		if pc is PanelContainer:
			pc.add_theme_stylebox_override("panel", UIThemeScript.make_card_panel(_active_style, false, 14 if "Header" in card_path or "Footer" in card_path else 18))
	if tab_container != null:
		tab_container.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var add_btn := get_node_or_null("VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Cards/FieldsCol/AddCardButton")
	if add_btn is Button:
		UIThemeScript.apply_primary_button(add_btn, _active_style)
	var save_des_btn := get_node_or_null("VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox/DesignActionsRow/SaveDesignBtn")
	if save_des_btn is Button:
		UIThemeScript.apply_primary_button(save_des_btn, _active_style)
	if save_deck_btn != null:
		UIThemeScript.apply_primary_button(save_deck_btn, _active_style)
	if load_standard_108_btn != null:
		UIThemeScript.apply_secondary_button(load_standard_108_btn, _active_style)
	if reset_deck_zero_btn != null:
		UIThemeScript.apply_ghost_button(reset_deck_zero_btn, _active_style)
	if effect_explain_lbl != null:
		effect_explain_lbl.add_theme_color_override("font_color", pal["text_secondary"])
	if status_label != null:
		status_label.add_theme_color_override("font_color", pal["text_secondary"])
	_refresh_subtab_buttons()

func _refresh_subtab_buttons() -> void:
	if tab_container == null:
		return
	var cur := tab_container.current_tab
	var map := {1: tab_cards_btn, 3: tab_decks_btn, 2: tab_design_btn, 0: tab_meta_btn}
	for idx in map.keys():
		var b: Button = map[idx]
		if b != null:
			if idx == cur:
				UIThemeScript.apply_primary_button(b, _active_style)
			else:
				UIThemeScript.apply_secondary_button(b, _active_style)

func open_decks_subtab() -> void:
	_on_subtab_pressed(3)

func _on_subtab_pressed(tab_idx: int) -> void:
	if tab_container != null:
		tab_container.current_tab = tab_idx
		_refresh_subtab_buttons()
		_update_card_preview()

func _process(delta: float) -> void:
	if _preview_card_node == null or not is_instance_valid(_preview_card_node):
		return
	if preview_rotate_check != null and preview_rotate_check.button_pressed:
		_spin_angle = fmod(_spin_angle + delta * 0.55, TAU)
	else:
		_spin_angle = lerpf(_spin_angle, 0.0, minf(1.0, delta * 8.0))
	_cur_flip_angle = lerpf(_cur_flip_angle, _target_flip_angle, minf(1.0, delta * 10.0))
	var sway_y := sin(_spin_angle) * 0.35 if (preview_rotate_check != null and preview_rotate_check.button_pressed) else 0.0
	_preview_card_node.transform.basis = Basis(Vector3.UP, sway_y + _cur_flip_angle) * Basis(Vector3.RIGHT, deg_to_rad(82.0))

func _setup_3d_card_stage() -> void:
	if card_preview_3d_viewport == null or CardMeshScene == null:
		return
	for ch in card_preview_3d_viewport.get_children():
		ch.queue_free()

	_preview_cam = Camera3D.new()
	_preview_cam.position = Vector3(0.0, 0.0, 0.24)
	_preview_cam.fov = 38.0
	card_preview_3d_viewport.add_child(_preview_cam)
	_preview_cam.look_at(Vector3.ZERO, Vector3.UP)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-28.0, 26.0, 0.0)
	card_preview_3d_viewport.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.55
	fill.rotation_degrees = Vector3(22.0, -35.0, 0.0)
	card_preview_3d_viewport.add_child(fill)

	var inst = CardMeshScene.instantiate()
	if inst is Node3D:
		_preview_card_node = inst
		_preview_card_node.scale = Vector3.ONE * 1.45
		_preview_card_node.transform.basis = Basis(Vector3.RIGHT, deg_to_rad(82.0))
		card_preview_3d_viewport.add_child(_preview_card_node)

func _setup_options() -> void:
	if target_game_opt != null:
		target_game_opt.clear()
		var games: Array = [
			["uno", "🃏 Alle Ablegen! (uno)"],
			["wizard", "🧙 Zauber-Stiche (wizard)"],
			["doppelkopf", "👑 Doppelkopf (doppelkopf)"]
		]
		var reg := CartridgeRegistryScript.new()
		reg.auto_register_builtin_cartridges()
		for info in reg.get_available_cartridges():
			if info is Dictionary:
				var gid := str(info.get("game_id", "")).to_lower()
				if gid.is_empty() or gid in ["uno", "wizard", "doppelkopf", "base_cartridge"]:
					continue
				games.append([gid, "📦 %s (%s)" % [str(info.get("display_name", gid)), gid]])
		for i in range(games.size()):
			target_game_opt.add_item(games[i][1], i)
			target_game_opt.set_item_metadata(i, games[i][0])

	if card_color_opt != null:
		card_color_opt.clear()
		var color_entries := [
			["wild", "🌈 Farbwahl (Wild — passt immer)"],
			["red", "🔴 Rot (▲)"],
			["blue", "🔵 Blau (◆)"],
			["green", "🟢 Grün (●)"],
			["yellow", "🟡 Gelb (★)"],
			["pink", "🩷 Pink / Flip! (♥)"],
			["teal", "🩵 Türkis / Flip! (◈)"],
			["purple", "🟣 Lila / Flip! (✿)"],
			["orange", "🟠 Orange / Flip! (✦)"]
		]
		for i in range(color_entries.size()):
			card_color_opt.add_item(color_entries[i][1], i)
			card_color_opt.set_item_metadata(i, color_entries[i][0])

	if card_effect_opt != null:
		card_effect_opt.clear()
		for i in range(EFFECT_INFO.size()):
			card_effect_opt.add_item(EFFECT_INFO[i][1], i)
			card_effect_opt.set_item_metadata(i, EFFECT_INFO[i][0])

	if card_target_opt != null:
		card_target_opt.clear()
		card_target_opt.add_item("➡ Nächster Spieler", 0)
		card_target_opt.set_item_metadata(0, "next")
		card_target_opt.add_item("👥 Alle Gegner", 1)
		card_target_opt.set_item_metadata(1, "all_opponents")
		card_target_opt.add_item("🙋 Selbst (Eigener Vorteil)", 2)
		card_target_opt.set_item_metadata(2, "self")
	_populate_deck_skin_options()

func _populate_deck_skin_options() -> void:
	if deck_skin_opt == null:
		return
	var prev := ""
	if deck_skin_opt.selected >= 0:
		prev = str(deck_skin_opt.get_item_metadata(deck_skin_opt.selected))
	deck_skin_opt.clear()
	var target_game := str(model.get_target_game()) if model != null else "uno"
	var ids: Array[String] = CardTextureGenScript.get_available_skin_ids(target_game)
	for i in range(ids.size()):
		var sid := ids[i]
		deck_skin_opt.add_item(CardTextureGenScript.get_skin_display_name(sid), i)
		deck_skin_opt.set_item_metadata(i, sid)
		if sid == prev:
			deck_skin_opt.select(i)

func _setup_design_image_controls() -> void:
	var design_box := get_node_or_null("VBoxContainer/MainColumns/EditorLeftPanel/LeftVBox/TabContainer/Design/DesignScroll/DesignBox") as VBoxContainer
	if design_box == null or design_box.get_node_or_null("CustomArtSection") != null:
		return

	var art_box := VBoxContainer.new()
	art_box.name = "CustomArtSection"
	art_box.add_theme_constant_override("separation", 6)

	var hdr := Label.new()
	hdr.text = "Eigene Karten-Grafiken (PNG / JPG / WebP / SVG)"
	hdr.add_theme_font_size_override("font_size", 13)
	art_box.add_child(hdr)

	for slot_info in [
		["front", "🖼 Vorderseite wählen…"],
		["back", "🖼 Rückseite wählen…"]
	]:
		var slot: String = slot_info[0]
		var btn_label: String = slot_info[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var pick_btn := Button.new()
		pick_btn.text = btn_label
		pick_btn.custom_minimum_size = Vector2(180, 32)
		UIThemeScript.apply_secondary_button(pick_btn, _active_style)
		pick_btn.pressed.connect(func(): _open_design_image_picker(slot))
		row.add_child(pick_btn)

		var path_lbl := Label.new()
		path_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		path_lbl.text = "Standard-Vektorgrafik"
		path_lbl.clip_text = true
		path_lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(path_lbl)
		if slot == "front":
			_design_front_path_lbl = path_lbl
		else:
			_design_back_path_lbl = path_lbl

		var clr_btn := Button.new()
		clr_btn.text = "✕"
		clr_btn.tooltip_text = "Bild zurücksetzen"
		clr_btn.custom_minimum_size = Vector2(32, 32)
		UIThemeScript.apply_ghost_button(clr_btn, _active_style)
		clr_btn.pressed.connect(func(): clear_design_image(slot))
		row.add_child(clr_btn)

		art_box.add_child(row)

	var actions_row := design_box.get_node_or_null("DesignActionsRow")
	design_box.add_child(art_box)
	if actions_row != null:
		design_box.move_child(art_box, actions_row.get_index())

	if _image_file_dialog == null:
		_image_file_dialog = FileDialog.new()
		_image_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_image_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_image_file_dialog.use_native_dialog = true
		_image_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.svg ; Karten-Grafiken (PNG, JPG, WebP, SVG)"])
		_image_file_dialog.file_selected.connect(_on_design_image_file_selected)
		add_child(_image_file_dialog)

func _open_design_image_picker(slot: String) -> void:
	_pending_image_slot = slot
	if _image_file_dialog != null:
		_image_file_dialog.title = "Kartenvorderseite wählen" if slot == "front" else "Kartenrückseite wählen"
		_image_file_dialog.popup_centered_ratio(0.65)

func _on_design_image_file_selected(file_path: String) -> void:
	var slot := _pending_image_slot if _pending_image_slot in ["front", "back"] else "front"
	import_design_image(slot, file_path)

func import_design_image(slot: String, source_path: String) -> Dictionary:
	var clean_slot := slot.strip_edges().to_lower()
	if not (clean_slot in ["front", "back"]):
		return { "success": false, "error": "Invalid image slot" }

	var raw_src := source_path.strip_edges()
	if raw_src.is_empty():
		return { "success": false, "error": "Empty path" }
	var gsrc := ProjectSettings.globalize_path(raw_src)
	if not FileAccess.file_exists(gsrc):
		_set_status("❌ Bilddatei nicht gefunden: %s" % raw_src)
		return { "success": false, "error": "File not found" }

	var ext := gsrc.get_extension().to_lower()
	if not (ext in ["png", "jpg", "jpeg", "webp", "svg"]):
		_set_status("❌ Nicht unterstütztes Bildformat (.%s)." % ext)
		return { "success": false, "error": "Unsupported format" }

	if CardTextureGenScript.load_custom_image(gsrc, 192, 272) == null:
		_set_status("❌ Datei konnte nicht als Bild/SVG geladen werden.")
		return { "success": false, "error": "Failed to decode image" }

	var did := design_id_edit.text.strip_edges().to_lower() if design_id_edit != null else "custom_design"
	if did.is_empty():
		did = "custom_design"
	did = DeckServiceScript.slugify_id(did, "custom_design")

	var dest_dir := ProjectSettings.globalize_path(CardTextureGenScript.CUSTOM_ASSETS_DIR)
	DirAccess.make_dir_recursive_absolute(dest_dir)
	var dest_user := "%s/%s_%s.%s" % [CardTextureGenScript.CUSTOM_ASSETS_DIR, did, clean_slot, ext]
	var gdest := ProjectSettings.globalize_path(dest_user)
	var src_bytes := FileAccess.get_file_as_bytes(gsrc)
	if src_bytes.is_empty():
		return { "success": false, "error": "Empty image file" }
	var out_f := FileAccess.open(gdest, FileAccess.WRITE)
	if out_f == null:
		return { "success": false, "error": "Cannot write asset copy" }
	out_f.store_buffer(src_bytes)
	out_f.close()

	if clean_slot == "front":
		_design_front_image_path = dest_user
	else:
		_design_back_image_path = dest_user
	_refresh_design_image_labels()
	_update_card_preview()
	_set_status("🖼 Grafik für %s importiert: %s" % ["Vorderseite" if clean_slot == "front" else "Rückseite", gsrc.get_file()])
	return { "success": true, "path": dest_user }

func clear_design_image(slot: String) -> void:
	if slot == "front":
		_design_front_image_path = ""
	elif slot == "back":
		_design_back_image_path = ""
	_refresh_design_image_labels()
	_update_card_preview()

func _refresh_design_image_labels() -> void:
	if _design_front_path_lbl != null:
		_design_front_path_lbl.text = _design_front_image_path.get_file() if not _design_front_image_path.is_empty() else "Standard-Vektorgrafik"
	if _design_back_path_lbl != null:
		_design_back_path_lbl.text = _design_back_image_path.get_file() if not _design_back_image_path.is_empty() else "Standard-Vektorgrafik"

func _selected_color_id() -> String:
	if card_color_opt != null and card_color_opt.selected >= 0:
		return str(card_color_opt.get_item_metadata(card_color_opt.selected))
	return "wild"

func _build_current_actions() -> Array:
	var eff := "draw_cards"
	if card_effect_opt != null and card_effect_opt.selected >= 0:
		eff = str(card_effect_opt.get_item_metadata(card_effect_opt.selected))
	var power := int(card_power_spin.value) if card_power_spin != null else 2
	var target := "next"
	if card_target_opt != null and card_target_opt.selected >= 0:
		target = str(card_target_opt.get_item_metadata(card_target_opt.selected))
	var col := _selected_color_id()

	match eff:
		"draw_cards":
			return [{ "type": "draw_cards", "count": clampi(power, 1, 20), "target": target }]
		"skip_next":
			return [{ "type": "skip_next", "count": clampi(power, 1, 4) }]
		"swap_hands":
			return [{ "type": "swap_hands", "target": "left" }]
		"discard_color":
			return [{ "type": "discard_color", "color": col if col != "wild" else "red" }]
		"skip_everyone":
			return [{ "type": "skip_everyone" }]
		"reverse":
			return [{ "type": "reverse" }]
		"negate_penalty":
			return [{ "type": "negate_penalty" }]
		"flip_side":
			return [{ "type": "flip_side" }]
		_:
			return [{ "type": "draw_cards", "count": 2, "target": "next" }]

func _preview_value_for_actions(actions: Array) -> String:
	for a in actions:
		if a is Dictionary:
			var t := str(a.get("type", ""))
			if t == "draw_cards":
				return "custom_draw_%d" % int(a.get("count", 2))
			if t == "negate_penalty":
				return "custom_shield"
			if t == "swap_hands":
				return "custom_swap"
			if t == "skip_everyone":
				return "skip_everyone"
			if t == "flip_side":
				return "flip"
	return "*"

func _build_current_design_dict() -> Dictionary:
	var did := design_id_edit.text.strip_edges().to_lower() if design_id_edit != null else "preview_design"
	if did.is_empty():
		did = "preview_design"
	var dname := design_name_edit.text.strip_edges() if design_name_edit != null else did
	if dname.is_empty():
		dname = did
	var emblem := design_emblem_edit.text.strip_edges().to_upper() if design_emblem_edit != null else "DB"
	if emblem.is_empty():
		emblem = "DB"
	return {
		"id": did,
		"name": dname,
		"frame_color": "#" + (frame_color_picker.color.to_html(false) if frame_color_picker != null else "F5F5F0"),
		"bg_color": "#" + (bg_color_picker.color.to_html(false) if bg_color_picker != null else "141824"),
		"accent_color": "#" + (accent_color_picker.color.to_html(false) if accent_color_picker != null else "F2C138"),
		"back_primary": "#" + (back_primary_picker.color.to_html(false) if back_primary_picker != null else "18243E"),
		"back_secondary": "#" + (back_secondary_picker.color.to_html(false) if back_secondary_picker != null else "F2C138"),
		"back_emblem": emblem.substr(0, 3),
		"front_image_path": _design_front_image_path,
		"back_image_path": _design_back_image_path
	}

func _update_card_preview() -> void:
	if effect_explain_lbl != null and card_effect_opt != null and card_effect_opt.selected >= 0 and card_effect_opt.selected < EFFECT_INFO.size():
		effect_explain_lbl.text = "ℹ " + EFFECT_INFO[card_effect_opt.selected][2]

	if _preview_card_node == null:
		return
	var col := _selected_color_id()
	var cid := card_id_edit.text.strip_edges() if card_id_edit != null else ""
	var cname := card_name_edit.text.strip_edges() if card_name_edit != null else ""
	var actions := _build_current_actions()
	var sample := {
		"id": cid if not cid.is_empty() else "preview",
		"name": cname if not cname.is_empty() else "Custom",
		"color": col,
		"value": _preview_value_for_actions(actions),
		"actions": actions
	}
	var skin_to_use := "classic_arcade"
	if tab_container != null and decks_tab != null and tab_container.get_current_tab_control() == decks_tab:
		if not _deck_preview_sample.is_empty():
			sample = _deck_preview_sample
		else:
			sample = { "id": "deck_preview", "color": "blue", "value": "7" }
		skin_to_use = _get_selected_deck_skin()
	elif tab_container != null and design_tab != null and tab_container.get_current_tab_control() == design_tab:
		var preview_skin := _build_current_design_dict()
		preview_skin["id"] = "__live_preview__"
		CardTextureGenScript.register_custom_skin(preview_skin, false)
		skin_to_use = "__live_preview__"
	CardTextureGenScript.apply_card_materials_to_mesh(_preview_card_node, sample, skin_to_use, true, true)

func _on_editor_tab_changed(_tab: int) -> void:
	_refresh_subtab_buttons()
	_update_card_preview()

func _on_preview_flip_toggled() -> void:
	_show_card_back = not _show_card_back
	_target_flip_angle = PI if _show_card_back else 0.0
	if preview_flip_btn != null:
		preview_flip_btn.text = "🔄 Vorderseite zeigen" if _show_card_back else "🔄 Rückseite zeigen"

func _on_design_color_changed(_c: Color) -> void:
	_update_card_preview()

func _on_target_game_selected(index: int) -> void:
	if model != null and target_game_opt != null and index >= 0:
		model.set_target_game(str(target_game_opt.get_item_metadata(index)))
		_populate_deck_skin_options()
		_rebuild_deck_builder_ui()
		_set_status("Zielspiel gesetzt: %s" % target_game_opt.get_item_text(index))

func _on_preview_field_changed(_new_text: String) -> void:
	_update_card_preview()

func _on_preview_opt_changed(_index: int) -> void:
	_update_card_preview()

func _on_preview_val_changed(_val: float) -> void:
	_update_card_preview()

func _sync_ui_from_model() -> void:
	if model == null:
		return
	var data: Dictionary = model.get_pack_data()
	if id_input != null:
		id_input.text = str(data.get("id", ""))
	if name_input != null:
		name_input.text = str(data.get("name", ""))
	if author_input != null:
		author_input.text = str(data.get("author", ""))
	if version_input != null:
		version_input.text = str(data.get("version", ""))
	if desc_input != null:
		desc_input.text = str(data.get("description", ""))
	if target_game_opt != null:
		var tg := str(data.get("target_game", "uno"))
		for i in range(target_game_opt.item_count):
			if str(target_game_opt.get_item_metadata(i)) == tg:
				target_game_opt.select(i)
				break
	_populate_deck_skin_options()
	_refresh_card_list()

func _refresh_card_list() -> void:
	if card_list == null or model == null:
		return
	card_list.clear()
	var cards: Array = model.get_custom_cards()
	for c in cards:
		var actions_desc := str(c.get("actions", [{}])[0].get("type", ""))
		var g_tag := str(c.get("target_game", model.get_target_game()))
		var txt := "%s [%s] (%s • %s ×%d)" % [c.get("name", ""), g_tag, c.get("color", ""), actions_desc, int(c.get("count", 1))]
		card_list.add_item(txt)

func _on_new_button_pressed() -> void:
	model.new_pack("new_pack", "New Card Pack", "Author")
	_sync_ui_from_model()
	_set_status("Neues Karten-Pack erstellt.")

func _on_validate_button_pressed() -> void:
	_sync_model_from_ui()
	var res = model.validate_current_draft()
	if res.get("valid", false):
		_set_status("Pack-Prüfung bestanden! (0 Fehler)")
	else:
		_set_status("Prüfung fehlgeschlagen: " + ", ".join(res.get("errors", [])))

func _on_export_button_pressed() -> void:
	var p := share_path_edit.text.strip_edges() if share_path_edit != null else ""
	if p.is_empty():
		_sync_model_from_ui()
		var pid := str(model.get_pack_data().get("id", "pack"))
		p = "user://packs/%s.cardpack" % pid
	var res := export_pack_or_design_to_file(p, "pack")
	if share_path_edit != null and res.get("success", false):
		share_path_edit.text = ProjectSettings.globalize_path(p)

func _on_import_button_pressed() -> void:
	var p := share_path_edit.text.strip_edges() if share_path_edit != null else ""
	if p.is_empty():
		_set_status("Bitte Dateipfad (.cardpack oder .json) oben im Import/Export-Feld angeben.")
		return
	import_pack_or_design_from_file(p)

func _on_save_design_pressed() -> void:
	var d := _build_current_design_dict()
	if CardTextureGenScript.register_custom_skin(d, true):
		_populate_deck_skin_options()
		_set_status("🎨 Karten-Design '%s' gespeichert & in Einstellungen auswählbar!" % d["name"])
		design_saved.emit(str(d["id"]))
	else:
		_set_status("❌ Design-ID darf nur a-z, 0-9, _ und - enthalten.")

func _on_export_design_pressed() -> void:
	var d := _build_current_design_dict()
	var p := share_path_edit.text.strip_edges() if (share_path_edit != null and not share_path_edit.text.strip_edges().is_empty()) else ("user://packs/%s.deckbox-design.json" % d["id"])
	var res := export_design_to_file(p)
	if share_path_edit != null and res.get("success", false):
		share_path_edit.text = ProjectSettings.globalize_path(p)

func export_design_to_file(output_path: String) -> Dictionary:
	return export_pack_or_design_to_file(output_path, "design")

func export_pack_or_design_to_file(output_path: String, kind: String = "pack") -> Dictionary:
	var gpath := ProjectSettings.globalize_path(output_path)
	DirAccess.make_dir_recursive_absolute(gpath.get_base_dir())
	if kind == "design" or output_path.ends_with(".deckbox-design.json"):
		var d := _build_current_design_dict()
		CardTextureGenScript.register_custom_skin(d, true)
		var f := FileAccess.open(gpath, FileAccess.WRITE)
		if f == null:
			_set_status("Design-Export fehlgeschlagen.")
			return { "success": false, "error": "Cannot open file" }
		var payload := { "deckbox_type": "card_design", "design": d }
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()
		_set_status("📤 Karten-Design exportiert: %s" % gpath)
		return { "success": true, "path": gpath }

	_sync_model_from_ui()
	if output_path.ends_with(".json"):
		var f2 := FileAccess.open(gpath, FileAccess.WRITE)
		if f2 == null:
			return { "success": false, "error": "Cannot open JSON file" }
		f2.store_string(JSON.stringify(model.get_pack_data(), "\t"))
		f2.close()
		_set_status("📤 Karten-Pack als JSON exportiert: %s" % gpath)
		return { "success": true, "path": gpath }

	var res = model.export_to_file(pack_manager, gpath)
	if res.get("success", false):
		_set_status("📤 Pack exportiert nach %s" % gpath)
	else:
		_set_status("❌ Export fehlgeschlagen: " + str(res.get("error", "")))
	return res

func import_pack_or_design_from_file(input_path: String) -> Dictionary:
	var gpath := ProjectSettings.globalize_path(input_path.strip_edges())
	if not FileAccess.file_exists(gpath):
		_set_status("❌ Datei nicht gefunden: %s" % gpath)
		return { "success": false, "error": "File not found" }
	if gpath.ends_with(".cardpack") or gpath.ends_with(".zip"):
		var zip_res: Dictionary = pack_manager.load_pack_from_zip(gpath)
		if zip_res.get("success", false):
			model.load_from_dict(zip_res.get("metadata", {}))
			_sync_ui_from_model()
			_update_card_preview()
			_set_status("📥 Karten-Pack importiert: %s" % str(zip_res.get("pack_id", "")))
		else:
			_set_status("❌ Import-Fehler: %s" % str(zip_res.get("error", "")))
		return zip_res

	var f := FileAccess.open(gpath, FileAccess.READ)
	if f == null:
		return { "success": false, "error": "Cannot read file" }
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		_set_status("❌ Ungültiges JSON-Format.")
		return { "success": false, "error": "Invalid JSON" }

	if str(parsed.get("deckbox_type", "")) == "card_design" or parsed.has("design"):
		var d: Dictionary = parsed.get("design", parsed)
		if CardTextureGenScript.register_custom_skin(d, true):
			if design_id_edit != null:
				design_id_edit.text = str(d.get("id", ""))
			if design_name_edit != null:
				design_name_edit.text = str(d.get("name", ""))
			if design_emblem_edit != null:
				design_emblem_edit.text = str(d.get("back_emblem", "DB"))
			_design_front_image_path = str(d.get("front_image_path", ""))
			_design_back_image_path = str(d.get("back_image_path", ""))
			_refresh_design_image_labels()
			_update_card_preview()
			design_saved.emit(str(d.get("id", "")))
			_set_status("📥 Design '%s' importiert & aktiviert!" % str(d.get("name", d.get("id", ""))))
			return { "success": true, "type": "design", "skin_id": str(d.get("id", "")) }
		return { "success": false, "error": "Invalid design data" }

	var val: Dictionary = CardPackSchemaScript.validate_pack(parsed)
	if val.get("valid", false):
		model.load_from_dict(parsed)
		_sync_ui_from_model()
		_update_card_preview()
		_set_status("📥 Karten-Pack JSON importiert!")
		return { "success": true, "type": "pack" }
	_set_status("❌ Pack-Validierung fehlgeschlagen: " + ", ".join(val.get("errors", [])))
	return { "success": false, "errors": val.get("errors", []) }

func _on_card_list_selected(index: int) -> void:
	if model == null:
		return
	var cards: Array = model.get_custom_cards()
	if index < 0 or index >= cards.size():
		return
	select_custom_card_for_edit(str(cards[index].get("id", "")))

func select_custom_card_for_edit(card_id: String) -> bool:
	if model == null:
		return false
	for c in model.get_custom_cards():
		if str(c.get("id", "")) == card_id:
			if card_id_edit != null:
				card_id_edit.text = str(c.get("id", ""))
			if card_name_edit != null:
				card_name_edit.text = str(c.get("name", ""))
			if card_count_spin != null:
				card_count_spin.value = float(clampi(int(c.get("count", 1)), 1, 20))
			var col := str(c.get("color", "wild"))
			if card_color_opt != null:
				for i in range(card_color_opt.item_count):
					if str(card_color_opt.get_item_metadata(i)) == col:
						card_color_opt.select(i)
						break
			var acts: Array = c.get("actions", []) if c.get("actions") is Array else []
			if not acts.is_empty() and acts[0] is Dictionary:
				var eff := str(acts[0].get("type", "draw_cards"))
				if card_effect_opt != null:
					for i in range(card_effect_opt.item_count):
						if str(card_effect_opt.get_item_metadata(i)) == eff:
							card_effect_opt.select(i)
							break
				if card_power_spin != null and acts[0].has("count"):
					card_power_spin.value = float(int(acts[0].get("count", 2)))
			_update_card_preview()
			_set_status("Bearbeite Custom-Karte '%s'." % str(c.get("name", card_id)))
			return true
	return false

func _on_add_card_pressed() -> void:
	if card_id_edit == null or card_name_edit == null:
		return
	var cid := card_id_edit.text.strip_edges()
	var cname := card_name_edit.text.strip_edges()
	var color := _selected_color_id()
	var count := int(card_count_spin.value)
	var actions := _build_current_actions()
	var target_game: String = str(model.get_target_game()) if model != null else "uno"

	var card_dict := {
		"id": cid,
		"name": cname,
		"color": color,
		"count": count,
		"target_game": target_game,
		"actions": actions
	}

	var updated_existing := false
	for existing in model.get_custom_cards():
		if str(existing.get("id", "")) == cid:
			updated_existing = true
			break
	var ok: bool = model.update_custom_card(cid, card_dict) if updated_existing else model.add_custom_card(card_dict)
	if ok:
		_persist_custom_cards()
		_refresh_card_list()
		_rebuild_deck_builder_ui()
		_update_card_preview()
		var verb := "aktualisiert" if updated_existing else "hinzugefügt"
		_set_status("Custom-Karte '%s' [%s] %s & dauerhaft gespeichert!" % [cname, target_game, verb])
	else:
		_set_status("Fehler bei Karte '%s' (ID darf keine Leerzeichen haben)." % cid)

func _on_remove_card_pressed() -> void:
	if card_list == null or model == null:
		return
	var sel := card_list.get_selected_items()
	if sel.is_empty():
		return
	var cards: Array = model.get_custom_cards()
	var idx := int(sel[0])
	if idx >= 0 and idx < cards.size():
		var cid := str(cards[idx].get("id", ""))
		if model.remove_custom_card(cid):
			_persist_custom_cards()
			_refresh_card_list()
			_rebuild_deck_builder_ui()
			_set_status("Karte '%s' entfernt." % cid)

# --- Deck Builder ---

func _deck_key(kind: String, color: String, value_or_id: String) -> String:
	return "%s|%s|%s" % [kind, color.to_lower(), value_or_id.to_lower()]

func _get_selected_deck_skin() -> String:
	if deck_skin_opt != null and deck_skin_opt.selected >= 0:
		var sid := str(deck_skin_opt.get_item_metadata(deck_skin_opt.selected))
		if not sid.is_empty():
			return sid
	return "classic_arcade"

func _on_deck_skin_selected(_idx: int) -> void:
	_update_card_preview()

func set_deck_card_count(kind: String, color: String, value_or_id: String, count: int) -> void:
	var key := _deck_key(kind, color, value_or_id)
	var clean_cnt := clampi(count, 0, 20)
	_deck_counts[key] = clean_cnt
	if _deck_spin_map.has(key) and is_instance_valid(_deck_spin_map[key]):
		var sp: SpinBox = _deck_spin_map[key]
		if int(sp.value) != clean_cnt:
			sp.value = float(clean_cnt)
	_update_deck_total_badge()

func get_deck_builder_total_count() -> int:
	var total := 0
	for v in _deck_counts.values():
		total += maxi(0, int(v))
	return total

func _update_deck_total_badge() -> void:
	if deck_total_label != null:
		deck_total_label.text = "%d Karten" % get_deck_builder_total_count()

func load_standard_108_into_deck_builder() -> void:
	_deck_counts.clear()
	for entry in UnoRulesScript.get_standard_card_catalog(true):
		var cat := str(entry.get("category", ""))
		var def_cnt := int(entry.get("default_count", 0)) if (cat in ["numbers", "actions", "wilds"]) else 0
		var key := _deck_key("standard", str(entry.get("color", "red")), str(entry.get("value", "0")))
		_deck_counts[key] = def_cnt
	_sync_deck_spins_from_counts()
	_update_deck_total_badge()
	_set_status("Standard-108 Deck geladen.")

func reset_deck_builder_to_zero() -> void:
	for k in _deck_counts.keys():
		_deck_counts[k] = 0
	_sync_deck_spins_from_counts()
	_update_deck_total_badge()
	_set_status("Alle Kartenzahlen auf 0 gesetzt.")

func _sync_deck_spins_from_counts() -> void:
	for k in _deck_spin_map.keys():
		var sp = _deck_spin_map[k]
		if sp is SpinBox and is_instance_valid(sp):
			sp.value = float(int(_deck_counts.get(k, 0)))

func save_current_deck_from_builder() -> Dictionary:
	if deck_service == null:
		return { "success": false, "error": "DeckService missing" }
	var target_game := str(model.get_target_game()) if model != null else "uno"
	var raw_name := deck_name_edit.text.strip_edges() if deck_name_edit != null else ""
	if raw_name.is_empty():
		raw_name = "Mein %s Deck" % target_game.to_upper()
		if deck_name_edit != null:
			deck_name_edit.text = raw_name
	var did := _editing_deck_id if not _editing_deck_id.is_empty() else DeckServiceScript.slugify_id(raw_name, "deck_%d" % int(Time.get_unix_time_from_system()))
	var cards_arr: Array[Dictionary] = []
	for key in _deck_counts.keys():
		var cnt := int(_deck_counts[key])
		if cnt <= 0:
			continue
		var parts: PackedStringArray = str(key).split("|")
		if parts.size() != 3:
			continue
		if parts[0] == "custom":
			cards_arr.append({ "kind": "custom", "custom_card_id": parts[2], "count": cnt })
		else:
			cards_arr.append({ "kind": "standard", "color": parts[1], "value": parts[2], "count": cnt })
	var res: Dictionary = deck_service.save_deck({
		"id": did,
		"name": raw_name,
		"target_game": target_game,
		"card_skin": _get_selected_deck_skin(),
		"cards": cards_arr
	})
	if res.get("success", false):
		_editing_deck_id = str(res.get("id", did))
		_refresh_saved_decks_list()
		decks_changed.emit()
		_set_status("📚 Deck '%s' (%d Karten) gespeichert!" % [raw_name, get_deck_builder_total_count()])
	else:
		_set_status("❌ Deck-Fehler: %s" % str(res.get("error", "")))
	return res

func load_saved_deck_into_builder(deck_id: String) -> bool:
	if deck_service == null:
		return false
	var deck: Dictionary = deck_service.load_deck(deck_id)
	if deck.is_empty():
		return false
	_editing_deck_id = str(deck.get("id", deck_id))
	if deck_name_edit != null:
		deck_name_edit.text = str(deck.get("name", ""))
	var skin := str(deck.get("card_skin", "classic_arcade"))
	if deck_skin_opt != null:
		for i in range(deck_skin_opt.item_count):
			if str(deck_skin_opt.get_item_metadata(i)) == skin:
				deck_skin_opt.select(i)
				break
	for k in _deck_counts.keys():
		_deck_counts[k] = 0
	for item in deck.get("cards", []):
		if item is Dictionary:
			var kind := str(item.get("kind", "standard"))
			if kind == "custom":
				var cid := str(item.get("custom_card_id", ""))
				for cc in (model.get_custom_cards() if model != null else []):
					if str(cc.get("id", "")).to_lower() == cid.to_lower():
						_deck_counts[_deck_key("custom", str(cc.get("color", "wild")), cid)] = int(item.get("count", 0))
						break
			else:
				_deck_counts[_deck_key("standard", str(item.get("color", "red")), str(item.get("value", "0")))] = int(item.get("count", 0))
	_sync_deck_spins_from_counts()
	_update_deck_total_badge()
	_update_card_preview()
	_set_status("📚 Deck '%s' geladen." % str(deck.get("name", deck_id)))
	return true

func duplicate_saved_deck(deck_id: String) -> Dictionary:
	if deck_service == null:
		return { "success": false }
	var orig: Dictionary = deck_service.load_deck(deck_id)
	if orig.is_empty():
		return { "success": false, "error": "Not found" }
	var copy_dict := orig.duplicate(true)
	copy_dict["id"] = "%s_copy_%d" % [deck_id, int(Time.get_ticks_msec()) % 10000]
	copy_dict["name"] = "%s (Kopie)" % str(orig.get("name", deck_id))
	var res: Dictionary = deck_service.save_deck(copy_dict)
	if res.get("success", false):
		_refresh_saved_decks_list()
		decks_changed.emit()
	return res

func delete_saved_deck(deck_id: String) -> bool:
	if deck_service == null:
		return false
	var ok: bool = deck_service.delete_deck(deck_id)
	if ok:
		if _editing_deck_id == deck_id:
			_editing_deck_id = ""
		_refresh_saved_decks_list()
		decks_changed.emit()
	return ok

func _refresh_saved_decks_list() -> void:
	if saved_decks_list == null or deck_service == null:
		return
	for ch in saved_decks_list.get_children():
		saved_decks_list.remove_child(ch)
		ch.queue_free()
	var target_game := str(model.get_target_game()) if model != null else "uno"
	var decks: Array[Dictionary] = deck_service.list_decks(target_game)
	if decks.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Noch keine eigenen Decks für dieses Spiel gespeichert."
		empty_lbl.add_theme_font_size_override("font_size", 12)
		saved_decks_list.add_child(empty_lbl)
		return
	for d in decks:
		var did := str(d.get("id", ""))
		var cnt := 0
		for c in d.get("cards", []):
			if c is Dictionary:
				cnt += int(c.get("count", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl := Label.new()
		lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		lbl.text = "%s (%d K. • %s)" % [str(d.get("name", did)), cnt, str(d.get("card_skin", "classic_arcade"))]
		row.add_child(lbl)
		var load_b := Button.new()
		load_b.text = "Laden"
		load_b.pressed.connect(func(): load_saved_deck_into_builder(did))
		row.add_child(load_b)
		var dup_b := Button.new()
		dup_b.text = "Duplizieren"
		dup_b.pressed.connect(func(): duplicate_saved_deck(did))
		row.add_child(dup_b)
		var del_b := Button.new()
		del_b.text = "🗑"
		del_b.pressed.connect(func(): delete_saved_deck(did))
		row.add_child(del_b)
		saved_decks_list.add_child(row)

func _rebuild_deck_builder_ui() -> void:
	_refresh_saved_decks_list()
	if deck_cards_matrix == null:
		return
	for ch in deck_cards_matrix.get_children():
		deck_cards_matrix.remove_child(ch)
		ch.queue_free()
	_deck_spin_map.clear()

	var target_game := str(model.get_target_game()) if model != null else "uno"
	var categories := [
		["numbers", "Zahlen (0–9)"],
		["actions", "Aktionen (Aussetzen, Retour, +2)"],
		["wilds", "Farbwahl & +4"],
		["no_mercy", "Gnadenlos-Erweiterung"],
		["flip", "Flip!-Erweiterung"]
	]
	var catalog: Array[Dictionary] = UnoRulesScript.get_standard_card_catalog(true)
	for cat_pair in categories:
		var cat_id: String = cat_pair[0]
		var cat_title: String = cat_pair[1]
		var hdr := Label.new()
		hdr.text = cat_title
		hdr.add_theme_font_size_override("font_size", 13)
		deck_cards_matrix.add_child(hdr)
		for entry in catalog:
			if str(entry.get("category", "")) != cat_id:
				continue
			var col := str(entry.get("color", "red"))
			var val := str(entry.get("value", "0"))
			var key := _deck_key("standard", col, val)
			if not _deck_counts.has(key):
				_deck_counts[key] = 0
			_add_deck_matrix_row(key, "%s • %s" % [col.capitalize(), val], { "id": key, "color": col, "value": val })

	var custom_hdr := Label.new()
	custom_hdr.text = "Eigene Custom-Karten (%s)" % target_game
	custom_hdr.add_theme_font_size_override("font_size", 13)
	deck_cards_matrix.add_child(custom_hdr)
	if model != null:
		for cc in model.get_custom_cards():
			var cc_game := str(cc.get("target_game", target_game)).to_lower()
			if cc_game != target_game and cc_game != "*":
				continue
			var cc_id := str(cc.get("id", ""))
			var cc_col := str(cc.get("color", "wild"))
			var key := _deck_key("custom", cc_col, cc_id)
			if not _deck_counts.has(key):
				_deck_counts[key] = 0
			var acts: Array = cc.get("actions", []) if cc.get("actions") is Array else []
			_add_deck_matrix_row(key, "%s (%s)" % [str(cc.get("name", cc_id)), cc_col], {
				"id": cc_id, "name": str(cc.get("name", cc_id)),
				"color": cc_col, "value": _preview_value_for_actions(acts), "actions": acts
			})
	_update_deck_total_badge()

func _add_deck_matrix_row(key: String, label_text: String, preview_card: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var btn := Button.new()
	btn.flat = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	btn.text = label_text
	btn.pressed.connect(func():
		_deck_preview_sample = preview_card
		_update_card_preview()
	)
	row.add_child(btn)

	var minus_b := Button.new()
	minus_b.text = "-"
	minus_b.custom_minimum_size = Vector2(28, 28)
	row.add_child(minus_b)

	var spin := SpinBox.new()
	spin.min_value = 0.0
	spin.max_value = 20.0
	spin.step = 1.0
	spin.value = float(int(_deck_counts.get(key, 0)))
	spin.custom_minimum_size = Vector2(74, 28)
	spin.value_changed.connect(func(v: float):
		_deck_counts[key] = clampi(int(v), 0, 20)
		_deck_preview_sample = preview_card
		_update_deck_total_badge()
		_update_card_preview()
	)
	row.add_child(spin)
	_deck_spin_map[key] = spin

	var plus_b := Button.new()
	plus_b.text = "+"
	plus_b.custom_minimum_size = Vector2(28, 28)
	row.add_child(plus_b)

	minus_b.pressed.connect(func(): spin.value = maxf(0.0, spin.value - 1.0))
	plus_b.pressed.connect(func(): spin.value = minf(20.0, spin.value + 1.0))
	deck_cards_matrix.add_child(row)

func _sync_model_from_ui() -> void:
	if model == null:
		return
	if id_input != null and not id_input.text.is_empty():
		model.set_pack_id(id_input.text)
	var n := name_input.text if name_input != null else ""
	var a := author_input.text if author_input != null else ""
	var v := version_input.text if version_input != null else ""
	var d := desc_input.text if desc_input != null else ""
	model.set_metadata(n, a, v, d)

func _set_status(msg: String) -> void:
	if status_label != null:
		status_label.text = msg
