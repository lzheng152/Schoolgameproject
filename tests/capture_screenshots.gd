extends SceneTree

## Comprehensive visual verification screenshot harness for Echoes of the Wild (Variant E UI).
## Captures all key game screens, Variant E HUD Widgets, and Floating Windows for layout, scaling, and legibility audit.
## Run without --headless:
##   $env:SCREENSHOT_OUT_DIR = "./screenshots"; Godot_v4.7.2-stable_win64_console.exe --path . --script res://tests/capture_screenshots.gd

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CAPTURE_SAVE_PATH: String = "user://capture_v1_preview_save.json"
const CAPTURE_LAYOUT_PATH: String = "user://capture_ui_layout.json"


func _init() -> void:
	call_deferred("_capture")


func _find_walkable_adjacent(session: Object, pos: Vector2i) -> Vector2i:
	var reg: Object = session.get_registry()
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		var p: Vector2i = pos + d
		if session.is_in_bounds(p):
			var tid: String = String(session.get_tile(p).get("tile_id", ""))
			if reg.is_tile_walkable(tid) and session.get_entity_at(p).is_empty():
				return p
	return pos


func _capture() -> void:
	var out_dir: String = OS.get_environment("SCREENSHOT_OUT_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Capture TitleScreen (v1.0.0)
	var title_packed: PackedScene = load("res://scenes/TitleScreen.tscn") as PackedScene
	var title: Node = title_packed.instantiate()
	root.add_child(title)
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("01_title_screen.png"))
	title.queue_free()
	await _wait_frames(2)

	# 2. Boot Main Overworld (Day + Variant E Minimalist Edge HUD)
	if FileAccess.file_exists(CAPTURE_LAYOUT_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CAPTURE_LAYOUT_PATH))
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var app_state: Node = root.get_node_or_null("AppState")
	if app_state != null:
		app_state.set("active_session", session)

	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	root.add_child(main_scene)
	await _wait_frames(4)
	main_scene.call("set_save_file_path", CAPTURE_SAVE_PATH)
	main_scene.call("set_layout_file_path", CAPTURE_LAYOUT_PATH)

	session.gain_skill_xp("mining", 50.0, "Iron Vein")
	session.gain_skill_xp("woodcutting", 30.0, "Oak Timber")
	session.modify_skill_potential("cooking", 35.0, "Hearty Meal")
	main_scene.call("refresh_ui")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("02_overworld_day_hud.png"))

	# 3. Character Sheet Modal (K)
	main_scene.call("toggle_character_sheet")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("04_character_sheet.png"))
	main_scene.call("toggle_character_sheet")
	await _wait_frames(2)

	# 4. Inventory & Equipment Modal (I)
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
	_save_viewport(out_dir.path_join("05_inventory_equipment.png"))

	# 4b. Side-by-Side Floating Windows (Character Sheet + Inventory open together)
	main_scene.call("toggle_character_sheet")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("13_side_by_side_windows.png"))
	main_scene.call("toggle_character_sheet")
	main_scene.call("toggle_inventory")
	await _wait_frames(2)

	# 4c. Widget Manager Floating Window (Tab)
	main_scene.call("open_widget_manager")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("14_widget_manager.png"))
	main_scene.call("close_widget_manager")
	await _wait_frames(2)

	# 5. Build Menu Modal (B)
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 36))
	session.add_item_to_inventory(session.create_item("ore", "stone", "normal", 20))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 10))
	main_scene.call("toggle_build_menu")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("08_build_menu.png"))
	main_scene.call("toggle_build_menu")
	await _wait_frames(2)

	# 6. Built Base + Growing Farm + Placement Preview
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
	session.place_structure("anvil", ppos + Vector2i(2, 1))
	# Plant crops just outside the cabin
	session.plant_seed_by_crop("wheat", ppos + Vector2i(-2, 0))
	session.plant_seed_by_crop("carrot", ppos + Vector2i(-2, 1))
	session.plant_seed_by_crop("berry_bush", ppos + Vector2i(-2, 2))
	main_scene.call("refresh_ui")
	main_scene.call("start_build_placement", "furnace")
	main_scene.call("set_build_cursor", ppos + Vector2i(2, 2))
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("09_base_and_farm.png"))
	main_scene.call("cancel_build_placement")
	await _wait_frames(2)

	# 7. Storage Chest Modal
	var chest_pos: Vector2i = ppos + Vector2i(1, 0)
	for it: Dictionary in session.get_inventory_items():
		if String(it.get("base_type_id", "")) in ["ore", "log"]:
			session.deposit_to_chest(chest_pos, String(it["uid"]), int(it.get("count", 1)))
	main_scene.call("open_chest_modal", chest_pos)
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("10_storage_chest.png"))
	main_scene.call("_close_chest_modal")
	await _wait_frames(2)

	# 8. Crafting & Cooking Modals (C)
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 2))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 3))
	session.add_item_to_inventory(session.create_ingredient("meat", 2))
	session.add_item_to_inventory(session.create_ingredient("carrot", 2))
	session.add_item_to_inventory(session.create_ingredient("mushroom", 2))
	main_scene.call("toggle_crafting")
	var craft_modal: Control = main_scene.get_node("%CraftingModal") as Control
	craft_modal.call("select_recipe_by_id", "anvil_sword")
	craft_modal.call("select_material", "iron")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("06_crafting_modal.png"))
	craft_modal.call("set_active_tab", "cook")
	craft_modal.call("add_cooking_ingredient", "meat")
	craft_modal.call("add_cooking_ingredient", "carrot")
	craft_modal.call("add_cooking_ingredient", "mushroom")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("07_cooking_modal.png"))
	main_scene.call("toggle_crafting")
	await _wait_frames(2)

	# 9. Overworld Night Tint (Turn 175)
	for _i: int in range(175):
		main_scene.call("execute_wait")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("03_overworld_night.png"))

	# 10. Pause Menu (Esc) + Quick-Save Status
	main_scene.call("open_pause_menu")
	await _wait_frames(2)
	main_scene.call("execute_quick_save")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("12_pause_menu.png"))
	main_scene.call("close_pause_menu")
	await _wait_frames(2)

	# 11. Underground Dungeon Depth 1 + Solo Elin Combat + Hover Tooltip + Auto-Combat
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	main_scene.call("execute_interact")
	await _wait_frames(3)
	var dpos: Vector2i = session.get_player_pos()
	var adj: Vector2i = _find_walkable_adjacent(session, dpos)
	var enemy: Dictionary = session.spawn_enemy_for_test("goblin_raider", adj)
	main_scene.call("execute_toggle_auto_combat", String(enemy["uid"]))
	main_scene.call("execute_auto_combat_step")
	main_scene.call("hover_tile", adj)
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("11_dungeon_combat.png"))
	main_scene.call("execute_toggle_auto_combat", String(enemy["uid"]))

	# 12. Depth 2 (Deep Mines): deep enemies (Obsidian Stalker & Bone Archer), Stairs Down & Minimap depth header
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	main_scene.call("execute_interact")
	await _wait_frames(3)
	var d2_down: Vector2i = session.get_dungeon_stairs_down_pos()
	var d2_stand: Vector2i = _find_walkable_adjacent(session, d2_down)
	session.set_player_pos_for_test(d2_stand)
	var stalker_pos: Vector2i = _find_walkable_adjacent(session, d2_stand)
	if stalker_pos != d2_stand and stalker_pos != d2_down:
		session.spawn_enemy_for_test("obsidian_stalker", stalker_pos)
	var archer_pos: Vector2i = _find_walkable_adjacent(session, d2_down)
	if archer_pos != d2_down and archer_pos != d2_stand and archer_pos != stalker_pos:
		session.spawn_enemy_for_test("bone_archer", archer_pos)
	main_scene.call("refresh_ui")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("15_dungeon_depth2_deep_mines.png"))

	# 13. Depth 3 (Abyssal Sanctum): The Obsidian Warden, Boss Health Bar HUD & Ground Telegraph
	session.set_player_pos_for_test(d2_down)
	main_scene.call("execute_interact")
	await _wait_frames(3)
	var boss: Dictionary = session.get_active_boss()
	if not boss.is_empty():
		var bpos: Vector2i = boss.get("pos", Vector2i(10, 12)) as Vector2i
		var badj: Vector2i = _find_walkable_adjacent(session, bpos)
		session.set_player_pos_for_test(badj)
		main_scene.call("execute_wait")  # Primes Phase 1 Ground Slam Telegraph
		main_scene.call("refresh_ui")
		await _wait_frames(4)
		_save_viewport(out_dir.path_join("16_dungeon_depth3_boss_telegraph.png"))

		# 14. Boss Defeat -> Unobstructed Boss Reward Chest & Return Portal view
		var strong_axe: Dictionary = session.create_item("greataxe", "mithril", "masterwork", 1)
		session.add_item_to_inventory(strong_axe)
		session.equip_item(String(strong_axe["uid"]))
		var guard: int = 0
		while not session.get_active_boss().is_empty() and guard < 30:
			guard += 1
			var cur_boss: Dictionary = session.get_active_boss()
			var cur_bpos: Vector2i = cur_boss.get("pos", bpos) as Vector2i
			session.set_player_pos_for_test(_find_walkable_adjacent(session, cur_bpos))
			session.set_enemy_hp_for_test(String(cur_boss.get("uid", "")), 1)
			session.attack_enemy(String(cur_boss.get("uid", "")))
		var reward_pos: Vector2i = session.get_dungeon_boss_reward_chest_pos()
		session.set_player_pos_for_test(_find_walkable_adjacent(session, reward_pos))
		main_scene.call("refresh_ui")
		await _wait_frames(4)
		_save_viewport(out_dir.path_join("17_dungeon_boss_defeated_portal.png"))

		# 15. Open Boss Reward Chest -> Dungeon Clear Floating Window
		main_scene.call("execute_interact")
		main_scene.call("refresh_ui")
		await _wait_frames(4)
		_save_viewport(out_dir.path_join("18_dungeon_clear_window.png"))

		# 16. Character Sheet showing Cleared x1
		var clear_window: Control = main_scene.call("get_dungeon_clear_window") as Control
		if clear_window != null and clear_window.visible:
			var cont_btn: Button = clear_window.call("get_continue_button") as Button
			if cont_btn != null:
				cont_btn.emit_signal("pressed")
		await _wait_frames(2)
		main_scene.call("toggle_character_sheet")
		await _wait_frames(4)
		_save_viewport(out_dir.path_join("19_character_sheet_dungeon_clears.png"))
		main_scene.call("toggle_character_sheet")
		await _wait_frames(2)

	GameSessionScript.delete_save_file(CAPTURE_SAVE_PATH)
	if FileAccess.file_exists(CAPTURE_LAYOUT_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CAPTURE_LAYOUT_PATH))
	main_scene.queue_free()
	await _wait_frames(2)
	print("All 19 Variant E UI screenshots captured to: %s" % out_dir)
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
