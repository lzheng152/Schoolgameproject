extends Control

## Character Sheet Floating Window (K): Variant E draggable, non-blocking window
## displaying all 6 attributes, 8 skills, XP progress bars, Potential percentages,
## and clean Player-Facing Stats (Carry Load & Vitals) with zero raw formulas.

signal close_requested
signal spell_hotbar_slot_requested(spell_id: String)

const CharacterProgressionScript := preload("res://scripts/sim/CharacterProgression.gd")
const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")
const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

const DEFAULT_WINDOW_POS: Vector2 = Vector2(36, 70)
const DEFAULT_WINDOW_SIZE: Vector2 = Vector2(588, 560)

var _window_frame: PanelContainer = null
var _identity_label: Label = null
var _attr_rows: Dictionary = {}
var _skill_rows: Dictionary = {}
var _feats_label: Label = null
var _spells_box: HFlowContainer = null
var _spell_buttons: Dictionary = {}
var _dungeon_clears_label: Label = null
var _summary_label: Label = null
var _close_button: Button = null
var _last_summary_text: String = ""
var _last_feats_text: String = ""
var _last_dungeon_clears_text: String = ""


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_window_frame = FloatingWindowFrameScript.new()
	var content: VBoxContainer = _window_frame.setup(
		"character_sheet",
		"Character Sheet",
		DEFAULT_WINDOW_POS,
		DEFAULT_WINDOW_SIZE
	)
	_window_frame.close_requested.connect(func(_id: String) -> void: close_requested.emit())
	_window_frame.raised.connect(func(_id: String) -> void: move_to_front())
	add_child(_window_frame)

	_close_button = _window_frame.get_close_button()
	_close_button.name = "CloseCharSheetButton"
	_close_button.owner = self
	_close_button.unique_name_in_owner = true

	_identity_label = Label.new()
	_identity_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_identity_label, 12, "accent")
	content.add_child(_identity_label)

	var sep_top: HSeparator = HSeparator.new()
	content.add_child(sep_top)

	# Two-column body: Left = Attributes (6), Right = Skills (8)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	content.add_child(columns)

	var attr_col: VBoxContainer = VBoxContainer.new()
	attr_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attr_col.add_theme_constant_override("separation", 7)
	columns.add_child(attr_col)

	var attr_hdr: Label = Label.new()
	attr_hdr.text = "ATTRIBUTES (6)"
	MinimalistTheme.style_label(attr_hdr, 12, "accent")
	attr_col.add_child(attr_hdr)

	for attr_id: String in CharacterProgressionScript.ATTRIBUTE_ORDER:
		_attr_rows[attr_id] = _create_stat_row(attr_col)

	var vsep: VSeparator = VSeparator.new()
	columns.add_child(vsep)

	var skill_col: VBoxContainer = VBoxContainer.new()
	skill_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_col.add_theme_constant_override("separation", 6)
	columns.add_child(skill_col)

	var skill_hdr: Label = Label.new()
	skill_hdr.text = "SKILLS (%d)" % CharacterProgressionScript.SKILL_ORDER.size()
	MinimalistTheme.style_label(skill_hdr, 12, "accent")
	skill_col.add_child(skill_hdr)

	for skill_id: String in CharacterProgressionScript.SKILL_ORDER:
		_skill_rows[skill_id] = _create_stat_row(skill_col)

	var sep_feats: HSeparator = HSeparator.new()
	content.add_child(sep_feats)

	var feats_hdr: Label = Label.new()
	feats_hdr.text = "ACTIVE FEATS"
	MinimalistTheme.style_label(feats_hdr, 11, "accent")
	content.add_child(feats_hdr)

	_feats_label = Label.new()
	_feats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_feats_label, 10, "text")
	content.add_child(_feats_label)

	var sep_spells: HSeparator = HSeparator.new()
	content.add_child(sep_spells)

	var spells_hdr: Label = Label.new()
	spells_hdr.text = "KNOWN SPELLS (Click to pin to selected Hotbar slot)"
	MinimalistTheme.style_label(spells_hdr, 11, "accent")
	content.add_child(spells_hdr)

	_spells_box = HFlowContainer.new()
	_spells_box.add_theme_constant_override("h_separation", 6)
	_spells_box.add_theme_constant_override("v_separation", 4)
	content.add_child(_spells_box)

	var sep_clears: HSeparator = HSeparator.new()
	content.add_child(sep_clears)

	var clears_hdr: Label = Label.new()
	clears_hdr.text = "CLEARED DUNGEONS"
	MinimalistTheme.style_label(clears_hdr, 11, "accent")
	content.add_child(clears_hdr)

	_dungeon_clears_label = Label.new()
	_dungeon_clears_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_dungeon_clears_label, 10, "text")
	content.add_child(_dungeon_clears_label)

	var sep_bottom: HSeparator = HSeparator.new()
	content.add_child(sep_bottom)

	_summary_label = Label.new()
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MinimalistTheme.style_label(_summary_label, 11, "accent")
	content.add_child(_summary_label)


