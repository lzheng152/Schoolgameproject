extends RefCounted

## Behavioral TDD tests for Ticket #30: Two-Phase Boss Framework,
## The Obsidian Warden, Telegraph Combat, Phase 2 Summons, Reset, and Boss HUD.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const DungeonGeneratorScript := preload("res://scripts/sim/DungeonGenerator.gd")
const EnemyAIScript := preload("res://scripts/sim/EnemyAI.gd")
const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const SaveSystemScript := preload("res://scripts/sim/SaveSystem.gd")
const MainSceneRes := preload("res://scenes/Main.tscn")


func test_01_boss_catalog_fields_and_depth3_spawn(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	if not reg.load_all():
		return "DataRegistry.load_all() failed"

	var boss_def: Dictionary = reg.get_enemy("obsidian_warden")
	if boss_def.is_empty():
		return "Missing obsidian_warden in data/enemies.json"
	if not bool(boss_def.get("is_boss", false)):
		return "obsidian_warden must have is_boss == true"
	if String(boss_def.get("boss_title", "")).is_empty():
		return "obsidian_warden must define non-empty boss_title"
	if not bool(boss_def.get("immune_to_steal", false)):
		return "obsidian_warden must have immune_to_steal == true"
	var phases: Array = boss_def.get("phases", []) as Array
	if phases.size() < 2:
		return "obsidian_warden must define at least 2 phases"
	var tele_abs: Array = boss_def.get("telegraphed_abilities", []) as Array
	if tele_abs.size() < 2:
		return "obsidian_warden must define at least 2 telegraphed_abilities (Ground Slam & Shard Barrage)"
	var summon_cfg: Dictionary = boss_def.get("summon_on_phase", {}) as Dictionary
	if not summon_cfg.has("2"):
		return "obsidian_warden must define summon_on_phase['2']"

	var spath: String = String(boss_def.get("sprite", ""))
	if spath.is_empty() or not ResourceLoader.exists(spath):
		return "obsidian_warden sprite missing: '%s'" % spath
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(spath))
	if img == null or img.is_empty() or img.get_width() != 32 or img.get_height() != 32:
		return "obsidian_warden sprite must be a 32x32 PNG"

	# Depth 3 dungeon floor must reference obsidian_warden via boss_id and spawn it at boss_spawn_pos
	var cavern: Dictionary = reg.get_dungeon("underground_cavern")
	var d3_def: Dictionary = reg.get_dungeon_floor("underground_cavern", 3)
	if String(d3_def.get("boss_id", "")) != "obsidian_warden":
		return "Depth 3 floor must set boss_id == 'obsidian_warden', got '%s'" % String(d3_def.get("boss_id", ""))

	var d3: Dictionary = DungeonGeneratorScript.generate_floor(12345, reg, cavern, d3_def, false)
	var boss_spawn: Vector2i = d3.get("boss_spawn_pos", Vector2i(-1, -1))
	var found_boss: Dictionary = {}
	for e_var: Variant in (d3.get("entities", []) as Array):
		var e: Dictionary = e_var as Dictionary
		if bool(e.get("is_boss", false)):
			found_boss = e
			break
	if found_boss.is_empty():
		return "Depth 3 generated floor did not spawn a Boss entity"
	if String(found_boss.get("enemy_id", "")) != "obsidian_warden":
		return "Expected obsidian_warden boss on Depth 3, got '%s'" % String(found_boss.get("enemy_id", ""))
	if (found_boss.get("pos", Vector2i(-1, -1)) as Vector2i) != boss_spawn:
		return "Boss must spawn at boss_spawn_pos %s, got %s" % [str(boss_spawn), str(found_boss.get("pos"))]
	if int(found_boss.get("boss_phase", 0)) != 1:
		return "Boss must initialize at boss_phase == 1"
	if not bool(found_boss.get("immune_to_steal", false)):
		return "Boss entity must carry immune_to_steal == true"

	return "OK"


