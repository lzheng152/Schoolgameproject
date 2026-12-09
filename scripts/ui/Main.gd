extends Node2D

## Main Overworld scene controller: binds GameSession to WorldRenderer, Camera2D, NightModulate, and HUD.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const TITLE_SCENE_PATH: String = "res://scenes/TitleScreen.tscn"

const DAY_MODULATE: Color = Color(1.0, 1.0, 1.0, 1.0)
const NIGHT_MODULATE: Color = Color(0.38, 0.44, 0.68, 1.0)
const DUNGEON_MODULATE: Color = Color(0.82, 0.84, 0.94, 1.0)

var _session: Object = null
var _auto_combat_button: Button = null
var _auto_style_button: Button = null
var _hover_tooltip_panel: PanelContainer = null
var _hover_tooltip_label: Label = null
var _auto_combat_timer: Timer = null
var _hovered_tile: Vector2i = Vector2i(-1, -1)
var _build_placement_active: bool = false
var _build_structure_id: String = ""
var _build_cursor_pos: Vector2i = Vector2i.ZERO
var _save_file_path: String = GameSessionScript.DEFAULT_SAVE_PATH
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_timer: Timer = null

@onready var _world_renderer: Node2D = %WorldRenderer
@onready var _camera: Camera2D = %PlayerCamera
@onready var _night_modulate: CanvasModulate = %NightModulate

@onready var _hp_bar: ProgressBar = %HpBar
@onready var _hp_label: Label = %HpLabel
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _stamina_label: Label = %StaminaLabel
@onready var _hunger_bar: ProgressBar = %HungerBar
@onready var _hunger_label: Label = %HungerLabel
@onready var _weight_label: Label = %WeightLabel

@onready var _day_turn_label: Label = %DayTurnLabel
@onready var _biome_label: Label = %BiomeLabel
@onready var _coords_label: Label = %CoordsLabel
@onready var _hints_label: Label = %HintsLabel
@onready var _action_log_text: RichTextLabel = %ActionLogText
@onready var _inventory_button: Button = %InventoryButton
@onready var _crafting_button: Button = %CraftingButton
@onready var _character_button: Button = %CharacterButton
@onready var _build_button: Button = %BuildButton
@onready var _interact_button: Button = %InteractButton
@onready var _sleep_button: Button = %SleepButton
@onready var _character_sheet_modal: Control = %CharacterSheetModal
@onready var _inventory_modal: Control = %InventoryModal
@onready var _crafting_modal: Control = %CraftingModal
@onready var _build_modal: Control = %BuildModal
@onready var _chest_modal: Control = %ChestModal
@onready var _pause_menu_modal: Control = %PauseMenuModal
@onready var _build_banner: PanelContainer = %BuildBanner
@onready var _build_banner_label: Label = %BuildBannerLabel


func _ready() -> void:
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null and app_state.get("active_session") != null:
		_session = app_state.get("active_session")
	else:
		_session = GameSessionScript.new()
		_session.start_new_game(12345)
		if app_state != null:
			app_state.set("active_session", _session)

	_world_renderer.call("bind_session", _session)
	_inventory_button.pressed.connect(toggle_inventory)
	_crafting_button.pressed.connect(toggle_crafting)
	_character_button.pressed.connect(toggle_character_sheet)
	_build_button.pressed.connect(toggle_build_menu)
	_interact_button.pressed.connect(func() -> void: execute_interact())
	_sleep_button.pressed.connect(func() -> void: execute_sleep())
	_character_sheet_modal.connect("close_requested", _close_character_sheet)
	_inventory_modal.connect("close_requested", _close_inventory)
	_inventory_modal.connect("session_changed", _on_inventory_session_changed)
	_crafting_modal.connect("close_requested", _close_crafting)
	_crafting_modal.connect("session_changed", _on_crafting_session_changed)
	_build_modal.connect("close_requested", _close_build_menu)
	_build_modal.connect("placement_mode_requested", start_build_placement)
	_chest_modal.connect("close_requested", _close_chest_modal)
	_chest_modal.connect("session_changed", _on_inventory_session_changed)
	_pause_menu_modal.connect("resume_requested", close_pause_menu)
	_pause_menu_modal.connect("save_requested", func() -> void: execute_quick_save())
	_pause_menu_modal.connect("load_requested", func() -> void: execute_quick_load())
	_pause_menu_modal.connect("return_to_title_requested", return_to_title_screen)
	_setup_combat_hud_controls()
	_hints_label.text = "WASD: Move/Attack | E: Interact | F/G: Auto | I/C/B/K: Menus | R: Sleep | F5/F9: Save/Load | Esc: Pause"
	_sync_all_views()


