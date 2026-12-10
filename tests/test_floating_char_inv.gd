extends RefCounted

## Behavioral tests for Issue #16:
## Floating Windows: Formula-Free Character Sheet & Inventory (Variant E).

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CharacterSheetModalScript := preload("res://scripts/ui/CharacterSheetModal.gd")
const InventoryModalScript := preload("res://scripts/ui/InventoryModal.gd")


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


func _collect_label_texts(node: Node, out: PackedStringArray) -> void:
	if node is Label:
		out.append((node as Label).text)
	elif node is RichTextLabel:
		out.append((node as RichTextLabel).text)
	for child: Node in node.get_children():
		_collect_label_texts(child, out)


func test_01_side_by_side_non_blocking_floating_windows(tree: SceneTree) -> String:
	var layer: Control = Control.new()
	layer.size = Vector2(1280, 720)
	tree.root.add_child(layer)

	var char_win: Control = CharacterSheetModalScript.new()
	var inv_win: Control = InventoryModalScript.new()
	layer.add_child(char_win)
	layer.add_child(inv_win)
	await tree.process_frame

	if char_win.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		layer.queue_free()
		return "CharacterSheetModal root must use MOUSE_FILTER_IGNORE so it does not block the live world"
	if inv_win.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		layer.queue_free()
		return "InventoryModal root must use MOUSE_FILTER_IGNORE so it does not block the live world"

	# Neither window should contain a full-screen dark ColorRect backdrop
	for child: Node in char_win.get_children():
		if child is ColorRect:
			layer.queue_free()
			return "CharacterSheetModal must not have a blocking ColorRect backdrop"
	for child: Node in inv_win.get_children():
		if child is ColorRect:
			layer.queue_free()
			return "InventoryModal must not have a blocking ColorRect backdrop"

	if not char_win.has_method("get_window_frame") or not inv_win.has_method("get_window_frame"):
		layer.queue_free()
		return "Both CharacterSheetModal and InventoryModal must expose get_window_frame()"

	var char_frame: PanelContainer = char_win.call("get_window_frame") as PanelContainer
	var inv_frame: PanelContainer = inv_win.call("get_window_frame") as PanelContainer
	if char_frame == null or inv_frame == null:
		layer.queue_free()
		return "FloatingWindowFrame instances must be created on _ready()"

	var char_rect: Rect2 = Rect2(char_frame.position, char_frame.size)
	var inv_rect: Rect2 = Rect2(inv_frame.position, inv_frame.size)
	if char_rect.intersects(inv_rect):
		layer.queue_free()
		return "Default Character Sheet rect %s and Inventory rect %s must not overlap side-by-side" % [str(char_rect), str(inv_rect)]

	layer.queue_free()
	await tree.process_frame
	return "OK"


func test_02_drag_clamp_raise_and_close_buttons(tree: SceneTree) -> String:
	var layer: Control = Control.new()
	layer.size = Vector2(1280, 720)
	tree.root.add_child(layer)

	var char_win: Control = CharacterSheetModalScript.new()
	var inv_win: Control = InventoryModalScript.new()
	layer.add_child(char_win)
	layer.add_child(inv_win)
	await tree.process_frame

	var char_frame: PanelContainer = char_win.call("get_window_frame") as PanelContainer

	# Initially inv_win is after char_win in child order (frontmost)
	if inv_win.get_index() <= char_win.get_index():
		layer.queue_free()
		return "Expected InventoryModal to start in front of CharacterSheetModal"

	# Clicking CharacterSheetModal frame should raise char_win root to the front
	char_frame._gui_input(_make_mouse_button(char_frame.position + Vector2(20, 20), true))
	if char_win.get_index() <= inv_win.get_index():
		layer.queue_free()
		return "Clicking CharacterSheetModal should raise it in front of InventoryModal"

	# Drag CharacterSheetModal by header bar and verify clamping to viewport
	var start_pos: Vector2 = char_frame.position
	char_frame.call("_on_header_gui_input", _make_mouse_button(start_pos + Vector2(15, 10), true))
	char_frame.call("_on_header_gui_input", _make_mouse_motion(start_pos + Vector2(75, 50)))
	if char_frame.position == start_pos:
		layer.queue_free()
		return "Dragging CharacterSheetModal header bar did not move the window"

	# Drag far out of bounds and confirm clamping keeps it inside viewport
	char_frame.call("_on_header_gui_input", _make_mouse_motion(Vector2(-500, -500)))
	if char_frame.position.x < 0.0 or char_frame.position.y < 0.0:
		layer.queue_free()
		return "CharacterSheetModal was not clamped to viewport top-left: %s" % str(char_frame.position)
	char_frame.call("_on_header_gui_input", _make_mouse_button(Vector2(-500, -500), false))

	# Verify close buttons emit close_requested
	var char_closed: Array[bool] = [false]
	var inv_closed: Array[bool] = [false]
	char_win.connect("close_requested", func() -> void: char_closed[0] = true)
	inv_win.connect("close_requested", func() -> void: inv_closed[0] = true)

	var char_close_btn: Button = char_win.get_node_or_null("%CloseCharSheetButton") as Button
	var inv_close_btn: Button = inv_win.get_node_or_null("%CloseInventoryButton") as Button
	if char_close_btn == null or inv_close_btn == null:
		layer.queue_free()
		return "Missing CloseCharSheetButton or CloseInventoryButton unique names"

	char_close_btn.emit_signal("pressed")
	inv_close_btn.emit_signal("pressed")
	if not char_closed[0] or not inv_closed[0]:
		layer.queue_free()
		return "Close buttons did not emit close_requested signals"

	layer.queue_free()
	await tree.process_frame
	return "OK"


