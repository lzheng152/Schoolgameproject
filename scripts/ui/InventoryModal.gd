extends Control

## Inventory & Equipment Floating Window (I): Variant E draggable, non-blocking window
## supporting keyboard and mouse interaction for inspecting items, equipping/unequipping
## Weapon/Armor/Accessory slots, eating, planting seeds, and dropping items.

signal close_requested
signal session_changed(sfx_name: String)

const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")
const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

const EQUIPMENT_SLOTS: Array[String] = ["weapon", "armor", "accessory"]
const DEFAULT_WINDOW_POS: Vector2 = Vector2(640, 86)
const DEFAULT_WINDOW_SIZE: Vector2 = Vector2(612, 476)

var _window_frame: PanelContainer = null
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
var _read_button: Button = null
var _dismantle_button: Button = null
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
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_window_frame = FloatingWindowFrameScript.new()
	var content: VBoxContainer = _window_frame.setup(
		"inventory",
		"Inventory & Equipment",
		DEFAULT_WINDOW_POS,
		DEFAULT_WINDOW_SIZE
	)
	_window_frame.close_requested.connect(func(_id: String) -> void: close_requested.emit())
	_window_frame.raised.connect(func(_id: String) -> void: move_to_front())
	add_child(_window_frame)

	_close_button = _window_frame.get_close_button()
	_close_button.name = "CloseInventoryButton"
	_close_button.owner = self
	_close_button.unique_name_in_owner = true

	# Two-column compact body: Equipment | Backpack + Inspector
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	content.add_child(body)

	# Column 1: Equipment Slots & Combat Summary
	var eq_col: VBoxContainer = VBoxContainer.new()
	eq_col.custom_minimum_size = Vector2(210, 0)
	eq_col.add_theme_constant_override("separation", 6)
	body.add_child(eq_col)

	var eq_hdr: Label = Label.new()
	eq_hdr.text = "EQUIPMENT (3)"
	MinimalistTheme.style_label(eq_hdr, 12, "accent")
	eq_col.add_child(eq_hdr)

	for slot: String in EQUIPMENT_SLOTS:
		var slot_box: PanelContainer = PanelContainer.new()
		slot_box.add_theme_stylebox_override("panel", MinimalistTheme.make_slot_style(false))
		eq_col.add_child(slot_box)

		var svbox: VBoxContainer = VBoxContainer.new()
		svbox.add_theme_constant_override("separation", 3)
		slot_box.add_child(svbox)

		var s_hdr_row: HBoxContainer = HBoxContainer.new()
		s_hdr_row.add_theme_constant_override("separation", 4)
		svbox.add_child(s_hdr_row)

		var s_title: Label = Label.new()
		s_title.text = slot.capitalize()
		s_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MinimalistTheme.style_label(s_title, 11, "accent")
		s_hdr_row.add_child(s_title)

		var inspect_btn: Button = Button.new()
		inspect_btn.text = "Info"
		inspect_btn.add_theme_font_size_override("font_size", 10)
		MinimalistTheme.style_button(inspect_btn, false)
		inspect_btn.pressed.connect(_on_inspect_slot.bind(slot))
		s_hdr_row.add_child(inspect_btn)

		var un_btn: Button = Button.new()
		un_btn.name = "Unequip%sButton" % slot.capitalize()
		un_btn.text = "Unequip"
		un_btn.add_theme_font_size_override("font_size", 10)
		MinimalistTheme.style_button(un_btn, false)
		un_btn.pressed.connect(_on_unequip_slot.bind(slot))
		s_hdr_row.add_child(un_btn)
		un_btn.owner = self
		un_btn.unique_name_in_owner = true
		_unequip_buttons[slot] = un_btn

		var item_lbl: Label = Label.new()
		item_lbl.text = "(Empty)"
		item_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MinimalistTheme.style_label(item_lbl, 11, "text_muted")
		svbox.add_child(item_lbl)
		_slot_labels[slot] = item_lbl

	eq_col.add_child(HSeparator.new())

	_equip_summary_label = Label.new()
	_equip_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_equip_summary_label, 11, "text")
	eq_col.add_child(_equip_summary_label)

	body.add_child(VSeparator.new())

	# Column 2: Backpack List + Action Buttons + Item Inspector
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	body.add_child(right_col)

	var inv_hdr: Label = Label.new()
	inv_hdr.text = "BACKPACK"
	MinimalistTheme.style_label(inv_hdr, 12, "accent")
	right_col.add_child(inv_hdr)

	_item_list = ItemList.new()
	_item_list.name = "InventoryList"
	_item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_item_list.custom_minimum_size = Vector2(0, 155)
	_item_list.allow_reselect = true
	_item_list.add_theme_stylebox_override("panel", MinimalistTheme.make_slot_style(false))
	_item_list.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT)
	_item_list.add_theme_color_override("font_selected_color", MinimalistTheme.COLOR_ACCENT)
	_item_list.add_theme_font_size_override("font_size", 11)
	_item_list.item_selected.connect(_on_item_selected)
	_item_list.item_activated.connect(_on_item_activated)
	right_col.add_child(_item_list)
	_item_list.owner = self
	_item_list.unique_name_in_owner = true

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 5)
	right_col.add_child(btn_row)

	_equip_button = Button.new()
	_equip_button.name = "EquipButton"
	_equip_button.text = "Equip"
	_equip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_button.add_theme_font_size_override("font_size", 11)
	MinimalistTheme.style_button(_equip_button, false)
	_equip_button.pressed.connect(equip_selected)
	btn_row.add_child(_equip_button)
	_equip_button.owner = self
	_equip_button.unique_name_in_owner = true

	_eat_button = Button.new()
	_eat_button.name = "EatButton"
	_eat_button.text = "Eat [E]"
	_eat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_eat_button.add_theme_font_size_override("font_size", 11)
	MinimalistTheme.style_button(_eat_button, false)
	_eat_button.pressed.connect(func() -> void: eat_selected())
	btn_row.add_child(_eat_button)
	_eat_button.owner = self
	_eat_button.unique_name_in_owner = true

	_plant_button = Button.new()
	_plant_button.name = "PlantButton"
	_plant_button.text = "Plant [P]"
	_plant_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plant_button.add_theme_font_size_override("font_size", 11)
	MinimalistTheme.style_button(_plant_button, false)
	_plant_button.pressed.connect(plant_selected)
	btn_row.add_child(_plant_button)
	_plant_button.owner = self
	_plant_button.unique_name_in_owner = true

	_read_button = Button.new()
	_read_button.name = "ReadButton"
	_read_button.text = "Read [R]"
	_read_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_read_button.add_theme_font_size_override("font_size", 11)
	MinimalistTheme.style_button(_read_button, false)
	_read_button.pressed.connect(func() -> void: read_selected())
	btn_row.add_child(_read_button)
	_read_button.owner = self
	_read_button.unique_name_in_owner = true

	_dismantle_button = Button.new()
	_dismantle_button.name = "DismantleButton"
	_dismantle_button.text = "Dismantle [V]"
	_dismantle_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dismantle_button.add_theme_font_size_override("font_size", 11)
	MinimalistTheme.style_button(_dismantle_button, false)
	_dismantle_button.pressed.connect(func() -> void: dismantle_selected())
	btn_row.add_child(_dismantle_button)
	_dismantle_button.owner = self
	_dismantle_button.unique_name_in_owner = true

	_drop_one_button = Button.new()
	_drop_one_button.name = "DropOneButton"
	_drop_one_button.text = "Drop 1"
	_drop_one_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drop_one_button.add_theme_font_size_override("font_size", 11)
	MinimalistTheme.style_button(_drop_one_button, false)
	_drop_one_button.pressed.connect(func() -> void: drop_selected(1))
	btn_row.add_child(_drop_one_button)
	_drop_one_button.owner = self
	_drop_one_button.unique_name_in_owner = true

	_drop_all_button = Button.new()
	_drop_all_button.name = "DropAllButton"
	_drop_all_button.text = "Drop Stack"
	_drop_all_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drop_all_button.add_theme_font_size_override("font_size", 11)
	MinimalistTheme.style_button(_drop_all_button, false)
	_drop_all_button.pressed.connect(func() -> void: drop_selected(-1))
	btn_row.add_child(_drop_all_button)
	_drop_all_button.owner = self
	_drop_all_button.unique_name_in_owner = true

	var insp_hdr: Label = Label.new()
	insp_hdr.text = "ITEM INSPECTOR"
	MinimalistTheme.style_label(insp_hdr, 11, "accent")
	right_col.add_child(insp_hdr)

	var insp_panel: PanelContainer = PanelContainer.new()
	insp_panel.custom_minimum_size = Vector2(0, 112)
	insp_panel.add_theme_stylebox_override("panel", MinimalistTheme.make_slot_style(false))
	right_col.add_child(insp_panel)

	var insp_scroll: ScrollContainer = ScrollContainer.new()
	insp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	insp_panel.add_child(insp_scroll)

	_inspector_label = Label.new()
	_inspector_label.name = "InspectorText"
	_inspector_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_inspector_label, 11, "text")
	_inspector_label.text = "Select an item to inspect its stats."
	insp_scroll.add_child(_inspector_label)
	_inspector_label.owner = self
	_inspector_label.unique_name_in_owner = true

	content.add_child(HSeparator.new())

	# Footer
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	content.add_child(footer)

	_footer_weight_label = Label.new()
	_footer_weight_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_label(_footer_weight_label, 11, "accent")
	footer.add_child(_footer_weight_label)

	var keys_lbl: Label = Label.new()
	keys_lbl.text = "Enter: Use | E: Eat | P: Plant | R: Read | V: Dismantle | X: Drop"
	MinimalistTheme.style_label(keys_lbl, 10, "text_muted")
	footer.add_child(keys_lbl)