func _setup_combat_hud_controls() -> void:
	var hud_layer: CanvasLayer = get_node_or_null("HUD") as CanvasLayer
	if hud_layer != null:
		var combat_panel: PanelContainer = PanelContainer.new()
		combat_panel.name = "AutoCombatPanel"
		combat_panel.offset_left = 14.0
		combat_panel.offset_top = 188.0
		combat_panel.offset_right = 294.0
		combat_panel.offset_bottom = 228.0
		var c_margin: MarginContainer = MarginContainer.new()
		c_margin.add_theme_constant_override("margin_left", 8)
		c_margin.add_theme_constant_override("margin_right", 8)
		c_margin.add_theme_constant_override("margin_top", 5)
		c_margin.add_theme_constant_override("margin_bottom", 5)
		var c_hbox: HBoxContainer = HBoxContainer.new()
		c_hbox.add_theme_constant_override("separation", 6)

		_auto_combat_button = Button.new()
		_auto_combat_button.name = "AutoCombatButton"
		_auto_combat_button.text = "[F] Auto: OFF"
		_auto_combat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_auto_combat_button.add_theme_font_size_override("font_size", 12)
		_auto_combat_button.pressed.connect(func() -> void: execute_toggle_auto_combat())
		c_hbox.add_child(_auto_combat_button)

		_auto_style_button = Button.new()
		_auto_style_button.name = "AutoStyleButton"
		_auto_style_button.text = "[G] Balanced"
		_auto_style_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_auto_style_button.add_theme_font_size_override("font_size", 12)
		_auto_style_button.pressed.connect(func() -> void: execute_cycle_auto_style())
		c_hbox.add_child(_auto_style_button)

		c_margin.add_child(c_hbox)
		combat_panel.add_child(c_margin)
		hud_layer.add_child(combat_panel)
		if _character_sheet_modal != null and _character_sheet_modal.get_parent() == hud_layer:
			hud_layer.move_child(combat_panel, _character_sheet_modal.get_index())

		_hover_tooltip_panel = PanelContainer.new()
		_hover_tooltip_panel.name = "HoverTooltipPanel"
		_hover_tooltip_panel.visible = false
		_hover_tooltip_panel.anchor_left = 0.5
		_hover_tooltip_panel.anchor_right = 0.5
		_hover_tooltip_panel.offset_left = -240.0
		_hover_tooltip_panel.offset_top = 14.0
		_hover_tooltip_panel.offset_right = 240.0
		_hover_tooltip_panel.offset_bottom = 44.0
		var margin: MarginContainer = MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 10)
		margin.add_theme_constant_override("margin_right", 10)
		margin.add_theme_constant_override("margin_top", 4)
		margin.add_theme_constant_override("margin_bottom", 4)
		_hover_tooltip_label = Label.new()
		_hover_tooltip_label.name = "HoverTooltipLabel"
		_hover_tooltip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hover_tooltip_label.add_theme_font_size_override("font_size", 12)
		margin.add_child(_hover_tooltip_label)
		_hover_tooltip_panel.add_child(margin)
		hud_layer.add_child(_hover_tooltip_panel)
		if _character_sheet_modal != null and _character_sheet_modal.get_parent() == hud_layer:
			hud_layer.move_child(_hover_tooltip_panel, _character_sheet_modal.get_index())

		_toast_panel = PanelContainer.new()
		_toast_panel.name = "SaveToastPanel"
		_toast_panel.visible = false
		_toast_panel.anchor_left = 0.5
		_toast_panel.anchor_right = 0.5
		_toast_panel.offset_left = -220.0
		_toast_panel.offset_top = 56.0
		_toast_panel.offset_right = 220.0
		_toast_panel.offset_bottom = 90.0
		var t_style: StyleBoxFlat = StyleBoxFlat.new()
		t_style.bg_color = Color(0.08, 0.16, 0.12, 0.94)
		t_style.border_color = Color(0.45, 0.82, 0.58, 0.95)
		t_style.set_border_width_all(2)
		t_style.set_corner_radius_all(5)
		_toast_panel.add_theme_stylebox_override("panel", t_style)
		var t_margin: MarginContainer = MarginContainer.new()
		t_margin.add_theme_constant_override("margin_left", 12)
		t_margin.add_theme_constant_override("margin_right", 12)
		t_margin.add_theme_constant_override("margin_top", 5)
		t_margin.add_theme_constant_override("margin_bottom", 5)
		_toast_label = Label.new()
		_toast_label.name = "SaveToastLabel"
		_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast_label.add_theme_font_size_override("font_size", 13)
		_toast_label.add_theme_color_override("font_color", Color(0.84, 0.98, 0.86, 1.0))
		t_margin.add_child(_toast_label)
		_toast_panel.add_child(t_margin)
		hud_layer.add_child(_toast_panel)

	_toast_timer = Timer.new()
	_toast_timer.wait_time = 2.4
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(func() -> void:
		if _toast_panel != null:
			_toast_panel.visible = false
	)
	add_child(_toast_timer)

	_auto_combat_timer = Timer.new()
	_auto_combat_timer.wait_time = 0.25
	_auto_combat_timer.one_shot = false
	_auto_combat_timer.timeout.connect(_on_auto_combat_tick)
	add_child(_auto_combat_timer)


