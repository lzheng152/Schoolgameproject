extends Control

## Crafting & Nutrition Cooking modal (C): supports keyboard and mouse selection of
## all 15 material recipes across 5 stations + hand-crafting, and 3-slot ingredient cooking
## with live stat/quality/nutrition preview tooltips and SFX.

signal close_requested
signal session_changed(sfx_name: String)

const CraftingSystemScript := preload("res://scripts/sim/CraftingSystem.gd")
const CookingSystemScript := preload("res://scripts/sim/CookingSystem.gd")

var _session: Object = null
var _active_tab: String = "craft"

# Crafting state
var _recipes_cache: Array[Dictionary] = []
var _selected_recipe_idx: int = 0
var _selected_material_id: String = ""
var _allowed_materials_cache: Array[String] = []

# Cooking state
var _selected_ingredients: Array[String] = []
var _selected_ing_list_idx: int = 0

# Shared UI
var _tab_craft_btn: Button = null
var _tab_cook_btn: Button = null
var _stations_label: Label = null
var _close_button: Button = null
var _footer_status_label: Label = null
var _last_summary_text: String = ""

# Crafting UI
var _craft_container: HBoxContainer = null
var _recipe_list: ItemList = null
var _material_option: OptionButton = null
var _craft_button: Button = null
var _craft_preview_label: Label = null

# Cooking UI
var _cook_container: HBoxContainer = null
var _ingredient_list: ItemList = null
var _add_ing_button: Button = null
var _slot_buttons: Array[Button] = []
var _clear_slots_button: Button = null
var _cook_button: Button = null
var _cook_preview_label: Label = null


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
	panel.custom_minimum_size = Vector2(1040, 590)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.16, 0.98)
	style.border_color = Color(0.72, 0.62, 0.42, 0.92)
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
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header)

	var title_lbl: Label = Label.new()
	title_lbl.text = "Crafting & Nutrition Cooking"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.80, 1.0))
	header.add_child(title_lbl)

	_tab_craft_btn = Button.new()
	_tab_craft_btn.name = "CraftTabButton"
	_tab_craft_btn.text = "[1] Crafting (15)"
	_tab_craft_btn.custom_minimum_size = Vector2(145, 32)
	_tab_craft_btn.pressed.connect(func() -> void: set_active_tab("craft"))
	header.add_child(_tab_craft_btn)

	_tab_cook_btn = Button.new()
	_tab_cook_btn.name = "CookTabButton"
	_tab_cook_btn.text = "[2] Cooking (3-Slot)"
	_tab_cook_btn.custom_minimum_size = Vector2(160, 32)
	_tab_cook_btn.pressed.connect(func() -> void: set_active_tab("cook"))
	header.add_child(_tab_cook_btn)

	_close_button = Button.new()
	_close_button.name = "CloseCraftingButton"
	_close_button.text = "Close [C / Esc]"
	_close_button.custom_minimum_size = Vector2(130, 32)
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(_close_button)

	_stations_label = Label.new()
	_stations_label.add_theme_font_size_override("font_size", 13)
	_stations_label.add_theme_color_override("font_color", Color(0.68, 0.88, 0.74, 1.0))
	_stations_label.text = "Nearby Stations: Hand-Craft"
	root_vbox.add_child(_stations_label)

	root_vbox.add_child(HSeparator.new())

	# Body Stack (Crafting Tab vs Cooking Tab)
	var body_stack: Control = Control.new()
	body_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(body_stack)

	_build_craft_tab(body_stack)
	_build_cook_tab(body_stack)

	root_vbox.add_child(HSeparator.new())

	# Footer
	var footer: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(footer)

	_footer_status_label = Label.new()
	_footer_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_status_label.add_theme_font_size_override("font_size", 13)
	_footer_status_label.add_theme_color_override("font_color", Color(0.94, 0.88, 0.65, 1.0))
	footer.add_child(_footer_status_label)

	var keys_lbl: Label = Label.new()
	keys_lbl.text = "Tab/1/2: Mode  |  Up/Down: Select  |  Left/Right: Material  |  Enter: Craft/Add  |  C/Esc: Close"
	keys_lbl.add_theme_font_size_override("font_size", 12)
	keys_lbl.add_theme_color_override("font_color", Color(0.72, 0.80, 0.84, 1.0))
	footer.add_child(keys_lbl)

	_apply_tab_visibility()


