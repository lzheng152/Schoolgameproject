extends RefCounted

## Behavioral TDD tests for Ticket #24: Ranged Weapons, Ammo, Archery Skill & Grid Targeting UX.
## Tests operate at the GameSession simulation seam and Main/WorldRenderer UI seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CharacterSheetModalScript := preload("res://scripts/ui/CharacterSheetModal.gd")
const MainScene := preload("res://scenes/Main.tscn")


func test_01_ranged_items_recipes_starting_gear_and_archery_skill(tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2401, {
		"character_name": "Kael",
		"race_id": "human",
		"class_id": "ranger",
		"run_mode": "standard",
	})
	var reg: Object = session.get_registry()

	# 1. Verify bow, arrows, throwing_knife exist in item catalog and scale with material/quality
	for tid: String in ["bow", "arrows", "throwing_knife"]:
		if reg.get_item_type(tid).is_empty():
			return "Missing item type '%s' in DataRegistry" % tid

	var wood_bow: Dictionary = session.create_item("bow", "wood", "normal")
	var mithril_mw_bow: Dictionary = session.create_item("bow", "mithril", "masterwork")
	if int(mithril_mw_bow.get("power", 0)) <= int(wood_bow.get("power", 0)):
		return "Expected Masterwork Mithril Bow power > Wood Bow power"

	var copper_knife: Dictionary = session.create_item("throwing_knife", "copper", "normal", 5)
	var steel_knife: Dictionary = session.create_item("throwing_knife", "steel", "masterwork", 5)
	if not bool(copper_knife.get("stackable", false)) or int(copper_knife.get("count", 0)) != 5:
		return "Expected throwing_knife to be stackable with count 5, got %s" % str(copper_knife)
	if int(steel_knife.get("power", 0)) <= int(copper_knife.get("power", 0)):
		return "Expected Masterwork Steel Throwing Knife power > Copper Throwing Knife power"

	# 2. Verify crafting recipes for bow, arrows (at workbench), and throwing_knife
	var recipes: Dictionary = reg.get_recipes()
	var found_bow_rec: bool = false
	var found_arrows_workbench: bool = false
	var found_knife_rec: bool = false
	for rec_id: String in recipes.keys():
		var rec: Dictionary = recipes[rec_id]
		var out_id: String = String(rec.get("output_type_id", ""))
		if out_id == "bow":
			found_bow_rec = true
		elif out_id == "arrows" and String(rec.get("station", "")) == "workbench":
			found_arrows_workbench = true
		elif out_id == "throwing_knife":
			found_knife_rec = true
	if not found_bow_rec or not found_arrows_workbench or not found_knife_rec:
		return "Expected recipes for bow (%s), workbench arrows (%s), and throwing_knife (%s)" % [
			str(found_bow_rec), str(found_arrows_workbench), str(found_knife_rec)
		]

	# 3. Verify Ranger starts with equipped bow + 20 arrows + archery Lv.3 (Pot 125%)
	var ranger_eq: Dictionary = session.get_equipment()
	var ranger_wep: Dictionary = ranger_eq.get("weapon", {}) as Dictionary
	if String(ranger_wep.get("base_type_id", "")) != "bow":
		return "Expected Ranger to start with equipped bow, got %s" % str(ranger_wep)
	var arrow_cnt: int = int(session.get_item_count("arrows"))
	if arrow_cnt != 20:
		return "Expected Ranger to start with 20 arrows, got %d" % arrow_cnt

	var archery_skill: Dictionary = session.get_skill("archery")
	if archery_skill.is_empty():
		return "Expected 'archery' skill in CharacterProgression"
	if int(archery_skill.get("level", 0)) != 3 or not is_equal_approx(float(archery_skill.get("potential", 0.0)), 125.0):
		return "Expected Ranger Archery Lv.3 Pot 125%%, got %s" % str(archery_skill)

	# 4. Verify Rogue starts with 8 throwing knives
	var rogue: Object = GameSessionScript.new()
	rogue.start_new_game(2402, {
		"character_name": "Vex",
		"race_id": "human",
		"class_id": "rogue",
		"run_mode": "standard",
	})
	var knife_cnt: int = int(rogue.get_item_count("throwing_knife"))
	if knife_cnt != 8:
		return "Expected Rogue to start with 8 throwing knives, got %d" % knife_cnt

	# 5. Verify CharacterSheetModal renders Archery skill
	var modal: Control = CharacterSheetModalScript.new()
	tree.root.add_child(modal)
	await tree.process_frame
	modal.call("refresh_from_session", session)
	var summary: String = String(modal.call("get_summary_text"))
	modal.queue_free()
	await tree.process_frame
	if not summary.contains("Archery"):
		return "Expected CharacterSheetModal to display Archery skill, got:\n%s" % summary

	return "OK"


