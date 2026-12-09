extends Control

## Inventory & Equipment modal (I): supports both keyboard and mouse interaction for
## inspecting items, equipping/unequipping Weapon/Armor/Accessory slots, and dropping items.

signal close_requested
signal session_changed(sfx_name: String)

const EQUIPMENT_SLOTS: Array[String] = ["weapon", "armor", "accessory"]

var _session: Object = null
var _items_cache: Array[Dictionary] = []
var _selected_index: int = -1
var _selected_slot: String = ""

var _slot_labels: Dictionary = {}
var _unequip_buttons: Dictionary = {}
var _equip_summary_label: Label = null
var _item_list: ItemList = null
var _equip_button: Button = null
var _eat_button: Button = null
var _plant_button: Button = null
var _drop_one_button: Button = null
var _drop_all_button: Button = null
var _inspector_label: Label = null
var _footer_weight_label: Label = null
var _close_button: Button = null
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
	panel.custom_minimum_size = Vector2(1020, 580)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.16, 0.98)
	style.border_color = Color(0.48, 0.66, 0.56, 0.92)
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
	title_lbl.text = "Inventory & Equipment"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.88, 1.0))
	header.add_child(title_lbl)

	_close_button = Button.new()
	_close_button.name = "CloseInventoryButton"
	_close_button.text = "Close [I / Esc]"
	_close_button.custom_minimum_size = Vector2(130, 32)
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(_close_button)
	_close_button.owner = self
	_close_button.unique_name_in_owner = true

	root_vbox.add_child(HSeparator.new())

	# 3-column body: Equipment | Backpack | Inspector
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root_vbox.add_child(body)

	# Column 1: Equipment Slots
	var eq_col: VBoxContainer = VBoxContainer.new()
	eq_col.custom_minimum_size = Vector2(290, 0)
	eq_col.add_theme_constant_override("separation", 10)
	body.add_child(eq_col)

	var eq_hdr: Label = Label.new()
	eq_hdr.text = "EQUIPMENT SLOTS (3)"
	eq_hdr.add_theme_font_size_override("font_size", 14)
	eq_hdr.add_theme_color_override("font_color", Color(0.68, 0.88, 0.74, 1.0))
	eq_col.add_child(eq_hdr)

	for slot: String in EQUIPMENT_SLOTS:
		var slot_box: PanelContainer = PanelContainer.new()
		var slot_style: StyleBoxFlat = StyleBoxFlat.new()
		slot_style.bg_color = Color(0.14, 0.18, 0.22, 0.95)
		slot_style.border_color = Color(0.32, 0.44, 0.42, 0.8)
		slot_style.set_border_width_all(1)
		slot_style.set_corner_radius_all(4)
		slot_box.add_theme_stylebox_override("panel", slot_style)
		eq_col.add_child(slot_box)

		var sm: MarginContainer = MarginContainer.new()
		sm.add_theme_constant_override("margin_left", 8)
		sm.add_theme_constant_override("margin_top", 6)
		sm.add_theme_constant_override("margin_right", 8)
		sm.add_theme_constant_override("margin_bottom", 6)
		slot_box.add_child(sm)

		var svbox: VBoxContainer = VBoxContainer.new()
		svbox.add_theme_constant_override("separation", 4)
		sm.add_child(svbox)

		var s_hdr_row: HBoxContainer = HBoxContainer.new()
		svbox.add_child(s_hdr_row)

		var s_title: Label = Label.new()
		s_title.text = slot.capitalize()
		s_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_title.add_theme_font_size_override("font_size", 12)
		s_title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.56, 1.0))
		s_hdr_row.add_child(s_title)

		var inspect_btn: Button = Button.new()
		inspect_btn.text = "Inspect"
		inspect_btn.custom_minimum_size = Vector2(62, 24)
		inspect_btn.pressed.connect(_on_inspect_slot.bind(slot))
		s_hdr_row.add_child(inspect_btn)

		var un_btn: Button = Button.new()
		un_btn.name = "Unequip%sButton" % slot.capitalize()
		un_btn.text = "Unequip"
		un_btn.custom_minimum_size = Vector2(72, 24)
		un_btn.pressed.connect(_on_unequip_slot.bind(slot))
		s_hdr_row.add_child(un_btn)
		un_btn.owner = self
		un_btn.unique_name_in_owner = true
		_unequip_buttons[slot] = un_btn

		var item_lbl: Label = Label.new()
		item_lbl.text = "(Empty)"
		item_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_lbl.add_theme_font_size_override("font_size", 13)
		svbox.add_child(item_lbl)
		_slot_labels[slot] = item_lbl

	eq_col.add_child(HSeparator.new())

	_equip_summary_label = Label.new()
	_equip_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip_summary_label.add_theme_font_size_override("font_size", 12)
	_equip_summary_label.add_theme_color_override("font_color", Color(0.76, 0.88, 0.94, 1.0))
	eq_col.add_child(_equip_summary_label)

	body.add_child(VSeparator.new())

	# Column 2: Backpack List
	var inv_col: VBoxContainer = VBoxContainer.new()
	inv_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_col.add_theme_constant_override("separation", 8)
	body.add_child(inv_col)

	var inv_hdr: Label = Label.new()
	inv_hdr.text = "BACKPACK"
	inv_hdr.add_theme_font_size_override("font_size", 14)
	inv_hdr.add_theme_color_override("font_color", Color(0.68, 0.82, 0.96, 1.0))
	inv_col.add_child(inv_hdr)

	_item_list = ItemList.new()
	_item_list.name = "InventoryList"
	_item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_item_list.allow_reselect = true
	_item_list.item_selected.connect(_on_item_selected)
	_item_list.item_activated.connect(_on_item_activated)
	inv_col.add_child(_item_list)
	_item_list.owner = self
	_item_list.unique_name_in_owner = true

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	inv_col.add_child(btn_row)

	_equip_button = Button.new()
	_equip_button.name = "EquipButton"
	_equip_button.text = "Equip [Enter]"
	_equip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_button.pressed.connect(equip_selected)
	btn_row.add_child(_equip_button)
	_equip_button.owner = self
	_equip_button.unique_name_in_owner = true

	_eat_button = Button.new()
	_eat_button.name = "EatButton"
	_eat_button.text = "Eat [E]"
	_eat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_eat_button.pressed.connect(func() -> void: eat_selected())
	btn_row.add_child(_eat_button)
	_eat_button.owner = self
	_eat_button.unique_name_in_owner = true

	_plant_button = Button.new()
	_plant_button.name = "PlantButton"
	_plant_button.text = "Plant [P]"
	_plant_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plant_button.pressed.connect(plant_selected)
	btn_row.add_child(_plant_button)
	_plant_button.owner = self
	_plant_button.unique_name_in_owner = true

	_drop_one_button = Button.new()
	_drop_one_button.name = "DropOneButton"
	_drop_one_button.text = "Drop 1 [X]"
	_drop_one_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drop_one_button.pressed.connect(func() -> void: drop_selected(1))
	btn_row.add_child(_drop_one_button)
	_drop_one_button.owner = self
	_drop_one_button.unique_name_in_owner = true

	_drop_all_button = Button.new()
	_drop_all_button.name = "DropAllButton"
	_drop_all_button.text = "Drop Stack"
	_drop_all_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drop_all_button.pressed.connect(func() -> void: drop_selected(-1))
	btn_row.add_child(_drop_all_button)
	_drop_all_button.owner = self
	_drop_all_button.unique_name_in_owner = true

	body.add_child(VSeparator.new())

	# Column 3: Item Inspector / Tooltip
	var insp_col: VBoxContainer = VBoxContainer.new()
	insp_col.custom_minimum_size = Vector2(310, 0)
	insp_col.add_theme_constant_override("separation", 8)
	body.add_child(insp_col)

	var insp_hdr: Label = Label.new()
	insp_hdr.text = "ITEM INSPECTOR"
	insp_hdr.add_theme_font_size_override("font_size", 14)
	insp_hdr.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62, 1.0))
	insp_col.add_child(insp_hdr)

	var insp_panel: PanelContainer = PanelContainer.new()
	insp_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var insp_style: StyleBoxFlat = StyleBoxFlat.new()
	insp_style.bg_color = Color(0.08, 0.10, 0.13, 0.95)
	insp_style.border_color = Color(0.30, 0.38, 0.42, 0.8)
	insp_style.set_border_width_all(1)
	insp_style.set_corner_radius_all(4)
	insp_panel.add_theme_stylebox_override("panel", insp_style)
	insp_col.add_child(insp_panel)

	var insp_margin: MarginContainer = MarginContainer.new()
	insp_margin.add_theme_constant_override("margin_left", 10)
	insp_margin.add_theme_constant_override("margin_top", 10)
	insp_margin.add_theme_constant_override("margin_right", 10)
	insp_margin.add_theme_constant_override("margin_bottom", 10)
	insp_panel.add_child(insp_margin)

	_inspector_label = Label.new()
	_inspector_label.name = "InspectorText"
	_inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_label.add_theme_font_size_override("font_size", 13)
	_inspector_label.text = "Select an item to inspect its modular stats."
	insp_margin.add_child(_inspector_label)
	_inspector_label.owner = self
	_inspector_label.unique_name_in_owner = true

	root_vbox.add_child(HSeparator.new())

	# Footer
	var footer: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(footer)

	_footer_weight_label = Label.new()
	_footer_weight_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_weight_label.add_theme_font_size_override("font_size", 13)
	_footer_weight_label.add_theme_color_override("font_color", Color(0.94, 0.88, 0.65, 1.0))
	footer.add_child(_footer_weight_label)

	var keys_lbl: Label = Label.new()
	keys_lbl.text = "Up/Down: Select  |  Enter: Equip/Plant  |  P: Plant  |  X: Drop  |  I / Esc: Close"
	keys_lbl.add_theme_font_size_override("font_size", 12)
	keys_lbl.add_theme_color_override("font_color", Color(0.72, 0.80, 0.84, 1.0))
	footer.add_child(keys_lbl)


