# uno_game.gd
# Full-Screen 3D/Hybrid/2.5D Interactive UNO Table Controller with N-Player Scaling,
# Procedural Card Skins, 3D Raycasting, Parabolic Card Flight & Sound Engine.
extends Control

signal back_requested
signal match_state_changed(pub_state: Dictionary)
signal match_event_occurred(event_data: Dictionary)

const UnoCartridgeScript = preload("res://games/uno/uno_cartridge.gd")
const UnoRulesScript = preload("res://games/uno/uno_rules.gd")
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
const CardMeshScene = preload("res://assets/3d/card_rounded.glb")

const REACTION_WINDOW_SEC: float = 4.0
const MAX_ACTION_FEED_HISTORY: int = 30
const MAX_ACTION_FEED_TOASTS: int = 3
const ACTION_FEED_TTL_SEC: float = 5.0

const TABLE_SCENES: Dictionary = {
	"arcade_ps5": "res://scenes/tables/arcade_ps5.tscn",
	"cozy_wood": "res://scenes/tables/cozy_wood.tscn",
	"clean_25d": "res://scenes/tables/clean_25d.tscn"
}

const CARD_COLORS: Dictionary = {
	"red": Color(0.90, 0.16, 0.16),
	"blue": Color(0.12, 0.44, 0.94),
	"green": Color(0.14, 0.70, 0.30),
	"yellow": Color(0.94, 0.74, 0.08),
	"pink": Color(0.94, 0.18, 0.58),
	"teal": Color(0.08, 0.78, 0.76),
	"purple": Color(0.56, 0.20, 0.92),
	"orange": Color(0.98, 0.46, 0.08),
	"wild": Color(0.45, 0.25, 0.72)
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
var colorblind_mode: bool = true
var swipe_throw_enabled: bool = true
var reduced_motion: bool = false
var _series_standings: Dictionary = {}
var _rematch_ready_ids: Dictionary = {}
var _round_metrics: Dictionary = {}
var _turn_started_ms: int = 0
var _last_turn_actor_id: String = ""
var _action_feed_history: Array[Dictionary] = []
var _action_feed_toasts: Array[Dictionary] = []
var _atmosphere_pulse_power: float = 0.0
var _atmosphere_pulse_color: Color = Color.WHITE
var _last_atmosphere_color: String = ""
var _last_atmosphere_side: String = "light"
var _last_atmosphere_dir: int = 1
var _rules_dialog: Control = null
var _flip_backs_dialog: AcceptDialog = null
var _flip_backs_grid: GridContainer = null
var pending_wild_card_id: String = ""
var _pending_throw_vector: Dictionary = {}
var _local_human_ids: Array[String] = []
var _last_revealed_human_id: String = ""
var _keybind_svc: RefCounted = null
var _keyboard_selected_idx: int = -1
var _focused_hand_index: int = -1
var _reaction_time_left: float = 0.0
var _reaction_signature: String = ""
var _expired_reaction_signatures: Dictionary = {}
var _pending_jump_in_card: Dictionary = {}
var _last_skipped_seat: int = -1
var _skip_banner_time_left: float = 0.0
var _explicit_match_started: bool = false
var skip_overlay: PanelContainer = null
var skip_overlay_name_label: Label = null
var turn_hint_panel: PanelContainer = null
var turn_hint_label: Label = null
var draw_counter_panel: PanelContainer = null
var draw_counter_label: Label = null
var turn_timer_panel: PanelContainer = null
var turn_timer_label: Label = null
var turn_timer_bar: ProgressBar = null

var turn_time_limit_sec: float = 0.0
var _turn_time_left: float = 0.0
var _turn_timer_sig: String = ""
var _turn_timer_sync_accum: float = 0.0
var _draw_anim_until_ms: int = 0
var _draw_counter_gen: int = 0
var _turn_pill_fuse: Control = null
var _active_roster_fuse: Control = null
var _active_badge_fuse: Control = null
var _quick_timer_option: OptionButton = null

var active_table_3d: Node3D = null
var direction_ring_3d: Node3D = null
var draw_pile_3d_root: Node3D = null
var discard_pile_3d_root: Node3D = null
var opponent_hands_3d_root: Node3D = null
var player_hand_3d_root: Node3D = null
var seat_turn_beacon_3d: OmniLight3D = null
var seat_turn_halo_3d: MeshInstance3D = null
var _ring_mesh_instance: MeshInstance3D = null
var _turn_direction: int = 1

# Interactive 3D hand picking & swipe-to-throw state
var _player_3d_cards: Array[Dictionary] = []
var _hovered_3d_index: int = -1
var _hovered_draw_pile_3d: bool = false
var _last_handled_event: InputEvent = null
var _drag_3d_idx: int = -1
var _drag_3d_start_pos: Vector2 = Vector2.ZERO
var _drag_3d_cur_pos: Vector2 = Vector2.ZERO
var _drag_3d_start_ms: int = 0
var _drag_3d_active: bool = false
var _drag_25d_suppress_click: bool = false

var _match_start_unix: int = 0
var _round_recorded: bool = false
var _last_options: Dictionary = {}
var _match_gen_id: int = 0
var _bot_sequence_running: bool = false
var _bot_turn_timer: Timer = null
var _rng_visual: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var table_viewport: SubViewport = $TableViewportContainer/SubViewport
@onready var hud_layer: Control = $HudLayer
@onready var host_roster_panel: PanelContainer = $HudLayer/HostRosterPanel
@onready var host_roster_flow: HFlowContainer = $HudLayer/HostRosterPanel/HostRosterFlow
@onready var opponent_badges_root: Control = $HudLayer/OpponentsOverlay
@onready var hand_fan_root: Control = $HudLayer/HandFanRoot
@onready var hand_cards_layer: Control = $HudLayer/HandFanRoot/HandCardsLayer
@onready var turn_label: Label = $HudLayer/TopLeftBar/TurnPill/TurnLabel
@onready var color_dot: ColorRect = $HudLayer/TopLeftBar/StatusPill/StatusBox/ColorDot
@onready var active_color_label: Label = $HudLayer/TopLeftBar/StatusPill/StatusBox/ActiveColorLabel
@onready var penalty_label: Label = $HudLayer/TopLeftBar/StatusPill/StatusBox/PenaltyLabel
@onready var rules_btn: Button = $HudLayer/TopRightControls/RulesBtn
@onready var view_mode_quick_btn: Button = $HudLayer/TopRightControls/ViewModeQuickBtn
@onready var quick_drawer: PanelContainer = $HudLayer/QuickSettingsDrawer
@onready var view_mode_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/ViewModeRow/ViewModeOption
@onready var skin_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/SkinRow/SkinOption
@onready var theme_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/ThemeRow/ThemeOption
@onready var speed_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/SpeedRow/SpeedOption
@onready var quality_option: OptionButton = $HudLayer/QuickSettingsDrawer/DrawerBox/QualityRow/QualityOption
@onready var colorblind_btn: CheckButton = $HudLayer/QuickSettingsDrawer/DrawerBox/ColorblindBtn
@onready var reduced_motion_btn: CheckButton = $HudLayer/QuickSettingsDrawer/DrawerBox/ReducedMotionBtn
@onready var sfx_slider: HSlider = $HudLayer/QuickSettingsDrawer/DrawerBox/SfxAudioRow/SfxSlider
@onready var sfx_mute_btn: Button = $HudLayer/QuickSettingsDrawer/DrawerBox/SfxAudioRow/SfxMuteBtn
@onready var music_slider: HSlider = $HudLayer/QuickSettingsDrawer/DrawerBox/MusicAudioRow/MusicSlider
@onready var music_mute_btn: Button = $HudLayer/QuickSettingsDrawer/DrawerBox/MusicAudioRow/MusicMuteBtn
@onready var history_btn: Button = $HudLayer/TopRightControls/HistoryBtn
@onready var action_feed_overlay: VBoxContainer = $HudLayer/ActionFeedOverlay
@onready var action_history_drawer: PanelContainer = $HudLayer/ActionHistoryDrawer
@onready var history_list: VBoxContainer = $HudLayer/ActionHistoryDrawer/HistoryBox/HistoryScroll/HistoryList
@onready var leave_confirm_dialog: PanelContainer = $LeaveConfirmDialog
@onready var cancel_leave_btn: Button = $LeaveConfirmDialog/Center/Card/Box/Buttons/CancelLeaveBtn
@onready var confirm_leave_btn: Button = $LeaveConfirmDialog/Center/Card/Box/Buttons/ConfirmLeaveBtn
@onready var bottom_right_actions: VBoxContainer = $HudLayer/BottomRightActions
@onready var catch_uno_btn: Button = $HudLayer/BottomRightActions/CatchUnoBtn
@onready var challenge_p4_btn: Button = $HudLayer/BottomRightActions/ChallengePlusFourBtn
@onready var uno_call_btn: Button = $HudLayer/BottomRightActions/CallUnoButton
@onready var draw_pile_btn: Button = $HudLayer/BottomRightActions/DrawPileBtn
@onready var sort_hand_btn: Button = $HudLayer/BottomRightActions/HandToolsRow/SortHandBtn
@onready var shuffle_hand_btn: Button = $HudLayer/BottomRightActions/HandToolsRow/ShuffleHandBtn
@onready var table_qr_badge: PanelContainer = $HudLayer/TableQrBadge
@onready var table_qr_rect: TextureRect = $HudLayer/TableQrBadge/QrBox/QrRect
@onready var table_qr_pin: Label = $HudLayer/TableQrBadge/QrBox/QrPinLabel
@onready var skip_banner_panel: PanelContainer = $HudLayer/SkipBannerPanel
@onready var skip_banner_label: Label = $HudLayer/SkipBannerPanel/SkipBannerLabel
@onready var center_reaction_panel: PanelContainer = $HudLayer/CenterReactionPanel
@onready var reaction_title_label: Label = $HudLayer/CenterReactionPanel/ReactionBox/ReactionTitleLabel
@onready var reaction_timer_bar: ProgressBar = $HudLayer/CenterReactionPanel/ReactionBox/ReactionTimerBar
@onready var catch_uno_popup_btn: Button = $HudLayer/CenterReactionPanel/ReactionBox/CatchUnoPopupBtn
@onready var jump_in_popup_btn: Button = $HudLayer/CenterReactionPanel/ReactionBox/JumpInPopupBtn
@onready var challenge_p4_popup_btn: Button = $HudLayer/CenterReactionPanel/ReactionBox/ChallengeP4PopupBtn
@onready var emote_toast: PanelContainer = $HudLayer/EmoteToast
@onready var emote_banner: Label = $HudLayer/EmoteToast/EmoteBanner
@onready var color_wheel: Control = $RadialColorWheel
@onready var curtain_overlay: PanelContainer = $CurtainOverlay
@onready var curtain_title: Label = $CurtainOverlay/CurtainBox/CurtainTitle
@onready var round_over_overlay: PanelContainer = $RoundOverOverlay
@onready var winner_label: Label = $RoundOverOverlay/RoundBox/WinnerLabel
@onready var podium_row: HBoxContainer = $RoundOverOverlay/RoundBox/PodiumRow
@onready var highlights_row: HFlowContainer = $RoundOverOverlay/RoundBox/HighlightsRow
@onready var standings_scroll: ScrollContainer = $RoundOverOverlay/RoundBox/StandingsScroll
@onready var standings_list: VBoxContainer = $RoundOverOverlay/RoundBox/StandingsScroll/StandingsList
@onready var rematch_ready_label: Label = $RoundOverOverlay/RoundBox/RematchReadyLabel
@onready var challenge_reveal_overlay: PanelContainer = $ChallengeRevealOverlay
@onready var challenge_result_title: Label = $ChallengeRevealOverlay/RevealBox/ChallengeResultTitle
@onready var challenge_result_subtitle: Label = $ChallengeRevealOverlay/RevealBox/ChallengeResultSubtitle
@onready var revealed_cards_row: Container = $ChallengeRevealOverlay/RevealBox/RevealedCardsRow
@onready var close_challenge_btn: Button = $ChallengeRevealOverlay/RevealBox/CloseChallengeBtn

func _ready() -> void:
	_rng_visual.seed = 1337
	theme = UIThemeScript.create_theme()
	_apply_hud_accent_styles()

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
		reduced_motion = bool(prof.get("reduced_motion", false))
		if prof.get("keybinds", null) is Dictionary:
			_keybind_svc.load_from_dict(prof["keybinds"])

	theme = UIThemeScript.create_theme(active_ui_style)
	_apply_hud_accent_styles()

	_rules_dialog = RulesBookDialogScript.new()
	add_child(_rules_dialog)
	_init_flip_backs_dialog()
	if rules_btn != null:
		rules_btn.pressed.connect(open_active_game_rules)

	sfx_player = SoundEffectsPlayerScript.new()
	add_child(sfx_player)
	if prof is Dictionary:
		sfx_player.set_sfx_volume(float(prof.get("sfx_volume", 0.9)))
		sfx_player.set_music_volume(float(prof.get("music_volume", 0.8)))
		sfx_player.set_sfx_muted(bool(prof.get("sfx_muted", false)))
		sfx_player.set_music_muted(bool(prof.get("music_muted", false)))
	sfx_player.play_jukebox(active_jukebox_mode, active_location_id)
	_wire_step2_hud_controls()

	_bot_turn_timer = Timer.new()
	_bot_turn_timer.one_shot = true
	_bot_turn_timer.timeout.connect(_on_bot_turn_timer_timeout)
	add_child(_bot_turn_timer)

	_init_ux_polish_overlays()
	_init_drawer_controls()
	configure_match({ "mode": "solo", "theme": active_theme_id, "quality": active_quality_preset, "location_id": active_location_id, "jukebox_mode": active_jukebox_mode })
	_explicit_match_started = false
	apply_language()
	resized.connect(apply_responsive_hud)
	apply_responsive_hud()

func apply_responsive_hud(target_size: Vector2 = Vector2.ZERO) -> void:
	var vp := target_size if (target_size.x > 0.0 and target_size.y > 0.0) else size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1280.0, 720.0)
	vp.x = maxf(vp.x, 320.0)
	vp.y = maxf(vp.y, 240.0)
	var is_compact := vp.x < 1040.0

	var top_right := get_node_or_null("HudLayer/TopRightControls") as Control
	var top_left := get_node_or_null("HudLayer/TopLeftBar") as Control
	var right_w := 396.0 if is_compact else 496.0
	if rules_btn != null:
		rules_btn.custom_minimum_size = Vector2(96.0 if is_compact else 116.0, 38.0)
	if view_mode_quick_btn != null:
		view_mode_quick_btn.custom_minimum_size = Vector2(124.0 if is_compact else 156.0, 38.0)
	var settings_btn := get_node_or_null("HudLayer/TopRightControls/SettingsToggleBtn") as Control
	if settings_btn != null:
		settings_btn.custom_minimum_size = Vector2(100.0 if is_compact else 122.0, 38.0)
	if history_btn != null:
		history_btn.custom_minimum_size = Vector2(40.0 if is_compact else 44.0, 38.0)
	if top_right != null:
		top_right.offset_left = -(right_w + 16.0)
		top_right.offset_right = -16.0
	if top_left != null:
		top_left.offset_right = maxf(180.0, vp.x - right_w - 28.0)

	if host_roster_panel != null:
		host_roster_panel.offset_left = 16.0
		host_roster_panel.offset_right = 16.0 + minf(vp.x - 32.0, maxf(260.0, vp.x - right_w - 28.0))

	if action_feed_overlay != null:
		var feed_top := 112.0 if (host_roster_panel != null and host_roster_panel.visible) else 68.0
		action_feed_overlay.offset_left = 16.0
		action_feed_overlay.offset_top = feed_top
		action_feed_overlay.offset_right = minf(360.0, vp.x * 0.44)
		action_feed_overlay.offset_bottom = feed_top + 140.0

	if action_history_drawer != null:
		var hw := minf(340.0, vp.x - 32.0)
		action_history_drawer.offset_left = -(hw + 16.0)
		action_history_drawer.offset_right = -16.0
		action_history_drawer.offset_bottom = minf(420.0, vp.y - 20.0)

	if standings_scroll != null:
		standings_scroll.custom_minimum_size = Vector2(minf(580.0, vp.x - 48.0), minf(165.0, vp.y * 0.28))

	if quick_drawer != null:
		var drawer_w := minf(330.0, vp.x - 32.0)
		quick_drawer.offset_left = -(drawer_w + 16.0)
		quick_drawer.offset_right = -16.0
		quick_drawer.offset_bottom = minf(530.0, vp.y - 20.0)

	var br_w := 180.0 if is_compact else 202.0
	if bottom_right_actions != null:
		bottom_right_actions.offset_left = -(br_w + 16.0)
		bottom_right_actions.offset_right = -16.0
	if hand_fan_root != null:
		var show_br := bottom_right_actions != null and bottom_right_actions.visible
		hand_fan_root.offset_right = -(br_w + 26.0) if show_br else 0.0

	if turn_hint_panel != null:
		var hint_w := minf(420.0, vp.x - 40.0)
		var hint_bottom := -210.0 if (hand_fan_root != null and hand_fan_root.visible) else -170.0
		turn_hint_panel.anchor_left = 0.5
		turn_hint_panel.anchor_right = 0.5
		turn_hint_panel.anchor_top = 1.0
		turn_hint_panel.anchor_bottom = 1.0
		turn_hint_panel.offset_left = -hint_w * 0.5
		turn_hint_panel.offset_right = hint_w * 0.5
		turn_hint_panel.offset_top = hint_bottom - 38.0
		turn_hint_panel.offset_bottom = hint_bottom

	if skip_overlay != null:
		var sk_w := minf(380.0, vp.x - 48.0)
		skip_overlay.anchor_left = 0.5
		skip_overlay.anchor_right = 0.5
		skip_overlay.anchor_top = 0.5
		skip_overlay.anchor_bottom = 0.5
		skip_overlay.offset_left = -sk_w * 0.5
		skip_overlay.offset_right = sk_w * 0.5
		skip_overlay.offset_top = -110.0
		skip_overlay.offset_bottom = 110.0

	if draw_counter_panel != null:
		draw_counter_panel.anchor_left = 0.5
		draw_counter_panel.anchor_right = 0.5
		draw_counter_panel.anchor_top = 0.0
		draw_counter_panel.anchor_bottom = 0.0
		draw_counter_panel.offset_left = -105.0
		draw_counter_panel.offset_right = 105.0
		draw_counter_panel.offset_top = 114.0
		draw_counter_panel.offset_bottom = 160.0

	if turn_timer_panel != null:
		turn_timer_panel.anchor_left = 0.5
		turn_timer_panel.anchor_right = 0.5
		turn_timer_panel.anchor_top = 0.0
		turn_timer_panel.anchor_bottom = 0.0
		turn_timer_panel.offset_left = -92.0
		turn_timer_panel.offset_right = 92.0
		turn_timer_panel.offset_top = 64.0
		turn_timer_panel.offset_bottom = 106.0

func _init_ux_polish_overlays() -> void:
	if hud_layer == null:
		return
	if skip_overlay == null:
		skip_overlay = PanelContainer.new()
		skip_overlay.name = "SkipOverlay"
		skip_overlay.visible = false
		skip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skip_overlay.z_index = 60
		skip_overlay.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.18, 0.05, 0.07, 0.94), Color(1.0, 0.36, 0.30, 0.96), 24, 22))
		var sk_vbox := VBoxContainer.new()
		sk_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		sk_vbox.add_theme_constant_override("separation", 6)
		sk_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_lbl := Label.new()
		icon_lbl.name = "SkipOverlayIconLabel"
		icon_lbl.text = "🚫"
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 84)
		icon_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.32, 1.0))
		icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sk_vbox.add_child(icon_lbl)
		skip_overlay_name_label = Label.new()
		skip_overlay_name_label.name = "SkipOverlayNameLabel"
		skip_overlay_name_label.text = ""
		skip_overlay_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		skip_overlay_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		skip_overlay_name_label.add_theme_font_size_override("font_size", 26)
		skip_overlay_name_label.add_theme_color_override("font_color", Color.WHITE)
		skip_overlay_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sk_vbox.add_child(skip_overlay_name_label)
		skip_overlay.add_child(sk_vbox)
		hud_layer.add_child(skip_overlay)

	if turn_hint_panel == null:
		turn_hint_panel = PanelContainer.new()
		turn_hint_panel.name = "TurnHintPanel"
		turn_hint_panel.visible = false
		turn_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		turn_hint_panel.z_index = 25
		turn_hint_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.08, 0.11, 0.17, 0.90), Color(1.0, 0.72, 0.25, 0.85), 999, 10))
		turn_hint_label = Label.new()
		turn_hint_label.name = "TurnHintLabel"
		turn_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		turn_hint_label.add_theme_font_size_override("font_size", 14)
		turn_hint_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55, 1.0))
		turn_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		turn_hint_panel.add_child(turn_hint_label)
		hud_layer.add_child(turn_hint_panel)

	if draw_counter_panel == null:
		draw_counter_panel = PanelContainer.new()
		draw_counter_panel.name = "DrawCounterPanel"
		draw_counter_panel.visible = false
		draw_counter_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		draw_counter_panel.z_index = 45
		draw_counter_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.24, 0.07, 0.09, 0.94), Color(1.0, 0.42, 0.30, 0.95), 999, 12))
		draw_counter_label = Label.new()
		draw_counter_label.name = "DrawCounterLabel"
		draw_counter_label.text = "+1 / 2"
		draw_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		draw_counter_label.add_theme_font_size_override("font_size", 20)
		draw_counter_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55, 1.0))
		draw_counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		draw_counter_panel.add_child(draw_counter_label)
		hud_layer.add_child(draw_counter_panel)

	if turn_timer_panel == null:
		turn_timer_panel = PanelContainer.new()
		turn_timer_panel.name = "TurnTimerPanel"
		turn_timer_panel.visible = false
		turn_timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		turn_timer_panel.z_index = 30
		turn_timer_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.06, 0.09, 0.15, 0.90), Color(0.35, 0.72, 1.0, 0.75), 999, 8))
		var t_vbox := VBoxContainer.new()
		t_vbox.add_theme_constant_override("separation", 3)
		t_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		turn_timer_label = Label.new()
		turn_timer_label.name = "TurnTimerLabel"
		turn_timer_label.text = "⏱ 30s"
		turn_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		turn_timer_label.add_theme_font_size_override("font_size", 13)
		turn_timer_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
		turn_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_vbox.add_child(turn_timer_label)
		turn_timer_bar = ProgressBar.new()
		turn_timer_bar.name = "TurnTimerBar"
		turn_timer_bar.show_percentage = false
		turn_timer_bar.min_value = 0.0
		turn_timer_bar.max_value = 100.0
		turn_timer_bar.value = 100.0
		turn_timer_bar.custom_minimum_size = Vector2(140.0, 5.0)
		turn_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_vbox.add_child(turn_timer_bar)
		turn_timer_panel.add_child(t_vbox)
		hud_layer.add_child(turn_timer_panel)

	var turn_pill := get_node_or_null("HudLayer/TopLeftBar/TurnPill") as PanelContainer
	if turn_pill != null and _turn_pill_fuse == null:
		_turn_pill_fuse = TurnFuseBorderScript.new()
		_turn_pill_fuse.corner_radius = 18.0
		_turn_pill_fuse.line_width = 3.2
		turn_pill.add_child(_turn_pill_fuse)

	var drawer_box := get_node_or_null("HudLayer/QuickSettingsDrawer/DrawerBox") as VBoxContainer
	if drawer_box != null and _quick_timer_option == null:
		var t_row := HBoxContainer.new()
		t_row.name = "TurnTimerRow"
		t_row.add_theme_constant_override("separation", 8)
		var t_lbl := Label.new()
		t_lbl.text = "⏱ Zug-Limit"
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_row.add_child(t_lbl)
		_quick_timer_option = OptionButton.new()
		_quick_timer_option.name = "TurnTimerOption"
		_quick_timer_option.custom_minimum_size = Vector2(130, 28)
		var timer_presets := [["Aus", "0"], ["15s", "15"], ["20s", "20"], ["30s", "30"], ["45s", "45"], ["60s", "60"]]
		for ti in range(timer_presets.size()):
			_quick_timer_option.add_item(str(timer_presets[ti][0]), ti)
			_quick_timer_option.set_item_metadata(ti, str(timer_presets[ti][1]))
		_quick_timer_option.item_selected.connect(func(sel_i: int):
			var lim := float(str(_quick_timer_option.get_item_metadata(sel_i)))
			turn_time_limit_sec = maxf(0.0, lim)
			_turn_time_left = turn_time_limit_sec
			_turn_timer_sig = ""
			if cartridge != null:
				var p_st: Dictionary = cartridge.get_public_state()
				_emit_turn_timer_sync(int(p_st.get("current_turn_seat", 0)) if turn_time_limit_sec > 0.0 else -1)
			_update_turn_timer_visual()
		)
		t_row.add_child(_quick_timer_option)
		drawer_box.add_child(t_row)

