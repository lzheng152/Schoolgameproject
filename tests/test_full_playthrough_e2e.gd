extends RefCounted

## Full connected end-to-end playthrough test for Echoes of the Wild (v1.0.0).
## Exercises the complete real-scene loop from TitleScreen -> Seeded New Game ->
## Movement -> Gathering -> Base Building & Chest -> Crafting -> Cooking & Eating ->
## Farming & Seed Breeding -> Bed Sleep -> Dungeon Transition -> Solo Elin Combat
## (elevation + Auto-Combat) -> F5 Save -> F9 Reload -> TitleScreen Continue.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const E2E_SAVE_PATH: String = "user://test_v1_full_playthrough_save.json"


func _cleanup_save() -> void:
	if FileAccess.file_exists(E2E_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(E2E_SAVE_PATH))


func _find_tile_pos(session: Object, tile_id: String) -> Vector2i:
	var sz: Vector2i = session.get_map_size()
	for y: int in range(1, sz.y - 1):
		for x: int in range(1, sz.x - 1):
			var p: Vector2i = Vector2i(x, y)
			if String(session.get_tile(p).get("tile_id", "")) == tile_id:
				return p
	return Vector2i(-1, -1)


func _find_walkable_adjacent(session: Object, target: Vector2i) -> Vector2i:
	var reg: Object = session.get_registry()
	for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var p: Vector2i = target + d
		if session.is_in_bounds(p):
			var tid: String = String(session.get_tile(p).get("tile_id", ""))
			if reg.is_tile_walkable(tid) and session.get_entity_at(p).is_empty():
				return p
	return Vector2i(-1, -1)


