extends RefCounted

## Headless E2E tests for Ticket #15:
## Variant E Minimalist Edge HUD Layout (Vitals, Hover, Minimap, Clock & Biome,
## Action Log, Hotbar + Quick Menu) and Tab Widget Manager integration in Main.tscn.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")

const TEST_LAYOUT_PATH: String = "user://test_t15_hud_layout.json"
const TEST_PERSIST_PATH: String = "user://test_t15_hud_persist.json"


func _cleanup_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _make_key(keycode: Key, pressed: bool = true) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	ev.echo = false
	return ev


func _make_mouse_button(pos: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	return ev


func _make_mouse_motion(pos: Vector2) -> InputEventMouseMotion:
	var ev: InputEventMouseMotion = InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	return ev


func _spawn_main(tree: SceneTree, layout_path: String, seed_val: int = 12345) -> Dictionary:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	var session: Object = GameSessionScript.new()
	session.start_new_game(seed_val)
	if app_state != null:
		app_state.set("active_session", session)

	var packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = packed.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame
	main_scene.call("set_layout_file_path", layout_path)
	await tree.process_frame
	return {"main": main_scene, "session": session}


func test_01_all_edge_widgets_registered_and_non_blocking_layers(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_LAYOUT_PATH)
	var main_scene: Node = ctx["main"] as Node

	var hud_layer: Control = main_scene.call("get_hud_widgets_layer") as Control
	var win_layer: Control = main_scene.call("get_floating_windows_layer") as Control
	if hud_layer == null or win_layer == null:
		main_scene.queue_free()
		return "Missing HudWidgetsLayer or FloatingWindowsLayer"
	if hud_layer.mouse_filter != Control.MOUSE_FILTER_IGNORE or win_layer.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		main_scene.queue_free()
		return "HUD and FloatingWindow layers must use MOUSE_FILTER_IGNORE so empty viewport clicks reach world"

	var expected_ids: Array[String] = ["vitals", "hover", "minimap", "clock", "action_log", "hotbar"]
	var mgr: PanelContainer = main_scene.call("get_widget_manager_window") as PanelContainer
	if mgr == null or mgr.visible:
		main_scene.queue_free()
		return "WidgetManagerWindow should exist and start hidden"

	var reg_ids: Array = mgr.call("get_registered_widget_ids") as Array
	var center_pt: Vector2 = Vector2(640.0, 360.0)
	for wid: String in expected_ids:
		if not reg_ids.has(wid):
			main_scene.queue_free()
			return "WidgetManagerWindow missing expected HUD Widget '%s'" % wid
		var w: PanelContainer = main_scene.call("get_hud_widget", wid) as PanelContainer
		if w == null or not w.visible:
			main_scene.queue_free()
			return "HUD Widget '%s' should exist and start visible" % wid
		if not bool(w.get("is_locked")):
			main_scene.queue_free()
			return "HUD Widget '%s' should start locked by default" % wid
		if w.mouse_filter != Control.MOUSE_FILTER_STOP:
			main_scene.queue_free()
			return "HUD Widget '%s' must use MOUSE_FILTER_STOP to block click-through" % wid
		if Rect2(w.position, w.size).has_point(center_pt):
			main_scene.queue_free()
			return "HUD Widget '%s' overlaps viewport center %s (rect=%s)" % [wid, str(center_pt), str(Rect2(w.position, w.size))]

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"


func test_02_vitals_clean_load_badge_and_live_sync(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_LAYOUT_PATH)
	var main_scene: Node = ctx["main"] as Node
	var session: Object = ctx["session"] as Object

	var hp_lbl: Label = main_scene.get_node_or_null("%HpLabel") as Label
	var sta_lbl: Label = main_scene.get_node_or_null("%StaminaLabel") as Label
	var hun_lbl: Label = main_scene.get_node_or_null("%HungerLabel") as Label
	var wt_lbl: Label = main_scene.get_node_or_null("%WeightLabel") as Label
	var hp_bar: ProgressBar = main_scene.get_node_or_null("%HpBar") as ProgressBar

	if hp_lbl == null or sta_lbl == null or hun_lbl == null or wt_lbl == null or hp_bar == null:
		main_scene.queue_free()
		return "Missing Vitals HUD labels or bars"

	if not wt_lbl.text.contains("(Light)"):
		main_scene.queue_free()
		return "Expected initial clean Light load badge, got: %s" % wt_lbl.text

	# Damage, stamina, hunger sync
	session.apply_damage(15, "test")
	session.consume_stamina(10)
	session.consume_hunger(12.0)
	session.set_carry_weight(17.0)
	main_scene.call("refresh_ui")
	await tree.process_frame

	var v: Dictionary = session.get_vitals()
	if int(hp_bar.value) != int(v["hp"]) or not hp_lbl.text.contains(str(int(v["hp"]))):
		main_scene.queue_free()
		return "Vitals HP bar/label did not sync after damage: %s" % hp_lbl.text
	if not wt_lbl.text.contains("(Encumbered)"):
		main_scene.queue_free()
		return "Expected clean (Encumbered) badge at 17.0 kg, got: %s" % wt_lbl.text
	if wt_lbl.text.contains("+2 Sta") or wt_lbl.text.contains("+2"):
		main_scene.queue_free()
		return "Carry Weight badge must NOT expose raw '+2 Sta' formula text: %s" % wt_lbl.text

	session.set_carry_weight(30.0)
	main_scene.call("refresh_ui")
	await tree.process_frame
	if not wt_lbl.text.contains("(Overburdened)"):
		main_scene.queue_free()
		return "Expected clean (Overburdened) badge at 30.0 kg, got: %s" % wt_lbl.text

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"


func test_03_minimap_live_overworld_and_dungeon_updates(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_LAYOUT_PATH)
	var main_scene: Node = ctx["main"] as Node
	var session: Object = ctx["session"] as Object

	var minimap: Control = main_scene.call("get_minimap_widget") as Control
	if minimap == null:
		main_scene.queue_free()
		return "MinimapWidget not mounted"

	var snap1: Dictionary = minimap.call("get_snapshot") as Dictionary
	if bool(snap1.get("is_dungeon", true)):
		main_scene.queue_free()
		return "Minimap should start on Overworld, not dungeon"
	var start_pos: Vector2i = session.get_player_pos()
	if (snap1.get("player_pos", Vector2i(-1, -1)) as Vector2i) != start_pos:
		main_scene.queue_free()
		return "Minimap player_pos mismatch at start"
	var ref_before: int = int(snap1.get("refresh_count", 0))

	# Move player and verify minimap refreshes live
	main_scene.call("execute_move", Vector2i(1, 0))
	await tree.process_frame
	var snap2: Dictionary = minimap.call("get_snapshot") as Dictionary
	if (snap2.get("player_pos", Vector2i(-1, -1)) as Vector2i) != start_pos + Vector2i(1, 0):
		main_scene.queue_free()
		return "Minimap did not update player_pos after movement"
	if int(snap2.get("refresh_count", 0)) <= ref_before:
		main_scene.queue_free()
		return "Minimap refresh_count should increment after movement"

	# Place structure and verify minimap tracks it
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 6))
	var st_before: int = int(snap2.get("structure_count", 0))
	session.place_structure("workbench", start_pos + Vector2i(2, 0))
	main_scene.call("refresh_ui")
	await tree.process_frame
	var snap3: Dictionary = minimap.call("get_snapshot") as Dictionary
	if int(snap3.get("structure_count", 0)) <= st_before:
		main_scene.queue_free()
		return "Minimap did not reflect newly built structure"

	# Descend into Underground Cavern and verify minimap switches map live
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	var desc_res: Dictionary = main_scene.call("execute_interact")
	await tree.process_frame
	if not bool(desc_res.get("ok", false)) or not bool(session.is_in_dungeon()):
		main_scene.queue_free()
		return "Failed to descend into dungeon for minimap test"

	var snap_d: Dictionary = minimap.call("get_snapshot") as Dictionary
	if not bool(snap_d.get("is_dungeon", false)):
		main_scene.queue_free()
		return "Minimap did not switch to Underground Cavern snapshot"
	if (snap_d.get("player_pos", Vector2i(-1, -1)) as Vector2i) != session.get_player_pos():
		main_scene.queue_free()
		return "Minimap dungeon player_pos out of sync"

	var biome_lbl: Label = main_scene.get_node_or_null("%BiomeLabel") as Label
	if biome_lbl == null or not biome_lbl.text.contains("Cavern"):
		main_scene.queue_free()
		return "Clock & Biome widget did not update to Cavern in dungeon: %s" % (biome_lbl.text if biome_lbl != null else "null")

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"


