class_name EnemyAI
extends RefCounted

## Distinct Elin AI decision module for Echoes of the Wild.
## Supports three AI archetypes:
##   - predator (Forest Slime): aggressive direct pursuit and melee attacks.
##   - thief (Goblin Raider): opportunistic strike with steal attempt, retreats when wounded or after stealing.
##   - warrior (Cave Golem): steady advance and heavy Daze-pressure blows on cooldown.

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
	_rng: RandomNumberGenerator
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
		_:
			return _decide_predator(epos, player_pos, dist, is_walkable_fn)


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
