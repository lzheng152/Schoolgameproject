extends Control

## Traveling Merchant Floating Window: two-column Buy / Buyback & Sell UI
## with live Gold display and automatic closure if the merchant departs at Dusk.

signal close_requested
signal session_changed(sfx_name: String)

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")
const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")

var _session: Object = null
var _left_tab: String = "stock"  # "stock" or "buyback"
var _active_pane: String = "merchant"  # "merchant" or "player"

var _merchant_entries_cache: Array[Dictionary] = []
var _player_items_cache: Array[Dictionary] = []
var _merchant_selected_idx: int = -1
var _player_selected_idx: int = -1

var _window_frame: PanelContainer = null
var _gold_label: Label = null
var _stock_tab_btn: Button = null
var _buyback_tab_btn: Button = null
var _merchant_list: ItemList = null
var _player_list: ItemList = null
var _buy_btn: Button = null
var _sell_one_btn: Button = null
var _sell_all_btn: Button = null
var _inspector_label: Label = null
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
		"merchant",
		"Traveling Merchant",
		Vector2(240, 88),
		Vector2(800, 500)
	)
	_window_frame.close_requested.connect(func(_wid: String) -> void: close_requested.emit())
	_window_frame.raised.connect(func(_wid: String) -> void: move_to_front())
	add_child(_window_frame)

	_close_button = _window_frame.get_close_button()
	if _close_button != null:
		_close_button.name = "CloseMerchantButton"
		_close_button.owner = self
		_close_button.unique_name_in_owner = true

	# Top info bar: Gold & departure notice
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root_vbox.add_child(top_bar)

	_gold_label = Label.new()
	_gold_label.name = "MerchantGoldLabel"
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_label(_gold_label, 13, "accent")
	top_bar.add_child(_gold_label)
	_gold_label.owner = self
	_gold_label.unique_name_in_owner = true

	var depart_lbl: Label = Label.new()
	depart_lbl.text = "Departs at Dusk  |  Buyback clears on departure"
	MinimalistTheme.style_label(depart_lbl, 11, "text_muted")
	top_bar.add_child(depart_lbl)

	# Two-column body: Merchant Stock/Buyback | Player Backpack
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_vbox.add_child(body)

	# Left column: Merchant Stock & Buyback
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	body.add_child(left_col)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	left_col.add_child(tab_row)

	_stock_tab_btn = Button.new()
	_stock_tab_btn.name = "MerchantStockTabButton"
	_stock_tab_btn.text = "Merchant Stock"
	_stock_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_button(_stock_tab_btn, true)
	_stock_tab_btn.pressed.connect(func() -> void: set_left_tab("stock"))
	tab_row.add_child(_stock_tab_btn)
	_stock_tab_btn.owner = self
	_stock_tab_btn.unique_name_in_owner = true

	_buyback_tab_btn = Button.new()
	_buyback_tab_btn.name = "MerchantBuybackTabButton"
	_buyback_tab_btn.text = "Buyback (0)"
	_buyback_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_button(_buyback_tab_btn, false)
	_buyback_tab_btn.pressed.connect(func() -> void: set_left_tab("buyback"))
	tab_row.add_child(_buyback_tab_btn)
	_buyback_tab_btn.owner = self
	_buyback_tab_btn.unique_name_in_owner = true

	_merchant_list = ItemList.new()
	_merchant_list.name = "MerchantStockList"
	_merchant_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_merchant_list.allow_reselect = true
	_style_item_list(_merchant_list)
	_merchant_list.item_selected.connect(_on_merchant_item_selected)
	_merchant_list.item_activated.connect(func(idx: int) -> void:
		select_merchant_index(idx)
		buy_selected()
	)
	left_col.add_child(_merchant_list)
	_merchant_list.owner = self
	_merchant_list.unique_name_in_owner = true

	_buy_btn = Button.new()
	_buy_btn.name = "MerchantBuyButton"
	_buy_btn.text = "Buy Selected"
	MinimalistTheme.style_button(_buy_btn, true)
	_buy_btn.pressed.connect(func() -> void: buy_selected())
	left_col.add_child(_buy_btn)
	_buy_btn.owner = self
	_buy_btn.unique_name_in_owner = true

	body.add_child(VSeparator.new())

	# Right column: Player Backpack (Sell)
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	body.add_child(right_col)

	var p_hdr: Label = Label.new()
	p_hdr.text = "YOUR BACKPACK (SELL)"
	MinimalistTheme.style_label(p_hdr, 12, "accent")
	right_col.add_child(p_hdr)

	_player_list = ItemList.new()
	_player_list.name = "MerchantPlayerList"
	_player_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_player_list.allow_reselect = true
	_style_item_list(_player_list)
	_player_list.item_selected.connect(_on_player_item_selected)
	_player_list.item_activated.connect(func(idx: int) -> void:
		select_player_index(idx)
		sell_selected(1)
	)
	right_col.add_child(_player_list)
	_player_list.owner = self
	_player_list.unique_name_in_owner = true

	var sell_row: HBoxContainer = HBoxContainer.new()
	sell_row.add_theme_constant_override("separation", 8)
	right_col.add_child(sell_row)

	_sell_one_btn = Button.new()
	_sell_one_btn.name = "MerchantSellOneButton"
	_sell_one_btn.text = "Sell 1"
	_sell_one_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_button(_sell_one_btn, false)
	_sell_one_btn.pressed.connect(func() -> void: sell_selected(1))
	sell_row.add_child(_sell_one_btn)
	_sell_one_btn.owner = self
	_sell_one_btn.unique_name_in_owner = true

	_sell_all_btn = Button.new()
	_sell_all_btn.name = "MerchantSellAllButton"
	_sell_all_btn.text = "Sell Stack"
	_sell_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_button(_sell_all_btn, true)
	_sell_all_btn.pressed.connect(func() -> void: sell_selected(-1))
	sell_row.add_child(_sell_all_btn)
	_sell_all_btn.owner = self
	_sell_all_btn.unique_name_in_owner = true

	root_vbox.add_child(HSeparator.new())

	# Inspector + Footer
	_inspector_label = Label.new()
	_inspector_label.name = "MerchantInspectorLabel"
	_inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_label.custom_minimum_size = Vector2(0, 42)
	MinimalistTheme.style_label(_inspector_label, 11, "text")
	root_vbox.add_child(_inspector_label)
	_inspector_label.owner = self
	_inspector_label.unique_name_in_owner = true

	var keys_lbl: Label = Label.new()
	keys_lbl.text = "Tab: Switch Side  |  1/2: Stock/Buyback  |  Up/Down: Select  |  Enter: Buy/Sell  |  Esc: Close"
	MinimalistTheme.style_label(keys_lbl, 11, "text_muted")
	root_vbox.add_child(keys_lbl)