func test_04_hotbar_inventory_sync_selection_and_quick_menu(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_LAYOUT_PATH)
	var main_scene: Node = ctx["main"] as Node
	var session: Object = ctx["session"] as Object

	var slots: Array = main_scene.call("get_hotbar_slots") as Array
	var btns: Array = main_scene.call("get_hotbar_buttons") as Array
	if btns.size() != 6:
		main_scene.queue_free()
		return "Expected 6 Hotbar buttons, got %d" % btns.size()
	if slots.is_empty():
		main_scene.queue_free()
		return "Expected Hotbar to sync with starter inventory tools/items"

	# Select slot 3 (index 2) via number key KEY_3
	main_scene._unhandled_input(_make_key(KEY_3, true))
	await tree.process_frame
	if int(main_scene.call("get_selected_hotbar_slot")) != 2:
		main_scene.queue_free()
		return "Pressing KEY_3 should select hotbar slot index 2"

	var sb_active: StyleBoxFlat = (btns[2] as Button).get_theme_stylebox("normal") as StyleBoxFlat
	var sb_inactive: StyleBoxFlat = (btns[0] as Button).get_theme_stylebox("normal") as StyleBoxFlat
	if sb_active == null or sb_inactive == null or sb_active.border_width_left <= sb_inactive.border_width_left:
		main_scene.queue_free()
		return "Selected hotbar slot must visually highlight its border"

	# Click slot 2 (index 1) via button press
	(btns[1] as Button).pressed.emit()
	await tree.process_frame
	if int(main_scene.call("get_selected_hotbar_slot")) != 1:
		main_scene.queue_free()
		return "Clicking Hotbar button 2 should select slot index 1"

	# Add Fine Iron Sword and equip it via use_hotbar_slot
	session.add_item_to_inventory(session.create_item("sword", "iron", "fine"))
	main_scene.call("refresh_ui")
	await tree.process_frame
	var updated_slots: Array = main_scene.call("get_hotbar_slots") as Array
	var sword_slot: int = -1
	for i: int in range(updated_slots.size()):
		if String((updated_slots[i] as Dictionary).get("display_name", "")) == "Fine Iron Sword":
			sword_slot = i
			break
	if sword_slot < 0:
		main_scene.queue_free()
		return "Expected Fine Iron Sword to appear in Hotbar priority slots"

	var use_res: Dictionary = main_scene.call("use_hotbar_slot", sword_slot) as Dictionary
	if not bool(use_res.get("ok", false)):
		main_scene.queue_free()
		return "use_hotbar_slot failed for Fine Iron Sword: %s" % str(use_res)
	if String((session.get_equipment()["weapon"] as Dictionary).get("display_name", "")) != "Fine Iron Sword":
		main_scene.queue_free()
		return "use_hotbar_slot should equip Fine Iron Sword"

	# Quick Menu Auto-Combat & Style buttons
	var auto_btn: Button = main_scene.get_node_or_null("%AutoCombatButton") as Button
	var style_btn: Button = main_scene.get_node_or_null("%AutoStyleButton") as Button
	if auto_btn == null or style_btn == null:
		main_scene.queue_free()
		return "Missing AutoCombatButton or AutoStyleButton in Quick Menu strip"
	auto_btn.pressed.emit()
	await tree.process_frame
	if not bool(session.get_auto_combat_state().get("enabled", false)) or not auto_btn.text.contains("ON"):
		main_scene.queue_free()
		return "Clicking AutoCombatButton should enable auto-combat and update label"
	auto_btn.pressed.emit()
	await tree.process_frame

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"


