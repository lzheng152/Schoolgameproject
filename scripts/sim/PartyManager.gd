extends RefCounted

## Single source of truth for Party roster, active Companions, Bond Slots (Mount/Host),
## Stances, Companion progression, autonomous AI, and CombatSystem hook evaluation.

const DEFAULT_MAX_ACTIVE_PARTY: int = 2
const VALID_STANCES: Array[String] = ["aggressive", "defensive", "passive"]
const VALID_BOND_SLOTS: Array[String] = ["riding", "host"]
const EQUIPMENT_SLOTS: Array[String] = ["weapon", "armor", "accessory"]
const AGGRESSIVE_RANGE: int = 5
const DEFENSIVE_LEASH: int = 2
const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
]

var _max_active_party: int = DEFAULT_MAX_ACTIVE_PARTY
var _roster: Dictionary = {}  # companion_id -> Dictionary
var _active_ids: Array[String] = []
var _bond_slots: Dictionary = {
	"riding": "",
	"host": "",
}


func clear() -> void:
	_roster.clear()
	_active_ids.clear()
	_bond_slots = {
		"riding": "",
		"host": "",
	}


func get_max_active_party() -> int:
	return _max_active_party


func set_max_active_party(limit: int) -> void:
	_max_active_party = maxi(1, limit)


func has_companion(companion_id: String) -> bool:
	return _roster.has(companion_id)


func is_active(companion_id: String) -> bool:
	return _active_ids.has(companion_id)


func get_active_ids() -> Array[String]:
	return _active_ids.duplicate()


func get_active_count() -> int:
	return _active_ids.size()


func get_companion(companion_id: String) -> Dictionary:
	if not _roster.has(companion_id):
		return {}
	return (_roster[companion_id] as Dictionary).duplicate(true)


func get_companion_ref(companion_id: String) -> Dictionary:
	if not _roster.has(companion_id):
		return {}
	return _roster[companion_id] as Dictionary


func get_active_companions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cid: String in _active_ids:
		if _roster.has(cid):
			result.append((_roster[cid] as Dictionary).duplicate(true))
	return result


func get_benched_companions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cid_var: Variant in _roster.keys():
		var cid: String = String(cid_var)
		if not _active_ids.has(cid):
			result.append((_roster[cid] as Dictionary).duplicate(true))
	return result


func get_all_recruited() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cid_var: Variant in _roster.keys():
		result.append((_roster[String(cid_var)] as Dictionary).duplicate(true))
	return result


static func required_xp_for_level(level: int) -> float:
	return round(45.0 * pow(float(maxi(1, level)), 1.3))


func create_companion_from_def(def: Dictionary, spawn_pos: Vector2i) -> Dictionary:
	var cid: String = String(def.get("id", "companion"))
	var max_hp: int = maxi(1, int(def.get("max_hp", 30)))
	var stance: String = String(def.get("default_stance", "defensive"))
	if not VALID_STANCES.has(stance):
		stance = "defensive"
	return {
		"id": cid,
		"companion_id": cid,
		"name": String(def.get("display_name", cid.capitalize())),
		"role": String(def.get("role", "vanguard")),
		"sprite": String(def.get("sprite", "")),
		"description": String(def.get("description", "")),
		"stance": stance,
		"mountable": bool(def.get("mountable", false)),
		"hostable": bool(def.get("hostable", false)),
		"host_dv_bonus": int(def.get("host_dv_bonus", 0)),
		"host_pv_bonus": int(def.get("host_pv_bonus", 0)),
		"host_to_hit_bonus": int(def.get("host_to_hit_bonus", 0)),
		"host_perception_bonus": int(def.get("host_perception_bonus", 0)),
		"mount_carry_bonus": float(def.get("mount_carry_bonus", 0.0)),
		"mount_intercept_chance": float(def.get("mount_intercept_chance", 0.0)),
		"level": 1,
		"xp": 0.0,
		"xp_to_next": required_xp_for_level(1),
		"hp": max_hp,
		"max_hp": max_hp,
		"dice_count": maxi(1, int(def.get("dice_count", 1))),
		"dice_sides": maxi(2, int(def.get("dice_sides", 6))),
		"dice_bonus": int(def.get("dice_bonus", 1)),
		"to_hit": int(def.get("to_hit", 12)),
		"dv": int(def.get("dv", 8)),
		"pv": int(def.get("pv", 4)),
		"pen": int(def.get("pen", 1)),
		"perception": int(def.get("perception", 6)),
		"hp_per_level": int(def.get("hp_per_level", 6)),
		"hit_per_level": int(def.get("hit_per_level", 1)),
		"dv_per_level": int(def.get("dv_per_level", 1)),
		"pv_per_level": int(def.get("pv_per_level", 1)),
		"trait_id": String(def.get("trait_id", "")),
		"trait_name": String(def.get("trait_name", "")),
		"trait_desc": String(def.get("trait_desc", "")),
		"redirect_chance": float(def.get("redirect_chance", 0.0)),
		"absorb_ratio": float(def.get("absorb_ratio", 0.0)),
		"downed": false,
		"pos": spawn_pos,
		"home_pos": spawn_pos,
		"facing_x": 1,
		"status_dazed": 0,
		"status_asleep": 0,
		"equipment": {
			"weapon": {},
			"armor": {},
			"accessory": {},
		},
	}