func _build_craft_tab(parent: Control) -> void:
	_craft_container = HBoxContainer.new()
	_craft_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_craft_container.add_theme_constant_override("separation", 16)
	parent.add_child(_craft_container)

	# Left: Recipe List + Material Selector + Craft Button
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	_craft_container.add_child(left_col)

	var rec_hdr: Label = Label.new()
	rec_hdr.text = "RECIPES (HAND + 4 CRAFTING STATIONS)"
	rec_hdr.add_theme_font_size_override("font_size", 14)
	rec_hdr.add_theme_color_override("font_color", Color(0.76, 0.88, 0.96, 1.0))
	left_col.add_child(rec_hdr)

	_recipe_list = ItemList.new()
	_recipe_list.name = "RecipeList"
	_recipe_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_recipe_list.allow_reselect = true
	_recipe_list.item_selected.connect(_on_recipe_selected)
	_recipe_list.item_activated.connect(_on_recipe_activated)
	left_col.add_child(_recipe_list)

	var mat_row: HBoxContainer = HBoxContainer.new()
	mat_row.add_theme_constant_override("separation", 8)
	left_col.add_child(mat_row)

	var mat_lbl: Label = Label.new()
	mat_lbl.text = "Material:"
	mat_lbl.add_theme_font_size_override("font_size", 13)
	mat_row.add_child(mat_lbl)

	_material_option = OptionButton.new()
	_material_option.name = "MaterialOption"
	_material_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_material_option.item_selected.connect(_on_material_selected)
	mat_row.add_child(_material_option)

	_craft_button = Button.new()
	_craft_button.name = "CraftButton"
	_craft_button.text = "Craft Item [Enter]"
	_craft_button.custom_minimum_size = Vector2(180, 34)
	_craft_button.pressed.connect(func() -> void: craft_selected())
	mat_row.add_child(_craft_button)

	_craft_container.add_child(VSeparator.new())

	# Right: Recipe Preview Tooltip Panel
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(410, 0)
	right_col.add_theme_constant_override("separation", 8)
	_craft_container.add_child(right_col)

	var prev_hdr: Label = Label.new()
	prev_hdr.text = "RECIPE & QUALITY PREVIEW"
	prev_hdr.add_theme_font_size_override("font_size", 14)
	prev_hdr.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62, 1.0))
	right_col.add_child(prev_hdr)

	var prev_panel: PanelContainer = _make_preview_panel()
	right_col.add_child(prev_panel)

	var pm: MarginContainer = MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 12)
	pm.add_theme_constant_override("margin_top", 10)
	pm.add_theme_constant_override("margin_right", 12)
	pm.add_theme_constant_override("margin_bottom", 10)
	prev_panel.add_child(pm)

	_craft_preview_label = Label.new()
	_craft_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_craft_preview_label.add_theme_font_size_override("font_size", 13)
	pm.add_child(_craft_preview_label)