func test_02_enemy_ai_data_driven_boss_and_telegraph_patterns(_tree: SceneTree) -> String:
	# Pure data-driven synthetic boss (not hardcoded to obsidian_warden)
	var custom_boss: Dictionary = {
		"uid": "synthetic_wyrm_1",
		"enemy_id": "crystal_wyrm",
		"display_name": "Crystal Wyrm",
		"ai_type": "boss",
		"is_boss": true,
		"pos": Vector2i(10, 10),
		"hp": 120,
		"max_hp": 120,
		"aggro_range": 9,
		"boss_phase": 1,
		"heavy_cooldown_left": 0,
		"has_active_telegraph": false,
		"ability_cooldowns": {},
		"telegraphed_abilities": [
			{
				"id": "tail_sweep",
				"display_name": "Tail Sweep",
				"min_phase": 1,
				"pattern": "area_3x3",
				"range": 2,
				"cooldown": 3,
				"windup_turns": 1,
				"damage_mult": 1.4,
			},
			{
				"id": "prism_lance",
				"display_name": "Prism Lance",
				"min_phase": 2,
				"pattern": "cross_line",
				"line_length": 4,
				"range": 5,
				"cooldown": 3,
				"windup_turns": 1,
				"damage_mult": 1.3,
			},
		],
	}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var open_walk: Callable = func(_p: Vector2i) -> bool: return true

	# Phase 1 at distance 4: prism_lance is locked (min_phase 2) and tail_sweep is range 2 -> should chase
	var chase_act: Dictionary = EnemyAIScript.decide_action(custom_boss, Vector2i(14, 10), open_walk, 0, rng)
	if String(chase_act.get("action", "")) != "move":
		return "Phase 1 boss out of Phase 1 ability range should chase, got %s" % str(chase_act)

	# Phase 1 at distance 1: tail_sweep is ready -> should prime telegraph
	var prime_p1: Dictionary = EnemyAIScript.decide_action(custom_boss, Vector2i(11, 10), open_walk, 0, rng)
	if String(prime_p1.get("action", "")) != "telegraph":
		return "Phase 1 boss in range should prime telegraph, got %s" % str(prime_p1)
	if String((prime_p1.get("ability", {}) as Dictionary).get("id", "")) != "tail_sweep":
		return "Expected tail_sweep in Phase 1, got %s" % str(prime_p1)

	# When already primed, must return resolve_telegraph
	custom_boss["has_active_telegraph"] = true
	var res_act: Dictionary = EnemyAIScript.decide_action(custom_boss, Vector2i(11, 10), open_walk, 0, rng)
	if String(res_act.get("action", "")) != "resolve_telegraph":
		return "Primed boss must resolve_telegraph on next turn, got %s" % str(res_act)
	custom_boss["has_active_telegraph"] = false

	# Phase 2 at distance 4: prism_lance unlocks -> should prime prism_lance
	custom_boss["boss_phase"] = 2
	var prime_p2: Dictionary = EnemyAIScript.decide_action(custom_boss, Vector2i(14, 10), open_walk, 0, rng)
	if String(prime_p2.get("action", "")) != "telegraph" or String((prime_p2.get("ability", {}) as Dictionary).get("id", "")) != "prism_lance":
		return "Phase 2 boss at dist 4 should prime prism_lance, got %s" % str(prime_p2)

	# When all telegraphs are on cooldown and adjacent -> melee attack
	custom_boss["ability_cooldowns"] = {"tail_sweep": 2, "prism_lance": 2}
	var melee_act: Dictionary = EnemyAIScript.decide_action(custom_boss, Vector2i(11, 10), open_walk, 0, rng)
	if String(melee_act.get("action", "")) != "attack":
		return "Boss with abilities on cooldown adjacent to target should melee attack, got %s" % str(melee_act)

	# Telegraph tile computation: area_3x3 and cross_line stopping at pillars/walls
	var bounds_fn: Callable = func(p: Vector2i) -> bool:
		return p.x >= 0 and p.y >= 0 and p.x < 20 and p.y < 20
	var pillar_pos: Vector2i = Vector2i(12, 10)
	var passable_fn: Callable = func(p: Vector2i) -> bool:
		return p != pillar_pos

	var slam_tiles: Array[Vector2i] = EnemyAIScript.compute_telegraph_tiles(
		Vector2i(10, 10), Vector2i(11, 10), {"pattern": "area_3x3"}, bounds_fn, passable_fn
	)
	if slam_tiles.size() != 9 or not slam_tiles.has(Vector2i(11, 11)) or not slam_tiles.has(Vector2i(9, 9)):
		return "area_3x3 should yield 9 open tiles around (10,10), got %d" % slam_tiles.size()

	var cross_tiles: Array[Vector2i] = EnemyAIScript.compute_telegraph_tiles(
		Vector2i(10, 10), Vector2i(14, 10), {"pattern": "cross_line", "line_length": 4}, bounds_fn, passable_fn
	)
	# East ray blocked by pillar at (12,10): only (11,10) included on east, not (12,10) or (13,10)
	if not cross_tiles.has(Vector2i(11, 10)) or cross_tiles.has(Vector2i(12, 10)) or cross_tiles.has(Vector2i(13, 10)):
		return "cross_line must stop at pillar (12,10); got %s" % str(cross_tiles)
	# West, North, South rays reach full length 4
	if not cross_tiles.has(Vector2i(6, 10)) or not cross_tiles.has(Vector2i(10, 6)) or not cross_tiles.has(Vector2i(10, 14)):
		return "cross_line missing full-length unblocked rays; got %s" % str(cross_tiles)

	return "OK"


