extends RefCounted

## Behavioral tests for Base Building, Storage Chests & Bed Sleeping (Ticket #7 / v0.7.0).
## Tests at two seams:
## 1. GameSession simulation facade (JSON registry, placement, walls/doors, stations, chests, beds).
## 2. Real Godot scene tree (Main + BuildModal + ChestModal).

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func test_01_all_10_buildables_loaded_from_json(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var reg: Object = session.get_registry()
	var structures: Dictionary = reg.get_structures()

	var expected_ids: Array[String] = [
		"wood_floor",
		"wood_wall",
		"door",
		"storage_chest",
		"bed",
		"cooking_station",
		"workbench",
		"sawmill",
		"furnace",
		"anvil",
	]
	if structures.size() != 10:
		return "Expected 10 buildable structures in JSON registry, got %d" % structures.size()

	for sid: String in expected_ids:
		var def: Dictionary = reg.get_structure_def(sid)
		if def.is_empty():
			return "Missing structure definition for '%s'" % sid
		var costs: Variant = def.get("costs", [])
		if not (costs is Array) or (costs as Array).is_empty():
			return "Structure '%s' must define non-empty material costs" % sid
		if not def.has("walkable") or not def.has("interactive"):
			return "Structure '%s' must define walkability and interactive behavior" % sid

	if bool(reg.get_structure_def("wood_wall")["walkable"]):
		return "Wood Wall must have walkable=false"
	if not bool(reg.get_structure_def("wood_floor")["walkable"]):
		return "Wood Floor must have walkable=true"
	if String(reg.get_structure_def("door")["interactive"]) != "toggle_door":
		return "Door must have interactive='toggle_door'"
	if String(reg.get_structure_def("storage_chest")["interactive"]) != "open_chest":
		return "Storage Chest must have interactive='open_chest'"
	if String(reg.get_structure_def("bed")["interactive"]) != "sleep":
		return "Bed must have interactive='sleep'"

	return "OK"


func test_02_placement_validation_walls_and_door_toggling(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var ppos: Vector2i = session.get_player_pos()
	var east_pos: Vector2i = ppos + Vector2i(1, 0)
	var south_pos: Vector2i = ppos + Vector2i(0, 1)

	# Without materials, placement must fail with insufficient_materials
	var no_mat_check: Dictionary = session.can_place_structure("wood_wall", east_pos)
	if bool(no_mat_check.get("ok", true)) or String(no_mat_check.get("reason", "")) != "insufficient_materials":
		return "Expected insufficient_materials when lacking Wood Logs, got: %s" % str(no_mat_check)

	# Give player Wood Logs
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 10))

	# Cannot place non-walkable wall on player's own tile
	var on_player: Dictionary = session.can_place_structure("wood_wall", ppos)
	if bool(on_player.get("ok", true)):
		return "Should not allow placing Wood Wall on player's current tile"

	# Place Wood Floor first, then Wood Wall on top of it
	var floor_res: Dictionary = session.place_structure("wood_floor", east_pos)
	if not bool(floor_res.get("ok", false)) or String(floor_res.get("sfx", "")) != "build":
		return "Placing Wood Floor should succeed with 'build' sfx, got: %s" % str(floor_res)
	if int(session.get_item_count("log", "wood")) != 9:
		return "Wood Floor should consume 1 Wood Log (remaining expected 9, got %d)" % int(session.get_item_count("log", "wood"))

	var wall_res: Dictionary = session.place_structure("wood_wall", east_pos)
	if not bool(wall_res.get("ok", false)):
		return "Placing Wood Wall on top of Wood Floor should succeed, got: %s" % str(wall_res)
	if int(session.get_item_count("log", "wood")) != 7:
		return "Wood Wall should consume 2 Wood Logs (remaining expected 7, got %d)" % int(session.get_item_count("log", "wood"))

	# Duplicate object on same tile must be rejected
	var dup_res: Dictionary = session.place_structure("wood_wall", east_pos)
	if bool(dup_res.get("ok", true)):
		return "Should reject placing second object structure on occupied tile"

	# Wood Wall must block player movement
	var move_blocked: Dictionary = session.move_player(Vector2i(1, 0))
	if bool(move_blocked.get("ok", true)) or session.get_player_pos() != ppos:
		return "Wood Wall must block player movement"

	# Place Door south of player (starts closed -> blocks movement)
	var door_res: Dictionary = session.place_structure("door", south_pos)
	if not bool(door_res.get("ok", false)):
		return "Placing Door should succeed, got: %s" % str(door_res)
	var door_struct: Dictionary = session.get_structure_at(south_pos)
	if bool(door_struct.get("is_open", true)):
		return "Newly placed Door should start closed"

	# Toggle Door open -> player can walk through it
	var toggle_open: Dictionary = session.toggle_door(south_pos)
	if not bool(toggle_open.get("ok", false)) or not bool(toggle_open.get("is_open", false)):
		return "toggle_door should open closed Door, got: %s" % str(toggle_open)
	if String(toggle_open.get("sfx", "")) != "door":
		return "toggle_door should return 'door' sfx"

	var step_through: Dictionary = session.move_player(Vector2i(0, 1))
	if not bool(step_through.get("ok", false)) or session.get_player_pos() != south_pos:
		return "Player should be able to walk onto an open Door"

	# Step off and close Door -> blocks again
	session.move_player(Vector2i(0, -1))
	var toggle_close: Dictionary = session.toggle_door(south_pos)
	if not bool(toggle_close.get("ok", false)) or bool(toggle_close.get("is_open", true)):
		return "toggle_door should close open Door"

	var blocked_door: Dictionary = session.move_player(Vector2i(0, 1))
	if bool(blocked_door.get("ok", true)):
		return "Closed Door should block direct movement (or toggle on bump, not step through)"

	return "OK"


