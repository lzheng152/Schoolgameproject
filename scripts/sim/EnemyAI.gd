class_name EnemyAI
extends RefCounted

## Distinct Elin AI decision module for Echoes of the Wild.
## Supports five AI archetypes:
##   - predator (Forest Slime, Obsidian Stalker): aggressive direct pursuit and melee attacks.
##   - thief (Goblin Raider, Cave Bat): opportunistic strike with steal attempt, retreats when wounded or after stealing.
##   - warrior (Cave Golem, Dungeon Skeleton): steady advance and heavy Daze-pressure blows on cooldown.
##   - ranged (Bone Archer): maintains distance, looses ranged shots with line of sight, kites when adjacent.
##   - boss (data-driven multi-phase Bosses): primes and resolves telegraphed abilities per phase, with melee/pursuit fallback.

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
]


static func decide_action(
	enemy: Dictionary,
	player_pos: Vector2i,
	is_walkable_fn: Callable,
	night_aggro_bonus: int,
	_rng: RandomNumberGenerator,
	has_los_fn: Callable = Callable(),
	is_tile_passable_fn: Callable = Callable()
) -> Dictionary:
	if int(enemy.get("status_asleep", 0)) > 0:
		return {"action": "idle", "reason": "asleep"}
	if bool(enemy.get("has_active_telegraph", false)):
		return {"action": "resolve_telegraph"}

	var epos: Vector2i = enemy.get("pos", Vector2i.ZERO)
	var dist: int = absi(epos.x - player_pos.x) + absi(epos.y - player_pos.y)
	var aggro_range: int = int(enemy.get("aggro_range", 6)) + maxi(0, night_aggro_bonus)

	if dist > aggro_range:
		return {"action": "idle", "reason": "out_of_range"}

	var ai_type: String = String(enemy.get("ai_type", "predator"))

	match ai_type:
		"thief":
			return _decide_thief(enemy, epos, player_pos, dist, is_walkable_fn)
		"warrior":
			return _decide_warrior(enemy, epos, player_pos, dist, is_walkable_fn)
		"ranged":
			return _decide_ranged(enemy, epos, player_pos, dist, is_walkable_fn, has_los_fn)
		"boss":
			return _decide_boss(enemy, epos, player_pos, dist, is_walkable_fn, is_tile_passable_fn)
		_:
			return _decide_predator(epos, player_pos, dist, is_walkable_fn)


static func decide_action_against_party(
	enemy: Dictionary,
	targets: Array[Dictionary],
	is_walkable_fn: Callable,
	night_aggro_bonus: int,
	rng: RandomNumberGenerator,
	has_los_fn: Callable = Callable(),
	is_tile_passable_fn: Callable = Callable()
) -> Dictionary:
	if int(enemy.get("status_asleep", 0)) > 0:
		return {"action": "idle", "reason": "asleep"}
	if bool(enemy.get("has_active_telegraph", false)):
		return {"action": "resolve_telegraph"}
	if targets.is_empty():
		return {"action": "idle", "reason": "no_targets"}

	var epos: Vector2i = enemy.get("pos", Vector2i.ZERO)
	var aggro_range: int = int(enemy.get("aggro_range", 6)) + maxi(0, night_aggro_bonus)

	var chosen: Dictionary = {}
	var chosen_dist: int = 999999
	for t: Dictionary in targets:
		var tpos: Vector2i = t.get("pos", Vector2i.ZERO)
		var d: int = absi(epos.x - tpos.x) + absi(epos.y - tpos.y)
		if d > aggro_range:
			continue
		var is_adj_taunt: bool = d <= 1 and bool(t.get("taunt", false))
		var chosen_is_adj_taunt: bool = not chosen.is_empty() and chosen_dist <= 1 and bool(chosen.get("taunt", false))
		if is_adj_taunt and not chosen_is_adj_taunt:
			chosen = t
			chosen_dist = d
		elif is_adj_taunt == chosen_is_adj_taunt and d < chosen_dist:
			chosen = t
			chosen_dist = d

	if chosen.is_empty():
		return {"action": "idle", "reason": "out_of_range"}

	var target_pos: Vector2i = chosen.get("pos", Vector2i.ZERO)
	var act: Dictionary = decide_action(enemy, target_pos, is_walkable_fn, night_aggro_bonus, rng, has_los_fn, is_tile_passable_fn)
	act["target_id"] = String(chosen.get("id", "player"))
	act["target_kind"] = String(chosen.get("kind", "player"))
	return act


static func _decide_predator(
	epos: Vector2i,
	player_pos: Vector2i,
	dist: int,
	is_walkable_fn: Callable
) -> Dictionary:
	if dist <= 1:
		return {
			"action": "attack",
			"heavy": false,
			"attempt_steal": false,
			"daze_chance": 0.0,
		}
	var step: Vector2i = _pick_step_toward(epos, player_pos, is_walkable_fn)
	if step != epos:
		return {"action": "move", "target_pos": step, "reason": "chase"}
	return {"action": "idle", "reason": "blocked"}