func get_session() -> Object:
	return _session


func refresh_ui() -> void:
	_sync_all_views()


func _close_all_modals() -> void:
	_character_sheet_modal.visible = false
	_inventory_modal.visible = false
	_crafting_modal.visible = false
	_build_modal.visible = false
	_chest_modal.visible = false
	if _pause_menu_modal != null:
		_pause_menu_modal.visible = false


func set_save_file_path(path: String) -> void:
	_save_file_path = path if not path.is_empty() else GameSessionScript.DEFAULT_SAVE_PATH


func get_save_file_path() -> String:
	return _save_file_path


func open_pause_menu(status_text: String = "") -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	_close_all_modals()
	if _auto_combat_timer != null:
		_auto_combat_timer.stop()
	_pause_menu_modal.visible = true
	_pause_menu_modal.call("refresh_state", GameSessionScript.has_save_file(_save_file_path), status_text)


func close_pause_menu() -> void:
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		_play_sfx("ui_click")
		_pause_menu_modal.call("close_controls")
		_pause_menu_modal.visible = false
		if _auto_combat_timer != null and _session != null and bool(_session.get_auto_combat_state().get("enabled", false)):
			_auto_combat_timer.start()


func toggle_pause_menu() -> void:
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		close_pause_menu()
	else:
		open_pause_menu()


