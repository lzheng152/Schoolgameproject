class_name GameSession
extends RefCounted

## Single headless simulation facade for Echoes of the Wild.
## Owns seeded RNG, overworld map, entities, turn scheduling, vitals, and action log.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const OverworldGeneratorScript := preload("res://scripts/sim/OverworldGenerator.gd")
const CharacterProgressionScript := preload("res://scripts/sim/CharacterProgression.gd")

const TURNS_PER_DAY: int = 240
const DAY_TURN_LIMIT: int = 160  # Day: 0..159, Night: 160..239
const MAX_ACTION_LOG_ENTRIES: int = 200

const BASE_MOVE_STAMINA_COST: int = 1
const ENCUMBERED_EXTRA_STAMINA_COST: int = 2
const HUNGER_DRAIN_PER_TURN: float = 0.25
const STARVATION_HP_DRAIN_PER_TURN: int = 2
const WAIT_STAMINA_RECOVERY: int = 4
const WAIT_HP_RECOVERY: int = 1
const SLEEP_TURNS: int = 100
const SLEEP_HP_RESTORE: int = 30
const SLEEP_HUNGER_COST: float = 15.0

var _registry: DataRegistryScript = DataRegistryScript.new()
var _progression: CharacterProgressionScript = CharacterProgressionScript.new()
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
var _hunger_exact: float = 100.0
var _collapse_count: int = 0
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

	_progression.initialize_from_registry(_registry)
	var base_str: int = _progression.get_attribute_level("strength")
	_hunger_exact = 100.0
	_collapse_count = 0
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
	_sync_carry_capacity()
	_vitals["hunger"] = int(ceil(_hunger_exact))
	return _vitals.duplicate(true)


func set_carry_weight(weight: float) -> void:
	_vitals["carry_weight"] = maxf(0.0, weight)


func get_encumbrance_state() -> Dictionary:
	_sync_carry_capacity()
	var wt: float = float(_vitals.get("carry_weight", 0.0))
	var max_wt: float = maxf(0.1, float(_vitals.get("max_carry_weight", 17.0)))
	var ratio: float = wt / max_wt
	var tier: String = "normal"
	var extra_sta: int = 0
	var blocked: bool = false
	if wt > max_wt * 1.5:
		tier = "overburdened"
		extra_sta = ENCUMBERED_EXTRA_STAMINA_COST
		blocked = true
	elif wt >= max_wt:
		tier = "encumbered"
		extra_sta = ENCUMBERED_EXTRA_STAMINA_COST
		blocked = false
	return {
		"tier": tier,
		"ratio": ratio,
		"extra_stamina_cost": extra_sta,
		"movement_blocked": blocked,
		"carry_weight": wt,
		"max_carry_weight": max_wt,
	}


func is_near_camp_mat() -> bool:
	var dx: int = absi(_player_pos.x - _camp_mat_pos.x)
	var dy: int = absi(_player_pos.y - _camp_mat_pos.y)
	return maxi(dx, dy) <= 1


func consume_stamina(amount: int) -> void:
	if amount <= 0:
		return
	_vitals["stamina"] = maxi(0, int(_vitals["stamina"]) - amount)


func restore_stamina(amount: int) -> void:
	if amount <= 0:
		return
	_vitals["stamina"] = mini(int(_vitals["max_stamina"]), int(_vitals["stamina"]) + amount)


func consume_hunger(amount: float) -> void:
	if amount <= 0.0:
		return
	_hunger_exact = maxf(0.0, _hunger_exact - amount)
	_vitals["hunger"] = int(ceil(_hunger_exact))


func restore_hunger(amount: float) -> void:
	if amount <= 0.0:
		return
	_hunger_exact = minf(float(_vitals["max_hunger"]), _hunger_exact + amount)
	_vitals["hunger"] = int(ceil(_hunger_exact))