func _set_rel_text(rel_path: String, key: String, params: Dictionary = {}) -> void:
	var n = get_node_or_null(rel_path)
	if n != null and "text" in n:
		n.text = I18nServiceScript.t(key, params)

func apply_language() -> void:
	_set_rel_text("HudLayer/TopLeftBar/BackButton", "hud.hub_btn")
	if rules_btn != null:
		rules_btn.text = I18nServiceScript.t("ui.rules.btn")
	_set_rel_text("HudLayer/TopRightControls/SettingsToggleBtn", "hud.options_btn")
	_set_rel_text("HudLayer/QuickSettingsDrawer/DrawerBox/DrawerTitle", "hud.drawer_title")
	_set_rel_text("HudLayer/QuickSettingsDrawer/DrawerBox/ViewModeRow/Lbl", "settings.view_mode")
	_set_rel_text("HudLayer/QuickSettingsDrawer/DrawerBox/SkinRow/Lbl", "settings.card_skin")
	_set_rel_text("HudLayer/QuickSettingsDrawer/DrawerBox/ThemeRow/Lbl", "settings.table_theme")
	_set_rel_text("HudLayer/QuickSettingsDrawer/DrawerBox/SpeedRow/Lbl", "settings.bot_speed")
	_set_rel_text("HudLayer/QuickSettingsDrawer/DrawerBox/QualityRow/Lbl", "settings.quality")
	if reduced_motion_btn != null:
		reduced_motion_btn.text = I18nServiceScript.t("settings.reduced_motion")
	_set_rel_text("HudLayer/ActionHistoryDrawer/HistoryBox/HistoryTitle", "feed.history_title")
	_set_rel_text("LeaveConfirmDialog/Center/Card/Box/Title", "hud.leave_confirm_title")
	_set_rel_text("LeaveConfirmDialog/Center/Card/Box/Body", "hud.leave_confirm_body")
	if cancel_leave_btn != null:
		cancel_leave_btn.text = I18nServiceScript.t("hud.leave_cancel")
	if confirm_leave_btn != null:
		confirm_leave_btn.text = I18nServiceScript.t("hud.leave_confirm_btn")
	if uno_call_btn != null:
		uno_call_btn.text = I18nServiceScript.t("hud.call_last")
	if catch_uno_btn != null:
		catch_uno_btn.text = I18nServiceScript.t("hud.catch_uno_btn")
	if challenge_p4_btn != null:
		challenge_p4_btn.text = I18nServiceScript.t("hud.challenge_p4_btn")
	if sort_hand_btn != null:
		sort_hand_btn.text = I18nServiceScript.t("hud.sort_btn")
	if shuffle_hand_btn != null:
		shuffle_hand_btn.text = I18nServiceScript.t("hud.shuffle_btn")
	if close_challenge_btn != null:
		close_challenge_btn.text = I18nServiceScript.t("hud.challenge_close_btn")
	_set_rel_text("HudLayer/BottomRightActions/EmoteRow/EmoteTapBtn", "hud.knock_btn")
	_set_rel_text("HudLayer/BottomRightActions/EmoteRow/EmoteNiceBtn", "hud.nice_btn")
	_set_rel_text("CurtainOverlay/CurtainBox/CurtainHint", "hud.curtain_hint")
	_set_rel_text("CurtainOverlay/CurtainBox/RevealButton", "hud.curtain_reveal")
	_set_rel_text("RoundOverOverlay/RoundBox/Actions/PlayAgainBtn", "hud.play_again")
	_set_rel_text("RoundOverOverlay/RoundBox/Actions/BackHubBtn", "hud.back_hub")
	if view_mode_quick_btn != null:
		view_mode_quick_btn.text = I18nServiceScript.t("hud.view_prefix", {"mode": VIEW_MODE_LABELS.get(active_view_mode, "Full 3D")})
	if cartridge != null:
		refresh_display()
	apply_responsive_hud()

func _apply_hud_accent_styles() -> void:
	var pal := UIThemeScript.get_palette(active_ui_style)
	var hud_bg := Color(0.055, 0.075, 0.125, 0.88)
	var hud_border := Color(1.0, 1.0, 1.0, 0.14)
	var accent_c: Color = pal["accent"]
	for pill_path in [
		"HudLayer/TopLeftBar/TurnPill",
		"HudLayer/TopLeftBar/StatusPill",
		"HudLayer/HostRosterPanel",
		"HudLayer/EmoteToast",
		"HudLayer/TableQrBadge"
	]:
		var p_node = get_node_or_null(pill_path)
		if p_node is PanelContainer:
			p_node.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(hud_bg, hud_border, 999 if "Pill" in pill_path else 16, 10))
	if quick_drawer != null:
		quick_drawer.add_theme_stylebox_override("panel", UIThemeScript.make_modal_panel(active_ui_style))
	if action_history_drawer != null:
		action_history_drawer.add_theme_stylebox_override("panel", UIThemeScript.make_modal_panel(active_ui_style))
	if leave_confirm_dialog != null:
		leave_confirm_dialog.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.02, 0.03, 0.06, 0.78), Color.TRANSPARENT, 0, 16))
		var l_card := leave_confirm_dialog.get_node_or_null("Center/Card") as PanelContainer
		if l_card != null:
			l_card.add_theme_stylebox_override("panel", UIThemeScript.make_modal_panel(active_ui_style, 22))
	if confirm_leave_btn != null:
		UIThemeScript.apply_primary_button(confirm_leave_btn, active_ui_style)
	if cancel_leave_btn != null:
		UIThemeScript.apply_secondary_button(cancel_leave_btn, active_ui_style)
	for btn_path in [
		"HudLayer/TopLeftBar/BackButton",
		"HudLayer/TopRightControls/RulesBtn",
		"HudLayer/TopRightControls/ViewModeQuickBtn",
		"HudLayer/TopRightControls/SettingsToggleBtn",
		"HudLayer/TopRightControls/HistoryBtn",
		"HudLayer/BottomRightActions/DrawPileBtn",
		"HudLayer/BottomRightActions/HandToolsRow/SortHandBtn",
		"HudLayer/BottomRightActions/HandToolsRow/ShuffleHandBtn",
		"HudLayer/BottomRightActions/EmoteRow/EmoteTapBtn",
		"HudLayer/BottomRightActions/EmoteRow/EmoteNiceBtn"
	]:
		var b_node = get_node_or_null(btn_path)
		if b_node is Button:
			b_node.add_theme_stylebox_override("normal", UIThemeScript.make_pill_button(hud_bg, hud_border, 999, 14, 8))
			b_node.add_theme_stylebox_override("hover", UIThemeScript.make_pill_button(Color(0.14, 0.18, 0.28, 0.96), accent_c, 999, 14, 8))
	if uno_call_btn != null:
		uno_call_btn.add_theme_stylebox_override("normal", UIThemeScript.make_accent_button(Color(0.92, 0.30, 0.16, 0.96), Color(1.0, 0.85, 0.25, 0.95), 24))
		uno_call_btn.add_theme_stylebox_override("hover", UIThemeScript.make_accent_button(Color(1.0, 0.38, 0.20, 1.0), Color.WHITE, 24))
	if catch_uno_btn != null:
		catch_uno_btn.add_theme_stylebox_override("normal", UIThemeScript.make_accent_button(Color(0.86, 0.56, 0.10, 0.96), Color(1.0, 0.90, 0.35, 0.95), 14))
	if challenge_p4_btn != null:
		challenge_p4_btn.add_theme_stylebox_override("normal", UIThemeScript.make_accent_button(Color(0.68, 0.20, 0.86, 0.96), Color(1.0, 0.55, 0.95, 0.95), 14))
	if center_reaction_panel != null:
		center_reaction_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.05, 0.07, 0.14, 0.92), Color(1.0, 0.78, 0.20, 0.95), 14, 14))
	if catch_uno_popup_btn != null:
		catch_uno_popup_btn.add_theme_stylebox_override("normal", UIThemeScript.make_accent_button(Color(0.88, 0.56, 0.10, 0.96), Color(1.0, 0.90, 0.35, 0.95), 12))
	if jump_in_popup_btn != null:
		jump_in_popup_btn.add_theme_stylebox_override("normal", UIThemeScript.make_accent_button(Color(0.14, 0.62, 0.92, 0.96), Color(0.55, 0.92, 1.0, 0.95), 12))
	if challenge_p4_popup_btn != null:
		challenge_p4_popup_btn.add_theme_stylebox_override("normal", UIThemeScript.make_accent_button(Color(0.68, 0.20, 0.86, 0.96), Color(1.0, 0.55, 0.95, 0.95), 12))
	if skip_banner_panel != null:
		skip_banner_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.45, 0.10, 0.12, 0.92), Color(1.0, 0.45, 0.35, 0.95), 10, 12))
	if curtain_overlay != null:
		curtain_overlay.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.03, 0.04, 0.09, 0.96), UIThemeScript.COL_BORDER_GOLD, 0, 24))
	if round_over_overlay != null:
		round_over_overlay.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.04, 0.06, 0.12, 0.92), UIThemeScript.COL_BORDER_GOLD, 0, 24))
	if challenge_reveal_overlay != null:
		challenge_reveal_overlay.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.04, 0.06, 0.12, 0.94), Color(0.75, 0.35, 1.0, 0.85), 0, 24))

func _process(delta: float) -> void:
	if direction_ring_3d != null and is_instance_valid(direction_ring_3d):
		var ring_speed := 0.25 if reduced_motion else (0.95 + _atmosphere_pulse_power * 2.4)
		direction_ring_3d.rotate_y(-float(_turn_direction) * delta * ring_speed)
	if _atmosphere_pulse_power > 0.0:
		_atmosphere_pulse_power = maxf(0.0, _atmosphere_pulse_power - delta * 1.8)
	_animate_3d_player_hand_hover(delta)
	_tick_reaction_timer(delta)
	_tick_turn_timer(delta)
	tick_action_feed(delta)
	if _skip_banner_time_left > 0.0:
		_skip_banner_time_left = maxf(0.0, _skip_banner_time_left - delta)
		if _skip_banner_time_left <= 0.0:
			if skip_banner_panel != null:
				skip_banner_panel.visible = false
			if skip_overlay != null:
				skip_overlay.visible = false
			_last_skipped_seat = -1

func _animate_3d_player_hand_hover(delta: float) -> void:
	if _player_3d_cards.is_empty():
		return
	var lerp_w = clampf(delta * 16.0, 0.0, 1.0)
	for i in range(_player_3d_cards.size()):
		var entry = _player_3d_cards[i]
		var node: Node3D = entry.get("node", null)
		if node == null or not is_instance_valid(node):
			continue
		var is_hov = (i == _hovered_3d_index)
		var is_play = bool(entry.get("playable", false))
		var base_pos: Vector3 = entry["base_pos"]
		var base_scale: Vector3 = entry["base_scale"]
		var lift_y = 0.045 if (is_hov and is_play) else (0.022 if is_hov else (0.012 if is_play else 0.0))
		var pop_z = 0.032 if (is_hov and is_play) else (0.016 if is_hov else 0.0)
		var x_part = 0.0
		if _hovered_3d_index >= 0 and not is_hov:
			var d_idx = i - _hovered_3d_index
			if absi(d_idx) <= 3:
				x_part = signf(float(d_idx)) * (0.028 / float(absi(d_idx)))
		var target_pos = base_pos + Vector3(x_part, lift_y, pop_z)
		var target_rot = entry["base_rot"]
		var target_scale = base_scale * (1.12 if (is_hov and is_play) else (1.05 if is_hov else 1.0))
		if _drag_3d_active and i == _drag_3d_idx and is_play:
			var d := _drag_3d_cur_pos - _drag_3d_start_pos
			target_pos = base_pos + Vector3(clampf(d.x * 0.0018, -0.32, 0.32), clampf(-d.y * 0.0012, 0.02, 0.22), clampf(d.y * 0.0015, -0.26, 0.06))
			target_rot = entry["base_rot"] + Vector3(0.0, clampf(-d.x * 0.08, -22.0, 22.0), clampf(-d.x * 0.05, -15.0, 15.0))
			target_scale = base_scale * 1.15
		node.position = node.position.lerp(target_pos, lerp_w)
		node.rotation_degrees = node.rotation_degrees.lerp(target_rot, lerp_w)
		node.scale = node.scale.lerp(target_scale, lerp_w)

func _init_drawer_controls() -> void:
	if view_mode_option != null:
		view_mode_option.clear()
		view_mode_option.add_item("Full 3D (Immersive)", 0)
		view_mode_option.set_item_metadata(0, "full_3d")
		view_mode_option.add_item("Hybrid 3D + 2.5D Fächer", 1)
		view_mode_option.set_item_metadata(1, "hybrid_25d")
		view_mode_option.add_item("Clean 2.5D (Low-Spec)", 2)
		view_mode_option.set_item_metadata(2, "clean_25d")

	if skin_option != null:
		skin_option.clear()
		skin_option.add_item("Classic Arcade", 0)
		skin_option.set_item_metadata(0, "classic_arcade")
		skin_option.add_item("Minimal Dark", 1)
		skin_option.set_item_metadata(1, "minimal_dark")

	if theme_option != null:
		theme_option.clear()
		theme_option.add_item("Arcade PS5", 0)
		theme_option.set_item_metadata(0, "arcade_ps5")
		theme_option.add_item("Cozy Wood", 1)
		theme_option.set_item_metadata(1, "cozy_wood")
		theme_option.add_item("Clean 2.5D", 2)
		theme_option.set_item_metadata(2, "clean_25d")

	if speed_option != null:
		speed_option.clear()
		speed_option.add_item("Normal (0.7s)", 0)
		speed_option.set_item_metadata(0, "normal")
		speed_option.add_item("Schnell (0.25s)", 1)
		speed_option.set_item_metadata(1, "fast")
		speed_option.add_item("Sofort (0s)", 2)
		speed_option.set_item_metadata(2, "instant")

	if quality_option != null:
		quality_option.clear()
		quality_option.add_item("High", 0)
		quality_option.set_item_metadata(0, "high")
		quality_option.add_item("Medium", 1)
		quality_option.set_item_metadata(1, "medium")
		quality_option.add_item("Low", 2)
		quality_option.set_item_metadata(2, "low")

	if colorblind_btn != null:
		colorblind_btn.set_pressed_no_signal(colorblind_mode)
	if reduced_motion_btn != null:
		reduced_motion_btn.set_pressed_no_signal(reduced_motion)

func _wire_step2_hud_controls() -> void:
	if history_btn != null and not history_btn.pressed.is_connected(_on_history_toggle_pressed):
		history_btn.pressed.connect(_on_history_toggle_pressed)
	if cancel_leave_btn != null and not cancel_leave_btn.pressed.is_connected(cancel_leave_to_hub):
		cancel_leave_btn.pressed.connect(cancel_leave_to_hub)
	if confirm_leave_btn != null and not confirm_leave_btn.pressed.is_connected(confirm_leave_to_hub):
		confirm_leave_btn.pressed.connect(confirm_leave_to_hub)
	if reduced_motion_btn != null and not reduced_motion_btn.toggled.is_connected(_on_reduced_motion_toggled):
		reduced_motion_btn.toggled.connect(_on_reduced_motion_toggled)
	if sfx_slider != null:
		if sfx_player != null:
			sfx_slider.set_value_no_signal(sfx_player.get_sfx_volume() * 100.0)
		if not sfx_slider.value_changed.is_connected(_on_quick_sfx_volume_changed):
			sfx_slider.value_changed.connect(_on_quick_sfx_volume_changed)
	if sfx_mute_btn != null:
		if sfx_player != null:
			var sm: bool = bool(sfx_player.is_sfx_muted())
			sfx_mute_btn.set_pressed_no_signal(sm)
			sfx_mute_btn.text = "🔇" if sm else "🔊"
		if not sfx_mute_btn.toggled.is_connected(_on_quick_sfx_mute_toggled):
			sfx_mute_btn.toggled.connect(_on_quick_sfx_mute_toggled)
	if music_slider != null:
		if sfx_player != null:
			music_slider.set_value_no_signal(float(sfx_player.get_music_volume()) * 100.0)
		if not music_slider.value_changed.is_connected(_on_quick_music_volume_changed):
			music_slider.value_changed.connect(_on_quick_music_volume_changed)
	if music_mute_btn != null:
		if sfx_player != null:
			var mm: bool = bool(sfx_player.is_music_muted())
			music_mute_btn.set_pressed_no_signal(mm)
			music_mute_btn.text = "🔇" if mm else "🎵"
		if not music_mute_btn.toggled.is_connected(_on_quick_music_mute_toggled):
			music_mute_btn.toggled.connect(_on_quick_music_mute_toggled)

func _on_history_toggle_pressed() -> void:
	if action_history_drawer != null:
		action_history_drawer.visible = not action_history_drawer.visible
		if action_history_drawer.visible and quick_drawer != null:
			quick_drawer.visible = false
		_render_action_history_drawer()

func _on_reduced_motion_toggled(toggled_on: bool) -> void:
	apply_reduced_motion(toggled_on)
	var prof_svc = ProfileServiceScript.new()
	prof_svc.update_profile({ "reduced_motion": reduced_motion })

func apply_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	if reduced_motion_btn != null:
		reduced_motion_btn.set_pressed_no_signal(reduced_motion)
	if color_wheel != null and "reduced_motion" in color_wheel:
		color_wheel.reduced_motion = reduced_motion
	if animator != null and animator.has_method("set_reduced_motion"):
		animator.set_reduced_motion(reduced_motion)

func _on_quick_sfx_volume_changed(val: float) -> void:
	var lin := clampf(val / 100.0, 0.0, 1.0)
	if sfx_player != null:
		sfx_player.set_sfx_volume(lin)
	var prof_svc = ProfileServiceScript.new()
	prof_svc.update_profile({ "sfx_volume": lin })

func _on_quick_sfx_mute_toggled(muted: bool) -> void:
	if sfx_player != null:
		sfx_player.set_sfx_muted(muted)
	if sfx_mute_btn != null:
		sfx_mute_btn.text = "🔇" if muted else "🔊"
	var prof_svc = ProfileServiceScript.new()
	prof_svc.update_profile({ "sfx_muted": muted })

func _on_quick_music_volume_changed(val: float) -> void:
	var lin := clampf(val / 100.0, 0.0, 1.0)
	if sfx_player != null:
		sfx_player.set_music_volume(lin)
	var prof_svc = ProfileServiceScript.new()
	prof_svc.update_profile({ "music_volume": lin })

func _on_quick_music_mute_toggled(muted: bool) -> void:
	if sfx_player != null:
		sfx_player.set_music_muted(muted)
	if music_mute_btn != null:
		music_mute_btn.text = "🔇" if muted else "🎵"
	var prof_svc = ProfileServiceScript.new()
	prof_svc.update_profile({ "music_muted": muted })