func recruit(def: Dictionary, spawn_pos: Vector2i, activate_if_room: bool = true) -> Dictionary:
	var cid: String = String(def.get("id", ""))
	if cid.is_empty():
		return {"ok": false, "reason": "invalid_definition"}
	if _roster.has(cid):
		return {"ok": false, "reason": "already_recruited"}
	var comp: Dictionary = create_companion_from_def(def, spawn_pos)
	_roster[cid] = comp
	var activated: bool = false
	if activate_if_room and _active_ids.size() < _max_active_party:
		_active_ids.append(cid)
		activated = true
	return {
		"ok": true,
		"companion": comp.duplicate(true),
		"activated": activated,
	}


func activate_companion(companion_id: String, place_pos: Vector2i) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	if _active_ids.has(companion_id):
		return {"ok": true, "already_active": true}
	if _active_ids.size() >= _max_active_party:
		return {"ok": false, "reason": "party_full", "max_size": _max_active_party}
	_active_ids.append(companion_id)
	var comp: Dictionary = _roster[companion_id] as Dictionary
	comp["pos"] = place_pos
	return {"ok": true, "companion": comp.duplicate(true)}


func bench_companion(companion_id: String) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	if not _active_ids.has(companion_id):
		return {"ok": true, "already_benched": true}
	for slot_var: Variant in _bond_slots.keys():
		var slot: String = String(slot_var)
		if String(_bond_slots[slot]) == companion_id:
			_bond_slots[slot] = ""
	_active_ids.erase(companion_id)
	var comp: Dictionary = _roster[companion_id] as Dictionary
	comp["pos"] = comp.get("home_pos", Vector2i.ZERO)
	return {"ok": true, "companion": comp.duplicate(true)}


func set_stance(companion_id: String, stance: String) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	if not VALID_STANCES.has(stance):
		return {"ok": false, "reason": "invalid_stance"}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	comp["stance"] = stance
	return {"ok": true, "stance": stance, "name": String(comp.get("name", companion_id))}


func cycle_stance(companion_id: String) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	var current: String = String(comp.get("stance", "defensive"))
	var idx: int = VALID_STANCES.find(current)
	var next_stance: String = VALID_STANCES[(idx + 1) % VALID_STANCES.size()]
	comp["stance"] = next_stance
	return {"ok": true, "stance": next_stance, "name": String(comp.get("name", companion_id))}


func get_bond_slot(slot_name: String) -> String:
	return String(_bond_slots.get(slot_name, ""))


func get_bond_slots() -> Dictionary:
	return _bond_slots.duplicate(true)


func is_mounted() -> bool:
	var mount_id: String = String(_bond_slots.get("riding", ""))
	if mount_id.is_empty() or not _roster.has(mount_id):
		return false
	var comp: Dictionary = _roster[mount_id] as Dictionary
	return _active_ids.has(mount_id) and not bool(comp.get("downed", false))


func get_mounted_companion_id() -> String:
	if not is_mounted():
		return ""
	return String(_bond_slots.get("riding", ""))


func get_mounted_companion() -> Dictionary:
	var mid: String = get_mounted_companion_id()
	if mid.is_empty():
		return {}
	return (_roster[mid] as Dictionary).duplicate(true)


func is_companion_mounted(companion_id: String) -> bool:
	return not companion_id.is_empty() and get_mounted_companion_id() == companion_id


func mount_companion(companion_id: String, player_pos: Vector2i) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	if not _active_ids.has(companion_id):
		return {"ok": false, "reason": "not_in_party"}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	if not bool(comp.get("mountable", false)):
		return {"ok": false, "reason": "not_mountable"}
	if bool(comp.get("downed", false)):
		return {"ok": false, "reason": "companion_downed"}
	if String(_bond_slots.get("host", "")) == companion_id:
		return {"ok": false, "reason": "already_hosted"}
	_bond_slots["riding"] = companion_id
	comp["pos"] = player_pos
	return {"ok": true, "companion": comp.duplicate(true)}