func refresh_from_session(session: Object) -> void:
	_session = session
	if _session == null or _item_list == null:
		return

	var lines: PackedStringArray = PackedStringArray()

	# Equipment slots
	var eq: Dictionary = _session.get_equipment()
	for slot: String in EQUIPMENT_SLOTS:
		var item: Dictionary = eq.get(slot, {})
		var lbl: Label = _slot_labels[slot] as Label
		var btn: Button = _unequip_buttons[slot] as Button
		if item.is_empty():
			lbl.text = "(Empty)"
			lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.70, 1.0))
			btn.disabled = true
			lines.append("%s: (Empty)" % slot.capitalize())
		else:
			var dur_txt: String = ""
			if int(item.get("max_durability", 0)) > 0:
				dur_txt = " [%d/%d]" % [int(item.get("durability", 0)), int(item.get("max_durability", 0))]
			lbl.text = "%s%s" % [String(item.get("display_name", "")), dur_txt]
			lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.88, 1.0))
			btn.disabled = false
			lines.append("%s: %s" % [slot.capitalize(), lbl.text])

	var bonuses: Dictionary = _session.get_equipment_bonuses()
	_equip_summary_label.text = "Combat Summary:\nWeapon: %s (%s)\nPower: %d  |  DV: +%d  |  PV: +%d  |  Pen: %d" % [
		String(bonuses.get("weapon_name", "Unarmed")),
		String(bonuses.get("weapon_dice_str", "1d4")),
		int(bonuses.get("power", 0)),
		int(bonuses.get("dv", 0)),
		int(bonuses.get("pv", 0)),
		int(bonuses.get("pen", 0)),
	]
	lines.append(_equip_summary_label.text)

	# Backpack items
	_items_cache = _session.get_inventory_items()
	_item_list.clear()
	for idx: int in range(_items_cache.size()):
		var it: Dictionary = _items_cache[idx]
		var cnt: int = int(it.get("count", 1))
		var total_wt: float = float(it.get("weight", 0.0)) * float(cnt)
		var label: String = String(it.get("display_name", "Item"))
		if cnt > 1:
			label += " x%d" % cnt
		if int(it.get("max_durability", 0)) > 0:
			label += " [%d/%d]" % [int(it.get("durability", 0)), int(it.get("max_durability", 0))]
		label += "  (%.2f kg)" % total_wt
		_item_list.add_item(label)
		_item_list.set_item_tooltip(idx, String(_session.format_item_tooltip(it)))
		lines.append(label)

	if _items_cache.is_empty():
		_selected_index = -1
	else:
		_selected_index = clampi(_selected_index, 0, _items_cache.size() - 1)
		if _selected_slot.is_empty():
			_item_list.select(_selected_index)

	_update_inspector_and_buttons()

	var vitals: Dictionary = _session.get_vitals()
	var enc: Dictionary = _session.get_encumbrance_state()
	_footer_weight_label.text = "Carry Weight: %.2f / %.1f kg  [%s]" % [
		float(vitals.get("carry_weight", 0.0)),
		float(vitals.get("max_carry_weight", 17.0)),
		String(enc.get("tier", "normal")).capitalize(),
	]
	lines.append(_footer_weight_label.text)
	_last_summary_text = "\n".join(lines)