func open_merchant(session: Object) -> void:
	_session = session
	_left_tab = "stock"
	_active_pane = "merchant"
	refresh_from_session(session)


func set_left_tab(tab_name: String) -> void:
	_left_tab = "buyback" if tab_name == "buyback" else "stock"
	_active_pane = "merchant"
	_merchant_selected_idx = 0
	if _session != null:
		refresh_from_session(_session)


func refresh_from_session(session: Object) -> void:
	_session = session
	if _session == null or _merchant_list == null:
		return

	var gold: int = int(_session.get_gold())
	_gold_label.text = "Gold: %d g" % gold

	var buyback_all: Array[Dictionary] = _session.get_merchant_buyback()
	_buyback_tab_btn.text = "Buyback (%d)" % buyback_all.size()
	MinimalistTheme.style_button(_stock_tab_btn, _left_tab == "stock")
	MinimalistTheme.style_button(_buyback_tab_btn, _left_tab == "buyback")

	_merchant_entries_cache = _session.get_merchant_stock() if _left_tab == "stock" else buyback_all
	_merchant_list.clear()
	var lines: PackedStringArray = PackedStringArray(["Gold: %d g" % gold])
	for idx: int in range(_merchant_entries_cache.size()):
		var entry: Dictionary = _merchant_entries_cache[idx]
		var it: Dictionary = entry.get("item", {}) as Dictionary
		var price: int = int(entry.get("price", 1))
		var qty: int = int(entry.get("quantity", 1))
		var row_txt: String = String(it.get("display_name", "Item"))
		if qty > 1:
			row_txt += " x%d" % qty
		row_txt += "  —  %d g" % price
		_merchant_list.add_item(row_txt)
		_merchant_list.set_item_tooltip(idx, String(_session.format_item_tooltip(it)))
		lines.append(row_txt)

	if _merchant_entries_cache.is_empty():
		_merchant_selected_idx = -1
	else:
		_merchant_selected_idx = clampi(_merchant_selected_idx, 0, _merchant_entries_cache.size() - 1)
		_merchant_list.select(_merchant_selected_idx)

	_player_items_cache = _session.get_inventory_items()
	_player_list.clear()
	for idx: int in range(_player_items_cache.size()):
		var it: Dictionary = _player_items_cache[idx]
		var cnt: int = int(it.get("count", 1))
		var sell_unit: int = int(_session.get_sell_price(it))
		var row_txt: String = String(it.get("display_name", "Item"))
		if cnt > 1:
			row_txt += " x%d" % cnt
		row_txt += "  (+%d g%s)" % [sell_unit, " ea" if cnt > 1 else ""]
		_player_list.add_item(row_txt)
		_player_list.set_item_tooltip(idx, String(_session.format_item_tooltip(it)))
		lines.append(row_txt)

	if _player_items_cache.is_empty():
		_player_selected_idx = -1
	else:
		_player_selected_idx = clampi(_player_selected_idx, 0, _player_items_cache.size() - 1)
		_player_list.select(_player_selected_idx)

	_update_buttons_and_inspector()
	_last_summary_text = "\n".join(lines)


func get_summary_text() -> String:
	return _last_summary_text


