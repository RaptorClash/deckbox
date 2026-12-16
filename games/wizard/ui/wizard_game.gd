# wizard_game.gd
# Full-Screen 3D/Hybrid/2.5D Interactive Table Controller for Zauber-Stiche (Wizard, 3-6 Players)
extends Control

signal back_requested
signal match_state_changed(pub_state: Dictionary)
signal match_event_occurred(event_data: Dictionary)

const WizardCartridgeScript = preload("res://games/wizard/wizard_cartridge.gd")
const PassAndPlayScript = preload("res://core/qol/pass_and_play.gd")
const AccessibilitySymbolsScript = preload("res://core/qol/accessibility_symbols.gd")
const StatsServiceScript = preload("res://core/stats/stats_service.gd")
const CardTextureGenScript = preload("res://core/visuals/card_texture_generator.gd")
const UIThemeScript = preload("res://core/visuals/deckbox_ui_theme.gd")
const CardFlightAnimatorScript = preload("res://core/visuals/card_flight_animator.gd")
const SoundEffectsPlayerScript = preload("res://core/audio/sound_effects_player.gd")
const QRCodeScript = preload("res://core/network/qr_code.gd")
const I18nServiceScript = preload("res://core/i18n/i18n_service.gd")
const KeybindServiceScript = preload("res://core/input/keybind_service.gd")
const ProfileServiceScript = preload("res://core/profile/profile_service.gd")
const RulesBookDialogScript = preload("res://scenes/components/rules_book_dialog.gd")
const TurnFuseBorderScript = preload("res://games/uno/ui/turn_fuse_border.gd")
const TablePlacementPolicyScript = preload("res://core/visuals/table_placement_policy.gd")
const CardMeshScene = preload("res://assets/3d/card_rounded.glb")

const TABLE_SCENES: Dictionary = {
	"arcade_ps5": "res://scenes/tables/arcade_ps5.tscn",
	"cozy_wood": "res://scenes/tables/cozy_wood.tscn",
	"clean_25d": "res://scenes/tables/clean_25d.tscn"
}

const SUIT_COLORS: Dictionary = {
	"red": Color(0.90, 0.16, 0.16),
	"blue": Color(0.12, 0.44, 0.94),
	"green": Color(0.14, 0.70, 0.30),
	"yellow": Color(0.94, 0.74, 0.08),
	"wild": Color(0.55, 0.35, 0.92),
	"": Color(0.45, 0.52, 0.65)
}

const VALID_VIEW_MODES: Array[String] = ["full_3d", "hybrid_25d", "clean_25d", "table_role"]
const IN_GAME_VIEW_MODES: Array[String] = ["full_3d", "hybrid_25d", "clean_25d"]
const VIEW_MODE_LABELS: Dictionary = {
	"full_3d": "Full 3D",
	"hybrid_25d": "Hybrid 2.5D",
	"clean_25d": "Clean 2.5D",
	"table_role": "TV-Tisch"
}

var cartridge: RefCounted = null
var pass_and_play_ctrl: RefCounted = null
var stats_svc: RefCounted = null
var animator: Node = null
var sfx_player: Node = null

var current_player_id: String = "p0"
var match_mode: String = "solo"
var active_theme_id: String = "arcade_ps5"
var active_quality_preset: String = "high"
var active_view_mode: String = "full_3d"
var active_card_skin: String = "classic_arcade"
var active_bot_speed: String = "normal"
var active_bot_difficulty: String = "normal"
var active_location_id: String = "cozy_house"
var active_jukebox_mode: String = "auto"
var active_ui_style: String = "warm_slate"
var active_trick_layout: String = TablePlacementPolicyScript.MODE_TRICK_SLOTS
var colorblind_mode: bool = true
var swipe_throw_enabled: bool = true

var _rules_dialog: Control = null
var _scoreboard_overlay: ColorRect = null
var _scoreboard_card: PanelContainer = null
var _scoreboard_title_lbl: Label = null
var _scoreboard_scroll: ScrollContainer = null
var _scoreboard_grid: GridContainer = null
var _local_human_ids: Array[String] = []
var _last_revealed_human_id: String = ""
var _keybind_svc: RefCounted = null
var _keyboard_selected_idx: int = -1
var _explicit_match_started: bool = false

var turn_hint_panel: PanelContainer = null
var turn_hint_label: Label = null
var turn_timer_panel: PanelContainer = null
var turn_timer_label: Label = null
var turn_timer_bar: ProgressBar = null
var turn_time_limit_sec: float = 0.0
var _turn_time_left: float = 0.0
var _turn_timer_sig: String = ""
var _turn_timer_sync_accum: float = 0.0
var _turn_pill_fuse: Control = null
var _active_roster_fuse: Control = null
var _active_badge_fuse: Control = null
var _quick_timer_option: OptionButton = null

var active_table_3d: Node3D = null
var direction_ring_3d: Node3D = null
var draw_pile_3d_root: Node3D = null
var trump_card_3d_root: Node3D = null
var trick_cards_3d_root: Node3D = null
var trick_piles_3d_root: Node3D = null
var opponent_hands_3d_root: Node3D = null
var player_hand_3d_root: Node3D = null
var seat_turn_beacon_3d: OmniLight3D = null
var seat_turn_halo_3d: MeshInstance3D = null
var _ring_mesh_instance: MeshInstance3D = null

var _player_3d_cards: Array[Dictionary] = []
var _hovered_3d_index: int = -1
var _last_handled_event: InputEvent = null
var _drag_3d_idx: int = -1
var _drag_3d_start_pos: Vector2 = Vector2.ZERO
var _drag_3d_cur_pos: Vector2 = Vector2.ZERO
var _drag_3d_start_ms: int = 0
var _drag_3d_active: bool = false
var _drag_25d_suppress_click: bool = false

var _match_start_unix: int = 0
var _match_recorded: bool = false
var _last_options: Dictionary = {}
var _match_gen_id: int = 0
var _bot_sequence_running: bool = false
var _bot_turn_timer: Timer = null
var _trick_resolve_timer: Timer = null
var _rng_visual: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var table_viewport: SubViewport = $TableViewportContainer/SubViewport
@onready var hud_layer: Control = $HudLayer
@onready var host_roster_panel: PanelContainer = $HudLayer/HostRosterPanel
@onready var host_roster_flow: HFlowContainer = $HudLayer/HostRosterPanel/HostRosterFlow
@onready var opponent_badges_root: Control = $HudLayer/OpponentsOverlay
@onready var trick_winner_tag_layer: Control = $HudLayer/TrickWinnerTagLayer
@onready var hand_fan_root: Control = $HudLayer/HandFanRoot
@onready var hand_cards_layer: Control = $HudLayer/HandFanRoot/HandCardsLayer
@onready var turn_label: Label = $HudLayer/TopLeftBar/TurnPill/TurnLabel
@onready var color_dot: ColorRect = $HudLayer/TopLeftBar/StatusPill/StatusBox/ColorDot
@onready var active_color_label: Label = $HudLayer/TopLeftBar/StatusPill/StatusBox/ActiveColorLabel
@onready var scoreboard_btn: Button = $HudLayer/TopRightControls/ScoreboardBtn
@onready var layout_toggle_btn: Button = $HudLayer/TopRightControls/LayoutToggleBtn
@onready var rules_btn: Button = $HudLayer/TopRightControls/RulesBtn
@onready var view_mode_quick_btn: Button = $HudLayer/TopRightControls/ViewModeQuickBtn
@onready var quick_drawer: PanelContainer = $HudLayer/QuickSettingsDrawer
@onready var view_mode_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/ViewModeRow/ViewModeOption
@onready var trick_layout_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/TrickLayoutRow/TrickLayoutOption
@onready var skin_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/SkinRow/SkinOption
@onready var theme_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/ThemeRow/ThemeOption
@onready var speed_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/SpeedRow/SpeedOption
@onready var quality_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/QualityRow/QualityOption
@onready var colorblind_btn: CheckButton = $HudLayer/QuickSettingsDrawer/DrawerBox/ColorblindBtn
@onready var bottom_right_actions: VBoxContainer = $HudLayer/BottomRightActions
@onready var table_qr_badge: PanelContainer = $HudLayer/TableQrBadge
@onready var table_qr_rect: TextureRect = $HudLayer/TableQrBadge/QrBox/QrRect
@onready var table_qr_pin: Label = $HudLayer/TableQrBadge/QrBox/QrPinLabel
@onready var emote_toast: PanelContainer = $HudLayer/EmoteToast
@onready var emote_banner: Label = $HudLayer/EmoteToast/EmoteBanner
@onready var bidding_panel: PanelContainer = $HudLayer/BiddingPanel
@onready var bid_title_lbl: Label = $HudLayer/BiddingPanel/BidBox/BidTitle
@onready var bid_buttons_flow: HFlowContainer = $HudLayer/BiddingPanel/BidBox/BidButtonsFlow
@onready var bid_hint_lbl: Label = $HudLayer/BiddingPanel/BidBox/BidHintLabel
@onready var trump_picker_panel: PanelContainer = $HudLayer/TrumpPickerPanel
@onready var trump_title_lbl: Label = $HudLayer/TrumpPickerPanel/TrumpBox/TrumpTitle
@onready var trump_buttons_flow: HFlowContainer = $HudLayer/TrumpPickerPanel/TrumpBox/TrumpButtonsFlow
@onready var next_trick_panel: PanelContainer = $HudLayer/NextTrickPanel
@onready var trick_winner_lbl: Label = $HudLayer/NextTrickPanel/NextTrickBox/TrickWinnerLabel
@onready var next_trick_btn: Button = $HudLayer/NextTrickPanel/NextTrickBox/NextTrickBtn
@onready var curtain_overlay: PanelContainer = $CurtainOverlay
@onready var curtain_title: Label = $CurtainOverlay/CurtainBox/CurtainTitle
@onready var round_over_overlay: PanelContainer = $RoundOverOverlay
@onready var winner_label: Label = $RoundOverOverlay/RoundBox/WinnerLabel
@onready var round_score_summary: Label = $RoundOverOverlay/RoundBox/RoundScoreSummary
@onready var next_round_btn: Button = $RoundOverOverlay/RoundBox/Actions/NextRoundBtn
@onready var open_block_btn: Button = $RoundOverOverlay/RoundBox/Actions/OpenBlockBtn
@onready var back_hub_btn: Button = $RoundOverOverlay/RoundBox/Actions/BackHubBtn
@onready var back_button: Button = $HudLayer/TopLeftBar/BackButton
@onready var settings_toggle_btn: Button = $HudLayer/TopRightControls/SettingsToggleBtn

func _ready() -> void:
	_rng_visual.seed = 2026
	pass_and_play_ctrl = PassAndPlayScript.new()
	stats_svc = StatsServiceScript.new()
	stats_svc.load_stats()

	animator = CardFlightAnimatorScript.new()
	add_child(animator)

	_keybind_svc = KeybindServiceScript.new()
	var prof_svc = ProfileServiceScript.new()
	var prof = prof_svc.load_profile()
	if prof is Dictionary:
		active_location_id = str(prof.get("location_id", active_location_id))
		active_jukebox_mode = str(prof.get("jukebox_mode", active_jukebox_mode))
		active_ui_style = UIThemeScript.normalize_style_id(str(prof.get("ui_style", active_ui_style)))
		if prof.get("keybinds", null) is Dictionary:
			_keybind_svc.load_from_dict(prof["keybinds"])

	theme = UIThemeScript.create_theme(active_ui_style)
	_apply_hud_accent_styles()

	_rules_dialog = RulesBookDialogScript.new()
	add_child(_rules_dialog)
	_init_scoreboard_dialog()
	if rules_btn != null:
		rules_btn.pressed.connect(open_active_game_rules)

	sfx_player = SoundEffectsPlayerScript.new()
	add_child(sfx_player)
	sfx_player.play_jukebox(active_jukebox_mode, active_location_id)

	_bot_turn_timer = Timer.new()
	_bot_turn_timer.one_shot = true
	_bot_turn_timer.timeout.connect(_on_bot_turn_timer_timeout)
	add_child(_bot_turn_timer)

	_trick_resolve_timer = Timer.new()
	_trick_resolve_timer.one_shot = true
	_trick_resolve_timer.timeout.connect(_on_trick_resolve_timer_timeout)
	add_child(_trick_resolve_timer)

	_init_ux_polish_overlays()
	_init_drawer_controls()
	configure_match({ "mode": "solo", "player_count": 4, "theme": active_theme_id, "quality": active_quality_preset })
	_explicit_match_started = false
	apply_language()
	resized.connect(apply_responsive_hud)
	apply_responsive_hud()

