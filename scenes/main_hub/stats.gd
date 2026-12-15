# scenes/main_hub/stats.gd
# Statistics dashboard displaying styled KPI cards, framed vector charts, and opponent history.
class_name StatsScreen extends Control

signal back_requested

const StatsServiceScript = preload("res://core/stats/stats_service.gd")
const VectorChartsScript = preload("res://core/stats/vector_charts.gd")
const UIThemeScript = preload("res://core/visuals/deckbox_ui_theme.gd")
const I18nServiceScript = preload("res://core/i18n/i18n_service.gd")

const GAME_DISPLAY_NAMES: Dictionary = {
	"uno": "Alle Ablegen!"
}

var _stats_svc: RefCounted

@onready var matches_card: PanelContainer = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/MatchesCard
@onready var wins_card: PanelContainer = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/WinsCard
@onready var winrate_card: PanelContainer = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/WinRateCard
@onready var streak_card: PanelContainer = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/StreakCard
@onready var playtime_card: PanelContainer = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/PlayTimeCard

@onready var matches_val: Label = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/MatchesCard/Box/Val
@onready var wins_val: Label = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/WinsCard/Box/Val
@onready var winrate_val: Label = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/WinRateCard/Box/Val
@onready var streak_val: Label = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/StreakCard/Box/Val
@onready var playtime_val: Label = $VBoxContainer/StatsScroll/StatsContent/SummaryRow/PlayTimeCard/Box/Val

@onready var donut_host: CenterContainer = $VBoxContainer/StatsScroll/StatsContent/ChartsRow/DonutPanel/DonutVBox/DonutBox
@onready var bar_host: CenterContainer = $VBoxContainer/StatsScroll/StatsContent/ChartsRow/BarPanel/BarVBox/BarBox
@onready var opponents_list: VBoxContainer = $VBoxContainer/StatsScroll/StatsContent/OpponentsPanel/OpponentsVBox/OpponentsScroll/OpponentsList

var _donut_chart: Control
var _bar_chart: Control
var _empty_stats_card: PanelContainer = null

var _active_style: String = "warm_slate"

func _ready() -> void:
	var prof_svc = load("res://core/profile/profile_service.gd").new()
	var prof = prof_svc.load_profile()
	_stats_svc = StatsServiceScript.new()
	_init_charts()
	_ensure_empty_stats_card()
	apply_ui_style(str(prof.get("ui_style", "warm_slate")))
	apply_language()
	resized.connect(apply_responsive_layout)
	apply_responsive_layout()

func apply_responsive_layout(target_size: Vector2 = Vector2.ZERO) -> void:
	var vp := target_size if (target_size.x > 0.0 and target_size.y > 0.0) else size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1020.0, 560.0)
	var summary := get_node_or_null("VBoxContainer/StatsScroll/StatsContent/SummaryRow") as GridContainer
	if summary != null:
		summary.columns = 5 if vp.x >= 960.0 else (3 if vp.x >= 620.0 else 2)
	var charts := get_node_or_null("VBoxContainer/StatsScroll/StatsContent/ChartsRow") as BoxContainer
	if charts != null:
		charts.vertical = vp.x < 920.0
	if _donut_chart != null:
		var d_sz := 170.0 if vp.x < 760.0 else 210.0
		_donut_chart.custom_minimum_size = Vector2(d_sz, d_sz)
	if _bar_chart != null:
		var bar_w := clampf(vp.x * 0.36 if vp.x >= 920.0 else vp.x - 80.0, 210.0, 380.0)
		var bar_h := 170.0 if vp.x < 760.0 else 210.0
		_bar_chart.custom_minimum_size = Vector2(bar_w, bar_h)

func apply_ui_style(style_id: String) -> void:
	_active_style = UIThemeScript.normalize_style_id(style_id)
	theme = UIThemeScript.create_theme(_active_style)
	_apply_kpi_card_styles()

func _set_rel_text(rel_path: String, key: String) -> void:
	var n = get_node_or_null(rel_path)
	if n != null and "text" in n:
		n.text = I18nServiceScript.t(key)

