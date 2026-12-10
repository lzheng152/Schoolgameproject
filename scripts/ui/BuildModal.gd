extends Control

## Build Menu Floating Window (B): displays all 10 data-driven buildables, live material
## requirements/affordability, and launches keyboard/mouse tile placement preview mode.

signal close_requested
signal placement_mode_requested(structure_id: String)

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")
const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")

const STRUCTURE_ORDER: Array[String] = [
	"wood_floor",
	"wood_wall",
	"door",
	"storage_chest",
	"bed",
	"cooking_station",
	"workbench",
	"sawmill",
	"furnace",
	"anvil",
]

var _session: Object = null
var _structures_cache: Array[Dictionary] = []
var _selected_index: int = 0

var _window_frame: PanelContainer = null
var _build_list: ItemList = null
var _inspector_label: Label = null
var _place_button: Button = null
var _close_button: Button = null
var _footer_label: Label = null
var _last_summary_text: String = ""


func _ready() -> void:
	_build_ui()


func get_window_frame() -> PanelContainer:
	return _window_frame


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_window_frame = FloatingWindowFrameScript.new()
	var root_vbox: VBoxContainer = _window_frame.setup(
		"build",
		"Homestead Build Menu (10 Structures)",
		Vector2(240, 96),
		Vector2(780, 480)
	)
	_window_frame.close_requested.connect(func(_wid: String) -> void: close_requested.emit())
	_window_frame.raised.connect(func(_wid: String) -> void: move_to_front())
	add_child(_window_frame)

	_close_button = _window_frame.get_close_button()
	if _close_button != null:
		_close_button.name = "CloseBuildButton"
		_close_button.owner = self
		_close_button.unique_name_in_owner = true

	# 2-column body: Buildable List | Blueprint Inspector
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_vbox.add_child(body)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	body.add_child(left_col)

	var list_hdr: Label = Label.new()
	list_hdr.text = "STRUCTURES & STATIONS"
	MinimalistTheme.style_label(list_hdr, 12, "accent")
	left_col.add_child(list_hdr)

	_build_list = ItemList.new()
	_build_list.name = "BuildList"
	_build_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_list.allow_reselect = true
	_build_list.add_theme_stylebox_override("panel", MinimalistTheme.make_slot_style(false))
	_build_list.add_theme_stylebox_override("focus", MinimalistTheme.make_slot_style(true))
	_build_list.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT)
	_build_list.add_theme_color_override("font_selected_color", MinimalistTheme.COLOR_ACCENT)
	_build_list.add_theme_font_size_override("font_size", 12)
	_build_list.item_selected.connect(_on_item_selected)
	_build_list.item_activated.connect(_on_item_activated)
	left_col.add_child(_build_list)
	_build_list.owner = self
	_build_list.unique_name_in_owner = true

	body.add_child(VSeparator.new())

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(330, 0)
	right_col.add_theme_constant_override("separation", 8)
	body.add_child(right_col)

	var insp_hdr: Label = Label.new()
	insp_hdr.text = "BLUEPRINT DETAILS"
	MinimalistTheme.style_label(insp_hdr, 12, "accent")
	right_col.add_child(insp_hdr)

	var insp_panel: PanelContainer = PanelContainer.new()
	insp_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_panel.add_theme_stylebox_override("panel", MinimalistTheme.make_slot_style(false))
	right_col.add_child(insp_panel)

	var insp_margin: MarginContainer = MarginContainer.new()
	insp_margin.add_theme_constant_override("margin_left", 10)
	insp_margin.add_theme_constant_override("margin_top", 10)
	insp_margin.add_theme_constant_override("margin_right", 10)
	insp_margin.add_theme_constant_override("margin_bottom", 10)
	insp_panel.add_child(insp_margin)

	_inspector_label = Label.new()
	_inspector_label.name = "BuildInspectorText"
	_inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_inspector_label, 12, "text")
	insp_margin.add_child(_inspector_label)
	_inspector_label.owner = self
	_inspector_label.unique_name_in_owner = true

	_place_button = Button.new()
	_place_button.name = "SelectBuildButton"
	_place_button.text = "Place on Map [Enter]"
	_place_button.custom_minimum_size = Vector2(0, 34)
	MinimalistTheme.style_button(_place_button, true)
	_place_button.pressed.connect(confirm_selected)
	right_col.add_child(_place_button)
	_place_button.owner = self
	_place_button.unique_name_in_owner = true

	root_vbox.add_child(HSeparator.new())

	_footer_label = Label.new()
	_footer_label.text = "Up/Down: Select  |  Enter / Double-Click: Preview & Place on Map  |  B / Esc: Close"
	MinimalistTheme.style_label(_footer_label, 11, "text_muted")
	root_vbox.add_child(_footer_label)


