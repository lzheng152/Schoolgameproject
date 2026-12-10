extends PanelContainer

## Reusable draggable HUD Widget container for Echoes of the Wild (Variant E).
## Respects Widget Lock, clamps to viewport bounds, displays a subtle drag handle
## when unlocked, and emits signals on position updates.

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

signal position_changed(widget_id: String, new_position: Vector2)
signal drag_finished(widget_id: String, final_position: Vector2)

var widget_id: String = ""
var display_name: String = ""
var default_position: Vector2 = Vector2.ZERO
var default_visible: bool = true
var is_locked: bool = true
var edge_margin: float = 4.0

var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _header_bar: PanelContainer = null
var _drag_cue: Control = null
var _content_root: VBoxContainer = null


func setup(
	p_id: String,
	p_name: String,
	p_default_pos: Vector2,
	p_min_size: Vector2 = Vector2.ZERO,
	p_show_header: bool = false,
	p_default_visible: bool = true
) -> VBoxContainer:
	widget_id = p_id
	display_name = p_name
	default_position = p_default_pos
	default_visible = p_default_visible

	name = "HudWidget_%s" % p_id
	position = p_default_pos
	visible = p_default_visible
	if p_min_size != Vector2.ZERO:
		custom_minimum_size = p_min_size
		size = p_min_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", MinimalistTheme.make_hud_panel_style(false))

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	outer_vbox.add_theme_constant_override("separation", 4)
	add_child(outer_vbox)

	if p_show_header:
		_header_bar = PanelContainer.new()
		_header_bar.add_theme_stylebox_override("panel", MinimalistTheme.make_header_style())
		_header_bar.mouse_filter = Control.MOUSE_FILTER_PASS
		_header_bar.gui_input.connect(_handle_drag_event)
		outer_vbox.add_child(_header_bar)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_PASS
		hbox.add_theme_constant_override("separation", 4)
		_header_bar.add_child(hbox)

		var badge: Label = Label.new()
		badge.text = "::"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_label(badge, 11, "accent")
		badge.visible = not is_locked
		_drag_cue = badge
		hbox.add_child(badge)

		var title_lbl: Label = Label.new()
		title_lbl.text = p_name
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_label(title_lbl, 11, "text")
		hbox.add_child(title_lbl)
	else:
		# Subtle compact drag handle bar shown only when Widget Lock is OFF
		var cue_bar: PanelContainer = PanelContainer.new()
		cue_bar.add_theme_stylebox_override("panel", MinimalistTheme.make_header_style())
		cue_bar.mouse_filter = Control.MOUSE_FILTER_PASS
		cue_bar.gui_input.connect(_handle_drag_event)
		cue_bar.visible = not is_locked
		outer_vbox.add_child(cue_bar)

		var cue_lbl: Label = Label.new()
		cue_lbl.text = ":: %s" % p_name
		cue_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_label(cue_lbl, 10, "accent")
		cue_bar.add_child(cue_lbl)
		_drag_cue = cue_bar

	_content_root = VBoxContainer.new()
	_content_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_root.add_theme_constant_override("separation", 4)
	outer_vbox.add_child(_content_root)

	set_locked(is_locked)
	return _content_root


func get_content_root() -> VBoxContainer:
	return _content_root


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_dragging = false
		_drag_moved = false


func set_locked(locked: bool) -> void:
	is_locked = locked
	if locked:
		_dragging = false
		_drag_moved = false
	if _drag_cue != null:
		_drag_cue.visible = not locked
	add_theme_stylebox_override("panel", MinimalistTheme.make_hud_panel_style(not locked))
	mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_MOVE
	if not locked:
		call_deferred("clamp_to_viewport")


func is_drag_cue_visible() -> bool:
	return _drag_cue != null and _drag_cue.visible


func set_widget_position(pos: Vector2, should_clamp: bool = true) -> Vector2:
	position = pos
	if should_clamp:
		clamp_to_viewport()
	return position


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
	visible = default_visible
	set_widget_position(default_position, true)


func _gui_input(event: InputEvent) -> void:
	_handle_drag_event(event)


func _handle_drag_event(event: InputEvent) -> void:
	if is_locked:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_dragging = true
			_drag_moved = false
			_drag_offset = mb.global_position - position
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if _dragging:
				_dragging = false
				if _drag_moved:
					drag_finished.emit(widget_id, position)
				_drag_moved = false
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_dragging = false
			if _drag_moved:
				drag_finished.emit(widget_id, position)
			_drag_moved = false
			return
		var prev: Vector2 = position
		set_widget_position(mm.global_position - _drag_offset, true)
		if position != prev:
			_drag_moved = true
			position_changed.emit(widget_id, position)
		accept_event()