func apply_damage(amount: int, source: String = "hazard") -> Dictionary:
	if amount <= 0:
		return {"ok": true, "damage": 0, "collapsed": false, "hp": int(_vitals["hp"])}
	_vitals["hp"] = maxi(0, int(_vitals["hp"]) - amount)
	_log("Took %d damage from %s. (HP: %d/%d)" % [amount, source, int(_vitals["hp"]), int(_vitals["max_hp"])], "warning")
	if int(_vitals["hp"]) <= 0:
		return _trigger_collapse(source)
	return {
		"ok": true,
		"damage": amount,
		"collapsed": false,
		"hp": int(_vitals["hp"]),
	}


func get_collapse_count() -> int:
	return _collapse_count


func perform_physical_action(action_name: String, base_stamina_cost: int, turns: int = 1, skill_id: String = "", base_xp: float = 0.0) -> Dictionary:
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot %s. Rest (Space/E) or sleep at your Camp Mat." % action_name, "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var total_cost: int = maxi(0, base_stamina_cost) + int(enc["extra_stamina_cost"])
	consume_stamina(total_cost)

	var xp_res: Dictionary = {}
	if not skill_id.is_empty() and base_xp > 0.0:
		xp_res = gain_skill_xp(skill_id, base_xp, action_name)

	var adv: Dictionary = _advance_turns(maxi(1, turns), true)
	return {
		"ok": true,
		"action": action_name,
		"stamina_spent": total_cost,
		"turns_spent": maxi(1, turns),
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"xp_result": xp_res,
		"sfx": "day_transition" if bool(adv["day_changed"]) else "step",
	}


func sleep_at_camp() -> Dictionary:
	if not is_near_camp_mat():
		_log("You must be on or beside your Starter Camp Mat to sleep.", "blocked")
		return {"ok": false, "reason": "not_at_camp", "turns_spent": 0, "sfx": "bump"}

	var hp_before: int = int(_vitals["hp"])
	var sta_before: int = int(_vitals["stamina"])
	var hunger_before: int = int(ceil(_hunger_exact))

	var adv: Dictionary = _advance_turns(SLEEP_TURNS, false)
	_vitals["stamina"] = int(_vitals["max_stamina"])
	_vitals["hp"] = mini(int(_vitals["max_hp"]), hp_before + SLEEP_HP_RESTORE)
	consume_hunger(SLEEP_HUNGER_COST)

	var hp_gained: int = int(_vitals["hp"]) - hp_before
	var sta_gained: int = int(_vitals["stamina"]) - sta_before
	var hunger_lost: int = hunger_before - int(_vitals["hunger"])

	_log(
		"You sleep on your Starter Camp Mat (%d turns). Stamina +%d (%d/%d), HP +%d (%d/%d), Hunger -%d." % [
			SLEEP_TURNS,
			sta_gained,
			int(_vitals["stamina"]),
			int(_vitals["max_stamina"]),
			hp_gained,
			int(_vitals["hp"]),
			int(_vitals["max_hp"]),
			hunger_lost,
		],
		"time"
	)

	return {
		"ok": true,
		"action": "sleep",
		"turns_spent": SLEEP_TURNS,
		"day_changed": bool(adv["day_changed"]),
		"hp_restored": hp_gained,
		"stamina_restored": sta_gained,
		"hunger_consumed": hunger_lost,
		"sfx": "day_transition",
	}


func get_attributes() -> Dictionary:
	return _progression.get_attributes()


func get_attribute(attr_id: String) -> Dictionary:
	return _progression.get_attribute(attr_id)


func get_skills() -> Dictionary:
	return _progression.get_skills()


func get_skill(skill_id: String) -> Dictionary:
	return _progression.get_skill(skill_id)


func get_required_xp_for_level(level: int) -> int:
	return CharacterProgressionScript.required_xp_for_level(level)


func modify_attribute_potential(attr_id: String, delta: float, reason: String = "") -> Dictionary:
	var res: Dictionary = _progression.modify_attribute_potential(attr_id, delta)
	if bool(res.get("ok", false)) and not is_zero_approx(float(res.get("delta", 0.0))):
		var suffix: String = " (%s)" % reason if not reason.is_empty() else ""
		_log(
			"[Potential] %s %.0f%% -> %.0f%%%s" % [
				String(res["display_name"]),
				float(res["before"]),
				float(res["after"]),
				suffix,
			],
			"xp"
		)
	return res