func configure_match(options: Dictionary = {}) -> void:
	_match_gen_id += 1
	_bot_sequence_running = false
	if _bot_turn_timer != null:
		_bot_turn_timer.stop()
	_last_options = options.duplicate(true)
	match_mode = str(options.get("mode", "solo"))

	var theme_id = str(options.get("theme", active_theme_id))
	var quality = str(options.get("quality", active_quality_preset))
	var view_m = str(options.get("view_mode", active_view_mode))
	var skin_m = str(options.get("card_skin", active_card_skin))
	var speed_m = str(options.get("bot_speed", active_bot_speed))
	active_location_id = str(options.get("location_id", active_location_id))
	active_jukebox_mode = str(options.get("jukebox_mode", active_jukebox_mode))
	if options.has("ui_style"):
		active_ui_style = UIThemeScript.normalize_style_id(str(options.get("ui_style", active_ui_style)))
		theme = UIThemeScript.create_theme(active_ui_style)
		_apply_hud_accent_styles()
	if _keybind_svc != null and options.has("keybinds") and options["keybinds"] is Dictionary:
		_keybind_svc.load_from_dict(options["keybinds"])
	active_bot_difficulty = str(options.get("bot_difficulty", active_bot_difficulty)).to_lower().strip_edges()
	if not (active_bot_difficulty in ["easy", "normal", "hard", "tactical"]):
		active_bot_difficulty = "normal"
	var rules = options.get("rules", {})

	if options.has("colorblind_mode"):
		colorblind_mode = bool(options["colorblind_mode"])
		if colorblind_btn != null:
			colorblind_btn.set_pressed_no_signal(colorblind_mode)
	if options.has("reduced_motion"):
		apply_reduced_motion(bool(options["reduced_motion"]))
	swipe_throw_enabled = bool(options.get("swipe_throw_enabled", true))

	cartridge = UnoCartridgeScript.new()
	var players: Array[Dictionary] = []
	var explicit_roster = options.get("players_roster", options.get("players", []))
	if explicit_roster is Array and not explicit_roster.is_empty():
		for i in range(explicit_roster.size()):
			var p = explicit_roster[i]
			if p is Dictionary:
				var copy_p = p.duplicate(true)
				if not copy_p.has("seat"):
					copy_p["seat"] = i
				if not copy_p.has("player_id"):
					copy_p["player_id"] = "p%d" % i
				players.append(copy_p)
	elif options.has("human_names") and options["human_names"] is Array and not options["human_names"].is_empty():
		var h_names: Array = options["human_names"]
		var b_count = maxi(0, int(options.get("bot_count", 0)))
		var seat_i = 0
		for hn in h_names:
			players.append({
				"player_id": "p%d" % seat_i,
				"seat": seat_i,
				"name": str(hn),
				"is_bot": false,
				"is_remote": false
			})
			seat_i += 1
		for bi in range(b_count):
			players.append({
				"player_id": "p%d" % seat_i,
				"seat": seat_i,
				"name": "Bot %d" % (bi + 1),
				"is_bot": true,
				"is_remote": false
			})
			seat_i += 1
	elif match_mode == "pass_and_play":
		var p_count = maxi(2, int(options.get("player_count", 2)))
		var bot_c = maxi(0, int(options.get("bot_count", 0)))
		for i in range(p_count):
			players.append({
				"player_id": "p%d" % i,
				"seat": i,
				"name": "Spieler %d" % (i + 1),
				"is_bot": false,
				"is_remote": false
			})
		for bi in range(bot_c):
			var s_idx = players.size()
			players.append({
				"player_id": "p%d" % s_idx,
				"seat": s_idx,
				"name": "Bot %d" % (bi + 1),
				"is_bot": true,
				"is_remote": false
			})
	else:
		var total_count = maxi(2, int(options.get("player_count", 4)))
		players.append({
			"player_id": "p0",
			"seat": 0,
			"name": str(options.get("player_name", "Du")),
			"is_bot": false,
			"is_remote": false
		})
		for i in range(1, total_count):
			players.append({
				"player_id": "p%d" % i,
				"seat": i,
				"name": "Bot %d" % i,
				"is_bot": true,
				"is_remote": false
			})

	if players.size() < 2:
		var bot_idx = players.size()
		players.append({ "player_id": "p%d" % bot_idx, "seat": bot_idx, "name": "Bot 1", "is_bot": true, "is_remote": false })

	_local_human_ids.clear()
	for p in players:
		if not bool(p.get("is_bot", false)) and not bool(p.get("is_remote", false)):
			_local_human_ids.append(str(p.get("player_id", "")))

	var match_seed = int(options.get("seed", Time.get_unix_time_from_system()))
	cartridge.init_match("match_ui_%d" % match_seed, players, rules if rules is Dictionary else {}, match_seed)
	cartridge.start_round()

	current_player_id = _local_human_ids[0] if not _local_human_ids.is_empty() else str(players[0].get("player_id", "p0"))
	_last_revealed_human_id = current_player_id
	pending_wild_card_id = ""
	_hovered_3d_index = -1
	_keyboard_selected_idx = -1
	_focused_hand_index = -1
	_reaction_time_left = 0.0
	_reaction_signature = ""
	_expired_reaction_signatures.clear()
	_pending_jump_in_card = {}
	_last_skipped_seat = -1
	_skip_banner_time_left = 0.0
	_draw_anim_until_ms = 0
	_draw_counter_gen += 1
	turn_time_limit_sec = maxf(0.0, float(options.get("turn_time_limit", rules.get("turn_time_limit", 0.0) if rules is Dictionary else 0.0)))
	_turn_time_left = turn_time_limit_sec
	_turn_timer_sig = ""
	_turn_timer_sync_accum = 0.0
	_sync_option_by_meta(_quick_timer_option, str(int(turn_time_limit_sec)))
	if draw_counter_panel != null:
		draw_counter_panel.visible = false
	if skip_banner_panel != null:
		skip_banner_panel.visible = false
	if skip_overlay != null:
		skip_overlay.visible = false
	if center_reaction_panel != null:
		center_reaction_panel.visible = false
	_round_recorded = false
	_match_start_unix = int(Time.get_unix_time_from_system())
	_round_metrics.clear()
	_turn_started_ms = Time.get_ticks_msec()
	_last_turn_actor_id = ""
	_action_feed_history.clear()
	_action_feed_toasts.clear()
	_last_atmosphere_color = str(cartridge.active_color).to_lower()
	_last_atmosphere_side = str(cartridge.active_side).to_lower()
	_last_atmosphere_dir = int(cartridge.direction)
	_atmosphere_pulse_power = 0.0
	init_rematch_ready(players)
	_render_action_feed_overlay()
	_render_action_history_drawer()
	if leave_confirm_dialog != null:
		leave_confirm_dialog.visible = false
	if action_history_drawer != null:
		action_history_drawer.visible = false

	if round_over_overlay != null:
		round_over_overlay.visible = false
	if challenge_reveal_overlay != null:
		challenge_reveal_overlay.visible = false
	if color_wheel != null:
		color_wheel.close_wheel()
	if quick_drawer != null:
		quick_drawer.visible = false

	if pass_and_play_ctrl != null:
		pass_and_play_ctrl.init_session(players, 0)
		if _local_human_ids.size() <= 1 or view_m == "table_role":
			pass_and_play_ctrl.request_reveal(str(players[0].get("player_id", "p0")))

	_update_table_qr_badge(options)
	set_bot_speed(speed_m)
	active_card_skin = CardTextureGenScript.normalize_skin(skin_m)
	_sync_option_by_meta(skin_option, active_card_skin)
	active_view_mode = view_m if view_m in VALID_VIEW_MODES else "full_3d"
	_explicit_match_started = false
	set_table_theme(theme_id)
	set_quality_preset(quality)
	set_view_mode(active_view_mode, true)
	_explicit_match_started = true
	if rules_btn != null:
		rules_btn.visible = not _get_active_rules_book().is_empty()
	if sfx_player != null:
		sfx_player.play_jukebox(active_jukebox_mode, active_location_id)
	if cartridge != null and not cartridge.is_round_over():
		var start_p = cartridge.get_player_by_seat(cartridge.current_turn_seat)
		if bool(start_p.get("is_bot", false)):
			_post_human_turn()

func _update_table_qr_badge(options: Dictionary) -> void:
	if table_qr_badge == null:
		return
	var join_url = str(options.get("join_url", ""))
	var pin = str(options.get("room_code", ""))
	if not join_url.is_empty() and table_qr_rect != null:
		table_qr_rect.texture = QRCodeScript.generate_texture(join_url, 4, 2)
		if table_qr_pin != null:
			table_qr_pin.text = "PIN: %s" % (pin if not pin.is_empty() else "LAN")
	else:
		if table_qr_pin != null:
			table_qr_pin.text = "TV-Tisch-Ansicht"

func set_view_mode(mode: String, allow_table_role: bool = false) -> void:
	var m = mode.to_lower().strip_edges()
	if not (m in VALID_VIEW_MODES):
		m = "full_3d"
	if m == "table_role" and not allow_table_role and _explicit_match_started and active_view_mode != "table_role":
		_sync_option_by_meta(view_mode_option, active_view_mode)
		_show_status_toast("TV-Tisch-Modus kann im laufenden Spiel nicht gewählt werden.")
		return
	active_view_mode = m

	_sync_option_by_meta(view_mode_option, active_view_mode)
	if view_mode_quick_btn != null:
		view_mode_quick_btn.text = I18nServiceScript.t("hud.view_prefix", {"mode": VIEW_MODE_LABELS.get(active_view_mode, "Full 3D")})

	var show_25d_fan = (active_view_mode == "hybrid_25d" or active_view_mode == "clean_25d")
	if hand_fan_root != null:
		hand_fan_root.visible = show_25d_fan
	if bottom_right_actions != null:
		bottom_right_actions.visible = (active_view_mode != "table_role")
	if table_qr_badge != null:
		table_qr_badge.visible = (active_view_mode == "table_role")

	if active_view_mode == "clean_25d" and active_theme_id != "clean_25d":
		set_table_theme("clean_25d")
	elif active_table_3d != null and active_table_3d.has_method("configure_for_player_count"):
		var count = cartridge.players.size() if cartridge != null else 4
		active_table_3d.configure_for_player_count(count, active_view_mode, active_view_mode == "table_role")

	refresh_display()
	apply_responsive_hud()

func set_card_skin(skin_id: String) -> void:
	active_card_skin = CardTextureGenScript.normalize_skin(skin_id)
	_sync_option_by_meta(skin_option, active_card_skin)
	_rebuild_draw_pile_3d_materials()
	refresh_display()

func set_bot_speed(speed_id: String) -> void:
	var s = speed_id.to_lower().strip_edges()
	if not (s in ["normal", "fast", "instant"]):
		s = "normal"
	active_bot_speed = s
	_sync_option_by_meta(speed_option, s)
	if animator != null:
		animator.set_speed_mode(s)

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
		discard_pile_3d_root = null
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
					var count = cartridge.players.size() if cartridge != null else 4
					active_table_3d.configure_for_player_count(count, active_view_mode, active_view_mode == "table_role")
				_setup_3d_table_elements()
				if cartridge != null:
					_sync_3d_table_state(cartridge.get_public_state(), cartridge.get_player_view(current_player_id))

func set_quality_preset(preset: String) -> void:
	var p := preset.to_lower().strip_edges()
	if not (p in ["low", "medium", "high"]):
		p = "high"
	active_quality_preset = p
	_sync_option_by_meta(quality_option, active_quality_preset)
	if active_table_3d != null and active_table_3d.has_method("apply_quality_preset"):
		active_table_3d.apply_quality_preset(active_quality_preset)
	if table_viewport != null:
		match active_quality_preset:
			"low":
				table_viewport.msaa_3d = Viewport.MSAA_DISABLED
				table_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
				table_viewport.scaling_3d_scale = 0.72
				table_viewport.positional_shadow_atlas_size = 512
			"medium":
				table_viewport.msaa_3d = Viewport.MSAA_2X
				table_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				table_viewport.scaling_3d_scale = 0.90
				table_viewport.positional_shadow_atlas_size = 2048
			_:
				table_viewport.msaa_3d = Viewport.MSAA_4X
				table_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				table_viewport.scaling_3d_scale = 1.0
				table_viewport.positional_shadow_atlas_size = 4096

func _sync_option_by_meta(opt: OptionButton, meta_val: String) -> void:
	if opt == null:
		return
	for i in range(opt.item_count):
		if str(opt.get_item_metadata(i)) == meta_val:
			opt.select(i)
			return

func _setup_3d_table_elements() -> void:
	if active_table_3d == null or CardMeshScene == null:
		return

	var draw_pos = Vector3(-0.145, 0.755, 0.0)
	var discard_pos = Vector3(0.145, 0.755, 0.0)
	if active_table_3d.has_method("get_draw_pile_position"):
		draw_pos = active_table_3d.get_draw_pile_position()
	if active_table_3d.has_method("get_discard_pile_position"):
		discard_pos = active_table_3d.get_discard_pile_position()

	# 1. Sleek Flat Animated Turn Direction Ring (single clean felt-flush ring + 6 directional chevron wedges)
	direction_ring_3d = Node3D.new()
	direction_ring_3d.name = "DirectionRing3D"
	direction_ring_3d.position = Vector3(0.0, draw_pos.y + 0.0015, 0.0)
	active_table_3d.add_child(direction_ring_3d)

	_ring_mesh_instance = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.365
	torus.outer_radius = 0.382
	torus.rings = 48
	torus.ring_segments = 8
	_ring_mesh_instance.mesh = torus
	_ring_mesh_instance.scale = Vector3(1.0, 0.18, 1.0)
	direction_ring_3d.add_child(_ring_mesh_instance)

	var chevron_count := 6
	for i in range(chevron_count):
		var angle = float(i) * TAU / float(chevron_count)
		var chevron_node := Node3D.new()
		chevron_node.name = "DirectionChevron_%d" % i
		chevron_node.position = Vector3(cos(angle) * 0.3735, 0.0005, sin(angle) * 0.3735)
		chevron_node.rotation_degrees = Vector3(0.0, -rad_to_deg(angle), 0.0)
		for wing_sign in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.024, 0.0022, 0.0065)
			wing.mesh = box
			wing.position = Vector3(wing_sign * 0.008, 0.0, -0.008)
			wing.rotation_degrees = Vector3(0.0, wing_sign * 34.0, 0.0)
			chevron_node.add_child(wing)
		direction_ring_3d.add_child(chevron_node)

	# 2. 3D Draw Pile Stack (textured card backs)
	draw_pile_3d_root = Node3D.new()
	draw_pile_3d_root.name = "DrawPile3DStack"
	draw_pile_3d_root.position = draw_pos
	active_table_3d.add_child(draw_pile_3d_root)

	for i in range(10):
		var stack_card = CardMeshScene.instantiate()
		if stack_card != null:
			stack_card.position = Vector3(0.0, 0.004 + float(i) * 0.0028, 0.0)
			stack_card.rotation_degrees = Vector3(0.0, float((i % 3) - 1) * 1.4, 180.0)
			stack_card.scale = Vector3.ONE * 2.15
			CardTextureGenScript.apply_card_materials_to_mesh(stack_card, { "masked": true }, active_card_skin, colorblind_mode, false)
			draw_pile_3d_root.add_child(stack_card)

	# 3. 3D Discard Pile Stack (dynamically rebuilt with actual played cards)
	discard_pile_3d_root = Node3D.new()
	discard_pile_3d_root.name = "DiscardPile3DStack"
	discard_pile_3d_root.position = discard_pos
	active_table_3d.add_child(discard_pile_3d_root)

	# 4. 3D Opponent Card Fans Root & Player 3D Hand Root
	opponent_hands_3d_root = Node3D.new()
	opponent_hands_3d_root.name = "OpponentHands3DRoot"
	active_table_3d.add_child(opponent_hands_3d_root)

	player_hand_3d_root = Node3D.new()
	player_hand_3d_root.name = "PlayerHand3DRoot"
	active_table_3d.add_child(player_hand_3d_root)

	# 5. Active Seat Spotlight & Floor Halo Ring
	seat_turn_beacon_3d = OmniLight3D.new()
	seat_turn_beacon_3d.name = "SeatTurnBeacon3D"
	seat_turn_beacon_3d.light_energy = 1.4
	seat_turn_beacon_3d.omni_range = 1.15
	seat_turn_beacon_3d.position = Vector3(0.0, 1.05, 0.52)
	active_table_3d.add_child(seat_turn_beacon_3d)

	seat_turn_halo_3d = MeshInstance3D.new()
	var halo = TorusMesh.new()
	halo.inner_radius = 0.058
	halo.outer_radius = 0.072
	halo.rings = 24
	halo.ring_segments = 10
	seat_turn_halo_3d.mesh = halo
	active_table_3d.add_child(seat_turn_halo_3d)

	_update_3d_discard_tint("wild")

func _is_flip_enabled() -> bool:
	if cartridge == null:
		return false
	return bool(cartridge.rules_config.get("expansion_flip", false)) or str(cartridge.active_side) == "dark"

func _rebuild_draw_pile_3d_materials() -> void:
	if draw_pile_3d_root == null:
		return
	var is_flip = _is_flip_enabled()
	var cur_side = str(cartridge.active_side) if cartridge != null else "light"
	var opp_draw: Dictionary = {}
	if is_flip:
		if cartridge != null and not cartridge.draw_pile.is_empty() and cartridge.draw_pile.back() is Dictionary:
			opp_draw = UnoRulesScript.get_opposite_side_card(cartridge.draw_pile.back(), cur_side)
		else:
			opp_draw = { "color": "pink" if cur_side == "light" else "red", "value": "flip" }
	for child in draw_pile_3d_root.get_children():
		CardTextureGenScript.apply_card_materials_to_mesh(child, { "masked": true }, active_card_skin, colorblind_mode, false, opp_draw)

func _sync_3d_table_state(pub_state: Dictionary, my_view: Dictionary) -> void:
	if active_table_3d == null or CardMeshScene == null:
		return

	_turn_direction = int(pub_state.get("direction", 1))
	var total_players = maxi(2, pub_state.get("players", []).size())
	var my_seat = int(my_view.get("my_seat", 0))
	if active_view_mode == "table_role":
		my_seat = 0
	var is_flip = _is_flip_enabled()
	var cur_side = str(pub_state.get("active_side", "light"))

	# 1. Scale Draw Pile Stack visibility & apply Flip opposite face when active
	if draw_pile_3d_root != null:
		var draw_count = int(pub_state.get("draw_pile_count", 0))
		var visible_layers = clampi(int(ceil(float(draw_count) / 12.0)), 1 if draw_count > 0 else 0, draw_pile_3d_root.get_child_count())
		var opp_draw: Dictionary = {}
		if is_flip:
			if cartridge != null and not cartridge.draw_pile.is_empty() and cartridge.draw_pile.back() is Dictionary:
				opp_draw = UnoRulesScript.get_opposite_side_card(cartridge.draw_pile.back(), cur_side)
			else:
				opp_draw = { "color": "pink" if cur_side == "light" else "red", "value": "flip" }
		for i in range(draw_pile_3d_root.get_child_count()):
			var child = draw_pile_3d_root.get_child(i)
			if child is Node3D:
				child.visible = (i < visible_layers)
				if child.visible:
					CardTextureGenScript.apply_card_materials_to_mesh(child, { "masked": true }, active_card_skin, colorblind_mode, false, opp_draw)

	# 2. Rebuild 3D Discard Stack from recent cards in cartridge.discard_pile
	if discard_pile_3d_root != null:
		for child in discard_pile_3d_root.get_children():
			discard_pile_3d_root.remove_child(child)
			child.queue_free()

		var pile: Array = cartridge.discard_pile if cartridge != null else []
		var start_idx = maxi(0, pile.size() - 6)
		var layer_i = 0
		for idx in range(start_idx, pile.size()):
			var c_data = pile[idx]
			if not (c_data is Dictionary):
				continue
			var card_3d = CardMeshScene.instantiate()
			if card_3d != null:
				var pl: Variant = c_data.get("placement", {})
				var off_x: float = 0.0
				var off_z: float = 0.0
				var yaw_ang: float = 0.0
				if pl is Dictionary and (pl.has("x") or pl.has("yaw_deg")):
					off_x = clampf(float(pl.get("x", 0.0)), -0.042, 0.042)
					off_z = clampf(float(pl.get("z", 0.0)), -0.032, 0.032)
					yaw_ang = clampf(float(pl.get("yaw_deg", 0.0)), -22.0, 22.0)
				else:
					yaw_ang = float(((idx * 37) % 25) - 12)
					off_x = float(((idx * 17) % 11) - 5) * 0.0020
					off_z = float(((idx * 23) % 11) - 5) * 0.0018
				card_3d.position = Vector3(off_x, 0.004 + float(layer_i) * 0.0032, off_z)
				card_3d.rotation_degrees = Vector3(0.0, yaw_ang, 0.0)
				card_3d.scale = Vector3.ONE * 2.15
				var eff_col_3d := str(pub_state.get("active_color", "")).to_lower()
				var card_for_tex: Dictionary = c_data
				if idx == pile.size() - 1 and str(c_data.get("color", "")) in ["wild", "special", "colorless"] and not eff_col_3d.is_empty():
					card_for_tex = c_data.duplicate(true)
					card_for_tex["chosen_color"] = eff_col_3d
				var opp_discard = UnoRulesScript.get_opposite_side_card(c_data, cur_side) if is_flip else {}
				CardTextureGenScript.apply_card_materials_to_mesh(card_3d, card_for_tex, active_card_skin, colorblind_mode, true, opp_discard)
				discard_pile_3d_root.add_child(card_3d)
				layer_i += 1

	# 3. 3D Opponent Card Fans around the stadium table
	if opponent_hands_3d_root != null:
		for child in opponent_hands_3d_root.get_children():
			opponent_hands_3d_root.remove_child(child)
			child.queue_free()

		var players_list = pub_state.get("players", [])
		var max_fan_cards = 8
		if is_flip:
			max_fan_cards = 20 if total_players <= 4 else (12 if total_players <= 8 else 8)
		else:
			max_fan_cards = 5 if total_players > 10 else 8
		var opp_scale = 1.45 if total_players > 10 else 1.85
		for p in players_list:
			var seat_idx = int(p.get("seat", 0))
			if active_view_mode != "table_role" and seat_idx == my_seat:
				continue

			var seat_pos = _get_seat_3d_anchor(seat_idx, total_players, my_seat)
			var fan_holder = Node3D.new()
			fan_holder.name = "SeatFan_%d" % seat_idx
			fan_holder.position = seat_pos
			var dir_to_center = Vector3(0.0, seat_pos.y, 0.0) - seat_pos
			if not dir_to_center.is_zero_approx():
				fan_holder.transform.basis = Basis.looking_at(dir_to_center.normalized(), Vector3.UP)
			opponent_hands_3d_root.add_child(fan_holder)

			var vis_backs: Array = p.get("visible_backs", []) if p.get("visible_backs") is Array else []
			var opp_real_hand: Array = []
			if is_flip and vis_backs.is_empty() and cartridge != null:
				var p_obj = cartridge.get_player_by_seat(seat_idx)
				var p_id = str(p_obj.get("player_id", ""))
				opp_real_hand = cartridge.player_hands.get(p_id, [])

			var c_count = clampi(int(p.get("card_count", 0)), 0, max_fan_cards)
			var base_spacing = 0.036 if total_players > 10 else 0.048
			var spacing = minf(base_spacing, 0.44 / float(maxi(1, c_count))) if c_count > 9 else base_spacing
			for c_idx in range(c_count):
				var card_3d = CardMeshScene.instantiate()
				if card_3d != null:
					var offset_norm = float(c_idx) - float(maxi(0, c_count - 1)) * 0.5
					card_3d.position = Vector3(offset_norm * spacing, 0.055, abs(offset_norm) * 0.005)
					card_3d.transform.basis = Basis(Vector3.RIGHT, deg_to_rad(64.0)) * Basis(Vector3.UP, deg_to_rad(-offset_norm * (2.6 if c_count > 10 else 4.5)))
					card_3d.scale = Vector3.ONE * opp_scale
					var opp_back: Dictionary = {}
					if is_flip:
						if c_idx < vis_backs.size() and vis_backs[c_idx] is Dictionary:
							opp_back = vis_backs[c_idx]
						elif c_idx < opp_real_hand.size() and opp_real_hand[c_idx] is Dictionary:
							opp_back = UnoRulesScript.get_opposite_side_card(opp_real_hand[c_idx], cur_side)
						else:
							opp_back = { "color": "pink" if cur_side == "light" else "red", "value": "1" }
					CardTextureGenScript.apply_card_materials_to_mesh(card_3d, { "masked": true }, active_card_skin, colorblind_mode, false, opp_back)
					fan_holder.add_child(card_3d)

	# 4. 3D Local Player Hand Arc (in Full 3D mode)
	_rebuild_player_hand_3d(my_view, total_players, my_seat, cur_side)

	# 5. Move Active Seat Spotlight & Halo
	var active_seat = int(pub_state.get("current_turn_seat", 0))
	var target_seat_pos = _get_seat_3d_anchor(active_seat, total_players, my_seat)
	if seat_turn_beacon_3d != null:
		seat_turn_beacon_3d.position = target_seat_pos + Vector3(0.0, 0.34, 0.0)
	if seat_turn_halo_3d != null:
		seat_turn_halo_3d.position = target_seat_pos + Vector3(0.0, 0.004, 0.0)

