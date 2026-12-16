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
const TunnelManagerScript = preload("res://core/network/tunnel_manager.gd")
const DeckServiceScript = preload("res://core/packs/deck_service.gd")
const ReleaseUpdaterScript = preload("res://core/updater/release_updater.gd")
const ExternalLoaderScript = preload("res://core/cartridge/external_loader.gd")
const CartridgeRegistryScript = preload("res://core/cartridge/cartridge_registry.gd")
const CardTextureGenScript = preload("res://core/visuals/card_texture_generator.gd")
const UIThemeScript = preload("res://core/visuals/deckbox_ui_theme.gd")
const SoundEffectsPlayerScript = preload("res://core/audio/sound_effects_player.gd")
const KeybindServiceScript = preload("res://core/input/keybind_service.gd")
const AudioControlsScript = preload("res://core/qol/audio_controls.gd")
const RulesBookDialogScript = preload("res://scenes/components/rules_book_dialog.gd")
const UnoGameScene = preload("res://games/uno/ui/uno_game.tscn")
const WizardGameScene = preload("res://games/wizard/ui/wizard_game.tscn")
const WizardHouseRulesScript = preload("res://games/wizard/wizard_house_rules.gd")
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
var _tunnel_mgr: RefCounted
var _deck_svc: RefCounted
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
var _audio_controls: RefCounted = null
var _awaiting_rebind_action: String = ""
var active_ui_style: String = "warm_slate"
var _rules_dialog: Control = null
var _wizard_mode: bool = true
var _wizard_where: String = "local"
var _active_settings_subtab: String = "design"
var _active_match_setup_subtab: String = "general"
var _online_tunnel_expanded: bool = false
var _tunnel_protocol_row: HBoxContainer = null
var _tunnel_protocol_label: Label = null
var _tunnel_protocol_option: OptionButton = null
var _tunnel_uni_hint_label: Label = null
var _hero_game_id: String = "uno"
var _wizard_rules_panel: PanelContainer = null
var _wizard_modes_card: PanelContainer = null
var _wizard_rules_card: PanelContainer = null
var _wizard_modes_header: Label = null
var _wizard_rules_header: Label = null
var _wizard_round_mode_label: Label = null
var _wizard_deck_skin_label: Label = null
var _wizard_deck_skin_opt: OptionButton = null
var _wizard_deck_hint_label: Label = null
var _wizard_rule_checks: Dictionary = {}
var _wizard_rule_keys: Dictionary = {}
var _wizard_round_mode_opt: OptionButton = null
var _wizard_custom_rounds_spin: SpinBox = null
var _wizard_conflict_banner: PanelContainer = null
var _wizard_conflict_label: Label = null

const _CS_BASE := "HubShell/WorkspaceVBox/ContentMargin/ContentStack"

@onready var hub_shell: HBoxContainer = $HubShell
@onready var active_match_host: Control = $ActiveMatchHost
@onready var sidebar_panel: PanelContainer = $HubShell/SidebarPanel
@onready var content_margin: MarginContainer = $HubShell/WorkspaceVBox/ContentMargin
@onready var content_stack: Control = $HubShell/WorkspaceVBox/ContentMargin/ContentStack
@onready var topbar_panel: PanelContainer = $HubShell/WorkspaceVBox/TopBarPanel
@onready var topbar_title: Label = $HubShell/WorkspaceVBox/TopBarPanel/TopBar/TitleCol/TopBarTitle
@onready var topbar_sub: Label = $HubShell/WorkspaceVBox/TopBarPanel/TopBar/TitleCol/TopBarSub
@onready var topbar_actions: HBoxContainer = $HubShell/WorkspaceVBox/TopBarPanel/TopBar/TopBarActions
@onready var open_join_modal_btn: Button = $HubShell/WorkspaceVBox/TopBarPanel/TopBar/TopBarActions/OpenJoinModalBtn
@onready var open_mod_modal_btn: Button = $HubShell/WorkspaceVBox/TopBarPanel/TopBar/TopBarActions/OpenModModalBtn
@onready var version_badge: Label = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/BrandRow/BrandTextCol/VersionBadge
@onready var sidebar_player_name: Label = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/SidebarFooter/UserChip/UserChipRow/UserTextCol/SidebarPlayerName
@onready var sidebar_avatar_lbl: Label = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/SidebarFooter/UserChip/UserChipRow/AvatarBadge/AvatarLbl

@onready var play_tab_btn: Button = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/NavList/PlayTabBtn
@onready var friends_tab_btn: Button = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/NavList/FriendsTabBtn
@onready var packs_tab_btn: Button = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/NavList/PacksTabBtn
@onready var profile_tab_btn: Button = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/NavList/ProfileTabBtn
@onready var stats_tab_btn: Button = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/NavList/StatsTabBtn
@onready var settings_tab_btn: Button = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/NavList/SettingsTabBtn
@onready var updater_tab_btn: Button = $HubShell/SidebarPanel/SidebarMargin/SidebarVBox/NavList/UpdaterTabBtn

@onready var play_tab: Control = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab
@onready var friends_tab: Control = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab
@onready var pack_editor_tab: Control = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PackEditorTab
@onready var profile_tab: Control = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/ProfileTab
@onready var stats_tab: Control = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/StatsTab
@onready var settings_tab: Control = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab
@onready var updater_tab: Control = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/UpdaterTab

# Step 1: Game Selector Gallery + Modals
@onready var game_selector_view: VBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView
@onready var game_search_edit: LineEdit = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/MoreHeaderRow/GameSearchEdit
@onready var games_grid: GridContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/GamesGrid
@onready var alle_ablegen_card: PanelContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/AlleAblegenCard
@onready var select_uno_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/AlleAblegenCard/CardBox/ActionRow/SelectUnoBtn
@onready var uno_rules_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/AlleAblegenCard/CardBox/ActionRow/UnoRulesBtn
@onready var quick_connect_card: PanelContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/QuickConnectCard
@onready var quick_join_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/QuickConnectCard/QuickBox/QuickJoinBtn

@onready var join_game_modal: Control = $JoinGameModal
@onready var join_address_edit: LineEdit = $JoinGameModal/Center/Card/VBox/JoinAddressRow/JoinAddressEdit
@onready var lan_rooms_list: ItemList = $JoinGameModal/Center/Card/VBox/LanRoomsList
@onready var join_status_label: Label = $JoinGameModal/Center/Card/VBox/JoinStatusLabel
@onready var online_help_btn: Button = $JoinGameModal/Center/Card/VBox/HeaderRow/OnlineHelpBtn
@onready var external_module_modal: Control = $ExternalModuleModal
@onready var pck_path_edit: LineEdit = $ExternalModuleModal/Center/Card/VBox/ExternalRow/PckPathEdit
@onready var ext_status_label: Label = $ExternalModuleModal/Center/Card/VBox/ExternalStatusLabel
@onready var mod_help_btn: Button = $ExternalModuleModal/Center/Card/VBox/HeaderRow/ModHelpBtn
@onready var mod_help_overlay: PanelContainer = $ModHelpOverlay
@onready var mod_help_label: Label = $ModHelpOverlay/HelpBox/HelpScroll/ModHelpLabel

# Step 2: Match Setup (Rules & Lobby ONLY)
@onready var match_setup_view: VBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView
@onready var back_to_games_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/SetupTopBar/BarRow/BackToGamesBtn
@onready var open_settings_shortcut_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/SetupTopBar/BarRow/OpenSettingsShortcutBtn
@onready var match_rules_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/SetupTopBar/BarRow/MatchRulesBtn
@onready var wizard_mode_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/SetupTopBar/BarRow/WizardModeBtn
@onready var manual_mode_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/SetupTopBar/BarRow/ManualModeBtn
@onready var setup_tab_general_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupSubtabsRow/SetupTabGeneralBtn
@onready var setup_tab_rules_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupSubtabsRow/SetupTabRulesBtn
@onready var wizard_box: VBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox
@onready var where_local_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardWhereRow/WhereLocalBtn
@onready var where_lan_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardWhereRow/WhereLanBtn
@onready var where_online_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardWhereRow/WhereOnlineBtn
@onready var pro_help_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/ProHelpBtn
@onready var pro_help_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/ProHelpLabel
@onready var manual_row_box: BoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ManualRow
@onready var mode_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ManualRow/ModeOption
@onready var player_count_spin: SpinBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ManualRow/PlayerCountSpin
@onready var unlimited_lan_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ManualRow/UnlimitedLanCheck
@onready var deck_row_box: HBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/DeckRow
@onready var deck_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/DeckRow/DeckOption
@onready var roster_config_box: VBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox
@onready var human_count_spin: SpinBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/RosterGrid/HumanCountSpin
@onready var bot_count_spin: SpinBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/RosterGrid/BotCountSpin
@onready var bot_difficulty_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/RosterGrid/BotDifficultyOption
@onready var human_names_grid: GridContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/HumanNamesGrid
@onready var active_rules_summary_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ActiveRulesSummaryBtn
@onready var modes_rules_split_box: BoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit
@onready var no_mercy_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/ModesCard/ExpansionsGrid/NoMercyCheck
@onready var flip_mode_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/ModesCard/ExpansionsGrid/FlipModeCheck
@onready var include_custom_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/ModesCard/ExpansionsGrid/IncludeCustomCheck
@onready var mercy_limit_spin: SpinBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/ModesCard/ExpansionsGrid/MercyLimitRow/MercyLimitSpin
@onready var stack_d2_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/RulesCard/RulesGrid/StackD2Check
@onready var stack_d4_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/RulesCard/RulesGrid/StackD4Check
@onready var jump_in_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/RulesCard/RulesGrid/JumpInCheck
@onready var seven_zero_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/RulesCard/RulesGrid/SevenZeroCheck
@onready var draw_match_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/RulesCard/RulesGrid/DrawMatchCheck
@onready var play_to_end_check: CheckBox = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/RulesCard/RulesGrid/PlayToEndCheck
@onready var launch_uno_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/LaunchUnoBtn

@onready var preview_viewport: SubViewport = $LoungeViewportContainer/PreviewViewport
@onready var host_lan_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/HostControlsRow/HostLanBtn
@onready var lan_ip_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/HostControlsRow/LanIpOption
@onready var room_pin_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/RoomPinLabel
@onready var join_url_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/JoinUrlRow/JoinUrlLabel
@onready var copy_join_url_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/JoinUrlRow/CopyJoinUrlBtn
@onready var table_url_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/TableUrlLabel
@onready var stun_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/StunLabel
@onready var online_tunnel_toggle_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/OnlineTunnelToggleBtn
@onready var tunnel_row: HBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/TunnelRow
@onready var tunnel_toggle_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/TunnelRow/TunnelToggleBtn
@onready var tunnel_download_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/TunnelRow/TunnelDownloadBtn
@onready var tunnel_url_edit: LineEdit = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/TunnelUrlEdit
@onready var tunnel_status_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/TunnelStatusLabel
@onready var qr_backplate: PanelContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/QrCenter/QrBackplate
@onready var qr_texture_rect: TextureRect = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/QrCenter/QrBackplate/QRTextureRect
@onready var lobby_roster_panel: PanelContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/LobbyRosterPanel
@onready var lobby_roster_title: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/LobbyRosterPanel/LobbyRosterBox/LobbyRosterTitle
@onready var host_role_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/LobbyRosterPanel/LobbyRosterBox/HostRoleOption
@onready var lobby_clients_list: VBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/LobbyRosterPanel/LobbyRosterBox/LobbyClientsScroll/LobbyClientsList

# Settings Tab (4 Subtabs: Design & 3D, Audio, Controls, Network & Updates)
@onready var settings_subtabs_bar: HBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsSubtabs
@onready var ui_style_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/ThemeCardsPanel/ThemeVBox/ThemeHdrRow/UiStyleOption
@onready var language_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/OptionsGrid/LangCol/LanguageOption
@onready var view_mode_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/OptionsGrid/ViewCol/ViewModeOption
@onready var skin_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/OptionsGrid/SkinCol/SkinOption
@onready var theme_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/OptionsGrid/ThemeCol/ThemeOption
@onready var location_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/OptionsGrid/LocationCol/LocationOption
@onready var jukebox_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabAudio/AudioScroll/AudioVBox/JukeboxOption
@onready var master_slider: HSlider = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabAudio/AudioScroll/AudioVBox/AudioSlidersGrid/MasterSlider
@onready var music_slider: HSlider = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabAudio/AudioScroll/AudioVBox/AudioSlidersGrid/MusicSlider
@onready var sfx_slider: HSlider = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabAudio/AudioScroll/AudioVBox/AudioSlidersGrid/SfxSlider
@onready var anim_slider: HSlider = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabAudio/AudioScroll/AudioVBox/AudioSlidersGrid/AnimSlider
@onready var swipe_throw_check: CheckButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabControls/ControlsVBox/SwipeThrowCheck
@onready var keybinds_box: VBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabControls/ControlsVBox/KeybindsScroll/KeybindsBox
@onready var quality_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/OptionsGrid/QualityCol/QualityOption
@onready var bot_speed_option: OptionButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/OptionsGrid/SpeedCol/BotSpeedOption
@onready var colorblind_check: CheckButton = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/ColorblindCheck
@onready var turn_url_edit: LineEdit = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabNetwork/NetCard/NetVBox/TurnProBox/TurnUrlEdit
@onready var turn_user_edit: LineEdit = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabNetwork/NetCard/NetVBox/TurnProBox/TurnCredsRow/TurnUserEdit
@onready var turn_pass_edit: LineEdit = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabNetwork/NetCard/NetVBox/TurnProBox/TurnCredsRow/TurnPassEdit
@onready var settings_transfer_edit: LineEdit = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabNetwork/UpdatesCard/UpdatesVBox/SettingsTransferEdit
@onready var settings_status_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/SettingsFooterRow/SettingsStatusLabel
@onready var settings_preview_viewport: SubViewport = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignRightPanel/PreviewVBox/SettingsPreviewContainer/SettingsPreviewViewport
@onready var preview_theme_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignRightPanel/PreviewVBox/PreviewSwitchersRow/PreviewThemeBtn
@onready var preview_loc_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignRightPanel/PreviewVBox/PreviewSwitchersRow/PreviewLocBtn

@onready var my_uuid_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/FriendQrRow/InfoCol/MyUuidLabel
@onready var copy_friend_code_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/FriendQrRow/InfoCol/CopyFriendCodeBtn
@onready var my_friend_qr_rect: TextureRect = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/FriendQrRow/FriendQrBack/MyFriendQrRect
@onready var my_friend_payload_edit: LineEdit = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/FriendQrRow/InfoCol/MyFriendPayloadEdit
@onready var add_friend_payload_edit: LineEdit = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/AddFriendRow/AddFriendPayloadEdit
@onready var paste_friend_code_btn: Button = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/AddFriendRow/PasteFriendCodeBtn
@onready var friends_list_box: VBoxContainer = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns/FriendsListCard/ListVBox/FriendsScroll/FriendsListBox
@onready var friends_status_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/FriendsStatusLabel

