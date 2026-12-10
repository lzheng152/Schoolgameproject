class_name CharacterProgression
extends RefCounted

## Manages the 6 attributes and 8 skills with Elin-inspired Potential multipliers.
## Pure headless simulation module with zero scene-tree dependencies.

const INITIAL_LEVEL: int = 1
const INITIAL_POTENTIAL: float = 100.0
const MIN_POTENTIAL: float = 20.0
const MAX_POTENTIAL: float = 300.0
const LEVEL_UP_POTENTIAL_DECAY: float = 15.0
const LINKED_ATTRIBUTE_XP_RATIO: float = 0.5

const ATTRIBUTE_ORDER: Array[String] = [
	"strength",
	"endurance",
	"dexterity",
	"perception",
	"learning",
	"magic",
]

const SKILL_ORDER: Array[String] = [
	"mining",
	"woodcutting",
	"crafting",
	"cooking",
	"farming",
	"swordsmanship",
	"archery",
	"casting",
	"evasion",
	"fishing",
]

var _attributes: Dictionary = {}
var _skills: Dictionary = {}


static func required_xp_for_level(level: int) -> int:
	var safe_level: int = maxi(1, level)
	return int(round(50.0 * pow(float(safe_level), 1.35)))


func initialize_from_registry(registry: Object) -> void:
	_attributes.clear()
	_skills.clear()

	var attr_defs: Dictionary = registry.get_attributes()
	for attr_id: String in ATTRIBUTE_ORDER:
		var def: Dictionary = attr_defs.get(attr_id, {})
		var start_lv: int = maxi(1, int(def.get("base_level", INITIAL_LEVEL)))
		_attributes[attr_id] = {
			"id": attr_id,
			"display_name": String(def.get("display_name", attr_id.capitalize())),
			"short_name": String(def.get("short_name", attr_id.left(3).to_upper())),
			"level": start_lv,
			"xp": 0.0,
			"required_xp": required_xp_for_level(start_lv),
			"potential": INITIAL_POTENTIAL,
		}

	var skill_defs: Dictionary = registry.get_skills()
	for skill_id: String in SKILL_ORDER:
		var def: Dictionary = skill_defs.get(skill_id, {})
		var parent_attr: String = String(def.get("parent_attribute", "strength"))
		var parent_short: String = String(_attributes.get(parent_attr, {}).get("short_name", parent_attr.left(3).to_upper()))
		_skills[skill_id] = {
			"id": skill_id,
			"display_name": String(def.get("display_name", skill_id.capitalize())),
			"parent_attribute": parent_attr,
			"parent_short_name": parent_short,
			"level": INITIAL_LEVEL,
			"xp": 0.0,
			"required_xp": required_xp_for_level(INITIAL_LEVEL),
			"potential": INITIAL_POTENTIAL,
		}


func get_attributes() -> Dictionary:
	return _attributes.duplicate(true)


func get_attribute(attr_id: String) -> Dictionary:
	return (_attributes.get(attr_id, {}) as Dictionary).duplicate(true)


func get_attribute_level(attr_id: String) -> int:
	return int((_attributes.get(attr_id, {}) as Dictionary).get("level", INITIAL_LEVEL))


func get_skills() -> Dictionary:
	return _skills.duplicate(true)


func get_skill(skill_id: String) -> Dictionary:
	return (_skills.get(skill_id, {}) as Dictionary).duplicate(true)


func get_skill_level(skill_id: String) -> int:
	return int((_skills.get(skill_id, {}) as Dictionary).get("level", INITIAL_LEVEL))


func apply_attribute_modifier(attr_id: String, delta: int) -> bool:
	if not _attributes.has(attr_id) or delta == 0:
		return false
	var entry: Dictionary = _attributes[attr_id]
	var new_lv: int = maxi(1, int(entry["level"]) + delta)
	entry["level"] = new_lv
	entry["required_xp"] = required_xp_for_level(new_lv)
	return true


func apply_skill_modifier(skill_id: String, delta: int) -> bool:
	if not _skills.has(skill_id) or delta == 0:
		return false
	var entry: Dictionary = _skills[skill_id]
	var new_lv: int = maxi(1, int(entry["level"]) + delta)
	entry["level"] = new_lv
	entry["required_xp"] = required_xp_for_level(new_lv)
	return true


func modify_attribute_potential(attr_id: String, delta: float) -> Dictionary:
	if not _attributes.has(attr_id):
		return {"ok": false, "reason": "unknown_attribute", "id": attr_id}
	var entry: Dictionary = _attributes[attr_id]
	var before: float = float(entry["potential"])
	var after: float = clampf(before + delta, MIN_POTENTIAL, MAX_POTENTIAL)
	entry["potential"] = after
	return {
		"ok": true,
		"id": attr_id,
		"display_name": String(entry["display_name"]),
		"before": before,
		"after": after,
		"delta": after - before,
	}


func modify_skill_potential(skill_id: String, delta: float) -> Dictionary:
	if not _skills.has(skill_id):
		return {"ok": false, "reason": "unknown_skill", "id": skill_id}
	var entry: Dictionary = _skills[skill_id]
	var before: float = float(entry["potential"])
	var after: float = clampf(before + delta, MIN_POTENTIAL, MAX_POTENTIAL)
	entry["potential"] = after
	return {
		"ok": true,
		"id": skill_id,
		"display_name": String(entry["display_name"]),
		"before": before,
		"after": after,
		"delta": after - before,
	}


