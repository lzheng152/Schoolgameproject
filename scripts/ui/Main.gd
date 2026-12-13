extends Node2D

## Main Overworld scene controller: binds GameSession to WorldRenderer, Camera2D,
## NightModulate, Variant E Minimalist Edge HUD Widgets, and Floating Windows.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")
const HudWidgetFrame := preload("res://scripts/ui/HudWidgetFrame.gd")
const BossHealthBarWidgetScript := preload("res://scripts/ui/BossHealthBarWidget.gd")
const WidgetLayoutStore := preload("res://scripts/ui/WidgetLayoutStore.gd")
const WidgetManagerWindow := preload("res://scripts/ui/WidgetManagerWindow.gd")
const MinimapWidget := preload("res://scripts/ui/MinimapWidget.gd")
const PartyWindowScript := preload("res://scripts/ui/PartyWindow.gd")
const MerchantWindowScript := preload("res://scripts/ui/MerchantWindow.gd")
const DungeonClearWindowScript := preload("res://scripts/ui/DungeonClearWindow.gd")
const RunOverOverlayScript := preload("res://scripts/ui/RunOverOverlay.gd")

const TITLE_SCENE_PATH: String = "res://scenes/TitleScreen.tscn"
const CHARACTER_CREATION_SCENE_PATH: String = "res://scenes/CharacterCreation.tscn"
const HOTBAR_SLOT_COUNT: int = 6

const DAY_MODULATE: Color = Color(1.0, 1.0, 1.0, 1.0)
const NIGHT_MODULATE: Color = Color(0.38, 0.44, 0.68, 1.0)

var _session: Object = null
var _layout_file_path: String = WidgetLayoutStore.DEFAULT_PATH
var _layout_store: RefCounted = null
var _widget_manager: PanelContainer = null
var _hud_widgets: Dictionary = {}  # widget_id -> HudWidgetFrame
var _hud_widget_order: Array[String] = []

# Vitals HUD refs
var _hp_bar: ProgressBar = null
var _hp_label: Label = null
var _mp_bar: ProgressBar = null
var _mp_label: Label = null
var _stamina_bar: ProgressBar = null
var _stamina_label: Label = null
var _hunger_bar: ProgressBar = null
var _hunger_label: Label = null
var _weight_label: Label = null

# Minimap & Clock HUD refs
var _minimap: Control = null
var _minimap_header_label: Label = null
var _day_turn_label: Label = null
var _biome_label: Label = null
var _coords_label: Label = null

# Hover Inspector & Action Log refs
var _hover_tooltip_label: Label = null
var _action_log_text: RichTextLabel = null
var _boss_health_bar_widget: Control = null
var _party_widget_box: VBoxContainer = null
var _party_modal: Control = null
var _merchant_modal: Control = null
var _gold_label: Label = null
var _merchant_status_label: Label = null

# Hotbar & Quick Menu refs
var _hotbar_buttons: Array[Button] = []
var _hotbar_items: Array[Dictionary] = []
var _selected_hotbar_slot: int = 0
var _inventory_button: Button = null
var _crafting_button: Button = null
var _character_button: Button = null
var _build_button: Button = null
var _interact_button: Button = null
var _sleep_button: Button = null
var _auto_combat_button: Button = null
var _auto_style_button: Button = null
var _widgets_button: Button = null
var _party_button: Button = null
var _pause_button: Button = null

# Transient banners, timers, and gameplay state
var _auto_combat_timer: Timer = null
var _hovered_tile: Vector2i = Vector2i(-1, -1)
var _build_placement_active: bool = false
var _build_structure_id: String = ""
var _build_cursor_pos: Vector2i = Vector2i.ZERO
var _ranged_targeting_active: bool = false
var _targeting_spell_id: String = ""
var _ranged_cursor_pos: Vector2i = Vector2i(-1, -1)
var _ranged_candidates: Array[Dictionary] = []
var _ranged_candidate_idx: int = -1
var _save_file_path: String = GameSessionScript.DEFAULT_SAVE_PATH
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_timer: Timer = null
var _run_over_overlay: Control = null
var _dungeon_clear_window: Control = null

@onready var _world_renderer: Node2D = %WorldRenderer
@onready var _camera: Camera2D = %PlayerCamera
@onready var _night_modulate: CanvasModulate = %NightModulate
@onready var _hud_widgets_layer: Control = %HudWidgetsLayer
@onready var _floating_windows_layer: Control = %FloatingWindowsLayer

@onready var _character_sheet_modal: Control = %CharacterSheetModal
@onready var _inventory_modal: Control = %InventoryModal
@onready var _crafting_modal: Control = %CraftingModal
@onready var _build_modal: Control = %BuildModal
@onready var _chest_modal: Control = %ChestModal
@onready var _pause_menu_modal: Control = %PauseMenuModal
@onready var _build_banner: PanelContainer = %BuildBanner
@onready var _build_banner_label: Label = %BuildBannerLabel


func _ready() -> void:
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null and app_state.get("active_session") != null:
		_session = app_state.get("active_session")
	else:
		_session = GameSessionScript.new()
		_session.start_new_game(12345)
		if app_state != null:
			app_state.set("active_session", _session)

	_world_renderer.call("bind_session", _session)
	_session.set_save_file_path(_save_file_path)
	if not _session.is_connected("run_over", _on_session_run_over):
		_session.connect("run_over", _on_session_run_over)
	if not _session.is_connected("dungeon_cleared", _on_session_dungeon_cleared):
		_session.connect("dungeon_cleared", _on_session_dungeon_cleared)
	_build_hud_widgets()
	_setup_party_modal()
	_setup_merchant_modal()
	_setup_dungeon_clear_window()
	_setup_widget_manager()
	_setup_banners_and_timers()
	_setup_run_over_overlay()
	_connect_modal_signals()
	_sync_all_views()


func _register_unique_node(node: Node, node_name: String) -> void:
	node.name = node_name
	node.owner = self
	node.unique_name_in_owner = true


func _build_hud_widgets() -> void:
	_hud_widgets.clear()
	_hud_widget_order.clear()

	# 1. Top-Left: Vitals & Carry Weight (razor-thin smoked-glass panel)
	var vitals_w: PanelContainer = HudWidgetFrame.new()
	var vitals_body: VBoxContainer = vitals_w.setup("vitals", "Vitals", Vector2(10, 10), Vector2(226, 108), false, true)
	_hud_widgets_layer.add_child(vitals_w)
	_build_vitals_content(vitals_body)
	_register_hud_widget(vitals_w)

	# 2. Top-Center: Hover Inspector pill
	var hover_w: PanelContainer = HudWidgetFrame.new()
	var hover_body: VBoxContainer = hover_w.setup("hover", "Hover Inspector", Vector2(440, 10), Vector2(400, 28), false, true)
	_hud_widgets_layer.add_child(hover_w)
	_build_hover_content(hover_body)
	_register_hud_widget(hover_w)

	# 3. Top-Right: Live Minimap (128x128 pixel-crisp Overworld/Dungeon map + header)
	var minimap_w: PanelContainer = HudWidgetFrame.new()
	var minimap_body: VBoxContainer = minimap_w.setup("minimap", "Minimap", Vector2(1078, 10), Vector2(192, 160), false, true)
	_hud_widgets_layer.add_child(minimap_w)
	_build_minimap_content(minimap_body)
	_register_hud_widget(minimap_w)

	# 4. Top-Right (below Minimap): World Clock & Biome
	var clock_w: PanelContainer = HudWidgetFrame.new()
	var clock_body: VBoxContainer = clock_w.setup("clock", "Clock & Biome", Vector2(1040, 176), Vector2(230, 62), false, true)
	_hud_widgets_layer.add_child(clock_w)
	_build_clock_content(clock_body)
	_register_hud_widget(clock_w)

	# 5. Bottom-Left: Fade-backed Action Log
	var log_w: PanelContainer = HudWidgetFrame.new()
	var log_body: VBoxContainer = log_w.setup("action_log", "Action Log", Vector2(10, 566), Vector2(348, 144), false, true)
	_hud_widgets_layer.add_child(log_w)
	_build_action_log_content(log_body)
	_register_hud_widget(log_w)

	# 6. Bottom-Center: Hotbar + Inline Quick Menu strip
	var hotbar_w: PanelContainer = HudWidgetFrame.new()
	var hotbar_body: VBoxContainer = hotbar_w.setup("hotbar", "Hotbar", Vector2(370, 610), Vector2(660, 100), false, true)
	_hud_widgets_layer.add_child(hotbar_w)
	_build_hotbar_and_quick_menu_content(hotbar_body)
	_register_hud_widget(hotbar_w)

	# 7. Top-Left (below Vitals): Party & Mount HUD Widget
	var party_w: PanelContainer = HudWidgetFrame.new()
	var party_body: VBoxContainer = party_w.setup("party", "Party", Vector2(10, 148), Vector2(226, 118), false, true)
	_hud_widgets_layer.add_child(party_w)
	_build_party_widget_content(party_body)
	_register_hud_widget(party_w)

	# 8. Top-Center (below Hover Inspector): Contextual Boss Health Bar Widget
	_boss_health_bar_widget = BossHealthBarWidgetScript.new()
	_boss_health_bar_widget.position = Vector2(440, 44)
	_hud_widgets_layer.add_child(_boss_health_bar_widget)
	_register_unique_node(_boss_health_bar_widget, "BossHealthBarWidget")


