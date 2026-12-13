extends Control

## Non-blocking Minimalist Edge Dungeon Clear Floating Window.
## Displays the cleared Dungeon name, rolled Class Set name, each awarded item,
## and total clear count without ending the run.

signal close_requested

const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")
const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

const DEFAULT_WINDOW_POS: Vector2 = Vector2(360, 140)
const DEFAULT_WINDOW_SIZE: Vector2 = Vector2(420, 340)

var _window_frame: PanelContainer = null
var _dungeon_label: Label = null
var _set_label: Label = null
var _items_box: VBoxContainer = null
var _clear_count_label: Label = null
var _continue_button: Button = null
var _last_state: Dictionary = {}


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_window_frame = FloatingWindowFrameScript.new()
	var content: VBoxContainer = _window_frame.setup(
		"dungeon_clear",
		"Dungeon Cleared!",
		DEFAULT_WINDOW_POS,
		DEFAULT_WINDOW_SIZE
	)
	_window_frame.close_requested.connect(func(_id: String) -> void: close_requested.emit())
	_window_frame.raised.connect(func(_id: String) -> void: move_to_front())
	add_child(_window_frame)

	_dungeon_label = Label.new()
	_dungeon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_dungeon_label, 14, "accent")
	content.add_child(_dungeon_label)

	_set_label = Label.new()
	_set_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_set_label, 12, "text")
	content.add_child(_set_label)

	var sep_top: HSeparator = HSeparator.new()
	content.add_child(sep_top)

	var items_hdr: Label = Label.new()
	items_hdr.text = "CLASS SET REWARDS"
	MinimalistTheme.style_label(items_hdr, 11, "accent")
	content.add_child(items_hdr)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 4)
	content.add_child(_items_box)

	var sep_bottom: HSeparator = HSeparator.new()
	content.add_child(sep_bottom)

	_clear_count_label = Label.new()
	MinimalistTheme.style_label(_clear_count_label, 11, "accent")
	content.add_child(_clear_count_label)

	_continue_button = Button.new()
	_continue_button.text = "Continue Adventure"
	_continue_button.custom_minimum_size = Vector2(0, 32)
	MinimalistTheme.style_button(_continue_button, true)
	_continue_button.pressed.connect(func() -> void: close_requested.emit())
	content.add_child(_continue_button)


func get_window_frame() -> PanelContainer:
	return _window_frame


func get_continue_button() -> Button:
	return _continue_button


func get_state() -> Dictionary:
	return _last_state.duplicate(true)


func show_summary(summary: Dictionary) -> void:
	if _window_frame == null:
		_build_ui()
	var dungeon_name: String = String(summary.get("dungeon_name", "Underground Cavern"))
	var set_name: String = String(summary.get("set_name", "Class Set"))
	var class_name_str: String = String(summary.get("class_name", ""))
	var clear_count: int = maxi(1, int(summary.get("clear_count", 1)))
	var items_var: Variant = summary.get("items", [])

	_dungeon_label.text = "%s Conquered" % dungeon_name
	_set_label.text = "Claimed %s (%s)" % [set_name, class_name_str] if not class_name_str.is_empty() else "Claimed %s" % set_name

	for child: Node in _items_box.get_children():
		child.queue_free()

	var item_lines: PackedStringArray = PackedStringArray()
	if items_var is Array:
		for it_var: Variant in (items_var as Array):
			if not (it_var is Dictionary):
				continue
			var it: Dictionary = it_var as Dictionary
			var dname: String = String(it.get("display_name", "Item"))
			var cnt: int = int(it.get("count", 1))
			var line: String = "• %s%s" % [dname, " ×%d" % cnt if cnt > 1 else ""]
			item_lines.append(line)
			var lbl: Label = Label.new()
			lbl.text = line
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			MinimalistTheme.style_label(lbl, 11, "text")
			_items_box.add_child(lbl)

	_clear_count_label.text = "%s — Cleared ×%d" % [dungeon_name, clear_count]
	var body_text: String = "%s\n%s\n%s\n%s" % [
		_dungeon_label.text,
		_set_label.text,
		"\n".join(item_lines),
		_clear_count_label.text,
	]
	_last_state = {
		"dungeon_name": dungeon_name,
		"set_name": set_name,
		"class_name": class_name_str,
		"clear_count": clear_count,
		"item_count": item_lines.size(),
		"body_text": body_text,
	}


func handle_modal_key_event(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and (kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER or kev.keycode == KEY_SPACE):
			close_requested.emit()
			return true
	return false