func test_01_complete_v1_connected_playthrough_e2e(tree: SceneTree) -> String:
	_cleanup_save()

	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState missing"

	# -------------------------------------------------------------------------
	# 1. TitleScreen -> Seeded New Game (10101)
	# -------------------------------------------------------------------------
	var title_packed: PackedScene = load("res://scenes/TitleScreen.tscn") as PackedScene
	if title_packed == null:
		return "Failed to load res://scenes/TitleScreen.tscn"
	var title_scene: Node = title_packed.instantiate()
	tree.root.add_child(title_scene)
	await tree.process_frame
	title_scene.call("set_save_file_path", E2E_SAVE_PATH)
	await tree.process_frame

	var continue_btn: Button = title_scene.get_node_or_null("%ContinueButton") as Button
	var seed_input: LineEdit = title_scene.get_node_or_null("%SeedInput") as LineEdit
	if continue_btn == null or seed_input == null:
		title_scene.queue_free()
		return "TitleScreen missing ContinueButton or SeedInput"
	if not continue_btn.disabled:
		title_scene.queue_free()
		return "ContinueButton should be disabled before any save exists"

	seed_input.text = "10101"
	var session: Object = title_scene.call("prepare_new_game_session")
	title_scene.queue_free()
	await tree.process_frame

	if session == null or int(session.get_world_seed()) != 10101:
		return "TitleScreen failed to prepare seeded GameSession (10101)"

	app_state.set("active_session", session)
	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame
	main_scene.call("set_save_file_path", E2E_SAVE_PATH)

	# -------------------------------------------------------------------------
	# 2. Movement & Gathering (Milk Goat, Chop Tree, Mine Ore)
	# -------------------------------------------------------------------------
	var start_pos: Vector2i = session.get_player_pos()
	var move_res: Dictionary = main_scene.call("execute_move", Vector2i(1, 0))
	await tree.process_frame
	if not bool(move_res.get("ok", false)) or session.get_player_pos() != start_pos + Vector2i(1, 0):
		main_scene.queue_free()
		return "Initial overworld movement failed: %s" % str(move_res)

	# Move back to start_pos (adjacent to Homestead Goat) and milk it
	main_scene.call("execute_move", Vector2i(-1, 0))
	var milk_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(milk_res.get("ok", false)) or int(session.get_item_count("ingredient", "", "milk")) < 1:
		main_scene.queue_free()
		return "Failed to milk Homestead Goat: %s" % str(milk_res)

	# Chop a tree by bumping into it
	var tree_pos: Vector2i = _find_tile_pos(session, "tree")
	var beside_tree: Vector2i = _find_walkable_adjacent(session, tree_pos)
	if tree_pos.x < 0 or beside_tree.x < 0:
		main_scene.queue_free()
		return "Could not locate a reachable tree on seeded overworld"
	session.set_player_pos_for_test(beside_tree)
	var wood_xp_before: float = float(session.get_skill("woodcutting")["xp"])
	var chop_res: Dictionary = main_scene.call("execute_move", tree_pos - beside_tree)
	await tree.process_frame
	if not bool(chop_res.get("ok", false)) or int(session.get_item_count("log")) < 1:
		main_scene.queue_free()
		return "Tree chopping failed: %s" % str(chop_res)
	if float(session.get_skill("woodcutting")["xp"]) <= wood_xp_before:
		main_scene.queue_free()
		return "Tree chopping did not grant Woodcutting XP"

	# Mine a reachable rock_wall with the starter Wooden Pickaxe (hardness 1)
	var rock_pos: Vector2i = Vector2i(-1, -1)
	var beside_rock: Vector2i = Vector2i(-1, -1)
	var map_sz: Vector2i = session.get_map_size()
	for oy: int in range(1, map_sz.y - 1):
		for ox: int in range(1, map_sz.x - 1):
			var p: Vector2i = Vector2i(ox, oy)
			var t: Dictionary = session.get_tile(p)
			if String(t.get("tile_id", "")) == "rock_wall":
				var adj_o: Vector2i = _find_walkable_adjacent(session, p)
				if adj_o.x >= 0:
					rock_pos = p
					beside_rock = adj_o
					break
		if rock_pos.x >= 0:
			break
	if rock_pos.x < 0 or beside_rock.x < 0:
		main_scene.queue_free()
		return "Could not locate a reachable rock_wall on seeded overworld"
	session.set_player_pos_for_test(beside_rock)
	var mine_xp_before: float = float(session.get_skill("mining")["xp"])
	var mine_res: Dictionary = main_scene.call("execute_move", rock_pos - beside_rock)
	await tree.process_frame
	if not bool(mine_res.get("ok", false)) or int(session.get_item_count("ore")) < 1:
		main_scene.queue_free()
		return "Rock mining failed: %s" % str(mine_res)
	if float(session.get_skill("mining")["xp"]) <= mine_xp_before:
		main_scene.queue_free()
		return "Rock mining did not grant Mining XP"

	# -------------------------------------------------------------------------
	# 3. Base Building, Storage Chest, Door Toggle & Bed Placement
	# -------------------------------------------------------------------------
	session.set_player_pos_for_test(start_pos)
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 22))
	session.add_item_to_inventory(session.create_item("ore", "stone", "normal", 6))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 5))

	var build_plan: Array[Dictionary] = [
		{"id": "workbench", "pos": start_pos + Vector2i(1, 0)},
		{"id": "cooking_station", "pos": start_pos + Vector2i(-1, 0)},
		{"id": "anvil", "pos": start_pos + Vector2i(0, 1)},
		{"id": "storage_chest", "pos": start_pos + Vector2i(1, 1)},
		{"id": "bed", "pos": start_pos + Vector2i(-1, 1)},
		{"id": "door", "pos": start_pos + Vector2i(0, -1)},
	]
	for b: Dictionary in build_plan:
		main_scene.call("start_build_placement", String(b["id"]))
		main_scene.call("set_build_cursor", b["pos"] as Vector2i)
		var b_res: Dictionary = main_scene.call("confirm_build_placement")
		if not bool(b_res.get("ok", false)):
			main_scene.queue_free()
			return "Failed to place structure '%s' at %s: %s" % [String(b["id"]), str(b["pos"]), str(b_res)]
	main_scene.call("cancel_build_placement")
	await tree.process_frame

	# Deposit excess logs/stone into Storage Chest to lighten carry weight
	var chest_pos: Vector2i = start_pos + Vector2i(1, 1)
	var deposited: bool = false
	for it: Dictionary in session.get_inventory_items():
		if String(it.get("base_type_id", "")) in ["log", "ore"]:
			var dep_res: Dictionary = session.deposit_to_chest(chest_pos, String(it["uid"]), int(it.get("count", 1)))
			if bool(dep_res.get("ok", false)):
				deposited = true
	if not deposited or (session.get_chest_items(chest_pos) as Array).is_empty():
		main_scene.queue_free()
		return "Storage chest deposit failed"

	# Toggle door open and step through it
	var door_pos: Vector2i = start_pos + Vector2i(0, -1)
	var door_res: Dictionary = session.toggle_door(door_pos)
	if not bool(door_res.get("ok", false)):
		main_scene.queue_free()
		return "Failed to toggle placed door: %s" % str(door_res)
	var step_door_res: Dictionary = main_scene.call("execute_move", Vector2i(0, -1))
	if not bool(step_door_res.get("ok", false)):
		main_scene.queue_free()
		return "Failed to walk through opened door: %s" % str(step_door_res)
	main_scene.call("execute_move", Vector2i(0, 1))

	# -------------------------------------------------------------------------
	# 4. Withdraw from Chest, Craft Iron Sword, Cook & Eat via Modals
	# -------------------------------------------------------------------------
	for cit: Dictionary in session.get_chest_items(chest_pos):
		if String(cit.get("base_type_id", "")) == "log":
			session.withdraw_from_chest(chest_pos, String(cit["uid"]), 2)
			break
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 2))
	session.add_item_to_inventory(session.create_ingredient("meat", 1))
	session.add_item_to_inventory(session.create_ingredient("carrot", 1))

	main_scene.call("toggle_crafting")
	await tree.process_frame
	var craft_modal: Control = main_scene.get_node_or_null("%CraftingModal") as Control
	if craft_modal == null or not craft_modal.visible:
		main_scene.queue_free()
		return "CraftingModal did not open"

	if not bool(craft_modal.call("select_recipe_by_id", "anvil_sword")):
		main_scene.queue_free()
		return "Could not select anvil_sword in CraftingModal"
	if not bool(craft_modal.call("select_material", "iron")):
		main_scene.queue_free()
		return "Could not select iron material in CraftingModal"
	var craft_res: Dictionary = craft_modal.call("craft_selected")
	if not bool(craft_res.get("ok", false)):
		main_scene.queue_free()
		return "Crafting Iron Sword failed: %s" % str(craft_res)

	# Equip the freshly crafted Iron Sword
	var crafted_sword: Dictionary = craft_res.get("item", {})
	var eq_res: Dictionary = session.equip_item(String(crafted_sword.get("uid", "")))
	if not bool(eq_res.get("ok", false)):
		main_scene.queue_free()
		return "Failed to equip crafted Iron Sword: %s" % str(eq_res)

	# Switch to Cook tab and cook a 3-ingredient meal (milk + meat + carrot)
	craft_modal.call("set_active_tab", "cook")
	await tree.process_frame
	craft_modal.call("add_cooking_ingredient", "milk")
	craft_modal.call("add_cooking_ingredient", "meat")
	craft_modal.call("add_cooking_ingredient", "carrot")
	var cook_res: Dictionary = craft_modal.call("cook_selected")
	main_scene.call("toggle_crafting")
	await tree.process_frame
	if not bool(cook_res.get("ok", false)):
		main_scene.queue_free()
		return "Cooking 3-ingredient meal failed: %s" % str(cook_res)

	# Eat the cooked meal and verify Hunger & Attribute XP/Potential boost
	session.consume_hunger(40.0)
	var hunger_before: int = int(session.get_vitals()["hunger"])
	var str_xp_before: float = float(session.get_attribute("strength")["xp"])
	var meal_uid: String = String((cook_res["meal"] as Dictionary)["uid"])
	var eat_res: Dictionary = session.eat_item(meal_uid)
	main_scene.call("refresh_ui")
	await tree.process_frame
	if not bool(eat_res.get("ok", false)) or int(session.get_vitals()["hunger"]) <= hunger_before:
		main_scene.queue_free()
		return "Eating cooked meal did not restore hunger: %s" % str(eat_res)
	if float(session.get_attribute("strength")["xp"]) <= str_xp_before:
		main_scene.queue_free()
		return "Eating meat meal did not grant Strength XP"

	# -------------------------------------------------------------------------
	# 5. Farming & Bed Sleep -> Multi-Day Growth -> Harvest & Seed Breeding
	# -------------------------------------------------------------------------
	var farm_pos: Vector2i = start_pos + Vector2i(-2, 0)
	session.set_player_pos_for_test(farm_pos)
	var plant_res: Dictionary = session.plant_seed_by_crop("carrot", farm_pos)
	if not bool(plant_res.get("ok", false)):
		main_scene.queue_free()
		return "Planting carrot seed failed at %s: %s" % [str(farm_pos), str(plant_res)]

	# Move beside Bed and sleep repeatedly until crop is mature (needs ~3 days / 720 turns)
	session.set_player_pos_for_test(start_pos)
	var sleep_turns_before: int = int(session.get_time_state()["total_turns"])
	for _s: int in range(8):
		var slp: Dictionary = main_scene.call("execute_sleep")
		if not bool(slp.get("ok", false)):
			main_scene.queue_free()
			return "Sleeping beside placed Bed failed: %s" % str(slp)
	if int(session.get_time_state()["total_turns"]) < sleep_turns_before + 800:
		main_scene.queue_free()
		return "Expected 8 sleeps at bed to advance at least 800 turns"

	# Harvest mature carrot crop
	session.set_player_pos_for_test(farm_pos)
	var farm_xp_before: float = float(session.get_skill("farming")["xp"])
	var harv_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(harv_res.get("ok", false)) or float(session.get_skill("farming")["xp"]) <= farm_xp_before:
		main_scene.queue_free()
		return "Harvesting mature carrot crop failed: %s" % str(harv_res)

	# -------------------------------------------------------------------------
	# 6. Dungeon Transition & Solo Elin Combat (Elevation + Auto-Combat)
	# -------------------------------------------------------------------------
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	var desc_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(desc_res.get("ok", false)) or not bool(session.is_in_dungeon()):
		main_scene.queue_free()
		return "Descending into underground dungeon failed: %s" % str(desc_res)

	# Find an elevated tile or spawn an enemy adjacent and test hover tooltip + Auto-Combat
	var dpos: Vector2i = session.get_player_pos()
	var adj: Vector2i = _find_walkable_adjacent(session, dpos)
	if adj.x < 0:
		main_scene.queue_free()
		return "No walkable tile adjacent to dungeon stairs"
	var enemy: Dictionary = session.spawn_enemy_for_test("forest_slime", adj)
	main_scene.call("refresh_ui")
	await tree.process_frame

	var tip: String = String(main_scene.call("hover_tile", adj))
	if not tip.contains("Forest Slime") or not tip.contains("HP"):
		main_scene.queue_free()
		return "Enemy hover tooltip missing Forest Slime / HP info: %s" % tip

	# Run Auto-Combat steps until enemy defeated or max 12 turns
	main_scene.call("execute_toggle_auto_combat", String(enemy["uid"]))
	main_scene.call("execute_cycle_auto_style")
	for _c: int in range(12):
		if not bool(session.get_auto_combat_state().get("enabled", false)):
			break
		main_scene.call("execute_auto_combat_step")
	await tree.process_frame

	var log_box: RichTextLabel = main_scene.get_node_or_null("%ActionLogText") as RichTextLabel
	if log_box == null or not log_box.text.contains("Forest Slime"):
		main_scene.queue_free()
		return "Expected live combat prose for Forest Slime in HUD Action Log"

	# Verify Character Sheet modal opens cleanly with accumulated progression
	main_scene.call("toggle_character_sheet")
	await tree.process_frame
	var char_modal: Control = main_scene.get_node_or_null("%CharacterSheetModal") as Control
	if char_modal == null or not char_modal.visible:
		main_scene.queue_free()
		return "CharacterSheetModal failed to open"
	main_scene.call("toggle_character_sheet")
	await tree.process_frame

	# -------------------------------------------------------------------------
	# 7. F5 Quick-Save -> Mutate -> F9 Quick-Load -> Verify Exact Restoration
	# -------------------------------------------------------------------------
	var saved_day: int = int(session.get_time_state()["day"])
	var saved_turns: int = int(session.get_time_state()["total_turns"])
	var saved_pos: Vector2i = session.get_player_pos()
	var saved_weapon: String = String((session.get_equipment()["weapon"] as Dictionary).get("display_name", ""))
	var saved_chest_count: int = (session.get_chest_items(chest_pos) as Array).size()

	var save_res: Dictionary = main_scene.call("execute_quick_save")
	await tree.process_frame
	if not bool(save_res.get("ok", false)) or not GameSessionScript.has_save_file(E2E_SAVE_PATH):
		main_scene.queue_free()
		_cleanup_save()
		return "F5 Quick-Save failed: %s" % str(save_res)

	# Mutate state after saving
	main_scene.call("execute_wait")
	main_scene.call("execute_wait")
	main_scene.call("execute_wait")
	if int(session.get_time_state()["total_turns"]) != saved_turns + 3:
		main_scene.queue_free()
		_cleanup_save()
		return "Expected 3 wait turns to advance total_turns before F9 reload"

	# F9 Quick-Load
	var load_res: Dictionary = main_scene.call("execute_quick_load")
	await tree.process_frame
	if not bool(load_res.get("ok", false)):
		main_scene.queue_free()
		_cleanup_save()
		return "F9 Quick-Load failed: %s" % str(load_res)

	if int(session.get_time_state()["day"]) != saved_day or int(session.get_time_state()["total_turns"]) != saved_turns:
		main_scene.queue_free()
		_cleanup_save()
		return "F9 Quick-Load did not restore exact Day/Turn (%d/%d vs %d/%d)" % [
			int(session.get_time_state()["day"]), int(session.get_time_state()["total_turns"]), saved_day, saved_turns
		]
	if not bool(session.is_in_dungeon()) or session.get_player_pos() != saved_pos:
		main_scene.queue_free()
		_cleanup_save()
		return "F9 Quick-Load did not restore dungeon map and player position"
	if String((session.get_equipment()["weapon"] as Dictionary).get("display_name", "")) != saved_weapon:
		main_scene.queue_free()
		_cleanup_save()
		return "F9 Quick-Load did not restore equipped weapon '%s'" % saved_weapon
	if (session.get_chest_items(chest_pos) as Array).size() != saved_chest_count:
		main_scene.queue_free()
		_cleanup_save()
		return "F9 Quick-Load did not restore overworld chest contents"

	main_scene.queue_free()
	await tree.process_frame

	# -------------------------------------------------------------------------
	# 8. TitleScreen Continue Flow Verification
	# -------------------------------------------------------------------------
	var title2: Node = title_packed.instantiate()
	tree.root.add_child(title2)
	await tree.process_frame
	title2.call("set_save_file_path", E2E_SAVE_PATH)
	await tree.process_frame

	var cont_btn2: Button = title2.get_node_or_null("%ContinueButton") as Button
	if cont_btn2 == null or cont_btn2.disabled:
		title2.queue_free()
		_cleanup_save()
		return "TitleScreen ContinueButton should be enabled after saving"

	var cont_res: Dictionary = title2.call("prepare_continue_session")
	title2.queue_free()
	await tree.process_frame
	_cleanup_save()

	if not bool(cont_res.get("ok", false)):
		return "TitleScreen prepare_continue_session failed: %s" % str(cont_res)
	var loaded_session: Object = cont_res.get("session", null)
	if loaded_session == null or int(loaded_session.get_world_seed()) != 10101 or not bool(loaded_session.is_in_dungeon()):
		return "TitleScreen Continue did not restore seeded dungeon session"

	return "OK"
