extends RefCounted

## Headless behavioral tests for Issue #17:
## Variant E Floating Windows for Crafting & Cooking, Build, Storage Chest, and Pause Menu.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const FloatingWindowFrameScript := preload("res://scripts/ui/FloatingWindowFrame.gd")
const CraftingModalScript := preload("res://scripts/ui/CraftingModal.gd")
const BuildModalScript := preload("res://scripts/ui/BuildModal.gd")
const ChestModalScript := preload("res://scripts/ui/ChestModal.gd")
const PauseMenuModalScript := preload("res://scripts/ui/PauseMenuModal.gd")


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


func _has_blocking_backdrop(root: Control) -> bool:
	for child: Node in root.get_children():
		if child is ColorRect:
			return true
	return false


func _verify_frame_drag_clamp_and_close(frame: PanelContainer, close_flag: Array[bool], label: String) -> String:
	if frame == null:
		return "%s missing FloatingWindowFrame from get_window_frame()" % label
	if frame.get_script() != FloatingWindowFrameScript:
		return "%s frame must use FloatingWindowFrame.gd" % label

	var header: PanelContainer = frame.call("get_header_bar") as PanelContainer
	var close_btn: Button = frame.call("get_close_button") as Button
	if header == null or close_btn == null:
		return "%s FloatingWindowFrame missing header or close button" % label

	var start_pos: Vector2 = frame.position
	header.gui_input.emit(_make_mouse_button(start_pos + Vector2(20, 10), true))
	header.gui_input.emit(_make_mouse_motion(start_pos + Vector2(70, 40)))
	header.gui_input.emit(_make_mouse_button(start_pos + Vector2(70, 40), false))
	if frame.position == start_pos:
		return "%s FloatingWindowFrame did not move when dragged by header" % label

	# Clamp off-screen top-left
	header.gui_input.emit(_make_mouse_button(frame.position + Vector2(10, 10), true))
	header.gui_input.emit(_make_mouse_motion(Vector2(-800, -600)))
	header.gui_input.emit(_make_mouse_button(Vector2(-800, -600), false))
	if frame.position.x < 0.0 or frame.position.y < 0.0:
		return "%s FloatingWindowFrame did not clamp to viewport, got %s" % [label, str(frame.position)]

	close_flag[0] = false
	close_btn.emit_signal("pressed")
	if not close_flag[0]:
		return "%s close button did not emit close/resume signal" % label

	return "OK"