func _apply_hud_accent_styles() -> void:
	for p in [
		$HudLayer/TopLeftBar/TurnPill,
		$HudLayer/TopLeftBar/StatusPill,
		host_roster_panel,
		quick_drawer,
		emote_toast,
		bidding_panel,
		trump_picker_panel,
		next_trick_panel,
		table_qr_badge
	]:
		if p != null:
			p.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(UIThemeScript.COL_GLASS_SURFACE, Color(0.45, 0.65, 1.0, 0.35), 14, 10))
	if round_over_overlay != null:
		round_over_overlay.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.04, 0.06, 0.11, 0.94), UIThemeScript.COL_BORDER_GOLD, 0, 24))
	if bidding_panel != null:
		bidding_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.06, 0.09, 0.16, 0.94), UIThemeScript.COL_BORDER_GOLD, 16, 14))
	if trump_picker_panel != null:
		trump_picker_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.06, 0.09, 0.17, 0.96), UIThemeScript.COL_BORDER_GOLD, 18, 16))
	if next_trick_panel != null:
		next_trick_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.06, 0.09, 0.16, 0.94), UIThemeScript.COL_BORDER_CYAN, 14, 12))
	if next_round_btn != null:
		UIThemeScript.apply_primary_button(next_round_btn, active_ui_style)
	if next_trick_btn != null:
		UIThemeScript.apply_primary_button(next_trick_btn, active_ui_style)
	if open_block_btn != null:
		UIThemeScript.apply_secondary_button(open_block_btn, active_ui_style)
	if back_hub_btn != null:
		UIThemeScript.apply_secondary_button(back_hub_btn, active_ui_style)
	if curtain_overlay != null:
		curtain_overlay.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.03, 0.04, 0.08, 0.98), UIThemeScript.COL_BORDER_CYAN, 0, 24))

func _init_ux_polish_overlays() -> void:
	if hud_layer == null:
		return
	if turn_hint_panel == null:
		turn_hint_panel = PanelContainer.new()
		turn_hint_panel.name = "TurnHintPanel"
		turn_hint_panel.visible = false
		turn_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		turn_hint_panel.z_index = 25
		turn_hint_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.08, 0.11, 0.17, 0.90), Color(1.0, 0.72, 0.25, 0.85), 999, 10))
		turn_hint_label = Label.new()
		turn_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		turn_hint_label.add_theme_font_size_override("font_size", 14)
		turn_hint_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55, 1.0))
		turn_hint_panel.add_child(turn_hint_label)
		hud_layer.add_child(turn_hint_panel)

	if turn_timer_panel == null:
		turn_timer_panel = PanelContainer.new()
		turn_timer_panel.name = "TurnTimerPanel"
		turn_timer_panel.visible = false
		turn_timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		turn_timer_panel.z_index = 30
		turn_timer_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.06, 0.09, 0.15, 0.90), Color(0.35, 0.72, 1.0, 0.75), 999, 8))
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 3)
		turn_timer_label = Label.new()
		turn_timer_label.text = "⏱ 30s"
		turn_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		turn_timer_label.add_theme_font_size_override("font_size", 13)
		tv.add_child(turn_timer_label)
		turn_timer_bar = ProgressBar.new()
		turn_timer_bar.show_percentage = false
		turn_timer_bar.min_value = 0.0
		turn_timer_bar.max_value = 100.0
		turn_timer_bar.value = 100.0
		turn_timer_bar.custom_minimum_size = Vector2(140.0, 5.0)
		tv.add_child(turn_timer_bar)
		turn_timer_panel.add_child(tv)
		hud_layer.add_child(turn_timer_panel)

func _init_drawer_controls() -> void:
	if view_mode_option != null and view_mode_option.item_count == 0:
		for vm in VALID_VIEW_MODES:
			view_mode_option.add_item(VIEW_MODE_LABELS.get(vm, vm))
			view_mode_option.set_item_metadata(view_mode_option.item_count - 1, vm)

	if trick_layout_option != null and trick_layout_option.item_count == 0:
		trick_layout_option.add_item(I18nServiceScript.t("wizard.ui.layout_slots_full"))
		trick_layout_option.set_item_metadata(0, TablePlacementPolicyScript.MODE_TRICK_SLOTS)
		trick_layout_option.add_item(I18nServiceScript.t("wizard.ui.layout_row_full"))
		trick_layout_option.set_item_metadata(1, TablePlacementPolicyScript.MODE_TRICK_ROW)

	if skin_option != null and skin_option.item_count == 0:
		for sid in CardTextureGenScript.get_available_skin_ids("wizard"):
			skin_option.add_item(CardTextureGenScript.get_skin_display_name(sid))
			skin_option.set_item_metadata(skin_option.item_count - 1, sid)

	if theme_option != null and theme_option.item_count == 0:
		theme_option.add_item("Arcade Neon")
		theme_option.set_item_metadata(0, "arcade_ps5")
		theme_option.add_item("Cozy Wood")
		theme_option.set_item_metadata(1, "cozy_wood")
		theme_option.add_item("Clean 2.5D")
		theme_option.set_item_metadata(2, "clean_25d")

	if speed_option != null and speed_option.item_count == 0:
		speed_option.add_item(I18nServiceScript.t("wizard.ui.speed_normal"))
		speed_option.set_item_metadata(0, "normal")
		speed_option.add_item(I18nServiceScript.t("wizard.ui.speed_fast"))
		speed_option.set_item_metadata(1, "fast")
		speed_option.add_item(I18nServiceScript.t("wizard.ui.speed_instant"))
		speed_option.set_item_metadata(2, "instant")

	if quality_option != null and quality_option.item_count == 0:
		quality_option.add_item(I18nServiceScript.t("wizard.ui.quality_high"))
		quality_option.set_item_metadata(0, "high")
		quality_option.add_item(I18nServiceScript.t("wizard.ui.quality_medium"))
		quality_option.set_item_metadata(1, "medium")
		quality_option.add_item(I18nServiceScript.t("wizard.ui.quality_low"))
		quality_option.set_item_metadata(2, "low")

	if colorblind_btn != null:
		colorblind_btn.button_pressed = colorblind_mode

func apply_language() -> void:
	if back_button != null:
		back_button.text = I18nServiceScript.t("hud.hub_btn")
	if scoreboard_btn != null:
		scoreboard_btn.text = I18nServiceScript.t("wizard.ui.block_btn")
	if layout_toggle_btn != null:
		layout_toggle_btn.text = I18nServiceScript.t("wizard.ui.layout_row") if active_trick_layout == TablePlacementPolicyScript.MODE_TRICK_ROW else I18nServiceScript.t("wizard.ui.layout_slots")
	if rules_btn != null:
		rules_btn.text = I18nServiceScript.t("ui.rules.btn")
	if settings_toggle_btn != null:
		settings_toggle_btn.text = I18nServiceScript.t("hud.options_btn")
	if bid_title_lbl != null:
		bid_title_lbl.text = I18nServiceScript.t("wizard.ui.bid_prompt")
	if trump_title_lbl != null:
		trump_title_lbl.text = I18nServiceScript.t("wizard.ui.trump_prompt")
	if next_trick_btn != null:
		next_trick_btn.text = I18nServiceScript.t("wizard.ui.next_trick_btn")
	if open_block_btn != null:
		open_block_btn.text = I18nServiceScript.t("wizard.ui.block_title")
	if back_hub_btn != null:
		back_hub_btn.text = I18nServiceScript.t("hud.back_hub")
	if _scoreboard_title_lbl != null:
		_scoreboard_title_lbl.text = I18nServiceScript.t("wizard.ui.block_title")
	if trick_layout_option != null and trick_layout_option.item_count >= 2:
		trick_layout_option.set_item_text(0, I18nServiceScript.t("wizard.ui.layout_slots_full"))
		trick_layout_option.set_item_text(1, I18nServiceScript.t("wizard.ui.layout_row_full"))
	if skin_option != null:
		for i in range(skin_option.item_count):
			var sid := str(skin_option.get_item_metadata(i))
			skin_option.set_item_text(i, CardTextureGenScript.get_skin_display_name(sid))
	if speed_option != null and speed_option.item_count >= 3:
		speed_option.set_item_text(0, I18nServiceScript.t("wizard.ui.speed_normal"))
		speed_option.set_item_text(1, I18nServiceScript.t("wizard.ui.speed_fast"))
		speed_option.set_item_text(2, I18nServiceScript.t("wizard.ui.speed_instant"))
	if quality_option != null and quality_option.item_count >= 3:
		quality_option.set_item_text(0, I18nServiceScript.t("wizard.ui.quality_high"))
		quality_option.set_item_text(1, I18nServiceScript.t("wizard.ui.quality_medium"))
		quality_option.set_item_text(2, I18nServiceScript.t("wizard.ui.quality_low"))
	if colorblind_btn != null:
		colorblind_btn.text = I18nServiceScript.t("settings.colorblind")
	if cartridge != null:
		refresh_display()

func apply_responsive_hud(target_size: Vector2 = Vector2.ZERO) -> void:
	var vp := target_size if (target_size.x > 0.0 and target_size.y > 0.0) else size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var is_compact := vp.x < 1080.0

	var top_right := get_node_or_null("HudLayer/TopRightControls") as Control
	var top_left := get_node_or_null("HudLayer/TopLeftBar") as Control
	var right_w := 450.0 if is_compact else 560.0
	if top_right != null:
		top_right.offset_left = -(right_w + 16.0)
		top_right.offset_right = -16.0
	if top_left != null:
		top_left.offset_right = maxf(200.0, vp.x - right_w - 28.0)
	if host_roster_panel != null:
		host_roster_panel.offset_left = 16.0
		host_roster_panel.offset_right = 16.0 + minf(vp.x - 32.0, maxf(280.0, vp.x - right_w - 28.0))
	if hand_fan_root != null:
		var br_w := 210.0 if (bottom_right_actions != null and bottom_right_actions.visible) else 0.0
		hand_fan_root.offset_right = -br_w

	if turn_hint_panel != null:
		var hint_w := minf(420.0, vp.x - 40.0)
		turn_hint_panel.anchor_left = 0.5
		turn_hint_panel.anchor_right = 0.5
		turn_hint_panel.anchor_top = 1.0
		turn_hint_panel.anchor_bottom = 1.0
		turn_hint_panel.offset_left = -hint_w * 0.5
		turn_hint_panel.offset_right = hint_w * 0.5
		turn_hint_panel.offset_top = -238.0
		turn_hint_panel.offset_bottom = -200.0

	if turn_timer_panel != null:
		turn_timer_panel.anchor_left = 0.5
		turn_timer_panel.anchor_right = 0.5
		turn_timer_panel.anchor_top = 0.0
		turn_timer_panel.anchor_bottom = 0.0
		turn_timer_panel.offset_left = -92.0
		turn_timer_panel.offset_right = 92.0
		turn_timer_panel.offset_top = 64.0
		turn_timer_panel.offset_bottom = 106.0

	if _scoreboard_card != null and _scoreboard_scroll != null:
		var sb_w := clampf(vp.x - 64.0, 420.0, 860.0)
		var sb_h := clampf(vp.y - 84.0, 320.0, 560.0)
		_scoreboard_card.custom_minimum_size = Vector2(sb_w, sb_h)
		_scoreboard_scroll.custom_minimum_size = Vector2(sb_w - 40.0, sb_h - 84.0)

	if bidding_panel != null:
		var bid_w := minf(600.0, vp.x - 36.0)
		bidding_panel.offset_left = -bid_w * 0.5
		bidding_panel.offset_right = bid_w * 0.5
		bidding_panel.offset_top = -328.0
		bidding_panel.offset_bottom = -216.0

	if next_trick_panel != null:
		var nt_w := minf(480.0, vp.x - 36.0)
		next_trick_panel.offset_left = -nt_w * 0.5
		next_trick_panel.offset_right = nt_w * 0.5
		next_trick_panel.offset_top = -270.0
		next_trick_panel.offset_bottom = -212.0

