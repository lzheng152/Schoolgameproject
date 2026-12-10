extends RefCounted

## Headless automated tests for Ticket #13:
## Minimalist Edge Theme (Variant E), HudWidgetFrame, FloatingWindowFrame,
## WidgetLayoutStore, and WidgetManagerWindow.

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")
const HudWidgetFrame := preload("res://scripts/ui/HudWidgetFrame.gd")
const FloatingWindowFrame := preload("res://scripts/ui/FloatingWindowFrame.gd")
const WidgetLayoutStore := preload("res://scripts/ui/WidgetLayoutStore.gd")
const WidgetManagerWindow := preload("res://scripts/ui/WidgetManagerWindow.gd")

const TEST_LAYOUT_PATH: String = "user://test_t13_ui_layout.json"
const TEST_LAYOUT_CORRUPT_PATH: String = "user://test_t13_ui_layout_corrupt.json"
const TEST_MANAGER_LAYOUT_PATH: String = "user://test_t13_manager_layout.json"


func _make_mouse_button(pos: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	return ev


func _make_mouse_motion(pos: Vector2) -> InputEventMouseMotion:
	var ev: InputEventMouseMotion = InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	return ev


func test_01_minimalist_theme_style_factories(_tree: SceneTree) -> String:
	var pal: Dictionary = MinimalistTheme.get_palette()
	for key: String in ["hud_bg", "window_bg", "header_bg", "border", "text", "text_muted", "accent", "hp", "stamina", "hunger", "xp"]:
		if not pal.has(key):
			return "Palette missing expected key: %s" % key
		if not (pal[key] is Color):
			return "Palette key '%s' must be a Color" % key

	# HUD panel vs Floating Window panel translucency and 1px hairline border
	var hud_sb: StyleBoxFlat = MinimalistTheme.make_hud_panel_style(false)
	if hud_sb.border_width_left != 1 or hud_sb.border_width_top != 1:
		return "HUD panel must have 1px hairline border"
	if hud_sb.bg_color.a >= 0.85 or hud_sb.bg_color.a <= 0.4:
		return "HUD panel should be translucent smoked glass, got alpha=%.2f" % hud_sb.bg_color.a

	var win_sb: StyleBoxFlat = MinimalistTheme.make_window_panel_style()
	if win_sb.border_width_left != 1:
		return "Floating window panel must have 1px hairline border"
	if win_sb.bg_color.a <= hud_sb.bg_color.a:
		return "Floating window background should be more opaque than HUD widget background"

	var unlocked_sb: StyleBoxFlat = MinimalistTheme.make_hud_panel_style(true)
	if unlocked_sb.border_color == hud_sb.border_color:
		return "Unlocked HUD panel style should visually highlight its border"

	# Slot, header, pill, button, and progress bar styling
	var slot_normal: StyleBoxFlat = MinimalistTheme.make_slot_style(false)
	var slot_selected: StyleBoxFlat = MinimalistTheme.make_slot_style(true)
	if slot_selected.border_width_left <= slot_normal.border_width_left:
		return "Selected slot should have a thicker highlight border than unselected slot"

	var btn: Button = Button.new()
	MinimalistTheme.style_button(btn, false)
	if not btn.has_theme_stylebox_override("normal") or not btn.has_theme_stylebox_override("hover"):
		btn.free()
		return "style_button must apply normal and hover StyleBox overrides"
	btn.free()

	var bar: ProgressBar = ProgressBar.new()
	MinimalistTheme.style_progress_bar(bar, "hp")
	if not bar.has_theme_stylebox_override("fill") or not bar.has_theme_stylebox_override("background"):
		bar.free()
		return "style_progress_bar must apply fill and background StyleBox overrides"
	if bar.show_percentage:
		bar.free()
		return "style_progress_bar should disable default percentage overlay"
	bar.free()

	var header_sb: StyleBoxFlat = MinimalistTheme.make_header_style()
	var pill_sb: StyleBoxFlat = MinimalistTheme.make_pill_style()
	if header_sb == null or pill_sb == null:
		return "Header and pill StyleBox factories must return valid StyleBoxFlat instances"

	return "OK"


func test_02_hud_widget_frame_lock_drag_clamp_and_reset(tree: SceneTree) -> String:
	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)

	var widget: PanelContainer = HudWidgetFrame.new()
	var content: VBoxContainer = widget.setup("vitals", "Vitals", Vector2(20, 20), Vector2(200, 80), false, true)
	host.add_child(widget)
	widget.size = Vector2(200, 80)

	if content == null:
		host.queue_free()
		return "setup() must return a non-null content VBoxContainer"
	if widget.mouse_filter != Control.MOUSE_FILTER_STOP:
		host.queue_free()
		return "HUD Widget must use MOUSE_FILTER_STOP to prevent click-through"

	var moved_positions: Array[Vector2] = []
	var finished_positions: Array[Vector2] = []
	widget.position_changed.connect(func(_id: String, pos: Vector2) -> void: moved_positions.append(pos))
	widget.drag_finished.connect(func(_id: String, pos: Vector2) -> void: finished_positions.append(pos))

	# Locked by default: drag cue hidden and drag attempts must not move widget
	if not widget.is_locked:
		host.queue_free()
		return "HUD Widget should start locked by default"
	if widget.is_drag_cue_visible():
		host.queue_free()
		return "Drag cue should be hidden while Widget Lock is ON"

	widget._gui_input(_make_mouse_button(Vector2(50, 40), true))
	widget._gui_input(_make_mouse_motion(Vector2(250, 140)))
	widget._gui_input(_make_mouse_button(Vector2(250, 140), false))
	if widget.position != Vector2(20, 20):
		host.queue_free()
		return "Locked HUD Widget must not move on drag; got %s" % str(widget.position)
	if not moved_positions.is_empty():
		host.queue_free()
		return "Locked HUD Widget must not emit position_changed"

	# Unlock: drag cue visible and drag moves widget cleanly
	widget.set_locked(false)
	if not widget.is_drag_cue_visible():
		host.queue_free()
		return "Drag cue should be visible when Widget Lock is OFF"

	widget._gui_input(_make_mouse_button(Vector2(50, 40), true))
	widget._gui_input(_make_mouse_motion(Vector2(150, 100)))
	widget._gui_input(_make_mouse_button(Vector2(150, 100), false))
	if widget.position != Vector2(120, 80):
		host.queue_free()
		return "Unlocked HUD Widget should move by drag delta to (120, 80); got %s" % str(widget.position)
	if moved_positions.is_empty() or finished_positions.is_empty():
		host.queue_free()
		return "Unlocked drag must emit position_changed and drag_finished"

	# Viewport clamping: dragging far off top-left and bottom-right must clamp inside viewport
	var vp: Vector2 = widget.get_viewport_rect().size
	widget._gui_input(_make_mouse_button(Vector2(130, 90), true))
	widget._gui_input(_make_mouse_motion(Vector2(-500, -400)))
	widget._gui_input(_make_mouse_button(Vector2(-500, -400), false))
	if widget.position.x < 4.0 or widget.position.y < 4.0:
		host.queue_free()
		return "Widget should clamp to top-left margin (>= 4, 4); got %s" % str(widget.position)

	widget._gui_input(_make_mouse_button(Vector2(20, 20), true))
	widget._gui_input(_make_mouse_motion(Vector2(5000, 5000)))
	widget._gui_input(_make_mouse_button(Vector2(5000, 5000), false))
	var max_x: float = maxf(4.0, vp.x - widget.size.x - 4.0)
	var max_y: float = maxf(4.0, vp.y - widget.size.y - 4.0)
	if widget.position.x > max_x + 0.01 or widget.position.y > max_y + 0.01:
		host.queue_free()
		return "Widget should clamp to bottom-right viewport bounds (<= %.1f, %.1f); got %s" % [max_x, max_y, str(widget.position)]

	# Reset to default restores position and visibility
	widget.visible = false
	widget.reset_to_default()
	if widget.position != Vector2(20, 20) or not widget.visible:
		host.queue_free()
		return "reset_to_default() should restore default_position and default_visible"

	host.queue_free()
	return "OK"


