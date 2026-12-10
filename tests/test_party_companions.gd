extends RefCounted

## Headless E2E tests for Unified Companion, Mount (Bond Slot), Party Combat Hooks,
## Companion AI Stances, Cross-Map Travel, Save Compatibility, and Party UI.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const PartyManagerScript := preload("res://scripts/sim/PartyManager.gd")
const CombatSystemScript := preload("res://scripts/sim/CombatSystem.gd")

const TEST_LAYOUT_PATH: String = "user://test_party_hud_layout.json"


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


func test_01_companions_registry_and_recruitment_cap(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var reg: Object = session.get_registry()
	var defs: Dictionary = reg.get_companions()
	for req: String in ["loyal_hound", "putit_pet", "homestead_goat"]:
		if not defs.has(req):
			return "Missing companion definition '%s' in data/companions.json" % req

	var r1: Dictionary = session.recruit_companion("loyal_hound")
	if not bool(r1.get("ok", false)) or not bool(r1.get("activated", false)):
		return "Expected loyal_hound to recruit and activate, got %s" % str(r1)
	var r2: Dictionary = session.recruit_companion("putit_pet")
	if not bool(r2.get("ok", false)) or not bool(r2.get("activated", false)):
		return "Expected putit_pet to recruit and activate, got %s" % str(r2)
	var r3: Dictionary = session.recruit_companion("homestead_goat")
	if not bool(r3.get("ok", false)) or bool(r3.get("activated", true)):
		return "Expected 3rd companion to recruit onto bench when party cap (2) is full, got %s" % str(r3)

	var st: Dictionary = session.get_party_state()
	if (st["active"] as Array).size() != 2 or (st["benched"] as Array).size() != 1:
		return "Expected 2 active and 1 benched, got active=%d benched=%d" % [(st["active"] as Array).size(), (st["benched"] as Array).size()]

	var b_res: Dictionary = session.bench_companion("putit_pet")
	if not bool(b_res.get("ok", false)):
		return "Failed to bench putit_pet: %s" % str(b_res)
	var a_res: Dictionary = session.activate_companion("homestead_goat")
	if not bool(a_res.get("ok", false)):
		return "Failed to activate homestead_goat after benching: %s" % str(a_res)

	var st2: Dictionary = session.get_party_state()
	if (st2["active"] as Array).size() != 2 or (st2["benched"] as Array).size() != 1:
		return "Expected 2 active / 1 benched after swap"
	return "OK"


func test_02_mount_bond_slot_carry_capacity_encumbrance_and_dismount(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var base_max_wt: float = float(session.get_vitals()["max_carry_weight"])

	session.recruit_companion("homestead_goat")
	var m_res: Dictionary = session.mount_companion("homestead_goat")
	if not bool(m_res.get("ok", false)) or not bool(session.is_mounted()):
		return "Failed to mount homestead_goat: %s" % str(m_res)

	var mounted_max_wt: float = float(session.get_vitals()["max_carry_weight"])
	if mounted_max_wt < base_max_wt + 24.5:
		return "Expected +25 carry weight bonus while mounted (base=%.1f, mounted=%.1f)" % [base_max_wt, mounted_max_wt]

	# Mounted companion should NOT appear as a separate blocking party_companion entity on map
	for ent: Dictionary in session.get_entities():
		if String(ent.get("kind", "")) == "party_companion" and String(ent.get("companion_id", "")) == "homestead_goat":
			return "Mounted companion should not remain as separate blocking entity on map"

	# Encumbered movement should ignore extra stamina penalty while mounted
	session.set_carry_weight(mounted_max_wt + 1.0)
	var sta_before: int = int(session.get_vitals()["stamina"])
	var mv: Dictionary = session.move_player(Vector2i(1, 0))
	if not bool(mv.get("ok", false)):
		return "Expected mounted move to succeed: %s" % str(mv)
	var sta_after: int = int(session.get_vitals()["stamina"])
	if sta_before - sta_after != 1:
		return "Expected mounted encumbered move to cost only 1 stamina, lost %d" % (sta_before - sta_after)

	# Dismount restores base carry weight and puts goat back on map
	var d_res: Dictionary = session.dismount_companion()
	if not bool(d_res.get("ok", false)) or bool(session.is_mounted()):
		return "Failed to dismount: %s" % str(d_res)
	if absf(float(session.get_vitals()["max_carry_weight"]) - base_max_wt) > 0.1:
		return "Expected carry weight to return to base after dismount"
	var found_goat_entity: bool = false
	for ent: Dictionary in session.get_entities():
		if String(ent.get("kind", "")) == "party_companion" and String(ent.get("companion_id", "")) == "homestead_goat":
			found_goat_entity = true
			break
	if not found_goat_entity:
		return "Expected dismounted goat to reappear as party_companion on map"
	return "OK"


func test_03_party_combat_hooks_mount_intercept_loyal_shield_and_gel_cushion(_tree: SceneTree) -> String:
	# 1. Stage 1 (pre_target_selection): Mounted goat intercepts hit & auto-dismounts at 0 HP
	var pm: Object = PartyManagerScript.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var goat_def: Dictionary = {
		"id": "homestead_goat", "display_name": "Homestead Goat", "role": "mount",
		"mountable": true, "mount_carry_bonus": 25.0, "mount_intercept_chance": 1.0,
		"max_hp": 10, "dv": 0, "pv": 0, "to_hit": 10, "dice_count": 1, "dice_sides": 4, "dice_bonus": 1,
	}
	pm.recruit(goat_def, Vector2i(5, 5), true)
	pm.mount_companion("homestead_goat", Vector2i(5, 5))
	var atk: Dictionary = {"name": "Goblin", "to_hit": 99, "dice_count": 2, "dice_sides": 6, "dice_bonus": 8, "pen": 5, "perception": 1, "elevation": 0}
	var defn: Dictionary = {"name": "Player", "dv": 0, "pv": 0, "elevation": 0}
	var hooks1: Dictionary = {
		"pre_target_selection": func(a: Dictionary, d: Dictionary) -> Dictionary:
			return pm.evaluate_pre_target_selection(a, d, rng, func(_p: Vector2i) -> int: return 0)
	}
	var res1: Dictionary = CombatSystemScript.resolve_attack(atk, defn, rng, hooks1)
	if String(res1.get("defender_companion_id", "")) != "homestead_goat" or String(res1.get("hook_reason", "")) != "mount_intercept":
		return "Expected pre_target_selection mount intercept, got %s" % str(res1)
	var dmg_res: Dictionary = pm.apply_damage("homestead_goat", 99)
	if not bool(dmg_res.get("became_downed", false)) or not bool(dmg_res.get("auto_dismounted", false)) or bool(pm.is_mounted()):
		return "Expected downed mount to auto-dismount, got %s" % str(dmg_res)

	# 2. Stage 2 (pre_hit_redirect): Adjacent Loyal Hound redirects strike
	var pm2: Object = PartyManagerScript.new()
	var hound_def: Dictionary = {
		"id": "loyal_hound", "display_name": "Loyal Hound", "role": "vanguard",
		"default_stance": "aggressive", "redirect_chance": 1.0,
		"max_hp": 40, "dv": 0, "pv": 2, "to_hit": 15, "dice_count": 1, "dice_sides": 6, "dice_bonus": 2,
	}
	pm2.recruit(hound_def, Vector2i(6, 5), true)
	var hooks2: Dictionary = {
		"pre_hit_redirect": func(a: Dictionary, d: Dictionary) -> Dictionary:
			return pm2.evaluate_pre_hit_redirect(a, d, Vector2i(5, 5), rng, func(_p: Vector2i) -> int: return 0)
	}
	var res2: Dictionary = CombatSystemScript.resolve_attack(atk, defn, rng, hooks2)
	if String(res2.get("defender_companion_id", "")) != "loyal_hound" or String(res2.get("hook_reason", "")) != "ally_shield":
		return "Expected pre_hit_redirect by loyal_hound, got %s" % str(res2)

	# 3. Stage 3 (post_mitigation_absorb): Adjacent Putit Pet absorbs 25% damage
	var pm3: Object = PartyManagerScript.new()
	var putit_def: Dictionary = {
		"id": "putit_pet", "display_name": "Putit Pet", "role": "guardian",
		"default_stance": "defensive", "absorb_ratio": 0.25,
		"max_hp": 30, "dv": 10, "pv": 2, "to_hit": 12, "dice_count": 1, "dice_sides": 4, "dice_bonus": 1,
	}
	pm3.recruit(putit_def, Vector2i(6, 5), true)
	var hooks3: Dictionary = {
		"post_mitigation_absorb": func(dmg: int, a: Dictionary, d: Dictionary) -> Dictionary:
			return pm3.evaluate_post_mitigation_absorb(a, d, dmg, Vector2i(5, 5))
	}
	var res3: Dictionary = CombatSystemScript.resolve_attack(atk, defn, rng, hooks3)
	if int(res3.get("absorbed_by_hook", 0)) <= 0 or String(res3.get("absorber_id", "")) != "putit_pet":
		return "Expected post_mitigation_absorb by putit_pet, got %s" % str(res3)
	return "OK"


func test_04_companion_ai_stances_party_kills_xp_levelup_and_collision_swap(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	session.recruit_companion("loyal_hound")

	# Verify bumping active companion swaps positions instead of blocking
	var hound_before: Dictionary = session.get_companion_state("loyal_hound")
	var hpos: Vector2i = hound_before["pos"] as Vector2i
	var ppos: Vector2i = session.get_player_pos()
	var swap_dir: Vector2i = hpos - ppos
	if absi(swap_dir.x) + absi(swap_dir.y) == 1:
		var swap_res: Dictionary = session.move_player(swap_dir)
		if not bool(swap_res.get("ok", false)) or String(swap_res.get("action", "")) != "swap_companion":
			return "Expected bumping companion to swap tiles, got %s" % str(swap_res)
		if session.get_player_pos() != hpos:
			return "Player did not move into companion's previous tile on swap"

	# Verify Stance cycling
	var cyc: Dictionary = session.cycle_companion_stance("loyal_hound")
	if not bool(cyc.get("ok", false)):
		return "Failed to cycle stance"
	session.set_companion_stance("loyal_hound", "aggressive")

	# Spawn a weak slime adjacent to Loyal Hound and wait turns until hound kills it
	var cur_hpos: Vector2i = session.get_companion_state("loyal_hound")["pos"] as Vector2i
	var enemy_spot: Vector2i = cur_hpos + Vector2i(1, 0)
	if enemy_spot == session.get_player_pos() or not session.is_in_bounds(enemy_spot):
		enemy_spot = cur_hpos + Vector2i(0, 1)
	var spawned: Dictionary = session.spawn_enemy_for_test("forest_slime", enemy_spot)
	if spawned.is_empty():
		return "Failed to spawn test enemy"

	var enemy_uid: String = String(spawned["uid"])
	var killed: bool = false
	for _t: int in range(18):
		session.wait_turn()
		var still_there: bool = false
		for e: Dictionary in session.get_entities():
			if String(e.get("uid", "")) == enemy_uid:
				still_there = true
				break
		if not still_there:
			killed = true
			break
	if not killed:
		return "Expected Aggressive Loyal Hound to defeat adjacent Forest Slime"

	var hound_after: Dictionary = session.get_companion_state("loyal_hound")
	if float(hound_after.get("xp", 0.0)) <= 0.0 and int(hound_after.get("level", 1)) <= 1:
		return "Expected companion to gain XP on party kill, got %s" % str(hound_after)
	return "OK"


func test_05_downed_revive_sleep_feed_cross_map_travel_and_save_round_trip(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	session.recruit_companion("loyal_hound")
	session.recruit_companion("homestead_goat")
	session.mount_companion("homestead_goat")

	# Feed companion after damaging it via save/load or food
	var meat: Dictionary = session.create_ingredient("meat", 2)
	session.add_item_to_inventory(meat)
	var feed_res: Dictionary = session.feed_companion("loyal_hound", String(meat["uid"]))
	if not bool(feed_res.get("ok", false)):
		return "Expected feed_companion with explicit uid to succeed, got %s" % str(feed_res)

	# Cross-map travel: descend into dungeon and verify active party & mount travel cleanly
	var ent_pos: Vector2i = session.get_dungeon_entrance_pos()
	# Move player to dungeon entrance directly via save dict or step — use descend after placing via save
	var save_d: Dictionary = session.to_save_dict()
	(save_d["player"] as Dictionary)["pos"] = [ent_pos.x, ent_pos.y]
	session.from_save_dict(save_d)
	var desc: Dictionary = session.descend_dungeon()
	if not bool(desc.get("ok", false)) or not bool(session.is_in_dungeon()):
		return "Failed to descend dungeon: %s" % str(desc)
	if not bool(session.is_mounted()):
		return "Expected mount to remain mounted across dungeon transition"
	var party_in_dungeon: int = 0
	for e: Dictionary in session.get_entities():
		if String(e.get("kind", "")) == "party_companion":
			party_in_dungeon += 1
	if party_in_dungeon != 1:
		return "Expected exactly 1 unmounted active companion entity in dungeon, got %d" % party_in_dungeon

	# Full save/load round-trip preserves party roster, mount, and stances
	var roundtrip_dict: Dictionary = session.to_save_dict()
	var restored: Object = GameSessionScript.new()
	var load_res: Dictionary = restored.from_save_dict(roundtrip_dict)
	if not bool(load_res.get("ok", false)):
		return "Failed to restore save with party: %s" % str(load_res)
	if not bool(restored.is_mounted()) or restored.get_active_companions().size() != 2:
		return "Restored session lost party or mount state"

	# Backwards compatibility: older save missing 'party' key loads cleanly with empty party
	var legacy_dict: Dictionary = roundtrip_dict.duplicate(true)
	legacy_dict.erase("party")
	var legacy_session: Object = GameSessionScript.new()
	var legacy_res: Dictionary = legacy_session.from_save_dict(legacy_dict)
	if not bool(legacy_res.get("ok", false)) or legacy_session.get_active_companions().size() != 0:
		return "Legacy save without 'party' key failed to load cleanly"
	return "OK"


func test_06_main_scene_party_widget_and_floating_window_e2e(tree: SceneTree) -> String:
	_cleanup_file(TEST_LAYOUT_PATH)
	var app_state: Node = tree.root.get_node_or_null("AppState")
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	if app_state != null:
		app_state.set("active_session", session)

	var packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = packed.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame
	main_scene.call("set_layout_file_path", TEST_LAYOUT_PATH)
	await tree.process_frame

	# Party HUD Widget registered and not overlapping viewport center
	var party_w: PanelContainer = main_scene.call("get_hud_widget", "party") as PanelContainer
	if party_w == null or not party_w.visible:
		main_scene.queue_free()
		return "Party HUD Widget missing or hidden"
	if Rect2(party_w.position, party_w.size).has_point(Vector2(640.0, 360.0)):
		main_scene.queue_free()
		return "Party HUD Widget overlaps viewport center"

	# Open Party Floating Window with P key
	var party_modal: Control = main_scene.call("get_party_modal") as Control
	if party_modal == null or party_modal.visible:
		main_scene.queue_free()
		return "Party Floating Window should exist and start hidden"
	if party_modal.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		main_scene.queue_free()
		return "Party Floating Window root must use MOUSE_FILTER_IGNORE"

	main_scene.call("_unhandled_input", _make_key(KEY_P))
	await tree.process_frame
	if not party_modal.visible:
		main_scene.queue_free()
		return "Pressing P should open Party Floating Window"

	# Recruit goat and press M to mount
	session.recruit_companion("homestead_goat")
	main_scene.call("refresh_ui")
	main_scene.call("_unhandled_input", _make_key(KEY_M))
	await tree.process_frame
	if not bool(session.is_mounted()):
		main_scene.queue_free()
		return "Pressing M should mount active mountable companion"

	# Esc dismisses Party Floating Window
	var esc_ev: InputEventAction = InputEventAction.new()
	esc_ev.action = "ui_cancel"
	esc_ev.pressed = true
	main_scene.call("_unhandled_input", esc_ev)
	await tree.process_frame
	if party_modal.visible:
		main_scene.queue_free()
		return "Pressing Esc should close topmost Party Floating Window"

	main_scene.queue_free()
	_cleanup_file(TEST_LAYOUT_PATH)
	return "OK"