func configure_match(options: Dictionary = {}) -> void:
	_last_options = options.duplicate(true)
	_match_gen_id += 1
	_bot_sequence_running = false
	if _bot_turn_timer != null:
		_bot_turn_timer.stop()
	if _trick_resolve_timer != null:
		_trick_resolve_timer.stop()

	cartridge = WizardCartridgeScript.new()
	match_mode = str(options.get("mode", "solo"))
	var rules = options.get("rules", {})
	var theme_id = str(options.get("theme", active_theme_id))
	var quality = str(options.get("quality", active_quality_preset))
	var view_m = str(options.get("view_mode", active_view_mode))
	var skin_m = str(options.get("card_skin", active_card_skin))
	var speed_m = str(options.get("bot_speed", active_bot_speed))
	active_bot_difficulty = str(options.get("bot_difficulty", active_bot_difficulty))
	active_location_id = str(options.get("location_id", active_location_id))
	active_jukebox_mode = str(options.get("jukebox_mode", active_jukebox_mode))
	active_ui_style = UIThemeScript.normalize_style_id(str(options.get("ui_style", active_ui_style)))
	colorblind_mode = bool(options.get("colorblind_mode", options.get("colorblind", colorblind_mode)))

	if options.has("trick_layout"):
		active_trick_layout = str(options.get("trick_layout"))
	cartridge.set_table_layout_mode(active_trick_layout)

	var players: Array[Dictionary] = []
	var raw_roster: Variant = options.get("players_roster", options.get("players", []))
	if raw_roster is Array and not (raw_roster as Array).is_empty():
		for raw_p in raw_roster:
			if raw_p is Dictionary and players.size() < 6:
				var entry: Dictionary = raw_p.duplicate(true)
				entry["seat"] = players.size()
				players.append(entry)
		while players.size() < 3:
			var pad_idx := players.size()
			players.append({ "player_id": "p%d" % pad_idx, "seat": pad_idx, "name": "Bot %d" % pad_idx, "is_bot": true, "is_remote": false })
	elif match_mode == "pass_and_play":
		var p_count = clampi(int(options.get("human_count", options.get("player_count", 3))), 1, 6)
		var bot_c = clampi(int(options.get("bot_count", 0)), 0, 6 - p_count)
		while p_count + bot_c < 3:
			bot_c += 1
		var custom_names: Array = options.get("human_names", [])
		for i in range(p_count):
			var h_name := str(custom_names[i]).strip_edges() if i < custom_names.size() else ""
			if h_name.is_empty():
				h_name = "Spieler %d" % (i + 1)
			players.append({ "player_id": "p%d" % i, "seat": i, "name": h_name, "is_bot": false, "is_remote": false })
		for bi in range(bot_c):
			var s_idx := players.size()
			players.append({ "player_id": "p%d" % s_idx, "seat": s_idx, "name": "Bot %d" % (bi + 1), "is_bot": true, "is_remote": false })
	else:
		var total_count = clampi(int(options.get("player_count", 4)), 3, 6)
		players.append({ "player_id": "p0", "seat": 0, "name": str(options.get("player_name", "Du")), "is_bot": false, "is_remote": false })
		for i in range(1, total_count):
			players.append({ "player_id": "p%d" % i, "seat": i, "name": "Bot %d" % i, "is_bot": true, "is_remote": false })

	_local_human_ids.clear()
	for p in players:
		if not bool(p.get("is_bot", false)) and not bool(p.get("is_remote", false)):
			_local_human_ids.append(str(p.get("player_id", "")))

	var match_seed = int(options.get("seed", Time.get_unix_time_from_system()))
	cartridge.init_match("wiz_ui_%d" % match_seed, players, rules if rules is Dictionary else {}, match_seed)
	cartridge.start_round()

	current_player_id = _local_human_ids[0] if not _local_human_ids.is_empty() else str(players[0].get("player_id", "p0"))
	_last_revealed_human_id = current_player_id
	_hovered_3d_index = -1
	_keyboard_selected_idx = -1
	turn_time_limit_sec = maxf(0.0, float(options.get("turn_time_limit", rules.get("turn_time_limit", 0.0) if rules is Dictionary else 0.0)))
	_turn_time_left = turn_time_limit_sec
	_turn_timer_sig = ""
	_match_recorded = false
	_match_start_unix = int(Time.get_unix_time_from_system())

	if round_over_overlay != null:
		round_over_overlay.visible = false
	if quick_drawer != null:
		quick_drawer.visible = false
	if pass_and_play_ctrl != null:
		pass_and_play_ctrl.init_session(players, 0)
		if _local_human_ids.size() <= 1 or view_m == "table_role":
			pass_and_play_ctrl.request_reveal(str(players[0].get("player_id", "p0")))

	_update_table_qr_badge(options)
	set_bot_speed(speed_m)
	active_card_skin = CardTextureGenScript.normalize_skin(skin_m, "wizard")
	_sync_option_by_meta(skin_option, active_card_skin)
	_sync_option_by_meta(trick_layout_option, active_trick_layout)
	active_view_mode = view_m if view_m in VALID_VIEW_MODES else "full_3d"
	_explicit_match_started = false
	set_table_theme(theme_id)
	set_quality_preset(quality)
	set_view_mode(active_view_mode, true)
	_explicit_match_started = true
	apply_language()
	_check_and_schedule_bots_or_resolve()

func get_trick_layout_mode() -> String:
	return active_trick_layout

func set_trick_layout_mode(mode: String) -> void:
	active_trick_layout = TablePlacementPolicyScript.MODE_TRICK_ROW if mode == TablePlacementPolicyScript.MODE_TRICK_ROW else TablePlacementPolicyScript.MODE_TRICK_SLOTS
	if cartridge != null and cartridge.has_method("set_table_layout_mode"):
		cartridge.set_table_layout_mode(active_trick_layout)
	_sync_option_by_meta(trick_layout_option, active_trick_layout)
	apply_language()
	refresh_display()

func _on_layout_toggle_btn_pressed() -> void:
	var next_m := TablePlacementPolicyScript.MODE_TRICK_ROW if active_trick_layout == TablePlacementPolicyScript.MODE_TRICK_SLOTS else TablePlacementPolicyScript.MODE_TRICK_SLOTS
	set_trick_layout_mode(next_m)

func _on_trick_layout_option_selected(index: int) -> void:
	if trick_layout_option != null:
		set_trick_layout_mode(str(trick_layout_option.get_item_metadata(index)))

func _update_table_qr_badge(options: Dictionary) -> void:
	if table_qr_badge == null:
		return
	var join_url = str(options.get("join_url", ""))
	var pin = str(options.get("room_code", ""))
	if not join_url.is_empty() and table_qr_rect != null:
		table_qr_rect.texture = QRCodeScript.generate_texture(join_url, 4, 2)
		if table_qr_pin != null:
			table_qr_pin.text = "PIN: %s" % (pin if not pin.is_empty() else "LAN")
	elif table_qr_pin != null:
		table_qr_pin.text = "TV-Tisch"

func set_view_mode(mode: String, allow_table_role: bool = false) -> void:
	var m = mode.to_lower().strip_edges()
	if not (m in VALID_VIEW_MODES):
		m = "full_3d"
	if m == "table_role" and not allow_table_role and _explicit_match_started and active_view_mode != "table_role":
		_sync_option_by_meta(view_mode_option, active_view_mode)
		return
	active_view_mode = m
	_sync_option_by_meta(view_mode_option, active_view_mode)
	if view_mode_quick_btn != null:
		view_mode_quick_btn.text = VIEW_MODE_LABELS.get(active_view_mode, "Full 3D")
	var show_25d = (active_view_mode == "hybrid_25d" or active_view_mode == "clean_25d")
	if hand_fan_root != null:
		hand_fan_root.visible = show_25d
	if bottom_right_actions != null:
		bottom_right_actions.visible = (active_view_mode != "table_role")
	if table_qr_badge != null:
		table_qr_badge.visible = (active_view_mode == "table_role")
	if active_view_mode == "clean_25d" and active_theme_id != "clean_25d":
		set_table_theme("clean_25d")
	elif active_table_3d != null and active_table_3d.has_method("configure_for_player_count"):
		var cnt = cartridge.players.size() if cartridge != null else 4
		active_table_3d.configure_for_player_count(cnt, active_view_mode, active_view_mode == "table_role")
	refresh_display()
	apply_responsive_hud()

func set_table_theme(theme_id: String) -> void:
	if not TABLE_SCENES.has(theme_id):
		theme_id = "arcade_ps5"
	active_theme_id = theme_id
	_sync_option_by_meta(theme_option, theme_id)
	if table_viewport == null:
		return
	if active_table_3d != null:
		if active_table_3d.get_parent() == table_viewport:
			table_viewport.remove_child(active_table_3d)
		active_table_3d.queue_free()
		active_table_3d = null
		direction_ring_3d = null
		draw_pile_3d_root = null
		trump_card_3d_root = null
		trick_cards_3d_root = null
		opponent_hands_3d_root = null
		player_hand_3d_root = null
		seat_turn_beacon_3d = null
		seat_turn_halo_3d = null
		_ring_mesh_instance = null
		_player_3d_cards.clear()

	var scene_path = TABLE_SCENES[theme_id]
	if ResourceLoader.exists(scene_path):
		var packed = load(scene_path)
		if packed is PackedScene:
			var inst = packed.instantiate()
			if inst is Node3D:
				active_table_3d = inst
				table_viewport.add_child(active_table_3d)
				if active_table_3d.has_method("apply_location_environment"):
					active_table_3d.apply_location_environment(active_location_id)
				if active_table_3d.has_method("apply_quality_preset"):
					active_table_3d.apply_quality_preset(active_quality_preset)
				if active_table_3d.has_method("configure_for_player_count"):
					var cnt = cartridge.players.size() if cartridge != null else 4
					active_table_3d.configure_for_player_count(cnt, active_view_mode, active_view_mode == "table_role")
				_setup_3d_table_elements()
				if cartridge != null:
					refresh_display()

func set_quality_preset(preset: String) -> void:
	var p := preset.to_lower().strip_edges()
	if not (p in ["low", "medium", "high"]):
		p = "high"
	active_quality_preset = p
	_sync_option_by_meta(quality_option, active_quality_preset)
	if active_table_3d != null and active_table_3d.has_method("apply_quality_preset"):
		active_table_3d.apply_quality_preset(active_quality_preset)

func set_card_skin(skin_id: String) -> void:
	active_card_skin = CardTextureGenScript.normalize_skin(skin_id, "wizard")
	_sync_option_by_meta(skin_option, active_card_skin)
	refresh_display()

func set_bot_speed(speed_id: String) -> void:
	var s = speed_id.to_lower().strip_edges()
	if not (s in ["normal", "fast", "instant"]):
		s = "normal"
	active_bot_speed = s
	_sync_option_by_meta(speed_option, s)
	if animator != null:
		animator.set_speed_mode(s)

func _sync_option_by_meta(opt: OptionButton, meta_val: String) -> void:
	if opt == null:
		return
	for i in range(opt.item_count):
		if str(opt.get_item_metadata(i)) == meta_val:
			opt.select(i)
			return

func _get_active_table_scale_xz() -> Vector2:
	if active_table_3d != null and active_table_3d.has_method("get_table_scale_xz"):
		return active_table_3d.get_table_scale_xz()
	return Vector2.ONE

func _setup_3d_table_elements() -> void:
	if active_table_3d == null or CardMeshScene == null:
		return
	var draw_pos = active_table_3d.get_draw_pile_position() if active_table_3d.has_method("get_draw_pile_position") else Vector3(-0.34, 0.755, 0.0)
	var center_y: float = draw_pos.y
	var scale_xz := _get_active_table_scale_xz()
	var left_x := -0.46 * clampf(scale_xz.x, 1.0, 1.35)

	direction_ring_3d = Node3D.new()
	direction_ring_3d.position = Vector3(0.0, center_y + 0.001, -0.025)
	active_table_3d.add_child(direction_ring_3d)
	_ring_mesh_instance = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.395
	torus.outer_radius = 0.412
	torus.rings = 48
	torus.ring_segments = 8
	_ring_mesh_instance.mesh = torus
	_ring_mesh_instance.scale = Vector3(clampf(scale_xz.x, 1.0, 1.35), 0.18, 1.0)
	direction_ring_3d.add_child(_ring_mesh_instance)

	draw_pile_3d_root = Node3D.new()
	draw_pile_3d_root.position = Vector3(left_x, center_y, -0.09)
	active_table_3d.add_child(draw_pile_3d_root)
	for i in range(8):
		var stack_card = CardMeshScene.instantiate()
		if stack_card != null:
			stack_card.position = Vector3(0.0, 0.004 + float(i) * 0.0028, 0.0)
			stack_card.rotation_degrees = Vector3(0.0, float((i % 3) - 1) * 1.4, 180.0)
			stack_card.scale = Vector3.ONE * 1.95
			CardTextureGenScript.apply_card_materials_to_mesh(stack_card, { "masked": true }, active_card_skin, colorblind_mode, false)
			draw_pile_3d_root.add_child(stack_card)

	trump_card_3d_root = Node3D.new()
	trump_card_3d_root.position = Vector3(left_x, center_y, 0.09)
	active_table_3d.add_child(trump_card_3d_root)

	trick_cards_3d_root = Node3D.new()
	trick_cards_3d_root.name = "TrickCards3DRoot"
	trick_cards_3d_root.position = Vector3(0.0, center_y, -0.025)
	active_table_3d.add_child(trick_cards_3d_root)

	trick_piles_3d_root = Node3D.new()
	trick_piles_3d_root.name = "TrickPiles3DRoot"
	active_table_3d.add_child(trick_piles_3d_root)

	opponent_hands_3d_root = Node3D.new()
	active_table_3d.add_child(opponent_hands_3d_root)

	player_hand_3d_root = Node3D.new()
	active_table_3d.add_child(player_hand_3d_root)

	seat_turn_beacon_3d = OmniLight3D.new()
	seat_turn_beacon_3d.light_energy = 1.4
	seat_turn_beacon_3d.omni_range = 1.15
	seat_turn_beacon_3d.position = Vector3(0.0, 1.05, 0.52)
	active_table_3d.add_child(seat_turn_beacon_3d)

	seat_turn_halo_3d = MeshInstance3D.new()
	var halo := TorusMesh.new()
	halo.inner_radius = 0.058
	halo.outer_radius = 0.072
	halo.rings = 24
	halo.ring_segments = 10
	seat_turn_halo_3d.mesh = halo
	active_table_3d.add_child(seat_turn_halo_3d)

