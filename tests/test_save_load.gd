extends RefCounted

## Headless behavioral tests for Ticket #9: Full JSON Save/Load Persistence & Pause Menu.
## Tests strictly at the public GameSession and real Godot scene-tree seams.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")

const TEST_SAVE_BASIC: String = "user://test_t9_basic_save.json"
const TEST_SAVE_CORRUPT: String = "user://test_t9_corrupt_save.json"
const TEST_SAVE_ROUNDTRIP: String = "user://test_t9_full_roundtrip.json"
const TEST_SAVE_MAIN_E2E: String = "user://test_t9_main_e2e.json"
const TEST_SAVE_TITLE_E2E: String = "user://test_t9_title_e2e.json"


func _cleanup_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_01_save_and_load_file_lifecycle_and_error_handling(_tree: SceneTree) -> String:
	_cleanup_file(TEST_SAVE_BASIC)
	_cleanup_file(TEST_SAVE_CORRUPT)

	if GameSessionScript.has_save_file(TEST_SAVE_BASIC):
		return "Expected has_save_file to be false before saving"

	var missing_res: Dictionary = GameSessionScript.load_session_from_file(TEST_SAVE_BASIC)
	if bool(missing_res.get("ok", true)):
		return "Loading a non-existent save file should return ok=false"

	# Write corrupt JSON and verify graceful failure
	var cf: FileAccess = FileAccess.open(TEST_SAVE_CORRUPT, FileAccess.WRITE)
	if cf == null:
		return "Failed to open corrupt test file for writing"
	cf.store_string("{not valid json!!!")
	cf.close()

	var corrupt_res: Dictionary = GameSessionScript.load_session_from_file(TEST_SAVE_CORRUPT)
	_cleanup_file(TEST_SAVE_CORRUPT)
	if bool(corrupt_res.get("ok", true)):
		return "Loading corrupt JSON should return ok=false"

	# Save a real session and reload it
	var session: Object = GameSessionScript.new()
	session.start_new_game(77777)
	session.wait_turn()

	var save_res: Dictionary = session.save_to_file(TEST_SAVE_BASIC)
	if not bool(save_res.get("ok", false)):
		return "save_to_file failed: %s" % str(save_res)
	if String(save_res.get("sfx", "")) != "save":
		return "Expected save_to_file to return sfx='save', got '%s'" % String(save_res.get("sfx", ""))
	if not GameSessionScript.has_save_file(TEST_SAVE_BASIC):
		return "Expected has_save_file to be true after saving"

	var load_res: Dictionary = GameSessionScript.load_session_from_file(TEST_SAVE_BASIC)
	if not bool(load_res.get("ok", false)):
		_cleanup_file(TEST_SAVE_BASIC)
		return "load_session_from_file failed: %s" % str(load_res)
	var loaded: Object = load_res.get("session", null)
	if loaded == null:
		_cleanup_file(TEST_SAVE_BASIC)
		return "load_session_from_file did not return a GameSession instance"
	if int(loaded.get_world_seed()) != 77777:
		_cleanup_file(TEST_SAVE_BASIC)
		return "Loaded world seed mismatch: expected 77777, got %d" % int(loaded.get_world_seed())
	if int(loaded.get_time_state()["total_turns"]) != 1:
		_cleanup_file(TEST_SAVE_BASIC)
		return "Loaded total_turns mismatch: expected 1, got %d" % int(loaded.get_time_state()["total_turns"])

	if not GameSessionScript.delete_save_file(TEST_SAVE_BASIC):
		return "delete_save_file should return true for existing file"
	if GameSessionScript.has_save_file(TEST_SAVE_BASIC):
		return "has_save_file should be false after delete_save_file"

	return "OK"


