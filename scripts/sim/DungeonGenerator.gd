class_name DungeonGenerator
extends RefCounted

## Deterministically generates persistent multi-room underground dungeon floors
## from data/dungeons.json with ore veins, elevated ledges, stairs, chests, and enemies.

const WIDTH: int = 20
const HEIGHT: int = 20


static func create_enemy_entity(registry: Object, enemy_id: String, pos: Vector2i, uid: String) -> Dictionary:
	var def: Dictionary = registry.get_enemy(enemy_id)
	if def.is_empty():
		return {}
	return {
		"id": uid,
		"uid": uid,
		"enemy_id": enemy_id,
		"display_name": String(def.get("display_name", enemy_id.capitalize())),
		"kind": "enemy",
		"ai_type": String(def.get("ai_type", "predator")),
		"pos": pos,
		"blocking": true,
		"hp": int(def.get("max_hp", 20)),
		"max_hp": int(def.get("max_hp", 20)),
		"dice_count": int(def.get("dice_count", 1)),
		"dice_sides": int(def.get("dice_sides", 6)),
		"dice_bonus": int(def.get("dice_bonus", 0)),
		"to_hit": int(def.get("to_hit", 12)),
		"dv": int(def.get("dv", 5)),
		"pv": int(def.get("pv", 2)),
		"pen": int(def.get("pen", 0)),
		"perception": int(def.get("perception", 5)),
		"aggro_range": int(def.get("aggro_range", 6)),
		"daze_chance": float(def.get("daze_chance", 0.0)),
		"heavy_attack_cooldown": int(def.get("heavy_attack_cooldown", 0)),
		"heavy_cooldown_left": 0,
		"steal_chance": float(def.get("steal_chance", 0.0)),
		"retreat_hp_ratio": float(def.get("retreat_hp_ratio", 0.0)),
		"has_stolen": false,
		"xp_reward": float(def.get("xp_reward", 20.0)),
		"status_dazed": 0,
		"status_asleep": 0,
		"sprite": String(def.get("sprite", "")),
		"loot_table": (def.get("loot_table", []) as Array).duplicate(true),
	}


static func generate(world_seed: int, registry: Object) -> Dictionary:
	var dungeon_def: Dictionary = {}
	var floor_def: Dictionary = {}
	var has_deeper: bool = true
	if registry != null and registry.has_method("get_dungeon"):
		dungeon_def = registry.get_dungeon("underground_cavern")
		floor_def = registry.get_dungeon_floor("underground_cavern", 1)
		var floors: Array = dungeon_def.get("floors", []) as Array
		has_deeper = floors.size() > 1
	if dungeon_def.is_empty():
		dungeon_def = {
			"id": "underground_cavern",
			"display_name": "Underground Cavern",
			"reset_policy": "on_clear",
		}
	if floor_def.is_empty():
		floor_def = {
			"depth": 1,
			"name": "Shallow Cavern",
			"biome": "underground_cavern",
			"width": WIDTH,
			"height": HEIGHT,
			"ambient_tint": [0.82, 0.84, 0.94, 1.0],
			"enemy_pool": ["forest_slime", "goblin_raider", "cave_bat", "dungeon_skeleton", "cave_golem"],
			"enemy_count": 8,
			"ore_veins": ["iron", "iron", "silver", "silver", "mithril"],
			"chest_tier": "shallow",
			"layout_type": "quadrant_rooms",
			"boss_id": "",
		}
	return generate_floor(world_seed, registry, dungeon_def, floor_def, has_deeper)


