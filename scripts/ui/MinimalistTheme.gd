extends RefCounted

## Variant E ("Minimalist Edge HUD") shared theme & StyleBox factory for Echoes of the Wild.
## Provides translucent smoked-glass panels, 1px warm-gold hairline borders,
## and consistent styling for HUD Widgets, Floating Windows, buttons, slots, bars, and pills.

const COLOR_HUD_BG: Color = Color(0.08, 0.08, 0.07, 0.72)
const COLOR_WINDOW_BG: Color = Color(0.11, 0.10, 0.09, 0.86)
const COLOR_HEADER_BG: Color = Color(0.12, 0.11, 0.09, 0.84)
const COLOR_PILL_BG: Color = Color(0.08, 0.08, 0.07, 0.78)

const COLOR_BORDER: Color = Color(0.78, 0.68, 0.47, 0.55)
const COLOR_BORDER_SUBTLE: Color = Color(0.78, 0.68, 0.47, 0.28)
const COLOR_BORDER_UNLOCKED: Color = Color(0.90, 0.78, 0.52, 0.88)

const COLOR_TEXT: Color = Color(0.95, 0.93, 0.88, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.70, 0.67, 0.60, 1.0)
const COLOR_ACCENT: Color = Color(0.90, 0.78, 0.52, 1.0)

const COLOR_HP: Color = Color(0.86, 0.28, 0.26, 0.94)
const COLOR_MP: Color = Color(0.36, 0.56, 0.94, 0.94)
const COLOR_STAMINA: Color = Color(0.32, 0.76, 0.48, 0.94)
const COLOR_HUNGER: Color = Color(0.88, 0.64, 0.26, 0.94)
const COLOR_XP: Color = Color(0.46, 0.72, 0.90, 0.94)
const COLOR_DANGER: Color = Color(0.86, 0.30, 0.28, 1.0)
const COLOR_SUCCESS: Color = Color(0.42, 0.78, 0.52, 1.0)

const COLOR_BAR_BG: Color = Color(0.05, 0.05, 0.05, 0.72)
const COLOR_SLOT_BG: Color = Color(0.09, 0.09, 0.08, 0.76)
const COLOR_SLOT_ACTIVE: Color = Color(0.90, 0.78, 0.52, 1.0)

const COLOR_BTN_BG: Color = Color(0.13, 0.12, 0.11, 0.80)
const COLOR_BTN_HOVER: Color = Color(0.22, 0.20, 0.17, 0.92)
const COLOR_BTN_ACTIVE: Color = Color(0.28, 0.24, 0.18, 0.95)


static func get_palette() -> Dictionary:
	return {
		"hud_bg": COLOR_HUD_BG,
		"window_bg": COLOR_WINDOW_BG,
		"header_bg": COLOR_HEADER_BG,
		"pill_bg": COLOR_PILL_BG,
		"border": COLOR_BORDER,
		"border_subtle": COLOR_BORDER_SUBTLE,
		"border_unlocked": COLOR_BORDER_UNLOCKED,
		"text": COLOR_TEXT,
		"text_muted": COLOR_TEXT_MUTED,
		"accent": COLOR_ACCENT,
		"hp": COLOR_HP,
		"mp": COLOR_MP,
		"stamina": COLOR_STAMINA,
		"hunger": COLOR_HUNGER,
		"xp": COLOR_XP,
		"danger": COLOR_DANGER,
		"success": COLOR_SUCCESS,
		"bar_bg": COLOR_BAR_BG,
		"slot_bg": COLOR_SLOT_BG,
		"slot_active": COLOR_SLOT_ACTIVE,
		"btn_bg": COLOR_BTN_BG,
		"btn_hover": COLOR_BTN_HOVER,
		"btn_active": COLOR_BTN_ACTIVE,
	}


static func make_hud_panel_style(unlocked_highlight: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_HUD_BG
	sb.border_color = COLOR_BORDER_UNLOCKED if unlocked_highlight else COLOR_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func make_window_panel_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_WINDOW_BG
	sb.border_color = COLOR_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 6
	return sb


static func make_header_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_HEADER_BG
	sb.border_color = COLOR_BORDER_SUBTLE
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 4
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


static func make_pill_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_PILL_BG
	sb.border_color = COLOR_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


static func make_button_style(hovered: bool = false, active: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if active:
		sb.bg_color = COLOR_BTN_ACTIVE
		sb.border_color = COLOR_ACCENT
		sb.set_border_width_all(1)
	else:
		sb.bg_color = COLOR_BTN_HOVER if hovered else COLOR_BTN_BG
		sb.border_color = COLOR_ACCENT if hovered else COLOR_BORDER
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


static func make_slot_style(selected: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_SLOT_BG
	sb.border_color = COLOR_SLOT_ACTIVE if selected else COLOR_BORDER_SUBTLE
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


static func make_bar_bg_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_BAR_BG
	sb.border_color = COLOR_BORDER_SUBTLE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(1)
	return sb


static func make_bar_fill_style(fill_color: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = fill_color
	sb.set_corner_radius_all(1)
	return sb


static func style_button(btn: BaseButton, active: bool = false) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(false, active))
	btn.add_theme_stylebox_override("hover", make_button_style(true, active))
	btn.add_theme_stylebox_override("pressed", make_button_style(true, true))
	btn.add_theme_stylebox_override("focus", make_button_style(true, active))
	btn.add_theme_color_override("font_color", COLOR_TEXT)
	btn.add_theme_color_override("font_hover_color", COLOR_TEXT)
	btn.add_theme_color_override("font_pressed_color", COLOR_ACCENT)


static func style_progress_bar(bar: ProgressBar, fill_key_or_color: Variant) -> void:
	var fill_color: Color = COLOR_ACCENT
	if fill_key_or_color is Color:
		fill_color = fill_key_or_color as Color
	elif fill_key_or_color is String:
		var pal: Dictionary = get_palette()
		var key: String = String(fill_key_or_color)
		if pal.has(key) and pal[key] is Color:
			fill_color = pal[key] as Color
	bar.add_theme_stylebox_override("background", make_bar_bg_style())
	bar.add_theme_stylebox_override("fill", make_bar_fill_style(fill_color))
	bar.show_percentage = false


static func style_label(lbl: Label, font_size: int = 12, color_key: String = "text") -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	var pal: Dictionary = get_palette()
	var col: Color = pal.get(color_key, COLOR_TEXT) as Color
	lbl.add_theme_color_override("font_color", col)
