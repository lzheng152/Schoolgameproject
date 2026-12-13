extends PanelContainer

## Top-center contextual Boss HUD bar (not a WidgetManager-managed HUD Widget).
## Stays hidden until a living Boss is visible on the active floor,
## showing Boss name, HP fill, and Phase cue in strictly formula-free prose.

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

const BOSS_BAR_PHASE1_COLOR: Color = Color(0.84, 0.22, 0.24, 0.96)
const BOSS_BAR_PHASE2_COLOR: Color = Color(0.96, 0.44, 0.18, 0.98)

var _name_label: Label = null
var _phase_label: Label = null
var _hp_bar: ProgressBar = null
var _hp_label: Label = null
var _bar_fill_style: StyleBoxFlat = null
var _last_state: Dictionary = {
	"visible": false,
	"boss_uid": "",
	"boss_name": "",
	"boss_title": "",
	"phase": 1,
	"phase_label": "",
	"hp": 0,
	"max_hp": 1,
	"hp_text": "",
}


func _init() -> void:
	name = "BossHealthBarWidget"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	custom_minimum_size = Vector2(400, 52)
	add_theme_stylebox_override("panel", MinimalistTheme.make_hud_panel_style(false))
	_build_ui()


func _build_ui() -> void:
	var pad: MarginContainer = MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 5)
	pad.add_theme_constant_override("margin_bottom", 6)
	add_child(pad)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	pad.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", 13)
	_name_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_ACCENT)
	top_row.add_child(_name_label)

	_phase_label = Label.new()
	_phase_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_label.add_theme_font_size_override("font_size", 11)
	_phase_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT_MUTED)
	top_row.add_child(_phase_label)

	var bar_row: HBoxContainer = HBoxContainer.new()
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_row.add_theme_constant_override("separation", 8)
	vbox.add_child(bar_row)

	_hp_bar = ProgressBar.new()
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.show_percentage = false
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.custom_minimum_size = Vector2(0, 12)
	var bg_sb: StyleBoxFlat = StyleBoxFlat.new()
	bg_sb.bg_color = MinimalistTheme.COLOR_BAR_BG
	bg_sb.border_color = MinimalistTheme.COLOR_BORDER_SUBTLE
	bg_sb.set_border_width_all(1)
	bg_sb.set_corner_radius_all(2)
	_bar_fill_style = StyleBoxFlat.new()
	_bar_fill_style.bg_color = BOSS_BAR_PHASE1_COLOR
	_bar_fill_style.set_corner_radius_all(2)
	_hp_bar.add_theme_stylebox_override("background", bg_sb)
	_hp_bar.add_theme_stylebox_override("fill", _bar_fill_style)
	bar_row.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_label.custom_minimum_size = Vector2(84, 0)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_label.add_theme_font_size_override("font_size", 11)
	_hp_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT)
	bar_row.add_child(_hp_label)


func refresh_from_session(session: Object) -> void:
	if session == null or not session.has_method("get_visible_boss"):
		visible = false
		_last_state["visible"] = false
		return

	var boss: Dictionary = session.get_visible_boss() as Dictionary
	if boss.is_empty():
		visible = false
		_last_state["visible"] = false
		return

	var bname: String = String(boss.get("display_name", "Boss"))
	var btitle: String = String(boss.get("boss_title", ""))
	var hp: int = maxi(0, int(boss.get("hp", 0)))
	var max_hp: int = maxi(1, int(boss.get("max_hp", 1)))
	var phase: int = maxi(1, int(boss.get("boss_phase", 1)))
	var phase_text: String = _resolve_phase_label(boss, phase)
	var hp_text: String = "HP %d / %d" % [hp, max_hp]

	_name_label.text = bname
	_phase_label.text = phase_text
	_phase_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.56, 0.30, 1.0) if phase >= 2 else MinimalistTheme.COLOR_TEXT_MUTED
	)
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_bar_fill_style.bg_color = BOSS_BAR_PHASE2_COLOR if phase >= 2 else BOSS_BAR_PHASE1_COLOR
	_hp_label.text = hp_text
	visible = true

	_last_state = {
		"visible": true,
		"boss_uid": String(boss.get("uid", "")),
		"boss_name": bname,
		"boss_title": btitle,
		"phase": phase,
		"phase_label": phase_text,
		"hp": hp,
		"max_hp": max_hp,
		"hp_text": hp_text,
	}


func get_state() -> Dictionary:
	return _last_state.duplicate(true)


func _resolve_phase_label(boss: Dictionary, phase: int) -> String:
	var phases: Array = boss.get("phases", []) as Array
	for p_var: Variant in phases:
		if p_var is Dictionary and int((p_var as Dictionary).get("phase", 0)) == phase:
			var lbl: String = String((p_var as Dictionary).get("label", ""))
			if not lbl.is_empty():
				return lbl
	return "Phase II — Enraged" if phase >= 2 else "Phase I"