func return_to_title_screen() -> void:
	_play_sfx("ui_click")
	if _auto_combat_timer != null:
		_auto_combat_timer.stop()
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func execute_quick_save() -> Dictionary:
	if _session == null:
		return {"ok": false, "reason": "no_session"}
	var res: Dictionary = _session.save_to_file(_save_file_path)
	_play_sfx(String(res.get("sfx", "save")))
	var ok: bool = bool(res.get("ok", false))
	var msg: String = "Game Saved! (Day %d, Turn %d/%d)" % [
		int(res.get("day", 1)),
		int(res.get("turn_in_day", 0)),
		GameSessionScript.TURNS_PER_DAY,
	] if ok else "Save Failed: %s" % String(res.get("reason", "error"))
	_show_toast(msg, not ok)
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		_pause_menu_modal.call("refresh_state", GameSessionScript.has_save_file(_save_file_path), msg)
	_sync_all_views()
	return res


func execute_quick_load() -> Dictionary:
	if _session == null:
		return {"ok": false, "reason": "no_session"}
	var res: Dictionary = _session.load_from_file(_save_file_path)
	_play_sfx(String(res.get("sfx", "save")))
	var ok: bool = bool(res.get("ok", false))
	if not ok:
		var err_msg: String = "No save file found." if String(res.get("reason", "")) == "file_not_found" else "Load Failed: %s" % String(res.get("reason", "error"))
		_show_toast(err_msg, true)
		if _pause_menu_modal != null and _pause_menu_modal.visible:
			_pause_menu_modal.call("set_status_message", err_msg, true)
		return res

	cancel_build_placement()
	_close_all_modals()
	if _auto_combat_timer != null:
		if bool(_session.get_auto_combat_state().get("enabled", false)):
			_auto_combat_timer.start()
		else:
			_auto_combat_timer.stop()
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("active_session", _session)
	_world_renderer.call("bind_session", _session)
	var msg: String = "Game Loaded! (Day %d, Turn %d/%d)" % [
		int(res.get("day", 1)),
		int(res.get("turn_in_day", 0)),
		GameSessionScript.TURNS_PER_DAY,
	]
	_show_toast(msg, false)
	_sync_all_views()
	return res


func _show_toast(msg: String, is_error: bool = false) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.65, 0.58, 1.0) if is_error else Color(0.84, 0.98, 0.86, 1.0)
	)
	_toast_panel.visible = true
	if _toast_timer != null:
		_toast_timer.start()


func toggle_character_sheet() -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _character_sheet_modal.visible
	_close_all_modals()
	_character_sheet_modal.visible = next_vis
	if _character_sheet_modal.visible:
		_character_sheet_modal.call("refresh_from_session", _session)


func _close_character_sheet() -> void:
	if _character_sheet_modal.visible:
		_play_sfx("ui_click")
		_character_sheet_modal.visible = false


func toggle_inventory() -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _inventory_modal.visible
	_close_all_modals()
	_inventory_modal.visible = next_vis
	if _inventory_modal.visible:
		_inventory_modal.call("refresh_from_session", _session)


func _close_inventory() -> void:
	if _inventory_modal.visible:
		_play_sfx("ui_click")
		_inventory_modal.visible = false


func toggle_build_menu() -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _build_modal.visible
	_close_all_modals()
	_build_modal.visible = next_vis
	if _build_modal.visible:
		_build_modal.call("refresh_from_session", _session)


func _close_build_menu() -> void:
	if _build_modal.visible:
		_play_sfx("ui_click")
		_build_modal.visible = false


func open_chest_modal(chest_pos: Vector2i) -> void:
	cancel_build_placement()
	_close_all_modals()
	_chest_modal.call("open_chest", _session, chest_pos)
	_chest_modal.visible = true


func _close_chest_modal() -> void:
	if _chest_modal.visible:
		_play_sfx("ui_click")
		_chest_modal.visible = false


func start_build_placement(structure_id: String) -> void:
	if _session == null or structure_id.is_empty():
		return
	_close_all_modals()
	_build_placement_active = true
	_build_structure_id = structure_id
	_build_cursor_pos = _session.get_player_pos() + Vector2i(1, 0)
	_play_sfx("ui_click")
	_sync_build_preview()


