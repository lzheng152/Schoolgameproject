extends Control

## Title Screen: New Game (with optional world seed), Continue (placeholder), Controls overlay, Quit.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const SAVE_FILE_PATH: String = "user://save_slot_1.json"

@onready var _seed_input: LineEdit = %SeedInput
@onready var _new_game_btn: Button = %NewGameButton
@onready var _continue_btn: Button = %ContinueButton
@onready var _controls_btn: Button = %ControlsButton
@onready var _quit_btn: Button = %QuitButton
@onready var _controls_overlay: Control = %ControlsOverlay
@onready var _close_controls_btn: Button = %CloseControlsButton


func _ready() -> void:
	_controls_overlay.visible = false
	_continue_btn.disabled = not FileAccess.file_exists(SAVE_FILE_PATH)
	if _continue_btn.disabled:
		_continue_btn.tooltip_text = "No save file found yet."

	_new_game_btn.pressed.connect(_on_new_game_pressed)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_controls_btn.pressed.connect(_on_controls_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_close_controls_btn.pressed.connect(_on_close_controls_pressed)

	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null and not String(app_state.get("pending_seed_text")).is_empty():
		_seed_input.text = String(app_state.get("pending_seed_text"))


func prepare_new_game_session() -> Object:
	var seed_val: int = GameSessionScript.parse_seed_text(_seed_input.text)
	var session: Object = GameSessionScript.new()
	session.start_new_game(seed_val)
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("active_session", session)
		app_state.set("pending_seed_text", _seed_input.text)
	return session


func _on_new_game_pressed() -> void:
	_play_click()
	prepare_new_game_session()
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)


func _on_continue_pressed() -> void:
	_play_click()
	# Save/Load full implementation arrives in Ticket #10.


func _on_controls_pressed() -> void:
	_play_click()
	_controls_overlay.visible = not _controls_overlay.visible


func _on_close_controls_pressed() -> void:
	_play_click()
	_controls_overlay.visible = false


func _on_quit_pressed() -> void:
	_play_click()
	get_tree().quit()


func _play_click() -> void:
	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		audio_mgr.call("play_sfx", "ui_click")