func get_boss_health_bar_widget() -> Control:
	return _boss_health_bar_widget


func _register_hud_widget(widget: PanelContainer) -> void:
	var wid: String = String(widget.get("widget_id"))
	_hud_widgets[wid] = widget
	if not _hud_widget_order.has(wid):
		_hud_widget_order.append(wid)


func _build_vitals_content(parent: VBoxContainer) -> void:
	parent.add_theme_constant_override("separation", 3)

	var specs: Array = [
		["hp", "HP 100/100", "HpLabel", "HpBar"],
		["mp", "MP 30/30", "MpLabel", "MpBar"],
		["stamina", "STA 100/100", "StaminaLabel", "StaminaBar"],
		["hunger", "HUN 100/100", "HungerLabel", "HungerBar"],
	]
	for spec_var: Variant in specs:
		var spec: Array = spec_var as Array
		var key: String = String(spec[0])
		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 6)
		parent.add_child(row)

		var lbl: Label = Label.new()
		lbl.text = String(spec[1])
		lbl.custom_minimum_size = Vector2(78, 0)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_label(lbl, 10, "text")
		row.add_child(lbl)
		_register_unique_node(lbl, String(spec[2]))

		var bar: ProgressBar = ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(0, 8)
		bar.value = 100.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_progress_bar(bar, key)
		row.add_child(bar)
		_register_unique_node(bar, String(spec[3]))

		match key:
			"hp":
				_hp_label = lbl
				_hp_bar = bar
			"mp":
				_mp_label = lbl
				_mp_bar = bar
			"stamina":
				_stamina_label = lbl
				_stamina_bar = bar
			"hunger":
				_hunger_label = lbl
				_hunger_bar = bar

	_weight_label = Label.new()
	_weight_label.text = "Load: 0.0 / 17.0 kg (Light)"
	_weight_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_weight_label, 10, "text_muted")
	parent.add_child(_weight_label)
	_register_unique_node(_weight_label, "WeightLabel")

	_gold_label = Label.new()
	_gold_label.text = "Gold: 0 g"
	_gold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_gold_label, 10, "accent")
	parent.add_child(_gold_label)
	_register_unique_node(_gold_label, "GoldLabel")


func _build_hover_content(parent: VBoxContainer) -> void:
	_hover_tooltip_label = Label.new()
	_hover_tooltip_label.text = "Hover any tile to inspect"
	_hover_tooltip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_tooltip_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hover_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_hover_tooltip_label, 11, "text_muted")
	parent.add_child(_hover_tooltip_label)
	_register_unique_node(_hover_tooltip_label, "HoverTooltipLabel")


func _build_minimap_content(parent: VBoxContainer) -> void:
	parent.add_theme_constant_override("separation", 2)
	_minimap_header_label = Label.new()
	_minimap_header_label.text = "Overworld"
	_minimap_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_minimap_header_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_minimap_header_label.custom_minimum_size = Vector2(178, 14)
	_minimap_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_minimap_header_label, 10, "accent")
	parent.add_child(_minimap_header_label)
	_register_unique_node(_minimap_header_label, "MinimapHeaderLabel")

	_minimap = MinimapWidget.new()
	_minimap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(_minimap)
	_register_unique_node(_minimap, "MinimapCanvas")
	_minimap.call("bind_session", _session, Vector2(128, 128))


func _build_clock_content(parent: VBoxContainer) -> void:
	parent.add_theme_constant_override("separation", 2)

	_day_turn_label = Label.new()
	_day_turn_label.text = "Day 1 • 0/240 • Day"
	_day_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_day_turn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_day_turn_label, 11, "accent")
	parent.add_child(_day_turn_label)
	_register_unique_node(_day_turn_label, "DayTurnLabel")

	_biome_label = Label.new()
	_biome_label.text = "Lush Meadow & Forest (Elev 0)"
	_biome_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_biome_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_biome_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_biome_label, 11, "text")
	parent.add_child(_biome_label)
	_register_unique_node(_biome_label, "BiomeLabel")

	_coords_label = Label.new()
	_coords_label.text = "Pos (8, 12) • Seed 12345"
	_coords_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coords_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_coords_label, 10, "text_muted")
	parent.add_child(_coords_label)
	_register_unique_node(_coords_label, "CoordsLabel")

	_merchant_status_label = Label.new()
	_merchant_status_label.text = "Merchant in camp"
	_merchant_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_merchant_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(_merchant_status_label, 10, "accent")
	parent.add_child(_merchant_status_label)
	_register_unique_node(_merchant_status_label, "MerchantStatusLabel")


func _build_action_log_content(parent: VBoxContainer) -> void:
	_action_log_text = RichTextLabel.new()
	_action_log_text.bbcode_enabled = true
	_action_log_text.scroll_active = true
	_action_log_text.scroll_following = true
	_action_log_text.custom_minimum_size = Vector2(0, 128)
	_action_log_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_action_log_text.mouse_filter = Control.MOUSE_FILTER_PASS
	_action_log_text.add_theme_font_size_override("normal_font_size", 11)
	_action_log_text.add_theme_color_override("default_color", MinimalistTheme.COLOR_TEXT)
	parent.add_child(_action_log_text)
	_register_unique_node(_action_log_text, "ActionLogText")


func _build_hotbar_and_quick_menu_content(parent: VBoxContainer) -> void:
	parent.add_theme_constant_override("separation", 5)

	# Row 1: 6 numbered Hotbar slots
	var slots_row: HBoxContainer = HBoxContainer.new()
	slots_row.mouse_filter = Control.MOUSE_FILTER_PASS
	slots_row.add_theme_constant_override("separation", 4)
	parent.add_child(slots_row)

	_hotbar_buttons.clear()
	for i: int in range(HOTBAR_SLOT_COUNT):
		var slot_btn: Button = Button.new()
		slot_btn.custom_minimum_size = Vector2(98, 42)
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.text = "%d\n—" % (i + 1)
		slot_btn.add_theme_font_size_override("font_size", 10)
		slot_btn.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT)
		slot_btn.add_theme_color_override("font_hover_color", MinimalistTheme.COLOR_ACCENT)
		slot_btn.add_theme_stylebox_override("normal", MinimalistTheme.make_slot_style(i == _selected_hotbar_slot))
		slot_btn.add_theme_stylebox_override("hover", MinimalistTheme.make_slot_style(true))
		slot_btn.add_theme_stylebox_override("pressed", MinimalistTheme.make_slot_style(true))
		slot_btn.add_theme_stylebox_override("focus", MinimalistTheme.make_slot_style(i == _selected_hotbar_slot))
		var captured_idx: int = i
		slot_btn.pressed.connect(func() -> void: _on_hotbar_slot_pressed(captured_idx))
		slots_row.add_child(slot_btn)
		_hotbar_buttons.append(slot_btn)

	# Row 2: Inline Quick Menu & Auto-Combat strip
	var menu_row: HBoxContainer = HBoxContainer.new()
	menu_row.mouse_filter = Control.MOUSE_FILTER_PASS
	menu_row.add_theme_constant_override("separation", 4)
	parent.add_child(menu_row)

	_inventory_button = _make_quick_btn("[I] Bag", "InventoryButton", toggle_inventory, menu_row)
	_character_button = _make_quick_btn("[K] Char", "CharacterButton", toggle_character_sheet, menu_row)
	_crafting_button = _make_quick_btn("[C] Craft", "CraftingButton", toggle_crafting, menu_row)
	_build_button = _make_quick_btn("[B] Build", "BuildButton", toggle_build_menu, menu_row)
	_interact_button = _make_quick_btn("[E] Act", "InteractButton", func() -> void: execute_interact(), menu_row)
	_sleep_button = _make_quick_btn("[R] Sleep", "SleepButton", func() -> void: execute_sleep(), menu_row)
	_auto_combat_button = _make_quick_btn("[F] Auto", "AutoCombatButton", func() -> void: execute_toggle_auto_combat(), menu_row)
	_auto_style_button = _make_quick_btn("[G] Bal", "AutoStyleButton", func() -> void: execute_cycle_auto_style(), menu_row)
	_party_button = _make_quick_btn("[P] Party", "PartyButton", toggle_party, menu_row)
	_widgets_button = _make_quick_btn("[Tab] HUD", "WidgetsButton", toggle_widget_manager, menu_row)
	_pause_button = _make_quick_btn("[Esc] Menu", "PauseButton", toggle_pause_menu, menu_row)


func _build_party_widget_content(parent: VBoxContainer) -> void:
	parent.add_theme_constant_override("separation", 4)
	_party_widget_box = VBoxContainer.new()
	_party_widget_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_widget_box.add_theme_constant_override("separation", 4)
	_party_widget_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_party_widget_box)


func _setup_party_modal() -> void:
	if _floating_windows_layer == null:
		return
	_party_modal = PartyWindowScript.new()
	_party_modal.visible = false
	_floating_windows_layer.add_child(_party_modal)
	_register_unique_node(_party_modal, "PartyModal")
	_party_modal.connect("close_requested", _close_party_modal)
	_party_modal.connect("session_changed", _on_inventory_session_changed)


func _setup_merchant_modal() -> void:
	if _floating_windows_layer == null:
		return
	_merchant_modal = MerchantWindowScript.new()
	_merchant_modal.visible = false
	_floating_windows_layer.add_child(_merchant_modal)
	_register_unique_node(_merchant_modal, "MerchantModal")
	_merchant_modal.connect("close_requested", _close_merchant_modal)
	_merchant_modal.connect("session_changed", _on_inventory_session_changed)


