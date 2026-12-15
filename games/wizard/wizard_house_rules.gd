# wizard_house_rules.gd
# Combinable House Rules Configuration, Sanitization & Conflict Detector for Zauber-Stiche
class_name WizardHouseRules
extends RefCounted

const VALID_ROUND_MODES: Array[String] = ["full", "short_10", "fast_5", "custom"]

var forbidden_bid_sum: bool = false
var jester_last_wins: bool = false
var wizard_last_wins: bool = false
var round_mode: String = "full"
var custom_rounds: int = 10
var secret_bidding: bool = false
var blind_first_round: bool = false
var wizard_trump_allow_none: bool = false
var no_trump_game: bool = false
var double_zero_bonus: bool = false
var manual_trick_advance: bool = false

# Resolved effective flags after conflict resolution
var effective_forbidden_bid_sum: bool = false
var effective_wizard_trump_allow_none: bool = false

static func get_defaults() -> Dictionary:
	return {
		"forbidden_bid_sum": false,
		"jester_last_wins": false,
		"wizard_last_wins": false,
		"round_mode": "full",
		"custom_rounds": 10,
		"secret_bidding": false,
		"blind_first_round": false,
		"wizard_trump_allow_none": false,
		"no_trump_game": false,
		"double_zero_bonus": false,
		"manual_trick_advance": false
	}

static func sanitize(raw: Dictionary) -> Dictionary:
	var d := get_defaults()
	if raw.is_empty():
		return d
	d["forbidden_bid_sum"] = bool(raw.get("forbidden_bid_sum", false))
	d["jester_last_wins"] = bool(raw.get("jester_last_wins", false))
	d["wizard_last_wins"] = bool(raw.get("wizard_last_wins", false))
	var rm := str(raw.get("round_mode", "full")).strip_edges().to_lower()
	d["round_mode"] = rm if rm in VALID_ROUND_MODES else "full"
	d["custom_rounds"] = clampi(int(raw.get("custom_rounds", 10)), 1, 20)
	d["secret_bidding"] = bool(raw.get("secret_bidding", false))
	d["blind_first_round"] = bool(raw.get("blind_first_round", false))
	d["wizard_trump_allow_none"] = bool(raw.get("wizard_trump_allow_none", false))
	d["no_trump_game"] = bool(raw.get("no_trump_game", false))
	d["double_zero_bonus"] = bool(raw.get("double_zero_bonus", false))
	d["manual_trick_advance"] = bool(raw.get("manual_trick_advance", false))
	return d

static func detect_conflicts(raw: Dictionary) -> Array[Dictionary]:
	var cfg := sanitize(raw)
	var conflicts: Array[Dictionary] = []

	if bool(cfg["secret_bidding"]) and bool(cfg["forbidden_bid_sum"]):
		conflicts.append({
			"id": "secret_plus_forbidden_bid",
			"severity": "conflict",
			"message_key": "wizard.conflict.secret_forbidden",
			"fallback": "Verdeckte Ansage & Verbotene Ansage stehen im Konflikt (kein letzter Ansager). „Verbotene Ansage“ wird automatisch ignoriert."
		})

	if bool(cfg["no_trump_game"]) and bool(cfg["wizard_trump_allow_none"]):
		conflicts.append({
			"id": "notrump_plus_wizard_none",
			"severity": "info",
			"message_key": "wizard.conflict.notrump_allow_none",
			"fallback": "„Ohne Trumpf“ ist aktiv — die Zauberer-Trumpfwahl entfällt automatisch."
		})

	return conflicts

func _init(raw: Dictionary = {}) -> void:
	apply_config(raw)

func apply_config(raw: Dictionary) -> void:
	var cfg := sanitize(raw)
	forbidden_bid_sum = bool(cfg["forbidden_bid_sum"])
	jester_last_wins = bool(cfg["jester_last_wins"])
	wizard_last_wins = bool(cfg["wizard_last_wins"])
	round_mode = str(cfg["round_mode"])
	custom_rounds = int(cfg["custom_rounds"])
	secret_bidding = bool(cfg["secret_bidding"])
	blind_first_round = bool(cfg["blind_first_round"])
	wizard_trump_allow_none = bool(cfg["wizard_trump_allow_none"])
	no_trump_game = bool(cfg["no_trump_game"])
	double_zero_bonus = bool(cfg["double_zero_bonus"])
	manual_trick_advance = bool(cfg["manual_trick_advance"])

	effective_forbidden_bid_sum = forbidden_bid_sum and (not secret_bidding)
	effective_wizard_trump_allow_none = wizard_trump_allow_none and (not no_trump_game)

func to_dict() -> Dictionary:
	return {
		"forbidden_bid_sum": forbidden_bid_sum,
		"jester_last_wins": jester_last_wins,
		"wizard_last_wins": wizard_last_wins,
		"round_mode": round_mode,
		"custom_rounds": custom_rounds,
		"secret_bidding": secret_bidding,
		"blind_first_round": blind_first_round,
		"wizard_trump_allow_none": wizard_trump_allow_none,
		"no_trump_game": no_trump_game,
		"double_zero_bonus": double_zero_bonus,
		"manual_trick_advance": manual_trick_advance
	}
