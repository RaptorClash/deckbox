# scenes/main_hub/main_menu.gd
# Central DeckBox Collection Hub with Game Selector Gallery, Clean Match Setup,
# Dedicated Settings & TURN Configuration Tab, LAN/QR Short-URL Host, Friends, Pack Editor, Stats & Updater.
class_name MainMenuHub
extends Control

const ConstantsScript = preload("res://core/constants.gd")
const I18nServiceScript = preload("res://core/i18n/i18n_service.gd")
const ProfileServiceScript = preload("res://core/profile/profile_service.gd")
const HttpHostScript = preload("res://core/network/http_host.gd")
const WsHostScript = preload("res://core/network/ws_host.gd")
const LanDiscoveryScript = preload("res://core/network/lan_discovery.gd")
const RoomManagerScript = preload("res://core/network/room_manager.gd")
const VersionHandshakeScript = preload("res://core/network/version_handshake.gd")
const WebRtcManagerScript = preload("res://core/network/webrtc_manager.gd")
const QRCodeScript = preload("res://core/network/qr_code.gd")
const FriendsServiceScript = preload("res://core/network/friends_service.gd")
const ReleaseUpdaterScript = preload("res://core/updater/release_updater.gd")
const ExternalLoaderScript = preload("res://core/cartridge/external_loader.gd")
const CartridgeRegistryScript = preload("res://core/cartridge/cartridge_registry.gd")
const CardTextureGenScript = preload("res://core/visuals/card_texture_generator.gd")
const UIThemeScript = preload("res://core/visuals/deckbox_ui_theme.gd")
const SoundEffectsPlayerScript = preload("res://core/audio/sound_effects_player.gd")
const KeybindServiceScript = preload("res://core/input/keybind_service.gd")
const RulesBookDialogScript = preload("res://scenes/components/rules_book_dialog.gd")
const UnoGameScene = preload("res://games/uno/ui/uno_game.tscn")
const CardMeshScene = preload("res://assets/3d/card_rounded.glb")

const TABLE_SCENES: Dictionary = {
	"arcade_ps5": "res://scenes/tables/arcade_ps5.tscn",
	"cozy_wood": "res://scenes/tables/cozy_wood.tscn",
	"clean_25d": "res://scenes/tables/clean_25d.tscn"
}

var _profile_svc: RefCounted
var _http_host: RefCounted
var _ws_host: RefCounted
var _lan_discovery: RefCounted
var _room_manager: RefCounted
var _handshake: RefCounted
var _webrtc: RefCounted
var _friends_svc: RefCounted
var _updater: RefCounted
var _ext_loader: RefCounted
var _registry: RefCounted

var _is_hosting: bool = false
var _is_listening_lan: bool = false
var _selected_game_id: String = ""
var _active_uno_view: Control = null
var _active_tab_id: String = "play"
var _last_host_info: Dictionary = {}
var _discovered_rooms_cache: Array[Dictionary] = []
var _connected_lobby_clients: Dictionary = {}
var _syncing_counts: bool = false
var _custom_human_names: Array[String] = []
var active_preview_table_3d: Node3D = null
var _settings_preview_table_3d: Node3D = null
var _preview_showcase_root: Node3D = null
var _settings_showcase_root: Node3D = null
var _lounge_orbit_angle: float = 0.0
var _menu_sfx: Node = null
var _keybind_svc: RefCounted = null
var _awaiting_rebind_action: String = ""
var active_ui_style: String = "warm_slate"
var _rules_dialog: AcceptDialog = null
var _wizard_mode: bool = true
var _wizard_where: String = "local"

@onready var hub_shell: VBoxContainer = $HubShell
@onready var active_match_host: Control = $ActiveMatchHost
@onready var version_badge: Label = $HubShell/TopBarPanel/TopBar/VersionBadge

@onready var play_tab_btn: Button = $HubShell/TopBarPanel/TopBar/PlayTabBtn
@onready var friends_tab_btn: Button = $HubShell/TopBarPanel/TopBar/FriendsTabBtn
@onready var packs_tab_btn: Button = $HubShell/TopBarPanel/TopBar/PacksTabBtn
@onready var profile_tab_btn: Button = $HubShell/TopBarPanel/TopBar/ProfileTabBtn
@onready var stats_tab_btn: Button = $HubShell/TopBarPanel/TopBar/StatsTabBtn
@onready var settings_tab_btn: Button = $HubShell/TopBarPanel/TopBar/SettingsTabBtn
@onready var updater_tab_btn: Button = $HubShell/TopBarPanel/TopBar/UpdaterTabBtn

@onready var play_tab: Control = $HubShell/ContentStack/PlayTab
@onready var friends_tab: Control = $HubShell/ContentStack/FriendsTab
@onready var pack_editor_tab: Control = $HubShell/ContentStack/PackEditorTab
@onready var profile_tab: Control = $HubShell/ContentStack/ProfileTab
@onready var stats_tab: Control = $HubShell/ContentStack/StatsTab
@onready var settings_tab: Control = $HubShell/ContentStack/SettingsTab
@onready var updater_tab: Control = $HubShell/ContentStack/UpdaterTab

# Step 1: Game Selector Gallery
@onready var game_selector_view: VBoxContainer = $HubShell/ContentStack/PlayTab/GameSelectorView
@onready var game_search_edit: LineEdit = $HubShell/ContentStack/PlayTab/GameSelectorView/GalleryHeaderPanel/HeaderBox/HeaderRow/GameSearchEdit
@onready var games_grid: GridContainer = $HubShell/ContentStack/PlayTab/GameSelectorView/GamesScroll/GamesGrid
@onready var alle_ablegen_card: PanelContainer = $HubShell/ContentStack/PlayTab/GameSelectorView/GamesScroll/GamesGrid/AlleAblegenCard
@onready var select_uno_btn: Button = $HubShell/ContentStack/PlayTab/GameSelectorView/GamesScroll/GamesGrid/AlleAblegenCard/CardBox/SelectUnoBtn
@onready var uno_rules_btn: Button = $HubShell/ContentStack/PlayTab/GameSelectorView/GamesScroll/GamesGrid/AlleAblegenCard/CardBox/ActionRow/UnoRulesBtn
@onready var join_address_edit: LineEdit = $HubShell/ContentStack/PlayTab/GameSelectorView/BottomJoinRow/QuickJoinPanel/JoinBox/JoinDirectCol/JoinAddressRow/JoinAddressEdit
@onready var lan_rooms_list: ItemList = $HubShell/ContentStack/PlayTab/GameSelectorView/BottomJoinRow/QuickJoinPanel/JoinBox/LanRoomsRow/LanRoomsList
@onready var join_status_label: Label = $HubShell/ContentStack/PlayTab/GameSelectorView/BottomJoinRow/QuickJoinPanel/JoinBox/JoinDirectCol/JoinStatusLabel
@onready var online_help_btn: Button = $HubShell/ContentStack/PlayTab/GameSelectorView/BottomJoinRow/QuickJoinPanel/JoinBox/JoinDirectCol/JoinHeaderRow/OnlineHelpBtn
@onready var pck_path_edit: LineEdit = $HubShell/ContentStack/PlayTab/GameSelectorView/GamesScroll/GamesGrid/ExternalModuleCard/CardBox/ExternalRow/PckPathEdit
@onready var ext_status_label: Label = $HubShell/ContentStack/PlayTab/GameSelectorView/GamesScroll/GamesGrid/ExternalModuleCard/CardBox/ExternalStatusLabel
@onready var mod_help_btn: Button = $HubShell/ContentStack/PlayTab/GameSelectorView/GamesScroll/GamesGrid/ExternalModuleCard/CardBox/ModHelpBtn
@onready var mod_help_overlay: PanelContainer = $ModHelpOverlay
@onready var mod_help_label: Label = $ModHelpOverlay/HelpBox/HelpScroll/ModHelpLabel

# Step 2: Match Setup (Rules & Lobby ONLY)
@onready var match_setup_view: VBoxContainer = $HubShell/ContentStack/PlayTab/MatchSetupView
@onready var match_rules_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/SetupTopBar/BarRow/MatchRulesBtn
@onready var wizard_mode_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardModeRow/WizardModeBtn
@onready var manual_mode_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardModeRow/ManualModeBtn
@onready var wizard_box: VBoxContainer = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox
@onready var where_local_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardWhereRow/WhereLocalBtn
@onready var where_lan_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardWhereRow/WhereLanBtn
@onready var where_online_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardWhereRow/WhereOnlineBtn
@onready var pro_help_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/ProHelpBtn
@onready var pro_help_label: Label = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/ProHelpLabel
@onready var mode_option: OptionButton = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModeOption
@onready var player_count_spin: SpinBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/PlayerCountRow/PlayerCountSpin
@onready var unlimited_lan_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/PlayerCountRow/UnlimitedLanCheck
@onready var human_count_spin: SpinBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/HumansRow/HumanCountSpin
@onready var bot_count_spin: SpinBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/BotsRow/BotCountSpin
@onready var bot_difficulty_option: OptionButton = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/BotDifficultyRow/BotDifficultyOption
@onready var human_names_grid: GridContainer = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/HumanNamesGrid
@onready var no_mercy_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ExpansionsGrid/NoMercyCheck
@onready var flip_mode_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ExpansionsGrid/FlipModeCheck
@onready var include_custom_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ExpansionsGrid/IncludeCustomCheck
@onready var mercy_limit_spin: SpinBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ExpansionsGrid/MercyLimitRow/MercyLimitSpin
@onready var stack_d2_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RulesGrid/StackD2Check
@onready var stack_d4_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RulesGrid/StackD4Check
@onready var jump_in_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RulesGrid/JumpInCheck
@onready var seven_zero_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RulesGrid/SevenZeroCheck
@onready var draw_match_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RulesGrid/DrawMatchCheck
@onready var play_to_end_check: CheckBox = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RulesGrid/PlayToEndCheck
@onready var launch_uno_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/LaunchUnoBtn

@onready var preview_viewport: SubViewport = $LoungeViewportContainer/PreviewViewport
@onready var host_lan_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/HostControlsRow/HostLanBtn
@onready var lan_ip_option: OptionButton = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/HostControlsRow/LanIpOption
@onready var room_pin_label: Label = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/RoomPinLabel
@onready var join_url_label: Label = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/JoinUrlRow/JoinUrlLabel
@onready var copy_join_url_btn: Button = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/JoinUrlRow/CopyJoinUrlBtn
@onready var table_url_label: Label = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/TableUrlLabel
@onready var stun_label: Label = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/StunLabel
@onready var qr_backplate: PanelContainer = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/QrCenter/QrBackplate
@onready var qr_texture_rect: TextureRect = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/QrCenter/QrBackplate/QRTextureRect
@onready var lobby_roster_panel: PanelContainer = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/LobbyRosterPanel
@onready var host_role_option: OptionButton = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/LobbyRosterPanel/LobbyRosterBox/HostRoleOption
@onready var lobby_clients_list: VBoxContainer = $HubShell/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyBox/LobbyRosterPanel/LobbyRosterBox/LobbyClientsScroll/LobbyClientsList

# Settings Tab (Visuals, 3D Table, Keybinds, TURN & Export/Import Left; 3D Live Preview Right)
@onready var ui_style_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/UiStyleRow/UiStyleOption
@onready var language_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/LanguageRow/LanguageOption
@onready var view_mode_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/ViewModeRow/ViewModeOption
@onready var skin_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/SkinRow/SkinOption
@onready var theme_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/ThemeRow/ThemeOption
@onready var location_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/LocationRow/LocationOption
@onready var jukebox_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/JukeboxRow/JukeboxOption
@onready var keybinds_box: VBoxContainer = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/KeybindsBox
@onready var quality_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/QualityRow/QualityOption
@onready var bot_speed_option: OptionButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/SpeedRow/BotSpeedOption
@onready var colorblind_check: CheckButton = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/ColorblindCheck
@onready var turn_url_edit: LineEdit = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/TurnUrlEdit
@onready var turn_user_edit: LineEdit = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/TurnCredsRow/TurnUserEdit
@onready var turn_pass_edit: LineEdit = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/TurnCredsRow/TurnPassEdit
@onready var settings_transfer_edit: LineEdit = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/SettingsTransferRow/SettingsTransferEdit
@onready var settings_status_label: Label = $HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsFooterRow/SettingsStatusLabel
@onready var settings_preview_viewport: SubViewport = $HubShell/ContentStack/SettingsTab/SettingsColumns/NetworkSettingsPanel/NetBox/SettingsPreviewContainer/SettingsPreviewViewport
@onready var preview_theme_btn: Button = $HubShell/ContentStack/SettingsTab/SettingsColumns/NetworkSettingsPanel/NetBox/PreviewSwitchersRow/PreviewThemeBtn
@onready var preview_loc_btn: Button = $HubShell/ContentStack/SettingsTab/SettingsColumns/NetworkSettingsPanel/NetBox/PreviewSwitchersRow/PreviewLocBtn
@onready var turn_help_panel: PanelContainer = $HubShell/ContentStack/SettingsTab/SettingsColumns/NetworkSettingsPanel/NetBox/TurnHelpPanel

