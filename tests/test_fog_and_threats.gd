extends RefCounted

## Behavioral TDD tests for Real Fog of War, Dynamic Vision Radius,
## Nocturnal Prowlers, and Camp Raids.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const MainScene := preload("res://scenes/Main.tscn")


func test_01_fog_of_war_three_states_vision_radius_and_los(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4301)

	if not session.has_method("get_tile_visibility"):
		return "GameSession missing get_tile_visibility()"
	if not session.has_method("get_vision_radius"):
		return "GameSession missing get_vision_radius()"

	var ppos: Vector2i = session.get_player_pos()
	# Day Overworld base vision radius is 7 (plus any Perception bonus)
	var day_r: int = int(session.get_vision_radius())
	if day_r < 7 or day_r > 9:
		return "Expected Day Overworld Vision Radius in 7..9, got %d" % day_r

	# Player tile is Visible (2) and Explored
	if int(session.get_tile_visibility(ppos)) != 2:
		return "Player tile must be Visible (2)"
	# Far corner (29, 29) starts Unexplored (0)
	var far_pos: Vector2i = Vector2i(29, 29)
	if int(session.get_tile_visibility(far_pos)) != 0:
		return "Far corner (29, 29) should start Unexplored (0), got %d" % int(session.get_tile_visibility(far_pos))
	if String(session.get_tile_hover_tooltip(far_pos)) != "Unexplored":
		return "Hovering Unexplored tile must return 'Unexplored', got '%s'" % String(session.get_tile_hover_tooltip(far_pos))

	# Move far away -> previous visible tile becomes Shrouded (1) and hides enemies placed there
	var old_pos: Vector2i = ppos
	session.set_player_pos_for_test(Vector2i(25, 25))
	session.wait_turn()
	if int(session.get_tile_visibility(old_pos)) != 1:
		return "Previously visited tile must become Shrouded (1) when out of Vision Radius, got %d" % int(session.get_tile_visibility(old_pos))
	var hidden_enemy: Dictionary = session.spawn_enemy_for_test("wild_wolf", old_pos)
	var shrouded_tip: String = String(session.get_tile_hover_tooltip(old_pos))
	if shrouded_tip.contains("Wild Wolf"):
		return "Shrouded tile hover tooltip must NOT reveal live enemy: '%s'" % shrouded_tip
	if hidden_enemy.is_empty():
		return "Failed to spawn test enemy"

	# Night reduces Vision Radius to 4 (+ Perception bonus)
	for _i: int in range(160):
		session.wait_turn()
	var night_r: int = int(session.get_vision_radius())
	if night_r >= day_r or night_r < 4:
		return "Expected Night Vision Radius (4..6) < Day (%d), got %d" % [day_r, night_r]

	# Dungeon has base Vision Radius 5 (+ Perception bonus)
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	session.descend_dungeon()
	var dung_r: int = int(session.get_vision_radius())
	if dung_r < 5 or dung_r > 7:
		return "Expected Dungeon Vision Radius in 5..7, got %d" % dung_r

	return "OK"


func test_02_nocturnal_prowlers_spawn_at_dusk_and_despawn_at_dawn(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4302)

	var before_enemies: int = 0
	for ent: Dictionary in session.get_entities():
		if String(ent.get("kind", "")) == "enemy":
			before_enemies += 1

	# Advance to Nightfall (turn 160) on Day 1 -> Nocturnal Prowlers spawn
	for _t: int in range(160):
		session.wait_turn()

	var nocturnal_count: int = 0
	var total_enemies: int = 0
	for ent: Dictionary in session.get_entities():
		if String(ent.get("kind", "")) == "enemy":
			total_enemies += 1
			if bool(ent.get("nocturnal", false)):
				nocturnal_count += 1
	if nocturnal_count < 1 or nocturnal_count > 2:
		return "Expected 1-2 Nocturnal Prowlers at Day 1 nightfall, got %d (total=%d, before=%d)" % [nocturnal_count, total_enemies, before_enemies]
	if total_enemies > 7:
		return "Overworld enemies exceeded cap of 7: %d" % total_enemies

	# Advance to Dawn (Day 2) -> distant unengaged Nocturnal Prowlers despawn
	for _t: int in range(85):
		session.wait_turn()
	if int(session.get_time_state()["day"]) != 2:
		return "Expected Day 2 at dawn"
	var remaining_far_prowlers: int = 0
	var ppos: Vector2i = session.get_player_pos()
	for ent: Dictionary in session.get_entities():
		if bool(ent.get("nocturnal", false)):
			var epos: Vector2i = ent.get("pos", Vector2i.ZERO) as Vector2i
			if absi(epos.x - ppos.x) + absi(epos.y - ppos.y) > 8:
				remaining_far_prowlers += 1
	if remaining_far_prowlers > 0:
		return "Expected distant Nocturnal Prowlers to despawn at Dawn, %d remained" % remaining_far_prowlers

	return "OK"


