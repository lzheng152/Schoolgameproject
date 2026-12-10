extends Control

## Storage Chest Floating Window: two-column deposit/withdraw UI between Player Backpack
## and a placed Storage Chest with live carry-weight & encumbrance recalculation.

signal close_requested
signal session_changed(sfx_name: String)

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")
const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")

var _session: Object = null
var _chest_pos: Vector2i = Vector2i(-1, -1)
var _player_items_cache: Array[Dictionary] = []
var _chest_items_cache: Array[Dictionary] = []
var _player_selected_idx: int = -1
var _chest_selected_idx: int = -1
var _active_pane: String = "player"  # "player" or "chest"

var _window_frame: PanelContainer = null
var _player_list: ItemList = null
var _chest_list: ItemList = null
var _deposit_one_btn: Button = null
var _deposit_all_btn: Button = null
var _withdraw_one_btn: Button = null
var _withdraw_all_btn: Button = null
var _weight_label: Label = null
var _close_button: Button = null
var _last_summary_text: String = ""


func _ready() -> void:
	_build_ui()


func get_window_frame() -> PanelContainer:
	return _window_frame


func _style_item_list(list: ItemList) -> void:
	list.add_theme_stylebox_override("panel", MinimalistTheme.make_slot_style(false))
	list.add_theme_stylebox_override("focus", MinimalistTheme.make_slot_style(true))
	list.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT)
	list.add_theme_color_override("font_selected_color", MinimalistTheme.COLOR_ACCENT)
	list.add_theme_font_size_override("font_size", 12)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_window_frame = FloatingWindowFrameScript.new()
	var root_vbox: VBoxContainer = _window_frame.setup(
		"chest",
		"Storage Chest",
		Vector2(460, 96),
		Vector2(780, 480)
	)
	_window_frame.close_requested.connect(func(_wid: String) -> void: close_requested.emit())
	_window_frame.raised.connect(func(_wid: String) -> void: move_to_front())
	add_child(_window_frame)

	_close_button = _window_frame.get_close_button()
	if _close_button != null:
		_close_button.name = "CloseChestButton"
		_close_button.owner = self
		_close_button.unique_name_in_owner = true

	# Two-column body: Player Backpack | Storage Chest
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_vbox.add_child(body)

	# Left: Player Backpack
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	body.add_child(left_col)

	var p_hdr: Label = Label.new()
	p_hdr.text = "PLAYER BACKPACK (DEPOSIT)"
	MinimalistTheme.style_label(p_hdr, 12, "accent")
	left_col.add_child(p_hdr)

	_player_list = ItemList.new()
	_player_list.name = "ChestPlayerList"
	_player_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_player_list.allow_reselect = true
	_style_item_list(_player_list)
	_player_list.item_selected.connect(_on_player_item_selected)
	_player_list.item_activated.connect(func(idx: int) -> void:
		select_player_item_index(idx)
		deposit_selected(1)
	)
	left_col.add_child(_player_list)
	_player_list.owner = self
	_player_list.unique_name_in_owner = true

	var dep_row: HBoxContainer = HBoxContainer.new()
	dep_row.add_theme_constant_override("separation", 8)
	left_col.add_child(dep_row)

	_deposit_one_btn = Button.new()
	_deposit_one_btn.name = "DepositOneButton"
	_deposit_one_btn.text = "Deposit 1 ->"
	_deposit_one_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_button(_deposit_one_btn, false)
	_deposit_one_btn.pressed.connect(func() -> void: deposit_selected(1))
	dep_row.add_child(_deposit_one_btn)
	_deposit_one_btn.owner = self
	_deposit_one_btn.unique_name_in_owner = true

	_deposit_all_btn = Button.new()
	_deposit_all_btn.name = "DepositAllButton"
	_deposit_all_btn.text = "Deposit Stack ->"
	_deposit_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_button(_deposit_all_btn, true)
	_deposit_all_btn.pressed.connect(func() -> void: deposit_selected(-1))
	dep_row.add_child(_deposit_all_btn)
	_deposit_all_btn.owner = self
	_deposit_all_btn.unique_name_in_owner = true

	body.add_child(VSeparator.new())

	# Right: Chest Contents
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	body.add_child(right_col)

	var c_hdr: Label = Label.new()
	c_hdr.text = "CHEST STORAGE (WITHDRAW)"
	MinimalistTheme.style_label(c_hdr, 12, "accent")
	right_col.add_child(c_hdr)

	_chest_list = ItemList.new()
	_chest_list.name = "ChestContentsList"
	_chest_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chest_list.allow_reselect = true
	_style_item_list(_chest_list)
	_chest_list.item_selected.connect(_on_chest_item_selected)
	_chest_list.item_activated.connect(func(idx: int) -> void:
		select_chest_item_index(idx)
		withdraw_selected(1)
	)
	right_col.add_child(_chest_list)
	_chest_list.owner = self
	_chest_list.unique_name_in_owner = true

	var wd_row: HBoxContainer = HBoxContainer.new()
	wd_row.add_theme_constant_override("separation", 8)
	right_col.add_child(wd_row)

	_withdraw_one_btn = Button.new()
	_withdraw_one_btn.name = "WithdrawOneButton"
	_withdraw_one_btn.text = "<- Withdraw 1"
	_withdraw_one_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_button(_withdraw_one_btn, false)
	_withdraw_one_btn.pressed.connect(func() -> void: withdraw_selected(1))
	wd_row.add_child(_withdraw_one_btn)
	_withdraw_one_btn.owner = self
	_withdraw_one_btn.unique_name_in_owner = true

	_withdraw_all_btn = Button.new()
	_withdraw_all_btn.name = "WithdrawAllButton"
	_withdraw_all_btn.text = "<- Withdraw Stack"
	_withdraw_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_button(_withdraw_all_btn, true)
	_withdraw_all_btn.pressed.connect(func() -> void: withdraw_selected(-1))
	wd_row.add_child(_withdraw_all_btn)
	_withdraw_all_btn.owner = self
	_withdraw_all_btn.unique_name_in_owner = true

	root_vbox.add_child(HSeparator.new())

	# Footer
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	root_vbox.add_child(footer)

	_weight_label = Label.new()
	_weight_label.name = "ChestCarryWeightLabel"
	_weight_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_label(_weight_label, 12, "accent")
	footer.add_child(_weight_label)
	_weight_label.owner = self
	_weight_label.unique_name_in_owner = true

	var keys_lbl: Label = Label.new()
	keys_lbl.text = "Tab: Switch Side  |  Up/Down: Select  |  Enter: Transfer 1  |  Esc: Close"
	MinimalistTheme.style_label(keys_lbl, 11, "text_muted")
	footer.add_child(keys_lbl)