func test_03_formula_free_character_sheet_preserves_stats(tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4242)
	session.gain_skill_xp("mining", 50.0, "Iron Vein")
	session.set_carry_weight(5.5)

	var layer: Control = Control.new()
	layer.size = Vector2(1280, 720)
	tree.root.add_child(layer)

	var char_win: Control = CharacterSheetModalScript.new()
	layer.add_child(char_win)
	await tree.process_frame

	char_win.call("refresh_from_session", session)
	var summary: String = String(char_win.call("get_summary_text"))

	var all_labels: PackedStringArray = PackedStringArray()
	_collect_label_texts(char_win, all_labels)
	var combined_ui_text: String = summary + "\n" + "\n".join(all_labels)

	var forbidden_tokens: Array[String] = [
		"base_xp",
		"15 +",
		"+50%",
		"Formulas:",
		"Lv^1.35",
		"round(50",
		"STR(",
		"* 2 =",
	]
	for tok: String in forbidden_tokens:
		if combined_ui_text.contains(tok):
			layer.queue_free()
			return "CharacterSheetModal exposed raw formula token '%s' in UI text" % tok

	# All 6 attributes and 8 skills + Mining Lv.2 + 85% Potential + clean Carry Load must be present
	for expected: String in [
		"Strength", "Endurance", "Dexterity", "Perception", "Learning", "Magic",
		"Mining", "Woodcutting", "Crafting", "Cooking", "Farming", "Swordsmanship", "Evasion", "Fishing",
		"Lv.2", "85%", "5.5", "17.0",
	]:
		if not combined_ui_text.contains(expected):
			layer.queue_free()
			return "CharacterSheetModal missing expected Player-Facing Stat '%s'" % expected

	layer.queue_free()
	await tree.process_frame
	return "OK"