func test_02_full_round_trip_every_system(_tree: SceneTree) -> String:
	_cleanup_file(TEST_SAVE_ROUNDTRIP)

	var orig: Object = GameSessionScript.new()
	orig.start_new_game(42424)

	# 1. Progression & vitals mutations
	orig.gain_skill_xp("mining", 80.0, "Iron Vein")
	orig.gain_skill_xp("farming", 60.0, "Planting")
	orig.gain_attribute_xp("strength", 40.0, "Training")
	orig.modify_attribute_potential("endurance", 25.0, "Hearty Stew")
	orig.apply_damage(18, "rockfall")
	orig.consume_stamina(14)
	orig.consume_hunger(22.5)

	# 2. Milk Homestead Goat (adjacent to starter position)
	var goat_pos: Vector2i = orig.get_homestead_goat_pos()
	orig.set_player_pos_for_test(goat_pos + Vector2i(-1, 0))
	var milk_res: Dictionary = orig.milk_goat()
	if not bool(milk_res.get("ok", false)):
		return "Failed to milk goat in setup: %s" % str(milk_res)

	# 3. Chop an overworld tree & mine an overworld ore vein
	var chopped_pos: Vector2i = _find_tile_pos(orig, "tree")
	if chopped_pos.x < 0:
		return "Could not find tree on overworld"
	orig.set_player_pos_for_test(chopped_pos + Vector2i(-1, 0))
	var chop_res: Dictionary = orig.chop_tree(chopped_pos)
	if not bool(chop_res.get("ok", false)):
		return "Failed to chop tree in setup: %s" % str(chop_res)

	var mined_ow_pos: Vector2i = _find_tile_pos(orig, "ore_vein")
	if mined_ow_pos.x < 0:
		return "Could not find ore_vein on overworld"
	orig.set_tile_ore_material_for_test(mined_ow_pos, "copper")
	orig.add_item_to_inventory(orig.create_item("pickaxe", "iron", "fine"))
	orig.set_player_pos_for_test(mined_ow_pos + Vector2i(-1, 0))
	var mine_ow_res: Dictionary = orig.mine_tile(mined_ow_pos)
	if not bool(mine_ow_res.get("ok", false)):
		return "Failed to mine overworld ore vein in setup: %s" % str(mine_ow_res)

	# 4. Equipment, crafting, cooking, and quality-tiered seeds
	var sword: Dictionary = orig.create_item("sword", "steel", "superior")
	var armor: Dictionary = orig.create_item("armor", "iron", "fine")
	var ring: Dictionary = orig.create_item("ring", "silver", "masterwork")
	orig.add_item_to_inventory(sword)
	orig.add_item_to_inventory(armor)
	orig.add_item_to_inventory(ring)
	orig.equip_item(String(sword["uid"]))
	orig.equip_item(String(armor["uid"]))
	orig.equip_item(String(ring["uid"]))

	orig.add_item_to_inventory(orig.create_item("log", "wood", "normal", 20))
	orig.add_item_to_inventory(orig.create_item("ore", "stone", "normal", 10))
	orig.add_item_to_inventory(orig.create_ingredient("wheat", 2))
	orig.add_item_to_inventory(orig.create_ingredient("carrot", 2))
	orig.add_item_to_inventory(orig.create_seed("wheat", 2, "superior"))

	# 5. Farming: plant a crop and advance turns so it grows
	var camp_pos: Vector2i = orig.get_camp_mat_pos()
	var farm_pos: Vector2i = camp_pos + Vector2i(0, 2)
	orig.set_player_pos_for_test(farm_pos)
	var plant_res: Dictionary = orig.plant_seed_by_crop("wheat", farm_pos, "superior")
	if not bool(plant_res.get("ok", false)):
		return "Failed to plant superior wheat seed in setup: %s" % str(plant_res)
	for _i: int in range(85):
		orig.wait_turn()

	# 6. Base building: floor, wall, door (toggled open), cooking station, storage chest + deposit
	var build_origin: Vector2i = camp_pos + Vector2i(-2, 0)
	orig.set_player_pos_for_test(build_origin)
	var floor_pos: Vector2i = build_origin + Vector2i(1, 0)
	var door_pos: Vector2i = build_origin + Vector2i(0, -1)
	var chest_pos: Vector2i = build_origin + Vector2i(-1, 0)
	var cook_pos: Vector2i = build_origin + Vector2i(0, 1)

	if not bool(orig.place_structure("wood_floor", floor_pos).get("ok", false)):
		return "Failed to place wood_floor in setup"
	if not bool(orig.place_structure("door", door_pos).get("ok", false)):
		return "Failed to place door in setup"
	if not bool(orig.toggle_door(door_pos).get("ok", false)):
		return "Failed to toggle door in setup"
	if not bool(orig.place_structure("cooking_station", cook_pos).get("ok", false)):
		return "Failed to place cooking_station in setup"
	if not bool(orig.place_structure("storage_chest", chest_pos).get("ok", false)):
		return "Failed to place storage_chest in setup"

	# Cook a meal using the placed cooking station
	var cook_res: Dictionary = orig.cook_meal(["wheat", "carrot", "milk"])
	if not bool(cook_res.get("ok", false)):
		return "Failed to cook meal in setup: %s" % str(cook_res)

	# Deposit wood logs and a meal into the Storage Chest
	var log_uid: String = ""
	for it: Dictionary in orig.get_inventory_items():
		if String(it.get("base_type_id", "")) == "log":
			log_uid = String(it["uid"])
			break
	if log_uid.is_empty():
		return "Missing wood logs for chest deposit"
	var dep_res: Dictionary = orig.deposit_to_chest(chest_pos, log_uid, 3)
	if not bool(dep_res.get("ok", false)):
		return "Failed to deposit logs to storage chest: %s" % str(dep_res)

	# 7. Descend into dungeon, loot chest, combat enemy, enable auto-combat
	orig.set_player_pos_for_test(orig.get_dungeon_entrance_pos())
	var desc_res: Dictionary = orig.descend_dungeon()
	if not bool(desc_res.get("ok", false)):
		return "Failed to descend dungeon in setup: %s" % str(desc_res)

	var d_chest_pos: Vector2i = orig.get_dungeon_chest_pos()
	orig.set_player_pos_for_test(d_chest_pos + Vector2i(-1, 0))
	var loot_res: Dictionary = orig.open_treasure_chest(d_chest_pos)
	if not bool(loot_res.get("ok", false)):
		return "Failed to open dungeon treasure chest in setup: %s" % str(loot_res)

	var spawned_enemy: Dictionary = orig.spawn_enemy_for_test("cave_golem", orig.get_player_pos() + Vector2i(0, 1))
	if spawned_enemy.is_empty():
		return "Failed to spawn test cave_golem in dungeon"
	orig.set_auto_combat(true, String(spawned_enemy["uid"]), "aggressive")
	orig.attack_enemy(String(spawned_enemy["uid"]))

	# Save to disk
	var save_res: Dictionary = orig.save_to_file(TEST_SAVE_ROUNDTRIP)
	if not bool(save_res.get("ok", false)):
		return "Full round-trip save_to_file failed: %s" % str(save_res)

	# Load into a completely fresh session
	var load_res: Dictionary = GameSessionScript.load_session_from_file(TEST_SAVE_ROUNDTRIP)
	_cleanup_file(TEST_SAVE_ROUNDTRIP)
	if not bool(load_res.get("ok", false)):
		return "Full round-trip load_session_from_file failed: %s" % str(load_res)
	var loaded: Object = load_res["session"]

	# --- Assert EXACT equality across every system ---
	if int(loaded.get_world_seed()) != int(orig.get_world_seed()):
		return "world_seed mismatch"
	if String(loaded.get_active_map_id()) != String(orig.get_active_map_id()):
		return "active_map_id mismatch: %s vs %s" % [String(loaded.get_active_map_id()), String(orig.get_active_map_id())]
	if loaded.get_player_pos() != orig.get_player_pos():
		return "player_pos mismatch: %s vs %s" % [str(loaded.get_player_pos()), str(orig.get_player_pos())]
	if loaded.get_camp_mat_pos() != orig.get_camp_mat_pos():
		return "camp_mat_pos mismatch"
	if loaded.get_dungeon_entrance_pos() != orig.get_dungeon_entrance_pos():
		return "dungeon_entrance_pos mismatch"
	if loaded.get_dungeon_stairs_up_pos() != orig.get_dungeon_stairs_up_pos():
		return "dungeon_stairs_up_pos mismatch"
	if loaded.get_dungeon_chest_pos() != orig.get_dungeon_chest_pos():
		return "dungeon_chest_pos mismatch"

	# Time
	if loaded.get_time_state() != orig.get_time_state():
		return "time_state mismatch: %s vs %s" % [str(loaded.get_time_state()), str(orig.get_time_state())]

	# Vitals & collapse & goat cooldown
	if loaded.get_vitals() != orig.get_vitals():
		return "vitals mismatch: %s vs %s" % [str(loaded.get_vitals()), str(orig.get_vitals())]
	if int(loaded.get_collapse_count()) != int(orig.get_collapse_count()):
		return "collapse_count mismatch"
	if bool(loaded.can_milk_goat_today()) != bool(orig.can_milk_goat_today()):
		return "goat milk cooldown mismatch"

	# Attributes & skills
	if not _deep_equal(loaded.get_attributes(), orig.get_attributes()):
		return "attributes mismatch: %s vs %s" % [str(loaded.get_attributes()), str(orig.get_attributes())]
	if not _deep_equal(loaded.get_skills(), orig.get_skills()):
		return "skills mismatch: %s vs %s" % [str(loaded.get_skills()), str(orig.get_skills())]

	# Inventory & Equipment
	if not _deep_equal(loaded.get_inventory_items(), orig.get_inventory_items()):
		return "inventory items mismatch"
	if not _deep_equal(loaded.get_equipment(), orig.get_equipment()):
		return "equipment mismatch"
	if not _deep_equal(loaded.get_equipment_bonuses(), orig.get_equipment_bonuses()):
		return "equipment bonuses mismatch"

	# Crops
	if loaded.get_crop_at(farm_pos) != orig.get_crop_at(farm_pos):
		return "crop at %s mismatch: %s vs %s" % [str(farm_pos), str(loaded.get_crop_at(farm_pos)), str(orig.get_crop_at(farm_pos))]

	# Structures & Storage Chest
	if loaded.get_structure_at(floor_pos) != orig.get_structure_at(floor_pos):
		return "wood_floor structure mismatch"
	if loaded.get_structure_at(door_pos) != orig.get_structure_at(door_pos):
		return "wood_door structure mismatch (is_open)"
	if loaded.get_chest_items(chest_pos) != orig.get_chest_items(chest_pos):
		return "storage chest contents mismatch"

	# Auto-combat state
	if loaded.get_auto_combat_state() != orig.get_auto_combat_state():
		return "auto_combat_state mismatch: %s vs %s" % [str(loaded.get_auto_combat_state()), str(orig.get_auto_combat_state())]

	# Dungeon map state (treasure chest looted + enemies)
	if loaded.get_tile(d_chest_pos) != orig.get_tile(d_chest_pos):
		return "dungeon treasure chest tile mismatch"
	if loaded.get_entities() != orig.get_entities():
		return "dungeon entities mismatch"

	# Action Log
	if loaded.get_action_log() != orig.get_action_log():
		return "action_log mismatch (len %d vs %d)" % [loaded.get_action_log().size(), orig.get_action_log().size()]

	# Ascend back to overworld on both and verify overworld tiles & entities persisted too!
	orig.set_player_pos_for_test(orig.get_dungeon_stairs_up_pos())
	loaded.set_player_pos_for_test(loaded.get_dungeon_stairs_up_pos())
	orig.ascend_dungeon()
	loaded.ascend_dungeon()

	if loaded.get_tile(chopped_pos) != orig.get_tile(chopped_pos):
		return "overworld chopped tree tile mismatch after ascend"
	if loaded.get_tile(mined_ow_pos) != orig.get_tile(mined_ow_pos):
		return "overworld mined ore_vein tile mismatch after ascend"
	if loaded.get_homestead_goat_pos() != orig.get_homestead_goat_pos():
		return "overworld homestead_goat pos mismatch after ascend"
	if loaded.get_entities() != orig.get_entities():
		return "overworld entities mismatch after ascend"

	# Newly created item UID must not collide with existing inventory/equipment UIDs
	var new_item: Dictionary = loaded.create_item("dagger", "iron", "normal")
	var new_uid: String = String(new_item.get("uid", ""))
	for it: Dictionary in loaded.get_inventory_items():
		if String(it.get("uid", "")) == new_uid:
			return "ItemFactory UID counter collided after load: %s" % new_uid

	return "OK"


