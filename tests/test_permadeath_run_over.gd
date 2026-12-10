extends RefCounted

## Behavioral tests for Ticket #26:
## Permadeath Run Mode, Run Statistics, Save Deletion & Run Over Epitaph Screen.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const SaveSystemScript := preload("res://scripts/sim/SaveSystem.gd")

const FORBIDDEN_PROSE_TOKENS: Array[String] = [
	"->",
	"%",
	"base_xp",
	"1d4+",
	"1d6+",
	"1d8+",
	"x0.",
	"x1.",
	"x2.",
	"Lv^",
	"round(",
	"<=",
	">=",
	"[Combat]",
	"[XP",
]


func _check_prose(text: String, context: String) -> String:
	if text.strip_edges().is_empty():
		return "%s must not be empty" % context
	for tok: String in FORBIDDEN_PROSE_TOKENS:
		if text.contains(tok):
			return "%s contains raw formula token '%s': %s" % [context, tok, text]
	return ""


func _find_walkable_adjacent(session: Object, pos: Vector2i) -> Vector2i:
	var reg: Object = session.get_registry()
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cand: Vector2i = pos + d
		if not session.is_in_bounds(cand):
			continue
		var t: Dictionary = session.get_tile(cand)
		if reg.is_tile_walkable(String(t.get("tile_id", ""))) and session.get_entity_at(cand).is_empty():
			return cand
	return Vector2i(-1, -1)


func test_01_run_stats_enemies_slain_and_save_roundtrip(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2601, {
		"character_name": "Kaelen",
		"race_id": "elf",
		"class_id": "rogue",
		"run_mode": "permadeath",
	})

	if bool(session.is_run_over()):
		return "New session should not start in run_over state"
	if int(session.get_enemies_slain()) != 0:
		return "Expected initial enemies_slain == 0, got %d" % int(session.get_enemies_slain())

	# Spawn an enemy adjacent to player and defeat it
	var adj: Vector2i = _find_walkable_adjacent(session, session.get_player_pos())
	if adj == Vector2i(-1, -1):
		return "Could not find walkable adjacent tile for enemy spawn"
	var spawned: Dictionary = session.spawn_enemy_for_test("forest_slime", adj)
	if spawned.is_empty():
		return "Failed to spawn test enemy"

	var defeated: bool = false
	for _attempt: int in range(25):
		var atk: Dictionary = session.move_player(adj - session.get_player_pos())
		if bool(atk.get("enemy_defeated", false)):
			defeated = true
			break
		var cur_ent: Dictionary = session.get_entity_at(adj)
		if cur_ent.is_empty():
			defeated = true
			break
	if not defeated:
		return "Failed to defeat 1 HP test enemy"
	if int(session.get_enemies_slain()) != 1:
		return "Expected enemies_slain == 1 after defeating enemy, got %d" % int(session.get_enemies_slain())

	# Level up mining so it is clearly the highest skill
	for _i: int in range(6):
		session.gain_skill_xp("mining", 200.0, "Mining")

	# Take non-lethal damage from Cave Troll
	session.apply_damage(5, "Cave Troll")
	if String(session.get_last_damage_source()) != "Cave Troll":
		return "Expected last_damage_source 'Cave Troll', got '%s'" % String(session.get_last_damage_source())

	# Save and reload round-trip
	var save_dict: Dictionary = session.to_save_dict()
	var restored: Object = GameSessionScript.new()
	var load_res: Dictionary = restored.from_save_dict(save_dict)
	if not bool(load_res.get("ok", false)):
		return "from_save_dict failed: %s" % str(load_res)
	if int(restored.get_enemies_slain()) != 1:
		return "Restored enemies_slain mismatch: %d" % int(restored.get_enemies_slain())
	if String(restored.get_last_damage_source()) != "Cave Troll":
		return "Restored last_damage_source mismatch: %s" % String(restored.get_last_damage_source())
	if bool(restored.is_run_over()):
		return "Restored alive session should not be run_over"

	var summary: Dictionary = restored.get_run_over_summary()
	if String(summary.get("character_name", "")) != "Kaelen":
		return "Summary character_name mismatch: %s" % str(summary)
	if String(summary.get("race_name", "")) != "Elf":
		return "Summary race_name mismatch: %s" % str(summary)
	if String(summary.get("class_name", "")) != "Rogue":
		return "Summary class_name mismatch: %s" % str(summary)
	if int(summary.get("world_seed", 0)) != 2601:
		return "Summary world_seed mismatch: %s" % str(summary)
	if int(summary.get("enemies_slain", -1)) != 1:
		return "Summary enemies_slain mismatch: %s" % str(summary)
	if String(summary.get("highest_skill_name", "")) != "Mining":
		return "Summary highest_skill_name expected Mining, got '%s'" % String(summary.get("highest_skill_name", ""))
	if int(summary.get("highest_skill_level", 0)) <= 1:
		return "Summary highest_skill_level expected > 1, got %d" % int(summary.get("highest_skill_level", 0))

	# Legacy save without run stats fields must load cleanly with safe defaults
	var legacy_dict: Dictionary = save_dict.duplicate(true)
	var lp: Dictionary = legacy_dict["player"] as Dictionary
	lp.erase("enemies_slain")
	lp.erase("last_damage_source")
	lp.erase("cause_of_death")
	lp.erase("is_run_over")
	var legacy_session: Object = GameSessionScript.new()
	var legacy_res: Dictionary = legacy_session.from_save_dict(legacy_dict)
	if not bool(legacy_res.get("ok", false)):
		return "Legacy save failed to load: %s" % str(legacy_res)
	if int(legacy_session.get_enemies_slain()) != 0 or not String(legacy_session.get_last_damage_source()).is_empty() or bool(legacy_session.is_run_over()):
		return "Legacy save did not restore safe defaults for run stats"

	return "OK"