func test_03_placed_stations_unlock_proximity_checks(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var ppos: Vector2i = session.get_player_pos()

	# Give enough materials for all 5 crafting/cooking stations
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 20))
	session.add_item_to_inventory(session.create_item("ore", "stone", "normal", 20))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 5))

	var stations: Array[Dictionary] = [
		{"id": "cooking_station", "offset": Vector2i(1, 0)},
		{"id": "workbench", "offset": Vector2i(-1, 0)},
		{"id": "sawmill", "offset": Vector2i(0, 1)},
		{"id": "furnace", "offset": Vector2i(1, 1)},
		{"id": "anvil", "offset": Vector2i(-1, 1)},
	]

	for entry: Dictionary in stations:
		var sid: String = String(entry["id"])
		if bool(session.has_nearby_station(sid)):
			return "Station '%s' should not be nearby before placement" % sid
		var pos: Vector2i = ppos + (entry["offset"] as Vector2i)
		var res: Dictionary = session.place_structure(sid, pos)
		if not bool(res.get("ok", false)):
			return "Failed to place station '%s' at %s: %s" % [sid, str(pos), str(res)]
		if not bool(session.has_nearby_station(sid)):
			return "Station '%s' should satisfy proximity check immediately after placement" % sid

	var nearby: Array[String] = session.get_nearby_stations()
	for entry: Dictionary in stations:
		var sid: String = String(entry["id"])
		if not (sid in nearby):
			return "Expected nearby stations to include '%s', got: %s" % [sid, str(nearby)]

	# Move player far away -> placed stations should no longer be nearby
	session.set_player_pos_for_test(Vector2i(1, 1))
	for entry: Dictionary in stations:
		var sid: String = String(entry["id"])
		if bool(session.has_nearby_station(sid)):
			return "Station '%s' should not satisfy proximity check when player is far away" % sid

	return "OK"