func cancel_build_placement() -> void:
	if not _build_placement_active:
		return
	_build_placement_active = false
	_build_structure_id = ""
	_build_banner.visible = false
	_world_renderer.call("set_build_preview", false)


func is_build_placement_active() -> bool:
	return _build_placement_active


func get_build_cursor_pos() -> Vector2i:
	return _build_cursor_pos


func set_build_cursor(pos: Vector2i) -> void:
	if not _build_placement_active or _session == null:
		return
	var map_sz: Vector2i = _session.get_map_size()
	_build_cursor_pos = Vector2i(clampi(pos.x, 0, map_sz.x - 1), clampi(pos.y, 0, map_sz.y - 1))
	_sync_build_preview()


func move_build_cursor(delta: Vector2i) -> void:
	set_build_cursor(_build_cursor_pos + delta)


func confirm_build_placement() -> Dictionary:
	if not _build_placement_active or _session == null:
		return {"ok": false, "reason": "not_in_build_mode"}
	var result: Dictionary = _session.place_structure(_build_structure_id, _build_cursor_pos)
	_play_sfx(String(result.get("sfx", "")))
	_sync_all_views()
	_sync_build_preview()
	return result


func _sync_build_preview() -> void:
	if not _build_placement_active or _session == null:
		_build_banner.visible = false
		_world_renderer.call("set_build_preview", false)
		return
	var check: Dictionary = _session.can_place_structure(_build_structure_id, _build_cursor_pos)
	var is_valid: bool = bool(check.get("ok", false))
	var def: Dictionary = _session.get_registry().get_structure_def(_build_structure_id)
	var sname: String = String(def.get("display_name", _build_structure_id))
	var status_txt: String = "VALID" if is_valid else String(check.get("reason", "invalid")).replace("_", " ").to_upper()
	_build_banner_label.text = "Build %s (%d,%d) [%s] — WASD/Mouse: Aim | Enter/Click: Place | Esc: Cancel" % [
		sname,
		_build_cursor_pos.x,
		_build_cursor_pos.y,
		status_txt,
	]
	_build_banner.visible = true
	_world_renderer.call("set_build_preview", true, _build_structure_id, _build_cursor_pos, is_valid)


func _on_inventory_session_changed(sfx_name: String) -> void:
	_play_sfx(sfx_name)
	_sync_all_views()


func toggle_crafting() -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _crafting_modal.visible
	_close_all_modals()
	_crafting_modal.visible = next_vis
	if _crafting_modal.visible:
		_crafting_modal.call("refresh_from_session", _session)


func _close_crafting() -> void:
	if _crafting_modal.visible:
		_play_sfx("ui_click")
		_crafting_modal.visible = false


func _on_crafting_session_changed(sfx_name: String) -> void:
	_play_sfx(sfx_name)
	_sync_all_views()


