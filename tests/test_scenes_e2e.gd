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
