extends SceneTree

## Visual verification screenshot harness for Ticket #7 (Base Building, Chests & Bed).
## Run without --headless:
##   $env:SCREENSHOT_OUT_DIR = "<dir>"; Godot_v4.7.2-stable_win64_console.exe --path . --script res://tests/capture_base_building_screenshots.gd

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var out_dir: String = OS.get_environment("SCREENSHOT_OUT_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 40))
	session.add_item_to_inventory(session.create_item("ore", "stone", "normal", 25))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 6))
	session.add_item_to_inventory(session.create_item("ore", "iron", "normal", 10))

	var app_state: Node = root.get_node_or_null("AppState")
	if app_state != null:
		app_state.set("active_session", session)

	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	root.add_child(main_scene)
	await _wait_frames(4)

	# 1. Capture Build Menu modal (B)
	main_scene.call("toggle_build_menu")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("build_menu.png"))
	main_scene.call("toggle_build_menu")
	await _wait_frames(2)

	# 2. Construct a homestead cabin with floor, walls, door, chest, bed, and crafting stations
	var ppos: Vector2i = session.get_player_pos()
	for dy: int in range(-1, 3):
		for dx: int in range(-1, 3):
			session.place_structure("wood_floor", ppos + Vector2i(dx, dy))
	session.place_structure("wood_wall", ppos + Vector2i(-1, -1))
	session.place_structure("wood_wall", ppos + Vector2i(0, -1))
	session.place_structure("wood_wall", ppos + Vector2i(2, -1))
	session.place_structure("door", ppos + Vector2i(1, -1))
	session.place_structure("storage_chest", ppos + Vector2i(1, 0))
	session.place_structure("bed", ppos + Vector2i(-1, 1))
	session.place_structure("workbench", ppos + Vector2i(0, 2))
	session.place_structure("cooking_station", ppos + Vector2i(1, 2))
	session.place_structure("furnace", ppos + Vector2i(2, 2))
	session.place_structure("anvil", ppos + Vector2i(2, 1))
	main_scene.call("refresh_ui")
	main_scene.call("start_build_placement", "sawmill")
	main_scene.call("set_build_cursor", ppos + Vector2i(-1, 2))
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("built_base_preview.png"))
	main_scene.call("cancel_build_placement")
	await _wait_frames(2)

	# 3. Deposit some items and capture Storage Chest modal
	var chest_pos: Vector2i = ppos + Vector2i(1, 0)
	for it: Dictionary in session.get_inventory_items():
		if String(it.get("base_type_id", "")) == "ore":
			session.deposit_to_chest(chest_pos, String(it["uid"]), 6)
			break
	main_scene.call("open_chest_modal", chest_pos)
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("chest_modal.png"))

	main_scene.queue_free()
	await _wait_frames(2)
	print("Base building screenshots captured to: %s" % out_dir)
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