func test_04_storage_chest_transfer_bed_sleeping_and_serialization(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var ppos: Vector2i = session.get_player_pos()

	# Place a Storage Chest adjacent to player
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 5))
	var chest_pos: Vector2i = ppos + Vector2i(1, 0)
	var chest_res: Dictionary = session.place_structure("storage_chest", chest_pos)
	if not bool(chest_res.get("ok", false)):
		return "Failed to place Storage Chest: %s" % str(chest_res)

	# Add heavy ore stack so player becomes Overburdened (> 150% of 17.0 kg = 25.5 kg)
	var heavy_ore: Dictionary = session.create_item("ore", "iron", "normal", 20)
	session.add_item_to_inventory(heavy_ore)
	var weight_before: float = float(session.get_vitals()["carry_weight"])
	var enc_before: String = String(session.get_encumbrance_state()["tier"])
	if enc_before != "overburdened":
		return "Expected player to be overburdened with 20 Iron Ore, got %s (%.1f kg)" % [enc_before, weight_before]

	# Interacting with chest returns open_chest action
	var inter_res: Dictionary = session.interact_structure(chest_pos)
	if not bool(inter_res.get("ok", false)) or String(inter_res.get("action", "")) != "open_chest":
		return "Interacting with Storage Chest should return action='open_chest', got: %s" % str(inter_res)

	# Deposit 15 Iron Ore into chest -> live carry weight drops and player is no longer overburdened
	var ore_uid: String = String(heavy_ore["uid"])
	var dep_res: Dictionary = session.deposit_to_chest(chest_pos, ore_uid, 15)
	if not bool(dep_res.get("ok", false)):
		return "deposit_to_chest failed: %s" % str(dep_res)

	var weight_after_dep: float = float(session.get_vitals()["carry_weight"])
	if weight_after_dep >= weight_before:
		return "Carry weight did not decrease after depositing into chest (before=%.2f, after=%.2f)" % [weight_before, weight_after_dep]
	if String(session.get_encumbrance_state()["tier"]) == "overburdened":
		return "Expected player to no longer be overburdened after offloading 15 Iron Ore"

	var chest_items: Array[Dictionary] = session.get_chest_items(chest_pos)
	if chest_items.size() != 1 or int(chest_items[0].get("count", 0)) != 15:
		return "Expected 15 Iron Ore inside chest, got: %s" % str(chest_items)

	# Withdraw 5 Iron Ore back -> carry weight increases accordingly
	var chest_item_uid: String = String(chest_items[0]["uid"])
	var wd_res: Dictionary = session.withdraw_from_chest(chest_pos, chest_item_uid, 5)
	if not bool(wd_res.get("ok", false)):
		return "withdraw_from_chest failed: %s" % str(wd_res)
	var weight_after_wd: float = float(session.get_vitals()["carry_weight"])
	if weight_after_wd <= weight_after_dep:
		return "Carry weight should increase after withdrawing from chest"
	if int(session.get_chest_items(chest_pos)[0].get("count", 0)) != 10:
		return "Expected 10 Iron Ore remaining in chest"

	# Test Bed 100-turn sleep recovery away from Starter Camp Mat
	var far_pos: Vector2i = ppos + Vector2i(0, 4)
	session.set_player_pos_for_test(far_pos)
	if bool(session.is_near_camp_mat()):
		return "Test setup error: far_pos should not be near Starter Camp Mat"

	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 4))
	var bed_pos: Vector2i = far_pos + Vector2i(1, 0)
	var bed_res: Dictionary = session.place_structure("bed", bed_pos)
	if not bool(bed_res.get("ok", false)):
		return "Failed to place Bed at %s: %s" % [str(bed_pos), str(bed_res)]
	if not bool(session.is_near_bed()) or not bool(session.is_near_sleep_spot()):
		return "Player beside placed Bed should satisfy is_near_bed() and is_near_sleep_spot()"

	session.consume_stamina(40)
	session.apply_damage(35, "test")
	var turns_before: int = int(session.get_time_state()["total_turns"])
	var sleep_res: Dictionary = session.interact_structure(bed_pos)
	if not bool(sleep_res.get("ok", false)) or String(sleep_res.get("sleep_spot", "")) != "Bed":
		return "Interacting with Bed should trigger Bed sleep, got: %s" % str(sleep_res)
	if int(session.get_time_state()["total_turns"]) != turns_before + 100:
		return "Sleeping in Bed must advance exactly 100 turns"
	if int(session.get_vitals()["stamina"]) != int(session.get_vitals()["max_stamina"]):
		return "Sleeping in Bed must restore full Stamina"
	if int(sleep_res.get("hp_restored", 0)) <= 0:
		return "Sleeping in Bed must restore HP"

	# Verify BuildingSystem serialization round-trip preserves structures and chest contents
	var saved_state: Dictionary = session.get_building_state()
	var session2: Object = GameSessionScript.new()
	session2.start_new_game(12345)
	session2.restore_building_state(saved_state)
	if String(session2.get_structure_at(chest_pos).get("id", "")) != "storage_chest":
		return "Serialization round-trip lost Storage Chest"
	if String(session2.get_structure_at(bed_pos).get("id", "")) != "bed":
		return "Serialization round-trip lost Bed"
	var restored_chest: Array[Dictionary] = session2.get_chest_items(chest_pos)
	if restored_chest.size() != 1 or int(restored_chest[0].get("count", 0)) != 10:
		return "Serialization round-trip lost Storage Chest contents: %s" % str(restored_chest)

	return "OK"