@onready var updater_status_label: Label = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/UpdaterTab/UpdaterBox/UpdaterStatusLabel
@onready var releases_list: ItemList = $HubShell/WorkspaceVBox/ContentMargin/ContentStack/UpdaterTab/UpdaterBox/ReleasesList
@onready var github_http_req: HTTPRequest = $GitHubReleasesRequest

var _tabs_map: Dictionary = {}
var _tab_buttons_map: Dictionary = {}
var turn_time_limit_option: OptionButton = null

func _ready() -> void:
	_profile_svc = ProfileServiceScript.new()
	var init_prof: Dictionary = _profile_svc.load_profile()
	active_ui_style = UIThemeScript.normalize_style_id(str(init_prof.get("ui_style", "warm_slate")))
	theme = UIThemeScript.create_theme(active_ui_style)

	_rules_dialog = RulesBookDialogScript.new()
	add_child(_rules_dialog)
	_wire_mockup_signals()
	select_settings_subtab("design")
	if copy_join_url_btn != null:
		copy_join_url_btn.disabled = true

	_http_host = HttpHostScript.new()
	_ws_host = WsHostScript.new()
	_http_host.set_ws_host(_ws_host)
	_lan_discovery = LanDiscoveryScript.new()
	_handshake = VersionHandshakeScript.new()
	_webrtc = WebRtcManagerScript.new()
	_tunnel_mgr = TunnelManagerScript.new()
	_deck_svc = DeckServiceScript.new()
	_friends_svc = FriendsServiceScript.new()
	_updater = ReleaseUpdaterScript.new()
	_ext_loader = ExternalLoaderScript.new()
	_registry = CartridgeRegistryScript.new()
	_registry.auto_register_builtin_cartridges()
	_keybind_svc = KeybindServiceScript.new()
	_audio_controls = AudioControlsScript.new()
	_menu_sfx = SoundEffectsPlayerScript.new()
	add_child(_menu_sfx)
	if _tunnel_mgr != null:
		if _tunnel_mgr.has_signal("tunnel_ready"):
			_tunnel_mgr.tunnel_ready.connect(_on_tunnel_ready)
		if _tunnel_mgr.has_signal("tunnel_stopped"):
			_tunnel_mgr.tunnel_stopped.connect(_on_tunnel_stopped)
		if _tunnel_mgr.has_signal("tunnel_error"):
			_tunnel_mgr.tunnel_error.connect(_on_tunnel_error)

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
		"stats": profile_tab,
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
	select_match_setup_subtab("general")
	_set_setup_wizard_mode(true)
	_ensure_tunnel_protocol_controls()
	_set_online_tunnel_expanded(false)
	_update_active_rules_summary()
	_refresh_lobby_roster_ui()
	_refresh_friends_ui()
	_update_3d_preview()
	_update_jukebox_music()
	show_game_selector()
	select_tab("play")
	resized.connect(apply_responsive_layout)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		DisplayServer.window_set_min_size(Vector2i(860, 560))
		_start_lan_discovery_listener()
	apply_responsive_layout()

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
		if _tunnel_mgr != null and _tunnel_mgr.is_running():
			_tunnel_mgr.poll()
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