func _build_cook_tab(parent: Control) -> void:
	_cook_container = HBoxContainer.new()
	_cook_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cook_container.add_theme_constant_override("separation", 16)
	parent.add_child(_cook_container)

	# Left: 7 Ingredients list
	var ing_col: VBoxContainer = VBoxContainer.new()
	ing_col.custom_minimum_size = Vector2(310, 0)
	ing_col.add_theme_constant_override("separation", 8)
	_cook_container.add_child(ing_col)

	var ing_hdr: Label = Label.new()
	ing_hdr.text = "INGREDIENTS (7 TYPES)"
	ing_hdr.add_theme_font_size_override("font_size", 14)
	ing_hdr.add_theme_color_override("font_color", Color(0.76, 0.92, 0.72, 1.0))
	ing_col.add_child(ing_hdr)

	_ingredient_list = ItemList.new()
	_ingredient_list.name = "IngredientList"
	_ingredient_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ingredient_list.allow_reselect = true
	_ingredient_list.item_selected.connect(func(idx: int) -> void: _selected_ing_list_idx = idx)
	_ingredient_list.item_activated.connect(_on_ingredient_activated)
	ing_col.add_child(_ingredient_list)

	_add_ing_button = Button.new()
	_add_ing_button.name = "AddIngredientButton"
	_add_ing_button.text = "Add to Cooking Pot [Enter]"
	_add_ing_button.pressed.connect(_on_add_selected_ingredient)
	ing_col.add_child(_add_ing_button)

	_cook_container.add_child(VSeparator.new())

	# Middle: 3 Cooking Slots + Cook Button
	var pot_col: VBoxContainer = VBoxContainer.new()
	pot_col.custom_minimum_size = Vector2(240, 0)
	pot_col.add_theme_constant_override("separation", 10)
	_cook_container.add_child(pot_col)

	var pot_hdr: Label = Label.new()
	pot_hdr.text = "COOKING POT (1-3 SLOTS)"
	pot_hdr.add_theme_font_size_override("font_size", 14)
	pot_hdr.add_theme_color_override("font_color", Color(0.95, 0.80, 0.56, 1.0))
	pot_col.add_child(pot_hdr)

	_slot_buttons.clear()
	for i: int in range(3):
		var sbtn: Button = Button.new()
		sbtn.name = "CookSlotButton%d" % (i + 1)
		sbtn.text = "Slot %d: (Empty)" % (i + 1)
		sbtn.custom_minimum_size = Vector2(0, 44)
		sbtn.pressed.connect(func() -> void: clear_cooking_slot(i))
		pot_col.add_child(sbtn)
		_slot_buttons.append(sbtn)

	var slot_hint: Label = Label.new()
	slot_hint.text = "Click a filled slot to remove it."
	slot_hint.add_theme_font_size_override("font_size", 12)
	slot_hint.add_theme_color_override("font_color", Color(0.70, 0.76, 0.80, 1.0))
	pot_col.add_child(slot_hint)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pot_col.add_child(spacer)

	_clear_slots_button = Button.new()
	_clear_slots_button.name = "ClearSlotsButton"
	_clear_slots_button.text = "Clear Pot [X]"
	_clear_slots_button.pressed.connect(_clear_all_slots)
	pot_col.add_child(_clear_slots_button)

	_cook_button = Button.new()
	_cook_button.name = "CookMealButton"
	_cook_button.text = "Cook Meal (5t, 2 Sta)"
	_cook_button.custom_minimum_size = Vector2(0, 40)
	_cook_button.pressed.connect(func() -> void: cook_selected())
	pot_col.add_child(_cook_button)

	_cook_container.add_child(VSeparator.new())

	# Right: Meal Nutrition Preview
	var mprev_col: VBoxContainer = VBoxContainer.new()
	mprev_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mprev_col.add_theme_constant_override("separation", 8)
	_cook_container.add_child(mprev_col)

	var mprev_hdr: Label = Label.new()
	mprev_hdr.text = "MEAL NUTRITION & POTENTIAL PREVIEW"
	mprev_hdr.add_theme_font_size_override("font_size", 14)
	mprev_hdr.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62, 1.0))
	mprev_col.add_child(mprev_hdr)

	var mprev_panel: PanelContainer = _make_preview_panel()
	mprev_col.add_child(mprev_panel)

	var mm: MarginContainer = MarginContainer.new()
	mm.add_theme_constant_override("margin_left", 12)
	mm.add_theme_constant_override("margin_top", 10)
	mm.add_theme_constant_override("margin_right", 12)
	mm.add_theme_constant_override("margin_bottom", 10)
	mprev_panel.add_child(mm)

	_cook_preview_label = Label.new()
	_cook_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cook_preview_label.add_theme_font_size_override("font_size", 13)
	mm.add_child(_cook_preview_label)


func _make_preview_panel() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.10, 0.13, 0.95)
	st.border_color = Color(0.30, 0.38, 0.42, 0.8)
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", st)
	return p


func set_active_tab(tab_name: String) -> void:
	_active_tab = "cook" if tab_name == "cook" else "craft"
	_apply_tab_visibility()
	if _session != null:
		refresh_from_session(_session)