func is_hosted() -> bool:
	var host_id: String = String(_bond_slots.get("host", ""))
	if host_id.is_empty() or not _roster.has(host_id):
		return false
	var comp: Dictionary = _roster[host_id] as Dictionary
	return _active_ids.has(host_id) and not bool(comp.get("downed", false))


func get_hosted_companion_id() -> String:
	if not is_hosted():
		return ""
	return String(_bond_slots.get("host", ""))


func get_hosted_companion() -> Dictionary:
	var hid: String = get_hosted_companion_id()
	if hid.is_empty():
		return {}
	return (_roster[hid] as Dictionary).duplicate(true)


func is_companion_hosted(companion_id: String) -> bool:
	return not companion_id.is_empty() and get_hosted_companion_id() == companion_id


func is_companion_bonded(companion_id: String) -> bool:
	return is_companion_mounted(companion_id) or is_companion_hosted(companion_id)


func host_companion(companion_id: String, player_pos: Vector2i) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	if not _active_ids.has(companion_id):
		return {"ok": false, "reason": "not_in_party"}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	if not bool(comp.get("hostable", false)):
		return {"ok": false, "reason": "not_hostable"}
	if bool(comp.get("downed", false)):
		return {"ok": false, "reason": "companion_downed"}
	if String(_bond_slots.get("riding", "")) == companion_id:
		return {"ok": false, "reason": "already_mounted"}
	_bond_slots["host"] = companion_id
	comp["pos"] = player_pos
	return {"ok": true, "companion": comp.duplicate(true)}


func detach_host(place_pos: Vector2i) -> Dictionary:
	var host_id: String = String(_bond_slots.get("host", ""))
	if host_id.is_empty():
		return {"ok": false, "reason": "not_hosted"}
	_bond_slots["host"] = ""
	var comp_name: String = host_id
	if _roster.has(host_id):
		var comp: Dictionary = _roster[host_id] as Dictionary
		comp["pos"] = place_pos
		comp_name = String(comp.get("name", host_id))
	return {"ok": true, "companion_id": host_id, "name": comp_name, "pos": place_pos}


func get_host_bonuses() -> Dictionary:
	if not is_hosted():
		return {
			"dv": 0,
			"pv": 0,
			"to_hit": 0,
			"perception": 0,
			"companion_id": "",
			"companion_name": "",
		}
	var hid: String = get_hosted_companion_id()
	var comp: Dictionary = _roster[hid] as Dictionary
	return {
		"dv": int(comp.get("host_dv_bonus", 0)),
		"pv": int(comp.get("host_pv_bonus", 0)),
		"to_hit": int(comp.get("host_to_hit_bonus", 0)),
		"perception": int(comp.get("host_perception_bonus", 0)),
		"companion_id": hid,
		"companion_name": String(comp.get("name", hid)),
	}


static func _normalize_equipment_dict(raw_eq: Variant) -> Dictionary:
	var eq: Dictionary = {
		"weapon": {},
		"armor": {},
		"accessory": {},
	}
	if raw_eq is Dictionary:
		for slot: String in EQUIPMENT_SLOTS:
			var raw_item: Variant = (raw_eq as Dictionary).get(slot, {})
			if raw_item is Dictionary and not (raw_item as Dictionary).is_empty():
				eq[slot] = (raw_item as Dictionary).duplicate(true)
	return eq


static func can_companion_equip_item(item: Dictionary) -> Dictionary:
	if item.is_empty():
		return {"ok": false, "reason": "not_found"}
	var slot: String = String(item.get("equip_slot", ""))
	if slot.is_empty() or slot not in EQUIPMENT_SLOTS:
		return {"ok": false, "reason": "not_equippable"}
	if bool(item.get("ranged", false)) or bool(item.get("consumes_self", false)) or String(item.get("category", "")) == "ammo":
		return {"ok": false, "reason": "ranged_not_supported"}
	return {"ok": true, "slot": slot}


func get_companion_equipment(companion_id: String) -> Dictionary:
	if not _roster.has(companion_id):
		return _normalize_equipment_dict({})
	var comp: Dictionary = _roster[companion_id] as Dictionary
	return _normalize_equipment_dict(comp.get("equipment", {}))