func test_02_permadeath_combat_death_after_mana_body_and_withstand_deletes_save(_tree: SceneTree) -> String:
	var temp_save: String = "user://test_ticket26_permadeath_combat.json"
	SaveSystemScript.delete_save(temp_save)

	var session: Object = GameSessionScript.new()
	session.start_new_game(2602, {
		"character_name": "Vex",
		"race_id": "human",
		"class_id": "executioner",
		"run_mode": "permadeath",
	})
	session.set_save_file_path(temp_save)
	var save_res: Dictionary = session.save_to_file(temp_save)
	if not bool(save_res.get("ok", false)) or not SaveSystemScript.has_save_file(temp_save):
		return "Failed to persist initial permadeath save"

	# Enable auto-combat so Stamina Withstand is active
	session.toggle_auto_combat()

	# 1. Lethal blow while MP is sufficient -> Mana Body absorbs, run continues, save intact
	var cur_hp: int = int(session.get_vitals()["hp"])
	var cur_mp: int = int(session.get_vitals()["mp"])
	if cur_mp < 20:
		SaveSystemScript.delete_save(temp_save)
		return "Expected Executioner to have >= 20 MP, got %d" % cur_mp
	var mb_res: Dictionary = session.apply_combat_damage_to_player(cur_hp + 5, "Cave Troll")
	if not bool(mb_res.get("mana_body_triggered", false)) or bool(session.is_run_over()):
		SaveSystemScript.delete_save(temp_save)
		return "Expected Mana Body to absorb lethal blow before Permadeath: %s" % str(mb_res)
	if not SaveSystemScript.has_save_file(temp_save):
		return "Save file should NOT be deleted when Mana Body saves the player"

	# 2. Drain MP to 0; lethal blow while Stamina >= withstand cost -> Withstand saves player
	session.consume_mp(int(session.get_vitals()["mp"]))
	var ws_res: Dictionary = session.apply_combat_damage_to_player(25, "Cave Troll")
	if not bool(ws_res.get("withstood", false)) or bool(session.is_run_over()):
		SaveSystemScript.delete_save(temp_save)
		return "Expected Stamina Withstand to save player before Permadeath: %s" % str(ws_res)
	if not SaveSystemScript.has_save_file(temp_save):
		return "Save file should NOT be deleted when Withstand saves the player"

	# 3. Drain Stamina to 0; connect to run_over signal; lethal blow -> Permadeath!
	session.consume_stamina(int(session.get_vitals()["stamina"]))
	var signal_capture: Dictionary = {"fired": false, "summary": {}}
	session.run_over.connect(func(summary: Dictionary) -> void:
		signal_capture["fired"] = true
		signal_capture["summary"] = summary
	)

	var fatal_res: Dictionary = session.apply_combat_damage_to_player(25, "Cave Troll")
	if not bool(fatal_res.get("run_over", false)) or bool(fatal_res.get("collapsed", false)):
		SaveSystemScript.delete_save(temp_save)
		return "Expected permadeath run_over=true and collapsed=false, got: %s" % str(fatal_res)
	if not bool(session.is_run_over()):
		SaveSystemScript.delete_save(temp_save)
		return "Expected session.is_run_over() == true after permadeath"
	if int(session.get_collapse_count()) != 0:
		SaveSystemScript.delete_save(temp_save)
		return "Expected collapse_count == 0 in Permadeath mode, got %d" % int(session.get_collapse_count())
	if int(session.get_vitals()["hp"]) != 0:
		SaveSystemScript.delete_save(temp_save)
		return "Expected HP == 0 after permadeath, got %d" % int(session.get_vitals()["hp"])
	if not bool(signal_capture["fired"]):
		SaveSystemScript.delete_save(temp_save)
		return "Expected GameSession.run_over signal to emit on permadeath"
	if SaveSystemScript.has_save_file(temp_save):
		SaveSystemScript.delete_save(temp_save)
		return "Expected permadeath to delete persisted save file at %s" % temp_save

	var cod: String = String(session.get_cause_of_death())
	if cod != "Slain by Cave Troll":
		return "Expected cause_of_death 'Slain by Cave Troll', got '%s'" % cod
	var prose_err: String = _check_prose(cod, "cause_of_death")
	if not prose_err.is_empty():
		return prose_err

	# Gameplay actions and saving must be blocked once run is over
	var move_res: Dictionary = session.move_player(Vector2i(1, 0))
	if bool(move_res.get("ok", true)) or String(move_res.get("reason", "")) != "run_over":
		return "Expected move_player to be blocked with reason 'run_over', got: %s" % str(move_res)
	var wait_res: Dictionary = session.wait_turn()
	if bool(wait_res.get("ok", true)) or String(wait_res.get("reason", "")) != "run_over":
		return "Expected wait_turn to be blocked with reason 'run_over', got: %s" % str(wait_res)
	var resave_res: Dictionary = session.save_to_file(temp_save)
	if bool(resave_res.get("ok", true)) or String(resave_res.get("reason", "")) != "run_over":
		SaveSystemScript.delete_save(temp_save)
		return "Expected save_to_file to be blocked after permadeath, got: %s" % str(resave_res)

	return "OK"