func get_summary_text() -> String:
	return _last_summary_text


func select_item_index(idx: int) -> void:
	if idx < 0 or idx >= _items_cache.size():
		return
	_selected_slot = ""
	_selected_index = idx
	_item_list.select(idx)
	_update_inspector_and_buttons()


func equip_selected() -> Dictionary:
	if _session == null or _selected_index < 0 or _selected_index >= _items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var item: Dictionary = _items_cache[_selected_index]
	var res: Dictionary = _session.equip_item(String(item.get("uid", "")))
	if bool(res.get("ok", false)):
		_selected_slot = ""
		refresh_from_session(_session)
		session_changed.emit(String(res.get("sfx", "equip")))
	return res


func eat_selected() -> Dictionary:
	if _session == null or _selected_index < 0 or _selected_index >= _items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var item: Dictionary = _items_cache[_selected_index]
	var res: Dictionary = _session.eat_item(String(item.get("uid", "")))
	if bool(res.get("ok", false)):
		_selected_slot = ""
		refresh_from_session(_session)
		session_changed.emit(String(res.get("sfx", "eat")))
	return res


func plant_selected() -> Dictionary:
	if _session == null or _selected_index < 0 or _selected_index >= _items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var item: Dictionary = _items_cache[_selected_index]
	if String(item.get("base_type_id", "")) != "seed":
		return {"ok": false, "reason": "not_a_seed"}
	var res: Dictionary = _session.plant_seed(String(item.get("uid", "")))
	refresh_from_session(_session)
	session_changed.emit(String(res.get("sfx", "gather" if bool(res.get("ok", false)) else "bump")))
	return res


