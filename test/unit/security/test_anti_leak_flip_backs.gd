# test_anti_leak_flip_backs.gd
# TDD Security Test Suite: Flip! Visible Opponent Card Backs Without Active-Side or UID Leaks
extends GutTest

const UNO_CARTRIDGE_PATH = "res://games/uno/uno_cartridge.gd"
const ANTI_LEAK_PATH = "res://core/security/anti_leak_filter.gd"

func _make_flip_match(active_side: String = "light") -> RefCounted:
	var cart = load(UNO_CARTRIDGE_PATH).new()
	var players: Array[Dictionary] = [
		{ "player_id": "p0", "seat": 0, "name": "Marvin", "is_bot": false },
		{ "player_id": "p1", "seat": 1, "name": "Lena", "is_bot": false }
	]
	cart.init_match("match_flip_sec", players, { "expansion_flip": true }, 4242)
	cart.debug_set_state({
		"active_side": active_side,
		"top_discard": {
			"id": "top_1", "uid": "top_1",
			"color": "red" if active_side == "light" else "pink",
			"value": "5",
			"light_color": "red", "light_value": "5",
			"dark_color": "pink", "dark_value": "7"
		},
		"player_hands": {
			"p0": [
				{ "id": "secret_p0_1", "uid": "secret_p0_1", "color": "blue", "value": "3", "light_color": "blue", "light_value": "3", "dark_color": "teal", "dark_value": "+5" }
			],
			"p1": [
				{ "id": "secret_p1_a", "uid": "secret_p1_a", "color": "green", "value": "9", "light_color": "green", "light_value": "9", "dark_color": "purple", "dark_value": "skip_all" },
				{ "id": "secret_p1_b", "uid": "secret_p1_b", "color": "yellow", "value": "2", "light_color": "yellow", "light_value": "2", "dark_color": "orange", "dark_value": "draw_five" }
			]
		}
	})
	return cart

func test_flip_light_side_exposes_dark_opponent_backs_only() -> void:
	var game = _make_flip_match("light")
	var pub: Dictionary = game.get_public_state()
	var p_list: Array = pub.get("players", [])
	assert_eq(p_list.size(), 2)

	var p1_sum: Dictionary = p_list[1]
	assert_has(p1_sum, "visible_backs", "Flip! mode must include visible_backs for opponent hand")
	var backs: Array = p1_sum["visible_backs"]
	assert_eq(backs.size(), 2, "Must expose ALL cards' opposite-side backs (2 cards)")

	assert_eq(backs[0]["color"], "purple")
	assert_eq(backs[0]["value"], "skip_all")
	assert_eq(backs[0]["side"], "dark")
	assert_eq(backs[1]["color"], "orange")
	assert_eq(backs[1]["value"], "draw_five")
	assert_eq(backs[1]["side"], "dark")

	# Anti-leak: must NEVER include active light side or UIDs
	var raw_json := JSON.stringify(pub)
	assert_false(raw_json.contains("secret_p1_a"), "Must never leak opponent card id/uid")
	assert_false(raw_json.contains("secret_p1_b"), "Must never leak opponent card id/uid")
	for b in backs:
		assert_does_not_have(b, "id")
		assert_does_not_have(b, "uid")
		assert_does_not_have(b, "light_color")
		assert_does_not_have(b, "light_value")

func test_flip_dark_side_exposes_light_opponent_backs_only() -> void:
	var game = _make_flip_match("dark")
	var pub: Dictionary = game.get_public_state()
	var p1_sum: Dictionary = pub["players"][1]
	var backs: Array = p1_sum.get("visible_backs", [])
	assert_eq(backs.size(), 2)
	assert_eq(backs[0]["color"], "green")
	assert_eq(backs[0]["value"], "9")
	assert_eq(backs[0]["side"], "light")

func test_classic_mode_never_exposes_visible_backs() -> void:
	var cart = load(UNO_CARTRIDGE_PATH).new()
	var players: Array[Dictionary] = [
		{ "player_id": "p0", "seat": 0, "name": "Marvin", "is_bot": false },
		{ "player_id": "p1", "seat": 1, "name": "Lena", "is_bot": false }
	]
	cart.init_match("match_classic", players, { "expansion_flip": false }, 1234)
	cart.start_round()
	var pub: Dictionary = cart.get_public_state()
	for p in pub["players"]:
		var backs: Array = p.get("visible_backs", [])
		assert_eq(backs.size(), 0, "Classic mode must NOT expose opponent card faces or backs")

func test_flip_large_hand_25_cards_exposes_all_backs_without_draw_pile_leak() -> void:
	var cart = load(UNO_CARTRIDGE_PATH).new()
	var players: Array[Dictionary] = [
		{ "player_id": "p0", "seat": 0, "name": "Marvin", "is_bot": false },
		{ "player_id": "p1", "seat": 1, "name": "Lena", "is_bot": false }
	]
	cart.init_match("match_flip_25", players, { "expansion_flip": true }, 999)
	var big_hand: Array = []
	for i in range(25):
		big_hand.append({
			"id": "big_%d" % i, "uid": "big_%d" % i,
			"color": "red", "value": str(i % 9),
			"light_color": "red", "light_value": str(i % 9),
			"dark_color": "teal", "dark_value": str((i + 1) % 9)
		})
	cart.debug_set_state({
		"active_side": "light",
		"player_hands": { "p0": [], "p1": big_hand }
	})
	var pub: Dictionary = cart.get_public_state()
	assert_eq(pub["players"][1]["visible_backs"].size(), 25, "All 25 opponent Flip! backs must be visible")
	assert_does_not_have(pub, "draw_pile")