func gain_attribute_xp(attr_id: String, base_xp: float) -> Dictionary:
	if not _attributes.has(attr_id):
		return {"ok": false, "reason": "unknown_attribute", "id": attr_id}
	if base_xp <= 0.0:
		return {"ok": false, "reason": "non_positive_xp", "id": attr_id}
	return _apply_xp_to_entry(_attributes[attr_id], base_xp)


func gain_skill_xp(skill_id: String, base_xp: float) -> Dictionary:
	if not _skills.has(skill_id):
		return {"ok": false, "reason": "unknown_skill", "id": skill_id}
	if base_xp <= 0.0:
		return {"ok": false, "reason": "non_positive_xp", "id": skill_id}

	var skill_entry: Dictionary = _skills[skill_id]
	var skill_res: Dictionary = _apply_xp_to_entry(skill_entry, base_xp)

	var parent_attr_id: String = String(skill_entry["parent_attribute"])
	var linked_base_xp: float = base_xp * LINKED_ATTRIBUTE_XP_RATIO
	var attr_res: Dictionary = {}
	if _attributes.has(parent_attr_id) and linked_base_xp > 0.0:
		attr_res = _apply_xp_to_entry(_attributes[parent_attr_id], linked_base_xp)

	return {
		"ok": true,
		"skill": skill_res,
		"linked_attribute": attr_res,
	}


func _apply_xp_to_entry(entry: Dictionary, base_xp: float) -> Dictionary:
	var potential_used: float = float(entry["potential"])
	var effective_xp: float = base_xp * (potential_used / 100.0)
	entry["xp"] = float(entry["xp"]) + effective_xp

	var level_ups: Array[Dictionary] = []
	while float(entry["xp"]) >= float(entry["required_xp"]):
		entry["xp"] = float(entry["xp"]) - float(entry["required_xp"])
		var new_level: int = int(entry["level"]) + 1
		var old_pot: float = float(entry["potential"])
		var new_pot: float = maxf(MIN_POTENTIAL, old_pot - LEVEL_UP_POTENTIAL_DECAY)
		entry["level"] = new_level
		entry["potential"] = new_pot
		entry["required_xp"] = required_xp_for_level(new_level)
		level_ups.append({
			"id": String(entry["id"]),
			"display_name": String(entry["display_name"]),
			"new_level": new_level,
			"old_potential": old_pot,
			"new_potential": new_pot,
			"next_required_xp": int(entry["required_xp"]),
		})

	return {
		"ok": true,
		"id": String(entry["id"]),
		"display_name": String(entry["display_name"]),
		"base_xp": base_xp,
		"potential_used": potential_used,
		"effective_xp": effective_xp,
		"level": int(entry["level"]),
		"xp": float(entry["xp"]),
		"required_xp": int(entry["required_xp"]),
		"potential": float(entry["potential"]),
		"level_ups": level_ups,
	}


func to_dict() -> Dictionary:
	return {
		"attributes": get_attributes(),
		"skills": get_skills(),
	}


func from_dict(data: Dictionary) -> void:
	_attributes.clear()
	_skills.clear()
	var raw_attrs: Variant = data.get("attributes", {})
	if raw_attrs is Dictionary:
		for attr_id: String in ATTRIBUTE_ORDER:
			var raw: Variant = (raw_attrs as Dictionary).get(attr_id, {})
			if raw is Dictionary and not (raw as Dictionary).is_empty():
				var d: Dictionary = raw as Dictionary
				var lv: int = maxi(1, int(d.get("level", INITIAL_LEVEL)))
				_attributes[attr_id] = {
					"id": String(d.get("id", attr_id)),
					"display_name": String(d.get("display_name", attr_id.capitalize())),
					"short_name": String(d.get("short_name", attr_id.left(3).to_upper())),
					"level": lv,
					"xp": float(d.get("xp", 0.0)),
					"required_xp": int(d.get("required_xp", required_xp_for_level(lv))),
					"potential": clampf(float(d.get("potential", INITIAL_POTENTIAL)), MIN_POTENTIAL, MAX_POTENTIAL),
				}
	var raw_skills: Variant = data.get("skills", {})
	if raw_skills is Dictionary:
		for skill_id: String in SKILL_ORDER:
			var raw: Variant = (raw_skills as Dictionary).get(skill_id, {})
			if raw is Dictionary and not (raw as Dictionary).is_empty():
				var d: Dictionary = raw as Dictionary
				var lv: int = maxi(1, int(d.get("level", INITIAL_LEVEL)))
				_skills[skill_id] = {
					"id": String(d.get("id", skill_id)),
					"display_name": String(d.get("display_name", skill_id.capitalize())),
					"parent_attribute": String(d.get("parent_attribute", "strength")),
					"parent_short_name": String(d.get("parent_short_name", "STR")),
					"level": lv,
					"xp": float(d.get("xp", 0.0)),
					"required_xp": int(d.get("required_xp", required_xp_for_level(lv))),
					"potential": clampf(float(d.get("potential", INITIAL_POTENTIAL)), MIN_POTENTIAL, MAX_POTENTIAL),
				}
			else:
				var fallback_parent: String = "strength"
				var fallback_short: String = "STR"
				if skill_id == "archery":
					fallback_parent = "perception"
					fallback_short = "PER"
				elif skill_id == "casting":
					fallback_parent = "magic"
					fallback_short = "MAG"
				_skills[skill_id] = {
					"id": skill_id,
					"display_name": skill_id.capitalize(),
					"parent_attribute": fallback_parent,
					"parent_short_name": fallback_short,
					"level": INITIAL_LEVEL,
					"xp": 0.0,
					"required_xp": required_xp_for_level(INITIAL_LEVEL),
					"potential": INITIAL_POTENTIAL,
				}
