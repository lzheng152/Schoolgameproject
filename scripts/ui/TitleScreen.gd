extends Control

## Title Screen: New Game (with optional world seed), Continue (JSON save slot), Controls overlay, Quit.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const CHARACTER_CREATION_SCENE_PATH: String = "res://scenes/CharacterCreation.tscn"

var _save_file_path: String = GameSessionScript.DEFAULT_SAVE_PATH

@onready var _seed_input: LineEdit = %SeedInput
@onready var _new_game_btn: Button = %NewGameButton
@onready var _continue_btn: Button = %ContinueButton
@onready var _controls_btn: Button = %ControlsButton
@onready var _quit_btn: Button = %QuitButton
@onready var _controls_overlay: Control = %ControlsOverlay
@onready var _close_controls_btn: Button = %CloseControlsButton


func _ready() -> void:
	_controls_overlay.visible = false
	refresh_continue_button()

	_new_game_btn.pressed.connect(_on_new_game_pressed)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_controls_btn.pressed.connect(_on_controls_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_close_controls_btn.pressed.connect(_on_close_controls_pressed)

	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null and not String(app_state.get("pending_seed_text")).is_empty():
		_seed_input.text = String(app_state.get("pending_seed_text"))


func set_save_file_path(path: String) -> void:
	_save_file_path = path if not path.is_empty() else GameSessionScript.DEFAULT_SAVE_PATH
	refresh_continue_button()


func get_save_file_path() -> String:
	return _save_file_path


func refresh_continue_button() -> void:
	if _continue_btn == null:
		return
	var exists: bool = GameSessionScript.has_save_file(_save_file_path)
	_continue_btn.disabled = not exists
	if not exists:
		_continue_btn.text = "Continue"
		_continue_btn.tooltip_text = "No save file found yet."
	else:
		var meta: Dictionary = GameSessionScript.peek_save_metadata(_save_file_path)
		if not meta.is_empty():
			var d: int = int(meta.get("day", 1))
			var t: int = int(meta.get("turn_in_day", 0))
			var tpd: int = int(meta.get("turns_per_day", 240))
			var map_name: String = String(meta.get("active_map_id", "overworld")).capitalize()
			_continue_btn.text = "Continue (Day %d, Turn %d/%d)" % [d, t, tpd]
			_continue_btn.tooltip_text = "Resume saved game in %s (Seed %d)." % [map_name, int(meta.get("world_seed", 0))]
		else:
			_continue_btn.text = "Continue"
			_continue_btn.tooltip_text = "Resume saved game."


func prepare_new_game_session() -> Object:
	var seed_val: int = GameSessionScript.parse_seed_text(_seed_input.text)
	var session: Object = GameSessionScript.new()
	session.start_new_game(seed_val)
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("active_session", session)
		app_state.set("pending_seed_text", _seed_input.text)
	return session


func prepare_continue_session() -> Dictionary:
	var load_res: Dictionary = GameSessionScript.load_session_from_file(_save_file_path)
	if not bool(load_res.get("ok", false)):
		refresh_continue_button()
		return load_res
	var session: Object = load_res["session"]
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("active_session", session)
		app_state.set("pending_seed_text", str(int(session.get_world_seed())))
	return load_res


func get_new_game_target_scene() -> String:
	return CHARACTER_CREATION_SCENE_PATH


func prepare_character_creation() -> String:
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("pending_seed_text", _seed_input.text)
	return CHARACTER_CREATION_SCENE_PATH


func _on_new_game_pressed() -> void:
	_play_sfx("ui_click")
	var next_scene: String = prepare_character_creation()
	get_tree().change_scene_to_file(next_scene)


func _on_continue_pressed() -> void:
	var res: Dictionary = prepare_continue_session()
	if not bool(res.get("ok", false)):
		_play_sfx("bump")
		return
	_play_sfx("save")
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)


func _on_controls_pressed() -> void:
	_play_sfx("ui_click")
	_controls_overlay.visible = not _controls_overlay.visible


func _on_close_controls_pressed() -> void:
	_play_sfx("ui_click")
	_controls_overlay.visible = false


func _on_quit_pressed() -> void:
	_play_sfx("ui_click")
	get_tree().quit()


func _play_sfx(sfx_name: String) -> void:
	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		audio_mgr.call("play_sfx", sfx_name)
