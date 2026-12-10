extends RefCounted

## Behavioral tests at the GameSession simulation facade seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func test_01_registry_and_seeded_overworld_generation(_tree: SceneTree) -> String:
	var session_a: Object = GameSessionScript.new()
	session_a.start_new_game(12345)

	var reg: Object = session_a.get_registry()
	if reg.get_biomes().size() < 2:
		return "Expected at least 2 biomes in registry"
	if reg.get_tiles().size() < 12:
		return "Expected at least 12 tile definitions in registry"
	if reg.get_attributes().size() != 6:
		return "Expected 6 attributes in registry"
	if reg.get_skills().size() < 9:
		return "Expected at least 9 skills in registry, got %d" % reg.get_skills().size()
	if reg.get_materials().size() != 8:
		return "Expected 8 materials in registry"

	var map_size: Vector2i = session_a.get_map_size()
	if map_size != Vector2i(30, 30):
		return "Expected 30x30 overworld, got %s" % str(map_size)

	var has_meadow: bool = false
	var has_highlands: bool = false
	var has_water: bool = false
	var has_elevated: bool = false
	var has_camp_mat: bool = false
	var has_dungeon_entrance: bool = false

	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var pos: Vector2i = Vector2i(x, y)
			var tile: Dictionary = session_a.get_tile(pos)
			if tile["biome"] == "meadow_forest":
				has_meadow = true
			elif tile["biome"] == "rocky_highlands":
				has_highlands = true
			if tile["tile_id"] == "water":
				has_water = true
			if int(tile["elevation"]) >= 1:
				has_elevated = true
			if tile["tile_id"] == "camp_mat":
				has_camp_mat = true
			if tile["tile_id"] == "dungeon_entrance":
				has_dungeon_entrance = true

	if not has_meadow or not has_highlands:
		return "Expected both meadow_forest and rocky_highlands biomes"
	if not has_water:
		return "Expected a water pond in the overworld"
	if not has_elevated:
		return "Expected elevated tiles (elevation >= 1) in Rocky Highlands"
	if not has_camp_mat:
		return "Expected starter camp_mat in homestead clearing"
	if not has_dungeon_entrance:
		return "Expected dungeon_entrance on overworld"

	var has_goat: bool = false
	for ent: Dictionary in session_a.get_entities():
		if ent.get("id", "") == "homestead_goat":
			has_goat = true
			break
	if not has_goat:
		return "Expected Homestead Goat entity in starter homestead"

	# Determinism check: identical seed produces identical tiles and player start
	var session_b: Object = GameSessionScript.new()
	session_b.start_new_game(12345)
	if session_a.get_player_pos() != session_b.get_player_pos():
		return "Expected deterministic player spawn for identical seed"
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var pos: Vector2i = Vector2i(x, y)
			if session_a.get_tile(pos) != session_b.get_tile(pos):
				return "Non-deterministic tile at %s for identical seed" % str(pos)

	return "OK"


func test_02_movement_blocking_and_turn_advancement(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4242)

	var start_pos: Vector2i = session.get_player_pos()
	var t0: Dictionary = session.get_time_state()
	if int(t0["total_turns"]) != 0 or int(t0["day"]) != 1:
		return "Expected Day 1, Turn 0 at start"

	# Move east onto walkable homestead_dirt
	var res_move: Dictionary = session.move_player(Vector2i(1, 0))
	if not bool(res_move.get("ok", false)):
		return "Expected valid move east to succeed: %s" % str(res_move)
	if session.get_player_pos() != start_pos + Vector2i(1, 0):
		return "Player position did not update on valid move"
	if int(session.get_time_state()["total_turns"]) != 1:
		return "Expected 1 turn spent on move"

	# Bump north into Homestead Goat at (start + (1, -1))
	var res_bump: Dictionary = session.move_player(Vector2i(0, -1))
	if bool(res_bump.get("ok", true)):
		return "Expected bumping into Homestead Goat to be blocked"
	if int(res_bump.get("turns_spent", -1)) != 0:
		return "Blocked bump should spend 0 turns"
	if int(session.get_time_state()["total_turns"]) != 1:
		return "Total turns should not advance on blocked bump"

	# Wait 1 turn
	var res_wait: Dictionary = session.wait_turn()
	if not bool(res_wait.get("ok", false)):
		return "Expected wait_turn to succeed"
	if int(session.get_time_state()["total_turns"]) != 2:
		return "Expected total_turns == 2 after waiting"
	if session.get_player_pos() != start_pos + Vector2i(1, 0):
		return "Wait should not change player position"

	# Seed parser determinism
	var s1: int = GameSessionScript.parse_seed_text("echoes-seed")
	var s2: int = GameSessionScript.parse_seed_text("echoes-seed")
	if s1 <= 0 or s1 != s2:
		return "String seed parsing must be positive and deterministic"
	if GameSessionScript.parse_seed_text("777") != 777:
		return "Integer seed parsing must return exact integer"

	return "OK"


func test_03_day_night_240_turn_cycle_and_vitals(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(9001)

	var vitals: Dictionary = session.get_vitals()
	if int(vitals.get("hp", 0)) != 100 or int(vitals.get("max_hp", 0)) != 100:
		return "Expected 100/100 HP at start"
	if int(vitals.get("stamina", 0)) != 100 or int(vitals.get("hunger", 0)) != 100:
		return "Expected 100 stamina and 100 hunger at start"
	if not is_equal_approx(float(vitals.get("max_carry_weight", 0.0)), 17.0):
		return "Expected max_carry_weight 17.0 at Level 1 Strength (15 + 1*2)"

	# Advance 159 turns -> still Day
	for _i: int in range(159):
		session.wait_turn()
	var t159: Dictionary = session.get_time_state()
	if bool(t159["is_night"]) or String(t159["time_of_day"]) != "Day":
		return "Turn 159 must still be Day, got %s" % str(t159)

	# Turn 160 -> Night begins
	session.wait_turn()
	var t160: Dictionary = session.get_time_state()
	if not bool(t160["is_night"]) or String(t160["time_of_day"]) != "Night":
		return "Turn 160 must be Night, got %s" % str(t160)
	if float(t160["night_tint_strength"]) <= 0.0:
		return "Expected positive night_tint_strength at turn 160"

	# Advance 79 more turns -> Turn 239 (still Day 1 Night)
	for _j: int in range(79):
		session.wait_turn()
	var t239: Dictionary = session.get_time_state()
	if int(t239["day"]) != 1 or int(t239["turn_in_day"]) != 239 or not bool(t239["is_night"]):
		return "Expected Day 1 Turn 239 Night, got %s" % str(t239)

	# 1 more turn -> Day 2 Turn 0 (Day)
	var rollover: Dictionary = session.wait_turn()
	var t240: Dictionary = session.get_time_state()
	if not bool(rollover.get("day_changed", false)):
		return "Expected day_changed=true on rollover to Day 2"
	if int(t240["day"]) != 2 or int(t240["turn_in_day"]) != 0 or int(t240["total_turns"]) != 240:
		return "Expected Day 2 Turn 0 (total 240), got %s" % str(t240)
	if bool(t240["is_night"]):
		return "Day 2 Turn 0 must be Day, not Night"

	if session.get_action_log().size() < 5:
		return "Expected populated action log"

	return "OK"
