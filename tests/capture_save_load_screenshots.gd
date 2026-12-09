extends SceneTree

## Visual verification screenshot harness for Ticket #9 (Save/Load & Pause Menu).
## Run without --headless:
##   $env:SCREENSHOT_OUT_DIR = "<dir>"; Godot_v4.7.2-stable_win64_console.exe --path . --script res://tests/capture_save_load_screenshots.gd

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CAPTURE_SAVE_PATH: String = "user://capture_t9_preview_save.json"


func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var out_dir: String = OS.get_environment("SCREENSHOT_OUT_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var session: Object = GameSessionScript.new()
	session.start_new_game(42424)
	session.move_player(Vector2i(1, 0))
	session.wait_turn()
	session.wait_turn()

	var app_state: Node = root.get_node_or_null("AppState")
	if app_state != null:
		app_state.set("active_session", session)

	# 1. Capture Main scene with Pause Menu open after Quick-Save
	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	root.add_child(main_scene)
	await _wait_frames(4)
	main_scene.call("set_save_file_path", CAPTURE_SAVE_PATH)
	main_scene.call("open_pause_menu")
	await _wait_frames(2)
	main_scene.call("execute_quick_save")
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("pause_menu.png"))
	main_scene.queue_free()
	await _wait_frames(3)

	# 2. Capture Title Screen with Continue button enabled & metadata shown
	var title_packed: PackedScene = load("res://scenes/TitleScreen.tscn") as PackedScene
	var title_scene: Node = title_packed.instantiate()
	root.add_child(title_scene)
	await _wait_frames(3)
	title_scene.call("set_save_file_path", CAPTURE_SAVE_PATH)
	await _wait_frames(4)
	_save_viewport(out_dir.path_join("title_screen_continue.png"))
	title_scene.queue_free()
	await _wait_frames(2)

	GameSessionScript.delete_save_file(CAPTURE_SAVE_PATH)
	print("Captured Ticket #9 verification screenshots to: %s" % out_dir)
	quit(0)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _save_viewport(path: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(path)
