# test_cartridge_rules_book.gd
# TDD Test Suite: Modular Cartridge Rulebook Hook, Multiplayer Sync & Custom Cartridge Support
extends GutTest

const BASE_CARTRIDGE_PATH = "res://core/cartridge/game_cartridge.gd"
const UNO_CARTRIDGE_PATH = "res://games/uno/uno_cartridge.gd"
const BRIDGE_PATH = "res://core/cartridge/web_cartridge_bridge.gd"
const LOADER_PATH = "res://core/cartridge/external_loader.gd"

func test_base_cartridge_has_empty_rules_book_and_uno_has_full_rules() -> void:
	var base_c = load(BASE_CARTRIDGE_PATH).new()
	var base_rules: Dictionary = base_c.get_rules_book()
	assert_true(base_rules is Dictionary)
	assert_true(base_rules.is_empty(), "Base cartridge must have empty rules_book by default")

	var uno_c = load(UNO_CARTRIDGE_PATH).new()
	var uno_rules: Dictionary = uno_c.get_rules_book()
	assert_eq(str(uno_rules.get("game_id", "")), "uno")
	assert_false(str(uno_rules.get("title", "")).is_empty(), "UNO rules_book must have a title")
	assert_gt((uno_rules.get("quickstart", []) as Array).size(), 0, "UNO rules_book must include quickstart steps")
	assert_gt((uno_rules.get("special_cards", []) as Array).size(), 0, "UNO rules_book must include special cards")
	assert_gt((uno_rules.get("modes", []) as Array).size(), 0, "UNO rules_book must include modes")
	assert_gt((uno_rules.get("house_rules", []) as Array).size(), 0, "UNO rules_book must include house_rules")

func test_public_state_and_bridge_broadcast_rules_book_only_when_present() -> void:
	var p_list: Array[Dictionary] = [{ "player_id": "p0", "seat": 0, "name": "A" }, { "player_id": "p1", "seat": 1, "name": "B" }]
	var base_c = load(BASE_CARTRIDGE_PATH).new()
	base_c.init_match("m_base", p_list)
	var base_pub: Dictionary = base_c.get_public_state()
	assert_does_not_have(base_pub, "rules_book", "Cartridge without rules must not emit empty rules_book")

	var uno_c = load(UNO_CARTRIDGE_PATH).new()
	uno_c.init_match("m_uno", p_list)
	uno_c.start_round()
	var uno_pub: Dictionary = uno_c.get_public_state()
	assert_has(uno_pub, "rules_book", "Public state must broadcast active cartridge rules_book to multiplayer clients")
	assert_eq(str(uno_pub["rules_book"].get("game_id", "")), "uno")

	var bridge = load(BRIDGE_PATH).new()
	bridge.attach_cartridge(uno_c)
	var rpc_res: Dictionary = bridge.handle_json_rpc(0, { "id": 7, "method": "get_rules_book" })
	assert_has(rpc_res, "result")
	assert_eq(str((rpc_res["result"] as Dictionary).get("game_id", "")), "uno")

func test_external_loader_validates_and_preserves_custom_rules_book() -> void:
	var loader = load(LOADER_PATH).new()
	var manifest_with_rules := {
		"game_id": "custom_wizard",
		"display_name": "Custom Wizard",
		"version": "1.0.0",
		"min_players": 3,
		"max_players": 6,
		"entry_script": "res://core/cartridge/game_cartridge.gd",
		"rules_book": {
			"game_id": "custom_wizard",
			"title": "Custom Wizard Rules",
			"quickstart": [{ "title": "Goal", "desc": "Predict your tricks." }]
		}
	}
	var val_ok: Dictionary = loader.validate_manifest(manifest_with_rules)
	assert_true(bool(val_ok.get("valid", false)))
	var extracted: Dictionary = loader.extract_rules_book_from_manifest(manifest_with_rules)
	assert_eq(str(extracted.get("title", "")), "Custom Wizard Rules")

	var malformed_manifest := manifest_with_rules.duplicate(true)
	malformed_manifest["rules_book"] = "not_a_dict"
	assert_true(loader.extract_rules_book_from_manifest(malformed_manifest).is_empty(), "Invalid rules_book must fail closed to empty Dictionary")