func _wire_mockup_signals() -> void:
	# Sidebar Nav
	if play_tab_btn != null:
		play_tab_btn.pressed.connect(func(): select_tab("play"))
	if friends_tab_btn != null:
		friends_tab_btn.pressed.connect(func(): select_tab("friends"))
	if packs_tab_btn != null:
		packs_tab_btn.pressed.connect(func(): select_tab("pack_editor"))
	if profile_tab_btn != null:
		profile_tab_btn.pressed.connect(func(): select_tab("profile"))
	if stats_tab_btn != null:
		stats_tab_btn.pressed.connect(func(): select_tab("stats"))
	if settings_tab_btn != null:
		settings_tab_btn.pressed.connect(func(): select_tab("settings"))
	if updater_tab_btn != null:
		updater_tab_btn.pressed.connect(func(): select_tab("updater"))

	# Settings Theme Option Cards
	var card_map := {
		"CardWarmSlate": "warm_slate",
		"CardDaylight": "daylight",
		"CardMidnight": "midnight",
		"CardEmeraldFelt": "emerald_felt"
	}
	var cards_grid := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/ThemeCardsPanel/ThemeVBox/ThemeCardsGrid")
	if cards_grid != null:
		for cname in card_map.keys():
			var cb := cards_grid.get_node_or_null(cname)
			if cb is Button:
				var sid: String = card_map[cname]
				cb.pressed.connect(func(): set_ui_style(sid, true))

	# TopBar & Quick-Connect Modals
	if open_join_modal_btn != null:
		open_join_modal_btn.pressed.connect(open_join_modal)
	if quick_join_btn != null:
		quick_join_btn.pressed.connect(open_join_modal)
	if open_mod_modal_btn != null:
		open_mod_modal_btn.pressed.connect(open_external_module_modal)
	_connect_btn("JoinGameModal/Center/Card/VBox/HeaderRow/CloseJoinBtn", close_modals)
	_connect_btn("ExternalModuleModal/Center/Card/VBox/HeaderRow/CloseModBtn", close_modals)
	_connect_btn("JoinGameModal/Center/Card/VBox/HeaderRow/OnlineHelpBtn", _on_toggle_online_help_pressed)
	_connect_btn("JoinGameModal/Center/Card/VBox/JoinAddressRow/JoinDirectBtn", _on_join_direct_pressed)
	_connect_btn("JoinGameModal/Center/Card/VBox/LanJoinBtns/JoinLanRoomBtn", _on_join_selected_lan_room_pressed)
	_connect_btn("JoinGameModal/Center/Card/VBox/LanJoinBtns/RefreshLanBtn", _on_refresh_lan_rooms_pressed)
	_connect_btn("ExternalModuleModal/Center/Card/VBox/ExternalRow/LoadPckBtn", _on_load_external_pck_pressed)
	_connect_btn("ExternalModuleModal/Center/Card/VBox/HeaderRow/ModHelpBtn", _on_toggle_mod_help_pressed)
	_connect_btn("ModHelpOverlay/HelpBox/CloseModHelpBtn", _on_toggle_mod_help_pressed)

	# Gallery & Match Setup
	if game_search_edit != null:
		game_search_edit.text_changed.connect(_on_game_search_changed)
	if select_uno_btn != null:
		select_uno_btn.pressed.connect(func(): select_game(get_hero_game_id()))
	if uno_rules_btn != null:
		uno_rules_btn.pressed.connect(func(): open_game_rules(get_hero_game_id()))
	_connect_btn(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/GamesGrid/AlleAblegenCard/CardBox/BtnRow/GridSelectUnoBtn", func(): select_game("uno"))
	_connect_btn(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/GamesGrid/AlleAblegenCard/CardBox/BtnRow/GridUnoRulesBtn", func(): open_game_rules("uno"))
	_setup_wizard_gallery_card()
	if match_rules_btn != null:
		match_rules_btn.pressed.connect(open_selected_game_rules)
	if wizard_mode_btn != null:
		wizard_mode_btn.pressed.connect(func(): _set_setup_wizard_mode(true))
	if manual_mode_btn != null:
		manual_mode_btn.pressed.connect(func(): _set_setup_wizard_mode(false))
	if setup_tab_general_btn != null:
		setup_tab_general_btn.pressed.connect(func(): select_match_setup_subtab("general"))
	if setup_tab_rules_btn != null:
		setup_tab_rules_btn.pressed.connect(func(): select_match_setup_subtab("rules"))
	if active_rules_summary_btn != null:
		active_rules_summary_btn.pressed.connect(func(): select_match_setup_subtab("rules"))
	if online_tunnel_toggle_btn != null:
		online_tunnel_toggle_btn.pressed.connect(func(): _set_online_tunnel_expanded(not _online_tunnel_expanded))
	if host_role_option != null:
		host_role_option.item_selected.connect(func(_idx: int): _refresh_lobby_roster_ui())
	if where_local_btn != null:
		where_local_btn.pressed.connect(func(): _select_wizard_where("local"))
	if where_lan_btn != null:
		where_lan_btn.pressed.connect(func(): _select_wizard_where("lan"))
	if where_online_btn != null:
		where_online_btn.pressed.connect(func(): _select_wizard_where("online"))
	if pro_help_btn != null:
		pro_help_btn.pressed.connect(_on_toggle_pro_help_pressed)
	_connect_btn(_CS_BASE + "/PlayTab/MatchSetupView/SetupTopBar/BarRow/BackToGamesBtn", show_game_selector)
	_connect_btn(_CS_BASE + "/PlayTab/MatchSetupView/SetupTopBar/BarRow/OpenSettingsShortcutBtn", func(): select_tab("settings"))
	if mode_option != null:
		mode_option.item_selected.connect(_on_mode_option_selected)
	if player_count_spin != null:
		player_count_spin.value_changed.connect(_on_player_count_spin_changed)
	if human_count_spin != null:
		human_count_spin.value_changed.connect(_on_roster_counts_changed)
	if bot_count_spin != null:
		bot_count_spin.value_changed.connect(_on_roster_counts_changed)
	if no_mercy_check != null:
		no_mercy_check.toggled.connect(_on_no_mercy_toggled)
	for rule_chk in [no_mercy_check, flip_mode_check, include_custom_check, stack_d2_check, stack_d4_check, jump_in_check, seven_zero_check, draw_match_check, play_to_end_check]:
		if rule_chk != null:
			rule_chk.toggled.connect(func(_v: bool): _update_active_rules_summary())
	if launch_uno_btn != null:
		launch_uno_btn.pressed.connect(func(): start_uno_match())
	if host_lan_btn != null:
		host_lan_btn.pressed.connect(_on_host_lan_btn_pressed)
	if lan_ip_option != null:
		lan_ip_option.item_selected.connect(_on_lan_ip_selected)
	if copy_join_url_btn != null:
		copy_join_url_btn.pressed.connect(_on_copy_join_url_pressed)
	if tunnel_toggle_btn != null:
		tunnel_toggle_btn.pressed.connect(_on_tunnel_toggle_pressed)
	if tunnel_download_btn != null:
		tunnel_download_btn.pressed.connect(func(): OS.shell_open(TunnelManagerScript.CLOUDFLARED_DOWNLOAD_URL))
	if tunnel_url_edit != null:
		tunnel_url_edit.text_changed.connect(apply_manual_tunnel_url)

	# Settings 4 Subtabs & Controls
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsSubtabs/SubtabDesignBtn", func(): select_settings_subtab("design"))
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsSubtabs/SubtabAudioBtn", func(): select_settings_subtab("audio"))
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsSubtabs/SubtabControlsBtn", func(): select_settings_subtab("controls"))
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsSubtabs/SubtabNetworkBtn", func(): select_settings_subtab("network"))
	if ui_style_option != null:
		ui_style_option.item_selected.connect(_on_ui_style_selected)
	if language_option != null:
		language_option.item_selected.connect(_on_language_option_selected)
	if skin_option != null:
		skin_option.item_selected.connect(_on_preview_setting_changed)
	if theme_option != null:
		theme_option.item_selected.connect(_on_preview_setting_changed)
	if location_option != null:
		location_option.item_selected.connect(_on_preview_setting_changed)
	if jukebox_option != null:
		jukebox_option.item_selected.connect(_on_jukebox_option_selected)
	if quality_option != null:
		quality_option.item_selected.connect(_on_preview_setting_changed)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabControls/ControlsVBox/ControlsHeader/KeybindsResetBtn", _on_reset_keybinds_pressed)
	if swipe_throw_check != null:
		swipe_throw_check.toggled.connect(func(_on: bool): save_settings())
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabAudio/AudioScroll/AudioVBox/SaveAudioBtn", save_settings)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/SettingsFooterRow/SaveVisualSettingsBtn", save_settings)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignRightPanel/PreviewVBox/PreviewSwitchersRow/PrevThemeBtn", preview_prev_theme)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignRightPanel/PreviewVBox/PreviewSwitchersRow/PreviewThemeBtn", preview_next_theme)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignRightPanel/PreviewVBox/PreviewSwitchersRow/PrevLocBtn", preview_prev_location)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignRightPanel/PreviewVBox/PreviewSwitchersRow/PreviewLocBtn", preview_next_location)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork/NetCard/NetVBox/ProTurnToggleBtn", _on_toggle_pro_turn_box)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork/NetCard/NetVBox/TurnProBox/SaveNetBtn", save_settings)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork/UpdatesCard/UpdatesVBox/UpdatesBtnRow/OpenUpdaterBtn", func(): select_tab("updater"))
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork/UpdatesCard/UpdatesVBox/UpdatesBtnRow/ExportSettingsBtn", _on_export_settings_btn_pressed)
	_connect_btn(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork/UpdatesCard/UpdatesVBox/UpdatesBtnRow/ImportSettingsBtn", _on_import_settings_btn_pressed)

	# Friends & Updater
	if copy_friend_code_btn != null:
		copy_friend_code_btn.pressed.connect(_on_copy_friend_code_pressed)
	if paste_friend_code_btn != null:
		paste_friend_code_btn.pressed.connect(_on_paste_friend_code_pressed)
	_connect_btn(_CS_BASE + "/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/AddFriendRow/AddFriendBtn", _on_add_friend_pressed)
	_connect_btn(_CS_BASE + "/UpdaterTab/UpdaterBox/UpdaterHeaderRow/UpdaterBackBtn", func(): select_tab("settings"))
	_connect_btn(_CS_BASE + "/UpdaterTab/UpdaterBox/CheckUpdatesBtn", _on_check_updates_pressed)

func _connect_btn(rel_path: String, cb: Callable) -> void:
	var n := get_node_or_null(rel_path)
	if n is Button:
		n.pressed.connect(cb)

func _on_toggle_pro_turn_box() -> void:
	var box := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork/NetCard/NetVBox/TurnProBox")
	if box != null:
		box.visible = not box.visible

func open_join_modal() -> void:
	close_modals()
	if join_game_modal != null:
		join_game_modal.visible = true
	_on_refresh_lan_rooms_pressed()

func open_external_module_modal() -> void:
	close_modals()
	if external_module_modal != null:
		external_module_modal.visible = true

func close_modals() -> void:
	if join_game_modal != null:
		join_game_modal.visible = false
	if external_module_modal != null:
		external_module_modal.visible = false
	if mod_help_overlay != null:
		mod_help_overlay.visible = false

func select_settings_subtab(sub_id: String) -> bool:
	var map := {
		"design": { "panel": _CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign", "btn": _CS_BASE + "/SettingsTab/SettingsSubtabs/SubtabDesignBtn" },
		"audio": { "panel": _CS_BASE + "/SettingsTab/SettingsPanels/SubtabAudio", "btn": _CS_BASE + "/SettingsTab/SettingsSubtabs/SubtabAudioBtn" },
		"controls": { "panel": _CS_BASE + "/SettingsTab/SettingsPanels/SubtabControls", "btn": _CS_BASE + "/SettingsTab/SettingsSubtabs/SubtabControlsBtn" },
		"network": { "panel": _CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork", "btn": _CS_BASE + "/SettingsTab/SettingsSubtabs/SubtabNetworkBtn" }
	}
	var key := sub_id.to_lower().strip_edges()
	if not map.has(key):
		return false
	_active_settings_subtab = key
	for k in map.keys():
		var p := get_node_or_null(map[k]["panel"])
		var b := get_node_or_null(map[k]["btn"])
		if p != null:
			p.visible = (k == key)
		if b is Button:
			if k == key:
				UIThemeScript.apply_primary_button(b, active_ui_style)
			else:
				UIThemeScript.apply_secondary_button(b, active_ui_style)
	return true

func is_game_selected() -> bool:
	return not _selected_game_id.is_empty()

func select_game(game_id: String) -> bool:
	var gid = game_id.to_lower().strip_edges()
	if gid.is_empty():
		return false
	_selected_game_id = gid
	if gid != "base_cartridge":
		_hero_game_id = gid
		if _profile_svc != null:
			_profile_svc.update_profile({ "last_selected_game": gid })
		refresh_hero_card()
	_refresh_deck_option()
	_sync_setup_ui_for_selected_game()
	if game_selector_view != null:
		game_selector_view.visible = false
	if match_setup_view != null:
		match_setup_view.visible = true
	if match_rules_btn != null:
		match_rules_btn.visible = not _get_rules_book_for_game(_selected_game_id).is_empty()
	select_match_setup_subtab("general")
	_update_active_rules_summary()
	_refresh_lobby_roster_ui()
	select_tab("play")
	apply_responsive_layout()
	return true

func get_hero_game_id() -> String:
	if _hero_game_id.is_empty() or _hero_game_id == "base_cartridge":
		if _profile_svc != null:
			_hero_game_id = str(_profile_svc.get_profile().get("last_selected_game", "uno")).to_lower().strip_edges()
		if _hero_game_id.is_empty() or _hero_game_id == "base_cartridge":
			_hero_game_id = "uno"
	return _hero_game_id

func refresh_hero_card() -> void:
	var gid := get_hero_game_id()
	if alle_ablegen_card == null:
		return
	var badge_lbl := alle_ablegen_card.get_node_or_null("CardBox/BadgeRow/BadgePill/Badge") as Label
	var title_lbl := alle_ablegen_card.get_node_or_null("CardBox/FeaturedBody/FeaturedLeft/Title") as Label
	var desc_lbl := alle_ablegen_card.get_node_or_null("CardBox/FeaturedBody/FeaturedLeft/Desc") as Label
	if gid == "uno":
		if badge_lbl != null:
			badge_lbl.text = I18nServiceScript.t("gallery.ready_badge")
		if title_lbl != null:
			title_lbl.text = I18nServiceScript.t("gallery.alle_ablegen_title")
		if desc_lbl != null:
			desc_lbl.text = I18nServiceScript.t("gallery.alle_ablegen_desc")
		if select_uno_btn != null:
			select_uno_btn.text = I18nServiceScript.t("gallery.select_btn")
	else:
		var disp := gid.capitalize()
		var min_p := 2
		var max_p := 8
		if _registry != null and _registry.has_method("get_available_cartridges"):
			for info in _registry.get_available_cartridges():
				if info is Dictionary and str(info.get("game_id", "")).to_lower() == gid:
					disp = str(info.get("display_name", disp))
					min_p = int(info.get("min_players", 2))
					max_p = int(info.get("max_players", 8))
					break
		if badge_lbl != null:
			badge_lbl.text = "● ZULETZT GEWÄHLT • %d–%d SPIELER" % [min_p, max_p]
		if title_lbl != null:
			title_lbl.text = "📦 %s" % disp
		if desc_lbl != null:
			desc_lbl.text = "Zuletzt ausgewähltes Modul (%s). Sofort startbereit für Solo, LAN & Web-Lite." % gid
		if select_uno_btn != null:
			select_uno_btn.text = "▶ %s auswählen" % disp
	if uno_rules_btn != null:
		uno_rules_btn.visible = not _get_rules_book_for_game(gid).is_empty()

func _refresh_deck_option() -> void:
	if deck_option == null:
		return
	var prev_id := _get_selected_meta(deck_option, "__standard__")
	deck_option.clear()
	deck_option.add_item("Standard-Deck (nach Regeln)", 0)
	deck_option.set_item_metadata(0, "__standard__")
	if _deck_svc != null:
		var gid := _selected_game_id if not _selected_game_id.is_empty() else get_hero_game_id()
		var decks: Array[Dictionary] = _deck_svc.list_decks(gid)
		for i in range(decks.size()):
			var d: Dictionary = decks[i]
			var did := str(d.get("id", ""))
			var cnt := 0
			for item in d.get("cards", []):
				if item is Dictionary:
					cnt += int(item.get("count", 0))
			var idx := i + 1
			deck_option.add_item("%s (%d Karten)" % [str(d.get("name", did)), cnt], idx)
			deck_option.set_item_metadata(idx, did)
	_select_option_by_meta(deck_option, prev_id)

func show_game_selector() -> void:
	_selected_game_id = ""
	if game_selector_view != null:
		game_selector_view.visible = true
	if match_setup_view != null:
		match_setup_view.visible = false
	_update_topbar_context()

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
		scrim.color = pal["bg"]
	for sub in [pack_editor_tab, profile_tab, stats_tab]:
		if sub != null and sub.has_method("apply_ui_style"):
			sub.apply_ui_style(active_ui_style)
	if _rules_dialog != null:
		_rules_dialog.theme = new_theme
	_select_option_by_meta(ui_style_option, active_ui_style)
	_apply_mockup_styles()
	select_tab(_active_tab_id)
	select_settings_subtab(_active_settings_subtab)
	if persist and _profile_svc != null:
		_profile_svc.update_profile({"ui_style": active_ui_style})
	return active_ui_style

func _apply_mockup_styles() -> void:
	var pal := UIThemeScript.get_palette(active_ui_style)
	if sidebar_panel != null:
		sidebar_panel.add_theme_stylebox_override("panel", UIThemeScript.make_sidebar_panel(active_ui_style))
	if topbar_panel != null:
		topbar_panel.add_theme_stylebox_override("panel", UIThemeScript.make_topbar_panel(active_ui_style))
	if topbar_sub != null:
		topbar_sub.add_theme_color_override("font_color", pal["text_secondary"])

	# Brand Mark & Footer Boxes
	var brand_mark := get_node_or_null("HubShell/SidebarPanel/SidebarMargin/SidebarVBox/BrandRow/BrandMarkPanel")
	if brand_mark is PanelContainer:
		brand_mark.add_theme_stylebox_override("panel", UIThemeScript.make_pill_button(pal["accent"], Color.TRANSPARENT, 12, 0, 0))
	var brand_lbl := get_node_or_null("HubShell/SidebarPanel/SidebarMargin/SidebarVBox/BrandRow/BrandMarkPanel/BrandMarkLbl")
	if brand_lbl is Label:
		brand_lbl.add_theme_color_override("font_color", pal["accent_ink"])
	if version_badge != null:
		version_badge.add_theme_color_override("font_color", pal["text_muted"])

	var user_chip := get_node_or_null("HubShell/SidebarPanel/SidebarMargin/SidebarVBox/SidebarFooter/UserChip")
	if user_chip is PanelContainer:
		user_chip.add_theme_stylebox_override("panel", UIThemeScript.make_card_panel(active_ui_style, false, 12))
	var avatar_badge := get_node_or_null("HubShell/SidebarPanel/SidebarMargin/SidebarVBox/SidebarFooter/UserChip/UserChipRow/AvatarBadge")
	if avatar_badge is PanelContainer:
		avatar_badge.add_theme_stylebox_override("panel", UIThemeScript.make_badge_pill(pal["accent_soft"], Color.TRANSPARENT))

	# Theme Option Cards in Settings
	var card_map := {
		"CardWarmSlate": "warm_slate",
		"CardDaylight": "daylight",
		"CardMidnight": "midnight",
		"CardEmeraldFelt": "emerald_felt"
	}
	var cards_grid := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/ThemeCardsPanel/ThemeVBox/ThemeCardsGrid")
	if cards_grid != null:
		for cname in card_map.keys():
			var cb := cards_grid.get_node_or_null(cname)
			if cb is Button:
				var is_sel: bool = (card_map[cname] == active_ui_style)
				var cs := UIThemeScript.make_soft_panel(active_ui_style, is_sel, 12)
				cb.add_theme_stylebox_override("normal", cs)
				cb.add_theme_stylebox_override("hover", UIThemeScript.make_soft_panel(active_ui_style, true, 12))
				cb.add_theme_color_override("font_color", pal["text_primary"])

	# Hero Homescreen Cards & MiniCardFan
	if alle_ablegen_card != null:
		alle_ablegen_card.add_theme_stylebox_override("panel", UIThemeScript.make_card_panel(active_ui_style, true, 20))
	if quick_connect_card != null:
		quick_connect_card.add_theme_stylebox_override("panel", UIThemeScript.make_card_panel(active_ui_style, false, 20))
	var badge_pill := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/AlleAblegenCard/CardBox/BadgeRow/BadgePill")
	if badge_pill is PanelContainer:
		badge_pill.add_theme_stylebox_override("panel", UIThemeScript.make_badge_pill(pal["good_soft"], Color.TRANSPARENT))
	var badge_lbl := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/AlleAblegenCard/CardBox/BadgeRow/BadgePill/Badge")
	if badge_lbl is Label:
		badge_lbl.add_theme_color_override("font_color", pal["good"])
	var q_pill := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/QuickConnectCard/QuickBox/QuickBadgePill")
	if q_pill is PanelContainer:
		q_pill.add_theme_stylebox_override("panel", UIThemeScript.make_badge_pill(pal["accent_soft"], Color.TRANSPARENT))
	var q_lbl := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/QuickConnectCard/QuickBox/QuickBadgePill/Lbl")
	if q_lbl is Label:
		q_lbl.add_theme_color_override("font_color", pal["accent"])

	for chip_idx in range(1, 5):
		var cp := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/AlleAblegenCard/CardBox/FeaturedBody/FeaturedLeft/ChipsRow/Chip%d" % chip_idx)
		if cp is PanelContainer:
			cp.add_theme_stylebox_override("panel", UIThemeScript.make_chip_style(active_ui_style))
	for step_idx in range(1, 4):
		var sp := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/QuickConnectCard/QuickBox/Step%d" % step_idx)
		if sp is PanelContainer:
			sp.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(active_ui_style, false, 10))
		var num_lbl := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/QuickConnectCard/QuickBox/Step%d/Row/Num" % step_idx)
		if num_lbl is Label:
			num_lbl.add_theme_color_override("font_color", pal["accent"])

	var fan_styles := {
		"FanCard1": [Color("#2b6fd6"), Color(1, 1, 1, 0.9)],
		"FanCard2": [Color("#181b24"), Color("#f3c65f")],
		"FanCard3": [Color("#d63a3a"), Color(1, 1, 1, 0.9)]
	}
	for fname in fan_styles.keys():
		var fc := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow/AlleAblegenCard/CardBox/FeaturedBody/MiniCardFan/" + fname)
		if fc is PanelContainer:
			var fs: Array = fan_styles[fname]
			var sb := UIThemeScript.make_pill_button(fs[0], fs[1], 12, 8, 8)
			sb.set_border_width_all(2)
			sb.shadow_color = Color(0, 0, 0, 0.35)
			sb.shadow_size = 10
			fc.add_theme_stylebox_override("panel", sb)

	# Primary & Secondary Buttons
	UIThemeScript.apply_primary_button(select_uno_btn, active_ui_style)
	UIThemeScript.apply_secondary_button(uno_rules_btn, active_ui_style)
	UIThemeScript.apply_secondary_button(quick_join_btn, active_ui_style)
	UIThemeScript.apply_secondary_button(open_join_modal_btn, active_ui_style)
	UIThemeScript.apply_ghost_button(open_mod_modal_btn, active_ui_style)
	UIThemeScript.apply_primary_button(launch_uno_btn, active_ui_style)

	var save_vis := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/SettingsFooterRow/SaveVisualSettingsBtn")
	if save_vis is Button:
		UIThemeScript.apply_primary_button(save_vis, active_ui_style)

	# Soft panels in Match Setup
	for mp in [
		_CS_BASE + "/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/ModesCard",
		_CS_BASE + "/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/RulesCard",
		_CS_BASE + "/PlayTab/MatchSetupView/Columns/LobbyPanel/LobbyScroll/LobbyBox/LobbyRosterPanel"
	]:
		var node := get_node_or_null(mp)
		if node is PanelContainer:
			node.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(active_ui_style, false, 14))
	for w_card in [_wizard_modes_card, _wizard_rules_card]:
		if w_card != null:
			w_card.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(active_ui_style, false, 14))

	if qr_backplate != null:
		qr_backplate.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.98, 0.98, 0.99, 1.0), pal["border_strong"], 16, 10))
	var f_qr_back := get_node_or_null(_CS_BASE + "/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/FriendQrRow/FriendQrBack")
	if f_qr_back is PanelContainer:
		f_qr_back.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.98, 0.98, 0.99, 1.0), pal["border"], 12, 8))

	# Modals
	for modal_card_path in [
		"JoinGameModal/Center/Card",
		"ExternalModuleModal/Center/Card",
		"ModHelpOverlay"
	]:
		var mc := get_node_or_null(modal_card_path)
		if mc is PanelContainer:
			mc.add_theme_stylebox_override("panel", UIThemeScript.make_modal_panel(active_ui_style, 22))
	if _profile_svc != null:
		var sprof: Dictionary = _profile_svc.get_profile()
		if sidebar_player_name != null:
			sidebar_player_name.text = str(sprof.get("display_name", "Spieler"))
		if sidebar_avatar_lbl != null:
			var av_id := str(sprof.get("avatar_id", "avatar_default_01"))
			if profile_tab != null and profile_tab.has_method("get_avatar_emoji"):
				sidebar_avatar_lbl.text = profile_tab.get_avatar_emoji(av_id)

func _on_ui_style_selected(index: int) -> void:
	if ui_style_option == null or index < 0 or index >= ui_style_option.item_count:
		return
	var sid := str(ui_style_option.get_item_metadata(index))
	if not sid.is_empty():
		set_ui_style(sid, true)

func select_match_setup_subtab(sub_id: String) -> bool:
	var key := sub_id.to_lower().strip_edges()
	if not (key in ["general", "rules"]):
		return false
	_active_match_setup_subtab = key
	var show_general := (key == "general")
	if wizard_box != null:
		wizard_box.visible = show_general and _wizard_mode
	if manual_row_box != null:
		manual_row_box.visible = show_general and not _wizard_mode
	if deck_row_box != null:
		deck_row_box.visible = show_general
	if roster_config_box != null:
		roster_config_box.visible = show_general
	if active_rules_summary_btn != null:
		active_rules_summary_btn.visible = show_general
	if modes_rules_split_box != null:
		modes_rules_split_box.visible = (key == "rules")
	if setup_tab_general_btn != null:
		if show_general:
			UIThemeScript.apply_primary_button(setup_tab_general_btn, active_ui_style)
		else:
			UIThemeScript.apply_secondary_button(setup_tab_general_btn, active_ui_style)
	if setup_tab_rules_btn != null:
		if not show_general:
			UIThemeScript.apply_primary_button(setup_tab_rules_btn, active_ui_style)
		else:
			UIThemeScript.apply_secondary_button(setup_tab_rules_btn, active_ui_style)
	_update_active_rules_summary()
	return true

