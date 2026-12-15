# core/packs/deck_service.gd
# Atomic persistence and card expansion for user-created custom decks & reusable custom cards.
class_name DeckService
extends RefCounted

const DEFAULT_DECKS_DIR: String = "user://database/decks"
const DEFAULT_CUSTOM_CARDS_PATH: String = "user://database/custom_cards.json"
const SCHEMA_VERSION: int = 1

var _storage_dir: String = DEFAULT_DECKS_DIR
var _custom_cards_path: String = DEFAULT_CUSTOM_CARDS_PATH

func set_storage_dir(dir_path: String) -> void:
	_storage_dir = dir_path.strip_edges()

func get_storage_dir() -> String:
	return _storage_dir

func set_custom_cards_path(file_path: String) -> void:
	_custom_cards_path = file_path.strip_edges()

static func is_valid_id(raw_id: String) -> bool:
	var clean := raw_id.strip_edges()
	if clean.is_empty():
		return false
	if ".." in clean or "/" in clean or "\\" in clean or ":" in clean:
		return false
	var regex := RegEx.new()
	regex.compile("^[a-zA-Z0-9_-]+$")
	return regex.search(clean) != null

static func slugify_id(raw_name: String, fallback: String = "custom_deck") -> String:
	var lower := raw_name.strip_edges().to_lower()
	var out := ""
	for i in range(lower.length()):
		var ch := lower[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
		elif ch == " ":
			out += "_"
	while "__" in out:
		out = out.replace("__", "_")
	out = out.strip_edges()
	if out.is_empty() or not is_valid_id(out):
		return fallback
	return out

func _deck_file_path(deck_id: String) -> String:
	var gdir := ProjectSettings.globalize_path(_storage_dir)
	return gdir.path_join("%s.json" % deck_id)

func save_deck(deck_dict: Dictionary) -> Dictionary:
	if not (deck_dict is Dictionary):
		return { "success": false, "error": "Deck must be a Dictionary" }

	var deck_id := str(deck_dict.get("id", "")).strip_edges()
	if deck_id.is_empty():
		deck_id = slugify_id(str(deck_dict.get("name", "")), "deck_%d" % int(Time.get_unix_time_from_system()))
	if not is_valid_id(deck_id):
		return { "success": false, "error": "Invalid deck id: '%s'" % deck_id }

	var deck_name := str(deck_dict.get("name", deck_id)).strip_edges()
	if deck_name.is_empty():
		deck_name = deck_id

	var target_game := str(deck_dict.get("target_game", "uno")).strip_edges().to_lower()
	if target_game.is_empty():
		target_game = "uno"

	var card_skin := str(deck_dict.get("card_skin", "classic_arcade")).strip_edges().to_lower()
	if card_skin.is_empty():
		card_skin = "classic_arcade"

	var clean_cards: Array[Dictionary] = []
	var raw_cards = deck_dict.get("cards", [])
	if raw_cards is Array:
		for item in raw_cards:
			if not (item is Dictionary):
				continue
			var cnt := clampi(int(item.get("count", 0)), 0, 99)
			if cnt <= 0:
				continue
			var kind := str(item.get("kind", "standard")).strip_edges().to_lower()
			if kind == "custom":
				var cid := str(item.get("custom_card_id", item.get("id", ""))).strip_edges()
				if not cid.is_empty():
					clean_cards.append({ "kind": "custom", "custom_card_id": cid, "count": cnt })
			else:
				var col := str(item.get("color", "red")).strip_edges().to_lower()
				var val := str(item.get("value", "0")).strip_edges().to_lower()
				if not col.is_empty() and not val.is_empty():
					clean_cards.append({ "kind": "standard", "color": col, "value": val, "count": cnt })

	var payload := {
		"schema_version": SCHEMA_VERSION,
		"id": deck_id,
		"name": deck_name,
		"target_game": target_game,
		"card_skin": card_skin,
		"cards": clean_cards,
		"updated_at": int(Time.get_unix_time_from_system())
	}

	var main_path := _deck_file_path(deck_id)
	if not _atomic_write_json(main_path, payload):
		return { "success": false, "error": "Failed to write deck file" }

	return { "success": true, "id": deck_id, "deck": payload }

func load_deck(deck_id: String) -> Dictionary:
	var clean_id := deck_id.strip_edges()
	if not is_valid_id(clean_id):
		return {}

	var main_path := _deck_file_path(clean_id)
	var parsed = _read_json_dict(main_path)
	if parsed is Dictionary and not parsed.is_empty():
		return _normalize_deck_dict(parsed, clean_id)

	var bak_path := main_path + ".bak"
	var bak_parsed = _read_json_dict(bak_path)
	if bak_parsed is Dictionary and not bak_parsed.is_empty():
		push_warning("DeckService: Recovered deck '%s' from .bak fallback." % clean_id)
		var norm := _normalize_deck_dict(bak_parsed, clean_id)
		_atomic_write_json(main_path, norm)
		return norm

	return {}

func list_decks(game_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gdir := ProjectSettings.globalize_path(_storage_dir)
	if not DirAccess.dir_exists_absolute(gdir):
		return out
	var filter_game := game_id.strip_edges().to_lower()
	var da := DirAccess.open(gdir)
	if da == null:
		return out
	da.list_dir_begin()
	var fname := da.get_next()
	while fname != "":
		if not da.current_is_dir() and fname.ends_with(".json") and not fname.ends_with(".tmp") and not fname.ends_with(".bak"):
			var did := fname.substr(0, fname.length() - 5)
			if is_valid_id(did):
				var deck := load_deck(did)
				if not deck.is_empty():
					if filter_game.is_empty() or str(deck.get("target_game", "uno")).to_lower() == filter_game:
						out.append(deck)
		fname = da.get_next()
	da.list_dir_end()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("name", "")).naturalnocasecmp_to(str(b.get("name", ""))) < 0
	)
	return out

