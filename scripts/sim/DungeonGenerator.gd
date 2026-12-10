class_name DungeonGenerator
extends RefCounted

## Deterministically generates a persistent 20x20 multi-room underground cavern dungeon
## with Iron/Silver/Mithril ore veins, elevated ledges, enemies, and a treasure chest.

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
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int((world_seed * 2654435761) & 0x7FFFFFFF) + 17

	var tiles: Array[Array] = []
	for _y: int in range(HEIGHT):
		var row: Array[Dictionary] = []
		for _x: int in range(WIDTH):
			row.append({
				"tile_id": "cavern_wall",
				"biome": "underground_cavern",
				"elevation": 0,
				"explored": false,
			})
		tiles.append(row)

	# 4 quadrant rooms guaranteed non-overlapping and inside bounds [1..18]
	var room_defs: Array[Rect2i] = [
		Rect2i(rng.randi_range(1, 2), rng.randi_range(1, 2), rng.randi_range(5, 6), rng.randi_range(5, 6)),
		Rect2i(rng.randi_range(11, 12), rng.randi_range(1, 2), rng.randi_range(5, 6), rng.randi_range(5, 6)),
		Rect2i(rng.randi_range(1, 2), rng.randi_range(11, 12), rng.randi_range(5, 6), rng.randi_range(5, 6)),
		Rect2i(rng.randi_range(11, 12), rng.randi_range(11, 12), rng.randi_range(5, 6), rng.randi_range(5, 6)),
	]

	var rooms: Array[Dictionary] = []
	var centers: Array[Vector2i] = []
	for idx: int in range(room_defs.size()):
		var r: Rect2i = room_defs[idx]
		for y: int in range(r.position.y, r.position.y + r.size.y):
			for x: int in range(r.position.x, r.position.x + r.size.x):
				tiles[y][x] = {
					"tile_id": "cavern_floor",
					"biome": "underground_cavern",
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

	# Connect rooms: 0-1, 0-2, 1-3, 2-3 (looped cavern network)
	_carve_corridor(tiles, centers[0], centers[1])
	_carve_corridor(tiles, centers[0], centers[2])
	_carve_corridor(tiles, centers[1], centers[3])
	_carve_corridor(tiles, centers[2], centers[3])

	# Place elevated tactical cavern ledges in Rooms 1, 2, 3
	for room_idx: int in [1, 2, 3]:
		var r: Rect2i = room_defs[room_idx]
		var lx: int = r.position.x + 1
		var ly: int = r.position.y + 1
		tiles[ly][lx] = {
			"tile_id": "cavern_ledge",
			"biome": "underground_cavern",
			"elevation": 1 if room_idx != 3 else 2,
			"explored": false,
		}
		if lx + 1 < r.position.x + r.size.x - 1:
			tiles[ly][lx + 1] = {
				"tile_id": "cavern_ledge",
				"biome": "underground_cavern",
				"elevation": 1,
				"explored": false,
			}

	# Place stairs up in Room 0 center
	var stairs_up_pos: Vector2i = centers[0]
	tiles[stairs_up_pos.y][stairs_up_pos.x]["tile_id"] = "dungeon_stairs_up"
	tiles[stairs_up_pos.y][stairs_up_pos.x]["elevation"] = 0

	# Place reward treasure chest in Room 3 center
	var chest_pos: Vector2i = centers[3]
	tiles[chest_pos.y][chest_pos.x]["tile_id"] = "treasure_chest"
	tiles[chest_pos.y][chest_pos.x]["elevation"] = 0
	tiles[chest_pos.y][chest_pos.x]["chest_looted"] = false

	# Place Iron, Silver, and Mithril ore veins on room perimeters (non-corridor walls)
	var required_ores: Array[String] = ["iron", "iron", "silver", "silver", "mithril"]
	var ore_candidates: Array[Vector2i] = []
	for room_idx: int in [1, 2, 3]:
		var r: Rect2i = room_defs[room_idx]
		for x: int in range(r.position.x, r.position.x + r.size.x):
			var top_pos: Vector2i = Vector2i(x, r.position.y - 1)
			var bot_pos: Vector2i = Vector2i(x, r.position.y + r.size.y)
			if _is_valid_ore_wall(tiles, top_pos):
				ore_candidates.append(top_pos)
			if _is_valid_ore_wall(tiles, bot_pos):
				ore_candidates.append(bot_pos)
		for y: int in range(r.position.y, r.position.y + r.size.y):
			var left_pos: Vector2i = Vector2i(r.position.x - 1, y)
			var right_pos: Vector2i = Vector2i(r.position.x + r.size.x, y)
			if _is_valid_ore_wall(tiles, left_pos):
				ore_candidates.append(left_pos)
			if _is_valid_ore_wall(tiles, right_pos):
				ore_candidates.append(right_pos)

	# Deterministically pick distinct ore wall positions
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
			"biome": "underground_cavern",
			"elevation": 0,
			"ore_material": required_ores[i],
			"explored": false,
		}

	# Spawn tougher enemies in Rooms 1, 2, 3 (keeping Room 0 entry safe on arrival)
	var entities: Array[Dictionary] = []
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
	var occupied: Dictionary = {stairs_up_pos: true, chest_pos: true}
	var uid_counter: int = 1
	for sp: Dictionary in spawn_plan:
		var r_idx: int = int(sp["room"])
		var c: Vector2i = centers[r_idx]
		var target_pos: Vector2i = c + (sp["offset"] as Vector2i)
		if occupied.has(target_pos) or not _is_walkable_cavern_tile(tiles, target_pos):
			target_pos = _find_free_tile_in_room(tiles, room_defs[r_idx], occupied)
		if target_pos.x >= 0:
			occupied[target_pos] = true
			var ent: Dictionary = create_enemy_entity(
				registry,
				String(sp["enemy_id"]),
				target_pos,
				"dungeon_enemy_%d" % uid_counter
			)
			if not ent.is_empty():
				entities.append(ent)
				uid_counter += 1

	return {
		"width": WIDTH,
		"height": HEIGHT,
		"tiles": tiles,
		"rooms": rooms,
		"stairs_up_pos": stairs_up_pos,
		"chest_pos": chest_pos,
		"entities": entities,
	}