func _descend_to_depth_3(seed_val: int = 12345, run_mode: String = "standard") -> Object:
	var session: Object = GameSessionScript.new()
	session.start_new_game(seed_val, {
		"race_id": "human",
		"class_id": "fighter",
		"character_name": "Tester",
		"run_mode": run_mode,
	})
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	return session


func _contains_raw_formula(text: String) -> bool:
	var lower: String = text.to_lower()
	for banned: String in ["raw=", "to-hit", "1d", "2d", "3d", "pv=", "dv=", "mult=", "dmg="]:
		if lower.contains(banned):
			return true
	return false


func test_03_telegraph_prime_dodge_hit_and_formula_free_prose(_tree: SceneTree) -> String:
	var session: Object = _descend_to_depth_3(12345)
	var boss: Dictionary = session.get_active_boss()
	if boss.is_empty():
		return "Expected living Boss on Depth 3 via get_active_boss()"
	var bpos: Vector2i = boss.get("pos", Vector2i(-1, -1)) as Vector2i
	var adj: Vector2i = bpos + Vector2i(1, 0)
	session.set_player_pos_for_test(adj)

	# 1. Wait 1 turn adjacent to Boss -> Boss primes Ground Slam telegraph
	session.wait_turn()
	var teles: Array = session.get_active_telegraphs()
	if teles.is_empty():
		return "Expected Boss to prime a telegraph when player is adjacent"
	var tele: Dictionary = teles[0] as Dictionary
	if String(tele.get("ability_id", "")) != "ground_slam":
		return "Expected Phase 1 Boss to prime ground_slam, got '%s'" % String(tele.get("ability_id", ""))
	var warned_tiles: Array = tele.get("tiles", []) as Array
	if not warned_tiles.has(adj):
		return "Expected Ground Slam warned tiles to include player tile %s" % str(adj)

	# Verify formula-free warning prose in Action Log
	var recent_logs: Array = session.get_action_log()
	var found_warn: bool = false
	for entry_var: Variant in recent_logs:
		var txt: String = String((entry_var as Dictionary).get("text", ""))
		if txt.contains("Ground Slam"):
			found_warn = true
			if _contains_raw_formula(txt):
				return "Telegraph warning log contains raw formula: '%s'" % txt
	if not found_warn:
		return "Expected Ground Slam warning prose in Action Log"

	# 2. Dodge test: step 2 tiles away (outside 3x3) so Boss's next turn resolves harmlessly
	var safe_tile: Vector2i = bpos + Vector2i(3, 0)
	var hp_before_dodge: int = int(session.get_vitals().get("hp", 100))
	session.set_player_pos_for_test(safe_tile)
	session.wait_turn()
	if not session.get_active_telegraphs().is_empty():
		return "Telegraph must clear after resolving on Boss's next turn"
	var hp_after_dodge: int = int(session.get_vitals().get("hp", 100))
	if hp_after_dodge < hp_before_dodge:
		return "Stepping off warned tiles should avoid Ground Slam damage (before=%d after=%d)" % [hp_before_dodge, hp_after_dodge]

	# 3. Hit test: wait for cooldown to expire, stand on warned tile, let Ground Slam resolve
	var got_hit_or_evaded_combat: bool = false
	for _i: int in range(10):
		var cur_boss: Dictionary = session.get_active_boss()
		var cur_bpos: Vector2i = cur_boss.get("pos", bpos) as Vector2i
		session.set_player_pos_for_test(cur_bpos + Vector2i(1, 0))
		session.wait_turn()
		var active_t: Array = session.get_active_telegraphs()
		if not active_t.is_empty():
			# Stay on the warned tile and let it hit next turn
			var hp_pre: int = int(session.get_vitals().get("hp", 100))
			var log_count_pre: int = session.get_action_log().size()
			session.wait_turn()
			if not session.get_active_telegraphs().is_empty():
				return "Telegraph did not clear after impact turn"
			var hp_post: int = int(session.get_vitals().get("hp", 100))
			var logs_after: Array = session.get_action_log()
			if hp_post < hp_pre or logs_after.size() > log_count_pre:
				got_hit_or_evaded_combat = true
			break
	if not got_hit_or_evaded_combat:
		return "Expected Ground Slam telegraph to resolve against standing player"

	return "OK"