func _get_seat_3d_anchor(seat_index: int, total_players: int = 4, local_seat: int = 0) -> Vector3:
	if active_table_3d != null and active_table_3d.has_method("get_seat_position"):
		var pos = active_table_3d.get_seat_position(seat_index, total_players, local_seat)
		if pos != Vector3.ZERO:
			return pos
	var rel = posmod(seat_index - local_seat, maxi(3, total_players))
	var ang = PI * 0.5 + float(rel) * TAU / float(maxi(3, total_players))
	return Vector3(cos(ang) * 0.78, 0.755, sin(ang) * 0.47)

func _get_trick_pile_3d_anchor(seat_index: int, total_players: int = 4, local_seat: int = 0) -> Vector3:
	var seat_pos := _get_seat_3d_anchor(seat_index, total_players, local_seat)
	if active_view_mode != "table_role" and seat_index == local_seat:
		return Vector3(0.32, seat_pos.y + 0.002, 0.34)
	var to_center := Vector3(-seat_pos.x, 0.0, -seat_pos.z)
	var dir_c := to_center.normalized() if not to_center.is_zero_approx() else Vector3(0.0, 0.0, -1.0)
	var tangent := Vector3(-dir_c.z, 0.0, dir_c.x)
	return seat_pos + dir_c * 0.11 + tangent * 0.17

func _rebuild_trick_piles_3d(pub_state: Dictionary, total_players: int, my_seat: int) -> void:
	if trick_piles_3d_root == null or CardMeshScene == null:
		return
	for ch in trick_piles_3d_root.get_children():
		trick_piles_3d_root.remove_child(ch)
		ch.queue_free()
	for p in pub_state.get("players", []):
		var won := int(p.get("tricks_won", 0))
		if won <= 0:
			continue
		var s_idx := int(p.get("seat", 0))
		var pile_pos := _get_trick_pile_3d_anchor(s_idx, total_players, my_seat)
		var pile_holder := Node3D.new()
		pile_holder.name = "TrickPileSeat_%d" % s_idx
		pile_holder.position = pile_pos
		var look_dir := Vector3(0.0, pile_pos.y, 0.0) - pile_pos
		if not look_dir.is_zero_approx():
			pile_holder.transform.basis = Basis.looking_at(look_dir.normalized(), Vector3.UP)
		trick_piles_3d_root.add_child(pile_holder)

		var packet_count := mini(won, 12)
		for t_idx in range(packet_count):
			var pkt := CardMeshScene.instantiate()
			if pkt == null:
				continue
			var x_off := float((t_idx % 3) - 1) * 0.005
			var z_off := float(t_idx / 3) * 0.004
			pkt.position = Vector3(x_off, 0.004 + float(t_idx) * 0.0055, z_off)
			pkt.rotation_degrees = Vector3(0.0, 18.0 if (t_idx % 2 == 0) else -18.0, 180.0)
			pkt.scale = Vector3.ONE * 1.48
			CardTextureGenScript.apply_card_materials_to_mesh(pkt, { "masked": true }, active_card_skin, colorblind_mode, false)
			pile_holder.add_child(pkt)

func _compute_trick_card_local_pos(entry: Dictionary, play_idx: int, total_players: int, my_seat: int) -> Vector3:
	var card_d: Dictionary = entry.get("card", {})
	var pl: Dictionary = card_d.get("placement", {}) if card_d.get("placement") is Dictionary else {}
	var is_winning := bool(entry.get("is_winning", false))
	var y_lift := 0.028 if is_winning else 0.008
	var scale_xz := _get_active_table_scale_xz()
	var width_factor := clampf(scale_xz.x, 1.0, 1.35)

	if active_trick_layout == TablePlacementPolicyScript.MODE_TRICK_ROW:
		var spacing := (0.145 if total_players <= 5 else 0.120) * clampf(scale_xz.x, 1.0, 1.25)
		var base_x := (float(play_idx) - float(total_players - 1) * 0.5) * spacing
		var jz := clampf(float(pl.get("z", 0.0)), -0.02, 0.02)
		return Vector3(base_x, y_lift, jz)

	# Default in Godot app: wider oval seat-circle slots rotated relative to local player's seat (bottom)
	var seat_idx := int(entry.get("seat", play_idx))
	var rel := posmod(seat_idx - my_seat, maxi(3, total_players))
	var ang := PI * 0.5 + float(rel) * TAU / float(maxi(3, total_players))
	var rx := 0.215 * width_factor
	var rz := 0.145
	return Vector3(cos(ang) * rx, y_lift, sin(ang) * rz)

func _sync_3d_table_state(pub_state: Dictionary, my_view: Dictionary) -> void:
	if active_table_3d == null or CardMeshScene == null:
		return

	var total_players := maxi(3, pub_state.get("players", []).size())
	var my_seat := int(my_view.get("my_seat", 0))
	if active_view_mode == "table_role":
		my_seat = 0

	var trump_suit := str(pub_state.get("trump_suit", ""))
	var tint: Color = SUIT_COLORS.get(trump_suit, SUIT_COLORS[""])
	if _ring_mesh_instance != null:
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = tint
		ring_mat.emission_enabled = true
		ring_mat.emission = tint
		ring_mat.emission_energy_multiplier = 1.6
		_ring_mesh_instance.material_override = ring_mat

	# Draw pile visibility
	if draw_pile_3d_root != null:
		var dc := int(pub_state.get("draw_pile_count", 0))
		var vis_layers := clampi(int(ceil(float(dc) / 8.0)), 1 if dc > 0 else 0, draw_pile_3d_root.get_child_count())
		for i in range(draw_pile_3d_root.get_child_count()):
			var ch := draw_pile_3d_root.get_child(i) as Node3D
			if ch != null:
				ch.visible = (i < vis_layers)
				if ch.visible:
					CardTextureGenScript.apply_card_materials_to_mesh(ch, { "masked": true }, active_card_skin, colorblind_mode, false)

	# Keep left-side piles aligned if table scaled dynamically
	var scale_xz := _get_active_table_scale_xz()
	var left_x := -0.46 * clampf(scale_xz.x, 1.0, 1.35)
	if draw_pile_3d_root != null:
		draw_pile_3d_root.position.x = left_x
	if trump_card_3d_root != null:
		trump_card_3d_root.position.x = left_x
	if _ring_mesh_instance != null:
		_ring_mesh_instance.scale = Vector3(clampf(scale_xz.x, 1.0, 1.35), 0.18, 1.0)

	# Flipped Trump card next to draw pile (larger & slightly tilted toward viewer)
	if trump_card_3d_root != null:
		for ch in trump_card_3d_root.get_children():
			trump_card_3d_root.remove_child(ch)
			ch.queue_free()
		var t_card: Dictionary = pub_state.get("trump_card", {})
		if not t_card.is_empty():
			var tc := CardMeshScene.instantiate()
			if tc != null:
				tc.position = Vector3(0.0, 0.012, 0.0)
				var trump_tilt := 14.0 if active_view_mode != "table_role" else 0.0
				tc.rotation_degrees = Vector3(trump_tilt, 6.0, 0.0)
				tc.scale = Vector3.ONE * 2.35
				CardTextureGenScript.apply_card_materials_to_mesh(tc, t_card, active_card_skin, colorblind_mode, true)
				trump_card_3d_root.add_child(tc)

	# Current Trick Cards (side-by-side in trick_slots or trick_row + golden highlight + player tags)
	if trick_winner_tag_layer != null:
		for ch in trick_winner_tag_layer.get_children():
			trick_winner_tag_layer.remove_child(ch)
			ch.queue_free()

	if trick_cards_3d_root != null:
		for ch in trick_cards_3d_root.get_children():
			trick_cards_3d_root.remove_child(ch)
			ch.queue_free()

		var player_names_by_seat := {}
		for p_info in pub_state.get("players", []):
			if p_info is Dictionary:
				player_names_by_seat[int(p_info.get("seat", 0))] = str(p_info.get("name", ""))

		var trick: Array = pub_state.get("current_trick", [])
		var cam: Camera3D = active_table_3d.get_camera() if active_table_3d.has_method("get_camera") else null
		var vp_size := size if size.x > 100.0 else Vector2(1280.0, 720.0)
		var card_tilt_x := 12.0 if active_view_mode != "table_role" else 0.0

		for idx in range(trick.size()):
			var entry: Dictionary = trick[idx]
			var c_data: Dictionary = entry.get("card", {})
			var is_winning := bool(entry.get("is_winning", false))
			var card_3d := CardMeshScene.instantiate()
			if card_3d == null:
				continue

			var local_pos := _compute_trick_card_local_pos(entry, idx, total_players, my_seat)
			var pl: Dictionary = c_data.get("placement", {}) if c_data.get("placement") is Dictionary else {}
			var yaw_ang := clampf(float(pl.get("yaw_deg", 0.0)), -12.0, 12.0)
			card_3d.position = local_pos
			card_3d.rotation_degrees = Vector3(card_tilt_x, yaw_ang, 0.0)
			card_3d.scale = Vector3.ONE * (2.68 if is_winning else 2.45)
			CardTextureGenScript.apply_card_materials_to_mesh(card_3d, c_data, active_card_skin, colorblind_mode, true)
			trick_cards_3d_root.add_child(card_3d)

			if is_winning:
				# Golden Halo Underlay on 3D table
				var gold_ring := MeshInstance3D.new()
				var ring_m := TorusMesh.new()
				ring_m.inner_radius = 0.058
				ring_m.outer_radius = 0.068
				ring_m.rings = 24
				ring_m.ring_segments = 8
				gold_ring.mesh = ring_m
				gold_ring.position = Vector3(local_pos.x, 0.004, local_pos.z)
				gold_ring.scale = Vector3(1.0, 0.2, 1.35)
				gold_ring.rotation_degrees = Vector3(0.0, yaw_ang, 0.0)
				var g_mat := StandardMaterial3D.new()
				g_mat.albedo_color = Color(1.0, 0.85, 0.22)
				g_mat.emission_enabled = true
				g_mat.emission = Color(1.0, 0.80, 0.15)
				g_mat.emission_energy_multiplier = 2.8
				gold_ring.material_override = g_mat
				trick_cards_3d_root.add_child(gold_ring)

			# Project player attribution tag for every card in the trick (with crown on winning card)
			if trick_winner_tag_layer != null and cam != null and table_viewport != null and table_viewport.size.x > 0:
				var world_p := trick_cards_3d_root.global_position + local_pos + Vector3(0.0, 0.065 if is_winning else 0.045, 0.0)
				if not cam.is_position_behind(world_p):
					var proj := cam.unproject_position(world_p)
					var sx := (proj.x / float(table_viewport.size.x)) * vp_size.x
					var sy := (proj.y / float(table_viewport.size.y)) * vp_size.y
					var seat_num := int(entry.get("seat", idx))
					var p_name := str(entry.get("player_name", player_names_by_seat.get(seat_num, "P%d" % (seat_num + 1))))
					if p_name.length() > 11:
						p_name = p_name.substr(0, 10) + "…"
					var tag_pill := PanelContainer.new()
					tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
					var bg_c := Color(0.24, 0.17, 0.02, 0.94) if is_winning else Color(0.06, 0.09, 0.15, 0.88)
					var brd_c := Color(1.0, 0.84, 0.20, 1.0) if is_winning else Color(0.45, 0.62, 0.88, 0.65)
					tag_pill.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(bg_c, brd_c, 999, 4))
					var c_lbl := Label.new()
					c_lbl.text = ("👑 " + p_name) if is_winning else p_name
					c_lbl.add_theme_font_size_override("font_size", 11)
					c_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48) if is_winning else Color(0.88, 0.93, 1.0))
					tag_pill.add_child(c_lbl)
					tag_pill.position = Vector2(clampf(sx - 44.0, 8.0, vp_size.x - 104.0), clampf(sy - 48.0, 68.0, vp_size.y - 220.0))
					trick_winner_tag_layer.add_child(tag_pill)

	# Opponent hands (supports Blind Round 1 visible cards!)
	if opponent_hands_3d_root != null:
		for ch in opponent_hands_3d_root.get_children():
			opponent_hands_3d_root.remove_child(ch)
			ch.queue_free()
		var opp_vis: Dictionary = my_view.get("opponent_visible_cards", {})
		for p in pub_state.get("players", []):
			var s_idx := int(p.get("seat", 0))
			if active_view_mode != "table_role" and s_idx == my_seat:
				continue
			var seat_pos := _get_seat_3d_anchor(s_idx, total_players, my_seat)
			var fan_holder := Node3D.new()
			fan_holder.position = seat_pos
			var dir_c := Vector3(0.0, seat_pos.y, 0.0) - seat_pos
			if not dir_c.is_zero_approx():
				fan_holder.transform.basis = Basis.looking_at(dir_c.normalized(), Vector3.UP)
			opponent_hands_3d_root.add_child(fan_holder)

			var c_count := clampi(int(p.get("card_count", 0)), 0, 10)
			var spacing := 0.045
			var vis_card: Variant = opp_vis.get(str(s_idx), null)
			for c_idx in range(c_count):
				var card_3d := CardMeshScene.instantiate()
				if card_3d == null:
					continue
				var offset_norm := float(c_idx) - float(maxi(0, c_count - 1)) * 0.5
				var is_blind_vis := (vis_card is Dictionary and c_idx == 0)
				card_3d.position = Vector3(offset_norm * spacing, 0.085 if is_blind_vis else 0.055, absf(offset_norm) * 0.005)
				card_3d.transform.basis = Basis(Vector3.RIGHT, deg_to_rad(76.0 if is_blind_vis else 66.0)) * Basis(Vector3.UP, deg_to_rad(-offset_norm * 4.0))
				card_3d.scale = Vector3.ONE * (2.35 if is_blind_vis else 1.92)
				if is_blind_vis:
					# Blind Round 1: show opponent's forehead card face-up toward local camera
					CardTextureGenScript.apply_card_materials_to_mesh(card_3d, vis_card, active_card_skin, colorblind_mode, true)
				else:
					CardTextureGenScript.apply_card_materials_to_mesh(card_3d, { "masked": true }, active_card_skin, colorblind_mode, false)
				fan_holder.add_child(card_3d)

	_rebuild_trick_piles_3d(pub_state, total_players, my_seat)
	_rebuild_player_hand_3d(my_view, total_players, my_seat)

	var active_seat := int(pub_state.get("current_turn_seat", 0))
	var target_seat_pos := _get_seat_3d_anchor(active_seat, total_players, my_seat)
	if seat_turn_beacon_3d != null:
		seat_turn_beacon_3d.position = target_seat_pos + Vector3(0.0, 0.34, 0.0)
	if seat_turn_halo_3d != null:
		seat_turn_halo_3d.position = target_seat_pos + Vector3(0.0, 0.004, 0.0)