@onready var my_uuid_label: Label = $HubShell/ContentStack/FriendsTab/FriendsBox/MyUuidLabel
@onready var my_friend_qr_rect: TextureRect = $HubShell/ContentStack/FriendsTab/FriendsBox/FriendQrRow/MyFriendQrRect
@onready var my_friend_payload_edit: LineEdit = $HubShell/ContentStack/FriendsTab/FriendsBox/FriendQrRow/MyFriendPayloadEdit
@onready var add_friend_payload_edit: LineEdit = $HubShell/ContentStack/FriendsTab/FriendsBox/AddFriendRow/AddFriendPayloadEdit
@onready var friends_list_box: VBoxContainer = $HubShell/ContentStack/FriendsTab/FriendsBox/FriendsScroll/FriendsListBox
@onready var friends_status_label: Label = $HubShell/ContentStack/FriendsTab/FriendsBox/FriendsStatusLabel

@onready var updater_status_label: Label = $HubShell/ContentStack/UpdaterTab/UpdaterBox/UpdaterStatusLabel
@onready var releases_list: ItemList = $HubShell/ContentStack/UpdaterTab/UpdaterBox/ReleasesList
@onready var github_http_req: HTTPRequest = $GitHubReleasesRequest

var _tabs_map: Dictionary = {}
var _tab_buttons_map: Dictionary = {}

func _ready() -> void:
	_profile_svc = ProfileServiceScript.new()
	var init_prof: Dictionary = _profile_svc.load_profile()
	active_ui_style = UIThemeScript.normalize_style_id(str(init_prof.get("ui_style", "warm_slate")))
	theme = UIThemeScript.create_theme(active_ui_style)

	_rules_dialog = RulesBookDialogScript.new()
	add_child(_rules_dialog)
	if uno_rules_btn != null:
		uno_rules_btn.pressed.connect(func(): open_game_rules("uno"))
	if match_rules_btn != null:
		match_rules_btn.pressed.connect(open_selected_game_rules)
	if wizard_mode_btn != null:
		wizard_mode_btn.pressed.connect(func(): _set_setup_wizard_mode(true))
	if manual_mode_btn != null:
		manual_mode_btn.pressed.connect(func(): _set_setup_wizard_mode(false))
	if where_local_btn != null:
		where_local_btn.pressed.connect(func(): _select_wizard_where("local"))
	if where_lan_btn != null:
		where_lan_btn.pressed.connect(func(): _select_wizard_where("lan"))
	if where_online_btn != null:
		where_online_btn.pressed.connect(func(): _select_wizard_where("online"))
	if pro_help_btn != null:
		pro_help_btn.pressed.connect(_on_toggle_pro_help_pressed)
	var open_updater_btn = get_node_or_null("HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsFooterRow/OpenUpdaterBtn")
	if open_updater_btn != null:
		open_updater_btn.pressed.connect(func(): select_tab("updater"))
	if ui_style_option != null:
		ui_style_option.item_selected.connect(_on_ui_style_selected)
	if select_uno_btn != null:
		select_uno_btn.add_theme_stylebox_override("normal", UIThemeScript.make_accent_button())
		select_uno_btn.add_theme_stylebox_override("hover", UIThemeScript.make_accent_button(Color(1.0, 0.56, 0.20, 1.0), Color.WHITE))
	if launch_uno_btn != null:
		launch_uno_btn.add_theme_stylebox_override("normal", UIThemeScript.make_accent_button())
		launch_uno_btn.add_theme_stylebox_override("hover", UIThemeScript.make_accent_button(Color(1.0, 0.56, 0.20, 1.0), Color.WHITE))
	if alle_ablegen_card != null:
		alle_ablegen_card.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(UIThemeScript.COL_GLASS_SURFACE, UIThemeScript.COL_BORDER_GOLD, 16, 16))
	if turn_help_panel != null:
		turn_help_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.04, 0.06, 0.11, 0.92), Color(0.28, 0.72, 1.0, 0.30), 12, 12))
	if qr_backplate != null:
		qr_backplate.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.96, 0.97, 0.99, 1.0), UIThemeScript.COL_BORDER_GOLD, 16, 10))
		qr_backplate.visible = false
	if lobby_roster_panel != null:
		lobby_roster_panel.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.05, 0.08, 0.14, 0.88), Color(0.32, 0.72, 1.0, 0.35), 10, 10))
	if mod_help_overlay != null:
		mod_help_overlay.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.04, 0.06, 0.12, 0.97), UIThemeScript.COL_BORDER_GOLD, 16, 16))
	if copy_join_url_btn != null:
		copy_join_url_btn.disabled = true

	_http_host = HttpHostScript.new()
	_ws_host = WsHostScript.new()
	_lan_discovery = LanDiscoveryScript.new()
	_handshake = VersionHandshakeScript.new()
	_webrtc = WebRtcManagerScript.new()
	_friends_svc = FriendsServiceScript.new()
	_updater = ReleaseUpdaterScript.new()
	_ext_loader = ExternalLoaderScript.new()
	_registry = CartridgeRegistryScript.new()
	_registry.auto_register_builtin_cartridges()
	_keybind_svc = KeybindServiceScript.new()
	_menu_sfx = SoundEffectsPlayerScript.new()
	add_child(_menu_sfx)

	_ws_host.packet_received.connect(_on_ws_packet_received)
	if _ws_host.has_signal("client_disconnected"):
		_ws_host.client_disconnected.connect(_on_ws_client_disconnected)
	_lan_discovery.room_found.connect(_on_lan_rooms_changed)
	_lan_discovery.room_updated.connect(_on_lan_rooms_changed)
	_lan_discovery.room_expired.connect(_on_lan_room_expired)

	_tabs_map = {
		"play": play_tab,
		"lobby": play_tab,
		"friends": friends_tab,
		"pack_editor": pack_editor_tab,
		"profile": profile_tab,
		"stats": stats_tab,
		"settings": settings_tab,
		"updater": updater_tab
	}
	_tab_buttons_map = {
		"play": play_tab_btn,
		"friends": friends_tab_btn,
		"pack_editor": packs_tab_btn,
		"profile": profile_tab_btn,
		"stats": stats_tab_btn,
		"settings": settings_tab_btn,
		"updater": updater_tab_btn
	}

	if version_badge != null:
		version_badge.text = "v%s" % ConstantsScript.APP_VERSION

	_init_play_options()
	_init_lan_ip_options()
	if games_grid != null:
		games_grid.resized.connect(_update_games_grid_columns)
		_update_games_grid_columns()
	_wire_embedded_screens()
	set_ui_style(active_ui_style, false)
	_set_setup_wizard_mode(true)
	_refresh_friends_ui()
	_update_3d_preview()
	_update_jukebox_music()
	show_game_selector()
	select_tab("play")
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_start_lan_discovery_listener()

func _input(event: InputEvent) -> void:
	if _awaiting_rebind_action.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kcode: int = int(event.keycode)
		if kcode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]:
			return
		if kcode == KEY_ESCAPE:
			_awaiting_rebind_action = ""
			_rebuild_keybinds_ui()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			return
		if kcode > 0 and _keybind_svc != null:
			_keybind_svc.set_keybind(_awaiting_rebind_action, kcode)
			_awaiting_rebind_action = ""
			_rebuild_keybinds_ui()
			save_settings()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	stop_lan_host()
	if _lan_discovery != null:
		_lan_discovery.stop_listening()
		_is_listening_lan = false

func _process(delta: float) -> void:
	if _is_hosting:
		if _http_host != null:
			_http_host.poll()
		if _ws_host != null:
			_ws_host.poll()
	if (_is_hosting or _is_listening_lan) and _lan_discovery != null:
		_lan_discovery.poll()
	if _preview_showcase_root != null and is_instance_valid(_preview_showcase_root):
		_preview_showcase_root.rotate_y(delta * 0.55)
	if _settings_showcase_root != null and is_instance_valid(_settings_showcase_root):
		_settings_showcase_root.rotate_y(delta * 0.55)
	_lounge_orbit_angle += delta * 0.14
	for tbl in [active_preview_table_3d, _settings_preview_table_3d]:
		if tbl != null and is_instance_valid(tbl) and tbl.has_method("get_camera"):
			var cam: Camera3D = tbl.get_camera()
			if cam != null:
				var cam_pos = Vector3(sin(_lounge_orbit_angle) * 1.45, 1.52, cos(_lounge_orbit_angle) * 1.45)
				var dir = (Vector3(0.0, 0.78, 0.0) - cam_pos).normalized()
				if not dir.is_zero_approx():
					cam.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), cam_pos)

func is_game_selected() -> bool:
	return not _selected_game_id.is_empty()

func select_game(game_id: String) -> bool:
	var gid = game_id.to_lower().strip_edges()
	if gid.is_empty():
		return false
	_selected_game_id = gid
	if game_selector_view != null:
		game_selector_view.visible = false
	if match_setup_view != null:
		match_setup_view.visible = true
	if match_rules_btn != null:
		match_rules_btn.visible = not _get_rules_book_for_game(_selected_game_id).is_empty()
	select_tab("play")
	return true

func show_game_selector() -> void:
	_selected_game_id = ""
	if game_selector_view != null:
		game_selector_view.visible = true
	if match_setup_view != null:
		match_setup_view.visible = false

func _get_rules_book_for_game(game_id: String) -> Dictionary:
	var gid := game_id.to_lower().strip_edges()
	if gid.is_empty() or _registry == null:
		return {}
	var manifest: Dictionary = _registry.get_cartridge_manifest(gid)
	if manifest.has("rules_book") and manifest["rules_book"] is Dictionary:
		var m_rb: Dictionary = manifest["rules_book"]
		if not m_rb.is_empty():
			return m_rb
	var inst = _registry.create_cartridge(gid)
	if inst != null and inst.has_method("get_rules_book"):
		var rb = inst.get_rules_book()
		if rb is Dictionary:
			return rb
	return {}

func open_game_rules(game_id: String) -> bool:
	var rb := _get_rules_book_for_game(game_id)
	if rb.is_empty() or _rules_dialog == null:
		return false
	return _rules_dialog.open_for_rules(rb, I18nServiceScript.get_active_language(), active_ui_style)

func open_selected_game_rules() -> bool:
	return open_game_rules(_selected_game_id)

func _populate_ui_style_option() -> void:
	if ui_style_option == null:
		return
	ui_style_option.clear()
	var styles := [
		["warm_slate", "ui.style.warm_slate"],
		["daylight", "ui.style.daylight"],
		["midnight", "ui.style.midnight"],
		["emerald_felt", "ui.style.emerald_felt"]
	]
	for i in range(styles.size()):
		ui_style_option.add_item(I18nServiceScript.t(styles[i][1]), i)
		ui_style_option.set_item_metadata(i, styles[i][0])
	_select_option_by_meta(ui_style_option, active_ui_style)

func set_ui_style(style_id: String, persist: bool = false) -> String:
	active_ui_style = UIThemeScript.normalize_style_id(style_id)
	var new_theme := UIThemeScript.create_theme(active_ui_style)
	theme = new_theme
	var pal := UIThemeScript.get_palette(active_ui_style)
	var scrim = get_node_or_null("BackdropScrim")
	if scrim is ColorRect:
		var bg_c: Color = pal["bg"]
		scrim.color = Color(bg_c.r, bg_c.g, bg_c.b, 0.80)
	for sub in [pack_editor_tab, profile_tab, stats_tab]:
		if sub != null and sub.has_method("apply_ui_style"):
			sub.apply_ui_style(active_ui_style)
	if _rules_dialog != null:
		_rules_dialog.theme = new_theme
	_select_option_by_meta(ui_style_option, active_ui_style)
	select_tab(_active_tab_id)
	if persist and _profile_svc != null:
		_profile_svc.update_profile({"ui_style": active_ui_style})
	return active_ui_style

func _on_ui_style_selected(index: int) -> void:
	if ui_style_option == null or index < 0 or index >= ui_style_option.item_count:
		return
	var sid := str(ui_style_option.get_item_metadata(index))
	if not sid.is_empty():
		set_ui_style(sid, true)