func select_merchant_index(idx: int) -> void:
	if idx < 0 or idx >= _merchant_entries_cache.size():
		return
	_active_pane = "merchant"
	_merchant_selected_idx = idx
	_merchant_list.select(idx)
	_update_buttons_and_inspector()


func select_player_index(idx: int) -> void:
	if idx < 0 or idx >= _player_items_cache.size():
		return
	_active_pane = "player"
	_player_selected_idx = idx
	_player_list.select(idx)
	_update_buttons_and_inspector()


func _on_merchant_item_selected(idx: int) -> void:
	select_merchant_index(idx)


func _on_player_item_selected(idx: int) -> void:
	select_player_index(idx)


func _update_buttons_and_inspector() -> void:
	if _session == null:
		return
	var gold: int = int(_session.get_gold())
	var has_m: bool = _merchant_selected_idx >= 0 and _merchant_selected_idx < _merchant_entries_cache.size()
	if has_m:
		var m_entry: Dictionary = _merchant_entries_cache[_merchant_selected_idx]
		var m_price: int = int(m_entry.get("price", 1))
		_buy_btn.text = "%s (%d g)" % ["Buyback" if _left_tab == "buyback" else "Buy", m_price]
		_buy_btn.disabled = gold < m_price
	else:
		_buy_btn.text = "Buyback" if _left_tab == "buyback" else "Buy Selected"
		_buy_btn.disabled = true

	var has_p: bool = _player_selected_idx >= 0 and _player_selected_idx < _player_items_cache.size()
	if has_p:
		var p_item: Dictionary = _player_items_cache[_player_selected_idx]
		var cnt: int = int(p_item.get("count", 1))
		var unit_sell: int = int(_session.get_sell_price(p_item))
		_sell_one_btn.text = "Sell 1 (+%d g)" % unit_sell
		_sell_one_btn.disabled = false
		_sell_all_btn.text = "Sell Stack (+%d g)" % (unit_sell * cnt)
		_sell_all_btn.disabled = cnt <= 1
	else:
		_sell_one_btn.text = "Sell 1"
		_sell_one_btn.disabled = true
		_sell_all_btn.text = "Sell Stack"
		_sell_all_btn.disabled = true

	if _active_pane == "merchant" and has_m:
		var it: Dictionary = _merchant_entries_cache[_merchant_selected_idx].get("item", {}) as Dictionary
		_inspector_label.text = String(_session.format_item_tooltip(it))
	elif _active_pane == "player" and has_p:
		var it: Dictionary = _player_items_cache[_player_selected_idx]
		_inspector_label.text = String(_session.format_item_tooltip(it))
	else:
		_inspector_label.text = "Select an item to buy or sell."


func buy_selected() -> Dictionary:
	if _session == null or _merchant_selected_idx < 0 or _merchant_selected_idx >= _merchant_entries_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var entry: Dictionary = _merchant_entries_cache[_merchant_selected_idx]
	var eid: String = String(entry.get("entry_id", ""))
	var res: Dictionary = (
		_session.buyback_from_merchant(eid)
		if _left_tab == "buyback"
		else _session.buy_from_merchant(eid)
	)
	refresh_from_session(_session)
	session_changed.emit(String(res.get("sfx", "coin" if bool(res.get("ok", false)) else "bump")))
	return res


func sell_selected(count: int = 1) -> Dictionary:
	if _session == null or _player_selected_idx < 0 or _player_selected_idx >= _player_items_cache.size():
		return {"ok": false, "reason": "no_selection"}
	var item: Dictionary = _player_items_cache[_player_selected_idx]
	var sell_cnt: int = int(item.get("count", 1)) if count < 0 else count
	var res: Dictionary = _session.sell_to_merchant(String(item.get("uid", "")), sell_cnt)
	refresh_from_session(_session)
	session_changed.emit(String(res.get("sfx", "coin" if bool(res.get("ok", false)) else "bump")))
	return res


func handle_modal_key_event(event: InputEvent) -> bool:
	if not visible or _session == null:
		return false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_TAB:
			_active_pane = "player" if _active_pane == "merchant" else "merchant"
			_update_buttons_and_inspector()
			return true
		if kc == KEY_1:
			set_left_tab("stock")
			return true
		if kc == KEY_2:
			set_left_tab("buyback")
			return true
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		if _active_pane == "merchant" and not _merchant_entries_cache.is_empty():
			select_merchant_index(maxi(0, _merchant_selected_idx - 1))
		elif _active_pane == "player" and not _player_items_cache.is_empty():
			select_player_index(maxi(0, _player_selected_idx - 1))
		return true
	if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		if _active_pane == "merchant" and not _merchant_entries_cache.is_empty():
			select_merchant_index(mini(_merchant_entries_cache.size() - 1, _merchant_selected_idx + 1))
		elif _active_pane == "player" and not _player_items_cache.is_empty():
			select_player_index(mini(_player_items_cache.size() - 1, _player_selected_idx + 1))
		return true
	if event.is_action_pressed("ui_accept"):
		if _active_pane == "merchant":
			buy_selected()
		else:
			sell_selected(1)
		return true
	return false