func refresh_from_session(session: Object) -> void:
	_session = session
	if _session == null or _build_list == null:
		return

	var reg: Object = _session.get_registry()
	var all_defs: Dictionary = reg.get_structures()
	_structures_cache.clear()
	_build_list.clear()
	var lines: PackedStringArray = PackedStringArray()

	for sid: String in STRUCTURE_ORDER:
		if not all_defs.has(sid):
			continue
		var def: Dictionary = all_defs[sid] as Dictionary
		_structures_cache.append(def)
		var affordable: bool = _can_afford(def)
		var tag: String = "[Ready]" if affordable else "[Need Mats]"
		var row_text: String = "%s  —  %s  %s" % [
			String(def.get("display_name", sid)),
			_format_costs_short(def),
			tag,
		]
		var idx: int = _build_list.add_item(row_text)
		_build_list.set_item_custom_fg_color(idx, Color(0.76, 0.94, 0.72, 1.0) if affordable else Color(0.86, 0.66, 0.60, 1.0))
		lines.append(row_text)

	if _structures_cache.is_empty():
		_selected_index = -1
	else:
		_selected_index = clampi(_selected_index, 0, _structures_cache.size() - 1)
		_build_list.select(_selected_index)

	_update_inspector()
	_last_summary_text = "\n".join(lines)


func get_summary_text() -> String:
	return _last_summary_text


func select_index(idx: int) -> void:
	if idx < 0 or idx >= _structures_cache.size():
		return
	_selected_index = idx
	_build_list.select(idx)
	_update_inspector()


func select_structure_id(structure_id: String) -> bool:
	for i: int in range(_structures_cache.size()):
		if String(_structures_cache[i].get("id", "")) == structure_id:
			select_index(i)
			return true
	return false


func confirm_selected() -> void:
	if _selected_index < 0 or _selected_index >= _structures_cache.size():
		return
	var sid: String = String(_structures_cache[_selected_index].get("id", ""))
	if not sid.is_empty():
		placement_mode_requested.emit(sid)


func handle_modal_key_event(event: InputEvent) -> bool:
	if not visible or _session == null:
		return false
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		if not _structures_cache.is_empty():
			select_index(maxi(0, _selected_index - 1))
		return true
	if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		if not _structures_cache.is_empty():
			select_index(mini(_structures_cache.size() - 1, _selected_index + 1))
		return true
	if event.is_action_pressed("ui_accept"):
		confirm_selected()
		return true
	return false


func _on_item_selected(index: int) -> void:
	_selected_index = index
	_update_inspector()


func _on_item_activated(index: int) -> void:
	_selected_index = index
	confirm_selected()


func _can_afford(def: Dictionary) -> bool:
	if _session == null:
		return false
	var costs: Variant = def.get("costs", [])
	if costs is Array:
		for c: Variant in (costs as Array):
			if c is Dictionary:
				var cd: Dictionary = c as Dictionary
				if not bool(_session.has_item(String(cd.get("base_type_id", "")), String(cd.get("material_id", "")), int(cd.get("count", 1)))):
					return false
	return true


func _format_costs_short(def: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var costs: Variant = def.get("costs", [])
	if costs is Array:
		for c: Variant in (costs as Array):
			if c is Dictionary:
				var cd: Dictionary = c as Dictionary
				parts.append("%dx %s" % [int(cd.get("count", 1)), String(cd.get("label", cd.get("base_type_id", "")))])
	return ", ".join(parts)


func _update_inspector() -> void:
	if _inspector_label == null:
		return
	if _selected_index < 0 or _selected_index >= _structures_cache.size():
		_inspector_label.text = "Select a structure to inspect its blueprint."
		_place_button.disabled = true
		return

	var def: Dictionary = _structures_cache[_selected_index]
	var lines: PackedStringArray = PackedStringArray()
	lines.append(String(def.get("display_name", "")))
	lines.append("Category: %s  |  Layer: %s" % [
		String(def.get("category", "structural")).capitalize(),
		String(def.get("layer", "object")).capitalize(),
	])
	lines.append("Walkable: %s  |  Behavior: %s" % [
		"Yes" if bool(def.get("walkable", false)) else "No (Blocks movement)",
		String(def.get("interactive", "none")).replace("_", " ").capitalize(),
	])
	lines.append("Build Cost: %d turns, %d Stamina" % [int(def.get("turns", 2)), int(def.get("stamina_cost", 2))])
	lines.append("")
	lines.append("Materials:")
	var costs: Variant = def.get("costs", [])
	if costs is Array:
		for c: Variant in (costs as Array):
			if c is Dictionary:
				var cd: Dictionary = c as Dictionary
				var need: int = int(cd.get("count", 1))
				var have: int = int(_session.get_item_count(String(cd.get("base_type_id", "")), String(cd.get("material_id", ""))))
				var status: String = "OK" if have >= need else "MISSING"
				lines.append("  - %s: %d / %d [%s]" % [String(cd.get("label", "")), have, need, status])
	lines.append("")
	lines.append(String(def.get("description", "")))

	_inspector_label.text = "\n".join(lines)
	_place_button.disabled = false