func _unhandled_input(event: InputEvent) -> void:
	if _session == null:
		return
	if event.is_action_pressed("quick_save") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_F5 or (event as InputEventKey).physical_keycode == KEY_F5)):
		execute_quick_save()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("quick_load") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_F9 or (event as InputEventKey).physical_keycode == KEY_F9)):
		execute_quick_load()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if _pause_menu_modal != null and _pause_menu_modal.visible:
			if bool(_pause_menu_modal.call("is_controls_open")):
				_play_sfx("ui_click")
				_pause_menu_modal.call("close_controls")
			else:
				close_pause_menu()
		elif _build_placement_active:
			_play_sfx("ui_click")
			cancel_build_placement()
		elif _chest_modal.visible:
			_close_chest_modal()
		elif _build_modal.visible:
			_close_build_menu()
		elif _crafting_modal.visible:
			_close_crafting()
		elif _inventory_modal.visible:
			_close_inventory()
		elif _character_sheet_modal.visible:
			_close_character_sheet()
		else:
			open_pause_menu()
		get_viewport().set_input_as_handled()
		return
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		if bool(_pause_menu_modal.call("handle_modal_key_event", event)):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_build_menu"):
		toggle_build_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_inventory"):
		toggle_inventory()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_crafting"):
		toggle_crafting()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_character_sheet"):
		toggle_character_sheet()
		get_viewport().set_input_as_handled()
		return
	if _chest_modal.visible:
		if bool(_chest_modal.call("handle_modal_key_event", event)):
			get_viewport().set_input_as_handled()
		return
	if _build_modal.visible:
		if bool(_build_modal.call("handle_modal_key_event", event)):
			get_viewport().set_input_as_handled()
		return
	if _crafting_modal.visible:
		if bool(_crafting_modal.call("handle_modal_key_event", event)):
			get_viewport().set_input_as_handled()
		return
	if _inventory_modal.visible:
		if bool(_inventory_modal.call("handle_modal_key_event", event)):
			get_viewport().set_input_as_handled()
		return
	if _character_sheet_modal.visible:
		return
	if _build_placement_active:
		if event is InputEventMouseMotion:
			var world_pos: Vector2 = _world_renderer.get_global_mouse_position()
			set_build_cursor(_world_renderer.call("world_to_tile", world_pos))
			return
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var world_pos: Vector2 = _world_renderer.get_global_mouse_position()
				set_build_cursor(_world_renderer.call("world_to_tile", world_pos))
				confirm_build_placement()
				get_viewport().set_input_as_handled()
				return
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_play_sfx("ui_click")
				cancel_build_placement()
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("move_up"):
			move_build_cursor(Vector2i(0, -1))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_down"):
			move_build_cursor(Vector2i(0, 1))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_left"):
			move_build_cursor(Vector2i(-1, 0))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_right"):
			move_build_cursor(Vector2i(1, 0))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("wait_turn"):
			confirm_build_placement()
			get_viewport().set_input_as_handled()
			return
		return
	if event is InputEventMouseMotion:
		var world_pos: Vector2 = get_global_mouse_position()
		var tile_pos: Vector2i = _world_renderer.call("world_to_tile", world_pos)
		hover_tile(tile_pos)
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			var world_pos: Vector2 = get_global_mouse_position()
			var tile_pos: Vector2i = _world_renderer.call("world_to_tile", world_pos)
			var ent: Dictionary = _session.get_entity_at(tile_pos)
			if not ent.is_empty() and String(ent.get("kind", "")) == "enemy":
				execute_toggle_auto_combat(String(ent.get("uid", "")))
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_F or key_ev.physical_keycode == KEY_F:
				execute_toggle_auto_combat()
				get_viewport().set_input_as_handled()
				return
			if key_ev.keycode == KEY_G or key_ev.physical_keycode == KEY_G:
				execute_cycle_auto_style()
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("move_up"):
		execute_move(Vector2i(0, -1))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		execute_move(Vector2i(0, 1))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_left"):
		execute_move(Vector2i(-1, 0))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right"):
		execute_move(Vector2i(1, 0))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact_world"):
		execute_interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("wait_turn"):
		execute_wait()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sleep_camp"):
		execute_sleep()
		get_viewport().set_input_as_handled()


func execute_move(dir: Vector2i) -> Dictionary:
	var result: Dictionary = _session.move_player(dir)
	_play_sfx(String(result.get("sfx", "")))
	if String(result.get("action", "")) == "open_chest":
		open_chest_modal(result["pos"] as Vector2i)
	_sync_all_views()
	return result


func execute_interact() -> Dictionary:
	var result: Dictionary = _session.interact()
	_play_sfx(String(result.get("sfx", "")))
	if String(result.get("action", "")) == "open_chest":
		open_chest_modal(result["pos"] as Vector2i)
	_sync_all_views()
	return result


func execute_wait() -> Dictionary:
	var result: Dictionary = _session.wait_turn()
	_play_sfx(String(result.get("sfx", "")))
	_sync_all_views()
	return result