func test_05_tab_widget_manager_lock_drag_visibility_reset_and_persistence(tree: SceneTree) -> String:
	_cleanup_file(TEST_PERSIST_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_PERSIST_PATH)
	var main_scene: Node = ctx["main"] as Node

	var mgr: PanelContainer = main_scene.call("get_widget_manager_window") as PanelContainer
	var vitals_w: PanelContainer = main_scene.call("get_hud_widget", "vitals") as PanelContainer
	var minimap_w: PanelContainer = main_scene.call("get_hud_widget", "minimap") as PanelContainer
	var widgets_btn: Button = main_scene.get_node_or_null("%WidgetsButton") as Button

	if mgr == null or vitals_w == null or minimap_w == null or widgets_btn == null:
		main_scene.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Missing WidgetManagerWindow, widgets, or WidgetsButton"

	# 1. Tab key opens and closes Widget Manager
	main_scene._unhandled_input(_make_key(KEY_TAB, true))
	await tree.process_frame
	if not mgr.visible:
		main_scene.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Pressing Tab should open WidgetManagerWindow"

	main_scene._unhandled_input(_make_key(KEY_TAB, true))
	await tree.process_frame
	if mgr.visible:
		main_scene.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Pressing Tab again should close WidgetManagerWindow"

	# Quick Menu [Tab] HUD button opens Widget Manager
	widgets_btn.pressed.emit()
	await tree.process_frame
	if not mgr.visible:
		main_scene.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Clicking WidgetsButton should open WidgetManagerWindow"

	# 2. Toggle minimap OFF via Widget Manager
	var minimap_toggle: BaseButton = mgr.call("get_widget_toggle_button", "minimap") as BaseButton
	minimap_toggle.button_pressed = false
	minimap_toggle.toggled.emit(false)
	await tree.process_frame
	if minimap_w.visible:
		main_scene.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Toggling minimap OFF in Widget Manager must hide minimap HUD Widget"

	# 3. Unlock widgets and drag vitals to a new position
	var lock_toggle: BaseButton = mgr.call("get_lock_toggle_button") as BaseButton
	lock_toggle.button_pressed = false
	lock_toggle.toggled.emit(false)
	await tree.process_frame
	if bool(vitals_w.get("is_locked")):
		main_scene.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Unlocking Widget Lock must unlock vitals HUD Widget"

	var start_pos: Vector2 = vitals_w.position
	vitals_w._gui_input(_make_mouse_button(start_pos + Vector2(20, 20), true))
	vitals_w._gui_input(_make_mouse_motion(start_pos + Vector2(140, 90)))
	vitals_w._gui_input(_make_mouse_button(start_pos + Vector2(140, 90), false))
	await tree.process_frame
	var dragged_pos: Vector2 = vitals_w.position
	if dragged_pos == start_pos:
		main_scene.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Dragging unlocked vitals widget should move it from %s" % str(start_pos)

	main_scene.queue_free()
	await tree.process_frame

	# 4. Reload a fresh Main scene with the same layout path -> verify persistence!
	var ctx2: Dictionary = await _spawn_main(tree, TEST_PERSIST_PATH)
	var main2: Node = ctx2["main"] as Node
	var vitals2: PanelContainer = main2.call("get_hud_widget", "vitals") as PanelContainer
	var minimap2: PanelContainer = main2.call("get_hud_widget", "minimap") as PanelContainer
	var mgr2: PanelContainer = main2.call("get_widget_manager_window") as PanelContainer

	if vitals2.position != dragged_pos:
		main2.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Persisted vitals position mismatch after reload: expected %s, got %s" % [str(dragged_pos), str(vitals2.position)]
	if minimap2.visible:
		main2.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Persisted minimap visibility=false was not restored after reload"
	if bool(vitals2.get("is_locked")):
		main2.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Persisted widget_lock=false was not restored after reload"

	# 5. Reset Default Layout restores default position, visibility, and Widget Lock ON
	var reset_btn: Button = mgr2.call("get_reset_button") as Button
	reset_btn.pressed.emit()
	await tree.process_frame
	if vitals2.position != (vitals2.get("default_position") as Vector2) or not minimap2.visible or not bool(vitals2.get("is_locked")):
		main2.queue_free()
		_cleanup_file(TEST_PERSIST_PATH)
		return "Reset Default Layout did not restore default position, visibility, and Widget Lock ON"

	main2.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_PERSIST_PATH)
	return "OK"


