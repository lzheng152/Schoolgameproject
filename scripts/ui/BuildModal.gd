extends Control

## Build Menu modal (B): displays all 10 data-driven buildables, live material
## requirements/affordability, and launches keyboard/mouse tile placement preview mode.

signal close_requested
signal placement_mode_requested(structure_id: String)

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

var _build_list: ItemList = null
var _inspector_label: Label = null
var _place_button: Button = null
var _close_button: Button = null
var _footer_label: Label = null
var _last_summary_text: String = ""


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.03, 0.05, 0.07, 0.72)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(920, 540)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.16, 0.98)
	style.border_color = Color(0.62, 0.74, 0.48, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(root_vbox)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(header)

	var title_lbl: Label = Label.new()
	title_lbl.text = "Homestead Build Menu (10 Structures)"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.76, 1.0))
	header.add_child(title_lbl)

	_close_button = Button.new()
	_close_button.name = "CloseBuildButton"
	_close_button.text = "Close [B / Esc]"
	_close_button.custom_minimum_size = Vector2(130, 32)
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(_close_button)
	_close_button.owner = self
	_close_button.unique_name_in_owner = true

	root_vbox.add_child(HSeparator.new())

	# 2-column body: Buildable List | Blueprint Inspector
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root_vbox.add_child(body)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	body.add_child(left_col)

	var list_hdr: Label = Label.new()
	list_hdr.text = "STRUCTURES & STATIONS"
	list_hdr.add_theme_font_size_override("font_size", 14)
	list_hdr.add_theme_color_override("font_color", Color(0.76, 0.90, 0.68, 1.0))
	left_col.add_child(list_hdr)

	_build_list = ItemList.new()
	_build_list.name = "BuildList"
	_build_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_list.allow_reselect = true
	_build_list.item_selected.connect(_on_item_selected)
	_build_list.item_activated.connect(_on_item_activated)
	left_col.add_child(_build_list)
	_build_list.owner = self
	_build_list.unique_name_in_owner = true

	body.add_child(VSeparator.new())

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(380, 0)
	right_col.add_theme_constant_override("separation", 10)
	body.add_child(right_col)

	var insp_hdr: Label = Label.new()
	insp_hdr.text = "BLUEPRINT DETAILS"
	insp_hdr.add_theme_font_size_override("font_size", 14)
	insp_hdr.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62, 1.0))
	right_col.add_child(insp_hdr)

	var insp_panel: PanelContainer = PanelContainer.new()
	insp_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var insp_style: StyleBoxFlat = StyleBoxFlat.new()
	insp_style.bg_color = Color(0.08, 0.10, 0.13, 0.95)
	insp_style.border_color = Color(0.30, 0.38, 0.42, 0.8)
	insp_style.set_border_width_all(1)
	insp_style.set_corner_radius_all(4)
	insp_panel.add_theme_stylebox_override("panel", insp_style)
	right_col.add_child(insp_panel)

	var insp_margin: MarginContainer = MarginContainer.new()
	insp_margin.add_theme_constant_override("margin_left", 12)
	insp_margin.add_theme_constant_override("margin_top", 12)
	insp_margin.add_theme_constant_override("margin_right", 12)
	insp_margin.add_theme_constant_override("margin_bottom", 12)
	insp_panel.add_child(insp_margin)

	_inspector_label = Label.new()
	_inspector_label.name = "BuildInspectorText"
	_inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_label.add_theme_font_size_override("font_size", 13)
	insp_margin.add_child(_inspector_label)
	_inspector_label.owner = self
	_inspector_label.unique_name_in_owner = true

	_place_button = Button.new()
	_place_button.name = "SelectBuildButton"
	_place_button.text = "Place on Map [Enter]"
	_place_button.custom_minimum_size = Vector2(0, 38)
	_place_button.pressed.connect(confirm_selected)
	right_col.add_child(_place_button)
	_place_button.owner = self
	_place_button.unique_name_in_owner = true

	root_vbox.add_child(HSeparator.new())

	_footer_label = Label.new()
	_footer_label.text = "Up/Down: Select  |  Enter / Double-Click: Preview & Place on Map  |  B / Esc: Close"
	_footer_label.add_theme_font_size_override("font_size", 12)
	_footer_label.add_theme_color_override("font_color", Color(0.72, 0.82, 0.84, 1.0))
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