func test_03_permadeath_starvation_death_deletes_save_and_sets_prose(_tree: SceneTree) -> String:
	var temp_save: String = "user://test_ticket26_permadeath_starve.json"
	SaveSystemScript.delete_save(temp_save)

	var session: Object = GameSessionScript.new()
	session.start_new_game(2603, {
		"character_name": "Mira",
		"race_id": "fairy",
		"class_id": "mage",
		"run_mode": "permadeath",
	})
	session.set_save_file_path(temp_save)
	session.save_to_file(temp_save)
	if not SaveSystemScript.has_save_file(temp_save):
		return "Failed to save before starvation test"

	# Drain hunger to 0 and HP to 2 so a single wait_turn starves player to 0 HP
	session.consume_hunger(100.0)
	var hp_now: int = int(session.get_vitals()["hp"])
	if hp_now > 2:
		session.apply_damage(hp_now - 2, "hazard")

	var wres: Dictionary = session.wait_turn()
	if not bool(session.is_run_over()):
		SaveSystemScript.delete_save(temp_save)
		return "Expected starvation in Permadeath mode to trigger run_over, wait_turn=%s" % str(wres)
	if int(session.get_collapse_count()) != 0:
		SaveSystemScript.delete_save(temp_save)
		return "Expected collapse_count == 0 on starvation permadeath"
	if String(session.get_cause_of_death()) != "Starved to death":
		SaveSystemScript.delete_save(temp_save)
		return "Expected cause_of_death 'Starved to death', got '%s'" % String(session.get_cause_of_death())
	if SaveSystemScript.has_save_file(temp_save):
		SaveSystemScript.delete_save(temp_save)
		return "Expected starvation permadeath to delete persisted save file"

	var prose_err: String = _check_prose(String(session.get_cause_of_death()), "starvation cause_of_death")
	if not prose_err.is_empty():
		return prose_err

	return "OK"