func _setup_dungeon_clear_window() -> void:
	if _floating_windows_layer == null:
		return
	_dungeon_clear_window = DungeonClearWindowScript.new()
	_dungeon_clear_window.visible = false
	_floating_windows_layer.add_child(_dungeon_clear_window)
	_register_unique_node(_dungeon_clear_window, "DungeonClearWindow")
	_dungeon_clear_window.connect("close_requested", _close_dungeon_clear_window)


func _on_session_dungeon_cleared(summary: Dictionary) -> void:
	if _dungeon_clear_window == null:
		return
	_dungeon_clear_window.call("show_summary", summary)
	_dungeon_clear_window.visible = true
	_dungeon_clear_window.move_to_front()


func _close_dungeon_clear_window() -> void:
	if _dungeon_clear_window != null and _dungeon_clear_window.visible:
		_play_sfx("ui_click")
		_dungeon_clear_window.visible = false


func get_dungeon_clear_window() -> Control:
	return _dungeon_clear_window


func _make_quick_btn(label_text: String, unique_node_name: String, cb: Callable, parent: HBoxContainer) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 10)
	MinimalistTheme.style_button(btn, false)
	btn.pressed.connect(cb)
	parent.add_child(btn)
	_register_unique_node(btn, unique_node_name)
	return btn


func _setup_widget_manager() -> void:
	_layout_store = WidgetLayoutStore.new(_layout_file_path)
	var ordered_widgets: Array = []
	for wid: String in _hud_widget_order:
		var w: PanelContainer = _hud_widgets[wid] as PanelContainer
		_layout_store.call("register_widget", w)
		ordered_widgets.append(w)

	_layout_store.call("load_from_disk")

	if _widget_manager != null and is_instance_valid(_widget_manager):
		var old_parent: Node = _widget_manager.get_parent()
		if old_parent != null:
			old_parent.remove_child(_widget_manager)
		_widget_manager.queue_free()

	_widget_manager = WidgetManagerWindow.new()
	_floating_windows_layer.add_child(_widget_manager)
	_widget_manager.call("setup_manager", _layout_store, ordered_widgets, Vector2(490, 140), Vector2(280, 320))
	_widget_manager.visible = false
	_widget_manager.connect("close_requested", func(_wid: String) -> void: close_widget_manager())
	_register_unique_node(_widget_manager, "WidgetManagerWindow")


func _setup_banners_and_timers() -> void:
	if _build_banner != null:
		_build_banner.add_theme_stylebox_override("panel", MinimalistTheme.make_pill_style())
	if _build_banner_label != null:
		MinimalistTheme.style_label(_build_banner_label, 12, "accent")

	var hud_layer: CanvasLayer = get_node_or_null("HUD") as CanvasLayer
	if hud_layer != null:
		_toast_panel = PanelContainer.new()
		_toast_panel.name = "SaveToastPanel"
		_toast_panel.visible = false
		_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_panel.anchor_left = 0.5
		_toast_panel.anchor_right = 0.5
		_toast_panel.offset_left = -220.0
		_toast_panel.offset_top = 48.0
		_toast_panel.offset_right = 220.0
		_toast_panel.offset_bottom = 82.0
		_toast_panel.add_theme_stylebox_override("panel", MinimalistTheme.make_pill_style())

		_toast_label = Label.new()
		_toast_label.name = "SaveToastLabel"
		_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_label(_toast_label, 12, "success")
		_toast_panel.add_child(_toast_label)
		hud_layer.add_child(_toast_panel)

	_toast_timer = Timer.new()
	_toast_timer.wait_time = 2.4
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(func() -> void:
		if _toast_panel != null:
			_toast_panel.visible = false
	)
	add_child(_toast_timer)

	_auto_combat_timer = Timer.new()
	_auto_combat_timer.wait_time = 0.25
	_auto_combat_timer.one_shot = false
	_auto_combat_timer.timeout.connect(_on_auto_combat_tick)
	add_child(_auto_combat_timer)


func _connect_modal_signals() -> void:
	_character_sheet_modal.connect("close_requested", _close_character_sheet)
	_character_sheet_modal.connect("spell_hotbar_slot_requested", _on_spell_hotbar_slot_requested)
	_inventory_modal.connect("close_requested", _close_inventory)
	_inventory_modal.connect("session_changed", _on_inventory_session_changed)
	_crafting_modal.connect("close_requested", _close_crafting)
	_crafting_modal.connect("session_changed", _on_crafting_session_changed)
	_build_modal.connect("close_requested", _close_build_menu)
	_build_modal.connect("placement_mode_requested", start_build_placement)
	_chest_modal.connect("close_requested", _close_chest_modal)
	_chest_modal.connect("session_changed", _on_inventory_session_changed)
	_pause_menu_modal.connect("resume_requested", close_pause_menu)
	_pause_menu_modal.connect("save_requested", func() -> void: execute_quick_save())
	_pause_menu_modal.connect("load_requested", func() -> void: execute_quick_load())
	_pause_menu_modal.connect("return_to_title_requested", return_to_title_screen)


# ============================================================================
# PUBLIC HOOKS (FOR #16/#17 FLOATING WINDOWS, WIDGET MANAGER & TESTS)
# ============================================================================
func get_session() -> Object:
	return _session


func refresh_ui() -> void:
	_sync_all_views()


func get_hud_widgets_layer() -> Control:
	return _hud_widgets_layer


func get_floating_windows_layer() -> Control:
	return _floating_windows_layer


func get_widget_layout_store() -> RefCounted:
	return _layout_store


func get_widget_manager_window() -> PanelContainer:
	return _widget_manager


func get_party_modal() -> Control:
	return _party_modal


func get_run_over_overlay() -> Control:
	return _run_over_overlay


func is_run_over_visible() -> bool:
	return _run_over_overlay != null and _run_over_overlay.visible


func get_new_run_target_scene() -> String:
	return CHARACTER_CREATION_SCENE_PATH


func get_title_screen_target_scene() -> String:
	return TITLE_SCENE_PATH


func _setup_run_over_overlay() -> void:
	var hud_layer: Node = get_node_or_null("HUD")
	if hud_layer == null:
		return
	_run_over_overlay = RunOverOverlayScript.new()
	_run_over_overlay.name = "RunOverOverlay"
	_run_over_overlay.visible = false
	hud_layer.add_child(_run_over_overlay)
	_run_over_overlay.connect("new_run_requested", open_new_run_from_run_over)
	_run_over_overlay.connect("title_screen_requested", return_to_title_screen)


func _on_session_run_over(summary: Dictionary) -> void:
	_show_run_over_screen(summary)


func _show_run_over_screen(summary: Dictionary) -> void:
	cancel_build_placement()
	_close_all_modals()
	if _auto_combat_timer != null:
		_auto_combat_timer.stop()
	if _run_over_overlay != null:
		_run_over_overlay.call("show_summary", summary)
		_run_over_overlay.move_to_front()
	_update_hud()


func open_new_run_from_run_over() -> void:
	_play_sfx("ui_click")
	if _auto_combat_timer != null:
		_auto_combat_timer.stop()
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("active_session", null)
	get_tree().change_scene_to_file(CHARACTER_CREATION_SCENE_PATH)


func get_hud_widget(widget_id: String) -> PanelContainer:
	if _hud_widgets.has(widget_id):
		return _hud_widgets[widget_id] as PanelContainer
	return null


func get_hud_widgets() -> Dictionary:
	return _hud_widgets.duplicate()


func get_minimap_widget() -> Control:
	return _minimap


func set_layout_file_path(path: String) -> void:
	_layout_file_path = path if not path.is_empty() else WidgetLayoutStore.DEFAULT_PATH
	_setup_widget_manager()


func get_layout_file_path() -> String:
	return _layout_file_path


func open_widget_manager() -> void:
	if _widget_manager == null:
		return
	_play_sfx("ui_click")
	_widget_manager.visible = true
	_widget_manager.call("refresh")
	if _widget_manager.has_method("raise_window"):
		_widget_manager.call("raise_window")
	else:
		_widget_manager.move_to_front()


func close_widget_manager() -> void:
	if _widget_manager != null and _widget_manager.visible:
		_play_sfx("ui_click")
		_widget_manager.visible = false


func toggle_widget_manager() -> void:
	if _widget_manager != null and _widget_manager.visible:
		close_widget_manager()
	else:
		open_widget_manager()


# ============================================================================
# HOTBAR SELECTION & QUICK USE
# ============================================================================
func get_selected_hotbar_slot() -> int:
	return _selected_hotbar_slot


func get_hotbar_slots() -> Array[Dictionary]:
	return _hotbar_items.duplicate(true)


func get_hotbar_buttons() -> Array[Button]:
	return _hotbar_buttons.duplicate()


func select_hotbar_slot(idx: int) -> Dictionary:
	_selected_hotbar_slot = clampi(idx, 0, HOTBAR_SLOT_COUNT - 1)
	_refresh_hotbar_button_styles()
	if _selected_hotbar_slot < _hotbar_items.size():
		return _hotbar_items[_selected_hotbar_slot] as Dictionary
	return {}


func slot_spell_on_hotbar(slot_idx: int, spell_id: String) -> bool:
	if _session == null:
		return false
	var ok: bool = bool(_session.pin_spell_to_hotbar(slot_idx, spell_id))
	if ok:
		_refresh_hotbar()
	return ok