func _create_stat_row(parent_box: VBoxContainer) -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent_box.add_child(row)

	var name_lbl: Label = Label.new()
	name_lbl.custom_minimum_size = Vector2(114, 0)
	MinimalistTheme.style_label(name_lbl, 11, "text")
	row.add_child(name_lbl)

	var lv_lbl: Label = Label.new()
	lv_lbl.custom_minimum_size = Vector2(36, 0)
	MinimalistTheme.style_label(lv_lbl, 11, "accent")
	row.add_child(lv_lbl)

	var bar_box: VBoxContainer = VBoxContainer.new()
	bar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_box.add_theme_constant_override("separation", 2)
	row.add_child(bar_box)

	var xp_lbl: Label = Label.new()
	MinimalistTheme.style_label(xp_lbl, 10, "text_muted")
	bar_box.add_child(xp_lbl)

	var xp_bar: ProgressBar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 7)
	MinimalistTheme.style_progress_bar(xp_bar, "xp")
	bar_box.add_child(xp_bar)

	var pot_lbl: Label = Label.new()
	pot_lbl.custom_minimum_size = Vector2(56, 0)
	pot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MinimalistTheme.style_label(pot_lbl, 11, "text")
	row.add_child(pot_lbl)

	return {
		"name_lbl": name_lbl,
		"lv_lbl": lv_lbl,
		"xp_lbl": xp_lbl,
		"xp_bar": xp_bar,
		"pot_lbl": pot_lbl,
	}


func get_window_frame() -> PanelContainer:
	return _window_frame


func get_window_rect() -> Rect2:
	if _window_frame == null:
		return Rect2()
	return Rect2(_window_frame.position, _window_frame.size)


func refresh_from_session(session: Object) -> void:
	if session == null or _summary_label == null:
		return

	var lines: PackedStringArray = PackedStringArray()
	if session.has_method("get_character_build"):
		var build: Dictionary = session.get_character_build()
		var cname: String = String(build.get("character_name", "Wanderer"))
		var rname: String = String(build.get("race_name", "Human"))
		var clname: String = String(build.get("class_name", "Warrior"))
		var rmode: String = String(build.get("run_mode_name", "Standard"))
		if _identity_label != null:
			_identity_label.text = "%s  —  %s %s  •  Run Mode: %s" % [cname, rname, clname, rmode]
			lines.append(_identity_label.text)

		var feat_lines: PackedStringArray = PackedStringArray()
		var feats_var: Variant = build.get("feats", [])
		if feats_var is Array:
			for fvar: Variant in (feats_var as Array):
				if fvar is Dictionary:
					var f: Dictionary = fvar as Dictionary
					var fname: String = String(f.get("display_name", ""))
					var fdesc: String = String(f.get("description", ""))
					if not fname.is_empty():
						feat_lines.append("%s: %s" % [fname, fdesc] if not fdesc.is_empty() else fname)
		_last_feats_text = "\n".join(feat_lines) if not feat_lines.is_empty() else "No active Feats."
		if _feats_label != null:
			_feats_label.text = _last_feats_text
		lines.append(_last_feats_text)

	var attrs: Dictionary = session.get_attributes()
	for attr_id: String in CharacterProgressionScript.ATTRIBUTE_ORDER:
		var a: Dictionary = attrs.get(attr_id, {})
		var row: Dictionary = _attr_rows.get(attr_id, {})
		if a.is_empty() or row.is_empty():
			continue
		var label_text: String = "%s (%s)" % [String(a["display_name"]), String(a["short_name"])]
		var lv_text: String = "Lv.%d" % int(a["level"])
		var xp_val: float = float(a["xp"])
		var req_val: int = int(a["required_xp"])
		var pot_val: float = float(a["potential"])
		var pot_text: String = "Pot %.0f%%" % pot_val

		(row["name_lbl"] as Label).text = label_text
		(row["lv_lbl"] as Label).text = lv_text
		(row["xp_lbl"] as Label).text = "%.1f / %d XP" % [xp_val, req_val]
		var bar: ProgressBar = row["xp_bar"] as ProgressBar
		bar.max_value = float(maxi(1, req_val))
		bar.value = clampf(xp_val, 0.0, float(req_val))
		var pot_lbl: Label = row["pot_lbl"] as Label
		pot_lbl.text = pot_text
		pot_lbl.add_theme_color_override("font_color", _potential_color(pot_val))

		lines.append("%s %s %.1f/%d %s" % [label_text, lv_text, xp_val, req_val, pot_text])

	var skills: Dictionary = session.get_skills()
	for skill_id: String in CharacterProgressionScript.SKILL_ORDER:
		var s: Dictionary = skills.get(skill_id, {})
		var row: Dictionary = _skill_rows.get(skill_id, {})
		if s.is_empty() or row.is_empty():
			continue
		var label_text: String = "%s (%s)" % [String(s["display_name"]), String(s["parent_short_name"])]
		var lv_text: String = "Lv.%d" % int(s["level"])
		var xp_val: float = float(s["xp"])
		var req_val: int = int(s["required_xp"])
		var pot_val: float = float(s["potential"])
		var pot_text: String = "Pot %.0f%%" % pot_val

		(row["name_lbl"] as Label).text = label_text
		(row["lv_lbl"] as Label).text = lv_text
		(row["xp_lbl"] as Label).text = "%.1f / %d XP" % [xp_val, req_val]
		var bar: ProgressBar = row["xp_bar"] as ProgressBar
		bar.max_value = float(maxi(1, req_val))
		bar.value = clampf(xp_val, 0.0, float(req_val))
		var pot_lbl: Label = row["pot_lbl"] as Label
		pot_lbl.text = pot_text
		pot_lbl.add_theme_color_override("font_color", _potential_color(pot_val))

		lines.append("%s %s %.1f/%d %s" % [label_text, lv_text, xp_val, req_val, pot_text])

	_refresh_known_spells(session, lines)
	_refresh_dungeon_clears(session, lines)

	var vitals: Dictionary = session.get_vitals()
	var enc: Dictionary = session.get_encumbrance_state()
	_summary_label.text = "Carry Load: %.1f / %.1f kg (%s)  |  HP: %d/%d  |  MP: %d/%d  |  Stamina: %d/%d  |  Hunger: %d/%d" % [
		float(vitals["carry_weight"]),
		float(vitals["max_carry_weight"]),
		String(enc["tier"]).capitalize(),
		int(vitals["hp"]),
		int(vitals["max_hp"]),
		int(vitals.get("mp", 30)),
		int(vitals.get("max_mp", 30)),
		int(vitals["stamina"]),
		int(vitals["max_stamina"]),
		int(vitals["hunger"]),
		int(vitals["max_hunger"]),
	]
	lines.append(_summary_label.text)
	_last_summary_text = "\n".join(lines)