func _rebuild_player_hand_3d(my_view: Dictionary, total_players: int, my_seat: int) -> void:
	_player_3d_cards.clear()
	if player_hand_3d_root == null:
		return
	for ch in player_hand_3d_root.get_children():
		player_hand_3d_root.remove_child(ch)
		ch.queue_free()
	if active_view_mode != "full_3d":
		return

	var seat0_pos := _get_seat_3d_anchor(my_seat, total_players, my_seat)
	var hand_cards: Array = my_view.get("hand", [])
	var hand_len := hand_cards.size()
	if hand_len == 0:
		return

	var spacing := minf(0.10, 1.05 / float(maxi(1, hand_len)))
	var card_scale_val := clampf(2.2 - float(maxi(0, hand_len - 10)) * 0.045, 1.45, 2.2)
	var is_my_turn := bool(my_view.get("is_my_turn", false))

	for idx in range(hand_len):
		var c_data: Variant = hand_cards[idx]
		if not (c_data is Dictionary):
			continue
		var c_node := CardMeshScene.instantiate()
		if c_node == null:
			continue
		var off := float(idx) - float(hand_len - 1) * 0.5
		var is_masked := bool(c_data.get("masked", false))
		var is_blind_own := bool(c_data.get("blind_own", false))
		var playable := is_my_turn and bool(c_data.get("playable", false)) and (not is_masked or is_blind_own)
		var base_pos := seat0_pos + Vector3(off * spacing, 0.095 - absf(off) * 0.004 + (0.016 if playable else 0.0), 0.18 + float(idx) * 0.0024)
		var roll_deg := -off * clampf(3.8, 1.2, 32.0 / float(maxi(1, hand_len)))
		var card_basis := Basis(Vector3.RIGHT, deg_to_rad(58.0)) * Basis(Vector3.UP, deg_to_rad(roll_deg))
		if is_masked:
			card_basis = card_basis * Basis(Vector3.FORWARD, PI)
		c_node.position = base_pos
		c_node.transform.basis = card_basis
		c_node.scale = Vector3.ONE * card_scale_val
		CardTextureGenScript.apply_card_materials_to_mesh(c_node, c_data, active_card_skin, colorblind_mode, not is_masked)
		if not is_masked:
			CardTextureGenScript.set_card_mesh_playable_state(c_node, playable)
		player_hand_3d_root.add_child(c_node)
		_player_3d_cards.append({
			"node": c_node,
			"card": c_data,
			"base_pos": base_pos,
			"base_rot": c_node.rotation_degrees,
			"base_scale": c_node.scale,
			"playable": playable
		})

func _rebuild_25d_hand_fan(my_view: Dictionary) -> void:
	if hand_cards_layer == null:
		return
	for ch in hand_cards_layer.get_children():
		hand_cards_layer.remove_child(ch)
		ch.queue_free()
	if active_view_mode != "hybrid_25d" and active_view_mode != "clean_25d":
		return

	var hand_cards: Array = my_view.get("hand", [])
	var cnt := hand_cards.size()
	if cnt == 0:
		return
	var is_my_turn := bool(my_view.get("is_my_turn", false))
	var layer_w := hand_cards_layer.size.x if hand_cards_layer.size.x > 80.0 else 1020.0
	var card_w := 98.0
	var card_h := 138.0
	var step := minf(68.0, (layer_w - 140.0) / float(maxi(1, cnt)))
	var total_w := card_w + float(cnt - 1) * step
	var start_x := (layer_w - total_w) * 0.5

	for i in range(cnt):
		var c_data: Variant = hand_cards[i]
		if not (c_data is Dictionary):
			continue
		var is_masked := bool(c_data.get("masked", false))
		var is_blind_own := bool(c_data.get("blind_own", false))
		var playable := is_my_turn and bool(c_data.get("playable", false)) and (not is_masked or is_blind_own)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(card_w, card_h)
		btn.size = Vector2(card_w, card_h)
		btn.position = Vector2(start_x + float(i) * step, 16.0 if playable else 34.0)
		btn.flat = true
		var tr := TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = CardTextureGenScript.get_card_back_texture(active_card_skin) if is_masked else CardTextureGenScript.get_card_front_texture(c_data, active_card_skin, colorblind_mode)
		if not playable and is_my_turn:
			tr.modulate = Color(0.55, 0.58, 0.65, 0.85)
		btn.add_child(tr)
		btn.pressed.connect(func():
			if not _drag_25d_suppress_click:
				_on_card_pressed(str(c_data.get("id", "")), c_data, { "is_swipe": false })
		)
		btn.gui_input.connect(func(ev: InputEvent):
			_handle_25d_card_swipe(ev, c_data)
		)
		hand_cards_layer.add_child(btn)

var _drag_25d_start_pos: Vector2 = Vector2.ZERO
var _drag_25d_start_ms: int = 0
var _drag_25d_tracking: bool = false

func _handle_25d_card_swipe(event: InputEvent, card_d: Dictionary) -> void:
	if not swipe_throw_enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_25d_start_pos = event.global_position
			_drag_25d_start_ms = Time.get_ticks_msec()
			_drag_25d_tracking = true
			_drag_25d_suppress_click = false
		elif _drag_25d_tracking:
			_drag_25d_tracking = false
			var delta: Vector2 = event.global_position - _drag_25d_start_pos
			var elapsed: int = Time.get_ticks_msec() - _drag_25d_start_ms
			if delta.y <= -26.0:
				_drag_25d_suppress_click = true
				var tv := _build_throw_vector_from_delta(delta, elapsed)
				_on_card_pressed(str(card_d.get("id", "")), card_d, tv)

func _build_throw_vector_from_delta(delta: Vector2, elapsed_ms: int) -> Dictionary:
	var dt := maxf(0.04, float(elapsed_ms) * 0.001)
	var vel := delta.length() / dt
	var is_swipe := delta.y <= -24.0 or (delta.y <= -12.0 and vel >= 380.0)
	if not is_swipe:
		return { "is_swipe": false }
	return {
		"dx": clampf(delta.x / 200.0, -1.0, 1.0),
		"dy": clampf(-delta.y / 240.0, 0.0, 1.0),
		"speed": clampf(vel / 1300.0, 0.0, 1.0),
		"spin": clampf(delta.x / 240.0, -1.0, 1.0),
		"is_swipe": true
	}

func _gui_input(event: InputEvent) -> void:
	if _handle_3d_pointer_event(event):
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if _scoreboard_overlay != null and _scoreboard_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			close_scoreboard_dialog()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
		return
	if _handle_3d_pointer_event(event) and get_viewport() != null:
		get_viewport().set_input_as_handled()