static func _decide_thief(
	enemy: Dictionary,
	epos: Vector2i,
	player_pos: Vector2i,
	dist: int,
	is_walkable_fn: Callable
) -> Dictionary:
	var hp: float = float(int(enemy.get("hp", 1)))
	var max_hp: float = maxf(1.0, float(int(enemy.get("max_hp", 1))))
	var retreat_ratio: float = float(enemy.get("retreat_hp_ratio", 0.4))
	var has_stolen: bool = bool(enemy.get("has_stolen", false))
	var should_retreat: bool = (hp / max_hp) <= retreat_ratio or (has_stolen and dist <= 3)

	if should_retreat:
		var escape_pos: Vector2i = _pick_step_away(epos, player_pos, is_walkable_fn)
		if escape_pos != epos:
			return {"action": "move", "target_pos": escape_pos, "reason": "retreat"}
		# Cornered: fight back if adjacent
		if dist <= 1:
			return {
				"action": "attack",
				"heavy": false,
				"attempt_steal": false,
				"daze_chance": 0.0,
			}
		return {"action": "idle", "reason": "cornered"}

	if dist <= 1:
		return {
			"action": "attack",
			"heavy": false,
			"attempt_steal": not has_stolen and float(enemy.get("steal_chance", 0.0)) > 0.0,
			"daze_chance": 0.0,
		}

	var step: Vector2i = _pick_step_toward(epos, player_pos, is_walkable_fn)
	if step != epos:
		return {"action": "move", "target_pos": step, "reason": "chase"}
	return {"action": "idle", "reason": "blocked"}


static func _decide_warrior(
	enemy: Dictionary,
	epos: Vector2i,
	player_pos: Vector2i,
	dist: int,
	is_walkable_fn: Callable
) -> Dictionary:
	if dist <= 1:
		var cd_left: int = int(enemy.get("heavy_cooldown_left", 0))
		var use_heavy: bool = cd_left <= 0
		return {
			"action": "attack",
			"heavy": use_heavy,
			"attempt_steal": false,
			"daze_chance": float(enemy.get("daze_chance", 0.45)) if use_heavy else 0.0,
		}
	var step: Vector2i = _pick_step_toward(epos, player_pos, is_walkable_fn)
	if step != epos:
		return {"action": "move", "target_pos": step, "reason": "chase"}
	return {"action": "idle", "reason": "blocked"}


static func _decide_ranged(
	enemy: Dictionary,
	epos: Vector2i,
	player_pos: Vector2i,
	dist: int,
	is_walkable_fn: Callable,
	has_los_fn: Callable
) -> Dictionary:
	var attack_range: int = maxi(2, int(enemy.get("attack_range", 4)))
	if dist <= 1:
		var escape_pos: Vector2i = _pick_step_away(epos, player_pos, is_walkable_fn)
		if escape_pos != epos:
			return {"action": "move", "target_pos": escape_pos, "reason": "kite"}
		return {
			"action": "attack",
			"ranged": false,
			"heavy": false,
			"attempt_steal": false,
			"daze_chance": 0.0,
		}

	var has_los: bool = true
	if has_los_fn.is_valid():
		has_los = bool(has_los_fn.call(epos, player_pos))

	if dist <= attack_range and has_los:
		return {
			"action": "attack",
			"ranged": true,
			"heavy": false,
			"attempt_steal": false,
			"daze_chance": 0.0,
		}

	var step: Vector2i = _pick_step_toward(epos, player_pos, is_walkable_fn)
	if step != epos:
		return {"action": "move", "target_pos": step, "reason": "reposition"}
	return {"action": "idle", "reason": "blocked"}