func get_summary_text() -> String:
	return _last_summary_text


func get_feats_text() -> String:
	return _last_feats_text


func get_dungeon_clears_text() -> String:
	return _last_dungeon_clears_text


func _refresh_dungeon_clears(session: Object, lines: PackedStringArray) -> void:
	var clear_lines: PackedStringArray = PackedStringArray()
	if session.has_method("get_cleared_dungeons"):
		var cleared: Array = session.get_cleared_dungeons() as Array
		for entry_var: Variant in cleared:
			if entry_var is Dictionary:
				var entry: Dictionary = entry_var as Dictionary
				var dname: String = String(entry.get("display_name", "Dungeon"))
				var cnt: int = int(entry.get("clear_count", 0))
				if cnt > 0:
					clear_lines.append("%s — Cleared ×%d" % [dname, cnt])
	_last_dungeon_clears_text = "\n".join(clear_lines) if not clear_lines.is_empty() else "None yet."
	if _dungeon_clears_label != null:
		_dungeon_clears_label.text = _last_dungeon_clears_text
	lines.append(_last_dungeon_clears_text)


func get_spell_buttons() -> Dictionary:
	return _spell_buttons.duplicate()


func _refresh_known_spells(session: Object, lines: PackedStringArray) -> void:
	if _spells_box == null:
		return
	for child: Node in _spells_box.get_children():
		child.queue_free()
	_spell_buttons.clear()

	if not session.has_method("get_known_spells"):
		return
	var known: Array = session.get_known_spells() as Array
	if known.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "No known Spells."
		MinimalistTheme.style_label(empty_lbl, 10, "text_muted")
		_spells_box.add_child(empty_lbl)
		return

	var reg: Object = session.get_registry()
	var spell_names: PackedStringArray = PackedStringArray()
	for sid_var: Variant in known:
		var sid: String = String(sid_var)
		var sdef: Dictionary = reg.get_spell(sid) if reg != null else {}
		var sname: String = String(sdef.get("display_name", sid.replace("_", " ").capitalize()))
		var mp_cost: int = int(session.get_spell_mp_cost(sid)) if session.has_method("get_spell_mp_cost") else int(sdef.get("mp_cost", 0))
		var btn: Button = Button.new()
		btn.text = "%s (%d MP)" % [sname, mp_cost]
		btn.tooltip_text = "%s — Click to pin to selected Hotbar slot." % String(sdef.get("description", sname))
		btn.add_theme_font_size_override("font_size", 10)
		MinimalistTheme.style_button(btn, false)
		btn.pressed.connect(func() -> void: spell_hotbar_slot_requested.emit(sid))
		_spells_box.add_child(btn)
		_spell_buttons[sid] = btn
		spell_names.append(btn.text)
	lines.append("Spells: " + ", ".join(spell_names))


func _potential_color(potential: float) -> Color:
	if potential >= 120.0:
		return Color(0.55, 0.94, 0.65, 1.0)
	if potential >= 100.0:
		return Color(0.74, 0.90, 0.78, 1.0)
	if potential >= 50.0:
		return MinimalistTheme.COLOR_ACCENT
	return MinimalistTheme.COLOR_DANGER