func test_02_bresenham_line_of_sight_and_wall_obstacle_blocking(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2403, {
		"character_name": "Kael",
		"race_id": "human",
		"class_id": "ranger",
		"run_mode": "standard",
	})

	var ppos: Vector2i = session.get_player_pos()
	# Verify Bresenham line tiles from ppos to ppos + (4, 0)
	var line: Array[Vector2i] = session.get_line_tiles(ppos, ppos + Vector2i(4, 0))
	if line.size() != 5 or line[0] != ppos or line[4] != ppos + Vector2i(4, 0):
		return "Expected 5-tile horizontal Bresenham line, got %s" % str(line)

	# Find an open horizontal or vertical corridor of 3 tiles around homestead
	var clear_target: Vector2i = Vector2i(-1, -1)
	var mid_tile: Vector2i = Vector2i(-1, -1)
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var t1: Vector2i = ppos + dir
		var t2: Vector2i = ppos + dir * 2
		var t3: Vector2i = ppos + dir * 3
		if session.is_in_bounds(t3) and not session.is_tile_blocking_los(t1) and not session.is_tile_blocking_los(t2) and not session.is_tile_blocking_los(t3):
			if session.get_entity_at(t3).is_empty() and session.get_entity_at(t2).is_empty():
				clear_target = t3
				mid_tile = t2
				break
	if clear_target == Vector2i(-1, -1):
		return "Could not find a 3-tile clear corridor near player start"

	if not bool(session.has_line_of_sight(ppos, clear_target)):
		return "Expected clear line of sight from %s to %s" % [str(ppos), str(clear_target)]

	# Spawn enemy at clear_target, verify it appears in get_targets_in_range()
	var enemy: Dictionary = session.spawn_enemy_for_test("forest_slime", clear_target)
	var targets_before: Array = session.get_targets_in_range()
	var found_before: bool = false
	for t: Variant in targets_before:
		if t is Dictionary and String((t as Dictionary).get("uid", "")) == String(enemy.get("uid", "")):
			found_before = true
	if not found_before:
		return "Expected enemy at %s to be in get_targets_in_range()" % str(clear_target)

	# Place a wood wall on mid_tile to block LOS
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 10))
	session.add_item_to_inventory(session.create_item("ingot", "wood", "normal", 10))
	var place_res: Dictionary = session.place_structure("wood_wall", mid_tile)
	if not bool(place_res.get("ok", false)):
		return "Failed to place blocking wood_wall at %s: %s" % [str(mid_tile), str(place_res)]

	if bool(session.has_line_of_sight(ppos, clear_target)):
		return "Expected wood_wall at %s to block LOS from %s to %s" % [str(mid_tile), str(ppos), str(clear_target)]

	# Spawn a fresh enemy behind the wall at clear_target (the earlier one may have moved during build turns)
	if session.get_entity_at(clear_target).is_empty():
		session.spawn_enemy_for_test("forest_slime", clear_target)
	var blocked_res: Dictionary = session.ranged_attack_tile(clear_target)
	if bool(blocked_res.get("ok", true)) or String(blocked_res.get("reason", "")) != "los_blocked":
		return "Expected ranged attack through wall to fail with 'los_blocked', got %s" % str(blocked_res)
	if int(session.get_item_count("arrows")) != 20:
		return "Blocked shot should not consume arrows; remaining: %d" % int(session.get_item_count("arrows"))

	return "OK"


