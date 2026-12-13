extends RefCounted

## Behavioral TDD tests for Ticket #29: Depth 2-3 Escalation, Deep Enemies,
## Richer Veins, Boss Sanctum Layout, and Per-Floor Ambient Tints.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const DungeonGeneratorScript := preload("res://scripts/sim/DungeonGenerator.gd")
const EnemyAIScript := preload("res://scripts/sim/EnemyAI.gd")
const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const SaveSystemScript := preload("res://scripts/sim/SaveSystem.gd")
const MainSceneRes := preload("res://scenes/Main.tscn")


func test_01_deep_enemies_catalog_sprites_and_ranged_ai(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	if not reg.load_all():
		return "DataRegistry.load_all() failed"

	# 1. Verify both new deep enemies exist with valid stats, loot, and 32x32 PNG sprites
	for eid: String in ["obsidian_stalker", "bone_archer"]:
		var edef: Dictionary = reg.get_enemy(eid)
		if edef.is_empty():
			return "Missing deep enemy '%s' in data/enemies.json" % eid
		if int(edef.get("max_hp", 0)) < 40:
			return "Deep enemy '%s' max_hp too low: %d" % [eid, int(edef.get("max_hp", 0))]
		var loot: Array = edef.get("loot_table", []) as Array
		if loot.is_empty():
			return "Deep enemy '%s' missing loot_table entries" % eid
		var spath: String = String(edef.get("sprite", ""))
		if spath.is_empty() or not ResourceLoader.exists(spath):
			return "Deep enemy '%s' sprite missing: '%s'" % [eid, spath]
		var abs_path: String = ProjectSettings.globalize_path(spath)
		var img: Image = Image.load_from_file(abs_path)
		if img == null or img.is_empty() or img.get_width() != 32 or img.get_height() != 32:
			return "Deep enemy '%s' sprite must be a valid 32x32 PNG" % eid

	# Bone Archer must be a ranged archetype with attack_range >= 3
	var archer_def: Dictionary = reg.get_enemy("bone_archer")
	if String(archer_def.get("ai_type", "")) != "ranged":
		return "Expected bone_archer ai_type == 'ranged', got '%s'" % String(archer_def.get("ai_type", ""))
	if int(archer_def.get("attack_range", 0)) < 3:
		return "Expected bone_archer attack_range >= 3, got %d" % int(archer_def.get("attack_range", 0))

	# 2. Verify EnemyAI ranged behavior: shoots at range with LOS, chases if LOS blocked, kites if adjacent
	var archer: Dictionary = DungeonGeneratorScript.create_enemy_entity(reg, "bone_archer", Vector2i(5, 5), "test_archer_1")
	if int(archer.get("attack_range", 0)) < 3:
		return "create_enemy_entity did not copy attack_range for bone_archer"
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var open_walk: Callable = func(_p: Vector2i) -> bool: return true
	var clear_los: Callable = func(_a: Vector2i, _b: Vector2i) -> bool: return true
	var blocked_los: Callable = func(_a: Vector2i, _b: Vector2i) -> bool: return false

	var shoot_act: Dictionary = EnemyAIScript.decide_action(archer, Vector2i(8, 5), open_walk, 0, rng, clear_los)
	if String(shoot_act.get("action", "")) != "attack" or not bool(shoot_act.get("ranged", false)):
		return "Expected bone_archer to perform ranged attack at dist 3 with clear LOS, got %s" % str(shoot_act)

	var blocked_act: Dictionary = EnemyAIScript.decide_action(archer, Vector2i(8, 5), open_walk, 0, rng, blocked_los)
	if String(blocked_act.get("action", "")) != "move":
		return "Expected bone_archer to move when LOS is blocked, got %s" % str(blocked_act)

	var kite_act: Dictionary = EnemyAIScript.decide_action(archer, Vector2i(6, 5), open_walk, 0, rng, clear_los)
	if String(kite_act.get("action", "")) != "move":
		return "Expected bone_archer to kite away when target is adjacent, got %s" % str(kite_act)
	var kite_pos: Vector2i = kite_act.get("target_pos", Vector2i(5, 5)) as Vector2i
	if absi(kite_pos.x - 6) + absi(kite_pos.y - 5) <= 1:
		return "Expected bone_archer kite move to increase distance from (6,5), got %s" % str(kite_pos)

	var cornered_walk: Callable = func(_p: Vector2i) -> bool: return false
	var cornered_act: Dictionary = EnemyAIScript.decide_action(archer, Vector2i(6, 5), cornered_walk, 0, rng, clear_los)
	if String(cornered_act.get("action", "")) != "attack":
		return "Expected cornered bone_archer to fall back to melee attack, got %s" % str(cornered_act)

	return "OK"


func _find_walkable_adjacent(session: Object, center: Vector2i) -> Vector2i:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var p: Vector2i = center + d
		if session.is_in_bounds(p):
			var tid: String = String(session.get_tile(p).get("tile_id", ""))
			if tid == "cavern_floor" or tid == "cavern_ledge" or tid == "dungeon_stairs_up" or tid == "dungeon_stairs_down":
				return p
	return center


func test_02_depth_2_escalation_enemies_veins_and_superior_chest(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	reg.load_all()
	var cavern: Dictionary = reg.get_dungeon("underground_cavern")
	var d1_def: Dictionary = reg.get_dungeon_floor("underground_cavern", 1)
	var d2_def: Dictionary = reg.get_dungeon_floor("underground_cavern", 2)

	var d1: Dictionary = DungeonGeneratorScript.generate_floor(12345, reg, cavern, d1_def, true)
	var d2: Dictionary = DungeonGeneratorScript.generate_floor(12345, reg, cavern, d2_def, true)

	if int(d2.get("width", 0)) != 22 or int(d2.get("height", 0)) != 22:
		return "Expected Depth 2 to be 22x22, got %dx%d" % [int(d2.get("width", 0)), int(d2.get("height", 0))]

	# Deeper enemy pool: must include obsidian_stalker and bone_archer, no forest_slime/cave_bat
	var d2_enemy_ids: Dictionary = {}
	for e_var: Variant in (d2.get("entities", []) as Array):
		if e_var is Dictionary and String((e_var as Dictionary).get("kind", "")) == "enemy":
			d2_enemy_ids[String((e_var as Dictionary).get("enemy_id", ""))] = true
	if not d2_enemy_ids.has("obsidian_stalker") or not d2_enemy_ids.has("bone_archer"):
		return "Depth 2 must spawn obsidian_stalker and bone_archer; got %s" % str(d2_enemy_ids.keys())
	if d2_enemy_ids.has("forest_slime") or d2_enemy_ids.has("cave_bat"):
		return "Depth 2 should not spawn shallow enemies (forest_slime/cave_bat); got %s" % str(d2_enemy_ids.keys())

	# Richer Silver & Mithril veins compared to Depth 1
	var d1_rich: int = 0
	var d2_silver: int = 0
	var d2_mithril: int = 0
	for row_var: Variant in (d1.get("tiles", []) as Array):
		for t_var: Variant in (row_var as Array):
			var t: Dictionary = t_var as Dictionary
			if String(t.get("tile_id", "")) == "ore_vein" and String(t.get("ore_material", "")) in ["silver", "mithril"]:
				d1_rich += 1
	for row_var: Variant in (d2.get("tiles", []) as Array):
		for t_var: Variant in (row_var as Array):
			var t: Dictionary = t_var as Dictionary
			if String(t.get("tile_id", "")) == "ore_vein":
				var mat: String = String(t.get("ore_material", ""))
				if mat == "silver":
					d2_silver += 1
				elif mat == "mithril":
					d2_mithril += 1
	if d2_silver < 2 or d2_mithril < 2 or (d2_silver + d2_mithril) <= d1_rich:
		return "Depth 2 must have richer Silver & Mithril veins than Depth 1 (d1_rich=%d, d2_silver=%d, d2_mithril=%d)" % [d1_rich, d2_silver, d2_mithril]

	# Distinct darker ambient tint than Depth 1
	var t1: Array = d1.get("ambient_tint", [1.0, 1.0, 1.0, 1.0]) as Array
	var t2: Array = d2.get("ambient_tint", [1.0, 1.0, 1.0, 1.0]) as Array
	var lum1: float = float(t1[0]) + float(t1[1]) + float(t1[2])
	var lum2: float = float(t2[0]) + float(t2[1]) + float(t2[2])
	if lum2 >= lum1:
		return "Depth 2 ambient_tint (%s) must be darker than Depth 1 (%s)" % [str(t2), str(t1)]

	# Opening Depth 2 floor chest awards Superior-tier loot
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	if not bool(session.descend_dungeon().get("ok", false)):
		return "Failed to descend to Depth 1"
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	if not bool(session.descend_dungeon().get("ok", false)):
		return "Failed to descend to Depth 2"
	if String(session.call("get_active_chest_tier")) != "superior":
		return "Expected Depth 2 chest_tier == 'superior', got '%s'" % String(session.call("get_active_chest_tier"))

	var chest_pos: Vector2i = session.get_dungeon_chest_pos()
	session.set_player_pos_for_test(_find_walkable_adjacent(session, chest_pos))
	var chest_res: Dictionary = session.open_treasure_chest(chest_pos)
	if not bool(chest_res.get("ok", false)):
		return "Failed to open Depth 2 chest: %s" % str(chest_res)
	var has_superior_gear: bool = false
	for it_var: Variant in (chest_res.get("rewards", []) as Array):
		if it_var is Dictionary and String((it_var as Dictionary).get("quality_id", "")) == "superior":
			has_superior_gear = true
			break
	if not has_superior_gear:
		return "Depth 2 floor chest must award Superior-tier gear; got %s" % str(chest_res.get("rewards", []))
	if int(chest_res.get("gold_bonus", 0)) < 50:
		return "Depth 2 floor chest gold_bonus should be >= 50, got %d" % int(chest_res.get("gold_bonus", 0))

	return "OK"


func _is_reachable_bfs(tiles: Array, width: int, height: int, reg: Object, start: Vector2i, goal: Vector2i) -> bool:
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == goal:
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


func _point_in_room(p: Vector2i, room: Dictionary) -> bool:
	var rx: int = int(room["x"])
	var ry: int = int(room["y"])
	var rw: int = int(room["w"])
	var rh: int = int(room["h"])
	return p.x >= rx and p.x < rx + rw and p.y >= ry and p.y < ry + rh


func test_03_depth_3_boss_sanctum_layout_guards_and_landmarks(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	reg.load_all()
	var cavern: Dictionary = reg.get_dungeon("underground_cavern")
	var d3_def: Dictionary = reg.get_dungeon_floor("underground_cavern", 3)

	if int(d3_def.get("width", 0)) != 20 or int(d3_def.get("height", 0)) != 20:
		return "Expected Depth 3 floor_def 20x20, got %dx%d" % [int(d3_def.get("width", 0)), int(d3_def.get("height", 0))]
	if String(d3_def.get("layout_type", "")) != "boss_sanctum":
		return "Expected Depth 3 layout_type == 'boss_sanctum', got '%s'" % String(d3_def.get("layout_type", ""))

	var d3_a: Dictionary = DungeonGeneratorScript.generate_floor(99999, reg, cavern, d3_def, false)
	var d3_b: Dictionary = DungeonGeneratorScript.generate_floor(99999, reg, cavern, d3_def, false)

	# Determinism check
	if d3_a.get("boss_spawn_pos") != d3_b.get("boss_spawn_pos") or d3_a.get("return_portal_pos") != d3_b.get("return_portal_pos"):
		return "Depth 3 boss_sanctum generation is not deterministic"

	var w: int = int(d3_a.get("width", 0))
	var h: int = int(d3_a.get("height", 0))
	if w != 20 or h != 20:
		return "Expected generated Depth 3 size 20x20, got %dx%d" % [w, h]

	var rooms: Array = d3_a.get("rooms", []) as Array
	if rooms.size() != 3:
		return "Expected 3 rooms (entry hall, antechamber, boss chamber) in boss_sanctum, got %d" % rooms.size()
	var entry_room: Dictionary = rooms[0] as Dictionary
	var antechamber: Dictionary = rooms[1] as Dictionary
	var boss_chamber: Dictionary = rooms[2] as Dictionary

	var tiles: Array = d3_a.get("tiles", []) as Array
	var stairs_up: Vector2i = d3_a.get("stairs_up_pos", Vector2i(-1, -1))
	if not _point_in_room(stairs_up, entry_room):
		return "stairs_up_pos %s must be in entry hall" % str(stairs_up)
	if String((tiles[stairs_up.y][stairs_up.x] as Dictionary).get("tile_id", "")) != "dungeon_stairs_up":
		return "Missing dungeon_stairs_up tile at %s" % str(stairs_up)

	# Guards: 2-3 deep guards in antechamber, 0 enemies in entry hall, boss in boss chamber
	var entities: Array = d3_a.get("entities", []) as Array
	var antechamber_guards: int = 0
	for e_var: Variant in entities:
		var e: Dictionary = e_var as Dictionary
		if String(e.get("kind", "")) != "enemy":
			continue
		var epos: Vector2i = e.get("pos", Vector2i(-1, -1)) as Vector2i
		if _point_in_room(epos, entry_room):
			return "Entry hall must be safe (no enemies), found %s at %s" % [String(e.get("enemy_id", "")), str(epos)]
		if bool(e.get("is_boss", false)):
			if not _point_in_room(epos, boss_chamber):
				return "Boss entity must spawn inside boss chamber, got %s" % str(epos)
			continue
		if _point_in_room(epos, antechamber):
			antechamber_guards += 1
	if antechamber_guards < 2 or antechamber_guards > 3:
		return "Expected 2-3 deep guards in antechamber, got %d" % antechamber_guards

	# Boss chamber tactical cover pillars (non-walkable cavern_wall inside boss chamber) and elevated ledges
	var pillar_count: int = 0
	var ledge_count: int = 0
	var bx: int = int(boss_chamber["x"])
	var by: int = int(boss_chamber["y"])
	var bw: int = int(boss_chamber["w"])
	var bh: int = int(boss_chamber["h"])
	for y: int in range(by, by + bh):
		for x: int in range(bx, bx + bw):
			var t: Dictionary = tiles[y][x] as Dictionary
			var tid: String = String(t.get("tile_id", ""))
			if tid == "cavern_wall":
				pillar_count += 1
			elif tid == "cavern_ledge" and int(t.get("elevation", 0)) > 0:
				ledge_count += 1
	if pillar_count < 4:
		return "Boss chamber must contain at least 4 tactical cover pillars, got %d" % pillar_count
	if ledge_count < 2:
		return "Boss chamber must contain at least 2 elevated ledges, got %d" % ledge_count

	# Reserved landmarks inside Boss chamber: valid, distinct, walkable, and BFS-reachable from stairs_up
	var boss_pos: Vector2i = d3_a.get("boss_spawn_pos", Vector2i(-1, -1))
	var reward_pos: Vector2i = d3_a.get("boss_reward_chest_pos", Vector2i(-1, -1))
	var portal_pos: Vector2i = d3_a.get("return_portal_pos", Vector2i(-1, -1))
	for label_pair: Array in [
		["boss_spawn_pos", boss_pos],
		["boss_reward_chest_pos", reward_pos],
		["return_portal_pos", portal_pos],
	]:
		var lbl: String = String(label_pair[0])
		var pos: Vector2i = label_pair[1] as Vector2i
		if pos.x < 0 or pos.y < 0 or not _point_in_room(pos, boss_chamber):
			return "Depth 3 %s (%s) must be inside Boss chamber" % [lbl, str(pos)]
		var tid: String = String((tiles[pos.y][pos.x] as Dictionary).get("tile_id", ""))
		if not reg.is_tile_walkable(tid):
			return "Depth 3 %s (%s) must be on a walkable tile, got '%s'" % [lbl, str(pos), tid]
		if not _is_reachable_bfs(tiles, w, h, reg, stairs_up, pos):
			return "Depth 3 %s (%s) must be BFS-reachable from stairs_up %s" % [lbl, str(pos), str(stairs_up)]
	if boss_pos == reward_pos or boss_pos == portal_pos or reward_pos == portal_pos:
		return "Depth 3 landmarks must be distinct: boss=%s reward=%s portal=%s" % [str(boss_pos), str(reward_pos), str(portal_pos)]

	# Save/Load round-trip on Depth 3 preserves all Boss Sanctum landmarks
	var save_path: String = "user://test_ticket29_depth3_save.json"
	SaveSystemScript.delete_save_file(save_path)
	var session: Object = GameSessionScript.new()
	session.start_new_game(99999)
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	var d3_enter: Dictionary = session.descend_dungeon()
	if not bool(d3_enter.get("ok", false)) or int(session.get_active_dungeon_depth()) != 3:
		return "Failed to descend to Depth 3: %s" % str(d3_enter)

	var orig_meta: Dictionary = session.get_active_map_metadata()
	var save_res: Dictionary = session.save_to_file(save_path)
	if not bool(save_res.get("ok", false)):
		return "Failed to save Depth 3 session: %s" % str(save_res)
	var load_res: Dictionary = GameSessionScript.load_session_from_file(save_path)
	SaveSystemScript.delete_save_file(save_path)
	if not bool(load_res.get("ok", false)):
		return "Failed to load Depth 3 session: %s" % str(load_res)
	var loaded: Object = load_res["session"]
	var loaded_meta: Dictionary = loaded.get_active_map_metadata()
	for key: String in ["boss_spawn_pos", "boss_reward_chest_pos", "return_portal_pos", "layout_type", "chest_tier"]:
		if loaded_meta.get(key) != orig_meta.get(key):
			return "Save/load lost Depth 3 metadata '%s': %s vs %s" % [key, str(loaded_meta.get(key)), str(orig_meta.get(key))]

	return "OK"


func test_04_main_renders_per_floor_ambient_tints(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state != null:
		app_state.set("active_session", null)
	var main_scene: Node = MainSceneRes.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var session: Object = main_scene.call("get_session")
	var night_mod: CanvasModulate = main_scene.get_node_or_null("%NightModulate") as CanvasModulate
	if session == null or night_mod == null:
		main_scene.queue_free()
		return "Main scene missing session or %NightModulate"

	# Descend Depth 1 -> Depth 2 -> Depth 3 and verify %NightModulate tracks each floor's ambient_tint
	var tints: Array[Color] = []
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	for depth: int in [1, 2, 3]:
		if depth > 1:
			session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
		var res: Dictionary = session.descend_dungeon()
		if not bool(res.get("ok", false)) or int(session.get_active_dungeon_depth()) != depth:
			main_scene.queue_free()
			return "Failed to descend to Depth %d: %s" % [depth, str(res)]
		main_scene.call("_sync_all_views")
		var expected: Color = session.get_active_ambient_tint()
		var actual: Color = night_mod.color
		if not actual.is_equal_approx(expected):
			main_scene.queue_free()
			return "Depth %d NightModulate %s != expected ambient_tint %s" % [depth, str(actual), str(expected)]
		tints.append(actual)

	var lum1: float = tints[0].r + tints[0].g + tints[0].b
	var lum2: float = tints[1].r + tints[1].g + tints[1].b
	var lum3: float = tints[2].r + tints[2].g + tints[2].b
	if not (lum1 > lum2 and lum2 > lum3):
		main_scene.queue_free()
		return "Expected progressively darker floor tints (D1 > D2 > D3), got D1=%s D2=%s D3=%s" % [str(tints[0]), str(tints[1]), str(tints[2])]

	main_scene.queue_free()
	return "OK"
