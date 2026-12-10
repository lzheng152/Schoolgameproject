extends Control

## Pause Menu Floating Window (Esc): Resume, Save Game (F5), Load Game (F9), Controls overlay,
## and Return to Title Screen with full keyboard and mouse support.

signal resume_requested
signal save_requested
signal load_requested
signal return_to_title_requested

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")
const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")

var _window_frame: PanelContainer = null
var _controls_frame: PanelContainer = null
var _resume_btn: Button = null
var _save_btn: Button = null
var _load_btn: Button = null
var _controls_btn: Button = null
var _title_btn: Button = null
var _status_label: Label = null
var _controls_overlay: Control = null
var _close_controls_btn: Button = null
var _menu_buttons: Array[Button] = []
var _selected_idx: int = 0


func _ready() -> void:
	_build_ui()


func get_window_frame() -> PanelContainer:
	return _window_frame


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var scrim: ColorRect = ColorRect.new()
	scrim.color = Color(0.03, 0.03, 0.03, 0.48)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	_window_frame = FloatingWindowFrameScript.new()
	var vbox: VBoxContainer = _window_frame.setup(
		"pause_menu",
		"Paused",
		Vector2(440, 150),
		Vector2(400, 350)
	)
	_window_frame.close_requested.connect(func(_wid: String) -> void: resume_requested.emit())
	_window_frame.raised.connect(func(_wid: String) -> void: move_to_front())
	add_child(_window_frame)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Echoes of the Wild  •  v1.0.0"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MinimalistTheme.style_label(sub_lbl, 12, "text_muted")
	vbox.add_child(sub_lbl)

	vbox.add_child(HSeparator.new())

	_resume_btn = _make_menu_button(vbox, "ResumeButton", "Resume Game [Esc]", true)
	_resume_btn.pressed.connect(func() -> void: resume_requested.emit())

	_save_btn = _make_menu_button(vbox, "SaveGameButton", "Save Game [F5]", false)
	_save_btn.pressed.connect(func() -> void: save_requested.emit())

	_load_btn = _make_menu_button(vbox, "LoadGameButton", "Load Game [F9]", false)
	_load_btn.pressed.connect(func() -> void: load_requested.emit())

	_controls_btn = _make_menu_button(vbox, "PauseControlsButton", "Controls", false)
	_controls_btn.pressed.connect(_toggle_controls)

	_title_btn = _make_menu_button(vbox, "ReturnToTitleButton", "Return to Title Screen", false)
	_title_btn.pressed.connect(func() -> void: return_to_title_requested.emit())

	_menu_buttons = [_resume_btn, _save_btn, _load_btn, _controls_btn, _title_btn]

	_status_label = Label.new()
	_status_label.name = "PauseStatusLabel"
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_status_label, 12, "success")
	vbox.add_child(_status_label)
	_status_label.owner = self
	_status_label.unique_name_in_owner = true

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "Up/Down or W/S: Select  •  Enter/Space: Confirm  •  Esc: Resume"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MinimalistTheme.style_label(hint_lbl, 11, "text_muted")
	vbox.add_child(hint_lbl)

	# Inline Controls sub-overlay (Variant E Floating Window)
	_controls_overlay = Control.new()
	_controls_overlay.name = "PauseControlsOverlay"
	_controls_overlay.visible = false
	_controls_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_controls_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_controls_overlay)
	_controls_overlay.owner = self
	_controls_overlay.unique_name_in_owner = true

	var c_scrim: ColorRect = ColorRect.new()
	c_scrim.color = Color(0.02, 0.02, 0.02, 0.42)
	c_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	c_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_controls_overlay.add_child(c_scrim)

	_controls_frame = FloatingWindowFrameScript.new()
	var c_vbox: VBoxContainer = _controls_frame.setup(
		"pause_controls",
		"Controls",
		Vector2(350, 110),
		Vector2(580, 410)
	)
	_controls_frame.close_requested.connect(func(_wid: String) -> void: close_controls())
	_controls_overlay.add_child(_controls_frame)

	var c_body: Label = Label.new()
	c_body.text = (
		"WASD / Arrow Keys   —  Move / Bump to Gather, Open Chest, or Attack\n"
		+ "E                   —  Interact (Milk Goat, Harvest, Stairs, Doors, Chests)\n"
		+ "Space               —  Wait / Rest 1 turn (recovers Stamina if fed)\n"
		+ "1 - 6               —  Select / Use Hotbar Slot\n"
		+ "I                   —  Inventory & Equipment Window\n"
		+ "C                   —  Crafting & Cooking Window\n"
		+ "B                   —  Base Building Window & Placement Mode\n"
		+ "K                   —  Character Sheet Window (Attributes, Skills, Potential)\n"
		+ "P / M               —  Party & Mounts Window / Mount or Dismount\n"
		+ "Tab                 —  Widget Manager (Toggle & Unlock HUD Widgets)\n"
		+ "R                   —  Sleep at Starter Camp Mat or Placed Bed\n"
		+ "F / Right-Click     —  Toggle Auto-Combat\n"
		+ "G                   —  Cycle Auto-Combat Strategy\n"
		+ "F5 / F9             —  Quick-Save / Quick-Load\n"
		+ "Esc                 —  Close Window / Pause Menu"
	)
	MinimalistTheme.style_label(c_body, 12, "text")
	c_vbox.add_child(c_body)

	_close_controls_btn = _make_menu_button(c_vbox, "ClosePauseControlsButton", "Close Controls [Esc]", false)
	_close_controls_btn.pressed.connect(close_controls)