func test_03_bow_arrows_eagle_eye_throwing_knife_ammo_and_archery_xp(_tree: SceneTree) -> String:
	# 1. Ranger (has Eagle Eye -> bow range 6) vs Warrior with Bow (base range 5)
	var ranger: Object = GameSessionScript.new()
	ranger.start_new_game(2404, {
		"character_name": "Kael",
		"race_id": "human",
		"class_id": "ranger",
		"run_mode": "standard",
	})
	var ranger_info: Dictionary = ranger.get_equipped_ranged_info()
	if not bool(ranger_info.get("is_ranged", false)) or int(ranger_info.get("range", 0)) != 6:
		return "Expected Ranger with Eagle Eye + bow to have range 6, got %s" % str(ranger_info)

	var warrior: Object = GameSessionScript.new()
	warrior.start_new_game(2405, {
		"character_name": "Bram",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	var w_bow: Dictionary = warrior.create_item("bow", "wood", "normal")
	warrior.add_item_to_inventory(w_bow)
	warrior.equip_item(String(w_bow["uid"]))
	var warrior_info: Dictionary = warrior.get_equipped_ranged_info()
	if int(warrior_info.get("range", 0)) != 5:
		return "Expected non-Eagle-Eye bow range 5, got %s" % str(warrior_info)

	# 2. Fire bow at enemy in clear range, verify arrow consumption + Archery XP gain + formula-free prose
	var ppos: Vector2i = ranger.get_player_pos()
	var target_pos: Vector2i = Vector2i(-1, -1)
	for dist: int in [3, 4, 2]:
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var cand: Vector2i = ppos + dir * dist
			if ranger.is_in_bounds(cand) and ranger.has_line_of_sight(ppos, cand) and ranger.get_entity_at(cand).is_empty() and not ranger.is_tile_blocking_los(cand):
				target_pos = cand
				break
		if target_pos != Vector2i(-1, -1):
			break
	if target_pos == Vector2i(-1, -1):
		return "Could not find open tile for bow shot test"

	ranger.spawn_enemy_for_test("forest_slime", target_pos)
	var arch_xp_before: float = float(ranger.get_skill("archery").get("xp", 0.0))
	var arrows_before: int = int(ranger.get_item_count("arrows"))
	var shot_res: Dictionary = ranger.ranged_attack_tile(target_pos)
	if not bool(shot_res.get("ok", false)):
		return "Expected bow shot at %s to succeed, got %s" % [str(target_pos), str(shot_res)]
	if int(ranger.get_item_count("arrows")) != arrows_before - 1:
		return "Expected bow shot to consume 1 arrow (%d -> %d)" % [arrows_before, int(ranger.get_item_count("arrows"))]
	var arch_xp_after: float = float(ranger.get_skill("archery").get("xp", 0.0))
	var arch_lv_after: int = int(ranger.get_skill("archery").get("level", 1))
	if arch_xp_after <= arch_xp_before and arch_lv_after <= 3:
		return "Expected bow shot to train archery skill XP"

	# 3. Out of arrows fails gracefully with plain prose
	var no_ammo_res: Dictionary = warrior.ranged_attack_tile(warrior.get_player_pos() + Vector2i(2, 0))
	if bool(no_ammo_res.get("ok", true)) or String(no_ammo_res.get("reason", "")) != "out_of_ammo":
		return "Expected bow without arrows to fail with 'out_of_ammo', got %s" % str(no_ammo_res)
	var log_entries: Array = warrior.get_action_log()
	var last_log: String = String((log_entries[log_entries.size() - 1] as Dictionary).get("text", "")) if not log_entries.is_empty() else ""
	if not last_log.to_lower().contains("arrow"):
		return "Expected plain-prose out-of-arrows message in Action Log, got '%s'" % last_log

	# 4. Throwing Knife: range 3, consumes 1 from stack, fails cleanly when depleted
	var rogue: Object = GameSessionScript.new()
	rogue.start_new_game(2406, {
		"character_name": "Vex",
		"race_id": "human",
		"class_id": "rogue",
		"run_mode": "standard",
	})
	# Equip starting throwing knives
	var knife_uid: String = ""
	for it: Dictionary in rogue.get_inventory_items():
		if String(it.get("base_type_id", "")) == "throwing_knife":
			knife_uid = String(it.get("uid", ""))
			break
	if knife_uid.is_empty():
		return "Rogue missing throwing_knife in inventory"
	rogue.equip_item(knife_uid)
	var r_info: Dictionary = rogue.get_equipped_ranged_info()
	if not bool(r_info.get("is_ranged", false)) or int(r_info.get("range", 0)) != 3 or int(r_info.get("ammo_count", 0)) != 8:
		return "Expected Rogue equipped throwing_knife range 3 count 8, got %s" % str(r_info)

	var rp: Vector2i = rogue.get_player_pos()
	var k_target: Vector2i = Vector2i(-1, -1)
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cand: Vector2i = rp + dir * 2
		if rogue.is_in_bounds(cand) and rogue.has_line_of_sight(rp, cand) and rogue.get_entity_at(cand).is_empty() and not rogue.is_tile_blocking_los(cand):
			k_target = cand
			break
	if k_target == Vector2i(-1, -1):
		return "Could not find open tile for throwing knife test"
	rogue.spawn_enemy_for_test("forest_slime", k_target)
	var throw_res: Dictionary = rogue.ranged_attack_tile(k_target)
	if not bool(throw_res.get("ok", false)):
		return "Expected throwing knife attack to succeed, got %s" % str(throw_res)
	var r_info_after: Dictionary = rogue.get_equipped_ranged_info()
	if int(r_info_after.get("ammo_count", 0)) != 7:
		return "Expected throwing knife stack to decrement from 8 to 7, got %s" % str(r_info_after)

	# Verify throwing knife rejects range 4 target
	var far_pos: Vector2i = rp + Vector2i(4, 0)
	if rogue.is_in_bounds(far_pos) and rogue.get_entity_at(far_pos).is_empty():
		rogue.spawn_enemy_for_test("forest_slime", far_pos)
		var far_res: Dictionary = rogue.ranged_attack_tile(far_pos)
		if bool(far_res.get("ok", true)) or String(far_res.get("reason", "")) != "out_of_range":
			return "Expected throwing knife at range 4 to fail with 'out_of_range', got %s" % str(far_res)

	return "OK"


func test_04_auto_combat_uses_ranged_weapon_within_range_and_los(_tree: SceneTree) -> String:
	var ranger: Object = GameSessionScript.new()
	ranger.start_new_game(2407, {
		"character_name": "Kael",
		"race_id": "human",
		"class_id": "ranger",
		"run_mode": "standard",
	})
	var ppos: Vector2i = ranger.get_player_pos()
	var target_pos: Vector2i = Vector2i(-1, -1)
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cand: Vector2i = ppos + dir * 3
		if ranger.is_in_bounds(cand) and ranger.has_line_of_sight(ppos, cand) and ranger.get_entity_at(cand).is_empty() and not ranger.is_tile_blocking_los(cand):
			target_pos = cand
			break
	if target_pos == Vector2i(-1, -1):
		return "Could not find open tile at range 3 for Auto-Combat ranged test"

	var enemy: Dictionary = ranger.spawn_enemy_for_test("forest_slime", target_pos)
	var arrows_before: int = int(ranger.get_item_count("arrows"))
	ranger.set_auto_combat(true, String(enemy["uid"]), "balanced")
	var step_res: Dictionary = ranger.step_auto_combat()
	if not bool(step_res.get("ok", false)) or String(step_res.get("action", "")) != "ranged_attack":
		return "Expected Auto-Combat to fire ranged weapon at range 3 enemy, got %s" % str(step_res)
	if ranger.get_player_pos() != ppos:
		return "Expected Auto-Combat ranger to fire from place instead of walking in"
	if int(ranger.get_item_count("arrows")) != arrows_before - 1:
		return "Expected Auto-Combat ranged shot to consume 1 arrow"

	return "OK"


func test_05_ui_grid_targeting_overlay_tab_cycling_and_click_shot_e2e(tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2408, {
		"character_name": "Kael",
		"race_id": "human",
		"class_id": "ranger",
		"run_mode": "standard",
	})

	# Find two distinct open tiles in LOS within bow range
	var ppos: Vector2i = session.get_player_pos()
	var spots: Array[Vector2i] = []
	for offset: Vector2i in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(3, 0), Vector2i(0, 3)]:
		var cand: Vector2i = ppos + offset
		if session.is_in_bounds(cand) and session.has_line_of_sight(ppos, cand) and session.get_entity_at(cand).is_empty() and not session.is_tile_blocking_los(cand):
			spots.append(cand)
			if spots.size() >= 2:
				break
	if spots.size() < 2:
		return "Could not find 2 clear target spots around player"

	session.spawn_enemy_for_test("forest_slime", spots[0])
	session.spawn_enemy_for_test("forest_slime", spots[1])

	var app_state: Node = tree.root.get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("active_session", session)

	var main: Node = MainScene.instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	await tree.process_frame

	# 1. Enter targeting mode via T key
	var t_ev: InputEventKey = InputEventKey.new()
	t_ev.keycode = KEY_T
	t_ev.physical_keycode = KEY_T
	t_ev.pressed = true
	main._unhandled_input(t_ev)
	await tree.process_frame

	if not bool(main.call("is_ranged_targeting_active")):
		main.queue_free()
		await tree.process_frame
		return "Expected KEY_T to activate ranged targeting mode"

	var renderer: Node = main.get_node_or_null("%WorldRenderer")
	if renderer == null:
		main.queue_free()
		await tree.process_frame
		return "Missing WorldRenderer in Main scene"

	var overlay_1: Dictionary = renderer.call("get_targeting_overlay_state")
	if not bool(overlay_1.get("active", false)):
		main.queue_free()
		await tree.process_frame
		return "Expected WorldRenderer targeting overlay active"
	if (overlay_1.get("range_tiles", []) as Array).is_empty():
		main.queue_free()
		await tree.process_frame
		return "Expected WorldRenderer range_tiles highlight to be populated"
	if (overlay_1.get("los_tiles", []) as Array).is_empty():
		main.queue_free()
		await tree.process_frame
		return "Expected WorldRenderer los_tiles path highlight to be populated"
	var first_target: Vector2i = overlay_1.get("target_pos", Vector2i(-1, -1))

	# 2. Press Tab while targeting: should cycle to second target, NOT open Widget Manager
	var tab_ev: InputEventKey = InputEventKey.new()
	tab_ev.keycode = KEY_TAB
	tab_ev.physical_keycode = KEY_TAB
	tab_ev.pressed = true
	main._unhandled_input(tab_ev)
	await tree.process_frame

	var overlay_2: Dictionary = renderer.call("get_targeting_overlay_state")
	var second_target: Vector2i = overlay_2.get("target_pos", Vector2i(-1, -1))
	if second_target == first_target:
		main.queue_free()
		await tree.process_frame
		return "Expected Tab while targeting to cycle from %s to a different target, stayed at %s" % [str(first_target), str(second_target)]
	var wm_win: Control = main.call("get_widget_manager_window") as Control
	if wm_win != null and wm_win.visible:
		main.queue_free()
		await tree.process_frame
		return "Expected Tab during ranged targeting NOT to open Widget Manager"

	# 3. Fire at the targeted tile via confirm_ranged_target (same path as mouse click)
	var arrows_before: int = int(session.get_item_count("arrows"))
	var fire_res: Dictionary = main.call("confirm_ranged_target", second_target)
	await tree.process_frame
	if not bool(fire_res.get("ok", false)):
		main.queue_free()
		await tree.process_frame
		return "Expected confirm_ranged_target(%s) to succeed, got %s" % [str(second_target), str(fire_res)]
	if int(session.get_item_count("arrows")) != arrows_before - 1:
		main.queue_free()
		await tree.process_frame
		return "Expected confirm_ranged_target to consume 1 arrow"

	# 4. Cancel targeting and verify Tab still opens Widget Manager normally
	main.call("cancel_ranged_targeting")
	await tree.process_frame
	if bool(main.call("is_ranged_targeting_active")):
		main.queue_free()
		await tree.process_frame
		return "Expected cancel_ranged_targeting() to deactivate targeting"

	var tab_ev2: InputEventKey = InputEventKey.new()
	tab_ev2.keycode = KEY_TAB
	tab_ev2.physical_keycode = KEY_TAB
	tab_ev2.pressed = true
	main._unhandled_input(tab_ev2)
	await tree.process_frame
	var wm_opened: bool = wm_win != null and wm_win.visible

	main.queue_free()
	await tree.process_frame

	if not wm_opened:
		return "Expected Tab outside targeting mode to still open Widget Manager"

	# 5. Verify formula-free prose in ranged combat Action Log
	var banned: Array[String] = ["->", "1d7+", "1d5+", "[Combat]", "[XP", "base_xp", "Roll "]
	for entry: Dictionary in session.get_action_log():
		var txt: String = String(entry.get("text", ""))
		for tok: String in banned:
			if txt.contains(tok):
				return "Forbidden raw formula token '%s' in Action Log: %s" % [tok, txt]

	return "OK"