func _rebuild_player_hand_3d(my_view: Dictionary, total_players: int, my_seat: int, cur_side: String = "light") -> void:
	_player_3d_cards.clear()
	if player_hand_3d_root == null:
		return
	for child in player_hand_3d_root.get_children():
		player_hand_3d_root.remove_child(child)
		child.queue_free()

	if active_view_mode != "full_3d":
		return

	var table_scale = active_table_3d.get_table_scale() if (active_table_3d != null and active_table_3d.has_method("get_table_scale")) else 1.0
	var hand_cam_scale = lerpf(1.0, table_scale, 0.45)
	var seat0_pos = _get_seat_3d_anchor(my_seat, total_players, my_seat)
	var hand_cards: Array = my_view.get("hand", [])
	var hand_len = hand_cards.size()
	if hand_len == 0:
		return

	var is_flip = _is_flip_enabled()
	var max_span = 1.06 * minf(table_scale, 1.85)
	var spacing = minf(0.102 * hand_cam_scale, max_span / float(maxi(1, hand_len)))
	var card_scale_val = clampf(2.25 - float(maxi(0, hand_len - 10)) * 0.045, 1.45, 2.25) * hand_cam_scale

	var is_my_turn := bool(my_view.get("is_my_turn", false))
	for idx in range(hand_len):
		var c_data = hand_cards[idx]
		if not (c_data is Dictionary):
			continue
		var c_node = CardMeshScene.instantiate()
		if c_node == null:
			continue

		var off = float(idx) - float(hand_len - 1) * 0.5
		var is_masked = bool(c_data.get("masked", false))
		var playable = is_my_turn and bool(c_data.get("playable", false)) and not is_masked
		var arch_y = -absf(off) * 0.0045
		var shingle_z = float(idx) * 0.0024 + (0.014 if playable else -0.006)
		var base_pos = seat0_pos + Vector3(off * spacing, 0.14 * hand_cam_scale + arch_y + (0.016 if playable else 0.0), 0.14 + shingle_z)
		var roll_deg = -off * clampf(3.8, 1.2, 32.0 / float(maxi(1, hand_len)))
		var card_basis = Basis(Vector3.RIGHT, deg_to_rad(52.0)) * Basis(Vector3.UP, deg_to_rad(roll_deg))
		if is_masked:
			card_basis = card_basis * Basis(Vector3.FORWARD, PI)
		var base_scale = Vector3.ONE * card_scale_val

		c_node.position = base_pos
		c_node.transform.basis = card_basis
		c_node.scale = base_scale
		var base_rot = c_node.rotation_degrees
		var opp_card: Dictionary = {}
		if is_flip:
			if is_masked:
				opp_card = { "color": "pink" if cur_side == "light" else "red", "value": "1" }
			else:
				var raw_card = c_data
				if cartridge != null:
					var real_hand: Array = cartridge.player_hands.get(current_player_id, [])
					if idx < real_hand.size() and real_hand[idx] is Dictionary:
						raw_card = real_hand[idx]
				opp_card = UnoRulesScript.get_opposite_side_card(raw_card, cur_side)
		CardTextureGenScript.apply_card_materials_to_mesh(c_node, c_data, active_card_skin, colorblind_mode, not is_masked, opp_card)
		if not is_masked:
			CardTextureGenScript.set_card_mesh_playable_state(c_node, playable)
		player_hand_3d_root.add_child(c_node)

		_player_3d_cards.append({
			"node": c_node,
			"card": c_data,
			"base_pos": base_pos,
			"base_rot": base_rot,
			"base_scale": base_scale,
			"playable": playable
		})

func _get_seat_3d_anchor(seat_index: int, total_players: int = 4, local_seat: int = 0) -> Vector3:
	if active_table_3d != null and active_table_3d.has_method("get_seat_position"):
		var pos = active_table_3d.get_seat_position(seat_index, total_players, local_seat)
		if pos != Vector3.ZERO:
			return pos
	var rel = ((seat_index - local_seat) % maxi(2, total_players) + maxi(2, total_players)) % maxi(2, total_players)
	var ang = PI * 0.5 + float(rel) * TAU / float(maxi(2, total_players))
	return Vector3(cos(ang) * 0.78, 0.755, sin(ang) * 0.47)

func _update_3d_discard_tint(color_name: String) -> void:
	var norm_col := color_name.to_lower()
	var tint: Color = CARD_COLORS.get(norm_col, CARD_COLORS["wild"])
	var is_dark := (cartridge != null and str(cartridge.active_side).to_lower() == "dark")
	var cur_dir := int(cartridge.direction) if cartridge != null else _turn_direction
	if norm_col != _last_atmosphere_color and not _last_atmosphere_color.is_empty():
		_trigger_atmosphere_pulse(tint, 0.75)
	elif (is_dark and _last_atmosphere_side != "dark") or (not is_dark and _last_atmosphere_side == "dark"):
		_trigger_atmosphere_pulse(Color(0.68, 0.25, 0.95) if is_dark else Color(1.0, 0.85, 0.45), 1.0)
	elif cur_dir != _last_atmosphere_dir:
		_trigger_atmosphere_pulse(tint.lightened(0.2), 0.95)
	_last_atmosphere_color = norm_col
	_last_atmosphere_side = "dark" if is_dark else "light"
	_last_atmosphere_dir = cur_dir

	var pulse_boost := _atmosphere_pulse_power * 1.4
	if _ring_mesh_instance != null:
		var ring_mat = StandardMaterial3D.new()
		ring_mat.albedo_color = tint
		ring_mat.emission_enabled = true
		ring_mat.emission = tint
		ring_mat.emission_energy_multiplier = 2.0 + pulse_boost
		ring_mat.roughness = 0.22
		_ring_mesh_instance.material_override = ring_mat

		if direction_ring_3d != null:
			for child in direction_ring_3d.get_children():
				if child is MeshInstance3D and child != _ring_mesh_instance:
					child.material_override = ring_mat
				elif child.name.begins_with("DirectionChevron_"):
					child.scale = Vector3(1.0, 1.0, float(_turn_direction))
					for sub in child.get_children():
						if sub is MeshInstance3D:
							sub.material_override = ring_mat

	if seat_turn_beacon_3d != null:
		seat_turn_beacon_3d.light_color = tint.lightened(0.25)
		seat_turn_beacon_3d.light_energy = 1.4 + _atmosphere_pulse_power * 1.2 + (0.25 if is_dark else 0.0)
	if seat_turn_halo_3d != null:
		var halo_mat = StandardMaterial3D.new()
		halo_mat.albedo_color = Color(1.0, 0.82, 0.25)
		halo_mat.emission_enabled = true
		halo_mat.emission = Color(1.0, 0.78, 0.20)
		halo_mat.emission_energy_multiplier = 2.2
		seat_turn_halo_3d.material_override = halo_mat

# --- 3D Raycast & Screen-Space Picking Interaction for Full 3D Mode ---

func _gui_input(event: InputEvent) -> void:
	if _handle_3d_pointer_event(event):
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _handle_keyboard_shortcut(event as InputEventKey):
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			return
	if _handle_gamepad_or_ui_nav(event):
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if _handle_3d_pointer_event(event):
		if get_viewport() != null:
			get_viewport().set_input_as_handled()

func move_hand_focus(delta: int) -> int:
	if cartridge == null:
		_focused_hand_index = -1
		_keyboard_selected_idx = -1
		return -1
	var my_view: Dictionary = cartridge.get_player_view(current_player_id)
	var hand: Array = my_view.get("hand", [])
	var n: int = hand.size()
	if n <= 0:
		_focused_hand_index = -1
		_keyboard_selected_idx = -1
		_hovered_3d_index = -1
		return -1
	if delta == 0:
		_focused_hand_index = 0 if _focused_hand_index < 0 else clampi(_focused_hand_index, 0, n - 1)
	elif _focused_hand_index < 0:
		_focused_hand_index = (n - 1) if delta < 0 else 0
	else:
		_focused_hand_index = posmod(_focused_hand_index + delta, n)
	_keyboard_selected_idx = _focused_hand_index
	_hovered_3d_index = _focused_hand_index
	if active_view_mode == "hybrid_25d" or active_view_mode == "clean_25d":
		_rebuild_25d_hand_fan(my_view)
	return _focused_hand_index

func confirm_focused_hand_card() -> bool:
	if cartridge == null:
		return false
	var my_view: Dictionary = cartridge.get_player_view(current_player_id)
	var hand: Array = my_view.get("hand", [])
	if hand.is_empty():
		_focused_hand_index = -1
		return false
	if _focused_hand_index < 0 or _focused_hand_index >= hand.size():
		return false
	var sel = hand[_focused_hand_index]
	if not (sel is Dictionary):
		return false
	if _can_local_player_act_on_card(sel):
		_on_card_pressed(str(sel.get("id", sel.get("uid", ""))), sel)
		return true
	_show_card_blocked_toast()
	return false

func handle_gamepad_action(action_name: String) -> bool:
	match action_name:
		"draw":
			_on_draw_pile_btn_pressed()
			return true
		"call_uno":
			_on_call_uno_button_pressed()
			return true
		"toggle_drawer":
			_on_settings_toggle_pressed()
			return true
		"reaction":
			if jump_in_popup_btn != null and jump_in_popup_btn.visible:
				_on_jump_in_popup_btn_pressed()
				return true
			if catch_uno_popup_btn != null and catch_uno_popup_btn.visible:
				_on_catch_uno_btn_pressed()
				return true
			if challenge_p4_popup_btn != null and challenge_p4_popup_btn.visible:
				_on_challenge_plus_four_btn_pressed()
				return true
			return false
	return false

func _handle_gamepad_or_ui_nav(event: InputEvent) -> bool:
	if cartridge == null:
		return false
	if color_wheel != null and color_wheel.visible:
		return false
	if (leave_confirm_dialog != null and leave_confirm_dialog.visible) or (curtain_overlay != null and curtain_overlay.visible) or (round_over_overlay != null and round_over_overlay.visible) or (challenge_reveal_overlay != null and challenge_reveal_overlay.visible):
		if event.is_action_pressed("ui_cancel") and leave_confirm_dialog != null and leave_confirm_dialog.visible:
			cancel_leave_to_hub()
			return true
		return false
	if event is InputEventJoypadButton and event.pressed:
		var jb := event as InputEventJoypadButton
		match jb.button_index:
			JOY_BUTTON_DPAD_LEFT:
				return move_hand_focus(-1) >= 0
			JOY_BUTTON_DPAD_RIGHT:
				return move_hand_focus(1) >= 0
			JOY_BUTTON_A:
				if get_viewport() != null and get_viewport().gui_get_focus_owner() is Button:
					return false
				return confirm_focused_hand_card()
			JOY_BUTTON_B:
				if quick_drawer != null and quick_drawer.visible:
					quick_drawer.visible = false
					return true
				if action_history_drawer != null and action_history_drawer.visible:
					action_history_drawer.visible = false
					return true
				return false
			JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER:
				return handle_gamepad_action("draw")
			JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER:
				return handle_gamepad_action("call_uno")
			JOY_BUTTON_START:
				return handle_gamepad_action("toggle_drawer")
	var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus_owner is Control and not (focus_owner is LineEdit or focus_owner is TextEdit):
		if focus_owner is Button or focus_owner is Slider or focus_owner is OptionButton:
			return false
	if event.is_action_pressed("ui_left"):
		return move_hand_focus(-1) >= 0
	if event.is_action_pressed("ui_right"):
		return move_hand_focus(1) >= 0
	if event.is_action_pressed("ui_accept") and _focused_hand_index >= 0:
		return confirm_focused_hand_card()
	return false

func _handle_keyboard_shortcut(event: InputEventKey) -> bool:
	if cartridge == null or _keybind_svc == null:
		return false
	var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return false
	if event.keycode == KEY_ESCAPE:
		if leave_confirm_dialog != null and leave_confirm_dialog.visible:
			cancel_leave_to_hub()
			return true
		if color_wheel != null and color_wheel.visible and color_wheel.has_method("close_wheel"):
			color_wheel.close_wheel()
			_on_color_choice_canceled()
			return true
		if action_history_drawer != null and action_history_drawer.visible:
			action_history_drawer.visible = false
			return true
		if quick_drawer != null and quick_drawer.visible:
			quick_drawer.visible = false
			return true
		return false
	if (leave_confirm_dialog != null and leave_confirm_dialog.visible) or (curtain_overlay != null and curtain_overlay.visible) or (round_over_overlay != null and round_over_overlay.visible) or (challenge_reveal_overlay != null and challenge_reveal_overlay.visible):
		return false

	if _keybind_svc.matches_event("jukebox_next", event):
		if sfx_player != null:
			var next_t: String = sfx_player.next_jukebox_track()
			_show_status_toast("🎵 Jukebox: %s" % next_t)
		return true
	if _keybind_svc.matches_event("cycle_view", event):
		_on_cycle_view_mode_pressed()
		return true
	if _keybind_svc.matches_event("reaction_action", event):
		if jump_in_popup_btn != null and jump_in_popup_btn.visible:
			_on_jump_in_popup_btn_pressed()
			return true
		if catch_uno_popup_btn != null and catch_uno_popup_btn.visible:
			_on_catch_uno_btn_pressed()
			return true
		if challenge_p4_popup_btn != null and challenge_p4_popup_btn.visible:
			_on_challenge_plus_four_btn_pressed()
			return true
		return false
	if _keybind_svc.matches_event("call_uno", event):
		_on_call_uno_button_pressed()
		return true
	if _keybind_svc.matches_event("draw_card", event):
		_on_draw_pile_btn_pressed()
		return true
	if _keybind_svc.matches_event("sort_hand", event):
		_on_sort_hand_btn_pressed()
		return true
	if _keybind_svc.matches_event("shuffle_hand", event):
		_on_shuffle_hand_btn_pressed()
		return true

	var my_view: Dictionary = cartridge.get_player_view(current_player_id)
	var hand: Array = my_view.get("hand", [])
	if hand.is_empty():
		return false

	if _keybind_svc.matches_event("nav_left", event):
		_keyboard_selected_idx = (hand.size() - 1) if _keyboard_selected_idx < 0 else clampi(_keyboard_selected_idx - 1, 0, hand.size() - 1)
		_hovered_3d_index = _keyboard_selected_idx
		_rebuild_25d_hand_fan(my_view)
		return true
	if _keybind_svc.matches_event("nav_right", event):
		_keyboard_selected_idx = 0 if _keyboard_selected_idx < 0 else clampi(_keyboard_selected_idx + 1, 0, hand.size() - 1)
		_hovered_3d_index = _keyboard_selected_idx
		_rebuild_25d_hand_fan(my_view)
		return true

	# Number keys 1..9 quick select card
	var kcode: int = int(event.keycode)
	if kcode >= KEY_1 and kcode <= KEY_9:
		var num_idx := clampi(kcode - KEY_1, 0, hand.size() - 1)
		_keyboard_selected_idx = num_idx
		_hovered_3d_index = num_idx
		_rebuild_25d_hand_fan(my_view)
		return true

	if _keybind_svc.matches_event("play_card", event):
		if _keyboard_selected_idx < 0 or _keyboard_selected_idx >= hand.size():
			for hi in range(hand.size()):
				if hand[hi] is Dictionary and bool(hand[hi].get("playable", false)):
					_keyboard_selected_idx = hi
					break
		if _keyboard_selected_idx >= 0 and _keyboard_selected_idx < hand.size():
			var sel_card: Dictionary = hand[_keyboard_selected_idx]
			if _can_local_player_act_on_card(sel_card):
				_on_card_pressed(str(sel_card.get("id", "")), sel_card)
			else:
				_show_card_blocked_toast()
			return true
	return false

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

func _handle_3d_pointer_event(event: InputEvent) -> bool:
	if event == null or event == _last_handled_event:
		return false
	if active_view_mode != "full_3d":
		_hovered_3d_index = -1
		_drag_3d_idx = -1
		_drag_3d_active = false
		return false
	if (curtain_overlay != null and curtain_overlay.visible) or (round_over_overlay != null and round_over_overlay.visible) or (challenge_reveal_overlay != null and challenge_reveal_overlay.visible) or (color_wheel != null and color_wheel.visible):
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
	elif event is InputEventScreenDrag:
		_last_handled_event = event
		if _drag_3d_idx >= 0 and swipe_throw_enabled:
			_drag_3d_cur_pos = event.position
			if (_drag_3d_cur_pos - _drag_3d_start_pos).length() > 10.0:
				_drag_3d_active = true
			return true
		return false
	elif (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch):
		_last_handled_event = event
		var is_press := bool(event.pressed)
		if is_press:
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
					_show_card_blocked_toast()
					return true
			elif _hovered_draw_pile_3d:
				_on_draw_pile_btn_pressed()
				return true
		else:
			if _drag_3d_idx >= 0 and _drag_3d_idx < _player_3d_cards.size():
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
					elif swipe_throw_enabled and delta.y <= -24.0:
						var tv := _build_throw_vector_from_delta(delta, elapsed)
						_on_card_pressed(str(card_dict.get("id", "")), card_dict, tv)
				return true
			_drag_3d_idx = -1
			_drag_3d_active = false
	return false

