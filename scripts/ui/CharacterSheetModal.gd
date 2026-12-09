extends Control

## Character Sheet modal (K): displays all 6 attributes, 8 skills, XP progress bars,
## Potential percentages, carry capacity formula, and vitals summary.

signal close_requested

const CharacterProgressionScript := preload("res://scripts/sim/CharacterProgression.gd")

var _attr_rows: Dictionary = {}
var _skill_rows: Dictionary = {}
var _summary_label: Label = null
var _formula_label: Label = null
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
	panel.custom_minimum_size = Vector2(960, 560)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.16, 0.98)
	style.border_color = Color(0.45, 0.62, 0.54, 0.9)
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

	# Header bar
	var header: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(header)

	var title_lbl: Label = Label.new()
	title_lbl.text = "Character Sheet — Attributes, Skills & Potential"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.88, 1.0))
	header.add_child(title_lbl)

	_close_button = Button.new()
	_close_button.name = "CloseCharSheetButton"
	_close_button.text = "Close [K / Esc]"
	_close_button.custom_minimum_size = Vector2(130, 32)
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(_close_button)
	_close_button.owner = self
	_close_button.unique_name_in_owner = true

	var sep_top: HSeparator = HSeparator.new()
	root_vbox.add_child(sep_top)

	# Two-column body: Left = Attributes (6), Right = Skills (8)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	root_vbox.add_child(columns)

	var attr_col: VBoxContainer = VBoxContainer.new()
	attr_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attr_col.add_theme_constant_override("separation", 8)
	columns.add_child(attr_col)

	var attr_hdr: Label = Label.new()
	attr_hdr.text = "ATTRIBUTES (6)"
	attr_hdr.add_theme_font_size_override("font_size", 15)
	attr_hdr.add_theme_color_override("font_color", Color(0.62, 0.86, 0.72, 1.0))
	attr_col.add_child(attr_hdr)

	for attr_id: String in CharacterProgressionScript.ATTRIBUTE_ORDER:
		_attr_rows[attr_id] = _create_stat_row(attr_col)

	var vsep: VSeparator = VSeparator.new()
	columns.add_child(vsep)

	var skill_col: VBoxContainer = VBoxContainer.new()
	skill_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_col.add_theme_constant_override("separation", 7)
	columns.add_child(skill_col)

	var skill_hdr: Label = Label.new()
	skill_hdr.text = "SKILLS (8)  —  +50% Linked XP to Parent Attribute"
	skill_hdr.add_theme_font_size_override("font_size", 15)
	skill_hdr.add_theme_color_override("font_color", Color(0.68, 0.82, 0.96, 1.0))
	skill_col.add_child(skill_hdr)

	for skill_id: String in CharacterProgressionScript.SKILL_ORDER:
		_skill_rows[skill_id] = _create_stat_row(skill_col)

	var sep_bottom: HSeparator = HSeparator.new()
	root_vbox.add_child(sep_bottom)

	_summary_label = Label.new()
	_summary_label.add_theme_font_size_override("font_size", 13)
	_summary_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.65, 1.0))
	root_vbox.add_child(_summary_label)

	_formula_label = Label.new()
	_formula_label.text = "Formulas:  XP = base_xp * (Potential / 100)  |  Next Lv = round(50 * Lv^1.35)  |  Level-Up: -15% Potential (min 20%, max 300%)"
	_formula_label.add_theme_font_size_override("font_size", 12)
	_formula_label.add_theme_color_override("font_color", Color(0.72, 0.80, 0.84, 1.0))
	root_vbox.add_child(_formula_label)


func _create_stat_row(parent_box: VBoxContainer) -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent_box.add_child(row)

	var name_lbl: Label = Label.new()
	name_lbl.custom_minimum_size = Vector2(158, 0)
	name_lbl.add_theme_font_size_override("font_size", 13)
	row.add_child(name_lbl)

	var lv_lbl: Label = Label.new()
	lv_lbl.custom_minimum_size = Vector2(44, 0)
	lv_lbl.add_theme_font_size_override("font_size", 13)
	lv_lbl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.54, 1.0))
	row.add_child(lv_lbl)

	var bar_box: VBoxContainer = VBoxContainer.new()
	bar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_box.add_theme_constant_override("separation", 2)
	row.add_child(bar_box)

	var xp_lbl: Label = Label.new()
	xp_lbl.add_theme_font_size_override("font_size", 11)
	xp_lbl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.88, 1.0))
	bar_box.add_child(xp_lbl)

	var xp_bar: ProgressBar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 10)
	xp_bar.show_percentage = false
	bar_box.add_child(xp_bar)

	var pot_lbl: Label = Label.new()
	pot_lbl.custom_minimum_size = Vector2(78, 0)
	pot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pot_lbl.add_theme_font_size_override("font_size", 13)
	row.add_child(pot_lbl)

	return {
		"name_lbl": name_lbl,
		"lv_lbl": lv_lbl,
		"xp_lbl": xp_lbl,
		"xp_bar": xp_bar,
		"pot_lbl": pot_lbl,
	}


func refresh_from_session(session: Object) -> void:
	if session == null or _summary_label == null:
		return

	var lines: PackedStringArray = PackedStringArray()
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

	var vitals: Dictionary = session.get_vitals()
	var enc: Dictionary = session.get_encumbrance_state()
	var str_lv: int = int(attrs.get("strength", {}).get("level", 1))
	_summary_label.text = "Carry Capacity: 15 + STR(%d) * 2 = %.1f kg  |  Load: %.1f kg (%s)  |  HP: %d/%d  |  Stamina: %d/%d  |  Hunger: %d/%d" % [
		str_lv,
		float(vitals["max_carry_weight"]),
		float(vitals["carry_weight"]),
		String(enc["tier"]).capitalize(),
		int(vitals["hp"]),
		int(vitals["max_hp"]),
		int(vitals["stamina"]),
		int(vitals["max_stamina"]),
		int(vitals["hunger"]),
		int(vitals["max_hunger"]),
	]
	lines.append(_summary_label.text)
	_last_summary_text = "\n".join(lines)


func get_summary_text() -> String:
	return _last_summary_text


func _potential_color(potential: float) -> Color:
	if potential >= 120.0:
		return Color(0.55, 0.94, 0.65, 1.0)
	if potential >= 100.0:
		return Color(0.74, 0.90, 0.78, 1.0)
	if potential >= 50.0:
		return Color(0.96, 0.82, 0.48, 1.0)
	return Color(0.95, 0.52, 0.46, 1.0)