func get_active_tab() -> String:
	return _active_tab


func _apply_tab_visibility() -> void:
	if _craft_container == null or _cook_container == null:
		return
	var is_craft: bool = (_active_tab == "craft")
	_craft_container.visible = is_craft
	_cook_container.visible = not is_craft
	_tab_craft_btn.disabled = is_craft
	_tab_cook_btn.disabled = not is_craft


func refresh_from_session(session: Object) -> void:
	_session = session
	if _session == null or _recipe_list == null:
		return

	var nearby: Array[String] = _session.get_nearby_stations()
	var st_names: PackedStringArray = PackedStringArray()
	for st: String in nearby:
		st_names.append(CraftingSystemScript.get_station_display_name(st))
	_stations_label.text = "Nearby Stations: " + ", ".join(st_names)

	_refresh_craft_tab()
	_refresh_cook_tab()

	var vitals: Dictionary = _session.get_vitals()
	var craft_lv: int = int(_session.get_skill("crafting").get("level", 1))
	var cook_lv: int = int(_session.get_skill("cooking").get("level", 1))
	_footer_status_label.text = "Stamina: %d/%d  |  Crafting Lv.%d  |  Cooking Lv.%d" % [
		int(vitals.get("stamina", 0)),
		int(vitals.get("max_stamina", 100)),
		craft_lv,
		cook_lv,
	]
	_last_summary_text = "%s\n%s\n%s" % [
		_stations_label.text,
		_craft_preview_label.text if _active_tab == "craft" else _cook_preview_label.text,
		_footer_status_label.text,
	]


func get_summary_text() -> String:
	return _last_summary_text


func _refresh_craft_tab() -> void:
	_recipes_cache = _session.get_crafting_recipes()
	_recipe_list.clear()

	for idx: int in range(_recipes_cache.size()):
		var rec: Dictionary = _recipes_cache[idx]
		var rid: String = String(rec.get("id", ""))
		var st: String = String(rec.get("station", "hand"))
		var st_label: String = CraftingSystemScript.get_station_display_name(st)
		var prev: Dictionary = _session.preview_craft(rid, "")
		var tag: String = "[OK]" if bool(prev.get("ok", false)) else ("[Station]" if String(prev.get("reason", "")) == "missing_station" else "[Mats]")
		var row_txt: String = "%s %s  (%s)" % [tag, String(rec.get("display_name", rid)), st_label]
		_recipe_list.add_item(row_txt)
		_recipe_list.set_item_tooltip(idx, String(prev.get("tooltip", "")))

	if _recipes_cache.is_empty():
		_selected_recipe_idx = -1
		_craft_preview_label.text = "No recipes loaded."
		_craft_button.disabled = true
		return

	_selected_recipe_idx = clampi(_selected_recipe_idx, 0, _recipes_cache.size() - 1)
	_recipe_list.select(_selected_recipe_idx)
	_sync_material_options()
	_update_craft_preview()


func _sync_material_options() -> void:
	_material_option.clear()
	_allowed_materials_cache.clear()
	if _selected_recipe_idx < 0 or _selected_recipe_idx >= _recipes_cache.size():
		return
	var rec: Dictionary = _recipes_cache[_selected_recipe_idx]
	var allowed: Array = rec.get("allowed_materials", [])
	var reg: Object = _session.get_registry()
	for m: Variant in allowed:
		var mid: String = String(m)
		_allowed_materials_cache.append(mid)
		var mdef: Dictionary = reg.get_material(mid)
		_material_option.add_item(String(mdef.get("display_name", mid.capitalize())))

	var sel_idx: int = _allowed_materials_cache.find(_selected_material_id)
	if sel_idx < 0:
		var def_mat: String = String(rec.get("default_material", ""))
		sel_idx = _allowed_materials_cache.find(def_mat)
	if sel_idx < 0:
		sel_idx = 0
	if not _allowed_materials_cache.is_empty():
		_selected_material_id = _allowed_materials_cache[sel_idx]
		_material_option.select(sel_idx)
	_material_option.disabled = _allowed_materials_cache.size() <= 1