func execute_sleep() -> Dictionary:
	var result: Dictionary = _session.sleep_at_camp()
	_play_sfx(String(result.get("sfx", "")))
	_sync_all_views()
	return result


func hover_tile(tile_pos: Vector2i) -> String:
	_hovered_tile = tile_pos
	_world_renderer.call("set_hovered_tile", tile_pos)
	var tip: String = String(_session.get_tile_hover_tooltip(tile_pos))
	if _hover_tooltip_panel != null and _hover_tooltip_label != null:
		if tip.is_empty():
			_hover_tooltip_panel.visible = false
		else:
			_hover_tooltip_label.text = tip
			_hover_tooltip_panel.visible = true
	return tip


func execute_toggle_auto_combat(target_uid: String = "") -> Dictionary:
	var state: Dictionary = _session.toggle_auto_combat(target_uid)
	_play_sfx("ui_click")
	if _auto_combat_timer != null:
		if bool(state.get("enabled", false)):
			_auto_combat_timer.start()
		else:
			_auto_combat_timer.stop()
	_sync_all_views()
	return state


func execute_cycle_auto_style() -> String:
	var style: String = String(_session.cycle_auto_combat_style())
	_play_sfx("ui_click")
	_sync_all_views()
	return style


func execute_auto_combat_step() -> Dictionary:
	var result: Dictionary = _session.step_auto_combat()
	_play_sfx(String(result.get("sfx", "")))
	if _auto_combat_timer != null and not bool(_session.get_auto_combat_state().get("enabled", false)):
		_auto_combat_timer.stop()
	_sync_all_views()
	return result


func _on_auto_combat_tick() -> void:
	if _session == null or not bool(_session.get_auto_combat_state().get("enabled", false)):
		if _auto_combat_timer != null:
			_auto_combat_timer.stop()
		return
	execute_auto_combat_step()


func _sync_all_views() -> void:
	var popups: Array[Dictionary] = _session.pop_floating_popups()
	if not popups.is_empty():
		_world_renderer.call("add_popups", popups)
	_world_renderer.call("refresh")
	_camera.position = _world_renderer.call("get_player_world_position")
	_update_night_tint()
	_update_hud()
	if _hovered_tile.x >= 0:
		hover_tile(_hovered_tile)
	if _character_sheet_modal != null and _character_sheet_modal.visible:
		_character_sheet_modal.call("refresh_from_session", _session)
	if _inventory_modal != null and _inventory_modal.visible:
		_inventory_modal.call("refresh_from_session", _session)
	if _crafting_modal != null and _crafting_modal.visible:
		_crafting_modal.call("refresh_from_session", _session)
	if _build_modal != null and _build_modal.visible:
		_build_modal.call("refresh_from_session", _session)
	if _chest_modal != null and _chest_modal.visible:
		_chest_modal.call("refresh_from_session", _session)


func _update_night_tint() -> void:
	if bool(_session.is_in_dungeon()):
		_night_modulate.color = DUNGEON_MODULATE
		return
	var time_state: Dictionary = _session.get_time_state()
	var strength: float = float(time_state.get("night_tint_strength", 0.0))
	_night_modulate.color = DAY_MODULATE.lerp(NIGHT_MODULATE, clampf(strength, 0.0, 1.0))