func get_window_frame() -> PanelContainer:
	return _window_frame


func get_window_rect() -> Rect2:
	if _window_frame == null:
		return Rect2()
	return Rect2(_window_frame.position, _window_frame.size)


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
			lbl.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT_MUTED)
			btn.disabled = true
			lines.append("%s: (Empty)" % slot.capitalize())
		else:
			var dur_txt: String = ""
			if int(item.get("max_durability", 0)) > 0:
				dur_txt = " [%d/%d]" % [int(item.get("durability", 0)), int(item.get("max_durability", 0))]
			lbl.text = "%s%s" % [String(item.get("display_name", "")), dur_txt]
			lbl.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT)
			btn.disabled = false
			lines.append("%s: %s" % [slot.capitalize(), lbl.text])

	var bonuses: Dictionary = _session.get_equipment_bonuses()
	_equip_summary_label.text = "Combat Summary:\nWeapon: %s (%s)\nPower: %d  |  DV: +%d\nPV: +%d  |  Pen: %d" % [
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
	_footer_weight_label.text = "Gold: %d g  |  Carry Weight: %.2f / %.1f kg  [%s]" % [
		int(_session.get_gold()),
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
	elif String(res.get("reason", "")) == "too_heavy_for_fairy":
		session_changed.emit(String(res.get("sfx", "bump")))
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


func read_selected() -> Dictionary:
	if _session == null or _selected_index < 0 or _selected_index >= _items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var item: Dictionary = _items_cache[_selected_index]
	if String(item.get("category", "")) != "spellbook":
		return {"ok": false, "reason": "not_a_spellbook"}
	var res: Dictionary = _session.read_spellbook(String(item.get("uid", "")))
	refresh_from_session(_session)
	session_changed.emit(String(res.get("sfx", "chest" if bool(res.get("ok", false)) else "bump")))
	return res


func dismantle_selected() -> Dictionary:
	if _session == null or _selected_index < 0 or _selected_index >= _items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var item: Dictionary = _items_cache[_selected_index]
	var res: Dictionary = _session.dismantle_item(String(item.get("uid", "")))
	if bool(res.get("ok", false)):
		_selected_slot = ""
		refresh_from_session(_session)
		session_changed.emit(String(res.get("sfx", "dismantle")))
	else:
		session_changed.emit(String(res.get("sfx", "bump")))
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
		_activate_selected_item()
		return true
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_E:
			eat_selected()
			return true
		if kc == KEY_P:
			plant_selected()
			return true
		if kc == KEY_R:
			read_selected()
			return true
		if kc == KEY_V:
			dismantle_selected()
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
	_activate_selected_item()


func _activate_selected_item() -> void:
	if _selected_index < 0 or _selected_index >= _items_cache.size():
		return
	var act_it: Dictionary = _items_cache[_selected_index]
	if String(act_it.get("base_type_id", "")) == "seed":
		plant_selected()
	elif String(act_it.get("category", "")) == "spellbook":
		read_selected()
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
		if _read_button != null:
			_read_button.disabled = true
		if _dismantle_button != null:
			_dismantle_button.disabled = true
		_drop_one_button.disabled = true
		_drop_all_button.disabled = true
		return

	if _selected_index >= 0 and _selected_index < _items_cache.size():
		var it: Dictionary = _items_cache[_selected_index]
		_inspector_label.text = String(_session.format_item_tooltip(it))
		var can_equip: bool = not String(it.get("equip_slot", "")).is_empty()
		var can_eat: bool = String(it.get("base_type_id", "")) in ["meal", "ingredient"]
		var is_seed: bool = String(it.get("base_type_id", "")) == "seed"
		var is_book: bool = String(it.get("category", "")) == "spellbook"
		_equip_button.disabled = not can_equip
		_eat_button.disabled = not can_eat
		_plant_button.disabled = not is_seed
		if _read_button != null:
			_read_button.disabled = not is_book
		if _dismantle_button != null:
			var d_preview: Dictionary = _session.get_dismantle_preview(String(it.get("uid", "")))
			_dismantle_button.disabled = d_preview.is_empty()
			if not d_preview.is_empty():
				_dismantle_button.tooltip_text = "Dismantle into %s x%d (+%d Crafting XP, 1 turn)" % [
					String(d_preview.get("display_name", "Material")),
					int(d_preview.get("count", 1)),
					int(round(float(d_preview.get("xp", 15.0)))),
				]
			else:
				_dismantle_button.tooltip_text = "Only unequipped material-based gear and tools can be dismantled."
		_drop_one_button.disabled = false
		_drop_all_button.disabled = int(it.get("count", 1)) <= 1
	else:
		_inspector_label.text = "Backpack is empty."
		_equip_button.disabled = true
		_eat_button.disabled = true
		_plant_button.disabled = true
		if _read_button != null:
			_read_button.disabled = true
		if _dismantle_button != null:
			_dismantle_button.disabled = true
		_drop_one_button.disabled = true
		_drop_all_button.disabled = true