func test_04_inventory_window_stats_and_actions(tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(7777)
	session.add_item_to_inventory(session.create_item("sword", "iron", "fine"))
	session.add_item_to_inventory(session.create_ingredient("carrot", 1))
	session.add_item_to_inventory(session.create_seed("wheat", 3))

	var layer: Control = Control.new()
	layer.size = Vector2(1280, 720)
	tree.root.add_child(layer)

	var inv_win: Control = InventoryModalScript.new()
	layer.add_child(inv_win)
	await tree.process_frame

	inv_win.call("refresh_from_session", session)
	var items: Array[Dictionary] = session.get_inventory_items()
	var sword_idx: int = -1
	for i: int in range(items.size()):
		if String(items[i].get("display_name", "")) == "Fine Iron Sword":
			sword_idx = i
			break
	if sword_idx < 0:
		layer.queue_free()
		return "Failed to find Fine Iron Sword in inventory"

	inv_win.call("select_item_index", sword_idx)
	var inspector: Label = inv_win.get_node_or_null("%InspectorText") as Label
	if inspector == null:
		layer.queue_free()
		return "Missing InspectorText inside InventoryModal"
	for stat_tok: String in ["Power:", "Dice:", "DV:", "PV:", "Pen:", "Durability:", "Weight:"]:
		if not inspector.text.contains(stat_tok):
			layer.queue_free()
			return "Inventory inspector missing Player-Facing Stat '%s': %s" % [stat_tok, inspector.text]

	# Equip sword
	var eq_res: Dictionary = inv_win.call("equip_selected") as Dictionary
	if not bool(eq_res.get("ok", false)):
		layer.queue_free()
		return "equip_selected failed: %s" % str(eq_res)
	if String((session.get_equipment()["weapon"] as Dictionary).get("display_name", "")) != "Fine Iron Sword":
		layer.queue_free()
		return "Fine Iron Sword not equipped in weapon slot"

	# Unequip weapon via button
	var unequip_btn: Button = inv_win.get_node_or_null("%UnequipWeaponButton") as Button
	if unequip_btn == null or unequip_btn.disabled:
		layer.queue_free()
		return "UnequipWeaponButton missing or disabled after equipping weapon"
	unequip_btn.emit_signal("pressed")
	if not (session.get_equipment()["weapon"] as Dictionary).is_empty():
		layer.queue_free()
		return "UnequipWeaponButton did not unequip weapon"

	# Eat edible ingredient (carrot)
	items = session.get_inventory_items()
	var food_idx: int = -1
	for i: int in range(items.size()):
		if String(items[i].get("base_type_id", "")) == "ingredient":
			food_idx = i
			break
	if food_idx < 0:
		layer.queue_free()
		return "Could not find edible ingredient in inventory"
	inv_win.call("select_item_index", food_idx)
	var eat_res: Dictionary = inv_win.call("eat_selected") as Dictionary
	if not bool(eat_res.get("ok", false)):
		layer.queue_free()
		return "eat_selected failed: %s" % str(eat_res)

	# Drop 1 seed, then Drop Stack
	items = session.get_inventory_items()
	var seed_idx: int = -1
	for i: int in range(items.size()):
		if String(items[i].get("base_type_id", "")) == "seed":
			seed_idx = i
			break
	if seed_idx < 0:
		layer.queue_free()
		return "Could not find seed in inventory"
	inv_win.call("select_item_index", seed_idx)
	var plant_btn: Button = inv_win.get_node_or_null("%PlantButton") as Button
	if plant_btn == null or plant_btn.disabled:
		layer.queue_free()
		return "PlantButton should be enabled when seed is selected"

	var seeds_before: int = int(session.get_item_count("seed", "", "wheat"))
	var drop_res: Dictionary = inv_win.call("drop_selected", 1) as Dictionary
	if not bool(drop_res.get("ok", false)):
		layer.queue_free()
		return "drop_selected(1) failed: %s" % str(drop_res)
	if int(session.get_item_count("seed", "", "wheat")) != seeds_before - 1:
		layer.queue_free()
		return "Expected %d wheat seeds remaining after drop_selected(1), got %d" % [seeds_before - 1, int(session.get_item_count("seed", "", "wheat"))]

	var drop_all_res: Dictionary = inv_win.call("drop_selected", -1) as Dictionary
	if not bool(drop_all_res.get("ok", false)):
		layer.queue_free()
		return "drop_selected(-1) failed: %s" % str(drop_all_res)
	if int(session.get_item_count("seed", "", "wheat")) != 0:
		layer.queue_free()
		return "Expected 0 wheat seeds remaining after drop_selected(-1)"

	# Verify no raw formula tokens appear anywhere in InventoryModal labels
	var inv_labels: PackedStringArray = PackedStringArray()
	_collect_label_texts(inv_win, inv_labels)
	var inv_text: String = String(inv_win.call("get_summary_text")) + "\n" + "\n".join(inv_labels)
	for bad: String in ["base_xp", "15 +", "Formulas:", "EffPV", "x1.25"]:
		if inv_text.contains(bad):
			layer.queue_free()
			return "InventoryModal exposed raw formula token '%s'" % bad

	layer.queue_free()
	await tree.process_frame
	return "OK"


func test_05_main_scene_side_by_side_open_and_raise(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"

	var session: Object = GameSessionScript.new()
	session.start_new_game(9090)
	app_state.set("active_session", session)

	var packed: Resource = load("res://scenes/Main.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"

	var main_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var char_modal: Control = main_scene.get_node_or_null("%CharacterSheetModal") as Control
	var inv_modal: Control = main_scene.get_node_or_null("%InventoryModal") as Control
	if char_modal == null or inv_modal == null:
		main_scene.queue_free()
		return "Missing CharacterSheetModal or InventoryModal in Main.tscn"

	main_scene.call("toggle_character_sheet")
	main_scene.call("toggle_inventory")
	await tree.process_frame

	if not char_modal.visible or not inv_modal.visible:
		main_scene.queue_free()
		return "Both CharacterSheetModal and InventoryModal should stay visible side-by-side"

	var char_rect: Rect2 = char_modal.call("get_window_rect") as Rect2
	var inv_rect: Rect2 = inv_modal.call("get_window_rect") as Rect2
	if char_rect.intersects(inv_rect):
		main_scene.queue_free()
		return "Side-by-side windows in Main.tscn should not overlap: %s vs %s" % [str(char_rect), str(inv_rect)]

	main_scene.queue_free()
	await tree.process_frame
	return "OK"
