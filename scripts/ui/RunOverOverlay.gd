extends Control

## Permadeath Run Over epitaph overlay shown over Main.tscn when the player dies in Permadeath Run Mode.
## Displays Character Name, Race, Class, Seed, plain-prose cause of death, Days Survived, Enemies Slain,
## and Highest Skill, with New Run and Title Screen buttons.

signal new_run_requested
signal title_screen_requested

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

var _title_label: Label = null
var _name_label: Label = null
var _build_label: Label = null
var _cause_label: Label = null
var _days_label: Label = null
var _slain_label: Label = null
var _skill_label: Label = null
var _new_run_btn: Button = null
var _title_btn: Button = null
var _buttons: Array[Button] = []
var _selected_idx: int = 0
var _last_summary: Dictionary = {}


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var scrim: ColorRect = ColorRect.new()
	scrim.color = Color(0.03, 0.02, 0.03, 0.72)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	var style: StyleBoxFlat = MinimalistTheme.make_window_panel_style()
	style.border_color = MinimalistTheme.COLOR_DANGER
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "RUN OVER"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MinimalistTheme.style_label(_title_label, 24, "danger")
	vbox.add_child(_title_label)

	_name_label = Label.new()
	_name_label.text = "Here Lies Adventurer"
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MinimalistTheme.style_label(_name_label, 16, "text")
	vbox.add_child(_name_label)

	_build_label = Label.new()
	_build_label.text = "Human Warrior  •  Seed 0"
	_build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MinimalistTheme.style_label(_build_label, 12, "text_muted")
	vbox.add_child(_build_label)

	vbox.add_child(HSeparator.new())

	_cause_label = Label.new()
	_cause_label.text = "Succumbed to the wilds"
	_cause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cause_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_cause_label, 14, "accent")
	vbox.add_child(_cause_label)

	vbox.add_child(HSeparator.new())

	var stats_box: VBoxContainer = VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 6)
	vbox.add_child(stats_box)

	_days_label = _add_stat_row(stats_box, "Days Survived", "1")
	_slain_label = _add_stat_row(stats_box, "Enemies Slain", "0")
	_skill_label = _add_stat_row(stats_box, "Highest Skill", "None")

	vbox.add_child(HSeparator.new())

	var note_lbl: Label = Label.new()
	note_lbl.text = "Permadeath run ended. The world save has been erased."
	note_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(note_lbl, 11, "text_muted")
	vbox.add_child(note_lbl)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	_new_run_btn = Button.new()
	_new_run_btn.name = "NewRunButton"
	_new_run_btn.text = "New Run"
	_new_run_btn.custom_minimum_size = Vector2(170, 38)
	MinimalistTheme.style_button(_new_run_btn, true)
	_new_run_btn.pressed.connect(func() -> void: new_run_requested.emit())
	btn_row.add_child(_new_run_btn)
	_new_run_btn.owner = self
	_new_run_btn.unique_name_in_owner = true

	_title_btn = Button.new()
	_title_btn.name = "TitleScreenButton"
	_title_btn.text = "Title Screen"
	_title_btn.custom_minimum_size = Vector2(170, 38)
	MinimalistTheme.style_button(_title_btn, false)
	_title_btn.pressed.connect(func() -> void: title_screen_requested.emit())
	btn_row.add_child(_title_btn)
	_title_btn.owner = self
	_title_btn.unique_name_in_owner = true

	_buttons = [_new_run_btn, _title_btn]


func _add_stat_row(parent: VBoxContainer, key_text: String, val_text: String) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)

	var k_lbl: Label = Label.new()
	k_lbl.text = key_text
	k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_label(k_lbl, 12, "text_muted")
	row.add_child(k_lbl)

	var v_lbl: Label = Label.new()
	v_lbl.text = val_text
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MinimalistTheme.style_label(v_lbl, 12, "text")
	row.add_child(v_lbl)
	return v_lbl


func show_summary(summary: Dictionary) -> void:
	_last_summary = summary.duplicate(true)
	var char_name: String = String(summary.get("character_name", "Adventurer"))
	var race_name: String = String(summary.get("race_name", "Human"))
	var class_name_str: String = String(summary.get("class_name", "Warrior"))
	var seed_val: int = int(summary.get("world_seed", 0))
	var cause: String = String(summary.get("cause_of_death", "Succumbed to the wilds"))
	var days: int = int(summary.get("days_survived", 1))
	var slain: int = int(summary.get("enemies_slain", 0))
	var best_skill_name: String = String(summary.get("highest_skill_name", "None"))
	var best_skill_level: int = int(summary.get("highest_skill_level", 1))

	if _name_label != null:
		_name_label.text = "Here Lies %s" % char_name
	if _build_label != null:
		_build_label.text = "%s %s  •  Seed %d" % [race_name, class_name_str, seed_val]
	if _cause_label != null:
		_cause_label.text = cause
	if _days_label != null:
		_days_label.text = str(days)
	if _slain_label != null:
		_slain_label.text = str(slain)
	if _skill_label != null:
		_skill_label.text = "%s (Lv %d)" % [best_skill_name, best_skill_level]

	visible = true
	_selected_idx = 0
	if is_inside_tree() and _new_run_btn != null:
		_new_run_btn.grab_focus()


func get_epitaph_summary_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if _name_label != null:
		parts.append(_name_label.text)
	if _build_label != null:
		parts.append(_build_label.text)
	if _cause_label != null:
		parts.append(_cause_label.text)
	if _days_label != null:
		parts.append("Days Survived: %s" % _days_label.text)
	if _slain_label != null:
		parts.append("Enemies Slain: %s" % _slain_label.text)
	if _skill_label != null:
		parts.append("Highest Skill: %s" % _skill_label.text)
	return "\n".join(parts)


func handle_modal_key_event(event: InputEvent) -> bool:
	if _buttons.is_empty():
		return false
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left") or event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_selected_idx = (_selected_idx - 1 + _buttons.size()) % _buttons.size()
		_buttons[_selected_idx].grab_focus()
		return true
	if event.is_action_pressed("move_right") or event.is_action_pressed("ui_right") or event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_selected_idx = (_selected_idx + 1) % _buttons.size()
		_buttons[_selected_idx].grab_focus()
		return true
	if event.is_action_pressed("ui_accept"):
		var btn: Button = _buttons[_selected_idx]
		if not btn.disabled:
			btn.emit_signal("pressed")
		return true
	return false