func equip_item(companion_id: String, item: Dictionary) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	var check: Dictionary = can_companion_equip_item(item)
	if not bool(check.get("ok", false)):
		return check
	var slot: String = String(check["slot"])
	var comp: Dictionary = _roster[companion_id] as Dictionary
	var eq: Dictionary = _normalize_equipment_dict(comp.get("equipment", {}))
	var prev: Dictionary = (eq.get(slot, {}) as Dictionary).duplicate(true)
	eq[slot] = item.duplicate(true)
	comp["equipment"] = eq
	return {
		"ok": true,
		"companion_id": companion_id,
		"companion_name": String(comp.get("name", companion_id)),
		"slot": slot,
		"equipped": (eq[slot] as Dictionary).duplicate(true),
		"unequipped": prev,
	}


func unequip_slot(companion_id: String, slot: String) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	if slot not in EQUIPMENT_SLOTS:
		return {"ok": false, "reason": "invalid_slot"}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	var eq: Dictionary = _normalize_equipment_dict(comp.get("equipment", {}))
	var prev: Dictionary = (eq.get(slot, {}) as Dictionary).duplicate(true)
	if prev.is_empty():
		return {"ok": false, "reason": "slot_empty"}
	eq[slot] = {}
	comp["equipment"] = eq
	return {
		"ok": true,
		"companion_id": companion_id,
		"companion_name": String(comp.get("name", companion_id)),
		"slot": slot,
		"unequipped": prev,
	}


func get_companion_effective_stats(companion_id: String) -> Dictionary:
	if not _roster.has(companion_id):
		return {}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	var eq: Dictionary = _normalize_equipment_dict(comp.get("equipment", {}))
	var dv_bonus: int = 0
	var pv_bonus: int = 0
	var pen_bonus: int = 0
	for slot: String in EQUIPMENT_SLOTS:
		var it: Dictionary = eq.get(slot, {}) as Dictionary
		if it.is_empty():
			continue
		dv_bonus += int(it.get("dv", 0))
		pv_bonus += int(it.get("pv", 0))
		pen_bonus += int(it.get("pen", 0))
	var dice_count: int = int(comp.get("dice_count", 1))
	var dice_sides: int = int(comp.get("dice_sides", 6))
	var dice_bonus: int = int(comp.get("dice_bonus", 1))
	var weapon: Dictionary = eq.get("weapon", {}) as Dictionary
	if not weapon.is_empty():
		dice_count = maxi(1, int(weapon.get("dice_count", dice_count)))
		dice_sides = maxi(2, int(weapon.get("dice_sides", dice_sides)))
		dice_bonus = int(weapon.get("dice_bonus", dice_bonus))
	var dice_str: String = "%dd%d%s" % [
		dice_count,
		dice_sides,
		"+%d" % dice_bonus if dice_bonus > 0 else (str(dice_bonus) if dice_bonus < 0 else ""),
	]
	return {
		"to_hit": int(comp.get("to_hit", 12)),
		"dv": int(comp.get("dv", 8)) + dv_bonus,
		"pv": int(comp.get("pv", 4)) + pv_bonus,
		"pen": int(comp.get("pen", 1)) + pen_bonus,
		"dice_count": dice_count,
		"dice_sides": dice_sides,
		"dice_bonus": dice_bonus,
		"dice_str": dice_str,
		"perception": int(comp.get("perception", 6)),
	}


func dismount(place_pos: Vector2i) -> Dictionary:
	var mount_id: String = String(_bond_slots.get("riding", ""))
	if mount_id.is_empty():
		return {"ok": false, "reason": "not_mounted"}
	_bond_slots["riding"] = ""
	var comp_name: String = mount_id
	if _roster.has(mount_id):
		var comp: Dictionary = _roster[mount_id] as Dictionary
		comp["pos"] = place_pos
		comp_name = String(comp.get("name", mount_id))
	return {"ok": true, "companion_id": mount_id, "name": comp_name, "pos": place_pos}


func sync_bonded_positions(player_pos: Vector2i, facing_x: int = 0) -> void:
	for slot_var: Variant in _bond_slots.keys():
		var cid: String = String(_bond_slots[String(slot_var)])
		if cid.is_empty() or not _roster.has(cid):
			continue
		var comp: Dictionary = _roster[cid] as Dictionary
		comp["pos"] = player_pos
		if facing_x != 0:
			comp["facing_x"] = facing_x


func get_carry_weight_bonus() -> float:
	if not is_mounted():
		return 0.0
	var mount: Dictionary = _roster[get_mounted_companion_id()] as Dictionary
	return maxf(0.0, float(mount.get("mount_carry_bonus", 0.0)))


func ignores_move_encumbrance_penalty() -> bool:
	return is_mounted()


