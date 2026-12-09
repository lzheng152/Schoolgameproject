extends SceneTree

## Visual verification screenshot harness for Echoes of the Wild.
## Run without --headless:
##   $env:SCREENSHOT_OUT_DIR = "<dir>"; Godot_v4.7.2-stable_win64_console.exe --path . --script res://tests/capture_screenshots.gd

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var out_dir: String = OS.get_environment("SCREENSHOT_OUT_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Capture TitleScreen
	var title_packed: PackedScene = load("res://scenes/TitleScreen.tscn") as PackedScene
	var title: Node = title_packed.instantiate()
	root.add_child(title)
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("title_screen.png"))
	title.queue_free()
	await _wait_frames(2)

	# 2. Capture Main Overworld (Day)
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var app_state: Node = root.get_node_or_null("AppState")
	if app_state != null:
		app_state.set("active_session", session)

	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	root.add_child(main_scene)
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("overworld_day.png"))

	# 3. Demonstrate XP/Potential formula log, encumbrance status, and Character Sheet modal
	session.gain_skill_xp("mining", 50.0, "Iron Vein")
	session.gain_skill_xp("woodcutting", 30.0, "Oak Timber")
	session.modify_skill_potential("cooking", 35.0, "Hearty Meal")
	session.set_carry_weight(17.5)
	main_scene.call("refresh_ui")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("hud_progression_log.png"))

	# 4. Open Character Sheet modal (K)
	main_scene.call("toggle_character_sheet")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("character_sheet.png"))
	main_scene.call("toggle_character_sheet")
	await _wait_frames(2)

	# 4b. Equip gear, gather Fresh Milk, and capture Inventory/Equipment modal (I)
	var fine_sword: Dictionary = session.create_item("sword", "iron", "fine")
	var steel_cuirass: Dictionary = session.create_item("armor", "steel", "superior")
	var silver_ring: Dictionary = session.create_item("ring", "silver", "masterwork")
	session.add_item_to_inventory(fine_sword)
	session.add_item_to_inventory(steel_cuirass)
	session.add_item_to_inventory(silver_ring)
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 4))
	session.add_item_to_inventory(session.create_item("ore", "copper", "normal", 3))
	session.equip_item(String(fine_sword["uid"]))
	session.equip_item(String(steel_cuirass["uid"]))
	session.equip_item(String(silver_ring["uid"]))
	main_scene.call("execute_interact")  # Milk Homestead Goat
	main_scene.call("toggle_inventory")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("inventory_equipment.png"))
	main_scene.call("toggle_inventory")
	await _wait_frames(2)

	# 4c. Capture Crafting & Cooking modal (C)
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "anvil")
	session.set_station_at(Vector2i(ppos.x - 1, ppos.y), "cooking_station")
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 3))
	session.add_item_to_inventory(session.create_ingredient("meat", 2))
	session.add_item_to_inventory(session.create_ingredient("carrot", 2))
	session.add_item_to_inventory(session.create_ingredient("mushroom", 2))
	main_scene.call("toggle_crafting")
	var craft_modal: Control = main_scene.get_node("%CraftingModal") as Control
	craft_modal.call("select_recipe_by_id", "anvil_sword")
	craft_modal.call("select_material", "iron")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("crafting_modal.png"))
	craft_modal.call("set_active_tab", "cook")
	craft_modal.call("add_cooking_ingredient", "meat")
	craft_modal.call("add_cooking_ingredient", "carrot")
	craft_modal.call("add_cooking_ingredient", "mushroom")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("cooking_modal.png"))
	main_scene.call("toggle_crafting")
	await _wait_frames(2)

	# 5. Advance into Night (Turn 175) and move a couple steps to show action log + night tint
	session.set_carry_weight(0.0)
	main_scene.call("execute_move", Vector2i(1, 0))
	main_scene.call("execute_move", Vector2i(0, 1))
	for _i: int in range(173):
		main_scene.call("execute_wait")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("overworld_night.png"))

	main_scene.queue_free()
	await _wait_frames(2)
	print("Screenshots captured to: %s" % out_dir)
	quit(0)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _save_viewport(abs_path: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		var err: int = img.save_png(abs_path)
		if err != OK:
			printerr("Failed to save screenshot: %s (err=%d)" % [abs_path, err])
