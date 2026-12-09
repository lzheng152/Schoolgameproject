extends Control

## Pause Menu modal (Esc): Resume, Save Game (F5), Load Game (F9), Controls overlay,
## and Return to Title Screen with full keyboard and mouse support.

signal resume_requested
signal save_requested
signal load_requested
signal return_to_title_requested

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


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.02, 0.04, 0.06, 0.76)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.16, 0.98)
	style.border_color = Color(0.45, 0.62, 0.54, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title_lbl: Label = Label.new()
	title_lbl.text = "PAUSED"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 26)
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.88, 1.0))
	vbox.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Echoes of the Wild  •  v0.9.0"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", Color(0.70, 0.82, 0.74, 1.0))
	vbox.add_child(sub_lbl)

	vbox.add_child(HSeparator.new())

	_resume_btn = _make_menu_button(vbox, "ResumeButton", "Resume Game [Esc]")
	_resume_btn.pressed.connect(func() -> void: resume_requested.emit())

	_save_btn = _make_menu_button(vbox, "SaveGameButton", "Save Game [F5]")
	_save_btn.pressed.connect(func() -> void: save_requested.emit())

	_load_btn = _make_menu_button(vbox, "LoadGameButton", "Load Game [F9]")
	_load_btn.pressed.connect(func() -> void: load_requested.emit())

	_controls_btn = _make_menu_button(vbox, "PauseControlsButton", "Controls")
	_controls_btn.pressed.connect(_toggle_controls)

	_title_btn = _make_menu_button(vbox, "ReturnToTitleButton", "Return to Title Screen")
	_title_btn.pressed.connect(func() -> void: return_to_title_requested.emit())

	_menu_buttons = [_resume_btn, _save_btn, _load_btn, _controls_btn, _title_btn]

	_status_label = Label.new()
	_status_label.name = "PauseStatusLabel"
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.62, 0.92, 0.72, 1.0))
	vbox.add_child(_status_label)
	_status_label.owner = self
	_status_label.unique_name_in_owner = true

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "Up/Down or W/S: Select  •  Enter/Space: Confirm  •  Esc: Resume"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.64, 0.72, 0.68, 1.0))
	vbox.add_child(hint_lbl)

	# Inline Controls sub-overlay
	_controls_overlay = ColorRect.new()
	_controls_overlay.name = "PauseControlsOverlay"
	_controls_overlay.color = Color(0.0, 0.0, 0.0, 0.78)
	_controls_overlay.visible = false
	_controls_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_controls_overlay)
	_controls_overlay.owner = self
	_controls_overlay.unique_name_in_owner = true

	var c_center: CenterContainer = CenterContainer.new()
	c_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_controls_overlay.add_child(c_center)

	var c_panel: PanelContainer = PanelContainer.new()
	c_panel.custom_minimum_size = Vector2(560, 0)
	c_panel.add_theme_stylebox_override("panel", style.duplicate())
	c_center.add_child(c_panel)

	var c_margin: MarginContainer = MarginContainer.new()
	c_margin.add_theme_constant_override("margin_left", 24)
	c_margin.add_theme_constant_override("margin_top", 20)
	c_margin.add_theme_constant_override("margin_right", 24)
	c_margin.add_theme_constant_override("margin_bottom", 20)
	c_panel.add_child(c_margin)

	var c_vbox: VBoxContainer = VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 12)
	c_margin.add_child(c_vbox)

	var c_heading: Label = Label.new()
	c_heading.text = "Controls"
	c_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_heading.add_theme_font_size_override("font_size", 22)
	c_vbox.add_child(c_heading)

	var c_body: Label = Label.new()
	c_body.text = (
		"WASD / Arrow Keys   —  Move / Bump to Gather, Open Chest, or Attack\n"
		+ "E                   —  Interact (Milk Goat, Harvest, Stairs, Doors, Chests)\n"
		+ "Space               —  Wait / Rest 1 turn (recovers Stamina if fed)\n"
		+ "I                   —  Inventory & Equipment (Equip, Eat, Plant, Drop)\n"
		+ "C                   —  Crafting & Cooking Modal\n"
		+ "B                   —  Base Building Menu & Placement Preview\n"
		+ "K                   —  Character Sheet (6 Attributes, 8 Skills, Potential)\n"
		+ "R                   —  Sleep at Starter Camp Mat or Placed Bed (100 turns)\n"
		+ "F / Right-Click     —  Toggle Auto-Combat (Stamina Withstand active)\n"
		+ "G                   —  Cycle Auto-Combat Strategy (Balanced/Aggressive/Defensive)\n"
		+ "F5 / F9             —  Quick-Save / Quick-Load (single JSON slot)\n"
		+ "Esc                 —  Close Modal / Pause Menu"
	)
	c_body.add_theme_font_size_override("font_size", 13)
	c_vbox.add_child(c_body)

	_close_controls_btn = _make_menu_button(c_vbox, "ClosePauseControlsButton", "Close Controls [Esc]")
	_close_controls_btn.pressed.connect(close_controls)


func _make_menu_button(parent: Node, node_name: String, label_text: String) -> Button:
	var btn: Button = Button.new()
	btn.name = node_name
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 40)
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
	_selected_idx = 0
	_update_focus()


func set_status_message(msg: String, is_error: bool = false) -> void:
	if _status_label == null:
		return
	_status_label.text = msg
	_status_label.add_theme_color_override(
		"font_color",
		Color(0.96, 0.56, 0.48, 1.0) if is_error else Color(0.62, 0.92, 0.72, 1.0)
	)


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