func _set_setup_wizard_mode(wizard_on: bool) -> void:
	_wizard_mode = wizard_on
	if wizard_box != null:
		wizard_box.visible = wizard_on
	if wizard_mode_btn != null:
		wizard_mode_btn.disabled = wizard_on
	if manual_mode_btn != null:
		manual_mode_btn.disabled = not wizard_on

func _select_wizard_where(where_id: String) -> void:
	_wizard_where = where_id
	if where_local_btn != null:
		where_local_btn.disabled = (where_id == "local")
	if where_lan_btn != null:
		where_lan_btn.disabled = (where_id == "lan")
	if where_online_btn != null:
		where_online_btn.disabled = (where_id == "online")
	if pro_help_btn != null:
		pro_help_btn.visible = (where_id == "online" or where_id == "lan")
	if pro_help_label != null and not pro_help_btn.visible:
		pro_help_label.visible = false
	if mode_option != null:
		if where_id == "local":
			_select_option_by_meta(mode_option, "solo")
			_on_mode_option_selected(0)
		else:
			_select_option_by_meta(mode_option, "lan_host")
			_on_mode_option_selected(2)

func _on_toggle_pro_help_pressed() -> void:
	if pro_help_label == null:
		return
	pro_help_label.text = I18nServiceScript.t("settings.turn_help")
	pro_help_label.visible = not pro_help_label.visible

func _init_play_options() -> void:
	_populate_ui_style_option()
	_populate_language_option()

	if mode_option != null:
		mode_option.clear()
		mode_option.add_item("Solo", 0)
		mode_option.set_item_metadata(0, "solo")
		mode_option.add_item("Pass & Play", 1)
		mode_option.set_item_metadata(1, "pass_and_play")
		mode_option.add_item("LAN / QR", 2)
		mode_option.set_item_metadata(2, "lan_host")

	if view_mode_option != null:
		view_mode_option.clear()
		view_mode_option.add_item("Full 3D (Standard)", 0)
		view_mode_option.set_item_metadata(0, "full_3d")
		view_mode_option.add_item("Hybrid 3D + 2.5D Fächer", 1)
		view_mode_option.set_item_metadata(1, "hybrid_25d")
		view_mode_option.add_item("Clean 2.5D (Low-Spec)", 2)
		view_mode_option.set_item_metadata(2, "clean_25d")
		view_mode_option.add_item("TV-Tisch-Modus (Großbild)", 3)
		view_mode_option.set_item_metadata(3, "table_role")

	_populate_skin_option()

	if theme_option != null:
		theme_option.clear()
		theme_option.add_item("Arcade PS5 (Standard)", 0)
		theme_option.set_item_metadata(0, "arcade_ps5")
		theme_option.add_item("Cozy Wood", 1)
		theme_option.set_item_metadata(1, "cozy_wood")
		theme_option.add_item("Clean 2.5D", 2)
		theme_option.set_item_metadata(2, "clean_25d")

	if quality_option != null:
		quality_option.clear()
		quality_option.add_item("High", 0)
		quality_option.set_item_metadata(0, "high")
		quality_option.add_item("Medium", 1)
		quality_option.set_item_metadata(1, "medium")
		quality_option.add_item("Low", 2)
		quality_option.set_item_metadata(2, "low")

	if bot_speed_option != null:
		bot_speed_option.clear()
		bot_speed_option.add_item("Normal (0.7s)", 0)
		bot_speed_option.set_item_metadata(0, "normal")
		bot_speed_option.add_item("Schnell (0.25s)", 1)
		bot_speed_option.set_item_metadata(1, "fast")
		bot_speed_option.add_item("Sofort (0s)", 2)
		bot_speed_option.set_item_metadata(2, "instant")

	if bot_difficulty_option != null:
		bot_difficulty_option.clear()
		bot_difficulty_option.add_item("Easy", 0)
		bot_difficulty_option.set_item_metadata(0, "easy")
		bot_difficulty_option.add_item("Normal", 1)
		bot_difficulty_option.set_item_metadata(1, "normal")
		bot_difficulty_option.add_item("Hard", 2)
		bot_difficulty_option.set_item_metadata(2, "hard")
		bot_difficulty_option.select(1)

	if host_role_option != null:
		host_role_option.clear()
		host_role_option.add_item("Host Player", 0)
		host_role_option.set_item_metadata(0, "player")
		host_role_option.add_item("Host Table Only", 1)
		host_role_option.set_item_metadata(1, "table")
		host_role_option.select(0)

	var prof = _profile_svc.load_profile()
	active_ui_style = UIThemeScript.normalize_style_id(str(prof.get("ui_style", "warm_slate")))
	_select_option_by_meta(ui_style_option, active_ui_style)
	var active_lang = I18nServiceScript.ensure_initialized(str(prof.get("language", "")))
	_select_option_by_meta(language_option, active_lang)
	_select_option_by_meta(view_mode_option, str(prof.get("view_mode", "full_3d")))
	_select_option_by_meta(skin_option, str(prof.get("card_skin", "classic_arcade")))
	_select_option_by_meta(theme_option, str(prof.get("theme_preset", "arcade_ps5")))
	_populate_location_and_jukebox_options()
	_select_option_by_meta(location_option, str(prof.get("location_id", "cozy_house")))
	_select_option_by_meta(jukebox_option, str(prof.get("jukebox_mode", "auto")))
	if _keybind_svc != null and prof.get("keybinds", null) is Dictionary:
		_keybind_svc.load_from_dict(prof["keybinds"])
	_select_option_by_meta(quality_option, str(prof.get("quality_preset", "high")))
	_select_option_by_meta(bot_speed_option, str(prof.get("bot_speed", "normal")))
	if colorblind_check != null:
		colorblind_check.button_pressed = bool(prof.get("colorblind_mode", true))
	if turn_url_edit != null:
		turn_url_edit.text = str(prof.get("turn_url", ""))
	if turn_user_edit != null:
		turn_user_edit.text = str(prof.get("turn_username", ""))
	if turn_pass_edit != null:
		turn_pass_edit.text = str(prof.get("turn_credential", ""))
	_custom_human_names = [str(prof.get("display_name", "Player 1"))]
	_rebuild_human_name_inputs()
	_refresh_lobby_roster_ui()
	_rebuild_dynamic_game_cards()
	_apply_turn_config_from_inputs()
	apply_language()

func _populate_language_option() -> void:
	if language_option == null:
		return
	language_option.clear()
	var langs: Array[Dictionary] = I18nServiceScript.get_available_languages()
	for i in range(langs.size()):
		var entry: Dictionary = langs[i]
		var display = "%s %s (%s)" % [
			str(entry.get("flag", "")),
			str(entry.get("nameNative", entry.get("code", ""))),
			str(entry.get("code", ""))
		]
		language_option.add_item(display.strip_edges(), i)
		language_option.set_item_metadata(i, str(entry.get("code", "")))

func set_language(lang_code: String, persist: bool = false) -> String:
	var resolved = I18nServiceScript.set_language(lang_code)
	_select_option_by_meta(language_option, resolved)
	apply_language()
	if persist and _profile_svc != null:
		_profile_svc.update_profile({"language": resolved})
	return resolved

func _on_language_option_selected(index: int) -> void:
	if language_option == null or index < 0 or index >= language_option.item_count:
		return
	var code = str(language_option.get_item_metadata(index))
	if not code.is_empty():
		set_language(code, true)

func _set_rel_text(rel_path: String, key: String, params: Dictionary = {}) -> void:
	var n = get_node_or_null(rel_path)
	if n != null and "text" in n:
		n.text = I18nServiceScript.t(key, params)

func _set_rel_placeholder(rel_path: String, key: String, params: Dictionary = {}) -> void:
	var n = get_node_or_null(rel_path)
	if n != null and "placeholder_text" in n:
		n.placeholder_text = I18nServiceScript.t(key, params)