func test_01_crafting_window_frame_nonblocking_drag_and_formula_free(tree: SceneTree) -> String:
	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)

	var sibling: Control = Control.new()
	host.add_child(sibling)

	var modal: Control = CraftingModalScript.new()
	host.add_child(modal)
	# Ensure sibling is above modal initially to test click-to-raise
	sibling.move_to_front()
	await tree.process_frame

	if modal.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		host.queue_free()
		return "CraftingModal root must use MOUSE_FILTER_IGNORE for non-blocking Floating Window"
	if _has_blocking_backdrop(modal):
		host.queue_free()
		return "CraftingModal must not have a full-screen ColorRect backdrop"
	if not modal.has_method("get_window_frame"):
		host.queue_free()
		return "CraftingModal must expose get_window_frame()"

	var closed: Array[bool] = [false]
	modal.connect("close_requested", func() -> void: closed[0] = true)
	var frame: PanelContainer = modal.call("get_window_frame") as PanelContainer
	var frame_err: String = _verify_frame_drag_clamp_and_close(frame, closed, "CraftingModal")
	if frame_err != "OK":
		host.queue_free()
		return frame_err

	# Clicking frame raises CraftingModal root to front
	sibling.move_to_front()
	frame.call("raise_window")
	if modal.get_index() <= sibling.get_index():
		host.queue_free()
		return "CraftingModal root did not move_to_front() when FloatingWindowFrame raised"

	# Verify Crafting & Cooking workflows + formula-free previews
	var session: Object = GameSessionScript.new()
	session.start_new_game(7717)
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "anvil")
	session.set_station_at(Vector2i(ppos.x - 1, ppos.y), "cooking_station")
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 4))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 4))
	session.add_item_to_inventory(session.create_ingredient("meat", 2))
	session.add_item_to_inventory(session.create_ingredient("carrot", 2))

	modal.call("refresh_from_session", session)
	if not bool(modal.call("select_recipe_by_id", "anvil_sword")):
		host.queue_free()
		return "CraftingModal failed to select anvil_sword"
	if not bool(modal.call("select_material", "iron")):
		host.queue_free()
		return "CraftingModal failed to select iron material"

	var craft_summary: String = String(modal.call("get_summary_text"))
	for token: String in ["Quality Roll Chances", "%", "base_xp", "Roll ", "x1.", "x2."]:
		if craft_summary.contains(token):
			host.queue_free()
			return "CraftingModal craft summary contains raw formula '%s': %s" % [token, craft_summary]

	var craft_res: Dictionary = modal.call("craft_selected")
	if not bool(craft_res.get("ok", false)):
		host.queue_free()
		return "CraftingModal craft_selected failed: %s" % str(craft_res)

	# Switch to Cook tab and cook a meal
	modal.call("set_active_tab", "cook")
	if String(modal.call("get_active_tab")) != "cook":
		host.queue_free()
		return "CraftingModal failed to switch to cook tab"
	if not bool(modal.call("add_cooking_ingredient", "meat")) or not bool(modal.call("add_cooking_ingredient", "carrot")):
		host.queue_free()
		return "CraftingModal failed to add cooking ingredients"

	var cook_summary: String = String(modal.call("get_summary_text"))
	for token: String in ["Cooking Bonus", "x1.", "x2.", "nutrition/XP", "base_xp", "%"]:
		if cook_summary.contains(token):
			host.queue_free()
			return "CraftingModal cook summary contains raw formula '%s': %s" % [token, cook_summary]

	var cook_res: Dictionary = modal.call("cook_selected")
	if not bool(cook_res.get("ok", false)):
		host.queue_free()
		return "CraftingModal cook_selected failed: %s" % str(cook_res)

	host.queue_free()
	await tree.process_frame
	return "OK"


func test_02_build_window_frame_nonblocking_drag_and_placement(tree: SceneTree) -> String:
	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)

	var sibling: Control = Control.new()
	host.add_child(sibling)

	var modal: Control = BuildModalScript.new()
	host.add_child(modal)
	sibling.move_to_front()
	await tree.process_frame

	if modal.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		host.queue_free()
		return "BuildModal root must use MOUSE_FILTER_IGNORE for non-blocking Floating Window"
	if _has_blocking_backdrop(modal):
		host.queue_free()
		return "BuildModal must not have a full-screen ColorRect backdrop"
	if not modal.has_method("get_window_frame"):
		host.queue_free()
		return "BuildModal must expose get_window_frame()"

	var closed: Array[bool] = [false]
	modal.connect("close_requested", func() -> void: closed[0] = true)
	var frame: PanelContainer = modal.call("get_window_frame") as PanelContainer
	var frame_err: String = _verify_frame_drag_clamp_and_close(frame, closed, "BuildModal")
	if frame_err != "OK":
		host.queue_free()
		return frame_err

	sibling.move_to_front()
	frame.call("raise_window")
	if modal.get_index() <= sibling.get_index():
		host.queue_free()
		return "BuildModal root did not move_to_front() when FloatingWindowFrame raised"

	var session: Object = GameSessionScript.new()
	session.start_new_game(7718)
	modal.call("refresh_from_session", session)

	var requested_sid: Array[String] = [""]
	modal.connect("placement_mode_requested", func(sid: String) -> void: requested_sid[0] = sid)
	if not bool(modal.call("select_structure_id", "storage_chest")):
		host.queue_free()
		return "BuildModal failed to select storage_chest"

	var place_btn: Button = modal.get_node_or_null("%SelectBuildButton") as Button
	var insp_lbl: Label = modal.get_node_or_null("%BuildInspectorText") as Label
	if place_btn == null or insp_lbl == null:
		host.queue_free()
		return "BuildModal missing %SelectBuildButton or %BuildInspectorText"
	if not insp_lbl.text.contains("Storage Chest"):
		host.queue_free()
		return "BuildModal inspector missing Storage Chest details: %s" % insp_lbl.text

	place_btn.emit_signal("pressed")
	if requested_sid[0] != "storage_chest":
		host.queue_free()
		return "BuildModal did not emit placement_mode_requested('storage_chest'), got '%s'" % requested_sid[0]

	host.queue_free()
	await tree.process_frame
	return "OK"