func _find_tile_pos(session: Object, target_tile_id: String) -> Vector2i:
	var sz: Vector2i = session.get_map_size()
	for y: int in range(1, sz.y - 1):
		for x: int in range(1, sz.x - 1):
			var p: Vector2i = Vector2i(x, y)
			var t: Dictionary = session.get_tile(p)
			if String(t.get("tile_id", "")) == target_tile_id:
				return p
	return Vector2i(-1, -1)


func _deep_equal(a: Variant, b: Variant) -> bool:
	if typeof(a) == TYPE_FLOAT and typeof(b) == TYPE_FLOAT:
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	if a is Dictionary:
		var da: Dictionary = a as Dictionary
		var db: Dictionary = b as Dictionary
		if da.size() != db.size():
			return false
		for k: Variant in da.keys():
			if not db.has(k):
				return false
			if not _deep_equal(da[k], db[k]):
				return false
		return true
	if a is Array:
		var aa: Array = a as Array
		var ab: Array = b as Array
		if aa.size() != ab.size():
			return false
		for i: int in range(aa.size()):
			if not _deep_equal(aa[i], ab[i]):
				return false
		return true
	return a == b


func test_03_pause_menu_f5_quick_save_f9_quick_load_e2e(tree: SceneTree) -> String:
	_cleanup_file(TEST_SAVE_MAIN_E2E)
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"

	var session: Object = GameSessionScript.new()
	session.start_new_game(55555)
	app_state.set("active_session", session)

	var packed: Resource = load("res://scenes/Main.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"

	var main_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame
	main_scene.call("set_save_file_path", TEST_SAVE_MAIN_E2E)

	var pause_modal: Control = main_scene.get_node_or_null("%PauseMenuModal") as Control
	var day_turn_label: Label = main_scene.get_node_or_null("%DayTurnLabel") as Label
	var log_box: RichTextLabel = main_scene.get_node_or_null("%ActionLogText") as RichTextLabel
	if pause_modal == null or day_turn_label == null or log_box == null:
		main_scene.queue_free()
		return "Missing PauseMenuModal, DayTurnLabel, or ActionLogText in Main.tscn"

	if pause_modal.visible:
		main_scene.queue_free()
		return "PauseMenuModal should start hidden"

	# Open Pause Menu (Esc flow)
	main_scene.call("open_pause_menu")
	await tree.process_frame
	if not pause_modal.visible:
		main_scene.queue_free()
		return "PauseMenuModal should be visible after open_pause_menu"

	var resume_btn: Button = pause_modal.get_node_or_null("%ResumeButton") as Button
	var save_btn: Button = pause_modal.get_node_or_null("%SaveGameButton") as Button
	var load_btn: Button = pause_modal.get_node_or_null("%LoadGameButton") as Button
	var controls_btn: Button = pause_modal.get_node_or_null("%PauseControlsButton") as Button
	var title_btn: Button = pause_modal.get_node_or_null("%ReturnToTitleButton") as Button
	var controls_overlay: Control = pause_modal.get_node_or_null("%PauseControlsOverlay") as Control
	if resume_btn == null or save_btn == null or load_btn == null or controls_btn == null or title_btn == null or controls_overlay == null:
		main_scene.queue_free()
		return "PauseMenuModal missing one or more required buttons/overlays"

	if not load_btn.disabled:
		main_scene.queue_free()
		return "PauseMenu LoadGameButton should be disabled when no save exists"

	# Toggle Controls overlay inside Pause Menu
	controls_btn.emit_signal("pressed")
	await tree.process_frame
	if not controls_overlay.visible:
		main_scene.queue_free()
		return "PauseControlsOverlay should open when PauseControlsButton is pressed"
	pause_modal.call("close_controls")
	await tree.process_frame
	if controls_overlay.visible:
		main_scene.queue_free()
		return "PauseControlsOverlay should hide after close_controls"

	# Keyboard navigation: Down moves selection from Resume (0) to Save Game (1)
	var down_ev: InputEventAction = InputEventAction.new()
	down_ev.action = "move_down"
	down_ev.pressed = true
	if not bool(pause_modal.call("handle_modal_key_event", down_ev)):
		main_scene.queue_free()
		return "PauseMenuModal should handle move_down key navigation"
	if int(pause_modal.call("get_selected_index")) != 1:
		main_scene.queue_free()
		return "Expected selected index 1 (Save Game) after move_down, got %d" % int(pause_modal.call("get_selected_index"))

	# Resume via button
	resume_btn.emit_signal("pressed")
	await tree.process_frame
	if pause_modal.visible:
		main_scene.queue_free()
		return "PauseMenuModal should hide after pressing ResumeButton"

	# Move & wait to create a distinct game state, then F5 quick-save
	main_scene.call("execute_move", Vector2i(1, 0))
	main_scene.call("execute_wait")
	main_scene.call("execute_wait")
	await tree.process_frame

	var saved_pos: Vector2i = session.get_player_pos()
	var saved_turns: int = int(session.get_time_state()["total_turns"])
	var save_res: Dictionary = main_scene.call("execute_quick_save")
	await tree.process_frame
	if not bool(save_res.get("ok", false)):
		main_scene.queue_free()
		_cleanup_file(TEST_SAVE_MAIN_E2E)
		return "Main.execute_quick_save failed: %s" % str(save_res)
	if not log_box.text.contains("Game saved"):
		main_scene.queue_free()
		_cleanup_file(TEST_SAVE_MAIN_E2E)
		return "ActionLogText should display save feedback after quick-save"

	# Mutate state after save
	main_scene.call("execute_move", Vector2i(0, 1))
	main_scene.call("execute_wait")
	main_scene.call("execute_wait")
	await tree.process_frame
	if session.get_player_pos() == saved_pos or int(session.get_time_state()["total_turns"]) == saved_turns:
		main_scene.queue_free()
		_cleanup_file(TEST_SAVE_MAIN_E2E)
		return "Expected session state to diverge after post-save actions"

	# Open Pause Menu and verify Load Game is now enabled, then trigger Load Game
	main_scene.call("open_pause_menu")
	await tree.process_frame
	if load_btn.disabled:
		main_scene.queue_free()
		_cleanup_file(TEST_SAVE_MAIN_E2E)
		return "PauseMenu LoadGameButton should be enabled after saving"

	load_btn.emit_signal("pressed")
	await tree.process_frame
	if pause_modal.visible:
		main_scene.queue_free()
		_cleanup_file(TEST_SAVE_MAIN_E2E)
		return "PauseMenuModal should close after loading game"
	if session.get_player_pos() != saved_pos:
		main_scene.queue_free()
		_cleanup_file(TEST_SAVE_MAIN_E2E)
		return "Quick-load did not restore saved player_pos"
	if int(session.get_time_state()["total_turns"]) != saved_turns:
		main_scene.queue_free()
		_cleanup_file(TEST_SAVE_MAIN_E2E)
		return "Quick-load did not restore saved total_turns"
	if not day_turn_label.text.contains("%d/240" % saved_turns):
		main_scene.queue_free()
		_cleanup_file(TEST_SAVE_MAIN_E2E)
		return "HUD DayTurnLabel did not refresh to restored turn: %s" % day_turn_label.text

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_SAVE_MAIN_E2E)
	return "OK"


