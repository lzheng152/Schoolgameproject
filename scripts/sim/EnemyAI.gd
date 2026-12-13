class_name EnemyAI
extends RefCounted

## Distinct Elin AI decision module for Echoes of the Wild.
## Supports four AI archetypes:
##   - predator (Forest Slime, Obsidian Stalker): aggressive direct pursuit and melee attacks.
##   - thief (Goblin Raider, Cave Bat): opportunistic strike with steal attempt, retreats when wounded or after stealing.
##   - warrior (Cave Golem, Dungeon Skeleton): steady advance and heavy Daze-pressure blows on cooldown.
##   - ranged (Bone Archer): maintains distance, looses ranged shots with line of sight, kites when adjacent.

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
	has_los_fn: Callable = Callable()
) -> Dictionary:
	if int(enemy.get("status_asleep", 0)) > 0:
		return {"action": "idle", "reason": "asleep"}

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
		_:
			return _decide_predator(epos, player_pos, dist, is_walkable_fn)


static func decide_action_against_party(
	enemy: Dictionary,
	targets: Array[Dictionary],
	is_walkable_fn: Callable,
	night_aggro_bonus: int,
	rng: RandomNumberGenerator,
	has_los_fn: Callable = Callable()
) -> Dictionary:
	if int(enemy.get("status_asleep", 0)) > 0:
		return {"action": "idle", "reason": "asleep"}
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
	var act: Dictionary = decide_action(enemy, target_pos, is_walkable_fn, night_aggro_bonus, rng, has_los_fn)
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