func apply_language() -> void:
	# Top Navigation Bar
	if play_tab_btn != null:
		play_tab_btn.text = I18nServiceScript.t("nav.play")
	if friends_tab_btn != null:
		friends_tab_btn.text = I18nServiceScript.t("nav.friends")
	if packs_tab_btn != null:
		packs_tab_btn.text = I18nServiceScript.t("nav.pack_editor")
	if profile_tab_btn != null:
		profile_tab_btn.text = I18nServiceScript.t("nav.profile_stats")
	if stats_tab_btn != null:
		stats_tab_btn.text = I18nServiceScript.t("nav.stats")
	if settings_tab_btn != null:
		settings_tab_btn.text = I18nServiceScript.t("nav.settings")
	if updater_tab_btn != null:
		updater_tab_btn.text = I18nServiceScript.t("nav.updater")
	if uno_rules_btn != null:
		uno_rules_btn.text = I18nServiceScript.t("ui.rules.btn")
	if match_rules_btn != null:
		match_rules_btn.text = I18nServiceScript.t("ui.rules.btn")
	if wizard_mode_btn != null:
		wizard_mode_btn.text = I18nServiceScript.t("ui.setup.mode_wizard")
	if manual_mode_btn != null:
		manual_mode_btn.text = I18nServiceScript.t("ui.setup.mode_manual")
	_set_rel_text("HubShell/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardTitle", "ui.setup.where_title")
	if where_local_btn != null:
		where_local_btn.text = I18nServiceScript.t("ui.setup.where_local")
	if where_lan_btn != null:
		where_lan_btn.text = I18nServiceScript.t("ui.setup.where_lan")
	if where_online_btn != null:
		where_online_btn.text = I18nServiceScript.t("ui.setup.where_online")
	if pro_help_btn != null:
		pro_help_btn.text = I18nServiceScript.t("ui.setup.pro_help_toggle")
	_set_rel_text("HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/UiStyleRow/UiStyleLabel", "ui.settings.ui_style_label")
	_populate_ui_style_option()

	# Step 1: Game Selector Gallery
	var gs = "HubShell/ContentStack/PlayTab/GameSelectorView/"
	_set_rel_text(gs + "GalleryHeaderPanel/HeaderBox/HeaderRow/GalleryTitle", "gallery.title")
	_set_rel_text(gs + "GalleryHeaderPanel/HeaderBox/GallerySubtitle", "gallery.subtitle")
	_set_rel_placeholder(gs + "GalleryHeaderPanel/HeaderBox/HeaderRow/GameSearchEdit", "gallery.search_placeholder")
	var gg = gs + "GamesScroll/GamesGrid/"
	_set_rel_text(gg + "AlleAblegenCard/CardBox/Badge", "gallery.ready_badge")
	_set_rel_text(gg + "AlleAblegenCard/CardBox/Title", "gallery.alle_ablegen_title")
	_set_rel_text(gg + "AlleAblegenCard/CardBox/Desc", "gallery.alle_ablegen_desc")
	if select_uno_btn != null:
		select_uno_btn.text = I18nServiceScript.t("gallery.select_btn")
	_set_rel_text(gg + "WizardCard/CardBox/Badge", "gallery.wizard_badge")
	_set_rel_text(gg + "WizardCard/CardBox/Title", "gallery.wizard_title")
	_set_rel_text(gg + "WizardCard/CardBox/Desc", "gallery.wizard_desc")
	_set_rel_text(gg + "WizardCard/CardBox/SoonBtn", "gallery.soon_btn")
	_set_rel_text(gg + "DoppelkopfCard/CardBox/Badge", "gallery.doko_badge")
	_set_rel_text(gg + "DoppelkopfCard/CardBox/Title", "gallery.doko_title")
	_set_rel_text(gg + "DoppelkopfCard/CardBox/Desc", "gallery.doko_desc")
	_set_rel_text(gg + "DoppelkopfCard/CardBox/SoonBtn", "gallery.soon_btn")
	_set_rel_text(gg + "ExternalModuleCard/CardBox/Title", "gallery.mod_title")
	_set_rel_placeholder(gg + "ExternalModuleCard/CardBox/ExternalRow/PckPathEdit", "gallery.mod_placeholder")
	_set_rel_text(gg + "ExternalModuleCard/CardBox/ExternalRow/LoadPckBtn", "gallery.mod_load_btn")
	if mod_help_btn != null:
		mod_help_btn.text = I18nServiceScript.t("gallery.mod_help_btn")
	if ext_status_label != null:
		ext_status_label.text = I18nServiceScript.t("gallery.mod_ready")

	_set_rel_text(gs + "BottomJoinRow/QuickJoinPanel/JoinBox/JoinDirectCol/JoinHeaderRow/JoinTitle", "gallery.join_title")
	_set_rel_placeholder(gs + "BottomJoinRow/QuickJoinPanel/JoinBox/JoinDirectCol/JoinAddressRow/JoinAddressEdit", "gallery.join_placeholder")
	_set_rel_text(gs + "BottomJoinRow/QuickJoinPanel/JoinBox/JoinDirectCol/JoinAddressRow/JoinDirectBtn", "gallery.join_browser_btn")
	if online_help_btn != null:
		online_help_btn.text = I18nServiceScript.t("ui.gallery.online_help_btn")
	_set_rel_text(gs + "BottomJoinRow/QuickJoinPanel/JoinBox/LanRoomsRow/LanJoinBtns/JoinLanRoomBtn", "gallery.room_open_btn")
	_set_rel_text(gs + "BottomJoinRow/QuickJoinPanel/JoinBox/LanRoomsRow/LanJoinBtns/RefreshLanBtn", "gallery.lan_search_btn")
	if join_status_label != null and not join_status_label.text.begins_with("🌐"):
		join_status_label.text = I18nServiceScript.t("gallery.join_tip")
	if mod_help_label != null:
		mod_help_label.text = get_external_module_help_text()

	# Step 2: Match Setup
	var ms = "HubShell/ContentStack/PlayTab/MatchSetupView/"
	_set_rel_text(ms + "SetupTopBar/BarRow/BackToGamesBtn", "setup.back_btn")
	_set_rel_text(ms + "SetupTopBar/BarRow/GameHeader", "setup.header")
	_set_rel_text(ms + "SetupTopBar/BarRow/OpenSettingsShortcutBtn", "setup.settings_shortcut")
	var sb = ms + "Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/"
	_set_rel_text(sb + "ModeLabel", "setup.mode_label")
	if mode_option != null and mode_option.item_count >= 3:
		mode_option.set_item_text(0, I18nServiceScript.t("setup.mode_solo"))
		mode_option.set_item_text(1, I18nServiceScript.t("setup.mode_pnp"))
		mode_option.set_item_text(2, I18nServiceScript.t("setup.mode_lan"))
	_set_rel_text(sb + "PlayerCountRow/PlayerCountLabel", "setup.players_label")
	if unlimited_lan_check != null:
		unlimited_lan_check.text = I18nServiceScript.t("setup.unlimited_lan")
	_set_rel_text(sb + "RosterConfigBox/HumansRow/HumansLabel", "setup.humans_label")
	_set_rel_text(sb + "RosterConfigBox/BotsRow/BotsLabel", "setup.bots_label")
	_set_rel_text(sb + "RosterConfigBox/BotDifficultyRow/BotDifficultyLabel", "setup.bot_difficulty")
	if bot_difficulty_option != null and bot_difficulty_option.item_count >= 3:
		bot_difficulty_option.set_item_text(0, I18nServiceScript.t("setup.diff_easy"))
		bot_difficulty_option.set_item_text(1, I18nServiceScript.t("setup.diff_normal"))
		bot_difficulty_option.set_item_text(2, I18nServiceScript.t("setup.diff_hard"))
	_set_rel_text(sb + "ExpansionsHeader", "setup.expansions_label")
	if no_mercy_check != null:
		no_mercy_check.text = I18nServiceScript.t("setup.no_mercy")
	if flip_mode_check != null:
		flip_mode_check.text = I18nServiceScript.t("setup.flip")
	if include_custom_check != null:
		include_custom_check.text = I18nServiceScript.t("setup.custom_cards")
	_set_rel_text(sb + "ExpansionsGrid/MercyLimitRow/MercyLbl", "setup.ko_limit")
	_set_rel_text(sb + "RulesHeader", "setup.rules_label")
	if stack_d2_check != null:
		stack_d2_check.text = I18nServiceScript.t("setup.stack_d2")
	if stack_d4_check != null:
		stack_d4_check.text = I18nServiceScript.t("setup.stack_d4")
	if jump_in_check != null:
		jump_in_check.text = I18nServiceScript.t("setup.jump_in")
	if seven_zero_check != null:
		seven_zero_check.text = I18nServiceScript.t("setup.seven_zero")
	if draw_match_check != null:
		draw_match_check.text = I18nServiceScript.t("setup.draw_match")
	if play_to_end_check != null:
		play_to_end_check.text = I18nServiceScript.t("ui.setup.play_until_end")
	if launch_uno_btn != null:
		launch_uno_btn.text = I18nServiceScript.t("setup.launch_btn")

	_set_rel_text(ms + "Columns/LobbyPanel/LobbyBox/LobbyHeader", "lobby.header")
	_set_rel_text(ms + "Columns/LobbyPanel/LobbyBox/LobbyRosterPanel/LobbyRosterBox/LobbyRosterTitle", "lobby.roster_title")
	if host_role_option != null and host_role_option.item_count >= 2:
		host_role_option.set_item_text(0, I18nServiceScript.t("lobby.role_host_player"))
		host_role_option.set_item_text(1, I18nServiceScript.t("lobby.role_host_table"))
	if copy_join_url_btn != null:
		copy_join_url_btn.text = I18nServiceScript.t("lobby.copy_btn")
	if _is_hosting:
		_refresh_host_urls_and_qr()
	else:
		if host_lan_btn != null:
			host_lan_btn.text = I18nServiceScript.t("lobby.host_start")
		if room_pin_label != null:
			room_pin_label.text = I18nServiceScript.t("lobby.room_pin_offline")
		if join_url_label != null:
			join_url_label.text = I18nServiceScript.t("lobby.short_url_hint")
		if table_url_label != null:
			table_url_label.text = I18nServiceScript.t("lobby.table_url_empty")

	# Settings Tab
	var st_vis = "HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsLeftScroll/VisualBox/"
	var st_foot = "HubShell/ContentStack/SettingsTab/SettingsColumns/VisualSettingsPanel/LeftOuterVBox/SettingsFooterRow/"
	_set_rel_text(st_vis + "VisualTitle", "settings.visual_title")
	_set_rel_text(st_vis + "LanguageRow/LanguageLabel", "settings.language_label")
	_set_rel_text(st_vis + "ViewModeRow/ViewLabel", "settings.view_mode")
	_set_rel_text(st_vis + "SkinRow/SkinLabel", "settings.card_skin")
	_set_rel_text(st_vis + "ThemeRow/ThemeLabel", "settings.table_theme")
	_set_rel_text(st_vis + "LocationRow/LocationLabel", "ui.settings.location_label")
	_set_rel_text(st_vis + "JukeboxRow/JukeboxLabel", "ui.settings.jukebox_label")
	_set_rel_text(st_vis + "QualityRow/QualityLabel", "settings.quality")
	_set_rel_text(st_vis + "SpeedRow/SpeedLabel", "settings.bot_speed")
	if colorblind_check != null:
		colorblind_check.text = I18nServiceScript.t("settings.colorblind")
	_set_rel_text(st_vis + "KeybindsTitle", "ui.settings.keybinds_title")
	_set_rel_text(st_vis + "KeybindsHint", "ui.settings.keybinds_hint")
	_set_rel_text(st_vis + "KeybindsResetBtn", "ui.settings.keybinds_reset")
	_set_rel_text(st_vis + "TurnTitle", "settings.net_title")
	_set_rel_text(st_vis + "TurnUrlLbl", "settings.turn_label")
	_set_rel_placeholder(st_vis + "TurnUrlEdit", "settings.turn_url_placeholder")
	_set_rel_placeholder(st_vis + "TurnCredsRow/TurnUserEdit", "settings.turn_user_placeholder")
	_set_rel_placeholder(st_vis + "TurnCredsRow/TurnPassEdit", "settings.turn_pass_placeholder")
	_populate_location_and_jukebox_options()
	_rebuild_keybinds_ui()
	_set_rel_text(st_foot + "SaveVisualSettingsBtn", "settings.save_visual_btn")

	var st_net = "HubShell/ContentStack/SettingsTab/SettingsColumns/NetworkSettingsPanel/NetBox/"
	_set_rel_text(st_net + "NetTitle", "ui.settings.preview_3d_title")
	_set_rel_text(st_net + "TurnHelpPanel/TurnHelpScroll/TurnHelpLabel", "settings.turn_help")

	# Friends & Updater Tabs
	_set_rel_text("HubShell/ContentStack/FriendsTab/FriendsBox/FriendsTitle", "friends.title")
	_set_rel_text("HubShell/ContentStack/FriendsTab/FriendsBox/AddFriendRow/AddFriendBtn", "friends.add_btn")
	_set_rel_text("HubShell/ContentStack/UpdaterTab/UpdaterBox/UpdaterHeader", "updater.title")
	_set_rel_text("HubShell/ContentStack/UpdaterTab/UpdaterBox/CheckUpdatesBtn", "updater.check_btn")

	_apply_turn_config_from_inputs()
	_refresh_lan_rooms_list()
	_refresh_friends_ui()
	_refresh_lobby_roster_ui()
	_rebuild_human_name_inputs()
	if stats_tab != null and stats_tab.has_method("apply_language"):
		stats_tab.apply_language()
	if profile_tab != null and profile_tab.has_method("apply_language"):
		profile_tab.apply_language()
	if _active_uno_view != null and _active_uno_view.has_method("apply_language"):
		_active_uno_view.apply_language()

func get_external_module_help_text() -> String:
	return I18nServiceScript.t("ui.gallery.mod_help_only")

func get_online_help_text() -> String:
	return I18nServiceScript.t("ui.gallery.online_help_only")

func _on_toggle_mod_help_pressed() -> void:
	if mod_help_overlay != null:
		if mod_help_label != null:
			mod_help_label.text = get_external_module_help_text()
		mod_help_overlay.visible = not mod_help_overlay.visible

func _on_toggle_online_help_pressed() -> void:
	if mod_help_overlay != null:
		if mod_help_label != null:
			mod_help_label.text = get_online_help_text()
		mod_help_overlay.visible = not mod_help_overlay.visible

func _on_game_search_changed(query: String) -> void:
	if games_grid == null:
		return
	var q = query.to_lower().strip_edges()
	for card in games_grid.get_children():
		if not (card is Control):
			continue
		if q.is_empty():
			card.visible = true
			continue
		var txt = ""
		var box = card.get_node_or_null("CardBox")
		if box != null:
			for sub in box.get_children():
				if "text" in sub:
					txt += " " + str(sub.text)
		card.visible = q in txt.to_lower()

func _update_games_grid_columns() -> void:
	if games_grid == null:
		return
	var w := games_grid.size.x
	if w > 100.0:
		games_grid.columns = clampi(int(w / 230.0), 2, 5)
	else:
		games_grid.columns = 4

func _rebuild_dynamic_game_cards() -> void:
	if games_grid == null or _registry == null:
		return
	for c in games_grid.get_children():
		if c.has_meta("dynamic_cartridge"):
			games_grid.remove_child(c)
			c.queue_free()

	var builtin_ids = ["uno", "wizard", "doppelkopf", "base_cartridge"]
	if _registry.has_method("get_available_cartridges"):
		for info in _registry.get_available_cartridges():
			if not (info is Dictionary):
				continue
			var gid = str(info.get("game_id", "")).to_lower()
			if gid.is_empty() or gid in builtin_ids:
				continue
			var card_p = PanelContainer.new()
			card_p.name = "DynCard_%s" % gid
			card_p.set_meta("dynamic_cartridge", gid)
			card_p.custom_minimum_size = Vector2(215, 162)
			card_p.size_flags_horizontal = SIZE_SHRINK_BEGIN
			card_p.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(UIThemeScript.COL_GLASS_SURFACE, Color(0.28, 0.72, 1.0, 0.55), 16, 16))
			var vbox = VBoxContainer.new()
			vbox.name = "CardBox"
			vbox.add_theme_constant_override("separation", 10)
			var badge = Label.new()
			badge.text = "📦 MODUL • %d–%d" % [int(info.get("min_players", 2)), int(info.get("max_players", 8))]
			badge.add_theme_color_override("font_color", Color(0.42, 0.92, 0.72))
			vbox.add_child(badge)
			var title_lbl = Label.new()
			title_lbl.text = str(info.get("display_name", gid.capitalize()))
			title_lbl.add_theme_font_size_override("font_size", 22)
			vbox.add_child(title_lbl)
			var desc_lbl = Label.new()
			desc_lbl.text = "External Cartridge (%s)" % gid
			desc_lbl.size_flags_vertical = SIZE_EXPAND_FILL
			desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vbox.add_child(desc_lbl)
			var play_btn = Button.new()
			play_btn.custom_minimum_size = Vector2(0, 38)
			play_btn.text = "▶ %s" % str(info.get("display_name", gid))
			play_btn.pressed.connect(func(): select_game(gid))
			vbox.add_child(play_btn)
			var dyn_rules := _get_rules_book_for_game(gid)
			if not dyn_rules.is_empty():
				var rb_btn = Button.new()
				rb_btn.custom_minimum_size = Vector2(0, 28)
				rb_btn.text = I18nServiceScript.t("ui.rules.btn")
				rb_btn.pressed.connect(func(): open_game_rules(gid))
				vbox.add_child(rb_btn)
			card_p.add_child(vbox)
			games_grid.add_child(card_p)