func _update_craft_preview() -> void:
	if _session == null or _selected_recipe_idx < 0 or _selected_recipe_idx >= _recipes_cache.size():
		return
	var rec: Dictionary = _recipes_cache[_selected_recipe_idx]
	var prev: Dictionary = _session.preview_craft(String(rec["id"]), _selected_material_id)
	_craft_preview_label.text = String(prev.get("tooltip", ""))
	_craft_button.disabled = not bool(prev.get("ok", false))


func _refresh_cook_tab() -> void:
	_ingredient_list.clear()
	var reg: Object = _session.get_registry()
	for idx: int in range(CookingSystemScript.INGREDIENT_ORDER.size()):
		var ing_id: String = CookingSystemScript.INGREDIENT_ORDER[idx]
		var def: Dictionary = reg.get_ingredient(ing_id)
		var owned: int = int(_session.get_item_count("ingredient", "", ing_id))
		var used_in_pot: int = 0
		for s: String in _selected_ingredients:
			if s == ing_id:
				used_in_pot += 1
		var avail: int = maxi(0, owned - used_in_pot)
		var label: String = "%s (x%d)  [+%d Hun, %s]" % [
			String(def.get("display_name", ing_id.capitalize())),
			avail,
			int(def.get("nutrition", 0)),
			String(def.get("attribute_id", "")).left(3).to_upper(),
		]
		_ingredient_list.add_item(label)
		_ingredient_list.set_item_tooltip(idx, String(def.get("description", "")))

	_selected_ing_list_idx = clampi(_selected_ing_list_idx, 0, CookingSystemScript.INGREDIENT_ORDER.size() - 1)
	_ingredient_list.select(_selected_ing_list_idx)

	for i: int in range(3):
		var btn: Button = _slot_buttons[i]
		if i < _selected_ingredients.size():
			var ing_id: String = _selected_ingredients[i]
			var def: Dictionary = reg.get_ingredient(ing_id)
			btn.text = "Slot %d: %s  [x]" % [i + 1, String(def.get("display_name", ing_id.capitalize()))]
			btn.disabled = false
		else:
			btn.text = "Slot %d: (Empty)" % (i + 1)
			btn.disabled = true

	var prev: Dictionary = _session.preview_cook(_selected_ingredients)
	_cook_preview_label.text = String(prev.get("tooltip", ""))
	_cook_button.disabled = not bool(prev.get("ok", false))
	_clear_slots_button.disabled = _selected_ingredients.is_empty()
	_add_ing_button.disabled = _selected_ingredients.size() >= 3


func select_recipe_by_id(recipe_id: String) -> bool:
	for i: int in range(_recipes_cache.size()):
		if String(_recipes_cache[i].get("id", "")) == recipe_id:
			_selected_recipe_idx = i
			_recipe_list.select(i)
			_sync_material_options()
			_update_craft_preview()
			return true
	return false


func select_material(material_id: String) -> bool:
	var idx: int = _allowed_materials_cache.find(material_id)
	if idx < 0:
		return false
	_selected_material_id = material_id
	_material_option.select(idx)
	_update_craft_preview()
	return true


func craft_selected() -> Dictionary:
	if _session == null or _selected_recipe_idx < 0 or _selected_recipe_idx >= _recipes_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var rec: Dictionary = _recipes_cache[_selected_recipe_idx]
	var res: Dictionary = _session.craft_recipe(String(rec["id"]), _selected_material_id)
	refresh_from_session(_session)
	session_changed.emit(String(res.get("sfx", "craft" if bool(res.get("ok", false)) else "bump")))
	return res


func add_cooking_ingredient(ingredient_id: String) -> bool:
	if _session == null or _selected_ingredients.size() >= 3:
		return false
	var owned: int = int(_session.get_item_count("ingredient", "", ingredient_id))
	var already: int = 0
	for s: String in _selected_ingredients:
		if s == ingredient_id:
			already += 1
	if owned - already <= 0:
		return false
	_selected_ingredients.append(ingredient_id)
	_refresh_cook_tab()
	return true


