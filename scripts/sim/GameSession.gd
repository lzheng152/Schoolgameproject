class_name GameSession
extends RefCounted

signal run_over(summary: Dictionary)
signal boss_defeated(info: Dictionary)
signal dungeon_cleared(summary: Dictionary)

## Single headless simulation facade for Echoes of the Wild.
## Owns seeded RNG, overworld map, entities, turn scheduling, vitals, and action log.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const OverworldGeneratorScript := preload("res://scripts/sim/OverworldGenerator.gd")
const CharacterProgressionScript := preload("res://scripts/sim/CharacterProgression.gd")
const ItemFactoryScript := preload("res://scripts/sim/ItemFactory.gd")
const InventoryManagerScript := preload("res://scripts/sim/InventoryManager.gd")
const CraftingSystemScript := preload("res://scripts/sim/CraftingSystem.gd")
const CookingSystemScript := preload("res://scripts/sim/CookingSystem.gd")
const DungeonGeneratorScript := preload("res://scripts/sim/DungeonGenerator.gd")
const CombatSystemScript := preload("res://scripts/sim/CombatSystem.gd")
const EnemyAIScript := preload("res://scripts/sim/EnemyAI.gd")
const FarmingSystemScript := preload("res://scripts/sim/FarmingSystem.gd")
const BuildingSystemScript := preload("res://scripts/sim/BuildingSystem.gd")
const PartyManagerScript := preload("res://scripts/sim/PartyManager.gd")
const MerchantSystemScript := preload("res://scripts/sim/MerchantSystem.gd")
const SaveSystemScript := preload("res://scripts/sim/SaveSystem.gd")

const DEFAULT_SAVE_PATH: String = SaveSystemScript.DEFAULT_SAVE_PATH

const TURNS_PER_DAY: int = 240
const DAY_TURN_LIMIT: int = 160  # Day: 0..159, Night: 160..239
const MAX_ACTION_LOG_ENTRIES: int = 200
const CLASS_SET_PLAYER_WEIGHT: float = 0.60

const BASE_MOVE_STAMINA_COST: int = 1
const ENCUMBERED_EXTRA_STAMINA_COST: int = 2
const HUNGER_DRAIN_PER_TURN: float = 0.25
const STARVATION_HP_DRAIN_PER_TURN: int = 2
const WAIT_STAMINA_RECOVERY: int = 4
const WAIT_HP_RECOVERY: int = 1
const WAIT_MP_RECOVERY: int = 2
const MP_REGEN_PER_TURN: float = 0.5
const SLEEP_TURNS: int = 100
const SLEEP_HP_RESTORE: int = 30
const SLEEP_HUNGER_COST: float = 15.0

const CHOP_TURNS: int = 3
const CHOP_STAMINA_COST: int = 4
const CHOP_BASE_XP: float = 15.0

const MINE_TURNS: int = 3
const MINE_STAMINA_COST: int = 5
const MINE_BASE_XP: float = 15.0

const FISH_TURNS: int = 3
const FISH_STAMINA_COST: int = 3
const FISH_BASE_XP: float = 16.0

const FORAGE_TURNS: int = 1
const FORAGE_STAMINA_COST: int = 1
const FORAGE_BASE_XP: float = 10.0

const MILK_TURNS: int = 1
const MILK_STAMINA_COST: int = 1

const ATTACK_STAMINA_COST: int = 2
const RANGED_ATTACK_STAMINA_COST: int = 2
const WITHSTAND_STAMINA_COST: int = 15
const HUMAN_ADAPTABLE_XP_MULT: float = 1.20
const ELVEN_GRACE_MP_REGEN_BONUS: float = 0.5
const ELVEN_GRACE_WAIT_MP_BONUS: int = 1
const ELVEN_GRACE_ACCURACY_BONUS: int = 4
const STOUT_FRAME_ENCUMBERED_EXTRA_STA: int = 1
const STOUT_FRAME_OVERBURDENED_RATIO: float = 1.75
const STOUT_FRAME_PV_BONUS: int = 1
const BEASTKIN_HUNGER_DRAIN_MULT: float = 1.4
const FEROCITY_MELEE_CRIT_BONUS: float = 0.10
const FEROCITY_LOW_HP_DAMAGE_BONUS: int = 4
const FEY_NIMBLENESS_DV_BONUS: int = 8
const FAIRY_EQUIP_WEIGHT_CAP: float = 2.5
const BULWARK_PV_BONUS: int = 3
const BULWARK_WITHSTAND_STAMINA_COST: int = 8
const AMBUSH_CRIT_BONUS: float = 0.12
const AMBUSH_FIRST_HIT_DAMAGE_BONUS: int = 6
const EAGLE_EYE_RANGE_BONUS: int = 1
const EAGLE_EYE_DISTANCE_PENALTY_MULT: float = 0.5
const ARCANE_FLOW_MAX_MP_BONUS: int = 10
const ARCANE_FLOW_SPELL_COST_MULT: float = 0.75
const RANGED_DISTANCE_PENALTY_PER_TILE: int = 2
const LOS_BLOCKING_TILE_IDS: Array[String] = ["tree", "rock_wall", "ore_vein", "cavern_wall"]
const AUTO_COMBAT_STYLES: Array[String] = ["balanced", "aggressive", "defensive"]
const RUN_MODES: Array[String] = ["standard", "permadeath"]
const DEFAULT_CHARACTER_NAME: String = "Wanderer"
const DEFAULT_RACE_ID: String = "human"
const DEFAULT_CLASS_ID: String = "warrior"
const DEFAULT_RUN_MODE: String = "standard"

const PLANT_TURNS: int = 2
const PLANT_STAMINA_COST: int = 2
const HARVEST_TURNS: int = 2
const HARVEST_STAMINA_COST: int = 2
const DISMANTLE_TURNS: int = 1
const DISMANTLE_CRAFTING_XP: float = 15.0
const DISMANTLABLE_CATEGORIES: Array[String] = ["weapon", "armor", "accessory", "tool"]

const VIS_UNEXPLORED: int = 0
const VIS_SHROUDED: int = 1
const VIS_VISIBLE: int = 2
const VISION_RADIUS_DAY: int = 7
const VISION_RADIUS_NIGHT: int = 4
const VISION_RADIUS_DUNGEON: int = 5
const VISION_PERCEPTION_STEP: int = 6
const VISION_PERCEPTION_MAX_BONUS: int = 2

const MAX_OVERWORLD_ENEMIES: int = 7
const CAMP_RAID_INTERVAL_DAYS: int = 3
const PROWLER_DAWN_DESPAWN_DIST: int = 8
const HOTBAR_SLOT_COUNT: int = 6

var _registry: DataRegistryScript = DataRegistryScript.new()
var _progression: CharacterProgressionScript = CharacterProgressionScript.new()
var _item_factory: ItemFactoryScript = ItemFactoryScript.new()
var _inventory: InventoryManagerScript = InventoryManagerScript.new()
var _farming: FarmingSystemScript = FarmingSystemScript.new()
var _building: BuildingSystemScript = BuildingSystemScript.new()
var _party: PartyManagerScript = PartyManagerScript.new()
var _merchant: MerchantSystemScript = MerchantSystemScript.new()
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
var _goat_last_milked_day: int = 0
var _chicken_last_egg_day: int = 0
var _last_night_spawn_day: int = 0
var _visible_tiles: Dictionary = {}
var _action_log: Array[Dictionary] = []

var _active_map_id: String = "overworld"
var _maps: Dictionary = {}
var _dungeon_progress: Dictionary = {}
var _dungeon_stairs_up_pos: Vector2i = Vector2i.ZERO
var _dungeon_chest_pos: Vector2i = Vector2i.ZERO
var _auto_combat_enabled: bool = false
var _auto_combat_style: String = "balanced"
var _auto_combat_target_uid: String = ""
var _player_dazed_turns: int = 0
var _player_asleep_turns: int = 0
var _combat_hooks: Dictionary = {}
var _floating_popups: Array[Dictionary] = []
var _test_enemy_counter: int = 1
var _character_name: String = DEFAULT_CHARACTER_NAME
var _race_id: String = DEFAULT_RACE_ID
var _class_id: String = DEFAULT_CLASS_ID
var _run_mode: String = DEFAULT_RUN_MODE
var _active_feats: Array[String] = []
var _known_spells: Array[String] = []
var _hotbar_pinned_spells: Dictionary = {}
var _carry_weight_race_bonus: float = 0.0
var _max_mp_build_bonus: int = 0
var _mp_regen_accum: float = 0.0
var _build_applied: bool = false
var _enemies_slain: int = 0
var _gold: int = 0
var _last_damage_source: String = ""
var _cause_of_death: String = ""
var _is_run_over: bool = false
var _save_file_path: String = DEFAULT_SAVE_PATH
var _active_telegraphs: Array[Dictionary] = []
var _telegraph_counter: int = 1
var _boss_summon_counter: int = 1


func _init() -> void:
	_registry.load_all()


func start_new_game(world_seed: int = 0, build_config: Dictionary = {}) -> void:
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

	_active_map_id = "overworld"
	_auto_combat_enabled = false
	_auto_combat_style = "balanced"
	_auto_combat_target_uid = ""
	_player_dazed_turns = 0
	_player_asleep_turns = 0
	_floating_popups.clear()
	_active_telegraphs.clear()
	_telegraph_counter = 1
	_boss_summon_counter = 1
	_test_enemy_counter = 1
	_spawn_overworld_enemies()
	_dungeon_stairs_up_pos = Vector2i(-1, -1)
	_dungeon_chest_pos = Vector2i(-1, -1)
	_dungeon_progress.clear()
	_maps = {
		"overworld": {
			"width": _map_width,
			"height": _map_height,
			"tiles": _tiles,
			"entities": _entities,
			"is_dungeon": false,
			"dungeon_id": "",
			"dungeon_name": "",
			"depth": 0,
			"floor_name": "",
			"ambient_tint": [1.0, 1.0, 1.0, 1.0],
			"stairs_up_pos": Vector2i(-1, -1),
			"stairs_down_pos": Vector2i(-1, -1),
			"chest_pos": Vector2i(-1, -1),
			"return_portal_pos": Vector2i(-1, -1),
		},
	}
	_mark_explored_around(_player_pos, 4)

	_day = 1
	_turn_in_day = 0
	_total_turns = 0

	_progression.initialize_from_registry(_registry)
	_item_factory.reset_uid_counter(1)
	_inventory.clear()
	_farming.clear()
	_building.clear()
	_party.clear()
	_merchant.clear()
	_sync_merchant_presence(false)
	_inventory.add_item(_item_factory.create_item(_registry, "axe", "wood", "normal"))
	_inventory.add_item(_item_factory.create_item(_registry, "pickaxe", "wood", "normal"))
	_inventory.add_item(_item_factory.create_item(_registry, "fishing_rod", "wood", "normal"))
	_inventory.add_item(_farming.create_seed(_registry, _item_factory, "wheat", 2, "normal"))
	_inventory.add_item(_farming.create_seed(_registry, _item_factory, "carrot", 2, "normal"))
	_inventory.add_item(_farming.create_seed(_registry, _item_factory, "berry_bush", 1, "normal"))

	var base_str: int = _progression.get_attribute_level("strength")
	_hunger_exact = 100.0
	_collapse_count = 0
	_goat_last_milked_day = 0
	_chicken_last_egg_day = 0
	_last_night_spawn_day = 0
	_recompute_visibility()
	_character_name = DEFAULT_CHARACTER_NAME
	_race_id = DEFAULT_RACE_ID
	_class_id = DEFAULT_CLASS_ID
	_run_mode = DEFAULT_RUN_MODE
	_active_feats = _collect_feats_for_build(_race_id, _class_id)
	_known_spells.clear()
	_hotbar_pinned_spells.clear()
	_carry_weight_race_bonus = 0.0
	_max_mp_build_bonus = 0
	_mp_regen_accum = 0.0
	_build_applied = false
	_enemies_slain = 0
	_gold = 0
	_last_damage_source = ""
	_cause_of_death = ""
	_is_run_over = false

	var base_max_hp: int = 100
	if not build_config.is_empty():
		base_max_hp = _apply_character_build(build_config)
		base_str = _progression.get_attribute_level("strength")

	var base_mag: int = _progression.get_attribute_level("magic")
	var arcane_mp_bonus: int = ARCANE_FLOW_MAX_MP_BONUS if has_feat("arcane_flow") else 0
	var base_max_mp: int = maxi(10, 20 + base_mag * 10 + _max_mp_build_bonus + arcane_mp_bonus)
	_vitals = {
		"hp": base_max_hp,
		"max_hp": base_max_hp,
		"mp": base_max_mp,
		"max_mp": base_max_mp,
		"stamina": 100,
		"max_stamina": 100,
		"hunger": 100,
		"max_hunger": 100,
		"carry_weight": _inventory.get_total_weight(),
		"max_carry_weight": maxf(5.0, float(15 + base_str * 2) + _carry_weight_race_bonus),
	}
	_sync_carry_capacity()
	_sync_carry_weight()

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
	_sync_mp_capacity()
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
	var stout: bool = has_feat("stout_frame")
	var overburdened_ratio: float = STOUT_FRAME_OVERBURDENED_RATIO if stout else 1.5
	var enc_sta_penalty: int = STOUT_FRAME_ENCUMBERED_EXTRA_STA if stout else ENCUMBERED_EXTRA_STAMINA_COST
	if wt > max_wt * overburdened_ratio:
		tier = "overburdened"
		extra_sta = enc_sta_penalty
		blocked = true
	elif wt >= max_wt:
		tier = "encumbered"
		extra_sta = enc_sta_penalty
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


func consume_mp(amount: int) -> void:
	if amount <= 0:
		return
	_sync_mp_capacity()
	_vitals["mp"] = maxi(0, int(_vitals.get("mp", 0)) - amount)


func restore_mp(amount: int) -> void:
	if amount <= 0:
		return
	_sync_mp_capacity()
	_vitals["mp"] = mini(int(_vitals.get("max_mp", 30)), int(_vitals.get("mp", 0)) + amount)


func _sync_mp_capacity() -> void:
	var magic_lv: int = _progression.get_attribute_level("magic")
	var arcane_mp_bonus: int = ARCANE_FLOW_MAX_MP_BONUS if has_feat("arcane_flow") else 0
	var new_max_mp: int = maxi(10, 20 + magic_lv * 10 + _max_mp_build_bonus + arcane_mp_bonus)
	var prev_max_mp: int = int(_vitals.get("max_mp", 0))
	var cur_mp: int = int(_vitals.get("mp", new_max_mp))
	if prev_max_mp > 0 and new_max_mp > prev_max_mp:
		cur_mp += (new_max_mp - prev_max_mp)
	_vitals["max_mp"] = new_max_mp
	_vitals["mp"] = clampi(cur_mp, 0, new_max_mp)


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


func _apply_mana_body_overflow(amount: int, source: String) -> Dictionary:
	if not has_feat("mana_body") or amount <= 0:
		return {"absorbed_lethal": false, "remaining_damage": amount, "mp_absorbed": 0}
	_sync_mp_capacity()
	var cur_hp: int = int(_vitals["hp"])
	var cur_mp: int = int(_vitals.get("mp", 0))
	if cur_hp - amount > 0 or cur_mp <= 0:
		return {"absorbed_lethal": false, "remaining_damage": amount, "mp_absorbed": 0}
	var hp_buffer: int = maxi(0, cur_hp - 1)
	var overflow_needed: int = amount - hp_buffer
	if cur_mp >= overflow_needed:
		consume_mp(overflow_needed)
		_vitals["hp"] = 1
		_log("Your Mana Body channels the %s's lethal blow into your Mana reserve!" % source, "level_up")
		_emit_popup(_player_pos, "MANA BODY!", Color(0.45, 0.72, 1.0, 1.0), "mana_body")
		return {
			"absorbed_lethal": true,
			"damage": hp_buffer,
			"mp_absorbed": overflow_needed,
			"remaining_damage": 0,
		}
	var mp_spent: int = cur_mp
	consume_mp(mp_spent)
	_log("Your Mana reserve shatters trying to absorb the %s's blow!" % source, "warning")
	return {
		"absorbed_lethal": false,
		"mp_absorbed": mp_spent,
		"remaining_damage": maxi(1, amount - mp_spent),
	}


func apply_damage(amount: int, source: String = "hazard") -> Dictionary:
	if amount <= 0:
		return {"ok": true, "damage": 0, "collapsed": false, "mana_body_triggered": false, "hp": int(_vitals["hp"])}
	var mb: Dictionary = _apply_mana_body_overflow(amount, source)
	if bool(mb.get("absorbed_lethal", false)):
		return {
			"ok": true,
			"damage": int(mb.get("damage", 0)),
			"mp_absorbed": int(mb.get("mp_absorbed", 0)),
			"mana_body_triggered": true,
			"collapsed": false,
			"hp": int(_vitals["hp"]),
			"mp": int(_vitals.get("mp", 0)),
		}
	var eff_amount: int = int(mb.get("remaining_damage", amount))
	_last_damage_source = source
	_vitals["hp"] = maxi(0, int(_vitals["hp"]) - eff_amount)
	_log("You take %d damage from %s." % [eff_amount, source], "warning")
	if int(_vitals["hp"]) <= 0:
		if _run_mode == "permadeath":
			var death: Dictionary = _trigger_permadeath(source)
			death["mana_body_triggered"] = false
			death["mp_absorbed"] = int(mb.get("mp_absorbed", 0))
			return death
		var col: Dictionary = _trigger_collapse(source)
		col["mana_body_triggered"] = false
		col["mp_absorbed"] = int(mb.get("mp_absorbed", 0))
		return col
	return {
		"ok": true,
		"damage": eff_amount,
		"mp_absorbed": int(mb.get("mp_absorbed", 0)),
		"mana_body_triggered": false,
		"collapsed": false,
		"run_over": false,
		"hp": int(_vitals["hp"]),
	}


func get_collapse_count() -> int:
	return _collapse_count


func is_run_over() -> bool:
	return _is_run_over


func get_enemies_slain() -> int:
	return _enemies_slain


func get_last_damage_source() -> String:
	return _last_damage_source


func get_cause_of_death() -> String:
	return _cause_of_death


func get_run_mode() -> String:
	return _run_mode


func set_save_file_path(path: String) -> void:
	_save_file_path = path if not path.is_empty() else DEFAULT_SAVE_PATH


func get_save_file_path() -> String:
	return _save_file_path


func get_run_over_summary() -> Dictionary:
	var race_def: Dictionary = _registry.get_race(_race_id)
	var class_def: Dictionary = _registry.get_class_def(_class_id)
	var skills: Dictionary = _progression.get_skills()
	var best_skill_id: String = ""
	var best_skill_name: String = "None"
	var best_skill_level: int = 0
	var best_skill_xp: float = -1.0
	for sid_var: Variant in skills.keys():
		var sid: String = String(sid_var)
		var sk: Dictionary = skills[sid] as Dictionary
		var lv: int = int(sk.get("level", 1))
		var xp: float = float(sk.get("xp", 0.0))
		if lv > best_skill_level or (lv == best_skill_level and xp > best_skill_xp):
			best_skill_id = sid
			best_skill_name = String(sk.get("display_name", sid.capitalize()))
			best_skill_level = lv
			best_skill_xp = xp
	return {
		"is_run_over": _is_run_over,
		"character_name": _character_name,
		"race_id": _race_id,
		"race_name": String(race_def.get("display_name", _race_id.capitalize())),
		"class_id": _class_id,
		"class_name": String(class_def.get("display_name", _class_id.capitalize())),
		"run_mode": _run_mode,
		"run_mode_name": _run_mode.capitalize(),
		"world_seed": _world_seed,
		"cause_of_death": _cause_of_death,
		"days_survived": _day,
		"enemies_slain": _enemies_slain,
		"highest_skill_id": best_skill_id,
		"highest_skill_name": best_skill_name,
		"highest_skill_level": best_skill_level,
	}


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
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "run_over": true, "turns_spent": 0, "sfx": "bump"}
	var near_bed: bool = is_near_bed()
	var near_mat: bool = is_near_camp_mat()
	if not near_bed and not near_mat:
		_log("You must be on or beside your Starter Camp Mat or a placed Bed to sleep.", "blocked")
		return {"ok": false, "reason": "not_at_camp", "turns_spent": 0, "sfx": "bump"}

	var hp_before: int = int(_vitals["hp"])
	var mp_before: int = int(_vitals.get("mp", 0))
	var sta_before: int = int(_vitals["stamina"])
	var hunger_before: int = int(ceil(_hunger_exact))

	var adv: Dictionary = _advance_turns(SLEEP_TURNS, false)
	_sync_mp_capacity()
	_vitals["stamina"] = int(_vitals["max_stamina"])
	_vitals["mp"] = int(_vitals["max_mp"])
	_mp_regen_accum = 0.0
	var hp_heal_amt: int = SLEEP_HP_RESTORE + (10 if near_bed else 0)
	_vitals["hp"] = mini(int(_vitals["max_hp"]), hp_before + hp_heal_amt)
	consume_hunger(SLEEP_HUNGER_COST)

	var hp_gained: int = int(_vitals["hp"]) - hp_before
	var mp_gained: int = int(_vitals["mp"]) - mp_before
	var sta_gained: int = int(_vitals["stamina"]) - sta_before
	var hunger_lost: int = hunger_before - int(_vitals["hunger"])
	var sleep_spot: String = "Bed" if near_bed else "Starter Camp Mat"

	var party_rest_events: Array[Dictionary] = _party.rest_all_companions()
	_sync_party_entities_on_map()
	var revived_names: PackedStringArray = PackedStringArray()
	for ev: Dictionary in party_rest_events:
		if bool(ev.get("revived", false)):
			revived_names.append(String(ev.get("name", "Companion")))
	if not revived_names.is_empty():
		_log("%s recovered from being Downed during your rest." % ", ".join(revived_names), "level_up")

	_log("You rest on your %s and awaken refreshed." % sleep_spot, "time")

	return {
		"ok": true,
		"action": "sleep",
		"sleep_spot": sleep_spot,
		"turns_spent": SLEEP_TURNS,
		"day_changed": bool(adv["day_changed"]),
		"hp_restored": hp_gained,
		"mp_restored": mp_gained,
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
		if float(res["delta"]) > 0.0:
			_log("Your %s potential feels refreshed." % String(res["display_name"]), "xp")
		else:
			_log("Your %s potential wanes." % String(res["display_name"]), "xp")
	return res


func modify_skill_potential(skill_id: String, delta: float, reason: String = "") -> Dictionary:
	var res: Dictionary = _progression.modify_skill_potential(skill_id, delta)
	if bool(res.get("ok", false)) and not is_zero_approx(float(res.get("delta", 0.0))):
		if float(res["delta"]) > 0.0:
			_log("Your %s potential feels refreshed." % String(res["display_name"]), "xp")
		else:
			_log("Your %s potential wanes." % String(res["display_name"]), "xp")
	return res


func gain_attribute_xp(attr_id: String, base_xp: float, source: String = "") -> Dictionary:
	var res: Dictionary = _progression.gain_attribute_xp(attr_id, base_xp)
	if not bool(res.get("ok", false)):
		return res
	_sync_carry_capacity()
	_log("Your %s grows stronger." % String(res["display_name"]), "xp")
	_log_level_ups(res.get("level_ups", []))
	return res


func gain_skill_xp(skill_id: String, base_xp: float, source: String = "") -> Dictionary:
	var effective_base_xp: float = base_xp
	if _build_applied and has_feat("adaptable") and effective_base_xp > 0.0:
		effective_base_xp *= HUMAN_ADAPTABLE_XP_MULT
	var res: Dictionary = _progression.gain_skill_xp(skill_id, effective_base_xp)
	if not bool(res.get("ok", false)):
		return res
	_sync_carry_capacity()
	var sk: Dictionary = res["skill"]
	var attr: Dictionary = res.get("linked_attribute", {})
	if not attr.is_empty():
		_log("Your %s and %s grow stronger." % [String(sk["display_name"]), String(attr["display_name"])], "xp")
	else:
		_log("Your %s skill grows stronger." % String(sk["display_name"]), "xp")
	_log_level_ups(sk.get("level_ups", []))
	if not attr.is_empty():
		_log_level_ups(attr.get("level_ups", []))
	return res


func _sync_carry_capacity() -> void:
	var str_lv: int = _progression.get_attribute_level("strength")
	_vitals["max_carry_weight"] = maxf(5.0, float(15 + str_lv * 2) + _carry_weight_race_bonus + _party.get_carry_weight_bonus())


func get_character_build() -> Dictionary:
	var race_def: Dictionary = _registry.get_race(_race_id)
	var class_def: Dictionary = _registry.get_class_def(_class_id)
	var feat_details: Array[Dictionary] = []
	for fid: String in _active_feats:
		var fdef: Dictionary = _registry.get_feat_def(fid)
		if not fdef.is_empty():
			feat_details.append(fdef)
		else:
			feat_details.append({
				"id": fid,
				"display_name": fid.replace("_", " ").capitalize(),
				"description": "",
			})
	return {
		"character_name": _character_name,
		"race_id": _race_id,
		"race_name": String(race_def.get("display_name", _race_id.capitalize())),
		"sprite_path": String(race_def.get("sprite_path", "res://assets/sprites/player.png")),
		"class_id": _class_id,
		"class_name": String(class_def.get("display_name", _class_id.capitalize())),
		"run_mode": _run_mode,
		"run_mode_name": _run_mode.capitalize(),
		"active_feats": _active_feats.duplicate(),
		"feats": feat_details,
	}


static func preview_character_build(build_config: Dictionary) -> Dictionary:
	var reg: DataRegistryScript = DataRegistryScript.new()
	reg.load_all()
	var prog: CharacterProgressionScript = CharacterProgressionScript.new()
	prog.initialize_from_registry(reg)
	var factory: ItemFactoryScript = ItemFactoryScript.new()
	factory.reset_uid_counter(1)

	var raw_name: String = String(build_config.get("character_name", DEFAULT_CHARACTER_NAME)).strip_edges()
	var char_name: String = raw_name if not raw_name.is_empty() else DEFAULT_CHARACTER_NAME

	var req_race: String = String(build_config.get("race_id", DEFAULT_RACE_ID)).strip_edges().to_lower()
	var race_id: String = req_race if not reg.get_race(req_race).is_empty() else DEFAULT_RACE_ID

	var req_class: String = String(build_config.get("class_id", DEFAULT_CLASS_ID)).strip_edges().to_lower()
	var class_id: String = req_class if not reg.get_class_def(req_class).is_empty() else DEFAULT_CLASS_ID

	var req_mode: String = String(build_config.get("run_mode", DEFAULT_RUN_MODE)).strip_edges().to_lower()
	var run_mode: String = req_mode if req_mode in RUN_MODES else DEFAULT_RUN_MODE

	var race_def: Dictionary = reg.get_race(race_id)
	var class_def: Dictionary = reg.get_class_def(class_id)

	var feat_details: Array[Dictionary] = []
	var seen_feats: Dictionary = {}
	for def: Dictionary in [race_def, class_def]:
		var attr_mods: Variant = def.get("attribute_modifiers", {})
		if attr_mods is Dictionary:
			for attr_id: Variant in (attr_mods as Dictionary).keys():
				prog.apply_attribute_modifier(String(attr_id), int((attr_mods as Dictionary)[attr_id]))
		var skill_mods: Variant = def.get("skill_modifiers", {})
		if skill_mods is Dictionary:
			for skill_id: Variant in (skill_mods as Dictionary).keys():
				prog.apply_skill_modifier(String(skill_id), int((skill_mods as Dictionary)[skill_id]))
		var attr_pot_mods: Variant = def.get("attribute_potential_modifiers", {})
		if attr_pot_mods is Dictionary:
			for attr_id: Variant in (attr_pot_mods as Dictionary).keys():
				prog.modify_attribute_potential(String(attr_id), float((attr_pot_mods as Dictionary)[attr_id]))
		var skill_pot_mods: Variant = def.get("skill_potential_modifiers", {})
		if skill_pot_mods is Dictionary:
			for skill_id: Variant in (skill_pot_mods as Dictionary).keys():
				prog.modify_skill_potential(String(skill_id), float((skill_pot_mods as Dictionary)[skill_id]))
		var raw_feats: Variant = def.get("feats", [])
		if raw_feats is Array:
			for fvar: Variant in (raw_feats as Array):
				if fvar is Dictionary:
					var fdict: Dictionary = (fvar as Dictionary).duplicate(true)
					var fid: String = String(fdict.get("id", ""))
					if not fid.is_empty() and not seen_feats.has(fid):
						seen_feats[fid] = true
						feat_details.append(fdict)

	var carry_bonus: float = float(race_def.get("carry_weight_modifier", 0.0))
	var mp_bonus: int = int(race_def.get("max_mp_modifier", 0)) + int(class_def.get("max_mp_modifier", 0))
	var max_hp: int = maxi(30, 100 + int(race_def.get("max_hp_modifier", 0)) + int(class_def.get("max_hp_modifier", 0)))
	var base_str: int = prog.get_attribute_level("strength")
	var base_mag: int = prog.get_attribute_level("magic")
	var arcane_mp_bonus: int = ARCANE_FLOW_MAX_MP_BONUS if seen_feats.has("arcane_flow") else 0
	var max_mp: int = maxi(10, 20 + base_mag * 10 + mp_bonus + arcane_mp_bonus)
	var max_carry: float = maxf(5.0, float(15 + base_str * 2) + carry_bonus)

	var starting_gear: Array[Dictionary] = []
	var gear_var: Variant = class_def.get("starting_gear", [])
	if gear_var is Array:
		for gvar: Variant in (gear_var as Array):
			if not (gvar is Dictionary):
				continue
			var g: Dictionary = gvar as Dictionary
			var item_type_id: String = String(g.get("item_type_id", ""))
			if reg.get_item_type(item_type_id).is_empty():
				var fb: String = String(g.get("fallback_item_type_id", ""))
				if not fb.is_empty() and not reg.get_item_type(fb).is_empty():
					item_type_id = fb
				else:
					continue
			var mat_id: String = String(g.get("material_id", "wood"))
			var qual_id: String = String(g.get("quality_id", "normal"))
			var cnt: int = maxi(1, int(g.get("count", 1)))
			var item: Dictionary = factory.create_item(reg, item_type_id, mat_id, qual_id, cnt)
			if not item.is_empty():
				var should_equip: bool = bool(g.get("equip", false))
				if should_equip and seen_feats.has("fey_nimbleness") and _exceeds_fairy_equip_weight_cap(item):
					should_equip = false
				starting_gear.append({
					"display_name": String(item.get("display_name", item_type_id.capitalize())),
					"count": cnt,
					"equip": should_equip,
				})

	var starting_spells: Array[String] = []
	var spells_var: Variant = class_def.get("starting_spells", [])
	if spells_var is Array:
		for svar: Variant in (spells_var as Array):
			var sid: String = String(svar)
			if not sid.is_empty():
				starting_spells.append(sid)

	var attr_list: Array[Dictionary] = []
	for aid: String in CharacterProgressionScript.ATTRIBUTE_ORDER:
		var ad: Dictionary = prog.get_attribute(aid)
		if not ad.is_empty():
			attr_list.append(ad)
	var skill_list: Array[Dictionary] = []
	for skid: String in CharacterProgressionScript.SKILL_ORDER:
		var sd: Dictionary = prog.get_skill(skid)
		if not sd.is_empty():
			skill_list.append(sd)

	return {
		"character_name": char_name,
		"race_id": race_id,
		"race_name": String(race_def.get("display_name", race_id.capitalize())),
		"race_description": String(race_def.get("description", "")),
		"sprite_path": String(race_def.get("sprite_path", "res://assets/sprites/player.png")),
		"class_id": class_id,
		"class_name": String(class_def.get("display_name", class_id.capitalize())),
		"class_description": String(class_def.get("description", "")),
		"run_mode": run_mode,
		"run_mode_name": run_mode.capitalize(),
		"vitals": {
			"hp": max_hp,
			"max_hp": max_hp,
			"mp": max_mp,
			"max_mp": max_mp,
			"stamina": 100,
			"max_stamina": 100,
			"max_carry_weight": max_carry,
		},
		"attributes": attr_list,
		"skills": skill_list,
		"starting_gear": starting_gear,
		"starting_spells": starting_spells,
		"feats": feat_details,
	}


func get_active_feats() -> Array[String]:
	return _active_feats.duplicate()


func has_feat(feat_id: String) -> bool:
	return _active_feats.has(feat_id)


func get_known_spells() -> Array[String]:
	return _known_spells.duplicate()


func get_hotbar_pinned_spells() -> Dictionary:
	var valid: Dictionary = {}
	for k_var: Variant in _hotbar_pinned_spells.keys():
		var slot_i: int = int(k_var)
		var sid: String = String(_hotbar_pinned_spells[k_var])
		if slot_i >= 0 and slot_i < HOTBAR_SLOT_COUNT and _known_spells.has(sid):
			valid[slot_i] = sid
	_hotbar_pinned_spells = valid
	return _hotbar_pinned_spells.duplicate(true)


func pin_spell_to_hotbar(slot_idx: int, spell_id: String) -> bool:
	if slot_idx < 0 or slot_idx >= HOTBAR_SLOT_COUNT or not _known_spells.has(spell_id):
		return false
	for k_var: Variant in _hotbar_pinned_spells.keys():
		if String(_hotbar_pinned_spells[k_var]) == spell_id:
			_hotbar_pinned_spells.erase(k_var)
	_hotbar_pinned_spells[slot_idx] = spell_id
	return true


func clear_hotbar_spell_slot(slot_idx: int) -> void:
	_hotbar_pinned_spells.erase(slot_idx)


func _serialize_hotbar_pinned_spells() -> Dictionary:
	var out: Dictionary = {}
	var valid: Dictionary = get_hotbar_pinned_spells()
	for k_var: Variant in valid.keys():
		out[str(int(k_var))] = String(valid[k_var])
	return out


func knows_spell(spell_id: String) -> bool:
	return _known_spells.has(spell_id)


func learn_spell(spell_id: String, silent: bool = false) -> Dictionary:
	var sdef: Dictionary = _registry.get_spell(spell_id)
	if sdef.is_empty():
		return {"ok": false, "reason": "unknown_spell", "spell_id": spell_id}
	if _known_spells.has(spell_id):
		if not silent:
			_log("You already know the %s spell." % String(sdef.get("display_name", spell_id)), "info")
		return {"ok": false, "reason": "already_known", "spell_id": spell_id}
	_known_spells.append(spell_id)
	if not silent:
		_log("You learn the %s spell!" % String(sdef.get("display_name", spell_id)), "level_up")
	return {"ok": true, "spell_id": spell_id, "display_name": String(sdef.get("display_name", spell_id))}


func read_spellbook(uid_or_index: Variant) -> Dictionary:
	var item: Dictionary = {}
	if uid_or_index is int:
		var idx: int = int(uid_or_index)
		var items: Array[Dictionary] = _inventory.get_items()
		if idx >= 0 and idx < items.size():
			item = items[idx]
	else:
		var uid_str: String = String(uid_or_index)
		if not uid_str.is_empty():
			item = _inventory.get_item_by_uid(uid_str)
	if item.is_empty():
		return {"ok": false, "reason": "not_found", "turns_spent": 0, "sfx": "bump"}

	var spell_id: String = String(item.get("spell_id", ""))
	if String(item.get("category", "")) != "spellbook" or spell_id.is_empty():
		return {"ok": false, "reason": "not_a_spellbook", "turns_spent": 0, "sfx": "bump"}

	var sdef: Dictionary = _registry.get_spell(spell_id)
	if sdef.is_empty():
		return {"ok": false, "reason": "unknown_spell", "turns_spent": 0, "sfx": "bump"}

	var spell_name: String = String(sdef.get("display_name", spell_id.capitalize()))
	var book_name: String = String(item.get("display_name", "Spellbook"))
	if knows_spell(spell_id):
		_log("You already know %s, so you keep the %s unread." % [spell_name, book_name], "info")
		return {
			"ok": false,
			"reason": "already_known",
			"spell_id": spell_id,
			"display_name": spell_name,
			"turns_spent": 0,
			"sfx": "bump",
		}

	var rem: Dictionary = _inventory.remove_item(String(item.get("uid", "")), 1)
	if not bool(rem.get("ok", false)):
		return {"ok": false, "reason": "consume_failed", "turns_spent": 0, "sfx": "bump"}
	_sync_carry_weight()

	learn_spell(spell_id, true)
	_log("You study the %s and permanently learn %s!" % [book_name, spell_name], "level_up")
	_emit_popup(_player_pos, "LEARNED: %s" % spell_name, Color(0.65, 0.88, 1.0, 1.0), "loot")
	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "read_spellbook",
		"spell_id": spell_id,
		"display_name": spell_name,
		"consumed": true,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "chest",
	}


