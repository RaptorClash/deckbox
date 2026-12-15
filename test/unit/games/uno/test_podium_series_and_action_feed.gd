# test_podium_series_and_action_feed.gd
# TDD Test Suite: In-Game Podium, Round Highlights, Series Standings, Rematch Ready, Action Feed & Leave Guard
extends GutTest

const UNO_GAME_SCENE = preload("res://games/uno/ui/uno_game.tscn")
const WS_HOST_SCRIPT = preload("res://core/network/ws_host.gd")

func test_podium_standings_ranking_and_tiebreakers() -> void:
	var game = UNO_GAME_SCENE.instantiate()
	add_child_autofree(game)
	await get_tree().process_frame

	var players := [
		{ "player_id": "p0", "seat": 0, "name": "Alice", "eliminated": false },
		{ "player_id": "p1", "seat": 1, "name": "Bob", "eliminated": false },
		{ "player_id": "p2", "seat": 2, "name": "Cara", "eliminated": false },
		{ "player_id": "p3", "seat": 3, "name": "Dan", "eliminated": true }
	]
	var round_res := {
		"winner_player_id": "p2",
		"score_earned": 120,
		"placements": ["p2", "p0"]
	}
	var hand_counts := { "p0": 2, "p1": 2, "p2": 0, "p3": 14 }
	var standings: Array = game.compute_podium_standings(players, round_res, hand_counts, {})
	assert_eq(standings.size(), 4)
	assert_eq(str(standings[0]["player_id"]), "p2", "1st place must be winner/first placement")
	assert_eq(int(standings[0]["rank"]), 1)
	assert_true(bool(standings[0]["is_winner"]))
	assert_eq(str(standings[1]["player_id"]), "p0", "2nd place follows placements array")
	assert_eq(int(standings[1]["rank"]), 2)
	assert_eq(str(standings[2]["player_id"]), "p1", "Non-eliminated player ahead of eliminated")
	assert_eq(str(standings[3]["player_id"]), "p3", "Eliminated player must rank last")
	assert_true(bool(standings[3]["eliminated"]))

	# 2-player round boundary
	var two_p := [
		{ "player_id": "a", "seat": 0, "name": "A" },
		{ "player_id": "b", "seat": 1, "name": "B" }
	]
	var two_standings: Array = game.compute_podium_standings(two_p, { "winner_player_id": "b", "score_earned": 45 }, { "a": 5, "b": 0 }, {})
	assert_eq(two_standings.size(), 2)
	assert_eq(str(two_standings[0]["player_id"]), "b")
	assert_eq(str(two_standings[1]["player_id"]), "a")

func test_round_highlights_and_zero_metric_safety() -> void:
	var game = UNO_GAME_SCENE.instantiate()
	add_child_autofree(game)
	await get_tree().process_frame

	var players := [
		{ "player_id": "p0", "name": "Du" },
		{ "player_id": "p1", "name": "Bot 1" }
	]
	# Empty/zero metrics must never divide by zero or crash
	var empty_hl: Array = game.compute_round_highlights({}, players, { "winner_player_id": "p0", "score_earned": 50 })
	assert_true(empty_hl is Array)

	var metrics := {
		"p0": { "draws": 1, "action_cards": 1, "turn_time_ms": 1400, "turn_count": 4 },
		"p1": { "draws": 8, "action_cards": 5, "turn_time_ms": 9200, "turn_count": 4 }
	}
	var hl: Array = game.compute_round_highlights(metrics, players, { "winner_player_id": "p0", "score_earned": 80 })
	assert_between(hl.size(), 1, 2, "Should emit 1 to 2 highlights when metrics are active")
	for h in hl:
		assert_true(h is Dictionary)
		assert_false(str(h.get("title", "")).is_empty())
		assert_false(str(h.get("player_name", "")).is_empty())

func test_series_standings_accumulation_and_hub_reset() -> void:
	var game = UNO_GAME_SCENE.instantiate()
	add_child_autofree(game)
	await get_tree().process_frame

	var players := [
		{ "player_id": "p0", "name": "Du" },
		{ "player_id": "p1", "name": "Bot 1" }
	]
	game.record_series_round({ "winner_player_id": "p0", "score_earned": 75 }, players)
	game.record_series_round({ "winner_player_id": "p1", "score_earned": 40 }, players)
	game.record_series_round({ "winner_player_id": "p0", "score_earned": 55 }, players)

	var series: Dictionary = game.get_series_standings()
	assert_eq(int(series["p0"]["wins"]), 2)
	assert_eq(int(series["p0"]["points"]), 130)
	assert_eq(int(series["p1"]["wins"]), 1)
	assert_eq(int(series["p1"]["points"]), 40)

	game.reset_series_standings()
	assert_true(game.get_series_standings().is_empty(), "Series standings must reset on Hub return")