func test_03_camp_raid_on_day_3_and_raider_march_toward_camp(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4303)

	# Keep hunger topped off while advancing to Day 3 dusk (2 * 240 + 160 = 640 turns)
	for step: int in range(640):
		if step % 60 == 0:
			session.restore_hunger(100.0)
		session.wait_turn()

	if int(session.get_time_state()["day"]) != 3 or not bool(session.is_night()):
		return "Expected Day 3 Night, got %s" % str(session.get_time_state())

	var raiders: Array[Dictionary] = []
	for ent: Dictionary in session.get_entities():
		if bool(ent.get("is_raider", false)):
			raiders.append(ent)
	if raiders.size() < 2:
		return "Expected at least 2 Camp Raid raiders on Day 3 nightfall, got %d" % raiders.size()

	# Verify raiders march closer to camp over a few turns
	var camp_pos: Vector2i = session.get_camp_mat_pos()
	var r_uid: String = String(raiders[0].get("uid", ""))
	var r_pos0: Vector2i = raiders[0].get("pos", Vector2i.ZERO) as Vector2i
	var dist0: int = absi(r_pos0.x - camp_pos.x) + absi(r_pos0.y - camp_pos.y)
	for _i: int in range(4):
		session.wait_turn()
	var dist1: int = dist0
	for ent: Dictionary in session.get_entities():
		if String(ent.get("uid", "")) == r_uid:
			var r_pos1: Vector2i = ent.get("pos", Vector2i.ZERO) as Vector2i
			dist1 = absi(r_pos1.x - camp_pos.x) + absi(r_pos1.y - camp_pos.y)
			break
	if dist1 >= dist0:
		return "Expected Camp Raid raider to march closer to homestead camp (dist0=%d, dist1=%d)" % [dist0, dist1]

	return "OK"


func test_04_fog_of_war_main_scene_hover_and_save_persistence_e2e(tree: SceneTree) -> String:
	var main: Node = MainScene.instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	var session: Object = main.call("get_session")
	session.start_new_game(4304)
	main.call("_sync_all_views")
	await tree.process_frame

	# Hovering far unexplored tile shows "Unexplored"
	var far_tip: String = String(main.call("hover_tile", Vector2i(29, 29)))
	if far_tip != "Unexplored":
		main.queue_free()
		await tree.process_frame
		return "Expected Main.hover_tile on unexplored tile to return 'Unexplored', got '%s'" % far_tip

	# Save/Load preserves explored tiles and recomputes visible tiles
	var ppos: Vector2i = session.get_player_pos()
	var saved: Dictionary = session.to_save_dict()
	var loaded: Object = GameSessionScript.new()
	if not bool(loaded.from_save_dict(saved).get("ok", false)):
		main.queue_free()
		await tree.process_frame
		return "from_save_dict failed in fog persistence test"
	if int(loaded.get_tile_visibility(ppos)) != 2:
		main.queue_free()
		await tree.process_frame
		return "Loaded session should mark player tile Visible (2)"
	if int(loaded.get_tile_visibility(Vector2i(29, 29))) != 0:
		main.queue_free()
		await tree.process_frame
		return "Loaded session should keep (29, 29) Unexplored (0)"

	main.queue_free()
	await tree.process_frame
	return "OK"