func _update_active_rules_summary() -> void:
	if active_rules_summary_btn == null:
		return
	var items := _build_rules_summary_list()
	active_rules_summary_btn.text = I18nServiceScript.t("wizard.setup.summary_fmt", { "items": " · ".join(items) }) if _selected_game_id == "wizard" else (
		"📜 Regeln & Modi: %s  — Anpassen →" % " · ".join(items) if I18nServiceScript.get_active_language().begins_with("de") else "📜 Rules & Modes: %s  — Customize →" % " · ".join(items)
	)

func _ensure_tunnel_protocol_controls() -> void:
	if _tunnel_protocol_row != null or tunnel_row == null:
		return
	var parent_box := tunnel_row.get_parent()
	if parent_box == null:
		return
	var insert_idx := tunnel_row.get_index() + 1

	_tunnel_protocol_row = HBoxContainer.new()
	_tunnel_protocol_row.name = "TunnelProtocolRow"
	_tunnel_protocol_row.add_theme_constant_override("separation", 6)
	_tunnel_protocol_row.visible = false

	_tunnel_protocol_label = Label.new()
	_tunnel_protocol_label.text = I18nServiceScript.t("ui.lobby.tunnel_protocol_lbl")
	_tunnel_protocol_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_tunnel_protocol_label.add_theme_font_size_override("font_size", 11)
	_tunnel_protocol_row.add_child(_tunnel_protocol_label)

	_tunnel_protocol_option = OptionButton.new()
	_tunnel_protocol_option.name = "TunnelProtocolOption"
	_tunnel_protocol_option.custom_minimum_size = Vector2(165, 28)
	_tunnel_protocol_option.add_item(I18nServiceScript.t("ui.lobby.tunnel_proto_http2"), 0)
	_tunnel_protocol_option.set_item_metadata(0, "http2")
	_tunnel_protocol_option.add_item(I18nServiceScript.t("ui.lobby.tunnel_proto_auto"), 1)
	_tunnel_protocol_option.set_item_metadata(1, "auto")
	_tunnel_protocol_option.add_item(I18nServiceScript.t("ui.lobby.tunnel_proto_quic"), 2)
	_tunnel_protocol_option.set_item_metadata(2, "quic")
	_tunnel_protocol_option.select(0)
	_tunnel_protocol_row.add_child(_tunnel_protocol_option)
	parent_box.add_child(_tunnel_protocol_row)
	parent_box.move_child(_tunnel_protocol_row, insert_idx)

	_tunnel_uni_hint_label = Label.new()
	_tunnel_uni_hint_label.name = "TunnelUniHintLabel"
	_tunnel_uni_hint_label.text = I18nServiceScript.t("ui.lobby.uni_wifi_hint")
	_tunnel_uni_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tunnel_uni_hint_label.add_theme_font_size_override("font_size", 11)
	_tunnel_uni_hint_label.add_theme_color_override("font_color", Color(0.75, 0.84, 0.98, 0.92))
	_tunnel_uni_hint_label.visible = false
	parent_box.add_child(_tunnel_uni_hint_label)
	parent_box.move_child(_tunnel_uni_hint_label, insert_idx + 1)

func _set_online_tunnel_expanded(expanded: bool) -> void:
	_online_tunnel_expanded = expanded
	if stun_label != null:
		stun_label.visible = expanded
	if tunnel_row != null:
		tunnel_row.visible = expanded
	if _tunnel_protocol_row != null:
		_tunnel_protocol_row.visible = expanded
	if _tunnel_uni_hint_label != null:
		_tunnel_uni_hint_label.visible = expanded
	if tunnel_url_edit != null:
		tunnel_url_edit.visible = expanded
	if online_tunnel_toggle_btn != null:
		online_tunnel_toggle_btn.text = I18nServiceScript.t("ui.lobby.tunnel_toggle_open") if expanded else I18nServiceScript.t("ui.lobby.tunnel_toggle_closed")