static func _decide_boss(
	enemy: Dictionary,
	epos: Vector2i,
	player_pos: Vector2i,
	dist: int,
	is_walkable_fn: Callable,
	is_tile_passable_fn: Callable = Callable()
) -> Dictionary:
	if bool(enemy.get("has_active_telegraph", false)):
		return {"action": "resolve_telegraph"}

	var cur_phase: int = maxi(1, int(enemy.get("boss_phase", 1)))
	var cooldowns: Dictionary = enemy.get("ability_cooldowns", {}) as Dictionary
	var abilities: Array = enemy.get("telegraphed_abilities", []) as Array
	var best_ability: Dictionary = {}
	var best_min_phase: int = -1
	var bounds_fn: Callable = func(_p: Vector2i) -> bool:
		return true
	var passable_fn: Callable = is_tile_passable_fn if is_tile_passable_fn.is_valid() else func(p: Vector2i) -> bool:
		return p == player_pos or bool(is_walkable_fn.call(p))

	for ab_var: Variant in abilities:
		if not (ab_var is Dictionary):
			continue
		var ab: Dictionary = ab_var as Dictionary
		var ab_id: String = String(ab.get("id", ""))
		if ab_id.is_empty():
			continue
		var min_phase: int = maxi(1, int(ab.get("min_phase", 1)))
		if cur_phase < min_phase:
			continue
		if int(cooldowns.get(ab_id, 0)) > 0:
			continue
		var ab_range: int = maxi(1, int(ab.get("range", 2)))
		if dist > ab_range:
			continue
		var tele_tiles: Array[Vector2i] = compute_telegraph_tiles(epos, player_pos, ab, bounds_fn, passable_fn)
		if not tele_tiles.has(player_pos):
			continue
		if min_phase > best_min_phase:
			best_min_phase = min_phase
			best_ability = ab

	if not best_ability.is_empty():
		return {
			"action": "telegraph",
			"ability": best_ability.duplicate(true),
			"target_pos": player_pos,
		}

	if dist <= 1:
		var cd_left: int = int(enemy.get("heavy_cooldown_left", 0))
		var use_heavy: bool = cd_left <= 0
		return {
			"action": "attack",
			"heavy": use_heavy,
			"attempt_steal": false,
			"daze_chance": float(enemy.get("daze_chance", 0.25)) if use_heavy else 0.0,
		}

	var step: Vector2i = _pick_step_toward(epos, player_pos, is_walkable_fn)
	if step != epos:
		return {"action": "move", "target_pos": step, "reason": "chase"}
	return {"action": "idle", "reason": "blocked"}


static func compute_telegraph_tiles(
	origin: Vector2i,
	target_pos: Vector2i,
	ability: Dictionary,
	is_in_bounds_fn: Callable,
	is_passable_fn: Callable
) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	var pattern: String = String(ability.get("pattern", "area_3x3"))

	if pattern == "area_3x3":
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var p: Vector2i = origin + Vector2i(dx, dy)
				if not bool(is_in_bounds_fn.call(p)):
					continue
				if not bool(is_passable_fn.call(p)):
					continue
				if not seen.has(p):
					seen[p] = true
					out.append(p)
	elif pattern == "cross_line":
		var length: int = maxi(1, int(ability.get("line_length", 5)))
		for d: Vector2i in CARDINAL_DIRS:
			for step: int in range(1, length + 1):
				var p: Vector2i = origin + d * step
				if not bool(is_in_bounds_fn.call(p)):
					break
				if not bool(is_passable_fn.call(p)):
					break
				if not seen.has(p):
					seen[p] = true
					out.append(p)
	elif pattern == "line":
		var length: int = maxi(1, int(ability.get("line_length", 5)))
		var delta: Vector2i = target_pos - origin
		var dir: Vector2i = Vector2i(1, 0)
		if absi(delta.x) >= absi(delta.y):
			dir = Vector2i(1 if delta.x >= 0 else -1, 0)
		else:
			dir = Vector2i(0, 1 if delta.y >= 0 else -1)
		for step: int in range(1, length + 1):
			var p: Vector2i = origin + dir * step
			if not bool(is_in_bounds_fn.call(p)):
				break
			if not bool(is_passable_fn.call(p)):
				break
			if not seen.has(p):
				seen[p] = true
				out.append(p)
	return out


static func _pick_step_toward(from_pos: Vector2i, goal_pos: Vector2i, is_walkable_fn: Callable) -> Vector2i:
	var best_pos: Vector2i = from_pos
	var best_dist: int = absi(from_pos.x - goal_pos.x) + absi(from_pos.y - goal_pos.y)
	for d: Vector2i in CARDINAL_DIRS:
		var cand: Vector2i = from_pos + d
		if cand == goal_pos:
			continue
		if not bool(is_walkable_fn.call(cand)):
			continue
		var cdist: int = absi(cand.x - goal_pos.x) + absi(cand.y - goal_pos.y)
		if cdist < best_dist:
			best_dist = cdist
			best_pos = cand
	return best_pos


static func _pick_step_away(from_pos: Vector2i, threat_pos: Vector2i, is_walkable_fn: Callable) -> Vector2i:
	var best_pos: Vector2i = from_pos
	var best_dist: int = absi(from_pos.x - threat_pos.x) + absi(from_pos.y - threat_pos.y)
	for d: Vector2i in CARDINAL_DIRS:
		var cand: Vector2i = from_pos + d
		if cand == threat_pos:
			continue
		if not bool(is_walkable_fn.call(cand)):
			continue
		var cdist: int = absi(cand.x - threat_pos.x) + absi(cand.y - threat_pos.y)
		if cdist > best_dist:
			best_dist = cdist
			best_pos = cand
	return best_pos
