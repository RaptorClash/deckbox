# test_deck_service.gd
# GUT 9.x Headless Test Suite: Custom Deck Persistence, Atomic .bak Failover & Card Expansion
extends GutTest

const DECK_SERVICE_PATH = "res://core/packs/deck_service.gd"
const TEST_DECKS_DIR = "user://test_decks_unit/"

var _deck_service_script: GDScript

func before_all() -> void:
	if ResourceLoader.exists(DECK_SERVICE_PATH):
		_deck_service_script = load(DECK_SERVICE_PATH)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DECKS_DIR))

func before_each() -> void:
	_clean_test_dir()

func after_each() -> void:
	_clean_test_dir()

func _clean_test_dir() -> void:
	var gdir := ProjectSettings.globalize_path(TEST_DECKS_DIR)
	if not DirAccess.dir_exists_absolute(gdir):
		return
	var da := DirAccess.open(gdir)
	if da != null:
		da.list_dir_begin()
		var fname := da.get_next()
		while fname != "":
			if not da.current_is_dir():
				DirAccess.remove_absolute(gdir.path_join(fname))
			fname = da.get_next()
		da.list_dir_end()

func _create_service() -> RefCounted:
	assert_not_null(_deck_service_script, "DeckService script must exist at %s" % DECK_SERVICE_PATH)
	if _deck_service_script == null:
		return null
	var svc = _deck_service_script.new()
	svc.set_storage_dir(TEST_DECKS_DIR)
	return svc

func test_save_load_list_and_delete_deck() -> void:
	var svc = _create_service()
	if svc == null:
		return

	assert_eq(svc.list_decks().size(), 0, "Empty decks dir must return empty list")

	var deck := {
		"id": "chaos_deck",
		"name": "Chaos Deck",
		"target_game": "uno",
		"card_skin": "minimal_dark",
		"cards": [
			{ "kind": "standard", "color": "red", "value": "7", "count": 4 },
			{ "kind": "custom", "custom_card_id": "mega_shield", "count": 2 }
		]
	}
	var save_res: Dictionary = svc.save_deck(deck)
	assert_true(save_res.get("success", false), "save_deck must succeed")

	var loaded: Dictionary = svc.load_deck("chaos_deck")
	assert_false(loaded.is_empty(), "load_deck must return saved deck")
	assert_eq(loaded.get("schema_version"), 1)
	assert_eq(loaded.get("name"), "Chaos Deck")
	assert_eq(loaded.get("target_game"), "uno")
	assert_eq(loaded.get("card_skin"), "minimal_dark")
	assert_eq(loaded.get("cards", []).size(), 2)

	var uno_decks: Array = svc.list_decks("uno")
	assert_eq(uno_decks.size(), 1)
	assert_eq(svc.list_decks("wizard").size(), 0, "Game filter must exclude non-matching decks")

	assert_true(svc.delete_deck("chaos_deck"), "delete_deck must return true")
	assert_eq(svc.list_decks().size(), 0)
	assert_true(svc.load_deck("chaos_deck").is_empty())

func test_atomic_backup_recovery_on_corrupt_primary() -> void:
	var svc = _create_service()
	if svc == null:
		return

	var deck_v1 := {
		"id": "recovery_deck",
		"name": "Deck V1",
		"target_game": "uno",
		"card_skin": "classic_arcade",
		"cards": [{ "kind": "standard", "color": "blue", "value": "5", "count": 3 }]
	}
	assert_true(svc.save_deck(deck_v1).get("success", false))

	var deck_v2 := deck_v1.duplicate(true)
	deck_v2["name"] = "Deck V2"
	assert_true(svc.save_deck(deck_v2).get("success", false))

	var main_path := ProjectSettings.globalize_path(TEST_DECKS_DIR).path_join("recovery_deck.json")
	var bak_path := main_path + ".bak"
	assert_true(FileAccess.file_exists(bak_path), ".bak file must be created on overwrite")

	var f := FileAccess.open(main_path, FileAccess.WRITE)
	f.store_string("{CORRUPT_JSON")
	f.close()

	var recovered: Dictionary = svc.load_deck("recovery_deck")
	assert_false(recovered.is_empty(), "Must recover from .bak when primary is corrupted")
	assert_eq(recovered.get("name"), "Deck V1", "Recovered deck must contain .bak snapshot")

func test_rejects_unsafe_deck_ids_and_traversal() -> void:
	var svc = _create_service()
	if svc == null:
		return

	var bad_res: Dictionary = svc.save_deck({
		"id": "../../evil",
		"name": "Bad",
		"target_game": "uno",
		"cards": []
	})
	assert_false(bad_res.get("success", true), "Path traversal deck id must be rejected")
	assert_true(svc.load_deck("../secret").is_empty(), "Path traversal load must fail safely")
	assert_false(svc.delete_deck("../secret"), "Path traversal delete must fail safely")

func test_expand_deck_cards_deterministic_and_boundary_counts() -> void:
	var svc = _create_service()
	if svc == null:
		return

	var custom_lib := [
		{
			"id": "mega_shield",
			"name": "Mega Shield",
			"color": "wild",
			"count": 1,
			"actions": [{ "type": "negate_penalty" }]
		}
	]
	var deck := {
		"id": "custom_mix",
		"name": "Custom Mix",
		"target_game": "uno",
		"card_skin": "neon_cyber",
		"cards": [
			{ "kind": "standard", "color": "red", "value": "7", "count": 4 },
			{ "kind": "standard", "color": "green", "value": "0", "count": 0 },
			{ "kind": "custom", "custom_card_id": "mega_shield", "count": 2 },
			{ "kind": "custom", "custom_card_id": "nonexistent_card", "count": 3 }
		]
	}
	var expanded: Array[Dictionary] = svc.expand_deck_cards(deck, custom_lib)
	assert_eq(expanded.size(), 6, "4 standard + 2 custom = 6 cards (0-count & missing ignored)")

	var red_7_cnt := 0
	var shield_cnt := 0
	for c in expanded:
		assert_eq(c.get("card_skin"), "neon_cyber", "Expanded cards must carry deck card_skin")
		if c.get("color") == "red" and c.get("value") == "7":
			red_7_cnt += 1
		elif c.get("custom_id") == "mega_shield":
			shield_cnt += 1
			assert_true(bool(c.get("is_custom", false)))
	assert_eq(red_7_cnt, 4)
	assert_eq(shield_cnt, 2)