func _set_setup_wizard_mode(wizard_on: bool) -> void:
	_wizard_mode = wizard_on
	if wizard_box != null:
		wizard_box.visible = wizard_on and (_active_match_setup_subtab == "general")
	if manual_row_box != null:
		manual_row_box.visible = (not wizard_on) and (_active_match_setup_subtab == "general")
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
	_set_online_tunnel_expanded(where_id == "online")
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
	_refresh_lobby_roster_ui()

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
	if swipe_throw_check != null:
		swipe_throw_check.button_pressed = bool(prof.get("swipe_throw_enabled", true))
	var m_vol := float(prof.get("master_volume", 1.0))
	var mu_vol := float(prof.get("music_volume", 0.8))
	var s_vol := float(prof.get("sfx_volume", 0.9))
	var a_spd := float(prof.get("animation_speed", 1.0))
	if master_slider != null:
		master_slider.value = m_vol * 100.0
	if music_slider != null:
		music_slider.value = mu_vol * 100.0
	if sfx_slider != null:
		sfx_slider.value = s_vol * 100.0
	if anim_slider != null:
		anim_slider.value = a_spd
	if _audio_controls != null:
		_audio_controls.set_bus_volume("Master", m_vol)
		_audio_controls.set_bus_volume("Music", mu_vol)
		_audio_controls.set_bus_volume("SFX", s_vol)
		_audio_controls.set_animation_speed(a_spd)
	_hero_game_id = str(prof.get("last_selected_game", "uno")).to_lower().strip_edges()
	if _hero_game_id.is_empty() or _hero_game_id == "base_cartridge":
		_hero_game_id = "uno"
	_custom_human_names = [str(prof.get("display_name", "Player 1"))]
	_rebuild_human_name_inputs()
	_refresh_lobby_roster_ui()
	_rebuild_dynamic_game_cards()
	refresh_hero_card()
	_refresh_deck_option()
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
	# Sidebar Navigation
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
	var is_de := I18nServiceScript.get_active_language().begins_with("de")
	if wizard_mode_btn != null:
		wizard_mode_btn.text = "🧭 Assistent" if is_de else "🧭 Wizard"
	if manual_mode_btn != null:
		manual_mode_btn.text = "🎛 Manuell" if is_de else "🎛 Manual"
	if setup_tab_general_btn != null:
		setup_tab_general_btn.text = "⚡ Spiel & Spieler" if is_de else "⚡ Match & Players"
	if setup_tab_rules_btn != null:
		setup_tab_rules_btn.text = "📜 Regeln & Modi" if is_de else "📜 Rules & Modes"
	_set_rel_text(_CS_BASE + "/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardTitle", "ui.setup.where_title")
	if where_local_btn != null:
		where_local_btn.text = I18nServiceScript.t("ui.setup.where_local")
	if where_lan_btn != null:
		where_lan_btn.text = I18nServiceScript.t("ui.setup.where_lan")
	if where_online_btn != null:
		where_online_btn.text = I18nServiceScript.t("ui.setup.where_online")
	if pro_help_btn != null:
		pro_help_btn.text = I18nServiceScript.t("ui.setup.pro_help_toggle")
	_set_rel_text(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/ThemeCardsPanel/ThemeVBox/ThemeHdrRow/UiStyleLabel", "ui.settings.ui_style_label")
	_populate_ui_style_option()

	# Step 1: Game Selector Gallery & Modals
	var gv := _CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/"
	_set_rel_placeholder(gv + "MoreHeaderRow/GameSearchEdit", "gallery.search_placeholder")
	_set_rel_text(gv + "HeroRow/AlleAblegenCard/CardBox/BadgeRow/BadgePill/Badge", "gallery.ready_badge")
	_set_rel_text(gv + "HeroRow/AlleAblegenCard/CardBox/FeaturedBody/FeaturedLeft/Title", "gallery.alle_ablegen_title")
	_set_rel_text(gv + "HeroRow/AlleAblegenCard/CardBox/FeaturedBody/FeaturedLeft/Desc", "gallery.alle_ablegen_desc")
	if select_uno_btn != null:
		select_uno_btn.text = I18nServiceScript.t("gallery.select_btn")
	var gg := gv + "GamesGrid/"
	_set_rel_text(gg + "WizardCard/CardBox/Badge", "gallery.wizard_badge")
	_set_rel_text(gg + "WizardCard/CardBox/Title", "gallery.wizard_title")
	_set_rel_text(gg + "WizardCard/CardBox/Desc", "gallery.wizard_desc")
	_set_rel_text(gg + "WizardCard/CardBox/SoonBtn", "gallery.wizard_select_btn")
	_set_rel_text(gg + "DoppelkopfCard/CardBox/Badge", "gallery.doko_badge")
	_set_rel_text(gg + "DoppelkopfCard/CardBox/Title", "gallery.doko_title")
	_set_rel_text(gg + "DoppelkopfCard/CardBox/Desc", "gallery.doko_desc")
	_set_rel_text(gg + "DoppelkopfCard/CardBox/SoonBtn", "gallery.soon_btn")

	_set_rel_text("ExternalModuleModal/Center/Card/VBox/HeaderRow/Title", "gallery.mod_title")
	_set_rel_placeholder("ExternalModuleModal/Center/Card/VBox/ExternalRow/PckPathEdit", "gallery.mod_placeholder")
	_set_rel_text("ExternalModuleModal/Center/Card/VBox/ExternalRow/LoadPckBtn", "gallery.mod_load_btn")
	if mod_help_btn != null:
		mod_help_btn.text = I18nServiceScript.t("gallery.mod_help_btn")
	if ext_status_label != null:
		ext_status_label.text = I18nServiceScript.t("gallery.mod_ready")

	_set_rel_text("JoinGameModal/Center/Card/VBox/HeaderRow/Title", "gallery.join_title")
	_set_rel_placeholder("JoinGameModal/Center/Card/VBox/JoinAddressRow/JoinAddressEdit", "gallery.join_placeholder")
	_set_rel_text("JoinGameModal/Center/Card/VBox/JoinAddressRow/JoinDirectBtn", "gallery.join_browser_btn")
	if online_help_btn != null:
		online_help_btn.text = I18nServiceScript.t("ui.gallery.online_help_btn")
	_set_rel_text("JoinGameModal/Center/Card/VBox/LanJoinBtns/JoinLanRoomBtn", "gallery.room_open_btn")
	_set_rel_text("JoinGameModal/Center/Card/VBox/LanJoinBtns/RefreshLanBtn", "gallery.lan_search_btn")
	if join_status_label != null and not join_status_label.text.begins_with("🌐"):
		join_status_label.text = I18nServiceScript.t("gallery.join_tip")
	if mod_help_label != null:
		mod_help_label.text = get_external_module_help_text()

	# Step 2: Match Setup
	var ms := _CS_BASE + "/PlayTab/MatchSetupView/"
	if back_to_games_btn != null:
		back_to_games_btn.text = "← Zurück" if is_de else "← Back"
	_set_rel_text(ms + "SetupTopBar/BarRow/GameHeader", "setup.header")
	if open_settings_shortcut_btn != null:
		open_settings_shortcut_btn.text = "⚙ Tisch & Grafik" if is_de else "⚙ Table & GFX"
	var sb := ms + "Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/"
	_set_rel_text(sb + "ManualRow/ModeLabel", "setup.mode_label")
	if mode_option != null and mode_option.item_count >= 3:
		mode_option.set_item_text(0, I18nServiceScript.t("setup.mode_solo"))
		mode_option.set_item_text(1, I18nServiceScript.t("setup.mode_pnp"))
		mode_option.set_item_text(2, I18nServiceScript.t("setup.mode_lan"))
	_set_rel_text(sb + "ManualRow/PlayerCountLabel", "setup.players_label")
	if unlimited_lan_check != null:
		unlimited_lan_check.text = I18nServiceScript.t("setup.unlimited_lan")
	_set_rel_text(sb + "RosterConfigBox/RosterGrid/HumansLabel", "setup.humans_label")
	_set_rel_text(sb + "RosterConfigBox/RosterGrid/BotsLabel", "setup.bots_label")
	_set_rel_text(sb + "RosterConfigBox/RosterGrid/BotDifficultyLabel", "setup.bot_difficulty")
	if bot_difficulty_option != null and bot_difficulty_option.item_count >= 3:
		bot_difficulty_option.set_item_text(0, I18nServiceScript.t("setup.diff_easy"))
		bot_difficulty_option.set_item_text(1, I18nServiceScript.t("setup.diff_normal"))
		bot_difficulty_option.set_item_text(2, I18nServiceScript.t("setup.diff_hard"))
	_set_rel_text(sb + "ModesRulesSplit/ModesCard/ExpansionsGrid/ExpansionsHeader", "setup.expansions_label")
	if no_mercy_check != null:
		no_mercy_check.text = I18nServiceScript.t("setup.no_mercy")
	if flip_mode_check != null:
		flip_mode_check.text = I18nServiceScript.t("setup.flip")
	if include_custom_check != null:
		include_custom_check.text = I18nServiceScript.t("setup.custom_cards")
	_set_rel_text(sb + "ModesRulesSplit/ModesCard/ExpansionsGrid/MercyLimitRow/MercyLbl", "setup.ko_limit")
	_set_rel_text(sb + "ModesRulesSplit/RulesCard/RulesGrid/RulesHeader", "setup.rules_label")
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
	_ensure_turn_time_limit_setup_row()
	if launch_uno_btn != null:
		launch_uno_btn.text = I18nServiceScript.t("setup.launch_btn")

	_set_rel_text(ms + "Columns/LobbyPanel/LobbyScroll/LobbyBox/LobbyHeader", "lobby.header")
	_set_rel_text(ms + "Columns/LobbyPanel/LobbyScroll/LobbyBox/LobbyRosterPanel/LobbyRosterBox/LobbyRosterTitle", "lobby.roster_title")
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

	# Settings Tab (4 Subtabs)
	var st_des := _CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/"
	_set_rel_text(st_des + "VisualTitle", "settings.visual_title")
	_set_rel_text(st_des + "OptionsGrid/LangCol/LanguageLabel", "settings.language_label")
	_set_rel_text(st_des + "OptionsGrid/ViewCol/ViewLabel", "settings.view_mode")
	_set_rel_text(st_des + "OptionsGrid/SkinCol/SkinLabel", "settings.card_skin")
	_set_rel_text(st_des + "OptionsGrid/ThemeCol/ThemeLabel", "settings.table_theme")
	_set_rel_text(st_des + "OptionsGrid/LocationCol/LocationLabel", "ui.settings.location_label")
	_set_rel_text(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabAudio/AudioScroll/AudioVBox/JukeboxLabel", "ui.settings.jukebox_label")
	_set_rel_text(st_des + "OptionsGrid/QualityCol/QualityLabel", "settings.quality")
	_set_rel_text(st_des + "OptionsGrid/SpeedCol/SpeedLabel", "settings.bot_speed")
	if colorblind_check != null:
		colorblind_check.text = I18nServiceScript.t("settings.colorblind")
	_set_rel_text(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabControls/ControlsVBox/ControlsHeader/TitleCol/KeybindsTitle", "ui.settings.keybinds_title")
	_set_rel_text(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabControls/ControlsVBox/ControlsHeader/TitleCol/KeybindsHint", "ui.settings.keybinds_hint")
	_set_rel_text(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabControls/ControlsVBox/ControlsHeader/KeybindsResetBtn", "ui.settings.keybinds_reset")
	var st_net := _CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork/NetCard/NetVBox/"
	_set_rel_text(st_net + "TurnTitle", "settings.net_title")
	_set_rel_text(st_net + "TurnProBox/TurnUrlLbl", "settings.turn_label")
	_set_rel_placeholder(st_net + "TurnProBox/TurnUrlEdit", "settings.turn_url_placeholder")
	_set_rel_placeholder(st_net + "TurnProBox/TurnCredsRow/TurnUserEdit", "settings.turn_user_placeholder")
	_set_rel_placeholder(st_net + "TurnProBox/TurnCredsRow/TurnPassEdit", "settings.turn_pass_placeholder")
	_populate_location_and_jukebox_options()
	_rebuild_keybinds_ui()
	_set_rel_text(st_des + "SettingsFooterRow/SaveVisualSettingsBtn", "settings.save_visual_btn")
	_set_rel_text(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignRightPanel/PreviewVBox/PreviewTitle", "ui.settings.preview_3d_title")

	# Friends & Updater Tabs
	_set_rel_text(_CS_BASE + "/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/FriendsTitle", "friends.title")
	_set_rel_text(_CS_BASE + "/FriendsTab/FriendsColumns/MyCodeCard/FriendsBox/AddFriendRow/AddFriendBtn", "friends.add_btn")
	_set_rel_text(_CS_BASE + "/UpdaterTab/UpdaterBox/UpdaterHeaderRow/UpdaterHeader", "updater.title")
	_set_rel_text(_CS_BASE + "/UpdaterTab/UpdaterBox/CheckUpdatesBtn", "updater.check_btn")

	_apply_turn_config_from_inputs()
	_refresh_lan_rooms_list()
	_refresh_friends_ui()
	_refresh_lobby_roster_ui()
	_rebuild_human_name_inputs()
	_refresh_wizard_setup_texts()
	_populate_skin_option(_selected_game_id)
	_refresh_wizard_deck_skin_opt()
	_refresh_tunnel_i18n()
	_update_active_rules_summary()
	_update_topbar_context()
	if stats_tab != null and stats_tab.has_method("apply_language"):
		stats_tab.apply_language()
	if profile_tab != null and profile_tab.has_method("apply_language"):
		profile_tab.apply_language()
	if _active_uno_view != null and _active_uno_view.has_method("apply_language"):
		_active_uno_view.apply_language()
	apply_responsive_layout()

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
		games_grid.columns = clampi(int(w / 300.0), 1, 3)
	else:
		games_grid.columns = 2

func apply_responsive_layout(target_size: Vector2 = Vector2.ZERO) -> void:
	var vp_size := target_size if (target_size.x > 0.0 and target_size.y > 0.0) else size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	vp_size.x = maxf(vp_size.x, 320.0)
	vp_size.y = maxf(vp_size.y, 240.0)

	var is_compact := vp_size.x < 1040.0
	var is_narrow := vp_size.x < 920.0
	var is_ultrawide := vp_size.x > 1680.0

	var sidebar_w := 196.0 if is_compact else (248.0 if vp_size.x >= 1440.0 else 232.0)
	if sidebar_panel != null:
		sidebar_panel.custom_minimum_size = Vector2(sidebar_w, 0.0)

	if content_margin != null:
		var h_pad := 14 if is_compact else (maxi(24, int((vp_size.x - sidebar_w - 1400.0) * 0.5)) if is_ultrawide else 20)
		var v_pad := 12 if vp_size.y < 660.0 else 16
		content_margin.add_theme_constant_override("margin_left", h_pad)
		content_margin.add_theme_constant_override("margin_right", h_pad)
		content_margin.add_theme_constant_override("margin_top", v_pad)
		content_margin.add_theme_constant_override("margin_bottom", v_pad)

	var hero_row := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/HeroRow") as BoxContainer
	if hero_row != null:
		hero_row.vertical = is_compact
	var setup_cols := get_node_or_null(_CS_BASE + "/PlayTab/MatchSetupView/Columns") as BoxContainer
	if setup_cols != null:
		setup_cols.vertical = vp_size.x < 1060.0
	var modes_split := get_node_or_null(_CS_BASE + "/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit") as BoxContainer
	if modes_split != null:
		modes_split.vertical = vp_size.x < 1160.0
	var wizard_where_row := get_node_or_null(_CS_BASE + "/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/WizardBox/WizardWhereRow") as BoxContainer
	if wizard_where_row != null:
		wizard_where_row.vertical = vp_size.x < 1120.0
	if manual_row_box != null:
		manual_row_box.vertical = vp_size.x < 1160.0
	var roster_grid := get_node_or_null(_CS_BASE + "/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/RosterConfigBox/RosterGrid") as GridContainer
	if roster_grid != null:
		roster_grid.columns = 1 if is_compact else 3
	var friends_cols := get_node_or_null(_CS_BASE + "/FriendsTab/FriendsColumns") as BoxContainer
	if friends_cols != null:
		friends_cols.vertical = is_compact
	var design_split := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit") as BoxContainer
	if design_split != null:
		design_split.vertical = is_compact
	var net_split := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabNetwork") as BoxContainer
	if net_split != null:
		net_split.vertical = is_compact
	var ctrl_hdr := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabControls/ControlsVBox/ControlsHeader") as BoxContainer
	if ctrl_hdr != null:
		ctrl_hdr.vertical = is_narrow

	var theme_grid := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/ThemeCardsPanel/ThemeVBox/ThemeCardsGrid") as GridContainer
	if theme_grid != null:
		theme_grid.columns = 2 if is_compact else 4
	var opts_grid := get_node_or_null(_CS_BASE + "/SettingsTab/SettingsPanels/SubtabDesign/DesignVBox/DesignSplit/DesignLeftPanel/LeftVBox/OptionsGrid") as GridContainer
	if opts_grid != null:
		opts_grid.columns = 1 if is_narrow else 2
	var bar_row := get_node_or_null(_CS_BASE + "/PlayTab/MatchSetupView/SetupTopBar/BarRow") as BoxContainer
	if bar_row != null:
		bar_row.vertical = vp_size.x < 860.0

	var modal_w := clampf(vp_size.x - 48.0, 280.0, 560.0)
	var join_card := get_node_or_null("JoinGameModal/Center/Card") as Control
	if join_card != null:
		join_card.custom_minimum_size = Vector2(modal_w, 0.0)
	var mod_card := get_node_or_null("ExternalModuleModal/Center/Card") as Control
	if mod_card != null:
		mod_card.custom_minimum_size = Vector2(clampf(vp_size.x - 48.0, 280.0, 540.0), 0.0)
	if mod_help_overlay != null:
		var help_w := clampf(vp_size.x - 48.0, 280.0, 700.0)
		var help_h := clampf(vp_size.y - 48.0, 220.0, 440.0)
		mod_help_overlay.offset_left = -help_w * 0.5
		mod_help_overlay.offset_right = help_w * 0.5
		mod_help_overlay.offset_top = -help_h * 0.5
		mod_help_overlay.offset_bottom = help_h * 0.5

	_update_games_grid_columns()
	var child_w := content_stack.size.x if (content_stack != null and content_stack.size.x > 100.0) else maxf(260.0, vp_size.x - sidebar_w - 40.0)
	var child_h := content_stack.size.y if (content_stack != null and content_stack.size.y > 100.0) else maxf(200.0, vp_size.y - 110.0)
	var child_sz := Vector2(child_w, child_h)
	for sub in [pack_editor_tab, profile_tab, stats_tab]:
		if sub != null and sub.has_method("apply_responsive_layout"):
			sub.apply_responsive_layout(child_sz)
	if _rules_dialog != null and _rules_dialog.has_method("apply_responsive_layout"):
		_rules_dialog.apply_responsive_layout(vp_size)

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
	_refresh_lobby_roster_ui()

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
	_refresh_lobby_roster_ui()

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
	_refresh_lobby_roster_ui()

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
	var swipe_on = swipe_throw_check.button_pressed if swipe_throw_check != null else true
	var m_vol := (master_slider.value / 100.0) if master_slider != null else 1.0
	var mu_vol := (music_slider.value / 100.0) if music_slider != null else 0.8
	var s_vol := (sfx_slider.value / 100.0) if sfx_slider != null else 0.9
	var a_spd := anim_slider.value if anim_slider != null else 1.0

	if _audio_controls != null:
		_audio_controls.set_bus_volume("Master", m_vol)
		_audio_controls.set_bus_volume("Music", mu_vol)
		_audio_controls.set_bus_volume("SFX", s_vol)
		_audio_controls.set_animation_speed(a_spd)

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
			"swipe_throw_enabled": swipe_on,
			"master_volume": m_vol,
			"music_volume": mu_vol,
			"sfx_volume": s_vol,
			"animation_speed": a_spd,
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

	var is_wiz_preview := (_selected_game_id == "wizard") or skin_id.begins_with("wizard_")
	var showcase_cards: Array = [
		{ "id": "pw1", "color": "wild", "value": "wizard" },
		{ "id": "pw2", "color": "red", "value": "13" },
		{ "id": "pw3", "color": "blue", "value": "7" },
		{ "id": "pw4", "color": "wild", "value": "jester" },
		{ "id": "pw5", "color": "green", "value": "1" }
	] if is_wiz_preview else [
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

func _populate_skin_option(game_id: String = "") -> void:
	if skin_option == null:
		return
	var eff_gid := game_id if not game_id.is_empty() else _selected_game_id
	var prev_skin := _get_selected_meta(skin_option, "classic_arcade")
	skin_option.clear()
	var ids: Array[String] = CardTextureGenScript.get_available_skin_ids(eff_gid)
	for i in range(ids.size()):
		var sid := ids[i]
		skin_option.add_item(CardTextureGenScript.get_skin_display_name(sid), i)
		skin_option.set_item_metadata(i, sid)
	var norm := CardTextureGenScript.normalize_skin(prev_skin, eff_gid)
	_select_option_by_meta(skin_option, norm)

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
	if swipe_throw_check != null:
		swipe_throw_check.button_pressed = bool(prof.get("swipe_throw_enabled", true))
	if master_slider != null:
		master_slider.value = float(prof.get("master_volume", 1.0)) * 100.0
	if music_slider != null:
		music_slider.value = float(prof.get("music_volume", 0.8)) * 100.0
	if sfx_slider != null:
		sfx_slider.value = float(prof.get("sfx_volume", 0.9)) * 100.0
	if anim_slider != null:
		anim_slider.value = float(prof.get("animation_speed", 1.0))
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
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	if pack_editor_tab != null:
		if pack_editor_tab.has_signal("design_saved"):
			pack_editor_tab.design_saved.connect(func(skin_id: String):
				_populate_skin_option()
				_select_option_by_meta(skin_option, skin_id)
				_update_3d_preview()
			)
		if pack_editor_tab.has_signal("decks_changed"):
			pack_editor_tab.decks_changed.connect(_refresh_deck_option)

func _on_profile_saved(prof: Dictionary) -> void:
	_apply_profile_to_settings_ui(prof)
	_apply_mockup_styles()
	_refresh_friends_ui()
	_refresh_lobby_roster_ui()

func _update_topbar_context() -> void:
	var meta := {
		"play": ["Spielen", "Wähle ein Spiel für deine Runde oder tritt einem laufenden Tisch bei."],
		"lobby": ["Spielen", "Wähle ein Spiel für deine Runde oder tritt einem laufenden Tisch bei."],
		"pack_editor": ["Karten-Studio", "Entwirf eigene Karten & Designs und prüfe sie live in 3D."],
		"friends": ["Freunde", "Lade Freunde per Freundes-Code oder QR direkt an deinen Tisch ein."],
		"profile": ["Profil & Statistik", "Anzeigename, Backups, Bilanzen und direkte Duelle."],
		"stats": ["Profil & Statistik", "Statistiken, Siegraten und Match-Historie."],
		"settings": ["Einstellungen", "UI-Stil, 3D-Tisch, Audio, Steuerung und Netzwerk."],
		"updater": ["Updates & Versionen", "Prüfe neue DeckBox-Releases auf GitHub."]
	}
	var entry: Array = meta.get(_active_tab_id, ["DeckBox", ""])
	var in_match_setup := (match_setup_view != null and match_setup_view.visible and (_active_tab_id == "play" or _active_tab_id == "lobby"))
	if in_match_setup:
		if topbar_title != null:
			topbar_title.text = "%s — Match-Setup" % _get_selected_game_display_name()
		if topbar_sub != null:
			topbar_sub.text = "Richte Mitspieler, Hausregeln und WLAN-Lobby für deine Runde ein."
	else:
		if topbar_title != null:
			topbar_title.text = str(entry[0])
		if topbar_sub != null:
			topbar_sub.text = str(entry[1])
	if topbar_actions != null:
		topbar_actions.visible = ((_active_tab_id == "play" or _active_tab_id == "lobby") and not in_match_setup)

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
			var is_act: bool = (str(k) == highlight_key)
			btn.add_theme_stylebox_override("normal", UIThemeScript.make_nav_button_style(active_ui_style, is_act, false))
			btn.add_theme_stylebox_override("hover", UIThemeScript.make_nav_button_style(active_ui_style, is_act, true))
			btn.add_theme_color_override("font_color", pal["accent"] if is_act else pal["text_secondary"])
			btn.add_theme_color_override("font_hover_color", pal["accent"] if is_act else pal["text_primary"])

	_update_topbar_context()

	if key == "stats":
		if profile_tab != null:
			if profile_tab.has_method("select_subtab"):
				profile_tab.select_subtab("stats")
			elif profile_tab.has_method("refresh_stats"):
				profile_tab.refresh_stats()
	elif key == "profile":
		if profile_tab != null and profile_tab.has_method("select_subtab"):
			profile_tab.select_subtab("profile")
	elif key == "friends":
		_refresh_friends_ui()

	return true

func is_hosting_lan() -> bool:
	return _is_hosting

func start_lan_host(http_port: int = ConstantsScript.DEFAULT_PORT, ws_port: int = 8081) -> Dictionary:
	stop_lan_host()
	_init_lan_ip_options()

	_http_host.set_ws_host(_ws_host)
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
		"ws_port": actual_http_port,
		"legacy_ws_port": actual_ws_port,
		"role": "player",
		"game_name": _get_selected_game_display_name()
	})

	_webrtc.initialize_session(room_code, "", true, "host")
	_lan_discovery.start_broadcasting({
		"room_code": room_code,
		"game_id": _selected_game_id if not _selected_game_id.is_empty() else "uno",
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

	var short_url: String = _http_host.get_serve_url("", "player", true)
	var pub_base: String = str(_http_host.get_public_base_url())
	var table_url = ("%s/?room=%s&role=table" % [pub_base, room_code]) if not pub_base.is_empty() else ("http://%s:%d/?room=%s&role=table" % [lan_ip, actual_http_port, room_code])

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
	if _tunnel_mgr != null:
		_tunnel_mgr.stop_tunnel()
	if _http_host != null:
		_http_host.set_public_base_url("")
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

func _on_tunnel_toggle_pressed() -> void:
	if _tunnel_mgr == null:
		return
	if _tunnel_mgr.is_running():
		_tunnel_mgr.stop_tunnel()
		return
	if not _is_hosting:
		start_lan_host()
	var port: int = _http_host.get_port() if _http_host != null else ConstantsScript.DEFAULT_PORT
	var proto := _get_selected_meta(_tunnel_protocol_option, "http2")
	var res: Dictionary = _tunnel_mgr.start_tunnel(port, proto)
	if res.get("success", false):
		if tunnel_toggle_btn != null:
			tunnel_toggle_btn.text = I18nServiceScript.t("ui.lobby.tunnel_stop")
		if tunnel_status_label != null:
			tunnel_status_label.visible = true
			tunnel_status_label.text = I18nServiceScript.t("ui.lobby.tunnel_starting", { "proto": proto.to_upper() })
	else:
		if tunnel_status_label != null:
			tunnel_status_label.visible = true
			tunnel_status_label.text = "ℹ %s" % str(res.get("message", I18nServiceScript.t("ui.lobby.tunnel_not_found")))

func _on_tunnel_ready(url: String) -> void:
	if tunnel_url_edit != null:
		tunnel_url_edit.text = url
	apply_manual_tunnel_url(url)
	if tunnel_toggle_btn != null:
		tunnel_toggle_btn.text = I18nServiceScript.t("ui.lobby.tunnel_stop")
	if tunnel_status_label != null:
		tunnel_status_label.visible = true
		tunnel_status_label.text = "✅ %s: %s" % [I18nServiceScript.t("ui.lobby.tunnel_active"), url]

func _on_tunnel_stopped() -> void:
	if _http_host != null:
		_http_host.set_public_base_url("")
	if _is_hosting:
		_refresh_host_urls_and_qr()
	if tunnel_toggle_btn != null:
		tunnel_toggle_btn.text = I18nServiceScript.t("ui.lobby.tunnel_start")
	if tunnel_status_label != null:
		tunnel_status_label.visible = false
		tunnel_status_label.text = ""

func _on_tunnel_error(msg: String) -> void:
	if tunnel_status_label != null:
		tunnel_status_label.visible = true
		tunnel_status_label.text = "⚠ %s" % msg

func apply_manual_tunnel_url(raw_url: String) -> void:
	if _http_host == null:
		return
	var norm: String = TunnelManagerScript.normalize_public_url(raw_url)
	_http_host.set_public_base_url(norm)
	if _profile_svc != null:
		_profile_svc.update_profile({ "tunnel_url_override": norm })
	if _is_hosting:
		_refresh_host_urls_and_qr()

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

func register_lobby_client(peer_id: int, player_name: String, role: String = "player", seat_index: int = -1, player_id: String = "", token: String = "", requested_role: String = "") -> void:
	var pid = player_id if not player_id.is_empty() else ("ws_%d" % peer_id)
	var req_r = requested_role if not requested_role.is_empty() else role
	_connected_lobby_clients[peer_id] = {
		"peer_id": peer_id,
		"name": player_name if not player_name.is_empty() else ("Spieler %d" % peer_id),
		"role": role,
		"requested_role": req_r,
		"seat_index": seat_index,
		"player_id": pid,
		"token": token
	}
	_refresh_lobby_roster_ui()
	_broadcast_lobby_state()

func can_edit_lobby_roles() -> bool:
	if _active_uno_view == null:
		return true
	if _active_uno_view.cartridge == null:
		return true
	return _is_match_finished_for_ws(_active_uno_view.cartridge)

func set_lobby_client_role(peer_id: int, new_role: String) -> bool:
	if not can_edit_lobby_roles():
		return false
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
		if _active_uno_view != null and _active_uno_view.cartridge != null and not _active_uno_view.cartridge.is_round_over():
			_broadcast_match_state_to_ws_clients()
	_refresh_lobby_roster_ui()
	_broadcast_lobby_state()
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

	var total_players := 0
	var host_role := _get_selected_meta(host_role_option, "player")
	var host_names := get_human_player_names()
	for i in range(host_names.size()):
		if host_role == "table" and i > 0:
			continue
		var h_row := HBoxContainer.new()
		h_row.add_theme_constant_override("separation", 8)
		var h_lbl := Label.new()
		h_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		h_lbl.clip_text = true
		if host_role == "table":
			h_lbl.text = "🖥 %s (Tisch-Ansicht)" % host_names[i]
			h_lbl.add_theme_color_override("font_color", Color(0.85, 0.88, 0.94))
		else:
			var tag := "Host" if i == 0 else "Lokal"
			h_lbl.text = "👑 %s (%s)" % [host_names[i], tag]
			h_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45) if i == 0 else Color(0.82, 0.92, 1.0))
			total_players += 1
		h_row.add_child(h_lbl)
		lobby_clients_list.add_child(h_row)

	var roles = ["player", "table", "spectator"]
	var role_labels = [
		I18nServiceScript.t("lobby.role_player"),
		I18nServiceScript.t("lobby.role_table"),
		I18nServiceScript.t("lobby.role_spectator")
	]
	var roles_locked := not can_edit_lobby_roles()
	for peer_id in _connected_lobby_clients.keys():
		var client: Dictionary = _connected_lobby_clients[peer_id]
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name_lbl = Label.new()
		name_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		var req_role := str(client.get("requested_role", client.get("role", "player")))
		var cur_role = str(client.get("role", "player"))
		if cur_role == "player":
			total_players += 1
		var req_hint := (" (Wunsch: %s)" % req_role) if req_role != cur_role else ""
		name_lbl.text = "📱 %s%s" % [str(client.get("name", "Player")), req_hint]
		row.add_child(name_lbl)

		var opt = OptionButton.new()
		opt.custom_minimum_size = Vector2(118, 28)
		opt.clip_text = true
		opt.disabled = roles_locked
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

	var bot_c := maxi(0, int(bot_count_spin.value)) if bot_count_spin != null else 0
	for bi in range(bot_c):
		var b_lbl := Label.new()
		b_lbl.clip_text = true
		b_lbl.text = "🤖 Bot %d (KI-Spieler)" % (bi + 1)
		b_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.90))
		lobby_clients_list.add_child(b_lbl)
		total_players += 1

	if _connected_lobby_clients.is_empty():
		var hint_lbl := Label.new()
		hint_lbl.text = I18nServiceScript.t("lobby.no_clients_yet")
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint_lbl.add_theme_font_size_override("font_size", 11)
		hint_lbl.add_theme_color_override("font_color", Color(0.58, 0.66, 0.78))
		lobby_clients_list.add_child(hint_lbl)

	if lobby_roster_title != null:
		lobby_roster_title.text = "Aktuelle Spieler am Tisch (%d)" % total_players

func _get_selected_game_display_name() -> String:
	var gid := _selected_game_id if not _selected_game_id.is_empty() else "uno"
	if _registry != null and _registry.has_method("get_available_cartridges"):
		for info in _registry.get_available_cartridges():
			if info is Dictionary and str(info.get("game_id", "")).to_lower() == gid:
				return str(info.get("display_name", gid.capitalize()))
	return I18nServiceScript.t("stats.game_uno") if gid == "uno" else gid.capitalize()

func _build_rules_summary_list() -> Array[String]:
	if _selected_game_id == "wizard":
		return _build_wizard_rules_summary_list()
	var summary: Array[String] = []
	if no_mercy_check != null and no_mercy_check.button_pressed:
		summary.append("Gnadenlos")
	if flip_mode_check != null and flip_mode_check.button_pressed:
		summary.append("Flip!")
	if include_custom_check != null and include_custom_check.button_pressed:
		summary.append("Eigene Karten")
	if stack_d2_check != null and stack_d2_check.button_pressed:
		summary.append("+2 Stapeln")
	if stack_d4_check != null and stack_d4_check.button_pressed:
		summary.append("+4 Stapeln")
	if jump_in_check != null and jump_in_check.button_pressed:
		summary.append("Jump-In")
	if seven_zero_check != null and seven_zero_check.button_pressed:
		summary.append("7/0 Regel")
	if draw_match_check != null and draw_match_check.button_pressed:
		summary.append("Ziehen bis passt")
	var t_lim := int(turn_time_limit_option.get_selected_metadata()) if (turn_time_limit_option != null and turn_time_limit_option.selected >= 0) else 30
	if t_lim > 0:
		summary.append("⏱ %ds Zuglimit" % t_lim)
	if summary.is_empty():
		summary.append("Klassisch")
	return summary

func _ensure_turn_time_limit_setup_row() -> void:
	if turn_time_limit_option != null:
		return
	var rules_grid := get_node_or_null("HubShell/WorkspaceVBox/ContentMargin/ContentStack/PlayTab/MatchSetupView/Columns/SetupScroll/SetupBox/ModesRulesSplit/RulesCard/RulesGrid") as VBoxContainer
	if rules_grid == null:
		return
	var row := HBoxContainer.new()
	row.name = "TurnTimerRow"
	row.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.text = "⏱ Zug-Zeitlimit:"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	turn_time_limit_option = OptionButton.new()
	turn_time_limit_option.name = "TurnTimeLimitOption"
	turn_time_limit_option.custom_minimum_size = Vector2(150, 32)
	var presets := [
		["Aus (Kein Limit)", 0],
		["15 Sek.", 15],
		["20 Sek.", 20],
		["30 Sek.", 30],
		["45 Sek.", 45],
		["60 Sek.", 60]
	]
	for idx in range(presets.size()):
		turn_time_limit_option.add_item(str(presets[idx][0]), idx)
		turn_time_limit_option.set_item_metadata(idx, int(presets[idx][1]))
	turn_time_limit_option.select(3)
	turn_time_limit_option.item_selected.connect(func(_idx: int): _update_active_rules_summary())
	row.add_child(turn_time_limit_option)
	rules_grid.add_child(row)

func _is_match_finished_for_ws(cart: RefCounted) -> bool:
	if cart == null:
		return false
	if cart.get_game_id() == "wizard":
		return bool(cart.get("match_over"))
	return cart.is_round_over()

func build_lobby_state_payload() -> Dictionary:
	var phase := "lobby"
	var round_res_out: Dictionary = {}
	if _active_uno_view != null and _active_uno_view.cartridge != null:
		var cart = _active_uno_view.cartridge
		if _is_match_finished_for_ws(cart):
			phase = "round_over"
			var raw_res: Dictionary = cart.get_round_results()
			var win_id := str(raw_res.get("winner_player_id", ""))
			var win_p: Dictionary = cart.player_map.get(win_id, {})
			var placements_out: Array[Dictionary] = []
			var raw_places: Array = raw_res.get("placements", [])
			if not raw_places.is_empty():
				for pid_raw in raw_places:
					var pid := str(pid_raw)
					var p_info: Dictionary = cart.player_map.get(pid, {})
					placements_out.append({ "player_id": pid, "name": str(p_info.get("name", pid)), "total_score": int(cart.scores.get(pid, 0)) if "scores" in cart else 0 })
			elif raw_res.has("scores") and raw_res["scores"] is Dictionary:
				var sc_dict: Dictionary = raw_res["scores"]
				var sorted_ids := sc_dict.keys()
				sorted_ids.sort_custom(func(a, b): return int(sc_dict[a]) > int(sc_dict[b]))
				for pid_raw in sorted_ids:
					var pid := str(pid_raw)
					var p_info: Dictionary = cart.player_map.get(pid, {})
					placements_out.append({ "player_id": pid, "name": str(p_info.get("name", pid)), "total_score": int(sc_dict[pid]) })
			round_res_out = {
				"winner_player_id": win_id,
				"winner_name": str(win_p.get("name", win_id)),
				"score_earned": int(raw_res.get("score_earned", 0)),
				"placements": placements_out
			}
		else:
			phase = "in_game"

	var roster: Array[Dictionary] = []
	var host_role := _get_selected_meta(host_role_option, "player")
	var host_names := get_human_player_names()
	var seat_counter := 0
	if host_role != "table":
		for hn in host_names:
			roster.append({
				"peer_id": 0,
				"player_id": "p%d" % seat_counter,
				"name": hn,
				"role": "player",
				"requested_role": "player",
				"seat_index": seat_counter,
				"is_host": seat_counter == 0,
				"is_bot": false
			})
			seat_counter += 1
	else:
		roster.append({
			"peer_id": 0,
			"player_id": "host_table",
			"name": host_names[0] if not host_names.is_empty() else "Host",
			"role": "table",
			"requested_role": "table",
			"seat_index": -1,
			"is_host": true,
			"is_bot": false
		})

	for peer_id in _connected_lobby_clients.keys():
		var cl: Dictionary = _connected_lobby_clients[peer_id]
		var r := str(cl.get("role", "spectator"))
		var s_idx := seat_counter if r == "player" else -1
		if r == "player":
			seat_counter += 1
		roster.append({
			"peer_id": int(peer_id),
			"player_id": str(cl.get("player_id", "ws_%d" % int(peer_id))),
			"name": str(cl.get("name", "Spieler")),
			"role": r,
			"requested_role": str(cl.get("requested_role", r)),
			"seat_index": s_idx,
			"is_host": false,
			"is_bot": false
		})

	var bot_c := maxi(0, int(bot_count_spin.value)) if bot_count_spin != null else 0
	for bi in range(bot_c):
		roster.append({
			"peer_id": -1,
			"player_id": "bot_%d" % bi,
			"name": "Bot %d" % (bi + 1),
			"role": "player",
			"requested_role": "player",
			"seat_index": seat_counter,
			"is_host": false,
			"is_bot": true
		})
		seat_counter += 1

	var gid := _selected_game_id if not _selected_game_id.is_empty() else "uno"
	var sel_deck_name := "Standard-Deck"
	if deck_option != null and deck_option.selected > 0:
		sel_deck_name = deck_option.get_item_text(deck_option.selected)
	return {
		"phase": phase,
		"game_id": gid,
		"game_name": _get_selected_game_display_name(),
		"deck_name": sel_deck_name,
		"mode": _get_selected_meta(mode_option, "lan_host"),
		"rules_summary": _build_rules_summary_list(),
		"roster": roster,
		"round_results": round_res_out
	}

func _broadcast_lobby_state() -> void:
	if not _is_hosting or _ws_host == null:
		return
	var payload := build_lobby_state_payload()
	_ws_host.broadcast(_ws_host.build_envelope("LOBBY_STATE_UPDATE", payload))

func _on_active_match_state_changed(_pub_state: Dictionary) -> void:
	_broadcast_match_state_to_ws_clients()
	if _active_uno_view != null and _active_uno_view.cartridge != null and _is_match_finished_for_ws(_active_uno_view.cartridge):
		_refresh_lobby_roster_ui()
		_broadcast_lobby_state()

func _on_active_match_event_occurred(event_data: Dictionary) -> void:
	if _ws_host == null or not _is_hosting:
		return
	if event_data.is_empty():
		return
	_ws_host.broadcast(_ws_host.build_envelope("MATCH_EVENT", event_data))

func _broadcast_match_state_to_ws_clients() -> void:
	if _ws_host == null or _active_uno_view == null or _active_uno_view.cartridge == null:
		return
	var cart = _active_uno_view.cartridge
	var pub = cart.get_public_state()
	pub["status"] = "round_over" if _is_match_finished_for_ws(cart) else "in_progress"
	var cur_skin := str(_active_uno_view.get("active_card_skin")) if _active_uno_view != null else ""
	if not cur_skin.is_empty():
		pub["card_skin"] = cur_skin
	for peer_id in _connected_lobby_clients.keys():
		var client: Dictionary = _connected_lobby_clients[peer_id]
		var role = str(client.get("role", "spectator"))
		var pid = str(client.get("player_id", ""))
		if role == "player" and not pid.is_empty() and cart.player_map.has(pid):
			var p_view = cart.get_player_view(pid)
			p_view["status"] = pub["status"]
			if not cur_skin.is_empty():
				p_view["card_skin"] = cur_skin
			_ws_host.send_to(peer_id, _ws_host.build_envelope("PLAYER_VIEW_UPDATE", p_view))
		else:
			_ws_host.send_to(peer_id, _ws_host.build_envelope("PUBLIC_STATE_UPDATE", pub))

func _on_ws_packet_received(peer_id: int, envelope: Dictionary) -> void:
	var msg_type = str(envelope.get("type", ""))
	if msg_type == "JOIN_REQUEST":
		var req_payload: Dictionary = envelope.get("payload", {})
		var sender_id = str(envelope.get("sender", ""))
		var req_name = str(req_payload.get("player_name", "Spieler %d" % peer_id))
		var req_role = str(req_payload.get("role", "spectator")).to_lower().strip_edges()
		if not (req_role in ["player", "table", "spectator"]):
			req_role = "spectator"
		var resp = _handshake.evaluate_join_request(envelope)
		var resp_payload: Dictionary = resp.get("payload", {})
		if resp_payload.get("status") == "ACCEPTED":
			var assigned_role = str(resp_payload.get("role", req_role))
			var seat_idx = int(resp_payload.get("seat_index", -1))
			var tok = str(resp_payload.get("reconnect_token", ""))
			var use_pid = sender_id if not sender_id.is_empty() else ("ws_%d" % peer_id)
			if _ws_host != null:
				_ws_host.register_client_session(peer_id, use_pid, assigned_role, tok)
			register_lobby_client(peer_id, req_name, assigned_role, seat_idx, use_pid, tok, req_role)
		if _ws_host != null:
			_ws_host.send_to(peer_id, resp)
			if resp_payload.get("status") == "ACCEPTED":
				_ws_host.send_to(peer_id, _ws_host.build_envelope("LOBBY_STATE_UPDATE", build_lobby_state_payload()))
				if _active_uno_view != null and _active_uno_view.cartridge != null and not _is_match_finished_for_ws(_active_uno_view.cartridge):
					_broadcast_match_state_to_ws_clients()
				else:
					_ws_host.send_to(peer_id, _ws_host.build_envelope("STATUS_UPDATE", { "status": "waiting" }))
	elif msg_type == "LOBBY_UPDATE_PREFS":
		if not can_edit_lobby_roles():
			if _ws_host != null:
				_ws_host.send_to(peer_id, _ws_host.build_envelope("LOBBY_PREFS_REJECTED", { "error": "ROUND_IN_PROGRESS" }))
			return
		var prefs: Dictionary = envelope.get("payload", {}) if envelope.get("payload") is Dictionary else {}
		if _connected_lobby_clients.has(peer_id):
			var cl: Dictionary = _connected_lobby_clients[peer_id]
			var new_name := str(prefs.get("player_name", "")).strip_edges().substr(0, 24)
			if not new_name.is_empty():
				cl["name"] = new_name
			var req_r := str(prefs.get("requested_role", "")).to_lower().strip_edges()
			if req_r in ["player", "table", "spectator"]:
				cl["requested_role"] = req_r
			_refresh_lobby_roster_ui()
			_broadcast_lobby_state()
	elif msg_type in ["ACTION_PLAY_CARD", "ACTION_DRAW_CARD", "ACTION_JUMP_IN", "ACTION_CALL_UNO", "ACTION_CATCH_UNO", "ACTION_CHALLENGE_PLUS_FOUR", "ACTION_SORT_HAND", "ACTION_SHUFFLE_HAND", "ACTION_SEND_EMOTE", "ACTION_CHOOSE_TRUMP", "ACTION_SUBMIT_BID", "ACTION_NEXT_TRICK", "ACTION_NEXT_ROUND"]:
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
	var swipe_on = swipe_throw_check.button_pressed if swipe_throw_check != null else bool(prof.get("swipe_throw_enabled", true))

	var selected_deck_id := _get_selected_meta(deck_option, "__standard__")
	var selected_deck_name := "Standard-Deck"
	var custom_deck_cards: Array[Dictionary] = []
	if selected_deck_id != "__standard__" and _deck_svc != null:
		var loaded_deck: Dictionary = _deck_svc.load_deck(selected_deck_id)
		if not loaded_deck.is_empty():
			selected_deck_name = str(loaded_deck.get("name", selected_deck_id))
			var d_skin := str(loaded_deck.get("card_skin", ""))
			if not d_skin.is_empty():
				skin_m = d_skin
			custom_deck_cards = _deck_svc.expand_deck_cards(loaded_deck, custom_cards_arr)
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

	var min_roster := 3 if _selected_game_id == "wizard" else 2
	while roster.size() < min_roster:
		roster.append({
			"player_id": "p%d" % next_seat,
			"seat": next_seat,
			"name": "Bot %d" % next_seat,
			"is_bot": true,
			"is_remote": false
		})
		next_seat += 1

	var eff_gid := _selected_game_id if not _selected_game_id.is_empty() else "uno"
	var t_limit_val := int(turn_time_limit_option.get_selected_metadata()) if (turn_time_limit_option != null and turn_time_limit_option.selected >= 0) else 30
	var game_rules_dict: Dictionary = {}
	if eff_gid == "wizard":
		game_rules_dict = _gather_wizard_rules_dict()
		game_rules_dict["turn_time_limit"] = t_limit_val
	else:
		game_rules_dict = {
			"stacking_draw_two": stack_d2_check.button_pressed if stack_d2_check != null else false,
			"stacking_draw_four": stack_d4_check.button_pressed if stack_d4_check != null else false,
			"jump_in": jump_in_check.button_pressed if jump_in_check != null else false,
			"seven_zero_passing": seven_zero_check.button_pressed if seven_zero_check != null else false,
			"draw_to_match": draw_match_check.button_pressed if draw_match_check != null else false,
			"play_until_end": play_to_end_check.button_pressed if play_to_end_check != null else false,
			"turn_time_limit": t_limit_val,
			"expansion_no_mercy": no_mercy_on,
			"expansion_flip": flip_on,
			"progressive_stacking": no_mercy_on,
			"mercy_hand_limit": mercy_limit,
			"skip_everyone_enabled": no_mercy_on,
			"discard_all_enabled": no_mercy_on,
			"custom_cards": custom_cards_arr,
			"custom_deck_cards": custom_deck_cards
		}

	var opts = {
		"game_id": eff_gid,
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
		"swipe_throw_enabled": swipe_on,
		"deck_name": selected_deck_name,
		"turn_time_limit": t_limit_val,
		"rules": game_rules_dict
	}
	if _is_hosting and not _last_host_info.is_empty():
		opts["join_url"] = _last_host_info.get("join_url", "")
		opts["room_code"] = _last_host_info.get("room_code", "")
	return opts

func start_uno_match(custom_options: Dictionary = {}) -> bool:
	var opts = custom_options if not custom_options.is_empty() else _gather_match_options()
	var gid := str(opts.get("game_id", _selected_game_id if not _selected_game_id.is_empty() else "uno")).to_lower()
	var target_scene: PackedScene = WizardGameScene if gid == "wizard" else UnoGameScene
	if active_match_host == null or target_scene == null:
		return false

	if _active_uno_view != null:
		_active_uno_view.queue_free()
		_active_uno_view = null

	var inst = target_scene.instantiate()
	if not (inst is Control):
		return false

	_active_uno_view = inst
	active_match_host.add_child(_active_uno_view)
	if _active_uno_view.has_signal("back_requested"):
		_active_uno_view.back_requested.connect(_on_match_back_requested)
	if _active_uno_view.has_signal("match_state_changed"):
		_active_uno_view.match_state_changed.connect(_on_active_match_state_changed)
	if _active_uno_view.has_signal("match_event_occurred"):
		_active_uno_view.match_event_occurred.connect(_on_active_match_event_occurred)
	if _active_uno_view.has_method("configure_match"):
		_active_uno_view.configure_match(opts)

	if _menu_sfx != null:
		_menu_sfx.stop_ambient_lounge()

	if hub_shell != null:
		hub_shell.visible = false
	active_match_host.visible = true
	if _is_hosting:
		_refresh_lobby_roster_ui()
		_broadcast_lobby_state()
		_broadcast_match_state_to_ws_clients()
	return true

func _on_match_back_requested() -> void:
	if _active_uno_view != null:
		_active_uno_view.queue_free()
		_active_uno_view = null
	if _is_hosting and _ws_host != null:
		_refresh_lobby_roster_ui()
		_broadcast_lobby_state()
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

func _format_short_friend_id(display_name: String, uuid: String) -> String:
	var clean_name := display_name.strip_edges().to_upper().replace(" ", "")
	var prefix := clean_name.substr(0, mini(4, clean_name.length()))
	if prefix.is_empty():
		prefix = "DBOX"
	var hex_part := uuid.replace("-", "").to_upper().substr(0, 8)
	return "%s-%s-%s" % [prefix, hex_part.substr(0, 4), hex_part.substr(4, 4)]

func _refresh_friends_ui() -> void:
	if _friends_svc == null:
		return
	_friends_svc.load_friends()
	var prof = _profile_svc.get_profile()
	var disp_name := str(prof.get("display_name", "Player"))
	var identity = _friends_svc.init_identity(disp_name)
	var payload_str = _friends_svc.generate_qr_payload()
	var short_id := _format_short_friend_id(disp_name, str(identity.get("uuid", "")))

	if my_uuid_label != null:
		my_uuid_label.text = "%s\n(%s)" % [short_id, disp_name]
	if my_friend_payload_edit != null:
		my_friend_payload_edit.text = payload_str
		my_friend_payload_edit.visible = false
	if my_friend_qr_rect != null:
		my_friend_qr_rect.texture = QRCodeScript.generate_texture(payload_str, 4, 2)

	if friends_list_box != null:
		for child in friends_list_box.get_children():
			friends_list_box.remove_child(child)
			child.queue_free()
		var list = _friends_svc.get_friends()
		if list.is_empty():
			var empty_card := PanelContainer.new()
			empty_card.size_flags_horizontal = SIZE_EXPAND_FILL
			empty_card.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(active_ui_style, false, 12))
			var empty_lbl := Label.new()
			empty_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
			empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty_lbl.text = I18nServiceScript.t("friends.empty")
			empty_card.add_child(empty_lbl)
			friends_list_box.add_child(empty_card)
		else:
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var fa := bool(a.get("favorite", false))
				var fb := bool(b.get("favorite", false))
				if fa != fb:
					return fa
				return str(a.get("display_name", "")).naturalnocasecmp_to(str(b.get("display_name", ""))) < 0
			)
			for f in list:
				var f_uuid := str(f.get("uuid", ""))
				var f_name := str(f.get("display_name", "Friend"))
				var is_fav := bool(f.get("favorite", false))
				var card := PanelContainer.new()
				card.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(active_ui_style, is_fav, 12))
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				var avatar_lbl := Label.new()
				avatar_lbl.text = "⭐" if is_fav else "👤"
				row.add_child(avatar_lbl)
				var info_col := VBoxContainer.new()
				info_col.size_flags_horizontal = SIZE_EXPAND_FILL
				var n_lbl := Label.new()
				n_lbl.text = f_name
				info_col.add_child(n_lbl)
				var id_lbl := Label.new()
				id_lbl.text = _format_short_friend_id(f_name, f_uuid)
				id_lbl.add_theme_font_size_override("font_size", 11)
				info_col.add_child(id_lbl)
				row.add_child(info_col)

				var fav_btn := Button.new()
				fav_btn.text = "★" if is_fav else "☆"
				fav_btn.tooltip_text = "Favorit umschalten"
				fav_btn.pressed.connect(func():
					_friends_svc.toggle_favorite(f_uuid)
					_friends_svc.save_friends()
					_refresh_friends_ui()
				)
				row.add_child(fav_btn)

				var inv_btn := Button.new()
				inv_btn.text = "📤"
				inv_btn.tooltip_text = "Einladungslink kopieren"
				inv_btn.pressed.connect(func():
					var url := str(_last_host_info.get("join_url", ""))
					if url.is_empty():
						url = payload_str
					DisplayServer.clipboard_set(url)
					if friends_status_label != null:
						friends_status_label.text = "✅ Einladung für %s kopiert!" % f_name
				)
				row.add_child(inv_btn)

				var del_btn := Button.new()
				del_btn.text = "🗑"
				del_btn.tooltip_text = "Freund entfernen"
				del_btn.pressed.connect(func():
					_friends_svc.remove_friend(f_uuid)
					_friends_svc.save_friends()
					_refresh_friends_ui()
				)
				row.add_child(del_btn)
				card.add_child(row)
				friends_list_box.add_child(card)

