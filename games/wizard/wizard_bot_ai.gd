# wizard_bot_ai.gd
# Zero-Cheat Tactical Bot AI for Zauber-Stiche (uses ONLY filtered player_view)
class_name WizardBotAi
extends RefCounted

const WizardRulesScript = preload("res://games/wizard/wizard_rules.gd")

func choose_trump(player_view: Dictionary, allow_none: bool = false, _difficulty: String = "normal") -> String:
	var hand: Array = player_view.get("my_hand", player_view.get("hand", []))
	var suit_scores := { "blue": 0.0, "green": 0.0, "red": 0.0, "yellow": 0.0 }
	var best_suit := "blue"
	var best_score := -1.0

	for c in hand:
		if not (c is Dictionary):
			continue
		if bool(c.get("masked", false)):
			continue
		var col := str(c.get("color", ""))
		var val := str(c.get("value", ""))
		if suit_scores.has(col):
			var num := int(val)
			suit_scores[col] += 10.0 + float(num)

	for s in WizardRulesScript.SUITS:
		if float(suit_scores[s]) > best_score:
			best_score = float(suit_scores[s])
			best_suit = s

	if allow_none and best_score < 16.0:
		return "none"
	return best_suit

func choose_bid(player_view: Dictionary, difficulty: String = "normal") -> int:
	var round_num := maxi(1, int(player_view.get("round_number", 1)))
	var trump := str(player_view.get("trump_suit", ""))
	var forbidden := int(player_view.get("forbidden_bid", -1))
	var players_arr: Array = player_view.get("players", [])
	var player_count := maxi(3, players_arr.size())
	var blind_r1 := bool(player_view.get("blind_first_round", false)) and round_num == 1

	var est := 0.0
	if blind_r1:
		# Estimate win chance of our own unseen card purely from visible opponent cards
		var opp_vis: Dictionary = player_view.get("opponent_visible_cards", {})
		var opp_has_wizard := false
		var opp_max_trump := 0
		var opp_max_color := 0
		var opp_jesters := 0
		for k in opp_vis.keys():
			var oc: Variant = opp_vis[k]
			if not (oc is Dictionary):
				continue
			var ov := str(oc.get("value", ""))
			var ocol := str(oc.get("color", ""))
			if ov == "wizard":
				opp_has_wizard = true
			elif ov == "jester":
				opp_jesters += 1
			else:
				var n := int(ov)
				if not trump.is_empty() and ocol == trump:
					opp_max_trump = maxi(opp_max_trump, n)
				else:
					opp_max_color = maxi(opp_max_color, n)
		if opp_has_wizard:
			est = 0.0
		elif opp_max_trump >= 10:
			est = 0.15
		elif opp_jesters == opp_vis.size() and opp_vis.size() > 0:
			est = 0.85
		elif opp_max_trump > 0:
			est = 0.30
		elif opp_max_color <= 6:
			est = 0.65
		else:
			est = 0.35
	else:
		var hand: Array = player_view.get("my_hand", player_view.get("hand", []))
		for c in hand:
			if not (c is Dictionary) or bool(c.get("masked", false)):
				continue
			var col := str(c.get("color", ""))
			var val := str(c.get("value", ""))
			if val == "wizard":
				est += 0.95
			elif val == "jester":
				est += 0.02
			else:
				var num := int(val)
				if not trump.is_empty() and col == trump:
					if num >= 11:
						est += 0.85
					elif num >= 8:
						est += 0.62
					elif num >= 4:
						est += 0.40
					else:
						est += 0.22
				else:
					if num == 13:
						est += 0.58 if player_count <= 4 else 0.42
					elif num >= 11:
						est += 0.38 if player_count <= 4 else 0.26
					elif num >= 9:
						est += 0.16

	if difficulty == "easy":
		est *= 0.9

	var target := clampi(int(round(est)), 0, round_num)
	if target == forbidden:
		if target + 1 <= round_num and target + 1 != forbidden:
			return target + 1
		if target - 1 >= 0 and target - 1 != forbidden:
			return target - 1
	return target