func delete_deck(deck_id: String) -> bool:
	var clean_id := deck_id.strip_edges()
	if not is_valid_id(clean_id):
		return false
	var main_path := _deck_file_path(clean_id)
	var removed := false
	for p in [main_path, main_path + ".bak", main_path + ".tmp"]:
		if FileAccess.file_exists(p):
			if DirAccess.remove_absolute(p) == OK:
				removed = true
	return removed

func expand_deck_cards(deck_dict: Dictionary, custom_card_library: Array = []) -> Array[Dictionary]:
	var expanded: Array[Dictionary] = []
	if not (deck_dict is Dictionary):
		return expanded

	var skin := str(deck_dict.get("card_skin", "classic_arcade")).strip_edges().to_lower()
	if skin.is_empty():
		skin = "classic_arcade"

	var custom_map: Dictionary = {}
	for cc in custom_card_library:
		if cc is Dictionary:
			var cc_id := str(cc.get("id", cc.get("card_id", ""))).strip_edges()
			if not cc_id.is_empty():
				custom_map[cc_id] = cc

	var raw_cards = deck_dict.get("cards", [])
	if not (raw_cards is Array):
		return expanded

	for item in raw_cards:
		if not (item is Dictionary):
			continue
		var cnt := clampi(int(item.get("count", 0)), 0, 99)
		if cnt <= 0:
			continue
		var kind := str(item.get("kind", "standard")).strip_edges().to_lower()
		if kind == "custom":
			var cid := str(item.get("custom_card_id", item.get("id", ""))).strip_edges()
			if not custom_map.has(cid):
				continue
			var tmpl: Dictionary = custom_map[cid]
			var cc_name := str(tmpl.get("name", cid))
			var cc_col := str(tmpl.get("color", "wild")).to_lower()
			var cc_actions: Array = tmpl.get("actions", []).duplicate(true) if tmpl.get("actions", []) is Array else []
			for _i in range(cnt):
				expanded.append({
					"kind": "custom",
					"custom_id": cid,
					"name": cc_name,
					"color": cc_col,
					"is_custom": true,
					"actions": cc_actions.duplicate(true),
					"card_skin": skin
				})
		else:
			var col := str(item.get("color", "red")).strip_edges().to_lower()
			var val := str(item.get("value", "0")).strip_edges().to_lower()
			if col.is_empty() or val.is_empty():
				continue
			for _i in range(cnt):
				expanded.append({
					"kind": "standard",
					"color": col,
					"value": val,
					"card_skin": skin
				})

	return expanded

func load_custom_cards() -> Array[Dictionary]:
	var gpath := ProjectSettings.globalize_path(_custom_cards_path)
	var parsed = _read_json_variant(gpath)
	if parsed == null:
		parsed = _read_json_variant(gpath + ".bak")
	var out: Array[Dictionary] = []
	if parsed is Dictionary and parsed.get("cards") is Array:
		for item in parsed["cards"]:
			if item is Dictionary:
				out.append(item.duplicate(true))
	elif parsed is Array:
		for item in parsed:
			if item is Dictionary:
				out.append(item.duplicate(true))
	return out

func save_custom_cards(cards: Array) -> bool:
	var clean: Array[Dictionary] = []
	for item in cards:
		if item is Dictionary:
			clean.append(item.duplicate(true))
	var payload := {
		"schema_version": SCHEMA_VERSION,
		"updated_at": int(Time.get_unix_time_from_system()),
		"cards": clean
	}
	return _atomic_write_json(ProjectSettings.globalize_path(_custom_cards_path), payload)

func _normalize_deck_dict(raw: Dictionary, fallback_id: String) -> Dictionary:
	var norm := raw.duplicate(true)
	norm["schema_version"] = int(norm.get("schema_version", SCHEMA_VERSION))
	if str(norm.get("id", "")).strip_edges().is_empty():
		norm["id"] = fallback_id
	if str(norm.get("name", "")).strip_edges().is_empty():
		norm["name"] = norm["id"]
	if str(norm.get("target_game", "")).strip_edges().is_empty():
		norm["target_game"] = "uno"
	if str(norm.get("card_skin", "")).strip_edges().is_empty():
		norm["card_skin"] = "classic_arcade"
	if not (norm.get("cards") is Array):
		norm["cards"] = []
	return norm

func _atomic_write_json(global_path: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(global_path.get_base_dir())
	var tmp_path := global_path + ".tmp"
	var bak_path := global_path + ".bak"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	f.close()
	if FileAccess.file_exists(global_path):
		DirAccess.copy_absolute(global_path, bak_path)
	var err := DirAccess.rename_absolute(tmp_path, global_path)
	if err != OK:
		DirAccess.remove_absolute(global_path)
		err = DirAccess.rename_absolute(tmp_path, global_path)
	return err == OK

func _read_json_dict(global_path: String) -> Variant:
	var parsed = _read_json_variant(global_path)
	if parsed is Dictionary:
		return parsed
	return null

func _read_json_variant(global_path: String) -> Variant:
	if not FileAccess.file_exists(global_path):
		return null
	var f := FileAccess.open(global_path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) == OK:
		return json.data
	return null