func _on_copy_friend_code_pressed() -> void:
	if _friends_svc == null:
		return
	var payload_str: String = _friends_svc.generate_qr_payload()
	DisplayServer.clipboard_set(payload_str)
	if friends_status_label != null:
		friends_status_label.text = "✅ Freundes-Code in die Zwischenablage kopiert!"

func _on_paste_friend_code_pressed() -> void:
	if add_friend_payload_edit == null:
		return
	var clip := DisplayServer.clipboard_get().strip_edges()
	if not clip.is_empty():
		add_friend_payload_edit.text = clip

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

# --- Wizard (Zauber-Stiche) Gallery & Match Setup Integration ---

func _setup_wizard_gallery_card() -> void:
	var card_box := get_node_or_null(_CS_BASE + "/PlayTab/GameSelectorView/GalleryScroll/GalleryVBox/GamesGrid/WizardCard/CardBox") as VBoxContainer
	if card_box == null:
		return
	var btn := card_box.get_node_or_null("SoonBtn") as Button
	if btn != null:
		btn.disabled = false
		btn.text = I18nServiceScript.t("gallery.wizard_select_btn")
		UIThemeScript.apply_primary_button(btn, active_ui_style)
		if not btn.pressed.is_connected(_on_wizard_card_selected):
			btn.pressed.connect(_on_wizard_card_selected)
	if card_box.get_node_or_null("GridWizardRulesBtn") == null:
		var r_btn := Button.new()
		r_btn.name = "GridWizardRulesBtn"
		r_btn.custom_minimum_size = Vector2(0, 34)
		r_btn.text = I18nServiceScript.t("ui.rules.btn")
		UIThemeScript.apply_secondary_button(r_btn, active_ui_style)
		r_btn.pressed.connect(func(): open_game_rules("wizard"))
		card_box.add_child(r_btn)