func test_06_widget_manager_raises_above_other_floating_windows(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_LAYOUT_PATH)
	var main_scene: Node = ctx["main"] as Node

	var inv_modal: Control = main_scene.get_node_or_null("%InventoryModal") as Control
	var mgr: PanelContainer = main_scene.call("get_widget_manager_window") as PanelContainer
	var win_layer: Control = main_scene.call("get_floating_windows_layer") as Control
	if inv_modal == null or mgr == null or win_layer == null:
		main_scene.queue_free()
		return "Missing InventoryModal, WidgetManagerWindow, or FloatingWindowsLayer"

	if inv_modal.get_parent() != win_layer or mgr.get_parent() != win_layer:
		main_scene.queue_free()
		return "InventoryModal and WidgetManagerWindow must share FloatingWindowsLayer as parent"

	main_scene.call("toggle_inventory")
	await tree.process_frame
	main_scene.call("open_widget_manager")
	await tree.process_frame

	if not inv_modal.visible or not mgr.visible:
		main_scene.queue_free()
		return "Both InventoryModal and WidgetManagerWindow should be visible"
	if mgr.get_index() <= inv_modal.get_index():
		main_scene.queue_free()
		return "WidgetManagerWindow should raise above InventoryModal (mgr=%d, inv=%d)" % [mgr.get_index(), inv_modal.get_index()]

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"