func _handle_3d_pointer_event(event: InputEvent) -> bool:
	if event == null or event == _last_handled_event or active_view_mode != "full_3d":
		return false
	if (_scoreboard_overlay != null and _scoreboard_overlay.visible) or (curtain_overlay != null and curtain_overlay.visible) or (round_over_overlay != null and round_over_overlay.visible):
		return false
	if event is InputEventMouseMotion:
		_last_handled_event = event
		if _drag_3d_idx >= 0 and swipe_throw_enabled:
			_drag_3d_cur_pos = event.position
			if (_drag_3d_cur_pos - _drag_3d_start_pos).length() > 10.0:
				_drag_3d_active = true
			return true
		_update_3d_hover(event.position)
		return false
	elif (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch:
		_last_handled_event = event
		if bool(event.pressed):
			_update_3d_hover(event.position)
			if _hovered_3d_index >= 0 and _hovered_3d_index < _player_3d_cards.size():
				var entry = _player_3d_cards[_hovered_3d_index]
				var card_d: Dictionary = entry.get("card", {})
				if _can_local_player_act_on_card(card_d) and bool(entry.get("playable", false)):
					_drag_3d_idx = _hovered_3d_index
					_drag_3d_start_pos = event.position
					_drag_3d_cur_pos = event.position
					_drag_3d_start_ms = Time.get_ticks_msec()
					_drag_3d_active = false
					return true
				else:
					_show_status_toast(I18nServiceScript.t("wizard.ui.card_blocked_toast"))
					return true
		elif _drag_3d_idx >= 0 and _drag_3d_idx < _player_3d_cards.size():
			var idx_play := _drag_3d_idx
			var delta: Vector2 = event.position - _drag_3d_start_pos
			var elapsed := Time.get_ticks_msec() - _drag_3d_start_ms
			var was_drag := _drag_3d_active and swipe_throw_enabled
			_drag_3d_idx = -1
			_drag_3d_active = false
			var entry = _player_3d_cards[idx_play]
			var card_dict: Dictionary = entry.get("card", {})
			if _can_local_player_act_on_card(card_dict) and bool(entry.get("playable", false)):
				if not was_drag or delta.length() < 18.0:
					_on_card_pressed(str(card_dict.get("id", "")), card_dict, { "is_swipe": false })
				elif delta.y <= -24.0:
					_on_card_pressed(str(card_dict.get("id", "")), card_dict, _build_throw_vector_from_delta(delta, elapsed))
			return true
	return false

func _update_3d_hover(screen_pos: Vector2) -> void:
	if active_table_3d == null or not active_table_3d.has_method("get_camera") or table_viewport == null:
		_hovered_3d_index = -1
		return
	var cam: Camera3D = active_table_3d.get_camera()
	if cam == null or table_viewport.size.x <= 0:
		_hovered_3d_index = -1
		return
	var vp_rect := size if (size.x > 10.0 and size.y > 10.0) else Vector2(1280.0, 720.0)
	var best_idx := -1
	var best_d2 := 99999.0
	for i in range(_player_3d_cards.size() - 1, -1, -1):
		var node: Node3D = _player_3d_cards[i].get("node", null)
		if node == null or not is_instance_valid(node):
			continue
		var wp := node.global_position if node.is_inside_tree() else node.position
		if cam.is_position_behind(wp):
			continue
		var p_vp := cam.unproject_position(wp)
		var p_scr := Vector2((p_vp.x / float(table_viewport.size.x)) * vp_rect.x, (p_vp.y / float(table_viewport.size.y)) * vp_rect.y)
		if absf(screen_pos.x - p_scr.x) <= 46.0 and absf(screen_pos.y - p_scr.y) <= 68.0:
			var d2 := screen_pos.distance_squared_to(p_scr)
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
	_hovered_3d_index = best_idx

func _can_local_player_act_on_card(card: Dictionary) -> bool:
	if cartridge == null or _bot_sequence_running:
		return false
	var pub: Dictionary = cartridge.get_public_state()
	if str(pub.get("phase", "")) != "playing_trick":
		return false
	var my_view: Dictionary = cartridge.get_player_view(current_player_id)
	if not bool(my_view.get("is_my_turn", false)):
		return false
	return bool(card.get("playable", false))

func _on_card_pressed(card_id: String, visual_card: Dictionary, throw_vector: Dictionary = {}) -> void:
	if not _can_local_player_act_on_card(visual_card):
		_show_status_toast(I18nServiceScript.t("wizard.ui.card_blocked_toast"))
		return
	var pub_before: Dictionary = cartridge.get_public_state()
	var from_seat := int(pub_before.get("current_turn_seat", 0))
	var act := { "type": "ACTION_PLAY_CARD", "card_id": card_id }
	if not throw_vector.is_empty():
		act["throw_vector"] = throw_vector
	var res: Dictionary = cartridge.handle_action(current_player_id, act)
	if bool(res.get("success", false)):
		_animate_card_to_trick(from_seat, res.get("events", []), visual_card)
		_check_and_schedule_bots_or_resolve()
	else:
		_show_status_toast(str(res.get("error", "")))
	refresh_display()

func _animate_card_to_trick(from_seat: int, events: Array, fallback_card: Dictionary) -> void:
	var played_card := fallback_card
	var pl: Dictionary = {}
	for ev in events:
		if ev is Dictionary:
			if ev.has("card") and ev["card"] is Dictionary:
				played_card = ev["card"]
			if ev.has("placement") and ev["placement"] is Dictionary:
				pl = ev["placement"]
	if sfx_player != null:
		sfx_player.play_card_swoosh()
		sfx_player.play_card_snap()
	if animator != null and active_table_3d != null and trick_cards_3d_root != null and cartridge != null:
		var pub: Dictionary = cartridge.get_public_state()
		var total_p := maxi(3, pub.get("players", []).size())
		var trick: Array = pub.get("current_trick", [])
		var last_idx := maxi(0, trick.size() - 1)
		var entry: Dictionary = trick[last_idx] if last_idx < trick.size() else { "seat": from_seat, "card": played_card }
		var my_seat := int(cartridge.get_player_view(current_player_id).get("my_seat", 0))
		var from_pos := _get_seat_3d_anchor(from_seat, total_p, my_seat) + Vector3(0.0, 0.08, 0.0)
		var to_pos := trick_cards_3d_root.global_position + _compute_trick_card_local_pos(entry, last_idx, total_p, my_seat)
		var yaw_deg := float(pl.get("yaw_deg", 0.0))
		var card_tilt_x := 12.0 if active_view_mode != "table_role" else 0.0
		animator.animate_3d_card_arc(active_table_3d, CardMeshScene, played_card, from_pos, to_pos, Vector3(card_tilt_x, yaw_deg, 0.0), Vector3.ONE * 2.45, active_card_skin, colorblind_mode, true, Callable(), pl)

func _on_trump_chosen(color_id: String) -> void:
	if cartridge == null:
		return
	var res: Dictionary = cartridge.handle_action(current_player_id, { "type": "ACTION_CHOOSE_TRUMP", "chosen_color": color_id })
	if bool(res.get("success", false)):
		_check_and_schedule_bots_or_resolve()
	else:
		_show_status_toast(str(res.get("error", "")))
	refresh_display()

func _on_bid_button_pressed(bid_val: int) -> void:
	if cartridge == null:
		return
	var res: Dictionary = cartridge.handle_action(current_player_id, { "type": "ACTION_SUBMIT_BID", "bid": bid_val })
	if bool(res.get("success", false)):
		if sfx_player != null:
			sfx_player.play_card_snap()
		_check_and_schedule_bots_or_resolve()
	else:
		_show_status_toast(str(res.get("error", "")))
	refresh_display()

func _on_next_trick_btn_pressed() -> void:
	if cartridge == null:
		return
	_resolve_current_trick()

func _resolve_current_trick() -> void:
	if cartridge == null or str(cartridge.get_public_state().get("phase", "")) != "trick_resolve":
		return
	var pub_before: Dictionary = cartridge.get_public_state()
	var win_seat := int(pub_before.get("last_trick_winner_seat", 0))
	var total_p := maxi(3, pub_before.get("players", []).size())
	var my_seat := int(cartridge.get_player_view(current_player_id).get("my_seat", 0))
	if animator != null and active_table_3d != null and trick_cards_3d_root != null and animator.get_flight_duration() > 0.0:
		var win_pos := _get_trick_pile_3d_anchor(win_seat, total_p, my_seat) + Vector3(0.0, 0.04, 0.0)
		for idx in range(pub_before.get("current_trick", []).size()):
			var entry: Dictionary = pub_before["current_trick"][idx]
			var from_p := trick_cards_3d_root.global_position + _compute_trick_card_local_pos(entry, idx, total_p, my_seat)
			animator.animate_3d_card_arc(active_table_3d, CardMeshScene, entry.get("card", {}), from_p, win_pos, Vector3(0.0, 0.0, 180.0), Vector3.ONE * 1.9, active_card_skin, colorblind_mode, false)
	var res: Dictionary = cartridge.handle_action(current_player_id, { "type": "ACTION_NEXT_TRICK" })
	if bool(res.get("success", false)):
		_check_and_schedule_bots_or_resolve()
	refresh_display()

func _on_next_round_or_play_again_pressed() -> void:
	if cartridge == null:
		return
	if bool(cartridge.is_match_over()):
		configure_match(_last_options)
		return
	var res: Dictionary = cartridge.handle_action(current_player_id, { "type": "ACTION_NEXT_ROUND" })
	if bool(res.get("success", false)):
		if round_over_overlay != null:
			round_over_overlay.visible = false
		_check_and_schedule_bots_or_resolve()
	refresh_display()

func _check_and_schedule_bots_or_resolve() -> void:
	if cartridge == null:
		return
	var pub: Dictionary = cartridge.get_public_state()
	var phase := str(pub.get("phase", ""))

	if phase == "trick_resolve":
		if bool(pub.get("manual_trick_advance", false)):
			_bot_sequence_running = false
			refresh_display()
			return
		var pause := 1.45 if active_bot_speed == "normal" else (0.55 if active_bot_speed == "fast" else 0.0)
		if pause <= 0.0 or not is_inside_tree() or _trick_resolve_timer == null:
			_resolve_current_trick()
		else:
			_bot_sequence_running = true
			_trick_resolve_timer.start(pause)
			refresh_display()
		return

	if phase in ["round_summary", "match_over"]:
		_bot_sequence_running = false
		refresh_display()
		return

	var active_p: Dictionary = cartridge.get_player_by_seat(int(pub.get("current_turn_seat", 0)))
	if bool(active_p.get("is_bot", false)):
		var bot_delay: float = float(animator.get_bot_delay()) if animator != null else 0.0
		if bot_delay <= 0.0 or not is_inside_tree() or _bot_turn_timer == null:
			_run_bot_turns_sync()
		else:
			_bot_sequence_running = true
			_bot_turn_timer.start(bot_delay)
	else:
		_bot_sequence_running = false
		var next_pid := str(active_p.get("player_id", current_player_id))
		if next_pid in _local_human_ids:
			var use_curtain := (_local_human_ids.size() > 1 and active_view_mode != "table_role")
			current_player_id = next_pid
			if use_curtain and next_pid != _last_revealed_human_id and pass_and_play_ctrl != null:
				pass_and_play_ctrl.advance_to_seat(int(pub.get("current_turn_seat", 0)), next_pid, false)
	refresh_display()

func _on_trick_resolve_timer_timeout() -> void:
	_bot_sequence_running = false
	_resolve_current_trick()

func _run_bot_turns_sync() -> void:
	for _i in range(64):
		if cartridge == null:
			break
		var pub: Dictionary = cartridge.get_public_state()
		var phase := str(pub.get("phase", ""))
		if phase in ["round_summary", "match_over"]:
			break
		if phase == "trick_resolve":
			if bool(pub.get("manual_trick_advance", false)):
				break
			cartridge.handle_action(current_player_id, { "type": "ACTION_NEXT_TRICK" })
			continue
		var active_p: Dictionary = cartridge.get_player_by_seat(int(pub.get("current_turn_seat", 0)))
		if bool(active_p.get("is_bot", false)):
			var pid := str(active_p.get("player_id", ""))
			var bot_act: Dictionary = cartridge.get_bot_action(pid, active_bot_difficulty)
			cartridge.handle_action(pid, bot_act)
		else:
			break

func _on_bot_turn_timer_timeout() -> void:
	if cartridge == null or not is_inside_tree():
		_bot_sequence_running = false
		return
	var pub: Dictionary = cartridge.get_public_state()
	var phase := str(pub.get("phase", ""))
	if phase in ["choosing_trump", "bidding", "playing_trick"]:
		var turn_seat := int(pub.get("current_turn_seat", 0))
		var active_p: Dictionary = cartridge.get_player_by_seat(turn_seat)
		if bool(active_p.get("is_bot", false)):
			var pid := str(active_p.get("player_id", ""))
			var bot_act: Dictionary = cartridge.get_bot_action(pid, active_bot_difficulty)
			var res: Dictionary = cartridge.handle_action(pid, bot_act)
			if bool(res.get("success", false)) and str(bot_act.get("type", "")) == "ACTION_PLAY_CARD":
				_animate_card_to_trick(turn_seat, res.get("events", []), {})
	_check_and_schedule_bots_or_resolve()

func refresh_display() -> void:
	if cartridge == null:
		return
	var use_curtain := (_local_human_ids.size() > 1 and active_view_mode != "table_role")
	var pub_state: Dictionary = cartridge.get_public_state()
	var my_view: Dictionary = cartridge.get_player_view(current_player_id)
	if use_curtain and pass_and_play_ctrl != null:
		my_view = pass_and_play_ctrl.filter_view_for_curtain(my_view)

	var phase := str(pub_state.get("phase", ""))
	var curtain_shown := false
	if curtain_overlay != null:
		curtain_shown = (use_curtain and pass_and_play_ctrl != null and pass_and_play_ctrl.is_curtain_active() and not (phase in ["round_summary", "match_over"]))
		curtain_overlay.visible = curtain_shown
		if curtain_shown and curtain_title != null:
			var active_p: Dictionary = cartridge.get_player_by_seat(int(pub_state.get("current_turn_seat", 0)))
			curtain_title.text = I18nServiceScript.t("hud.curtain_title", { "player": str(active_p.get("name", current_player_id)) })

	var trump_suit := str(pub_state.get("trump_suit", ""))
	var round_num := int(pub_state.get("round_number", 1))
	var total_rounds := int(pub_state.get("total_rounds", 15))
	var trick_num := int(pub_state.get("trick_number", 1))
	var turn_s := int(pub_state.get("current_turn_seat", 0))
	var my_seat := int(my_view.get("my_seat", -1))
	var is_local_turn := (not curtain_shown) and (active_view_mode != "table_role") and (my_seat >= 0) and (turn_s == my_seat) and not (phase in ["round_summary", "match_over"])
	my_view["is_my_turn"] = is_local_turn

	if color_dot != null:
		color_dot.color = SUIT_COLORS.get(trump_suit, SUIT_COLORS[""])
	if active_color_label != null:
		var trump_txt := I18nServiceScript.t("wizard.ui.suit_" + trump_suit) if not trump_suit.is_empty() else I18nServiceScript.t("wizard.ui.no_trump_short")
		var sym := AccessibilitySymbolsScript.get_char(trump_suit) if (colorblind_mode and not trump_suit.is_empty()) else ""
		active_color_label.text = I18nServiceScript.t("wizard.ui.status_bar_fmt", {
			"round": round_num,
			"total": total_rounds,
			"trump": ("%s %s" % [trump_txt, sym]).strip_edges(),
			"trick": trick_num
		})

	if turn_label != null:
		var active_p: Dictionary = cartridge.get_player_by_seat(turn_s)
		var phase_lbl := ""
		match phase:
			"choosing_trump": phase_lbl = I18nServiceScript.t("wizard.ui.phase_choosing_trump")
			"bidding": phase_lbl = I18nServiceScript.t("wizard.ui.phase_bidding")
			"trick_resolve": phase_lbl = I18nServiceScript.t("wizard.ui.phase_trick_resolve")
			_: phase_lbl = I18nServiceScript.t("wizard.ui.phase_playing")
		turn_label.text = "%s: %s" % [phase_lbl, str(active_p.get("name", "Player"))]

	_rebuild_bidding_and_trump_ui(pub_state, my_view, curtain_shown, is_local_turn)
	_sync_3d_table_state(pub_state, my_view)
	_rebuild_25d_hand_fan(my_view)
	_rebuild_opponent_badges(pub_state, my_view)
	_rebuild_host_roster_strip(pub_state, my_view)
	_sync_turn_timer_from_state(pub_state)
	_check_round_or_match_over(pub_state)

	if _scoreboard_overlay != null and _scoreboard_overlay.visible:
		_populate_scoreboard_grid()

	match_state_changed.emit(pub_state)

func _rebuild_bidding_and_trump_ui(pub_state: Dictionary, my_view: Dictionary, curtain_shown: bool, is_local_turn: bool) -> void:
	var phase := str(pub_state.get("phase", ""))
	var is_secret := bool(pub_state.get("secret_bidding_active", false))
	var allow_bid_secret := is_secret and int(my_view.get("my_bid", -1)) < 0 and active_view_mode != "table_role" and not curtain_shown

	if trump_picker_panel != null:
		var show_tp := (phase == "choosing_trump") and is_local_turn and not _bot_sequence_running
		trump_picker_panel.visible = show_tp
		if show_tp and trump_buttons_flow != null:
			for ch in trump_buttons_flow.get_children():
				trump_buttons_flow.remove_child(ch)
				ch.queue_free()
			var suit_icons := { "blue": "💧", "green": "🌿", "red": "🔥", "yellow": "⚡" }
			for s in ["blue", "green", "red", "yellow"]:
				var btn := Button.new()
				btn.custom_minimum_size = Vector2(108, 44)
				var s_col: Color = SUIT_COLORS.get(s, Color.WHITE)
				btn.add_theme_stylebox_override("normal", UIThemeScript.make_glass_panel(s_col.darkened(0.62), s_col.lightened(0.25), 10, 8))
				btn.add_theme_stylebox_override("hover", UIThemeScript.make_glass_panel(s_col.darkened(0.45), s_col.lightened(0.45), 10, 8))
				btn.text = "%s %s %s" % [suit_icons.get(s, ""), AccessibilitySymbolsScript.get_char(s), I18nServiceScript.t("wizard.ui.suit_" + s)]
				btn.pressed.connect(_on_trump_chosen.bind(s))
				trump_buttons_flow.add_child(btn)
			if bool(pub_state.get("wizard_trump_allow_none", false)):
				var nb := Button.new()
				nb.custom_minimum_size = Vector2(130, 44)
				UIThemeScript.apply_secondary_button(nb, active_ui_style)
				nb.text = I18nServiceScript.t("wizard.ui.no_trump_short")
				nb.pressed.connect(_on_trump_chosen.bind("none"))
				trump_buttons_flow.add_child(nb)

	if bidding_panel != null:
		var show_bid := (phase == "bidding") and (is_local_turn or allow_bid_secret) and not _bot_sequence_running
		bidding_panel.visible = show_bid
		if show_bid and bid_buttons_flow != null:
			for ch in bid_buttons_flow.get_children():
				bid_buttons_flow.remove_child(ch)
				ch.queue_free()
			var r_num := int(pub_state.get("round_number", 1))
			var forb := int(my_view.get("forbidden_bid", -1))
			for b in range(r_num + 1):
				var btn := Button.new()
				btn.custom_minimum_size = Vector2(46, 40)
				btn.text = str(b)
				if b == forb:
					btn.disabled = true
					btn.add_theme_stylebox_override("disabled", UIThemeScript.make_glass_panel(Color(0.32, 0.08, 0.10, 0.72), Color(0.95, 0.30, 0.30, 0.85), 8, 4))
					btn.tooltip_text = I18nServiceScript.t("wizard.ui.forbidden_bid_hint", { "bid": forb, "round": r_num })
				else:
					UIThemeScript.apply_secondary_button(btn, active_ui_style)
					btn.pressed.connect(_on_bid_button_pressed.bind(b))
				bid_buttons_flow.add_child(btn)
			if bid_hint_lbl != null:
				if forb >= 0:
					bid_hint_lbl.text = I18nServiceScript.t("wizard.ui.forbidden_bid_hint", { "bid": forb, "round": r_num })
				elif is_secret:
					bid_hint_lbl.text = I18nServiceScript.t("wizard.ui.secret_bid_hint")
				else:
					bid_hint_lbl.text = ""

	if next_trick_panel != null:
		var show_nt := (phase == "trick_resolve") and bool(pub_state.get("manual_trick_advance", false))
		next_trick_panel.visible = show_nt
		if show_nt and trick_winner_lbl != null:
			var win_seat := int(pub_state.get("last_trick_winner_seat", 0))
			var win_p: Dictionary = cartridge.get_player_by_seat(win_seat)
			trick_winner_lbl.text = I18nServiceScript.t("wizard.ui.trick_winner_fmt", { "name": str(win_p.get("name", "Player")) })

	if turn_hint_panel != null and turn_hint_label != null:
		if curtain_shown or active_view_mode == "table_role" or (phase in ["round_summary", "match_over"]):
			turn_hint_panel.visible = false
		elif phase == "playing_trick" and not is_local_turn:
			turn_hint_panel.visible = true
			turn_hint_label.text = I18nServiceScript.t("wizard.ui.wait_turn")
		else:
			turn_hint_panel.visible = false

func _rebuild_opponent_badges(pub_state: Dictionary, my_view: Dictionary) -> void:
	if opponent_badges_root == null:
		return
	for ch in opponent_badges_root.get_children():
		opponent_badges_root.remove_child(ch)
		ch.queue_free()

	var players_list: Array = pub_state.get("players", [])
	var total_players := maxi(3, players_list.size())
	var my_seat := int(my_view.get("my_seat", 0))
	if active_view_mode == "table_role":
		my_seat = 0
	var active_turn_seat := int(pub_state.get("current_turn_seat", 0))
	var vp_size := size if size.x > 100.0 else Vector2(1280.0, 720.0)
	var opp_vis: Dictionary = my_view.get("opponent_visible_cards", {})

	for p in players_list:
		var p_seat := int(p.get("seat", 0))
		if active_view_mode != "table_role" and p_seat == my_seat:
			continue
		var is_active := (p_seat == active_turn_seat)
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", UIThemeScript.make_badge_style(Color(0.32, 0.72, 1.0, 0.55), is_active))
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 2)
		var name_lbl := Label.new()
		name_lbl.text = "%s%s" % [str(p.get("name", "P%d" % p_seat)), " 🤖" if bool(p.get("is_bot", false)) else ""]
		name_lbl.add_theme_font_size_override("font_size", 13)
		vbox.add_child(name_lbl)

		var b_val := int(p.get("bid", -1))
		var w_val := int(p.get("tricks_won", 0))
		var secret_bid := bool(pub_state.get("secret_bidding_active", false)) and bool(p.get("has_bid", false))
		var b_txt := "?" if secret_bid else ("-" if b_val < 0 else str(b_val))
		var stats_row := HBoxContainer.new()
		stats_row.add_theme_constant_override("separation", 6)
		var stack_ctrl := _make_mini_trick_stack_control(w_val, b_val, secret_bid)
		stats_row.add_child(stack_ctrl)
		var stats_lbl := Label.new()
		stats_lbl.text = "%s: %d/%s • %d %s" % [I18nServiceScript.t("wizard.ui.tricks_short"), w_val, b_txt, int(p.get("score", 0)), I18nServiceScript.t("wizard.ui.pts_short")]
		stats_lbl.add_theme_font_size_override("font_size", 12)
		var stat_col := Color(0.78, 0.90, 1.0)
		if b_val >= 0 and not secret_bid:
			if w_val == b_val:
				stat_col = Color(0.45, 0.95, 0.62)
			elif w_val > b_val:
				stat_col = Color(1.0, 0.48, 0.48)
		elif is_active:
			stat_col = Color(1.0, 0.86, 0.38)
		stats_lbl.add_theme_color_override("font_color", stat_col)
		stats_row.add_child(stats_lbl)
		vbox.add_child(stats_row)

		if opp_vis.has(str(p_seat)):
			var oc: Dictionary = opp_vis[str(p_seat)]
			var vis_lbl := Label.new()
			vis_lbl.text = I18nServiceScript.t("wizard.ui.forehead_fmt", {
				"color": str(oc.get("color", "")).to_upper(),
				"value": str(oc.get("value", "")).to_upper()
			})
			vis_lbl.add_theme_font_size_override("font_size", 11)
			vis_lbl.add_theme_color_override("font_color", Color(0.95, 0.75, 1.0))
			vbox.add_child(vis_lbl)

		badge.add_child(vbox)
		opponent_badges_root.add_child(badge)

		var rel_idx := posmod(p_seat - my_seat, total_players)
		var ang := PI * 0.5 + float(rel_idx) * TAU / float(total_players)
		var cx := vp_size.x * 0.5 + cos(ang) * vp_size.x * 0.40
		var cy := vp_size.y * 0.42 + sin(ang) * vp_size.y * 0.34
		badge.position = Vector2(clampf(cx - 64.0, 16.0, vp_size.x - 165.0), clampf(cy - 26.0, 72.0, vp_size.y - 195.0))