func modify_skill_potential(skill_id: String, delta: float, reason: String = "") -> Dictionary:
	var res: Dictionary = _progression.modify_skill_potential(skill_id, delta)
	if bool(res.get("ok", false)) and not is_zero_approx(float(res.get("delta", 0.0))):
		var suffix: String = " (%s)" % reason if not reason.is_empty() else ""
		_log(
			"[Potential] %s %.0f%% -> %.0f%%%s" % [
				String(res["display_name"]),
				float(res["before"]),
				float(res["after"]),
				suffix,
			],
			"xp"
		)
	return res


func gain_attribute_xp(attr_id: String, base_xp: float, source: String = "") -> Dictionary:
	var res: Dictionary = _progression.gain_attribute_xp(attr_id, base_xp)
	if not bool(res.get("ok", false)):
		return res
	_sync_carry_capacity()
	var prefix: String = "[XP: %s] " % source if not source.is_empty() else "[XP] "
	_log(
		"%s%s +%.1f XP (%.1f * %.0f%% Pot) -> %.1f/%d" % [
			prefix,
			String(res["display_name"]),
			float(res["effective_xp"]),
			float(res["base_xp"]),
			float(res["potential_used"]),
			float(res["xp"]),
			int(res["required_xp"]),
		],
		"xp"
	)
	_log_level_ups(res.get("level_ups", []))
	return res


func gain_skill_xp(skill_id: String, base_xp: float, source: String = "") -> Dictionary:
	var res: Dictionary = _progression.gain_skill_xp(skill_id, base_xp)
	if not bool(res.get("ok", false)):
		return res
	_sync_carry_capacity()
	var sk: Dictionary = res["skill"]
	var attr: Dictionary = res.get("linked_attribute", {})
	var prefix: String = "[XP: %s] " % source if not source.is_empty() else "[XP] "
	var msg: String = "%s%s +%.1f XP (%.1f * %.0f%% Pot) -> %.1f/%d" % [
		prefix,
		String(sk["display_name"]),
		float(sk["effective_xp"]),
		float(sk["base_xp"]),
		float(sk["potential_used"]),
		float(sk["xp"]),
		int(sk["required_xp"]),
	]
	if not attr.is_empty():
		msg += " | %s +%.1f XP (%.1f * %.0f%% Pot) -> %.1f/%d" % [
			String(attr["display_name"]),
			float(attr["effective_xp"]),
			float(attr["base_xp"]),
			float(attr["potential_used"]),
			float(attr["xp"]),
			int(attr["required_xp"]),
		]
	_log(msg, "xp")
	_log_level_ups(sk.get("level_ups", []))
	if not attr.is_empty():
		_log_level_ups(attr.get("level_ups", []))
	return res


func _sync_carry_capacity() -> void:
	var str_lv: int = _progression.get_attribute_level("strength")
	_vitals["max_carry_weight"] = float(15 + str_lv * 2)


func _log_level_ups(level_ups: Array) -> void:
	for lu: Variant in level_ups:
		if lu is Dictionary:
			var d: Dictionary = lu as Dictionary
			_log(
				"[LEVEL UP] %s reached Lv.%d! Potential %.0f%% -> %.0f%% (Next: %d XP)" % [
					String(d["display_name"]),
					int(d["new_level"]),
					float(d["old_potential"]),
					float(d["new_potential"]),
					int(d["next_required_xp"]),
				],
				"level_up"
			)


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

	var enc: Dictionary = get_encumbrance_state()
	if bool(enc["movement_blocked"]):
		_log(
			"Overburdened! Carrying %.1f/%.1f kg (>150%%) — drop items to move." % [
				float(enc["carry_weight"]),
				float(enc["max_carry_weight"]),
			],
			"warning"
		)
		return {"ok": false, "reason": "overburdened", "turns_spent": 0, "sfx": "bump"}

	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — rest (Space/E) or sleep at your Camp Mat to recover.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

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

	var stamina_cost: int = BASE_MOVE_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(stamina_cost)
	var adv: Dictionary = _advance_turns(1, true)
	var day_changed: bool = bool(adv["day_changed"])

	if String(enc["tier"]) == "encumbered":
		_log("Encumbered movement (+%d stamina cost; total %d)." % [int(enc["extra_stamina_cost"]), stamina_cost], "warning")

	if new_biome != prev_biome:
		_log("Entered %s (Elev %d)." % [get_biome_display_name(_player_pos), get_elevation_at(_player_pos)], "world")
	elif tile_id == "camp_mat":
		_log("Standing on your Starter Camp Mat. Press R to sleep (100t).", "info")
	elif tile_id == "dungeon_entrance":
		_log("You stand before the Cavern Dungeon Entrance.", "world")

	return {
		"ok": true,
		"action": "move",
		"pos": _player_pos,
		"stamina_spent": stamina_cost,
		"turns_spent": 1,
		"day_changed": day_changed,
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if day_changed else "step",
	}