func apply_damage(companion_id: String, amount: int) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	var dmg: int = maxi(0, amount)
	var prev_hp: int = int(comp.get("hp", 0))
	var new_hp: int = maxi(0, prev_hp - dmg)
	comp["hp"] = new_hp
	var became_downed: bool = false
	var auto_dismounted: bool = false
	var auto_unhosted: bool = false
	if new_hp <= 0 and not bool(comp.get("downed", false)):
		comp["downed"] = true
		became_downed = true
		if String(_bond_slots.get("riding", "")) == companion_id:
			_bond_slots["riding"] = ""
			auto_dismounted = true
		if String(_bond_slots.get("host", "")) == companion_id:
			_bond_slots["host"] = ""
			auto_unhosted = true
	return {
		"ok": true,
		"companion_id": companion_id,
		"name": String(comp.get("name", companion_id)),
		"damage": dmg,
		"hp": new_hp,
		"max_hp": int(comp.get("max_hp", 1)),
		"downed": bool(comp.get("downed", false)),
		"became_downed": became_downed,
		"auto_dismounted": auto_dismounted,
		"auto_unhosted": auto_unhosted,
	}


func heal_companion(companion_id: String, amount: int) -> Dictionary:
	if not _roster.has(companion_id):
		return {"ok": false, "reason": "not_recruited"}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	var was_downed: bool = bool(comp.get("downed", false))
	var max_hp: int = maxi(1, int(comp.get("max_hp", 1)))
	var heal_amt: int = maxi(1, amount)
	var new_hp: int = mini(max_hp, int(comp.get("hp", 0)) + heal_amt)
	comp["hp"] = new_hp
	if new_hp > 0:
		comp["downed"] = false
	return {
		"ok": true,
		"companion_id": companion_id,
		"name": String(comp.get("name", companion_id)),
		"healed": heal_amt,
		"hp": new_hp,
		"max_hp": max_hp,
		"revived": was_downed and not bool(comp.get("downed", false)),
	}


func rest_all_companions() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for cid_var: Variant in _roster.keys():
		var cid: String = String(cid_var)
		var comp: Dictionary = _roster[cid] as Dictionary
		var max_hp: int = maxi(1, int(comp.get("max_hp", 1)))
		if bool(comp.get("downed", false)):
			comp["downed"] = false
			comp["hp"] = maxi(1, int(round(float(max_hp) * 0.5)))
			events.append({
				"companion_id": cid,
				"name": String(comp.get("name", cid)),
				"revived": true,
				"hp": int(comp["hp"]),
				"max_hp": max_hp,
			})
		else:
			comp["hp"] = max_hp
			events.append({
				"companion_id": cid,
				"name": String(comp.get("name", cid)),
				"revived": false,
				"hp": max_hp,
				"max_hp": max_hp,
			})
		comp["status_dazed"] = 0
		comp["status_asleep"] = 0
	return events


func award_party_xp(xp_amount: float) -> Array[Dictionary]:
	var level_ups: Array[Dictionary] = []
	if xp_amount <= 0.0:
		return level_ups
	for cid: String in _active_ids:
		if not _roster.has(cid):
			continue
		var comp: Dictionary = _roster[cid] as Dictionary
		if bool(comp.get("downed", false)):
			continue
		comp["xp"] = float(comp.get("xp", 0.0)) + xp_amount
		var needed: float = float(comp.get("xp_to_next", required_xp_for_level(int(comp.get("level", 1)))))
		while float(comp["xp"]) >= needed:
			comp["xp"] = float(comp["xp"]) - needed
			var new_lv: int = int(comp.get("level", 1)) + 1
			comp["level"] = new_lv
			var hp_gain: int = maxi(1, int(comp.get("hp_per_level", 6)))
			comp["max_hp"] = int(comp.get("max_hp", 30)) + hp_gain
			comp["hp"] = mini(int(comp["max_hp"]), int(comp.get("hp", 0)) + hp_gain)
			comp["to_hit"] = int(comp.get("to_hit", 12)) + int(comp.get("hit_per_level", 1))
			comp["dv"] = int(comp.get("dv", 8)) + int(comp.get("dv_per_level", 1))
			comp["pv"] = int(comp.get("pv", 4)) + int(comp.get("pv_per_level", 1))
			needed = required_xp_for_level(new_lv)
			comp["xp_to_next"] = needed
			level_ups.append({
				"companion_id": cid,
				"name": String(comp.get("name", cid)),
				"level": new_lv,
				"max_hp": int(comp["max_hp"]),
			})
	return level_ups