func clear_hotbar_spell_slot(slot_idx: int) -> void:
	if _session == null:
		return
	_session.clear_hotbar_spell_slot(slot_idx)
	_refresh_hotbar()


func _on_spell_hotbar_slot_requested(spell_id: String) -> void:
	if _session == null:
		return
	var target_slot: int = clampi(_selected_hotbar_slot, 0, HOTBAR_SLOT_COUNT - 1)
	if slot_spell_on_hotbar(target_slot, spell_id):
		_play_sfx("ui_click")
		var sdef: Dictionary = _session.get_registry().get_spell(spell_id)
		var sname: String = String(sdef.get("display_name", spell_id.replace("_", " ").capitalize()))
		_show_toast("Pinned %s to Hotbar slot %d." % [sname, target_slot + 1], false)
		_sync_all_views()
	else:
		_play_sfx("bump")


func use_hotbar_slot(idx: int) -> Dictionary:
	var item: Dictionary = select_hotbar_slot(idx)
	if item.is_empty() or _session == null:
		return {"ok": false, "reason": "empty_slot"}
	if String(item.get("kind", "")) == "spell":
		var sid: String = String(item.get("spell_id", ""))
		var target_type: String = String(item.get("target_type", "enemy"))
		if target_type == "self":
			var cast_res: Dictionary = _session.cast_spell(sid)
			_play_sfx(String(cast_res.get("sfx", "gather" if bool(cast_res.get("ok", false)) else "bump")))
			_sync_all_views()
			return cast_res
		var entered: bool = enter_spell_targeting(sid)
		return {
			"ok": entered,
			"action": "enter_spell_targeting",
			"spell_id": sid,
		}
	var uid: String = String(item.get("uid", ""))
	var res: Dictionary = _session.use_hotbar_item(uid)
	_play_sfx(String(res.get("sfx", "ui_click" if bool(res.get("ok", false)) else "bump")))
	_sync_all_views()
	return res


func _on_hotbar_slot_pressed(idx: int) -> void:
	_play_sfx("ui_click")
	if idx == _selected_hotbar_slot and idx < _hotbar_items.size():
		use_hotbar_slot(idx)
	else:
		select_hotbar_slot(idx)


func _make_hotbar_spell_entry(spell_id: String) -> Dictionary:
	var sdef: Dictionary = _session.get_registry().get_spell(spell_id)
	return {
		"kind": "spell",
		"spell_id": spell_id,
		"display_name": String(sdef.get("display_name", spell_id.capitalize())),
		"mp_cost": int(_session.get_spell_mp_cost(spell_id)),
		"target_type": String(sdef.get("target_type", "enemy")),
		"description": String(sdef.get("description", "")),
	}


func _refresh_hotbar() -> void:
	if _session == null:
		return

	# Read validated pinned spells from GameSession and collect unpinned known spells
	var valid_pins: Dictionary = _session.get_hotbar_pinned_spells()
	var pinned_ids: Dictionary = {}
	for k: Variant in valid_pins.keys():
		pinned_ids[String(valid_pins[k])] = true

	var spell_entries: Array[Dictionary] = []
	for sid: String in _session.get_known_spells():
		if not pinned_ids.has(sid):
			spell_entries.append(_make_hotbar_spell_entry(sid))

	var raw_items: Array[Dictionary] = _session.get_inventory_items()
	var tier1_items: Array[Dictionary] = []
	var tier2_items: Array[Dictionary] = []
	var tier3_items: Array[Dictionary] = []
	for item: Dictionary in raw_items:
		var tier: int = GameSessionScript.get_hotbar_item_tier(item)
		if tier == 1:
			tier1_items.append(item)
		elif tier == 2:
			tier2_items.append(item)
		else:
			tier3_items.append(item)

	var fill_queue: Array[Dictionary] = []
	for bucket: Array[Dictionary] in [spell_entries, tier1_items, tier2_items, tier3_items]:
		for entry: Dictionary in bucket:
			fill_queue.append(entry)

	_hotbar_items.clear()
	var q_idx: int = 0
	for slot_i: int in range(HOTBAR_SLOT_COUNT):
		if valid_pins.has(slot_i):
			_hotbar_items.append(_make_hotbar_spell_entry(String(valid_pins[slot_i])))
		elif q_idx < fill_queue.size():
			_hotbar_items.append(fill_queue[q_idx])
			q_idx += 1
		else:
			_hotbar_items.append({})

	for i: int in range(_hotbar_buttons.size()):
		var btn: Button = _hotbar_buttons[i]
		var entry: Dictionary = _hotbar_items[i] if i < _hotbar_items.size() else {}
		if not entry.is_empty():
			if String(entry.get("kind", "")) == "spell":
				var sname: String = String(entry.get("display_name", "Spell"))
				var short_sp: String = sname.substr(0, 9) if sname.length() > 9 else sname
				var mp_c: int = int(entry.get("mp_cost", 0))
				btn.text = "%d\n%s" % [i + 1, short_sp]
				btn.tooltip_text = "%s (%d MP) — %s" % [sname, mp_c, String(entry.get("description", ""))]
			else:
				var dname: String = String(entry.get("display_name", "Item"))
				var parts: PackedStringArray = dname.split(" ")
				var short_name: String = parts[parts.size() - 1] if not parts.is_empty() else dname
				if short_name.length() > 9:
					short_name = short_name.substr(0, 9)
				var cnt: int = int(entry.get("count", 1))
				var suffix: String = " x%d" % cnt if cnt > 1 else ""
				btn.text = "%d\n%s%s" % [i + 1, short_name, suffix]
				btn.tooltip_text = dname
		else:
			btn.text = "%d\n—" % (i + 1)
			btn.tooltip_text = "Empty Hotbar Slot %d" % (i + 1)
	_refresh_hotbar_button_styles()


func _refresh_hotbar_button_styles() -> void:
	for i: int in range(_hotbar_buttons.size()):
		var btn: Button = _hotbar_buttons[i]
		var is_sel: bool = (i == _selected_hotbar_slot)
		btn.add_theme_stylebox_override("normal", MinimalistTheme.make_slot_style(is_sel))
		btn.add_theme_stylebox_override("focus", MinimalistTheme.make_slot_style(is_sel))
		btn.add_theme_color_override("font_color", MinimalistTheme.COLOR_ACCENT if is_sel else MinimalistTheme.COLOR_TEXT)


# ============================================================================
# MODALS, SAVE/LOAD & PAUSE
# ============================================================================
func _close_all_modals() -> void:
	_character_sheet_modal.visible = false
	_inventory_modal.visible = false
	_crafting_modal.visible = false
	_build_modal.visible = false
	_chest_modal.visible = false
	if _party_modal != null:
		_party_modal.visible = false
	if _merchant_modal != null:
		_merchant_modal.visible = false
	if _dungeon_clear_window != null:
		_dungeon_clear_window.visible = false
	if _widget_manager != null:
		_widget_manager.visible = false
	if _pause_menu_modal != null:
		_pause_menu_modal.visible = false


func _get_visible_floating_windows_top_to_bottom() -> Array[Control]:
	var windows: Array[Control] = []
	if _floating_windows_layer == null:
		return windows
	var children: Array[Node] = _floating_windows_layer.get_children()
	for i: int in range(children.size() - 1, -1, -1):
		var child: Node = children[i]
		if child == _pause_menu_modal:
			continue
		if child is Control and (child as Control).visible:
			windows.append(child as Control)
	return windows


func _close_floating_window(win: Control) -> void:
	if win == _chest_modal:
		_close_chest_modal()
	elif win == _build_modal:
		_close_build_menu()
	elif win == _crafting_modal:
		_close_crafting()
	elif win == _inventory_modal:
		_close_inventory()
	elif win == _character_sheet_modal:
		_close_character_sheet()
	elif win == _party_modal:
		_close_party_modal()
	elif win == _merchant_modal:
		_close_merchant_modal()
	elif win == _dungeon_clear_window:
		_close_dungeon_clear_window()
	elif win == _widget_manager:
		close_widget_manager()
	elif win != null:
		_play_sfx("ui_click")
		win.visible = false


func set_save_file_path(path: String) -> void:
	_save_file_path = path if not path.is_empty() else GameSessionScript.DEFAULT_SAVE_PATH
	if _session != null:
		_session.set_save_file_path(_save_file_path)


func get_save_file_path() -> String:
	return _save_file_path


func open_pause_menu(status_text: String = "") -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	_close_all_modals()
	if _auto_combat_timer != null:
		_auto_combat_timer.stop()
	_pause_menu_modal.visible = true
	_pause_menu_modal.move_to_front()
	_pause_menu_modal.call("refresh_state", GameSessionScript.has_save_file(_save_file_path), status_text)


func close_pause_menu() -> void:
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		_play_sfx("ui_click")
		_pause_menu_modal.call("close_controls")
		_pause_menu_modal.visible = false
		if _auto_combat_timer != null and _session != null and bool(_session.get_auto_combat_state().get("enabled", false)):
			_auto_combat_timer.start()


func toggle_pause_menu() -> void:
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		close_pause_menu()
	else:
		open_pause_menu()