func _make_mini_trick_stack_control(won: int, bid_val: int, secret_bid: bool) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", -5)
	var shown := mini(won, 5)
	var pip_col := Color(0.32, 0.56, 0.92)
	var pip_border := Color(0.92, 0.78, 0.32)
	if bid_val >= 0 and not secret_bid:
		if won == bid_val:
			pip_col = Color(0.18, 0.68, 0.38)
			pip_border = Color(0.55, 0.98, 0.68)
		elif won > bid_val:
			pip_col = Color(0.72, 0.22, 0.24)
			pip_border = Color(1.0, 0.58, 0.58)
	for i in range(shown):
		var pip := PanelContainer.new()
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.custom_minimum_size = Vector2(9, 13)
		var sb := StyleBoxFlat.new()
		sb.bg_color = pip_col
		sb.border_color = pip_border
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		pip.add_theme_stylebox_override("panel", sb)
		row.add_child(pip)
	if won == 0:
		var empty_pip := PanelContainer.new()
		empty_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_pip.custom_minimum_size = Vector2(9, 13)
		var sb_e := StyleBoxFlat.new()
		sb_e.bg_color = Color(0.15, 0.18, 0.26, 0.45)
		sb_e.border_color = Color(0.45, 0.52, 0.65, 0.45)
		sb_e.set_border_width_all(1)
		sb_e.set_corner_radius_all(2)
		empty_pip.add_theme_stylebox_override("panel", sb_e)
		row.add_child(empty_pip)
	return row

func _rebuild_host_roster_strip(pub_state: Dictionary, my_view: Dictionary) -> void:
	if host_roster_panel == null or host_roster_flow == null:
		return
	for ch in host_roster_flow.get_children():
		host_roster_flow.remove_child(ch)
		ch.queue_free()
	var players_list: Array = pub_state.get("players", [])
	host_roster_panel.visible = not players_list.is_empty()
	var active_seat := int(pub_state.get("current_turn_seat", 0))
	var my_seat := int(my_view.get("my_seat", -1))
	var dealer_s := int(pub_state.get("dealer_seat", 0))

	for p in players_list:
		var p_seat := int(p.get("seat", 0))
		var is_active := (p_seat == active_seat)
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.24, 0.19, 0.08, 0.94) if is_active else Color(0.09, 0.12, 0.19, 0.85), Color(1.0, 0.82, 0.25, 0.95) if is_active else Color(1.0, 1.0, 1.0, 0.15), 999, 6))
		var b_val := int(p.get("bid", -1))
		var w_val := int(p.get("tricks_won", 0))
		var secret_bid := bool(pub_state.get("secret_bidding_active", false)) and bool(p.get("has_bid", false))
		var b_txt := "?" if secret_bid else ("-" if b_val < 0 else str(b_val))
		var dealer_tag := " 🃏" if p_seat == dealer_s else ""
		var icon := "🤖" if bool(p.get("is_bot", false)) else ("👑" if p_seat == my_seat else "👤")
		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 6)
		hbox.add_child(_make_mini_trick_stack_control(w_val, b_val, secret_bid))
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.text = "%s %s%s · %d/%s · %dP" % [icon, str(p.get("name", "")), dealer_tag, w_val, b_txt, int(p.get("score", 0))]
		hbox.add_child(lbl)
		chip.add_child(hbox)
		host_roster_flow.add_child(chip)