func build_combatant_dict(companion_id: String, elevation: int) -> Dictionary:
	if not _roster.has(companion_id):
		return {}
	var comp: Dictionary = _roster[companion_id] as Dictionary
	var eff: Dictionary = get_companion_effective_stats(companion_id)
	return {
		"name": String(comp.get("name", companion_id)),
		"combatant_kind": "companion",
		"companion_id": companion_id,
		"to_hit": int(eff.get("to_hit", 12)),
		"dv": int(eff.get("dv", 8)),
		"pv": int(eff.get("pv", 4)),
		"pen": int(eff.get("pen", 1)),
		"dice_count": int(eff.get("dice_count", 1)),
		"dice_sides": int(eff.get("dice_sides", 6)),
		"dice_bonus": int(eff.get("dice_bonus", 1)),
		"damage_bonus": 0,
		"perception": int(eff.get("perception", 6)),
		"elevation": elevation,
		"dazed": int(comp.get("status_dazed", 0)) > 0,
		"asleep": int(comp.get("status_asleep", 0)) > 0,
	}


## CombatSystem Hook Stage 1: Riding / Host (Symbiosis) target selection.
func evaluate_pre_target_selection(
	_attacker: Dictionary,
	defender: Dictionary,
	rng: RandomNumberGenerator,
	elevation_fn: Callable
) -> Dictionary:
	if String(defender.get("name", "")) != "Player":
		return {}
	if not is_mounted():
		return {}
	var mount_id: String = get_mounted_companion_id()
	var mount: Dictionary = _roster[mount_id] as Dictionary
	var intercept_chance: float = clampf(float(mount.get("mount_intercept_chance", 0.60)), 0.0, 1.0)
	if rng.randf() < intercept_chance:
		var elev: int = int(elevation_fn.call(mount.get("pos", Vector2i.ZERO)))
		var mount_def: Dictionary = build_combatant_dict(mount_id, elev)
		mount_def["hook_reason"] = "mount_intercept"
		return mount_def
	return {}


## CombatSystem Hook Stage 2: Ally Shielding (Taunt / Loyal Shield) hit redirect.
func evaluate_pre_hit_redirect(
	_attacker: Dictionary,
	defender: Dictionary,
	player_pos: Vector2i,
	rng: RandomNumberGenerator,
	elevation_fn: Callable
) -> Dictionary:
	if String(defender.get("name", "")) != "Player":
		return {}
	for cid: String in _active_ids:
		if not _roster.has(cid) or is_companion_bonded(cid):
			continue
		var comp: Dictionary = _roster[cid] as Dictionary
		if bool(comp.get("downed", false)):
			continue
		if String(comp.get("stance", "defensive")) == "passive":
			continue
		var chance: float = clampf(float(comp.get("redirect_chance", 0.0)), 0.0, 1.0)
		if chance <= 0.0:
			continue
		var cpos: Vector2i = comp.get("pos", Vector2i.ZERO)
		var dist: int = absi(cpos.x - player_pos.x) + absi(cpos.y - player_pos.y)
		if dist <= 1 and rng.randf() < chance:
			var elev: int = int(elevation_fn.call(cpos))
			var ally_def: Dictionary = build_combatant_dict(cid, elev)
			ally_def["hook_reason"] = "ally_shield"
			return ally_def
	return {}


## CombatSystem Hook Stage 3: Ally Damage Absorption (Gel Cushion / Blood Bond).
func evaluate_post_mitigation_absorb(
	_attacker: Dictionary,
	defender: Dictionary,
	mitigated_damage: int,
	player_pos: Vector2i
) -> Dictionary:
	if String(defender.get("name", "")) != "Player" or mitigated_damage <= 1:
		return {"damage": mitigated_damage, "absorbed": 0}
	for cid: String in _active_ids:
		if not _roster.has(cid) or is_companion_mounted(cid):
			continue
		var comp: Dictionary = _roster[cid] as Dictionary
		if bool(comp.get("downed", false)):
			continue
		var ratio: float = clampf(float(comp.get("absorb_ratio", 0.0)), 0.0, 0.75)
		if ratio <= 0.0:
			continue
		var cpos: Vector2i = comp.get("pos", Vector2i.ZERO)
		var dist: int = absi(cpos.x - player_pos.x) + absi(cpos.y - player_pos.y)
		if is_companion_hosted(cid) or dist <= 1:
			var absorbed: int = clampi(int(round(float(mitigated_damage) * ratio)), 1, mitigated_damage - 1)
			var remaining: int = maxi(1, mitigated_damage - absorbed)
			return {
				"damage": remaining,
				"absorbed": absorbed,
				"absorber_id": cid,
				"absorber_name": String(comp.get("name", cid)),
			}
	return {"damage": mitigated_damage, "absorbed": 0}


