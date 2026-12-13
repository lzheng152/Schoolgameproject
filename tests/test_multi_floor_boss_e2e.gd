extends RefCounted

## Comprehensive headless end-to-end playthrough test for Spec #27 / Ticket #32:
## Drives a complete connected expedition through Main.tscn + GameSession:
## Overworld -> Depth 1 (Shallow Cavern) -> Depth 2 (Deep Mines: deep enemies,
## richer Silver/Mithril veins, Superior chest, Minimap depth header) -> Depth 3
## (Abyssal Sanctum) -> spot The Obsidian Warden (Boss Health Bar appears) ->
## Phase 1 Telegraph dodge -> Phase 2 (<50% HP) transition & 2 minion summon ->
## Boss defeat (HUD hides, Boss Reward Chest & Return Portal unlock) ->
## open Boss Reward Chest (Class Set items delivered, Dungeon Clear Floating Window,
## Character Sheet Cleared x1) -> Return Portal to Overworld -> re-enter cavern
## (on_clear fresh-seed reset, fresh Depth 1, preserved clear_count).

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const MainSceneRes := preload("res://scenes/Main.tscn")


func _find_walkable_adjacent(session: Object, target: Vector2i) -> Vector2i:
	var reg: Object = session.get_registry()
	for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var p: Vector2i = target + d
		if session.is_in_bounds(p):
			var tid: String = String(session.get_tile(p).get("tile_id", ""))
			if reg.is_tile_walkable(tid) and session.get_entity_at(p).is_empty():
				return p
	return Vector2i(-1, -1)


func _find_safe_tile_outside_telegraph(session: Object, boss_pos: Vector2i, warned_tiles: Array) -> Vector2i:
	var reg: Object = session.get_registry()
	var sz: Vector2i = session.get_map_size()
	for dist: int in [3, 4, 2]:
		for dy: int in range(-dist, dist + 1):
			for dx: int in range(-dist, dist + 1):
				if absi(dx) + absi(dy) < 2:
					continue
				var p: Vector2i = boss_pos + Vector2i(dx, dy)
				if p.x < 1 or p.y < 1 or p.x >= sz.x - 1 or p.y >= sz.y - 1:
					continue
				if warned_tiles.has(p):
					continue
				var tid: String = String(session.get_tile(p).get("tile_id", ""))
				if reg.is_tile_walkable(tid) and session.get_entity_at(p).is_empty():
					return p
	return Vector2i(-1, -1)


func _contains_raw_formula(text: String) -> bool:
	var lower: String = text.to_lower()
	for banned: String in ["raw=", "to-hit", "1d", "2d", "3d", "pv=", "dv=", "mult=", "dmg="]:
		if lower.contains(banned):
			return true
	return false


func _snapshot_tile_ids(session: Object) -> Array[String]:
	var out: Array[String] = []
	var sz: Vector2i = session.get_map_size()
	for y: int in range(sz.y):
		for x: int in range(sz.x):
			out.append(String(session.get_tile(Vector2i(x, y)).get("tile_id", "")))
	return out


