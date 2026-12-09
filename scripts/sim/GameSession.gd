class_name GameSession
extends RefCounted

## Single headless simulation facade for Echoes of the Wild.
## Owns seeded RNG, overworld map, entities, turn scheduling, vitals, and action log.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const OverworldGeneratorScript := preload("res://scripts/sim/OverworldGenerator.gd")

const TURNS_PER_DAY: int = 240
const DAY_TURN_LIMIT: int = 160  # Day: 0..159, Night: 160..239
const MAX_ACTION_LOG_ENTRIES: int = 200

var _registry: DataRegistryScript = DataRegistryScript.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _world_seed: int = 0

var _map_width: int = 0
var _map_height: int = 0
var _tiles: Array[Array] = []
var _entities: Array[Dictionary] = []

var _player_pos: Vector2i = Vector2i.ZERO
var _camp_mat_pos: Vector2i = Vector2i.ZERO
var _dungeon_entrance_pos: Vector2i = Vector2i.ZERO

var _day: int = 1
var _turn_in_day: int = 0
var _total_turns: int = 0

var _vitals: Dictionary = {}
var _action_log: Array[Dictionary] = []


func _init() -> void:
	_registry.load_all()


func start_new_game(world_seed: int = 0) -> void:
	if not _registry.is_loaded():
		_registry.load_all()

	if world_seed == 0:
		var tmp_rng: RandomNumberGenerator = RandomNumberGenerator.new()
		tmp_rng.randomize()
		_world_seed = tmp_rng.randi_range(1, 999999)
	else:
		_world_seed = world_seed

	_rng.seed = _world_seed
	var world_data: Dictionary = OverworldGeneratorScript.generate(_world_seed)
	_map_width = int(world_data["width"])
	_map_height = int(world_data["height"])
	_tiles = world_data["tiles"]
	_entities = world_data["entities"]
	_player_pos = world_data["player_start"]
	_camp_mat_pos = world_data["camp_mat_pos"]
	_dungeon_entrance_pos = world_data["dungeon_entrance_pos"]

	_day = 1
	_turn_in_day = 0
	_total_turns = 0

	var base_str: int = int(_registry.get_attributes().get("strength", {}).get("base_level", 10))
	_vitals = {
		"hp": 100,
		"max_hp": 100,
		"stamina": 100,
		"max_stamina": 100,
		"hunger": 100,
		"max_hunger": 100,
		"carry_weight": 0.0,
		"max_carry_weight": float(15 + base_str * 2),
	}

	_action_log.clear()
	_log("Welcome to Echoes of the Wild! (Seed: %d)" % _world_seed, "system")
	_log("You awaken at your homestead clearing. Use WASD/Arrows to move, Space/E to wait.", "info")