func test_04_title_screen_continue_restores_saved_session_e2e(tree: SceneTree) -> String:
	_cleanup_file(TEST_SAVE_TITLE_E2E)
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"

	# Create and save a session with distinctive state
	var orig: Object = GameSessionScript.new()
	orig.start_new_game(98765)
	orig.add_item_to_inventory(orig.create_item("sword", "mithril", "masterwork"))
	orig.sleep_at_camp()
	orig.sleep_at_camp()
	orig.sleep_at_camp()
	var save_res: Dictionary = orig.save_to_file(TEST_SAVE_TITLE_E2E)
	if not bool(save_res.get("ok", false)):
		return "Failed to write title continue test save"

	var packed: Resource = load("res://scenes/TitleScreen.tscn")
	if packed == null or not (packed is PackedScene):
		_cleanup_file(TEST_SAVE_TITLE_E2E)
		return "Failed to load res://scenes/TitleScreen.tscn"

	var title_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(title_scene)
	await tree.process_frame
	title_scene.call("set_save_file_path", TEST_SAVE_TITLE_E2E)

	var continue_btn: Button = title_scene.get_node_or_null("%ContinueButton") as Button
	if continue_btn == null:
		title_scene.queue_free()
		_cleanup_file(TEST_SAVE_TITLE_E2E)
		return "Missing ContinueButton on TitleScreen"
	if continue_btn.disabled:
		title_scene.queue_free()
		_cleanup_file(TEST_SAVE_TITLE_E2E)
		return "ContinueButton should be enabled when a valid save file exists"
	if not continue_btn.text.contains("Day 2"):
		title_scene.queue_free()
		_cleanup_file(TEST_SAVE_TITLE_E2E)
		return "ContinueButton should display saved Day metadata, got: %s" % continue_btn.text

	# Trigger Continue session preparation
	var cont_res: Dictionary = title_scene.call("prepare_continue_session")
	if not bool(cont_res.get("ok", false)):
		title_scene.queue_free()
		_cleanup_file(TEST_SAVE_TITLE_E2E)
		return "TitleScreen.prepare_continue_session failed: %s" % str(cont_res)

	var active: Object = app_state.get("active_session")
	if active == null or int(active.get_world_seed()) != 98765:
		title_scene.queue_free()
		_cleanup_file(TEST_SAVE_TITLE_E2E)
		return "AppState.active_session did not receive restored world seed 98765"
	if int(active.get_time_state()["day"]) != int(orig.get_time_state()["day"]):
		title_scene.queue_free()
		_cleanup_file(TEST_SAVE_TITLE_E2E)
		return "Restored session day mismatch"
	if not bool(active.has_item("sword", "mithril", 1)):
		title_scene.queue_free()
		_cleanup_file(TEST_SAVE_TITLE_E2E)
		return "Restored session missing Masterwork Mithril Sword"

	# Delete save file and verify Continue disables cleanly
	GameSessionScript.delete_save_file(TEST_SAVE_TITLE_E2E)
	title_scene.call("refresh_continue_button")
	if not continue_btn.disabled:
		title_scene.queue_free()
		return "ContinueButton should become disabled after save file is deleted"

	title_scene.queue_free()
	await tree.process_frame
	return "OK"