func apply_language() -> void:
	_set_rel_text("VBoxContainer/HeaderPanel/Header/Title", "stats.title")
	_set_rel_text("VBoxContainer/HeaderPanel/Header/RefreshButton", "stats.refresh")
	_set_rel_text("VBoxContainer/HeaderPanel/Header/BackButton", "stats.back")
	_set_rel_text("VBoxContainer/StatsScroll/StatsContent/SummaryRow/MatchesCard/Box/Title", "stats.matches")
	_set_rel_text("VBoxContainer/StatsScroll/StatsContent/SummaryRow/WinsCard/Box/Title", "stats.wins")
	_set_rel_text("VBoxContainer/StatsScroll/StatsContent/SummaryRow/WinRateCard/Box/Title", "stats.winrate")
	_set_rel_text("VBoxContainer/StatsScroll/StatsContent/SummaryRow/StreakCard/Box/Title", "stats.streak")
	_set_rel_text("VBoxContainer/StatsScroll/StatsContent/SummaryRow/PlayTimeCard/Box/Title", "stats.playtime")
	_set_rel_text("VBoxContainer/StatsScroll/StatsContent/ChartsRow/DonutPanel/DonutVBox/ChartTitle", "stats.donut_title")
	_set_rel_text("VBoxContainer/StatsScroll/StatsContent/ChartsRow/BarPanel/BarVBox/ChartTitle", "stats.bar_title")
	_set_rel_text("VBoxContainer/StatsScroll/StatsContent/OpponentsPanel/OpponentsVBox/OpponentsLabel", "stats.opponents_title")
	if _empty_stats_card != null:
		var lbl := _empty_stats_card.get_node_or_null("EmptyLbl") as Label
		if lbl != null:
			lbl.text = I18nServiceScript.t("empty.stats_hint")
	if _stats_svc != null:
		refresh_stats()

func _ensure_empty_stats_card() -> void:
	if _empty_stats_card != null:
		return
	var stats_content := get_node_or_null("VBoxContainer/StatsScroll/StatsContent") as VBoxContainer
	if stats_content == null:
		return
	_empty_stats_card = PanelContainer.new()
	_empty_stats_card.name = "EmptyStatsBanner"
	_empty_stats_card.visible = false
	var lbl := Label.new()
	lbl.name = "EmptyLbl"
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = I18nServiceScript.t("empty.stats_hint")
	_empty_stats_card.add_child(lbl)
	stats_content.add_child(_empty_stats_card)
	stats_content.move_child(_empty_stats_card, 0)

func _apply_kpi_card_styles() -> void:
	var pal := UIThemeScript.get_palette(_active_style)
	var card_accents = {
		matches_card: pal["accent_2"],
		wins_card: pal["good"],
		winrate_card: pal["accent"],
		streak_card: pal["warn"],
		playtime_card: pal["border_strong"]
	}
	for card in card_accents.keys():
		if card != null:
			var sb := UIThemeScript.make_card_panel(_active_style, false, 14)
			sb.border_color = card_accents[card]
			card.add_theme_stylebox_override("panel", sb)
	if _empty_stats_card != null:
		_empty_stats_card.add_theme_stylebox_override("panel", UIThemeScript.make_soft_panel(_active_style, true, 14))

func _init_charts() -> void:
	if donut_host and VectorChartsScript != null:
		_donut_chart = VectorChartsScript.DonutChart.new()
		_donut_chart.custom_minimum_size = Vector2(240, 230)
		donut_host.add_child(_donut_chart)

	if bar_host and VectorChartsScript != null:
		_bar_chart = VectorChartsScript.BarChart.new()
		_bar_chart.custom_minimum_size = Vector2(380, 230)
		bar_host.add_child(_bar_chart)