func _update_3d_hover(screen_pos: Vector2) -> void:
	if active_table_3d == null or not active_table_3d.has_method("get_camera"):
		_hovered_3d_index = -1
		_hovered_draw_pile_3d = false
		return
	var cam: Camera3D = active_table_3d.get_camera()
	if cam == null or table_viewport == null:
		return

	var vp_rect = size if (size.x > 10.0 and size.y > 10.0) else get_viewport_rect().size
	if vp_rect.x <= 0.0 or vp_rect.y <= 0.0:
		vp_rect = Vector2(float(table_viewport.size.x), float(table_viewport.size.y))
	if vp_rect.x <= 0.0 or vp_rect.y <= 0.0:
		return
	var norm_pos = Vector2(
		(screen_pos.x / vp_rect.x) * float(table_viewport.size.x),
		(screen_pos.y / vp_rect.y) * float(table_viewport.size.y)
	)
	var ray_origin = cam.project_ray_origin(norm_pos)
	var ray_dir = cam.project_ray_normal(norm_pos)

	# 1. Pick 3D hand card via ray-plane intersection using base_pos + smallest distance to card centerline
	var best_idx = -1
	var best_dist = 999.0
	var best_x_score = 999.0
	var parent_xform: Transform3D = player_hand_3d_root.global_transform if (player_hand_3d_root != null and player_hand_3d_root.is_inside_tree()) else Transform3D.IDENTITY
	for i in range(_player_3d_cards.size() - 1, -1, -1):
		var entry = _player_3d_cards[i]
		var node: Node3D = entry.get("node", null)
		if node == null or not is_instance_valid(node):
			continue
		var base_local = Transform3D(node.transform.basis, entry["base_pos"])
		var card_xform: Transform3D = parent_xform * base_local
		var normal = card_xform.basis.y.normalized()
		var denom = ray_dir.dot(normal)
		if absf(denom) < 0.001:
			continue
		var t = (card_xform.origin - ray_origin).dot(normal) / denom
		if t <= 0.0:
			continue
		var hit_world = ray_origin + ray_dir * t
		var local_hit = card_xform.affine_inverse() * hit_world
		var abs_lx = absf(local_hit.x)
		if abs_lx <= 0.044 and absf(local_hit.z) <= 0.058:
			if abs_lx < best_x_score - 0.002 or (absf(abs_lx - best_x_score) <= 0.002 and t < best_dist):
				best_x_score = abs_lx
				best_dist = t
				best_idx = i

	# 2. Screen-space 2D unproject fallback so slight camera angles/overlap never miss clicks
	if best_idx == -1 and table_viewport.size.x > 0 and table_viewport.size.y > 0:
		var best_2d_dist = 99999.0
		for i in range(_player_3d_cards.size() - 1, -1, -1):
			var entry = _player_3d_cards[i]
			var node: Node3D = entry.get("node", null)
			if node == null or not is_instance_valid(node):
				continue
			var world_center = node.global_position if node.is_inside_tree() else node.position
			if cam.is_position_behind(world_center):
				continue
			var proj_vp = cam.unproject_position(world_center)
			var proj_screen = Vector2(
				(proj_vp.x / float(table_viewport.size.x)) * vp_rect.x,
				(proj_vp.y / float(table_viewport.size.y)) * vp_rect.y
			)
			var dx = absf(screen_pos.x - proj_screen.x)
			var dy = absf(screen_pos.y - proj_screen.y)
			if dx <= 46.0 and dy <= 68.0:
				var d2 = screen_pos.distance_squared_to(proj_screen)
				if d2 < best_2d_dist:
					best_2d_dist = d2
					best_idx = i

	_hovered_3d_index = best_idx

	# 3. Also check 3D Draw Pile stack (ray-plane + 2D unproject fallback)
	_hovered_draw_pile_3d = false
	if best_idx == -1 and draw_pile_3d_root != null:
		var dp_world = draw_pile_3d_root.global_position if draw_pile_3d_root.is_inside_tree() else draw_pile_3d_root.position
		if absf(ray_dir.y) > 0.01:
			var plane_y = dp_world.y + 0.02
			var t_dp = (plane_y - ray_origin.y) / ray_dir.y
			if t_dp > 0.0:
				var hit_dp = ray_origin + ray_dir * t_dp
				var dx = absf(hit_dp.x - dp_world.x)
				var dz = absf(hit_dp.z - dp_world.z)
				_hovered_draw_pile_3d = (dx <= 0.11 and dz <= 0.14)
		if not _hovered_draw_pile_3d and table_viewport.size.x > 0 and table_viewport.size.y > 0 and not cam.is_position_behind(dp_world):
			var dp_vp = cam.unproject_position(dp_world)
			var dp_screen = Vector2(
				(dp_vp.x / float(table_viewport.size.x)) * vp_rect.x,
				(dp_vp.y / float(table_viewport.size.y)) * vp_rect.y
			)
			if screen_pos.distance_to(dp_screen) <= 58.0:
				_hovered_draw_pile_3d = true

# --- Display Refresh & 2.5D Curved Fan ---

func reveal_pass_and_play() -> void:
	if pass_and_play_ctrl != null:
		pass_and_play_ctrl.request_reveal(current_player_id)
	_last_revealed_human_id = current_player_id
	refresh_display()

func refresh_display() -> void:
	if cartridge == null:
		return

	var use_curtain = (_local_human_ids.size() > 1 and active_view_mode != "table_role")
	var pub_state = cartridge.get_public_state()
	var my_view = cartridge.get_player_view(current_player_id)
	if use_curtain and pass_and_play_ctrl != null:
		my_view = pass_and_play_ctrl.filter_view_for_curtain(my_view)

	# 1. Pass-and-Play Curtain
	var curtain_shown = false
	if curtain_overlay != null:
		curtain_shown = (use_curtain and pass_and_play_ctrl != null and pass_and_play_ctrl.is_curtain_active() and not cartridge.is_round_over())
		curtain_overlay.visible = curtain_shown
		if curtain_shown and curtain_title != null:
			var active_p = cartridge.get_player_by_seat(int(pub_state.get("current_turn_seat", 0)))
			curtain_title.text = I18nServiceScript.t("hud.curtain_title", {"player": str(active_p.get("name", current_player_id))})

	# 2. Top Status Pill
	var top = pub_state.get("top_discard", {})
	var raw_col = str(top.get("color", "wild")).to_lower()
	var eff_col = str(pub_state.get("active_color", "")).to_lower()
	var display_col = eff_col if not eff_col.is_empty() else raw_col
	var sym = AccessibilitySymbolsScript.get_char(display_col) if colorblind_mode else ""
	var draw_cnt = int(pub_state.get("draw_pile_count", 0))
	var pen = int(pub_state.get("pending_penalty_draws", 0))
	var cur_side = str(pub_state.get("active_side", "light"))
	if color_wheel != null and color_wheel.has_method("set_dark_side"):
		color_wheel.set_dark_side(cur_side == "dark")

	var my_seat: int = int(my_view.get("my_seat", -1))
	var turn_s: int = int(pub_state.get("current_turn_seat", 0))
	var is_local_turn: bool = (not curtain_shown) and (active_view_mode != "table_role") and (not bool(cartridge.is_round_over())) and (my_seat >= 0) and (turn_s == my_seat)
	my_view["is_my_turn"] = is_local_turn

	if color_dot != null:
		color_dot.color = CARD_COLORS.get(display_col, CARD_COLORS["wild"])
	if active_color_label != null:
		var side_tag = I18nServiceScript.t("hud.dark_tag") if cur_side == "dark" else ""
		active_color_label.text = I18nServiceScript.t("hud.deck_status", {"color": display_col.to_upper(), "sym": sym, "count": draw_cnt, "side": side_tag})
	if penalty_label != null:
		penalty_label.visible = (pen > 0 and is_local_turn)
		penalty_label.text = I18nServiceScript.t("hud.penalty_label", {"count": pen})

	if turn_label != null:
		var active_p = cartridge.get_player_by_seat(turn_s)
		var dir_text = "↻" if int(pub_state.get("direction", 1)) == 1 else "↺"
		turn_label.text = I18nServiceScript.t("hud.turn_label", {"player": str(active_p.get("name", "Player")), "dir": dir_text})

	# Count playable cards only when it is local player's turn
	var playable_count := 0
	var my_hand_arr: Array = my_view.get("hand", [])
	if is_local_turn:
		for hc in my_hand_arr:
			if hc is Dictionary and bool(hc.get("playable", false)) and not bool(hc.get("masked", false)):
				playable_count += 1

	var must_play_uno: bool = bool(my_view.get("must_play_after_uno", false))
	var can_call_uno_now: bool = is_local_turn and bool(my_view.get("can_call_uno", false))

	if draw_pile_btn != null:
		draw_pile_btn.disabled = (not is_local_turn) or must_play_uno
		draw_pile_btn.text = I18nServiceScript.t("hud.draw_penalty_btn", {"count": pen}) if (is_local_turn and pen > 0) else I18nServiceScript.t("hud.draw_btn", {"count": draw_cnt})
		if not is_local_turn or must_play_uno:
			draw_pile_btn.modulate = Color(0.55, 0.58, 0.65, 0.62)
		elif playable_count == 0:
			draw_pile_btn.modulate = Color(1.22, 1.05, 0.65, 1.0)
		else:
			draw_pile_btn.modulate = Color.WHITE

	# 3. 3D Table Update
	_update_3d_discard_tint(display_col)
	_sync_3d_table_state(pub_state, my_view)

	# 4. 2.5D Curved Hand Fan (Hybrid & Clean 2.5D)
	_rebuild_25d_hand_fan(my_view)

	# 5. Floating Opponent Badges & Always-Visible Host Roster Strip
	_rebuild_opponent_badges(pub_state, my_view)
	_rebuild_host_roster_strip(pub_state, my_view)

	# 6. Highlight/Disable UNO button, Turn Hint & Challenge / Hand Tools visibility
	if uno_call_btn != null:
		uno_call_btn.disabled = not can_call_uno_now
		uno_call_btn.text = "✓ %s" % I18nServiceScript.t("hud.call_last") if must_play_uno else I18nServiceScript.t("hud.call_last")
		if not can_call_uno_now:
			uno_call_btn.modulate = Color(0.55, 0.58, 0.65, 0.55)
		else:
			uno_call_btn.modulate = Color(1.18, 1.18, 1.18)

	if turn_hint_panel != null and turn_hint_label != null:
		if curtain_shown or active_view_mode == "table_role" or cartridge.is_round_over():
			turn_hint_panel.visible = false
		elif not is_local_turn:
			turn_hint_panel.visible = true
			turn_hint_label.text = "⏳ Warte auf deinen Zug..."
			turn_hint_label.add_theme_color_override("font_color", Color(0.75, 0.80, 0.90, 0.95))
			turn_hint_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.08, 0.11, 0.17, 0.86), Color(0.45, 0.52, 0.65, 0.55), 999, 8))
		elif must_play_uno:
			turn_hint_panel.visible = true
			turn_hint_label.text = "🔥 LETZTE! gerufen — bitte jetzt deine Karte legen!"
			turn_hint_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 1.0))
			turn_hint_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.24, 0.14, 0.04, 0.92), Color(1.0, 0.72, 0.22, 0.95), 999, 8))
		elif playable_count == 0 and pen > 0:
			turn_hint_panel.visible = true
			turn_hint_label.text = "⚠️ Keine Konterkarte — bitte Strafe (+%d) ziehen!" % pen
			turn_hint_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.68, 1.0))
			turn_hint_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.28, 0.08, 0.10, 0.92), Color(1.0, 0.35, 0.32, 0.92), 999, 8))
		elif playable_count == 0:
			turn_hint_panel.visible = true
			turn_hint_label.text = "🚫 Keine passende Karte — bitte ziehen!"
			turn_hint_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 1.0))
			turn_hint_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.18, 0.13, 0.05, 0.92), Color(1.0, 0.72, 0.22, 0.92), 999, 8))
		else:
			turn_hint_panel.visible = false

	if catch_uno_btn != null:
		var can_catch = (not curtain_shown) and (active_view_mode != "table_role") and (not cartridge.is_round_over()) and (not cartridge.get_catchable_uno_players(current_player_id).is_empty())
		catch_uno_btn.visible = can_catch

	if challenge_p4_btn != null:
		var can_chal: bool = is_local_turn and (not curtain_shown) and (active_view_mode != "table_role") and (not bool(cartridge.is_round_over())) and bool(my_view.get("can_challenge_plus_four", false))
		challenge_p4_btn.visible = can_chal

	_update_reaction_window(curtain_shown, is_local_turn)
	_sync_turn_timer_from_state(pub_state)
	_check_round_over()
	match_state_changed.emit(pub_state)

func _update_reaction_window(curtain_shown: bool, is_local_turn: bool = false) -> void:
	if center_reaction_panel == null or cartridge == null:
		return
	var blocked: bool = curtain_shown or (active_view_mode == "table_role") or bool(cartridge.is_round_over())
	if blocked:
		center_reaction_panel.visible = false
		return

	var catch_list: Array = cartridge.get_catchable_uno_players(current_player_id)
	var jump_list: Array = cartridge.get_jump_in_cards(current_player_id)
	var can_chal: bool = is_local_turn and bool(cartridge.can_challenge_plus_four(current_player_id))

	var has_catch := not catch_list.is_empty()
	var has_jump := not jump_list.is_empty()
	if not has_catch and not has_jump and not can_chal:
		center_reaction_panel.visible = false
		_reaction_time_left = 0.0
		_reaction_signature = ""
		_pending_jump_in_card = {}
		if catch_uno_btn != null:
			catch_uno_btn.visible = false
		return

	var catch_id := str(catch_list[0].get("player_id", "")) if has_catch else ""
	var jump_id := str(jump_list[0].get("id", "")) if has_jump else ""
	_pending_jump_in_card = jump_list[0] if has_jump else {}
	var sig := "C:%s|J:%s|P4:%s|D:%d" % [catch_id, jump_id, str(can_chal), cartridge.discard_pile.size()]

	if _expired_reaction_signatures.has(sig):
		center_reaction_panel.visible = false
		if catch_uno_btn != null:
			catch_uno_btn.visible = false
		return

	if sig != _reaction_signature:
		_reaction_signature = sig
		_reaction_time_left = REACTION_WINDOW_SEC

	center_reaction_panel.visible = (_reaction_time_left > 0.0)
	if catch_uno_popup_btn != null:
		catch_uno_popup_btn.visible = has_catch
		catch_uno_popup_btn.text = I18nServiceScript.t("hud.catch_uno_btn")
	if jump_in_popup_btn != null:
		jump_in_popup_btn.visible = has_jump
		if has_jump:
			jump_in_popup_btn.text = I18nServiceScript.t("ui.game.jump_in_btn", { "card": "%s %s" % [str(_pending_jump_in_card.get("color", "")).to_upper(), str(_pending_jump_in_card.get("value", "")).to_upper()] })
	if challenge_p4_popup_btn != null:
		challenge_p4_popup_btn.visible = can_chal
		challenge_p4_popup_btn.text = I18nServiceScript.t("hud.challenge_p4_btn")
	_sync_reaction_timer_widgets()

func _tick_reaction_timer(delta: float) -> void:
	if _reaction_time_left <= 0.0:
		return
	_reaction_time_left = maxf(0.0, _reaction_time_left - delta)
	_sync_reaction_timer_widgets()
	if _reaction_time_left <= 0.0:
		if not _reaction_signature.is_empty():
			_expired_reaction_signatures[_reaction_signature] = true
		if center_reaction_panel != null:
			center_reaction_panel.visible = false
		if catch_uno_btn != null:
			catch_uno_btn.visible = false

func _sync_reaction_timer_widgets() -> void:
	if reaction_title_label != null:
		reaction_title_label.text = I18nServiceScript.t("ui.game.reaction_title", { "sec": "%.1f" % _reaction_time_left })
	if reaction_timer_bar != null:
		reaction_timer_bar.value = clampf((_reaction_time_left / REACTION_WINDOW_SEC) * 100.0, 0.0, 100.0)

func _on_jump_in_popup_btn_pressed() -> void:
	if cartridge == null or _pending_jump_in_card.is_empty():
		return
	var cid := str(_pending_jump_in_card.get("id", _pending_jump_in_card.get("uid", "")))
	if cid.is_empty():
		return
	var res: Dictionary = cartridge.handle_action(current_player_id, { "type": "ACTION_JUMP_IN", "card_id": cid })
	if res.get("success", false):
		if not _reaction_signature.is_empty():
			_expired_reaction_signatures[_reaction_signature] = true
		_reaction_time_left = 0.0
		if center_reaction_panel != null:
			center_reaction_panel.visible = false
		var pub_after = cartridge.get_public_state()
		_trigger_action_feedback(res.get("events", []), int(pub_after.get("current_turn_seat", 0)), _pending_jump_in_card, true)
		_post_human_turn()
	else:
		_show_status_toast(str(res.get("error", "")))
	refresh_display()

func _rebuild_25d_hand_fan(my_view: Dictionary) -> void:
	if hand_cards_layer == null:
		return
	for child in hand_cards_layer.get_children():
		hand_cards_layer.remove_child(child)
		child.queue_free()

	if active_view_mode != "hybrid_25d" and active_view_mode != "clean_25d":
		return

	var hand: Array = my_view.get("hand", [])
	var count = hand.size()
	if count == 0:
		return

	var layer_w = hand_cards_layer.size.x if hand_cards_layer.size.x > 100.0 else 1100.0
	var scale_f := clampf(1.0 - float(maxi(0, count - 12)) * 0.018, 0.70, 1.0)
	var card_w = 104.0 * scale_f
	var card_h = 148.0 * scale_f
	var max_total_w = maxf(320.0, layer_w - 180.0)
	var step_x = clampf(max_total_w / float(maxi(1, count)), 26.0, 74.0)
	var total_span = float(count - 1) * step_x + card_w
	var start_x = maxf(16.0, (layer_w - total_span) * 0.5)

	var is_my_turn := bool(my_view.get("is_my_turn", false))
	for idx in range(count):
		var card = hand[idx]
		if not (card is Dictionary):
			continue
		var is_masked = bool(card.get("masked", false))
		var playable = is_my_turn and bool(card.get("playable", false)) and not is_masked
		var c_id = str(card.get("id", ""))

		var card_btn = TextureButton.new()
		card_btn.custom_minimum_size = Vector2(card_w, card_h)
		card_btn.size = Vector2(card_w, card_h)
		card_btn.ignore_texture_size = true
		card_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		card_btn.texture_normal = CardTextureGenScript.get_card_back_texture(active_card_skin) if is_masked else CardTextureGenScript.get_card_front_texture(card, active_card_skin, colorblind_mode)

		var off = float(idx) - float(count - 1) * 0.5
		var is_kb_sel := (idx == _keyboard_selected_idx)
		var base_y = 24.0 + absf(off) * 2.2 - (14.0 if playable else 0.0) - (14.0 if is_kb_sel else 0.0)
		card_btn.position = Vector2(start_x + float(idx) * step_x, base_y)
		card_btn.pivot_offset = Vector2(card_w * 0.5, card_h)
		card_btn.rotation_degrees = clampf(off * 2.1, -18.0, 18.0)
		card_btn.modulate = Color.WHITE if (playable or is_masked) else Color(0.42, 0.45, 0.52, 0.58)
		card_btn.disabled = (not playable) or is_masked

		if not is_masked:
			card_btn.tooltip_text = AccessibilitySymbolsScript.get_accessible_label(card)
			if playable:
				var glow_frame = Panel.new()
				glow_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
				glow_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
				var sb = StyleBoxFlat.new()
				sb.draw_center = false
				sb.border_color = AccessibilitySymbolsScript.get_highlight_border_color(true, colorblind_mode)
				sb.set_border_width_all(3)
				sb.set_corner_radius_all(10)
				glow_frame.add_theme_stylebox_override("panel", sb)
				card_btn.add_child(glow_frame)

				card_btn.mouse_entered.connect(func():
					if not card_btn.has_meta("dragging"):
						card_btn.position.y = base_y - 22.0
						card_btn.z_index = 40
				)
				card_btn.mouse_exited.connect(func():
					if not card_btn.has_meta("dragging"):
						card_btn.position.y = base_y
						card_btn.z_index = idx
				)
				var base_pos := Vector2(start_x + float(idx) * step_x, base_y)
				var base_rot: float = float(card_btn.rotation_degrees)
				card_btn.gui_input.connect(func(ev: InputEvent):
					if not swipe_throw_enabled:
						return
					if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
						if ev.pressed:
							card_btn.set_meta("drag_start", ev.global_position)
							card_btn.set_meta("drag_ms", Time.get_ticks_msec())
							card_btn.set_meta("dragging", false)
							_drag_25d_suppress_click = false
						else:
							if card_btn.has_meta("drag_start"):
								var d: Vector2 = ev.global_position - card_btn.get_meta("drag_start")
								var elapsed := Time.get_ticks_msec() - int(card_btn.get_meta("drag_ms"))
								var was_drag := bool(card_btn.get_meta("dragging"))
								card_btn.remove_meta("drag_start")
								card_btn.remove_meta("drag_ms")
								card_btn.remove_meta("dragging")
								card_btn.position = base_pos
								card_btn.rotation_degrees = base_rot
								card_btn.z_index = idx
								if was_drag and d.length() >= 18.0:
									_drag_25d_suppress_click = true
									if d.y <= -24.0:
										var tv := _build_throw_vector_from_delta(d, elapsed)
										_on_card_pressed(c_id, card, tv)
					elif ev is InputEventMouseMotion and card_btn.has_meta("drag_start"):
						var d: Vector2 = ev.global_position - card_btn.get_meta("drag_start")
						if d.length() > 10.0:
							card_btn.set_meta("dragging", true)
							card_btn.position = base_pos + d
							card_btn.rotation_degrees = clampf(base_rot + d.x * 0.08, -28.0, 28.0)
							card_btn.z_index = 90
				)
				card_btn.pressed.connect(func():
					if _drag_25d_suppress_click:
						_drag_25d_suppress_click = false
						return
					_on_card_pressed(c_id, card, { "is_swipe": false })
				)

		card_btn.z_index = idx
		hand_cards_layer.add_child(card_btn)

