extends RefCounted

## Behavioral E2E tests at the real Godot scene tree seam (TitleScreen + Main).

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func test_01_title_screen_controls_and_new_game(tree: SceneTree) -> String:
	var packed: Resource = load("res://scenes/TitleScreen.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/TitleScreen.tscn"

	var title_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(title_scene)
	await tree.process_frame

	var seed_input: LineEdit = title_scene.get_node_or_null("%SeedInput") as LineEdit
	var new_game_btn: Button = title_scene.get_node_or_null("%NewGameButton") as Button
	var continue_btn: Button = title_scene.get_node_or_null("%ContinueButton") as Button
	var controls_btn: Button = title_scene.get_node_or_null("%ControlsButton") as Button
	var quit_btn: Button = title_scene.get_node_or_null("%QuitButton") as Button
	var controls_overlay: Control = title_scene.get_node_or_null("%ControlsOverlay") as Control

	if seed_input == null or new_game_btn == null or continue_btn == null or controls_btn == null or quit_btn == null or controls_overlay == null:
		title_scene.queue_free()
		return "Missing required TitleScreen UI controls"

	if not continue_btn.disabled:
		title_scene.queue_free()
		return "Continue button should be disabled when no save exists"

	if controls_overlay.visible:
		title_scene.queue_free()
		return "Controls overlay should start hidden"

	controls_btn.emit_signal("pressed")
	await tree.process_frame
	if not controls_overlay.visible:
		title_scene.queue_free()
		return "Controls overlay should become visible after pressing Controls"

	controls_btn.emit_signal("pressed")
	await tree.process_frame
	if controls_overlay.visible:
		title_scene.queue_free()
		return "Controls overlay should hide again when toggled"

	# Prepare seeded New Game via TitleScreen API without quitting tree
	seed_input.text = "12345"
	var session: Object = title_scene.call("prepare_new_game_session")
	if session == null or int(session.get_world_seed()) != 12345:
		title_scene.queue_free()
		return "TitleScreen failed to prepare seeded GameSession (12345)"

	title_scene.queue_free()
	await tree.process_frame
	return "OK"


func test_02_main_scene_hud_movement_wait_and_night_tint(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	var audio_mgr: Node = tree.root.get_node_or_null("AudioManager")
	if app_state == null or audio_mgr == null:
		return "Autoloads AppState and AudioManager must be present"

	if not bool(audio_mgr.call("is_headless_mode")):
		return "Expected AudioManager to detect headless mode"
	if bool(audio_mgr.call("play_sfx", "step")):
		return "AudioManager.play_sfx must safely no-op (return false) in headless mode"

	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	app_state.set("active_session", session)

	var packed: Resource = load("res://scenes/Main.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"

	var main_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var vitals_label: Label = main_scene.get_node_or_null("%WeightLabel") as Label
	var day_turn_label: Label = main_scene.get_node_or_null("%DayTurnLabel") as Label
	var biome_label: Label = main_scene.get_node_or_null("%BiomeLabel") as Label
	var hints_label: Label = main_scene.get_node_or_null("%HintsLabel") as Label
	var log_box: RichTextLabel = main_scene.get_node_or_null("%ActionLogText") as RichTextLabel
	var night_modulate: CanvasModulate = main_scene.get_node_or_null("%NightModulate") as CanvasModulate

	if vitals_label == null or day_turn_label == null or biome_label == null or hints_label == null or log_box == null or night_modulate == null:
		main_scene.queue_free()
		return "Missing required Main scene HUD or NightModulate nodes"

	if not day_turn_label.text.contains("Day 1") or not day_turn_label.text.contains("Day"):
		main_scene.queue_free()
		return "HUD DayTurnLabel did not show initial Day 1 state: %s" % day_turn_label.text
	if not biome_label.text.contains("Lush Meadow"):
		main_scene.queue_free()
		return "HUD BiomeLabel did not show Lush Meadow: %s" % biome_label.text
	if log_box.text.is_empty():
		main_scene.queue_free()
		return "Action Log should contain initial welcome entries"

	var day_color: Color = night_modulate.color
	var start_pos: Vector2i = session.get_player_pos()
	main_scene.call("execute_move", Vector2i(1, 0))
	await tree.process_frame

	if session.get_player_pos() != start_pos + Vector2i(1, 0):
		main_scene.queue_free()
		return "Main.execute_move did not move player"
	if not day_turn_label.text.contains("1/240"):
		main_scene.queue_free()
		return "HUD did not update turn counter after move: %s" % day_turn_label.text

	# Advance into Night (turn 165)
	for _i: int in range(164):
		main_scene.call("execute_wait")
	await tree.process_frame

	if not day_turn_label.text.contains("Night"):
		main_scene.queue_free()
		return "HUD did not switch to Night at turn 165: %s" % day_turn_label.text

	var night_color: Color = night_modulate.color
	if night_color.r >= day_color.r or night_color.g >= day_color.g:
		main_scene.queue_free()
		return "Expected atmospheric night tint to darken world modulate (day=%s, night=%s)" % [str(day_color), str(night_color)]

	main_scene.queue_free()
	await tree.process_frame
	return "OK"


func test_03_character_sheet_modal_hud_vitals_and_sleep(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"

	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	app_state.set("active_session", session)

	var packed: Resource = load("res://scenes/Main.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"

	var main_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var char_modal: Control = main_scene.get_node_or_null("%CharacterSheetModal") as Control
	var char_btn: Button = main_scene.get_node_or_null("%CharacterButton") as Button
	var sleep_btn: Button = main_scene.get_node_or_null("%SleepButton") as Button
	var weight_label: Label = main_scene.get_node_or_null("%WeightLabel") as Label
	var log_box: RichTextLabel = main_scene.get_node_or_null("%ActionLogText") as RichTextLabel

	if char_modal == null or char_btn == null or sleep_btn == null or weight_label == null or log_box == null:
		main_scene.queue_free()
		return "Missing CharacterSheetModal, CharacterButton, or SleepButton in Main scene"

	if char_modal.visible:
		main_scene.queue_free()
		return "CharacterSheetModal should start hidden"

	# Gain XP to populate live formula log and level up Mining -> Lv2
	session.gain_skill_xp("mining", 50.0, "Iron Vein")
	session.set_carry_weight(17.0)
	main_scene.call("refresh_ui")
	await tree.process_frame

	if not weight_label.text.contains("Encumbered"):
		main_scene.queue_free()
		return "Expected HUD WeightLabel to display Encumbered state at 17.0/17.0 kg, got: %s" % weight_label.text

	if not log_box.text.contains("Mining") or not log_box.text.contains("100%") or not log_box.text.contains("Strength"):
		main_scene.queue_free()
		return "Expected ActionLogText to display live XP/Potential formula breakdown"

	# Open Character Sheet via mouse button click
	char_btn.emit_signal("pressed")
	await tree.process_frame
	if not char_modal.visible:
		main_scene.queue_free()
		return "CharacterSheetModal should open when CharacterButton is clicked"

	var rendered_text: String = String(char_modal.call("get_summary_text"))
	for expected_name: String in [
		"Strength", "Endurance", "Dexterity", "Perception", "Learning", "Magic",
		"Mining", "Woodcutting", "Crafting", "Cooking", "Farming", "Swordsmanship", "Evasion", "Fishing",
	]:
		if not rendered_text.contains(expected_name):
			main_scene.queue_free()
			return "CharacterSheetModal missing entry for: %s" % expected_name
	if not rendered_text.contains("Lv.2") or not rendered_text.contains("85%"):
		main_scene.queue_free()
		return "CharacterSheetModal did not reflect Mining Lv.2 and 85%% Potential: %s" % rendered_text

	# Close Character Sheet via Close button
	var close_btn: Button = char_modal.get_node_or_null("%CloseCharSheetButton") as Button
	if close_btn == null:
		main_scene.queue_free()
		return "Missing CloseCharSheetButton inside CharacterSheetModal"
	close_btn.emit_signal("pressed")
	await tree.process_frame
	if char_modal.visible:
		main_scene.queue_free()
		return "CharacterSheetModal should hide when CloseCharSheetButton is pressed"

	# Toggle via keyboard helper (K)
	main_scene.call("toggle_character_sheet")
	await tree.process_frame
	if not char_modal.visible:
		main_scene.queue_free()
		return "toggle_character_sheet should open CharacterSheetModal"
	main_scene.call("toggle_character_sheet")
	await tree.process_frame
	if char_modal.visible:
		main_scene.queue_free()
		return "toggle_character_sheet should close CharacterSheetModal"

	# Sleep via HUD SleepButton (near starter camp mat)
	var turns_before: int = int(session.get_time_state()["total_turns"])
	sleep_btn.emit_signal("pressed")
	await tree.process_frame
	if int(session.get_time_state()["total_turns"]) != turns_before + 100:
		main_scene.queue_free()
		return "SleepButton should advance 100 turns when near Starter Camp Mat"

	main_scene.queue_free()
	await tree.process_frame
	return "OK"


func test_04_inventory_modal_keyboard_mouse_and_gathering(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"

	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	session.add_item_to_inventory(session.create_item("sword", "iron", "fine"))
	session.add_item_to_inventory(session.create_item("armor", "bronze", "normal"))
	session.add_item_to_inventory(session.create_item("ring", "silver", "superior"))
	app_state.set("active_session", session)

	var packed: Resource = load("res://scenes/Main.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"

	var main_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var inv_modal: Control = main_scene.get_node_or_null("%InventoryModal") as Control
	var inv_btn: Button = main_scene.get_node_or_null("%InventoryButton") as Button
	var interact_btn: Button = main_scene.get_node_or_null("%InteractButton") as Button
	var log_box: RichTextLabel = main_scene.get_node_or_null("%ActionLogText") as RichTextLabel

	if inv_modal == null or inv_btn == null or interact_btn == null or log_box == null:
		main_scene.queue_free()
		return "Missing InventoryModal, InventoryButton, or InteractButton in Main scene"

	if inv_modal.visible:
		main_scene.queue_free()
		return "InventoryModal should start hidden"

	# Open via mouse button
	inv_btn.emit_signal("pressed")
	await tree.process_frame
	if not inv_modal.visible:
		main_scene.queue_free()
		return "InventoryModal should open when InventoryButton is pressed"

	var summary: String = String(inv_modal.call("get_summary_text"))
	if not summary.contains("Fine Iron Sword") or not summary.contains("Bronze Cuirass") or not summary.contains("Superior Silver Ring"):
		main_scene.queue_free()
		return "InventoryModal missing expected items: %s" % summary

	# Select Fine Iron Sword and equip via EquipButton (mouse)
	var items: Array[Dictionary] = session.get_inventory_items()
	var sword_idx: int = -1
	for i: int in range(items.size()):
		if String(items[i].get("display_name", "")) == "Fine Iron Sword":
			sword_idx = i
			break
	if sword_idx < 0:
		main_scene.queue_free()
		return "Could not locate Fine Iron Sword in inventory"

	inv_modal.call("select_item_index", sword_idx)
	var inspector: Label = inv_modal.get_node_or_null("%InspectorText") as Label
	if inspector == null or not inspector.text.contains("Dice:"):
		main_scene.queue_free()
		return "InspectorText did not show modular stats for Fine Iron Sword"

	var equip_btn: Button = inv_modal.get_node_or_null("%EquipButton") as Button
	equip_btn.emit_signal("pressed")
	await tree.process_frame
	if String((session.get_equipment()["weapon"] as Dictionary).get("display_name", "")) != "Fine Iron Sword":
		main_scene.queue_free()
		return "EquipButton did not equip Fine Iron Sword into Weapon slot"

	# Close via CloseInventoryButton
	var close_btn: Button = inv_modal.get_node_or_null("%CloseInventoryButton") as Button
	close_btn.emit_signal("pressed")
	await tree.process_frame
	if inv_modal.visible:
		main_scene.queue_free()
		return "CloseInventoryButton did not close InventoryModal"

	# Toggle via keyboard helper (I)
	main_scene.call("toggle_inventory")
	await tree.process_frame
	if not inv_modal.visible:
		main_scene.queue_free()
		return "toggle_inventory did not open InventoryModal"
	main_scene.call("toggle_inventory")
	await tree.process_frame
	if inv_modal.visible:
		main_scene.queue_free()
		return "toggle_inventory did not close InventoryModal"

	# Move beside Homestead Goat (player starts at (8,12), goat is at (9,11)) -> already adjacent!
	interact_btn.emit_signal("pressed")
	await tree.process_frame
	if int(session.get_item_count("ingredient", "", "milk")) != 1:
		main_scene.queue_free()
		return "InteractButton beside Homestead Goat should milk it for Fresh Milk"
	if not log_box.text.contains("Fresh Milk"):
		main_scene.queue_free()
		return "ActionLogText should log Fresh Milk gather feedback"

	main_scene.queue_free()
	await tree.process_frame
	return "OK"