static func generate_floor(
	world_seed: int,
	registry: Object,
	dungeon_def: Dictionary,
	floor_def: Dictionary,
	has_deeper_floor: bool = false
) -> Dictionary:
	var dungeon_id: String = String(dungeon_def.get("id", "underground_cavern"))
	var dungeon_name: String = String(dungeon_def.get("display_name", dungeon_id.capitalize()))
	var depth: int = maxi(1, int(floor_def.get("depth", 1)))
	var floor_name: String = String(floor_def.get("name", "Depth %d" % depth))
	var biome: String = String(floor_def.get("biome", "underground_cavern"))
	var width: int = clampi(int(floor_def.get("width", WIDTH)), 16, 40)
	var height: int = clampi(int(floor_def.get("height", HEIGHT)), 16, 40)
	var layout_type: String = String(floor_def.get("layout_type", "quadrant_rooms"))
	var raw_tint: Variant = floor_def.get("ambient_tint", [0.82, 0.84, 0.94, 1.0])
	var ambient_tint: Array[float] = [0.82, 0.84, 0.94, 1.0]
	if raw_tint is Array and (raw_tint as Array).size() >= 4:
		var ta: Array = raw_tint as Array
		ambient_tint = [float(ta[0]), float(ta[1]), float(ta[2]), float(ta[3])]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if depth == 1:
		rng.seed = int((world_seed * 2654435761) & 0x7FFFFFFF) + 17
	else:
		rng.seed = int(((world_seed + depth * 7919) * 2654435761) & 0x7FFFFFFF) + 17 + depth * 31

	var tiles: Array[Array] = []
	for _y: int in range(height):
		var row: Array[Dictionary] = []
		for _x: int in range(width):
			row.append({
				"tile_id": "cavern_wall",
				"biome": biome,
				"elevation": 0,
				"explored": false,
			})
		tiles.append(row)

	var room_defs: Array[Rect2i] = []
	if layout_type == "sanctum":
		# Entry vestibule in north-west + grand sanctum chamber in south-east
		var entry_w: int = 5
		var entry_h: int = 5
		var sanctum_w: int = clampi(width - 8, 9, 14)
		var sanctum_h: int = clampi(height - 9, 9, 13)
		var sx: int = clampi(width - sanctum_w - 2, 4, width - sanctum_w - 1)
		var sy: int = clampi(height - sanctum_h - 2, 7, height - sanctum_h - 1)
		room_defs = [
			Rect2i(2, 2, entry_w, entry_h),
			Rect2i(sx, sy, sanctum_w, sanctum_h),
		]
	else:
		var half_w: int = width / 2
		var half_h: int = height / 2
		var max_rw_l: int = maxi(5, mini(6, half_w - 3))
		var max_rw_r: int = maxi(5, mini(6, width - half_w - 3))
		var max_rh_t: int = maxi(5, mini(6, half_h - 3))
		var max_rh_b: int = maxi(5, mini(6, height - half_h - 3))
		room_defs = [
			Rect2i(rng.randi_range(1, 2), rng.randi_range(1, 2), rng.randi_range(5, max_rw_l), rng.randi_range(5, max_rh_t)),
			Rect2i(rng.randi_range(half_w + 1, half_w + 2), rng.randi_range(1, 2), rng.randi_range(5, max_rw_r), rng.randi_range(5, max_rh_t)),
			Rect2i(rng.randi_range(1, 2), rng.randi_range(half_h + 1, half_h + 2), rng.randi_range(5, max_rw_l), rng.randi_range(5, max_rh_b)),
			Rect2i(rng.randi_range(half_w + 1, half_w + 2), rng.randi_range(half_h + 1, half_h + 2), rng.randi_range(5, max_rw_r), rng.randi_range(5, max_rh_b)),
		]

	var rooms: Array[Dictionary] = []
	var centers: Array[Vector2i] = []
	for idx: int in range(room_defs.size()):
		var r: Rect2i = room_defs[idx]
		for y: int in range(r.position.y, r.position.y + r.size.y):
			for x: int in range(r.position.x, r.position.x + r.size.x):
				tiles[y][x] = {
					"tile_id": "cavern_floor",
					"biome": biome,
					"elevation": 0,
					"explored": false,
				}
		var center: Vector2i = Vector2i(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2)
		centers.append(center)
		rooms.append({
			"id": idx,
			"x": r.position.x,
			"y": r.position.y,
			"w": r.size.x,
			"h": r.size.y,
			"center": center,
		})

	# Connect rooms
	if room_defs.size() == 4:
		_carve_corridor(tiles, centers[0], centers[1], biome)
		_carve_corridor(tiles, centers[0], centers[2], biome)
		_carve_corridor(tiles, centers[1], centers[3], biome)
		_carve_corridor(tiles, centers[2], centers[3], biome)
	else:
		for i: int in range(centers.size() - 1):
			_carve_corridor(tiles, centers[i], centers[i + 1], biome)
			if layout_type == "sanctum":
				# Widen sanctum approach corridor by 1 tile for clean party entry
				var off_from: Vector2i = Vector2i(mini(width - 2, centers[i].x + 1), centers[i].y)
				var off_to: Vector2i = Vector2i(mini(width - 2, centers[i + 1].x + 1), centers[i + 1].y)
				_carve_corridor(tiles, off_from, off_to, biome)

	# Place elevated tactical cavern ledges in non-entry rooms
	var far_idx: int = room_defs.size() - 1
	for room_idx: int in range(1, room_defs.size()):
		var r: Rect2i = room_defs[room_idx]
		var lx: int = r.position.x + 1
		var ly: int = r.position.y + 1
		tiles[ly][lx] = {
			"tile_id": "cavern_ledge",
			"biome": biome,
			"elevation": 1 if room_idx != far_idx else 2,
			"explored": false,
		}
		if lx + 1 < r.position.x + r.size.x - 1:
			tiles[ly][lx + 1] = {
				"tile_id": "cavern_ledge",
				"biome": biome,
				"elevation": 1,
				"explored": false,
			}

	# Place stairs up in Room 0 center
	var stairs_up_pos: Vector2i = centers[0]
	tiles[stairs_up_pos.y][stairs_up_pos.x]["tile_id"] = "dungeon_stairs_up"
	tiles[stairs_up_pos.y][stairs_up_pos.x]["elevation"] = 0

	# Place reward treasure chest in Far Room center
	var chest_pos: Vector2i = centers[far_idx]
	tiles[chest_pos.y][chest_pos.x]["tile_id"] = "treasure_chest"
	tiles[chest_pos.y][chest_pos.x]["elevation"] = 0
	tiles[chest_pos.y][chest_pos.x]["chest_looted"] = false

	# Place stairs down in Far Room when a deeper floor exists
	var stairs_down_pos: Vector2i = Vector2i(-1, -1)
	if has_deeper_floor:
		var far_rect: Rect2i = room_defs[far_idx]
		var preferred_offsets: Array[Vector2i] = [
			Vector2i(1, 0),
			Vector2i(0, 1),
			Vector2i(-1, 0),
			Vector2i(0, -1),
			Vector2i(1, 1),
		]
		for off: Vector2i in preferred_offsets:
			var cand: Vector2i = chest_pos + off
			if (
				cand.x >= far_rect.position.x
				and cand.x < far_rect.position.x + far_rect.size.x
				and cand.y >= far_rect.position.y
				and cand.y < far_rect.position.y + far_rect.size.y
				and cand != chest_pos
				and cand != stairs_up_pos
				and _is_walkable_cavern_tile(tiles, width, height, cand)
			):
				stairs_down_pos = cand
				break
		if stairs_down_pos.x < 0:
			stairs_down_pos = _find_free_tile_in_room(tiles, width, height, far_rect, {chest_pos: true, stairs_up_pos: true})
		if stairs_down_pos.x >= 0:
			tiles[stairs_down_pos.y][stairs_down_pos.x]["tile_id"] = "dungeon_stairs_down"
			tiles[stairs_down_pos.y][stairs_down_pos.x]["elevation"] = 0

	# Place ore veins on non-entry room perimeters (non-corridor walls)
	var required_ores: Array[String] = []
	var raw_ores: Variant = floor_def.get("ore_veins", ["iron", "iron", "silver", "silver", "mithril"])
	if raw_ores is Array:
		for o_var: Variant in (raw_ores as Array):
			required_ores.append(String(o_var))
	var ore_candidates: Array[Vector2i] = []
	for room_idx: int in range(1, room_defs.size()):
		var r: Rect2i = room_defs[room_idx]
		for x: int in range(r.position.x, r.position.x + r.size.x):
			var top_pos: Vector2i = Vector2i(x, r.position.y - 1)
			var bot_pos: Vector2i = Vector2i(x, r.position.y + r.size.y)
			if _is_valid_ore_wall(tiles, width, height, top_pos):
				ore_candidates.append(top_pos)
			if _is_valid_ore_wall(tiles, width, height, bot_pos):
				ore_candidates.append(bot_pos)
		for y: int in range(r.position.y, r.position.y + r.size.y):
			var left_pos: Vector2i = Vector2i(r.position.x - 1, y)
			var right_pos: Vector2i = Vector2i(r.position.x + r.size.x, y)
			if _is_valid_ore_wall(tiles, width, height, left_pos):
				ore_candidates.append(left_pos)
			if _is_valid_ore_wall(tiles, width, height, right_pos):
				ore_candidates.append(right_pos)

	var used_ore_pos: Dictionary = {}
	for i: int in range(required_ores.size()):
		if ore_candidates.is_empty():
			break
		var pick_idx: int = rng.randi_range(0, ore_candidates.size() - 1)
		var pos: Vector2i = ore_candidates[pick_idx]
		ore_candidates.remove_at(pick_idx)
		if used_ore_pos.has(pos):
			continue
		used_ore_pos[pos] = true
		tiles[pos.y][pos.x] = {
			"tile_id": "ore_vein",
			"biome": biome,
			"elevation": 0,
			"ore_material": required_ores[i],
			"explored": false,
		}

	# Spawn enemies in non-entry rooms (keeping Room 0 entry safe on arrival)
	var entities: Array[Dictionary] = []
	var occupied: Dictionary = {stairs_up_pos: true, chest_pos: true}
	if stairs_down_pos.x >= 0:
		occupied[stairs_down_pos] = true
	var uid_prefix: String = "dungeon_d%d_enemy_" % depth if depth > 1 else "dungeon_enemy_"
	var uid_counter: int = 1

	if depth == 1 and room_defs.size() == 4:
		var spawn_plan: Array[Dictionary] = [
			{"enemy_id": "forest_slime", "room": 1, "offset": Vector2i(0, 1)},
			{"enemy_id": "goblin_raider", "room": 1, "offset": Vector2i(1, 0)},
			{"enemy_id": "cave_bat", "room": 1, "offset": Vector2i(-1, 1)},
			{"enemy_id": "goblin_raider", "room": 2, "offset": Vector2i(0, 0)},
			{"enemy_id": "dungeon_skeleton", "room": 2, "offset": Vector2i(-1, 0)},
			{"enemy_id": "cave_golem", "room": 2, "offset": Vector2i(1, 1)},
			{"enemy_id": "dungeon_skeleton", "room": 3, "offset": Vector2i(1, 1)},
			{"enemy_id": "cave_golem", "room": 3, "offset": Vector2i(-1, 0)},
		]
		for sp: Dictionary in spawn_plan:
			var r_idx: int = int(sp["room"])
			var c: Vector2i = centers[r_idx]
			var target_pos: Vector2i = c + (sp["offset"] as Vector2i)
			if occupied.has(target_pos) or not _is_walkable_cavern_tile(tiles, width, height, target_pos):
				target_pos = _find_free_tile_in_room(tiles, width, height, room_defs[r_idx], occupied)
			if target_pos.x >= 0:
				occupied[target_pos] = true
				var ent: Dictionary = create_enemy_entity(
					registry,
					String(sp["enemy_id"]),
					target_pos,
					"%s%d" % [uid_prefix, uid_counter]
				)
				if not ent.is_empty():
					entities.append(ent)
					uid_counter += 1
	else:
		var pool: Array[String] = []
		var raw_pool: Variant = floor_def.get("enemy_pool", [])
		if raw_pool is Array:
			for eid_var: Variant in (raw_pool as Array):
				pool.append(String(eid_var))
		var enemy_count: int = maxi(0, int(floor_def.get("enemy_count", 6)))
		var non_entry_count: int = maxi(1, room_defs.size() - 1)
		for i: int in range(enemy_count):
			if pool.is_empty():
				break
			var r_idx: int = 1 + (i % non_entry_count)
			var eid: String = pool[i % pool.size()]
			var target_pos: Vector2i = _find_free_tile_in_room(tiles, width, height, room_defs[r_idx], occupied)
			if target_pos.x >= 0:
				occupied[target_pos] = true
				var ent: Dictionary = create_enemy_entity(
					registry,
					eid,
					target_pos,
					"%s%d" % [uid_prefix, uid_counter]
				)
				if not ent.is_empty():
					entities.append(ent)
					uid_counter += 1

	return {
		"width": width,
		"height": height,
		"tiles": tiles,
		"rooms": rooms,
		"stairs_up_pos": stairs_up_pos,
		"stairs_down_pos": stairs_down_pos,
		"chest_pos": chest_pos,
		"return_portal_pos": Vector2i(-1, -1),
		"entities": entities,
		"is_dungeon": true,
		"dungeon_id": dungeon_id,
		"dungeon_name": dungeon_name,
		"depth": depth,
		"floor_name": floor_name,
		"ambient_tint": ambient_tint,
	}


