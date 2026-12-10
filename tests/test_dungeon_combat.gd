extends RefCounted

## Behavioral TDD tests for Ticket #8: Persistent Underground Dungeon & Solo Elin Combat.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")


func test_01_dungeon_generator_20x20_multi_room_ores_chest_and_enemies(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	if not reg.load_all():
		return "DataRegistry.load_all() failed"

	var enemies_def: Dictionary = reg.get_enemies()
	for eid: String in ["forest_slime", "goblin_raider", "cave_golem"]:
		if not enemies_def.has(eid):
			return "Missing enemy definition in data/enemies.json: %s" % eid

	var dg_res: Resource = load("res://scripts/sim/DungeonGenerator.gd")
	if dg_res == null or not (dg_res is GDScript):
		return "DungeonGenerator.gd not found"

	var d1: Dictionary = dg_res.call("generate", 12345, reg)
	var d2: Dictionary = dg_res.call("generate", 12345, reg)
	if int(d1.get("width", 0)) != 20 or int(d1.get("height", 0)) != 20:
		return "Expected 20x20 dungeon, got %dx%d" % [int(d1.get("width", 0)), int(d1.get("height", 0))]
	if d1.get("stairs_up_pos") != d2.get("stairs_up_pos") or d1.get("chest_pos") != d2.get("chest_pos"):
		return "DungeonGenerator must be deterministic for the same seed"

	var tiles: Array = d1.get("tiles", [])
	var rooms: Array = d1.get("rooms", [])
	if rooms.size() < 3:
		return "Expected multi-room cavern (>= 3 rooms), got %d" % rooms.size()

	var stairs_pos: Vector2i = d1.get("stairs_up_pos", Vector2i(-1, -1))
	var chest_pos: Vector2i = d1.get("chest_pos", Vector2i(-1, -1))
	if String((tiles[stairs_pos.y][stairs_pos.x] as Dictionary).get("tile_id", "")) != "dungeon_stairs_up":
		return "Expected dungeon_stairs_up at stairs_up_pos"
	if String((tiles[chest_pos.y][chest_pos.x] as Dictionary).get("tile_id", "")) != "treasure_chest":
		return "Expected treasure_chest at chest_pos"

	var found_ores: Dictionary = {}
	var has_elevated_ledge: bool = false
	for y: int in range(20):
		for x: int in range(20):
			var t: Dictionary = tiles[y][x]
			if String(t.get("tile_id", "")) == "ore_vein":
				found_ores[String(t.get("ore_material", ""))] = true
			if int(t.get("elevation", 0)) > 0 and String(t.get("tile_id", "")) == "cavern_ledge":
				has_elevated_ledge = true

	for mat: String in ["iron", "silver", "mithril"]:
		if not found_ores.has(mat):
			return "Cavern dungeon missing required ore vein material: %s" % mat
	if not has_elevated_ledge:
		return "Cavern dungeon should include elevated cavern_ledge tiles for tactical elevation"

	var entities: Array = d1.get("entities", [])
	var has_goblin: bool = false
	var has_golem: bool = false
	for e: Variant in entities:
		if e is Dictionary:
			var ed: Dictionary = e as Dictionary
			if String(ed.get("enemy_id", "")) == "goblin_raider":
				has_goblin = true
			elif String(ed.get("enemy_id", "")) == "cave_golem":
				has_golem = true
	if not has_goblin or not has_golem:
		return "Dungeon should spawn tougher enemies including Goblin Raider and Cave Golem"

	# Verify BFS reachability from stairs_up_pos to a tile adjacent to chest_pos
	var visited: Dictionary = {stairs_pos: true}
	var queue: Array[Vector2i] = [stairs_pos]
	var reached_chest: bool = false
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if absi(cur.x - chest_pos.x) + absi(cur.y - chest_pos.y) == 1:
			reached_chest = true
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			if nxt.x < 0 or nxt.x >= 20 or nxt.y < 0 or nxt.y >= 20 or visited.has(nxt):
				continue
			var tid: String = String((tiles[nxt.y][nxt.x] as Dictionary).get("tile_id", ""))
			if reg.is_tile_walkable(tid):
				visited[nxt] = true
				queue.append(nxt)
	if not reached_chest:
		return "Treasure chest is not reachable from dungeon stairs_up_pos"

	return "OK"


func test_02_elin_combat_dice_dv_cap_pv_pen_crits_elevation_and_hooks(_tree: SceneTree) -> String:
	var cs_res: Resource = load("res://scripts/sim/CombatSystem.gd")
	if cs_res == null or not (cs_res is GDScript):
		return "CombatSystem.gd not found"

	# 1. DV 80% dodge cap
	var max_dodge: float = float(cs_res.call("compute_dodge_chance", 1, 9999))
	if not is_equal_approx(max_dodge, 0.80):
		return "Expected DV dodge chance strictly capped at 0.80, got %.4f" % max_dodge
	var zero_dodge: float = float(cs_res.call("compute_dodge_chance", 20, 0))
	if not is_equal_approx(zero_dodge, 0.0):
		return "Expected 0 DV to yield 0.0 dodge chance, got %.4f" % zero_dodge

	# 2. Post-hit crit chance: Perception scaling, +25% vs Dazed, 100% vs Asleep
	var crit_low_per: float = float(cs_res.call("compute_crit_chance", 1, false, false))
	var crit_high_per: float = float(cs_res.call("compute_crit_chance", 15, false, false))
	if crit_high_per <= crit_low_per:
		return "Expected higher Perception to increase crit chance (low=%.3f, high=%.3f)" % [crit_low_per, crit_high_per]
	var crit_dazed: float = float(cs_res.call("compute_crit_chance", 10, true, false))
	var crit_normal: float = float(cs_res.call("compute_crit_chance", 10, false, false))
	if not is_equal_approx(crit_dazed - crit_normal, 0.25):
		return "Expected Dazed target to grant +25%% crit chance (normal=%.3f, dazed=%.3f)" % [crit_normal, crit_dazed]
	var crit_asleep: float = float(cs_res.call("compute_crit_chance", 1, false, true))
	if not is_equal_approx(crit_asleep, 1.0):
		return "Expected Asleep target to grant 100%% crit chance, got %.3f" % crit_asleep

	# 3. PV asymptotic + flat mitigation partially bypassed by Pen
	var mit_no_pen: Dictionary = cs_res.call("apply_pv_mitigation", 30, 20, 0)
	var mit_with_pen: Dictionary = cs_res.call("apply_pv_mitigation", 30, 20, 10)
	var mit_huge_pv: Dictionary = cs_res.call("apply_pv_mitigation", 30, 500, 0)
	if int(mit_no_pen["final_damage"]) >= 30:
		return "Expected PV 20 to reduce raw damage of 30"
	if int(mit_with_pen["final_damage"]) <= int(mit_no_pen["final_damage"]):
		return "Expected Pen 10 to bypass part of PV and increase final damage"
	if int(mit_huge_pv["final_damage"]) < 1:
		return "Expected asymptotic+flat PV mitigation to still allow >= 1 minimum damage on hit"

	# 4. Elevation Height Adjustment modifiers
	var high_mod: Dictionary = cs_res.call("compute_elevation_modifiers", 2, 0)
	var low_mod: Dictionary = cs_res.call("compute_elevation_modifiers", 0, 2)
	if String(high_mod.get("label", "")) != "(Higher Ground)" or int(high_mod.get("hit_mod", 0)) <= 0:
		return "Expected Higher Ground positive hit modifier and label, got %s" % str(high_mod)
	if String(low_mod.get("label", "")) != "(Lower Ground)" or int(low_mod.get("hit_mod", 0)) >= 0:
		return "Expected Lower Ground negative hit modifier and label, got %s" % str(low_mod)

	# 5. Resolve attack against Sleeping target -> guaranteed post-hit crit with max weapon die roll
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var attacker: Dictionary = {
		"name": "Player",
		"to_hit": 30,
		"dice_count": 2,
		"dice_sides": 8,
		"dice_bonus": 3,
		"damage_bonus": 2,
		"pen": 5,
		"perception": 5,
		"elevation": 2,
	}
	var sleeping_defender: Dictionary = {
		"name": "Cave Golem",
		"dv": 0,
		"pv": 5,
		"elevation": 0,
		"dazed": false,
		"asleep": true,
	}
	var res: Dictionary = cs_res.call("resolve_attack", attacker, sleeping_defender, rng, {})
	if not bool(res.get("hit", false)) or not bool(res.get("is_crit", false)):
		return "Expected guaranteed hit & crit vs 0-DV Asleep defender, got %s" % str(res)
	if int(res.get("dice_roll", 0)) != 16:
		return "Expected max weapon die roll (2*8=16) on crit, got %d" % int(res.get("dice_roll", 0))
	if not String(res.get("formula_text", "")).to_lower().contains("higher ground"):
		return "Expected combat prose to note higher ground advantage: %s" % String(res.get("formula_text", ""))

	# 6. Companion extension hook (v2.0+ post_mitigation_absorb) works cleanly without companions implemented
	var hook_called: Array[bool] = [false]
	var hooks: Dictionary = {
		"post_mitigation_absorb": func(dmg: int, _atk: Dictionary, _def: Dictionary) -> Dictionary:
			hook_called[0] = true
			return {"damage": maxi(1, dmg - 4), "absorbed": 4, "note": "HookAbsorb"}
	}
	var rng2: RandomNumberGenerator = RandomNumberGenerator.new()
	rng2.seed = 42
	var hooked_res: Dictionary = cs_res.call("resolve_attack", attacker, sleeping_defender, rng2, hooks)
	if not hook_called[0] or int(hooked_res.get("final_damage", 0)) != maxi(1, int(res.get("final_damage", 0)) - 4):
		return "Expected v2.0+ companion absorption hook to adjust damage cleanly"

	return "OK"


func test_03_enemy_ai_predator_thief_and_warrior_patterns(_tree: SceneTree) -> String:
	var ai_res: Resource = load("res://scripts/sim/EnemyAI.gd")
	if ai_res == null or not (ai_res is GDScript):
		return "EnemyAI.gd not found"

	var reg: Object = DataRegistryScript.new()
	reg.load_all()
	var dg_res: Resource = load("res://scripts/sim/DungeonGenerator.gd")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 99
	var open_walk: Callable = func(p: Vector2i) -> bool:
		return p.x >= 0 and p.x < 20 and p.y >= 0 and p.y < 20

	# 1. Predator (Forest Slime): chases within aggro, idles outside aggro, attacks when adjacent
	var slime: Dictionary = dg_res.call("create_enemy_entity", reg, "forest_slime", Vector2i(10, 10), "e1")
	var far_act: Dictionary = ai_res.call("decide_action", slime, Vector2i(1, 1), open_walk, 0, rng)
	if String(far_act.get("action", "")) != "idle":
		return "Predator should idle when player is outside aggro range"
	var chase_act: Dictionary = ai_res.call("decide_action", slime, Vector2i(13, 10), open_walk, 0, rng)
	if String(chase_act.get("action", "")) != "move" or chase_act.get("target_pos") != Vector2i(11, 10):
		return "Predator should step directly toward player, got %s" % str(chase_act)
	var atk_act: Dictionary = ai_res.call("decide_action", slime, Vector2i(11, 10), open_walk, 0, rng)
	if String(atk_act.get("action", "")) != "attack":
		return "Predator should attack when adjacent, got %s" % str(atk_act)

	# 2. Thief (Goblin Raider): attacks with steal attempt when healthy, retreats when wounded
	var goblin: Dictionary = dg_res.call("create_enemy_entity", reg, "goblin_raider", Vector2i(10, 10), "e2")
	var thief_atk: Dictionary = ai_res.call("decide_action", goblin, Vector2i(11, 10), open_walk, 0, rng)
	if String(thief_atk.get("action", "")) != "attack" or not bool(thief_atk.get("attempt_steal", false)):
		return "Healthy adjacent Thief should attack with steal attempt, got %s" % str(thief_atk)
	goblin["hp"] = 5  # Low HP -> should retreat!
	var thief_retreat: Dictionary = ai_res.call("decide_action", goblin, Vector2i(11, 10), open_walk, 0, rng)
	if String(thief_retreat.get("action", "")) != "move" or String(thief_retreat.get("reason", "")) != "retreat":
		return "Wounded Thief should retreat away from player, got %s" % str(thief_retreat)
	var retreat_pos: Vector2i = thief_retreat.get("target_pos", Vector2i(10, 10))
	if absi(retreat_pos.x - 11) + absi(retreat_pos.y - 10) <= 1:
		return "Thief retreat tile should increase distance from player, got %s" % str(retreat_pos)

	# 3. Warrior (Cave Golem): executes heavy/daze attack when cooldown ready
	var golem: Dictionary = dg_res.call("create_enemy_entity", reg, "cave_golem", Vector2i(10, 10), "e3")
	var war_atk: Dictionary = ai_res.call("decide_action", golem, Vector2i(11, 10), open_walk, 0, rng)
	if String(war_atk.get("action", "")) != "attack" or not bool(war_atk.get("heavy", false)) or float(war_atk.get("daze_chance", 0.0)) <= 0.0:
		return "Adjacent Warrior with ready cooldown should perform heavy Daze attack, got %s" % str(war_atk)

	return "OK"


func test_04_dungeon_transitions_persistence_chest_and_mining(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	if String(session.call("get_active_map_id")) != "overworld":
		return "Expected initial map to be overworld"

	# Move player onto dungeon entrance and descend
	var entrance: Vector2i = session.get_dungeon_entrance_pos()
	session.set_player_pos_for_test(entrance)
	var desc_res: Dictionary = session.call("descend_dungeon")
	if not bool(desc_res.get("ok", false)) or not bool(session.call("is_in_dungeon")):
		return "Expected descend_dungeon to transition to dungeon map: %s" % str(desc_res)
	if session.get_map_size() != Vector2i(20, 20):
		return "Expected 20x20 dungeon map size, got %s" % str(session.get_map_size())

	# Mine an Iron ore vein in the dungeon using a Steel Pickaxe (Hardness 6)
	var steel_pick: Dictionary = session.create_item("pickaxe", "steel", "normal")
	session.add_item_to_inventory(steel_pick)
	var iron_pos: Vector2i = Vector2i(-1, -1)
	for y: int in range(20):
		for x: int in range(20):
			var t: Dictionary = session.get_tile(Vector2i(x, y))
			if String(t.get("tile_id", "")) == "ore_vein" and String(t.get("ore_material", "")) == "iron":
				iron_pos = Vector2i(x, y)
				break
		if iron_pos.x >= 0:
			break
	if iron_pos.x < 0:
		return "Could not find Iron ore vein in dungeon"

	# Position player adjacent to iron vein and mine it
	var adj_mine: Vector2i = _find_walkable_adjacent(session, iron_pos)
	session.set_player_pos_for_test(adj_mine)
	var mine_res: Dictionary = session.mine_tile(iron_pos)
	if not bool(mine_res.get("ok", false)):
		return "Failed to mine dungeon Iron ore vein: %s" % str(mine_res)
	if String(session.get_tile(iron_pos).get("tile_id", "")) != "cavern_floor":
		return "Depleted dungeon ore vein should become cavern_floor"

	# Open reward treasure chest in dungeon
	var chest_pos: Vector2i = session.call("get_dungeon_chest_pos")
	var adj_chest: Vector2i = _find_walkable_adjacent(session, chest_pos)
	session.set_player_pos_for_test(adj_chest)
	var chest_res: Dictionary = session.call("open_treasure_chest", chest_pos)
	if not bool(chest_res.get("ok", false)):
		return "Expected open_treasure_chest to succeed: %s" % str(chest_res)
	if String(session.get_tile(chest_pos).get("tile_id", "")) != "treasure_chest_open":
		return "Opened chest tile should become treasure_chest_open"
	var chest_res_again: Dictionary = session.call("open_treasure_chest", chest_pos)
	if bool(chest_res_again.get("ok", false)):
		return "Already-looted chest must not grant loot a second time"

	# Return to overworld via stairs up
	var stairs_up: Vector2i = session.call("get_dungeon_stairs_up_pos")
	session.set_player_pos_for_test(stairs_up)
	var asc_res: Dictionary = session.call("ascend_dungeon")
	if not bool(asc_res.get("ok", false)) or bool(session.call("is_in_dungeon")):
		return "Expected ascend_dungeon to return to overworld: %s" % str(asc_res)
	if session.get_map_size() != Vector2i(30, 30):
		return "Expected overworld map size 30x30 after ascending"
	if session.get_player_pos() != entrance:
		return "Expected player at dungeon entrance after ascending"

	# Re-descend and verify dungeon preserved depleted ore vein, opened chest, and explored tiles
	var re_desc: Dictionary = session.call("descend_dungeon")
	if not bool(re_desc.get("ok", false)):
		return "Expected second descend_dungeon to succeed"
	if String(session.get_tile(iron_pos).get("tile_id", "")) != "cavern_floor":
		return "Dungeon did not persist depleted ore vein across map transitions"
	if String(session.get_tile(chest_pos).get("tile_id", "")) != "treasure_chest_open":
		return "Dungeon did not persist looted treasure chest across map transitions"
	if not bool(session.get_tile(stairs_up).get("explored", false)):
		return "Dungeon did not persist explored tile state"

	return "OK"


func test_05_solo_combat_xp_loot_hover_tooltip_auto_combat_and_withstand(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# Equip a strong sword so player reliably defeats a Forest Slime
	var sword: Dictionary = session.create_item("sword", "steel", "fine")
	session.add_item_to_inventory(sword)
	session.equip_item(String(sword["uid"]))

	# Spawn a Forest Slime right beside player on overworld
	var ppos: Vector2i = session.get_player_pos()
	var enemy_pos: Vector2i = ppos + Vector2i(1, 0)
	var slime: Dictionary = session.call("spawn_enemy_for_test", "forest_slime", enemy_pos)
	if slime.is_empty():
		return "spawn_enemy_for_test failed"

	# Verify hover tooltip elevation label (Higher Ground / Lower Ground)
	# Put player on an elevated highland ridge (elev 2) vs adjacent lower tile (elev 1)
	var high_pos: Vector2i = Vector2i(-1, -1)
	var low_pos: Vector2i = Vector2i(-1, -1)
	for y: int in range(1, 29):
		for x: int in range(1, 29):
			var p: Vector2i = Vector2i(x, y)
			if session.get_elevation_at(p) >= 2:
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if session.get_elevation_at(p + d) < session.get_elevation_at(p):
						high_pos = p
						low_pos = p + d
						break
			if high_pos.x >= 0:
				break
		if high_pos.x >= 0:
			break
	if high_pos.x < 0:
		return "Could not find adjacent elevation step on overworld"

	session.set_player_pos_for_test(high_pos)
	var tip_high: String = String(session.call("get_tile_hover_tooltip", low_pos))
	if not tip_high.contains("(Higher Ground)"):
		return "Expected hover tooltip from higher tile to show (Higher Ground), got: %s" % tip_high
	session.set_player_pos_for_test(low_pos)
	var tip_low: String = String(session.call("get_tile_hover_tooltip", high_pos))
	if not tip_low.contains("(Lower Ground)"):
		return "Expected hover tooltip from lower tile to show (Lower Ground), got: %s" % tip_low

	# Return to slime and bump-attack until defeated
	session.set_player_pos_for_test(ppos)
	var sword_xp_before: float = float(session.get_skill("swordsmanship")["xp"])
	var defeated: bool = false
	for _turn: int in range(15):
		var atk_res: Dictionary = session.move_player(Vector2i(1, 0))
		if bool(atk_res.get("enemy_defeated", false)):
			defeated = true
			break
		if session.get_entity_at(enemy_pos).is_empty():
			defeated = true
			break
	if not defeated:
		return "Expected player with Fine Steel Sword to defeat Forest Slime"

	var sword_xp_after: float = float(session.get_skill("swordsmanship")["xp"])
	var sword_lv_after: int = int(session.get_skill("swordsmanship")["level"])
	if sword_xp_after <= sword_xp_before and sword_lv_after <= 1:
		return "Expected Swordsmanship XP to increase during combat"

	# Check floating popups were emitted
	var popups: Array = session.call("pop_floating_popups")
	if popups.is_empty():
		return "Expected floating combat popups to be emitted"

	# Check Auto-Combat toggle, style cycling, and Stamina Withstand at 1 HP
	var ac_res: Dictionary = session.call("set_auto_combat", true, "", "defensive")
	if not bool(ac_res.get("enabled", false)) or String(ac_res.get("style", "")) != "defensive":
		return "Expected Auto-Combat to enable in defensive style"

	# Drop player HP to 5 and apply lethal hit while Auto-Combat is enabled & stamina is full
	var cur_hp: int = int(session.get_vitals()["hp"])
	if cur_hp > 5:
		session.apply_damage(cur_hp - 5, "test_setup")
	var sta_before_ws: int = int(session.get_vitals()["stamina"])
	var collapses_before: int = int(session.get_collapse_count())
	var ws_res: Dictionary = session.call("apply_combat_damage_to_player", 50, "Cave Golem")
	if not bool(ws_res.get("withstood", false)):
		return "Expected Stamina Withstand to trigger on lethal blow during Auto-Combat: %s" % str(ws_res)
	if int(session.get_vitals()["hp"]) != 1:
		return "Expected Stamina Withstand to leave player at 1 HP, got %d" % int(session.get_vitals()["hp"])
	if int(session.get_vitals()["stamina"]) >= sta_before_ws:
		return "Expected Stamina Withstand to consume stamina"
	if int(session.get_collapse_count()) != collapses_before:
		return "Player should NOT collapse when Stamina Withstand triggers"

	return "OK"


func _find_walkable_adjacent(session: Object, pos: Vector2i) -> Vector2i:
	var reg: Object = session.get_registry()
	for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var p: Vector2i = pos + d
		if session.is_in_bounds(p):
			var tid: String = String(session.get_tile(p).get("tile_id", ""))
			if reg.is_tile_walkable(tid):
				return p
	return pos


func test_06_scene_e2e_dungeon_combat_tooltip_and_auto_combat(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"

	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var sword: Dictionary = session.create_item("sword", "steel", "fine")
	session.add_item_to_inventory(sword)
	session.equip_item(String(sword["uid"]))
	app_state.set("active_session", session)

	var packed: Resource = load("res://scenes/Main.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"

	var main_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	# Descend into dungeon through Main.execute_interact() on dungeon_entrance
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	main_scene.call("execute_interact")
	await tree.process_frame

	if not bool(session.call("is_in_dungeon")):
		main_scene.queue_free()
		return "Expected Main.execute_interact() on dungeon entrance to descend into dungeon"

	var biome_label: Label = main_scene.get_node_or_null("%BiomeLabel") as Label
	if biome_label == null or not biome_label.text.contains("Underground Cavern"):
		main_scene.queue_free()
		return "Expected BiomeLabel to show Underground Cavern, got: %s" % (biome_label.text if biome_label != null else "null")

	# Spawn enemy next to player in dungeon, verify hover tooltip & Auto-Combat controls
	var ppos: Vector2i = session.get_player_pos()
	var adj: Vector2i = _find_walkable_adjacent(session, ppos)
	var enemy: Dictionary = session.call("spawn_enemy_for_test", "goblin_raider", adj)
	main_scene.call("refresh_ui")
	await tree.process_frame

	var tip: String = String(main_scene.call("hover_tile", adj))
	if not tip.contains("Goblin Raider"):
		main_scene.queue_free()
		return "Expected Main.hover_tile to display Goblin Raider tooltip, got: %s" % tip

	# Toggle Auto-Combat & cycle style via Main UI methods
	main_scene.call("execute_toggle_auto_combat", String(enemy["uid"]))
	main_scene.call("execute_cycle_auto_style")
	main_scene.call("execute_auto_combat_step")
	await tree.process_frame

	var log_box: RichTextLabel = main_scene.get_node_or_null("%ActionLogText") as RichTextLabel
	if log_box == null or not log_box.text.contains("Goblin Raider"):
		main_scene.queue_free()
		return "Expected ActionLogText to contain live combat prose for Goblin Raider"

	main_scene.queue_free()
	await tree.process_frame
	return "OK"