func test_07_tab_in_crafting_modal_switches_tabs_instead_of_widget_manager(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_LAYOUT_PATH)
	var main_scene: Node = ctx["main"] as Node

	var craft_modal: Control = main_scene.get_node_or_null("%CraftingModal") as Control
	var mgr: PanelContainer = main_scene.call("get_widget_manager_window") as PanelContainer
	if craft_modal == null or mgr == null:
		main_scene.queue_free()
		return "Missing CraftingModal or WidgetManagerWindow"

	main_scene.call("toggle_crafting")
	await tree.process_frame
	if not craft_modal.visible:
		main_scene.queue_free()
		return "CraftingModal should be visible"

	var tab_before: String = String(craft_modal.call("get_active_tab"))
	main_scene._unhandled_input(_make_key(KEY_TAB, true))
	await tree.process_frame
	var tab_after: String = String(craft_modal.call("get_active_tab"))

	if tab_after == tab_before:
		main_scene.queue_free()
		return "Pressing Tab with CraftingModal open should switch Craft/Cook tab (stayed '%s')" % tab_after
	if mgr.visible:
		main_scene.queue_free()
		return "Pressing Tab with CraftingModal open must NOT toggle WidgetManagerWindow"

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"


func test_08_minimap_hides_overworld_structures_in_dungeon(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_LAYOUT_PATH)
	var main_scene: Node = ctx["main"] as Node
	var session: Object = ctx["session"] as Object
	var minimap: Control = main_scene.call("get_minimap_widget") as Control

	var ppos: Vector2i = session.get_player_pos()
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 6))
	session.place_structure("workbench", ppos + Vector2i(1, 0))
	main_scene.call("refresh_ui")
	await tree.process_frame

	var ow_snap: Dictionary = minimap.call("get_snapshot") as Dictionary
	if int(ow_snap.get("structure_count", 0)) < 1:
		main_scene.queue_free()
		return "Expected overworld minimap snapshot to count placed structure"

	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	main_scene.call("execute_interact")
	await tree.process_frame

	var dg_snap: Dictionary = minimap.call("get_snapshot") as Dictionary
	if not bool(dg_snap.get("is_dungeon", false)):
		main_scene.queue_free()
		return "Expected player to be in dungeon"
	if int(dg_snap.get("structure_count", -1)) != 0:
		main_scene.queue_free()
		return "Dungeon minimap snapshot must report 0 overworld structures, got %d" % int(dg_snap.get("structure_count", -1))

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"


func test_09_topmost_esc_dismissal_order(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var ctx: Dictionary = await _spawn_main(tree, TEST_LAYOUT_PATH)
	var main_scene: Node = ctx["main"] as Node

	var inv_modal: Control = main_scene.get_node_or_null("%InventoryModal") as Control
	var char_modal: Control = main_scene.get_node_or_null("%CharacterSheetModal") as Control
	if inv_modal == null or char_modal == null:
		main_scene.queue_free()
		return "Missing InventoryModal or CharacterSheetModal"

	# Open Inventory first, then Character Sheet on top of it
	main_scene.call("toggle_inventory")
	await tree.process_frame
	main_scene.call("toggle_character_sheet")
	await tree.process_frame

	if char_modal.get_index() <= inv_modal.get_index():
		main_scene.queue_free()
		return "Expected CharacterSheetModal to be topmost above InventoryModal"

	var esc_ev: InputEventAction = InputEventAction.new()
	esc_ev.action = "ui_cancel"
	esc_ev.pressed = true

	# First Esc must close topmost (CharacterSheetModal), leaving InventoryModal open
	main_scene._unhandled_input(esc_ev)
	await tree.process_frame
	if char_modal.visible or not inv_modal.visible:
		main_scene.queue_free()
		return "First Esc should close topmost CharacterSheetModal while keeping InventoryModal open"

	# Second Esc closes InventoryModal
	main_scene._unhandled_input(esc_ev)
	await tree.process_frame
	if inv_modal.visible:
		main_scene.queue_free()
		return "Second Esc should close remaining InventoryModal"

	main_scene.queue_free()
	await tree.process_frame
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"