func test_04_phase_two_transition_summons_and_shard_barrage(_tree: SceneTree) -> String:
	var session: Object = _descend_to_depth_3(22222)
	var boss: Dictionary = session.get_active_boss()
	if boss.is_empty():
		return "Missing Boss on Depth 3"
	var boss_uid: String = String(boss.get("uid", ""))
	var max_hp: int = int(boss.get("max_hp", 180))

	# Drop Boss HP below 50% (e.g. to 40% HP) via session helper and trigger combat/turn
	session.set_enemy_hp_for_test(boss_uid, int(max_hp * 0.4))
	var bpos: Vector2i = session.get_active_boss().get("pos", Vector2i(10, 12)) as Vector2i
	session.set_player_pos_for_test(bpos + Vector2i(3, 0))
	session.wait_turn()

	var boss_p2: Dictionary = session.get_active_boss()
	if int(boss_p2.get("boss_phase", 1)) != 2:
		return "Expected Boss to transition to Phase 2 below 50% HP, got phase %d" % int(boss_p2.get("boss_phase", 1))

	# Count boss summons
	var summons: Array[Dictionary] = []
	for e_var: Variant in session.get_entities():
		var e: Dictionary = e_var as Dictionary
		if bool(e.get("is_boss_summon", false)):
			summons.append(e)
	if summons.size() != 2:
		return "Expected Phase 2 transition to summon 2 cavern minions, got %d" % summons.size()

	# Verify rage prose in Action Log is formula-free
	var found_rage: bool = false
	for entry_var: Variant in session.get_action_log():
		var txt: String = String((entry_var as Dictionary).get("text", ""))
		if txt.contains("volcanic fury") or txt.contains("enraged") or txt.contains("guardians"):
			found_rage = true
			if _contains_raw_formula(txt):
				return "Phase 2 log contains raw formula: '%s'" % txt
	if not found_rage:
		return "Expected Phase 2 rage announcement in Action Log"

	# Verify Shard Barrage was primed in Phase 2 at distance 3
	var teles: Array = session.get_active_telegraphs()
	var primed_barrage: bool = false
	for t_var: Variant in teles:
		if String((t_var as Dictionary).get("ability_id", "")) == "shard_barrage":
			primed_barrage = true
			break
	if not primed_barrage:
		return "Expected Phase 2 Boss at distance 3 to prime shard_barrage, got %s" % str(teles)

	# Pushing HP lower again must NOT re-trigger Phase 2 summons (triggers once)
	session.set_enemy_hp_for_test(boss_uid, int(max_hp * 0.25))
	session.wait_turn()
	var summons_after: int = 0
	for e_var: Variant in session.get_entities():
		if bool((e_var as Dictionary).get("is_boss_summon", false)):
			summons_after += 1
	if summons_after != 2:
		return "Phase 2 summon must trigger once, found %d summons" % summons_after

	return "OK"