func open_chest(session: Object, chest_pos: Vector2i) -> void:
	_session = session
	_chest_pos = chest_pos
	_active_pane = "player"
	refresh_from_session(session)


func refresh_from_session(session: Object) -> void:
	_session = session
	if _session == null or _player_list == null or _chest_list == null:
		return

	if _window_frame != null:
		_window_frame.set_title("Storage Chest (%d, %d)" % [_chest_pos.x, _chest_pos.y])
	var lines: PackedStringArray = PackedStringArray()

	_player_items_cache = _session.get_inventory_items()
	_player_list.clear()
	for it: Dictionary in _player_items_cache:
		var lbl: String = _format_item_row(it)
		_player_list.add_item(lbl)
		lines.append("Backpack: " + lbl)

	_chest_items_cache = _session.get_chest_items(_chest_pos)
	_chest_list.clear()
	for it: Dictionary in _chest_items_cache:
		var lbl: String = _format_item_row(it)
		_chest_list.add_item(lbl)
		lines.append("Chest: " + lbl)

	if _player_items_cache.is_empty():
		_player_selected_idx = -1
	else:
		_player_selected_idx = clampi(_player_selected_idx, 0, _player_items_cache.size() - 1)
		_player_list.select(_player_selected_idx)

	if _chest_items_cache.is_empty():
		_chest_selected_idx = -1
	else:
		_chest_selected_idx = clampi(_chest_selected_idx, 0, _chest_items_cache.size() - 1)
		_chest_list.select(_chest_selected_idx)

	_update_buttons()

	var vitals: Dictionary = _session.get_vitals()
	var enc: Dictionary = _session.get_encumbrance_state()
	_weight_label.text = "Carry Weight: %.2f / %.1f kg  [%s]" % [
		float(vitals.get("carry_weight", 0.0)),
		float(vitals.get("max_carry_weight", 17.0)),
		String(enc.get("tier", "normal")).capitalize(),
	]
	lines.append(_weight_label.text)
	_last_summary_text = "\n".join(lines)