func _update_hud() -> void:
	var vitals: Dictionary = _session.get_vitals()
	var hp: int = int(vitals.get("hp", 100))
	var max_hp: int = int(vitals.get("max_hp", 100))
	var sta: int = int(vitals.get("stamina", 100))
	var max_sta: int = int(vitals.get("max_stamina", 100))
	var hun: int = int(vitals.get("hunger", 100))
	var max_hun: int = int(vitals.get("max_hunger", 100))
	var wt: float = float(vitals.get("carry_weight", 0.0))
	var max_wt: float = float(vitals.get("max_carry_weight", 35.0))

	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = "HP: %d / %d" % [hp, max_hp]

	_stamina_bar.max_value = max_sta
	_stamina_bar.value = sta
	_stamina_label.text = "Stamina: %d / %d" % [sta, max_sta]

	_hunger_bar.max_value = max_hun
	_hunger_bar.value = hun
	_hunger_label.text = "Hunger: %d / %d" % [hun, max_hun]

	var enc: Dictionary = _session.get_encumbrance_state()
	var tier: String = String(enc.get("tier", "normal"))
	if tier == "overburdened":
		_weight_label.text = "Carry: %.1f / %.1f kg [Overburdened!]" % [wt, max_wt]
		_weight_label.add_theme_color_override("font_color", Color(0.96, 0.48, 0.42, 1.0))
	elif tier == "encumbered":
		_weight_label.text = "Carry: %.1f / %.1f kg [Encumbered +2 Sta]" % [wt, max_wt]
		_weight_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.44, 1.0))
	else:
		_weight_label.text = "Carry Weight: %.1f / %.1f kg" % [wt, max_wt]
		_weight_label.remove_theme_color_override("font_color")

	_sleep_button.disabled = not bool(_session.is_near_sleep_spot()) or bool(_session.is_in_dungeon())
	var ac_state: Dictionary = _session.get_auto_combat_state()
	if _auto_combat_button != null:
		var ac_on: bool = bool(ac_state.get("enabled", false))
		_auto_combat_button.text = "[F] Auto: ON" if ac_on else "[F] Auto: OFF"
	if _auto_style_button != null:
		_auto_style_button.text = "[G] %s" % String(ac_state.get("style", "balanced")).capitalize()

	var t: Dictionary = _session.get_time_state()
	_day_turn_label.text = "Day %d  •  Turn %d/%d  •  %s" % [
		int(t["day"]),
		int(t["turn_in_day"]),
		int(t["turns_per_day"]),
		String(t["time_of_day"]),
	]

	var ppos: Vector2i = _session.get_player_pos()
	var biome_name: String = _session.get_biome_display_name(ppos)
	var elev: int = _session.get_elevation_at(ppos)
	_biome_label.text = "Biome: %s (Elev %d)" % [biome_name, elev]
	_coords_label.text = "Pos: (%d, %d)  •  Seed: %d" % [ppos.x, ppos.y, _session.get_world_seed()]

	var entries: Array[Dictionary] = _session.get_action_log()
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		var cat: String = String(entry.get("category", "info"))
		var color_hex: String = "#d8e2d8"
		match cat:
			"system":
				color_hex = "#8be09e"
			"time":
				color_hex = "#8cc4ff"
			"world":
				color_hex = "#f5d77f"
			"blocked":
				color_hex = "#f29a8a"
			"interact":
				color_hex = "#d6b4fc"
			"gather":
				color_hex = "#a4f08c"
			"craft":
				color_hex = "#f5c26b"
			"cook":
				color_hex = "#ffb38a"
			"farming":
				color_hex = "#c6f578"
			"xp":
				color_hex = "#7ce6e0"
			"level_up":
				color_hex = "#ffd866"
			"warning":
				color_hex = "#ff9f66"
			"combat":
				color_hex = "#ff9e80"
			"crit":
				color_hex = "#ffd866"
			"collapse":
				color_hex = "#ff6b6b"
			_:
				color_hex = "#d8e2d8"
		lines.append("[color=#90a098][D%d T%d][/color] [color=%s]%s[/color]" % [
			int(entry.get("day", 1)),
			int(entry.get("turn", 0)),
			color_hex,
			String(entry.get("text", "")),
		])
	_action_log_text.text = "\n".join(lines)


func _play_sfx(sfx_name: String) -> void:
	if sfx_name.is_empty():
		return
	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		audio_mgr.call("play_sfx", sfx_name)