func return_to_title_screen() -> void:
	_play_sfx("ui_click")
	if _auto_combat_timer != null:
		_auto_combat_timer.stop()
	if _session != null and bool(_session.is_run_over()):
		var app_state: Node = get_node_or_null("/root/AppState")
		if app_state != null:
			app_state.set("active_session", null)
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func execute_quick_save() -> Dictionary:
	if _session == null:
		return {"ok": false, "reason": "no_session"}
	if bool(_session.is_run_over()):
		return {"ok": false, "reason": "run_over", "run_over": true}
	var res: Dictionary = _session.save_to_file(_save_file_path)
	_play_sfx(String(res.get("sfx", "save")))
	var ok: bool = bool(res.get("ok", false))
	var msg: String = "Game Saved! (Day %d, Turn %d/%d)" % [
		int(res.get("day", 1)),
		int(res.get("turn_in_day", 0)),
		GameSessionScript.TURNS_PER_DAY,
	] if ok else "Save Failed: %s" % String(res.get("reason", "error"))
	_show_toast(msg, not ok)
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		_pause_menu_modal.call("refresh_state", GameSessionScript.has_save_file(_save_file_path), msg)
	_sync_all_views()
	return res


func execute_quick_load() -> Dictionary:
	if _session == null:
		return {"ok": false, "reason": "no_session"}
	var res: Dictionary = _session.load_from_file(_save_file_path)
	_play_sfx(String(res.get("sfx", "save")))
	var ok: bool = bool(res.get("ok", false))
	if not ok:
		var err_msg: String = "No save file found." if String(res.get("reason", "")) == "file_not_found" else "Load Failed: %s" % String(res.get("reason", "error"))
		_show_toast(err_msg, true)
		if _pause_menu_modal != null and _pause_menu_modal.visible:
			_pause_menu_modal.call("set_status_message", err_msg, true)
		return res

	cancel_build_placement()
	_close_all_modals()
	if _auto_combat_timer != null:
		if bool(_session.get_auto_combat_state().get("enabled", false)):
			_auto_combat_timer.start()
		else:
			_auto_combat_timer.stop()
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("active_session", _session)
	_world_renderer.call("bind_session", _session)
	if _minimap != null:
		_minimap.call("bind_session", _session, Vector2(128, 128))
	var msg: String = "Game Loaded! (Day %d, Turn %d/%d)" % [
		int(res.get("day", 1)),
		int(res.get("turn_in_day", 0)),
		GameSessionScript.TURNS_PER_DAY,
	]
	_show_toast(msg, false)
	_sync_all_views()
	return res


func _show_toast(msg: String, is_error: bool = false) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.add_theme_color_override(
		"font_color",
		MinimalistTheme.COLOR_DANGER if is_error else MinimalistTheme.COLOR_SUCCESS
	)
	_toast_panel.visible = true
	_position_toast_panel()
	_toast_panel.move_to_front()
	if _toast_timer != null:
		_toast_timer.start()


func _position_toast_panel() -> void:
	if _toast_panel == null:
		return
	var boss_visible: bool = _boss_health_bar_widget != null and _boss_health_bar_widget.visible
	var top_y: float = 102.0 if boss_visible else 48.0
	_toast_panel.offset_top = top_y
	_toast_panel.offset_bottom = top_y + 34.0


func toggle_character_sheet() -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _character_sheet_modal.visible
	_character_sheet_modal.visible = next_vis
	if _character_sheet_modal.visible:
		_character_sheet_modal.move_to_front()
		_character_sheet_modal.call("refresh_from_session", _session)


func _close_character_sheet() -> void:
	if _character_sheet_modal.visible:
		_play_sfx("ui_click")
		_character_sheet_modal.visible = false


func toggle_inventory() -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _inventory_modal.visible
	_inventory_modal.visible = next_vis
	if _inventory_modal.visible:
		_inventory_modal.move_to_front()
		_inventory_modal.call("refresh_from_session", _session)


func _close_inventory() -> void:
	if _inventory_modal.visible:
		_play_sfx("ui_click")
		_inventory_modal.visible = false


func toggle_build_menu() -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _build_modal.visible
	_build_modal.visible = next_vis
	if _build_modal.visible:
		_build_modal.move_to_front()
		_build_modal.call("refresh_from_session", _session)


func _close_build_menu() -> void:
	if _build_modal.visible:
		_play_sfx("ui_click")
		_build_modal.visible = false


func open_chest_modal(chest_pos: Vector2i) -> void:
	cancel_build_placement()
	_chest_modal.call("open_chest", _session, chest_pos)
	_chest_modal.visible = true
	_chest_modal.move_to_front()


func _close_chest_modal() -> void:
	if _chest_modal.visible:
		_play_sfx("ui_click")
		_chest_modal.visible = false


func open_merchant_modal() -> void:
	if _merchant_modal == null or _session == null or not bool(_session.is_merchant_present()):
		return
	cancel_build_placement()
	_merchant_modal.call("open_merchant", _session)
	_merchant_modal.visible = true
	_merchant_modal.move_to_front()


func _close_merchant_modal() -> void:
	if _merchant_modal != null and _merchant_modal.visible:
		_play_sfx("ui_click")
		_merchant_modal.visible = false


func start_build_placement(structure_id: String) -> void:
	if _session == null or structure_id.is_empty():
		return
	_close_all_modals()
	_build_placement_active = true
	_build_structure_id = structure_id
	_build_cursor_pos = _session.get_player_pos() + Vector2i(1, 0)
	_play_sfx("ui_click")
	_sync_build_preview()


func cancel_build_placement() -> void:
	if not _build_placement_active:
		return
	_build_placement_active = false
	_build_structure_id = ""
	_build_banner.visible = false
	_world_renderer.call("set_build_preview", false)


func is_build_placement_active() -> bool:
	return _build_placement_active


func get_build_cursor_pos() -> Vector2i:
	return _build_cursor_pos


func set_build_cursor(pos: Vector2i) -> void:
	if not _build_placement_active or _session == null:
		return
	var map_sz: Vector2i = _session.get_map_size()
	_build_cursor_pos = Vector2i(clampi(pos.x, 0, map_sz.x - 1), clampi(pos.y, 0, map_sz.y - 1))
	_sync_build_preview()


func move_build_cursor(delta: Vector2i) -> void:
	set_build_cursor(_build_cursor_pos + delta)


func confirm_build_placement() -> Dictionary:
	if not _build_placement_active or _session == null:
		return {"ok": false, "reason": "not_in_build_mode"}
	var result: Dictionary = _session.place_structure(_build_structure_id, _build_cursor_pos)
	_play_sfx(String(result.get("sfx", "")))
	_sync_all_views()
	_sync_build_preview()
	return result


func _sync_build_preview() -> void:
	if not _build_placement_active or _session == null:
		_build_banner.visible = false
		_world_renderer.call("set_build_preview", false)
		return
	var check: Dictionary = _session.can_place_structure(_build_structure_id, _build_cursor_pos)
	var is_valid: bool = bool(check.get("ok", false))
	var def: Dictionary = _session.get_registry().get_structure_def(_build_structure_id)
	var sname: String = String(def.get("display_name", _build_structure_id))
	var status_txt: String = "VALID" if is_valid else String(check.get("reason", "invalid")).replace("_", " ").to_upper()
	_build_banner_label.text = "Build %s (%d,%d) [%s] — WASD/Mouse: Aim | Enter/Click: Place | Esc: Cancel" % [
		sname,
		_build_cursor_pos.x,
		_build_cursor_pos.y,
		status_txt,
	]
	_build_banner.visible = true
	_world_renderer.call("set_build_preview", true, _build_structure_id, _build_cursor_pos, is_valid)


func _on_inventory_session_changed(sfx_name: String) -> void:
	_play_sfx(sfx_name)
	_sync_all_views()


func toggle_crafting() -> void:
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _crafting_modal.visible
	_crafting_modal.visible = next_vis
	if _crafting_modal.visible:
		_crafting_modal.move_to_front()
		_crafting_modal.call("refresh_from_session", _session)


func _close_crafting() -> void:
	if _crafting_modal.visible:
		_play_sfx("ui_click")
		_crafting_modal.visible = false


func _on_crafting_session_changed(sfx_name: String) -> void:
	_play_sfx(sfx_name)
	_sync_all_views()


func toggle_party() -> void:
	if _party_modal == null:
		return
	_play_sfx("ui_click")
	cancel_build_placement()
	var next_vis: bool = not _party_modal.visible
	_party_modal.visible = next_vis
	if _party_modal.visible:
		_party_modal.move_to_front()
		_party_modal.call("refresh_from_session", _session)


func _close_party_modal() -> void:
	if _party_modal != null and _party_modal.visible:
		_play_sfx("ui_click")
		_party_modal.visible = false


func execute_toggle_mount() -> Dictionary:
	if _session == null:
		return {"ok": false, "reason": "no_session"}
	var res: Dictionary = _session.toggle_mount()
	_play_sfx(String(res.get("sfx", "ui_click")))
	_sync_all_views()
	return res


func execute_toggle_host() -> Dictionary:
	if _session == null:
		return {"ok": false, "reason": "no_session"}
	var res: Dictionary = _session.toggle_host()
	_play_sfx(String(res.get("sfx", "ui_click")))
	_sync_all_views()
	return res