func get_ranged_reach_bonus() -> int:
	return EAGLE_EYE_RANGE_BONUS if has_feat("eagle_eye") else 0


func get_effective_weapon_range(base_range: int) -> int:
	if base_range <= 1:
		return maxi(1, base_range)
	return base_range + get_ranged_reach_bonus()


func compute_ranged_distance_penalty(distance: int) -> int:
	if distance <= 1:
		return 0
	var base_penalty: int = (distance - 1) * RANGED_DISTANCE_PENALTY_PER_TILE
	if has_feat("eagle_eye"):
		return int(floor(float(base_penalty) * EAGLE_EYE_DISTANCE_PENALTY_MULT))
	return base_penalty


func compute_ranged_to_hit_modifier(distance: int = 1) -> int:
	var bonus: int = ELVEN_GRACE_ACCURACY_BONUS if has_feat("elven_grace") else 0
	return bonus - compute_ranged_distance_penalty(distance)


func compute_magic_to_hit_modifier() -> int:
	return ELVEN_GRACE_ACCURACY_BONUS if has_feat("elven_grace") else 0


func get_effective_spell_mp_cost(base_mp_cost: int) -> int:
	if base_mp_cost <= 0:
		return 0
	if has_feat("arcane_flow"):
		var reduced: int = int(floor(float(base_mp_cost) * ARCANE_FLOW_SPELL_COST_MULT))
		if base_mp_cost >= 2 and reduced >= base_mp_cost:
			reduced = base_mp_cost - 1
		return maxi(1, reduced)
	return base_mp_cost


func get_withstand_stamina_cost() -> int:
	return BULWARK_WITHSTAND_STAMINA_COST if has_feat("bulwark") else WITHSTAND_STAMINA_COST


func get_player_defense_stats() -> Dictionary:
	var eq: Dictionary = _inventory.get_equipment_bonuses()
	var dex_lv: int = _progression.get_attribute_level("dexterity")
	var eva_lv: int = _progression.get_skill_level("evasion")
	var feat_dv: int = FEY_NIMBLENESS_DV_BONUS if has_feat("fey_nimbleness") else 0
	var feat_pv: int = 0
	if has_feat("stout_frame"):
		feat_pv += STOUT_FRAME_PV_BONUS
	if has_feat("bulwark"):
		feat_pv += BULWARK_PV_BONUS
	var host_bonuses: Dictionary = _party.get_host_bonuses()
	var host_dv: int = int(host_bonuses.get("dv", 0))
	var host_pv: int = int(host_bonuses.get("pv", 0))
	return {
		"dv": 6 + dex_lv * 2 + eva_lv * 2 + int(eq.get("dv", 0)) + feat_dv + host_dv,
		"pv": int(eq.get("pv", 0)) + feat_pv + host_pv,
		"feat_dv": feat_dv,
		"feat_pv": feat_pv,
		"host_dv": host_dv,
		"host_pv": host_pv,
	}


static func _exceeds_fairy_equip_weight_cap(item: Dictionary) -> bool:
	var slot: String = String(item.get("equip_slot", ""))
	if slot not in ["weapon", "armor"]:
		return false
	var stack_count: int = maxi(1, int(item.get("count", 1)))
	var total_wt: float = float(item.get("weight", 0.0)) * float(stack_count)
	return total_wt > FAIRY_EQUIP_WEIGHT_CAP + 0.0001


func can_equip_item(item: Dictionary) -> Dictionary:
	if item.is_empty():
		return {"ok": false, "reason": "not_found", "message": ""}
	var slot: String = String(item.get("equip_slot", ""))
	if slot.is_empty() or slot not in InventoryManagerScript.EQUIPMENT_SLOTS:
		return {"ok": false, "reason": "not_equippable", "message": ""}
	if has_feat("fey_nimbleness") and _exceeds_fairy_equip_weight_cap(item):
		return {
			"ok": false,
			"reason": "too_heavy_for_fairy",
			"message": "Too heavy for your delicate Fairy frame to equip.",
		}
	return {"ok": true, "reason": "", "message": ""}


static func get_hotbar_item_tier(item: Dictionary) -> int:
	if item.is_empty():
		return 3
	var cat: String = String(item.get("category", ""))
	var btype: String = String(item.get("base_type_id", ""))
	if not String(item.get("equip_slot", "")).is_empty() or cat in ["weapon", "tool", "food", "meal", "consumable", "spellbook"] or btype in ["meal", "food"]:
		return 1
	if cat == "seed" or btype == "seed":
		return 2
	return 3


func use_hotbar_item(uid: String) -> Dictionary:
	var item: Dictionary = _inventory.get_item_by_uid(uid)
	if item.is_empty():
		return {"ok": false, "reason": "not_found"}
	var cat: String = String(item.get("category", ""))
	var btype: String = String(item.get("base_type_id", ""))
	if cat == "spellbook":
		return read_spellbook(uid)
	if not String(item.get("equip_slot", "")).is_empty() or cat in ["weapon", "tool", "armor", "accessory"]:
		return equip_item(uid)
	if cat in ["food", "meal", "consumable"] or btype in ["meal", "food", "ingredient"]:
		return eat_item(uid)
	if cat == "seed" or btype == "seed":
		return plant_seed(uid)
	return {"ok": false, "reason": "not_usable"}


func attack_tile_with_equipped(tile_pos: Vector2i) -> Dictionary:
	var ent: Dictionary = get_entity_at(tile_pos)
	if ent.is_empty() or String(ent.get("kind", "")) != "enemy":
		return {"ok": false, "reason": "no_enemy_at_tile", "turns_spent": 0}
	var r_info: Dictionary = get_equipped_ranged_info()
	if bool(r_info.get("is_ranged", false)):
		return ranged_attack_tile(tile_pos)
	if can_melee_attack_pos(tile_pos):
		return attack_enemy(String(ent.get("uid", "")))
	return {"ok": false, "reason": "out_of_range", "turns_spent": 0}


func get_melee_feat_modifiers(target_undamaged: bool = false) -> Dictionary:
	var crit_bonus: float = 0.0
	var dmg_bonus: int = 0
	var ferocity_active: bool = false
	var ambush_active: bool = false
	if has_feat("ferocity"):
		crit_bonus += FEROCITY_MELEE_CRIT_BONUS
		var cur_hp: int = int(_vitals.get("hp", 1))
		var max_hp: int = maxi(1, int(_vitals.get("max_hp", 100)))
		if cur_hp * 2 < max_hp:
			dmg_bonus += FEROCITY_LOW_HP_DAMAGE_BONUS
			ferocity_active = true
	if has_feat("ambush"):
		crit_bonus += AMBUSH_CRIT_BONUS
		if target_undamaged:
			dmg_bonus += AMBUSH_FIRST_HIT_DAMAGE_BONUS
			ambush_active = true
	return {
		"crit_bonus": crit_bonus,
		"damage_bonus": dmg_bonus,
		"ferocity_active": ferocity_active,
		"ambush_active": ambush_active,
	}


func _collect_feats_for_build(race_id: String, class_id: String) -> Array[String]:
	var feats: Array[String] = []
	for def: Dictionary in [_registry.get_race(race_id), _registry.get_class_def(class_id)]:
		var raw_feats: Variant = def.get("feats", [])
		if raw_feats is Array:
			for fvar: Variant in (raw_feats as Array):
				if fvar is Dictionary:
					var fid: String = String((fvar as Dictionary).get("id", ""))
					if not fid.is_empty() and not feats.has(fid):
						feats.append(fid)
	return feats


func _apply_character_build(build_config: Dictionary) -> int:
	_build_applied = true
	var raw_name: String = String(build_config.get("character_name", DEFAULT_CHARACTER_NAME)).strip_edges()
	_character_name = raw_name if not raw_name.is_empty() else DEFAULT_CHARACTER_NAME

	var req_race: String = String(build_config.get("race_id", DEFAULT_RACE_ID)).strip_edges().to_lower()
	_race_id = req_race if not _registry.get_race(req_race).is_empty() else DEFAULT_RACE_ID

	var req_class: String = String(build_config.get("class_id", DEFAULT_CLASS_ID)).strip_edges().to_lower()
	_class_id = req_class if not _registry.get_class_def(req_class).is_empty() else DEFAULT_CLASS_ID

	var req_mode: String = String(build_config.get("run_mode", DEFAULT_RUN_MODE)).strip_edges().to_lower()
	_run_mode = req_mode if req_mode in RUN_MODES else DEFAULT_RUN_MODE

	var race_def: Dictionary = _registry.get_race(_race_id)
	var class_def: Dictionary = _registry.get_class_def(_class_id)
	_active_feats = _collect_feats_for_build(_race_id, _class_id)

	# Apply attribute & skill modifiers and Potential nudges
	for def: Dictionary in [race_def, class_def]:
		var attr_mods: Variant = def.get("attribute_modifiers", {})
		if attr_mods is Dictionary:
			for attr_id: Variant in (attr_mods as Dictionary).keys():
				_progression.apply_attribute_modifier(String(attr_id), int((attr_mods as Dictionary)[attr_id]))
		var skill_mods: Variant = def.get("skill_modifiers", {})
		if skill_mods is Dictionary:
			for skill_id: Variant in (skill_mods as Dictionary).keys():
				_progression.apply_skill_modifier(String(skill_id), int((skill_mods as Dictionary)[skill_id]))
		var attr_pot_mods: Variant = def.get("attribute_potential_modifiers", {})
		if attr_pot_mods is Dictionary:
			for attr_id: Variant in (attr_pot_mods as Dictionary).keys():
				_progression.modify_attribute_potential(String(attr_id), float((attr_pot_mods as Dictionary)[attr_id]))
		var skill_pot_mods: Variant = def.get("skill_potential_modifiers", {})
		if skill_pot_mods is Dictionary:
			for skill_id: Variant in (skill_pot_mods as Dictionary).keys():
				_progression.modify_skill_potential(String(skill_id), float((skill_pot_mods as Dictionary)[skill_id]))

	_carry_weight_race_bonus = float(race_def.get("carry_weight_modifier", 0.0))
	_max_mp_build_bonus = int(race_def.get("max_mp_modifier", 0)) + int(class_def.get("max_mp_modifier", 0))
	var max_hp: int = maxi(30, 100 + int(race_def.get("max_hp_modifier", 0)) + int(class_def.get("max_hp_modifier", 0)))

	# Apply class starting gear (gracefully skipping or falling back for not-yet-added item types)
	var gear_var: Variant = class_def.get("starting_gear", [])
	if gear_var is Array:
		for gvar: Variant in (gear_var as Array):
			if not (gvar is Dictionary):
				continue
			var g: Dictionary = gvar as Dictionary
			var item_type_id: String = String(g.get("item_type_id", ""))
			if _registry.get_item_type(item_type_id).is_empty():
				var fb: String = String(g.get("fallback_item_type_id", ""))
				if not fb.is_empty() and not _registry.get_item_type(fb).is_empty():
					item_type_id = fb
				else:
					continue
			var mat_id: String = String(g.get("material_id", "wood"))
			var qual_id: String = String(g.get("quality_id", "normal"))
			var cnt: int = maxi(1, int(g.get("count", 1)))
			var item: Dictionary = _item_factory.create_item(_registry, item_type_id, mat_id, qual_id, cnt)
			if item.is_empty():
				continue
			_inventory.add_item(item)
			if bool(g.get("equip", false)) and bool(can_equip_item(item).get("ok", false)):
				_inventory.equip_item(String(item.get("uid", "")))

	var start_spells_var: Variant = class_def.get("starting_spells", [])
	if start_spells_var is Array:
		for svar: Variant in (start_spells_var as Array):
			var sid: String = String(svar).strip_edges()
			if not sid.is_empty():
				learn_spell(sid, true)

	return max_hp


func _sync_carry_weight() -> void:
	_vitals["carry_weight"] = _inventory.get_total_weight()


func create_item(
	base_type_id: String,
	material_id: String = "wood",
	quality_id: String = "normal",
	count: int = 1,
	crafting_skill_level: int = 1,
	overrides: Dictionary = {}
) -> Dictionary:
	return _item_factory.create_item(_registry, base_type_id, material_id, quality_id, count, crafting_skill_level, overrides)


func create_ingredient(ingredient_id: String, count: int = 1, quality_id: String = "normal") -> Dictionary:
	return _item_factory.create_ingredient(_registry, ingredient_id, count, quality_id)


func create_seed(crop_id: String, count: int = 1, quality_id: String = "normal") -> Dictionary:
	return _farming.create_seed(_registry, _item_factory, crop_id, count, quality_id)


func get_crop_at(pos: Vector2i) -> Dictionary:
	return _farming.get_crop_at(pos)


func get_crops() -> Array[Dictionary]:
	return _farming.get_all_crops()


func get_seed_upgrade_chance(crop_id: String) -> float:
	var farm_lv: int = int(_progression.get_skill("farming").get("level", 1))
	return _farming.get_seed_upgrade_chance(_registry, crop_id, farm_lv)