func test_rematch_ready_tracking_and_ws_host_validation() -> void:
	var game = UNO_GAME_SCENE.instantiate()
	add_child_autofree(game)
	await get_tree().process_frame

	var players := [
		{ "player_id": "p0", "name": "Host", "is_bot": false },
		{ "player_id": "ws_2", "name": "Handy", "is_bot": false, "is_remote": true },
		{ "player_id": "p2", "name": "Bot 1", "is_bot": true }
	]
	game.init_rematch_ready(players)
	var st0: Dictionary = game.get_rematch_status()
	assert_eq(int(st0["total_count"]), 3)
	assert_eq(int(st0["ready_count"]), 1, "Bots are auto-ready")
	assert_false(bool(st0["all_humans_ready"]))

	game.set_player_rematch_ready("p0", true)
	assert_false(bool(game.get_rematch_status()["all_humans_ready"]))
	game.set_player_rematch_ready("ws_2", true)
	var st1: Dictionary = game.get_rematch_status()
	assert_eq(int(st1["ready_count"]), 3)
	assert_true(bool(st1["all_humans_ready"]))

	# Disconnect cleanup
	game.set_player_rematch_ready("ws_2", false)
	game.remove_rematch_player("ws_2")
	var st2: Dictionary = game.get_rematch_status()
	assert_eq(int(st2["total_count"]), 2)
	assert_true(bool(st2["all_humans_ready"]))

	# WsHost validation against connected peer sessions
	var ws = WS_HOST_SCRIPT.new()
	ws.register_client_session(7, "ws_2", "player", "tok_abc")
	var ok_res: Dictionary = ws.validate_rematch_ready_from_peer(7, { "ready": true })
	assert_true(bool(ok_res.get("valid", false)))
	assert_eq(str(ok_res.get("player_id", "")), "ws_2")
	assert_true(bool(ok_res.get("ready", false)))

	var bad_res: Dictionary = ws.validate_rematch_ready_from_peer(999, { "ready": true })
	assert_false(bool(bad_res.get("valid", true)), "Unknown peer must be rejected")

func test_action_feed_ring_buffer_auto_fade_and_sanitization() -> void:
	var game = UNO_GAME_SCENE.instantiate()
	add_child_autofree(game)
	await get_tree().process_frame

	for i in range(36):
		game.push_action_feed("Zug %d\n\r\t[b]extra[/b]" % i, "play", 5.0)

	var hist: Array = game.get_action_feed_history()
	assert_eq(hist.size(), 30, "History buffer must cap at 30 entries")
	assert_false("\n" in str(hist[0]["text"]), "Action feed text must strip newlines")

	var toasts: Array = game.get_visible_action_toasts()
	assert_eq(toasts.size(), 3, "Visible toast feed must cap at 3 entries")

	game.tick_action_feed(5.5)
	assert_eq(game.get_visible_action_toasts().size(), 0, "Toasts must auto-fade after 5s")
	assert_eq(game.get_action_feed_history().size(), 30, "History remains accessible in drawer after toast fades")

func test_leave_confirm_guard_during_active_match_vs_round_over() -> void:
	var game = UNO_GAME_SCENE.instantiate()
	add_child_autofree(game)
	await get_tree().process_frame

	watch_signals(game)
	# Active round: clicking BackButton must show LeaveConfirmDialog and NOT emit back_requested
	game._on_back_button_pressed()
	var dlg := game.get_node_or_null("LeaveConfirmDialog") as Control
	assert_not_null(dlg, "LeaveConfirmDialog must exist in uno_game scene")
	assert_true(dlg.visible, "LeaveConfirmDialog must appear when leaving active match")
	assert_signal_not_emitted(game, "back_requested")

	# Confirming leave emits back_requested
	game.confirm_leave_to_hub()
	assert_signal_emitted(game, "back_requested")

	# When round is over: BackButton exits directly without modal
	var game2 = UNO_GAME_SCENE.instantiate()
	add_child_autofree(game2)
	await get_tree().process_frame
	game2.cartridge.round_over = true
	watch_signals(game2)
	game2._on_back_button_pressed()
	var dlg2 := game2.get_node_or_null("LeaveConfirmDialog") as Control
	if dlg2 != null:
		assert_false(dlg2.visible)
	assert_signal_emitted(game2, "back_requested")

func test_uno_game_podium_audio_and_feed_nodes_exist() -> void:
	var game = UNO_GAME_SCENE.instantiate()
	add_child_autofree(game)
	await get_tree().process_frame

	assert_not_null(game.get_node_or_null("RoundOverOverlay/RoundBox/PodiumRow"))
	assert_not_null(game.get_node_or_null("RoundOverOverlay/RoundBox/HighlightsRow"))
	assert_not_null(game.get_node_or_null("RoundOverOverlay/RoundBox/StandingsScroll/StandingsList"))
	assert_not_null(game.get_node_or_null("RoundOverOverlay/RoundBox/RematchReadyLabel"))
	assert_not_null(game.get_node_or_null("HudLayer/ActionFeedOverlay"))
	assert_not_null(game.get_node_or_null("HudLayer/ActionHistoryDrawer"))
	assert_not_null(game.get_node_or_null("HudLayer/TopRightControls/HistoryBtn"))
	assert_not_null(game.get_node_or_null("HudLayer/QuickSettingsDrawer/DrawerBox/SfxAudioRow"))
	assert_not_null(game.get_node_or_null("HudLayer/QuickSettingsDrawer/DrawerBox/MusicAudioRow"))
	assert_not_null(game.get_node_or_null("HudLayer/QuickSettingsDrawer/DrawerBox/ReducedMotionBtn"))