# ============================================================================
# INPUT HANDLING
# ============================================================================
func _unhandled_input(event: InputEvent) -> void:
	if _session == null:
		return
	if bool(_session.is_run_over()):
		if _run_over_overlay != null and _run_over_overlay.visible:
			_run_over_overlay.call("handle_modal_key_event", event)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("quick_save") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_F5 or (event as InputEventKey).physical_keycode == KEY_F5)):
		execute_quick_save()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("quick_load") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_F9 or (event as InputEventKey).physical_keycode == KEY_F9)):
		execute_quick_load()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if _pause_menu_modal != null and _pause_menu_modal.visible:
			if bool(_pause_menu_modal.call("is_controls_open")):
				_play_sfx("ui_click")
				_pause_menu_modal.call("close_controls")
			else:
				close_pause_menu()
		elif _ranged_targeting_active:
			_play_sfx("ui_click")
			cancel_ranged_targeting()
		elif _build_placement_active:
			_play_sfx("ui_click")
			cancel_build_placement()
		else:
			var open_wins: Array[Control] = _get_visible_floating_windows_top_to_bottom()
			if not open_wins.is_empty():
				_close_floating_window(open_wins[0])
			else:
				open_pause_menu()
		get_viewport().set_input_as_handled()
		return
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		if bool(_pause_menu_modal.call("handle_modal_key_event", event)):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_build_menu"):
		toggle_build_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_inventory"):
		toggle_inventory()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_crafting"):
		toggle_crafting()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_character_sheet"):
		toggle_character_sheet()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey or event is InputEventAction:
		for win: Control in _get_visible_floating_windows_top_to_bottom():
			if win.has_method("handle_modal_key_event") and bool(win.call("handle_modal_key_event", event)):
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey:
		var shortcut_ev: InputEventKey = event as InputEventKey
		if shortcut_ev.pressed and not shortcut_ev.echo:
			if shortcut_ev.keycode == KEY_TAB or shortcut_ev.physical_keycode == KEY_TAB:
				if _ranged_targeting_active:
					cycle_ranged_target()
				else:
					toggle_widget_manager()
				get_viewport().set_input_as_handled()
				return
			if shortcut_ev.keycode == KEY_T or shortcut_ev.physical_keycode == KEY_T or shortcut_ev.keycode == KEY_X or shortcut_ev.physical_keycode == KEY_X:
				toggle_ranged_targeting()
				get_viewport().set_input_as_handled()
				return
			if shortcut_ev.keycode == KEY_P or shortcut_ev.physical_keycode == KEY_P:
				toggle_party()
				get_viewport().set_input_as_handled()
				return
			if shortcut_ev.keycode == KEY_M or shortcut_ev.physical_keycode == KEY_M:
				execute_toggle_mount()
				get_viewport().set_input_as_handled()
				return
			if shortcut_ev.keycode == KEY_H or shortcut_ev.physical_keycode == KEY_H:
				execute_toggle_host()
				get_viewport().set_input_as_handled()
				return
	if _ranged_targeting_active:
		if event is InputEventMouseMotion:
			var world_pos: Vector2 = _world_renderer.get_global_mouse_position()
			var tpos: Vector2i = _world_renderer.call("world_to_tile", world_pos)
			set_ranged_cursor(tpos)
			hover_tile(tpos)
			return
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var world_pos: Vector2 = _world_renderer.get_global_mouse_position()
				var tpos: Vector2i = _world_renderer.call("world_to_tile", world_pos)
				set_ranged_cursor(tpos)
				confirm_ranged_target(tpos)
				get_viewport().set_input_as_handled()
				return
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_play_sfx("ui_click")
				cancel_ranged_targeting()
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("move_up"):
			set_ranged_cursor(_ranged_cursor_pos + Vector2i(0, -1))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_down"):
			set_ranged_cursor(_ranged_cursor_pos + Vector2i(0, 1))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_left"):
			set_ranged_cursor(_ranged_cursor_pos + Vector2i(-1, 0))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_right"):
			set_ranged_cursor(_ranged_cursor_pos + Vector2i(1, 0))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("wait_turn"):
			confirm_ranged_target(_ranged_cursor_pos)
			get_viewport().set_input_as_handled()
			return
		return
	if _build_placement_active:
		if event is InputEventMouseMotion:
			var world_pos: Vector2 = _world_renderer.get_global_mouse_position()
			set_build_cursor(_world_renderer.call("world_to_tile", world_pos))
			return
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var world_pos: Vector2 = _world_renderer.get_global_mouse_position()
				set_build_cursor(_world_renderer.call("world_to_tile", world_pos))
				confirm_build_placement()
				get_viewport().set_input_as_handled()
				return
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_play_sfx("ui_click")
				cancel_build_placement()
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("move_up"):
			move_build_cursor(Vector2i(0, -1))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_down"):
			move_build_cursor(Vector2i(0, 1))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_left"):
			move_build_cursor(Vector2i(-1, 0))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_right"):
			move_build_cursor(Vector2i(1, 0))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("wait_turn"):
			confirm_build_placement()
			get_viewport().set_input_as_handled()
			return
		return
	if event is InputEventMouseMotion:
		var world_pos: Vector2 = get_global_mouse_position()
		var tile_pos: Vector2i = _world_renderer.call("world_to_tile", world_pos)
		hover_tile(tile_pos)
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var world_pos: Vector2 = get_global_mouse_position()
			var tile_pos: Vector2i = _world_renderer.call("world_to_tile", world_pos)
			var atk_res: Dictionary = execute_attack_tile_with_equipped(tile_pos)
			if bool(atk_res.get("ok", false)) or String(atk_res.get("reason", "")) in ["no_ammo", "los_blocked"]:
				get_viewport().set_input_as_handled()
				return
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			var world_pos: Vector2 = get_global_mouse_position()
			var tile_pos: Vector2i = _world_renderer.call("world_to_tile", world_pos)
			var ent: Dictionary = _session.get_entity_at(tile_pos)
			if not ent.is_empty() and String(ent.get("kind", "")) == "enemy":
				execute_toggle_auto_combat(String(ent.get("uid", "")))
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			var code: Key = key_ev.keycode if key_ev.keycode != KEY_NONE else key_ev.physical_keycode
			if code == KEY_F:
				execute_toggle_auto_combat()
				get_viewport().set_input_as_handled()
				return
			if code == KEY_G:
				execute_cycle_auto_style()
				get_viewport().set_input_as_handled()
				return
			if code >= KEY_1 and code < KEY_1 + HOTBAR_SLOT_COUNT:
				var slot_idx: int = int(code) - int(KEY_1)
				if slot_idx == _selected_hotbar_slot and slot_idx < _hotbar_items.size():
					use_hotbar_slot(slot_idx)
				else:
					select_hotbar_slot(slot_idx)
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("move_up"):
		execute_move(Vector2i(0, -1))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		execute_move(Vector2i(0, 1))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_left"):
		execute_move(Vector2i(-1, 0))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right"):
		execute_move(Vector2i(1, 0))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact_world"):
		execute_interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("wait_turn"):
		execute_wait()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sleep_camp"):
		execute_sleep()
		get_viewport().set_input_as_handled()


# ============================================================================
# GAMEPLAY ACTIONS
# ============================================================================
func execute_move(dir: Vector2i) -> Dictionary:
	if _session == null or bool(_session.is_run_over()):
		return {"ok": false, "reason": "run_over", "run_over": true}
	var result: Dictionary = _session.move_player(dir)
	_play_sfx(String(result.get("sfx", "")))
	if String(result.get("action", "")) == "open_chest":
		open_chest_modal(result["pos"] as Vector2i)
	elif String(result.get("action", "")) == "open_merchant":
		open_merchant_modal()
	_sync_all_views()
	return result


func execute_attack_enemy(enemy_uid: String) -> Dictionary:
	var result: Dictionary = _session.attack_enemy(enemy_uid)
	_play_sfx(String(result.get("sfx", "")))
	_sync_all_views()
	return result


func execute_interact() -> Dictionary:
	if _session == null or bool(_session.is_run_over()):
		return {"ok": false, "reason": "run_over", "run_over": true}
	var result: Dictionary = _session.interact()
	_play_sfx(String(result.get("sfx", "")))
	if String(result.get("action", "")) == "open_chest":
		open_chest_modal(result["pos"] as Vector2i)
	elif String(result.get("action", "")) == "open_merchant":
		open_merchant_modal()
	_sync_all_views()
	return result


func execute_wait() -> Dictionary:
	if _session == null or bool(_session.is_run_over()):
		return {"ok": false, "reason": "run_over", "run_over": true}
	var result: Dictionary = _session.wait_turn()
	_play_sfx(String(result.get("sfx", "")))
	_sync_all_views()
	return result


func execute_sleep() -> Dictionary:
	if _session == null or bool(_session.is_run_over()):
		return {"ok": false, "reason": "run_over", "run_over": true}
	var result: Dictionary = _session.sleep_at_camp()
	_play_sfx(String(result.get("sfx", "")))
	_sync_all_views()
	return result


func hover_tile(tile_pos: Vector2i) -> String:
	_hovered_tile = tile_pos
	_world_renderer.call("set_hovered_tile", tile_pos)
	var tip: String = String(_session.get_tile_hover_tooltip(tile_pos))
	if _hover_tooltip_label != null:
		if tip.is_empty():
			_hover_tooltip_label.text = "Hover any tile to inspect"
			_hover_tooltip_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT_MUTED)
		else:
			_hover_tooltip_label.text = tip
			_hover_tooltip_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT)
	return tip


func execute_toggle_auto_combat(target_uid: String = "") -> Dictionary:
	if _session == null or bool(_session.is_run_over()):
		return {"ok": false, "reason": "run_over", "run_over": true}
	var state: Dictionary = _session.toggle_auto_combat(target_uid)
	_play_sfx("ui_click")
	if _auto_combat_timer != null:
		if bool(state.get("enabled", false)):
			_auto_combat_timer.start()
		else:
			_auto_combat_timer.stop()
	_sync_all_views()
	return state


