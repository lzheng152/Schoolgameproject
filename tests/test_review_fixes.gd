extends RefCounted

## Regression tests for code review fixes on feat/spec-19-roguelike-builds.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func test_01_spell_kills_increment_enemies_slain(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4101, {
		"character_name": "Lyra",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "standard",
	})

	var ppos: Vector2i = session.get_player_pos()
	var dir: Vector2i = Vector2i(1, 0)
	var found_dir: bool = false
	for cand: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if (
			session.is_in_bounds(ppos + cand * 3)
			and not session.is_tile_blocking_los(ppos + cand)
			and not session.is_tile_blocking_los(ppos + cand * 2)
			and not session.is_tile_blocking_los(ppos + cand * 3)
		):
			dir = cand
			found_dir = true
			break
	if not found_dir:
		return "Could not find clear line from %s" % str(ppos)

	var target1: Vector2i = ppos + dir * 2
	var e1: Dictionary = session.spawn_enemy_for_test("forest_slime", target1)
	if e1.is_empty():
		return "Failed to spawn enemy 1 at %s" % str(target1)
	var e1_uid: String = String(e1.get("uid", ""))

	var killed_bolt: bool = false
	for _i: int in range(25):
		var cur_pos: Vector2i = Vector2i(-1, -1)
		for ent: Dictionary in session.get_entities():
			if String(ent.get("uid", "")) == e1_uid:
				cur_pos = ent.get("pos", Vector2i(-1, -1))
				break
		if cur_pos.x < 0:
			killed_bolt = true
			break
		session.restore_mp(50)
		var res: Dictionary = session.cast_spell("arcane_bolt", cur_pos)
		if bool(res.get("enemy_defeated", false)):
			killed_bolt = true
			break
	if not killed_bolt:
		return "Failed to kill enemy with arcane_bolt"
	if int(session.get_enemies_slain()) != 1:
		return "Expected enemies_slain == 1 after arcane_bolt kill, got %d" % int(session.get_enemies_slain())

	var target2: Vector2i = session.get_player_pos() + dir * 2
	var e2: Dictionary = session.spawn_enemy_for_test("forest_slime", target2)
	if e2.is_empty():
		return "Failed to spawn enemy 2 at %s" % str(target2)
	var e2_uid: String = String(e2.get("uid", ""))

	var killed_ember: bool = false
	for _j: int in range(25):
		var cur_pos2: Vector2i = Vector2i(-1, -1)
		for ent: Dictionary in session.get_entities():
			if String(ent.get("uid", "")) == e2_uid:
				cur_pos2 = ent.get("pos", Vector2i(-1, -1))
				break
		if cur_pos2.x < 0:
			killed_ember = true
			break
		session.restore_mp(50)
		var res2: Dictionary = session.cast_spell("ember_burst", cur_pos2)
		if bool(res2.get("any_killed", false)):
			killed_ember = true
			break
	if not killed_ember:
		return "Failed to kill enemy with ember_burst"
	if int(session.get_enemies_slain()) != 2:
		return "Expected enemies_slain == 2 after ember_burst kill, got %d" % int(session.get_enemies_slain())

	return "OK"