func _rebuild_opponent_badges(pub_state: Dictionary, my_view: Dictionary) -> void:
	if opponent_badges_root == null:
		return
	_active_badge_fuse = null
	for child in opponent_badges_root.get_children():
		opponent_badges_root.remove_child(child)
		child.queue_free()

	var players_list: Array = pub_state.get("players", [])
	var total_players = maxi(2, players_list.size())
	var my_seat = int(my_view.get("my_seat", 0))
	if active_view_mode == "table_role":
		my_seat = 0

	var active_turn_seat = int(pub_state.get("current_turn_seat", 0))
	var compact = (total_players > 8)
	var vp_size = size if size.x > 100.0 else Vector2(1280.0, 720.0)

	for p in players_list:
		var p_seat = int(p.get("seat", 0))
		if active_view_mode != "table_role" and p_seat == my_seat:
			continue

		var is_active = (p_seat == active_turn_seat)
		var is_elim = bool(p.get("eliminated", false))
		var is_fin = bool(p.get("finished", false))
		var is_skipped = (p_seat == _last_skipped_seat and _skip_banner_time_left > 0.0)
		var badge = PanelContainer.new()
		var vis_backs: Array = p.get("visible_backs", []) if p.get("visible_backs") is Array else []
		var show_backs_btn := (_is_flip_enabled() and not vis_backs.is_empty() and not is_elim and not is_fin)
		badge.mouse_filter = Control.MOUSE_FILTER_PASS if show_backs_btn else Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", UIThemeScript.make_badge_style(Color(1.0, 0.35, 0.35, 0.85) if is_skipped else Color(0.32, 0.72, 1.0, 0.55), is_active))
		if is_elim or is_fin:
			badge.modulate = Color(0.58, 0.58, 0.62, 0.78)

		var hbox = HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_PASS if show_backs_btn else Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 6)
		var name_lbl = Label.new()
		var p_name = str(p.get("name", "P%d" % p_seat))
		var uno_flag = " 💀KO" if is_elim else (" 🏁 #%d" % int(p.get("placement", 1)) if is_fin else (" 🚫" if is_skipped else (" 🔥%s" % I18nServiceScript.t("hud.call_last") if bool(p.get("called_uno", false)) else (" ⚠!" if int(p.get("card_count", 0)) == 1 else ""))))
		name_lbl.text = ("%s" % p_name) if compact else ("%s%s" % [p_name, " 🤖" if p.get("is_bot", false) else ""])
		name_lbl.add_theme_font_size_override("font_size", 12 if compact else 14)
		hbox.add_child(name_lbl)

		var count_lbl = Label.new()
		count_lbl.text = "💀 KO" if is_elim else ("🏁 #%d" % int(p.get("placement", 1)) if is_fin else ("🃏 %d%s" % [int(p.get("card_count", 0)), uno_flag]))
		count_lbl.add_theme_font_size_override("font_size", 12 if compact else 14)
		count_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if is_skipped else (Color(1.0, 0.85, 0.35) if is_active else Color(0.75, 0.90, 1.0)))
		hbox.add_child(count_lbl)

		if show_backs_btn:
			var backs_btn = Button.new()
			backs_btn.text = I18nServiceScript.t("hud.flip_backs_btn", { "count": vis_backs.size() })
			backs_btn.custom_minimum_size = Vector2(0, 24)
			backs_btn.add_theme_font_size_override("font_size", 11)
			backs_btn.pressed.connect(open_opponent_flip_backs.bind(p_seat))
			hbox.add_child(backs_btn)

		badge.add_child(hbox)
		if is_active and not is_elim and not is_fin and turn_time_limit_sec > 0.0 and not bool(p.get("is_bot", false)):
			var bfuse: Control = TurnFuseBorderScript.new()
			bfuse.corner_radius = 12.0
			bfuse.line_width = 2.8
			badge.add_child(bfuse)
			_active_badge_fuse = bfuse
		opponent_badges_root.add_child(badge)

		# Position badge outside the stadium table rim via Camera3D projection
		var rel_idx = ((p_seat - my_seat) % total_players + total_players) % total_players
		var ang = PI * 0.5 + float(rel_idx) * TAU / float(total_players)
		var rx = vp_size.x * 0.42
		var ry = vp_size.y * 0.36
		var cx = vp_size.x * 0.5 + cos(ang) * rx
		var cy = vp_size.y * 0.43 + sin(ang) * ry
		if active_table_3d != null and active_table_3d.has_method("get_camera"):
			var cam: Camera3D = active_table_3d.get_camera()
			var seat_raw = _get_seat_3d_anchor(p_seat, total_players, my_seat)
			var radial_out = Vector3(seat_raw.x * 1.18, seat_raw.y + 0.08, seat_raw.z * 1.28)
			if cam != null and table_viewport != null and table_viewport.size.x > 0 and table_viewport.size.y > 0 and not cam.is_position_behind(radial_out):
				var vp_proj = cam.unproject_position(radial_out)
				cx = (vp_proj.x / float(table_viewport.size.x)) * vp_size.x
				cy = (vp_proj.y / float(table_viewport.size.y)) * vp_size.y
		cy = clampf(cy, 68.0, vp_size.y - 185.0)
		cx = clampf(cx, 78.0, vp_size.x - 140.0)
		badge.position = Vector2(cx - 58.0, cy - 22.0)

func _rebuild_host_roster_strip(pub_state: Dictionary, my_view: Dictionary) -> void:
	if host_roster_panel == null or host_roster_flow == null:
		return
	_active_roster_fuse = null
	for ch in host_roster_flow.get_children():
		host_roster_flow.remove_child(ch)
		ch.queue_free()

	var players_list: Array = pub_state.get("players", [])
	if players_list.is_empty():
		host_roster_panel.visible = false
		return
	host_roster_panel.visible = true

	var active_turn_seat := int(pub_state.get("current_turn_seat", 0))
	var my_seat := int(my_view.get("my_seat", -1))

	for p in players_list:
		if not (p is Dictionary):
			continue
		var p_seat := int(p.get("seat", 0))
		var p_name := str(p.get("name", "P%d" % p_seat))
		var is_active := (p_seat == active_turn_seat)
		var is_elim := bool(p.get("eliminated", false))
		var is_fin := bool(p.get("finished", false))
		var is_bot := bool(p.get("is_bot", false))
		var is_remote := bool(p.get("is_remote", false))

		var icon := "🤖" if is_bot else ("📱" if is_remote else ("👑" if p_seat == my_seat else "👤"))
		var status_tag := " 💀" if is_elim else (" 🏁#%d" % int(p.get("placement", 1)) if is_fin else (" 🔥" if bool(p.get("called_uno", false)) or int(p.get("card_count", 0)) == 1 else ""))

		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := Color(0.24, 0.19, 0.08, 0.94) if is_active else Color(0.09, 0.12, 0.19, 0.85)
		var border := Color(1.0, 0.82, 0.25, 0.95) if is_active else Color(1.0, 1.0, 1.0, 0.15)
		chip.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(bg, border, 999, 6))
		if is_elim or is_fin:
			chip.modulate = Color(0.62, 0.62, 0.66, 0.82)

		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if is_active else Color(0.88, 0.93, 1.0))
		lbl.text = "%s %s · %d%s" % [icon, p_name, int(p.get("card_count", 0)), status_tag]
		chip.add_child(lbl)
		if is_active and not is_elim and not is_fin and turn_time_limit_sec > 0.0 and not is_bot:
			var rfuse: Control = TurnFuseBorderScript.new()
			rfuse.corner_radius = 14.0
			rfuse.line_width = 2.6
			chip.add_child(rfuse)
			_active_roster_fuse = rfuse
		host_roster_flow.add_child(chip)

# --- Card Play, Wild Wheel & Animations ---

func _is_valid_jump_in_card(card: Dictionary) -> bool:
	if cartridge == null or not cartridge.has_method("get_jump_in_cards"):
		return false
	var cid := str(card.get("id", card.get("uid", "")))
	if cid.is_empty():
		return false
	for jc in cartridge.get_jump_in_cards(current_player_id):
		if jc is Dictionary and str(jc.get("id", jc.get("uid", ""))) == cid:
			return true
	return false

func _can_local_player_act_on_card(card: Dictionary) -> bool:
	if cartridge == null or cartridge.is_round_over() or _bot_sequence_running:
		return false
	if not (card is Dictionary) or card.is_empty():
		return false
	var pub: Dictionary = cartridge.get_public_state()
	var my_view: Dictionary = cartridge.get_player_view(current_player_id)
	var turn_seat := int(pub.get("current_turn_seat", -2))
	var my_seat := int(my_view.get("my_seat", -1))
	if my_seat < 0:
		return false
	if my_seat != turn_seat:
		return _is_valid_jump_in_card(card)
	if card.has("playable"):
		return bool(card.get("playable", false))
	return bool(cartridge.is_card_playable(card))

func _show_card_blocked_toast() -> void:
	if cartridge == null:
		return
	var pub: Dictionary = cartridge.get_public_state()
	var turn_seat := int(pub.get("current_turn_seat", 0))
	var my_view: Dictionary = cartridge.get_player_view(current_player_id)
	var my_seat := int(my_view.get("my_seat", 0))
	if _bot_sequence_running or turn_seat != my_seat:
		_show_status_toast(I18nServiceScript.t("hud.wait_turn_toast"))
	else:
		_show_status_toast(I18nServiceScript.t("hud.card_mismatch_toast"))

func _on_card_pressed(card_id: String, card: Dictionary, throw_vector: Dictionary = {}) -> void:
	if not _can_local_player_act_on_card(card):
		_show_card_blocked_toast()
		return
	var pub: Dictionary = cartridge.get_public_state()
	var my_view: Dictionary = cartridge.get_player_view(current_player_id)
	if int(my_view.get("my_seat", -1)) != int(pub.get("current_turn_seat", -2)) and _is_valid_jump_in_card(card):
		var j_res: Dictionary = cartridge.handle_action(current_player_id, { "type": "ACTION_JUMP_IN", "card_id": card_id })
		if j_res.get("success", false):
			var pub_after: Dictionary = cartridge.get_public_state()
			_trigger_action_feedback(j_res.get("events", []), int(pub_after.get("current_turn_seat", 0)), card, true)
			_post_human_turn()
		else:
			_show_status_toast(str(j_res.get("error", "")))
		refresh_display()
		return
	if str(card.get("color", "")) in ["wild", "special", "colorless"]:
		pending_wild_card_id = card_id
		_pending_throw_vector = throw_vector.duplicate(true)
		if color_wheel != null and color_wheel.has_method("open_wheel"):
			color_wheel.open_wheel()
	else:
		_play_card(card_id, "", card, throw_vector)

func select_wild_color(chosen_color: String) -> void:
	var cid = pending_wild_card_id
	var tv := _pending_throw_vector.duplicate(true)
	pending_wild_card_id = ""
	_pending_throw_vector = {}
	if color_wheel != null and color_wheel.visible:
		color_wheel.close_wheel()
	if not cid.is_empty():
		_play_card(cid, chosen_color.to_lower(), { "id": cid, "color": "wild", "value": "wild" }, tv)

func _on_color_choice_canceled() -> void:
	pending_wild_card_id = ""
	_pending_throw_vector = {}

func _play_card(card_id: String, chosen_color: String, visual_card: Dictionary = {}, throw_vector: Dictionary = {}) -> void:
	if _bot_sequence_running:
		return
	var pub_before = cartridge.get_public_state()
	var from_seat = int(pub_before.get("current_turn_seat", 0))
	var action: Dictionary = {
		"type": "ACTION_PLAY_CARD",
		"card_id": card_id
	}
	if not chosen_color.is_empty():
		action["chosen_color"] = chosen_color
	if not throw_vector.is_empty():
		action["throw_vector"] = throw_vector

	var res = cartridge.handle_action(current_player_id, action)
	if res.get("success", false):
		var actor_p: Dictionary = cartridge.get_player_by_seat(from_seat) if cartridge != null else {}
		var actor_id := str(actor_p.get("player_id", current_player_id))
		_record_turn_metric(actor_id, false, 0)
		_trigger_action_feedback(res.get("events", []), from_seat, visual_card, true)
		_post_human_turn()
	else:
		_show_status_toast(str(res.get("error", I18nServiceScript.t("hud.card_mismatch_toast"))))
	refresh_display()

func _on_draw_pile_btn_pressed() -> void:
	if _bot_sequence_running:
		return
	var pub_before = cartridge.get_public_state()
	var from_seat = int(pub_before.get("current_turn_seat", 0))
	var res = cartridge.handle_action(current_player_id, { "type": "ACTION_DRAW_CARD" })
	if res.get("success", false):
		var draw_cnt := _count_drawn_cards_from_events(res.get("events", []))
		_record_turn_metric(current_player_id, false, draw_cnt)
		var actor_name := str(cartridge.player_map.get(current_player_id, {}).get("name", current_player_id))
		push_action_feed(I18nServiceScript.t("feed.drew_cards", { "player": actor_name, "count": draw_cnt }), "draw")
		_animate_staggered_draws_to_seat(from_seat, draw_cnt, true)
		_post_human_turn()
	else:
		_show_status_toast(str(res.get("error", I18nServiceScript.t("hud.draw_blocked_toast"))))
	refresh_display()

func _on_call_uno_button_pressed() -> void:
	var res: Dictionary = cartridge.handle_action(current_player_id, { "type": "ACTION_CALL_UNO" })
	if bool(res.get("success", false)):
		if sfx_player != null:
			sfx_player.play_uno_fanfare()
		var call_txt = I18nServiceScript.t("hud.call_last")
		var actor_name := str(cartridge.player_map.get(current_player_id, {}).get("name", current_player_id)) if cartridge != null else current_player_id
		push_action_feed(I18nServiceScript.t("feed.called_uno", { "player": actor_name }), "uno")
		if animator != null:
			animator.animate_special_callout(hud_layer, call_txt, Color(1.0, 0.35, 0.20))
		_on_emote_pressed(call_txt)
	else:
		_show_status_toast(str(res.get("error", "")))
	refresh_display()

func _show_status_toast(msg: String) -> void:
	if emote_banner == null or emote_toast == null:
		return
	emote_banner.text = msg
	emote_toast.visible = true
	if is_inside_tree():
		var gen = _match_gen_id
		get_tree().create_timer(1.8).timeout.connect(func():
			if gen == _match_gen_id and is_instance_valid(emote_toast):
				emote_toast.visible = false
		)

func _on_emote_pressed(emote_text: String) -> void:
	if sfx_player != null and "Klopf" in emote_text:
		sfx_player.play_table_knock()
	if emote_banner != null and emote_toast != null:
		emote_banner.text = "%s: %s" % [current_player_id, emote_text]
		emote_toast.visible = true
		if is_inside_tree() and animator != null and animator.get_flight_duration() > 0.0:
			var gen = _match_gen_id
			get_tree().create_timer(1.8).timeout.connect(func():
				if gen == _match_gen_id and is_instance_valid(emote_toast):
					emote_toast.visible = false
			)

func _trigger_action_feedback(events: Array, seat_idx: int, fallback_card: Dictionary = {}, face_up: bool = true) -> void:
	var played_card: Dictionary = fallback_card
	var card_placement: Dictionary = {}
	var is_special = false
	for ev in events:
		if ev is Dictionary:
			if ev.has("card") and ev["card"] is Dictionary:
				played_card = ev["card"]
			if ev.has("placement") and ev["placement"] is Dictionary:
				card_placement = ev["placement"]
			var ev_type = str(ev.get("type", ""))
			if ev_type == "CARD_STACKED":
				is_special = true
				if animator != null:
					animator.animate_special_callout(hud_layer, "+%d STAPEL!" % int(ev.get("penalty", 2)), Color(1.0, 0.42, 0.16))
			elif ev_type == "PENALTY_DRAWN":
				is_special = true
				var p_cnt := maxi(1, int(ev.get("count", 2)))
				if animator != null:
					animator.animate_special_callout(hud_layer, "+%d KARTEN!" % p_cnt, Color(1.0, 0.30, 0.25))
				if bool(ev.get("immediate", false)) and ev.has("seat"):
					_animate_staggered_draws_to_seat(int(ev.get("seat", 0)), p_cnt, false)
			elif ev_type == "COLOR_ROULETTE_DRAWN":
				is_special = true
				var cr_pid := str(ev.get("player_id", ""))
				var cr_cnt := maxi(1, int(ev.get("count", 1)))
				var cr_seat := int(cartridge.player_map.get(cr_pid, {}).get("seat", -1)) if cartridge != null else -1
				if cr_seat >= 0:
					_animate_staggered_draws_to_seat(cr_seat, cr_cnt, false)
			elif ev_type == "DECK_FLIPPED":
				is_special = true
				if animator != null:
					var side = str(ev.get("active_side", "dark"))
					animator.animate_special_callout(hud_layer, "FLIP! 🌑 DUNKLE SEITE" if side == "dark" else "FLIP! ☀ HELLE SEITE", Color(0.85, 0.35, 1.0))
			elif ev_type == "SKIP_EVERYONE":
				is_special = true
				if animator != null:
					animator.animate_special_callout(hud_layer, "ALLE ÜBERSPRUNGEN ⏭", Color(0.28, 0.88, 1.0))
			elif ev_type == "DISCARD_ALL":
				is_special = true
				if animator != null:
					animator.animate_special_callout(hud_layer, "FARBE ABGELEGT! ▤", Color(0.30, 0.95, 0.55))
			elif ev_type == "PLAYER_ELIMINATED":
				is_special = true
				if animator != null:
					animator.animate_special_callout(hud_layer, "💀 KNOCKOUT (%s)!" % str(ev.get("player_id", "")), Color(1.0, 0.20, 0.20))
			elif ev_type == "PENALTY_NEGATED":
				is_special = true
				if animator != null:
					animator.animate_special_callout(hud_layer, "🛡 STRAFE ABGEWEHRT!", Color(0.25, 0.95, 0.70))
			elif ev_type == "PLAYER_SKIPPED":
				is_special = true
				_last_skipped_seat = int(ev.get("skipped_seat", -1))
				_skip_banner_time_left = 2.4
				var sk_name := str(ev.get("skipped_name", "Player"))
				_show_skip_overlay(sk_name, _last_skipped_seat)
			elif ev_type == "PLAYER_FINISHED":
				is_special = true
				_show_status_toast(I18nServiceScript.t("ui.game.player_finished_toast", {
					"player": str(ev.get("name", ev.get("player_id", ""))),
					"place": int(ev.get("placement", 1))
				}))

	var val_str = str(played_card.get("value", "")).to_lower()
	var is_action_val: bool = val_str in ["skip", "skip_everyone", "reverse", "draw_two", "draw_four", "draw_five", "wild", "wild_draw_four", "wild_reverse_draw_four", "wild_draw_six", "wild_draw_ten", "flip", "discard_all"]
	var actor_p_dict: Dictionary = cartridge.get_player_by_seat(seat_idx) if cartridge != null else {}
	var actor_pid := str(actor_p_dict.get("player_id", ""))
	var actor_name := str(actor_p_dict.get("name", "Spieler %d" % (seat_idx + 1)))
	if not actor_pid.is_empty() and is_action_val:
		_record_turn_metric(actor_pid, true, 0)
	if not played_card.is_empty():
		var col_str := str(played_card.get("color", "")).to_upper()
		var val_disp := val_str.replace("_", " ").to_upper()
		push_action_feed(I18nServiceScript.t("feed.played_card", { "player": actor_name, "color": col_str, "value": val_disp }), "special" if is_action_val else "play")
	for ev in events:
		if ev is Dictionary:
			var et := str(ev.get("type", ""))
			if et == "PLAYER_SKIPPED":
				push_action_feed(I18nServiceScript.t("feed.skipped", { "player": str(ev.get("skipped_name", "")) }), "special")
			elif et == "UNO_CAUGHT":
				push_action_feed(I18nServiceScript.t("feed.uno_caught", { "player": str(ev.get("target_name", "")), "count": int(ev.get("count", 2)) }), "penalty")
			elif et == "DECK_FLIPPED":
				var side_lbl := "Dark" if str(ev.get("active_side", "light")) == "dark" else "Light"
				push_action_feed(I18nServiceScript.t("feed.deck_flipped", { "side": side_lbl }), "special")
			elif et == "PENALTY_DRAWN":
				var pen_pid := str(ev.get("player_id", ""))
				var pen_name := str(cartridge.player_map.get(pen_pid, {}).get("name", pen_pid)) if cartridge != null else pen_pid
				var p_n := maxi(1, int(ev.get("count", 2)))
				_record_turn_metric(pen_pid, false, p_n)
				push_action_feed(I18nServiceScript.t("feed.drew_cards", { "player": pen_name, "count": p_n }), "penalty")
			elif et == "JUMP_IN":
				var ji_pid := str(ev.get("player_id", ""))
				var ji_name := str(cartridge.player_map.get(ji_pid, {}).get("name", ji_pid)) if cartridge != null else ji_pid
				push_action_feed(I18nServiceScript.t("feed.jump_in", { "player": ji_name }), "special")
	if is_action_val:
		is_special = true
		if animator != null:
			match val_str:
				"reverse": animator.animate_special_callout(hud_layer, "RICHTUNGSWECHSEL ⇄", Color(0.28, 0.80, 1.0))
				"draw_two": animator.animate_special_callout(hud_layer, "+2 ZIEHEN!", Color(1.0, 0.65, 0.15))
				"draw_four", "wild_reverse_draw_four": animator.animate_special_callout(hud_layer, "+4 BRUTAL!", Color(1.0, 0.40, 0.16))
				"draw_five": animator.animate_special_callout(hud_layer, "+5 DUNKEL!", Color(0.96, 0.25, 0.65))
				"wild_draw_six": animator.animate_special_callout(hud_layer, "+6 GNADENLOS!", Color(1.0, 0.25, 0.35))
				"wild_draw_ten": animator.animate_special_callout(hud_layer, "+10 GNADENLOS!!", Color(1.0, 0.15, 0.22))
				"wild_draw_four": animator.animate_special_callout(hud_layer, "+4 FARBWAHL!", Color(0.82, 0.36, 1.0))

	if sfx_player != null:
		sfx_player.play_card_swoosh()
		if is_special:
			sfx_player.play_special_impact()
		else:
			sfx_player.play_card_snap()

	if animator != null and active_table_3d != null and discard_pile_3d_root != null:
		if card_placement.is_empty() and played_card.get("placement") is Dictionary:
			card_placement = played_card["placement"]
		var total_p = maxi(2, cartridge.players.size()) if cartridge != null else 4
		var from_pos = _get_seat_3d_anchor(seat_idx, total_p, 0) + Vector3(0.0, 0.08, 0.0)
		var land_x := float(card_placement.get("x", 0.0))
		var land_z := float(card_placement.get("z", 0.0))
		var land_yaw := float(card_placement.get("yaw_deg", _rng_visual.randf_range(-11.0, 11.0)))
		var to_pos = discard_pile_3d_root.global_position + Vector3(land_x, 0.025, land_z)
		var to_rot = Vector3(0.0, land_yaw, 0.0)
		animator.animate_3d_card_arc(active_table_3d, CardMeshScene, played_card, from_pos, to_pos, to_rot, Vector3.ONE * 2.15, active_card_skin, colorblind_mode, face_up, Callable(), card_placement)