func execute_cycle_auto_style() -> String:
	var style: String = String(_session.cycle_auto_combat_style())
	_play_sfx("ui_click")
	_sync_all_views()
	return style


func execute_auto_combat_step() -> Dictionary:
	if _session == null or bool(_session.is_run_over()):
		if _auto_combat_timer != null:
			_auto_combat_timer.stop()
		return {"ok": false, "reason": "run_over", "run_over": true}
	var result: Dictionary = _session.step_auto_combat()
	_play_sfx(String(result.get("sfx", "")))
	if _auto_combat_timer != null and not bool(_session.get_auto_combat_state().get("enabled", false)):
		_auto_combat_timer.stop()
	_sync_all_views()
	return result


func _on_auto_combat_tick() -> void:
	if _session == null or not bool(_session.get_auto_combat_state().get("enabled", false)):
		if _auto_combat_timer != null:
			_auto_combat_timer.stop()
		return
	execute_auto_combat_step()


# ============================================================================
# RANGED GRID TARGETING UX
# ============================================================================
func is_ranged_targeting_active() -> bool:
	return _ranged_targeting_active


func get_ranged_targeting_state() -> Dictionary:
	return {
		"active": _ranged_targeting_active,
		"spell_id": _targeting_spell_id,
		"cursor": _ranged_cursor_pos,
		"candidate_count": _ranged_candidates.size(),
		"candidate_index": _ranged_candidate_idx,
	}


func toggle_ranged_targeting() -> bool:
	if _ranged_targeting_active:
		cancel_ranged_targeting()
		return false
	return enter_ranged_targeting()


func enter_ranged_targeting() -> bool:
	if _session == null:
		return false
	var info: Dictionary = _session.get_equipped_ranged_info()
	if not bool(info.get("is_ranged", false)):
		_play_sfx("bump")
		_show_toast("Equip a bow, staff, or throwing knives to aim.", true)
		return false
	if _build_placement_active:
		cancel_build_placement()
	_ranged_targeting_active = true
	_targeting_spell_id = ""
	_ranged_candidates = _session.get_targets_in_range()
	if not _ranged_candidates.is_empty():
		_ranged_candidate_idx = 0
		_ranged_cursor_pos = _ranged_candidates[0].get("pos", _session.get_player_pos())
	else:
		_ranged_candidate_idx = -1
		_ranged_cursor_pos = _hovered_tile if (_hovered_tile.x >= 0 and _session.is_in_bounds(_hovered_tile)) else _session.get_player_pos()
	_play_sfx("ui_click")
	_refresh_ranged_targeting_overlay()
	return true


func enter_spell_targeting(spell_id: String) -> bool:
	if _session == null or not bool(_session.knows_spell(spell_id)):
		_play_sfx("bump")
		return false
	var sdef: Dictionary = _session.get_registry().get_spell(spell_id)
	if sdef.is_empty():
		return false
	if _build_placement_active:
		cancel_build_placement()
	_ranged_targeting_active = true
	_targeting_spell_id = spell_id
	_ranged_candidates = _get_active_targeting_candidates()
	if not _ranged_candidates.is_empty():
		_ranged_candidate_idx = 0
		_ranged_cursor_pos = _ranged_candidates[0].get("pos", _session.get_player_pos())
	else:
		_ranged_candidate_idx = -1
		_ranged_cursor_pos = _hovered_tile if (_hovered_tile.x >= 0 and _session.is_in_bounds(_hovered_tile)) else _session.get_player_pos()
	_play_sfx("ui_click")
	_refresh_ranged_targeting_overlay()
	return true


func cancel_ranged_targeting() -> void:
	_ranged_targeting_active = false
	_targeting_spell_id = ""
	_ranged_candidates.clear()
	_ranged_candidate_idx = -1
	_ranged_cursor_pos = Vector2i(-1, -1)
	if _world_renderer != null:
		_world_renderer.call("set_targeting_overlay", false)


func set_ranged_cursor(tile_pos: Vector2i) -> void:
	if _session == null or not _ranged_targeting_active:
		return
	if not _session.is_in_bounds(tile_pos):
		return
	_ranged_cursor_pos = tile_pos
	_refresh_ranged_targeting_overlay()


func _get_active_targeting_candidates() -> Array[Dictionary]:
	if _session == null:
		return []
	if not _targeting_spell_id.is_empty():
		var sdef: Dictionary = _session.get_registry().get_spell(_targeting_spell_id)
		if String(sdef.get("target_type", "enemy")) == "teleport":
			var tp_candidates: Array[Dictionary] = []
			var tp_tiles: Array[Vector2i] = _session.get_spell_target_tiles(_targeting_spell_id)
			for t: Vector2i in tp_tiles:
				tp_candidates.append({"pos": t, "kind": "teleport"})
			return tp_candidates
		return _session.get_targets_in_range(int(sdef.get("range", 4)))
	return _session.get_targets_in_range()


func cycle_ranged_target() -> Dictionary:
	if _session == null or not _ranged_targeting_active:
		return {}
	_ranged_candidates = _get_active_targeting_candidates()
	if _ranged_candidates.is_empty():
		_ranged_candidate_idx = -1
		_refresh_ranged_targeting_overlay()
		return {}
	_ranged_candidate_idx = (_ranged_candidate_idx + 1) % _ranged_candidates.size()
	var chosen: Dictionary = _ranged_candidates[_ranged_candidate_idx]
	_ranged_cursor_pos = chosen.get("pos", _session.get_player_pos())
	_play_sfx("ui_click")
	_refresh_ranged_targeting_overlay()
	return chosen


func execute_attack_tile_with_equipped(tile_pos: Vector2i) -> Dictionary:
	var result: Dictionary = _session.attack_tile_with_equipped(tile_pos)
	if bool(result.get("ok", false)) or String(result.get("reason", "")) in ["no_ammo", "los_blocked"]:
		_play_sfx(String(result.get("sfx", "")))
		_sync_all_views()
	return result