func set_human_player_names(names: Array) -> void:
	_custom_human_names.clear()
	for n in names:
		_custom_human_names.append(str(n).strip_edges())
	_syncing_counts = true
	if human_count_spin != null:
		human_count_spin.value = float(maxi(1, _custom_human_names.size()))
	if player_count_spin != null and bot_count_spin != null:
		player_count_spin.value = float(maxi(2, _custom_human_names.size() + int(bot_count_spin.value)))
	_syncing_counts = false
	_rebuild_human_name_inputs()

func get_human_player_names() -> Array[String]:
	var result: Array[String] = []
	if human_names_grid != null and human_names_grid.get_child_count() > 0:
		var idx = 1
		for child in human_names_grid.get_children():
			if child is LineEdit:
				var txt = child.text.strip_edges()
				if txt.is_empty():
					txt = I18nServiceScript.t("setup.player_name_placeholder", {"num": idx})
				result.append(txt)
				idx += 1
	elif not _custom_human_names.is_empty():
		return _custom_human_names.duplicate()
	if result.is_empty():
		var fallback_name = str(_profile_svc.get_profile().get("display_name", "Player 1")) if _profile_svc != null else "Player 1"
		result.append(fallback_name)
	return result

func _rebuild_human_name_inputs() -> void:
	if human_names_grid == null:
		return
	var current_vals: Array[String] = []
	if human_names_grid.get_child_count() > 0:
		for child in human_names_grid.get_children():
			if child is LineEdit:
				current_vals.append(child.text.strip_edges())
	elif not _custom_human_names.is_empty():
		current_vals = _custom_human_names.duplicate()

	for child in human_names_grid.get_children():
		human_names_grid.remove_child(child)
		child.queue_free()

	var h_cnt = maxi(1, int(human_count_spin.value)) if human_count_spin != null else 1
	var mode = _get_selected_meta(mode_option, "solo")
	if human_names_grid != null:
		human_names_grid.visible = (mode == "pass_and_play" or h_cnt > 1)
	for i in range(h_cnt):
		var le = LineEdit.new()
		le.size_flags_horizontal = SIZE_EXPAND_FILL
		le.placeholder_text = I18nServiceScript.t("setup.player_name_placeholder", {"num": i + 1})
		if i < current_vals.size() and not current_vals[i].is_empty():
			le.text = current_vals[i]
		elif i < _custom_human_names.size() and not _custom_human_names[i].is_empty():
			le.text = _custom_human_names[i]
		elif i == 0 and _profile_svc != null:
			le.text = str(_profile_svc.get_profile().get("display_name", ""))
		human_names_grid.add_child(le)

func _on_mode_option_selected(_index: int) -> void:
	var mode = _get_selected_meta(mode_option, "solo")
	_syncing_counts = true
	if mode == "pass_and_play":
		if human_count_spin != null and int(human_count_spin.value) < 2:
			human_count_spin.value = 2.0
		if bot_count_spin != null and player_count_spin != null and int(bot_count_spin.value) == 3:
			bot_count_spin.value = 0.0
	elif mode == "solo":
		if human_count_spin != null:
			human_count_spin.value = 1.0
		if bot_count_spin != null and player_count_spin != null:
			bot_count_spin.value = float(maxi(1, int(player_count_spin.value) - 1))
	elif mode == "lan_host":
		if human_count_spin != null:
			human_count_spin.value = 1.0
		if not _is_hosting:
			start_lan_host()
	if player_count_spin != null and human_count_spin != null and bot_count_spin != null:
		player_count_spin.value = float(clampi(int(human_count_spin.value) + int(bot_count_spin.value), 2, 32))
	_syncing_counts = false
	_rebuild_human_name_inputs()

func _on_player_count_spin_changed(val: float) -> void:
	if _syncing_counts:
		return
	_syncing_counts = true
	var h_cnt = maxi(1, int(human_count_spin.value)) if human_count_spin != null else 1
	var total = maxi(2, int(val))
	if total <= h_cnt:
		if human_count_spin != null:
			human_count_spin.value = float(total)
		if bot_count_spin != null:
			bot_count_spin.value = 0.0
	elif bot_count_spin != null:
		bot_count_spin.value = float(total - h_cnt)
	_syncing_counts = false
	_rebuild_human_name_inputs()

func _on_roster_counts_changed(_val: float) -> void:
	if _syncing_counts:
		return
	_syncing_counts = true
	var h_cnt = maxi(1, int(human_count_spin.value)) if human_count_spin != null else 1
	var b_cnt = maxi(0, int(bot_count_spin.value)) if bot_count_spin != null else 0
	if player_count_spin != null:
		player_count_spin.value = float(clampi(h_cnt + b_cnt, 2, 32))
	_syncing_counts = false
	_rebuild_human_name_inputs()

func _init_lan_ip_options() -> void:
	if lan_ip_option == null or _http_host == null:
		return
	lan_ip_option.clear()
	var ips: Array[String] = _http_host.get_lan_ips()
	if ips.is_empty():
		lan_ip_option.add_item("127.0.0.1 (Lokal)", 0)
		lan_ip_option.set_item_metadata(0, "127.0.0.1")
	else:
		for i in range(ips.size()):
			var ip = ips[i]
			var label = ip + (" (Empfohlen)" if i == 0 else "")
			lan_ip_option.add_item(label, i)
			lan_ip_option.set_item_metadata(i, ip)
		lan_ip_option.select(0)
		_http_host.set_preferred_ip(ips[0])

func _on_lan_ip_selected(index: int) -> void:
	if lan_ip_option == null or _http_host == null:
		return
	var ip = str(lan_ip_option.get_item_metadata(index))
	_http_host.set_preferred_ip(ip)
	if _is_hosting:
		_refresh_host_urls_and_qr()

func _apply_turn_config_from_inputs() -> void:
	if _webrtc == null:
		return
	var t_url = turn_url_edit.text.strip_edges() if turn_url_edit != null else ""
	var t_user = turn_user_edit.text.strip_edges() if turn_user_edit != null else ""
	var t_pass = turn_pass_edit.text if turn_pass_edit != null else ""
	_webrtc.configure_custom_turn(t_url, t_user, t_pass)

	if stun_label != null:
		if t_url.is_empty():
			stun_label.text = I18nServiceScript.t("lobby.stun_default", {"stun": ConstantsScript.DEFAULT_SIGNALING_STUN})
		else:
			stun_label.text = I18nServiceScript.t("lobby.stun_turn", {"turn": t_url})

func save_settings() -> void:
	var style_m = _get_selected_meta(ui_style_option, active_ui_style)
	var lang_m = _get_selected_meta(language_option, I18nServiceScript.get_active_language())
	var view_m = _get_selected_meta(view_mode_option, "full_3d")
	var skin_m = _get_selected_meta(skin_option, "classic_arcade")
	var theme_m = _get_selected_meta(theme_option, "arcade_ps5")
	var loc_m = _get_selected_meta(location_option, "cozy_house")
	var jukebox_m = _get_selected_meta(jukebox_option, "auto")
	var quality_m = _get_selected_meta(quality_option, "high")
	var speed_m = _get_selected_meta(bot_speed_option, "normal")
	var cb_mode = colorblind_check.button_pressed if colorblind_check != null else true
	var t_url = turn_url_edit.text.strip_edges() if turn_url_edit != null else ""
	var t_user = turn_user_edit.text.strip_edges() if turn_user_edit != null else ""
	var t_pass = turn_pass_edit.text if turn_pass_edit != null else ""

	if style_m != active_ui_style:
		set_ui_style(style_m, false)
	if not lang_m.is_empty():
		I18nServiceScript.set_language(lang_m)
		apply_language()
	_apply_turn_config_from_inputs()
	_update_3d_preview()
	_update_jukebox_music()

	var ok = false
	if _profile_svc != null:
		ok = _profile_svc.update_profile({
			"ui_style": active_ui_style,
			"language": lang_m,
			"view_mode": view_m,
			"card_skin": skin_m,
			"theme_preset": theme_m,
			"location_id": loc_m,
			"jukebox_mode": jukebox_m,
			"keybinds": _keybind_svc.to_dict() if _keybind_svc != null else {},
			"quality_preset": quality_m,
			"bot_speed": speed_m,
			"colorblind_mode": cb_mode,
			"turn_url": t_url,
			"turn_username": t_user,
			"turn_credential": t_pass
		})

	if settings_status_label != null:
		settings_status_label.text = I18nServiceScript.t("settings.saved_ok") if ok else I18nServiceScript.t("settings.saved_ok")

func _get_selected_meta(opt: OptionButton, fallback: String) -> String:
	if opt != null and opt.selected >= 0:
		var m = str(opt.get_item_metadata(opt.selected))
		if not m.is_empty():
			return m
	return fallback

func _update_3d_preview() -> void:
	var theme_id = _get_selected_meta(theme_option, "arcade_ps5")
	if not TABLE_SCENES.has(theme_id):
		theme_id = "arcade_ps5"
	var quality = _get_selected_meta(quality_option, "high")
	var skin_id = _get_selected_meta(skin_option, "classic_arcade")
	var loc_id := _get_selected_meta(location_option, "cozy_house")

	if preview_theme_btn != null and theme_option != null and theme_option.selected >= 0:
		preview_theme_btn.text = "%s ▶" % theme_option.get_item_text(theme_option.selected)
	if preview_loc_btn != null and location_option != null and location_option.selected >= 0:
		preview_loc_btn.text = "%s ▶" % location_option.get_item_text(location_option.selected)

	if preview_viewport != null:
		if active_preview_table_3d != null:
			if active_preview_table_3d.get_parent() == preview_viewport:
				preview_viewport.remove_child(active_preview_table_3d)
			active_preview_table_3d.queue_free()
			active_preview_table_3d = null
			_preview_showcase_root = null
		var hub_pair := _instantiate_preview_table(preview_viewport, theme_id, loc_id, quality, skin_id, "PreviewShowcaseRoot")
		active_preview_table_3d = hub_pair.get("table", null)
		_preview_showcase_root = hub_pair.get("showcase", null)

	if settings_preview_viewport != null:
		if _settings_preview_table_3d != null:
			if _settings_preview_table_3d.get_parent() == settings_preview_viewport:
				settings_preview_viewport.remove_child(_settings_preview_table_3d)
			_settings_preview_table_3d.queue_free()
			_settings_preview_table_3d = null
			_settings_showcase_root = null
		var set_pair := _instantiate_preview_table(settings_preview_viewport, theme_id, loc_id, quality, skin_id, "SettingsShowcaseRoot")
		_settings_preview_table_3d = set_pair.get("table", null)
		_settings_showcase_root = set_pair.get("showcase", null)

func _instantiate_preview_table(vp: SubViewport, theme_id: String, loc_id: String, quality: String, skin_id: String, showcase_name: String) -> Dictionary:
	var scene_path = TABLE_SCENES[theme_id]
	if not ResourceLoader.exists(scene_path):
		return {}
	var packed = load(scene_path)
	if not (packed is PackedScene):
		return {}
	var inst = packed.instantiate()
	if not (inst is Node3D):
		return {}
	vp.add_child(inst)
	if inst.has_method("apply_location_environment"):
		inst.apply_location_environment(loc_id)
	if inst.has_method("apply_quality_preset"):
		inst.apply_quality_preset(quality)
	var showcase := _spawn_preview_3d_cards_on(inst, skin_id, showcase_name)
	return { "table": inst, "showcase": showcase }