func clear_cooking_slot(slot_idx: int) -> void:
	if slot_idx >= 0 and slot_idx < _selected_ingredients.size():
		_selected_ingredients.remove_at(slot_idx)
		if _session != null:
			_refresh_cook_tab()


func _clear_all_slots() -> void:
	_selected_ingredients.clear()
	if _session != null:
		_refresh_cook_tab()


func cook_selected() -> Dictionary:
	if _session == null or _selected_ingredients.is_empty():
		return {"ok": false, "reason": "empty_slots"}
	var res: Dictionary = _session.cook_meal(_selected_ingredients)
	if bool(res.get("ok", false)):
		_selected_ingredients.clear()
	refresh_from_session(_session)
	session_changed.emit(String(res.get("sfx", "cook" if bool(res.get("ok", false)) else "bump")))
	return res


func handle_modal_key_event(event: InputEvent) -> bool:
	if not visible or _session == null:
		return false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_TAB:
			set_active_tab("cook" if _active_tab == "craft" else "craft")
			return true
		if kc == KEY_1:
			set_active_tab("craft")
			return true
		if kc == KEY_2:
			set_active_tab("cook")
			return true

	if _active_tab == "craft":
		if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			if not _recipes_cache.is_empty():
				_selected_recipe_idx = maxi(0, _selected_recipe_idx - 1)
				_recipe_list.select(_selected_recipe_idx)
				_sync_material_options()
				_update_craft_preview()
			return true
		if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			if not _recipes_cache.is_empty():
				_selected_recipe_idx = mini(_recipes_cache.size() - 1, _selected_recipe_idx + 1)
				_recipe_list.select(_selected_recipe_idx)
				_sync_material_options()
				_update_craft_preview()
			return true
		if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
			if _allowed_materials_cache.size() > 1:
				var cur: int = _allowed_materials_cache.find(_selected_material_id)
				var prev_idx: int = (cur - 1 + _allowed_materials_cache.size()) % _allowed_materials_cache.size()
				select_material(_allowed_materials_cache[prev_idx])
			return true
		if event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
			if _allowed_materials_cache.size() > 1:
				var cur: int = _allowed_materials_cache.find(_selected_material_id)
				var next_idx: int = (cur + 1) % _allowed_materials_cache.size()
				select_material(_allowed_materials_cache[next_idx])
			return true
		if event.is_action_pressed("ui_accept"):
			craft_selected()
			return true
	else:
		if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			_selected_ing_list_idx = maxi(0, _selected_ing_list_idx - 1)
			_ingredient_list.select(_selected_ing_list_idx)
			return true
		if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			_selected_ing_list_idx = mini(CookingSystemScript.INGREDIENT_ORDER.size() - 1, _selected_ing_list_idx + 1)
			_ingredient_list.select(_selected_ing_list_idx)
			return true
		if event.is_action_pressed("ui_accept"):
			_on_add_selected_ingredient()
			return true
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc2: Key = (event as InputEventKey).physical_keycode
			if kc2 == KEY_X or kc2 == KEY_BACKSPACE:
				if not _selected_ingredients.is_empty():
					clear_cooking_slot(_selected_ingredients.size() - 1)
				return true
			if kc2 == KEY_SPACE:
				cook_selected()
				return true
	return false


func _on_recipe_selected(index: int) -> void:
	_selected_recipe_idx = index
	_sync_material_options()
	_update_craft_preview()


func _on_recipe_activated(index: int) -> void:
	_selected_recipe_idx = index
	_sync_material_options()
	craft_selected()


func _on_material_selected(index: int) -> void:
	if index >= 0 and index < _allowed_materials_cache.size():
		_selected_material_id = _allowed_materials_cache[index]
		_update_craft_preview()


func _on_ingredient_activated(index: int) -> void:
	_selected_ing_list_idx = index
	_on_add_selected_ingredient()


func _on_add_selected_ingredient() -> void:
	if _selected_ing_list_idx >= 0 and _selected_ing_list_idx < CookingSystemScript.INGREDIENT_ORDER.size():
		var ing_id: String = CookingSystemScript.INGREDIENT_ORDER[_selected_ing_list_idx]
		add_cooking_ingredient(ing_id)