func test_03_chest_window_frame_nonblocking_drag_and_transfer(tree: SceneTree) -> String:
	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)

	var sibling: Control = Control.new()
	host.add_child(sibling)

	var modal: Control = ChestModalScript.new()
	host.add_child(modal)
	sibling.move_to_front()
	await tree.process_frame

	if modal.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		host.queue_free()
		return "ChestModal root must use MOUSE_FILTER_IGNORE for non-blocking Floating Window"
	if _has_blocking_backdrop(modal):
		host.queue_free()
		return "ChestModal must not have a full-screen ColorRect backdrop"
	if not modal.has_method("get_window_frame"):
		host.queue_free()
		return "ChestModal must expose get_window_frame()"

	var closed: Array[bool] = [false]
	modal.connect("close_requested", func() -> void: closed[0] = true)
	var frame: PanelContainer = modal.call("get_window_frame") as PanelContainer
	var frame_err: String = _verify_frame_drag_clamp_and_close(frame, closed, "ChestModal")
	if frame_err != "OK":
		host.queue_free()
		return frame_err

	sibling.move_to_front()
	frame.call("raise_window")
	if modal.get_index() <= sibling.get_index():
		host.queue_free()
		return "ChestModal root did not move_to_front() when FloatingWindowFrame raised"

	var session: Object = GameSessionScript.new()
	session.start_new_game(7719)
	var ppos: Vector2i = session.get_player_pos()
	var chest_pos: Vector2i = Vector2i(ppos.x + 1, ppos.y)
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 6))
	session.add_item_to_inventory(session.create_item("ore", "iron", "normal", 3))
	var place_res: Dictionary = session.place_structure("storage_chest", chest_pos)
	if not bool(place_res.get("ok", false)):
		host.queue_free()
		return "Failed to place storage_chest for ChestModal test: %s" % str(place_res)

	modal.call("open_chest", session, chest_pos)
	if not String(frame.get("window_title")).contains("Storage Chest"):
		host.queue_free()
		return "ChestModal FloatingWindowFrame title did not update with chest name"

	var items: Array[Dictionary] = session.get_inventory_items()
	var ore_idx: int = -1
	for i: int in range(items.size()):
		if String(items[i].get("base_type_id", "")) == "ore":
			ore_idx = i
			break
	if ore_idx < 0:
		host.queue_free()
		return "Expected Iron Ore in inventory for ChestModal transfer test"

	var wt_before: float = float(session.get_vitals().get("carry_weight", 0.0))
	modal.call("select_player_item_index", ore_idx)
	var dep_btn: Button = modal.get_node_or_null("%DepositOneButton") as Button
	var wd_btn: Button = modal.get_node_or_null("%WithdrawOneButton") as Button
	var wt_lbl: Label = modal.get_node_or_null("%ChestCarryWeightLabel") as Label
	if dep_btn == null or wd_btn == null or wt_lbl == null:
		host.queue_free()
		return "ChestModal missing deposit/withdraw buttons or weight label"

	dep_btn.emit_signal("pressed")
	var wt_after_dep: float = float(session.get_vitals().get("carry_weight", 0.0))
	if wt_after_dep >= wt_before:
		host.queue_free()
		return "ChestModal deposit did not reduce player carry weight"

	modal.call("select_chest_item_index", 0)
	wd_btn.emit_signal("pressed")
	var wt_after_wd: float = float(session.get_vitals().get("carry_weight", 0.0))
	if not is_equal_approx(wt_after_wd, wt_before):
		host.queue_free()
		return "ChestModal withdraw did not restore player carry weight"

	if wt_lbl.text.contains("15 + STR") or wt_lbl.text.contains("base_xp"):
		host.queue_free()
		return "ChestModal weight label contains raw formula: %s" % wt_lbl.text

	host.queue_free()
	await tree.process_frame
	return "OK"