func _spawn_preview_3d_cards_on(table_node: Node3D, skin_id: String, root_name: String) -> Node3D:
	if table_node == null or CardMeshScene == null:
		return null
	var root := Node3D.new()
	root.name = root_name
	root.position = Vector3(0.0, 0.85, 0.0)
	table_node.add_child(root)

	var ring = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.28
	torus.outer_radius = 0.30
	ring.mesh = torus
	ring.position = Vector3(0.0, -0.09, 0.0)
	var ring_mat = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.0, 0.88, 1.0)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.0, 0.88, 1.0)
	ring_mat.emission_energy_multiplier = 1.6
	ring.material_override = ring_mat
	root.add_child(ring)

	var showcase_cards = [
		{ "id": "p1", "color": "red", "value": "7" },
		{ "id": "p2", "color": "blue", "value": "reverse" },
		{ "id": "p3", "color": "green", "value": "draw_two" },
		{ "id": "p4", "color": "wild", "value": "wild_draw_four" },
		{ "id": "p5", "color": "yellow", "value": "9" }
	]
	for i in range(showcase_cards.size()):
		var card = CardMeshScene.instantiate()
		if card != null:
			var ang = float(i) * TAU / float(showcase_cards.size())
			card.position = Vector3(cos(ang) * 0.22, 0.04, sin(ang) * 0.22)
			card.transform.basis = Basis(Vector3.UP, -ang + PI * 0.5) * Basis(Vector3.RIGHT, deg_to_rad(56.0))
			card.scale = Vector3.ONE * 2.2
			CardTextureGenScript.apply_card_materials_to_mesh(card, showcase_cards[i], skin_id, true, true)
			root.add_child(card)
	return root

func _populate_skin_option() -> void:
	if skin_option == null:
		return
	var prev_skin := _get_selected_meta(skin_option, "classic_arcade")
	skin_option.clear()
	var ids: Array[String] = CardTextureGenScript.get_available_skin_ids()
	for i in range(ids.size()):
		var sid := ids[i]
		skin_option.add_item(CardTextureGenScript.get_skin_display_name(sid), i)
		skin_option.set_item_metadata(i, sid)
	_select_option_by_meta(skin_option, prev_skin)

func _cycle_option(opt: OptionButton, step: int) -> void:
	if opt == null or opt.item_count == 0:
		return
	var next_idx := (opt.selected + step + opt.item_count) % opt.item_count
	opt.select(next_idx)
	_on_preview_setting_changed(next_idx)

func preview_next_theme() -> void:
	_cycle_option(theme_option, 1)

func preview_prev_theme() -> void:
	_cycle_option(theme_option, -1)

func preview_next_location() -> void:
	_cycle_option(location_option, 1)

func preview_prev_location() -> void:
	_cycle_option(location_option, -1)

func export_settings_to_file(file_path: String) -> bool:
	if _profile_svc == null:
		return false
	return _profile_svc.export_settings_json(file_path)

func import_settings_from_file(file_path: String) -> bool:
	if _profile_svc == null:
		return false
	if not _profile_svc.import_settings_json(file_path):
		return false
	var prof: Dictionary = _profile_svc.get_profile()
	_apply_profile_to_settings_ui(prof)
	if profile_tab != null and profile_tab.has_method("load_current_profile"):
		profile_tab.load_current_profile()
	return true

func _apply_profile_to_settings_ui(prof: Dictionary) -> void:
	if prof.has("ui_style"):
		set_ui_style(str(prof.get("ui_style", "warm_slate")), false)
	var lang := str(prof.get("language", ""))
	if not lang.is_empty():
		I18nServiceScript.set_language(lang)
		_select_option_by_meta(language_option, lang)
	_select_option_by_meta(view_mode_option, str(prof.get("view_mode", "full_3d")))
	_populate_skin_option()
	_select_option_by_meta(skin_option, str(prof.get("card_skin", "classic_arcade")))
	_select_option_by_meta(theme_option, str(prof.get("theme_preset", "arcade_ps5")))
	_select_option_by_meta(location_option, str(prof.get("location_id", "cozy_house")))
	_select_option_by_meta(jukebox_option, str(prof.get("jukebox_mode", "auto")))
	_select_option_by_meta(quality_option, str(prof.get("quality_preset", "high")))
	_select_option_by_meta(bot_speed_option, str(prof.get("bot_speed", "normal")))
	if colorblind_check != null:
		colorblind_check.button_pressed = bool(prof.get("colorblind_mode", true))
	if turn_url_edit != null:
		turn_url_edit.text = str(prof.get("turn_url", ""))
	if turn_user_edit != null:
		turn_user_edit.text = str(prof.get("turn_username", ""))
	if turn_pass_edit != null:
		turn_pass_edit.text = str(prof.get("turn_credential", ""))
	if _keybind_svc != null and prof.get("keybinds", null) is Dictionary:
		_keybind_svc.load_from_dict(prof["keybinds"])
	apply_language()
	_apply_turn_config_from_inputs()
	_update_3d_preview()
	_update_jukebox_music()

func _on_export_settings_btn_pressed() -> void:
	save_settings()
	var p := settings_transfer_edit.text.strip_edges() if (settings_transfer_edit != null and not settings_transfer_edit.text.strip_edges().is_empty()) else "user://deckbox_settings_export.json"
	if export_settings_to_file(p):
		var full_p := ProjectSettings.globalize_path(p)
		if settings_transfer_edit != null:
			settings_transfer_edit.text = full_p
		if settings_status_label != null:
			settings_status_label.text = "📤 Exportiert: %s" % full_p

func _on_import_settings_btn_pressed() -> void:
	var p := settings_transfer_edit.text.strip_edges() if (settings_transfer_edit != null and not settings_transfer_edit.text.strip_edges().is_empty()) else "user://deckbox_settings_export.json"
	if import_settings_from_file(p):
		if settings_status_label != null:
			settings_status_label.text = "📥 Alle Einstellungen + Name importiert!"
	elif settings_status_label != null:
		settings_status_label.text = "❌ Import fehlgeschlagen: %s" % p

func _on_preview_setting_changed(_idx: int) -> void:
	_update_3d_preview()
	_update_jukebox_music()

func _on_jukebox_option_selected(_idx: int) -> void:
	_update_jukebox_music()

func _update_jukebox_music() -> void:
	if _menu_sfx == null:
		return
	var jukebox_m := _get_selected_meta(jukebox_option, "auto")
	var loc_m := _get_selected_meta(location_option, "cozy_house")
	_menu_sfx.play_jukebox(jukebox_m, loc_m)

func _populate_location_and_jukebox_options() -> void:
	if location_option != null:
		var prev_loc := _get_selected_meta(location_option, "cozy_house")
		location_option.clear()
		var loc_entries := [
			["cozy_house", "ui.settings.location_cozy_house"],
			["forest_glade", "ui.settings.location_forest_glade"],
			["neon_club", "ui.settings.location_neon_club"],
			["bowling_alley", "ui.settings.location_bowling_alley"],
			["rustic_pub", "ui.settings.location_rustic_pub"]
		]
		for i in range(loc_entries.size()):
			location_option.add_item(I18nServiceScript.t(loc_entries[i][1]), i)
			location_option.set_item_metadata(i, loc_entries[i][0])
		_select_option_by_meta(location_option, prev_loc)

	if jukebox_option != null:
		var prev_jb := _get_selected_meta(jukebox_option, "auto")
		jukebox_option.clear()
		var jb_entries := [
			["auto", "ui.settings.jukebox_auto"],
			["shuffle", "ui.settings.jukebox_shuffle"],
			["cozy_house", "ui.settings.jukebox_track_house"],
			["forest_glade", "ui.settings.jukebox_track_forest"],
			["neon_club", "ui.settings.jukebox_track_club"],
			["bowling_alley", "ui.settings.jukebox_track_bowling"],
			["rustic_pub", "ui.settings.jukebox_track_pub"],
			["off", "ui.settings.jukebox_off"]
		]
		for i in range(jb_entries.size()):
			jukebox_option.add_item(I18nServiceScript.t(jb_entries[i][1]), i)
			jukebox_option.set_item_metadata(i, jb_entries[i][0])
		_select_option_by_meta(jukebox_option, prev_jb)

func _rebuild_keybinds_ui() -> void:
	if keybinds_box == null or _keybind_svc == null:
		return
	for ch in keybinds_box.get_children():
		keybinds_box.remove_child(ch)
		ch.queue_free()

	for act_id in KeybindServiceScript.get_action_order():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lbl := Label.new()
		lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		lbl.text = I18nServiceScript.t("ui.keybind.%s" % act_id)
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 26)
		btn.add_theme_font_size_override("font_size", 12)
		if _awaiting_rebind_action == act_id:
			btn.text = I18nServiceScript.t("ui.settings.keybinds_press_key")
		else:
			btn.text = KeybindServiceScript.get_key_display_name(_keybind_svc.get_keybind(act_id))
		var cap_id := act_id
		btn.pressed.connect(func():
			_awaiting_rebind_action = cap_id
			_rebuild_keybinds_ui()
		)
		row.add_child(btn)
		keybinds_box.add_child(row)

func _on_reset_keybinds_pressed() -> void:
	if _keybind_svc == null:
		return
	_awaiting_rebind_action = ""
	_keybind_svc.reset_to_defaults()
	_rebuild_keybinds_ui()
	save_settings()

func _select_option_by_meta(opt: OptionButton, meta_val: String) -> void:
	if opt == null:
		return
	for i in range(opt.item_count):
		if str(opt.get_item_metadata(i)) == meta_val:
			opt.select(i)
			return

func _wire_embedded_screens() -> void:
	if profile_tab != null:
		if profile_tab.has_signal("back_requested"):
			profile_tab.back_requested.connect(func(): select_tab("play"))
		if profile_tab.has_signal("profile_saved"):
			profile_tab.profile_saved.connect(_on_profile_saved)
		var p_hdr = profile_tab.get_node_or_null("VBoxContainer/Header")
		if p_hdr != null and p_hdr.get_node_or_null("GoStatsBtn") == null:
			var go_stats = Button.new()
			go_stats.name = "GoStatsBtn"
			go_stats.text = I18nServiceScript.t("nav.stats")
			go_stats.pressed.connect(func(): select_tab("stats"))
			p_hdr.add_child(go_stats)
	if stats_tab != null:
		if stats_tab.has_signal("back_requested"):
			stats_tab.back_requested.connect(func(): select_tab("play"))
		var s_hdr = stats_tab.get_node_or_null("VBoxContainer/HeaderPanel/Header")
		if s_hdr != null and s_hdr.get_node_or_null("GoProfileBtn") == null:
			var go_prof = Button.new()
			go_prof.name = "GoProfileBtn"
			go_prof.text = I18nServiceScript.t("nav.profile")
			go_prof.pressed.connect(func(): select_tab("profile"))
			s_hdr.add_child(go_prof)
	if pack_editor_tab != null and pack_editor_tab.has_signal("design_saved"):
		pack_editor_tab.design_saved.connect(func(skin_id: String):
			_populate_skin_option()
			_select_option_by_meta(skin_option, skin_id)
			_update_3d_preview()
		)

func _on_profile_saved(prof: Dictionary) -> void:
	_apply_profile_to_settings_ui(prof)
	_refresh_friends_ui()

func select_tab(tab_id: String) -> bool:
	var key = tab_id.to_lower().strip_edges()
	if not _tabs_map.has(key):
		return false

	_active_tab_id = key
	if hub_shell != null:
		hub_shell.visible = true
	if active_match_host != null:
		active_match_host.visible = false

	for k in _tabs_map.keys():
		var node = _tabs_map[k]
		if node != null:
			node.visible = (node == _tabs_map[key])

	var pal := UIThemeScript.get_palette(active_ui_style)
	var highlight_key: String = str(key)
	if key == "stats":
		highlight_key = "profile"
	elif key == "updater":
		highlight_key = "settings"

	for k in _tab_buttons_map.keys():
		var btn: Button = _tab_buttons_map[k]
		if btn != null:
			if k == highlight_key:
				btn.add_theme_stylebox_override("normal", UIThemeScript.make_pill_button(pal["surface_2"], pal["accent"], 12, 16, 9))
			else:
				btn.remove_theme_stylebox_override("normal")

	if key == "stats" and stats_tab != null and stats_tab.has_method("refresh_stats"):
		stats_tab.refresh_stats()
	elif key == "friends":
		_refresh_friends_ui()

	return true

func is_hosting_lan() -> bool:
	return _is_hosting

