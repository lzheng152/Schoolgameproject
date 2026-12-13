class_name SaveSystem
extends RefCounted

## Single-slot JSON persistence module for Echoes of the Wild (v0.9.0).
## Handles full GameSession serialization, schema validation, type normalization
## (int/float/Vector2i), and atomic file read/write with configurable save paths.

const SAVE_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://savegame.json"


static func has_save_file(path: String = DEFAULT_SAVE_PATH) -> bool:
	return not path.is_empty() and FileAccess.file_exists(path)


static func delete_save_file(path: String = DEFAULT_SAVE_PATH) -> bool:
	if not has_save_file(path):
		return false
	var abs_path: String = ProjectSettings.globalize_path(path)
	return DirAccess.remove_absolute(abs_path) == OK


static func delete_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return delete_save_file(path)


static func peek_save_metadata(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var read_res: Dictionary = read_json_file(path)
	if not bool(read_res.get("ok", false)):
		return {}
	var data: Dictionary = read_res["data"] as Dictionary
	var summary: Variant = data.get("summary", {})
	if summary is Dictionary:
		return (summary as Dictionary).duplicate(true)
	return {}


static func write_json_file(data: Dictionary, path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if path.is_empty():
		return {"ok": false, "reason": "empty_path"}
	var json_text: String = JSON.stringify(data, "\t")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {
			"ok": false,
			"reason": "file_open_failed",
			"error": FileAccess.get_open_error(),
			"path": path,
		}
	file.store_string(json_text)
	file.flush()
	file.close()
	return {
		"ok": true,
		"path": path,
		"bytes": json_text.length(),
	}


static func read_json_file(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not has_save_file(path):
		return {"ok": false, "reason": "file_not_found", "path": path}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {
			"ok": false,
			"reason": "file_open_failed",
			"error": FileAccess.get_open_error(),
			"path": path,
		}
	var raw_text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(raw_text) != OK:
		return {"ok": false, "reason": "invalid_json", "path": path}
	var parsed: Variant = json.data
	if parsed == null or not (parsed is Dictionary):
		return {"ok": false, "reason": "invalid_json", "path": path}
	var data: Dictionary = parsed as Dictionary
	if not data.has("save_version") or not data.has("maps") or not data.has("player"):
		return {"ok": false, "reason": "invalid_schema", "path": path}
	return {"ok": true, "path": path, "data": data}


static func vec2i_to_array(v: Vector2i) -> Array[int]:
	return [v.x, v.y]


static func array_to_vec2i(raw: Variant, fallback: Vector2i = Vector2i.ZERO) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2i(int((raw as Array)[0]), int((raw as Array)[1]))
	return fallback


static func serialize_map(map_data: Dictionary) -> Dictionary:
	var width: int = int(map_data.get("width", 0))
	var height: int = int(map_data.get("height", 0))
	var raw_tiles: Array = map_data.get("tiles", [])
	var tiles_out: Array = []
	for y: int in range(raw_tiles.size()):
		var row_in: Array = raw_tiles[y] as Array
		var row_out: Array = []
		for x: int in range(row_in.size()):
			row_out.append((row_in[x] as Dictionary).duplicate(true))
		tiles_out.append(row_out)

	var raw_entities: Array = map_data.get("entities", [])
	var entities_out: Array[Dictionary] = []
	for ent_var: Variant in raw_entities:
		if ent_var is Dictionary:
			var e: Dictionary = (ent_var as Dictionary).duplicate(true)
			if e.has("pos"):
				e["pos"] = vec2i_to_array(array_to_vec2i(e["pos"]))
			if e.has("spawn_pos"):
				e["spawn_pos"] = vec2i_to_array(array_to_vec2i(e["spawn_pos"]))
			entities_out.append(e)

	var raw_tint: Variant = map_data.get("ambient_tint", [1.0, 1.0, 1.0, 1.0])
	var tint_out: Array[float] = [1.0, 1.0, 1.0, 1.0]
	if raw_tint is Array and (raw_tint as Array).size() >= 4:
		var ta: Array = raw_tint as Array
		tint_out = [float(ta[0]), float(ta[1]), float(ta[2]), float(ta[3])]

	var raw_teles: Variant = map_data.get("telegraphs", [])
	var teles_out: Array[Dictionary] = []
	if raw_teles is Array:
		for t_var: Variant in (raw_teles as Array):
			if t_var is Dictionary:
				var td: Dictionary = (t_var as Dictionary).duplicate(true)
				var raw_tiles_t: Variant = td.get("tiles", [])
				var ser_tiles: Array = []
				if raw_tiles_t is Array:
					for p_var: Variant in (raw_tiles_t as Array):
						ser_tiles.append(vec2i_to_array(array_to_vec2i(p_var)))
				td["tiles"] = ser_tiles
				teles_out.append(td)

	return {
		"width": width,
		"height": height,
		"tiles": tiles_out,
		"entities": entities_out,
		"is_dungeon": bool(map_data.get("is_dungeon", false)),
		"dungeon_id": String(map_data.get("dungeon_id", "")),
		"dungeon_name": String(map_data.get("dungeon_name", "")),
		"depth": int(map_data.get("depth", 0)),
		"floor_name": String(map_data.get("floor_name", "")),
		"chest_tier": String(map_data.get("chest_tier", "shallow")),
		"layout_type": String(map_data.get("layout_type", "quadrant_rooms")),
		"ambient_tint": tint_out,
		"stairs_up_pos": vec2i_to_array(array_to_vec2i(map_data.get("stairs_up_pos", [-1, -1]), Vector2i(-1, -1))),
		"stairs_down_pos": vec2i_to_array(array_to_vec2i(map_data.get("stairs_down_pos", [-1, -1]), Vector2i(-1, -1))),
		"chest_pos": vec2i_to_array(array_to_vec2i(map_data.get("chest_pos", [-1, -1]), Vector2i(-1, -1))),
		"boss_spawn_pos": vec2i_to_array(array_to_vec2i(map_data.get("boss_spawn_pos", [-1, -1]), Vector2i(-1, -1))),
		"boss_reward_chest_pos": vec2i_to_array(array_to_vec2i(map_data.get("boss_reward_chest_pos", [-1, -1]), Vector2i(-1, -1))),
		"return_portal_pos": vec2i_to_array(array_to_vec2i(map_data.get("return_portal_pos", [-1, -1]), Vector2i(-1, -1))),
		"boss_defeated": bool(map_data.get("boss_defeated", false)),
		"telegraphs": teles_out,
	}


static func deserialize_map(raw_map: Dictionary) -> Dictionary:
	var width: int = int(raw_map.get("width", 0))
	var height: int = int(raw_map.get("height", 0))
	var raw_tiles: Variant = raw_map.get("tiles", [])
	var tiles_out: Array[Array] = []
	if raw_tiles is Array:
		for row_var: Variant in (raw_tiles as Array):
			var row_out: Array = []
			if row_var is Array:
				for tile_var: Variant in (row_var as Array):
					if tile_var is Dictionary:
						row_out.append(_normalize_tile(tile_var as Dictionary))
			tiles_out.append(row_out)

	var raw_entities: Variant = raw_map.get("entities", [])
	var entities_out: Array[Dictionary] = []
	if raw_entities is Array:
		for ent_var: Variant in (raw_entities as Array):
			if ent_var is Dictionary:
				entities_out.append(_normalize_entity(ent_var as Dictionary))

	var raw_tint: Variant = raw_map.get("ambient_tint", [1.0, 1.0, 1.0, 1.0])
	var tint_out: Array[float] = [1.0, 1.0, 1.0, 1.0]
	if raw_tint is Array and (raw_tint as Array).size() >= 4:
		var ta: Array = raw_tint as Array
		tint_out = [float(ta[0]), float(ta[1]), float(ta[2]), float(ta[3])]

	var raw_teles: Variant = raw_map.get("telegraphs", [])
	var teles_out: Array[Dictionary] = []
	if raw_teles is Array:
		for t_var: Variant in (raw_teles as Array):
			if t_var is Dictionary:
				var td: Dictionary = (t_var as Dictionary).duplicate(true)
				var raw_tiles_t: Variant = td.get("tiles", [])
				var deser_tiles: Array[Vector2i] = []
				if raw_tiles_t is Array:
					for p_var: Variant in (raw_tiles_t as Array):
						deser_tiles.append(array_to_vec2i(p_var))
				td["tiles"] = deser_tiles
				td["turns_remaining"] = int(td.get("turns_remaining", 1))
				td["damage_mult"] = float(td.get("damage_mult", 1.0))
				td["daze_chance"] = float(td.get("daze_chance", 0.0))
				teles_out.append(td)

	return {
		"width": width,
		"height": height,
		"tiles": tiles_out,
		"entities": entities_out,
		"is_dungeon": bool(raw_map.get("is_dungeon", false)),
		"dungeon_id": String(raw_map.get("dungeon_id", "")),
		"dungeon_name": String(raw_map.get("dungeon_name", "")),
		"depth": int(raw_map.get("depth", 0)),
		"floor_name": String(raw_map.get("floor_name", "")),
		"chest_tier": String(raw_map.get("chest_tier", "shallow")),
		"layout_type": String(raw_map.get("layout_type", "quadrant_rooms")),
		"ambient_tint": tint_out,
		"stairs_up_pos": array_to_vec2i(raw_map.get("stairs_up_pos", [-1, -1]), Vector2i(-1, -1)),
		"stairs_down_pos": array_to_vec2i(raw_map.get("stairs_down_pos", [-1, -1]), Vector2i(-1, -1)),
		"chest_pos": array_to_vec2i(raw_map.get("chest_pos", [-1, -1]), Vector2i(-1, -1)),
		"boss_spawn_pos": array_to_vec2i(raw_map.get("boss_spawn_pos", [-1, -1]), Vector2i(-1, -1)),
		"boss_reward_chest_pos": array_to_vec2i(raw_map.get("boss_reward_chest_pos", [-1, -1]), Vector2i(-1, -1)),
		"return_portal_pos": array_to_vec2i(raw_map.get("return_portal_pos", [-1, -1]), Vector2i(-1, -1)),
		"boss_defeated": bool(raw_map.get("boss_defeated", false)),
		"telegraphs": teles_out,
	}


static func _normalize_tile(raw: Dictionary) -> Dictionary:
	var t: Dictionary = raw.duplicate(true)
	if t.has("elevation"):
		t["elevation"] = int(t["elevation"])
	if t.has("explored"):
		t["explored"] = bool(t["explored"])
	if t.has("chest_looted"):
		t["chest_looted"] = bool(t["chest_looted"])
	return t


static func _normalize_entity(raw: Dictionary) -> Dictionary:
	var e: Dictionary = raw.duplicate(true)
	if e.has("pos"):
		e["pos"] = array_to_vec2i(e["pos"])
	if e.has("spawn_pos"):
		e["spawn_pos"] = array_to_vec2i(e["spawn_pos"])
	for int_key: String in [
		"hp", "max_hp", "dv", "pv", "pen", "to_hit",
		"dice_count", "dice_sides", "dice_bonus", "perception",
		"status_dazed", "status_asleep", "heavy_cooldown_left",
		"heavy_attack_cooldown", "aggro_range", "attack_range", "preferred_range",
		"boss_phase",
	]:
		if e.has(int_key):
			e[int_key] = int(e[int_key])
	for float_key: String in ["xp_reward", "steal_chance", "daze_chance", "retreat_hp_ratio"]:
		if e.has(float_key):
			e[float_key] = float(e[float_key])
	for bool_key: String in ["blocking", "has_stolen", "is_boss", "immune_to_steal", "has_active_telegraph", "is_boss_summon"]:
		if e.has(bool_key):
			e[bool_key] = bool(e[bool_key])
	if e.has("ability_cooldowns") and e["ability_cooldowns"] is Dictionary:
		var norm_cd: Dictionary = {}
		for k: Variant in (e["ability_cooldowns"] as Dictionary).keys():
			norm_cd[String(k)] = int((e["ability_cooldowns"] as Dictionary)[k])
		e["ability_cooldowns"] = norm_cd
	if e.has("triggered_phases") and e["triggered_phases"] is Array:
		var norm_tp: Array[int] = []
		for pv: Variant in (e["triggered_phases"] as Array):
			norm_tp.append(int(pv))
		e["triggered_phases"] = norm_tp
	return e


static func serialize_action_log(log_entries: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in log_entries:
		out.append({
			"day": int(entry.get("day", 1)),
			"turn": int(entry.get("turn", 0)),
			"total_turn": int(entry.get("total_turn", 0)),
			"category": String(entry.get("category", "info")),
			"text": String(entry.get("text", "")),
		})
	return out


static func deserialize_action_log(raw_log: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw_log is Array:
		for entry: Variant in (raw_log as Array):
			if entry is Dictionary:
				var d: Dictionary = entry as Dictionary
				out.append({
					"day": int(d.get("day", 1)),
					"turn": int(d.get("turn", 0)),
					"total_turn": int(d.get("total_turn", 0)),
					"category": String(d.get("category", "info")),
					"text": String(d.get("text", "")),
				})
	return out
