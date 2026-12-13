extends RefCounted

## Behavioral TDD tests for Ticket #28: Multi-Floor Dungeon Core, Lazy Generation & Legacy Save Migration.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const DungeonGeneratorScript := preload("res://scripts/sim/DungeonGenerator.gd")
const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const SaveSystemScript := preload("res://scripts/sim/SaveSystem.gd")
const MainSceneRes := preload("res://scenes/Main.tscn")


func test_01_dungeon_catalog_and_stairs_down_tile_loaded(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	if not reg.load_all():
		return "DataRegistry.load_all() failed"

	var dungeons: Dictionary = reg.call("get_dungeons") as Dictionary
	if not dungeons.has("underground_cavern"):
		return "DataRegistry missing 'underground_cavern' in dungeons catalog"

	var cavern: Dictionary = reg.call("get_dungeon", "underground_cavern") as Dictionary
	if String(cavern.get("display_name", "")) != "Underground Cavern":
		return "Expected display_name 'Underground Cavern', got '%s'" % String(cavern.get("display_name", ""))
	if String(cavern.get("reset_policy", "")) != "on_clear":
		return "Expected reset_policy 'on_clear', got '%s'" % String(cavern.get("reset_policy", ""))

	var floors_var: Variant = cavern.get("floors", [])
	if not (floors_var is Array) or (floors_var as Array).size() != 3:
		return "Expected 3 ordered floors in underground_cavern, got %s" % str(floors_var)

	var expected_names: Array[String] = ["Shallow Cavern", "Deep Mines", "Abyssal Sanctum"]
	var floors: Array = floors_var as Array
	for i: int in range(3):
		var f: Dictionary = floors[i] as Dictionary
		var depth: int = i + 1
		if int(f.get("depth", 0)) != depth:
			return "Floor %d expected depth %d, got %d" % [i, depth, int(f.get("depth", 0))]
		if String(f.get("name", "")) != expected_names[i]:
			return "Floor %d expected name '%s', got '%s'" % [depth, expected_names[i], String(f.get("name", ""))]
		for req_key: String in [
			"biome", "width", "height", "ambient_tint",
			"enemy_pool", "enemy_count", "ore_veins", "chest_tier", "layout_type", "boss_id",
		]:
			if not f.has(req_key):
				return "Floor %d missing required metadata key '%s'" % [depth, req_key]
		if reg.get_biome(String(f.get("biome", ""))).is_empty():
			return "Floor %d references unknown biome '%s'" % [depth, String(f.get("biome", ""))]
		var floor_lookup: Dictionary = reg.call("get_dungeon_floor", "underground_cavern", depth) as Dictionary
		if String(floor_lookup.get("name", "")) != expected_names[i]:
			return "get_dungeon_floor('underground_cavern', %d) returned wrong floor" % depth

	var stairs_down: Dictionary = reg.get_tile_def("dungeon_stairs_down")
	if stairs_down.is_empty():
		return "Missing tile definition 'dungeon_stairs_down' in data/tiles.json"
	if not bool(stairs_down.get("walkable", false)):
		return "'dungeon_stairs_down' tile must be walkable"
	var tex_path: String = String(stairs_down.get("texture", ""))
	if tex_path.is_empty() or not ResourceLoader.exists(tex_path):
		return "'dungeon_stairs_down' texture missing on disk: '%s'" % tex_path

	return "OK"


func _is_reachable_bfs(tiles: Array, width: int, height: int, reg: Object, start: Vector2i, goal: Vector2i, adjacent_ok: bool = false) -> bool:
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == goal:
			return true
		if adjacent_ok and absi(cur.x - goal.x) + absi(cur.y - goal.y) == 1:
			return true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			if nxt.x < 0 or nxt.x >= width or nxt.y < 0 or nxt.y >= height or visited.has(nxt):
				continue
			var tid: String = String((tiles[nxt.y][nxt.x] as Dictionary).get("tile_id", ""))
			if reg.is_tile_walkable(tid):
				visited[nxt] = true
				queue.append(nxt)
	return false


func test_02_dungeon_generator_multi_floor_stairs_and_reachability(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	reg.load_all()
	var cavern: Dictionary = reg.get_dungeon("underground_cavern")
	var floors: Array = cavern.get("floors", []) as Array

	for idx: int in range(floors.size()):
		var fdef: Dictionary = floors[idx] as Dictionary
		var depth: int = int(fdef.get("depth", idx + 1))
		var has_deeper: bool = idx < floors.size() - 1
		var gen: Dictionary = DungeonGeneratorScript.generate_floor(12345, reg, cavern, fdef, has_deeper)
		var w: int = int(gen.get("width", 0))
		var h: int = int(gen.get("height", 0))
		if w != int(fdef.get("width", 20)) or h != int(fdef.get("height", 20)):
			return "Depth %d expected %dx%d, got %dx%d" % [depth, int(fdef.get("width", 20)), int(fdef.get("height", 20)), w, h]

		var tiles: Array = gen.get("tiles", []) as Array
		var rooms: Array = gen.get("rooms", []) as Array
		if rooms.size() < 2:
			return "Depth %d expected >= 2 rooms, got %d" % [depth, rooms.size()]

		var up_pos: Vector2i = gen.get("stairs_up_pos", Vector2i(-1, -1))
		if up_pos.x < 0 or String((tiles[up_pos.y][up_pos.x] as Dictionary).get("tile_id", "")) != "dungeon_stairs_up":
			return "Depth %d missing dungeon_stairs_up at stairs_up_pos %s" % [depth, str(up_pos)]

		var down_pos: Vector2i = gen.get("stairs_down_pos", Vector2i(-1, -1))
		var chest_pos: Vector2i = gen.get("chest_pos", Vector2i(-1, -1))
		if has_deeper:
			if down_pos.x < 0 or String((tiles[down_pos.y][down_pos.x] as Dictionary).get("tile_id", "")) != "dungeon_stairs_down":
				return "Depth %d missing dungeon_stairs_down at stairs_down_pos %s" % [depth, str(down_pos)]
			if down_pos == up_pos or down_pos == chest_pos:
				return "Depth %d stairs_down_pos overlaps stairs_up_pos or chest_pos" % depth
			if not _is_reachable_bfs(tiles, w, h, reg, up_pos, down_pos, false):
				return "Depth %d stairs_down_pos %s not reachable from stairs_up_pos %s" % [depth, str(down_pos), str(up_pos)]
			# Verify stairs_down is in the far room (last room)
			var far_room: Dictionary = rooms[rooms.size() - 1] as Dictionary
			var rx: int = int(far_room["x"])
			var ry: int = int(far_room["y"])
			var rw: int = int(far_room["w"])
			var rh: int = int(far_room["h"])
			if down_pos.x < rx or down_pos.x >= rx + rw or down_pos.y < ry or down_pos.y >= ry + rh:
				return "Depth %d stairs_down_pos %s not inside far room (%d,%d %dx%d)" % [depth, str(down_pos), rx, ry, rw, rh]
		else:
			if down_pos != Vector2i(-1, -1):
				return "Bottom floor Depth %d should have stairs_down_pos (-1,-1), got %s" % [depth, str(down_pos)]

		if chest_pos.x >= 0:
			if not _is_reachable_bfs(tiles, w, h, reg, up_pos, chest_pos, true):
				return "Depth %d chest_pos %s not reachable from stairs_up_pos %s" % [depth, str(chest_pos), str(up_pos)]

	return "OK"


func _find_walkable_adjacent(session: Object, center: Vector2i) -> Vector2i:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var p: Vector2i = center + d
		if session.is_in_bounds(p):
			var tid: String = String(session.get_tile(p).get("tile_id", ""))
			if tid == "cavern_floor" or tid == "cavern_ledge" or tid == "dungeon_stairs_up" or tid == "dungeon_stairs_down":
				return p
	return center


func test_03_lazy_generation_multi_floor_traversal_and_persistence(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# 1. Lazy generation: fresh game should only have overworld generated
	var initial_maps: Array = session.call("get_generated_map_ids") as Array
	if initial_maps.size() != 1 or String(initial_maps[0]) != "overworld":
		return "Expected only ['overworld'] generated at new game, got %s" % str(initial_maps)
	if bool(session.is_in_dungeon()):
		return "Fresh session should not be in dungeon"

	# 2. Descend Overworld -> Depth 1 (generates Depth 1 lazily, not Depth 2/3)
	var entrance: Vector2i = session.get_dungeon_entrance_pos()
	session.set_player_pos_for_test(entrance)
	var d1_res: Dictionary = session.descend_dungeon()
	if not bool(d1_res.get("ok", false)):
		return "Failed to descend into Depth 1: %s" % str(d1_res)
	if not bool(session.is_in_dungeon()):
		return "Expected is_in_dungeon() == true on Depth 1"
	if String(session.call("get_active_dungeon_id")) != "underground_cavern":
		return "Expected active_dungeon_id 'underground_cavern', got '%s'" % String(session.call("get_active_dungeon_id"))
	if int(session.call("get_active_dungeon_depth")) != 1:
		return "Expected depth 1, got %d" % int(session.call("get_active_dungeon_depth"))
	if String(session.call("get_active_floor_name")) != "Shallow Cavern":
		return "Expected floor name 'Shallow Cavern', got '%s'" % String(session.call("get_active_floor_name"))
	var maps_after_d1: Array = session.call("get_generated_map_ids") as Array
	if maps_after_d1.size() != 2:
		return "Expected exactly 2 maps after descending to Depth 1 (lazy gen), got %s" % str(maps_after_d1)

	# Mutate Depth 1: mine an ore vein, open chest, kill/clear an enemy
	var pick: Dictionary = session.create_item("pickaxe", "steel", "normal")
	session.add_item_to_inventory(pick)
	var d1_ore_pos: Vector2i = Vector2i(-1, -1)
	var d1_size: Vector2i = session.get_map_size()
	for y: int in range(d1_size.y):
		for x: int in range(d1_size.x):
			var t: Dictionary = session.get_tile(Vector2i(x, y))
			if String(t.get("tile_id", "")) == "ore_vein" and String(t.get("ore_material", "")) == "iron":
				d1_ore_pos = Vector2i(x, y)
				break
		if d1_ore_pos.x >= 0:
			break
	if d1_ore_pos.x < 0:
		return "Could not find iron ore_vein on Depth 1"
	session.set_player_pos_for_test(_find_walkable_adjacent(session, d1_ore_pos))
	var mine_res: Dictionary = session.mine_tile(d1_ore_pos)
	if not bool(mine_res.get("ok", false)):
		return "Failed to mine ore on Depth 1: %s" % str(mine_res)

	var d1_chest_pos: Vector2i = session.get_dungeon_chest_pos()
	session.set_player_pos_for_test(_find_walkable_adjacent(session, d1_chest_pos))
	var chest_res: Dictionary = session.open_treasure_chest(d1_chest_pos)
	if not bool(chest_res.get("ok", false)):
		return "Failed to open Depth 1 chest: %s" % str(chest_res)

	# 3. Descend Depth 1 -> Depth 2 via stairs down
	var d1_stairs_down: Vector2i = session.call("get_dungeon_stairs_down_pos") as Vector2i
	if d1_stairs_down.x < 0:
		return "Depth 1 missing stairs_down_pos"
	session.set_player_pos_for_test(d1_stairs_down)
	var d2_res: Dictionary = session.descend_dungeon()
	if not bool(d2_res.get("ok", false)):
		return "Failed to descend Depth 1 -> Depth 2: %s" % str(d2_res)
	if not bool(session.is_in_dungeon()) or int(session.call("get_active_dungeon_depth")) != 2:
		return "Expected Depth 2 after descending from Depth 1"
	if String(session.call("get_active_floor_name")) != "Deep Mines":
		return "Expected floor name 'Deep Mines', got '%s'" % String(session.call("get_active_floor_name"))
	var maps_after_d2: Array = session.call("get_generated_map_ids") as Array
	if maps_after_d2.size() != 3:
		return "Expected 3 maps after descending to Depth 2 (Depth 3 still lazy), got %s" % str(maps_after_d2)

	# Open Depth 2 chest to test Depth 2 persistence too
	var d2_chest_pos: Vector2i = session.get_dungeon_chest_pos()
	session.set_player_pos_for_test(_find_walkable_adjacent(session, d2_chest_pos))
	var d2_chest_res: Dictionary = session.open_treasure_chest(d2_chest_pos)
	if not bool(d2_chest_res.get("ok", false)):
		return "Failed to open Depth 2 chest: %s" % str(d2_chest_res)

	# 4. Descend Depth 2 -> Depth 3 via interact() on stairs_down
	var d2_stairs_down: Vector2i = session.call("get_dungeon_stairs_down_pos") as Vector2i
	if d2_stairs_down.x < 0:
		return "Depth 2 missing stairs_down_pos"
	session.set_player_pos_for_test(d2_stairs_down)
	var d3_res: Dictionary = session.interact()
	if not bool(d3_res.get("ok", false)) or int(session.call("get_active_dungeon_depth")) != 3:
		return "Expected interact() on Depth 2 stairs_down to descend to Depth 3: %s" % str(d3_res)
	if String(session.call("get_active_floor_name")) != "Abyssal Sanctum":
		return "Expected floor name 'Abyssal Sanctum', got '%s'" % String(session.call("get_active_floor_name"))
	var d3_no_down: Dictionary = session.descend_dungeon()
	if bool(d3_no_down.get("ok", false)):
		return "Should not be able to descend past bottom floor Depth 3"

	# 5. Ascend Depth 3 -> Depth 2 -> Depth 1 -> Overworld and verify persistence
	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	var up_to_2: Dictionary = session.ascend_dungeon()
	if not bool(up_to_2.get("ok", false)) or int(session.call("get_active_dungeon_depth")) != 2:
		return "Failed to ascend Depth 3 -> Depth 2: %s" % str(up_to_2)
	if session.get_player_pos() != d2_stairs_down:
		return "Expected player to arrive at Depth 2 stairs_down_pos %s, got %s" % [str(d2_stairs_down), str(session.get_player_pos())]
	if String(session.get_tile(d2_chest_pos).get("tile_id", "")) != "treasure_chest_open":
		return "Depth 2 did not preserve opened chest after visiting Depth 3"

	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	var up_to_1: Dictionary = session.ascend_dungeon()
	if not bool(up_to_1.get("ok", false)) or int(session.call("get_active_dungeon_depth")) != 1:
		return "Failed to ascend Depth 2 -> Depth 1: %s" % str(up_to_1)
	if session.get_player_pos() != d1_stairs_down:
		return "Expected player to arrive at Depth 1 stairs_down_pos %s, got %s" % [str(d1_stairs_down), str(session.get_player_pos())]
	if String(session.get_tile(d1_ore_pos).get("tile_id", "")) != "cavern_floor":
		return "Depth 1 did not preserve mined ore vein"
	if String(session.get_tile(d1_chest_pos).get("tile_id", "")) != "treasure_chest_open":
		return "Depth 1 did not preserve opened chest"
	if not bool(session.is_tile_explored(d1_ore_pos)):
		return "Depth 1 did not preserve Fog of War explored state"

	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	var up_to_ow: Dictionary = session.ascend_dungeon()
	if not bool(up_to_ow.get("ok", false)) or bool(session.is_in_dungeon()):
		return "Failed to ascend Depth 1 -> Overworld: %s" % str(up_to_ow)
	if session.get_player_pos() != entrance:
		return "Expected player at overworld dungeon entrance %s, got %s" % [str(entrance), str(session.get_player_pos())]

	return "OK"


func test_04_party_companions_mounts_and_symbiotes_travel_across_floors(_tree: SceneTree) -> String:
	# Part A: Mount (Homestead Goat) + Host Symbiote (Homestead Chicken) travel across Overworld <-> Depth 1 <-> Depth 2
	var session: Object = GameSessionScript.new()
	session.start_new_game(24680)

	var r_goat: Dictionary = session.recruit_companion("homestead_goat")
	var r_chick: Dictionary = session.recruit_companion("homestead_chicken")
	if not bool(r_goat.get("ok", false)) or not bool(r_chick.get("ok", false)):
		return "Failed to recruit Mount and Symbiote"

	var m_res: Dictionary = session.mount_companion("homestead_goat")
	var h_res: Dictionary = session.toggle_host()
	if not bool(m_res.get("ok", false)) or not bool(h_res.get("ok", false)):
		return "Failed to bond Mount and Host Symbiote: mount=%s host=%s" % [str(m_res), str(h_res)]

	# Descend Overworld -> Depth 1 -> Depth 2
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	if not bool(session.descend_dungeon().get("ok", false)):
		return "Failed to descend to Depth 1 with bonded party"
	var p1: Vector2i = session.get_player_pos()
	if (session.get_mounted_companion().get("pos", Vector2i(-1, -1)) as Vector2i) != p1:
		return "Mounted companion did not sync pos on Depth 1"
	if (session.get_hosted_companion().get("pos", Vector2i(-1, -1)) as Vector2i) != p1:
		return "Hosted Symbiote did not sync pos on Depth 1"

	session.set_player_pos_for_test(session.call("get_dungeon_stairs_down_pos") as Vector2i)
	if not bool(session.descend_dungeon().get("ok", false)):
		return "Failed to descend to Depth 2 with bonded party"
	var p2: Vector2i = session.get_player_pos()
	if (session.get_mounted_companion().get("pos", Vector2i(-1, -1)) as Vector2i) != p2:
		return "Mount pos out of sync on Depth 2"
	if (session.get_hosted_companion().get("pos", Vector2i(-1, -1)) as Vector2i) != p2:
		return "Host Symbiote pos out of sync on Depth 2"

	# Ascend Depth 2 -> Depth 1 -> Overworld
	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	if not bool(session.ascend_dungeon().get("ok", false)):
		return "Failed to ascend Depth 2 -> Depth 1 with bonded party"
	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	if not bool(session.ascend_dungeon().get("ok", false)):
		return "Failed to ascend Depth 1 -> Overworld with bonded party"
	var ow_p: Vector2i = session.get_player_pos()
	if (session.get_mounted_companion().get("pos", Vector2i(-1, -1)) as Vector2i) != ow_p:
		return "Mount pos out of sync after returning to Overworld"
	if (session.get_hosted_companion().get("pos", Vector2i(-1, -1)) as Vector2i) != ow_p:
		return "Host Symbiote pos out of sync after returning to Overworld"

	# Part B: Non-bonded Companion (Loyal Hound) + Mount (Homestead Goat) reposition cleanly with no duplicates
	var s2: Object = GameSessionScript.new()
	s2.start_new_game(24681)
	if not bool(s2.recruit_companion("loyal_hound").get("ok", false)) or not bool(s2.recruit_companion("homestead_goat").get("ok", false)):
		return "Failed to recruit Loyal Hound and Homestead Goat"
	if not bool(s2.mount_companion("homestead_goat").get("ok", false)):
		return "Failed to mount Homestead Goat in Part B"

	s2.set_player_pos_for_test(s2.get_dungeon_entrance_pos())
	if not bool(s2.descend_dungeon().get("ok", false)):
		return "Part B failed to descend to Depth 1"
	s2.set_player_pos_for_test(s2.call("get_dungeon_stairs_down_pos") as Vector2i)
	if not bool(s2.descend_dungeon().get("ok", false)):
		return "Part B failed to descend to Depth 2"
	var p2b: Vector2i = s2.get_player_pos()
	var d2_party_ents: int = 0
	for ent: Dictionary in s2.get_entities():
		if String(ent.get("kind", "")) == "party_companion":
			d2_party_ents += 1
			var epos: Vector2i = ent.get("pos", Vector2i(-1, -1)) as Vector2i
			if absi(epos.x - p2b.x) + absi(epos.y - p2b.y) > 4:
				return "Non-bonded companion too far from player on Depth 2: %s vs %s" % [str(epos), str(p2b)]
	if d2_party_ents != 1:
		return "Expected exactly 1 non-bonded party_companion entity on Depth 2 (Loyal Hound), got %d" % d2_party_ents

	s2.set_player_pos_for_test(s2.get_dungeon_stairs_up_pos())
	if not bool(s2.ascend_dungeon().get("ok", false)):
		return "Part B failed to ascend Depth 2 -> Depth 1"
	var d1_party_ents: int = 0
	for ent: Dictionary in s2.get_entities():
		if String(ent.get("kind", "")) == "party_companion":
			d1_party_ents += 1
	if d1_party_ents != 1:
		return "Expected exactly 1 non-bonded party_companion on Depth 1 after ascent, got %d" % d1_party_ents

	return "OK"


func test_05_dungeon_blocks_overworld_structure_placement(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(54321)
	session.add_item_to_inventory(session.create_item("wood_plank", "wood", "normal", 20))
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 20))
	session.add_item_to_inventory(session.create_item("stone", "stone", "normal", 20))

	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	if not bool(session.descend_dungeon().get("ok", false)):
		return "Failed to descend to Depth 1"

	for expected_depth: int in [1, 2, 3]:
		if int(session.call("get_active_dungeon_depth")) != expected_depth:
			return "Expected Depth %d for build-block check" % expected_depth
		var adj: Vector2i = _find_walkable_adjacent(session, session.get_player_pos())
		var can_res: Dictionary = session.can_place_structure("wood_floor", adj)
		if bool(can_res.get("ok", false)) or String(can_res.get("reason", "")) != "in_dungeon":
			return "Depth %d must block can_place_structure with reason 'in_dungeon', got %s" % [expected_depth, str(can_res)]
		var place_res: Dictionary = session.place_structure("wood_floor", adj)
		if bool(place_res.get("ok", false)) or String(place_res.get("reason", "")) != "in_dungeon":
			return "Depth %d must block place_structure with reason 'in_dungeon', got %s" % [expected_depth, str(place_res)]
		if expected_depth < 3:
			session.set_player_pos_for_test(session.call("get_dungeon_stairs_down_pos") as Vector2i)
			if not bool(session.descend_dungeon().get("ok", false)):
				return "Failed to descend from Depth %d to %d" % [expected_depth, expected_depth + 1]

	return "OK"


func test_06_save_load_preserves_multi_floor_metadata_and_state(_tree: SceneTree) -> String:
	var save_path: String = "user://test_ticket28_multifloor_save.json"
	SaveSystemScript.delete_save_file(save_path)

	var orig: Object = GameSessionScript.new()
	orig.start_new_game(77777)
	orig.set_player_pos_for_test(orig.get_dungeon_entrance_pos())
	if not bool(orig.descend_dungeon().get("ok", false)):
		return "Failed to descend to Depth 1"
	var d1_chest: Vector2i = orig.get_dungeon_chest_pos()
	orig.set_player_pos_for_test(_find_walkable_adjacent(orig, d1_chest))
	orig.open_treasure_chest(d1_chest)

	orig.set_player_pos_for_test(orig.get_dungeon_stairs_down_pos())
	if not bool(orig.descend_dungeon().get("ok", false)):
		return "Failed to descend to Depth 2"
	var d2_up: Vector2i = orig.get_dungeon_stairs_up_pos()
	var d2_down: Vector2i = orig.get_dungeon_stairs_down_pos()
	var d2_chest: Vector2i = orig.get_dungeon_chest_pos()
	var d2_map_id: String = orig.get_active_map_id()

	var save_res: Dictionary = orig.save_to_file(save_path)
	if not bool(save_res.get("ok", false)):
		return "save_to_file failed: %s" % str(save_res)

	var load_res: Dictionary = GameSessionScript.load_session_from_file(save_path)
	SaveSystemScript.delete_save_file(save_path)
	if not bool(load_res.get("ok", false)):
		return "load_session_from_file failed: %s" % str(load_res)
	var loaded: Object = load_res["session"]

	if not bool(loaded.is_in_dungeon()):
		return "Loaded session should be in dungeon"
	if loaded.get_active_map_id() != d2_map_id:
		return "Loaded active_map_id mismatch: %s vs %s" % [loaded.get_active_map_id(), d2_map_id]
	if loaded.get_active_dungeon_id() != "underground_cavern":
		return "Loaded dungeon_id mismatch: '%s'" % loaded.get_active_dungeon_id()
	if loaded.get_active_dungeon_depth() != 2:
		return "Loaded depth mismatch: %d" % loaded.get_active_dungeon_depth()
	if loaded.get_active_floor_name() != "Deep Mines":
		return "Loaded floor_name mismatch: '%s'" % loaded.get_active_floor_name()
	if loaded.get_dungeon_stairs_up_pos() != d2_up or loaded.get_dungeon_stairs_down_pos() != d2_down or loaded.get_dungeon_chest_pos() != d2_chest:
		return "Loaded Depth 2 landmark positions mismatch"

	# Ascend from Depth 2 -> Depth 1 in loaded session and confirm Depth 1 chest stayed opened
	loaded.set_player_pos_for_test(loaded.get_dungeon_stairs_up_pos())
	var up_res: Dictionary = loaded.ascend_dungeon()
	if not bool(up_res.get("ok", false)) or loaded.get_active_dungeon_depth() != 1:
		return "Loaded session failed to ascend Depth 2 -> Depth 1: %s" % str(up_res)
	if String(loaded.get_tile(d1_chest).get("tile_id", "")) != "treasure_chest_open":
		return "Loaded session lost Depth 1 opened chest state"

	return "OK"


func test_07_legacy_v20_dungeon_save_migration(_tree: SceneTree) -> String:
	# Construct a realistic legacy v2.0 save payload where maps has "overworld" and "dungeon"
	# with NO multi-floor metadata and NO dungeon_stairs_down tile.
	var base: Object = GameSessionScript.new()
	base.start_new_game(31415)
	base.set_player_pos_for_test(base.get_dungeon_entrance_pos())
	base.descend_dungeon()
	var payload: Dictionary = base.to_save_dict()

	var maps: Dictionary = payload["maps"] as Dictionary
	var d1_key: String = base.get_active_map_id()
	var d1_raw: Dictionary = (maps[d1_key] as Dictionary).duplicate(true)
	# Strip all new multi-floor metadata keys and remove dungeon_stairs_down tile to simulate v2.0 save
	var legacy_dungeon: Dictionary = {
		"width": d1_raw["width"],
		"height": d1_raw["height"],
		"tiles": d1_raw["tiles"],
		"entities": d1_raw["entities"],
	}
	var ltiles: Array = legacy_dungeon["tiles"] as Array
	for y: int in range(ltiles.size()):
		var row: Array = ltiles[y] as Array
		for x: int in range(row.size()):
			var t: Dictionary = row[x] as Dictionary
			if String(t.get("tile_id", "")) == "dungeon_stairs_down":
				t["tile_id"] = "cavern_floor"
	maps.erase(d1_key)
	maps["dungeon"] = legacy_dungeon
	(payload["world"] as Dictionary)["active_map_id"] = "dungeon"
	(payload["summary"] as Dictionary)["active_map_id"] = "dungeon"

	var migrated: Object = GameSessionScript.new()
	var load_res: Dictionary = migrated.from_save_dict(payload)
	if not bool(load_res.get("ok", false)):
		return "Legacy v2.0 save failed to load: %s" % str(load_res)
	if not bool(migrated.is_in_dungeon()):
		return "Migrated legacy dungeon save should be in dungeon"
	if migrated.get_active_dungeon_id() != "underground_cavern" or migrated.get_active_dungeon_depth() != 1:
		return "Migrated legacy save expected underground_cavern depth 1, got %s depth %d" % [migrated.get_active_dungeon_id(), migrated.get_active_dungeon_depth()]
	var down_pos: Vector2i = migrated.get_dungeon_stairs_down_pos()
	if down_pos.x < 0 or String(migrated.get_tile(down_pos).get("tile_id", "")) != "dungeon_stairs_down":
		return "Legacy migration failed to place dungeon_stairs_down on Depth 1: %s" % str(down_pos)

	# Verify player can descend from migrated Depth 1 -> lazily generated Depth 2
	migrated.set_player_pos_for_test(down_pos)
	var desc_res: Dictionary = migrated.descend_dungeon()
	if not bool(desc_res.get("ok", false)) or migrated.get_active_dungeon_depth() != 2:
		return "Failed to descend to Depth 2 from migrated legacy save: %s" % str(desc_res)

	return "OK"


func test_08_minimap_header_and_markers_on_multi_floor_dungeon(tree: SceneTree) -> String:
	var main_scene: Node = MainSceneRes.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var session: Object = main_scene.call("get_session")
	var minimap: Control = main_scene.call("get_minimap_widget") as Control
	if session == null or minimap == null:
		main_scene.queue_free()
		return "Main scene missing session or minimap widget"

	var ow_header: String = String(minimap.call("get_header_text"))
	if ow_header != "Overworld":
		main_scene.queue_free()
		return "Expected Overworld minimap header 'Overworld', got '%s'" % ow_header

	# Descend to Depth 1
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	if not bool(session.descend_dungeon().get("ok", false)):
		main_scene.queue_free()
		return "Failed to descend to Depth 1"
	main_scene.call("_sync_all_views")

	var d1_header: String = String(minimap.call("get_header_text"))
	if d1_header != "Underground Cavern — Depth 1":
		main_scene.queue_free()
		return "Expected Depth 1 minimap header 'Underground Cavern — Depth 1', got '%s'" % d1_header

	# Explore far room so stairs_down and chest are visible/explored on minimap
	var d1_down: Vector2i = session.get_dungeon_stairs_down_pos()
	var d1_chest: Vector2i = session.get_dungeon_chest_pos()
	session.set_player_pos_for_test(d1_down)
	session.call("_recompute_visibility")
	main_scene.call("_sync_all_views")

	var snap1: Dictionary = minimap.call("get_snapshot") as Dictionary
	var markers: Array = snap1.get("markers", []) as Array
	var kinds: Dictionary = {}
	for m_var: Variant in markers:
		if m_var is Dictionary:
			var md: Dictionary = m_var as Dictionary
			kinds[String(md.get("kind", ""))] = md
	if not kinds.has("stairs_up") or not kinds.has("stairs_down") or not kinds.has("chest"):
		main_scene.queue_free()
		return "Expected distinct minimap markers for stairs_up, stairs_down, chest; got %s" % str(markers)
	if (kinds["stairs_up"] as Dictionary).get("color") == (kinds["stairs_down"] as Dictionary).get("color"):
		main_scene.queue_free()
		return "Stairs Up and Stairs Down markers must have distinct colors"
	if (kinds["chest"] as Dictionary).get("color") == (kinds["stairs_down"] as Dictionary).get("color"):
		main_scene.queue_free()
		return "Chest and Stairs Down markers must have distinct colors"

	# Open chest and verify unopened chest marker is removed
	session.set_player_pos_for_test(_find_walkable_adjacent(session, d1_chest))
	session.open_treasure_chest(d1_chest)
	main_scene.call("_sync_all_views")
	var snap_after_chest: Dictionary = minimap.call("get_snapshot") as Dictionary
	for m_var: Variant in (snap_after_chest.get("markers", []) as Array):
		if m_var is Dictionary and String((m_var as Dictionary).get("kind", "")) == "chest":
			main_scene.queue_free()
			return "Opened chest must not keep an unopened chest marker on Minimap"

	# Descend to Depth 2 and verify header updates
	session.set_player_pos_for_test(d1_down)
	if not bool(session.descend_dungeon().get("ok", false)):
		main_scene.queue_free()
		return "Failed to descend to Depth 2"
	main_scene.call("_sync_all_views")

	var d2_header: String = String(minimap.call("get_header_text"))
	if d2_header != "Underground Cavern — Depth 2":
		main_scene.queue_free()
		return "Expected Depth 2 minimap header 'Underground Cavern — Depth 2', got '%s'" % d2_header

	main_scene.queue_free()
	return "OK"