func _show_skip_overlay(sk_name: String, skipped_seat: int = -1) -> void:
	if skip_banner_panel != null:
		skip_banner_panel.visible = false
	if skip_overlay != null and skip_overlay_name_label != null:
		skip_overlay_name_label.text = "%s setzt aus!" % sk_name
		skip_overlay.visible = true
		if not reduced_motion and is_inside_tree() and animator != null and animator.get_flight_duration() > 0.0:
			skip_overlay.pivot_offset = skip_overlay.size * 0.5
			skip_overlay.scale = Vector2(0.72, 0.72)
			skip_overlay.modulate.a = 0.0
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(skip_overlay, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(skip_overlay, "modulate:a", 1.0, 0.14)
		else:
			skip_overlay.scale = Vector2.ONE
			skip_overlay.modulate.a = 1.0
	match_event_occurred.emit({
		"type": "PLAYER_SKIPPED_EVENT",
		"skipped_name": sk_name,
		"skipped_seat": skipped_seat
	})

func _count_drawn_cards_from_events(events: Array) -> int:
	var total := 0
	for ev in events:
		if not (ev is Dictionary):
			continue
		var et := str(ev.get("type", ""))
		if et == "PENALTY_DRAWN" or et == "COLOR_ROULETTE_DRAWN" or et == "UNO_CAUGHT":
			total += maxi(1, int(ev.get("count", 1)))
		elif et == "CARD_DRAWN":
			total += 1
	return maxi(1, total)

func _animate_draw_to_seat(seat_idx: int, face_up: bool) -> void:
	if animator == null or active_table_3d == null or draw_pile_3d_root == null:
		return
	var total_p = maxi(2, cartridge.players.size()) if cartridge != null else 4
	var from_pos = draw_pile_3d_root.global_position + Vector3(0.0, 0.03, 0.0)
	var to_pos = _get_seat_3d_anchor(seat_idx, total_p, 0) + Vector3(0.0, 0.08, 0.0)
	animator.animate_3d_card_arc(active_table_3d, CardMeshScene, { "masked": true }, from_pos, to_pos, Vector3(45.0, 0.0, 0.0 if face_up else 180.0), Vector3.ONE * 1.9, active_card_skin, colorblind_mode, false)

func _animate_staggered_draws_to_seat(seat_idx: int, count: int, face_up: bool, emit_ws_event: bool = true) -> void:
	var draw_n := clampi(count, 1, 10)
	if emit_ws_event:
		match_event_occurred.emit({
			"type": "CARD_DRAWN_EVENT",
			"seat": seat_idx,
			"count": maxi(1, count)
		})
	var dur: float = float(animator.get_flight_duration()) if animator != null else 0.0
	if dur <= 0.0 or not is_inside_tree():
		return
	var stagger := 0.12 if active_bot_speed == "fast" else 0.24
	var total_span := float(maxi(0, draw_n - 1)) * stagger + dur + 0.25
	_draw_anim_until_ms = maxi(_draw_anim_until_ms, Time.get_ticks_msec() + int(total_span * 1000.0))

	_draw_counter_gen += 1
	var c_gen := _draw_counter_gen
	var gen := _match_gen_id
	for i in range(draw_n):
		var step_delay := float(i) * stagger
		var step_num := i + 1
		var run_step := func() -> void:
			if gen != _match_gen_id or not is_inside_tree():
				return
			if draw_n >= 2 and draw_counter_panel != null and draw_counter_label != null:
				draw_counter_label.text = "+%d / %d" % [step_num, draw_n]
				draw_counter_panel.visible = true
			if sfx_player != null:
				sfx_player.play_draw_pop()
			_animate_draw_to_seat(seat_idx, face_up)

		if step_delay <= 0.001:
			run_step.call()
		else:
			get_tree().create_timer(step_delay).timeout.connect(run_step)

	if draw_n >= 2 and draw_counter_panel != null:
		var hide_delay := float(draw_n - 1) * stagger + dur + 0.35
		get_tree().create_timer(hide_delay).timeout.connect(func():
			if c_gen == _draw_counter_gen and is_instance_valid(draw_counter_panel):
				draw_counter_panel.visible = false
		)

# --- Turn Time Limit & Paced Bot Turn Sequencer ---

func _emit_turn_timer_sync(turn_seat: int) -> void:
	if cartridge == null or cartridge.is_round_over():
		match_event_occurred.emit({
			"type": "TURN_TIMER_SYNC",
			"limit": 0.0,
			"remaining": 0.0,
			"turn_seat": turn_seat
		})
		return
	match_event_occurred.emit({
		"type": "TURN_TIMER_SYNC",
		"limit": turn_time_limit_sec,
		"remaining": _turn_time_left,
		"turn_seat": turn_seat
	})

func _update_turn_timer_visual() -> void:
	if turn_time_limit_sec <= 0.0 or cartridge == null or cartridge.is_round_over():
		if turn_timer_panel != null:
			turn_timer_panel.visible = false
		for fc in [_turn_pill_fuse, _active_roster_fuse, _active_badge_fuse]:
			if fc != null and is_instance_valid(fc):
				fc.set_fuse_progress(0.0, false)
		return
	var pub: Dictionary = cartridge.get_public_state()
	var turn_s: int = int(pub.get("current_turn_seat", 0))
	var act_p: Dictionary = cartridge.get_player_by_seat(turn_s)
	var is_bot := bool(act_p.get("is_bot", false))
	var prog := 0.0 if is_bot else clampf(_turn_time_left / turn_time_limit_sec, 0.0, 1.0)
	for fc in [_turn_pill_fuse, _active_roster_fuse, _active_badge_fuse]:
		if fc != null and is_instance_valid(fc):
			fc.set_fuse_progress(prog, not is_bot)
	if turn_timer_panel == null or turn_timer_label == null or turn_timer_bar == null:
		return
	turn_timer_panel.visible = true
	if is_bot:
		turn_timer_label.text = "🤖 Bot am Zug"
		turn_timer_bar.value = 100.0
		turn_timer_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92, 0.95))
	else:
		var secs := maxi(0, int(ceil(_turn_time_left)))
		turn_timer_label.text = "⏱ %ds" % secs
		turn_timer_bar.value = prog * 100.0
		if secs <= 5:
			turn_timer_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38, 1.0))
		elif secs <= 10:
			turn_timer_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35, 1.0))
		else:
			turn_timer_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))

func _sync_turn_timer_from_state(pub_state: Dictionary) -> void:
	if turn_time_limit_sec <= 0.0 or cartridge == null or cartridge.is_round_over():
		_update_turn_timer_visual()
		if not _turn_timer_sig.is_empty():
			_turn_timer_sig = ""
			_emit_turn_timer_sync(-1)
		return
	var turn_s := int(pub_state.get("current_turn_seat", 0))
	var sig := "%d|%d" % [turn_s, cartridge.discard_pile.size()]
	if sig != _turn_timer_sig:
		_turn_timer_sig = sig
		_turn_time_left = turn_time_limit_sec
		_turn_timer_sync_accum = 0.0
		_emit_turn_timer_sync(turn_s)
	_update_turn_timer_visual()

func _tick_turn_timer(delta: float) -> void:
	if turn_time_limit_sec <= 0.0 or cartridge == null or cartridge.is_round_over():
		return
	if (curtain_overlay != null and curtain_overlay.visible) or (challenge_reveal_overlay != null and challenge_reveal_overlay.visible) or (round_over_overlay != null and round_over_overlay.visible):
		return
	var pub: Dictionary = cartridge.get_public_state()
	var turn_s: int = int(pub.get("current_turn_seat", 0))
	var act_p: Dictionary = cartridge.get_player_by_seat(turn_s)
	if bool(act_p.get("is_bot", false)):
		return
	_turn_time_left = maxf(0.0, _turn_time_left - delta)
	_turn_timer_sync_accum += delta
	_update_turn_timer_visual()
	if _turn_timer_sync_accum >= 1.0:
		_turn_timer_sync_accum = 0.0
		_emit_turn_timer_sync(turn_s)
	if _turn_time_left <= 0.0:
		_on_turn_time_expired()

func _on_turn_time_expired() -> void:
	if cartridge == null or cartridge.is_round_over():
		return
	if color_wheel != null and color_wheel.visible:
		color_wheel.close_wheel()
		pending_wild_card_id = ""
		_pending_throw_vector = {}

	var pub_before: Dictionary = cartridge.get_public_state()
	var from_seat: int = int(pub_before.get("current_turn_seat", 0))
	var res: Dictionary = cartridge.handle_turn_timeout_random()
	_turn_time_left = turn_time_limit_sec
	_turn_timer_sig = ""
	if res.get("success", false):
		_show_status_toast("⏰ Zeit abgelaufen — automatischer Zug!")
		if str(res.get("auto_action", "")) == "draw":
			var draw_cnt := _count_drawn_cards_from_events(res.get("events", []))
			_animate_staggered_draws_to_seat(from_seat, draw_cnt, from_seat == 0)
		else:
			_trigger_action_feedback(res.get("events", []), from_seat, res.get("card", cartridge.get_top_discard()), true)
		_post_human_turn()
	refresh_display()

func _has_any_human_reaction_opportunity() -> bool:
	if cartridge == null or cartridge.is_round_over():
		return false
	if not cartridge.get_catchable_uno_players("").is_empty():
		return true
	for p in cartridge.players:
		if not (p is Dictionary) or bool(p.get("is_bot", false)):
			continue
		var pid := str(p.get("player_id", ""))
		if pid.is_empty():
			continue
		if cartridge.can_challenge_plus_four(pid):
			return true
		if cartridge.has_method("get_jump_in_cards") and not cartridge.get_jump_in_cards(pid).is_empty():
			return true
	return false

func _compute_next_bot_delay() -> float:
	var bot_delay: float = float(animator.get_bot_delay()) if animator != null else 0.0
	if bot_delay <= 0.0:
		return 0.0
	var rem_draw := maxf(0.0, float(_draw_anim_until_ms - Time.get_ticks_msec()) / 1000.0)
	var reaction_open := (center_reaction_panel != null and center_reaction_panel.visible) or (_skip_banner_time_left > 0.0)
	var need_pause := reaction_open or _has_any_human_reaction_opportunity()
	var base := maxf(bot_delay, 2.8) if need_pause else bot_delay
	return maxf(base, rem_draw + 0.35)

func _post_human_turn() -> void:
	if cartridge == null or cartridge.is_round_over():
		return

	var bot_delay := _compute_next_bot_delay()
	if bot_delay <= 0.0 or not is_inside_tree() or _bot_turn_timer == null:
		_run_bot_turns_sync()
		_finish_turn_cycle()
	else:
		var pub = cartridge.get_public_state()
		var turn_seat = int(pub.get("current_turn_seat", 0))
		var active_player = cartridge.get_player_by_seat(turn_seat)
		if bool(active_player.get("is_bot", false)):
			_bot_sequence_running = true
			_bot_turn_timer.start(bot_delay)
		else:
			_finish_turn_cycle()

func _try_bot_catch_uno(bot_pid: String, animate: bool) -> void:
	if cartridge == null or cartridge.is_round_over() or cartridge.bot_ai == null:
		return
	var candidates: Array = cartridge.get_catchable_uno_players(bot_pid)
	if candidates.is_empty():
		return
	if not cartridge.bot_ai.should_catch_uno(active_bot_difficulty, cartridge.rng):
		return
	var target: Dictionary = candidates[0]
	var target_pid := str(target.get("player_id", ""))
	if target_pid.is_empty():
		return
	var res: Dictionary = cartridge.handle_action(bot_pid, { "type": "ACTION_CATCH_UNO", "target_player_id": target_pid })
	if bool(res.get("success", false)) and animate:
		var bot_name := str(cartridge.player_map.get(bot_pid, {}).get("name", bot_pid))
		var target_name := str(target.get("name", target_pid))
		var t_seat := int(target.get("seat", -1))
		_show_status_toast("🚨 %s hat %s ohne LETZTE! erwischt (+2)!" % [bot_name, target_name])
		if sfx_player != null:
			sfx_player.play_special_impact()
		if t_seat >= 0:
			_animate_staggered_draws_to_seat(t_seat, 2, target_pid == current_player_id)

func _run_bot_turns_sync() -> void:
	for _i in range(64):
		if cartridge.is_round_over():
			break
		var pub = cartridge.get_public_state()
		var turn_seat = int(pub.get("current_turn_seat", 0))
		var active_player = cartridge.get_player_by_seat(turn_seat)
		if bool(active_player.get("is_bot", false)):
			var pid = str(active_player.get("player_id", ""))
			_try_bot_catch_uno(pid, false)
			if cartridge.is_round_over():
				break
			var bot_act = cartridge.get_bot_action(pid, active_bot_difficulty)
			cartridge.handle_action(pid, bot_act)
		else:
			break

func _has_local_challenge_opportunity() -> bool:
	if cartridge == null:
		return false
	for hid in _local_human_ids:
		if cartridge.can_challenge_plus_four(hid):
			return true
	return false

func _on_bot_turn_timer_timeout() -> void:
	if cartridge == null or cartridge.is_round_over() or not is_inside_tree():
		_bot_sequence_running = false
		_finish_turn_cycle()
		return

	var pub = cartridge.get_public_state()
	var turn_seat = int(pub.get("current_turn_seat", 0))
	var active_player = cartridge.get_player_by_seat(turn_seat)
	if not bool(active_player.get("is_bot", false)):
		_bot_sequence_running = false
		_finish_turn_cycle()
		return

	var pid = str(active_player.get("player_id", ""))
	_try_bot_catch_uno(pid, true)
	if cartridge.is_round_over():
		_bot_sequence_running = false
		refresh_display()
		return
	var bot_act = cartridge.get_bot_action(pid, active_bot_difficulty)
	var res = cartridge.handle_action(pid, bot_act)
	if res.get("success", false):
		_record_turn_metric(pid, false, 0)
		if str(bot_act.get("type", "")) == "ACTION_DRAW_CARD":
			var draw_cnt := _count_drawn_cards_from_events(res.get("events", []))
			_record_turn_metric(pid, false, draw_cnt)
			var b_name := str(active_player.get("name", pid))
			push_action_feed(I18nServiceScript.t("feed.drew_cards", { "player": b_name, "count": draw_cnt }), "draw")
			_animate_staggered_draws_to_seat(turn_seat, draw_cnt, false)
		else:
			_trigger_action_feedback(res.get("events", []), turn_seat, cartridge.get_top_discard(), true)
	refresh_display()

	if cartridge.is_round_over():
		_bot_sequence_running = false
		return

	var next_pub = cartridge.get_public_state()
	var next_seat = int(next_pub.get("current_turn_seat", 0))
	var next_p = cartridge.get_player_by_seat(next_seat)
	var next_delay := _compute_next_bot_delay()
	if bool(next_p.get("is_bot", false)):
		if next_delay > 0.0:
			_bot_turn_timer.start(next_delay)
		else:
			_run_bot_turns_sync()
			_bot_sequence_running = false
			_finish_turn_cycle()
	else:
		_bot_sequence_running = false
		_finish_turn_cycle()

func _finish_turn_cycle() -> void:
	if cartridge == null or cartridge.is_round_over():
		refresh_display()
		return
	var pub = cartridge.get_public_state()
	var next_seat = int(pub.get("current_turn_seat", 0))
	var next_p = cartridge.get_player_by_seat(next_seat)
	var next_pid = str(next_p.get("player_id", current_player_id))
	if next_pid in _local_human_ids:
		var use_curtain = (_local_human_ids.size() > 1 and active_view_mode != "table_role")
		current_player_id = next_pid
		if use_curtain and next_pid != _last_revealed_human_id and pass_and_play_ctrl != null:
			pass_and_play_ctrl.advance_to_seat(next_seat, next_pid, false)
	refresh_display()

func _on_sort_hand_btn_pressed() -> void:
	if cartridge == null:
		return
	cartridge.handle_action(current_player_id, { "type": "ACTION_SORT_HAND", "mode": "auto" })
	refresh_display()

func _on_shuffle_hand_btn_pressed() -> void:
	if cartridge == null:
		return
	cartridge.handle_action(current_player_id, { "type": "ACTION_SHUFFLE_HAND" })
	refresh_display()

func _on_catch_uno_btn_pressed() -> void:
	if cartridge == null:
		return
	var candidates = cartridge.get_catchable_uno_players(current_player_id)
	if candidates.is_empty():
		return
	var target_id = str(candidates[0].get("player_id", ""))
	var target_name = str(candidates[0].get("name", target_id))
	var res = cartridge.handle_action(current_player_id, { "type": "ACTION_CATCH_UNO", "target_player_id": target_id })
	if res.get("success", false):
		_show_status_toast(I18nServiceScript.t("hud.uno_caught_toast", { "target": target_name, "count": 2 }))
		_animate_staggered_draws_to_seat(int(candidates[0].get("seat", 0)), 2, false)
		if sfx_player != null:
			sfx_player.play_special_impact()
	refresh_display()

func _emit_challenge_reveal_event(res: Dictionary) -> void:
	if not res.get("success", false):
		return
	var offender_id := str(res.get("offender_id", ""))
	var offender_name := str(res.get("offender_name", offender_id))
	var challenger_id := str(res.get("challenger_id", current_player_id))
	var challenger_p = cartridge.player_map.get(challenger_id, {}) if cartridge != null else {}
	var challenger_name := str(challenger_p.get("name", challenger_id))
	var clean_hand: Array[Dictionary] = []
	for c_dict in res.get("offender_hand", []):
		if c_dict is Dictionary:
			clean_hand.append({
				"color": str(c_dict.get("color", "wild")),
				"value": str(c_dict.get("value", "")),
				"name": str(c_dict.get("name", "")),
				"could_have_played": bool(c_dict.get("could_have_played", false))
			})
	match_event_occurred.emit({
		"type": "PLUS_FOUR_CHALLENGE_REVEAL",
		"challenge_won": bool(res.get("challenge_won", false)),
		"offender_id": offender_id,
		"offender_name": offender_name,
		"challenger_id": challenger_id,
		"challenger_name": challenger_name,
		"penalty_applied": int(res.get("penalty_applied", 4)),
		"offender_hand": clean_hand
	})

func _on_challenge_plus_four_btn_pressed() -> void:
	if cartridge == null:
		return
	var res = cartridge.handle_action(current_player_id, { "type": "ACTION_CHALLENGE_PLUS_FOUR" })
	if res.get("success", false):
		_show_challenge_reveal_overlay(res)
		_emit_challenge_reveal_event(res)
		_finish_turn_cycle()
	else:
		_show_status_toast(str(res.get("error", "")))
		refresh_display()

func _show_challenge_reveal_overlay(res: Dictionary) -> void:
	if challenge_reveal_overlay == null:
		return
	var won = bool(res.get("challenge_won", false))
	var offender_name = str(res.get("offender_name", res.get("offender_id", "Player")))
	var challenger_id = str(res.get("challenger_id", current_player_id))
	var challenger_p = cartridge.player_map.get(challenger_id, {}) if cartridge != null else {}
	var challenger_name = str(challenger_p.get("name", challenger_id))
	var applied = int(res.get("penalty_applied", 4))

	if challenge_result_title != null:
		if won:
			challenge_result_title.text = I18nServiceScript.t("hud.challenge_won_title", { "offender": offender_name, "count": applied })
		else:
			challenge_result_title.text = I18nServiceScript.t("hud.challenge_lost_title", { "challenger": challenger_name, "count": applied })
	if challenge_result_subtitle != null:
		challenge_result_subtitle.text = I18nServiceScript.t("hud.challenge_hand_subtitle", { "offender": offender_name })

	if revealed_cards_row != null:
		for child in revealed_cards_row.get_children():
			child.queue_free()
		var revealed: Array = res.get("offender_hand", [])
		for c_dict in revealed:
			if not (c_dict is Dictionary):
				continue
			var frame = PanelContainer.new()
			var guilty = bool(c_dict.get("could_have_played", false))
			var border_col = Color(1.0, 0.84, 0.16, 1.0) if guilty else Color(0.28, 0.42, 0.62, 0.65)
			frame.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.06, 0.09, 0.16, 0.95), border_col, 10, 6))
			var tex_rect = TextureRect.new()
			tex_rect.custom_minimum_size = Vector2(96, 136)
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.texture = CardTextureGenScript.get_card_front_texture(c_dict, active_card_skin, colorblind_mode)
			if not guilty:
				tex_rect.modulate = Color(0.75, 0.78, 0.85, 0.90)
			frame.add_child(tex_rect)
			revealed_cards_row.add_child(frame)

	challenge_reveal_overlay.visible = true

func _on_close_challenge_overlay_pressed() -> void:
	if challenge_reveal_overlay != null:
		challenge_reveal_overlay.visible = false
	if cartridge != null and not cartridge.is_round_over():
		var pub = cartridge.get_public_state()
		var cur_p = cartridge.get_player_by_seat(int(pub.get("current_turn_seat", 0)))
		if bool(cur_p.get("is_bot", false)):
			_post_human_turn()

func execute_remote_player_action(player_id: String, action_type: String, payload: Dictionary = {}) -> Dictionary:
	if cartridge == null:
		return { "success": false, "error": "No active match" }
	if action_type == "ACTION_SEND_EMOTE":
		var emote_id = str(payload.get("emote_id", "👋"))
		_on_emote_pressed(emote_id)
		return { "success": true }

	var act: Dictionary = { "type": action_type }
	for k in payload.keys():
		act[k] = payload[k]

	var pub_before = cartridge.get_public_state()
	var turn_before = int(pub_before.get("current_turn_seat", 0))
	var res = cartridge.handle_action(player_id, act)
	if res.get("success", false):
		_record_turn_metric(player_id, false, 0)
		if action_type == "ACTION_PLAY_CARD" or action_type == "ACTION_JUMP_IN":
			var actor_seat := int(cartridge.player_map.get(player_id, {}).get("seat", turn_before))
			_trigger_action_feedback(res.get("events", []), actor_seat, cartridge.get_top_discard(), true)
		elif action_type == "ACTION_DRAW_CARD":
			var r_cnt := _count_drawn_cards_from_events(res.get("events", []))
			_record_turn_metric(player_id, false, r_cnt)
			var r_name := str(cartridge.player_map.get(player_id, {}).get("name", player_id))
			push_action_feed(I18nServiceScript.t("feed.drew_cards", { "player": r_name, "count": r_cnt }), "draw")
			_animate_staggered_draws_to_seat(turn_before, r_cnt, false)
		elif action_type == "ACTION_CALL_UNO":
			if sfx_player != null:
				sfx_player.play_uno_fanfare()
			var c_name := str(cartridge.player_map.get(player_id, {}).get("name", player_id))
			push_action_feed(I18nServiceScript.t("feed.called_uno", { "player": c_name }), "uno")
		elif action_type == "ACTION_CATCH_UNO":
			var t_pid := str(res.get("target_player_id", ""))
			var t_seat := int(cartridge.player_map.get(t_pid, {}).get("seat", -1))
			_record_turn_metric(t_pid, false, 2)
			var t_name := str(cartridge.player_map.get(t_pid, {}).get("name", t_pid))
			push_action_feed(I18nServiceScript.t("feed.uno_caught", { "player": t_name, "count": 2 }), "penalty")
			if t_seat >= 0:
				_animate_staggered_draws_to_seat(t_seat, 2, false)
			if sfx_player != null:
				sfx_player.play_special_impact()
		elif action_type == "ACTION_CHALLENGE_PLUS_FOUR":
			var ch_name := str(cartridge.player_map.get(player_id, {}).get("name", player_id))
			push_action_feed(I18nServiceScript.t("feed.challenged_p4", { "player": ch_name }), "special")
			_emit_challenge_reveal_event(res)
			if _local_human_ids.size() > 0:
				_show_challenge_reveal_overlay(res)
		_post_human_turn()
	refresh_display()
	return res

