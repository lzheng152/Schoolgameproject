extends Control

## Party Floating Window (P): Variant E draggable, non-blocking window for
## managing active Companions, Mounts (Bond Slots), Stances, feeding/reviving,
## homestead bench, and recruiting new Companions with clean Player-Facing Stats.

signal close_requested
signal session_changed(sfx_name: String)

const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")
const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

const DEFAULT_WINDOW_POS: Vector2 = Vector2(310, 86)
const DEFAULT_WINDOW_SIZE: Vector2 = Vector2(540, 468)

var _window_frame: PanelContainer = null
var _close_button: Button = null
var _summary_label: Label = null
var _list_box: VBoxContainer = null
var _session: Object = null


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_window_frame = FloatingWindowFrameScript.new()
	var content: VBoxContainer = _window_frame.setup(
		"party",
		"Party & Mounts",
		DEFAULT_WINDOW_POS,
		DEFAULT_WINDOW_SIZE
	)
	_window_frame.close_requested.connect(func(_id: String) -> void: close_requested.emit())
	_window_frame.raised.connect(func(_id: String) -> void: move_to_front())
	add_child(_window_frame)

	_close_button = _window_frame.get_close_button()
	_close_button.name = "ClosePartyButton"
	_close_button.owner = self
	_close_button.unique_name_in_owner = true

	_summary_label = Label.new()
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_summary_label, 11, "accent")
	content.add_child(_summary_label)

	var sep: HSeparator = HSeparator.new()
	content.add_child(sep)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)


func get_window_frame() -> PanelContainer:
	return _window_frame


func get_summary_text() -> String:
	return _summary_label.text if _summary_label != null else ""


func handle_modal_key_event(event: InputEvent) -> bool:
	if not visible or _session == null:
		return false
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_P or kev.physical_keycode == KEY_P:
				close_requested.emit()
				return true
			if kev.keycode == KEY_M or kev.physical_keycode == KEY_M:
				var res: Dictionary = _session.toggle_mount()
				session_changed.emit(String(res.get("sfx", "ui_click")))
				return true
			if kev.keycode == KEY_H or kev.physical_keycode == KEY_H:
				var res: Dictionary = _session.toggle_host()
				session_changed.emit(String(res.get("sfx", "ui_click")))
				return true
	return false


func refresh_from_session(session: Object) -> void:
	_session = session
	if _session == null or _list_box == null:
		return

	var state: Dictionary = _session.get_party_state()
	var active: Array = state.get("active", []) as Array
	var benched: Array = state.get("benched", []) as Array
	var available: Array = state.get("available", []) as Array
	var max_party: int = int(state.get("max_active_party", 2))
	var mounted_id: String = String(state.get("mounted_id", ""))
	var mounted_comp: Dictionary = state.get("mounted_companion", {}) as Dictionary
	var hosted_id: String = String(state.get("hosted_id", ""))
	var hosted_comp: Dictionary = state.get("hosted_companion", {}) as Dictionary
	var carry_bonus: float = float(state.get("carry_weight_bonus", 0.0))

	var mount_text: String = "Riding: %s (+%.0f Carry)" % [String(mounted_comp.get("name", "Mount")), carry_bonus] if not mounted_id.is_empty() else "Riding: None [M]"
	var host_text: String = "Host: %s" % String(hosted_comp.get("name", "Symbiote")) if not hosted_id.is_empty() else "Host: None [H]"
	_summary_label.text = "Party: %d/%d  •  %s  •  %s" % [active.size(), max_party, mount_text, host_text]

	for child: Node in _list_box.get_children():
		child.queue_free()

	# Section 1: Active Party
	_add_section_header("ACTIVE PARTY (%d/%d)" % [active.size(), max_party])
	if active.is_empty():
		_add_empty_note("No active Companions yet. Recruit one from your Homestead below.")
	else:
		for comp_var: Variant in active:
			if comp_var is Dictionary:
				_add_active_companion_card(comp_var as Dictionary, mounted_id, hosted_id)

	# Section 2: Homestead Bench
	if not benched.is_empty():
		_add_section_header("HOMESTEAD BENCH (%d)" % benched.size())
		for bcomp_var: Variant in benched:
			if bcomp_var is Dictionary:
				_add_benched_companion_card(bcomp_var as Dictionary, active.size() < max_party)

	# Section 3: Recruitable Companions
	if not available.is_empty():
		_add_section_header("RECRUITABLE AT HOMESTEAD (%d)" % available.size())
		for def_var: Variant in available:
			if def_var is Dictionary:
				_add_recruitable_card(def_var as Dictionary)