static func parse_seed_text(seed_text: String) -> int:
	var trimmed: String = seed_text.strip_edges()
	if trimmed.is_empty():
		return 0
	if trimmed.is_valid_int():
		var parsed: int = trimmed.to_int()
		return parsed if parsed != 0 else 1
	# Deterministic hash for arbitrary text seeds
	var h: int = 2166136261
	for i: int in range(trimmed.length()):
		h = int((h ^ trimmed.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return h if h != 0 else 1


func get_registry() -> DataRegistryScript:
	return _registry


func get_world_seed() -> int:
	return _world_seed


func get_map_size() -> Vector2i:
	return Vector2i(_map_width, _map_height)


func is_in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < _map_width and pos.y >= 0 and pos.y < _map_height


func get_tile(pos: Vector2i) -> Dictionary:
	if not is_in_bounds(pos):
		return {}
	return (_tiles[pos.y][pos.x] as Dictionary).duplicate(true)


func get_elevation_at(pos: Vector2i) -> int:
	if not is_in_bounds(pos):
		return 0
	return int((_tiles[pos.y][pos.x] as Dictionary).get("elevation", 0))


func get_biome_at(pos: Vector2i) -> String:
	if not is_in_bounds(pos):
		return ""
	return String((_tiles[pos.y][pos.x] as Dictionary).get("biome", ""))


func get_biome_display_name(pos: Vector2i) -> String:
	var biome_id: String = get_biome_at(pos)
	var def: Dictionary = _registry.get_biome(biome_id)
	return String(def.get("display_name", biome_id))


func get_player_pos() -> Vector2i:
	return _player_pos


func get_camp_mat_pos() -> Vector2i:
	return _camp_mat_pos


func get_dungeon_entrance_pos() -> Vector2i:
	return _dungeon_entrance_pos


func get_entities() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for e: Dictionary in _entities:
		copy.append(e.duplicate(true))
	return copy


func get_entity_at(pos: Vector2i) -> Dictionary:
	for e: Dictionary in _entities:
		if e.get("pos", Vector2i(-1, -1)) == pos:
			return e.duplicate(true)
	return {}


func get_vitals() -> Dictionary:
	return _vitals.duplicate(true)


func get_time_state() -> Dictionary:
	return {
		"day": _day,
		"turn_in_day": _turn_in_day,
		"turns_per_day": TURNS_PER_DAY,
		"total_turns": _total_turns,
		"is_night": is_night(),
		"time_of_day": "Night" if is_night() else "Day",
		"night_tint_strength": get_night_tint_strength(),
	}


func is_night() -> bool:
	return _turn_in_day >= DAY_TURN_LIMIT


func get_night_tint_strength() -> float:
	# Smooth dusk transition around 150..169, full night 170..229, dawn 230..239
	if _turn_in_day < 150:
		return 0.0
	if _turn_in_day < 170:
		return float(_turn_in_day - 150) / 20.0
	if _turn_in_day < 230:
		return 1.0
	return float(TURNS_PER_DAY - _turn_in_day) / 10.0


func get_action_log() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in _action_log:
		out.append(item.duplicate(true))
	return out


func move_player(dir: Vector2i) -> Dictionary:
	if dir == Vector2i.ZERO:
		return wait_turn()

	var clamped_dir: Vector2i = Vector2i(clampi(dir.x, -1, 1), clampi(dir.y, -1, 1))
	var target: Vector2i = _player_pos + clamped_dir

	if not is_in_bounds(target):
		_log("You cannot walk past the edge of the wilds.", "blocked")
		return {"ok": false, "reason": "out_of_bounds", "turns_spent": 0, "sfx": "bump"}

	var blocking_entity: Dictionary = get_entity_at(target)
	if not blocking_entity.is_empty() and bool(blocking_entity.get("blocking", false)):
		var ename: String = String(blocking_entity.get("display_name", "something"))
		_log("You gently bump into the %s." % ename, "interact")
		return {"ok": false, "reason": "entity_blocked", "entity_id": blocking_entity.get("id", ""), "turns_spent": 0, "sfx": "bump"}

	var target_tile: Dictionary = _tiles[target.y][target.x]
	var tile_id: String = String(target_tile["tile_id"])
	if not _registry.is_tile_walkable(tile_id):
		var tile_def: Dictionary = _registry.get_tile_def(tile_id)
		var tname: String = String(tile_def.get("display_name", tile_id))
		_log("Blocked by %s." % tname, "blocked")
		return {"ok": false, "reason": "tile_blocked", "tile_id": tile_id, "turns_spent": 0, "sfx": "bump"}

	var prev_biome: String = get_biome_at(_player_pos)
	_player_pos = target
	var new_biome: String = get_biome_at(_player_pos)
	var day_changed: bool = _advance_turns(1)

	if new_biome != prev_biome:
		_log("Entered %s (Elev %d)." % [get_biome_display_name(_player_pos), get_elevation_at(_player_pos)], "world")
	elif tile_id == "camp_mat":
		_log("Standing on your Starter Camp Mat.", "info")
	elif tile_id == "dungeon_entrance":
		_log("You stand before the Cavern Dungeon Entrance.", "world")

	return {
		"ok": true,
		"action": "move",
		"pos": _player_pos,
		"turns_spent": 1,
		"day_changed": day_changed,
		"sfx": "day_transition" if day_changed else "step",
	}


func wait_turn() -> Dictionary:
	var day_changed: bool = _advance_turns(1)
	_log("You wait a moment. (Day %d, Turn %d/%d)" % [_day, _turn_in_day, TURNS_PER_DAY], "action")
	return {
		"ok": true,
		"action": "wait",
		"pos": _player_pos,
		"turns_spent": 1,
		"day_changed": day_changed,
		"sfx": "day_transition" if day_changed else "wait",
	}


func _advance_turns(amount: int) -> bool:
	if amount <= 0:
		return false
	var was_night: bool = is_night()
	var prev_day: int = _day

	_total_turns += amount
	_turn_in_day += amount
	while _turn_in_day >= TURNS_PER_DAY:
		_turn_in_day -= TURNS_PER_DAY
		_day += 1

	var day_changed: bool = _day > prev_day
	var now_night: bool = is_night()

	if day_changed:
		_log("Dawn breaks on Day %d." % _day, "time")
	elif not was_night and now_night:
		_log("Night falls across the wilds (Turn %d/%d)." % [_turn_in_day, TURNS_PER_DAY], "time")

	return day_changed


func _log(message: String, category: String = "info") -> void:
	_action_log.append({
		"day": _day,
		"turn": _turn_in_day,
		"total_turn": _total_turns,
		"category": category,
		"text": message,
	})
	if _action_log.size() > MAX_ACTION_LOG_ENTRIES:
		_action_log.pop_front()