func test_03_floating_window_drag_raise_and_close(tree: SceneTree) -> String:
	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)

	var win_a: PanelContainer = FloatingWindowFrame.new()
	var content_a: VBoxContainer = win_a.setup("inventory", "Inventory", Vector2(100, 100), Vector2(320, 240))
	host.add_child(win_a)
	win_a.size = Vector2(320, 240)

	var win_b: PanelContainer = FloatingWindowFrame.new()
	win_b.setup("character", "Character Sheet", Vector2(460, 100), Vector2(320, 240))
	host.add_child(win_b)
	win_b.size = Vector2(320, 240)

	if content_a == null:
		host.queue_free()
		return "FloatingWindowFrame.setup() must return a content VBoxContainer"

	# Initially win_b is on top (higher child index than win_a)
	if win_a.get_index() >= win_b.get_index():
		host.queue_free()
		return "Expected win_b to start above win_a in z-order"

	var raised_ids: Array[String] = []
	var closed_ids: Array[String] = []
	var moved_positions: Array[Vector2] = []
	win_a.raised.connect(func(id: String) -> void: raised_ids.append(id))
	win_a.close_requested.connect(func(id: String) -> void: closed_ids.append(id))
	win_a.position_changed.connect(func(_id: String, pos: Vector2) -> void: moved_positions.append(pos))

	# Clicking win_a panel raises it to the front
	win_a._gui_input(_make_mouse_button(Vector2(140, 180), true))
	win_a._gui_input(_make_mouse_button(Vector2(140, 180), false))
	if win_a.get_index() <= win_b.get_index():
		host.queue_free()
		return "Clicking a background FloatingWindowFrame must raise it to the front"
	if raised_ids.size() != 1 or raised_ids[0] != "inventory":
		host.queue_free()
		return "Expected raised signal with 'inventory', got %s" % str(raised_ids)

	# Dragging by header bar moves window and clamps to viewport
	var header: PanelContainer = win_a.get_header_bar()
	if header == null:
		host.queue_free()
		return "FloatingWindowFrame must expose its header bar"
	header.gui_input.emit(_make_mouse_button(Vector2(120, 110), true))
	header.gui_input.emit(_make_mouse_motion(Vector2(220, 160)))
	header.gui_input.emit(_make_mouse_button(Vector2(220, 160), false))
	if win_a.position != Vector2(200, 150):
		host.queue_free()
		return "Dragging FloatingWindowFrame header should move it to (200, 150); got %s" % str(win_a.position)
	if moved_positions.is_empty():
		host.queue_free()
		return "Dragging FloatingWindowFrame must emit position_changed"

	# Close button emits close_requested
	var close_btn: Button = win_a.get_close_button()
	if close_btn == null:
		host.queue_free()
		return "FloatingWindowFrame must provide a close button"
	close_btn.pressed.emit()
	if closed_ids.size() != 1 or closed_ids[0] != "inventory":
		host.queue_free()
		return "Close button must emit close_requested('inventory'), got %s" % str(closed_ids)

	# Title update & reset
	win_a.set_title("Backpack")
	if win_a.window_title != "Backpack":
		host.queue_free()
		return "set_title() must update window_title"
	win_a.reset_to_default()
	if win_a.position != Vector2(100, 100):
		host.queue_free()
		return "reset_to_default() should restore FloatingWindowFrame default_position"

	host.queue_free()
	return "OK"


