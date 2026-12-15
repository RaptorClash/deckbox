# test_wizard_house_rules.gd
# TDD Test Suite: Wizard House Rules & Rule Conflict Detection
extends GutTest

const HR_PATH = "res://games/wizard/wizard_house_rules.gd"

func test_defaults_follow_official_rules() -> void:
	var hr_script = load(HR_PATH)
	assert_not_null(hr_script, "WizardHouseRules script must exist")
	var defaults: Dictionary = hr_script.get_defaults()
	assert_false(bool(defaults.get("forbidden_bid_sum", true)))
	assert_false(bool(defaults.get("jester_last_wins", true)))
	assert_false(bool(defaults.get("wizard_last_wins", true)))
	assert_eq(str(defaults.get("round_mode", "")), "full")
	assert_false(bool(defaults.get("secret_bidding", true)))
	assert_false(bool(defaults.get("blind_first_round", true)))
	assert_false(bool(defaults.get("wizard_trump_allow_none", true)))
	assert_false(bool(defaults.get("no_trump_game", true)))
	assert_false(bool(defaults.get("double_zero_bonus", true)))
	assert_false(bool(defaults.get("manual_trick_advance", true)))
	assert_eq(hr_script.detect_conflicts(defaults).size(), 0)

func test_detect_conflicts_identifies_incompatible_and_redundant_rules() -> void:
	var hr_script = load(HR_PATH)

	# Conflict: secret_bidding + forbidden_bid_sum
	var c1: Array = hr_script.detect_conflicts({
		"secret_bidding": true,
		"forbidden_bid_sum": true
	})
	assert_eq(c1.size(), 1)
	assert_eq(str(c1[0].get("severity", "")), "conflict")
	assert_eq(str(c1[0].get("id", "")), "secret_plus_forbidden_bid")

	# Info: no_trump_game + wizard_trump_allow_none
	var c2: Array = hr_script.detect_conflicts({
		"no_trump_game": true,
		"wizard_trump_allow_none": true
	})
	assert_eq(c2.size(), 1)
	assert_eq(str(c2[0].get("severity", "")), "info")

	# Compatible combination: blind_first_round + jester_last_wins + wizard_last_wins + double_zero_bonus + forbidden_bid_sum
	var c3: Array = hr_script.detect_conflicts({
		"blind_first_round": true,
		"jester_last_wins": true,
		"wizard_last_wins": true,
		"double_zero_bonus": true,
		"forbidden_bid_sum": true
	})
	assert_eq(c3.size(), 0, "Compatible house rules must report zero conflicts")

	# Sanitization of instance resolves conflict by disabling effective forbidden_bid_sum when secret_bidding is on
	var inst = hr_script.new({
		"secret_bidding": true,
		"forbidden_bid_sum": true,
		"round_mode": "invalid_mode",
		"custom_rounds": 999
	})
	assert_false(inst.effective_forbidden_bid_sum, "Secret bidding must suppress forbidden_bid_sum")
	assert_eq(inst.round_mode, "full")
	assert_eq(inst.custom_rounds, 20)