func get_summary_text() -> String:
	return _last_summary_text


func select_player_item_index(idx: int) -> void:
	if idx < 0 or idx >= _player_items_cache.size():
		return
	_active_pane = "player"
	_player_selected_idx = idx
	_player_list.select(idx)
	_update_buttons()


func select_chest_item_index(idx: int) -> void:
	if idx < 0 or idx >= _chest_items_cache.size():
		return
	_active_pane = "chest"
	_chest_selected_idx = idx
	_chest_list.select(idx)
	_update_buttons()


func deposit_selected(count: int = 1) -> Dictionary:
	if _session == null or _player_selected_idx < 0 or _player_selected_idx >= _player_items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var it: Dictionary = _player_items_cache[_player_selected_idx]
	var amt: int = int(it.get("count", 1)) if count < 0 else count
	var res: Dictionary = _session.deposit_to_chest(_chest_pos, String(it.get("uid", "")), amt)
	if bool(res.get("ok", false)):
		refresh_from_session(_session)
		session_changed.emit(String(res.get("sfx", "chest")))
	return res


func withdraw_selected(count: int = 1) -> Dictionary:
	if _session == null or _chest_selected_idx < 0 or _chest_selected_idx >= _chest_items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var it: Dictionary = _chest_items_cache[_chest_selected_idx]
	var amt: int = int(it.get("count", 1)) if count < 0 else count
	var res: Dictionary = _session.withdraw_from_chest(_chest_pos, String(it.get("uid", "")), amt)
	if bool(res.get("ok", false)):
		refresh_from_session(_session)
		session_changed.emit(String(res.get("sfx", "chest")))
	return res


func handle_modal_key_event(event: InputEvent) -> bool:
	if not visible or _session == null:
		return false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kev: InputEventKey = event as InputEventKey
		if kev.keycode == KEY_TAB or kev.physical_keycode == KEY_TAB:
			_active_pane = "chest" if _active_pane == "player" else "player"
			return true
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		if _active_pane == "player" and not _player_items_cache.is_empty():
			select_player_item_index(maxi(0, _player_selected_idx - 1))
		elif _active_pane == "chest" and not _chest_items_cache.is_empty():
			select_chest_item_index(maxi(0, _chest_selected_idx - 1))
		return true
	if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		if _active_pane == "player" and not _player_items_cache.is_empty():
			select_player_item_index(mini(_player_items_cache.size() - 1, _player_selected_idx + 1))
		elif _active_pane == "chest" and not _chest_items_cache.is_empty():
			select_chest_item_index(mini(_chest_items_cache.size() - 1, _chest_selected_idx + 1))
		return true
	if event.is_action_pressed("ui_accept"):
		if _active_pane == "player":
			deposit_selected(1)
		else:
			withdraw_selected(1)
		return true
	return false


func _on_player_item_selected(index: int) -> void:
	_active_pane = "player"
	_player_selected_idx = index
	_update_buttons()


func _on_chest_item_selected(index: int) -> void:
	_active_pane = "chest"
	_chest_selected_idx = index
	_update_buttons()


func _update_buttons() -> void:
	var has_p: bool = _player_selected_idx >= 0 and _player_selected_idx < _player_items_cache.size()
	var has_c: bool = _chest_selected_idx >= 0 and _chest_selected_idx < _chest_items_cache.size()
	_deposit_one_btn.disabled = not has_p
	_deposit_all_btn.disabled = not has_p
	_withdraw_one_btn.disabled = not has_c
	_withdraw_all_btn.disabled = not has_c


func _format_item_row(it: Dictionary) -> String:
	var cnt: int = int(it.get("count", 1))
	var total_wt: float = float(it.get("weight", 0.0)) * float(cnt)
	var label: String = String(it.get("display_name", "Item"))
	if cnt > 1:
		label += " x%d" % cnt
	label += "  (%.2f kg)" % total_wt
	return label