static func _carve_corridor(tiles: Array[Array], from_pos: Vector2i, to_pos: Vector2i, biome: String = "underground_cavern") -> void:
	var cur: Vector2i = from_pos
	while cur.x != to_pos.x:
		tiles[cur.y][cur.x] = {
			"tile_id": "cavern_floor",
			"biome": biome,
			"elevation": 0,
			"explored": false,
		}
		cur.x += 1 if to_pos.x > cur.x else -1
	while cur.y != to_pos.y:
		tiles[cur.y][cur.x] = {
			"tile_id": "cavern_floor",
			"biome": biome,
			"elevation": 0,
			"explored": false,
		}
		cur.y += 1 if to_pos.y > cur.y else -1
	tiles[to_pos.y][to_pos.x] = {
		"tile_id": "cavern_floor",
		"biome": biome,
		"elevation": 0,
		"explored": false,
	}


static func _is_valid_ore_wall(tiles: Array[Array], width: int, height: int, pos: Vector2i) -> bool:
	if pos.x < 1 or pos.x >= width - 1 or pos.y < 1 or pos.y >= height - 1:
		return false
	return String((tiles[pos.y][pos.x] as Dictionary).get("tile_id", "")) == "cavern_wall"


static func _is_walkable_cavern_tile(tiles: Array[Array], width: int, height: int, pos: Vector2i) -> bool:
	if pos.x < 0 or pos.x >= width or pos.y < 0 or pos.y >= height:
		return false
	var tid: String = String((tiles[pos.y][pos.x] as Dictionary).get("tile_id", ""))
	return tid == "cavern_floor" or tid == "cavern_ledge"


static func _find_free_tile_in_room(tiles: Array[Array], width: int, height: int, r: Rect2i, occupied: Dictionary) -> Vector2i:
	for y: int in range(r.position.y, r.position.y + r.size.y):
		for x: int in range(r.position.x, r.position.x + r.size.x):
			var p: Vector2i = Vector2i(x, y)
			if not occupied.has(p) and _is_walkable_cavern_tile(tiles, width, height, p):
				return p
	return Vector2i(-1, -1)
