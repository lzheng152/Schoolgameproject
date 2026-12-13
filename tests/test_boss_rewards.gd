extends RefCounted

## Headless tests for Ticket #31:
## Boss Clear Rewards: Class Sets, Boss Reward Chest, Return Portal & Repeatable Resets.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const MainSceneRes := preload("res://scenes/Main.tscn")


func _descend_to_depth3(session: Object) -> void:
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()


func _defeat_boss(session: Object) -> void:
	var boss: Dictionary = session.get_active_boss()
	if boss.is_empty():
		return
	var guard: int = 0
	while not session.get_active_boss().is_empty() and guard < 40:
		guard += 1
		var cur_boss: Dictionary = session.get_active_boss()
		var cur_bpos: Vector2i = cur_boss["pos"] as Vector2i
		var cur_adj: Vector2i = cur_bpos + Vector2i(0, 1)
		if not session.is_in_bounds(cur_adj) or String(session.get_tile(cur_adj).get("tile_id", "")) == "cavern_wall":
			cur_adj = cur_bpos + Vector2i(-1, 0)
		session.set_player_pos_for_test(cur_adj)
		session.set_enemy_hp_for_test(String(cur_boss["uid"]), 1)
		session.attack_enemy(String(cur_boss["uid"]))


func test_01_boss_defeat_unlocks_chest_and_portal(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(3101, {"class_id": "warrior"})
	_descend_to_depth3(session)

	var chest_pos: Vector2i = session.get_dungeon_boss_reward_chest_pos()
	var portal_pos: Vector2i = session.get_dungeon_return_portal_pos()
	if chest_pos.x < 0 or portal_pos.x < 0:
		return "Depth 3 missing reserved boss_reward_chest_pos or return_portal_pos"

	# Before boss defeat, tiles should NOT yet be boss_reward_chest / return_portal
	var pre_chest_tile: Dictionary = session.get_tile(chest_pos)
	var pre_portal_tile: Dictionary = session.get_tile(portal_pos)
	if String(pre_chest_tile.get("tile_id", "")) == "boss_reward_chest":
		return "Boss Reward Chest should not be unlocked before Boss defeat"
	if String(pre_portal_tile.get("tile_id", "")) == "return_portal":
		return "Return Portal should not be active before Boss defeat"

	# Equip a strong weapon so defeating the boss is fast
	var strong_blade: Dictionary = session.create_item("greataxe", "mithril", "masterwork", 1)
	session.add_item_to_inventory(strong_blade)
	session.equip_item(String(strong_blade["uid"]))
	_defeat_boss(session)

	if not session.is_boss_defeated_on_active_floor():
		return "Expected boss_defeated on active floor after Boss defeat"
	var prog: Dictionary = session.get_dungeon_progress("underground_cavern")
	if not bool(prog.get("boss_defeated", false)):
		return "Expected boss_defeated=true in per-dungeon progress"

	var post_chest_tile: Dictionary = session.get_tile(chest_pos)
	var post_portal_tile: Dictionary = session.get_tile(portal_pos)
	if String(post_chest_tile.get("tile_id", "")) != "boss_reward_chest":
		return "Expected boss_reward_chest tile at %s after Boss defeat, got '%s'" % [str(chest_pos), String(post_chest_tile.get("tile_id", ""))]
	if String(post_portal_tile.get("tile_id", "")) != "return_portal":
		return "Expected return_portal tile at %s after Boss defeat, got '%s'" % [str(portal_pos), String(post_portal_tile.get("tile_id", ""))]

	# Celebratory formula-free log message
	var logs: Array = session.get_action_log()
	var found_celebration: bool = false
	for entry_var: Variant in logs:
		var msg: String = String((entry_var as Dictionary).get("text", ""))
		if msg.contains("Boss Reward Chest") and msg.contains("Return Portal"):
			found_celebration = true
			if msg.contains("%") or msg.contains("d6") or msg.contains("d8"):
				return "Action Log message should be formula-free, got: %s" % msg
	if not found_celebration:
		return "Expected celebratory Action Log mentioning Boss Reward Chest and Return Portal"

	return "OK"


func test_02_weighted_class_set_rolls_60_10(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(3102, {"class_id": "mage"})

	# Deterministic seeded check
	var rng_a: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_a.seed = 99991
	var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_b.seed = 99991
	if session.roll_class_set_id("mage", rng_a) != session.roll_class_set_id("mage", rng_b):
		return "roll_class_set_id should be deterministic for identical RNG seeds"

	# Statistical check over 2000 rolls for 'mage' (expect ~60% mage, ~10% each other class)
	var stat_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	stat_rng.seed = 202631
	var counts: Dictionary = {
		"warrior": 0,
		"rogue": 0,
		"ranger": 0,
		"mage": 0,
		"executioner": 0,
	}
	var total: int = 2000
	for _i: int in range(total):
		var rolled: String = session.roll_class_set_id("mage", stat_rng)
		if not counts.has(rolled):
			return "Unexpected rolled class id '%s'" % rolled
		counts[rolled] = int(counts[rolled]) + 1

	var mage_ratio: float = float(counts["mage"]) / float(total)
	if mage_ratio < 0.54 or mage_ratio > 0.66:
		return "Expected ~60%% weight for player class 'mage', got %.3f (%s)" % [mage_ratio, str(counts)]
	for other_id: String in ["warrior", "rogue", "ranger", "executioner"]:
		var other_ratio: float = float(counts[other_id]) / float(total)
		if other_ratio < 0.06 or other_ratio > 0.14:
			return "Expected ~10%% weight for off-class '%s', got %.3f (%s)" % [other_id, other_ratio, str(counts)]

	return "OK"


func test_03_boss_reward_chest_delivery_and_signal(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(3103, {"class_id": "ranger"})
	_descend_to_depth3(session)

	var strong_blade: Dictionary = session.create_item("greataxe", "mithril", "masterwork", 1)
	session.add_item_to_inventory(strong_blade)
	session.equip_item(String(strong_blade["uid"]))
	_defeat_boss(session)

	# Overload player's pack to verify items are still delivered cleanly without loss
	for _i: int in range(25):
		session.add_item_to_inventory(session.create_item("ore", "iron", "normal", 5))

	var captured: Array[Dictionary] = []
	session.connect("dungeon_cleared", func(summary: Dictionary) -> void:
		captured.append(summary)
	)

	var chest_pos: Vector2i = session.get_dungeon_boss_reward_chest_pos()
	var adj: Vector2i = chest_pos + Vector2i(0, -1)
	if not session.is_in_bounds(adj) or String(session.get_tile(adj).get("tile_id", "")) == "cavern_wall":
		adj = chest_pos + Vector2i(-1, 0)
	session.set_player_pos_for_test(adj)

	var res: Dictionary = session.interact()
	if not bool(res.get("ok", false)) or String(res.get("action", "")) != "open_boss_reward_chest":
		return "Expected interact() adjacent to Boss Reward Chest to open it, got: %s" % str(res)

	if String(session.get_tile(chest_pos).get("tile_id", "")) != "boss_reward_chest_open":
		return "Expected chest tile to switch to boss_reward_chest_open"

	if captured.size() != 1:
		return "Expected dungeon_cleared signal emitted once, got %d" % captured.size()

	var summary: Dictionary = captured[0]
	if String(summary.get("dungeon_name", "")) != "Underground Cavern":
		return "Expected dungeon_name 'Underground Cavern', got '%s'" % String(summary.get("dungeon_name", ""))
	if int(summary.get("clear_count", 0)) != 1:
		return "Expected clear_count=1 in summary, got %d" % int(summary.get("clear_count", 0))
	var awarded: Array = summary.get("items", []) as Array
	if awarded.size() < 3:
		return "Expected at least 3 Class Set items awarded, got %d" % awarded.size()

	# Verify every awarded item exists in player's inventory
	var inv_items: Array = session.get_inventory_items()
	for it_var: Variant in awarded:
		var it: Dictionary = it_var as Dictionary
		var uid: String = String(it.get("uid", ""))
		var found: bool = false
		for inv_var: Variant in inv_items:
			if String((inv_var as Dictionary).get("uid", "")) == uid:
				found = true
				break
		if not found:
			return "Awarded item '%s' missing from player inventory (possible drop on heavy pack)" % String(it.get("display_name", uid))

	var prog: Dictionary = session.get_dungeon_progress("underground_cavern")
	if not bool(prog.get("reward_claimed", false)) or int(prog.get("clear_count", 0)) != 1 or not bool(prog.get("pending_reset", false)):
		return "Unexpected dungeon progress after chest open: %s" % str(prog)

	# Opening a second time must fail cleanly
	var second: Dictionary = session.open_boss_reward_chest(chest_pos)
	if bool(second.get("ok", false)):
		return "Opening Boss Reward Chest twice should fail"

	return "OK"


func test_04_all_five_class_sets_build_expected_items(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(3104, {"class_id": "warrior"})
	var expected_names: Dictionary = {
		"warrior": "Bulwark Set",
		"rogue": "Shadowstep Set",
		"ranger": "Wildhunt Set",
		"mage": "Weaveweaver Set",
		"executioner": "Soulreaver Set",
	}
	var reg: Object = DataRegistryScript.new()
	reg.load_all()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	for cid: String in expected_names.keys():
		var cset: Dictionary = reg.get_class_set(cid)
		if String(cset.get("display_name", "")) != String(expected_names[cid]):
			return "Expected set name '%s' for '%s', got '%s'" % [String(expected_names[cid]), cid, String(cset.get("display_name", ""))]
		var built: Array[Dictionary] = session.build_class_set_items_for_class(cid, rng)
		if cid in ["warrior", "executioner"] and built.size() != 3:
			return "Expected 3 items for %s set, got %d" % [cid, built.size()]
		if cid in ["rogue", "ranger", "mage"] and built.size() != 4:
			return "Expected 4 items for %s set, got %d" % [cid, built.size()]
		# Verify weapon is Masterwork Mithril
		var weapon: Dictionary = built[0]
		if String(weapon.get("material_id", "")) != "mithril" or String(weapon.get("quality_id", "")) != "masterwork":
			return "Expected Masterwork Mithril weapon for %s, got %s %s" % [cid, String(weapon.get("quality_id", "")), String(weapon.get("material_id", ""))]
		if cid == "rogue":
			var knives: Dictionary = built[3]
			if String(knives.get("base_type_id", "")) != "throwing_knife" or int(knives.get("count", 0)) != 12:
				return "Rogue set should include 12 Mithril Throwing Knives, got %s" % str(knives)
		elif cid == "ranger":
			var arrows: Dictionary = built[3]
			if String(arrows.get("base_type_id", "")) != "arrows" or int(arrows.get("count", 0)) != 30:
				return "Ranger set should include 30 Mithril Arrows, got %s" % str(arrows)
		elif cid == "mage":
			var book: Dictionary = built[3]
			if String(book.get("category", "")) != "spellbook":
				return "Mage set should include a Spellbook, got %s" % str(book)
	return "OK"


func test_05_return_portal_extracts_entire_party(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(3105, {"class_id": "warrior"})

	# Recruit companions (mounted goat + hosted symbiote putit, plus verify unbonded companion)
	session.add_gold(500)
	var r1: Dictionary = session.recruit_companion("homestead_goat")
	var r2: Dictionary = session.recruit_companion("putit_pet")
	if not bool(r1.get("ok", false)) or not bool(r2.get("ok", false)):
		return "Failed to recruit companions: %s / %s" % [str(r1), str(r2)]
	session.mount_companion("homestead_goat")
	session.host_companion("putit_pet")

	_descend_to_depth3(session)
	var strong_blade: Dictionary = session.create_item("greataxe", "mithril", "masterwork", 1)
	session.add_item_to_inventory(strong_blade)
	session.equip_item(String(strong_blade["uid"]))
	_defeat_boss(session)

	var portal_pos: Vector2i = session.get_dungeon_return_portal_pos()
	session.set_player_pos_for_test(portal_pos)
	var res: Dictionary = session.interact()
	if not bool(res.get("ok", false)) or String(res.get("action", "")) != "use_return_portal":
		return "Expected interact() on Return Portal to extract player, got %s" % str(res)

	if session.is_in_dungeon() or session.get_active_map_id() != "overworld":
		return "Expected player back on overworld after Return Portal"
	var ent_pos: Vector2i = session.get_dungeon_entrance_pos()
	if session.get_player_pos() != ent_pos:
		return "Expected player at dungeon entrance %s, got %s" % [str(ent_pos), str(session.get_player_pos())]

	# Verify mounted goat & hosted symbiote arrived on Overworld synced to player
	var party_state: Dictionary = session.get_party_state()
	var party_list: Array = party_state.get("active", []) as Array
	if party_list.size() != 2:
		return "Expected 2 active companions in party state, got %d" % party_list.size()
	if not bool(party_state.get("is_mounted", false)) or not bool(party_state.get("is_hosted", false)):
		return "Expected mount and host bonds preserved through Return Portal"
	for comp_var: Variant in party_list:
		var comp: Dictionary = comp_var as Dictionary
		var cpos: Vector2i = comp.get("pos", Vector2i(-99, -99)) as Vector2i
		if cpos != ent_pos:
			return "Bonded party member '%s' did not extract to entrance (pos=%s vs entrance=%s)" % [String(comp.get("id", "")), str(cpos), str(ent_pos)]

	# Also verify an unbonded companion extracts cleanly via Return Portal
	session.dismount_companion()
	session.set_player_pos_for_test(ent_pos)
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_return_portal_pos())
	var res2: Dictionary = session.use_return_portal()
	if not bool(res2.get("ok", false)):
		return "Expected second Return Portal extraction with unbonded companion to succeed, got %s" % str(res2)
	var party_after: Array = session.get_party_state().get("active", []) as Array
	for comp_var: Variant in party_after:
		var comp: Dictionary = comp_var as Dictionary
		var cpos: Vector2i = comp.get("pos", Vector2i(-99, -99)) as Vector2i
		var dist: int = absi(cpos.x - ent_pos.x) + absi(cpos.y - ent_pos.y)
		if dist > 4:
			return "Unbonded companion '%s' did not extract near entrance (pos=%s vs entrance=%s)" % [String(comp.get("id", "")), str(cpos), str(ent_pos)]

	return "OK"


func test_06_on_clear_reset_and_save_load_roundtrip(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(3106, {"class_id": "warrior"})
	_descend_to_depth3(session)

	# Snapshot Depth 1 map seed/stairs before clear
	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	session.ascend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	session.ascend_dungeon()
	var d1_chest_before: Vector2i = session.get_dungeon_chest_pos()
	var d1_tiles_before: Array = []
	for y: int in range(session.get_map_size().y):
		for x: int in range(session.get_map_size().x):
			d1_tiles_before.append(String(session.get_tile(Vector2i(x, y)).get("tile_id", "")))

	# Descend back to Depth 3, defeat Boss, open Boss Reward Chest, take Return Portal
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	session.set_player_pos_for_test(session.get_dungeon_stairs_down_pos())
	session.descend_dungeon()
	var strong_blade: Dictionary = session.create_item("greataxe", "mithril", "masterwork", 1)
	session.add_item_to_inventory(strong_blade)
	session.equip_item(String(strong_blade["uid"]))
	_defeat_boss(session)

	var chest_pos: Vector2i = session.get_dungeon_boss_reward_chest_pos()
	var adj: Vector2i = chest_pos + Vector2i(0, -1)
	if not session.is_in_bounds(adj) or String(session.get_tile(adj).get("tile_id", "")) == "cavern_wall":
		adj = chest_pos + Vector2i(-1, 0)
	session.set_player_pos_for_test(adj)
	session.open_boss_reward_chest(chest_pos)

	session.set_player_pos_for_test(session.get_dungeon_return_portal_pos())
	session.use_return_portal()

	# Save & reload while pending_reset == true
	var saved: Dictionary = session.to_save_dict()
	var reloaded: Object = GameSessionScript.new()
	var load_res: Dictionary = reloaded.from_save_dict(saved)
	if not bool(load_res.get("ok", false)):
		return "Failed to reload save dict: %s" % str(load_res)

	var prog_loaded: Dictionary = reloaded.get_dungeon_progress("underground_cavern")
	if int(prog_loaded.get("clear_count", 0)) != 1 or not bool(prog_loaded.get("boss_defeated", false)) or not bool(prog_loaded.get("reward_claimed", false)) or not bool(prog_loaded.get("pending_reset", false)):
		return "Dungeon progress did not persist across save/load: %s" % str(prog_loaded)

	# Re-enter dungeon from Overworld -> should purge cached floors, clear flags, and generate fresh seed!
	var desc_res: Dictionary = reloaded.descend_dungeon()
	if not bool(desc_res.get("ok", false)):
		return "Failed to re-enter dungeon after clear: %s" % str(desc_res)

	var prog_after: Dictionary = reloaded.get_dungeon_progress("underground_cavern")
	if int(prog_after.get("clear_count", 0)) != 1:
		return "clear_count should remain 1 after reset, got %d" % int(prog_after.get("clear_count", 0))
	if bool(prog_after.get("boss_defeated", true)) or bool(prog_after.get("reward_claimed", true)) or bool(prog_after.get("pending_reset", true)):
		return "Expected boss_defeated/reward_claimed/pending_reset cleared on fresh entry: %s" % str(prog_after)

	# Fresh Depth 1 should have a different layout from the first run
	var d1_chest_after: Vector2i = reloaded.get_dungeon_chest_pos()
	var diff_tiles: int = 0
	var idx: int = 0
	for y: int in range(reloaded.get_map_size().y):
		for x: int in range(reloaded.get_map_size().x):
			if idx < d1_tiles_before.size() and String(reloaded.get_tile(Vector2i(x, y)).get("tile_id", "")) != String(d1_tiles_before[idx]):
				diff_tiles += 1
			idx += 1
	if diff_tiles == 0 and d1_chest_after == d1_chest_before:
		return "Expected fresh-seed Depth 1 layout after on_clear reset, but map was identical"

	# Verify cached Depth 3 was purged (descending to Depth 3 spawns a living Boss again)
	reloaded.set_player_pos_for_test(reloaded.get_dungeon_stairs_down_pos())
	reloaded.descend_dungeon()
	reloaded.set_player_pos_for_test(reloaded.get_dungeon_stairs_down_pos())
	reloaded.descend_dungeon()
	if reloaded.get_active_boss().is_empty():
		return "Expected fresh Depth 3 Boss after on_clear reset"

	return "OK"


func test_07_ui_dungeon_clear_window_character_sheet_and_minimap(tree: SceneTree) -> String:
	var main_scene: Node = MainSceneRes.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var session: Object = main_scene.call("get_session")
	session.start_new_game(3107, {"class_id": "warrior"})
	_descend_to_depth3(session)

	var strong_blade: Dictionary = session.create_item("greataxe", "mithril", "masterwork", 1)
	session.add_item_to_inventory(strong_blade)
	session.equip_item(String(strong_blade["uid"]))
	_defeat_boss(session)

	var chest_pos: Vector2i = session.get_dungeon_boss_reward_chest_pos()
	var portal_pos: Vector2i = session.get_dungeon_return_portal_pos()
	var adj: Vector2i = chest_pos + Vector2i(0, -1)
	if not session.is_in_bounds(adj) or String(session.get_tile(adj).get("tile_id", "")) == "cavern_wall":
		adj = chest_pos + Vector2i(-1, 0)
	session.set_player_pos_for_test(adj)
	main_scene.call("_sync_all_views")

	# 1. Minimap should render distinct markers for unlocked Boss Reward Chest & Return Portal
	var minimap: Control = main_scene.call("get_minimap_widget") as Control
	if minimap == null:
		main_scene.queue_free()
		return "Missing MinimapWidget on Main"
	var snap: Dictionary = minimap.call("get_snapshot") as Dictionary
	var has_boss_chest_marker: bool = false
	var has_portal_marker: bool = false
	for m_var: Variant in (snap.get("markers", []) as Array):
		var m: Dictionary = m_var as Dictionary
		if String(m.get("kind", "")) == "boss_reward_chest" and (m.get("pos", Vector2i(-1, -1)) as Vector2i) == chest_pos:
			has_boss_chest_marker = true
		elif String(m.get("kind", "")) == "return_portal" and (m.get("pos", Vector2i(-1, -1)) as Vector2i) == portal_pos:
			has_portal_marker = true
	if not has_boss_chest_marker:
		main_scene.queue_free()
		return "Minimap missing 'boss_reward_chest' marker after Boss defeat; markers=%s" % str(snap.get("markers", []))
	if not has_portal_marker:
		main_scene.queue_free()
		return "Minimap missing 'return_portal' marker after Boss defeat; markers=%s" % str(snap.get("markers", []))

	# 2. Open Boss Reward Chest -> Dungeon Clear Floating Window appears without ending the run
	var open_res: Dictionary = session.open_boss_reward_chest(chest_pos)
	main_scene.call("_sync_all_views")
	if not bool(open_res.get("ok", false)):
		main_scene.queue_free()
		return "Failed to open Boss Reward Chest: %s" % str(open_res)
	if bool(session.is_run_over()):
		main_scene.queue_free()
		return "Opening Boss Reward Chest must NOT end the run"

	var clear_window: Control = main_scene.call("get_dungeon_clear_window") as Control
	if clear_window == null:
		main_scene.queue_free()
		return "Main missing DungeonClearWindow"
	if clear_window.get_parent() != main_scene.call("get_floating_windows_layer"):
		main_scene.queue_free()
		return "DungeonClearWindow must be a direct child of FloatingWindowsLayer"
	if clear_window.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		main_scene.queue_free()
		return "DungeonClearWindow root must use MOUSE_FILTER_IGNORE (non-blocking)"
	var frame: PanelContainer = clear_window.call("get_window_frame") as PanelContainer
	if frame == null or frame.mouse_filter != Control.MOUSE_FILTER_STOP:
		main_scene.queue_free()
		return "DungeonClearWindow window frame must use MOUSE_FILTER_STOP"
	if not clear_window.visible:
		main_scene.queue_free()
		return "DungeonClearWindow must become visible when Boss Reward Chest is opened"

	var state: Dictionary = clear_window.call("get_state") as Dictionary
	if String(state.get("dungeon_name", "")) != "Underground Cavern":
		main_scene.queue_free()
		return "DungeonClearWindow missing dungeon_name, got %s" % str(state)
	if String(state.get("set_name", "")) != String(open_res.get("set_name", "")):
		main_scene.queue_free()
		return "DungeonClearWindow set_name mismatch: %s" % str(state)
	if int(state.get("clear_count", 0)) != 1:
		main_scene.queue_free()
		return "DungeonClearWindow clear_count mismatch: %s" % str(state)
	var body_text: String = String(state.get("body_text", ""))
	for it_var: Variant in (open_res.get("rewards", []) as Array):
		var dname: String = String((it_var as Dictionary).get("display_name", ""))
		if not body_text.contains(dname):
			main_scene.queue_free()
			return "DungeonClearWindow missing awarded item '%s' in body_text: %s" % [dname, body_text]

	# Dismiss via Continue/Close button
	var cont_btn: Button = clear_window.call("get_continue_button") as Button
	if cont_btn == null:
		main_scene.queue_free()
		return "DungeonClearWindow missing Continue/Close button"
	cont_btn.emit_signal("pressed")
	if clear_window.visible:
		main_scene.queue_free()
		return "DungeonClearWindow should hide when Continue button is pressed"

	# 3. Minimap removes boss_reward_chest marker once looted, keeps return_portal
	var snap2: Dictionary = minimap.call("get_snapshot") as Dictionary
	var still_chest: bool = false
	var still_portal: bool = false
	for m_var: Variant in (snap2.get("markers", []) as Array):
		var m: Dictionary = m_var as Dictionary
		if String(m.get("kind", "")) == "boss_reward_chest":
			still_chest = true
		elif String(m.get("kind", "")) == "return_portal":
			still_portal = true
	if still_chest or not still_portal:
		main_scene.queue_free()
		return "After looting chest, Minimap should hide boss_reward_chest and keep return_portal; markers=%s" % str(snap2.get("markers", []))

	# 4. Character Sheet displays cleared dungeons and clear counts
	var char_modal: Control = main_scene.get_node_or_null("%CharacterSheetModal") as Control
	if char_modal == null:
		main_scene.queue_free()
		return "Missing CharacterSheetModal"
	char_modal.call("refresh_from_session", session)
	var clears_text: String = String(char_modal.call("get_dungeon_clears_text"))
	if not clears_text.contains("Underground Cavern") or not clears_text.contains("Cleared ×1"):
		main_scene.queue_free()
		return "CharacterSheetModal should show 'Underground Cavern — Cleared ×1', got: '%s'" % clears_text

	main_scene.queue_free()
	return "OK"