func test_05_ui_build_menu_placement_preview_and_chest_modal(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"

	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 15))
	session.add_item_to_inventory(session.create_item("ore", "iron", "normal", 16))
	app_state.set("active_session", session)

	var packed: Resource = load("res://scenes/Main.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"

	var main_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var build_btn: Button = main_scene.get_node_or_null("%BuildButton") as Button
	var build_modal: Control = main_scene.get_node_or_null("%BuildModal") as Control
	var chest_modal: Control = main_scene.get_node_or_null("%ChestModal") as Control
	var build_banner: PanelContainer = main_scene.get_node_or_null("%BuildBanner") as PanelContainer
	var banner_lbl: Label = main_scene.get_node_or_null("%BuildBannerLabel") as Label
	var weight_label: Label = main_scene.get_node_or_null("%WeightLabel") as Label
	var sleep_btn: Button = main_scene.get_node_or_null("%SleepButton") as Button

	if build_btn == null or build_modal == null or chest_modal == null or build_banner == null or banner_lbl == null or weight_label == null or sleep_btn == null:
		main_scene.queue_free()
		return "Missing required Build/Chest UI nodes in Main scene"

	# Open Build Menu via HUD BuildButton
	build_btn.emit_signal("pressed")
	await tree.process_frame
	if not build_modal.visible:
		main_scene.queue_free()
		return "BuildModal should open when BuildButton is pressed"

	var summary: String = String(build_modal.call("get_summary_text"))
	for expected_name: String in ["Wood Floor", "Wood Wall", "Door", "Storage Chest", "Bed", "Cooking Station", "Workbench", "Sawmill", "Furnace", "Anvil"]:
		if not summary.contains(expected_name):
			main_scene.queue_free()
			return "BuildModal missing structure '%s' in summary" % expected_name

	# Select Storage Chest and enter placement preview mode
	build_modal.call("select_structure_id", "storage_chest")
	var place_btn: Button = build_modal.get_node_or_null("%SelectBuildButton") as Button
	place_btn.emit_signal("pressed")
	await tree.process_frame

	if build_modal.visible or not bool(main_scene.call("is_build_placement_active")):
		main_scene.queue_free()
		return "Selecting structure should close BuildModal and activate placement preview mode"
	if not build_banner.visible or not banner_lbl.text.contains("VALID"):
		main_scene.queue_free()
		return "BuildBanner should be visible and show VALID for open adjacent tile: %s" % banner_lbl.text

	# Confirm placement via Main API -> places Storage Chest east of player
	var chest_pos: Vector2i = main_scene.call("get_build_cursor_pos")
	var placed: Dictionary = main_scene.call("confirm_build_placement")
	await tree.process_frame
	if not bool(placed.get("ok", false)):
		main_scene.queue_free()
		return "confirm_build_placement failed: %s" % str(placed)

	main_scene.call("cancel_build_placement")
	await tree.process_frame

	# Interact with placed Storage Chest -> opens ChestModal
	main_scene.call("execute_interact")
	await tree.process_frame
	if not chest_modal.visible:
		main_scene.queue_free()
		return "Interacting with adjacent Storage Chest should open ChestModal"

	# Find Iron Ore in player's backpack and deposit stack -> live carry weight drops
	var wt_before: float = float(session.get_vitals()["carry_weight"])
	var inv_items: Array[Dictionary] = session.get_inventory_items()
	var ore_idx: int = -1
	for i: int in range(inv_items.size()):
		if String(inv_items[i].get("base_type_id", "")) == "ore":
			ore_idx = i
			break
	if ore_idx < 0:
		main_scene.queue_free()
		return "Expected Iron Ore in backpack for ChestModal test"

	chest_modal.call("select_player_item_index", ore_idx)
	var dep_all_btn: Button = chest_modal.get_node_or_null("%DepositAllButton") as Button
	dep_all_btn.emit_signal("pressed")
	await tree.process_frame

	var wt_after_dep: float = float(session.get_vitals()["carry_weight"])
	if wt_after_dep >= wt_before:
		main_scene.queue_free()
		return "Depositing Iron Ore via ChestModal should reduce carry weight immediately"
	if session.get_chest_items(chest_pos).is_empty():
		main_scene.queue_free()
		return "Chest should contain deposited Iron Ore"

	# Withdraw 1 Iron Ore via WithdrawOneButton
	chest_modal.call("select_chest_item_index", 0)
	var wd_one_btn: Button = chest_modal.get_node_or_null("%WithdrawOneButton") as Button
	wd_one_btn.emit_signal("pressed")
	await tree.process_frame
	if float(session.get_vitals()["carry_weight"]) <= wt_after_dep:
		main_scene.queue_free()
		return "Withdrawing from ChestModal should recalculate carry weight upward"

	# Close ChestModal
	var close_chest_btn: Button = chest_modal.get_node_or_null("%CloseChestButton") as Button
	close_chest_btn.emit_signal("pressed")
	await tree.process_frame
	if chest_modal.visible:
		main_scene.queue_free()
		return "CloseChestButton should hide ChestModal"

	# Move away from Starter Camp Mat -> SleepButton disabled -> place Bed -> SleepButton enabled & sleeps 100t
	var far_pos: Vector2i = session.get_player_pos() + Vector2i(0, 4)
	session.set_player_pos_for_test(far_pos)
	main_scene.call("refresh_ui")
	await tree.process_frame
	if not sleep_btn.disabled:
		main_scene.queue_free()
		return "SleepButton should be disabled when away from Camp Mat and Beds"

	main_scene.call("start_build_placement", "bed")
	main_scene.call("confirm_build_placement")
	main_scene.call("cancel_build_placement")
	await tree.process_frame
	if sleep_btn.disabled:
		main_scene.queue_free()
		return "SleepButton should become enabled after placing a Bed beside the player"

	var turns_before: int = int(session.get_time_state()["total_turns"])
	sleep_btn.emit_signal("pressed")
	await tree.process_frame
	if int(session.get_time_state()["total_turns"]) != turns_before + 100:
		main_scene.queue_free()
		return "Pressing SleepButton beside placed Bed should advance 100 turns"

	main_scene.queue_free()
	await tree.process_frame
	return "OK"