func drop_selected(count: int = 1) -> Dictionary:
	if _session == null or _selected_index < 0 or _selected_index >= _items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var item: Dictionary = _items_cache[_selected_index]
	var drop_cnt: int = int(item.get("count", 1)) if count < 0 else count
	var res: Dictionary = _session.drop_item(String(item.get("uid", "")), drop_cnt)
	if bool(res.get("ok", false)):
		_selected_slot = ""
		refresh_from_session(_session)
		session_changed.emit(String(res.get("sfx", "ui_click")))
	return res


func handle_modal_key_event(event: InputEvent) -> bool:
	if not visible or _session == null:
		return false
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		if not _items_cache.is_empty():
			var next_idx: int = maxi(0, _selected_index - 1) if _selected_index >= 0 else 0
			select_item_index(next_idx)
		return true
	if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		if not _items_cache.is_empty():
			var next_idx: int = mini(_items_cache.size() - 1, _selected_index + 1)
			select_item_index(next_idx)
		return true
	if event.is_action_pressed("ui_accept"):
		if _selected_index >= 0 and _selected_index < _items_cache.size() and String(_items_cache[_selected_index].get("base_type_id", "")) == "seed":
			plant_selected()
		else:
			equip_selected()
		return true
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_E:
			eat_selected()
			return true
		if kc == KEY_P:
			plant_selected()
			return true
		if kc == KEY_X or kc == KEY_DELETE:
			drop_selected(1)
			return true
	return false


func _on_item_selected(index: int) -> void:
	_selected_slot = ""
	_selected_index = index
	_update_inspector_and_buttons()


func _on_item_activated(index: int) -> void:
	_selected_slot = ""
	_selected_index = index
	if _selected_index >= 0 and _selected_index < _items_cache.size() and String(_items_cache[_selected_index].get("base_type_id", "")) == "seed":
		plant_selected()
	else:
		equip_selected()


func _on_inspect_slot(slot: String) -> void:
	_selected_slot = slot
	_update_inspector_and_buttons()


func _on_unequip_slot(slot: String) -> void:
	if _session == null:
		return
	var res: Dictionary = _session.unequip_slot(slot)
	if bool(res.get("ok", false)):
		_selected_slot = ""
		refresh_from_session(_session)
		session_changed.emit(String(res.get("sfx", "ui_click")))


func _update_inspector_and_buttons() -> void:
	if _session == null or _inspector_label == null:
		return

	if not _selected_slot.is_empty():
		var eq_item: Dictionary = _session.get_equipment().get(_selected_slot, {})
		_inspector_label.text = String(_session.format_item_tooltip(eq_item)) if not eq_item.is_empty() else "%s slot is empty." % _selected_slot.capitalize()
		_equip_button.disabled = true
		_eat_button.disabled = true
		_plant_button.disabled = true
		_drop_one_button.disabled = true
		_drop_all_button.disabled = true
		return

	if _selected_index >= 0 and _selected_index < _items_cache.size():
		var it: Dictionary = _items_cache[_selected_index]
		_inspector_label.text = String(_session.format_item_tooltip(it))
		var can_equip: bool = not String(it.get("equip_slot", "")).is_empty()
		var can_eat: bool = String(it.get("base_type_id", "")) in ["meal", "ingredient"]
		var is_seed: bool = String(it.get("base_type_id", "")) == "seed"
		_equip_button.disabled = not can_equip
		_eat_button.disabled = not can_eat
		_plant_button.disabled = not is_seed
		_drop_one_button.disabled = false
		_drop_all_button.disabled = int(it.get("count", 1)) <= 1
	else:
		_inspector_label.text = "Backpack is empty."
		_equip_button.disabled = true
		_eat_button.disabled = true
		_plant_button.disabled = true
		_drop_one_button.disabled = true
		_drop_all_button.disabled = true