func wait_turn() -> Dictionary:
	var adv: Dictionary = _advance_turns(1, true)
	var day_changed: bool = bool(adv["day_changed"])
	var collapsed: bool = bool(adv["collapsed"])

	if not collapsed and int(_vitals["hunger"]) > 0:
		restore_stamina(WAIT_STAMINA_RECOVERY)
		if int(_vitals["hp"]) < int(_vitals["max_hp"]):
			_vitals["hp"] = mini(int(_vitals["max_hp"]), int(_vitals["hp"]) + WAIT_HP_RECOVERY)

	_log("You wait a moment. (Day %d, Turn %d/%d)" % [_day, _turn_in_day, TURNS_PER_DAY], "action")
	return {
		"ok": true,
		"action": "wait",
		"pos": _player_pos,
		"turns_spent": 1,
		"day_changed": day_changed,
		"collapsed": collapsed,
		"sfx": "day_transition" if day_changed else "wait",
	}


func _advance_turns(amount: int, apply_hunger_tick: bool = true) -> Dictionary:
	if amount <= 0:
		return {"day_changed": false, "collapsed": false}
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

	var collapsed: bool = false
	if apply_hunger_tick:
		var total_starve_dmg: int = 0
		for _t: int in range(amount):
			consume_hunger(HUNGER_DRAIN_PER_TURN)
			if int(_vitals["hunger"]) <= 0:
				total_starve_dmg += STARVATION_HP_DRAIN_PER_TURN
				_vitals["hp"] = maxi(0, int(_vitals["hp"]) - STARVATION_HP_DRAIN_PER_TURN)
				if int(_vitals["hp"]) <= 0:
					_trigger_collapse("starvation")
					collapsed = true
					day_changed = true
					break
		if total_starve_dmg > 0 and not collapsed:
			_log(
				"Starving! Hunger is 0 — lost %d HP (passive recovery blocked)." % total_starve_dmg,
				"warning"
			)

	return {"day_changed": day_changed, "collapsed": collapsed}


func _trigger_collapse(source: String) -> Dictionary:
	_collapse_count += 1
	_player_pos = _camp_mat_pos

	var turns_to_morning: int = TURNS_PER_DAY - _turn_in_day
	_total_turns += turns_to_morning
	_day += 1
	_turn_in_day = 0

	_vitals["hp"] = int(round(float(_vitals["max_hp"]) * 0.5))
	_vitals["stamina"] = int(round(float(_vitals["max_stamina"]) * 0.5))
	if _hunger_exact <= 0.0:
		_hunger_exact = 25.0
		_vitals["hunger"] = 25

	_log(
		"You collapsed from %s! You awaken at your Homestead Camp on Day %d morning (50%% HP/Stamina). All progress preserved." % [
			source,
			_day,
		],
		"collapse"
	)

	return {
		"ok": true,
		"collapsed": true,
		"source": source,
		"pos": _player_pos,
		"day": _day,
		"turn_in_day": _turn_in_day,
		"hp": int(_vitals["hp"]),
		"stamina": int(_vitals["stamina"]),
	}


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