func refresh_stats() -> void:
	var summary = _stats_svc.get_summary_stats()

	var total_m = summary.get("total_matches", 0)
	if _empty_stats_card != null:
		_empty_stats_card.visible = (int(total_m) <= 0)
	var total_w = summary.get("total_wins", 0)
	var total_l = summary.get("total_losses", 0)
	var wr = summary.get("win_rate", 0.0)
	var cur_streak = summary.get("current_win_streak", 0)
	var best_streak = summary.get("best_win_streak", 0)
	var play_s = summary.get("total_play_time_seconds", 0)

	if matches_val:
		matches_val.text = str(total_m)
	if wins_val:
		wins_val.text = str(total_w)
	if winrate_val:
		winrate_val.text = "%.1f%%" % wr
	if streak_val:
		streak_val.text = I18nServiceScript.t("stats.streak_fmt", {"cur": cur_streak, "best": best_streak})
	if playtime_val:
		var mins = play_s / 60
		playtime_val.text = "%d min" % mins

	# Update Donut Chart
	if _donut_chart:
		_donut_chart.set("empty_label_1", I18nServiceScript.t("stats.donut_empty_1"))
		_donut_chart.set("empty_label_2", I18nServiceScript.t("stats.donut_empty_2"))
		_donut_chart.set("center_title", "%.0f%%" % wr)
		_donut_chart.set("center_subtitle", I18nServiceScript.t("stats.winrate").replace("📈 ", ""))
		_donut_chart.set("chart_data", [
			{"label": I18nServiceScript.t("stats.wins_short"), "value": float(total_w), "color": Color(0.22, 0.85, 0.48)},
			{"label": I18nServiceScript.t("stats.losses_short"), "value": float(total_l), "color": Color(0.92, 0.30, 0.34)}
		])

	# Update Bar Chart with games breakdown
	if _bar_chart:
		_bar_chart.set("empty_message", I18nServiceScript.t("stats.bar_empty"))
		var games: Dictionary = _stats_svc._data.get("games", {})
		var bar_data: Array = []
		if games.is_empty():
			bar_data.append({"label": I18nServiceScript.t("stats.game_uno"), "value": float(total_m), "color": Color(0.28, 0.72, 0.98)})
		else:
			for g_id in games:
				var m_count = float(games[g_id].get("total_matches", 0))
				var g_label = I18nServiceScript.t("stats.game_uno") if str(g_id).to_lower() == "uno" else str(GAME_DISPLAY_NAMES.get(str(g_id).to_lower(), str(g_id).to_upper()))
				bar_data.append({"label": g_label, "value": m_count, "color": Color(0.28, 0.72, 0.98)})
		_bar_chart.set("chart_data", bar_data)

	# Populate Opponents List
	if opponents_list:
		for child in opponents_list.get_children():
			opponents_list.remove_child(child)
			child.queue_free()

		var opps: Dictionary = _stats_svc._data.get("opponents", {})
		if opps.is_empty():
			var empty_lbl = Label.new()
			empty_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
			empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty_lbl.text = I18nServiceScript.t("stats.no_opponents")
			empty_lbl.modulate = Color(0.68, 0.75, 0.86)
			opponents_list.add_child(empty_lbl)
		else:
			for opp_id in opps:
				var opp = opps[opp_id]
				var pill = PanelContainer.new()
				pill.add_theme_stylebox_override("panel", UIThemeScript.make_glass_panel(Color(0.06, 0.09, 0.16, 0.85), Color(0.28, 0.72, 1.0, 0.25), 10, 8))
				var row = HBoxContainer.new()
				var lbl_id = Label.new()
				lbl_id.text = "Spieler " + str(opp.get("opponent_uuid", opp_id)).substr(0, 8) + "..."
				lbl_id.size_flags_horizontal = SIZE_EXPAND_FILL
				row.add_child(lbl_id)

				var lbl_stat = Label.new()
				lbl_stat.text = "%d Runden • %d Siege (%0.1f%%)" % [
					opp.get("matches_against", 0),
					opp.get("wins_against", 0),
					opp.get("win_rate", 0.0)
				]
				lbl_stat.add_theme_color_override("font_color", Color(0.75, 0.90, 1.0))
				row.add_child(lbl_stat)
				pill.add_child(row)
				opponents_list.add_child(pill)

func _on_back_pressed() -> void:
	back_requested.emit()

func _on_refresh_pressed() -> void:
	refresh_stats()