func test_02_meals_and_raw_food_restore_mp(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4102, {
		"character_name": "Lyra",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "standard",
	})

	# Place a cooking station nearby and cook a hearty meal
	session.add_item_to_inventory(session.create_ingredient("meat", 2))
	session.add_item_to_inventory(session.create_ingredient("carrot", 2))
	session.add_item_to_inventory(session.create_ingredient("mushroom", 2))
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(ppos + Vector2i(1, 0), "cooking_station")
	var cook_res: Dictionary = session.cook_meal(["meat", "carrot", "mushroom"])
	if not bool(cook_res.get("ok", false)):
		return "Failed to cook meal: %s" % str(cook_res)

	var meal_uid: String = ""
	var raw_uid: String = ""
	for it: Dictionary in session.get_inventory_items():
		if String(it.get("base_type_id", "")) == "meal" and meal_uid.is_empty():
			meal_uid = String(it.get("uid", ""))
		elif String(it.get("base_type_id", "")) == "ingredient" and raw_uid.is_empty():
			raw_uid = String(it.get("uid", ""))
	if meal_uid.is_empty() or raw_uid.is_empty():
		return "Missing meal_uid or raw_uid in inventory"

	# Drain MP and eat cooked meal -> restores meaningful MP (>= 8)
	session.consume_mp(40)
	var mp_before_meal: int = int(session.get_vitals()["mp"])
	var eat_meal_res: Dictionary = session.eat_item(meal_uid)
	if not bool(eat_meal_res.get("ok", false)):
		return "eat_item(meal) failed: %s" % str(eat_meal_res)
	var mp_after_meal: int = int(session.get_vitals()["mp"])
	var meal_mp_gain: int = int(eat_meal_res.get("mp_restored", 0))
	if meal_mp_gain < 8 or mp_after_meal < mp_before_meal + 8:
		return "Expected cooked meal to restore >= 8 MP (before=%d after=%d reported=%d)" % [
			mp_before_meal, mp_after_meal, meal_mp_gain
		]

	# Drain MP and eat raw ingredient -> restores modest MP (>= 2, less than meal)
	session.consume_mp(40)
	var mp_before_raw: int = int(session.get_vitals()["mp"])
	var eat_raw_res: Dictionary = session.eat_item(raw_uid)
	if not bool(eat_raw_res.get("ok", false)):
		return "eat_item(raw) failed: %s" % str(eat_raw_res)
	var mp_after_raw: int = int(session.get_vitals()["mp"])
	var raw_mp_gain: int = int(eat_raw_res.get("mp_restored", 0))
	if raw_mp_gain < 2 or mp_after_raw < mp_before_raw + 2:
		return "Expected raw food to restore >= 2 MP (before=%d after=%d reported=%d)" % [
			mp_before_raw, mp_after_raw, raw_mp_gain
		]
	if raw_mp_gain >= meal_mp_gain:
		return "Expected cooked meal MP restore (%d) > raw food MP restore (%d)" % [meal_mp_gain, raw_mp_gain]

	return "OK"


func test_03_fairy_weight_cap_stack_and_preview(_tree: SceneTree) -> String:
	# 1. Fairy + Executioner preview must NOT mark heavy Greataxe as equipped
	var preview: Dictionary = GameSessionScript.preview_character_build({
		"character_name": "Pix",
		"race_id": "fairy",
		"class_id": "executioner",
		"run_mode": "standard",
	})
	var gear: Array = preview.get("starting_gear", []) as Array
	var saw_greataxe: bool = false
	for gvar: Variant in gear:
		if gvar is Dictionary:
			var g: Dictionary = gvar as Dictionary
			if String(g.get("display_name", "")).to_lower().contains("greataxe"):
				saw_greataxe = true
				if bool(g.get("equip", false)):
					return "Fairy + Executioner preview should NOT mark heavy Greataxe as equipped: %s" % str(g)
	if not saw_greataxe:
		return "Expected Greataxe in Fairy + Executioner starting_gear preview: %s" % str(gear)

	# 2. Fairy cannot equip a stacked weapon whose total stack weight exceeds 2.5 kg
	var session: Object = GameSessionScript.new()
	session.start_new_game(4103, {
		"character_name": "Pix",
		"race_id": "fairy",
		"class_id": "rogue",
		"run_mode": "standard",
	})
	var heavy_knives: Dictionary = session.create_item("throwing_knife", "iron", "normal", 15)
	var stack_wt: float = float(heavy_knives.get("weight", 0.0)) * float(int(heavy_knives.get("count", 1)))
	if stack_wt <= 2.5:
		return "Test setup error: expected 15 iron throwing knives to weigh > 2.5 kg, got %.2f" % stack_wt
	session.add_item_to_inventory(heavy_knives)
	var check_heavy: Dictionary = session.can_equip_item(heavy_knives)
	if bool(check_heavy.get("ok", true)) or String(check_heavy.get("reason", "")) != "too_heavy_for_fairy":
		return "Expected Fairy can_equip_item on heavy throwing_knife stack (%.2f kg) to fail with too_heavy_for_fairy, got %s" % [stack_wt, str(check_heavy)]

	var light_knives: Dictionary = session.create_item("throwing_knife", "iron", "normal", 2)
	var check_light: Dictionary = session.can_equip_item(light_knives)
	if not bool(check_light.get("ok", false)):
		return "Expected Fairy can_equip_item on light throwing_knife stack to succeed, got %s" % str(check_light)

	return "OK"