## Autonomous Companion AI for one turn.
static func decide_companion_action(
	comp: Dictionary,
	player_pos: Vector2i,
	is_mounted_self: bool,
	enemies: Array[Dictionary],
	is_walkable_fn: Callable
) -> Dictionary:
	if bool(comp.get("downed", false)):
		return {"action": "idle", "reason": "downed"}
	if int(comp.get("status_asleep", 0)) > 0:
		return {"action": "idle", "reason": "asleep"}

	var cpos: Vector2i = player_pos if is_mounted_self else (comp.get("pos", Vector2i.ZERO) as Vector2i)
	var stance: String = String(comp.get("stance", "defensive"))

	# Mounted companion shares player tile: attacks adjacent enemies unless Passive.
	if is_mounted_self:
		if stance == "passive":
			return {"action": "idle", "reason": "mounted_passive"}
		var adj_enemy: Dictionary = _find_nearest_enemy(cpos, enemies, 1)
		if not adj_enemy.is_empty():
			return {"action": "attack", "target_enemy_id": String(adj_enemy.get("uid", adj_enemy.get("id", "")))}
		return {"action": "idle", "reason": "mounted"}

	var dist_to_player: int = absi(cpos.x - player_pos.x) + absi(cpos.y - player_pos.y)

	# Passive: never attacks, always follows player closely.
	if stance == "passive":
		if dist_to_player > 1:
			var follow_step: Vector2i = _pick_step_toward(cpos, player_pos, is_walkable_fn)
			if follow_step != cpos:
				return {"action": "move", "target_pos": follow_step, "reason": "follow"}
		return {"action": "idle", "reason": "passive"}

	# Adjacent enemy check for Aggressive & Defensive stances
	var adjacent_enemy: Dictionary = _find_nearest_enemy(cpos, enemies, 1)
	if not adjacent_enemy.is_empty():
		return {"action": "attack", "target_enemy_id": String(adjacent_enemy.get("uid", adjacent_enemy.get("id", "")))}

	if stance == "aggressive":
		var chase_enemy: Dictionary = _find_nearest_enemy(cpos, enemies, AGGRESSIVE_RANGE)
		if not chase_enemy.is_empty():
			var epos: Vector2i = chase_enemy.get("pos", Vector2i.ZERO)
			var step: Vector2i = _pick_step_toward(cpos, epos, is_walkable_fn)
			if step != cpos:
				return {"action": "move", "target_pos": step, "reason": "chase"}
		if dist_to_player > 2:
			var catch_up: Vector2i = _pick_step_toward(cpos, player_pos, is_walkable_fn)
			if catch_up != cpos:
				return {"action": "move", "target_pos": catch_up, "reason": "follow"}
		return {"action": "idle", "reason": "guard"}

	# Defensive: stay within DEFENSIVE_LEASH of player; engage enemies threatening player
	if dist_to_player > DEFENSIVE_LEASH:
		var leash_step: Vector2i = _pick_step_toward(cpos, player_pos, is_walkable_fn)
		if leash_step != cpos:
			return {"action": "move", "target_pos": leash_step, "reason": "regroup"}
		return {"action": "idle", "reason": "regroup_blocked"}

	var threat: Dictionary = _find_nearest_enemy(player_pos, enemies, 2)
	if not threat.is_empty():
		var tpos: Vector2i = threat.get("pos", Vector2i.ZERO)
		var intercept: Vector2i = _pick_step_toward(cpos, tpos, is_walkable_fn)
		if intercept != cpos:
			var new_player_dist: int = absi(intercept.x - player_pos.x) + absi(intercept.y - player_pos.y)
			if new_player_dist <= DEFENSIVE_LEASH:
				return {"action": "move", "target_pos": intercept, "reason": "intercept"}

	if dist_to_player > 1:
		var step_near: Vector2i = _pick_step_toward(cpos, player_pos, is_walkable_fn)
		if step_near != cpos:
			return {"action": "move", "target_pos": step_near, "reason": "follow"}

	return {"action": "idle", "reason": "defend"}


static func _find_nearest_enemy(origin: Vector2i, enemies: Array[Dictionary], max_range: int) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: int = max_range + 1
	for enemy: Dictionary in enemies:
		if int(enemy.get("hp", 0)) <= 0:
			continue
		var epos: Vector2i = enemy.get("pos", Vector2i.ZERO)
		var d: int = absi(epos.x - origin.x) + absi(epos.y - origin.y)
		if d <= max_range and d < best_dist:
			best_dist = d
			best = enemy
	return best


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