func plant_seed(seed_uid: String, target_pos: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var pos: Vector2i = _player_pos if target_pos.x < 0 else target_pos
	if not is_in_bounds(pos) or not _is_adjacent_or_same(pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot plant seeds.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var seed_item: Dictionary = _inventory.get_item_by_uid(seed_uid)
	if seed_item.is_empty() or String(seed_item.get("base_type_id", "")) != "seed":
		return {"ok": false, "reason": "invalid_seed", "turns_spent": 0, "sfx": "bump"}

	var crop_id: String = String(seed_item.get("crop_id", seed_item.get("variant_id", "")))
	var quality_id: String = String(seed_item.get("quality_id", "normal"))
	var tile: Dictionary = _tiles[pos.y][pos.x]
	var check: Dictionary = _farming.can_plant_at(_registry, tile, pos, get_entity_at(pos), crop_id)
	if not bool(check.get("ok", false)):
		var reason: String = String(check.get("reason", "cannot_plant"))
		if reason == "already_planted":
			_log("A crop is already growing on this tile.", "blocked")
		elif reason == "invalid_soil":
			var tdef: Dictionary = _registry.get_tile_def(String(tile.get("tile_id", "")))
			_log("Cannot plant on %s — find fertile meadow or homestead soil." % String(tdef.get("display_name", "this tile")), "blocked")
		return {"ok": false, "reason": reason, "turns_spent": 0, "sfx": "bump"}

	var rem: Dictionary = _inventory.remove_item(seed_uid, 1)
	if not bool(rem.get("ok", false)):
		return {"ok": false, "reason": "missing_seed", "turns_spent": 0, "sfx": "bump"}
	_sync_carry_weight()

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = PLANT_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	var plant_res: Dictionary = _farming.plant_crop(_registry, pos, crop_id, quality_id, _day, _turn_in_day)
	var plot: Dictionary = plant_res.get("plot", {})
	var crop_def: Dictionary = _registry.get_crop(crop_id)
	var plant_xp: float = float(crop_def.get("plant_xp", 8.0))
	var xp_res: Dictionary = gain_skill_xp("farming", plant_xp, "Planting")

	_log("You plant %s in the fertile soil." % String(seed_item.get("display_name", "a seed")), "farming")

	var adv: Dictionary = _advance_turns(PLANT_TURNS, true)
	return {
		"ok": true,
		"action": "plant",
		"pos": pos,
		"crop_id": crop_id,
		"quality_id": quality_id,
		"plot": plot,
		"stamina_spent": sta_cost,
		"turns_spent": PLANT_TURNS,
		"xp_result": xp_res,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "gather",
	}


func plant_seed_by_crop(crop_id: String, target_pos: Vector2i = Vector2i(-1, -1), quality_id: String = "") -> Dictionary:
	var best_uid: String = ""
	var best_tier: int = -1
	for it: Dictionary in _inventory.get_items():
		if String(it.get("base_type_id", "")) != "seed":
			continue
		if String(it.get("variant_id", "")) != crop_id:
			continue
		if not quality_id.is_empty():
			if String(it.get("quality_id", "")) == quality_id:
				best_uid = String(it["uid"])
				break
		else:
			var tier: int = int(it.get("quality_tier", 0))
			if tier > best_tier:
				best_tier = tier
				best_uid = String(it["uid"])
	if best_uid.is_empty():
		_log("No matching %s seed in inventory." % crop_id.capitalize(), "blocked")
		return {"ok": false, "reason": "no_seed", "turns_spent": 0, "sfx": "bump"}
	return plant_seed(best_uid, target_pos)


func harvest_crop_at(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot harvest crops.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var farm_lv: int = int(_progression.get_skill("farming").get("level", 1))
	var hres: Dictionary = _farming.harvest_crop(_registry, _item_factory, target_pos, farm_lv, _rng)
	if not bool(hres.get("ok", false)):
		var reason: String = String(hres.get("reason", "cannot_harvest"))
		if reason == "not_mature":
			_log("The crop is still growing (%s)." % String(hres.get("stage_name", "Growing")), "info")
		return {"ok": false, "reason": reason, "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = HARVEST_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	var ing_item: Dictionary = hres.get("ingredient_item", {})
	var seed_item: Dictionary = hres.get("seed_item", {})
	if not ing_item.is_empty():
		add_item_to_inventory(ing_item)
	if not seed_item.is_empty():
		add_item_to_inventory(seed_item)

	if bool(hres.get("seed_upgraded", false)):
		_log(
			"Harvested %d %s and discovered an improved %s!" % [
				int(hres.get("yield_count", 1)),
				String(ing_item.get("display_name", "crop")),
				String(seed_item.get("display_name", "seed")),
			],
			"farming"
		)
	else:
		_log(
			"Harvested %d %s and gathered %s." % [
				int(hres.get("yield_count", 1)),
				String(ing_item.get("display_name", "crop")),
				String(seed_item.get("display_name", "seed")),
			],
			"farming"
		)

	var xp_res: Dictionary = gain_skill_xp("farming", float(hres.get("harvest_xp", 24.0)), "Harvesting")
	var adv: Dictionary = _advance_turns(HARVEST_TURNS, true)

	hres["action"] = "harvest"
	hres["stamina_spent"] = sta_cost
	hres["turns_spent"] = HARVEST_TURNS
	hres["xp_result"] = xp_res
	hres["day_changed"] = bool(adv["day_changed"])
	hres["collapsed"] = bool(adv["collapsed"])
	hres["sfx"] = "day_transition" if bool(adv["day_changed"]) else "gather"
	return hres


func format_item_tooltip(item: Dictionary) -> String:
	var tip: String = ItemFactoryScript.format_tooltip(item)
	if not item.is_empty():
		var eq_check: Dictionary = can_equip_item(item)
		if not bool(eq_check.get("ok", true)) and String(eq_check.get("reason", "")) == "too_heavy_for_fairy":
			tip += "\n\n%s" % String(eq_check.get("message", "Too heavy for your delicate Fairy frame to equip."))
	return tip


func add_item_to_inventory(item: Dictionary) -> Dictionary:
	var res: Dictionary = _inventory.add_item(item)
	if bool(res.get("ok", false)):
		_sync_carry_weight()
	return res


func drop_item(uid: String, count: int = 1) -> Dictionary:
	var res: Dictionary = _inventory.remove_item(uid, count)
	if not bool(res.get("ok", false)):
		return res
	_sync_carry_weight()
	var rem: Dictionary = res.get("removed", {})
	var rem_cnt: int = int(rem.get("count", 1))
	var rem_name: String = String(rem.get("display_name", "item"))
	_log("Dropped %s%s." % [rem_name, " x%d" % rem_cnt if rem_cnt > 1 else ""], "action")
	res["sfx"] = "ui_click"
	return res


func get_inventory_items() -> Array[Dictionary]:
	return _inventory.get_items()


func get_inventory_item(uid: String) -> Dictionary:
	return _inventory.get_item_by_uid(uid)


func get_item_count(base_type_id: String, material_id: String = "", variant_id: String = "") -> int:
	return _inventory.get_item_count(base_type_id, material_id, variant_id)


func has_item(base_type_id: String, material_id: String = "", count: int = 1, variant_id: String = "") -> bool:
	return _inventory.has_item(base_type_id, material_id, count, variant_id)


func equip_item(uid: String) -> Dictionary:
	var cand: Dictionary = _inventory.get_item_by_uid(uid)
	if not cand.is_empty():
		var eq_check: Dictionary = can_equip_item(cand)
		if not bool(eq_check.get("ok", false)) and String(eq_check.get("reason", "")) == "too_heavy_for_fairy":
			var item_name: String = String(cand.get("display_name", "item"))
			_log("The %s is too heavy for your delicate Fairy frame to equip." % item_name, "blocked")
			return {
				"ok": false,
				"reason": "too_heavy_for_fairy",
				"message": String(eq_check.get("message", "")),
				"sfx": "bump",
			}
	var res: Dictionary = _inventory.equip_item(uid)
	if not bool(res.get("ok", false)):
		return res
	_sync_carry_weight()
	var eq: Dictionary = res.get("equipped", {})
	var slot: String = String(res.get("slot", ""))
	_log("Equipped %s in %s slot." % [String(eq.get("display_name", "item")), slot.capitalize()], "action")
	res["sfx"] = "equip"
	return res


func unequip_slot(slot: String) -> Dictionary:
	var res: Dictionary = _inventory.unequip_slot(slot)
	if not bool(res.get("ok", false)):
		return res
	_sync_carry_weight()
	var prev: Dictionary = res.get("unequipped", {})
	_log("Unequipped %s from %s slot." % [String(prev.get("display_name", "item")), slot.capitalize()], "action")
	res["sfx"] = "ui_click"
	return res


func get_equipment() -> Dictionary:
	return _inventory.get_equipment()


func get_equipment_bonuses() -> Dictionary:
	return _inventory.get_equipment_bonuses()


func set_player_pos_for_test(pos: Vector2i) -> void:
	if is_in_bounds(pos):
		_player_pos = pos
		_recompute_visibility()


func set_tile_ore_material_for_test(pos: Vector2i, material_id: String) -> void:
	if is_in_bounds(pos):
		(_tiles[pos.y][pos.x] as Dictionary)["ore_material"] = material_id


func set_station_at(pos: Vector2i, station_id: String) -> void:
	if is_in_bounds(pos):
		var tile: Dictionary = _tiles[pos.y][pos.x]
		if station_id.is_empty():
			tile.erase("station_id")
		else:
			tile["station_id"] = station_id


func get_nearby_stations() -> Array[String]:
	var found: Dictionary = {"hand": true}
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var p: Vector2i = Vector2i(_player_pos.x + dx, _player_pos.y + dy)
			if not is_in_bounds(p):
				continue
			var tile: Dictionary = _tiles[p.y][p.x]
			for key: String in ["station_id", "building_id", "tile_id"]:
				var val: String = String(tile.get(key, ""))
				if val in CraftingSystemScript.STATION_ORDER:
					found[val] = true
			var ent: Dictionary = get_entity_at(p)
			if not ent.is_empty():
				for ekey: String in ["station_id", "building_id", "id"]:
					var eval: String = String(ent.get(ekey, ""))
					if eval in CraftingSystemScript.STATION_ORDER:
						found[eval] = true
	for placed_sid: String in _building.get_nearby_stations(_player_pos):
		found[placed_sid] = true
	var out: Array[String] = []
	for st: String in CraftingSystemScript.STATION_ORDER:
		if found.has(st):
			out.append(st)
	return out


func has_nearby_station(station_id: String) -> bool:
	if station_id.is_empty() or station_id == "hand":
		return true
	return station_id in get_nearby_stations()


func get_crafting_recipes() -> Array[Dictionary]:
	var raw: Dictionary = _registry.get_recipes()
	var list: Array[Dictionary] = []
	for rec_id: String in raw.keys():
		list.append(raw[rec_id] as Dictionary)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = CraftingSystemScript.STATION_ORDER.find(String(a.get("station", "hand")))
		var sb: int = CraftingSystemScript.STATION_ORDER.find(String(b.get("station", "hand")))
		if sa != sb:
			return sa < sb
		return String(a.get("display_name", "")) < String(b.get("display_name", ""))
	)
	return list


func preview_craft(recipe_id: String, material_id: String = "") -> Dictionary:
	return CraftingSystemScript.build_preview(
		_registry,
		_item_factory,
		_inventory,
		get_nearby_stations(),
		_progression.get_skill_level("crafting"),
		recipe_id,
		material_id
	)


func craft_recipe(recipe_id: String, material_id: String = "") -> Dictionary:
	var nearby: Array[String] = get_nearby_stations()
	var check: Dictionary = CraftingSystemScript.check_can_craft(_registry, _inventory, nearby, recipe_id, material_id)
	if not bool(check.get("ok", false)):
		var reason: String = String(check.get("reason", "cannot_craft"))
		if reason == "missing_station":
			var st_name: String = CraftingSystemScript.get_station_display_name(String(check.get("required_station", "")))
			_log("Cannot craft: must stand adjacent to a %s." % st_name, "blocked")
		elif reason == "missing_materials":
			_log("Cannot craft: missing required materials.", "blocked")
		return {
			"ok": false,
			"reason": reason,
			"required_station": String(check.get("required_station", "")),
			"turns_spent": 0,
			"sfx": "bump",
		}

	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot craft.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var recipe: Dictionary = check["recipe"]
	var chosen_mat: String = String(check["material_id"])
	var turns: int = maxi(1, int(recipe.get("turns", CraftingSystemScript.DEFAULT_CRAFT_TURNS)))
	var base_sta: int = maxi(0, int(recipe.get("stamina_cost", CraftingSystemScript.DEFAULT_CRAFT_STAMINA)))
	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = base_sta + int(enc["extra_stamina_cost"])

	# Consume inputs
	for inp: Dictionary in check["inputs_status"]:
		_inventory.remove_matching_items(
			String(inp["base_type_id"]),
			String(inp["material_id"]),
			int(inp["need"]),
			String(inp["variant_id"])
		)

	consume_stamina(sta_cost)

	var craft_lv: int = _progression.get_skill_level("crafting")
	var quality_id: String = "normal"
	var quality_roll: Dictionary = {}
	if bool(recipe.get("rolls_quality", false)):
		quality_roll = CraftingSystemScript.roll_quality(_rng, craft_lv)
		quality_id = String(quality_roll["quality_id"])

	var out_type: String = String(recipe.get("output_type_id", ""))
	var out_count: int = maxi(1, int(recipe.get("output_count", 1)))
	var overrides: Dictionary = {}
	if out_type == "ingot" and chosen_mat == "wood":
		overrides["display_name"] = "Wood Plank"

	var crafted_item: Dictionary = _item_factory.create_item(
		_registry,
		out_type,
		chosen_mat,
		quality_id,
		out_count,
		craft_lv,
		overrides
	)
	add_item_to_inventory(crafted_item)

	var count_suffix: String = " x%d" % out_count if out_count > 1 else ""
	_log("Crafted %s%s." % [String(crafted_item.get("display_name", "item")), count_suffix], "craft")

	var base_xp: float = float(recipe.get("base_xp", CraftingSystemScript.DEFAULT_CRAFT_XP))
	var xp_res: Dictionary = gain_skill_xp("crafting", base_xp, "Crafting")
	var adv: Dictionary = _advance_turns(turns, true)

	return {
		"ok": true,
		"action": "craft",
		"recipe_id": recipe_id,
		"material_id": chosen_mat,
		"quality_id": quality_id,
		"quality_roll": quality_roll,
		"item": crafted_item,
		"stamina_spent": sta_cost,
		"turns_spent": turns,
		"xp_result": xp_res,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "craft",
	}


func preview_cook(ingredient_ids: Array) -> Dictionary:
	var typed_ids: Array[String] = []
	for entry: Variant in ingredient_ids:
		typed_ids.append(String(entry))
	return CookingSystemScript.build_preview(
		_registry,
		_inventory,
		has_nearby_station("cooking_station"),
		_progression.get_skill_level("cooking"),
		typed_ids
	)


func cook_meal(ingredient_ids: Array) -> Dictionary:
	var typed_ids: Array[String] = []
	for entry: Variant in ingredient_ids:
		typed_ids.append(String(entry))
	if not has_nearby_station("cooking_station"):
		_log("Cannot cook: must stand adjacent to a Cooking Station.", "blocked")
		return {"ok": false, "reason": "missing_station", "turns_spent": 0, "sfx": "bump"}

	var val: Dictionary = CookingSystemScript.validate_ingredients(_registry, _inventory, typed_ids)
	if not bool(val.get("ok", false)):
		var reason: String = String(val.get("reason", "invalid_ingredients"))
		if reason == "invalid_ingredient_count":
			_log("Cooking requires 1 to 3 ingredients.", "blocked")
		else:
			_log("Cannot cook: missing required ingredients.", "blocked")
		return {"ok": false, "reason": reason, "turns_spent": 0, "sfx": "bump"}

	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot cook.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = CookingSystemScript.COOK_STAMINA_COST + int(enc["extra_stamina_cost"])
	var turns: int = CookingSystemScript.COOK_TURNS

	var counts: Dictionary = val["counts"]
	for ing_id: String in counts.keys():
		_inventory.remove_matching_items("ingredient", "", int(counts[ing_id]), ing_id)

	consume_stamina(sta_cost)

	var cook_lv: int = _progression.get_skill_level("cooking")
	var meal_item: Dictionary = CookingSystemScript.build_meal_item(_registry, _item_factory, typed_ids, cook_lv)
	add_item_to_inventory(meal_item)

	_log("Cooked %s." % String(meal_item.get("display_name", "a meal")), "cook")

	var base_xp: float = CookingSystemScript.BASE_COOK_XP + float(typed_ids.size()) * CookingSystemScript.PER_INGREDIENT_COOK_XP
	var xp_res: Dictionary = gain_skill_xp("cooking", base_xp, "Cooking")
	var adv: Dictionary = _advance_turns(turns, true)

	return {
		"ok": true,
		"action": "cook",
		"meal": meal_item,
		"ingredients_used": typed_ids,
		"stamina_spent": sta_cost,
		"turns_spent": turns,
		"xp_result": xp_res,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "cook",
	}


func eat_item(uid: String) -> Dictionary:
	var item: Dictionary = _inventory.get_item_by_uid(uid)
	if item.is_empty():
		return {"ok": false, "reason": "not_found", "turns_spent": 0, "sfx": "bump"}

	var btype: String = String(item.get("base_type_id", ""))
	if btype != "meal" and btype != "ingredient":
		return {"ok": false, "reason": "not_edible", "turns_spent": 0, "sfx": "bump"}

	var rem: Dictionary = _inventory.remove_item(uid, 1)
	if not bool(rem.get("ok", false)):
		return {"ok": false, "reason": "remove_failed", "turns_spent": 0, "sfx": "bump"}
	_sync_carry_weight()

	var item_name: String = String(item.get("display_name", "Food"))
	var nutrition: int = maxi(1, int(item.get("nutrition", 5)))
	var hunger_before: int = int(ceil(_hunger_exact))
	restore_hunger(float(nutrition))
	var hunger_gained: int = int(_vitals["hunger"]) - hunger_before

	var mp_before: int = int(_vitals.get("mp", 0))
	var mp_restore_amt: int = maxi(8, int(round(float(nutrition) * 0.45))) if btype == "meal" else maxi(2, int(round(float(nutrition) * 0.2)))
	restore_mp(mp_restore_amt)
	var mp_gained: int = int(_vitals.get("mp", 0)) - mp_before

	var xp_results: Array[Dictionary] = []
	var pot_results: Array[Dictionary] = []
	var affected_attrs: Array[String] = []

	if btype == "meal":
		var xp_map: Variant = item.get("attribute_xp_map", {})
		var pot_restore: float = clampf(
			float(item.get("potential_restore", CookingSystemScript.MIN_POTENTIAL_RESTORE)),
			CookingSystemScript.MIN_POTENTIAL_RESTORE,
			CookingSystemScript.MAX_POTENTIAL_RESTORE
		)
		if xp_map is Dictionary:
			for attr_id: String in (xp_map as Dictionary).keys():
				var xp_val: float = float((xp_map as Dictionary)[attr_id])
				if xp_val > 0.0:
					affected_attrs.append(attr_id)
					xp_results.append(gain_attribute_xp(attr_id, xp_val, "Meal: %s" % item_name))
					pot_results.append(modify_attribute_potential(attr_id, pot_restore, item_name))

		# Restore Potential for linked skills of affected attributes
		var all_skills: Dictionary = _registry.get_skills()
		for skill_id: String in all_skills.keys():
			var sdef: Dictionary = all_skills[skill_id]
			if String(sdef.get("parent_attribute", "")) in affected_attrs:
				pot_results.append(modify_skill_potential(skill_id, pot_restore, item_name))

		var mp_note: String = " and %d MP" % mp_gained if mp_gained > 0 else ""
		_log(
			"You eat %s, restoring %d Hunger%s and refreshing your potential." % [
				item_name,
				hunger_gained,
				mp_note,
			],
			"cook"
		)
	else:
		var attr_id: String = String(item.get("attribute_id", ""))
		var attr_xp: float = float(item.get("attribute_xp", 0.0)) * 0.5
		if not attr_id.is_empty() and attr_xp > 0.0:
			affected_attrs.append(attr_id)
			xp_results.append(gain_attribute_xp(attr_id, attr_xp, "Snack: %s" % item_name))
		var raw_mp_note: String = " and %d MP" % mp_gained if mp_gained > 0 else ""
		_log(
			"You eat raw %s, restoring %d Hunger%s." % [
				item_name,
				hunger_gained,
				raw_mp_note,
			],
			"cook"
		)

	var adv: Dictionary = _advance_turns(1, false)
	return {
		"ok": true,
		"action": "eat",
		"item_name": item_name,
		"hunger_restored": hunger_gained,
		"mp_restored": mp_gained,
		"xp_results": xp_results,
		"potential_results": pot_results,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "eat",
	}


func _is_adjacent_or_same(pos: Vector2i) -> bool:
	var dx: int = absi(_player_pos.x - pos.x)
	var dy: int = absi(_player_pos.y - pos.y)
	return maxi(dx, dy) <= 1


func get_homestead_goat_pos() -> Vector2i:
	for ent: Dictionary in _entities:
		if String(ent.get("id", "")) == "homestead_goat":
			return ent.get("pos", Vector2i(-1, -1))
	return Vector2i(-1, -1)


func is_near_homestead_goat() -> bool:
	if _party.get_mounted_companion_id() == "homestead_goat":
		return true
	if _party.is_active("homestead_goat"):
		var goat_comp: Dictionary = _party.get_companion("homestead_goat")
		if _is_adjacent_or_same(goat_comp.get("pos", Vector2i(-1, -1)) as Vector2i):
			return true
	var gpos: Vector2i = get_homestead_goat_pos()
	if gpos.x < 0:
		return false
	return _is_adjacent_or_same(gpos)


func can_milk_goat_today() -> bool:
	return _goat_last_milked_day < _day


func get_homestead_chicken_pos() -> Vector2i:
	for ent: Dictionary in _entities:
		if String(ent.get("id", "")) == "homestead_chicken":
			return ent.get("pos", Vector2i(-1, -1))
	return Vector2i(-1, -1)


func is_near_homestead_chicken() -> bool:
	if _party.get_hosted_companion_id() == "homestead_chicken":
		return true
	if _party.is_active("homestead_chicken"):
		var ch_comp: Dictionary = _party.get_companion("homestead_chicken")
		if _is_adjacent_or_same(ch_comp.get("pos", Vector2i(-1, -1)) as Vector2i):
			return true
	var cpos: Vector2i = get_homestead_chicken_pos()
	if cpos.x < 0:
		return false
	return _is_adjacent_or_same(cpos)


func can_collect_egg_today() -> bool:
	return _chicken_last_egg_day < _day


func collect_chicken_egg() -> Dictionary:
	if not is_near_homestead_chicken():
		_log("Move beside the Homestead Chicken to collect an egg.", "blocked")
		return {"ok": false, "reason": "not_near_chicken", "turns_spent": 0, "sfx": "bump"}
	if not can_collect_egg_today():
		_log("The Homestead Chicken has already laid an egg today. Return on Day %d." % (_day + 1), "info")
		return {"ok": false, "reason": "already_collected_today", "turns_spent": 0, "sfx": "bump"}
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot gather eggs.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = MILK_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	_chicken_last_egg_day = _day
	var egg_item: Dictionary = create_ingredient("egg", 1)
	add_item_to_inventory(egg_item)

	_log("You collect a warm Fresh Egg from the Homestead Chicken.", "gather")
	var adv: Dictionary = _advance_turns(MILK_TURNS, true)

	return {
		"ok": true,
		"action": "collect_egg",
		"item_gained": egg_item,
		"stamina_spent": sta_cost,
		"turns_spent": MILK_TURNS,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "gather",
	}


func chop_tree(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var tile: Dictionary = _tiles[target_pos.y][target_pos.x]
	if String(tile.get("tile_id", "")) != "tree":
		return {"ok": false, "reason": "invalid_target", "turns_spent": 0, "sfx": "bump"}
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot chop tree.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var tool: Dictionary = _inventory.find_best_tool("axe")
	if tool.is_empty():
		_log("Cannot chop Timber Tree: no usable Axe in inventory.", "blocked")
		return {"ok": false, "reason": "no_tool", "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = CHOP_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	var tool_uid: String = String(tool["uid"])
	var dur_res: Dictionary = _inventory.damage_tool(tool_uid, 1)
	var tool_broken: bool = bool(dur_res.get("broken", false))

	tile["tile_id"] = "forest_floor"
	var log_item: Dictionary = create_item("log", "wood", "normal", 1)
	add_item_to_inventory(log_item)

	_log("You chop down the tree with your %s and gather a Wood Log." % String(tool["display_name"]), "gather")
	if tool_broken:
		_log("Your %s broke!" % String(tool["display_name"]), "warning")

	var xp_res: Dictionary = gain_skill_xp("woodcutting", CHOP_BASE_XP, "Woodcutting")
	var adv: Dictionary = _advance_turns(CHOP_TURNS, true)

	return {
		"ok": true,
		"action": "chop",
		"pos": target_pos,
		"tool_uid": tool_uid,
		"tool_name": String(tool["display_name"]),
		"tool_broken": tool_broken,
		"item_gained": log_item,
		"stamina_spent": sta_cost,
		"turns_spent": CHOP_TURNS,
		"xp_result": xp_res,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "chop",
	}


func mine_tile(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var tile: Dictionary = _tiles[target_pos.y][target_pos.x]
	var tile_id: String = String(tile.get("tile_id", ""))
	if tile_id != "rock_wall" and tile_id != "ore_vein":
		return {"ok": false, "reason": "invalid_target", "turns_spent": 0, "sfx": "bump"}
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot mine.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var tool: Dictionary = _inventory.find_best_tool("pickaxe")
	if tool.is_empty():
		_log("Cannot mine: no usable Pickaxe in inventory.", "blocked")
		return {"ok": false, "reason": "no_tool", "turns_spent": 0, "sfx": "bump"}

	var ore_mat_id: String = String(tile.get("ore_material", "stone" if tile_id == "rock_wall" else "copper"))
	var mat_def: Dictionary = _registry.get_material(ore_mat_id)
	if mat_def.is_empty():
		ore_mat_id = "stone"
		mat_def = _registry.get_material("stone")

	var req_hardness: int = int(mat_def.get("min_tool_hardness", 1))
	var tool_hardness: int = int(tool.get("hardness", 1))
	var mat_name: String = String(mat_def.get("display_name", ore_mat_id.capitalize()))

	if tool_hardness < req_hardness:
		_log(
			"Your %s is too soft for this %s vein." % [
				String(tool["display_name"]),
				mat_name,
			],
			"blocked"
		)
		return {
			"ok": false,
			"reason": "hardness_too_low",
			"tool_hardness": tool_hardness,
			"required_hardness": req_hardness,
			"ore_material": ore_mat_id,
			"turns_spent": 0,
			"sfx": "bump",
		}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = MINE_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	var tool_uid: String = String(tool["uid"])
	var dur_res: Dictionary = _inventory.damage_tool(tool_uid, 1)
	var tool_broken: bool = bool(dur_res.get("broken", false))

	tile["tile_id"] = "cavern_floor" if String(tile.get("biome", "")) == "underground_cavern" else "highland_ground"
	tile.erase("ore_material")
	var ore_item: Dictionary = create_item("ore", ore_mat_id, "normal", 1)
	add_item_to_inventory(ore_item)

	_log(
		"You mine the %s vein with your %s and gather %s." % [
			mat_name,
			String(tool["display_name"]),
			String(ore_item["display_name"]),
		],
		"gather"
	)
	if tool_broken:
		_log("Your %s broke!" % String(tool["display_name"]), "warning")

	var base_xp: float = MINE_BASE_XP + float(int(mat_def.get("hardness", 1))) * 2.0
	var xp_res: Dictionary = gain_skill_xp("mining", base_xp, "Mining")
	var adv: Dictionary = _advance_turns(MINE_TURNS, true)

	return {
		"ok": true,
		"action": "mine",
		"pos": target_pos,
		"ore_material": ore_mat_id,
		"tool_uid": tool_uid,
		"tool_name": String(tool["display_name"]),
		"tool_broken": tool_broken,
		"item_gained": ore_item,
		"stamina_spent": sta_cost,
		"turns_spent": MINE_TURNS,
		"xp_result": xp_res,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "mine",
	}


func get_fishing_odds(tool: Dictionary) -> Dictionary:
	var rod_hardness: int = maxi(1, int(tool.get("hardness", 1)))
	var fish_lv: int = _progression.get_skill_level("fishing")
	var high_q: float = clampf(0.10 + float(rod_hardness - 1) * 0.08 + float(maxi(0, fish_lv - 1)) * 0.03, 0.10, 0.85)
	var bonus_ch: float = clampf(0.15 + float(rod_hardness - 1) * 0.06 + float(maxi(0, fish_lv - 1)) * 0.02, 0.15, 0.65)
	return {
		"rod_hardness": rod_hardness,
		"high_quality_chance": high_q,
		"bonus_chance": bonus_ch,
	}


func _roll_fishing_quality(rod_hardness: int, high_quality_chance: float) -> String:
	if _rng.randf() >= high_quality_chance:
		return "normal"
	var tier_roll: float = _rng.randf()
	if rod_hardness >= 6 and tier_roll < 0.20:
		return "masterwork"
	if rod_hardness >= 3 and tier_roll < 0.45:
		return "superior"
	return "fine"


func _roll_fishing_bonus_catch(rod_hardness: int, target_pos: Vector2i) -> Dictionary:
	var roll: float = _rng.randf()
	if roll < 0.45:
		var gold_amt: int = _rng.randi_range(6 + rod_hardness, 14 + rod_hardness * 2)
		add_gold(gold_amt)
		_emit_popup(target_pos, "+%d g" % gold_amt, Color(1.0, 0.88, 0.35, 1.0), "loot")
		return {
			"kind": "gold",
			"gold": gold_amt,
			"label": "a sunken pouch of %d g" % gold_amt,
		}
	if roll < 0.80:
		var carp_qual: String = "fine" if rod_hardness >= 4 else "normal"
		var carp: Dictionary = create_ingredient("golden_carp", 1, carp_qual)
		add_item_to_inventory(carp)
		_emit_popup(target_pos, "+GOLDEN CARP!", Color(1.0, 0.86, 0.32, 1.0), "loot")
		return {
			"kind": "golden_carp",
			"item": carp,
			"label": "a rare %s" % String(carp.get("display_name", "Golden Carp")),
		}
	var mat_id: String = "silver" if rod_hardness >= 6 else ("iron" if rod_hardness >= 4 else "copper")
	var item_type: String = "ring" if _rng.randi_range(0, 1) == 0 else "amulet"
	var qual_id: String = "fine" if rod_hardness >= 5 else "normal"
	var trinket: Dictionary = create_item(item_type, mat_id, qual_id, 1)
	add_item_to_inventory(trinket)
	_emit_popup(target_pos, "+SUNKEN LOOT!", Color(0.62, 0.96, 0.85, 1.0), "loot")
	return {
		"kind": "treasure",
		"item": trinket,
		"label": "a sunken %s" % String(trinket.get("display_name", "Trinket")),
	}


func fish_at(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var tile: Dictionary = _tiles[target_pos.y][target_pos.x]
	if String(tile.get("tile_id", "")) != "water":
		return {"ok": false, "reason": "invalid_target", "turns_spent": 0, "sfx": "bump"}
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot fish.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var tool: Dictionary = _inventory.find_best_tool("fishing_rod")
	if tool.is_empty():
		_log("Cannot fish: no usable Fishing Rod in inventory.", "blocked")
		return {"ok": false, "reason": "no_tool", "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = FISH_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	var tool_uid: String = String(tool["uid"])
	var dur_res: Dictionary = _inventory.damage_tool(tool_uid, 1)
	var tool_broken: bool = bool(dur_res.get("broken", false))

	var odds: Dictionary = get_fishing_odds(tool)
	var rod_hardness: int = int(odds["rod_hardness"])
	var fish_qual: String = _roll_fishing_quality(rod_hardness, float(odds["high_quality_chance"]))
	var fish_item: Dictionary = create_ingredient("fish", 1, fish_qual)
	add_item_to_inventory(fish_item)

	var bonus_catch: Dictionary = {}
	if _rng.randf() < float(odds["bonus_chance"]):
		bonus_catch = _roll_fishing_bonus_catch(rod_hardness, target_pos)

	if bonus_catch.is_empty():
		_log("You cast your %s and catch a %s." % [String(tool["display_name"]), String(fish_item.get("display_name", "River Fish"))], "gather")
	else:
		_log("You cast your %s and catch a %s — plus %s!" % [
			String(tool["display_name"]),
			String(fish_item.get("display_name", "River Fish")),
			String(bonus_catch.get("label", "a bonus find")),
		], "level_up")
	if tool_broken:
		_log("Your %s snapped!" % String(tool["display_name"]), "warning")

	var xp_res: Dictionary = gain_skill_xp("fishing", FISH_BASE_XP, "Fishing")
	var adv: Dictionary = _advance_turns(FISH_TURNS, true)

	return {
		"ok": true,
		"action": "fish",
		"pos": target_pos,
		"tool_uid": tool_uid,
		"tool_name": String(tool["display_name"]),
		"tool_broken": tool_broken,
		"item_gained": fish_item,
		"bonus_catch": bonus_catch,
		"stamina_spent": sta_cost,
		"turns_spent": FISH_TURNS,
		"xp_result": xp_res,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else ("chest" if not bonus_catch.is_empty() else "fish"),
	}


func forage_at(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var tile: Dictionary = _tiles[target_pos.y][target_pos.x]
	if String(tile.get("tile_id", "")) != "wild_mushroom":
		return {"ok": false, "reason": "invalid_target", "turns_spent": 0, "sfx": "bump"}
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot forage.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = FORAGE_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	tile["tile_id"] = "forest_floor"
	var mush_item: Dictionary = create_ingredient("mushroom", 1)
	add_item_to_inventory(mush_item)

	_log("You forage a Wild Mushroom.", "gather")
	var xp_res: Dictionary = gain_attribute_xp("perception", FORAGE_BASE_XP, "Foraging")
	var adv: Dictionary = _advance_turns(FORAGE_TURNS, true)

	return {
		"ok": true,
		"action": "forage",
		"pos": target_pos,
		"item_gained": mush_item,
		"stamina_spent": sta_cost,
		"turns_spent": FORAGE_TURNS,
		"xp_result": xp_res,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "gather",
	}


func milk_goat() -> Dictionary:
	if not is_near_homestead_goat():
		_log("Move beside the Homestead Goat to milk it.", "blocked")
		return {"ok": false, "reason": "not_near_goat", "turns_spent": 0, "sfx": "bump"}
	if not can_milk_goat_today():
		_log("The Homestead Goat has already been milked today. Return on Day %d." % (_day + 1), "info")
		return {"ok": false, "reason": "already_milked_today", "turns_spent": 0, "sfx": "bump"}
	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot milk the goat.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = MILK_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	_goat_last_milked_day = _day
	var milk_item: Dictionary = create_ingredient("milk", 1)
	add_item_to_inventory(milk_item)

	_log("You milk the Homestead Goat and collect Fresh Milk.", "gather")
	var adv: Dictionary = _advance_turns(MILK_TURNS, true)

	return {
		"ok": true,
		"action": "milk",
		"item_gained": milk_item,
		"stamina_spent": sta_cost,
		"turns_spent": MILK_TURNS,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "gather",
	}


func gather_at(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var ent: Dictionary = get_entity_at(target_pos)
	if not ent.is_empty():
		var ent_id: String = String(ent.get("id", ""))
		if ent_id == "homestead_goat":
			return milk_goat()
		if ent_id == "homestead_chicken":
			return collect_chicken_egg()
		if _is_friendly_homestead_npc(ent):
			return _interact_friendly_npc(ent)
	var tile: Dictionary = _tiles[target_pos.y][target_pos.x]
	var tile_id: String = String(tile.get("tile_id", ""))
	match tile_id:
		"tree":
			return chop_tree(target_pos)
		"rock_wall", "ore_vein":
			return mine_tile(target_pos)
		"water":
			return fish_at(target_pos)
		"wild_mushroom":
			return forage_at(target_pos)
		_:
			return {"ok": false, "reason": "nothing_to_gather", "turns_spent": 0, "sfx": "bump"}


func interact() -> Dictionary:
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "run_over": true, "turns_spent": 0, "sfx": "bump"}
	# 0. Standing on dungeon stairs or return portal
	var cur_tid: String = String((_tiles[_player_pos.y][_player_pos.x] as Dictionary).get("tile_id", ""))
	if cur_tid == "dungeon_entrance" and not is_in_dungeon():
		return descend_dungeon()
	if cur_tid == "return_portal" and is_in_dungeon():
		return use_return_portal()
	if cur_tid == "dungeon_stairs_down" and is_in_dungeon():
		return descend_dungeon()
	if cur_tid == "dungeon_stairs_up" and is_in_dungeon():
		return ascend_dungeon()

	# 0b. Adjacent treasure chest, Traveling Merchant, or hostile enemy
	var cardinal_dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d: Vector2i in cardinal_dirs:
		var adj: Vector2i = _player_pos + d
		if not is_in_bounds(adj):
			continue
		var adj_tid: String = String((_tiles[adj.y][adj.x] as Dictionary).get("tile_id", ""))
		if adj_tid == "treasure_chest":
			return open_treasure_chest(adj)
		if adj_tid == "boss_reward_chest":
			return open_boss_reward_chest(adj)
		if adj_tid == "return_portal" and is_in_dungeon():
			return use_return_portal()
		var adj_ent: Dictionary = get_entity_at(adj)
		if not adj_ent.is_empty() and String(adj_ent.get("kind", "")) == "enemy":
			return attack_enemy(String(adj_ent.get("uid", "")))
		if not adj_ent.is_empty() and String(adj_ent.get("id", "")) == MerchantSystemScript.MERCHANT_ENTITY_ID:
			return _open_merchant_interaction()

	# 0c. Interactive placed structure (Storage Chest, Door, Bed) on overworld
	if not is_in_dungeon():
		var adj_struct: Dictionary = _building.find_adjacent_interactive(_player_pos)
		if not adj_struct.is_empty():
			return interact_structure(adj_struct["pos"] as Vector2i)

	# 0d. Standing on a mature crop (overworld)
	if not is_in_dungeon() and _farming.is_crop_mature(_player_pos):
		return harvest_crop_at(_player_pos)

	# 1. Standing on wild mushroom
	if String((_tiles[_player_pos.y][_player_pos.x] as Dictionary).get("tile_id", "")) == "wild_mushroom":
		return forage_at(_player_pos)

	# 1b. Adjacent mature crop
	var dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d: Vector2i in dirs:
		var adj: Vector2i = _player_pos + d
		if is_in_bounds(adj) and _farming.is_crop_mature(adj):
			return harvest_crop_at(adj)

	# 2. Adjacent Homestead Goat (if milkable today) or Homestead Chicken (if egg ready today)
	if is_near_homestead_goat() and can_milk_goat_today():
		return milk_goat()
	if is_near_homestead_chicken() and can_collect_egg_today():
		return collect_chicken_egg()

	# 3. Adjacent wild mushroom, water, ore/rock, or tree
	for d: Vector2i in dirs:
		var adj: Vector2i = _player_pos + d
		if is_in_bounds(adj) and String((_tiles[adj.y][adj.x] as Dictionary).get("tile_id", "")) == "wild_mushroom":
			return forage_at(adj)
	for d: Vector2i in dirs:
		var adj: Vector2i = _player_pos + d
		if is_in_bounds(adj) and String((_tiles[adj.y][adj.x] as Dictionary).get("tile_id", "")) == "water":
			return fish_at(adj)
	for d: Vector2i in dirs:
		var adj: Vector2i = _player_pos + d
		if not is_in_bounds(adj):
			continue
		var tid: String = String((_tiles[adj.y][adj.x] as Dictionary).get("tile_id", ""))
		if tid in ["ore_vein", "rock_wall", "tree"]:
			return gather_at(adj)

	# 4. Already-milked goat / already-collected chicken message if standing beside them
	if is_near_homestead_goat():
		return milk_goat()
	if is_near_homestead_chicken():
		return collect_chicken_egg()

	# 4b. Adjacent friendly homestead animals & companions (Elin-style flavor interaction)
	for d: Vector2i in dirs:
		var adj: Vector2i = _player_pos + d
		if not is_in_bounds(adj):
			continue
		var adj_ent: Dictionary = get_entity_at(adj)
		if _is_friendly_homestead_npc(adj_ent):
			return _interact_friendly_npc(adj_ent)

	# 5. Default fallback: wait 1 turn
	return wait_turn()


func _is_friendly_homestead_npc(ent: Dictionary) -> bool:
	if ent.is_empty():
		return false
	var eid: String = String(ent.get("id", ""))
	return eid in ["homestead_chicken", "loyal_hound", "putit_pet"]


func _interact_friendly_npc(ent: Dictionary) -> Dictionary:
	var eid: String = String(ent.get("id", ""))
	var ename: String = String(ent.get("display_name", "Friend"))
	var msg: String = "You greet the %s." % ename
	match eid:
		"homestead_chicken":
			msg = "The Homestead Chicken fluffs its feathers and clucks contentedly."
		"loyal_hound":
			msg = "You pat the Loyal Hound behind its ears. It wags its tail eagerly!"
		"putit_pet":
			msg = "You gently poke the Putit Pet. It wobbles happily with a soft *boing*!"
	_log(msg, "interact")
	return {
		"ok": true,
		"action": "pet_npc",
		"entity_id": eid,
		"turns_spent": 0,
		"sfx": "ui_click",
	}


func _log_level_ups(level_ups: Array) -> void:
	for lu: Variant in level_ups:
		if lu is Dictionary:
			var d: Dictionary = lu as Dictionary
			_log("%s reached Lv.%d!" % [String(d["display_name"]), int(d["new_level"])], "level_up")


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
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "run_over": true, "turns_spent": 0, "sfx": "bump"}
	if dir == Vector2i.ZERO:
		return wait_turn()

	var enc: Dictionary = get_encumbrance_state()
	if bool(enc["movement_blocked"]):
		_log("You are overburdened and cannot move — drop some items to lighten your load.", "warning")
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
		if String(blocking_entity.get("kind", "")) == "enemy":
			return attack_enemy(String(blocking_entity.get("uid", "")))
		if String(blocking_entity.get("kind", "")) == "party_companion":
			var swap_cid: String = String(blocking_entity.get("companion_id", blocking_entity.get("id", "")))
			var prev_pos: Vector2i = _player_pos
			var swap_ref: Dictionary = _party.get_companion_ref(swap_cid)
			if not swap_ref.is_empty():
				swap_ref["pos"] = prev_pos
			_player_pos = target
			_party.sync_bonded_positions(_player_pos, clamped_dir.x)
			_sync_party_entities_on_map()
			_mark_explored_around(_player_pos, 4)
			var swap_sta: int = BASE_MOVE_STAMINA_COST + (0 if _party.ignores_move_encumbrance_penalty() else int(enc["extra_stamina_cost"]))
			consume_stamina(swap_sta)
			var swap_adv: Dictionary = _advance_turns(1, true)
			_log("You swap places with %s." % String(blocking_entity.get("display_name", "your companion")), "interact")
			return {
				"ok": true,
				"action": "swap_companion",
				"pos": _player_pos,
				"turns_spent": 1,
				"day_changed": bool(swap_adv["day_changed"]),
				"collapsed": bool(swap_adv["collapsed"]),
				"sfx": "day_transition" if bool(swap_adv["day_changed"]) else "step",
			}
		var ename: String = String(blocking_entity.get("display_name", "something"))
		var eid: String = String(blocking_entity.get("id", ""))
		if eid == MerchantSystemScript.MERCHANT_ENTITY_ID:
			return _open_merchant_interaction()
		if eid == "homestead_goat":
			_log("You gently bump into the %s. Press E to milk it." % ename, "interact")
		elif _is_friendly_homestead_npc(blocking_entity):
			_interact_friendly_npc(blocking_entity)
		else:
			_log("You gently bump into the %s." % ename, "interact")
		return {"ok": false, "reason": "entity_blocked", "entity_id": blocking_entity.get("id", ""), "turns_spent": 0, "sfx": "bump"}

	if _building.is_tile_blocked(target):
		var bstruct: Dictionary = _building.get_object_at(target)
		var sid: String = String(bstruct.get("id", ""))
		var sname: String = String(bstruct.get("display_name", "Structure"))
		var inter: String = String(bstruct.get("interactive", "none"))
		if inter == "open_chest":
			_log("Opened %s." % sname, "interact")
			return {"ok": false, "reason": "structure_blocked", "action": "open_chest", "pos": target, "structure_id": sid, "turns_spent": 0, "sfx": "chest"}
		if inter == "toggle_door":
			_log("The %s is closed. Press E to open it." % sname, "blocked")
		else:
			_log("Blocked by %s." % sname, "blocked")
		return {"ok": false, "reason": "structure_blocked", "structure_id": sid, "turns_spent": 0, "sfx": "bump"}

	var target_tile: Dictionary = _tiles[target.y][target.x]
	var tile_id: String = String(target_tile["tile_id"])
	if not _registry.is_tile_walkable(tile_id):
		if tile_id == "treasure_chest":
			return open_treasure_chest(target)
		if tile_id == "boss_reward_chest":
			return open_boss_reward_chest(target)
		if tile_id == "tree":
			return chop_tree(target)
		if tile_id == "rock_wall" or tile_id == "ore_vein":
			return mine_tile(target)
		if tile_id == "water":
			return fish_at(target)
		var tile_def: Dictionary = _registry.get_tile_def(tile_id)
		var tname: String = String(tile_def.get("display_name", tile_id))
		_log("Blocked by %s." % tname, "blocked")
		return {"ok": false, "reason": "tile_blocked", "tile_id": tile_id, "turns_spent": 0, "sfx": "bump"}

	var prev_biome: String = get_biome_at(_player_pos)
	_player_pos = target
	_party.sync_bonded_positions(_player_pos, clamped_dir.x)
	_mark_explored_around(_player_pos, 4)
	var new_biome: String = get_biome_at(_player_pos)

	var extra_sta: int = 0 if _party.ignores_move_encumbrance_penalty() else int(enc["extra_stamina_cost"])
	var stamina_cost: int = BASE_MOVE_STAMINA_COST + extra_sta
	consume_stamina(stamina_cost)
	var adv: Dictionary = _advance_turns(1, true)
	var day_changed: bool = bool(adv["day_changed"])

	if String(enc["tier"]) == "encumbered" and not _party.ignores_move_encumbrance_penalty():
		_log("Your heavy pack slows your steps.", "warning")

	if new_biome != prev_biome:
		_log("You enter %s." % get_biome_display_name(_player_pos), "world")
	elif tile_id == "camp_mat":
		_log("You stand on your Starter Camp Mat. Press R to sleep.", "info")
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
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "run_over": true, "turns_spent": 0, "sfx": "bump"}
	var adv: Dictionary = _advance_turns(1, true)
	var day_changed: bool = bool(adv["day_changed"])
	var collapsed: bool = bool(adv["collapsed"])

	if not collapsed and int(_vitals["hunger"]) > 0:
		restore_stamina(WAIT_STAMINA_RECOVERY)
		var wait_mp: int = WAIT_MP_RECOVERY + (ELVEN_GRACE_WAIT_MP_BONUS if has_feat("elven_grace") else 0)
		restore_mp(wait_mp)
		if int(_vitals["hp"]) < int(_vitals["max_hp"]):
			_vitals["hp"] = mini(int(_vitals["max_hp"]), int(_vitals["hp"]) + WAIT_HP_RECOVERY)

	_log("You pause and catch your breath.", "action")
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
		_despawn_distant_nocturnal_prowlers()
	elif not was_night and now_night:
		_log("Night falls across the wilds.", "time")
		if amount < SLEEP_TURNS and _last_night_spawn_day < _day:
			_last_night_spawn_day = _day
			if _day >= CAMP_RAID_INTERVAL_DAYS and (_day % CAMP_RAID_INTERVAL_DAYS == 0):
				_spawn_camp_raid()
			else:
				_spawn_nocturnal_prowlers()

	_recompute_visibility()

	_sync_merchant_presence(true)

	var crop_events: Array[Dictionary] = _farming.advance_turns(_registry, amount)
	for cev: Dictionary in crop_events:
		if bool(cev.get("became_mature", false)):
			_log(
				"Your %s has matured and is ready to harvest!" % String(cev.get("display_name", "crop")),
				"farming"
			)

	var collapsed: bool = false
	var hunger_drain_rate: float = HUNGER_DRAIN_PER_TURN * (BEASTKIN_HUNGER_DRAIN_MULT if has_feat("ferocity") else 1.0)
	if apply_hunger_tick:
		var total_starve_dmg: int = 0
		for _t: int in range(amount):
			consume_hunger(hunger_drain_rate)
			if int(_vitals["hunger"]) <= 0:
				var mb_starve: Dictionary = _apply_mana_body_overflow(STARVATION_HP_DRAIN_PER_TURN, "starvation")
				if bool(mb_starve.get("absorbed_lethal", false)):
					total_starve_dmg += int(mb_starve.get("damage", 0))
					continue
				var eff_starve: int = int(mb_starve.get("remaining_damage", STARVATION_HP_DRAIN_PER_TURN))
				_last_damage_source = "starvation"
				total_starve_dmg += eff_starve
				_vitals["hp"] = maxi(0, int(_vitals["hp"]) - eff_starve)
				if int(_vitals["hp"]) <= 0:
					if _run_mode == "permadeath":
						_trigger_permadeath("starvation")
						break
					_trigger_collapse("starvation")
					collapsed = true
					day_changed = true
					break
		if total_starve_dmg > 0 and not collapsed and not _is_run_over:
			_log(
				"Starving! Hunger is 0 — lost %d HP (passive recovery blocked)." % total_starve_dmg,
				"warning"
			)

	if not collapsed and not _is_run_over and apply_hunger_tick and int(_vitals["hunger"]) > 0:
		var mp_regen_rate: float = MP_REGEN_PER_TURN + (ELVEN_GRACE_MP_REGEN_BONUS if has_feat("elven_grace") else 0.0)
		_mp_regen_accum += mp_regen_rate * float(amount)
		var mp_gain: int = int(floor(_mp_regen_accum))
		if mp_gain > 0:
			_mp_regen_accum -= float(mp_gain)
			restore_mp(mp_gain)

	if not collapsed and not _is_run_over and apply_hunger_tick and amount <= 5:
		_process_party_turns(amount)
		var enemy_adv: Dictionary = _process_enemy_turns(amount)
		if bool(enemy_adv.get("collapsed", false)):
			collapsed = true
			day_changed = true

	return {"day_changed": day_changed, "collapsed": collapsed, "run_over": _is_run_over}


func _format_cause_of_death(source: String) -> String:
	var clean: String = source.strip_edges()
	if clean.is_empty():
		return "Succumbed to the wilds"
	var lower: String = clean.to_lower()
	if lower == "starvation":
		return "Starved to death"
	if lower == "hazard":
		return "Perished to a deadly hazard"
	if lower.begins_with("slain by ") or lower.begins_with("starved"):
		return clean
	return "Slain by %s" % clean


func _trigger_permadeath(source: String) -> Dictionary:
	_is_run_over = true
	_auto_combat_enabled = false
	_auto_combat_target_uid = ""
	_vitals["hp"] = 0
	_last_damage_source = source
	_cause_of_death = _format_cause_of_death(source)

	var save_deleted: bool = SaveSystemScript.delete_save(_save_file_path)
	_log("%s has fallen. %s." % [_character_name, _cause_of_death], "collapse")

	var summary: Dictionary = get_run_over_summary()
	run_over.emit(summary)

	return {
		"ok": true,
		"collapsed": false,
		"run_over": true,
		"save_deleted": save_deleted,
		"source": source,
		"cause_of_death": _cause_of_death,
		"summary": summary,
		"hp": 0,
		"sfx": "enemy_die",
	}


func _trigger_collapse(source: String) -> Dictionary:
	_collapse_count += 1
	if _active_map_id != "overworld":
		_reset_undefeated_boss_on_active_floor()
		_switch_map("overworld")
	_auto_combat_enabled = false
	_auto_combat_target_uid = ""
	_player_dazed_turns = 0
	_player_asleep_turns = 0
	_player_pos = _camp_mat_pos
	_party.rest_all_companions()
	_place_party_near_player()

	var turns_to_morning: int = TURNS_PER_DAY - _turn_in_day
	_total_turns += turns_to_morning
	_day += 1
	_turn_in_day = 0
	_farming.advance_turns(_registry, turns_to_morning)
	_despawn_distant_nocturnal_prowlers()
	_recompute_visibility()
	_sync_merchant_presence(true)

	_vitals["hp"] = int(round(float(_vitals["max_hp"]) * 0.5))
	_vitals["mp"] = int(round(float(_vitals.get("max_mp", 30)) * 0.5))
	_vitals["stamina"] = int(round(float(_vitals["max_stamina"]) * 0.5))
	if _hunger_exact <= 0.0:
		_hunger_exact = 25.0
		_vitals["hunger"] = 25

	_log(
		"You collapse from %s and awaken at your Homestead Camp on Day %d morning." % [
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


# ---------------------------------------------------------------------------
# Base Building, Storage Chests & Bed Sleeping (v0.7.0)
# ---------------------------------------------------------------------------

func get_structures() -> Array[Dictionary]:
	return _building.get_structures()


func get_structure_floors() -> Array[Dictionary]:
	return _building.get_floors()


func get_structure_objects() -> Array[Dictionary]:
	return _building.get_objects()


func get_structure_at(pos: Vector2i) -> Dictionary:
	return _building.get_structure_at(pos)


func has_structure_at(pos: Vector2i) -> bool:
	return _building.has_structure_at(pos)


func is_near_bed(radius: int = 1) -> bool:
	return _building.is_near_bed(_player_pos, radius)


func is_near_sleep_spot() -> bool:
	return is_near_camp_mat() or is_near_bed()


func can_place_structure(structure_id: String, target_pos: Vector2i) -> Dictionary:
	if is_in_dungeon():
		return {"ok": false, "reason": "in_dungeon"}
	var in_b: bool = is_in_bounds(target_pos)
	var tile_id: String = ""
	var tile_walkable: bool = false
	if in_b:
		var t: Dictionary = _tiles[target_pos.y][target_pos.x]
		tile_id = String(t.get("tile_id", ""))
		tile_walkable = _registry.is_tile_walkable(tile_id)
	var ent: Dictionary = get_entity_at(target_pos)
	var has_blocking_ent: bool = not ent.is_empty() and bool(ent.get("blocking", false))
	return _building.can_place(
		_registry,
		_inventory,
		structure_id,
		target_pos,
		in_b,
		tile_walkable,
		tile_id,
		_player_pos,
		has_blocking_ent
	)


func place_structure(structure_id: String, target_pos: Vector2i) -> Dictionary:
	var check: Dictionary = can_place_structure(structure_id, target_pos)
	if not bool(check.get("ok", false)):
		var reason: String = String(check.get("reason", "invalid"))
		if reason == "in_dungeon":
			_log("Cannot build structures inside a dungeon.", "blocked")
		elif reason == "insufficient_materials":
			_log("Cannot build: missing required materials.", "blocked")
		elif reason == "out_of_range":
			_log("Cannot build there: target tile is too far away.", "blocked")
		else:
			_log("Cannot build on (%d, %d): %s." % [target_pos.x, target_pos.y, reason.replace("_", " ")], "blocked")
		check["turns_spent"] = 0
		check["sfx"] = "bump"
		return check

	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot build.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var def: Dictionary = check["def"] as Dictionary
	var costs: Variant = def.get("costs", [])
	if costs is Array:
		for c: Variant in (costs as Array):
			if c is Dictionary:
				var cd: Dictionary = c as Dictionary
				_inventory.remove_matching_items(
					String(cd.get("base_type_id", "")),
					String(cd.get("material_id", "")),
					int(cd.get("count", 1))
				)
	_sync_carry_weight()

	var placed: Dictionary = _building.place_structure(_registry, structure_id, target_pos)
	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = int(def.get("stamina_cost", 2)) + int(enc["extra_stamina_cost"])
	var turns: int = maxi(1, int(def.get("turns", 2)))
	consume_stamina(sta_cost)
	var xp_res: Dictionary = gain_skill_xp("crafting", 10.0, "Build %s" % String(placed["display_name"]))
	var adv: Dictionary = _advance_turns(turns, true)

	_log("You construct a %s." % String(placed["display_name"]), "world")

	return {
		"ok": true,
		"action": "build",
		"structure": placed,
		"pos": target_pos,
		"stamina_spent": sta_cost,
		"turns_spent": turns,
		"xp_result": xp_res,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "build",
	}


func toggle_door(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var res: Dictionary = _building.toggle_door(target_pos)
	if not bool(res.get("ok", false)):
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	var is_open: bool = bool(res["is_open"])
	var adv: Dictionary = _advance_turns(1, true)
	_log("%s the %s at (%d, %d)." % ["Opened" if is_open else "Closed", String(res["display_name"]), target_pos.x, target_pos.y], "interact")
	res["action"] = "toggle_door"
	res["turns_spent"] = 1
	res["day_changed"] = bool(adv["day_changed"])
	res["collapsed"] = bool(adv["collapsed"])
	res["sfx"] = "door"
	return res


func interact_structure(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var obj: Dictionary = _building.get_object_at(target_pos)
	if obj.is_empty():
		return {"ok": false, "reason": "no_structure", "turns_spent": 0, "sfx": "bump"}
	var inter: String = String(obj.get("interactive", "none"))
	match inter:
		"toggle_door":
			return toggle_door(target_pos)
		"open_chest":
			_log("Opened %s at (%d, %d)." % [String(obj.get("display_name", "Storage Chest")), target_pos.x, target_pos.y], "interact")
			return {"ok": true, "action": "open_chest", "pos": target_pos, "turns_spent": 0, "sfx": "chest"}
		"sleep":
			return sleep_at_camp()
		_:
			return {"ok": false, "reason": "not_interactive", "turns_spent": 0, "sfx": "bump"}


func get_chest_items(chest_pos: Vector2i) -> Array[Dictionary]:
	return _building.get_chest_items(chest_pos)


func deposit_to_chest(chest_pos: Vector2i, uid: String, count: int = 1) -> Dictionary:
	if not _is_adjacent_or_same(chest_pos):
		return {"ok": false, "reason": "out_of_range", "sfx": "bump"}
	var res: Dictionary = _building.deposit_to_chest(chest_pos, _inventory, uid, count)
	if not bool(res.get("ok", false)):
		res["sfx"] = "bump"
		return res
	_sync_carry_weight()
	var item: Dictionary = res["item"] as Dictionary
	var cnt: int = int(item.get("count", 1))
	_log(
		"Stored %s%s in the chest." % [
			String(item.get("display_name", "item")),
			" x%d" % cnt if cnt > 1 else "",
		],
		"interact"
	)
	res["sfx"] = "chest"
	return res


func withdraw_from_chest(chest_pos: Vector2i, uid: String, count: int = 1) -> Dictionary:
	if not _is_adjacent_or_same(chest_pos):
		return {"ok": false, "reason": "out_of_range", "sfx": "bump"}
	var res: Dictionary = _building.withdraw_from_chest(chest_pos, _inventory, uid, count)
	if not bool(res.get("ok", false)):
		res["sfx"] = "bump"
		return res
	_sync_carry_weight()
	var item: Dictionary = res["item"] as Dictionary
	var cnt: int = int(item.get("count", 1))
	_log(
		"Retrieved %s%s from the chest." % [
			String(item.get("display_name", "item")),
			" x%d" % cnt if cnt > 1 else "",
		],
		"interact"
	)
	res["sfx"] = "chest"
	return res


func get_building_state() -> Dictionary:
	return _building.to_dict()


func restore_building_state(data: Dictionary) -> void:
	_building.from_dict(data)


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


# ==============================================================================
# Persistent Underground Dungeon & Solo Elin Combat (v0.8.0)
# ==============================================================================

static func dungeon_floor_map_id(dungeon_id: String, depth: int) -> String:
	return "%s_d%d" % [dungeon_id, depth]


func get_active_map_id() -> String:
	return _active_map_id


func get_generated_map_ids() -> Array[String]:
	var ids: Array[String] = []
	for k: Variant in _maps.keys():
		ids.append(String(k))
	ids.sort()
	return ids


func is_in_dungeon() -> bool:
	var m: Variant = _maps.get(_active_map_id, null)
	if m is Dictionary:
		return bool((m as Dictionary).get("is_dungeon", false))
	return false


func get_active_map_metadata() -> Dictionary:
	var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	return {
		"map_id": _active_map_id,
		"is_dungeon": bool(m.get("is_dungeon", false)),
		"dungeon_id": String(m.get("dungeon_id", "")),
		"dungeon_name": String(m.get("dungeon_name", "")),
		"depth": int(m.get("depth", 0)),
		"floor_name": String(m.get("floor_name", "")),
		"chest_tier": String(m.get("chest_tier", "shallow")),
		"layout_type": String(m.get("layout_type", "")),
		"ambient_tint": (m.get("ambient_tint", [1.0, 1.0, 1.0, 1.0]) as Array).duplicate(true),
		"stairs_up_pos": m.get("stairs_up_pos", Vector2i(-1, -1)) as Vector2i,
		"stairs_down_pos": m.get("stairs_down_pos", Vector2i(-1, -1)) as Vector2i,
		"chest_pos": m.get("chest_pos", Vector2i(-1, -1)) as Vector2i,
		"boss_spawn_pos": m.get("boss_spawn_pos", Vector2i(-1, -1)) as Vector2i,
		"boss_reward_chest_pos": m.get("boss_reward_chest_pos", Vector2i(-1, -1)) as Vector2i,
		"return_portal_pos": m.get("return_portal_pos", Vector2i(-1, -1)) as Vector2i,
	}


func get_active_dungeon_id() -> String:
	var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	return String(m.get("dungeon_id", ""))


func get_active_dungeon_name() -> String:
	var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	return String(m.get("dungeon_name", ""))


func get_active_dungeon_depth() -> int:
	var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	return int(m.get("depth", 0))


func get_active_floor_name() -> String:
	var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	return String(m.get("floor_name", ""))


func get_active_chest_tier() -> String:
	var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	return String(m.get("chest_tier", "shallow"))


func get_active_ambient_tint() -> Color:
	var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	var raw_tint: Variant = m.get("ambient_tint", null)
	if raw_tint is Array and (raw_tint as Array).size() >= 4:
		var ta: Array = raw_tint as Array
		return Color(float(ta[0]), float(ta[1]), float(ta[2]), float(ta[3]))
	return Color(0.82, 0.84, 0.94, 1.0)


func get_dungeon_stairs_up_pos() -> Vector2i:
	if is_in_dungeon():
		var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
		return m.get("stairs_up_pos", _dungeon_stairs_up_pos) as Vector2i
	return _dungeon_stairs_up_pos


func get_dungeon_stairs_down_pos() -> Vector2i:
	if is_in_dungeon():
		var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
		return m.get("stairs_down_pos", Vector2i(-1, -1)) as Vector2i
	return Vector2i(-1, -1)


func get_dungeon_chest_pos() -> Vector2i:
	if is_in_dungeon():
		var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
		return m.get("chest_pos", _dungeon_chest_pos) as Vector2i
	return _dungeon_chest_pos


func get_dungeon_boss_spawn_pos() -> Vector2i:
	if is_in_dungeon():
		var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
		return m.get("boss_spawn_pos", Vector2i(-1, -1)) as Vector2i
	return Vector2i(-1, -1)


func get_dungeon_boss_reward_chest_pos() -> Vector2i:
	if is_in_dungeon():
		var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
		return m.get("boss_reward_chest_pos", Vector2i(-1, -1)) as Vector2i
	return Vector2i(-1, -1)


func get_dungeon_return_portal_pos() -> Vector2i:
	if is_in_dungeon():
		var m: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
		return m.get("return_portal_pos", Vector2i(-1, -1)) as Vector2i
	return Vector2i(-1, -1)


func register_combat_hook(stage: String, callback: Callable) -> void:
	_combat_hooks[stage] = callback


func clear_combat_hooks() -> void:
	_combat_hooks.clear()


func pop_floating_popups() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in _floating_popups:
		out.append(p.duplicate(true))
	_floating_popups.clear()
	return out


func _emit_popup(pos: Vector2i, text: String, color: Color = Color(1.0, 0.92, 0.72, 1.0), kind: String = "info") -> void:
	_floating_popups.append({
		"pos": pos,
		"text": text,
		"color": color,
		"kind": kind,
	})


func _sync_active_map_entry() -> void:
	var cur: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	cur["width"] = _map_width
	cur["height"] = _map_height
	cur["tiles"] = _tiles
	cur["entities"] = _entities
	cur["telegraphs"] = _active_telegraphs
	_maps[_active_map_id] = cur


func _ensure_dungeon_floor_generated(dungeon_id: String, depth: int) -> String:
	var map_id: String = dungeon_floor_map_id(dungeon_id, depth)
	if _maps.has(map_id):
		return map_id
	var dungeon_def: Dictionary = _registry.get_dungeon(dungeon_id)
	var floor_def: Dictionary = _registry.get_dungeon_floor(dungeon_id, depth)
	if dungeon_def.is_empty() or floor_def.is_empty():
		return ""
	var has_deeper: bool = not _registry.get_dungeon_floor(dungeon_id, depth + 1).is_empty()
	var clear_count: int = get_dungeon_clear_count(dungeon_id)
	var expedition_seed: int = _world_seed + clear_count * 10007
	var gen: Dictionary = DungeonGeneratorScript.generate_floor(expedition_seed, _registry, dungeon_def, floor_def, has_deeper)
	_maps[map_id] = {
		"width": int(gen["width"]),
		"height": int(gen["height"]),
		"tiles": gen["tiles"],
		"entities": gen["entities"],
		"is_dungeon": true,
		"dungeon_id": dungeon_id,
		"dungeon_name": String(gen.get("dungeon_name", dungeon_def.get("display_name", dungeon_id.capitalize()))),
		"depth": depth,
		"floor_name": String(gen.get("floor_name", floor_def.get("name", "Depth %d" % depth))),
		"chest_tier": String(gen.get("chest_tier", floor_def.get("chest_tier", "shallow"))),
		"layout_type": String(gen.get("layout_type", floor_def.get("layout_type", "quadrant_rooms"))),
		"ambient_tint": (gen.get("ambient_tint", [0.82, 0.84, 0.94, 1.0]) as Array).duplicate(true),
		"stairs_up_pos": gen.get("stairs_up_pos", Vector2i(-1, -1)) as Vector2i,
		"stairs_down_pos": gen.get("stairs_down_pos", Vector2i(-1, -1)) as Vector2i,
		"chest_pos": gen.get("chest_pos", Vector2i(-1, -1)) as Vector2i,
		"boss_spawn_pos": gen.get("boss_spawn_pos", Vector2i(-1, -1)) as Vector2i,
		"boss_reward_chest_pos": gen.get("boss_reward_chest_pos", Vector2i(-1, -1)) as Vector2i,
		"return_portal_pos": gen.get("return_portal_pos", Vector2i(-1, -1)) as Vector2i,
		"boss_defeated": false,
		"telegraphs": [],
	}
	return map_id


func _switch_map(target_map_id: String) -> void:
	if not _maps.has(target_map_id) or target_map_id == _active_map_id:
		return
	# Strip active party entities from the map we are leaving so they never duplicate
	_strip_party_entities_from_list(_entities)
	# Persist current map references while preserving all map metadata
	_sync_active_map_entry()
	var dest: Dictionary = _maps[target_map_id] as Dictionary
	_active_map_id = target_map_id
	_map_width = int(dest["width"])
	_map_height = int(dest["height"])
	_tiles = dest["tiles"]
	_entities = dest["entities"]
	_active_telegraphs = []
	var dest_teles: Variant = dest.get("telegraphs", [])
	if dest_teles is Array:
		for t_var: Variant in (dest_teles as Array):
			if t_var is Dictionary:
				_active_telegraphs.append((t_var as Dictionary).duplicate(true))
	if bool(dest.get("is_dungeon", false)):
		_dungeon_stairs_up_pos = dest.get("stairs_up_pos", Vector2i(-1, -1)) as Vector2i
		_dungeon_chest_pos = dest.get("chest_pos", Vector2i(-1, -1)) as Vector2i


func get_vision_radius() -> int:
	var base: int = VISION_RADIUS_DUNGEON if is_in_dungeon() else (VISION_RADIUS_NIGHT if is_night() else VISION_RADIUS_DAY)
	var eff_per: int = _progression.get_attribute_level("perception") + int(_party.get_host_bonuses().get("perception", 0))
	var per_bonus: int = clampi(int(floor(float(maxi(0, eff_per)) / float(VISION_PERCEPTION_STEP))), 0, VISION_PERCEPTION_MAX_BONUS)
	return base + per_bonus


func is_tile_explored(pos: Vector2i) -> bool:
	if not is_in_bounds(pos):
		return false
	return bool((_tiles[pos.y][pos.x] as Dictionary).get("explored", false))


func is_tile_visible(pos: Vector2i) -> bool:
	if not is_in_bounds(pos):
		return false
	return _visible_tiles.has(pos)


func get_tile_visibility(pos: Vector2i) -> int:
	if not is_in_bounds(pos):
		return VIS_UNEXPLORED
	if _visible_tiles.has(pos):
		return VIS_VISIBLE
	if bool((_tiles[pos.y][pos.x] as Dictionary).get("explored", false)):
		return VIS_SHROUDED
	return VIS_UNEXPLORED


func _recompute_visibility() -> void:
	_visible_tiles.clear()
	if _map_width <= 0 or _map_height <= 0:
		return
	var radius: int = get_vision_radius()
	var r2: int = radius * radius
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if dx * dx + dy * dy > r2:
				continue
			var p: Vector2i = _player_pos + Vector2i(dx, dy)
			if not is_in_bounds(p):
				continue
			if p == _player_pos or has_line_of_sight(_player_pos, p):
				_visible_tiles[p] = true
				(_tiles[p.y][p.x] as Dictionary)["explored"] = true


func _mark_explored_around(_center: Vector2i, _radius: int) -> void:
	_recompute_visibility()


func _count_enemies_in_list(ent_list: Array) -> int:
	var n: int = 0
	for e: Variant in ent_list:
		if e is Dictionary and String((e as Dictionary).get("kind", "")) == "enemy":
			n += 1
	return n


func _find_perimeter_spawn_pos(ow: Dictionary, anchor: Vector2i, min_dist: int, used: Dictionary) -> Vector2i:
	var ow_w: int = int(ow.get("width", 0))
	var ow_h: int = int(ow.get("height", 0))
	var ow_tiles: Array = ow.get("tiles", [])
	var ow_ents: Array = ow.get("entities", [])
	var candidates: Array[Vector2i] = []
	for y: int in range(2, ow_h - 2):
		for x: int in range(2, ow_w - 2):
			var p: Vector2i = Vector2i(x, y)
			if used.has(p) or p == _dungeon_entrance_pos or p == _player_pos:
				continue
			# Never spawn inside the 5x5 homestead clearing (center 8,12 -> x:6..10, y:10..14)
			if p.x >= 6 and p.x <= 10 and p.y >= 10 and p.y <= 14:
				continue
			if absi(p.x - anchor.x) + absi(p.y - anchor.y) < min_dist:
				continue
			var t: Dictionary = ow_tiles[y][x] as Dictionary
			if not _registry.is_tile_walkable(String(t.get("tile_id", ""))):
				continue
			if _building.is_tile_blocked(p):
				continue
			var occ: bool = false
			for e: Variant in ow_ents:
				if e is Dictionary and (e as Dictionary).get("pos", Vector2i(-1, -1)) == p:
					occ = true
					break
			if not occ:
				candidates.append(p)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


func _spawn_nocturnal_prowlers() -> int:
	var ow: Dictionary = _maps.get("overworld", {}) as Dictionary
	if ow.is_empty():
		return 0
	var ow_ents: Array = ow.get("entities", [])
	var cur_enemies: int = _count_enemies_in_list(ow_ents)
	var room: int = MAX_OVERWORLD_ENEMIES - cur_enemies
	if room <= 0:
		return 0
	var to_spawn: int = mini(room, _rng.randi_range(1, 2))
	var pool: Array[String] = ["wild_wolf", "forest_slime", "goblin_raider"]
	var used: Dictionary = {}
	var spawned: int = 0
	for _i: int in range(to_spawn):
		var pick: Vector2i = _find_perimeter_spawn_pos(ow, _player_pos, 10, used)
		if pick.x < 0:
			break
		used[pick] = true
		var eid: String = pool[_rng.randi_range(0, pool.size() - 1)]
		var uid: String = "prowler_%d_%d" % [_day, _test_enemy_counter]
		_test_enemy_counter += 1
		var ent: Dictionary = DungeonGeneratorScript.create_enemy_entity(_registry, eid, pick, uid)
		if not ent.is_empty():
			ent["nocturnal"] = true
			ow_ents.append(ent)
			spawned += 1
	if spawned > 0:
		_log("Nocturnal Prowlers stir in the darkening wilds.", "warning")
	return spawned


func _spawn_camp_raid() -> int:
	var ow: Dictionary = _maps.get("overworld", {}) as Dictionary
	if ow.is_empty():
		return 0
	var ow_ents: Array = ow.get("entities", [])
	var raid_roster: Array[String] = ["goblin_raider", "wild_wolf"]
	if _day >= 6:
		raid_roster = ["goblin_raider", "dungeon_skeleton"]
	var used: Dictionary = {}
	var spawned: int = 0
	for i: int in range(raid_roster.size()):
		var pick: Vector2i = _find_perimeter_spawn_pos(ow, _camp_mat_pos, 10, used)
		if pick.x < 0:
			break
		used[pick] = true
		var uid: String = "raider_%d_%d" % [_day, _test_enemy_counter]
		_test_enemy_counter += 1
		var ent: Dictionary = DungeonGeneratorScript.create_enemy_entity(_registry, raid_roster[i], pick, uid)
		if not ent.is_empty():
			ent["is_raider"] = true
			ow_ents.append(ent)
			spawned += 1
	if spawned > 0:
		_log("Camp Raid! Raiders emerge from the dusk, marching toward your homestead!", "warning")
	return spawned


func _despawn_distant_nocturnal_prowlers() -> int:
	var ow: Dictionary = _maps.get("overworld", {}) as Dictionary
	if ow.is_empty():
		return 0
	var ow_ents: Array = ow.get("entities", [])
	var removed: int = 0
	for i: int in range(ow_ents.size() - 1, -1, -1):
		var e: Variant = ow_ents[i]
		if not (e is Dictionary):
			continue
		var ed: Dictionary = e as Dictionary
		if not bool(ed.get("nocturnal", false)):
			continue
		var epos: Vector2i = ed.get("pos", Vector2i.ZERO) as Vector2i
		var dist: int = 999 if is_in_dungeon() else (absi(epos.x - _player_pos.x) + absi(epos.y - _player_pos.y))
		if dist > PROWLER_DAWN_DESPAWN_DIST:
			ow_ents.remove_at(i)
			removed += 1
	if removed > 0:
		_log("The Nocturnal Prowlers retreat into the wilds at dawn.", "time")
	return removed


func _step_toward_target(from_pos: Vector2i, target_pos: Vector2i, walk_fn: Callable) -> Vector2i:
	var best_pos: Vector2i = from_pos
	var best_dist: int = absi(from_pos.x - target_pos.x) + absi(from_pos.y - target_pos.y)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		var cand: Vector2i = from_pos + d
		var cdist: int = absi(cand.x - target_pos.x) + absi(cand.y - target_pos.y)
		if cdist < best_dist and bool(walk_fn.call(cand)):
			best_dist = cdist
			best_pos = cand
	return best_pos


func _spawn_overworld_enemies() -> void:
	var spawn_specs: Array[Dictionary] = [
		{"enemy_id": "forest_slime", "biome": "meadow_forest"},
		{"enemy_id": "forest_slime", "biome": "meadow_forest"},
		{"enemy_id": "wild_wolf", "biome": "meadow_forest"},
		{"enemy_id": "goblin_raider", "biome": "rocky_highlands"},
	]
	var used: Dictionary = {}
	var counter: int = 1
	for spec: Dictionary in spawn_specs:
		var target_biome: String = String(spec["biome"])
		var candidates: Array[Vector2i] = []
		for y: int in range(2, _map_height - 2):
			for x: int in range(2, _map_width - 2):
				var p: Vector2i = Vector2i(x, y)
				if used.has(p):
					continue
				if absi(p.x - _player_pos.x) + absi(p.y - _player_pos.y) < 10:
					continue
				if p == _dungeon_entrance_pos:
					continue
				var t: Dictionary = _tiles[y][x]
				if String(t.get("biome", "")) == target_biome and _registry.is_tile_walkable(String(t.get("tile_id", ""))):
					candidates.append(p)
		if not candidates.is_empty():
			var pick: Vector2i = candidates[_rng.randi_range(0, candidates.size() - 1)]
			used[pick] = true
			var ent: Dictionary = DungeonGeneratorScript.create_enemy_entity(
				_registry,
				String(spec["enemy_id"]),
				pick,
				"overworld_enemy_%d" % counter
			)
			if not ent.is_empty():
				_entities.append(ent)
				counter += 1


func spawn_enemy_for_test(enemy_id: String, pos: Vector2i) -> Dictionary:
	if not is_in_bounds(pos):
		return {}
	var uid: String = "test_enemy_%d" % _test_enemy_counter
	_test_enemy_counter += 1
	var ent: Dictionary = DungeonGeneratorScript.create_enemy_entity(_registry, enemy_id, pos, uid)
	if ent.is_empty():
		return {}
	_entities.append(ent)
	return ent.duplicate(true)


func descend_dungeon() -> Dictionary:
	var target_dungeon_id: String = "underground_cavern"
	var target_depth: int = 1
	if not is_in_dungeon():
		if not _is_adjacent_or_same(_dungeon_entrance_pos):
			_log("Move onto or beside the Cavern Dungeon Entrance to descend.", "blocked")
			return {"ok": false, "reason": "not_at_entrance", "turns_spent": 0, "sfx": "bump"}
		_maybe_reset_cleared_dungeon(target_dungeon_id)
	else:
		var stairs_down: Vector2i = get_dungeon_stairs_down_pos()
		if stairs_down.x < 0:
			_log("There are no stairs leading deeper on this floor.", "blocked")
			return {"ok": false, "reason": "no_stairs_down", "turns_spent": 0, "sfx": "bump"}
		if not _is_adjacent_or_same(stairs_down):
			_log("Move onto or beside the Cavern Stairs Down to descend.", "blocked")
			return {"ok": false, "reason": "not_at_stairs", "turns_spent": 0, "sfx": "bump"}
		target_dungeon_id = get_active_dungeon_id()
		if target_dungeon_id.is_empty():
			target_dungeon_id = "underground_cavern"
		target_depth = get_active_dungeon_depth() + 1

	var target_map_id: String = _ensure_dungeon_floor_generated(target_dungeon_id, target_depth)
	if target_map_id.is_empty():
		_log("The passage ahead has collapsed.", "blocked")
		return {"ok": false, "reason": "no_deeper_floor", "turns_spent": 0, "sfx": "bump"}

	_auto_combat_enabled = false
	_auto_combat_target_uid = ""
	_switch_map(target_map_id)
	var dest_stairs_up: Vector2i = get_dungeon_stairs_up_pos()
	_player_pos = dest_stairs_up if dest_stairs_up.x >= 0 else Vector2i(2, 2)
	_place_party_near_player()
	_mark_explored_around(_player_pos, 4)
	var d_name: String = get_active_dungeon_name()
	var f_name: String = get_active_floor_name()
	_log("You descend into %s — Depth %d (%s)." % [d_name, target_depth, f_name], "world")
	_emit_popup(_player_pos, "Depth %d: %s" % [target_depth, f_name], Color(0.75, 0.85, 1.0, 1.0), "world")
	return {
		"ok": true,
		"action": "descend_dungeon",
		"map_id": _active_map_id,
		"dungeon_id": target_dungeon_id,
		"depth": target_depth,
		"floor_name": f_name,
		"pos": _player_pos,
		"turns_spent": 0,
		"sfx": "stairs",
	}


func ascend_dungeon() -> Dictionary:
	if not is_in_dungeon():
		return {"ok": false, "reason": "not_in_dungeon", "turns_spent": 0, "sfx": "bump"}
	var cur_stairs_up: Vector2i = get_dungeon_stairs_up_pos()
	if not _is_adjacent_or_same(cur_stairs_up):
		_log("Move onto or beside the Cavern Stairs Up to ascend.", "blocked")
		return {"ok": false, "reason": "not_at_stairs", "turns_spent": 0, "sfx": "bump"}
	var cur_dungeon_id: String = get_active_dungeon_id()
	var cur_depth: int = get_active_dungeon_depth()
	_reset_undefeated_boss_on_active_floor()
	_auto_combat_enabled = false
	_auto_combat_target_uid = ""
	if cur_depth <= 1:
		_switch_map("overworld")
		_player_pos = _dungeon_entrance_pos
		_place_party_near_player()
		_mark_explored_around(_player_pos, 4)
		_log("You climb back up to the Rocky Highlands overworld.", "world")
	else:
		var prev_depth: int = cur_depth - 1
		var prev_map_id: String = _ensure_dungeon_floor_generated(cur_dungeon_id, prev_depth)
		_switch_map(prev_map_id)
		var prev_down: Vector2i = get_dungeon_stairs_down_pos()
		_player_pos = prev_down if prev_down.x >= 0 else get_dungeon_stairs_up_pos()
		_place_party_near_player()
		_mark_explored_around(_player_pos, 4)
		_log("You climb up to %s — Depth %d (%s)." % [get_active_dungeon_name(), prev_depth, get_active_floor_name()], "world")
	return {
		"ok": true,
		"action": "ascend_dungeon",
		"map_id": _active_map_id,
		"depth": get_active_dungeon_depth(),
		"pos": _player_pos,
		"turns_spent": 0,
		"sfx": "stairs",
	}


func use_stairs() -> Dictionary:
	if not is_in_dungeon():
		return descend_dungeon()
	var cur_tid: String = String((_tiles[_player_pos.y][_player_pos.x] as Dictionary).get("tile_id", ""))
	if cur_tid == "return_portal":
		return use_return_portal()
	if cur_tid == "dungeon_stairs_down":
		return descend_dungeon()
	if cur_tid == "dungeon_stairs_up":
		return ascend_dungeon()
	var down_pos: Vector2i = get_dungeon_stairs_down_pos()
	if down_pos.x >= 0 and _is_adjacent_or_same(down_pos):
		return descend_dungeon()
	return ascend_dungeon()


func open_treasure_chest(target_pos: Vector2i) -> Dictionary:
	if not is_in_bounds(target_pos) or not _is_adjacent_or_same(target_pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var tile: Dictionary = _tiles[target_pos.y][target_pos.x]
	if String(tile.get("tile_id", "")) != "treasure_chest" or bool(tile.get("chest_looted", false)):
		return {"ok": false, "reason": "already_looted", "turns_spent": 0, "sfx": "bump"}

	tile["tile_id"] = "treasure_chest_open"
	tile["chest_looted"] = true

	var spellbook_pool: Array[String] = [
		"spellbook_arcane_bolt",
		"spellbook_ember_burst",
		"spellbook_mend",
		"spellbook_phase_step",
	]
	var rolled_book_id: String = spellbook_pool[_rng.randi_range(0, spellbook_pool.size() - 1)]
	var chest_tier: String = get_active_chest_tier()
	var rewards: Array[Dictionary] = []
	var gold_bonus: int = 0
	if chest_tier == "superior" or chest_tier == "deep":
		rewards = [
			create_item("sword", "mithril", "superior", 1),
			create_item("ore", "mithril", "normal", 3),
			create_item("ingot", "silver", "normal", 3),
			create_item(rolled_book_id, "", "normal", 1),
		]
		gold_bonus = _rng.randi_range(55, 85)
	else:
		rewards = [
			create_item("sword", "silver", "fine", 1),
			create_item("ore", "mithril", "normal", 2),
			create_item("ingot", "iron", "normal", 2),
			create_item(rolled_book_id, "", "normal", 1),
		]
		gold_bonus = _rng.randi_range(25, 45)
	var reward_names: PackedStringArray = PackedStringArray()
	for it: Dictionary in rewards:
		add_item_to_inventory(it)
		var cnt: int = int(it.get("count", 1))
		reward_names.append("%s%s" % [String(it["display_name"]), " x%d" % cnt if cnt > 1 else ""])
	add_gold(gold_bonus)
	reward_names.append("%d g" % gold_bonus)

	_log("You open the Ancient Treasure Chest and find %s!" % ", ".join(reward_names), "level_up")
	_emit_popup(target_pos, "+TREASURE!", Color(1.0, 0.88, 0.35, 1.0), "loot")
	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "open_chest",
		"pos": target_pos,
		"rewards": rewards,
		"gold_bonus": gold_bonus,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "chest",
	}


func _serialize_dungeon_progress() -> Dictionary:
	var out: Dictionary = {}
	for did_var: Variant in _dungeon_progress.keys():
		var did: String = String(did_var)
		var entry: Dictionary = _dungeon_progress[did] as Dictionary
		out[did] = {
			"clear_count": maxi(0, int(entry.get("clear_count", 0))),
			"boss_defeated": bool(entry.get("boss_defeated", false)),
			"reward_claimed": bool(entry.get("reward_claimed", false)),
			"pending_reset": bool(entry.get("pending_reset", false)),
		}
	return out


func _deserialize_dungeon_progress(raw_var: Variant) -> void:
	_dungeon_progress.clear()
	if not (raw_var is Dictionary):
		return
	var raw_dict: Dictionary = raw_var as Dictionary
	for did_var: Variant in raw_dict.keys():
		var did: String = String(did_var)
		var entry_var: Variant = raw_dict[did_var]
		if entry_var is Dictionary:
			var entry: Dictionary = entry_var as Dictionary
			_dungeon_progress[did] = {
				"clear_count": maxi(0, int(entry.get("clear_count", 0))),
				"boss_defeated": bool(entry.get("boss_defeated", false)),
				"reward_claimed": bool(entry.get("reward_claimed", false)),
				"pending_reset": bool(entry.get("pending_reset", false)),
			}


func _get_or_init_dungeon_progress(dungeon_id: String) -> Dictionary:
	var did: String = dungeon_id if not dungeon_id.is_empty() else "underground_cavern"
	if not _dungeon_progress.has(did):
		_dungeon_progress[did] = {
			"clear_count": 0,
			"boss_defeated": false,
			"reward_claimed": false,
			"pending_reset": false,
		}
	return _dungeon_progress[did] as Dictionary


func get_dungeon_progress(dungeon_id: String = "underground_cavern") -> Dictionary:
	return _get_or_init_dungeon_progress(dungeon_id).duplicate(true)


func get_dungeon_clear_count(dungeon_id: String = "underground_cavern") -> int:
	return int(_get_or_init_dungeon_progress(dungeon_id).get("clear_count", 0))


func get_all_dungeon_progress() -> Dictionary:
	var out: Dictionary = {}
	for did_var: Variant in _dungeon_progress.keys():
		var did: String = String(did_var)
		var entry: Dictionary = (_dungeon_progress[did] as Dictionary).duplicate(true)
		var ddef: Dictionary = _registry.get_dungeon(did)
		entry["dungeon_id"] = did
		entry["display_name"] = String(ddef.get("display_name", did.capitalize()))
		out[did] = entry
	return out


func get_cleared_dungeons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var keys: Array = _dungeon_progress.keys()
	keys.sort()
	for did_var: Variant in keys:
		var did: String = String(did_var)
		var entry: Dictionary = _dungeon_progress[did] as Dictionary
		var cnt: int = int(entry.get("clear_count", 0))
		if cnt > 0:
			var ddef: Dictionary = _registry.get_dungeon(did)
			out.append({
				"dungeon_id": did,
				"display_name": String(ddef.get("display_name", did.capitalize())),
				"clear_count": cnt,
			})
	return out


func _unlock_boss_chamber_rewards() -> void:
	var chest_pos: Vector2i = get_dungeon_boss_reward_chest_pos()
	if is_in_bounds(chest_pos):
		var ctile: Dictionary = _tiles[chest_pos.y][chest_pos.x] as Dictionary
		if String(ctile.get("tile_id", "")) != "boss_reward_chest_open":
			ctile["tile_id"] = "boss_reward_chest"
			ctile["chest_looted"] = false
			_emit_popup(chest_pos, "BOSS CHEST!", Color(1.0, 0.88, 0.35, 1.0), "loot")
	var portal_pos: Vector2i = get_dungeon_return_portal_pos()
	if is_in_bounds(portal_pos):
		var ptile: Dictionary = _tiles[portal_pos.y][portal_pos.x] as Dictionary
		ptile["tile_id"] = "return_portal"
		_emit_popup(portal_pos, "RETURN PORTAL!", Color(0.55, 0.92, 1.0, 1.0), "world")


func roll_class_set_id(player_class_id: String = "", rng_override: RandomNumberGenerator = null, reward_table_id: String = "") -> String:
	var target_class: String = player_class_id if not player_class_id.is_empty() else _class_id
	var rng: RandomNumberGenerator = rng_override if rng_override != null else _rng
	var table_id: String = reward_table_id
	if table_id.is_empty():
		var active_did: String = get_active_dungeon_id()
		if active_did.is_empty():
			active_did = "underground_cavern"
		var active_ddef: Dictionary = _registry.get_dungeon(active_did)
		table_id = String(active_ddef.get("reward_table_id", ""))
	var available: Array[String] = []
	if not table_id.is_empty():
		available = _registry.get_reward_table_class_sets(table_id)
	if available.is_empty():
		var all_sets: Dictionary = _registry.get_class_sets()
		var keys: Array = all_sets.keys()
		keys.sort()
		for k_var: Variant in keys:
			available.append(String(k_var))
	if available.is_empty():
		return target_class
	if not (target_class in available):
		return available[rng.randi_range(0, available.size() - 1)]
	var others: Array[String] = []
	for cid: String in available:
		if cid != target_class:
			others.append(cid)
	var roll: float = rng.randf()
	if roll < CLASS_SET_PLAYER_WEIGHT or others.is_empty():
		return target_class
	var remainder: float = roll - CLASS_SET_PLAYER_WEIGHT
	var other_weight: float = (1.0 - CLASS_SET_PLAYER_WEIGHT) / float(others.size())
	var idx: int = clampi(int(floor(remainder / other_weight)), 0, others.size() - 1)
	return others[idx]


func build_class_set_items_for_class(class_id: String, rng_override: RandomNumberGenerator = null) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = rng_override if rng_override != null else _rng
	var class_set_def: Dictionary = _registry.get_class_set(class_id)
	if class_set_def.is_empty():
		return []
	return _build_class_set_items(class_set_def, rng)


func _maybe_reset_cleared_dungeon(dungeon_id: String) -> void:
	var ddef: Dictionary = _registry.get_dungeon(dungeon_id)
	if String(ddef.get("reset_policy", "")) != "on_clear":
		return
	var dprog: Dictionary = _get_or_init_dungeon_progress(dungeon_id)
	if not bool(dprog.get("pending_reset", false)):
		return
	var to_erase: Array[String] = []
	for map_id_var: Variant in _maps.keys():
		var mid: String = String(map_id_var)
		if mid == "overworld":
			continue
		var m: Dictionary = _maps[mid] as Dictionary
		if bool(m.get("is_dungeon", false)) and String(m.get("dungeon_id", "")) == dungeon_id:
			to_erase.append(mid)
		elif mid == "dungeon" and dungeon_id == "underground_cavern":
			to_erase.append(mid)
	for mid: String in to_erase:
		_maps.erase(mid)
	dprog["boss_defeated"] = false
	dprog["reward_claimed"] = false
	dprog["pending_reset"] = false
	_dungeon_progress[dungeon_id] = dprog
	var dname: String = String(ddef.get("display_name", dungeon_id.capitalize()))
	_log("The depths of %s have shifted anew." % dname, "world")


func use_return_portal() -> Dictionary:
	if not is_in_dungeon():
		return {"ok": false, "reason": "not_in_dungeon", "turns_spent": 0, "sfx": "bump"}
	var portal_pos: Vector2i = get_dungeon_return_portal_pos()
	if not is_in_bounds(portal_pos) or String((_tiles[portal_pos.y][portal_pos.x] as Dictionary).get("tile_id", "")) != "return_portal":
		_log("No active Return Portal is open on this floor.", "blocked")
		return {"ok": false, "reason": "no_return_portal", "turns_spent": 0, "sfx": "bump"}
	if not _is_adjacent_or_same(portal_pos):
		_log("Move onto or beside the Return Portal to return to the surface.", "blocked")
		return {"ok": false, "reason": "not_at_portal", "turns_spent": 0, "sfx": "bump"}
	var dname: String = get_active_dungeon_name()
	_auto_combat_enabled = false
	_auto_combat_target_uid = ""
	_switch_map("overworld")
	_player_pos = _dungeon_entrance_pos
	_place_party_near_player()
	_mark_explored_around(_player_pos, 4)
	_log("You step through the Return Portal and emerge at the %s entrance." % dname, "world")
	_emit_popup(_player_pos, "RETURNED!", Color(0.55, 0.92, 1.0, 1.0), "world")
	return {
		"ok": true,
		"action": "use_return_portal",
		"map_id": _active_map_id,
		"pos": _player_pos,
		"turns_spent": 0,
		"sfx": "spell_blink",
	}


func _build_class_set_items(class_set_def: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var items_out: Array[Dictionary] = []
	var specs_var: Variant = class_set_def.get("items", [])
	if not (specs_var is Array):
		return items_out
	for spec_var: Variant in (specs_var as Array):
		if not (spec_var is Dictionary):
			continue
		var spec: Dictionary = spec_var as Dictionary
		var cnt: int = maxi(1, int(spec.get("count", 1)))
		if bool(spec.get("random_spellbook", false)):
			var pool_var: Variant = spec.get("pool", [])
			var pool: Array[String] = []
			if pool_var is Array:
				for sb_var: Variant in (pool_var as Array):
					pool.append(String(sb_var))
			if pool.is_empty():
				pool = ["spellbook_arcane_bolt", "spellbook_ember_burst", "spellbook_mend", "spellbook_phase_step"]
			var picked_book: String = pool[rng.randi_range(0, pool.size() - 1)]
			var book_item: Dictionary = create_item(picked_book, "", "normal", cnt)
			if not book_item.is_empty():
				items_out.append(book_item)
		else:
			var itid: String = String(spec.get("item_type_id", ""))
			var mat_id: String = String(spec.get("material_id", "mithril"))
			var qual_id: String = String(spec.get("quality_id", "normal"))
			var created: Dictionary = create_item(itid, mat_id, qual_id, cnt)
			if not created.is_empty():
				items_out.append(created)
	return items_out


func open_boss_reward_chest(target_pos: Vector2i = Vector2i(-1, -1), rng_override: RandomNumberGenerator = null) -> Dictionary:
	var pos: Vector2i = target_pos if target_pos.x >= 0 else get_dungeon_boss_reward_chest_pos()
	if not is_in_bounds(pos) or not _is_adjacent_or_same(pos):
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	var tile: Dictionary = _tiles[pos.y][pos.x] as Dictionary
	if String(tile.get("tile_id", "")) != "boss_reward_chest" or bool(tile.get("chest_looted", false)):
		return {"ok": false, "reason": "already_looted", "turns_spent": 0, "sfx": "bump"}

	tile["tile_id"] = "boss_reward_chest_open"
	tile["chest_looted"] = true

	var dungeon_id: String = get_active_dungeon_id()
	if dungeon_id.is_empty():
		dungeon_id = "underground_cavern"
	var dungeon_def: Dictionary = _registry.get_dungeon(dungeon_id)
	var dungeon_name: String = String(dungeon_def.get("display_name", get_active_dungeon_name()))
	var reset_policy: String = String(dungeon_def.get("reset_policy", "on_clear"))
	var reward_table_id: String = String(dungeon_def.get("reward_table_id", ""))

	var rng: RandomNumberGenerator = rng_override if rng_override != null else _rng
	var rolled_class_id: String = roll_class_set_id(_class_id, rng, reward_table_id)
	var class_set_def: Dictionary = _registry.get_class_set(rolled_class_id)
	var set_name: String = String(class_set_def.get("display_name", "%s Set" % rolled_class_id.capitalize()))
	var class_def: Dictionary = _registry.get_class_def(rolled_class_id)
	var class_display_name: String = String(class_def.get("display_name", rolled_class_id.capitalize()))

	var awarded_items: Array[Dictionary] = _build_class_set_items(class_set_def, rng)
	var reward_names: PackedStringArray = PackedStringArray()
	for it: Dictionary in awarded_items:
		# InventoryManager.add_item always delivers items cleanly regardless of carry weight
		add_item_to_inventory(it)
		var cnt: int = int(it.get("count", 1))
		reward_names.append("%s%s" % [String(it["display_name"]), " x%d" % cnt if cnt > 1 else ""])

	var dprog: Dictionary = _get_or_init_dungeon_progress(dungeon_id)
	dprog["boss_defeated"] = true
	dprog["reward_claimed"] = true
	dprog["clear_count"] = int(dprog.get("clear_count", 0)) + 1
	if reset_policy == "on_clear":
		dprog["pending_reset"] = true
	_dungeon_progress[dungeon_id] = dprog
	var clear_count: int = int(dprog["clear_count"])

	_log("You unlock the Boss Reward Chest and claim the %s (%s): %s!" % [set_name, class_display_name, ", ".join(reward_names)], "level_up")
	_emit_popup(pos, "+%s!" % set_name.to_upper(), Color(1.0, 0.88, 0.35, 1.0), "loot")

	var summary: Dictionary = {
		"dungeon_id": dungeon_id,
		"dungeon_name": dungeon_name,
		"class_id": rolled_class_id,
		"class_name": class_display_name,
		"set_name": set_name,
		"items": awarded_items,
		"clear_count": clear_count,
	}
	dungeon_cleared.emit(summary)

	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "open_boss_reward_chest",
		"pos": pos,
		"summary": summary,
		"rewards": awarded_items,
		"set_name": set_name,
		"class_id": rolled_class_id,
		"clear_count": clear_count,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "chest",
	}


func get_auto_combat_state() -> Dictionary:
	return {
		"enabled": _auto_combat_enabled,
		"style": _auto_combat_style,
		"target_uid": _auto_combat_target_uid,
		"player_dazed_turns": _player_dazed_turns,
	}


func set_auto_combat(enabled: bool, target_uid: String = "", style: String = "") -> Dictionary:
	_auto_combat_enabled = enabled
	if not style.is_empty() and style in AUTO_COMBAT_STYLES:
		_auto_combat_style = style
	if enabled:
		if not target_uid.is_empty():
			_auto_combat_target_uid = target_uid
		_log("Auto-Combat enabled (%s stance)." % _auto_combat_style.capitalize(), "system")
	else:
		_auto_combat_target_uid = ""
		_log("Auto-Combat disabled.", "info")
	return get_auto_combat_state()


func toggle_auto_combat(target_uid: String = "") -> Dictionary:
	if _auto_combat_enabled and (target_uid.is_empty() or target_uid == _auto_combat_target_uid):
		return set_auto_combat(false)
	return set_auto_combat(true, target_uid)


func cycle_auto_combat_style() -> String:
	var idx: int = AUTO_COMBAT_STYLES.find(_auto_combat_style)
	_auto_combat_style = AUTO_COMBAT_STYLES[(idx + 1) % AUTO_COMBAT_STYLES.size()]
	_log("Auto-Combat stance set to %s." % _auto_combat_style.capitalize(), "system")
	return _auto_combat_style


func step_auto_combat() -> Dictionary:
	if _is_run_over:
		_auto_combat_enabled = false
		return {"ok": false, "reason": "run_over", "run_over": true, "turns_spent": 0, "sfx": "bump"}
	if not _auto_combat_enabled:
		return {"ok": false, "reason": "auto_combat_disabled", "turns_spent": 0, "sfx": ""}
	var target: Dictionary = _find_auto_combat_target()
	if target.is_empty():
		set_auto_combat(false)
		return {"ok": false, "reason": "no_target", "turns_spent": 0, "sfx": ""}

	var tpos: Vector2i = target.get("pos", Vector2i.ZERO)
	var ranged_info: Dictionary = get_equipped_ranged_info()
	if bool(ranged_info.get("is_ranged", false)) and bool(ranged_info.get("has_ammo", false)):
		var r_range: int = int(ranged_info.get("range", 0))
		if _is_within_range(_player_pos, tpos, r_range) and has_line_of_sight(_player_pos, tpos):
			return attack_enemy_at_range(String(target["uid"]))
	if can_melee_attack_pos(tpos):
		return attack_enemy(String(target["uid"]))

	# Step toward target enemy
	var step: Vector2i = EnemyAIScript._pick_step_toward(_player_pos, tpos, func(p: Vector2i) -> bool:
		return _is_tile_walkable_for_actor(p, "")
	)
	if step != _player_pos:
		return move_player(step - _player_pos)
	return wait_turn()


func _find_auto_combat_target() -> Dictionary:
	if not _auto_combat_target_uid.is_empty():
		for e: Dictionary in _entities:
			if String(e.get("uid", "")) == _auto_combat_target_uid and String(e.get("kind", "")) == "enemy":
				return e
	var best: Dictionary = {}
	var best_dist: int = 999
	for e: Dictionary in _entities:
		if String(e.get("kind", "")) != "enemy":
			continue
		var p: Vector2i = e.get("pos", Vector2i.ZERO)
		var d: int = absi(p.x - _player_pos.x) + absi(p.y - _player_pos.y)
		if d < best_dist and d <= 10:
			best_dist = d
			best = e
	if not best.is_empty():
		_auto_combat_target_uid = String(best["uid"])
	return best


func get_tile_hover_tooltip(pos: Vector2i) -> String:
	if not is_in_bounds(pos):
		return ""
	var vis: int = get_tile_visibility(pos)
	if vis == VIS_UNEXPLORED:
		return "Unexplored"
	var tile: Dictionary = _tiles[pos.y][pos.x]
	var tid: String = String(tile.get("tile_id", ""))
	var tdef: Dictionary = _registry.get_tile_def(tid)
	var tname: String = String(tdef.get("display_name", tid.capitalize()))
	var elev: int = int(tile.get("elevation", 0))
	var player_elev: int = get_elevation_at(_player_pos)
	var elev_mod: Dictionary = CombatSystemScript.compute_elevation_modifiers(player_elev, elev)
	var elev_label: String = String(elev_mod["label"])

	var parts: PackedStringArray = PackedStringArray()
	var header: String = "%s (Elev %d)" % [tname, elev]
	if tid == "ore_vein":
		var ore_mat: String = String(tile.get("ore_material", "copper")).capitalize()
		header = "%s Vein (Elev %d)" % [ore_mat, elev]
	if not elev_label.is_empty():
		header += " %s" % elev_label
	parts.append(header)

	if not is_in_dungeon():
		var crop: Dictionary = get_crop_at(pos)
		if not crop.is_empty():
			var crop_name: String = String(crop.get("display_name", "Crop"))
			if bool(crop.get("mature", false)):
				parts.append("%s (Ready)" % crop_name)
			else:
				parts.append("%s (%s %d/%d)" % [
					crop_name,
					String(crop.get("stage_name", "Growing")),
					int(crop.get("stage", 0)),
					int(crop.get("max_stage", 3)),
				])
		var st: Dictionary = get_structure_at(pos)
		if not st.is_empty():
			var st_name: String = String(st.get("display_name", String(st.get("structure_id", "Structure")).capitalize()))
			parts.append(st_name)

	if vis == VIS_SHROUDED:
		parts.append("Shrouded")
		return "  |  ".join(parts)

	var ent: Dictionary = get_entity_at(pos)
	if not ent.is_empty():
		if String(ent.get("kind", "")) == "enemy":
			var status_str: String = ""
			if int(ent.get("status_dazed", 0)) > 0:
				status_str += " [DAZED]"
			if int(ent.get("status_asleep", 0)) > 0:
				status_str += " [ASLEEP]"
			parts.append("%s (%s AI) HP %d/%d | DV %d PV %d%s" % [
				String(ent.get("display_name", "Enemy")),
				String(ent.get("ai_type", "predator")).capitalize(),
				int(ent.get("hp", 0)),
				int(ent.get("max_hp", 1)),
				int(ent.get("dv", 0)),
				int(ent.get("pv", 0)),
				status_str,
			])
		elif String(ent.get("kind", "")) == "party_companion":
			var downed_tag: String = " [DOWNED]" if bool(ent.get("downed", false)) else ""
			parts.append("%s (Lv %d %s | %s) HP %d/%d | DV %d PV %d%s" % [
				String(ent.get("display_name", "Companion")),
				int(ent.get("level", 1)),
				String(ent.get("role", "ally")).capitalize(),
				String(ent.get("stance", "defensive")).capitalize(),
				int(ent.get("hp", 0)),
				int(ent.get("max_hp", 1)),
				int(ent.get("dv", 0)),
				int(ent.get("pv", 0)),
				downed_tag,
			])
		else:
			parts.append(String(ent.get("display_name", "")))
	return "  |  ".join(parts)


func get_melee_reach() -> int:
	var eq: Dictionary = _inventory.get_equipment_bonuses()
	return maxi(1, int(eq.get("weapon_reach", 1)))


func _is_tile_blocking_melee_path(pos: Vector2i) -> bool:
	if not is_in_bounds(pos):
		return true
	var tile: Dictionary = _tiles[pos.y][pos.x]
	if not _registry.is_tile_walkable(String(tile.get("tile_id", ""))):
		return true
	if not is_in_dungeon() and _building.is_tile_blocked(pos):
		return true
	var ent: Dictionary = get_entity_at(pos)
	if not ent.is_empty() and bool(ent.get("blocking", false)):
		return true
	return false


func has_clear_melee_path(from_pos: Vector2i, to_pos: Vector2i) -> bool:
	var dx: int = to_pos.x - from_pos.x
	var dy: int = to_pos.y - from_pos.y
	var dist: int = absi(dx) + absi(dy)
	if dist <= 0:
		return false
	if dist == 1:
		return true
	if dist == 2:
		if dx == 0 or dy == 0:
			var mid: Vector2i = from_pos + Vector2i(signi(dx), signi(dy))
			return not _is_tile_blocking_melee_path(mid)
		var corner_a: Vector2i = Vector2i(from_pos.x + dx, from_pos.y)
		var corner_b: Vector2i = Vector2i(from_pos.x, from_pos.y + dy)
		return not _is_tile_blocking_melee_path(corner_a) and not _is_tile_blocking_melee_path(corner_b)
	return false


func can_melee_attack_pos(target_pos: Vector2i) -> bool:
	var reach: int = get_melee_reach()
	var dist: int = absi(target_pos.x - _player_pos.x) + absi(target_pos.y - _player_pos.y)
	if dist <= 0 or dist > reach:
		return false
	if dist == 1:
		return true
	return has_clear_melee_path(_player_pos, target_pos)


func attack_enemy(enemy_uid: String) -> Dictionary:
	var enemy_idx: int = _find_enemy_index(enemy_uid)
	if enemy_idx < 0:
		return {"ok": false, "reason": "enemy_not_found", "turns_spent": 0, "sfx": "bump"}

	var enemy: Dictionary = _entities[enemy_idx]
	var epos: Vector2i = enemy.get("pos", Vector2i.ZERO)
	var reach: int = get_melee_reach()
	var dist: int = absi(epos.x - _player_pos.x) + absi(epos.y - _player_pos.y)
	if dist <= 0 or dist > reach:
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	if dist > 1 and not has_clear_melee_path(_player_pos, epos):
		return {"ok": false, "reason": "blocked", "turns_spent": 0, "sfx": "bump"}

	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot attack.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = ATTACK_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	var eq: Dictionary = _inventory.get_equipment_bonuses()
	var str_lv: int = _progression.get_attribute_level("strength")
	var dex_lv: int = _progression.get_attribute_level("dexterity")
	var per_lv: int = _progression.get_attribute_level("perception")
	var sword_lv: int = _progression.get_skill_level("swordsmanship")

	var style_hit_bonus: int = 2 if (_auto_combat_enabled and _auto_combat_style == "aggressive") else 0
	var style_dmg_bonus: int = 2 if (_auto_combat_enabled and _auto_combat_style == "aggressive") else 0
	var enemy_undamaged: bool = int(enemy.get("hp", 0)) >= int(enemy.get("max_hp", 1)) and not bool(enemy.get("ambushed", false))
	var feat_mods: Dictionary = get_melee_feat_modifiers(enemy_undamaged)
	var weapon_scaling: String = String(eq.get("weapon_scaling_attribute", "strength"))
	var weapon_crit_bonus: float = float(eq.get("weapon_crit_bonus", 0.0))
	var hit_dex_mult: int = 3 if weapon_scaling == "dexterity" else 2
	var dmg_stat_lv: int = dex_lv if weapon_scaling == "dexterity" else str_lv

	var host_bonuses: Dictionary = _party.get_host_bonuses()
	var attacker: Dictionary = {
		"name": "Player",
		"to_hit": 12 + dex_lv * hit_dex_mult + sword_lv * 2 + style_hit_bonus + int(host_bonuses.get("to_hit", 0)),
		"dice_count": int(eq.get("weapon_dice_count", 1)),
		"dice_sides": int(eq.get("weapon_dice_sides", 4)),
		"dice_bonus": int(eq.get("weapon_dice_bonus", 0)),
		"damage_bonus": dmg_stat_lv + int(floor(float(sword_lv) * 0.5)) + style_dmg_bonus + int(feat_mods.get("damage_bonus", 0)),
		"pen": int(eq.get("pen", 0)),
		"perception": per_lv + int(host_bonuses.get("perception", 0)),
		"crit_bonus": weapon_crit_bonus + float(feat_mods.get("crit_bonus", 0.0)),
		"elevation": get_elevation_at(_player_pos),
	}
	var defender: Dictionary = {
		"name": String(enemy.get("display_name", "Enemy")),
		"dv": int(enemy.get("dv", 5)),
		"pv": int(enemy.get("pv", 0)),
		"elevation": get_elevation_at(epos),
		"dazed": int(enemy.get("status_dazed", 0)) > 0,
		"asleep": int(enemy.get("status_asleep", 0)) > 0,
	}

	var res: Dictionary = CombatSystemScript.resolve_attack(attacker, defender, _rng, _combat_hooks)
	res["ferocity_triggered"] = bool(res.get("hit", false)) and bool(feat_mods.get("ferocity_active", false))
	res["ambush_triggered"] = bool(res.get("hit", false)) and bool(feat_mods.get("ambush_active", false))
	var sfx: String = "dodge"
	var defeated: bool = false
	var loot_items: Array[Dictionary] = []

	if not bool(res["hit"]):
		_log(String(res["formula_text"]), "combat")
		_emit_popup(epos, "DODGE", Color(0.72, 0.86, 1.0, 1.0), "dodge")
		gain_skill_xp("swordsmanship", 5.0, "Melee Miss")
	else:
		var dmg: int = int(res["final_damage"])
		var is_crit: bool = bool(res["is_crit"])
		enemy["hp"] = maxi(0, int(enemy["hp"]) - dmg)
		if int(enemy.get("status_asleep", 0)) > 0:
			enemy["status_asleep"] = 0
		if bool(res.get("ambush_triggered", false)):
			enemy["ambushed"] = true
			_log("Your ambush strikes true against the unwounded %s!" % String(enemy.get("display_name", "foe")), "combat")
		if bool(res.get("ferocity_triggered", false)):
			_log("Your blood surges with wild ferocity!", "combat")
		_log(String(res["formula_text"]), "crit" if is_crit else "combat")
		if is_crit:
			_emit_popup(epos, "CRIT! -%d" % dmg, Color(1.0, 0.85, 0.28, 1.0), "crit")
			sfx = "crit"
		else:
			_emit_popup(epos, "-%d" % dmg, Color(1.0, 0.42, 0.36, 1.0), "hit")
			sfx = "hit"

		var xp_gain: float = 14.0
		if int(enemy["hp"]) <= 0:
			defeated = true
			sfx = "enemy_die"
			var defeat_info: Dictionary = _finalize_enemy_defeat(enemy, enemy_idx)
			xp_gain += float(defeat_info["xp_reward"])
			loot_items = defeat_info["loot_items"]
		else:
			_check_boss_phase_transitions(enemy)
		gain_skill_xp("swordsmanship", xp_gain, "Combat")

	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "attack",
		"enemy_uid": enemy_uid,
		"combat_result": res,
		"enemy_defeated": defeated,
		"loot": loot_items,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else sfx,
	}


func get_line_tiles(from_pos: Vector2i, to_pos: Vector2i) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var x0: int = from_pos.x
	var y0: int = from_pos.y
	var x1: int = to_pos.x
	var y1: int = to_pos.y
	var dx: int = absi(x1 - x0)
	var dy: int = absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx - dy

	while true:
		tiles.append(Vector2i(x0, y0))
		if x0 == x1 and y0 == y1:
			break
		var e2: int = err * 2
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy
	return tiles


func is_tile_blocking_los(pos: Vector2i) -> bool:
	if not is_in_bounds(pos):
		return true
	var tile: Dictionary = _tiles[pos.y][pos.x]
	var tid: String = String(tile.get("tile_id", ""))
	if tid in LOS_BLOCKING_TILE_IDS:
		return true
	if not is_in_dungeon():
		var st: Dictionary = get_structure_at(pos)
		if not st.is_empty():
			if String(st.get("interactive", "")) == "toggle_door" and bool(st.get("is_open", false)):
				return false
			if not bool(st.get("walkable", true)):
				return true
	return false


func has_line_of_sight(from_pos: Vector2i, to_pos: Vector2i) -> bool:
	if not is_in_bounds(from_pos) or not is_in_bounds(to_pos):
		return false
	var line: Array[Vector2i] = get_line_tiles(from_pos, to_pos)
	for i: int in range(1, line.size() - 1):
		if is_tile_blocking_los(line[i]):
			return false
	return true


func _is_within_range(from_pos: Vector2i, to_pos: Vector2i, max_range: int) -> bool:
	if max_range <= 0 or from_pos == to_pos:
		return false
	var dx: int = to_pos.x - from_pos.x
	var dy: int = to_pos.y - from_pos.y
	return (dx * dx + dy * dy) <= (max_range * max_range)


func get_equipped_ranged_info() -> Dictionary:
	var weapon: Dictionary = _inventory.get_equipped_in_slot("weapon")
	if weapon.is_empty():
		return {
			"is_ranged": false,
			"weapon_type_id": "",
			"weapon_name": "Unarmed",
			"range": 0,
			"ammo_type": "",
			"ammo_count": 0,
			"has_ammo": false,
			"consumes_self": false,
		}
	var base_type: String = String(weapon.get("base_type_id", ""))
	var is_staff: bool = (base_type == "staff")
	var is_ranged: bool = bool(weapon.get("ranged", false)) or base_type in ["bow", "throwing_knife", "staff"]
	if not is_ranged:
		return {
			"is_ranged": false,
			"is_staff": false,
			"weapon_type_id": base_type,
			"weapon_name": String(weapon.get("display_name", "Weapon")),
			"range": 0,
			"ammo_type": "",
			"ammo_count": 0,
			"has_ammo": false,
			"consumes_self": false,
		}

	var raw_range: int = int(weapon.get("range", 4 if is_staff else (5 if base_type == "bow" else 3)))
	var base_range: int = raw_range if is_staff else get_effective_weapon_range(raw_range)

	var ammo_type: String = String(weapon.get("ammo_type", "arrows" if base_type == "bow" else ""))
	var consumes_self: bool = bool(weapon.get("consumes_self", base_type == "throwing_knife"))
	var ammo_count: int = 0
	var has_ammo: bool = false
	if is_staff:
		has_ammo = true
		ammo_count = -1
	elif consumes_self:
		ammo_count = int(weapon.get("count", 0))
		has_ammo = ammo_count >= 1
	elif not ammo_type.is_empty():
		ammo_count = _inventory.get_item_count(ammo_type)
		has_ammo = ammo_count >= 1

	return {
		"is_ranged": true,
		"is_staff": is_staff,
		"weapon_type_id": base_type,
		"weapon_name": String(weapon.get("display_name", "Ranged Weapon")),
		"range": base_range,
		"ammo_type": ammo_type,
		"ammo_count": ammo_count,
		"has_ammo": has_ammo,
		"consumes_self": consumes_self,
	}


func get_ranged_tiles_in_range(max_range: int = -1) -> Array[Vector2i]:
	var eff_range: int = max_range
	if eff_range < 0:
		var info: Dictionary = get_equipped_ranged_info()
		eff_range = int(info.get("range", 0))
	var result: Array[Vector2i] = []
	if eff_range <= 0:
		return result
	for dy: int in range(-eff_range, eff_range + 1):
		for dx: int in range(-eff_range, eff_range + 1):
			if dx == 0 and dy == 0:
				continue
			var pos: Vector2i = _player_pos + Vector2i(dx, dy)
			if is_in_bounds(pos) and _is_within_range(_player_pos, pos, eff_range) and has_line_of_sight(_player_pos, pos):
				result.append(pos)
	return result


func get_targets_in_range(max_range: int = -1) -> Array[Dictionary]:
	var eff_range: int = max_range
	if eff_range < 0:
		var info: Dictionary = get_equipped_ranged_info()
		eff_range = int(info.get("range", 0))
	var targets: Array[Dictionary] = []
	if eff_range <= 0:
		return targets
	for e: Dictionary in _entities:
		if String(e.get("kind", "")) != "enemy":
			continue
		var epos: Vector2i = e.get("pos", Vector2i.ZERO)
		if _is_within_range(_player_pos, epos, eff_range) and has_line_of_sight(_player_pos, epos):
			var copy: Dictionary = e.duplicate(true)
			var dx: int = epos.x - _player_pos.x
			var dy: int = epos.y - _player_pos.y
			copy["distance_sq"] = dx * dx + dy * dy
			targets.append(copy)
	targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: int = int(a.get("distance_sq", 0))
		var db: int = int(b.get("distance_sq", 0))
		if da != db:
			return da < db
		return String(a.get("uid", "")) < String(b.get("uid", ""))
	)
	return targets


func ranged_attack_tile(target_pos: Vector2i) -> Dictionary:
	var info: Dictionary = get_equipped_ranged_info()
	if not bool(info.get("is_ranged", false)):
		_log("You have no ranged weapon equipped.", "warning")
		return {"ok": false, "reason": "no_ranged_weapon", "turns_spent": 0, "sfx": "bump"}

	var weapon_type: String = String(info.get("weapon_type_id", ""))
	if not bool(info.get("has_ammo", false)):
		if weapon_type == "bow":
			_log("You reach for your quiver, but you are out of arrows.", "warning")
		else:
			_log("You have no throwing knives left to hurl.", "warning")
		return {"ok": false, "reason": "out_of_ammo", "turns_spent": 0, "sfx": "bump"}

	if not is_in_bounds(target_pos) or target_pos == _player_pos:
		return {"ok": false, "reason": "invalid_target", "turns_spent": 0, "sfx": "bump"}

	var ent: Dictionary = get_entity_at(target_pos)
	if ent.is_empty() or String(ent.get("kind", "")) != "enemy":
		_log("There is no foe standing on that tile.", "info")
		return {"ok": false, "reason": "no_enemy_at_tile", "turns_spent": 0, "sfx": "bump"}

	return attack_enemy_at_range(String(ent.get("uid", "")))


func attack_enemy_at_range(enemy_uid: String) -> Dictionary:
	var info: Dictionary = get_equipped_ranged_info()
	if not bool(info.get("is_ranged", false)):
		_log("You have no ranged weapon equipped.", "warning")
		return {"ok": false, "reason": "no_ranged_weapon", "turns_spent": 0, "sfx": "bump"}

	var weapon_type: String = String(info.get("weapon_type_id", ""))
	var weapon_name: String = String(info.get("weapon_name", "Ranged Weapon"))
	if not bool(info.get("has_ammo", false)):
		if weapon_type == "bow":
			_log("You reach for your quiver, but you are out of arrows.", "warning")
		else:
			_log("You have no throwing knives left to hurl.", "warning")
		return {"ok": false, "reason": "out_of_ammo", "turns_spent": 0, "sfx": "bump"}

	var enemy_idx: int = _find_enemy_index(enemy_uid)
	if enemy_idx < 0:
		return {"ok": false, "reason": "enemy_not_found", "turns_spent": 0, "sfx": "bump"}

	var enemy: Dictionary = _entities[enemy_idx]
	var epos: Vector2i = enemy.get("pos", Vector2i.ZERO)
	var max_range: int = int(info.get("range", 0))
	if not _is_within_range(_player_pos, epos, max_range):
		_log("That target is out of range.", "warning")
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}

	if not has_line_of_sight(_player_pos, epos):
		_log("Your line of sight to the %s is blocked." % String(enemy.get("display_name", "target")), "warning")
		return {"ok": false, "reason": "los_blocked", "turns_spent": 0, "sfx": "bump"}

	if int(_vitals["stamina"]) <= 0:
		_log("Exhausted! Stamina is 0 — cannot attack.", "warning")
		return {"ok": false, "reason": "exhausted", "turns_spent": 0, "sfx": "bump"}

	# Consume stamina & ammo/stack
	var enc: Dictionary = get_encumbrance_state()
	var sta_cost: int = RANGED_ATTACK_STAMINA_COST + int(enc["extra_stamina_cost"])
	consume_stamina(sta_cost)

	var eq: Dictionary = _inventory.get_equipment_bonuses()
	var is_staff: bool = bool(info.get("is_staff", weapon_type == "staff"))
	var ammo_remaining: int = -1
	if not is_staff:
		if bool(info.get("consumes_self", false)):
			var cons: Dictionary = _inventory.consume_equipped_stack("weapon", 1)
			ammo_remaining = int(cons.get("remaining", 0))
		else:
			var ammo_type: String = String(info.get("ammo_type", "arrows"))
			_inventory.remove_matching_items(ammo_type, "", 1)
			ammo_remaining = _inventory.get_item_count(ammo_type)
		_sync_carry_weight()

	var dex_lv: int = _progression.get_attribute_level("dexterity")
	var per_lv: int = _progression.get_attribute_level("perception")
	var mag_lv: int = _progression.get_attribute_level("magic")
	var arch_lv: int = _progression.get_skill_level("archery")
	var cast_lv: int = _progression.get_skill_level("casting")
	var dist_tiles: int = maxi(1, int(round(Vector2(epos - _player_pos).length())))

	var style_hit_bonus: int = 2 if (_auto_combat_enabled and _auto_combat_style == "aggressive") else 0
	var style_dmg_bonus: int = 2 if (_auto_combat_enabled and _auto_combat_style == "aggressive") else 0

	var to_hit_val: int = 0
	var dmg_bonus_val: int = 0
	if is_staff:
		to_hit_val = maxi(1, 13 + mag_lv * 2 + cast_lv * 2 + style_hit_bonus + compute_magic_to_hit_modifier())
		dmg_bonus_val = mag_lv + int(floor(float(cast_lv) * 0.5)) + int(eq.get("spell_power", 0)) + style_dmg_bonus
	else:
		var ranged_hit_mod: int = compute_ranged_to_hit_modifier(dist_tiles)
		to_hit_val = maxi(1, 12 + per_lv * 2 + arch_lv * 2 + style_hit_bonus + ranged_hit_mod)
		dmg_bonus_val = dex_lv + int(floor(float(arch_lv) * 0.5)) + style_dmg_bonus

	var host_bonuses: Dictionary = _party.get_host_bonuses()
	var attacker: Dictionary = {
		"name": "Player",
		"to_hit": to_hit_val + int(host_bonuses.get("to_hit", 0)),
		"dice_count": int(eq.get("weapon_dice_count", 1)),
		"dice_sides": int(eq.get("weapon_dice_sides", 5)),
		"dice_bonus": int(eq.get("weapon_dice_bonus", 0)),
		"damage_bonus": dmg_bonus_val,
		"pen": int(eq.get("pen", 0)),
		"perception": per_lv + int(host_bonuses.get("perception", 0)),
		"elevation": get_elevation_at(_player_pos),
	}
	var defender: Dictionary = {
		"name": String(enemy.get("display_name", "Enemy")),
		"dv": int(enemy.get("dv", 5)),
		"pv": int(enemy.get("pv", 0)),
		"elevation": get_elevation_at(epos),
		"dazed": int(enemy.get("status_dazed", 0)) > 0,
		"asleep": int(enemy.get("status_asleep", 0)) > 0,
	}

	var res: Dictionary = CombatSystemScript.resolve_attack(attacker, defender, _rng, _combat_hooks)
	var sfx: String = "dodge"
	var defeated: bool = false
	var loot_items: Array[Dictionary] = []
	var def_name: String = String(enemy.get("display_name", "Enemy"))
	var verb: String = "channel an Arcane Bolt at" if is_staff else ("loose an arrow at" if weapon_type == "bow" else ("hurl a %s at" % weapon_name))
	var train_skill: String = "casting" if is_staff else "archery"

	if not bool(res["hit"]):
		if is_staff:
			_log("The %s evades your Arcane Bolt." % def_name, "combat")
		else:
			_log("The %s evades your shot." % def_name, "combat")
		_emit_popup(epos, "DODGE", Color(0.72, 0.86, 1.0, 1.0), "dodge")
		gain_skill_xp(train_skill, 5.0, "Casting Miss" if is_staff else "Archery Miss")
	else:
		var dmg: int = int(res["final_damage"])
		var is_crit: bool = bool(res["is_crit"])
		enemy["hp"] = maxi(0, int(enemy["hp"]) - dmg)
		if int(enemy.get("status_asleep", 0)) > 0:
			enemy["status_asleep"] = 0
		if is_crit:
			var crit_prefix: String = "Critical surge!" if is_staff else "Critical shot!"
			_log("%s You %s the %s for %d damage." % [crit_prefix, verb, def_name, dmg], "crit")
			_emit_popup(epos, "CRIT! -%d" % dmg, Color(1.0, 0.85, 0.28, 1.0), "crit")
			sfx = "crit"
		else:
			_log("You %s the %s for %d damage." % [verb, def_name, dmg], "combat")
			_emit_popup(epos, "-%d" % dmg, Color(0.62, 0.78, 1.0, 1.0) if is_staff else Color(1.0, 0.42, 0.36, 1.0), "hit")
			sfx = "spell_cast" if is_staff else ("bow_shot" if weapon_type == "bow" else "throw_knife")

		var xp_gain: float = 14.0
		if int(enemy["hp"]) <= 0:
			defeated = true
			sfx = "enemy_die"
			var defeat_info: Dictionary = _finalize_enemy_defeat(enemy, enemy_idx)
			xp_gain += float(defeat_info["xp_reward"])
			loot_items = defeat_info["loot_items"]
		else:
			_check_boss_phase_transitions(enemy)
		gain_skill_xp(train_skill, xp_gain, "Casting" if is_staff else "Archery")

	if not is_staff and ammo_remaining == 0:
		if weapon_type == "bow":
			_log("That was your last arrow.", "warning")
		else:
			_log("That was your last throwing knife.", "warning")

	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "ranged_attack",
		"weapon_type_id": weapon_type,
		"enemy_uid": enemy_uid,
		"ammo_remaining": ammo_remaining,
		"combat_result": res,
		"enemy_defeated": defeated,
		"loot": loot_items,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else sfx,
	}


func get_spell_mp_cost(spell_id: String) -> int:
	var sdef: Dictionary = _registry.get_spell(spell_id)
	if sdef.is_empty():
		return 0
	return get_effective_spell_mp_cost(int(sdef.get("mp_cost", 0)))


func get_spell_power() -> int:
	var eq: Dictionary = _inventory.get_equipment_bonuses()
	var mag_lv: int = _progression.get_attribute_level("magic")
	var cast_lv: int = _progression.get_skill_level("casting")
	return int(eq.get("spell_power", 0)) + mag_lv + int(floor(float(cast_lv) * 0.5))


func get_spell_aoe_tiles(spell_id: String, center_pos: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var sdef: Dictionary = _registry.get_spell(spell_id)
	if sdef.is_empty():
		return result
	var radius: int = int(sdef.get("aoe_radius", 0))
	if radius <= 0 or not is_in_bounds(center_pos):
		return result
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var pos: Vector2i = center_pos + Vector2i(dx, dy)
			if is_in_bounds(pos):
				result.append(pos)
	return result


func _is_valid_teleport_tile(pos: Vector2i, min_range: int, max_range: int) -> bool:
	if not is_in_bounds(pos) or pos == _player_pos:
		return false
	var dx: int = pos.x - _player_pos.x
	var dy: int = pos.y - _player_pos.y
	var d_sq: int = dx * dx + dy * dy
	if d_sq < min_range * min_range or d_sq > max_range * max_range:
		return false
	if not has_line_of_sight(_player_pos, pos):
		return false
	if not _is_tile_walkable_for_actor(pos, ""):
		return false
	if not is_in_dungeon():
		var st: Dictionary = get_structure_at(pos)
		if not st.is_empty() and not bool(st.get("walkable", true)):
			return false
	return true


func get_spell_target_tiles(spell_id: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var sdef: Dictionary = _registry.get_spell(spell_id)
	if sdef.is_empty():
		return result
	var target_type: String = String(sdef.get("target_type", "enemy"))
	if target_type == "self":
		result.append(_player_pos)
		return result
	var max_r: int = int(sdef.get("range", 4))
	var min_r: int = int(sdef.get("min_range", 1))
	for dy: int in range(-max_r, max_r + 1):
		for dx: int in range(-max_r, max_r + 1):
			if dx == 0 and dy == 0:
				continue
			var pos: Vector2i = _player_pos + Vector2i(dx, dy)
			if not is_in_bounds(pos):
				continue
			if target_type == "teleport":
				if _is_valid_teleport_tile(pos, min_r, max_r):
					result.append(pos)
			else:
				if _is_within_range(_player_pos, pos, max_r) and has_line_of_sight(_player_pos, pos):
					result.append(pos)
	return result


func cast_spell(spell_id: String, target_pos: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var sdef: Dictionary = _registry.get_spell(spell_id)
	if sdef.is_empty():
		return {"ok": false, "reason": "unknown_spell", "turns_spent": 0, "sfx": "bump"}
	var spell_name: String = String(sdef.get("display_name", spell_id.capitalize()))
	if not knows_spell(spell_id):
		_log("You have not learned %s yet." % spell_name, "warning")
		return {"ok": false, "reason": "spell_not_known", "turns_spent": 0, "sfx": "bump"}

	var mp_cost: int = get_spell_mp_cost(spell_id)
	var cur_mp: int = int(_vitals.get("mp", 0))
	if cur_mp < mp_cost:
		_log("Not enough Mana to cast %s." % spell_name, "warning")
		return {"ok": false, "reason": "insufficient_mp", "mp_cost": mp_cost, "turns_spent": 0, "sfx": "bump"}

	match spell_id:
		"mend":
			return _cast_mend(sdef, mp_cost)
		"arcane_bolt":
			return _cast_arcane_bolt(sdef, mp_cost, target_pos)
		"ember_burst":
			return _cast_ember_burst(sdef, mp_cost, target_pos)
		"phase_step":
			return _cast_phase_step(sdef, mp_cost, target_pos)
		_:
			return {"ok": false, "reason": "unsupported_spell", "turns_spent": 0, "sfx": "bump"}


func _cast_mend(sdef: Dictionary, mp_cost: int) -> Dictionary:
	var base_heal: int = int(sdef.get("base_heal", 24))
	var sp: int = get_spell_power()
	var heal_amount: int = maxi(8, base_heal + sp * 2)
	var cur_hp: int = int(_vitals.get("hp", 100))
	var max_hp: int = int(_vitals.get("max_hp", 100))
	var new_hp: int = mini(max_hp, cur_hp + heal_amount)
	var actual_healed: int = new_hp - cur_hp

	consume_mp(mp_cost)
	_vitals["hp"] = new_hp
	if actual_healed > 0:
		_log("You weave Mend and restore %d health." % actual_healed, "level_up")
		_emit_popup(_player_pos, "+%d HP" % actual_healed, Color(0.42, 0.96, 0.62, 1.0), "heal")
	else:
		_log("You weave Mend, bathing yourself in gentle restorative light.", "info")
		_emit_popup(_player_pos, "MEND", Color(0.42, 0.96, 0.62, 1.0), "heal")
	gain_skill_xp("casting", float(sdef.get("base_xp", 14.0)), "Casting")
	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "cast_spell",
		"spell_id": "mend",
		"mp_cost": mp_cost,
		"healed": actual_healed,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "spell_heal",
	}


func _cast_arcane_bolt(sdef: Dictionary, mp_cost: int, target_pos: Vector2i) -> Dictionary:
	var max_r: int = int(sdef.get("range", 4))
	if not is_in_bounds(target_pos) or target_pos == _player_pos:
		return {"ok": false, "reason": "invalid_target", "turns_spent": 0, "sfx": "bump"}
	if not _is_within_range(_player_pos, target_pos, max_r):
		_log("That target is out of range for Arcane Bolt.", "warning")
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	if not has_line_of_sight(_player_pos, target_pos):
		_log("Your line of sight for Arcane Bolt is blocked.", "warning")
		return {"ok": false, "reason": "los_blocked", "turns_spent": 0, "sfx": "bump"}

	var ent: Dictionary = get_entity_at(target_pos)
	if ent.is_empty() or String(ent.get("kind", "")) != "enemy":
		_log("There is no foe standing on that tile.", "info")
		return {"ok": false, "reason": "no_enemy_at_tile", "turns_spent": 0, "sfx": "bump"}

	var enemy_uid: String = String(ent.get("uid", ""))
	var enemy_idx: int = _find_enemy_index(enemy_uid)
	if enemy_idx < 0:
		return {"ok": false, "reason": "enemy_not_found", "turns_spent": 0, "sfx": "bump"}

	consume_mp(mp_cost)
	var enemy: Dictionary = _entities[enemy_idx]
	var def_name: String = String(enemy.get("display_name", "Enemy"))
	var mag_lv: int = _progression.get_attribute_level("magic")
	var per_lv: int = _progression.get_attribute_level("perception")
	var cast_lv: int = _progression.get_skill_level("casting")
	var sp: int = get_spell_power()

	var attacker: Dictionary = {
		"name": "Player",
		"to_hit": maxi(1, 14 + mag_lv * 2 + cast_lv * 2 + compute_magic_to_hit_modifier()),
		"dice_count": int(sdef.get("dice_count", 1)),
		"dice_sides": int(sdef.get("dice_sides", 8)),
		"dice_bonus": int(sdef.get("dice_bonus", 2)),
		"damage_bonus": sp,
		"pen": int(sdef.get("pen", 4)),
		"perception": per_lv,
		"elevation": get_elevation_at(_player_pos),
	}
	var defender: Dictionary = {
		"name": def_name,
		"dv": int(enemy.get("dv", 5)),
		"pv": int(enemy.get("pv", 0)),
		"elevation": get_elevation_at(target_pos),
		"dazed": int(enemy.get("status_dazed", 0)) > 0,
		"asleep": int(enemy.get("status_asleep", 0)) > 0,
	}

	var res: Dictionary = CombatSystemScript.resolve_attack(attacker, defender, _rng, _combat_hooks)
	var sfx: String = "dodge"
	var defeated: bool = false
	var loot_items: Array[Dictionary] = []
	var xp_gain: float = float(sdef.get("base_xp", 14.0))

	if not bool(res["hit"]):
		_log("The %s sidesteps your Arcane Bolt." % def_name, "combat")
		_emit_popup(target_pos, "DODGE", Color(0.72, 0.86, 1.0, 1.0), "dodge")
		gain_skill_xp("casting", 6.0, "Casting Miss")
	else:
		var dmg: int = int(res["final_damage"])
		var is_crit: bool = bool(res["is_crit"])
		enemy["hp"] = maxi(0, int(enemy["hp"]) - dmg)
		if int(enemy.get("status_asleep", 0)) > 0:
			enemy["status_asleep"] = 0
		if is_crit:
			_log("Arcane surge! Your Arcane Bolt blasts the %s for %d damage." % [def_name, dmg], "crit")
			_emit_popup(target_pos, "CRIT! -%d" % dmg, Color(0.65, 0.85, 1.0, 1.0), "crit")
			sfx = "crit"
		else:
			_log("Your Arcane Bolt strikes the %s for %d damage." % [def_name, dmg], "combat")
			_emit_popup(target_pos, "-%d" % dmg, Color(0.55, 0.82, 1.0, 1.0), "hit")
			sfx = "spell_cast"

		if int(enemy["hp"]) <= 0:
			defeated = true
			sfx = "enemy_die"
			var defeat_info: Dictionary = _finalize_enemy_defeat(enemy, enemy_idx)
			xp_gain += float(defeat_info["xp_reward"])
			loot_items = defeat_info["loot_items"]
		else:
			_check_boss_phase_transitions(enemy)
		gain_skill_xp("casting", xp_gain, "Casting")

	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "cast_spell",
		"spell_id": "arcane_bolt",
		"mp_cost": mp_cost,
		"enemy_uid": enemy_uid,
		"hit": bool(res["hit"]),
		"combat_result": res,
		"enemy_defeated": defeated,
		"loot": loot_items,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else sfx,
	}


func _cast_ember_burst(sdef: Dictionary, mp_cost: int, center_pos: Vector2i) -> Dictionary:
	var max_r: int = int(sdef.get("range", 4))
	if not is_in_bounds(center_pos) or center_pos == _player_pos:
		return {"ok": false, "reason": "invalid_target", "turns_spent": 0, "sfx": "bump"}
	if not _is_within_range(_player_pos, center_pos, max_r):
		_log("That tile is out of range for Ember Burst.", "warning")
		return {"ok": false, "reason": "out_of_range", "turns_spent": 0, "sfx": "bump"}
	if not has_line_of_sight(_player_pos, center_pos):
		_log("Your line of sight for Ember Burst is blocked.", "warning")
		return {"ok": false, "reason": "los_blocked", "turns_spent": 0, "sfx": "bump"}

	consume_mp(mp_cost)
	var aoe_tiles: Array[Vector2i] = get_spell_aoe_tiles("ember_burst", center_pos)
	var mag_lv: int = _progression.get_attribute_level("magic")
	var per_lv: int = _progression.get_attribute_level("perception")
	var cast_lv: int = _progression.get_skill_level("casting")
	var sp: int = get_spell_power()

	var target_uids: Array[String] = []
	for e: Dictionary in _entities:
		if String(e.get("kind", "")) != "enemy":
			continue
		var epos: Vector2i = e.get("pos", Vector2i(-1, -1))
		if aoe_tiles.has(epos):
			target_uids.append(String(e.get("uid", "")))

	var targets_hit: Array[Dictionary] = []
	var any_killed: bool = false
	var xp_gain: float = float(sdef.get("base_xp", 18.0))
	var sfx: String = "spell_cast"

	for euid: String in target_uids:
		var idx: int = _find_enemy_index(euid)
		if idx < 0:
			continue
		var enemy: Dictionary = _entities[idx]
		var epos: Vector2i = enemy.get("pos", Vector2i.ZERO)
		var def_name: String = String(enemy.get("display_name", "Enemy"))
		var attacker: Dictionary = {
			"name": "Player",
			"to_hit": maxi(1, 16 + mag_lv * 2 + cast_lv * 2 + compute_magic_to_hit_modifier()),
			"dice_count": int(sdef.get("dice_count", 2)),
			"dice_sides": int(sdef.get("dice_sides", 6)),
			"dice_bonus": int(sdef.get("dice_bonus", 2)),
			"damage_bonus": sp,
			"pen": int(sdef.get("pen", 3)),
			"perception": per_lv,
			"elevation": get_elevation_at(_player_pos),
		}
		var defender: Dictionary = {
			"name": def_name,
			"dv": maxi(0, int(enemy.get("dv", 5)) - 3),
			"pv": int(enemy.get("pv", 0)),
			"elevation": get_elevation_at(epos),
			"dazed": int(enemy.get("status_dazed", 0)) > 0,
			"asleep": int(enemy.get("status_asleep", 0)) > 0,
		}
		var res: Dictionary = CombatSystemScript.resolve_attack(attacker, defender, _rng, _combat_hooks)
		if bool(res["hit"]):
			var dmg: int = int(res["final_damage"])
			enemy["hp"] = maxi(0, int(enemy["hp"]) - dmg)
			if int(enemy.get("status_asleep", 0)) > 0:
				enemy["status_asleep"] = 0
			_emit_popup(epos, "-%d" % dmg, Color(1.0, 0.52, 0.22, 1.0), "hit")
			var killed: bool = int(enemy["hp"]) <= 0
			targets_hit.append({"enemy_uid": euid, "name": def_name, "damage": dmg, "defeated": killed})
			if killed:
				any_killed = true
				sfx = "enemy_die"
				var defeat_info: Dictionary = _finalize_enemy_defeat(enemy, idx, "", false)
				xp_gain += float(defeat_info["xp_reward"])
			else:
				_check_boss_phase_transitions(enemy)
		else:
			_emit_popup(epos, "DODGE", Color(0.72, 0.86, 1.0, 1.0), "dodge")

	if targets_hit.is_empty():
		_log("Ember Burst erupts in a roaring ring of flame, but catches no foes.", "combat")
		_emit_popup(center_pos, "EMBER BURST", Color(1.0, 0.56, 0.20, 1.0), "hit")
	else:
		var hit_parts: PackedStringArray = PackedStringArray()
		for h: Dictionary in targets_hit:
			hit_parts.append("%s for %d damage" % [String(h["name"]), int(h["damage"])])
		_log("Ember Burst erupts in flame, scorching %s." % ", ".join(hit_parts), "combat")

	gain_skill_xp("casting", xp_gain, "Casting")
	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "cast_spell",
		"spell_id": "ember_burst",
		"mp_cost": mp_cost,
		"center_pos": center_pos,
		"aoe_tiles": aoe_tiles,
		"targets_hit": targets_hit,
		"any_killed": any_killed,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else sfx,
	}


func _cast_phase_step(sdef: Dictionary, mp_cost: int, target_pos: Vector2i) -> Dictionary:
	var min_r: int = int(sdef.get("min_range", 2))
	var max_r: int = int(sdef.get("range", 3))
	if not _is_valid_teleport_tile(target_pos, min_r, max_r):
		_log("You cannot blink to that tile — choose a clear, unobstructed space nearby.", "warning")
		return {"ok": false, "reason": "invalid_teleport_target", "turns_spent": 0, "sfx": "bump"}

	consume_mp(mp_cost)
	var old_pos: Vector2i = _player_pos
	_player_pos = target_pos
	_party.sync_bonded_positions(_player_pos)
	_mark_explored_around(_player_pos, 4)
	_log("You blink through space in a flash of arcane light.", "info")
	_emit_popup(_player_pos, "PHASE STEP", Color(0.68, 0.72, 1.0, 1.0), "withstand")
	gain_skill_xp("casting", float(sdef.get("base_xp", 14.0)), "Casting")
	var adv: Dictionary = _advance_turns(1, true)
	return {
		"ok": true,
		"action": "cast_spell",
		"spell_id": "phase_step",
		"mp_cost": mp_cost,
		"from_pos": old_pos,
		"to_pos": _player_pos,
		"turns_spent": 1,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "day_transition" if bool(adv["day_changed"]) else "spell_blink",
	}


func apply_combat_damage_to_player(amount: int, source: String) -> Dictionary:
	if amount <= 0:
		return {"ok": true, "damage": 0, "withstood": false, "mana_body_triggered": false, "collapsed": false, "hp": int(_vitals["hp"])}
	var mb: Dictionary = _apply_mana_body_overflow(amount, source)
	if bool(mb.get("absorbed_lethal", false)):
		return {
			"ok": true,
			"damage": int(mb.get("damage", 0)),
			"mp_absorbed": int(mb.get("mp_absorbed", 0)),
			"mana_body_triggered": true,
			"withstood": false,
			"collapsed": false,
			"hp": int(_vitals["hp"]),
			"mp": int(_vitals.get("mp", 0)),
			"sfx": "withstand",
		}
	var eff_amount: int = int(mb.get("remaining_damage", amount))
	var mp_absorbed: int = int(mb.get("mp_absorbed", 0))
	var cur_hp: int = int(_vitals["hp"])
	var cur_sta: int = int(_vitals["stamina"])
	var withstand_cost: int = get_withstand_stamina_cost()
	if _auto_combat_enabled and cur_hp - eff_amount <= 0 and cur_sta >= withstand_cost:
		consume_stamina(withstand_cost)
		_vitals["hp"] = 1
		_log(
			"You brace yourself and withstand the %s's lethal blow, clinging to 1 HP!" % source,
			"level_up"
		)
		_emit_popup(_player_pos, "WITHSTAND!", Color(0.45, 0.95, 1.0, 1.0), "withstand")
		return {
			"ok": true,
			"damage": maxi(0, cur_hp - 1),
			"mp_absorbed": mp_absorbed,
			"mana_body_triggered": false,
			"withstood": true,
			"collapsed": false,
			"hp": 1,
			"sfx": "withstand",
		}
	var dmg_res: Dictionary = apply_damage(eff_amount, source)
	dmg_res["withstood"] = false
	dmg_res["mp_absorbed"] = mp_absorbed + int(dmg_res.get("mp_absorbed", 0))
	return dmg_res


func _process_enemy_turns(turns: int) -> Dictionary:
	var collapsed: bool = false
	var night_bonus: int = 2 if (not is_in_dungeon() and is_night()) else 0
	for _step: int in range(turns):
		if _player_dazed_turns > 0:
			_player_dazed_turns -= 1
		if _player_asleep_turns > 0:
			_player_asleep_turns -= 1

		# Snapshot enemy uids so deaths/modifications stay safe
		var enemy_uids: Array[String] = []
		for e: Dictionary in _entities:
			if String(e.get("kind", "")) == "enemy":
				enemy_uids.append(String(e.get("uid", "")))

		for euid: String in enemy_uids:
			var idx: int = _find_enemy_index(euid)
			if idx < 0:
				continue
			var enemy: Dictionary = _entities[idx]
			if int(enemy.get("status_dazed", 0)) > 0:
				enemy["status_dazed"] = int(enemy["status_dazed"]) - 1
			if int(enemy.get("status_asleep", 0)) > 0:
				enemy["status_asleep"] = int(enemy["status_asleep"]) - 1
				continue
			if int(enemy.get("heavy_cooldown_left", 0)) > 0:
				enemy["heavy_cooldown_left"] = int(enemy["heavy_cooldown_left"]) - 1
			if enemy.has("ability_cooldowns") and enemy["ability_cooldowns"] is Dictionary:
				var acd: Dictionary = enemy["ability_cooldowns"] as Dictionary
				for ab_key: Variant in acd.keys():
					var rem_cd: int = int(acd[ab_key])
					if rem_cd > 0:
						acd[ab_key] = rem_cd - 1
			if bool(enemy.get("is_boss", false)):
				_check_boss_phase_transitions(enemy)

			var walk_fn: Callable = func(p: Vector2i) -> bool:
				return _is_tile_walkable_for_actor(p, euid)
			var los_fn: Callable = func(a: Vector2i, b: Vector2i) -> bool:
				return has_line_of_sight(a, b)
			var tile_passable_fn: Callable = func(p: Vector2i) -> bool:
				if not is_in_bounds(p):
					return false
				var tid: String = String((_tiles[p.y][p.x] as Dictionary).get("tile_id", ""))
				return _registry.is_tile_walkable(tid)
			var party_targets: Array[Dictionary] = _build_enemy_targets()
			var act: Dictionary = EnemyAIScript.decide_action_against_party(enemy, party_targets, walk_fn, night_bonus, _rng, los_fn, tile_passable_fn)
			var act_type: String = String(act.get("action", "idle"))
			if act_type == "resolve_telegraph":
				var tele_res: Dictionary = _resolve_boss_telegraph(enemy)
				if bool(tele_res.get("collapsed", false)):
					collapsed = true
					break
				if bool(tele_res.get("run_over", false)) or _is_run_over:
					break
			elif act_type == "telegraph":
				_prime_boss_telegraph(enemy, act)
			elif act_type == "idle" and bool(enemy.get("is_raider", false)) and not is_in_dungeon():
				var epos_cur: Vector2i = enemy.get("pos", Vector2i.ZERO) as Vector2i
				var march_pos: Vector2i = _step_toward_target(epos_cur, _camp_mat_pos, walk_fn)
				if march_pos != epos_cur:
					enemy["pos"] = march_pos
			elif act_type == "move":
				var next_pos: Vector2i = act.get("target_pos", enemy["pos"])
				enemy["pos"] = next_pos
			elif act_type == "attack":
				var hit_res: Dictionary = _resolve_enemy_attack(enemy, act)
				if bool(hit_res.get("collapsed", false)):
					collapsed = true
					break
				if bool(hit_res.get("run_over", false)) or _is_run_over:
					break
		if collapsed or _is_run_over:
			break
	return {"collapsed": collapsed, "run_over": _is_run_over}


func _handle_companion_damage_aftermath(
	companion_id: String,
	dmg_res: Dictionary,
	popup_pos: Vector2i,
	from_absorb: bool = false
) -> void:
	var cid: String = companion_id if not companion_id.is_empty() else String(dmg_res.get("companion_id", ""))
	if bool(dmg_res.get("auto_dismounted", false)):
		var drop_pos: Vector2i = _find_nearest_walkable_tile(_player_pos, true)
		var cref: Dictionary = _party.get_companion_ref(cid)
		if not cref.is_empty():
			cref["pos"] = drop_pos
		_sync_carry_capacity()
		_log("%s is Downed and you are thrown from the saddle!" % String(dmg_res.get("name", "Your mount")), "warning")
		_emit_popup(_player_pos, "DISMOUNTED!", Color(1.0, 0.72, 0.3, 1.0), "warning")
	elif bool(dmg_res.get("auto_unhosted", false)):
		var drop_pos: Vector2i = _find_nearest_walkable_tile(_player_pos, true)
		var cref: Dictionary = _party.get_companion_ref(cid)
		if not cref.is_empty():
			cref["pos"] = drop_pos
		_sync_carry_capacity()
		_log("%s slips from your shoulder and is Downed!" % String(dmg_res.get("name", "Companion")), "warning")
		_emit_popup(_player_pos, "UNHOSTED!", Color(1.0, 0.56, 0.36, 1.0), "warning")
	elif bool(dmg_res.get("became_downed", false)):
		if from_absorb:
			_log("%s is Downed after absorbing the blow!" % String(dmg_res.get("name", "Companion")), "warning")
		else:
			_log("%s is Downed! Rest at camp or feed them to revive." % String(dmg_res.get("name", "Companion")), "warning")
		_emit_popup(popup_pos, "DOWNED!", Color(1.0, 0.42, 0.42, 1.0), "warning")
	_sync_party_entities_on_map()


func _resolve_enemy_attack(enemy: Dictionary, act: Dictionary) -> Dictionary:
	var epos: Vector2i = enemy.get("pos", Vector2i.ZERO)
	var is_heavy: bool = bool(act.get("heavy", false))
	if is_heavy:
		enemy["heavy_cooldown_left"] = int(enemy.get("heavy_attack_cooldown", 3))

	var pdef: Dictionary = get_player_defense_stats()

	var auto_mit: float = 0.0
	if _auto_combat_enabled:
		match _auto_combat_style:
			"defensive":
				auto_mit = 0.20
			"aggressive":
				auto_mit = 0.05
			_:
				auto_mit = 0.12

	var attacker: Dictionary = {
		"name": String(enemy.get("display_name", "Enemy")),
		"is_heavy": is_heavy,
		"to_hit": int(enemy.get("to_hit", 12)),
		"dice_count": int(enemy.get("dice_count", 1)),
		"dice_sides": int(enemy.get("dice_sides", 6)),
		"dice_bonus": int(enemy.get("dice_bonus", 0)),
		"damage_bonus": 0,
		"heavy_mult": 1.35 if is_heavy else 1.0,
		"pen": int(enemy.get("pen", 0)),
		"perception": int(enemy.get("perception", 5)),
		"elevation": get_elevation_at(epos),
	}
	var target_kind: String = String(act.get("target_kind", "player"))
	var target_id: String = String(act.get("target_id", "player"))
	var defender: Dictionary = {}
	var use_hooks: Dictionary = {}
	if target_kind == "companion" and _party.is_active(target_id):
		var ccomp: Dictionary = _party.get_companion(target_id)
		var cpos: Vector2i = ccomp.get("pos", _player_pos)
		defender = _party.build_combatant_dict(target_id, get_elevation_at(cpos))
	else:
		defender = {
			"name": "Player",
			"dv": int(pdef.get("dv", 6)),
			"pv": int(pdef.get("pv", 0)),
			"elevation": get_elevation_at(_player_pos),
			"dazed": _player_dazed_turns > 0,
			"asleep": _player_asleep_turns > 0,
			"auto_combat_mitigation": auto_mit,
		}
		use_hooks = _get_effective_combat_hooks()

	var res: Dictionary = CombatSystemScript.resolve_attack(attacker, defender, _rng, use_hooks)
	var hit_comp_id: String = String(res.get("defender_companion_id", ""))
	var hook_reason: String = String(res.get("hook_reason", ""))

	if not hit_comp_id.is_empty():
		var hcomp: Dictionary = _party.get_companion(hit_comp_id)
		var hpos: Vector2i = _player_pos if _party.is_companion_mounted(hit_comp_id) else (hcomp.get("pos", _player_pos) as Vector2i)
		if hook_reason == "mount_intercept":
			_log("%s takes the brunt of the attack for you!" % String(hcomp.get("name", "Your mount")), "combat")
		elif hook_reason == "ally_shield":
			_log("%s leaps in front of you with Loyal Shield!" % String(hcomp.get("name", "Your companion")), "combat")
		if not bool(res["hit"]):
			_log(String(res["formula_text"]), "combat")
			_emit_popup(hpos, "DODGE", Color(0.65, 0.92, 1.0, 1.0), "dodge")
			return {"collapsed": false}
		var cdmg: int = int(res["final_damage"])
		var cis_crit: bool = bool(res["is_crit"])
		_log(String(res["formula_text"]), "crit" if cis_crit else "combat")
		_emit_popup(hpos, ("CRIT! -%d" if cis_crit else "-%d") % cdmg, Color(1.0, 0.52, 0.32, 1.0), "crit" if cis_crit else "hit")
		var c_res: Dictionary = _party.apply_damage(hit_comp_id, cdmg)
		_handle_companion_damage_aftermath(hit_comp_id, c_res, hpos)
		return {"collapsed": false}

	if not bool(res["hit"]):
		_log(String(res["formula_text"]), "combat")
		_emit_popup(_player_pos, "DODGE", Color(0.65, 0.92, 1.0, 1.0), "dodge")
		gain_skill_xp("evasion", 12.0, "Evaded Attack")
		return {"collapsed": false}

	var dmg: int = int(res["final_damage"])
	var is_crit: bool = bool(res["is_crit"])
	_log(String(res["formula_text"]), "crit" if is_crit else "combat")
	_emit_popup(_player_pos, ("CRIT! -%d" if is_crit else "-%d") % dmg, Color(1.0, 0.35, 0.35, 1.0), "crit" if is_crit else "hit")
	gain_skill_xp("evasion", 6.0, "Defense")

	var absorbed_amt: int = int(res.get("absorbed_by_hook", 0))
	var absorber_id: String = String(res.get("absorber_id", ""))
	if absorbed_amt > 0 and not absorber_id.is_empty() and _party.is_active(absorber_id):
		var abs_res: Dictionary = _party.apply_damage(absorber_id, absorbed_amt)
		var abs_comp: Dictionary = _party.get_companion(absorber_id)
		var abs_pos: Vector2i = abs_comp.get("pos", _player_pos)
		_log("%s cushions %d damage for you." % [String(res.get("absorber_name", "Companion")), absorbed_amt], "combat")
		_emit_popup(abs_pos, "ABSORB -%d" % absorbed_amt, Color(0.55, 0.85, 1.0, 1.0), "info")
		_handle_companion_damage_aftermath(absorber_id, abs_res, abs_pos, true)

	# Thief steal attempt
	if bool(act.get("attempt_steal", false)) and _rng.randf() < float(enemy.get("steal_chance", 0.0)):
		var stolen_name: String = _attempt_thief_steal()
		if not stolen_name.is_empty():
			enemy["has_stolen"] = true
			_log("The %s pilfers a %s and prepares to flee!" % [String(enemy["display_name"]), stolen_name], "warning")
			_emit_popup(epos, "STOLE!", Color(1.0, 0.72, 0.3, 1.0), "warning")

	# Warrior Daze pressure
	var daze_ch: float = float(act.get("daze_chance", 0.0))
	if daze_ch > 0.0 and _rng.randf() < daze_ch:
		_player_dazed_turns = 2
		_log("The %s's heavy blow leaves you dazed!" % String(enemy["display_name"]), "warning")
		_emit_popup(_player_pos, "DAZED!", Color(1.0, 0.85, 0.3, 1.0), "warning")

	var dmg_res: Dictionary = apply_combat_damage_to_player(dmg, String(enemy.get("display_name", "Enemy")))
	return {"collapsed": bool(dmg_res.get("collapsed", false)), "run_over": bool(dmg_res.get("run_over", false))}


func _attempt_thief_steal() -> String:
	for it: Dictionary in _inventory.get_items():
		if bool(it.get("stackable", false)) and int(it.get("count", 0)) > 0:
			var uid: String = String(it.get("uid", ""))
			var rem: Dictionary = _inventory.remove_item(uid, 1)
			if bool(rem.get("ok", false)):
				_sync_carry_weight()
				return String(it.get("display_name", "item"))
	return ""


func _roll_enemy_loot(enemy: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var table: Array = enemy.get("loot_table", [])
	for entry: Variant in table:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		if _rng.randf() <= float(d.get("chance", 0.5)):
			var kind: String = String(d.get("kind", "item"))
			var cnt: int = int(d.get("count", 1))
			if kind == "ingredient":
				var ing: Dictionary = create_ingredient(String(d.get("ingredient_id", "meat")), cnt)
				if not ing.is_empty():
					out.append(ing)
			else:
				var it: Dictionary = create_item(
					String(d.get("base_type_id", "ore")),
					String(d.get("material_id", "iron")),
					String(d.get("quality_id", "normal")),
					cnt
				)
				if not it.is_empty():
					out.append(it)
	return out


func _find_enemy_index(enemy_uid: String) -> int:
	for i: int in range(_entities.size()):
		if String(_entities[i].get("uid", "")) == enemy_uid:
			return i
	return -1


func _is_tile_walkable_for_actor(pos: Vector2i, ignore_uid: String) -> bool:
	if not is_in_bounds(pos):
		return false
	if pos == _player_pos:
		return false
	var tid: String = String((_tiles[pos.y][pos.x] as Dictionary).get("tile_id", ""))
	if not _registry.is_tile_walkable(tid):
		return false
	for e: Dictionary in _entities:
		if String(e.get("uid", "")) == ignore_uid:
			continue
		if bool(e.get("blocking", false)) and e.get("pos", Vector2i(-1, -1)) == pos:
			return false
	return true


# ==============================================================================
# Single-Slot JSON Save/Load Persistence (v0.9.0)
# ==============================================================================

static func has_save_file(path: String = DEFAULT_SAVE_PATH) -> bool:
	return SaveSystemScript.has_save_file(path)


static func delete_save_file(path: String = DEFAULT_SAVE_PATH) -> bool:
	return SaveSystemScript.delete_save_file(path)


static func delete_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return SaveSystemScript.delete_save(path)


static func peek_save_metadata(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	return SaveSystemScript.peek_save_metadata(path)


static func load_session_from_file(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var session: Object = new()
	var res: Dictionary = session.load_from_file(path)
	if not bool(res.get("ok", false)):
		return res
	res["session"] = session
	return res


func to_save_dict() -> Dictionary:
	_sync_carry_capacity()
	_sync_carry_weight()
	_sync_mp_capacity()
	_vitals["hunger"] = int(ceil(_hunger_exact))

	# Keep active map synced inside _maps (preserving metadata) before serializing all maps
	_sync_active_map_entry()

	var serialized_maps: Dictionary = {}
	for map_id: String in _maps.keys():
		serialized_maps[map_id] = SaveSystemScript.serialize_map(_maps[map_id] as Dictionary)

	return {
		"save_version": SaveSystemScript.SAVE_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"summary": {
			"world_seed": _world_seed,
			"day": _day,
			"turn_in_day": _turn_in_day,
			"turns_per_day": TURNS_PER_DAY,
			"active_map_id": _active_map_id,
			"character_name": _character_name,
			"race_id": _race_id,
			"class_id": _class_id,
			"run_mode": _run_mode,
		},
		"world": {
			"world_seed": _world_seed,
			"rng_state": str(_rng.state),
			"active_map_id": _active_map_id,
			"camp_mat_pos": SaveSystemScript.vec2i_to_array(_camp_mat_pos),
			"dungeon_entrance_pos": SaveSystemScript.vec2i_to_array(_dungeon_entrance_pos),
			"dungeon_stairs_up_pos": SaveSystemScript.vec2i_to_array(_dungeon_stairs_up_pos),
			"dungeon_chest_pos": SaveSystemScript.vec2i_to_array(_dungeon_chest_pos),
			"next_item_uid": _item_factory.get_next_uid_counter(),
			"test_enemy_counter": _test_enemy_counter,
			"boss_summon_counter": _boss_summon_counter,
		},
		"time": {
			"day": _day,
			"turn_in_day": _turn_in_day,
			"total_turns": _total_turns,
		},
		"player": {
			"pos": SaveSystemScript.vec2i_to_array(_player_pos),
			"vitals": _vitals.duplicate(true),
			"hunger_exact": _hunger_exact,
			"collapse_count": _collapse_count,
			"goat_last_milked_day": _goat_last_milked_day,
			"chicken_last_egg_day": _chicken_last_egg_day,
			"last_night_spawn_day": _last_night_spawn_day,
			"dazed_turns": _player_dazed_turns,
			"asleep_turns": _player_asleep_turns,
			"character_name": _character_name,
			"race_id": _race_id,
			"class_id": _class_id,
			"run_mode": _run_mode,
			"active_feats": _active_feats.duplicate(),
			"known_spells": _known_spells.duplicate(),
			"hotbar_pinned_spells": _serialize_hotbar_pinned_spells(),
			"max_mp_build_bonus": _max_mp_build_bonus,
			"carry_weight_race_bonus": _carry_weight_race_bonus,
			"mp_regen_accum": _mp_regen_accum,
			"enemies_slain": _enemies_slain,
			"gold": _gold,
			"last_damage_source": _last_damage_source,
			"cause_of_death": _cause_of_death,
			"is_run_over": _is_run_over,
		},
		"combat": {
			"auto_combat_enabled": _auto_combat_enabled,
			"auto_combat_style": _auto_combat_style,
			"auto_combat_target_uid": _auto_combat_target_uid,
		},
		"progression": _progression.to_dict(),
		"inventory": _inventory.to_dict(),
		"farming": _farming.to_dict(),
		"building": _building.to_dict(),
		"party": _party.to_dict(),
		"merchant": _merchant.to_dict(),
		"dungeon_progress": _serialize_dungeon_progress(),
		"maps": serialized_maps,
		"action_log": SaveSystemScript.serialize_action_log(_action_log),
	}


func from_save_dict(data: Dictionary) -> Dictionary:
	if not _registry.is_loaded():
		_registry.load_all()
	if not data.has("world") or not data.has("player") or not data.has("maps"):
		return {"ok": false, "reason": "invalid_schema", "sfx": "bump"}

	var world_data: Dictionary = data["world"] as Dictionary
	var time_data: Dictionary = data.get("time", {}) as Dictionary
	var player_data: Dictionary = data["player"] as Dictionary
	var combat_data: Dictionary = data.get("combat", {}) as Dictionary
	var raw_maps: Dictionary = data["maps"] as Dictionary

	if not raw_maps.has("overworld"):
		return {"ok": false, "reason": "missing_maps", "sfx": "bump"}

	_world_seed = int(world_data.get("world_seed", 1))
	_rng.seed = _world_seed
	var rng_state_str: String = String(world_data.get("rng_state", ""))
	if not rng_state_str.is_empty() and rng_state_str.is_valid_int():
		_rng.state = rng_state_str.to_int()

	_camp_mat_pos = SaveSystemScript.array_to_vec2i(world_data.get("camp_mat_pos", [0, 0]))
	_dungeon_entrance_pos = SaveSystemScript.array_to_vec2i(world_data.get("dungeon_entrance_pos", [0, 0]))
	_dungeon_stairs_up_pos = SaveSystemScript.array_to_vec2i(world_data.get("dungeon_stairs_up_pos", [0, 0]))
	_dungeon_chest_pos = SaveSystemScript.array_to_vec2i(world_data.get("dungeon_chest_pos", [0, 0]))
	_item_factory.reset_uid_counter(int(world_data.get("next_item_uid", 1)))
	_test_enemy_counter = maxi(1, int(world_data.get("test_enemy_counter", 1)))
	_boss_summon_counter = maxi(1, int(world_data.get("boss_summon_counter", 1)))

	_maps.clear()
	for map_id: Variant in raw_maps.keys():
		var mid: String = String(map_id)
		_maps[mid] = SaveSystemScript.deserialize_map(raw_maps[map_id] as Dictionary)
	_deserialize_dungeon_progress(data.get("dungeon_progress", {}))

	_active_map_id = String(world_data.get("active_map_id", "overworld"))
	_migrate_legacy_dungeon_map_if_needed()
	if not _maps.has(_active_map_id):
		_active_map_id = "overworld"
	var active_map: Dictionary = _maps[_active_map_id] as Dictionary
	_map_width = int(active_map["width"])
	_map_height = int(active_map["height"])
	_tiles = active_map["tiles"]
	_entities = active_map["entities"]
	_active_telegraphs = []
	var loaded_teles: Variant = active_map.get("telegraphs", [])
	if loaded_teles is Array:
		for t_var: Variant in (loaded_teles as Array):
			if t_var is Dictionary:
				_active_telegraphs.append((t_var as Dictionary).duplicate(true))
	if bool(active_map.get("is_dungeon", false)):
		var loaded_up: Vector2i = active_map.get("stairs_up_pos", Vector2i(-1, -1)) as Vector2i
		if loaded_up.x >= 0:
			_dungeon_stairs_up_pos = loaded_up
		var loaded_chest: Vector2i = active_map.get("chest_pos", Vector2i(-1, -1)) as Vector2i
		if loaded_chest.x >= 0:
			_dungeon_chest_pos = loaded_chest

	_day = maxi(1, int(time_data.get("day", 1)))
	_turn_in_day = maxi(0, int(time_data.get("turn_in_day", 0)))
	_total_turns = maxi(0, int(time_data.get("total_turns", 0)))

	_player_pos = SaveSystemScript.array_to_vec2i(player_data.get("pos", [0, 0]))
	_hunger_exact = float(player_data.get("hunger_exact", 100.0))
	_collapse_count = maxi(0, int(player_data.get("collapse_count", 0)))
	_goat_last_milked_day = int(player_data.get("goat_last_milked_day", 0))
	_chicken_last_egg_day = int(player_data.get("chicken_last_egg_day", 0))
	_last_night_spawn_day = int(player_data.get("last_night_spawn_day", 0))
	_player_dazed_turns = maxi(0, int(player_data.get("dazed_turns", 0)))
	_player_asleep_turns = maxi(0, int(player_data.get("asleep_turns", 0)))

	var raw_char_name: String = String(player_data.get("character_name", DEFAULT_CHARACTER_NAME)).strip_edges()
	_character_name = raw_char_name if not raw_char_name.is_empty() else DEFAULT_CHARACTER_NAME
	var saved_race: String = String(player_data.get("race_id", DEFAULT_RACE_ID)).strip_edges().to_lower()
	_race_id = saved_race if not _registry.get_race(saved_race).is_empty() else DEFAULT_RACE_ID
	var saved_class: String = String(player_data.get("class_id", DEFAULT_CLASS_ID)).strip_edges().to_lower()
	_class_id = saved_class if not _registry.get_class_def(saved_class).is_empty() else DEFAULT_CLASS_ID
	var saved_mode: String = String(player_data.get("run_mode", DEFAULT_RUN_MODE)).strip_edges().to_lower()
	_run_mode = saved_mode if saved_mode in RUN_MODES else DEFAULT_RUN_MODE

	_active_feats.clear()
	var raw_feats: Variant = player_data.get("active_feats", null)
	if raw_feats is Array and not (raw_feats as Array).is_empty():
		for fvar: Variant in (raw_feats as Array):
			var fid: String = String(fvar).strip_edges()
			if not fid.is_empty() and not _active_feats.has(fid):
				_active_feats.append(fid)
	else:
		_active_feats = _collect_feats_for_build(_race_id, _class_id)

	_known_spells.clear()
	var raw_spells: Variant = player_data.get("known_spells", null)
	if raw_spells is Array:
		for svar: Variant in (raw_spells as Array):
			var sid: String = String(svar).strip_edges()
			if not sid.is_empty() and not _registry.get_spell(sid).is_empty() and not _known_spells.has(sid):
				_known_spells.append(sid)

	_hotbar_pinned_spells.clear()
	var raw_pins: Variant = player_data.get("hotbar_pinned_spells", null)
	if raw_pins is Dictionary:
		for k_var: Variant in (raw_pins as Dictionary).keys():
			var k_str: String = String(k_var).strip_edges()
			if not k_str.is_valid_int():
				continue
			var slot_i: int = k_str.to_int()
			var pin_sid: String = String((raw_pins as Dictionary)[k_var]).strip_edges()
			if slot_i >= 0 and slot_i < HOTBAR_SLOT_COUNT and _known_spells.has(pin_sid):
				_hotbar_pinned_spells[slot_i] = pin_sid

	_max_mp_build_bonus = int(player_data.get("max_mp_build_bonus", 0))
	_carry_weight_race_bonus = float(player_data.get("carry_weight_race_bonus", 0.0))
	_mp_regen_accum = maxf(0.0, float(player_data.get("mp_regen_accum", 0.0)))
	_enemies_slain = maxi(0, int(player_data.get("enemies_slain", 0)))
	_gold = maxi(0, int(player_data.get("gold", 0)))
	_last_damage_source = String(player_data.get("last_damage_source", ""))
	_cause_of_death = String(player_data.get("cause_of_death", ""))
	_is_run_over = bool(player_data.get("is_run_over", false))
	_build_applied = true

	_progression.initialize_from_registry(_registry)
	var prog_data: Variant = data.get("progression", {})
	if prog_data is Dictionary and not (prog_data as Dictionary).is_empty():
		_progression.from_dict(prog_data as Dictionary)

	var inv_data: Variant = data.get("inventory", {})
	if inv_data is Dictionary:
		_inventory.from_dict(inv_data as Dictionary)
	else:
		_inventory.clear()

	var farm_data: Variant = data.get("farming", {})
	if farm_data is Dictionary:
		_farming.from_dict(farm_data as Dictionary)
	else:
		_farming.clear()

	var build_data: Variant = data.get("building", {})
	if build_data is Dictionary:
		_building.from_dict(build_data as Dictionary)
	else:
		_building.clear()

	var party_data: Variant = data.get("party", {})
	if party_data is Dictionary:
		_party.from_dict(party_data as Dictionary, _inventory)
	else:
		_party.clear()
	_sync_party_entities_on_map()

	var merchant_data: Variant = data.get("merchant", null)
	if merchant_data is Dictionary and not (merchant_data as Dictionary).is_empty():
		_merchant.from_dict(merchant_data as Dictionary, _inventory)
		_sync_merchant_presence(false)
	else:
		_merchant.clear()
		_sync_merchant_presence(false)
	_recompute_visibility()

	var raw_vitals: Dictionary = player_data.get("vitals", {}) as Dictionary
	var base_str: int = _progression.get_attribute_level("strength")
	var base_mag: int = _progression.get_attribute_level("magic")
	var arcane_mp_bonus: int = ARCANE_FLOW_MAX_MP_BONUS if has_feat("arcane_flow") else 0
	var default_max_mp: int = maxi(10, 20 + base_mag * 10 + _max_mp_build_bonus + arcane_mp_bonus)
	var restored_max_mp: int = maxi(10, int(raw_vitals.get("max_mp", default_max_mp)))
	var restored_mp: int = clampi(int(raw_vitals.get("mp", restored_max_mp)), 0, restored_max_mp)
	_vitals = {
		"hp": int(raw_vitals.get("hp", 100)),
		"max_hp": int(raw_vitals.get("max_hp", 100)),
		"mp": restored_mp,
		"max_mp": restored_max_mp,
		"stamina": int(raw_vitals.get("stamina", 100)),
		"max_stamina": int(raw_vitals.get("max_stamina", 100)),
		"hunger": int(ceil(_hunger_exact)),
		"max_hunger": int(raw_vitals.get("max_hunger", 100)),
		"carry_weight": _inventory.get_total_weight(),
		"max_carry_weight": maxf(5.0, float(15 + base_str * 2) + _carry_weight_race_bonus),
	}
	_sync_carry_capacity()

	_auto_combat_enabled = bool(combat_data.get("auto_combat_enabled", false))
	var saved_style: String = String(combat_data.get("auto_combat_style", "balanced"))
	_auto_combat_style = saved_style if saved_style in AUTO_COMBAT_STYLES else "balanced"
	_auto_combat_target_uid = String(combat_data.get("auto_combat_target_uid", ""))

	_action_log = SaveSystemScript.deserialize_action_log(data.get("action_log", []))
	_floating_popups.clear()

	return {
		"ok": true,
		"action": "load",
		"world_seed": _world_seed,
		"day": _day,
		"turn_in_day": _turn_in_day,
		"active_map_id": _active_map_id,
		"sfx": "save",
	}


func _migrate_legacy_dungeon_map_if_needed() -> void:
	if _maps.has("overworld") and _maps["overworld"] is Dictionary:
		(_maps["overworld"] as Dictionary)["is_dungeon"] = false

	if not _maps.has("dungeon"):
		return

	var legacy: Dictionary = (_maps["dungeon"] as Dictionary).duplicate(false)
	_maps.erase("dungeon")

	var dungeon_id: String = "underground_cavern"
	var d1_id: String = dungeon_floor_map_id(dungeon_id, 1)
	if not _maps.has(d1_id):
		var ddef: Dictionary = _registry.get_dungeon(dungeon_id)
		var fdef: Dictionary = _registry.get_dungeon_floor(dungeon_id, 1)
		legacy["is_dungeon"] = true
		legacy["dungeon_id"] = dungeon_id
		legacy["dungeon_name"] = String(ddef.get("display_name", "Underground Cavern"))
		legacy["depth"] = 1
		legacy["floor_name"] = String(fdef.get("name", "Shallow Cavern"))
		var raw_tint: Variant = fdef.get("ambient_tint", [0.82, 0.84, 0.94, 1.0])
		if raw_tint is Array and (raw_tint as Array).size() >= 4:
			legacy["ambient_tint"] = (raw_tint as Array).duplicate(true)

		var ltiles: Array = legacy.get("tiles", []) as Array
		var lw: int = int(legacy.get("width", 0))
		var lh: int = int(legacy.get("height", 0))
		var found_up: Vector2i = legacy.get("stairs_up_pos", Vector2i(-1, -1)) as Vector2i
		var found_down: Vector2i = legacy.get("stairs_down_pos", Vector2i(-1, -1)) as Vector2i
		var found_chest: Vector2i = legacy.get("chest_pos", Vector2i(-1, -1)) as Vector2i

		for y: int in range(lh):
			if y >= ltiles.size():
				break
			var row: Array = ltiles[y] as Array
			for x: int in range(lw):
				if x >= row.size():
					break
				var tid: String = String((row[x] as Dictionary).get("tile_id", ""))
				if tid == "dungeon_stairs_up" and found_up.x < 0:
					found_up = Vector2i(x, y)
				elif tid == "dungeon_stairs_down" and found_down.x < 0:
					found_down = Vector2i(x, y)
				elif (tid == "treasure_chest" or tid == "treasure_chest_open") and found_chest.x < 0:
					found_chest = Vector2i(x, y)

		if found_up.x < 0 and _dungeon_stairs_up_pos.x >= 0:
			found_up = _dungeon_stairs_up_pos
		if found_chest.x < 0 and _dungeon_chest_pos.x >= 0:
			found_chest = _dungeon_chest_pos

		# Place dungeon_stairs_down if absent in legacy v2.0 dungeon map
		if found_down.x < 0:
			var anchor: Vector2i = found_chest if found_chest.x >= 0 else Vector2i(lw - 3, lh - 3)
			var candidates: Array[Vector2i] = [
				anchor + Vector2i(1, 0),
				anchor + Vector2i(0, 1),
				anchor + Vector2i(-1, 0),
				anchor + Vector2i(0, -1),
				anchor + Vector2i(1, 1),
				anchor + Vector2i(-1, -1),
			]
			for c: Vector2i in candidates:
				if c.x >= 1 and c.x < lw - 1 and c.y >= 1 and c.y < lh - 1 and c != found_up and c != found_chest:
					var ctid: String = String((ltiles[c.y][c.x] as Dictionary).get("tile_id", ""))
					if ctid == "cavern_floor" or ctid == "cavern_ledge":
						found_down = c
						break
			if found_down.x < 0:
				# Fallback: farthest walkable cavern tile from stairs_up
				var best_dist: int = -1
				for y: int in range(1, lh - 1):
					for x: int in range(1, lw - 1):
						var p: Vector2i = Vector2i(x, y)
						if p == found_up or p == found_chest:
							continue
						var ptid: String = String((ltiles[y][x] as Dictionary).get("tile_id", ""))
						if ptid == "cavern_floor" or ptid == "cavern_ledge":
							var d: int = absi(p.x - found_up.x) + absi(p.y - found_up.y)
							if d > best_dist:
								best_dist = d
								found_down = p
			if found_down.x >= 0:
				var dtile: Dictionary = ltiles[found_down.y][found_down.x] as Dictionary
				dtile["tile_id"] = "dungeon_stairs_down"
				dtile["elevation"] = 0

		legacy["stairs_up_pos"] = found_up
		legacy["stairs_down_pos"] = found_down
		legacy["chest_pos"] = found_chest
		if not legacy.has("return_portal_pos"):
			legacy["return_portal_pos"] = Vector2i(-1, -1)
		_maps[d1_id] = legacy

	if _active_map_id == "dungeon":
		_active_map_id = d1_id


func save_to_file(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "run_over": true, "sfx": "bump"}
	_log("Game saved on Day %d." % _day, "system")
	var payload: Dictionary = to_save_dict()
	var write_res: Dictionary = SaveSystemScript.write_json_file(payload, path)
	if not bool(write_res.get("ok", false)):
		_log("Failed to save game: %s." % String(write_res.get("reason", "error")), "warning")
		write_res["sfx"] = "bump"
		return write_res
	_emit_popup(_player_pos, "SAVED!", Color(0.55, 0.96, 0.72, 1.0), "system")
	write_res["action"] = "save"
	write_res["day"] = _day
	write_res["turn_in_day"] = _turn_in_day
	write_res["sfx"] = "save"
	return write_res


func load_from_file(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var read_res: Dictionary = SaveSystemScript.read_json_file(path)
	if not bool(read_res.get("ok", false)):
		read_res["sfx"] = "bump"
		return read_res
	var restore_res: Dictionary = from_save_dict(read_res["data"] as Dictionary)
	if not bool(restore_res.get("ok", false)):
		return restore_res
	_emit_popup(_player_pos, "LOADED!", Color(0.62, 0.88, 1.0, 1.0), "system")
	restore_res["path"] = path
	return restore_res



# ==============================================================================
# Party, Companions & Mounts (Bond Slots & Party Combat)
# ==============================================================================

func get_party_state() -> Dictionary:
	var all_defs: Dictionary = _registry.get_companions()
	var available: Array[Dictionary] = []
	for cid_var: Variant in all_defs.keys():
		var cid: String = String(cid_var)
		if not _party.has_companion(cid):
			available.append((all_defs[cid] as Dictionary).duplicate(true))
	return {
		"max_active_party": _party.get_max_active_party(),
		"active": _party.get_active_companions(),
		"benched": _party.get_benched_companions(),
		"available": available,
		"mounted_id": _party.get_mounted_companion_id(),
		"mounted_companion": _party.get_mounted_companion(),
		"is_mounted": _party.is_mounted(),
		"hosted_id": _party.get_hosted_companion_id(),
		"hosted_companion": _party.get_hosted_companion(),
		"is_hosted": _party.is_hosted(),
		"host_bonuses": _party.get_host_bonuses(),
		"bond_slots": _party.get_bond_slots(),
		"carry_weight_bonus": _party.get_carry_weight_bonus(),
	}


func get_active_companions() -> Array[Dictionary]:
	return _party.get_active_companions()


func get_companion_state(companion_id: String) -> Dictionary:
	return _party.get_companion(companion_id)


func is_mounted() -> bool:
	return _party.is_mounted()


func get_mounted_companion() -> Dictionary:
	return _party.get_mounted_companion()


func recruit_companion(companion_id: String) -> Dictionary:
	var def: Dictionary = _registry.get_companion(companion_id)
	if def.is_empty():
		return {"ok": false, "reason": "unknown_companion", "turns_spent": 0, "sfx": "bump"}
	if _party.has_companion(companion_id):
		return {"ok": false, "reason": "already_recruited", "turns_spent": 0, "sfx": "bump"}

	var spawn_pos: Vector2i = _find_homestead_npc_pos(companion_id)
	if spawn_pos.x < 0:
		spawn_pos = _find_nearest_walkable_tile(_player_pos, true)

	var res: Dictionary = _party.recruit(def, spawn_pos, true)
	if not bool(res.get("ok", false)):
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res

	var comp: Dictionary = res["companion"] as Dictionary
	var cname: String = String(comp.get("name", companion_id))
	if bool(res.get("activated", false)):
		_remove_static_homestead_npc(companion_id)
		var place_pos: Vector2i = _find_nearest_walkable_tile(_player_pos, true)
		var cref: Dictionary = _party.get_companion_ref(companion_id)
		if not cref.is_empty():
			cref["pos"] = place_pos
		_sync_party_entities_on_map()
		_log("%s joins your Party!" % cname, "level_up")
		_emit_popup(place_pos, "+PARTY", Color(0.55, 0.96, 0.72, 1.0), "level_up")
	else:
		_log("%s is recruited and waits at your homestead bench (Party full)." % cname, "interact")

	res["action"] = "recruit_companion"
	res["turns_spent"] = 0
	res["sfx"] = "withstand"
	return res


func activate_companion(companion_id: String) -> Dictionary:
	var place_pos: Vector2i = _find_nearest_walkable_tile(_player_pos, true)
	var res: Dictionary = _party.activate_companion(companion_id, place_pos)
	if not bool(res.get("ok", false)):
		if String(res.get("reason", "")) == "party_full":
			_log("Your Party is full (%d/%d). Bench a Companion first." % [_party.get_active_count(), _party.get_max_active_party()], "blocked")
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	_remove_static_homestead_npc(companion_id)
	_sync_party_entities_on_map()
	var comp: Dictionary = _party.get_companion(companion_id)
	_log("%s joins your active Party." % String(comp.get("name", companion_id)), "interact")
	res["action"] = "activate_companion"
	res["turns_spent"] = 0
	res["sfx"] = "ui_click"
	return res


func bench_companion(companion_id: String) -> Dictionary:
	var res: Dictionary = _party.bench_companion(companion_id)
	if not bool(res.get("ok", false)):
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	_sync_carry_capacity()
	_sync_party_entities_on_map()
	var comp: Dictionary = _party.get_companion(companion_id)
	_log("%s returns to rest at your homestead bench." % String(comp.get("name", companion_id)), "interact")
	res["action"] = "bench_companion"
	res["turns_spent"] = 0
	res["sfx"] = "ui_click"
	return res


func set_companion_stance(companion_id: String, stance: String) -> Dictionary:
	var res: Dictionary = _party.set_stance(companion_id, stance)
	if not bool(res.get("ok", false)):
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	_sync_party_entities_on_map()
	_log("%s Stance set to %s." % [String(res["name"]), String(res["stance"]).capitalize()], "system")
	res["action"] = "set_stance"
	res["turns_spent"] = 0
	res["sfx"] = "ui_click"
	return res


func cycle_companion_stance(companion_id: String) -> Dictionary:
	var res: Dictionary = _party.cycle_stance(companion_id)
	if not bool(res.get("ok", false)):
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	_sync_party_entities_on_map()
	_log("%s Stance set to %s." % [String(res["name"]), String(res["stance"]).capitalize()], "system")
	res["action"] = "cycle_stance"
	res["turns_spent"] = 0
	res["sfx"] = "ui_click"
	return res


func mount_companion(companion_id: String = "") -> Dictionary:
	var target_id: String = companion_id
	if target_id.is_empty():
		for comp: Dictionary in _party.get_active_companions():
			if bool(comp.get("mountable", false)) and not bool(comp.get("downed", false)):
				target_id = String(comp.get("id", ""))
				break
	if target_id.is_empty():
		_log("No mountable Companion is active in your Party.", "blocked")
		return {"ok": false, "reason": "no_mountable_companion", "turns_spent": 0, "sfx": "bump"}
	var res: Dictionary = _party.mount_companion(target_id, _player_pos)
	if not bool(res.get("ok", false)):
		var rsn: String = String(res.get("reason", "cannot_mount"))
		if rsn == "companion_downed":
			_log("Cannot mount a Downed Companion — heal or rest first.", "blocked")
		elif rsn == "not_mountable":
			_log("That Companion cannot be ridden as a Mount.", "blocked")
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	_sync_carry_capacity()
	_sync_party_entities_on_map()
	var mcomp: Dictionary = res["companion"] as Dictionary
	_log("You mount %s." % String(mcomp.get("name", target_id)), "interact")
	_emit_popup(_player_pos, "MOUNTED", Color(0.65, 0.92, 1.0, 1.0), "info")
	res["action"] = "mount"
	res["turns_spent"] = 0
	res["sfx"] = "party_bond"
	return res


func dismount_companion() -> Dictionary:
	if not _party.is_mounted():
		return {"ok": false, "reason": "not_mounted", "turns_spent": 0, "sfx": "bump"}
	var place_pos: Vector2i = _find_nearest_walkable_tile(_player_pos, true)
	var res: Dictionary = _party.dismount(place_pos)
	if not bool(res.get("ok", false)):
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	_sync_carry_capacity()
	_sync_party_entities_on_map()
	_log("You dismount from %s." % String(res.get("name", "your mount")), "interact")
	res["action"] = "dismount"
	res["turns_spent"] = 0
	res["sfx"] = "party_bond"
	return res


func toggle_mount() -> Dictionary:
	if _party.is_mounted():
		return dismount_companion()
	return mount_companion("")


func is_hosted() -> bool:
	return _party.is_hosted()


func get_hosted_companion_id() -> String:
	return _party.get_hosted_companion_id()


func get_hosted_companion() -> Dictionary:
	return _party.get_hosted_companion()


func get_host_bonuses() -> Dictionary:
	return _party.get_host_bonuses()


func host_companion(companion_id: String = "") -> Dictionary:
	var target_id: String = companion_id
	if target_id.is_empty():
		for comp: Dictionary in _party.get_active_companions():
			if bool(comp.get("hostable", false)) and not bool(comp.get("downed", false)) and not _party.is_companion_mounted(String(comp.get("id", ""))):
				target_id = String(comp.get("id", ""))
				break
	if target_id.is_empty():
		_log("No hostable Symbiote is active in your Party.", "blocked")
		return {"ok": false, "reason": "no_hostable_companion", "turns_spent": 0, "sfx": "bump"}
	var res: Dictionary = _party.host_companion(target_id, _player_pos)
	if not bool(res.get("ok", false)):
		var rsn: String = String(res.get("reason", "cannot_host"))
		if rsn == "companion_downed":
			_log("Cannot host a Downed Companion — heal or rest first.", "blocked")
		elif rsn == "not_hostable":
			_log("That Companion cannot perch in your Host slot.", "blocked")
		elif rsn == "already_mounted":
			_log("Dismount that Companion before attaching it to your Host slot.", "blocked")
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	_sync_party_entities_on_map()
	_recompute_visibility()
	var hcomp: Dictionary = res["companion"] as Dictionary
	_log("%s perches on your shoulder in your Host slot." % String(hcomp.get("name", target_id)), "interact")
	_emit_popup(_player_pos, "HOSTED", Color(0.82, 0.72, 1.0, 1.0), "info")
	res["action"] = "host"
	res["turns_spent"] = 0
	res["sfx"] = "party_bond"
	return res


func detach_host_companion() -> Dictionary:
	if not _party.is_hosted():
		return {"ok": false, "reason": "not_hosted", "turns_spent": 0, "sfx": "bump"}
	var place_pos: Vector2i = _find_nearest_walkable_tile(_player_pos, true)
	var res: Dictionary = _party.detach_host(place_pos)
	if not bool(res.get("ok", false)):
		res["turns_spent"] = 0
		res["sfx"] = "bump"
		return res
	_sync_party_entities_on_map()
	_recompute_visibility()
	_log("%s hops down from your Host slot." % String(res.get("name", "your Symbiote")), "interact")
	res["action"] = "detach_host"
	res["turns_spent"] = 0
	res["sfx"] = "party_bond"
	return res


func toggle_host() -> Dictionary:
	if _party.is_hosted():
		return detach_host_companion()
	return host_companion("")


func get_companion_equipment(companion_id: String) -> Dictionary:
	return _party.get_companion_equipment(companion_id)


func get_companion_equipment_slots() -> Array[String]:
	return PartyManagerScript.EQUIPMENT_SLOTS.duplicate()


func get_companion_equippable_items(slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Dictionary in _inventory.get_items():
		var check: Dictionary = PartyManagerScript.can_companion_equip_item(it)
		if bool(check.get("ok", false)) and String(check.get("slot", "")) == slot:
			out.append(it)
	return out


func get_companion_effective_stats(companion_id: String) -> Dictionary:
	return _party.get_companion_effective_stats(companion_id)


func damage_companion_for_test(companion_id: String, amount: int) -> Dictionary:
	var res: Dictionary = _party.apply_damage(companion_id, amount)
	if bool(res.get("auto_unhosted", false)) or bool(res.get("auto_dismounted", false)):
		var drop_pos: Vector2i = _find_nearest_walkable_tile(_player_pos, true)
		var cref: Dictionary = _party.get_companion_ref(companion_id)
		if not cref.is_empty():
			cref["pos"] = drop_pos
	_sync_carry_capacity()
	_sync_party_entities_on_map()
	return res


func equip_companion_item(companion_id: String, item_uid: String) -> Dictionary:
	if not _party.has_companion(companion_id):
		return {"ok": false, "reason": "not_recruited", "sfx": "bump"}
	var item: Dictionary = _inventory.get_item_by_uid(item_uid)
	if item.is_empty():
		return {"ok": false, "reason": "not_found", "sfx": "bump"}
	var check: Dictionary = PartyManagerScript.can_companion_equip_item(item)
	if not bool(check.get("ok", false)):
		if String(check.get("reason", "")) == "ranged_not_supported":
			_log("Companions can only equip melee weapons, tools, armor, and accessories.", "warning")
		check["sfx"] = "bump"
		return check
	var rem: Dictionary = _inventory.remove_item(item_uid, 1)
	if not bool(rem.get("ok", false)):
		return {"ok": false, "reason": "remove_failed", "sfx": "bump"}
	var moved_item: Dictionary = rem["removed"] as Dictionary
	var eq_res: Dictionary = _party.equip_item(companion_id, moved_item)
	if not bool(eq_res.get("ok", false)):
		_inventory.add_item(moved_item)
		eq_res["sfx"] = "bump"
		return eq_res
	var prev: Dictionary = eq_res.get("unequipped", {}) as Dictionary
	if not prev.is_empty():
		_inventory.add_item(prev)
	_sync_carry_weight()
	_sync_party_entities_on_map()
	_log("Equipped %s on %s." % [String(moved_item.get("display_name", "item")), String(eq_res.get("companion_name", companion_id))], "interact")
	eq_res["sfx"] = "equip"
	return eq_res


func unequip_companion_slot(companion_id: String, slot: String) -> Dictionary:
	var res: Dictionary = _party.unequip_slot(companion_id, slot)
	if not bool(res.get("ok", false)):
		res["sfx"] = "bump"
		return res
	var prev: Dictionary = res.get("unequipped", {}) as Dictionary
	if not prev.is_empty():
		_inventory.add_item(prev)
	_sync_carry_weight()
	_sync_party_entities_on_map()
	_log("Unequipped %s from %s." % [String(prev.get("display_name", "item")), String(res.get("companion_name", companion_id))], "interact")
	res["sfx"] = "ui_click"
	return res


func feed_companion(companion_id: String, item_uid: String = "") -> Dictionary:
	if not _party.has_companion(companion_id):
		return {"ok": false, "reason": "not_recruited", "turns_spent": 0, "sfx": "bump"}
	var target_item: Dictionary = {}
	if not item_uid.is_empty():
		var cand: Dictionary = _inventory.get_item_by_uid(item_uid)
		var ccat: String = String(cand.get("category", ""))
		var cbtype: String = String(cand.get("base_type_id", ""))
		if not cand.is_empty() and (ccat in ["food", "meal", "ingredient", "consumable"] or cbtype in ["meal", "food", "ingredient"]):
			target_item = cand
	else:
		for it: Dictionary in _inventory.get_items():
			var cat: String = String(it.get("category", ""))
			var btype: String = String(it.get("base_type_id", ""))
			if cat in ["food", "meal", "ingredient", "consumable"] or btype in ["meal", "food", "ingredient"]:
				target_item = it
				break
	if target_item.is_empty():
		_log("You have no food or ingredients to feed your Companion.", "blocked")
		return {"ok": false, "reason": "no_food", "turns_spent": 0, "sfx": "bump"}
	var uid: String = String(target_item.get("uid", ""))
	var food_name: String = String(target_item.get("display_name", "food"))
	var nutrition: int = int(target_item.get("hunger_restore", target_item.get("nutrition", 18)))
	var heal_amt: int = maxi(15, nutrition)
	var rem: Dictionary = _inventory.remove_item(uid, 1)
	if not bool(rem.get("ok", false)):
		return {"ok": false, "reason": "remove_failed", "turns_spent": 0, "sfx": "bump"}
	_sync_carry_weight()

	var heal_res: Dictionary = _party.heal_companion(companion_id, heal_amt)
	_sync_party_entities_on_map()
	var cname: String = String(heal_res.get("name", companion_id))
	var ccomp: Dictionary = _party.get_companion(companion_id)
	var cpos: Vector2i = _player_pos if _party.is_companion_mounted(companion_id) else (ccomp.get("pos", _player_pos) as Vector2i)
	if bool(heal_res.get("revived", false)):
		_log("You feed %s to %s, reviving them!" % [food_name, cname], "level_up")
		_emit_popup(cpos, "REVIVED!", Color(0.55, 0.96, 0.72, 1.0), "level_up")
	else:
		_log("You feed %s to %s, restoring vitality." % [food_name, cname], "eat")
		_emit_popup(cpos, "+%d HP" % heal_amt, Color(0.55, 0.96, 0.72, 1.0), "heal")
	heal_res["action"] = "feed_companion"
	heal_res["food_name"] = food_name
	heal_res["turns_spent"] = 0
	heal_res["sfx"] = "eat"
	return heal_res


func _find_homestead_npc_pos(npc_id: String) -> Vector2i:
	for ent: Dictionary in _entities:
		if String(ent.get("id", "")) == npc_id:
			return ent.get("pos", Vector2i(-1, -1)) as Vector2i
	if _maps.has("overworld"):
		var ow_ents: Variant = (_maps["overworld"] as Dictionary).get("entities", [])
		if ow_ents is Array:
			for ent_var: Variant in (ow_ents as Array):
				if ent_var is Dictionary and String((ent_var as Dictionary).get("id", "")) == npc_id:
					return (ent_var as Dictionary).get("pos", Vector2i(-1, -1)) as Vector2i
	return Vector2i(-1, -1)


func _remove_static_homestead_npc(npc_id: String) -> void:
	for i: int in range(_entities.size() - 1, -1, -1):
		var e: Dictionary = _entities[i]
		var kind: String = String(e.get("kind", ""))
		if String(e.get("id", "")) == npc_id and (kind == "npc_companion" or kind == "npc_animal"):
			_entities.remove_at(i)
	if _maps.has("overworld") and _active_map_id != "overworld":
		var ow_ents: Variant = (_maps["overworld"] as Dictionary).get("entities", [])
		if ow_ents is Array:
			var arr: Array = ow_ents as Array
			for i: int in range(arr.size() - 1, -1, -1):
				if arr[i] is Dictionary:
					var e: Dictionary = arr[i] as Dictionary
					var kind: String = String(e.get("kind", ""))
					if String(e.get("id", "")) == npc_id and (kind == "npc_companion" or kind == "npc_animal"):
						arr.remove_at(i)


func _strip_party_entities_from_list(entity_list: Array[Dictionary]) -> void:
	for i: int in range(entity_list.size() - 1, -1, -1):
		if String(entity_list[i].get("kind", "")) == "party_companion":
			entity_list.remove_at(i)


func _sync_party_entities_on_map() -> void:
	_strip_party_entities_from_list(_entities)
	for comp: Dictionary in _party.get_active_companions():
		var cid: String = String(comp.get("id", ""))
		if _party.is_companion_bonded(cid):
			continue
		var eff: Dictionary = _party.get_companion_effective_stats(cid)
		var cpos: Vector2i = comp.get("pos", _player_pos) as Vector2i
		if not is_in_bounds(cpos):
			cpos = _find_nearest_walkable_tile(_player_pos, true)
			var cref: Dictionary = _party.get_companion_ref(cid)
			if not cref.is_empty():
				cref["pos"] = cpos
		_entities.append({
			"id": cid,
			"uid": "party_%s" % cid,
			"companion_id": cid,
			"kind": "party_companion",
			"display_name": String(comp.get("name", cid)),
			"pos": cpos,
			"sprite": String(comp.get("sprite", "")),
			"role": String(comp.get("role", "vanguard")),
			"stance": String(comp.get("stance", "defensive")),
			"level": int(comp.get("level", 1)),
			"hp": int(comp.get("hp", 1)),
			"max_hp": int(comp.get("max_hp", 1)),
			"dv": int(eff.get("dv", comp.get("dv", 8))),
			"pv": int(eff.get("pv", comp.get("pv", 4))),
			"downed": bool(comp.get("downed", false)),
			"facing_x": int(comp.get("facing_x", 1)),
			"blocking": true,
		})


func _place_party_near_player() -> void:
	_party.sync_bonded_positions(_player_pos)
	_strip_party_entities_from_list(_entities)
	var reserved: Dictionary = {_player_pos: true}
	for cid: String in _party.get_active_ids():
		if _party.is_companion_bonded(cid):
			continue
		var spot: Vector2i = _find_nearest_walkable_tile(_player_pos, true, reserved)
		reserved[spot] = true
		var cref: Dictionary = _party.get_companion_ref(cid)
		if not cref.is_empty():
			cref["pos"] = spot
	_sync_party_entities_on_map()


func _find_nearest_walkable_tile(origin: Vector2i, avoid_player: bool = true, extra_blocked: Dictionary = {}) -> Vector2i:
	for radius: int in range(1, 5):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if absi(dx) + absi(dy) != radius:
					continue
				var cand: Vector2i = origin + Vector2i(dx, dy)
				if not is_in_bounds(cand):
					continue
				if avoid_player and cand == _player_pos:
					continue
				if extra_blocked.has(cand):
					continue
				var tid: String = String((_tiles[cand.y][cand.x] as Dictionary).get("tile_id", ""))
				if not _registry.is_tile_walkable(tid):
					continue
				if not is_in_dungeon() and _building.is_tile_blocked(cand):
					continue
				var ent: Dictionary = get_entity_at(cand)
				if not ent.is_empty() and bool(ent.get("blocking", false)):
					continue
				return cand
	return origin


func _get_effective_combat_hooks() -> Dictionary:
	var hooks: Dictionary = {
		"pre_target_selection": func(atk: Dictionary, defn: Dictionary) -> Dictionary:
			return _party.evaluate_pre_target_selection(atk, defn, _rng, func(p: Vector2i) -> int:
				return get_elevation_at(p)
			),
		"pre_hit_redirect": func(atk: Dictionary, defn: Dictionary) -> Dictionary:
			return _party.evaluate_pre_hit_redirect(atk, defn, _player_pos, _rng, func(p: Vector2i) -> int:
				return get_elevation_at(p)
			),
		"post_mitigation_absorb": func(mit_dmg: int, atk: Dictionary, defn: Dictionary) -> Dictionary:
			return _party.evaluate_post_mitigation_absorb(atk, defn, mit_dmg, _player_pos),
	}
	for stage_var: Variant in _combat_hooks.keys():
		hooks[String(stage_var)] = _combat_hooks[stage_var]
	return hooks


func _build_enemy_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = [
		{
			"id": "player",
			"kind": "player",
			"pos": _player_pos,
			"taunt": false,
		}
	]
	for comp: Dictionary in _party.get_active_companions():
		var cid: String = String(comp.get("id", ""))
		if bool(comp.get("downed", false)) or _party.is_companion_bonded(cid):
			continue
		var is_vanguard: bool = String(comp.get("role", "")) == "vanguard" and String(comp.get("stance", "defensive")) != "passive"
		targets.append({
			"id": cid,
			"kind": "companion",
			"pos": comp.get("pos", _player_pos) as Vector2i,
			"taunt": is_vanguard,
		})
	return targets


func _process_party_turns(turns: int) -> void:
	if _party.get_active_count() <= 0:
		return
	for _step: int in range(turns):
		var enemies: Array[Dictionary] = []
		for e: Dictionary in _entities:
			if String(e.get("kind", "")) == "enemy" and int(e.get("hp", 0)) > 0:
				enemies.append(e)

		for cid: String in _party.get_active_ids():
			var comp: Dictionary = _party.get_companion(cid)
			if comp.is_empty() or bool(comp.get("downed", false)):
				continue
			var bonded_self: bool = _party.is_companion_bonded(cid)
			var comp_uid: String = "party_%s" % cid
			var walk_fn: Callable = func(p: Vector2i) -> bool:
				return _is_tile_walkable_for_actor(p, comp_uid)
			var act: Dictionary = PartyManagerScript.decide_companion_action(comp, _player_pos, bonded_self, enemies, walk_fn)
			var act_type: String = String(act.get("action", "idle"))
			if act_type == "move":
				var next_pos: Vector2i = act.get("target_pos", comp.get("pos", _player_pos)) as Vector2i
				var prev_pos: Vector2i = comp.get("pos", _player_pos) as Vector2i
				var cref: Dictionary = _party.get_companion_ref(cid)
				if not cref.is_empty():
					cref["pos"] = next_pos
					if next_pos.x != prev_pos.x:
						cref["facing_x"] = 1 if next_pos.x > prev_pos.x else -1
				_sync_party_entities_on_map()
			elif act_type == "attack":
				var target_eid: String = String(act.get("target_enemy_id", ""))
				_companion_attack_enemy(cid, target_eid)
				# Refresh enemies list after a potential kill
				enemies.clear()
				for e: Dictionary in _entities:
					if String(e.get("kind", "")) == "enemy" and int(e.get("hp", 0)) > 0:
						enemies.append(e)


func _companion_attack_enemy(companion_id: String, target_enemy_id: String) -> void:
	var comp: Dictionary = _party.get_companion(companion_id)
	if comp.is_empty() or bool(comp.get("downed", false)):
		return
	var enemy_idx: int = -1
	for i: int in range(_entities.size()):
		var e: Dictionary = _entities[i]
		if String(e.get("kind", "")) == "enemy" and (String(e.get("id", "")) == target_enemy_id or String(e.get("uid", "")) == target_enemy_id):
			enemy_idx = i
			break
	if enemy_idx < 0:
		return
	var enemy: Dictionary = _entities[enemy_idx]
	var epos: Vector2i = enemy.get("pos", Vector2i.ZERO) as Vector2i
	var cpos: Vector2i = _player_pos if _party.is_companion_bonded(companion_id) else (comp.get("pos", _player_pos) as Vector2i)
	if absi(epos.x - cpos.x) + absi(epos.y - cpos.y) > 1:
		return

	var atk: Dictionary = _party.build_combatant_dict(companion_id, get_elevation_at(cpos))
	var defn: Dictionary = {
		"name": String(enemy.get("display_name", "Enemy")),
		"dv": int(enemy.get("dv", 0)),
		"pv": int(enemy.get("pv", 0)),
		"elevation": get_elevation_at(epos),
		"dazed": int(enemy.get("status_dazed", 0)) > 0,
		"asleep": int(enemy.get("status_asleep", 0)) > 0,
	}
	var res: Dictionary = CombatSystemScript.resolve_attack(atk, defn, _rng, {})
	if not bool(res["hit"]):
		_log(String(res["formula_text"]), "combat")
		_emit_popup(epos, "DODGE", Color(0.75, 0.82, 0.95, 1.0), "dodge")
		return

	var dmg: int = int(res["final_damage"])
	var is_crit: bool = bool(res["is_crit"])
	enemy["hp"] = maxi(0, int(enemy.get("hp", 1)) - dmg)
	if int(enemy.get("status_asleep", 0)) > 0:
		enemy["status_asleep"] = 0
	_log(String(res["formula_text"]), "crit" if is_crit else "combat")
	_emit_popup(epos, ("CRIT! %d" if is_crit else "%d") % dmg, Color(0.62, 0.92, 1.0, 1.0), "crit" if is_crit else "hit")

	if int(enemy["hp"]) <= 0:
		_finalize_enemy_defeat(enemy, enemy_idx, String(comp.get("name", companion_id)))
	else:
		_check_boss_phase_transitions(enemy)


func _finalize_enemy_defeat(
	enemy: Dictionary,
	enemy_idx: int,
	killer_name: String = "",
	emit_loot_popup: bool = true
) -> Dictionary:
	_enemies_slain += 1
	var enemy_uid: String = String(enemy.get("uid", ""))
	var def_name: String = String(enemy.get("display_name", "Enemy"))
	var epos: Vector2i = enemy.get("pos", _player_pos)
	var xp_reward: float = float(enemy.get("xp_reward", 20.0))
	if enemy_idx >= 0 and enemy_idx < _entities.size():
		_entities.remove_at(enemy_idx)
	if _auto_combat_target_uid == enemy_uid:
		_auto_combat_target_uid = ""
	var loot_items: Array[Dictionary] = _roll_enemy_loot(enemy)
	var loot_names: PackedStringArray = PackedStringArray()
	for lit: Dictionary in loot_items:
		add_item_to_inventory(lit)
		loot_names.append(String(lit["display_name"]))
	var enemy_def_id: String = String(enemy.get("enemy_id", enemy.get("id", "")))
	var enemy_def: Dictionary = _registry.get_enemy(enemy_def_id)
	var gold_min: int = maxi(0, int(enemy_def.get("gold_min", 0)))
	var gold_max: int = maxi(gold_min, int(enemy_def.get("gold_max", 0)))
	var gold_dropped: int = _rng.randi_range(gold_min, gold_max) if gold_max > 0 else 0
	if gold_dropped > 0:
		add_gold(gold_dropped)
		loot_names.append("%d g" % gold_dropped)
	var loot_msg: String = " Loot: %s." % ", ".join(loot_names) if not loot_names.is_empty() else ""
	if killer_name.is_empty():
		_log("Defeated %s!%s" % [def_name, loot_msg], "level_up")
	else:
		_log("%s defeated %s!%s" % [killer_name, def_name, loot_msg], "level_up")
	if emit_loot_popup and not loot_names.is_empty():
		_emit_popup(epos, "+%s" % loot_names[0], Color(0.62, 0.96, 0.62, 1.0), "loot")
	_award_party_kill_xp(xp_reward)
	if bool(enemy.get("is_boss", false)):
		_clear_telegraphs_for_source(enemy_uid)
		var active_dungeon_id: String = get_active_dungeon_id()
		if active_dungeon_id.is_empty():
			active_dungeon_id = "underground_cavern"
		if _maps.has(_active_map_id):
			(_maps[_active_map_id] as Dictionary)["boss_defeated"] = true
		var dprog: Dictionary = _get_or_init_dungeon_progress(active_dungeon_id)
		dprog["boss_defeated"] = true
		_dungeon_progress[active_dungeon_id] = dprog
		_unlock_boss_chamber_rewards()
		_log("%s has been vanquished! A gleaming Boss Reward Chest and a shimmering Return Portal awaken in the sanctum!" % def_name, "level_up")
		_emit_popup(epos, "BOSS DEFEATED!", Color(1.0, 0.88, 0.36, 1.0), "level_up")
		boss_defeated.emit({
			"boss_uid": enemy_uid,
			"boss_id": enemy_def_id,
			"display_name": def_name,
			"pos": epos,
			"map_id": _active_map_id,
			"dungeon_id": active_dungeon_id,
			"depth": get_active_dungeon_depth(),
		})
	return {
		"xp_reward": xp_reward,
		"loot_items": loot_items,
		"gold_dropped": gold_dropped,
	}


func get_gold() -> int:
	return _gold


func add_gold(amount: int) -> int:
	if amount <= 0:
		return _gold
	_gold += amount
	return _gold


func spend_gold(amount: int) -> bool:
	if amount <= 0:
		return true
	if _gold < amount:
		return false
	_gold -= amount
	return true


func _open_merchant_interaction() -> Dictionary:
	_log("You greet the Traveling Merchant and browse their Merchant Stock.", "interact")
	return {
		"ok": true,
		"action": "open_merchant",
		"entity_id": MerchantSystemScript.MERCHANT_ENTITY_ID,
		"turns_spent": 0,
		"sfx": "ui_click",
	}


func is_merchant_present() -> bool:
	return _merchant.is_present()


func get_merchant_status() -> Dictionary:
	return _merchant.get_status(_day, is_night())


func get_merchant_stock() -> Array[Dictionary]:
	return _merchant.get_stock()


func get_merchant_buyback() -> Array[Dictionary]:
	return _merchant.get_buyback()


func get_sell_price(item: Dictionary) -> int:
	return _merchant.get_sell_price(item)


func _is_item_uid_equipped(uid: String) -> bool:
	var eq_map: Dictionary = _inventory.get_equipment()
	for slot: String in eq_map.keys():
		var eq: Dictionary = eq_map[slot] as Dictionary
		if not eq.is_empty() and String(eq.get("uid", "")) == uid:
			return true
	return false


func buy_from_merchant(entry_id: String) -> Dictionary:
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "sfx": "bump"}
	if not _merchant.is_present():
		return {"ok": false, "reason": "merchant_absent", "sfx": "bump"}
	var preview: Dictionary = _merchant.find_stock_entry(entry_id)
	if preview.is_empty():
		return {"ok": false, "reason": "not_found", "sfx": "bump"}
	var price: int = int(preview.get("price", 1))
	if _gold < price:
		_log("You need %d g to buy that." % price, "warning")
		return {"ok": false, "reason": "insufficient_gold", "price": price, "sfx": "bump"}
	var taken: Dictionary = _merchant.take_stock_entry(entry_id, _item_factory)
	if not bool(taken.get("ok", false)):
		return {"ok": false, "reason": "not_found", "sfx": "bump"}
	spend_gold(price)
	var bought_item: Dictionary = taken["item"] as Dictionary
	add_item_to_inventory(bought_item)
	_log("Bought %s for %d g." % [String(bought_item.get("display_name", "Item")), price], "interact")
	return {
		"ok": true,
		"item": bought_item,
		"price": price,
		"gold": _gold,
		"sfx": "coin",
	}


func buyback_from_merchant(entry_id: String) -> Dictionary:
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "sfx": "bump"}
	if not _merchant.is_present():
		return {"ok": false, "reason": "merchant_absent", "sfx": "bump"}
	var preview: Dictionary = _merchant.find_buyback_entry(entry_id)
	if preview.is_empty():
		return {"ok": false, "reason": "not_found", "sfx": "bump"}
	var price: int = int(preview.get("price", 1))
	if _gold < price:
		_log("You need %d g to buy that back." % price, "warning")
		return {"ok": false, "reason": "insufficient_gold", "price": price, "sfx": "bump"}
	var taken: Dictionary = _merchant.take_buyback_entry(entry_id)
	if not bool(taken.get("ok", false)):
		return {"ok": false, "reason": "not_found", "sfx": "bump"}
	spend_gold(price)
	var item_copy: Dictionary = taken["item"] as Dictionary
	add_item_to_inventory(item_copy)
	var cnt: int = int(item_copy.get("count", 1))
	var label: String = "%s%s" % [String(item_copy.get("display_name", "Item")), " x%d" % cnt if cnt > 1 else ""]
	_log("Bought back %s for %d g." % [label, price], "interact")
	return {
		"ok": true,
		"item": item_copy,
		"price": price,
		"gold": _gold,
		"sfx": "coin",
	}


func sell_to_merchant(item_uid: String, count: int = 1) -> Dictionary:
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "sfx": "bump"}
	if not _merchant.is_present():
		return {"ok": false, "reason": "merchant_absent", "sfx": "bump"}
	if _is_item_uid_equipped(item_uid):
		_log("Unequip that item before selling it.", "warning")
		return {"ok": false, "reason": "item_equipped", "sfx": "bump"}
	var inv_item: Dictionary = _inventory.get_item_by_uid(item_uid)
	if inv_item.is_empty():
		return {"ok": false, "reason": "not_found", "sfx": "bump"}
	var avail: int = maxi(1, int(inv_item.get("count", 1)))
	var sell_cnt: int = clampi(count, 1, avail)
	var unit_price: int = _merchant.get_sell_price(inv_item)
	var total_gold: int = unit_price * sell_cnt
	var rem: Dictionary = _inventory.remove_item(item_uid, sell_cnt)
	if not bool(rem.get("ok", false)):
		return {"ok": false, "reason": "remove_failed", "sfx": "bump"}
	var sold_copy: Dictionary = rem["removed"] as Dictionary
	_merchant.add_buyback(sold_copy, unit_price)
	add_gold(total_gold)
	_sync_carry_weight()
	var label: String = "%s%s" % [String(sold_copy.get("display_name", "Item")), " x%d" % sell_cnt if sell_cnt > 1 else ""]
	_log("Sold %s for %d g." % [label, total_gold], "interact")
	return {
		"ok": true,
		"item": sold_copy,
		"count": sell_cnt,
		"gold_earned": total_gold,
		"gold": _gold,
		"sfx": "coin",
	}


func _find_merchant_spawn_pos() -> Vector2i:
	var ow: Dictionary = _maps.get("overworld", {}) as Dictionary
	if ow.is_empty():
		return Vector2i(7, 14)
	var ow_w: int = int(ow.get("width", 0))
	var ow_h: int = int(ow.get("height", 0))
	var ow_tiles: Array = ow.get("tiles", [])
	var ow_ents: Array = ow.get("entities", [])
	var candidates: Array[Vector2i] = [
		Vector2i(7, 14),
		Vector2i(8, 14),
		Vector2i(9, 14),
		Vector2i(8, 10),
		Vector2i(7, 10),
		Vector2i(6, 13),
	]
	for pos: Vector2i in candidates:
		if pos.x < 0 or pos.y < 0 or pos.x >= ow_w or pos.y >= ow_h:
			continue
		var tile: Dictionary = ow_tiles[pos.y][pos.x] as Dictionary
		if not _registry.is_tile_walkable(String(tile.get("tile_id", ""))):
			continue
		if _active_map_id == "overworld" and pos == _player_pos:
			continue
		if _building.is_tile_blocked(pos):
			continue
		var occupied: bool = false
		for ent: Variant in ow_ents:
			if ent is Dictionary and (ent as Dictionary).get("pos", Vector2i(-1, -1)) == pos:
				occupied = true
				break
		if not occupied:
			return pos
	return Vector2i(7, 14)


func can_dismantle_item(item_uid: String) -> bool:
	return not get_dismantle_preview(item_uid).is_empty()


func get_dismantle_preview(item_uid: String) -> Dictionary:
	if _is_item_uid_equipped(item_uid):
		return {}
	var item: Dictionary = _inventory.get_item_by_uid(item_uid)
	if item.is_empty():
		return {}
	var cat: String = String(item.get("category", ""))
	if cat not in DISMANTLABLE_CATEGORIES:
		return {}
	var mat_id: String = String(item.get("material_id", ""))
	if mat_id.is_empty() or _registry.get_material(mat_id).is_empty():
		return {}
	var yield_type_id: String = "ingot"
	if mat_id == "wood":
		yield_type_id = "log"
	elif mat_id == "stone":
		yield_type_id = "ore"
	var qual_id: String = String(item.get("quality_id", "normal"))
	var yield_count: int = 2 if qual_id in ["superior", "masterwork"] else 1
	var mat_def: Dictionary = _registry.get_material(mat_id)
	var type_def: Dictionary = _registry.get_item_type(yield_type_id)
	var yield_name: String = "%s %s" % [
		String(mat_def.get("display_name", mat_id.capitalize())),
		String(type_def.get("display_name", yield_type_id.capitalize())),
	]
	return {
		"base_type_id": yield_type_id,
		"material_id": mat_id,
		"count": yield_count,
		"display_name": yield_name,
		"xp": DISMANTLE_CRAFTING_XP,
	}


func dismantle_item(item_uid: String) -> Dictionary:
	if _is_run_over:
		return {"ok": false, "reason": "run_over", "turns_spent": 0, "sfx": "bump"}
	if _is_item_uid_equipped(item_uid):
		_log("Unequip that item before dismantling it.", "warning")
		return {"ok": false, "reason": "item_equipped", "turns_spent": 0, "sfx": "bump"}
	var preview: Dictionary = get_dismantle_preview(item_uid)
	if preview.is_empty():
		return {"ok": false, "reason": "not_dismantlable", "turns_spent": 0, "sfx": "bump"}
	var rem: Dictionary = _inventory.remove_item(item_uid, 1)
	if not bool(rem.get("ok", false)):
		return {"ok": false, "reason": "remove_failed", "turns_spent": 0, "sfx": "bump"}
	var src_item: Dictionary = rem["removed"] as Dictionary
	var yielded: Dictionary = create_item(
		String(preview["base_type_id"]),
		String(preview["material_id"]),
		"normal",
		int(preview["count"])
	)
	add_item_to_inventory(yielded)
	var xp_res: Dictionary = gain_skill_xp("crafting", DISMANTLE_CRAFTING_XP)
	var sk_info: Dictionary = xp_res.get("skill", {}) as Dictionary
	var xp_gained: float = float(sk_info.get("gained_xp", DISMANTLE_CRAFTING_XP if bool(xp_res.get("ok", false)) else 0.0))
	var adv: Dictionary = _advance_turns(DISMANTLE_TURNS, true)
	var cnt: int = int(preview["count"])
	var yield_label: String = "%s%s" % [String(yielded.get("display_name", "Material")), " x%d" % cnt if cnt > 1 else ""]
	_log("Dismantled %s into %s." % [String(src_item.get("display_name", "Item")), yield_label], "crafting")
	return {
		"ok": true,
		"source_item": src_item,
		"yielded": yielded,
		"xp_gained": xp_gained,
		"turns_spent": DISMANTLE_TURNS,
		"day_changed": bool(adv["day_changed"]),
		"collapsed": bool(adv["collapsed"]),
		"sfx": "dismantle",
	}


func _sync_merchant_presence(log_events: bool) -> Dictionary:
	var res: Dictionary = _merchant.sync_visit(_day, is_night(), _world_seed, _registry, _item_factory, _farming)
	var ow: Dictionary = _maps.get("overworld", {}) as Dictionary
	if not ow.is_empty():
		var ow_ents: Array = ow.get("entities", [])
		var existing_idx: int = -1
		for idx: int in range(ow_ents.size()):
			var ent: Variant = ow_ents[idx]
			if ent is Dictionary and String((ent as Dictionary).get("id", "")) == MerchantSystemScript.MERCHANT_ENTITY_ID:
				existing_idx = idx
				break
		if bool(res.get("present", false)):
			if existing_idx < 0:
				var mpos: Vector2i = _find_merchant_spawn_pos()
				ow_ents.append({
					"id": MerchantSystemScript.MERCHANT_ENTITY_ID,
					"display_name": MerchantSystemScript.MERCHANT_DISPLAY_NAME,
					"kind": "npc_merchant",
					"pos": mpos,
					"blocking": true,
					"sprite": MerchantSystemScript.MERCHANT_SPRITE_PATH,
				})
		else:
			if existing_idx >= 0:
				ow_ents.remove_at(existing_idx)

	if log_events:
		if bool(res.get("arrived", false)):
			_log("A Traveling Merchant has arrived near your homestead.", "interact")
		elif bool(res.get("departed", false)):
			_log("The Traveling Merchant packs up and departs at dusk.", "time")
	return res


func _award_party_kill_xp(xp_reward: float) -> void:
	var level_ups: Array[Dictionary] = _party.award_party_xp(xp_reward)
	if not level_ups.is_empty():
		_sync_party_entities_on_map()
		for lv: Dictionary in level_ups:
			var cname: String = String(lv.get("name", "Companion"))
			var new_lv: int = int(lv.get("level", 2))
			_log("%s reached Level %d!" % [cname, new_lv], "level_up")
			var ccomp: Dictionary = _party.get_companion(String(lv.get("companion_id", "")))
			var cpos: Vector2i = _player_pos if _party.is_companion_mounted(String(lv.get("companion_id", ""))) else (ccomp.get("pos", _player_pos) as Vector2i)
			_emit_popup(cpos, "LV %d!" % new_lv, Color(1.0, 0.9, 0.35, 1.0), "level_up")


# ---------------------------------------------------------------------------
# Two-Phase Boss & Telegraph Combat Framework
# ---------------------------------------------------------------------------

func get_active_telegraphs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in _active_telegraphs:
		out.append(t.duplicate(true))
	return out


func get_active_boss() -> Dictionary:
	for e: Dictionary in _entities:
		if String(e.get("kind", "")) == "enemy" and bool(e.get("is_boss", false)) and int(e.get("hp", 0)) > 0:
			return e.duplicate(true)
	return {}


func get_visible_boss() -> Dictionary:
	for e: Dictionary in _entities:
		if String(e.get("kind", "")) == "enemy" and bool(e.get("is_boss", false)) and int(e.get("hp", 0)) > 0:
			var bpos: Vector2i = e.get("pos", Vector2i(-1, -1)) as Vector2i
			if get_tile_visibility(bpos) >= VIS_VISIBLE:
				return e.duplicate(true)
	return {}


func is_boss_defeated_on_active_floor() -> bool:
	var cur: Dictionary = _maps.get(_active_map_id, {}) as Dictionary
	return bool(cur.get("boss_defeated", false))


func set_enemy_hp_for_test(enemy_uid: String, new_hp: int) -> bool:
	var idx: int = _find_enemy_index(enemy_uid)
	if idx < 0:
		return false
	var enemy: Dictionary = _entities[idx]
	enemy["hp"] = clampi(new_hp, 0, int(enemy.get("max_hp", 1)))
	return true


func remove_enemy_for_test(enemy_uid: String) -> bool:
	var idx: int = _find_enemy_index(enemy_uid)
	if idx < 0:
		return false
	_entities.remove_at(idx)
	return true


func _clear_telegraphs_for_source(source_uid: String) -> void:
	for i: int in range(_active_telegraphs.size() - 1, -1, -1):
		if String((_active_telegraphs[i] as Dictionary).get("source_uid", "")) == source_uid:
			_active_telegraphs.remove_at(i)


func _check_boss_phase_transitions(enemy: Dictionary) -> void:
	if not bool(enemy.get("is_boss", false)):
		return
	var hp: int = int(enemy.get("hp", 0))
	var max_hp: int = maxi(1, int(enemy.get("max_hp", 1)))
	if hp <= 0:
		return
	var hp_ratio: float = float(hp) / float(max_hp)
	var phases: Array = enemy.get("phases", []) as Array
	var triggered: Array = enemy.get("triggered_phases", [1]) as Array
	var bname: String = String(enemy.get("display_name", "The Boss"))
	var bpos: Vector2i = enemy.get("pos", Vector2i.ZERO) as Vector2i
	var buid: String = String(enemy.get("uid", ""))

	for p_var: Variant in phases:
		if not (p_var is Dictionary):
			continue
		var pdef: Dictionary = p_var as Dictionary
		var pnum: int = int(pdef.get("phase", 1))
		if pnum <= 1:
			continue
		var already: bool = false
		for tv: Variant in triggered:
			if int(tv) == pnum:
				already = true
				break
		if already:
			continue
		var threshold: float = float(pdef.get("hp_threshold", 0.5))
		if hp_ratio < threshold:
			enemy["boss_phase"] = pnum
			triggered.append(pnum)
			enemy["triggered_phases"] = triggered
			var rage_msg: String = String(pdef.get("enrage_log", "%s enters a furious new phase!" % bname))
			_log(rage_msg, "warning")
			_emit_popup(bpos, "PHASE %d!" % pnum, Color(1.0, 0.36, 0.24, 1.0), "warning")
			var summon_map: Dictionary = enemy.get("summon_on_phase", {}) as Dictionary
			var summon_cfg: Variant = summon_map.get(str(pnum), {})
			if summon_cfg is Dictionary and not (summon_cfg as Dictionary).is_empty():
				_summon_boss_minions(buid, bpos, summon_cfg as Dictionary)


func _summon_boss_minions(boss_uid: String, boss_pos: Vector2i, summon_cfg: Dictionary) -> void:
	var raw_ids: Variant = summon_cfg.get("enemy_ids", [])
	var pool: Array[String] = []
	if raw_ids is Array:
		for eid_v: Variant in (raw_ids as Array):
			pool.append(String(eid_v))
	if pool.is_empty():
		return
	var count: int = maxi(1, int(summon_cfg.get("count", 2)))
	var spawned: int = 0
	for i: int in range(count):
		var eid: String = pool[i % pool.size()]
		var spot: Vector2i = _find_open_summon_tile_near(boss_pos)
		if spot.x < 0:
			break
		var uid: String = "boss_summon_%d" % _boss_summon_counter
		_boss_summon_counter += 1
		var minion: Dictionary = DungeonGeneratorScript.create_enemy_entity(_registry, eid, spot, uid)
		if not minion.is_empty():
			minion["is_boss_summon"] = true
			minion["summon_owner_uid"] = boss_uid
			_entities.append(minion)
			_emit_popup(spot, "SUMMONED!", Color(0.96, 0.54, 0.28, 1.0), "warning")
			spawned += 1
	if spawned > 0:
		var msg: String = String(summon_cfg.get("log", "Reinforcements emerge from the shadows!"))
		_log(msg, "warning")


func _find_open_summon_tile_near(origin: Vector2i) -> Vector2i:
	for radius: int in range(1, 5):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if absi(dx) + absi(dy) != radius:
					continue
				var cand: Vector2i = origin + Vector2i(dx, dy)
				if not is_in_bounds(cand) or cand == _player_pos:
					continue
				if not _is_tile_walkable_for_actor(cand, ""):
					continue
				return cand
	return Vector2i(-1, -1)


func _prime_boss_telegraph(enemy: Dictionary, act: Dictionary) -> void:
	var ab: Dictionary = act.get("ability", {}) as Dictionary
	if ab.is_empty():
		return
	var ab_id: String = String(ab.get("id", "telegraph"))
	var display_name: String = String(ab.get("display_name", ab_id.capitalize()))
	var epos: Vector2i = enemy.get("pos", Vector2i.ZERO) as Vector2i
	var tpos: Vector2i = act.get("target_pos", _player_pos) as Vector2i
	var bounds_fn: Callable = func(p: Vector2i) -> bool:
		return is_in_bounds(p)
	var passable_fn: Callable = func(p: Vector2i) -> bool:
		if not is_in_bounds(p):
			return false
		var tid: String = String((_tiles[p.y][p.x] as Dictionary).get("tile_id", ""))
		return _registry.is_tile_walkable(tid)

	var tiles: Array[Vector2i] = EnemyAIScript.compute_telegraph_tiles(epos, tpos, ab, bounds_fn, passable_fn)
	if tiles.is_empty():
		return

	var tele_id: String = "tele_%d" % _telegraph_counter
	_telegraph_counter += 1
	var windup: int = maxi(1, int(ab.get("windup_turns", 1)))
	var bname: String = String(enemy.get("display_name", "The Boss"))
	var tele: Dictionary = {
		"id": tele_id,
		"source_uid": String(enemy.get("uid", "")),
		"source_name": bname,
		"ability_id": ab_id,
		"display_name": display_name,
		"tiles": tiles,
		"turns_remaining": windup,
		"damage_mult": float(ab.get("damage_mult", 1.4)),
		"daze_chance": float(ab.get("daze_chance", 0.0)),
		"impact_text": String(ab.get("impact_text", "%s unleashes %s!" % [bname, display_name])),
	}
	_active_telegraphs.append(tele)
	enemy["has_active_telegraph"] = true
	var cooldowns: Dictionary = enemy.get("ability_cooldowns", {}) as Dictionary
	cooldowns[ab_id] = maxi(1, int(ab.get("cooldown", 3)))
	enemy["ability_cooldowns"] = cooldowns

	var warn_text: String = String(ab.get("warning_text", "%s prepares %s — step clear!" % [bname, display_name]))
	_log(warn_text, "warning")
	_emit_popup(epos, "%s!" % display_name.to_upper(), Color(1.0, 0.42, 0.22, 1.0), "warning")


func _resolve_boss_telegraph(enemy: Dictionary) -> Dictionary:
	var euid: String = String(enemy.get("uid", ""))
	var found_idx: int = -1
	for i: int in range(_active_telegraphs.size()):
		if String((_active_telegraphs[i] as Dictionary).get("source_uid", "")) == euid:
			found_idx = i
			break
	if found_idx < 0:
		enemy["has_active_telegraph"] = false
		return {"collapsed": false, "run_over": false}

	var tele: Dictionary = _active_telegraphs[found_idx] as Dictionary
	var rem: int = int(tele.get("turns_remaining", 1)) - 1
	if rem > 0:
		tele["turns_remaining"] = rem
		return {"collapsed": false, "run_over": false}

	_active_telegraphs.remove_at(found_idx)
	enemy["has_active_telegraph"] = false

	var tiles_raw: Array = tele.get("tiles", []) as Array
	var tile_set: Dictionary = {}
	for p_var: Variant in tiles_raw:
		if p_var is Vector2i:
			tile_set[p_var as Vector2i] = true

	var display_name: String = String(tele.get("display_name", "Telegraphed Strike"))
	var impact_text: String = String(tele.get("impact_text", "%s unleashes %s!" % [String(enemy.get("display_name", "The Boss")), display_name]))
	_log(impact_text, "combat")

	var dmg_mult: float = float(tele.get("damage_mult", 1.4))
	var daze_ch: float = float(tele.get("daze_chance", 0.0))
	var epos: Vector2i = enemy.get("pos", Vector2i.ZERO) as Vector2i
	var bname: String = String(enemy.get("display_name", "The Boss"))
	var hit_any: bool = false
	var collapsed: bool = false
	var run_over_flag: bool = false

	var attacker_base: Dictionary = {
		"name": "%s's %s" % [bname, display_name],
		"is_heavy": true,
		"to_hit": int(enemy.get("to_hit", 18)) + 4,
		"dice_count": int(enemy.get("dice_count", 2)),
		"dice_sides": int(enemy.get("dice_sides", 8)),
		"dice_bonus": int(enemy.get("dice_bonus", 4)),
		"damage_bonus": 0,
		"heavy_mult": dmg_mult,
		"pen": int(enemy.get("pen", 6)),
		"perception": int(enemy.get("perception", 10)),
		"elevation": get_elevation_at(epos),
	}

	# Check player standing on any warned tile
	if tile_set.has(_player_pos):
		hit_any = true
		var pdef: Dictionary = get_player_defense_stats()
		var defender: Dictionary = {
			"name": "Player",
			"dv": int(pdef.get("dv", 6)),
			"pv": int(pdef.get("pv", 0)),
			"elevation": get_elevation_at(_player_pos),
			"dazed": _player_dazed_turns > 0,
			"asleep": _player_asleep_turns > 0,
			"auto_combat_mitigation": 0.0,
		}
		var use_hooks: Dictionary = _get_effective_combat_hooks()
		var res: Dictionary = CombatSystemScript.resolve_attack(attacker_base, defender, _rng, use_hooks)
		var hit_comp_id: String = String(res.get("defender_companion_id", ""))
		if not hit_comp_id.is_empty():
			var hcomp: Dictionary = _party.get_companion(hit_comp_id)
			var hpos: Vector2i = _player_pos if _party.is_companion_mounted(hit_comp_id) else (hcomp.get("pos", _player_pos) as Vector2i)
			if bool(res["hit"]):
				var cdmg: int = int(res["final_damage"])
				_log("%s absorbs the %s for %d damage!" % [String(hcomp.get("name", "Companion")), display_name, cdmg], "combat")
				_emit_popup(hpos, "-%d" % cdmg, Color(1.0, 0.48, 0.28, 1.0), "hit")
				var c_res: Dictionary = _party.apply_damage(hit_comp_id, cdmg)
				_handle_companion_damage_aftermath(hit_comp_id, c_res, hpos)
			else:
				_log("%s narrowly evades the %s!" % [String(hcomp.get("name", "Companion")), display_name], "combat")
				_emit_popup(hpos, "DODGE", Color(0.65, 0.92, 1.0, 1.0), "dodge")
		elif not bool(res["hit"]):
			_log("You narrowly evade the %s!" % display_name, "combat")
			_emit_popup(_player_pos, "DODGE", Color(0.65, 0.92, 1.0, 1.0), "dodge")
			gain_skill_xp("evasion", 16.0, "Evaded Telegraph")
		else:
			var dmg: int = int(res["final_damage"])
			var is_crit: bool = bool(res["is_crit"])
			_log("You are struck by %s for %d damage!" % [display_name, dmg], "crit" if is_crit else "combat")
			_emit_popup(_player_pos, ("CRIT! -%d" if is_crit else "-%d") % dmg, Color(1.0, 0.30, 0.26, 1.0), "crit" if is_crit else "hit")
			var absorbed_amt: int = int(res.get("absorbed_by_hook", 0))
			var absorber_id: String = String(res.get("absorber_id", ""))
			if absorbed_amt > 0 and not absorber_id.is_empty() and _party.is_active(absorber_id):
				var abs_comp: Dictionary = _party.get_companion(absorber_id)
				var abs_pos: Vector2i = abs_comp.get("pos", _player_pos) as Vector2i
				_log("%s cushions %d damage for you." % [String(res.get("absorber_name", "Companion")), absorbed_amt], "combat")
				_emit_popup(abs_pos, "ABSORB -%d" % absorbed_amt, Color(0.55, 0.85, 1.0, 1.0), "info")
				var abs_res: Dictionary = _party.apply_damage(absorber_id, absorbed_amt)
				_handle_companion_damage_aftermath(absorber_id, abs_res, abs_pos, true)
			if daze_ch > 0.0 and _rng.randf() < daze_ch:
				_player_dazed_turns = 2
				_log("The impact of %s leaves you dazed!" % display_name, "warning")
				_emit_popup(_player_pos, "DAZED!", Color(1.0, 0.85, 0.3, 1.0), "warning")
			var dmg_res: Dictionary = apply_combat_damage_to_player(dmg, bname)
			if bool(dmg_res.get("collapsed", false)):
				collapsed = true
			if bool(dmg_res.get("run_over", false)) or _is_run_over:
				run_over_flag = true

	# Check active non-bonded companions standing on warned tiles
	if not collapsed and not run_over_flag:
		for comp_var: Variant in _party.get_active_companions():
			if not (comp_var is Dictionary):
				continue
			var comp: Dictionary = comp_var as Dictionary
			var cid: String = String(comp.get("id", ""))
			if cid.is_empty() or bool(comp.get("downed", false)) or _party.is_companion_mounted(cid) or _party.is_companion_hosted(cid):
				continue
			var cpos: Vector2i = comp.get("pos", Vector2i(-1, -1)) as Vector2i
			if not tile_set.has(cpos):
				continue
			hit_any = true
			var cdef: Dictionary = _party.build_combatant_dict(cid, get_elevation_at(cpos))
			var cres: Dictionary = CombatSystemScript.resolve_attack(attacker_base, cdef, _rng, {})
			if bool(cres["hit"]):
				var cdmg: int = int(cres["final_damage"])
				_log("%s is caught in %s for %d damage!" % [String(comp.get("name", "Companion")), display_name, cdmg], "combat")
				_emit_popup(cpos, "-%d" % cdmg, Color(1.0, 0.48, 0.28, 1.0), "hit")
				var c_res: Dictionary = _party.apply_damage(cid, cdmg)
				_handle_companion_damage_aftermath(cid, c_res, cpos)
			else:
				_log("%s dodges the %s!" % [String(comp.get("name", "Companion")), display_name], "combat")
				_emit_popup(cpos, "DODGE", Color(0.65, 0.92, 1.0, 1.0), "dodge")

	if not hit_any:
		_log("You step clear and evade the %s!" % display_name, "combat")

	return {"collapsed": collapsed, "run_over": run_over_flag}


func _reset_undefeated_boss_on_active_floor() -> void:
	if not is_in_dungeon():
		return
	var has_living_boss: bool = false
	var boss_spawn: Vector2i = get_dungeon_boss_spawn_pos()
	for e: Dictionary in _entities:
		if String(e.get("kind", "")) == "enemy" and bool(e.get("is_boss", false)) and int(e.get("hp", 0)) > 0:
			has_living_boss = true
			var target_spawn: Vector2i = boss_spawn if boss_spawn.x >= 0 else (e.get("spawn_pos", e.get("pos", Vector2i.ZERO)) as Vector2i)
			e["hp"] = int(e.get("max_hp", 180))
			e["boss_phase"] = 1
			e["pos"] = target_spawn
			e["status_dazed"] = 0
			e["status_asleep"] = 0
			e["heavy_cooldown_left"] = 0
			e["ability_cooldowns"] = {}
			e["triggered_phases"] = [1]
			e["has_active_telegraph"] = false
	if not has_living_boss:
		return
	# Remove Phase 2 boss summons while keeping cleared antechamber rooms persistent
	for i: int in range(_entities.size() - 1, -1, -1):
		var ent: Dictionary = _entities[i] as Dictionary
		if bool(ent.get("is_boss_summon", false)):
			_entities.remove_at(i)
	_active_telegraphs.clear()
	_sync_active_map_entry()