func _make_menu_button(parent: Node, node_name: String, label_text: String, active: bool = false) -> Button:
	var btn: Button = Button.new()
	btn.name = node_name
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 36)
	MinimalistTheme.style_button(btn, active)
	parent.add_child(btn)
	btn.owner = self
	btn.unique_name_in_owner = true
	return btn


func refresh_state(has_save: bool, status_text: String = "") -> void:
	if _load_btn != null:
		_load_btn.disabled = not has_save
		_load_btn.tooltip_text = "" if has_save else "No save file found yet."
	if _status_label != null:
		_status_label.text = status_text
		MinimalistTheme.style_label(_status_label, 12, "success")
	_selected_idx = 0
	_update_focus()


func set_status_message(msg: String, is_error: bool = false) -> void:
	if _status_label == null:
		return
	_status_label.text = msg
	MinimalistTheme.style_label(_status_label, 12, "danger" if is_error else "success")


func is_controls_open() -> bool:
	return _controls_overlay != null and _controls_overlay.visible


func close_controls() -> void:
	if _controls_overlay != null:
		_controls_overlay.visible = false
	_update_focus()


func _toggle_controls() -> void:
	if _controls_overlay != null:
		_controls_overlay.visible = not _controls_overlay.visible


func get_selected_index() -> int:
	return _selected_idx


func _update_focus() -> void:
	if _menu_buttons.is_empty():
		return
	if _selected_idx < 0 or _selected_idx >= _menu_buttons.size() or _menu_buttons[_selected_idx].disabled:
		_selected_idx = 0
	if is_inside_tree() and visible and not is_controls_open():
		_menu_buttons[_selected_idx].grab_focus()


func handle_modal_key_event(event: InputEvent) -> bool:
	if is_controls_open():
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			close_controls()
			return true
		return false

	if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_move_selection(1)
		return true
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_move_selection(-1)
		return true
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("wait_turn"):
		if _selected_idx >= 0 and _selected_idx < _menu_buttons.size():
			var btn: Button = _menu_buttons[_selected_idx]
			if not btn.disabled:
				btn.emit_signal("pressed")
		return true
	return false


func _move_selection(delta: int) -> void:
	if _menu_buttons.is_empty():
		return
	var count: int = _menu_buttons.size()
	for _step: int in range(count):
		_selected_idx = (_selected_idx + delta + count) % count
		if not _menu_buttons[_selected_idx].disabled:
			break
	_update_focus()