func test_04_spell_targeting_candidates_and_phase_step_cycling(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Missing AppState autoload"

	var session: Object = GameSessionScript.new()
	session.start_new_game(4104, {
		"character_name": "Kaine",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	session.learn_spell("arcane_bolt", true)
	session.learn_spell("phase_step", true)

	var ppos: Vector2i = session.get_player_pos()
	var dir: Vector2i = Vector2i(1, 0)
	var found_dir: bool = false
	for cand: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if (
			session.is_in_bounds(ppos + cand * 3)
			and not session.is_tile_blocking_los(ppos + cand)
			and not session.is_tile_blocking_los(ppos + cand * 2)
			and not session.is_tile_blocking_los(ppos + cand * 3)
		):
			dir = cand
			found_dir = true
			break
	if not found_dir:
		return "Could not find clear 3-tile line from %s" % str(ppos)

	var enemy_pos: Vector2i = ppos + dir * 3
	var enemy: Dictionary = session.spawn_enemy_for_test("forest_slime", enemy_pos)
	if enemy.is_empty():
		return "Failed to spawn enemy at %s" % str(enemy_pos)

	app_state.set("active_session", session)
	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	# 1. Enter arcane_bolt targeting with a melee weapon equipped; trigger _sync_all_views via failed cast on empty tile
	if not bool(main_scene.call("enter_spell_targeting", "arcane_bolt")):
		main_scene.queue_free()
		return "enter_spell_targeting('arcane_bolt') failed"
	var empty_tile: Vector2i = ppos + dir
	main_scene.call("confirm_ranged_target", empty_tile)
	var state_after_sync: Dictionary = main_scene.call("get_ranged_targeting_state") as Dictionary
	if int(state_after_sync.get("candidate_count", 0)) < 1:
		main_scene.queue_free()
		return "Expected spell targeting candidates to stay >= 1 after _sync_all_views, got %s" % str(state_after_sync)

	# 2. Enter phase_step targeting and cycle targets: must pick valid empty teleport tiles, never occupied enemy tile
	if not bool(main_scene.call("enter_spell_targeting", "phase_step")):
		main_scene.queue_free()
		return "enter_spell_targeting('phase_step') failed"
	var valid_tp_tiles: Array[Vector2i] = session.get_spell_target_tiles("phase_step")
	if valid_tp_tiles.size() < 2:
		main_scene.queue_free()
		return "Expected at least 2 valid phase_step teleport tiles"
	var first_cycle: Dictionary = main_scene.call("cycle_ranged_target") as Dictionary
	var second_cycle: Dictionary = main_scene.call("cycle_ranged_target") as Dictionary
	var pos1: Vector2i = first_cycle.get("pos", Vector2i(-1, -1))
	var pos2: Vector2i = second_cycle.get("pos", Vector2i(-1, -1))
	if not valid_tp_tiles.has(pos1) or not valid_tp_tiles.has(pos2):
		main_scene.queue_free()
		return "phase_step cycle_ranged_target picked invalid tile(s): %s, %s" % [str(pos1), str(pos2)]
	if pos1 == enemy_pos or pos2 == enemy_pos:
		main_scene.queue_free()
		return "phase_step cycle_ranged_target must NOT select occupied enemy tile %s" % str(enemy_pos)
	if pos1 == pos2:
		main_scene.queue_free()
		return "phase_step cycle_ranged_target did not advance between valid teleport tiles (%s == %s)" % [str(pos1), str(pos2)]

	main_scene.queue_free()
	await tree.process_frame
	return "OK"


func test_05_randomize_preserves_name_and_run_mode(tree: SceneTree) -> String:
	var packed: PackedScene = load("res://scenes/CharacterCreation.tscn") as PackedScene
	var cc_scene: Node = packed.instantiate()
	tree.root.add_child(cc_scene)
	await tree.process_frame

	cc_scene.call("set_character_name", "CustomHero")
	cc_scene.call("select_run_mode", "standard")
	cc_scene.call("select_race", "human")
	cc_scene.call("select_class", "warrior")
	await tree.process_frame

	var before_cfg: Dictionary = cc_scene.call("get_selected_config") as Dictionary
	var race_or_class_changed: bool = false
	for _i: int in range(8):
		cc_scene.call("randomize_build")
		var after_cfg: Dictionary = cc_scene.call("get_selected_config") as Dictionary
		if String(after_cfg.get("character_name", "")) != "CustomHero":
			cc_scene.queue_free()
			return "randomize_build() overwrote player name: expected 'CustomHero', got '%s'" % String(after_cfg.get("character_name", ""))
		if String(after_cfg.get("run_mode", "")) != "standard":
			cc_scene.queue_free()
			return "randomize_build() altered run_mode: expected 'standard', got '%s'" % String(after_cfg.get("run_mode", ""))
		if String(after_cfg.get("race_id", "")) != String(before_cfg.get("race_id", "")) or String(after_cfg.get("class_id", "")) != String(before_cfg.get("class_id", "")):
			race_or_class_changed = true

	if not race_or_class_changed:
		cc_scene.queue_free()
		return "randomize_build() did not randomize Race or Class"

	cc_scene.call("select_run_mode", "permadeath")
	cc_scene.call("randomize_build")
	var perm_cfg: Dictionary = cc_scene.call("get_selected_config") as Dictionary
	if String(perm_cfg.get("run_mode", "")) != "permadeath" or String(perm_cfg.get("character_name", "")) != "CustomHero":
		cc_scene.queue_free()
		return "randomize_build() did not preserve permadeath/name: %s" % str(perm_cfg)

	cc_scene.queue_free()
	await tree.process_frame
	return "OK"


func test_06_character_sheet_spell_slotting_to_hotbar_e2e(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Missing AppState autoload"

	var session: Object = GameSessionScript.new()
	session.start_new_game(4106, {
		"character_name": "Lyra",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "standard",
	})
	app_state.set("active_session", session)

	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	main_scene.call("select_hotbar_slot", 4)
	main_scene.call("toggle_character_sheet")
	await tree.process_frame

	var char_modal: Node = main_scene.get_node_or_null("%CharacterSheetModal")
	if char_modal == null:
		main_scene.queue_free()
		return "Could not find CharacterSheetModal in Main scene"
	if not char_modal.has_method("get_spell_buttons"):
		main_scene.queue_free()
		return "CharacterSheetModal missing get_spell_buttons()"
	var spell_btns: Dictionary = char_modal.call("get_spell_buttons") as Dictionary
	if not spell_btns.has("ember_burst"):
		main_scene.queue_free()
		return "Expected clickable 'ember_burst' button in CharacterSheetModal, got %s" % str(spell_btns.keys())

	var ember_btn: Button = spell_btns["ember_burst"] as Button
	ember_btn.emit_signal("pressed")
	await tree.process_frame

	var hotbar_items: Array = main_scene.call("get_hotbar_slots") as Array
	if hotbar_items.size() <= 4:
		main_scene.queue_free()
		return "Hotbar missing slot 4"
	var slot4: Dictionary = hotbar_items[4] as Dictionary
	if String(slot4.get("kind", "")) != "spell" or String(slot4.get("spell_id", "")) != "ember_burst":
		main_scene.queue_free()
		return "Clicking 'ember_burst' in CharacterSheetModal did not pin it to selected Hotbar slot 4: %s" % str(slot4)

	main_scene.queue_free()
	await tree.process_frame
	return "OK"


func test_07_sim_hotbar_and_click_attack_helpers_and_glossary(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4107, {
		"character_name": "Alden",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})

	# 1. Human Adaptable feat description must not use banned glossary term "hybrid builds"
	var human_def: Dictionary = session.get_registry().get_race("human")
	var feats: Array = human_def.get("feats", []) as Array
	for fvar: Variant in feats:
		if fvar is Dictionary:
			var desc: String = String((fvar as Dictionary).get("description", ""))
			if desc.to_lower().contains("hybrid builds"):
				return "Human race feat description still contains banned term 'hybrid builds': %s" % desc

	# 2. GameSession exposes attack_tile_with_equipped and use_hotbar_item
	if not session.has_method("attack_tile_with_equipped"):
		return "GameSession missing attack_tile_with_equipped()"
	if not session.has_method("use_hotbar_item"):
		return "GameSession missing use_hotbar_item()"

	var ppos: Vector2i = session.get_player_pos()
	var adj: Vector2i = ppos + Vector2i(1, 0)
	var enemy: Dictionary = session.spawn_enemy_for_test("forest_slime", adj)
	if enemy.is_empty():
		return "Failed to spawn adjacent enemy"
	var melee_res: Dictionary = session.attack_tile_with_equipped(adj)
	if not bool(melee_res.get("ok", false)) or String(melee_res.get("action", "")) != "attack":
		return "Expected attack_tile_with_equipped to perform melee attack for Warrior, got %s" % str(melee_res)

	var snack: Dictionary = session.create_ingredient("carrot", 1)
	session.add_item_to_inventory(snack)
	var eat_res: Dictionary = session.use_hotbar_item(String(snack.get("uid", "")))
	if not bool(eat_res.get("ok", false)) or String(eat_res.get("action", "")) != "eat":
		return "Expected use_hotbar_item on carrot to eat it, got %s" % str(eat_res)

	return "OK"






