extends PanelContainer

## Reusable non-blocking draggable Floating Window container for Echoes of the Wild (Variant E).
## Always draggable by its header bar, raises to front on click, clamps to viewport,
## and emits close_requested from its close button.

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

signal close_requested(window_id: String)
signal raised(window_id: String)
signal position_changed(window_id: String, new_position: Vector2)

var window_id: String = ""
var window_title: String = ""
var default_position: Vector2 = Vector2.ZERO
var edge_margin: float = 4.0

var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _header_bar: PanelContainer = null
var _title_label: Label = null
var _close_button: Button = null
var _content_root: VBoxContainer = null


func setup(
	p_id: String,
	p_title: String,
	p_default_pos: Vector2,
	p_min_size: Vector2 = Vector2(300, 220)
) -> VBoxContainer:
	window_id = p_id
	window_title = p_title
	default_position = p_default_pos

	name = "FloatingWindow_%s" % p_id
	position = p_default_pos
	custom_minimum_size = p_min_size
	size = p_min_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", MinimalistTheme.make_window_panel_style())

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	outer_vbox.add_theme_constant_override("separation", 6)
	add_child(outer_vbox)

	_header_bar = PanelContainer.new()
	_header_bar.add_theme_stylebox_override("panel", MinimalistTheme.make_header_style())
	_header_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_header_bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_header_bar.gui_input.connect(_on_header_gui_input)
	outer_vbox.add_child(_header_bar)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_theme_constant_override("separation", 6)
	_header_bar.add_child(hbox)

	var drag_grip: Label = Label.new()
	drag_grip.text = "::"
	drag_grip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(drag_grip, 11, "accent")
	hbox.add_child(drag_grip)

	_title_label = Label.new()
	_title_label.text = p_title
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_title_label, 13, "text")
	hbox.add_child(_title_label)

	_close_button = Button.new()
	_close_button.text = "x"
	_close_button.custom_minimum_size = Vector2(22, 20)
	_close_button.add_theme_font_size_override("font_size", 11)
	MinimalistTheme.style_button(_close_button, false)
	_close_button.pressed.connect(func() -> void: close_requested.emit(window_id))
	hbox.add_child(_close_button)

	_content_root = VBoxContainer.new()
	_content_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_root.add_theme_constant_override("separation", 6)
	outer_vbox.add_child(_content_root)

	return _content_root


func get_content_root() -> VBoxContainer:
	return _content_root


func get_header_bar() -> PanelContainer:
	return _header_bar


func get_close_button() -> Button:
	return _close_button


func set_title(new_title: String) -> void:
	window_title = new_title
	if _title_label != null:
		_title_label.text = new_title


func raise_window() -> void:
	move_to_front()
	raised.emit(window_id)


func clamp_to_viewport(viewport_size: Vector2 = Vector2.ZERO) -> Vector2:
	var vp: Vector2 = viewport_size
	if vp == Vector2.ZERO:
		vp = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return position
	var clamped: Vector2 = Vector2(
		clampf(position.x, edge_margin, maxf(edge_margin, vp.x - size.x - edge_margin)),
		clampf(position.y, edge_margin, maxf(edge_margin, vp.y - size.y - edge_margin))
	)
	position = clamped
	return clamped


func reset_to_default() -> void:
	position = default_position
	clamp_to_viewport()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_dragging = false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and get_global_rect().has_point(mb.position):
			raise_window()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			raise_window()
			accept_event()


func _on_header_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			raise_window()
			_dragging = true
			_drag_offset = mb.global_position - position
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_dragging = false
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_dragging = false
			return
		var prev: Vector2 = position
		position = mm.global_position - _drag_offset
		clamp_to_viewport()
		if position != prev:
			position_changed.emit(window_id, position)
		accept_event()