func _check_round_or_match_over(pub_state: Dictionary) -> void:
	var phase := str(pub_state.get("phase", ""))
	if round_over_overlay == null:
		return
	if phase != "round_summary" and phase != "match_over":
		round_over_overlay.visible = false
		return
	round_over_overlay.visible = true

	var players_list: Array = pub_state.get("players", [])
	var sorted_p := players_list.duplicate(true)
	sorted_p.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("score", 0)) > int(b.get("score", 0))
	)

	var medals: Array[String] = ["🥇", "🥈", "🥉"]
	var lines: Array[String] = []
	for idx in range(sorted_p.size()):
		var p: Dictionary = sorted_p[idx]
		var rank_tag: String = medals[idx] if idx < medals.size() else ("#%d" % (idx + 1))
		lines.append("%s  %s — %d %s" % [rank_tag, str(p.get("name", "")), int(p.get("score", 0)), I18nServiceScript.t("wizard.ui.pts_short")])

	if phase == "match_over":
		var top_name := str(sorted_p[0].get("name", "")) if not sorted_p.is_empty() else ""
		if winner_label != null:
			winner_label.text = I18nServiceScript.t("wizard.ui.match_winner_fmt", { "name": top_name })
		if next_round_btn != null:
			next_round_btn.text = I18nServiceScript.t("wizard.ui.play_again")
		if not _match_recorded and stats_svc != null:
			_match_recorded = true
			if sfx_player != null:
				sfx_player.play_uno_fanfare()
			var elapsed := maxi(1, int(Time.get_unix_time_from_system()) - _match_start_unix)
			var win_pid := str(sorted_p[0].get("player_id", "")) if not sorted_p.is_empty() else ""
			stats_svc.record_match_result({
				"game_id": "wizard",
				"my_player_id": "p0",
				"winner_id": win_pid,
				"duration_seconds": elapsed
			})
	else:
		if winner_label != null:
			winner_label.text = I18nServiceScript.t("wizard.ui.round_done_fmt", {
				"round": int(pub_state.get("round_number", 1)),
				"total": int(pub_state.get("total_rounds", 15))
			})
		if next_round_btn != null:
			next_round_btn.text = I18nServiceScript.t("wizard.ui.next_round_btn")

	if round_score_summary != null:
		round_score_summary.text = "\n".join(lines)

func _init_scoreboard_dialog() -> void:
	_scoreboard_overlay = ColorRect.new()
	_scoreboard_overlay.name = "ScoreboardOverlay"
	_scoreboard_overlay.color = Color(0.02, 0.03, 0.06, 0.78)
	_scoreboard_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scoreboard_overlay.visible = false
	_scoreboard_overlay.z_index = 60
	_scoreboard_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_scoreboard_overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_scoreboard_dialog()
	)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_scoreboard_overlay.add_child(center)

	_scoreboard_card = PanelContainer.new()
	_scoreboard_card.custom_minimum_size = Vector2(720, 460)
	_scoreboard_card.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.05, 0.08, 0.14, 0.96), UIThemeScript.COL_BORDER_GOLD, 16, 20))
	center.add_child(_scoreboard_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_scoreboard_card.add_child(vbox)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	_scoreboard_title_lbl = Label.new()
	_scoreboard_title_lbl.text = I18nServiceScript.t("wizard.ui.block_title")
	_scoreboard_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scoreboard_title_lbl.add_theme_font_size_override("font_size", 20)
	_scoreboard_title_lbl.add_theme_color_override("font_color", UIThemeScript.COL_BORDER_GOLD)
	hdr_row.add_child(_scoreboard_title_lbl)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(36, 36)
	close_btn.text = "✕"
	UIThemeScript.apply_secondary_button(close_btn, active_ui_style)
	close_btn.pressed.connect(close_scoreboard_dialog)
	hdr_row.add_child(close_btn)
	vbox.add_child(hdr_row)

	_scoreboard_scroll = ScrollContainer.new()
	_scoreboard_scroll.custom_minimum_size = Vector2(680, 380)
	_scoreboard_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scoreboard_grid = GridContainer.new()
	_scoreboard_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scoreboard_grid.add_theme_constant_override("h_separation", 8)
	_scoreboard_grid.add_theme_constant_override("v_separation", 6)
	_scoreboard_scroll.add_child(_scoreboard_grid)
	vbox.add_child(_scoreboard_scroll)

	add_child(_scoreboard_overlay)

func _make_scoreboard_cell(txt: String, bg: Color, text_col: Color, bold_size: int = 13) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(6)
	cell.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", bold_size)
	lbl.add_theme_color_override("font_color", text_col)
	cell.add_child(lbl)
	return cell

func _populate_scoreboard_grid() -> void:
	if _scoreboard_grid == null or cartridge == null:
		return
	for ch in _scoreboard_grid.get_children():
		_scoreboard_grid.remove_child(ch)
		ch.queue_free()

	var pub: Dictionary = cartridge.get_public_state()
	var players_list: Array = pub.get("players", [])
	_scoreboard_grid.columns = 1 + players_list.size()

	var hdr_bg := Color(0.11, 0.16, 0.28, 0.92)
	_scoreboard_grid.add_child(_make_scoreboard_cell(I18nServiceScript.t("wizard.ui.round_col"), hdr_bg, Color(0.85, 0.90, 1.0), 14))
	for p in players_list:
		_scoreboard_grid.add_child(_make_scoreboard_cell("%s (%d)" % [str(p.get("name", "")), int(p.get("score", 0))], hdr_bg, UIThemeScript.COL_BORDER_GOLD, 14))

	var rounds: Array = pub.get("scoreboard", {}).get("rounds", [])
	for r_idx in range(rounds.size()):
		var r_entry: Dictionary = rounds[r_idx]
		var row_bg := Color(0.08, 0.11, 0.18, 0.72) if (r_idx % 2 == 0) else Color(0.10, 0.14, 0.22, 0.72)
		_scoreboard_grid.add_child(_make_scoreboard_cell("R%d" % int(r_entry.get("round", 0)), row_bg, Color(0.75, 0.85, 0.98), 13))
		var entries: Dictionary = r_entry.get("entries", {})
		for p in players_list:
			var pid := str(p.get("player_id", ""))
			var e: Dictionary = entries.get(pid, {})
			var d := int(e.get("delta", 0))
			var col := Color(0.45, 0.95, 0.60) if d > 0 else Color(1.0, 0.48, 0.45)
			var txt := "%d/%d  (%s%d) → %d" % [int(e.get("won", 0)), int(e.get("bid", 0)), "+" if d >= 0 else "", d, int(e.get("total", 0))]
			_scoreboard_grid.add_child(_make_scoreboard_cell(txt, row_bg, col, 13))

func open_scoreboard_dialog() -> bool:
	if _scoreboard_overlay == null:
		return false
	_populate_scoreboard_grid()
	_scoreboard_overlay.visible = true
	return true

func close_scoreboard_dialog() -> void:
	if _scoreboard_overlay != null:
		_scoreboard_overlay.visible = false

func is_scoreboard_dialog_visible() -> bool:
	return _scoreboard_overlay != null and _scoreboard_overlay.visible

func _on_scoreboard_btn_pressed() -> void:
	open_scoreboard_dialog()

func _sync_turn_timer_from_state(pub_state: Dictionary) -> void:
	if turn_time_limit_sec <= 0.0 or cartridge == null or str(pub_state.get("phase", "")) in ["round_summary", "match_over"]:
		if turn_timer_panel != null:
			turn_timer_panel.visible = false
		return
	var turn_s := int(pub_state.get("current_turn_seat", 0))
	var sig := "%s|%d|%d|%d" % [str(pub_state.get("phase", "")), int(pub_state.get("round_number", 1)), turn_s, pub_state.get("current_trick", []).size()]
	if sig != _turn_timer_sig:
		_turn_timer_sig = sig
		_turn_time_left = turn_time_limit_sec
	if turn_timer_panel != null and turn_timer_label != null and turn_timer_bar != null:
		var act_p: Dictionary = cartridge.get_player_by_seat(turn_s)
		var is_bot := bool(act_p.get("is_bot", false))
		turn_timer_panel.visible = true
		turn_timer_label.text = "🤖 Bot" if is_bot else ("⏱ %ds" % maxi(0, int(ceil(_turn_time_left))))
		turn_timer_bar.value = 100.0 if is_bot else clampf((_turn_time_left / turn_time_limit_sec) * 100.0, 0.0, 100.0)

func _process(delta: float) -> void:
	if turn_time_limit_sec > 0.0 and cartridge != null:
		var pub: Dictionary = cartridge.get_public_state()
		var phase := str(pub.get("phase", ""))
		if phase in ["choosing_trump", "bidding", "playing_trick"] and not _bot_sequence_running:
			var act_p: Dictionary = cartridge.get_player_by_seat(int(pub.get("current_turn_seat", 0)))
			if not bool(act_p.get("is_bot", false)):
				_turn_time_left = maxf(0.0, _turn_time_left - delta)
				_sync_turn_timer_from_state(pub)
				if _turn_time_left <= 0.0:
					cartridge.handle_timeout()
					_turn_time_left = turn_time_limit_sec
					_check_and_schedule_bots_or_resolve()

func execute_remote_player_action(player_id: String, action_type: String, payload: Dictionary = {}) -> Dictionary:
	if cartridge == null:
		return { "success": false, "error": "No active match" }
	if action_type == "ACTION_SEND_EMOTE":
		_on_emote_pressed(str(payload.get("emote_id", "👋")))
		return { "success": true }
	var act: Dictionary = { "type": action_type }
	for k in payload.keys():
		act[k] = payload[k]
	var actor_seat := int(cartridge.player_map.get(player_id, {}).get("seat", 0))
	var res: Dictionary = cartridge.handle_action(player_id, act)
	if bool(res.get("success", false)):
		if action_type == "ACTION_PLAY_CARD":
			_animate_card_to_trick(actor_seat, res.get("events", []), {})
		_check_and_schedule_bots_or_resolve()
	refresh_display()
	return res

func reveal_pass_and_play() -> void:
	if pass_and_play_ctrl != null:
		pass_and_play_ctrl.request_reveal(current_player_id)
	_last_revealed_human_id = current_player_id
	refresh_display()

func open_active_game_rules() -> bool:
	if cartridge == null or _rules_dialog == null:
		return false
	var rb: Dictionary = cartridge.get_rules_book()
	if rb.is_empty():
		return false
	return _rules_dialog.open_for_rules(rb, I18nServiceScript.get_active_language(), active_ui_style)

func _show_status_toast(msg: String) -> void:
	if emote_banner == null or emote_toast == null:
		return
	emote_banner.text = msg
	emote_toast.visible = true
	if is_inside_tree():
		var gen := _match_gen_id
		get_tree().create_timer(1.8).timeout.connect(func():
			if gen == _match_gen_id and is_instance_valid(emote_toast):
				emote_toast.visible = false
		)

func _on_emote_pressed(emote_text: String) -> void:
	if sfx_player != null and "Klopf" in emote_text:
		sfx_player.play_table_knock()
	_show_status_toast("%s: %s" % [current_player_id, emote_text])

func _on_back_button_pressed() -> void:
	_match_gen_id += 1
	_bot_sequence_running = false
	if _bot_turn_timer != null:
		_bot_turn_timer.stop()
	if _trick_resolve_timer != null:
		_trick_resolve_timer.stop()
	if sfx_player != null:
		sfx_player.stop_ambient_lounge()
	back_requested.emit()

func _on_settings_toggle_pressed() -> void:
	if quick_drawer != null:
		quick_drawer.visible = not quick_drawer.visible

func _on_cycle_view_mode_pressed() -> void:
	if active_view_mode == "table_role":
		return
	var idx := IN_GAME_VIEW_MODES.find(active_view_mode)
	set_view_mode(IN_GAME_VIEW_MODES[(idx + 1) % IN_GAME_VIEW_MODES.size() if idx >= 0 else 0])

func _on_view_mode_option_selected(index: int) -> void:
	if view_mode_option != null:
		set_view_mode(str(view_mode_option.get_item_metadata(index)))

func _on_skin_option_selected(index: int) -> void:
	if skin_option != null:
		set_card_skin(str(skin_option.get_item_metadata(index)))

func _on_theme_option_selected(index: int) -> void:
	if theme_option != null:
		set_table_theme(str(theme_option.get_item_metadata(index)))

func _on_speed_option_selected(index: int) -> void:
	if speed_option != null:
		set_bot_speed(str(speed_option.get_item_metadata(index)))

func _on_quality_option_selected(index: int) -> void:
	if quality_option != null:
		set_quality_preset(str(quality_option.get_item_metadata(index)))

func _on_colorblind_toggled(toggled_on: bool) -> void:
	colorblind_mode = toggled_on
	refresh_display()
