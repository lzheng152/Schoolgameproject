class_name OverworldGenerator
extends RefCounted

## Deterministically generates a 30x30 two-biome overworld from a seed.

const WIDTH: int = 30
const HEIGHT: int = 30
const HOMESTEAD_CENTER: Vector2i = Vector2i(8, 12)


static func generate(world_seed: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world_seed

	var phase_a: float = rng.randf_range(0.0, TAU)
	var phase_b: float = rng.randf_range(0.0, TAU)
	var ridge_phase: float = rng.randf_range(0.0, TAU)

	var tiles: Array[Array] = []
	for y: int in range(HEIGHT):
		var row: Array[Dictionary] = []
		for x: int in range(WIDTH):
			var boundary: float = 16.0 + 3.0 * sin(float(y) * 0.28 + phase_a) + 1.5 * cos(float(y) * 0.65 + phase_b)
			var is_highland: bool = float(x) >= boundary
			var biome: String = "rocky_highlands" if is_highland else "meadow_forest"
			var elevation: int = 0
			var tile_id: String = "grass"
			var ore_material: String = ""

			if biome == "meadow_forest":
				elevation = 0
				var roll: float = rng.randf()
				if roll < 0.20:
					tile_id = "tree"
				elif roll < 0.25:
					tile_id = "wild_mushroom"
				elif roll < 0.35:
					tile_id = "forest_floor"
				elif roll < 0.45:
					tile_id = "meadow_flower"
				else:
					tile_id = "grass"
			else:
				var ridge_val: float = sin(float(x) * 0.45 + ridge_phase) + cos(float(y) * 0.4 + phase_a)
				elevation = 2 if ridge_val > 0.55 else 1
				var roll_h: float = rng.randf()
				if roll_h < 0.14:
					tile_id = "rock_wall"
					ore_material = "stone"
				elif roll_h < 0.24:
					tile_id = "ore_vein"
					var ore_roll: float = rng.randf()
					if elevation >= 2 and ore_roll < 0.08:
						ore_material = "mithril"
					elif elevation >= 2 and ore_roll < 0.28:
						ore_material = "silver"
					elif ore_roll < 0.62:
						ore_material = "copper"
					else:
						ore_material = "iron"
				elif elevation >= 2:
					tile_id = "highland_ridge"
				else:
					tile_id = "highland_ground"

			var tile_entry: Dictionary = {
				"tile_id": tile_id,
				"biome": biome,
				"elevation": elevation,
			}
			if not ore_material.is_empty():
				tile_entry["ore_material"] = ore_material
			row.append(tile_entry)
		tiles.append(row)

	# Carve freshwater pond in Lush Meadow/Forest (south-west quadrant)
	var pond_center: Vector2i = Vector2i(
		rng.randi_range(5, 10),
		rng.randi_range(20, 24)
	)
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var px: int = pond_center.x + dx
			var py: int = pond_center.y + dy
			if px <= 1 or px >= WIDTH - 2 or py <= 1 or py >= HEIGHT - 2:
				continue
			var dist_sq: float = float(dx * dx + dy * dy)
			if dist_sq <= 5.2:
				tiles[py][px] = {
					"tile_id": "water",
					"biome": "meadow_forest",
					"elevation": 0,
				}
			elif dist_sq <= 9.5 and tiles[py][px]["tile_id"] == "tree":
				tiles[py][px]["tile_id"] = "grass"

	# Carve starter homestead clearing (5x5 walkable area)
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var hx: int = HOMESTEAD_CENTER.x + dx
			var hy: int = HOMESTEAD_CENTER.y + dy
			tiles[hy][hx] = {
				"tile_id": "homestead_dirt",
				"biome": "meadow_forest",
				"elevation": 0,
			}

	var camp_mat_pos: Vector2i = HOMESTEAD_CENTER + Vector2i(-1, -1)
	tiles[camp_mat_pos.y][camp_mat_pos.x]["tile_id"] = "camp_mat"

	var goat_pos: Vector2i = HOMESTEAD_CENTER + Vector2i(1, -1)

	# Place dungeon entrance in Rocky Highlands (reachable clearing)
	var dungeon_pos: Vector2i = Vector2i(
		rng.randi_range(22, 26),
		rng.randi_range(8, 20)
	)
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var ddx: int = dungeon_pos.x + dx
			var ddy: int = dungeon_pos.y + dy
			tiles[ddy][ddx] = {
				"tile_id": "highland_ground",
				"biome": "rocky_highlands",
				"elevation": 1,
			}
	tiles[dungeon_pos.y][dungeon_pos.x] = {
		"tile_id": "dungeon_entrance",
		"biome": "rocky_highlands",
		"elevation": 1,
	}

	# Ensure at least one clear east-west path connects homestead to Rocky Highlands
	var path_y: int = HOMESTEAD_CENTER.y
	for px: int in range(HOMESTEAD_CENTER.x + 2, dungeon_pos.x + 1):
		var cur: Dictionary = tiles[path_y][px]
		if cur["tile_id"] in ["tree", "water", "rock_wall", "ore_vein"]:
			cur["tile_id"] = "grass" if cur["biome"] == "meadow_forest" else "highland_ground"
	var step_y: int = 1 if dungeon_pos.y >= path_y else -1
	var cy: int = path_y
	while cy != dungeon_pos.y:
		var cur_v: Dictionary = tiles[cy][dungeon_pos.x]
		if cur_v["tile_id"] in ["tree", "water", "rock_wall", "ore_vein"]:
			cur_v["tile_id"] = "grass" if cur_v["biome"] == "meadow_forest" else "highland_ground"
		cy += step_y

	var entities: Array[Dictionary] = [
		{
			"id": "homestead_goat",
			"display_name": "Homestead Goat",
			"kind": "npc_animal",
			"pos": goat_pos,
			"blocking": true,
			"sprite": "res://assets/sprites/homestead_goat.png",
		},
		{
			"id": "homestead_chicken",
			"display_name": "Homestead Chicken",
			"kind": "npc_animal",
			"pos": HOMESTEAD_CENTER + Vector2i(2, -2),
			"blocking": true,
			"sprite": "res://assets/sprites/homestead_chicken.png",
		},
		{
			"id": "loyal_hound",
			"display_name": "Loyal Hound",
			"kind": "npc_companion",
			"pos": HOMESTEAD_CENTER + Vector2i(-2, 2),
			"blocking": true,
			"sprite": "res://assets/sprites/loyal_hound.png",
		},
		{
			"id": "putit_pet",
			"display_name": "Putit Pet",
			"kind": "npc_companion",
			"pos": HOMESTEAD_CENTER + Vector2i(2, 2),
			"blocking": true,
			"sprite": "res://assets/sprites/putit_pet.png",
		},
	]

	return {
		"width": WIDTH,
		"height": HEIGHT,
		"tiles": tiles,
		"player_start": HOMESTEAD_CENTER,
		"camp_mat_pos": camp_mat_pos,
		"dungeon_entrance_pos": dungeon_pos,
		"pond_center": pond_center,
		"entities": entities,
	}