func _cleanup_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_04_widget_layout_store_persistence_corrupt_fallback_and_reset(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	_cleanup_file(TEST_LAYOUT_CORRUPT_PATH)

	# 1. Missing file falls back safely to registered defaults
	var store: RefCounted = WidgetLayoutStore.new(TEST_LAYOUT_PATH)
	store.register_default("vitals", Vector2(10, 10), true)
	store.register_default("minimap", Vector2(1040, 10), true)
	store.register_default("action_log", Vector2(10, 520), true)

	if store.load_from_disk():
		return "load_from_disk() should return false when file does not exist"
	if not store.is_widget_locked():
		return "Widget Lock should default to true"
	if store.get_widget_position("vitals") != Vector2(10, 10):
		return "Default position mismatch for vitals"

	# 2. Mutate, save, and reload in a fresh store instance
	store.set_widget_locked(false)
	store.set_widget_position("vitals", Vector2(128, 64))
	store.set_widget_visible("minimap", false)
	if not store.save_to_disk():
		return "save_to_disk() failed"

	var reloaded: RefCounted = WidgetLayoutStore.new(TEST_LAYOUT_PATH)
	reloaded.register_default("vitals", Vector2(10, 10), true)
	reloaded.register_default("minimap", Vector2(1040, 10), true)
	reloaded.register_default("action_log", Vector2(10, 520), true)
	if not reloaded.load_from_disk():
		_cleanup_file(TEST_LAYOUT_PATH)
		return "load_from_disk() should succeed for saved layout file"
	if reloaded.is_widget_locked():
		_cleanup_file(TEST_LAYOUT_PATH)
		return "Expected widget_lock=false after reload"
	if reloaded.get_widget_position("vitals") != Vector2(128, 64):
		_cleanup_file(TEST_LAYOUT_PATH)
		return "Expected vitals position (128, 64) after reload, got %s" % str(reloaded.get_widget_position("vitals"))
	if reloaded.is_widget_visible("minimap"):
		_cleanup_file(TEST_LAYOUT_PATH)
		return "Expected minimap visible=false after reload"
	if not reloaded.is_widget_visible("action_log") or reloaded.get_widget_position("action_log") != Vector2(10, 520):
		_cleanup_file(TEST_LAYOUT_PATH)
		return "Expected unchanged action_log to preserve default position and visibility"

	# 3. Apply loaded layout directly to a live HudWidgetFrame
	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)
	var vitals_w: PanelContainer = HudWidgetFrame.new()
	vitals_w.setup("vitals", "Vitals", Vector2(10, 10), Vector2(180, 60))
	host.add_child(vitals_w)
	vitals_w.size = Vector2(180, 60)
	reloaded.apply_to_widget(vitals_w)
	if vitals_w.position != Vector2(128, 64) or vitals_w.is_locked:
		host.queue_free()
		_cleanup_file(TEST_LAYOUT_PATH)
		return "apply_to_widget() must apply persisted position and lock state"
	host.queue_free()

	# 4. Corrupt JSON file falls back safely to defaults
	var f: FileAccess = FileAccess.open(TEST_LAYOUT_CORRUPT_PATH, FileAccess.WRITE)
	if f == null:
		_cleanup_file(TEST_LAYOUT_PATH)
		return "Could not create corrupt layout test file"
	f.store_string("{corrupt_json:::[")
	f.close()

	var corrupt_store: RefCounted = WidgetLayoutStore.new(TEST_LAYOUT_CORRUPT_PATH)
	corrupt_store.register_default("vitals", Vector2(10, 10), true)
	if corrupt_store.load_from_disk():
		_cleanup_file(TEST_LAYOUT_PATH)
		_cleanup_file(TEST_LAYOUT_CORRUPT_PATH)
		return "load_from_disk() should return false for corrupt JSON"
	if corrupt_store.get_widget_position("vitals") != Vector2(10, 10) or not corrupt_store.is_widget_locked():
		_cleanup_file(TEST_LAYOUT_PATH)
		_cleanup_file(TEST_LAYOUT_CORRUPT_PATH)
		return "Corrupt JSON fallback must preserve defaults and widget_lock=true"

	# 5. Reset to defaults restores everything
	reloaded.reset_to_defaults()
	if not reloaded.is_widget_locked():
		_cleanup_file(TEST_LAYOUT_PATH)
		_cleanup_file(TEST_LAYOUT_CORRUPT_PATH)
		return "reset_to_defaults() should restore widget_lock=true"
	if reloaded.get_widget_position("vitals") != Vector2(10, 10) or not reloaded.is_widget_visible("minimap"):
		_cleanup_file(TEST_LAYOUT_PATH)
		_cleanup_file(TEST_LAYOUT_CORRUPT_PATH)
		return "reset_to_defaults() should restore default widget positions and visibility"

	_cleanup_file(TEST_LAYOUT_PATH)
	_cleanup_file(TEST_LAYOUT_CORRUPT_PATH)
	return "OK"