func start_lan_host(http_port: int = ConstantsScript.DEFAULT_PORT, ws_port: int = 8081) -> Dictionary:
	stop_lan_host()
	_init_lan_ip_options()

	var http_err = _http_host.start(http_port, "*", "res://web_lite")
	if http_err != OK and http_port != 0:
		http_err = _http_host.start(0, "*", "res://web_lite")
	if http_err != OK:
		return { "success": false, "error": "HTTP server start failed: %d" % http_err }

	var ws_err = _ws_host.start(ws_port, "*")
	if ws_err != OK and ws_port != 0:
		ws_err = _ws_host.start(0, "*")
	if ws_err != OK:
		_http_host.stop()
		return { "success": false, "error": "WebSocket server start failed: %d" % ws_err }

	var actual_http_port: int = _http_host.get_port()
	var actual_ws_port: int = _ws_host.get_port()
	var lan_ip: String = _http_host.get_lan_ip()

	var max_p = 0
	if unlimited_lan_check != null and not unlimited_lan_check.button_pressed and player_count_spin != null:
		max_p = maxi(2, int(player_count_spin.value))

	_room_manager = RoomManagerScript.new("", max_p, lan_ip, actual_http_port, actual_ws_port)
	var room_code: String = _room_manager.room_code

	_http_host.set_room_metadata({
		"room_code": room_code,
		"ws_port": actual_ws_port,
		"role": "player",
		"game_name": I18nServiceScript.t("stats.game_uno")
	})

	_webrtc.initialize_session(room_code, "", true, "host")
	_lan_discovery.start_broadcasting({
		"room_code": room_code,
		"game_id": "uno",
		"host_name": str(_profile_svc.get_profile().get("display_name", "DeckBox Host")),
		"app_version": ConstantsScript.APP_VERSION,
		"http_port": actual_http_port,
		"ws_port": actual_ws_port
	})

	_is_hosting = true
	_refresh_host_urls_and_qr()
	return _last_host_info

func _refresh_host_urls_and_qr() -> void:
	if not _is_hosting or _http_host == null or _room_manager == null:
		return
	var actual_http_port: int = _http_host.get_port()
	var actual_ws_port: int = _ws_host.get_port()
	var lan_ip: String = _http_host.get_lan_ip()
	var room_code: String = _room_manager.room_code
	var max_p: int = _room_manager.max_players

	var short_url = _http_host.get_serve_url("", "player", true)
	var table_url = "http://%s:%d/?room=%s&role=table&ws=%d" % [lan_ip, actual_http_port, room_code, actual_ws_port]

	_handshake.configure_host({
		"app_version": ConstantsScript.APP_VERSION,
		"protocol_version": ConstantsScript.PROTOCOL_VERSION,
		"rules_hash": "",
		"room_code": room_code,
		"host_ip": lan_ip,
		"http_port": actual_http_port,
		"max_players": max_p
	})

	if qr_texture_rect != null:
		qr_texture_rect.texture = QRCodeScript.generate_texture(short_url, 6, 2)
	if qr_backplate != null:
		qr_backplate.visible = true
	if room_pin_label != null:
		var cap_label = I18nServiceScript.t("lobby.cap_unlimited") if max_p <= 0 else I18nServiceScript.t("lobby.cap_seats", {"count": max_p})
		room_pin_label.text = I18nServiceScript.t("lobby.room_pin_fmt", {"pin": room_code, "cap": cap_label})
	if join_url_label != null:
		join_url_label.text = I18nServiceScript.t("lobby.short_url_fmt", {"url": short_url})
	if table_url_label != null:
		table_url_label.text = I18nServiceScript.t("lobby.table_url_fmt", {"url": table_url})
	if host_lan_btn != null:
		host_lan_btn.text = I18nServiceScript.t("lobby.host_stop")
	if copy_join_url_btn != null:
		copy_join_url_btn.disabled = false

	_last_host_info = {
		"success": true,
		"room_code": room_code,
		"http_port": actual_http_port,
		"ws_port": actual_ws_port,
		"join_url": short_url,
		"table_url": table_url
	}

func stop_lan_host() -> void:
	if _http_host != null:
		_http_host.stop()
	if _ws_host != null:
		_ws_host.stop()
	if _lan_discovery != null:
		_lan_discovery.stop_broadcasting()
	_is_hosting = false
	_last_host_info = {}
	_connected_lobby_clients.clear()
	_refresh_lobby_roster_ui()
	if qr_backplate != null:
		qr_backplate.visible = false
	if qr_texture_rect != null:
		qr_texture_rect.texture = null
	if host_lan_btn != null:
		host_lan_btn.text = I18nServiceScript.t("lobby.host_start")
	if copy_join_url_btn != null:
		copy_join_url_btn.disabled = true
	if room_pin_label != null:
		room_pin_label.text = I18nServiceScript.t("lobby.room_pin_offline")
	if join_url_label != null:
		join_url_label.text = I18nServiceScript.t("lobby.short_url_hint")
	if table_url_label != null:
		table_url_label.text = I18nServiceScript.t("lobby.table_url_empty")

func _on_host_lan_btn_pressed() -> void:
	if _is_hosting:
		stop_lan_host()
	else:
		start_lan_host()

func _on_copy_join_url_pressed() -> void:
	var url = str(_last_host_info.get("join_url", ""))
	if url.is_empty():
		return
	DisplayServer.clipboard_set(url)
	if join_url_label != null:
		join_url_label.text = I18nServiceScript.t("lobby.copied_fmt", {"url": url})

# --- LAN Discovery & Direct Join for PC Players ---

func _start_lan_discovery_listener() -> void:
	if _lan_discovery == null:
		return
	var err = _lan_discovery.start_listening()
	_is_listening_lan = (err == OK)
	_refresh_lan_rooms_list()

func _on_refresh_lan_rooms_pressed() -> void:
	if not _is_listening_lan:
		_start_lan_discovery_listener()
	_refresh_lan_rooms_list()

func _on_lan_rooms_changed(_room: Dictionary) -> void:
	_refresh_lan_rooms_list()

func _on_lan_room_expired(_code: String) -> void:
	_refresh_lan_rooms_list()

func _refresh_lan_rooms_list() -> void:
	if lan_rooms_list == null or _lan_discovery == null:
		return
	lan_rooms_list.clear()
	_discovered_rooms_cache = _lan_discovery.get_discovered_rooms()
	if _discovered_rooms_cache.is_empty():
		lan_rooms_list.add_item(I18nServiceScript.t("gallery.no_lan_rooms"))
		return
	for room in _discovered_rooms_cache:
		var host_name = str(room.get("host_name", "DeckBox"))
		var host_ip = str(room.get("host_ip", "127.0.0.1"))
		var http_p = int(room.get("http_port", 8080))
		var pin = str(room.get("room_code", "----"))
		lan_rooms_list.add_item("%s • PIN %s (http://%s:%d)" % [host_name, pin, host_ip, http_p])

func _on_join_selected_lan_room_pressed() -> void:
	if lan_rooms_list == null or _discovered_rooms_cache.is_empty():
		return
	var sel = lan_rooms_list.get_selected_items()
	if sel.is_empty():
		return
	var idx = sel[0]
	if idx < 0 or idx >= _discovered_rooms_cache.size():
		return
	var r = _discovered_rooms_cache[idx]
	var url = "http://%s:%d" % [str(r.get("host_ip", "127.0.0.1")), int(r.get("http_port", 8080))]
	_open_join_url(url)

func _on_join_direct_pressed() -> void:
	if join_address_edit == null:
		return
	var raw = join_address_edit.text.strip_edges()
	if raw.is_empty():
		if join_status_label != null:
			join_status_label.text = I18nServiceScript.t("gallery.join_enter_ip")
		return
	var url = raw
	if not url.begins_with("http://") and not url.begins_with("https://"):
		if not (":" in url):
			url = "http://%s:%d" % [url, ConstantsScript.DEFAULT_PORT]
		else:
			url = "http://%s" % url
	_open_join_url(url)

func _open_join_url(url: String) -> void:
	OS.shell_open(url)
	if join_status_label != null:
		join_status_label.text = I18nServiceScript.t("gallery.join_opened", {"url": url})

func register_lobby_client(peer_id: int, player_name: String, role: String = "player", seat_index: int = -1, player_id: String = "", token: String = "") -> void:
	var pid = player_id if not player_id.is_empty() else ("ws_%d" % peer_id)
	_connected_lobby_clients[peer_id] = {
		"peer_id": peer_id,
		"name": player_name if not player_name.is_empty() else ("Spieler %d" % peer_id),
		"role": role,
		"seat_index": seat_index,
		"player_id": pid,
		"token": token
	}
	_refresh_lobby_roster_ui()

func set_lobby_client_role(peer_id: int, new_role: String) -> bool:
	if not _connected_lobby_clients.has(peer_id):
		return false
	var r = new_role.to_lower().strip_edges()
	if not (r in ["player", "table", "spectator"]):
		return false
	var client: Dictionary = _connected_lobby_clients[peer_id]
	client["role"] = r
	var pid = str(client.get("player_id", "ws_%d" % peer_id))
	var tok = str(client.get("token", ""))
	if _ws_host != null:
		_ws_host.register_client_session(peer_id, pid, r, tok)
		var room_code = str(_last_host_info.get("room_code", ""))
		var upd_resp = {
			"v": 1,
			"type": "JOIN_RESPONSE",
			"seq": 1,
			"sender": "host",
			"recipient": pid,
			"timestamp": int(Time.get_unix_time_from_system()),
			"payload": {
				"status": "ACCEPTED",
				"role": r,
				"seat_index": int(client.get("seat_index", 0)) if r == "player" else -1,
				"reconnect_token": tok,
				"room_code": room_code
			}
		}
		_ws_host.send_to(peer_id, upd_resp)
		if _active_uno_view != null and _active_uno_view.cartridge != null:
			_broadcast_match_state_to_ws_clients()
	_refresh_lobby_roster_ui()
	return true

func _on_ws_client_disconnected(peer_id: int, _player_id: String, _code: int, _reason: String) -> void:
	if _connected_lobby_clients.has(peer_id):
		_connected_lobby_clients.erase(peer_id)
		_refresh_lobby_roster_ui()

func _refresh_lobby_roster_ui() -> void:
	if lobby_clients_list == null:
		return
	for child in lobby_clients_list.get_children():
		lobby_clients_list.remove_child(child)
		child.queue_free()
	if _connected_lobby_clients.is_empty():
		var empty_lbl = Label.new()
		empty_lbl.text = I18nServiceScript.t("lobby.no_clients_yet")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", Color(0.68, 0.76, 0.88))
		lobby_clients_list.add_child(empty_lbl)
		return

	var roles = ["player", "table", "spectator"]
	var role_labels = [
		I18nServiceScript.t("lobby.role_player"),
		I18nServiceScript.t("lobby.role_table"),
		I18nServiceScript.t("lobby.role_spectator")
	]
	for peer_id in _connected_lobby_clients.keys():
		var client: Dictionary = _connected_lobby_clients[peer_id]
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name_lbl = Label.new()
		name_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		name_lbl.text = "📱 %s" % str(client.get("name", "Player"))
		row.add_child(name_lbl)

		var opt = OptionButton.new()
		opt.custom_minimum_size = Vector2(145, 30)
		var cur_role = str(client.get("role", "player"))
		var sel_idx = 0
		for ri in range(roles.size()):
			opt.add_item(role_labels[ri], ri)
			opt.set_item_metadata(ri, roles[ri])
			if roles[ri] == cur_role:
				sel_idx = ri
		opt.select(sel_idx)
		opt.item_selected.connect(func(idx: int):
			var chosen = str(opt.get_item_metadata(idx))
			set_lobby_client_role(int(peer_id), chosen)
		)
		row.add_child(opt)
		lobby_clients_list.add_child(row)

func _on_active_match_state_changed(_pub_state: Dictionary) -> void:
	_broadcast_match_state_to_ws_clients()

func _broadcast_match_state_to_ws_clients() -> void:
	if _ws_host == null or _active_uno_view == null or _active_uno_view.cartridge == null:
		return
	var cart = _active_uno_view.cartridge
	var pub = cart.get_public_state()
	pub["status"] = "round_over" if cart.is_round_over() else "in_progress"
	for peer_id in _connected_lobby_clients.keys():
		var client: Dictionary = _connected_lobby_clients[peer_id]
		var role = str(client.get("role", "spectator"))
		var pid = str(client.get("player_id", ""))
		if role == "player" and not pid.is_empty() and cart.player_map.has(pid):
			var p_view = cart.get_player_view(pid)
			p_view["status"] = pub["status"]
			_ws_host.send_to(peer_id, _ws_host.build_envelope("PLAYER_VIEW_UPDATE", p_view))
		else:
			_ws_host.send_to(peer_id, _ws_host.build_envelope("PUBLIC_STATE_UPDATE", pub))