func _check_round_over() -> void:
	if cartridge == null or not cartridge.is_round_over():
		return
	var res = cartridge.get_round_results()
	var winner_id = str(res.get("winner_player_id", ""))
	var score = int(res.get("score_earned", 0))
	if not _round_recorded:
		_round_recorded = true
		record_series_round(res, cartridge.players)
		if sfx_player != null:
			sfx_player.play_uno_fanfare()
		if stats_svc != null:
			var elapsed = maxi(1, int(Time.get_unix_time_from_system()) - _match_start_unix)
			stats_svc.record_match_result({
				"game_id": "uno",
				"my_player_id": "p0",
				"winner_id": winner_id,
				"duration_seconds": elapsed
			})
	_render_round_over_overlay(res, winner_id, score)

func _render_round_over_overlay(res: Dictionary, winner_id: String, score: int) -> void:
	if round_over_overlay == null:
		return
	round_over_overlay.visible = true
	if winner_label != null:
		var win_p = cartridge.player_map.get(winner_id, {}) if cartridge != null else {}
		var win_name = str(win_p.get("name", winner_id))
		winner_label.text = I18nServiceScript.t("hud.round_over_win", {"player": win_name, "score": score})

	var summary := build_round_summary_payload()
	var standings: Array = summary.get("standings", [])
	var highlights: Array = summary.get("highlights", [])
	var r_status: Dictionary = summary.get("rematch_status", {})

	if podium_row != null:
		for ch in podium_row.get_children():
			podium_row.remove_child(ch)
			ch.queue_free()
		var order_indices := [1, 0, 2] if standings.size() >= 3 else ([0, 1] if standings.size() == 2 else [0])
		for idx in order_indices:
			if idx < 0 or idx >= standings.size():
				continue
			var entry: Dictionary = standings[idx]
			var rank_num := int(entry.get("rank", idx + 1))
			var pod := PanelContainer.new()
			pod.custom_minimum_size = Vector2(150.0, 118.0 if rank_num == 1 else (96.0 if rank_num == 2 else 84.0))
			pod.size_flags_vertical = Control.SIZE_SHRINK_END
			var is_first := (rank_num == 1)
			var p_bg := Color(0.24, 0.19, 0.07, 0.94) if is_first else Color(0.10, 0.13, 0.21, 0.90)
			var p_br := Color(1.0, 0.84, 0.24, 0.96) if is_first else Color(0.60, 0.72, 0.88, 0.45)
			pod.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(p_bg, p_br, 14, 10))
			var v := VBoxContainer.new()
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			v.add_theme_constant_override("separation", 4)
			var medal := Label.new()
			medal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			medal.text = "🥇 #1" if rank_num == 1 else ("🥈 #2" if rank_num == 2 else "🥉 #3")
			medal.add_theme_font_size_override("font_size", 18 if is_first else 15)
			v.add_child(medal)
			var nm := Label.new()
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nm.clip_text = true
			nm.text = str(entry.get("name", ""))
			nm.add_theme_font_size_override("font_size", 15)
			v.add_child(nm)
			var pts := Label.new()
			pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pts.text = "+%d Pkt" % int(entry.get("round_points", 0))
			pts.add_theme_font_size_override("font_size", 12)
			pts.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
			v.add_child(pts)
			pod.add_child(v)
			podium_row.add_child(pod)

	if highlights_row != null:
		for ch in highlights_row.get_children():
			highlights_row.remove_child(ch)
			ch.queue_free()
		for h in highlights:
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", UIThemeScript.make_badge_pill(Color(0.14, 0.18, 0.28, 0.92), Color(0.95, 0.75, 0.28, 0.55)))
			var h_lbl := Label.new()
			h_lbl.add_theme_font_size_override("font_size", 13)
			h_lbl.text = "%s %s: %s (%s)" % [str(h.get("icon", "✨")), str(h.get("title", "")), str(h.get("player_name", "")), str(h.get("detail", ""))]
			chip.add_child(h_lbl)
			highlights_row.add_child(chip)

	if standings_list != null:
		for ch in standings_list.get_children():
			standings_list.remove_child(ch)
			ch.queue_free()
		for entry in standings:
			var row_p := PanelContainer.new()
			row_p.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.08, 0.11, 0.18, 0.86), Color(1.0, 1.0, 1.0, 0.10), 10, 8))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			var l_rank := Label.new()
			l_rank.custom_minimum_size = Vector2(44, 0)
			l_rank.text = "#%d" % int(entry.get("rank", 1))
			hb.add_child(l_rank)
			var l_name := Label.new()
			l_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l_name.clip_text = true
			l_name.text = str(entry.get("name", ""))
			hb.add_child(l_name)
			var l_cards := Label.new()
			l_cards.text = "%d 🃏" % int(entry.get("remaining_cards", 0))
			hb.add_child(l_cards)
			var l_series := Label.new()
			l_series.text = I18nServiceScript.t("podium.series_fmt", {
				"wins": int(entry.get("series_wins", 0)),
				"points": int(entry.get("series_points", 0))
			})
			hb.add_child(l_series)
			row_p.add_child(hb)
			standings_list.add_child(row_p)

	if rematch_ready_label != null:
		rematch_ready_label.text = I18nServiceScript.t("podium.rematch_ready_fmt", {
			"ready": int(r_status.get("ready_count", 0)),
			"total": int(r_status.get("total_count", 0))
		})

func compute_podium_standings(players_list: Array, round_res: Dictionary, hand_counts: Dictionary = {}, series_data: Dictionary = {}) -> Array[Dictionary]:
	var winner_id := str(round_res.get("winner_player_id", ""))
	var earned := int(round_res.get("score_earned", 0))
	var placements_raw: Array = round_res.get("placements", [])
	var placement_map: Dictionary = {}
	for i in range(placements_raw.size()):
		placement_map[str(placements_raw[i])] = i

	var entries: Array[Dictionary] = []
	for p in players_list:
		if not (p is Dictionary):
			continue
		var pid := str(p.get("player_id", ""))
		if pid.is_empty():
			continue
		var is_win := (pid == winner_id) or (placement_map.has(pid) and int(placement_map[pid]) == 0)
		var rem_cards := int(hand_counts.get(pid, 0))
		var ser: Dictionary = series_data.get(pid, {}) if series_data.get(pid) is Dictionary else {}
		entries.append({
			"player_id": pid,
			"name": str(p.get("name", pid)),
			"seat": int(p.get("seat", 0)),
			"remaining_cards": rem_cards,
			"round_points": earned if is_win else 0,
			"series_wins": int(ser.get("wins", 0)),
			"series_points": int(ser.get("points", 0)),
			"is_winner": is_win,
			"eliminated": bool(p.get("eliminated", false)),
			"_place_idx": int(placement_map.get(pid, 9999))
		})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["is_winner"]) != bool(b["is_winner"]):
			return bool(a["is_winner"])
		if int(a["_place_idx"]) != int(b["_place_idx"]):
			return int(a["_place_idx"]) < int(b["_place_idx"])
		if bool(a["eliminated"]) != bool(b["eliminated"]):
			return not bool(a["eliminated"])
		if int(a["remaining_cards"]) != int(b["remaining_cards"]):
			return int(a["remaining_cards"]) < int(b["remaining_cards"])
		return int(a["seat"]) < int(b["seat"])
	)

	for idx in range(entries.size()):
		entries[idx]["rank"] = idx + 1
		entries[idx].erase("_place_idx")
	return entries

func compute_round_highlights(metrics: Dictionary, players_list: Array, _round_res: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if metrics.is_empty() or players_list.is_empty():
		return out
	var name_map: Dictionary = {}
	for p in players_list:
		if p is Dictionary:
			var pid := str(p.get("player_id", ""))
			if not pid.is_empty():
				name_map[pid] = str(p.get("name", pid))

	var max_draws := 0
	var draws_pid := ""
	var max_actions := 0
	var actions_pid := ""
	var best_avg_ms := 999999999.0
	var fastest_pid := ""

	for pid_raw in metrics.keys():
		var pid := str(pid_raw)
		var m = metrics[pid_raw]
		if not (m is Dictionary):
			continue
		var d := int(m.get("draws", 0))
		if d > max_draws:
			max_draws = d
			draws_pid = pid
		var a := int(m.get("action_cards", 0))
		if a > max_actions:
			max_actions = a
			actions_pid = pid
		var t_cnt := int(m.get("turn_count", 0))
		var t_ms := float(m.get("turn_time_ms", 0.0))
		if t_cnt > 0 and t_ms > 0.0:
			var avg := t_ms / float(t_cnt)
			if avg < best_avg_ms:
				best_avg_ms = avg
				fastest_pid = pid

	if max_draws >= 2 and not draws_pid.is_empty():
		out.append({
			"id": "most_drawn",
			"icon": "🧲",
			"title": I18nServiceScript.t("podium.hl_most_drawn"),
			"detail": "+%d" % max_draws,
			"player_id": draws_pid,
			"player_name": str(name_map.get(draws_pid, draws_pid))
		})
	if not fastest_pid.is_empty():
		out.append({
			"id": "fastest_turn",
			"icon": "⚡",
			"title": I18nServiceScript.t("podium.hl_fastest"),
			"detail": "%.1fs" % (best_avg_ms / 1000.0),
			"player_id": fastest_pid,
			"player_name": str(name_map.get(fastest_pid, fastest_pid))
		})
	elif max_actions >= 2 and not actions_pid.is_empty():
		out.append({
			"id": "action_master",
			"icon": "🔥",
			"title": I18nServiceScript.t("podium.hl_actions"),
			"detail": "%dx" % max_actions,
			"player_id": actions_pid,
			"player_name": str(name_map.get(actions_pid, actions_pid))
		})
	return out.slice(0, 2)

func record_series_round(round_res: Dictionary, players_list: Array) -> void:
	var winner_id := str(round_res.get("winner_player_id", ""))
	var earned := int(round_res.get("score_earned", 0))
	for p in players_list:
		if not (p is Dictionary):
			continue
		var pid := str(p.get("player_id", ""))
		if pid.is_empty():
			continue
		if not _series_standings.has(pid):
			_series_standings[pid] = {
				"player_id": pid,
				"name": str(p.get("name", pid)),
				"wins": 0,
				"points": 0
			}
		else:
			_series_standings[pid]["name"] = str(p.get("name", pid))
		if pid == winner_id:
			_series_standings[pid]["wins"] = int(_series_standings[pid]["wins"]) + 1
			_series_standings[pid]["points"] = int(_series_standings[pid]["points"]) + earned

func get_series_standings() -> Dictionary:
	return _series_standings.duplicate(true)

func reset_series_standings() -> void:
	_series_standings.clear()
	_rematch_ready_ids.clear()

func init_rematch_ready(players_list: Array) -> void:
	_rematch_ready_ids.clear()
	for p in players_list:
		if not (p is Dictionary):
			continue
		var pid := str(p.get("player_id", ""))
		if pid.is_empty():
			continue
		var is_bot := bool(p.get("is_bot", false))
		_rematch_ready_ids[pid] = {
			"ready": is_bot,
			"is_bot": is_bot
		}

func set_player_rematch_ready(player_id: String, ready: bool) -> void:
	if player_id.is_empty():
		return
	var entry: Dictionary = _rematch_ready_ids.get(player_id, { "ready": false, "is_bot": false })
	entry["ready"] = ready
	_rematch_ready_ids[player_id] = entry
	if cartridge != null and cartridge.is_round_over() and rematch_ready_label != null:
		var st := get_rematch_status()
		rematch_ready_label.text = I18nServiceScript.t("podium.rematch_ready_fmt", {
			"ready": int(st["ready_count"]),
			"total": int(st["total_count"])
		})

func remove_rematch_player(player_id: String) -> void:
	_rematch_ready_ids.erase(player_id)

func get_rematch_status() -> Dictionary:
	var ready_ids: Array[String] = []
	var total := _rematch_ready_ids.size()
	var ready_count := 0
	var all_humans := true
	for pid in _rematch_ready_ids.keys():
		var e: Dictionary = _rematch_ready_ids[pid]
		var r := bool(e.get("ready", false))
		var b := bool(e.get("is_bot", false))
		if r:
			ready_count += 1
			ready_ids.append(str(pid))
		elif not b:
			all_humans = false
	return {
		"ready_count": ready_count,
		"total_count": total,
		"ready_ids": ready_ids,
		"all_humans_ready": all_humans
	}

func build_round_summary_payload() -> Dictionary:
	if cartridge == null:
		return {}
	var res: Dictionary = cartridge.get_round_results()
	var hand_counts: Dictionary = {}
	for p in cartridge.players:
		if p is Dictionary:
			var pid := str(p.get("player_id", ""))
			hand_counts[pid] = cartridge.get_player_card_count(pid)
	var standings := compute_podium_standings(cartridge.players, res, hand_counts, _series_standings)
	var highlights := compute_round_highlights(_round_metrics, cartridge.players, res)
	var rematch_st := get_rematch_status()
	return {
		"winner_player_id": str(res.get("winner_player_id", "")),
		"score_earned": int(res.get("score_earned", 0)),
		"standings": standings,
		"highlights": highlights,
		"series": _series_standings.duplicate(true),
		"rematch_status": rematch_st
	}

func _record_turn_metric(player_id: String, is_action_card: bool, draws_count: int) -> void:
	if player_id.is_empty():
		return
	if not _round_metrics.has(player_id):
		_round_metrics[player_id] = { "draws": 0, "action_cards": 0, "turn_time_ms": 0, "turn_count": 0 }
	var m: Dictionary = _round_metrics[player_id]
	if is_action_card:
		m["action_cards"] = int(m["action_cards"]) + 1
	if draws_count > 0:
		m["draws"] = int(m["draws"]) + draws_count
	if not is_action_card and draws_count == 0:
		var now_ms := Time.get_ticks_msec()
		var elapsed_ms := clampi(now_ms - _turn_started_ms, 100, 120000) if _turn_started_ms > 0 else 1500
		m["turn_time_ms"] = int(m["turn_time_ms"]) + elapsed_ms
		m["turn_count"] = int(m["turn_count"]) + 1
		_turn_started_ms = now_ms

func _trigger_atmosphere_pulse(col: Color, power: float) -> void:
	if reduced_motion:
		_atmosphere_pulse_power = 0.0
		return
	_atmosphere_pulse_color = col
	_atmosphere_pulse_power = clampf(power, 0.0, 1.0)

static func _sanitize_feed_text(raw: String) -> String:
	var clean := raw.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	while "  " in clean:
		clean = clean.replace("  ", " ")
	return clean.substr(0, 120)

func push_action_feed(text: String, kind: String = "info", duration_sec: float = ACTION_FEED_TTL_SEC) -> void:
	var clean := _sanitize_feed_text(text)
	if clean.is_empty():
		return
	var entry := {
		"text": clean,
		"kind": kind,
		"ttl": maxf(0.5, duration_sec)
	}
	_action_feed_history.append(entry.duplicate())
	if _action_feed_history.size() > MAX_ACTION_FEED_HISTORY:
		_action_feed_history = _action_feed_history.slice(_action_feed_history.size() - MAX_ACTION_FEED_HISTORY)

	_action_feed_toasts.append(entry)
	if _action_feed_toasts.size() > MAX_ACTION_FEED_TOASTS:
		_action_feed_toasts = _action_feed_toasts.slice(_action_feed_toasts.size() - MAX_ACTION_FEED_TOASTS)

	_render_action_feed_overlay()
	_render_action_history_drawer()
	match_event_occurred.emit({
		"type": "ACTION_FEED_EVENT",
		"text": clean,
		"kind": kind
	})

func tick_action_feed(delta: float) -> void:
	if _action_feed_toasts.is_empty():
		return
	var changed := false
	var remaining: Array[Dictionary] = []
	for item in _action_feed_toasts:
		var ttl := float(item.get("ttl", 0.0)) - delta
		if ttl > 0.0:
			item["ttl"] = ttl
			remaining.append(item)
		else:
			changed = true
	if changed:
		_action_feed_toasts = remaining
		_render_action_feed_overlay()

func get_action_feed_history() -> Array[Dictionary]:
	return _action_feed_history.duplicate(true)

func get_visible_action_toasts() -> Array[Dictionary]:
	return _action_feed_toasts.duplicate(true)

func _render_action_feed_overlay() -> void:
	if action_feed_overlay == null:
		return
	for ch in action_feed_overlay.get_children():
		action_feed_overlay.remove_child(ch)
		ch.queue_free()
	for item in _action_feed_toasts:
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kind := str(item.get("kind", "info"))
		var br := Color(1.0, 0.42, 0.32, 0.72) if kind == "penalty" else (Color(0.96, 0.76, 0.24, 0.75) if kind in ["special", "uno"] else Color(1.0, 1.0, 1.0, 0.16))
		pill.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.05, 0.08, 0.14, 0.80), br, 10, 6))
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.clip_text = true
		lbl.text = str(item.get("text", ""))
		pill.add_child(lbl)
		action_feed_overlay.add_child(pill)

func _render_action_history_drawer() -> void:
	if history_list == null:
		return
	for ch in history_list.get_children():
		history_list.remove_child(ch)
		ch.queue_free()
	if _action_feed_history.is_empty():
		var empty_l := Label.new()
		empty_l.add_theme_font_size_override("font_size", 12)
		empty_l.text = I18nServiceScript.t("feed.empty")
		history_list.add_child(empty_l)
		return
	for i in range(_action_feed_history.size() - 1, -1, -1):
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.text = "• %s" % str(_action_feed_history[i].get("text", ""))
		history_list.add_child(lbl)

# --- Signals & Quick Controls ---

func _on_play_again_pressed() -> void:
	configure_match(_last_options)

func _on_manage_lobby_pressed() -> void:
	_on_back_button_pressed()

func _on_back_button_pressed() -> void:
	if cartridge != null and not cartridge.is_round_over() and leave_confirm_dialog != null:
		leave_confirm_dialog.visible = true
		if cancel_leave_btn != null and is_inside_tree():
			cancel_leave_btn.grab_focus()
		return
	confirm_leave_to_hub()

func cancel_leave_to_hub() -> void:
	if leave_confirm_dialog != null:
		leave_confirm_dialog.visible = false

func confirm_leave_to_hub() -> void:
	if leave_confirm_dialog != null:
		leave_confirm_dialog.visible = false
	reset_series_standings()
	_match_gen_id += 1
	_bot_sequence_running = false
	if _bot_turn_timer != null:
		_bot_turn_timer.stop()
	if sfx_player != null:
		sfx_player.stop_ambient_lounge()
	back_requested.emit()

func _get_active_rules_book() -> Dictionary:
	if cartridge != null and cartridge.has_method("get_rules_book"):
		var rb = cartridge.get_rules_book()
		if rb is Dictionary:
			return rb
	return {}

func open_active_game_rules() -> bool:
	var rb := _get_active_rules_book()
	if rb.is_empty() or _rules_dialog == null:
		return false
	return _rules_dialog.open_for_rules(rb, I18nServiceScript.get_active_language(), active_ui_style)

func _init_flip_backs_dialog() -> void:
	_flip_backs_dialog = AcceptDialog.new()
	_flip_backs_dialog.title = "Sichtbare Rückseiten"
	_flip_backs_dialog.min_size = Vector2i(620, 420)
	_flip_backs_dialog.theme = UIThemeScript.create_theme(active_ui_style)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 340)
	_flip_backs_grid = GridContainer.new()
	_flip_backs_grid.columns = 6
	_flip_backs_grid.add_theme_constant_override("h_separation", 8)
	_flip_backs_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_flip_backs_grid)
	_flip_backs_dialog.add_child(scroll)
	add_child(_flip_backs_dialog)

func open_opponent_flip_backs(seat_idx: int) -> bool:
	if cartridge == null or _flip_backs_dialog == null or _flip_backs_grid == null:
		return false
	var pub_state: Dictionary = cartridge.get_public_state()
	var target_p: Dictionary = {}
	for p in pub_state.get("players", []):
		if p is Dictionary and int(p.get("seat", -1)) == seat_idx:
			target_p = p
			break
	if target_p.is_empty():
		return false
	var backs: Array = target_p.get("visible_backs", []) if target_p.get("visible_backs") is Array else []
	if backs.is_empty():
		return false

	_flip_backs_dialog.theme = UIThemeScript.create_theme(active_ui_style)
	var opp_side := str(backs[0].get("side", "dark"))
	var side_label := "Dunkel" if opp_side == "dark" else "Hell"
	_flip_backs_dialog.title = I18nServiceScript.t("hud.flip_backs_title", {
		"player": str(target_p.get("name", "Spieler %d" % seat_idx)),
		"side": side_label
	})

	for ch in _flip_backs_grid.get_children():
		_flip_backs_grid.remove_child(ch)
		ch.queue_free()

	for b in backs:
		if not (b is Dictionary):
			continue
		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(84, 120)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture = CardTextureGenScript.get_card_front_texture(b, active_card_skin, colorblind_mode)
		_flip_backs_grid.add_child(tex_rect)

	if DisplayServer.get_name().to_lower().contains("headless"):
		_flip_backs_dialog.visible = true
	else:
		_flip_backs_dialog.popup_centered()
		_flip_backs_dialog.visible = true
	return true

func _on_settings_toggle_pressed() -> void:
	if quick_drawer != null:
		quick_drawer.visible = not quick_drawer.visible

func _on_cycle_view_mode_pressed() -> void:
	if active_view_mode == "table_role":
		return
	var idx = IN_GAME_VIEW_MODES.find(active_view_mode)
	var next_idx = (idx + 1) % IN_GAME_VIEW_MODES.size() if idx >= 0 else 0
	set_view_mode(IN_GAME_VIEW_MODES[next_idx])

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