func test_05_undefeated_boss_reset_on_ascend_and_standard_collapse(_tree: SceneTree) -> String:
	var session: Object = _descend_to_depth_3(33333, "standard")
	# Remove all non-boss guards (simulating cleared antechamber)
	var removed_guards: int = 0
	for e_var: Variant in session.get_entities():
		var e: Dictionary = e_var as Dictionary
		if String(e.get("kind", "")) == "enemy" and not bool(e.get("is_boss", false)):
			session.remove_enemy_for_test(String(e.get("uid", "")))
			removed_guards += 1
	if removed_guards < 2:
		return "Expected at least 2 antechamber guards to clear, got %d" % removed_guards

	var boss: Dictionary = session.get_active_boss()
	var boss_uid: String = String(boss.get("uid", ""))
	var max_hp: int = int(boss.get("max_hp", 180))
	var spawn_pos: Vector2i = session.get_dungeon_boss_spawn_pos()

	# Push Boss into Phase 2 (summons 2 minions + primes telegraph)
	session.set_enemy_hp_for_test(boss_uid, int(max_hp * 0.4))
	session.set_player_pos_for_test(spawn_pos + Vector2i(3, 0))
	session.wait_turn()
	if int(session.get_active_boss().get("boss_phase", 1)) != 2:
		return "Setup failed: Boss not in Phase 2"

	# 1. Ascend from Depth 3 to Depth 2, then descend back to Depth 3
	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	var asc_res: Dictionary = session.ascend_dungeon()
	if not bool(asc_res.get("ok", false)) or int(session.get_active_dungeon_depth()) != 2:
		return "Failed to ascend from Depth 3 to Depth 2: %s" % str(asc_res)
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	var desc_res: Dictionary = session.descend_dungeon()
	if not bool(desc_res.get("ok", false)) or int(session.get_active_dungeon_depth()) != 3:
		return "Failed to re-enter Depth 3: %s" % str(desc_res)

	var reset_boss: Dictionary = session.get_active_boss()
	if int(reset_boss.get("hp", 0)) != max_hp:
		return "Undefeated Boss HP must reset to max_hp (%d) on ascend, got %d" % [max_hp, int(reset_boss.get("hp", 0))]
	if int(reset_boss.get("boss_phase", 0)) != 1:
		return "Undefeated Boss phase must reset to 1 on ascend, got %d" % int(reset_boss.get("boss_phase", 0))
	if (reset_boss.get("pos", Vector2i(-1, -1)) as Vector2i) != spawn_pos:
		return "Undefeated Boss pos must reset to boss_spawn_pos %s, got %s" % [str(spawn_pos), str(reset_boss.get("pos"))]
	if not session.get_active_telegraphs().is_empty():
		return "Active telegraphs must clear on Depth 3 retreat"

	# Verify summons were cleared AND cleared antechamber guards stayed gone
	var non_boss_enemies: int = 0
	for e_var: Variant in session.get_entities():
		var e: Dictionary = e_var as Dictionary
		if String(e.get("kind", "")) == "enemy" and not bool(e.get("is_boss", false)):
			non_boss_enemies += 1
	if non_boss_enemies != 0:
		return "Expected 0 summons and persistent cleared antechamber (0 non-boss enemies), got %d" % non_boss_enemies

	# 2. Collapse in Standard Run Mode while on Depth 3 -> Boss resets cleanly too
	session.set_enemy_hp_for_test(boss_uid, int(max_hp * 0.35))
	session.set_player_pos_for_test(spawn_pos + Vector2i(3, 0))
	session.wait_turn()
	var col_res: Dictionary = session.apply_combat_damage_to_player(9999, "The Obsidian Warden")
	if not bool(col_res.get("collapsed", false)):
		return "Expected Standard mode collapse on lethal Boss damage"
	if session.is_in_dungeon():
		return "Collapse should return player to Overworld"

	# Re-descend to Depth 3 and confirm Boss reset
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()

	var boss_after_col: Dictionary = session.get_active_boss()
	if int(boss_after_col.get("hp", 0)) != max_hp or int(boss_after_col.get("boss_phase", 0)) != 1:
		return "Undefeated Boss must reset after Standard collapse: hp=%d phase=%d" % [int(boss_after_col.get("hp", 0)), int(boss_after_col.get("boss_phase", 0))]
	if not session.get_active_telegraphs().is_empty():
		return "Telegraphs must be cleared after Standard collapse"

	return "OK"