func _on_wizard_card_selected() -> void:
	select_game("wizard")

func _ensure_wizard_rules_setup_panel() -> void:
	if _wizard_modes_card != null or modes_rules_split_box == null:
		return

	# Left Card: Round Mode & Dedicated Wizard Card Deck Selector (matches UNO ModesCard)
	_wizard_modes_card = PanelContainer.new()
	_wizard_modes_card.name = "WizardModesCard"
	_wizard_modes_card.size_flags_horizontal = SIZE_EXPAND_FILL
	_wizard_modes_card.visible = false
	_wizard_modes_card.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(active_ui_style, false, 14))

	var m_vbox := VBoxContainer.new()
	m_vbox.add_theme_constant_override("separation", 10)
	_wizard_modes_header = Label.new()
	_wizard_modes_header.add_theme_font_size_override("font_size", 14)
	_wizard_modes_header.clip_text = true
	m_vbox.add_child(_wizard_modes_header)

	var round_row := HBoxContainer.new()
	round_row.add_theme_constant_override("separation", 8)
	_wizard_round_mode_label = Label.new()
	_wizard_round_mode_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_wizard_round_mode_label.clip_text = true
	round_row.add_child(_wizard_round_mode_label)

	_wizard_round_mode_opt = OptionButton.new()
	_wizard_round_mode_opt.custom_minimum_size = Vector2(180, 32)
	var rm_keys := ["full", "short_10", "fast_5", "custom"]
	for idx in range(rm_keys.size()):
		_wizard_round_mode_opt.add_item(rm_keys[idx], idx)
		_wizard_round_mode_opt.set_item_metadata(idx, rm_keys[idx])
	_wizard_round_mode_opt.select(0)
	_wizard_round_mode_opt.item_selected.connect(func(_i: int):
		if _wizard_custom_rounds_spin != null:
			_wizard_custom_rounds_spin.visible = (_get_selected_meta(_wizard_round_mode_opt, "full") == "custom")
		_refresh_wizard_conflict_banner()
		_update_active_rules_summary()
	)
	round_row.add_child(_wizard_round_mode_opt)

	_wizard_custom_rounds_spin = SpinBox.new()
	_wizard_custom_rounds_spin.min_value = 1
	_wizard_custom_rounds_spin.max_value = 20
	_wizard_custom_rounds_spin.value = 10
	_wizard_custom_rounds_spin.visible = false
	_wizard_custom_rounds_spin.value_changed.connect(func(_v: float): _update_active_rules_summary())
	round_row.add_child(_wizard_custom_rounds_spin)
	m_vbox.add_child(round_row)

	var skin_row := HBoxContainer.new()
	skin_row.add_theme_constant_override("separation", 8)
	_wizard_deck_skin_label = Label.new()
	_wizard_deck_skin_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_wizard_deck_skin_label.clip_text = true
	skin_row.add_child(_wizard_deck_skin_label)

	_wizard_deck_skin_opt = OptionButton.new()
	_wizard_deck_skin_opt.custom_minimum_size = Vector2(180, 32)
	_wizard_deck_skin_opt.item_selected.connect(func(idx: int):
		var sid := str(_wizard_deck_skin_opt.get_item_metadata(idx))
		if skin_option != null:
			_select_option_by_meta(skin_option, sid)
			_update_3d_preview()
	)
	skin_row.add_child(_wizard_deck_skin_opt)
	m_vbox.add_child(skin_row)

	_wizard_deck_hint_label = Label.new()
	_wizard_deck_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wizard_deck_hint_label.add_theme_font_size_override("font_size", 12)
	_wizard_deck_hint_label.add_theme_color_override("font_color", Color(0.75, 0.84, 0.96, 0.90))
	m_vbox.add_child(_wizard_deck_hint_label)

	_wizard_modes_card.add_child(m_vbox)
	modes_rules_split_box.add_child(_wizard_modes_card)

	# Right Card: Wizard Optional House Rules (matches UNO RulesCard)
	_wizard_rules_card = PanelContainer.new()
	_wizard_rules_card.name = "WizardRulesCard"
	_wizard_rules_card.size_flags_horizontal = SIZE_EXPAND_FILL
	_wizard_rules_card.visible = false
	_wizard_rules_card.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(active_ui_style, false, 14))
	_wizard_rules_panel = _wizard_rules_card

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 6)
	_wizard_rules_header = Label.new()
	_wizard_rules_header.add_theme_font_size_override("font_size", 14)
	_wizard_rules_header.clip_text = true
	r_vbox.add_child(_wizard_rules_header)

	var rule_keys := [
		["forbidden_bid_sum", "wizard.setup.rule_forbidden_bid"],
		["jester_last_wins", "wizard.setup.rule_jester_last"],
		["wizard_last_wins", "wizard.setup.rule_wizard_last"],
		["secret_bidding", "wizard.setup.rule_secret_bid"],
		["blind_first_round", "wizard.setup.rule_blind_round1"],
		["wizard_trump_allow_none", "wizard.setup.rule_wizard_no_trump"],
		["no_trump_game", "wizard.setup.rule_no_trump_game"],
		["double_zero_bonus", "wizard.setup.rule_double_zero"],
		["manual_trick_advance", "wizard.setup.rule_manual_trick"]
	]
	for t in rule_keys:
		var r_id := str(t[0])
		var i18n_k := str(t[1])
		var chk := CheckBox.new()
		chk.text = I18nServiceScript.t(i18n_k)
		chk.clip_text = true
		chk.button_pressed = false
		chk.toggled.connect(func(_on: bool):
			_refresh_wizard_conflict_banner()
			_update_active_rules_summary()
		)
		_wizard_rule_checks[r_id] = chk
		_wizard_rule_keys[r_id] = i18n_k
		r_vbox.add_child(chk)

	_wizard_conflict_banner = PanelContainer.new()
	_wizard_conflict_banner.visible = false
	_wizard_conflict_banner.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.28, 0.14, 0.04, 0.92), Color(1.0, 0.62, 0.20, 0.95), 8, 8))
	_wizard_conflict_label = Label.new()
	_wizard_conflict_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wizard_conflict_label.add_theme_font_size_override("font_size", 12)
	_wizard_conflict_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	_wizard_conflict_banner.add_child(_wizard_conflict_label)
	r_vbox.add_child(_wizard_conflict_banner)

	_wizard_rules_card.add_child(r_vbox)
	modes_rules_split_box.add_child(_wizard_rules_card)
	_refresh_wizard_setup_texts()
	_refresh_wizard_deck_skin_opt()

