# test_wizard_bot_ai.gd
# TDD Test Suite: Zero-Cheat Wizard Bot AI (uses ONLY player_view)
extends GutTest

const CARTRIDGE_PATH = "res://games/wizard/wizard_cartridge.gd"
const BOT_AI_PATH = "res://games/wizard/wizard_bot_ai.gd"

func test_bot_uses_only_player_view_and_respects_forbidden_bid_and_blind_round() -> void:
	var ai = load(BOT_AI_PATH).new()
	assert_not_null(ai, "WizardBotAi script must exist")

	# Strong hand in blue -> chooses blue trump
	var view_trump := {
		"my_hand": [
			{ "id": "b13", "color": "blue", "value": "13", "playable": true },
			{ "id": "b11", "color": "blue", "value": "11", "playable": true },
			{ "id": "r2", "color": "red", "value": "2", "playable": true }
		],
		"round_number": 3
	}
	assert_eq(ai.choose_trump(view_trump, false, "tactical"), "blue")

	# Bidding respects forbidden_bid
	var view_forb := {
		"round_number": 1,
		"trump_suit": "red",
		"forbidden_bid": 1,
		"blind_first_round": false,
		"players": [0, 1, 2, 3],
		"my_hand": [{ "id": "w1", "color": "wild", "value": "wizard", "playable": true }]
	}
	var chosen_bid: int = ai.choose_bid(view_forb, "tactical")
	assert_ne(chosen_bid, 1, "Bot must never choose forbidden_bid")
	assert_gte(chosen_bid, 0)
	assert_lte(chosen_bid, 1)

	# Blind round 1: bot cannot see own card (masked), estimates purely from opponent_visible_cards
	var view_blind_high_opp := {
		"round_number": 1,
		"trump_suit": "green",
		"forbidden_bid": -1,
		"blind_first_round": true,
		"players": [0, 1, 2, 3],
		"my_hand": [{ "id": "hidden", "masked": true, "blind_own": true, "playable": true }],
		"opponent_visible_cards": {
			"1": { "color": "wild", "value": "wizard" },
			"2": { "color": "green", "value": "12" },
			"3": { "color": "blue", "value": "10" }
		}
	}
	assert_eq(ai.choose_bid(view_blind_high_opp, "tactical"), 0, "Seeing opponent Wizard in blind R1 must bias bot to bid 0")

	# Playing: when bot still needs tricks (won < bid), plays winning card over losing card
	var view_play_win := {
		"trump_suit": "red",
		"lead_suit": "blue",
		"my_bid": 2,
		"my_tricks_won": 0,
		"current_trick": [
			{ "seat": 1, "card": { "color": "blue", "value": "8" }, "is_winning": true }
		],
		"my_hand": [
			{ "id": "b3", "color": "blue", "value": "3", "playable": true },
			{ "id": "b11", "color": "blue", "value": "11", "playable": true },
			{ "id": "jes", "color": "wild", "value": "jester", "playable": true }
		]
	}
	assert_eq(ai.choose_card(view_play_win, "tactical"), "b11", "Bot needing tricks should win with b11")

	# Playing: when bot already reached bid (won >= bid), ducks with jester or low card
	var view_play_duck := view_play_win.duplicate(true)
	view_play_duck["my_bid"] = 1
	view_play_duck["my_tricks_won"] = 1
	var duck_id: String = ai.choose_card(view_play_duck, "tactical")
	assert_true(duck_id in ["b3", "jes"], "Bot at target bid should duck instead of playing b11")

func test_bot_only_full_match_completes_without_errors() -> void:
	var game = load(CARTRIDGE_PATH).new()
	var players: Array[Dictionary] = []
	for i in range(4):
		players.append({ "player_id": "bot_%d" % i, "name": "Bot %d" % i, "seat": i, "is_bot": true })
	game.init_match("m_bots", players, { "round_mode": "fast_5", "forbidden_bid_sum": true }, 31415)
	game.start_round()

	var guard := 0
	while not game.is_match_over() and guard < 1500:
		guard += 1
		var pid: String = game.get_active_player_id()
		var act: Dictionary = game.get_bot_action(pid, "tactical")
		var res: Dictionary = game.handle_action(pid, act)
		assert_true(bool(res.get("success", false)), "Bot action %s failed: %s" % [str(act), str(res.get("error", ""))])

	assert_true(game.is_match_over())