static func _carve_corridor(tiles: Array[Array], from_pos: Vector2i, to_pos: Vector2i) -> void:
	var cur: Vector2i = from_pos
	while cur.x != to_pos.x:
		tiles[cur.y][cur.x] = {
			"tile_id": "cavern_floor",
			"biome": "underground_cavern",
			"elevation": 0,
			"explored": false,
		}
		cur.x += 1 if to_pos.x > cur.x else -1
	while cur.y != to_pos.y:
		tiles[cur.y][cur.x] = {
			"tile_id": "cavern_floor",
			"biome": "underground_cavern",
			"elevation": 0,
			"explored": false,
		}
		cur.y += 1 if to_pos.y > cur.y else -1
	tiles[to_pos.y][to_pos.x] = {
		"tile_id": "cavern_floor",
		"biome": "underground_cavern",
		"elevation": 0,
		"explored": false,
	}


static func _is_valid_ore_wall(tiles: Array[Array], pos: Vector2i) -> bool:
	if pos.x < 1 or pos.x >= WIDTH - 1 or pos.y < 1 or pos.y >= HEIGHT - 1:
		return false
	return String((tiles[pos.y][pos.x] as Dictionary).get("tile_id", "")) == "cavern_wall"


static func _is_walkable_cavern_tile(tiles: Array[Array], pos: Vector2i) -> bool:
	if pos.x < 0 or pos.x >= WIDTH or pos.y < 0 or pos.y >= HEIGHT:
		return false
	var tid: String = String((tiles[pos.y][pos.x] as Dictionary).get("tile_id", ""))
	return tid == "cavern_floor" or tid == "cavern_ledge"


static func _find_free_tile_in_room(tiles: Array[Array], r: Rect2i, occupied: Dictionary) -> Vector2i:
	for y: int in range(r.position.y, r.position.y + r.size.y):
		for x: int in range(r.position.x, r.position.x + r.size.x):
			var p: Vector2i = Vector2i(x, y)
			if not occupied.has(p) and _is_walkable_cavern_tile(tiles, p):
				return p
	return Vector2i(-1, -1)