func _on_ws_packet_received(peer_id: int, envelope: Dictionary) -> void:
	var msg_type = str(envelope.get("type", ""))
	if msg_type == "JOIN_REQUEST":
		var req_payload: Dictionary = envelope.get("payload", {})
		var sender_id = str(envelope.get("sender", ""))
		var req_name = str(req_payload.get("player_name", "Spieler %d" % peer_id))
		var resp = _handshake.evaluate_join_request(envelope)
		var resp_payload: Dictionary = resp.get("payload", {})
		if resp_payload.get("status") == "ACCEPTED":
			var assigned_role = str(resp_payload.get("role", req_payload.get("role", "player")))
			var seat_idx = int(resp_payload.get("seat_index", -1))
			var tok = str(resp_payload.get("reconnect_token", ""))
			var use_pid = sender_id if not sender_id.is_empty() else ("ws_%d" % peer_id)
			if _ws_host != null:
				_ws_host.register_client_session(peer_id, use_pid, assigned_role, tok)
			register_lobby_client(peer_id, req_name, assigned_role, seat_idx, use_pid, tok)
		if _ws_host != null:
			_ws_host.send_to(peer_id, resp)
			if resp_payload.get("status") == "ACCEPTED":
				if _active_uno_view != null and _active_uno_view.cartridge != null:
					_broadcast_match_state_to_ws_clients()
				else:
					_ws_host.send_to(peer_id, _ws_host.build_envelope("STATUS_UPDATE", { "status": "waiting" }))
	elif msg_type in ["ACTION_PLAY_CARD", "ACTION_DRAW_CARD", "ACTION_CALL_UNO", "ACTION_CATCH_UNO", "ACTION_CHALLENGE_PLUS_FOUR", "ACTION_SORT_HAND", "ACTION_SHUFFLE_HAND", "ACTION_SEND_EMOTE"]:
		if _active_uno_view != null and _active_uno_view.has_method("execute_remote_player_action"):
			var client: Dictionary = _connected_lobby_clients.get(peer_id, {})
			var pid = str(client.get("player_id", str(envelope.get("sender", ""))))
			var payload = envelope.get("payload", {})
			_active_uno_view.execute_remote_player_action(pid, msg_type, payload if payload is Dictionary else {})

func _on_no_mercy_toggled(toggled_on: bool) -> void:
	if mercy_limit_spin != null:
		mercy_limit_spin.value = 25.0 if toggled_on else 0.0
	if toggled_on:
		if stack_d2_check != null:
			stack_d2_check.button_pressed = true
		if stack_d4_check != null:
			stack_d4_check.button_pressed = true

func _gather_match_options() -> Dictionary:
	var mode = _get_selected_meta(mode_option, "solo")
	if mode == "lan_host" and not _is_hosting:
		start_lan_host()

	var view_m = _get_selected_meta(view_mode_option, "full_3d")
	var skin_m = _get_selected_meta(skin_option, "classic_arcade")
	var theme_m = _get_selected_meta(theme_option, "arcade_ps5")
	var loc_m = _get_selected_meta(location_option, "cozy_house")
	var jukebox_m = _get_selected_meta(jukebox_option, "auto")
	var quality = _get_selected_meta(quality_option, "high")
	var speed_m = _get_selected_meta(bot_speed_option, "normal")
	var diff_m = _get_selected_meta(bot_difficulty_option, "normal")
	var host_role = _get_selected_meta(host_role_option, "player")

	var no_mercy_on = no_mercy_check.button_pressed if no_mercy_check != null else false
	var flip_on = flip_mode_check.button_pressed if flip_mode_check != null else false
	var mercy_limit = int(mercy_limit_spin.value) if mercy_limit_spin != null else (25 if no_mercy_on else 0)
	var custom_cards_arr: Array = []
	if include_custom_check != null and include_custom_check.button_pressed and pack_editor_tab != null:
		if "model" in pack_editor_tab and pack_editor_tab.model != null and pack_editor_tab.model.has_method("get_custom_cards"):
			custom_cards_arr = pack_editor_tab.model.get_custom_cards()

	var prof = _profile_svc.get_profile()
	var cb_mode = colorblind_check.button_pressed if colorblind_check != null else bool(prof.get("colorblind_mode", true))
	var human_names = get_human_player_names()
	var bot_c = maxi(0, int(bot_count_spin.value)) if bot_count_spin != null else 0

	var roster: Array[Dictionary] = []
	var next_seat = 0
	if host_role != "table":
		for hn in human_names:
			roster.append({
				"player_id": "p%d" % next_seat,
				"seat": next_seat,
				"name": hn,
				"is_bot": false,
				"is_remote": false
			})
			next_seat += 1
	else:
		view_m = "table_role"

	for peer_id in _connected_lobby_clients.keys():
		var client: Dictionary = _connected_lobby_clients[peer_id]
		if str(client.get("role", "")) == "player":
			roster.append({
				"player_id": str(client.get("player_id", "ws_%d" % peer_id)),
				"seat": next_seat,
				"name": str(client.get("name", "Player")),
				"is_bot": false,
				"is_remote": true
			})
			next_seat += 1

	for bi in range(bot_c):
		roster.append({
			"player_id": "p%d" % next_seat,
			"seat": next_seat,
			"name": "Bot %d" % (bi + 1),
			"is_bot": true,
			"is_remote": false
		})
		next_seat += 1

	while roster.size() < 2:
		roster.append({
			"player_id": "p%d" % next_seat,
			"seat": next_seat,
			"name": "Bot %d" % next_seat,
			"is_bot": true,
			"is_remote": false
		})
		next_seat += 1

	var opts = {
		"mode": "pass_and_play" if (mode == "pass_and_play" or human_names.size() > 1) else "solo",
		"player_count": roster.size(),
		"player_name": human_names[0] if not human_names.is_empty() else str(prof.get("display_name", "Du")),
		"human_names": human_names,
		"bot_count": bot_c,
		"bot_difficulty": diff_m,
		"players_roster": roster,
		"view_mode": view_m,
		"ui_style": active_ui_style,
		"card_skin": skin_m,
		"theme": theme_m,
		"location_id": loc_m,
		"jukebox_mode": jukebox_m,
		"keybinds": _keybind_svc.to_dict() if _keybind_svc != null else {},
		"quality": quality,
		"bot_speed": speed_m,
		"colorblind_mode": cb_mode,
		"rules": {
			"stacking_draw_two": stack_d2_check.button_pressed if stack_d2_check != null else false,
			"stacking_draw_four": stack_d4_check.button_pressed if stack_d4_check != null else false,
			"jump_in": jump_in_check.button_pressed if jump_in_check != null else false,
			"seven_zero_passing": seven_zero_check.button_pressed if seven_zero_check != null else false,
			"draw_to_match": draw_match_check.button_pressed if draw_match_check != null else false,
			"play_until_end": play_to_end_check.button_pressed if play_to_end_check != null else false,
			"expansion_no_mercy": no_mercy_on,
			"expansion_flip": flip_on,
			"progressive_stacking": no_mercy_on,
			"mercy_hand_limit": mercy_limit,
			"skip_everyone_enabled": no_mercy_on,
			"discard_all_enabled": no_mercy_on,
			"custom_cards": custom_cards_arr
		}
	}
	if _is_hosting and not _last_host_info.is_empty():
		opts["join_url"] = _last_host_info.get("join_url", "")
		opts["room_code"] = _last_host_info.get("room_code", "")
	return opts

func start_uno_match(custom_options: Dictionary = {}) -> bool:
	var opts = custom_options if not custom_options.is_empty() else _gather_match_options()
	if active_match_host == null or UnoGameScene == null:
		return false

	if _active_uno_view != null:
		_active_uno_view.queue_free()
		_active_uno_view = null

	var inst = UnoGameScene.instantiate()
	if not (inst is Control):
		return false

	_active_uno_view = inst
	active_match_host.add_child(_active_uno_view)
	if _active_uno_view.has_signal("back_requested"):
		_active_uno_view.back_requested.connect(_on_match_back_requested)
	if _active_uno_view.has_signal("match_state_changed"):
		_active_uno_view.match_state_changed.connect(_on_active_match_state_changed)
	if _active_uno_view.has_method("configure_match"):
		_active_uno_view.configure_match(opts)

	if _menu_sfx != null:
		_menu_sfx.stop_ambient_lounge()

	if hub_shell != null:
		hub_shell.visible = false
	active_match_host.visible = true
	if _is_hosting:
		_broadcast_match_state_to_ws_clients()
	return true

func _on_match_back_requested() -> void:
	if _active_uno_view != null:
		_active_uno_view.queue_free()
		_active_uno_view = null
	if _is_hosting and _ws_host != null:
		for peer_id in _connected_lobby_clients.keys():
			_ws_host.send_to(peer_id, _ws_host.build_envelope("STATUS_UPDATE", { "status": "waiting" }))
	_update_jukebox_music()
	select_tab("play")

func _on_load_external_pck_pressed() -> void:
	if pck_path_edit == null or _ext_loader == null:
		return
	var path = pck_path_edit.text.strip_edges()
	var res = _ext_loader.load_cartridge_package(path, _registry)
	if res.get("success", false):
		_rebuild_dynamic_game_cards()
	if ext_status_label != null:
		if res.get("success", false):
			ext_status_label.text = "Externes Modul geladen: %s" % str(res.get("game_id", ""))
		else:
			ext_status_label.text = "Ladefehler: %s" % str(res.get("error", "Unbekannter Fehler"))

func _refresh_friends_ui() -> void:
	if _friends_svc == null:
		return
	_friends_svc.load_friends()
	var prof = _profile_svc.get_profile()
	var identity = _friends_svc.init_identity(str(prof.get("display_name", "Player")))
	var payload_str = _friends_svc.generate_qr_payload()

	if my_uuid_label != null:
		my_uuid_label.text = "Dein Freundes-Code: %s (%s)" % [str(identity.get("uuid", "")), str(identity.get("display_name", "Player"))]
	if my_friend_payload_edit != null:
		my_friend_payload_edit.text = payload_str
	if my_friend_qr_rect != null:
		my_friend_qr_rect.texture = QRCodeScript.generate_texture(payload_str, 4, 2)

	if friends_list_box != null:
		for child in friends_list_box.get_children():
			child.queue_free()
		var list = _friends_svc.get_friends()
		if list.is_empty():
			var empty_lbl = Label.new()
			empty_lbl.text = I18nServiceScript.t("friends.empty")
			friends_list_box.add_child(empty_lbl)
		else:
			for f in list:
				var lbl = Label.new()
				lbl.text = "%s — Code: %s" % [str(f.get("display_name", "Friend")), str(f.get("uuid", "")).substr(0, 8)]
				friends_list_box.add_child(lbl)

func _on_add_friend_pressed() -> void:
	if add_friend_payload_edit == null or _friends_svc == null:
		return
	var raw = add_friend_payload_edit.text.strip_edges()
	var parsed = _friends_svc.parse_qr_payload(raw)
	if parsed.get("success", false):
		var friend_data = parsed.get("friend", parsed)
		_friends_svc.add_friend(friend_data)
		_friends_svc.save_friends()
		add_friend_payload_edit.text = ""
		if friends_status_label != null:
			friends_status_label.text = "Freund erfolgreich hinzugefügt."
		_refresh_friends_ui()
	else:
		if friends_status_label != null:
			friends_status_label.text = "Ungültiger Freundes-QR-Payload: %s" % str(parsed.get("error", ""))

func _on_check_updates_pressed() -> void:
	if updater_status_label != null:
		updater_status_label.text = "Frage GitHub Releases ab (%s)..." % ReleaseUpdaterScript.REPO_URL
	if github_http_req != null:
		github_http_req.request(ReleaseUpdaterScript.REPO_URL, ["User-Agent: DeckBox/" + ConstantsScript.APP_VERSION])

func _on_github_releases_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if releases_list != null:
		releases_list.clear()
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if updater_status_label != null:
			updater_status_label.text = "Releases konnten nicht geladen werden (HTTP %d)." % response_code
		return

	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Array):
		if updater_status_label != null:
			updater_status_label.text = "Unerwartetes GitHub API-Format."
		return

	var plat = OS.get_name()
	var count = 0
	for rel in parsed:
		if not (rel is Dictionary):
			continue
		var tag = str(rel.get("tag_name", ""))
		var is_down = _updater.is_downgrade(ConstantsScript.APP_VERSION, tag)
		var cmp = _updater.compare_versions(tag, ConstantsScript.APP_VERSION)
		var kind = "Aktuell"
		if cmp > 0:
			kind = "Update verfügbar"
		elif is_down:
			kind = "Downgrade-Ziel"
		var asset = _updater.resolve_asset(rel.get("assets", []), plat)
		var asset_info = str(asset.get("name", "Quellcode / Kein Binary für " + plat))
		if releases_list != null:
			releases_list.add_item("%s [%s] — %s" % [tag, kind, asset_info])
		count += 1

	if updater_status_label != null:
		updater_status_label.text = "%d Release(s) für %s gefunden (Aktuell: v%s)." % [count, plat, ConstantsScript.APP_VERSION]