func test_05_widget_manager_toggles_lock_reset_and_persists(tree: SceneTree) -> String:
	_cleanup_file(TEST_MANAGER_LAYOUT_PATH)

	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)

	var vitals: PanelContainer = HudWidgetFrame.new()
	vitals.setup("vitals", "Vitals", Vector2(12, 12), Vector2(200, 70))
	host.add_child(vitals)
	vitals.size = Vector2(200, 70)

	var minimap: PanelContainer = HudWidgetFrame.new()
	minimap.setup("minimap", "Minimap", Vector2(1020, 12), Vector2(220, 180))
	host.add_child(minimap)
	minimap.size = Vector2(220, 180)

	var store: RefCounted = WidgetLayoutStore.new(TEST_MANAGER_LAYOUT_PATH)
	var manager: PanelContainer = WidgetManagerWindow.new()
	manager.setup_manager(store, [vitals, minimap], Vector2(460, 140))
	host.add_child(manager)

	var reg_ids: Array[String] = manager.get_registered_widget_ids()
	if not reg_ids.has("vitals") or not reg_ids.has("minimap"):
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "WidgetManagerWindow should list registered HUD Widgets, got %s" % str(reg_ids)

	var vis_events: Array[Dictionary] = []
	var lock_events: Array[bool] = []
	var reset_count: Array[int] = [0]
	var close_events: Array[String] = []
	manager.widget_visibility_toggled.connect(func(wid: String, vis: bool) -> void: vis_events.append({"id": wid, "vis": vis}))
	manager.widget_lock_toggled.connect(func(locked: bool) -> void: lock_events.append(locked))
	manager.layout_reset_requested.connect(func() -> void: reset_count[0] += 1)
	manager.close_requested.connect(func(wid: String) -> void: close_events.append(wid))

	# 1. Toggle minimap visibility OFF via manager UI toggle
	var minimap_toggle: BaseButton = manager.get_widget_toggle_button("minimap")
	if minimap_toggle == null:
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "WidgetManagerWindow missing visibility toggle button for minimap"
	minimap_toggle.button_pressed = false
	minimap_toggle.toggled.emit(false)
	if minimap.visible:
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Toggling minimap OFF in Widget Manager must hide the minimap HUD Widget"
	if vis_events.is_empty() or vis_events[0]["id"] != "minimap" or bool(vis_events[0]["vis"]):
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Expected widget_visibility_toggled('minimap', false)"

	# 2. Toggle Widget Lock OFF via manager UI toggle
	var lock_toggle: BaseButton = manager.get_lock_toggle_button()
	if lock_toggle == null:
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "WidgetManagerWindow missing Widget Lock toggle button"
	lock_toggle.button_pressed = false
	lock_toggle.toggled.emit(false)
	if vitals.is_locked or minimap.is_locked:
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Toggling Widget Lock OFF must unlock all registered HUD Widgets"
	if lock_events.is_empty() or lock_events[0]:
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Expected widget_lock_toggled(false)"

	# 3. Drag vitals while unlocked and confirm manager persisted position, visibility & lock to disk
	vitals._gui_input(_make_mouse_button(Vector2(40, 30), true))
	vitals._gui_input(_make_mouse_motion(Vector2(240, 130)))
	vitals._gui_input(_make_mouse_button(Vector2(240, 130), false))
	if vitals.position != Vector2(212, 112):
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Expected vitals dragged to (212, 112), got %s" % str(vitals.position)

	var verify_store: RefCounted = WidgetLayoutStore.new(TEST_MANAGER_LAYOUT_PATH)
	verify_store.register_default("vitals", Vector2(12, 12), true)
	verify_store.register_default("minimap", Vector2(1020, 12), true)
	if not verify_store.load_from_disk():
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Widget Manager changes should have been persisted to disk"
	if verify_store.get_widget_position("vitals") != Vector2(212, 112):
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Persisted vitals position mismatch: got %s" % str(verify_store.get_widget_position("vitals"))
	if verify_store.is_widget_visible("minimap") or verify_store.is_widget_locked():
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Persisted minimap visibility or widget_lock mismatch"

	# 4. Reset Default Layout restores positions, visibility, and lock=true
	var reset_btn: Button = manager.get_reset_button()
	if reset_btn == null:
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "WidgetManagerWindow missing Reset Default Layout button"
	reset_btn.pressed.emit()
	if vitals.position != Vector2(12, 12) or not minimap.visible or not vitals.is_locked or not minimap.is_locked:
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Reset Default Layout must restore default positions, visibility, and Widget Lock ON"
	if reset_count[0] != 1:
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "Expected layout_reset_requested to fire once"

	# 5. Close button emits close_requested('widget_manager')
	manager.get_close_button().pressed.emit()
	if close_events.size() != 1 or close_events[0] != "widget_manager":
		host.queue_free()
		_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
		return "WidgetManagerWindow close button must emit close_requested('widget_manager')"

	host.queue_free()
	_cleanup_file(TEST_MANAGER_LAYOUT_PATH)
	return "OK"