func confirm_ranged_target(tile_pos: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	if _session == null:
		return {"ok": false, "reason": "no_session"}
	var target_tile: Vector2i = tile_pos if tile_pos.x >= 0 else _ranged_cursor_pos
	var result: Dictionary = {}
	if not _targeting_spell_id.is_empty():
		result = _session.cast_spell(_targeting_spell_id, target_tile)
		if bool(result.get("ok", false)):
			cancel_ranged_targeting()
	else:
		result = _session.ranged_attack_tile(target_tile)
	_play_sfx(String(result.get("sfx", "")))
	_sync_all_views()
	return result


func _refresh_ranged_targeting_overlay() -> void:
	if _world_renderer == null or _session == null:
		return
	if not _ranged_targeting_active:
		_world_renderer.call("set_targeting_overlay", false)
		return
	var ppos: Vector2i = _session.get_player_pos()
	if not _targeting_spell_id.is_empty():
		var range_tiles: Array[Vector2i] = _session.get_spell_target_tiles(_targeting_spell_id)
		var los_tiles: Array[Vector2i] = []
		var aoe_tiles: Array[Vector2i] = []
		var los_clear: bool = false
		if _ranged_cursor_pos.x >= 0 and _session.is_in_bounds(_ranged_cursor_pos) and _ranged_cursor_pos != ppos:
			los_tiles = _session.get_line_tiles(ppos, _ranged_cursor_pos)
			los_clear = range_tiles.has(_ranged_cursor_pos)
			aoe_tiles = _session.get_spell_aoe_tiles(_targeting_spell_id, _ranged_cursor_pos)
		_world_renderer.call("set_targeting_overlay", true, range_tiles, los_tiles, _ranged_cursor_pos, los_clear, aoe_tiles)
		return
	var info: Dictionary = _session.get_equipped_ranged_info()
	if not bool(info.get("is_ranged", false)):
		cancel_ranged_targeting()
		return
	var range_tiles: Array[Vector2i] = _session.get_ranged_tiles_in_range()
	var los_tiles: Array[Vector2i] = []
	var los_clear: bool = false
	if _ranged_cursor_pos.x >= 0 and _session.is_in_bounds(_ranged_cursor_pos) and _ranged_cursor_pos != ppos:
		los_tiles = _session.get_line_tiles(ppos, _ranged_cursor_pos)
		los_clear = bool(_session.has_line_of_sight(ppos, _ranged_cursor_pos)) and range_tiles.has(_ranged_cursor_pos)
	_world_renderer.call("set_targeting_overlay", true, range_tiles, los_tiles, _ranged_cursor_pos, los_clear)


# ============================================================================
# VIEW SYNCHRONIZATION
# ============================================================================
func _sync_all_views() -> void:
	var popups: Array[Dictionary] = _session.pop_floating_popups()
	if not popups.is_empty():
		_world_renderer.call("add_popups", popups)
	if _ranged_targeting_active:
		_ranged_candidates = _get_active_targeting_candidates()
		_refresh_ranged_targeting_overlay()
	_world_renderer.call("refresh")
	_camera.position = _world_renderer.call("get_player_world_position")
	_update_night_tint()
	_update_hud()
	if _hovered_tile.x >= 0:
		hover_tile(_hovered_tile)
	if _character_sheet_modal != null and _character_sheet_modal.visible:
		_character_sheet_modal.call("refresh_from_session", _session)
	if _inventory_modal != null and _inventory_modal.visible:
		_inventory_modal.call("refresh_from_session", _session)
	if _crafting_modal != null and _crafting_modal.visible:
		_crafting_modal.call("refresh_from_session", _session)
	if _build_modal != null and _build_modal.visible:
		_build_modal.call("refresh_from_session", _session)
	if _chest_modal != null and _chest_modal.visible:
		_chest_modal.call("refresh_from_session", _session)
	if _party_modal != null and _party_modal.visible:
		_party_modal.call("refresh_from_session", _session)
	if _merchant_modal != null and _merchant_modal.visible:
		if not bool(_session.is_merchant_present()):
			_merchant_modal.visible = false
		else:
			_merchant_modal.call("refresh_from_session", _session)
	if _session != null and bool(_session.is_run_over()) and _run_over_overlay != null and not _run_over_overlay.visible:
		_show_run_over_screen(_session.get_run_over_summary())


func _update_night_tint() -> void:
	if bool(_session.is_in_dungeon()):
		_night_modulate.color = _session.get_active_ambient_tint()
		return
	var time_state: Dictionary = _session.get_time_state()
	var strength: float = float(time_state.get("night_tint_strength", 0.0))
	_night_modulate.color = DAY_MODULATE.lerp(NIGHT_MODULATE, clampf(strength, 0.0, 1.0))


func _update_hud() -> void:
	var vitals: Dictionary = _session.get_vitals()
	var hp: int = int(vitals.get("hp", 100))
	var max_hp: int = int(vitals.get("max_hp", 100))
	var mp: int = int(vitals.get("mp", 30))
	var max_mp: int = int(vitals.get("max_mp", 30))
	var sta: int = int(vitals.get("stamina", 100))
	var max_sta: int = int(vitals.get("max_stamina", 100))
	var hun: int = int(vitals.get("hunger", 100))
	var max_hun: int = int(vitals.get("max_hunger", 100))
	var wt: float = float(vitals.get("carry_weight", 0.0))
	var max_wt: float = float(vitals.get("max_carry_weight", 35.0))

	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	if _boss_health_bar_widget != null:
		_boss_health_bar_widget.call("refresh_from_session", _session)
	_position_toast_panel()
	_hp_label.text = "HP %d/%d" % [hp, max_hp]

	if _mp_bar != null and _mp_label != null:
		_mp_bar.max_value = max_mp
		_mp_bar.value = mp
		_mp_label.text = "MP %d/%d" % [mp, max_mp]

	_stamina_bar.max_value = max_sta
	_stamina_bar.value = sta
	_stamina_label.text = "STA %d/%d" % [sta, max_sta]

	_hunger_bar.max_value = max_hun
	_hunger_bar.value = hun
	_hunger_label.text = "HUN %d/%d" % [hun, max_hun]

	var enc: Dictionary = _session.get_encumbrance_state()
	var tier: String = String(enc.get("tier", "normal"))
	if tier == "overburdened":
		_weight_label.text = "Load: %.1f / %.1f kg (Overburdened)" % [wt, max_wt]
		_weight_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_DANGER)
	elif tier == "encumbered":
		_weight_label.text = "Load: %.1f / %.1f kg (Encumbered)" % [wt, max_wt]
		_weight_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_ACCENT)
	else:
		_weight_label.text = "Load: %.1f / %.1f kg (Light)" % [wt, max_wt]
		_weight_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT_MUTED)

	if _gold_label != null:
		_gold_label.text = "Gold: %d g" % int(_session.get_gold())

	if _sleep_button != null:
		_sleep_button.disabled = not bool(_session.is_near_sleep_spot()) or bool(_session.is_in_dungeon())
	var ac_state: Dictionary = _session.get_auto_combat_state()
	if _auto_combat_button != null:
		var ac_on: bool = bool(ac_state.get("enabled", false))
		_auto_combat_button.text = "[F] Auto: ON" if ac_on else "[F] Auto"
		MinimalistTheme.style_button(_auto_combat_button, ac_on)
	if _auto_style_button != null:
		var style_str: String = String(ac_state.get("style", "balanced")).capitalize()
		_auto_style_button.text = "[G] %s" % style_str.substr(0, 3)
		_auto_style_button.tooltip_text = "Auto-Combat Style: %s" % style_str

	var t: Dictionary = _session.get_time_state()
	_day_turn_label.text = "Day %d • %d/%d • %s" % [
		int(t["day"]),
		int(t["turn_in_day"]),
		int(t["turns_per_day"]),
		String(t["time_of_day"]),
	]

	var ppos: Vector2i = _session.get_player_pos()
	var elev: int = _session.get_elevation_at(ppos)
	if bool(_session.is_in_dungeon()):
		var dname: String = _session.get_active_dungeon_name()
		if dname.is_empty():
			dname = _session.get_biome_display_name(ppos)
		_biome_label.text = "%s • Depth %d (Elev %d)" % [
			dname,
			_session.get_active_dungeon_depth(),
			elev,
		]
	else:
		var biome_name: String = _session.get_biome_display_name(ppos)
		_biome_label.text = "%s (Elev %d)" % [biome_name, elev]
	_coords_label.text = "Pos (%d, %d) • Seed %d" % [ppos.x, ppos.y, _session.get_world_seed()]

	if _merchant_status_label != null:
		var mstat: Dictionary = _session.get_merchant_status()
		if bool(mstat.get("present", false)):
			_merchant_status_label.text = "Merchant in camp"
			_merchant_status_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_ACCENT)
		else:
			_merchant_status_label.text = "Merchant: Day %d" % int(mstat.get("next_visit_day", 1))
			_merchant_status_label.add_theme_color_override("font_color", MinimalistTheme.COLOR_TEXT_MUTED)

	if _minimap != null:
		_minimap.call("refresh")
		if _minimap_header_label != null:
			_minimap_header_label.text = String(_minimap.call("get_header_text"))

	_refresh_hotbar()
	_refresh_party_widget()

	var entries: Array[Dictionary] = _session.get_action_log()
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		var cat: String = String(entry.get("category", "info"))
		var color_hex: String = "#e6e0d4"
		match cat:
			"system":
				color_hex = "#8be09e"
			"time":
				color_hex = "#8cc4ff"
			"world":
				color_hex = "#f5d77f"
			"blocked":
				color_hex = "#f29a8a"
			"interact":
				color_hex = "#d6b4fc"
			"gather":
				color_hex = "#a4f08c"
			"craft":
				color_hex = "#f5c26b"
			"cook":
				color_hex = "#ffb38a"
			"farming":
				color_hex = "#c6f578"
			"xp":
				color_hex = "#7ce6e0"
			"level_up":
				color_hex = "#ffd866"
			"warning":
				color_hex = "#ff9f66"
			"combat":
				color_hex = "#ff9e80"
			"crit":
				color_hex = "#ffd866"
			"collapse":
				color_hex = "#ff6b6b"
			_:
				color_hex = "#e6e0d4"
		lines.append("[color=#908a7c][D%d T%d][/color] [color=%s]%s[/color]" % [
			int(entry.get("day", 1)),
			int(entry.get("turn", 0)),
			color_hex,
			String(entry.get("text", "")),
		])
	_action_log_text.text = "\n".join(lines)


func _refresh_party_widget() -> void:
	if _party_widget_box == null or _session == null:
		return
	for child: Node in _party_widget_box.get_children():
		child.queue_free()

	var state: Dictionary = _session.get_party_state()
	var active: Array = state.get("active", []) as Array
	var max_party: int = int(state.get("max_active_party", 2))
	var mounted_id: String = String(state.get("mounted_id", ""))
	var hosted_id: String = String(state.get("hosted_id", ""))

	var hdr: Label = Label.new()
	hdr.text = "Party %d/%d  [P]" % [active.size(), max_party]
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MinimalistTheme.style_label(hdr, 10, "accent")
	_party_widget_box.add_child(hdr)

	if active.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "No active Companions"
		empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_label(empty_lbl, 10, "text_muted")
		_party_widget_box.add_child(empty_lbl)
		return

	for comp_var: Variant in active:
		if not (comp_var is Dictionary):
			continue
		var comp: Dictionary = comp_var as Dictionary
		var cid: String = String(comp.get("id", ""))
		var cname: String = String(comp.get("name", cid))
		var hp: int = int(comp.get("hp", 0))
		var max_hp: int = maxi(1, int(comp.get("max_hp", 1)))
		var stance: String = String(comp.get("stance", "defensive")).substr(0, 3).to_upper()
		var is_downed: bool = bool(comp.get("downed", false))
		var is_mnt: bool = (cid == mounted_id)
		var is_hst: bool = (cid == hosted_id)
		var tag: String = " [MNT]" if is_mnt else (" [HOST]" if is_hst else (" [DOWN]" if is_downed else ""))

		var row_lbl: Label = Label.new()
		row_lbl.text = "%s (%s)%s %d/%d" % [cname, stance, tag, hp, max_hp]
		row_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_label(row_lbl, 10, "danger" if is_downed else ("accent" if (is_mnt or is_hst) else "text"))
		_party_widget_box.add_child(row_lbl)

		var bar: ProgressBar = ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 6)
		bar.max_value = max_hp
		bar.value = hp
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MinimalistTheme.style_progress_bar(bar, "hp")
		_party_widget_box.add_child(bar)


func _play_sfx(sfx_name: String) -> void:
	if sfx_name.is_empty():
		return
	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		audio_mgr.call("play_sfx", sfx_name)