func to_dict() -> Dictionary:
	var serialized_roster: Array = []
	for cid_var: Variant in _roster.keys():
		var comp: Dictionary = (_roster[String(cid_var)] as Dictionary).duplicate(true)
		var pos: Vector2i = comp.get("pos", Vector2i.ZERO)
		var home_pos: Vector2i = comp.get("home_pos", Vector2i.ZERO)
		comp["pos"] = [pos.x, pos.y]
		comp["home_pos"] = [home_pos.x, home_pos.y]
		serialized_roster.append(comp)
	return {
		"max_active_party": _max_active_party,
		"active_ids": _active_ids.duplicate(),
		"bond_slots": _bond_slots.duplicate(true),
		"roster": serialized_roster,
	}


func from_dict(data: Dictionary, inventory_manager: Object = null) -> void:
	clear()
	if data.is_empty():
		return
	_max_active_party = maxi(1, int(data.get("max_active_party", DEFAULT_MAX_ACTIVE_PARTY)))
	var raw_roster: Variant = data.get("roster", [])
	if raw_roster is Array:
		for item: Variant in raw_roster:
			if not (item is Dictionary):
				continue
			var comp: Dictionary = (item as Dictionary).duplicate(true)
			var cid: String = String(comp.get("id", comp.get("companion_id", "")))
			if cid.is_empty():
				continue
			comp["id"] = cid
			comp["companion_id"] = cid
			comp["pos"] = _decode_vec2i(comp.get("pos", [0, 0]))
			comp["home_pos"] = _decode_vec2i(comp.get("home_pos", [0, 0]))
			comp["level"] = maxi(1, int(comp.get("level", 1)))
			comp["hp"] = int(comp.get("hp", 1))
			comp["max_hp"] = maxi(1, int(comp.get("max_hp", 1)))
			comp["downed"] = bool(comp.get("downed", int(comp["hp"]) <= 0))
			comp["facing_x"] = int(comp.get("facing_x", 1))
			comp["dice_count"] = maxi(1, int(comp.get("dice_count", 1)))
			comp["dice_sides"] = maxi(2, int(comp.get("dice_sides", 6)))
			comp["dice_bonus"] = int(comp.get("dice_bonus", 1))
			comp["to_hit"] = int(comp.get("to_hit", 12))
			comp["dv"] = int(comp.get("dv", 8))
			comp["pv"] = int(comp.get("pv", 4))
			comp["pen"] = int(comp.get("pen", 1))
			comp["perception"] = int(comp.get("perception", 6))
			comp["status_dazed"] = int(comp.get("status_dazed", 0))
			comp["status_asleep"] = int(comp.get("status_asleep", 0))
			comp["hostable"] = bool(comp.get("hostable", false))
			comp["host_dv_bonus"] = int(comp.get("host_dv_bonus", 0))
			comp["host_pv_bonus"] = int(comp.get("host_pv_bonus", 0))
			comp["host_to_hit_bonus"] = int(comp.get("host_to_hit_bonus", 0))
			comp["host_perception_bonus"] = int(comp.get("host_perception_bonus", 0))
			var norm_eq: Dictionary = _normalize_equipment_dict(comp.get("equipment", {}))
			if inventory_manager != null:
				for slot: String in EQUIPMENT_SLOTS:
					var eq_item: Dictionary = norm_eq.get(slot, {}) as Dictionary
					if not eq_item.is_empty():
						norm_eq[slot] = inventory_manager.normalize_item(eq_item)
			comp["equipment"] = norm_eq
			_roster[cid] = comp

	var raw_active: Variant = data.get("active_ids", [])
	if raw_active is Array:
		for cid_var: Variant in raw_active:
			var cid: String = String(cid_var)
			if _roster.has(cid) and not _active_ids.has(cid):
				_active_ids.append(cid)

	var raw_bonds: Variant = data.get("bond_slots", {})
	if raw_bonds is Dictionary:
		for slot: String in VALID_BOND_SLOTS:
			var bound_id: String = String((raw_bonds as Dictionary).get(slot, ""))
			if not bound_id.is_empty() and _active_ids.has(bound_id):
				_bond_slots[slot] = bound_id


static func _decode_vec2i(val: Variant) -> Vector2i:
	if val is Vector2i:
		return val as Vector2i
	if val is Array and (val as Array).size() >= 2:
		return Vector2i(int((val as Array)[0]), int((val as Array)[1]))
	return Vector2i.ZERO