func test_01_complete_multi_floor_boss_expedition_e2e(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState missing"

	var session: Object = GameSessionScript.new()
	session.start_new_game(32001, {
		"race_id": "human",
		"class_id": "warrior",
		"character_name": "E2E Delver",
		"run_mode": "standard",
	})
	app_state.set("active_session", session)

	var main_scene: Node = MainSceneRes.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var minimap: Control = main_scene.call("get_minimap_widget") as Control
	var boss_hud: Control = main_scene.call("get_boss_health_bar_widget") as Control
	var clear_window: Control = main_scene.call("get_dungeon_clear_window") as Control
	if minimap == null or boss_hud == null or clear_window == null:
		main_scene.queue_free()
		return "Main scene missing MinimapWidget, BossHealthBarWidget, or DungeonClearWindow"

	# -------------------------------------------------------------------------
	# 1. Overworld baseline
	# -------------------------------------------------------------------------
	if bool(session.is_in_dungeon()):
		main_scene.queue_free()
		return "New game must start on Overworld"
	if String(minimap.call("get_header_text")) != "Overworld":
		main_scene.queue_free()
		return "Expected Overworld minimap header, got '%s'" % String(minimap.call("get_header_text"))
	if boss_hud.visible or clear_window.visible:
		main_scene.queue_free()
		return "Boss HUD and Dungeon Clear Window must be hidden on Overworld"

	# -------------------------------------------------------------------------
	# 2. Overworld -> Depth 1 (Shallow Cavern)
	# -------------------------------------------------------------------------
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	var d1_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(d1_res.get("ok", false)) or not bool(session.is_in_dungeon()) or int(session.get_active_dungeon_depth()) != 1:
		main_scene.queue_free()
		return "Failed to enter Depth 1 from Overworld: %s" % str(d1_res)
	if String(minimap.call("get_header_text")) != "Underground Cavern — Depth 1":
		main_scene.queue_free()
		return "Expected Depth 1 minimap header, got '%s'" % String(minimap.call("get_header_text"))

	var d1_chest_first_run: Vector2i = session.get_dungeon_chest_pos()
	var d1_tiles_first_run: Array[String] = _snapshot_tile_ids(session)

	# -------------------------------------------------------------------------
	# 3. Depth 1 -> Depth 2 (Deep Mines: deep enemies, richer veins, Superior chest)
	# -------------------------------------------------------------------------
	var d1_stairs_down: Vector2i = session.get_dungeon_stairs_down_pos()
	if d1_stairs_down.x < 0:
		main_scene.queue_free()
		return "Depth 1 missing stairs_down_pos"
	session.set_player_pos_for_test(d1_stairs_down)
	var d2_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(d2_res.get("ok", false)) or int(session.get_active_dungeon_depth()) != 2:
		main_scene.queue_free()
		return "Failed to descend to Depth 2: %s" % str(d2_res)
	if String(minimap.call("get_header_text")) != "Underground Cavern — Depth 2":
		main_scene.queue_free()
		return "Expected Depth 2 minimap header, got '%s'" % String(minimap.call("get_header_text"))

	var d2_size: Vector2i = session.get_map_size()
	if d2_size != Vector2i(22, 22):
		main_scene.queue_free()
		return "Expected Depth 2 size 22x22, got %s" % str(d2_size)

	# Verify deep enemies present
	var d2_enemy_ids: Dictionary = {}
	for e_var: Variant in session.get_entities():
		var e: Dictionary = e_var as Dictionary
		if String(e.get("kind", "")) == "enemy":
			d2_enemy_ids[String(e.get("enemy_id", ""))] = true
	if not d2_enemy_ids.has("obsidian_stalker") or not d2_enemy_ids.has("bone_archer"):
		main_scene.queue_free()
		return "Depth 2 missing deep enemies (obsidian_stalker/bone_archer); found %s" % str(d2_enemy_ids.keys())

	# Verify richer Silver and Mithril ore veins
	var silver_veins: int = 0
	var mithril_veins: int = 0
	for y: int in range(d2_size.y):
		for x: int in range(d2_size.x):
			var t: Dictionary = session.get_tile(Vector2i(x, y))
			if String(t.get("tile_id", "")) == "ore_vein":
				var mat: String = String(t.get("ore_material", ""))
				if mat == "silver":
					silver_veins += 1
				elif mat == "mithril":
					mithril_veins += 1
	if silver_veins < 2 or mithril_veins < 2:
		main_scene.queue_free()
		return "Depth 2 expected >=2 silver and >=2 mithril veins, got silver=%d mithril=%d" % [silver_veins, mithril_veins]

	# Open Depth 2 Superior floor chest
	var d2_chest_pos: Vector2i = session.get_dungeon_chest_pos()
	var d2_chest_adj: Vector2i = _find_walkable_adjacent(session, d2_chest_pos)
	if d2_chest_adj.x < 0:
		main_scene.queue_free()
		return "Depth 2 floor chest has no walkable adjacent tile"
	session.set_player_pos_for_test(d2_chest_adj)
	var d2_chest_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(d2_chest_res.get("ok", false)):
		main_scene.queue_free()
		return "Failed to open Depth 2 floor chest: %s" % str(d2_chest_res)
	var got_superior: bool = false
	for r_var: Variant in (d2_chest_res.get("rewards", []) as Array):
		if r_var is Dictionary and String((r_var as Dictionary).get("quality_id", "")) == "superior":
			got_superior = true
			break
	if not got_superior:
		main_scene.queue_free()
		return "Depth 2 floor chest did not award Superior-tier gear: %s" % str(d2_chest_res.get("rewards", []))

	# -------------------------------------------------------------------------
	# 4. Depth 2 -> Depth 3 (Abyssal Sanctum) & Spot The Obsidian Warden
	# -------------------------------------------------------------------------
	var d2_stairs_down: Vector2i = session.get_dungeon_stairs_down_pos()
	if d2_stairs_down.x < 0:
		main_scene.queue_free()
		return "Depth 2 missing stairs_down_pos"
	session.set_player_pos_for_test(d2_stairs_down)
	var d3_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(d3_res.get("ok", false)) or int(session.get_active_dungeon_depth()) != 3:
		main_scene.queue_free()
		return "Failed to descend to Depth 3: %s" % str(d3_res)
	if String(minimap.call("get_header_text")) != "Underground Cavern — Depth 3":
		main_scene.queue_free()
		return "Expected Depth 3 minimap header, got '%s'" % String(minimap.call("get_header_text"))
	if boss_hud.visible:
		main_scene.queue_free()
		return "Boss HUD should remain hidden in Depth 3 entry hall before spotting Boss"

	# Move into Boss chamber to spot The Obsidian Warden
	var boss: Dictionary = session.get_active_boss()
	if boss.is_empty():
		main_scene.queue_free()
		return "Depth 3 missing living Boss entity"
	var boss_uid: String = String(boss.get("uid", ""))
	var boss_max_hp: int = int(boss.get("max_hp", 180))
	var boss_pos: Vector2i = boss.get("pos", Vector2i(-1, -1)) as Vector2i
	var adj_boss: Vector2i = _find_walkable_adjacent(session, boss_pos)
	if adj_boss.x < 0:
		main_scene.queue_free()
		return "No walkable adjacent tile next to Boss at %s" % str(boss_pos)

	session.set_player_pos_for_test(adj_boss)
	main_scene.call("refresh_ui")
	await tree.process_frame

	if not boss_hud.visible:
		main_scene.queue_free()
		return "Boss Health Bar HUD Widget must appear when spotting The Obsidian Warden"
	var hud_st1: Dictionary = boss_hud.call("get_state") as Dictionary
	if String(hud_st1.get("boss_name", "")) != "The Obsidian Warden" or int(hud_st1.get("phase", 0)) != 1:
		main_scene.queue_free()
		return "Unexpected Phase 1 Boss HUD state: %s" % str(hud_st1)

	# -------------------------------------------------------------------------
	# 5. Boss Phase 1 Telegraph Dodge
	# -------------------------------------------------------------------------
	main_scene.call("execute_wait")
	await tree.process_frame
	var teles: Array = session.get_active_telegraphs()
	if teles.is_empty():
		main_scene.queue_free()
		return "Expected The Obsidian Warden to prime a Phase 1 Telegraph when adjacent"
	var tele0: Dictionary = teles[0] as Dictionary
	var warned_tiles: Array = tele0.get("tiles", []) as Array
	if not warned_tiles.has(adj_boss):
		main_scene.queue_free()
		return "Phase 1 Telegraph did not cover player tile %s" % str(adj_boss)

	var safe_tile: Vector2i = _find_safe_tile_outside_telegraph(session, boss_pos, warned_tiles)
	if safe_tile.x < 0:
		main_scene.queue_free()
		return "Could not find safe walkable tile outside Telegraph"
	var hp_before_dodge: int = int(session.get_vitals().get("hp", 100))
	session.set_player_pos_for_test(safe_tile)
	main_scene.call("execute_wait")
	await tree.process_frame
	if not session.get_active_telegraphs().is_empty():
		main_scene.queue_free()
		return "Telegraph must clear after resolving on Boss turn"
	var hp_after_dodge: int = int(session.get_vitals().get("hp", 100))
	if hp_after_dodge < hp_before_dodge:
		main_scene.queue_free()
		return "Stepping off telegraphed tiles should avoid damage (before=%d after=%d)" % [hp_before_dodge, hp_after_dodge]

	# -------------------------------------------------------------------------
	# 6. Push <50% HP -> Phase 2 Transition & 2 Minion Summon
	# -------------------------------------------------------------------------
	session.set_enemy_hp_for_test(boss_uid, int(boss_max_hp * 0.4))
	var cur_bpos: Vector2i = session.get_active_boss().get("pos", boss_pos) as Vector2i
	var p2_stand: Vector2i = _find_safe_tile_outside_telegraph(session, cur_bpos, [])
	if p2_stand.x >= 0:
		session.set_player_pos_for_test(p2_stand)
	main_scene.call("execute_wait")
	await tree.process_frame

	var boss_p2: Dictionary = session.get_active_boss()
	if int(boss_p2.get("boss_phase", 1)) != 2:
		main_scene.queue_free()
		return "Expected Boss to enter Phase 2 below 50%% HP, got phase %d" % int(boss_p2.get("boss_phase", 1))
	var hud_st2: Dictionary = boss_hud.call("get_state") as Dictionary
	if int(hud_st2.get("phase", 0)) != 2 or not String(hud_st2.get("phase_label", "")).contains("Phase II"):
		main_scene.queue_free()
		return "Boss Health Bar HUD did not update to Phase II: %s" % str(hud_st2)

	var summon_count: int = 0
	for e_var: Variant in session.get_entities():
		if bool((e_var as Dictionary).get("is_boss_summon", false)):
			summon_count += 1
	if summon_count != 2:
		main_scene.queue_free()
		return "Expected Phase 2 transition to summon 2 minions, got %d" % summon_count

	# -------------------------------------------------------------------------
	# 7. Defeat The Obsidian Warden -> HUD hides, Chest & Return Portal unlock
	# -------------------------------------------------------------------------
	var blade: Dictionary = session.create_item("greataxe", "mithril", "masterwork", 1)
	session.add_item_to_inventory(blade)
	session.equip_item(String(blade["uid"]))

	var kill_guard: int = 0
	while not session.get_active_boss().is_empty() and kill_guard < 30:
		kill_guard += 1
		var live_boss: Dictionary = session.get_active_boss()
		var lb_pos: Vector2i = live_boss.get("pos", boss_pos) as Vector2i
		var strike_from: Vector2i = _find_walkable_adjacent(session, lb_pos)
		if strike_from.x >= 0:
			session.set_player_pos_for_test(strike_from)
		session.set_enemy_hp_for_test(String(live_boss.get("uid", "")), 1)
		session.attack_enemy(String(live_boss.get("uid", "")))
	main_scene.call("refresh_ui")
	await tree.process_frame

	if not session.get_active_boss().is_empty() or not bool(session.is_boss_defeated_on_active_floor()):
		main_scene.queue_free()
		return "Failed to defeat The Obsidian Warden"
	if boss_hud.visible:
		main_scene.queue_free()
		return "Boss Health Bar HUD Widget must hide after Boss defeat"
	if not session.get_active_telegraphs().is_empty():
		main_scene.queue_free()
		return "Active Telegraphs must clear on Boss defeat"

	var reward_chest_pos: Vector2i = session.get_dungeon_boss_reward_chest_pos()
	var portal_pos: Vector2i = session.get_dungeon_return_portal_pos()
	if String(session.get_tile(reward_chest_pos).get("tile_id", "")) != "boss_reward_chest":
		main_scene.queue_free()
		return "Boss Reward Chest did not unlock at %s" % str(reward_chest_pos)
	if String(session.get_tile(portal_pos).get("tile_id", "")) != "return_portal":
		main_scene.queue_free()
		return "Return Portal did not unlock at %s" % str(portal_pos)

	# -------------------------------------------------------------------------
	# 8. Open Boss Reward Chest -> Class Set, Dungeon Clear Window, Character Sheet
	# -------------------------------------------------------------------------
	var adj_reward: Vector2i = _find_walkable_adjacent(session, reward_chest_pos)
	if adj_reward.x < 0:
		main_scene.queue_free()
		return "No walkable adjacent tile next to Boss Reward Chest"
	session.set_player_pos_for_test(adj_reward)
	var claim_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(claim_res.get("ok", false)) or String(claim_res.get("action", "")) != "open_boss_reward_chest":
		main_scene.queue_free()
		return "Failed to open Boss Reward Chest via interact: %s" % str(claim_res)
	if bool(session.is_run_over()):
		main_scene.queue_free()
		return "Claiming Boss Reward Chest must NOT end the run"

	var awarded: Array = claim_res.get("rewards", []) as Array
	if awarded.size() < 3:
		main_scene.queue_free()
		return "Expected >=3 Class Set items delivered, got %d" % awarded.size()
	var inv_items: Array = session.get_inventory_items()
	for it_var: Variant in awarded:
		var uid: String = String((it_var as Dictionary).get("uid", ""))
		var in_pack: bool = false
		for inv_var: Variant in inv_items:
			if String((inv_var as Dictionary).get("uid", "")) == uid:
				in_pack = true
				break
		if not in_pack:
			main_scene.queue_free()
			return "Awarded Class Set item '%s' missing from inventory" % uid

	if not clear_window.visible:
		main_scene.queue_free()
		return "Dungeon Clear Floating Window must open on claiming Boss Reward Chest"
	var clear_state: Dictionary = clear_window.call("get_state") as Dictionary
	if String(clear_state.get("dungeon_name", "")) != "Underground Cavern" or int(clear_state.get("clear_count", 0)) != 1:
		main_scene.queue_free()
		return "Unexpected Dungeon Clear Window state: %s" % str(clear_state)
	var cont_btn: Button = clear_window.call("get_continue_button") as Button
	cont_btn.emit_signal("pressed")
	await tree.process_frame
	if clear_window.visible:
		main_scene.queue_free()
		return "Dungeon Clear Floating Window did not dismiss on Continue"

	# Verify Character Sheet shows Cleared x1
	main_scene.call("toggle_character_sheet")
	await tree.process_frame
	var char_modal: Control = main_scene.get_node_or_null("%CharacterSheetModal") as Control
	var clears_text: String = String(char_modal.call("get_dungeon_clears_text"))
	if not clears_text.contains("Underground Cavern") or not clears_text.contains("Cleared ×1"):
		main_scene.queue_free()
		return "Character Sheet should show 'Underground Cavern — Cleared ×1', got '%s'" % clears_text
	main_scene.call("toggle_character_sheet")
	await tree.process_frame

	# -------------------------------------------------------------------------
	# 9. Use Return Portal -> Overworld Entrance
	# -------------------------------------------------------------------------
	session.set_player_pos_for_test(portal_pos)
	var portal_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(portal_res.get("ok", false)) or String(portal_res.get("action", "")) != "use_return_portal":
		main_scene.queue_free()
		return "Failed to use Return Portal: %s" % str(portal_res)
	if bool(session.is_in_dungeon()) or String(session.get_active_map_id()) != "overworld":
		main_scene.queue_free()
		return "Return Portal must return player to Overworld"
	if session.get_player_pos() != session.get_dungeon_entrance_pos():
		main_scene.queue_free()
		return "Return Portal must place player at Overworld dungeon entrance"
	if String(minimap.call("get_header_text")) != "Overworld":
		main_scene.queue_free()
		return "Minimap header should return to 'Overworld', got '%s'" % String(minimap.call("get_header_text"))

	# -------------------------------------------------------------------------
	# 10. Re-enter Underground Cavern -> on_clear Fresh-Seed Reset & Preserved clear_count
	# -------------------------------------------------------------------------
	var reentry_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(reentry_res.get("ok", false)) or not bool(session.is_in_dungeon()) or int(session.get_active_dungeon_depth()) != 1:
		main_scene.queue_free()
		return "Failed to re-enter Underground Cavern at Depth 1: %s" % str(reentry_res)

	var prog_after: Dictionary = session.get_dungeon_progress("underground_cavern")
	if int(prog_after.get("clear_count", 0)) != 1:
		main_scene.queue_free()
		return "clear_count must remain 1 after fresh re-entry, got %d" % int(prog_after.get("clear_count", 0))
	if bool(prog_after.get("boss_defeated", true)) or bool(prog_after.get("reward_claimed", true)) or bool(prog_after.get("pending_reset", true)):
		main_scene.queue_free()
		return "Dungeon clear flags must reset on fresh entry: %s" % str(prog_after)

	var d1_tiles_second_run: Array[String] = _snapshot_tile_ids(session)
	var diff_count: int = 0
	for i: int in range(mini(d1_tiles_first_run.size(), d1_tiles_second_run.size())):
		if d1_tiles_first_run[i] != d1_tiles_second_run[i]:
			diff_count += 1
	if diff_count == 0 and session.get_dungeon_chest_pos() == d1_chest_first_run:
		main_scene.queue_free()
		return "Re-entering cleared Dungeon must generate a fresh-seed Depth 1 layout"

	# Verify all Action Log prose from the expedition is formula-free
	for entry_var: Variant in session.get_action_log():
		var txt: String = String((entry_var as Dictionary).get("text", ""))
		if _contains_raw_formula(txt):
			main_scene.queue_free()
			return "Action Log entry contains raw formula: '%s'" % txt

	main_scene.queue_free()
	return "OK"