func test_06_boss_permadeath_defeat_cleanup_and_save_load(_tree: SceneTree) -> String:
	# 1. Permadeath Run Mode: dying to Boss triggers normal Run Over flow
	var pd_session: Object = _descend_to_depth_3(44444, "permadeath")
	var pd_res: Dictionary = pd_session.apply_combat_damage_to_player(9999, "The Obsidian Warden")
	if not bool(pd_res.get("run_over", false)) or not bool(pd_session.is_run_over()):
		return "Permadeath death to Boss must trigger run_over"

	# 2. Save/Load preserves active Boss phase & active telegraphs
	var save_path: String = "user://test_ticket30_boss_save.json"
	SaveSystemScript.delete_save_file(save_path)
	var session: Object = _descend_to_depth_3(55555, "standard")
	var boss: Dictionary = session.get_active_boss()
	var boss_uid: String = String(boss.get("uid", ""))
	var bpos: Vector2i = boss.get("pos", Vector2i(10, 12)) as Vector2i
	session.set_enemy_hp_for_test(boss_uid, int(int(boss.get("max_hp", 180)) * 0.4))
	session.set_player_pos_for_test(bpos + Vector2i(3, 0))
	session.wait_turn()
	if session.get_active_telegraphs().is_empty():
		return "Expected active telegraph before save"

	var sv: Dictionary = session.save_to_file(save_path)
	if not bool(sv.get("ok", false)):
		return "Failed to save Boss encounter: %s" % str(sv)
	var ld: Dictionary = GameSessionScript.load_session_from_file(save_path)
	SaveSystemScript.delete_save_file(save_path)
	if not bool(ld.get("ok", false)):
		return "Failed to load Boss encounter: %s" % str(ld)
	var loaded: Object = ld["session"]
	var loaded_boss: Dictionary = loaded.get_active_boss()
	if int(loaded_boss.get("boss_phase", 1)) != 2:
		return "Save/load lost Boss phase 2"
	if loaded.get_active_telegraphs().is_empty():
		return "Save/load lost active Boss telegraphs"

	# 3. Defeating Boss clears active telegraphs, marks boss_defeated, and emits boss_defeated signal
	var defeat_events: Array[Dictionary] = []
	loaded.connect("boss_defeated", func(info: Dictionary) -> void:
		defeat_events.append(info)
	)
	var lb_pos: Vector2i = loaded_boss.get("pos", Vector2i(10, 12)) as Vector2i
	loaded.set_enemy_hp_for_test(String(loaded_boss.get("uid", "")), 1)
	loaded.set_player_pos_for_test(lb_pos + Vector2i(1, 0))
	var killed: bool = false
	for _try: int in range(12):
		if loaded.get_active_boss().is_empty():
			killed = true
			break
		loaded.move_player(Vector2i(-1, 0))
	if not killed:
		return "Failed to defeat 1-HP Boss via melee attack"
	if not loaded.get_active_telegraphs().is_empty():
		return "Defeating Boss must clear active telegraphs"
	if not bool(loaded.is_boss_defeated_on_active_floor()):
		return "is_boss_defeated_on_active_floor() must be true after Boss defeat"
	if defeat_events.is_empty():
		return "Expected boss_defeated signal to fire on Boss defeat"

	return "OK"