func _refresh_wizard_deck_skin_opt() -> void:
	if _wizard_deck_skin_opt == null:
		return
	var cur := _get_selected_meta(skin_option, "wizard_parchment")
	_wizard_deck_skin_opt.clear()
	var ids: Array[String] = CardTextureGenScript.get_available_skin_ids("wizard")
	for i in range(ids.size()):
		var sid := ids[i]
		_wizard_deck_skin_opt.add_item(CardTextureGenScript.get_skin_display_name(sid), i)
		_wizard_deck_skin_opt.set_item_metadata(i, sid)
	_select_option_by_meta(_wizard_deck_skin_opt, CardTextureGenScript.normalize_skin(cur, "wizard"))

func _refresh_wizard_setup_texts() -> void:
	if _wizard_modes_header != null:
		_wizard_modes_header.text = I18nServiceScript.t("wizard.setup.modes_header")
	if _wizard_round_mode_label != null:
		_wizard_round_mode_label.text = I18nServiceScript.t("wizard.setup.round_mode_label")
	if _wizard_deck_skin_label != null:
		_wizard_deck_skin_label.text = I18nServiceScript.t("wizard.setup.deck_skin_label")
	if _wizard_deck_hint_label != null:
		_wizard_deck_hint_label.text = I18nServiceScript.t("wizard.setup.deck_hint")
	if _wizard_rules_header != null:
		_wizard_rules_header.text = I18nServiceScript.t("wizard.setup.rules_header")
	if _wizard_round_mode_opt != null and _wizard_round_mode_opt.item_count >= 4:
		_wizard_round_mode_opt.set_item_text(0, I18nServiceScript.t("wizard.setup.rm_full"))
		_wizard_round_mode_opt.set_item_text(1, I18nServiceScript.t("wizard.setup.rm_short_10"))
		_wizard_round_mode_opt.set_item_text(2, I18nServiceScript.t("wizard.setup.rm_fast_5"))
		_wizard_round_mode_opt.set_item_text(3, I18nServiceScript.t("wizard.setup.rm_custom"))
	for r_id in _wizard_rule_checks.keys():
		var chk: CheckBox = _wizard_rule_checks[r_id]
		if chk != null and _wizard_rule_keys.has(r_id):
			chk.text = I18nServiceScript.t(str(_wizard_rule_keys[r_id]))
	_refresh_wizard_conflict_banner()

func _refresh_tunnel_i18n() -> void:
	if _tunnel_protocol_label != null:
		_tunnel_protocol_label.text = I18nServiceScript.t("ui.lobby.tunnel_protocol_lbl")
	if _tunnel_protocol_option != null and _tunnel_protocol_option.item_count >= 3:
		_tunnel_protocol_option.set_item_text(0, I18nServiceScript.t("ui.lobby.tunnel_proto_http2"))
		_tunnel_protocol_option.set_item_text(1, I18nServiceScript.t("ui.lobby.tunnel_proto_auto"))
		_tunnel_protocol_option.set_item_text(2, I18nServiceScript.t("ui.lobby.tunnel_proto_quic"))
	if _tunnel_uni_hint_label != null:
		_tunnel_uni_hint_label.text = I18nServiceScript.t("ui.lobby.uni_wifi_hint")
	if online_tunnel_toggle_btn != null:
		online_tunnel_toggle_btn.text = I18nServiceScript.t("ui.lobby.tunnel_toggle_open") if _online_tunnel_expanded else I18nServiceScript.t("ui.lobby.tunnel_toggle_closed")
	if tunnel_toggle_btn != null and _tunnel_mgr != null:
		tunnel_toggle_btn.text = I18nServiceScript.t("ui.lobby.tunnel_stop") if _tunnel_mgr.is_running() else I18nServiceScript.t("ui.lobby.tunnel_start")

func _sync_setup_ui_for_selected_game() -> void:
	_ensure_wizard_rules_setup_panel()
	var is_wiz := (_selected_game_id == "wizard")
	var modes_card := get_node_or_null(_CS_BASE + "/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/ModesCard") as Control
	var rules_card := get_node_or_null(_CS_BASE + "/PlayTab/MatchSetupView/Columns/SetupPanel/SetupOuter/SetupScroll/SetupBox/ModesRulesSplit/RulesCard") as Control
	if modes_card != null:
		modes_card.visible = not is_wiz
	if rules_card != null:
		rules_card.visible = not is_wiz
	if _wizard_modes_card != null:
		_wizard_modes_card.visible = is_wiz
	if _wizard_rules_card != null:
		_wizard_rules_card.visible = is_wiz

	_populate_skin_option(_selected_game_id)
	_refresh_wizard_deck_skin_opt()
	_update_3d_preview()

	if player_count_spin != null:
		_syncing_counts = true
		if is_wiz:
			player_count_spin.min_value = 3
			player_count_spin.max_value = 6
			var cur_p := clampi(int(player_count_spin.value), 3, 6)
			player_count_spin.value = float(cur_p)
			if human_count_spin != null and bot_count_spin != null:
				var h := clampi(int(human_count_spin.value), 1, cur_p)
				human_count_spin.value = float(h)
				bot_count_spin.value = float(cur_p - h)
		else:
			player_count_spin.min_value = 2
			player_count_spin.max_value = 32
		_syncing_counts = false
	if is_wiz:
		_refresh_wizard_setup_texts()

func _gather_wizard_rules_dict() -> Dictionary:
	var d := WizardHouseRulesScript.get_defaults()
	for k in _wizard_rule_checks.keys():
		var chk: CheckBox = _wizard_rule_checks[k]
		if chk != null:
			d[k] = chk.button_pressed
	if _wizard_round_mode_opt != null:
		d["round_mode"] = _get_selected_meta(_wizard_round_mode_opt, "full")
	if _wizard_custom_rounds_spin != null:
		d["custom_rounds"] = int(_wizard_custom_rounds_spin.value)
	return d

func _refresh_wizard_conflict_banner() -> void:
	if _wizard_conflict_banner == null or _wizard_conflict_label == null:
		return
	var conflicts: Array[Dictionary] = WizardHouseRulesScript.detect_conflicts(_gather_wizard_rules_dict())
	if conflicts.is_empty():
		_wizard_conflict_banner.visible = false
		_wizard_conflict_label.text = ""
		return
	var msgs: Array[String] = []
	for c in conflicts:
		var prefix := I18nServiceScript.t("wizard.setup.conflict_prefix") if str(c.get("severity", "")) == "conflict" else I18nServiceScript.t("wizard.setup.hint_prefix")
		var msg_key := str(c.get("message_key", ""))
		var txt := I18nServiceScript.t(msg_key)
		if txt == msg_key:
			txt = str(c.get("fallback", msg_key))
		msgs.append(prefix + txt)
	_wizard_conflict_label.text = "\n".join(msgs)
	_wizard_conflict_banner.visible = true

func _build_wizard_rules_summary_list() -> Array[String]:
	var d := _gather_wizard_rules_dict()
	var summary: Array[String] = []
	var rm := str(d.get("round_mode", "full"))
	if rm != "full":
		summary.append(I18nServiceScript.t("wizard.setup.sum_rounds_fmt", { "mode": rm }))
	if bool(d.get("forbidden_bid_sum", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_forbidden"))
	if bool(d.get("jester_last_wins", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_jester_last"))
	if bool(d.get("wizard_last_wins", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_wizard_last"))
	if bool(d.get("secret_bidding", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_secret"))
	if bool(d.get("blind_first_round", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_blind"))
	if bool(d.get("wizard_trump_allow_none", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_wiz_none"))
	if bool(d.get("no_trump_game", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_no_trump"))
	if bool(d.get("double_zero_bonus", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_double_zero"))
	if bool(d.get("manual_trick_advance", false)):
		summary.append(I18nServiceScript.t("wizard.setup.sum_manual"))
	if summary.is_empty():
		summary.append(I18nServiceScript.t("wizard.setup.sum_official"))
	return summary