func test_04_pause_window_frame_controls_and_signals(tree: SceneTree) -> String:
	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)

	var modal: Control = PauseMenuModalScript.new()
	host.add_child(modal)
	await tree.process_frame

	if not modal.has_method("get_window_frame"):
		host.queue_free()
		return "PauseMenuModal must expose get_window_frame()"

	var resumed: Array[bool] = [false]
	var saved: Array[bool] = [false]
	var loaded: Array[bool] = [false]
	var titled: Array[bool] = [false]
	modal.connect("resume_requested", func() -> void: resumed[0] = true)
	modal.connect("save_requested", func() -> void: saved[0] = true)
	modal.connect("load_requested", func() -> void: loaded[0] = true)
	modal.connect("return_to_title_requested", func() -> void: titled[0] = true)

	var frame: PanelContainer = modal.call("get_window_frame") as PanelContainer
	var frame_err: String = _verify_frame_drag_clamp_and_close(frame, resumed, "PauseMenuModal")
	if frame_err != "OK":
		host.queue_free()
		return frame_err

	var resume_btn: Button = modal.get_node_or_null("%ResumeButton") as Button
	var save_btn: Button = modal.get_node_or_null("%SaveGameButton") as Button
	var load_btn: Button = modal.get_node_or_null("%LoadGameButton") as Button
	var controls_btn: Button = modal.get_node_or_null("%PauseControlsButton") as Button
	var title_btn: Button = modal.get_node_or_null("%ReturnToTitleButton") as Button
	var controls_overlay: Control = modal.get_node_or_null("%PauseControlsOverlay") as Control
	var status_lbl: Label = modal.get_node_or_null("%PauseStatusLabel") as Label
	if resume_btn == null or save_btn == null or load_btn == null or controls_btn == null or title_btn == null or controls_overlay == null or status_lbl == null:
		host.queue_free()
		return "PauseMenuModal missing one or more required unique-name controls"

	modal.call("refresh_state", false, "")
	if not load_btn.disabled:
		host.queue_free()
		return "LoadGameButton should be disabled when has_save is false"

	modal.call("refresh_state", true, "Ready")
	if load_btn.disabled or status_lbl.text != "Ready":
		host.queue_free()
		return "refresh_state(true, 'Ready') did not enable LoadGameButton or set status"

	modal.call("set_status_message", "Saved!", false)
	if status_lbl.text != "Saved!":
		host.queue_free()
		return "set_status_message did not update status label"

	# Controls overlay toggle
	controls_btn.emit_signal("pressed")
	if not bool(modal.call("is_controls_open")) or not controls_overlay.visible:
		host.queue_free()
		return "Pressing PauseControlsButton did not open Controls overlay"
	modal.call("close_controls")
	if bool(modal.call("is_controls_open")) or controls_overlay.visible:
		host.queue_free()
		return "close_controls() did not close Controls overlay"

	# Button signals
	save_btn.emit_signal("pressed")
	load_btn.emit_signal("pressed")
	title_btn.emit_signal("pressed")
	if not saved[0] or not loaded[0] or not titled[0]:
		host.queue_free()
		return "PauseMenuModal did not emit save/load/title signals"

	# Keyboard navigation
	var down_ev: InputEventAction = InputEventAction.new()
	down_ev.action = "move_down"
	down_ev.pressed = true
	if not bool(modal.call("handle_modal_key_event", down_ev)) or int(modal.call("get_selected_index")) != 1:
		host.queue_free()
		return "PauseMenuModal keyboard navigation broken"

	host.queue_free()
	await tree.process_frame
	return "OK"
