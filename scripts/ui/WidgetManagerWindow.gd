extends "res://scripts/ui/FloatingWindowFrame.gd"

## Non-blocking Floating Window for managing HUD Widgets (Tab or HUD button).
## Lists registered HUD Widgets with visibility toggles, toggles Widget Lock,
## persists changes via WidgetLayoutStore, and resets all widgets to default layout.

signal widget_visibility_toggled(widget_id: String, is_visible: bool)
signal widget_lock_toggled(is_locked: bool)
signal layout_reset_requested()

var _store: RefCounted = null
var _widgets: Dictionary = {}        # widget_id -> HudWidgetFrame
var _widget_order: Array[String] = []
var _widget_toggles: Dictionary = {} # widget_id -> CheckButton
var _list_box: VBoxContainer = null
var _lock_toggle: CheckButton = null
var _reset_button: Button = null
var _syncing_ui: bool = false


func setup_manager(
	p_store: RefCounted,
	p_widgets: Array = [],
	p_pos: Vector2 = Vector2(480, 140),
	p_min_size: Vector2 = Vector2(280, 260)
) -> void:
	_store = p_store
	var content: VBoxContainer = setup("widget_manager", "Widget Manager", p_pos, p_min_size)

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "Toggle HUD Widgets or unlock to drag."
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(hint_lbl, 11, "text_muted")
	content.add_child(hint_lbl)

	# Widget Lock row
	_lock_toggle = CheckButton.new()
	_lock_toggle.text = "Widget Lock"
	_lock_toggle.button_pressed = _get_locked_state()
	MinimalistTheme.style_button(_lock_toggle, _lock_toggle.button_pressed)
	_lock_toggle.toggled.connect(_on_lock_toggled)
	content.add_child(_lock_toggle)

	var sep: HSeparator = HSeparator.new()
	content.add_child(sep)

	var section_lbl: Label = Label.new()
	section_lbl.text = "HUD Widgets"
	MinimalistTheme.style_label(section_lbl, 11, "accent")
	content.add_child(section_lbl)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	content.add_child(_list_box)

	var sep2: HSeparator = HSeparator.new()
	content.add_child(sep2)

	_reset_button = Button.new()
	_reset_button.text = "Reset Default Layout"
	MinimalistTheme.style_button(_reset_button, false)
	_reset_button.pressed.connect(reset_layout)
	content.add_child(_reset_button)

	for w: Variant in p_widgets:
		if w is Control:
			register_widget(w as Control)

	refresh()


func register_widget(widget: Control) -> void:
	if widget == null:
		return
	var wid: String = String(widget.get("widget_id"))
	if wid.is_empty():
		return
	if not _widgets.has(wid):
		_widget_order.append(wid)
		if widget.has_signal("drag_finished"):
			widget.connect("drag_finished", _on_widget_drag_finished)
	_widgets[wid] = widget
	if _store != null:
		_store.call("register_widget", widget)
		_store.call("apply_to_widget", widget)
	_rebuild_widget_rows()


func get_registered_widget_ids() -> Array[String]:
	return _widget_order.duplicate()


func get_widget_toggle_button(widget_id: String) -> BaseButton:
	if _widget_toggles.has(widget_id):
		return _widget_toggles[widget_id] as BaseButton
	return null


func get_lock_toggle_button() -> BaseButton:
	return _lock_toggle


func get_reset_button() -> Button:
	return _reset_button


func refresh() -> void:
	_syncing_ui = true
	var locked: bool = _get_locked_state()
	if _lock_toggle != null:
		_lock_toggle.button_pressed = locked
		_lock_toggle.text = "Widget Lock: ON" if locked else "Widget Lock: OFF (Drag)"
		MinimalistTheme.style_button(_lock_toggle, not locked)
	for wid: String in _widget_order:
		if _widget_toggles.has(wid) and _widgets.has(wid):
			var btn: CheckButton = _widget_toggles[wid] as CheckButton
			var w: Control = _widgets[wid] as Control
			btn.button_pressed = w.visible
	_syncing_ui = false


func toggle_widget_visibility(widget_id: String, new_visible: bool) -> void:
	if _widgets.has(widget_id):
		var w: Control = _widgets[widget_id] as Control
		w.visible = new_visible
	if _store != null:
		_store.call("set_widget_visible", widget_id, new_visible)
		_store.call("save_to_disk")
	refresh()
	widget_visibility_toggled.emit(widget_id, new_visible)


func set_widget_lock(locked: bool) -> void:
	if _store != null:
		_store.call("set_widget_locked", locked)
	for wid: String in _widget_order:
		var w: Control = _widgets[wid] as Control
		if w != null and w.has_method("set_locked"):
			w.call("set_locked", locked)
	if _store != null:
		_store.call("save_to_disk")
	refresh()
	widget_lock_toggled.emit(locked)


func reset_layout() -> void:
	if _store != null:
		_store.call("reset_to_defaults")
	for wid: String in _widget_order:
		var w: Control = _widgets[wid] as Control
		if w != null:
			if w.has_method("set_locked"):
				w.call("set_locked", true)
			if w.has_method("reset_to_default"):
				w.call("reset_to_default")
	if _store != null:
		_store.call("save_to_disk")
	refresh()
	layout_reset_requested.emit()


func _rebuild_widget_rows() -> void:
	if _list_box == null:
		return
	for child: Node in _list_box.get_children():
		child.queue_free()
	_widget_toggles.clear()

	for wid: String in _widget_order:
		var w: Control = _widgets[wid] as Control
		var label_text: String = String(w.get("display_name"))
		if label_text.is_empty():
			label_text = wid.capitalize()
		var cb: CheckButton = CheckButton.new()
		cb.text = label_text
		cb.button_pressed = w.visible
		cb.add_theme_font_size_override("font_size", 12)
		MinimalistTheme.style_button(cb, false)
		var captured_id: String = wid
		cb.toggled.connect(func(pressed: bool) -> void:
			if not _syncing_ui:
				toggle_widget_visibility(captured_id, pressed)
		)
		_list_box.add_child(cb)
		_widget_toggles[wid] = cb


func _on_lock_toggled(pressed: bool) -> void:
	if _syncing_ui:
		return
	set_widget_lock(pressed)


func _on_widget_drag_finished(widget_id: String, final_position: Vector2) -> void:
	if _store != null:
		_store.call("set_widget_position", widget_id, final_position)
		_store.call("save_to_disk")


func _get_locked_state() -> bool:
	if _store != null:
		return bool(_store.call("is_widget_locked"))
	for wid: String in _widget_order:
		var w: Control = _widgets[wid] as Control
		if w != null:
			return bool(w.get("is_locked"))
	return true