func _add_section_header(title: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = title
	MinimalistTheme.style_label(lbl, 11, "accent")
	_list_box.add_child(lbl)


func _add_empty_note(text: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(lbl, 11, "text_muted")
	_list_box.add_child(lbl)


func _add_active_companion_card(comp: Dictionary, mounted_id: String, hosted_id: String) -> void:
	var cid: String = String(comp.get("id", ""))
	var cname: String = String(comp.get("name", cid))
	var role: String = String(comp.get("role", "ally")).capitalize()
	var stance: String = String(comp.get("stance", "defensive")).capitalize()
	var lv: int = int(comp.get("level", 1))
	var hp: int = int(comp.get("hp", 0))
	var max_hp: int = maxi(1, int(comp.get("max_hp", 1)))
	var eff: Dictionary = _session.get_companion_effective_stats(cid)
	var dv: int = int(eff.get("dv", comp.get("dv", 0)))
	var pv: int = int(eff.get("pv", comp.get("pv", 0)))
	var dice_str: String = String(eff.get("dice_str", "%dd%d+%d" % [int(comp.get("dice_count", 1)), int(comp.get("dice_sides", 6)), int(comp.get("dice_bonus", 0))]))
	var is_downed: bool = bool(comp.get("downed", false))
	var is_mountable: bool = bool(comp.get("mountable", false))
	var is_hostable: bool = bool(comp.get("hostable", false))
	var is_this_mounted: bool = (cid == mounted_id)
	var is_this_hosted: bool = (cid == hosted_id)
	var trait_name: String = String(comp.get("trait_name", ""))
	var trait_desc: String = String(comp.get("trait_desc", ""))

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", MinimalistTheme.make_slot_style(is_this_mounted or is_this_hosted))
	_list_box.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var badges: String = ""
	if is_this_mounted:
		badges += " [MOUNTED]"
	if is_this_hosted:
		badges += " [HOSTED]"
	if is_downed:
		badges += " [DOWNED]"

	var top_lbl: Label = Label.new()
	top_lbl.text = "%s — Lv %d %s (%s)%s" % [cname, lv, role, stance, badges]
	MinimalistTheme.style_label(top_lbl, 12, "danger" if is_downed else ("accent" if (is_this_mounted or is_this_hosted) else "text"))
	vbox.add_child(top_lbl)

	var stats_lbl: Label = Label.new()
	stats_lbl.text = "HP %d/%d  |  Dice %s  |  DV %d  |  PV %d" % [hp, max_hp, dice_str, dv, pv]
	MinimalistTheme.style_label(stats_lbl, 10, "text_muted")
	vbox.add_child(stats_lbl)

	if not trait_name.is_empty():
		var trait_lbl: Label = Label.new()
		trait_lbl.text = "%s: %s" % [trait_name, trait_desc]
		trait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MinimalistTheme.style_label(trait_lbl, 10, "text")
		vbox.add_child(trait_lbl)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vbox.add_child(btn_row)

	var stance_btn: Button = _make_action_btn("Stance: %s" % stance, func() -> void:
		var res: Dictionary = _session.cycle_companion_stance(cid)
		session_changed.emit(String(res.get("sfx", "ui_click")))
	)
	btn_row.add_child(stance_btn)

	if is_mountable:
		var mount_label: String = "Dismount" if is_this_mounted else "Mount"
		var mount_btn: Button = _make_action_btn(mount_label, func() -> void:
			var res: Dictionary = _session.dismount_companion() if is_this_mounted else _session.mount_companion(cid)
			session_changed.emit(String(res.get("sfx", "ui_click")))
		)
		mount_btn.disabled = is_downed and not is_this_mounted
		btn_row.add_child(mount_btn)

	if is_hostable:
		var host_label: String = "Detach Host" if is_this_hosted else "Host"
		var host_btn: Button = _make_action_btn(host_label, func() -> void:
			var res: Dictionary = _session.detach_host_companion() if is_this_hosted else _session.host_companion(cid)
			session_changed.emit(String(res.get("sfx", "ui_click")))
		)
		host_btn.disabled = (is_downed or is_this_mounted) and not is_this_hosted
		btn_row.add_child(host_btn)

	var feed_btn: Button = _make_action_btn("Revive (Food)" if is_downed else "Feed", func() -> void:
		var res: Dictionary = _session.feed_companion(cid)
		session_changed.emit(String(res.get("sfx", "ui_click")))
	)
	btn_row.add_child(feed_btn)

	if cid == "homestead_goat" and bool(_session.can_milk_goat_today()):
		var milk_btn: Button = _make_action_btn("Milk", func() -> void:
			var res: Dictionary = _session.milk_goat()
			session_changed.emit(String(res.get("sfx", "gather")))
		)
		btn_row.add_child(milk_btn)

	if cid == "homestead_chicken" and bool(_session.can_collect_egg_today()):
		var egg_btn: Button = _make_action_btn("Collect Egg", func() -> void:
			var res: Dictionary = _session.collect_chicken_egg()
			session_changed.emit(String(res.get("sfx", "gather")))
		)
		btn_row.add_child(egg_btn)

	var bench_btn: Button = _make_action_btn("Bench", func() -> void:
		var res: Dictionary = _session.bench_companion(cid)
		session_changed.emit(String(res.get("sfx", "ui_click")))
	)
	btn_row.add_child(bench_btn)

	# Companion Gear section (Weapon / Armor / Accessory)
	_add_companion_gear_rows(vbox, cid)


func _add_companion_gear_rows(parent: VBoxContainer, cid: String) -> void:
	var gear_eq: Dictionary = _session.get_companion_equipment(cid)
	var slots: Array[String] = _session.get_companion_equipment_slots()
	for slot: String in slots:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		parent.add_child(row)

		var slot_lbl: Label = Label.new()
		slot_lbl.text = "%s:" % slot.capitalize()
		slot_lbl.custom_minimum_size = Vector2(68, 0)
		MinimalistTheme.style_label(slot_lbl, 10, "text_muted")
		row.add_child(slot_lbl)

		var equipped_item: Dictionary = gear_eq.get(slot, {}) as Dictionary
		if not equipped_item.is_empty():
			var eq_lbl: Label = Label.new()
			eq_lbl.text = String(equipped_item.get("display_name", "Equipped"))
			eq_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			MinimalistTheme.style_label(eq_lbl, 10, "text")
			row.add_child(eq_lbl)

			var un_btn: Button = _make_action_btn("Unequip", func() -> void:
				var res: Dictionary = _session.unequip_companion_slot(cid, slot)
				session_changed.emit(String(res.get("sfx", "ui_click")))
			)
			row.add_child(un_btn)
		else:
			var candidates: Array[Dictionary] = _session.get_companion_equippable_items(slot)
			if candidates.is_empty():
				var empty_lbl: Label = Label.new()
				empty_lbl.text = "(Empty)"
				empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				MinimalistTheme.style_label(empty_lbl, 10, "text_muted")
				row.add_child(empty_lbl)
			else:
				var picker: OptionButton = OptionButton.new()
				picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				picker.add_theme_font_size_override("font_size", 10)
				for c_idx: int in range(candidates.size()):
					picker.add_item(String(candidates[c_idx].get("display_name", "Item")), c_idx)
				row.add_child(picker)

				var eq_btn: Button = _make_action_btn("Equip", func() -> void:
					var sel: int = picker.selected
					if sel >= 0 and sel < candidates.size():
						var uid: String = String(candidates[sel].get("uid", ""))
						var res: Dictionary = _session.equip_companion_item(cid, uid)
						session_changed.emit(String(res.get("sfx", "equip")))
				)
				row.add_child(eq_btn)


func _add_benched_companion_card(comp: Dictionary, has_room: bool) -> void:
	var cid: String = String(comp.get("id", ""))
	var cname: String = String(comp.get("name", cid))
	var lv: int = int(comp.get("level", 1))
	var hp: int = int(comp.get("hp", 0))
	var max_hp: int = maxi(1, int(comp.get("max_hp", 1)))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_list_box.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = "%s (Lv %d | HP %d/%d)" % [cname, lv, hp, max_hp]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MinimalistTheme.style_label(lbl, 11, "text")
	row.add_child(lbl)

	var join_btn: Button = _make_action_btn("Add to Party", func() -> void:
		var res: Dictionary = _session.activate_companion(cid)
		session_changed.emit(String(res.get("sfx", "ui_click")))
	)
	join_btn.disabled = not has_room
	row.add_child(join_btn)


func _add_recruitable_card(def: Dictionary) -> void:
	var cid: String = String(def.get("id", ""))
	var cname: String = String(def.get("display_name", cid))
	var role: String = String(def.get("role", "ally")).capitalize()
	var trait_name: String = String(def.get("trait_name", ""))
	var mount_tag: String = " • Mountable" if bool(def.get("mountable", false)) else ""
	var host_tag: String = " • Hostable" if bool(def.get("hostable", false)) else ""

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", MinimalistTheme.make_slot_style(false))
	_list_box.add_child(card)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var title_lbl: Label = Label.new()
	title_lbl.text = "%s (%s%s%s)" % [cname, role, mount_tag, host_tag]
	MinimalistTheme.style_label(title_lbl, 11, "text")
	info.add_child(title_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.text = "%s — %s" % [trait_name, String(def.get("trait_desc", ""))]
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(desc_lbl, 10, "text_muted")
	info.add_child(desc_lbl)

	var recruit_btn: Button = _make_action_btn("Recruit", func() -> void:
		var res: Dictionary = _session.recruit_companion(cid)
		session_changed.emit(String(res.get("sfx", "withstand")))
	)
	row.add_child(recruit_btn)


func _make_action_btn(label_text: String, cb: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 10)
	MinimalistTheme.style_button(btn, false)
	btn.pressed.connect(cb)
	return btn