func _card_strength_rank(card: Dictionary, trump: String, lead_suit: String) -> int:
	var val := str(card.get("value", ""))
	var col := str(card.get("color", ""))
	if val == "wizard":
		return 1000
	if val == "jester":
		return 0
	var num := int(val)
	if not trump.is_empty() and col == trump:
		return 500 + num
	if not lead_suit.is_empty() and col == lead_suit:
		return 200 + num
	return num

func choose_card(player_view: Dictionary, difficulty: String = "normal") -> String:
	var hand: Array = player_view.get("my_hand", player_view.get("hand", []))
	var playable: Array[Dictionary] = []
	for c in hand:
		if c is Dictionary and bool(c.get("playable", true)):
			playable.append(c)

	if playable.is_empty():
		return ""
	if playable.size() == 1:
		return str(playable[0].get("id", playable[0].get("uid", "")))

	var trump := str(player_view.get("trump_suit", ""))
	var lead_suit := str(player_view.get("lead_suit", ""))
	var trick: Array = player_view.get("current_trick", [])
	var house_rules: Dictionary = player_view.get("house_rules", {})
	var my_bid := int(player_view.get("my_bid", 0))
	var my_won := int(player_view.get("my_tricks_won", 0))
	var need_tricks := my_won < my_bid

	if difficulty == "easy":
		return str(playable[0].get("id", playable[0].get("uid", "")))

	# Evaluate which playable cards would currently take the lead in the trick
	var winning_choices: Array[Dictionary] = []
	var losing_choices: Array[Dictionary] = []
	for c in playable:
		var sim_trick := trick.duplicate(true)
		sim_trick.append({ "player_id": "__bot__", "seat": 99, "card": c })
		var res: Dictionary = WizardRulesScript.determine_trick_winner(sim_trick, trump, house_rules)
		if int(res.get("winner_index", -1)) == sim_trick.size() - 1:
			winning_choices.append(c)
		else:
			losing_choices.append(c)

	if need_tricks:
		if not winning_choices.is_empty():
			# Pick the cheapest winning card (save Wizards / 13s if lower trump/suit suffices)
			var best := winning_choices[0]
			var best_rank := _card_strength_rank(best, trump, lead_suit)
			for c in winning_choices:
				var r := _card_strength_rank(c, trump, lead_suit)
				if r < best_rank:
					best_rank = r
					best = c
			return str(best.get("id", best.get("uid", "")))
		# Can't win right now -> dump weakest card (keep strong cards for later)
		var dump := playable[0]
		var dump_rank := _card_strength_rank(dump, trump, lead_suit)
		for c in playable:
			var r := _card_strength_rank(c, trump, lead_suit)
			if r < dump_rank:
				dump_rank = r
				dump = c
		return str(dump.get("id", dump.get("uid", "")))

	# Already at or above bid -> avoid winning!
	if not losing_choices.is_empty():
		# Prefer Jester or highest losing non-wizard card to shed danger
		var safe := losing_choices[0]
		var safe_rank := _card_strength_rank(safe, trump, lead_suit)
		for c in losing_choices:
			var val := str(c.get("value", ""))
			if val == "jester":
				safe = c
				break
			var r := _card_strength_rank(c, trump, lead_suit)
			if r > safe_rank:
				safe_rank = r
				safe = c
		return str(safe.get("id", safe.get("uid", "")))

	# Forced to win -> pick weakest winning card
	var fallback := playable[0]
	var fb_rank := _card_strength_rank(fallback, trump, lead_suit)
	for c in playable:
		var r := _card_strength_rank(c, trump, lead_suit)
		if r < fb_rank:
			fb_rank = r
			fallback = c
	return str(fallback.get("id", fallback.get("uid", "")))