func test_07_boss_hud_widget_minimap_marker_and_telegraph_render(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state != null:
		app_state.set("active_session", null)
	var main_scene: Node = MainSceneRes.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var session: Object = main_scene.call("get_session")
	var boss_hud: Control = main_scene.call("get_boss_health_bar_widget") as Control
	var minimap: Control = main_scene.call("get_minimap_widget") as Control
	if session == null or boss_hud == null or minimap == null:
		main_scene.queue_free()
		return "Main scene missing session, BossHealthBarWidget, or MinimapWidget"

	# 1. Hidden on overworld
	if boss_hud.visible:
		main_scene.queue_free()
		return "BossHealthBarWidget must be hidden on Overworld"

	# Descend to Depth 3 (entry hall: Boss is out of sight)
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	main_scene.call("_sync_all_views")

	if boss_hud.visible:
		main_scene.queue_free()
		return "BossHealthBarWidget must stay hidden when Boss is out of sight in entry hall"

	# 2. Move into Boss chamber so Boss is visible -> HUD appears + Minimap marks Boss
	var boss: Dictionary = session.get_active_boss()
	var bpos: Vector2i = boss.get("pos", Vector2i(10, 12)) as Vector2i
	var buid: String = String(boss.get("uid", ""))
	var max_hp: int = int(boss.get("max_hp", 180))
	session.set_player_pos_for_test(bpos + Vector2i(2, 0))
	main_scene.call("_sync_all_views")

	if not boss_hud.visible:
		main_scene.queue_free()
		return "BossHealthBarWidget must appear when living Boss is visible"
	var st1: Dictionary = boss_hud.call("get_state") as Dictionary
	if String(st1.get("boss_name", "")) != "The Obsidian Warden":
		main_scene.queue_free()
		return "Expected Boss HUD name 'The Obsidian Warden', got '%s'" % String(st1.get("boss_name", ""))
	if int(st1.get("phase", 0)) != 1:
		main_scene.queue_free()
		return "Expected Boss HUD phase 1, got %d" % int(st1.get("phase", 0))
	for field: String in ["boss_name", "phase_label", "hp_text"]:
		var txt: String = String(st1.get(field, ""))
		if _contains_raw_formula(txt):
			main_scene.queue_free()
			return "Boss HUD field '%s' contains raw formula: '%s'" % [field, txt]

	var snap: Dictionary = minimap.call("get_snapshot") as Dictionary
	var has_boss_marker: bool = false
	for m_var: Variant in (snap.get("markers", []) as Array):
		var m: Dictionary = m_var as Dictionary
		if String(m.get("kind", "")) == "boss" and (m.get("pos", Vector2i(-1, -1)) as Vector2i) == bpos:
			has_boss_marker = true
			break
	if not has_boss_marker:
		main_scene.queue_free()
		return "Minimap must mark living visible Boss at %s; markers=%s" % [str(bpos), str(snap.get("markers", []))]

	# 3. Push Boss to Phase 2 -> HUD reflects Phase 2 and reduced HP
	session.set_enemy_hp_for_test(buid, int(max_hp * 0.4))
	session.wait_turn()
	main_scene.call("_sync_all_views")
	var st2: Dictionary = boss_hud.call("get_state") as Dictionary
	if int(st2.get("phase", 0)) != 2 or not String(st2.get("phase_label", "")).contains("Phase II"):
		main_scene.queue_free()
		return "Boss HUD did not update to Phase II: %s" % str(st2)

	# 4. Defeat Boss -> Boss HUD hides and Minimap marker disappears
	session.remove_enemy_for_test(buid)
	main_scene.call("_sync_all_views")
	if boss_hud.visible:
		main_scene.queue_free()
		return "BossHealthBarWidget must hide when Boss is defeated"
	var snap_after: Dictionary = minimap.call("get_snapshot") as Dictionary
	for m_var: Variant in (snap_after.get("markers", []) as Array):
		if String((m_var as Dictionary).get("kind", "")) == "boss":
			main_scene.queue_free()
			return "Minimap must remove boss marker once Boss is defeated"

	main_scene.queue_free()
	return "OK"


func test_08_boss_telegraph_downs_bonded_mount_and_host_cleanly(_tree: SceneTree) -> String:
	# Part A: Mount downed by Boss Telegraph must dismount, move off player tile, and sync carry capacity
	var session_m: Object = null
	var base_cap: float = 0.0
	var goat_downed_by_tele: bool = false
	for seed_try: int in range(20261, 20275):
		var s: Object = _descend_to_depth_3(seed_try)
		base_cap = float(s.get_vitals().get("max_carry_weight", 0.0))
		s.recruit_companion("homestead_goat")
		var mres: Dictionary = s.mount_companion("homestead_goat")
		if not bool(mres.get("ok", false)) or not bool(s.is_mounted()):
			return "Failed to mount homestead_goat before telegraph test: %s" % str(mres)
		var mounted_cap: float = float(s.get_vitals().get("max_carry_weight", 0.0))
		if mounted_cap <= base_cap:
			return "Expected mounted carry capacity (%s) > base (%s)" % [str(mounted_cap), str(base_cap)]
		# Weaken goat to 1 HP so a single intercepted Boss Telegraph downs it
		s.damage_companion_for_test("homestead_goat", 47)
		var boss_m: Dictionary = s.get_active_boss()
		var bpos_m: Vector2i = boss_m.get("pos", Vector2i(10, 12)) as Vector2i
		s.set_player_pos_for_test(bpos_m + Vector2i(1, 0))
		# Turn 1: Boss primes Ground Slam
		s.wait_turn()
		if s.get_active_telegraphs().is_empty():
			continue
		# Turn 2: Ground Slam resolves on player + mounted goat
		s.wait_turn()
		if not bool(s.is_mounted()):
			session_m = s
			goat_downed_by_tele = true
			break

	if not goat_downed_by_tele or session_m == null:
		return "Expected Boss Telegraph to down the 1-HP mounted Homestead Goat"
	if bool(session_m.is_mounted()):
		return "Mounted Homestead Goat must be auto-dismounted when downed by Boss Telegraph"
	var cap_after_dismount: float = float(session_m.get_vitals().get("max_carry_weight", 0.0))
	if absf(cap_after_dismount - base_cap) > 0.01:
		return "Carry capacity not synced after Boss Telegraph dismount: expected %s, got %s" % [str(base_cap), str(cap_after_dismount)]
	var ppos_m: Vector2i = session_m.get_player_pos()
	for ent: Dictionary in session_m.get_entities():
		if String(ent.get("companion_id", "")) == "homestead_goat":
			if (ent.get("pos", Vector2i(-1, -1)) as Vector2i) == ppos_m:
				return "Downed Mount must be moved off _player_pos %s, not left blocking player tile" % str(ppos_m)

	# Part B: Host Symbiote (Putit Pet) downed by Boss Telegraph absorption must auto-unhost and move off player tile
	var session_h: Object = null
	var host_downed_by_tele: bool = false
	for seed_h: int in range(20301, 20315):
		var sh: Object = _descend_to_depth_3(seed_h)
		sh.recruit_companion("putit_pet")
		var hres: Dictionary = sh.host_companion("putit_pet")
		if not bool(hres.get("ok", false)) or not bool(sh.is_hosted()):
			return "Failed to host putit_pet before telegraph test: %s" % str(hres)
		# Weaken Putit Pet to 1 HP so Gel Cushion absorption during Boss Telegraph downs it
		sh.damage_companion_for_test("putit_pet", 33)
		var boss_h: Dictionary = sh.get_active_boss()
		var bpos_h: Vector2i = boss_h.get("pos", Vector2i(10, 12)) as Vector2i
		sh.set_player_pos_for_test(bpos_h + Vector2i(1, 0))
		sh.wait_turn()
		if sh.get_active_telegraphs().is_empty():
			continue
		sh.wait_turn()
		if not bool(sh.is_hosted()):
			session_h = sh
			host_downed_by_tele = true
			break

	if not host_downed_by_tele or session_h == null:
		return "Expected Boss Telegraph to down the 1-HP hosted Putit Pet"
	if bool(session_h.is_hosted()):
		return "Hosted Putit Pet must be auto-unhosted when downed by Boss Telegraph"
	var ppos_h: Vector2i = session_h.get_player_pos()
	for ent_h: Dictionary in session_h.get_entities():
		if String(ent_h.get("companion_id", "")) == "putit_pet":
			if (ent_h.get("pos", Vector2i(-1, -1)) as Vector2i) == ppos_h:
				return "Downed Host Symbiote must be moved off _player_pos %s, not left blocking player tile" % str(ppos_h)

	return "OK"


func test_09_shard_barrage_requires_unobstructed_cardinal_alignment(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	if not reg.load_all():
		return "DataRegistry.load_all() failed"
	var boss_def: Dictionary = reg.get_enemy("obsidian_warden")
	var boss: Dictionary = boss_def.duplicate(true)
	boss["uid"] = "boss_warden_align_test"
	boss["pos"] = Vector2i(10, 10)
	boss["hp"] = int(boss_def.get("max_hp", 180)) / 3
	boss["boss_phase"] = 2
	boss["has_active_telegraph"] = false
	boss["ability_cooldowns"] = {}

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var open_walk: Callable = func(_p: Vector2i) -> bool: return true

	# Off-axis diagonal target at (12, 12) (Manhattan dist 4 <= range 5, outside 3x3 Ground Slam):
	# Must NOT prime shard_barrage (cross_line cannot hit diagonal tiles).
	var diag_act: Dictionary = EnemyAIScript.decide_action(boss, Vector2i(12, 12), open_walk, 0, rng)
	if String(diag_act.get("action", "")) == "telegraph":
		return "Phase 2 Obsidian Warden must NOT prime telegraph against off-axis diagonal target (12,12); got %s" % str(diag_act)
	if String(diag_act.get("action", "")) != "move":
		return "Expected boss to chase off-axis diagonal target (12,12), got %s" % str(diag_act)

	# Cardinal target at (14, 10) blocked by a pillar at (12, 10):
	# Must NOT prime shard_barrage into an obstructed ray.
	var pillar_walk: Callable = func(p: Vector2i) -> bool: return p != Vector2i(12, 10)
	var blocked_act: Dictionary = EnemyAIScript.decide_action(boss, Vector2i(14, 10), pillar_walk, 0, rng)
	if String(blocked_act.get("action", "")) == "telegraph":
		return "Phase 2 Obsidian Warden must NOT prime shard_barrage through a pillar at (12,10); got %s" % str(blocked_act)

	# Unobstructed cardinal target at (14, 10):
	# MUST prime shard_barrage.
	var aligned_act: Dictionary = EnemyAIScript.decide_action(boss, Vector2i(14, 10), open_walk, 0, rng)
	if String(aligned_act.get("action", "")) != "telegraph":
		return "Phase 2 Obsidian Warden MUST prime telegraph on unobstructed cardinal target (14,10); got %s" % str(aligned_act)
	if String((aligned_act.get("ability", {}) as Dictionary).get("id", "")) != "shard_barrage":
		return "Expected shard_barrage on cardinal target (14,10), got %s" % str(aligned_act)

	return "OK"