func test_04_standard_mode_soft_collapse_preserves_save(_tree: SceneTree) -> String:
	var temp_save: String = "user://test_ticket26_standard_collapse.json"
	SaveSystemScript.delete_save(temp_save)

	var session: Object = GameSessionScript.new()
	session.start_new_game(2604, {
		"character_name": "Rowan",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	session.set_save_file_path(temp_save)
	session.save_to_file(temp_save)
	if not SaveSystemScript.has_save_file(temp_save):
		return "Failed to save before standard collapse test"

	var hp_now: int = int(session.get_vitals()["hp"])
	var res: Dictionary = session.apply_combat_damage_to_player(hp_now + 50, "Wild Wolf")
	if not bool(res.get("collapsed", false)) or bool(res.get("run_over", false)):
		SaveSystemScript.delete_save(temp_save)
		return "Expected Standard mode to soft-collapse without run_over: %s" % str(res)
	if bool(session.is_run_over()):
		SaveSystemScript.delete_save(temp_save)
		return "Standard mode should NOT set is_run_over()"
	if int(session.get_collapse_count()) != 1:
		SaveSystemScript.delete_save(temp_save)
		return "Expected collapse_count == 1 in Standard mode, got %d" % int(session.get_collapse_count())
	if int(session.get_vitals()["hp"]) <= 0:
		SaveSystemScript.delete_save(temp_save)
		return "Expected positive HP after Standard soft-collapse"
	if not SaveSystemScript.has_save_file(temp_save):
		return "Standard mode soft-collapse must NOT delete the save file"

	SaveSystemScript.delete_save(temp_save)
	return "OK"


func test_05_main_scene_run_over_epitaph_and_title_continue_disabled_e2e(tree: SceneTree) -> String:
	var temp_save: String = "user://test_ticket26_e2e_permadeath.json"
	SaveSystemScript.delete_save(temp_save)

	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "AppState autoload missing"

	var session: Object = GameSessionScript.new()
	session.start_new_game(2605, {
		"character_name": "Theron",
		"race_id": "dwarf",
		"class_id": "warrior",
		"run_mode": "permadeath",
	})
	# Train woodcutting so it is clearly the highest skill
	for _i: int in range(6):
		session.gain_skill_xp("woodcutting", 200.0, "Chopping")
	app_state.set("active_session", session)

	var main_packed: Resource = load("res://scenes/Main.tscn")
	if main_packed == null or not (main_packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"
	var main_scene: Node = (main_packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	main_scene.call("set_save_file_path", temp_save)
	var save_res: Dictionary = main_scene.call("execute_quick_save")
	if not bool(save_res.get("ok", false)) or not SaveSystemScript.has_save_file(temp_save):
		main_scene.queue_free()
		await tree.process_frame
		return "Quick-save failed in Main scene: %s" % str(save_res)

	if bool(main_scene.call("is_run_over_visible")):
		main_scene.queue_free()
		SaveSystemScript.delete_save(temp_save)
		await tree.process_frame
		return "Run Over epitaph overlay should start hidden while alive"

	# Defeat 1 enemy so enemies_slain == 1
	var adj: Vector2i = _find_walkable_adjacent(session, session.get_player_pos())
	if adj != Vector2i(-1, -1):
		session.spawn_enemy_for_test("forest_slime", adj)
		for _attempt: int in range(25):
			var atk: Dictionary = main_scene.call("execute_move", adj - session.get_player_pos())
			if bool(atk.get("enemy_defeated", false)) or session.get_entity_at(adj).is_empty():
				break

	# Trigger lethal blow from Cave Troll
	var hp_now: int = int(session.get_vitals()["hp"])
	session.apply_combat_damage_to_player(hp_now + 100, "Cave Troll")
	await tree.process_frame

	if not bool(main_scene.call("is_run_over_visible")):
		main_scene.queue_free()
		SaveSystemScript.delete_save(temp_save)
		await tree.process_frame
		return "Expected Run Over epitaph overlay to appear automatically on permadeath"

	var overlay: Control = main_scene.call("get_run_over_overlay") as Control
	if overlay == null or not overlay.visible:
		main_scene.queue_free()
		SaveSystemScript.delete_save(temp_save)
		await tree.process_frame
		return "get_run_over_overlay() returned null or hidden control"

	var epitaph_text: String = String(overlay.call("get_epitaph_summary_text"))
	for expected_fragment: String in ["Theron", "Dwarf", "Warrior", "2605", "Slain by Cave Troll", "Woodcutting"]:
		if not epitaph_text.contains(expected_fragment):
			main_scene.queue_free()
			SaveSystemScript.delete_save(temp_save)
			await tree.process_frame
			return "Run Over epitaph text missing '%s': %s" % [expected_fragment, epitaph_text]
	var prose_err: String = _check_prose(epitaph_text, "Run Over epitaph")
	if not prose_err.is_empty():
		main_scene.queue_free()
		SaveSystemScript.delete_save(temp_save)
		await tree.process_frame
		return prose_err

	var new_run_btn: Button = overlay.get_node_or_null("%NewRunButton") as Button
	var title_btn: Button = overlay.get_node_or_null("%TitleScreenButton") as Button
	if new_run_btn == null or title_btn == null or new_run_btn.disabled or title_btn.disabled:
		main_scene.queue_free()
		SaveSystemScript.delete_save(temp_save)
		await tree.process_frame
		return "Run Over overlay missing enabled NewRunButton or TitleScreenButton"

	if String(main_scene.call("get_new_run_target_scene")) != "res://scenes/CharacterCreation.tscn":
		main_scene.queue_free()
		await tree.process_frame
		return "New Run target scene must be res://scenes/CharacterCreation.tscn"
	if String(main_scene.call("get_title_screen_target_scene")) != "res://scenes/TitleScreen.tscn":
		main_scene.queue_free()
		await tree.process_frame
		return "Title Screen target scene must be res://scenes/TitleScreen.tscn"

	# Gameplay actions must be blocked while Run Over is active
	var blocked_move: Dictionary = main_scene.call("execute_move", Vector2i(1, 0))
	var blocked_wait: Dictionary = main_scene.call("execute_wait")
	var blocked_save: Dictionary = main_scene.call("execute_quick_save")
	if bool(blocked_move.get("ok", true)) or bool(blocked_wait.get("ok", true)) or bool(blocked_save.get("ok", true)):
		main_scene.queue_free()
		await tree.process_frame
		return "Main scene gameplay actions must be blocked while Run Over is active"

	main_scene.queue_free()
	await tree.process_frame

	# Verify save was deleted and TitleScreen Continue is disabled
	if SaveSystemScript.has_save_file(temp_save):
		SaveSystemScript.delete_save(temp_save)
		return "Persisted save file should be deleted after permadeath in Main scene"

	var title_packed: Resource = load("res://scenes/TitleScreen.tscn")
	var title_scene: Node = (title_packed as PackedScene).instantiate()
	tree.root.add_child(title_scene)
	await tree.process_frame
	title_scene.call("set_save_file_path", temp_save)
	await tree.process_frame

	var continue_btn: Button = title_scene.get_node_or_null("%ContinueButton") as Button
	if continue_btn == null or not continue_btn.disabled:
		title_scene.queue_free()
		await tree.process_frame
		return "TitleScreen ContinueButton must be disabled after permadeath deletes the save"

	title_scene.queue_free()
	await tree.process_frame
	return "OK"
