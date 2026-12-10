class_name InventoryManager
extends RefCounted

## Manages player inventory (stackable and unique items), explicit equipment slots
## (weapon, armor, accessory), carry weight, auto-best-tool lookup, and durability.

const EQUIPMENT_SLOTS: Array[String] = ["weapon", "armor", "accessory"]

var _items: Array[Dictionary] = []
var _equipment: Dictionary = {
	"weapon": {},
	"armor": {},
	"accessory": {},
}


func clear() -> void:
	_items.clear()
	_equipment = {
		"weapon": {},
		"armor": {},
		"accessory": {},
	}


func add_item(item: Dictionary) -> Dictionary:
	if item.is_empty():
		return {"ok": false, "reason": "empty_item"}

	var copy: Dictionary = item.duplicate(true)
	if bool(copy.get("stackable", false)):
		var skey: String = String(copy.get("stack_key", copy.get("uid", "")))
		var add_cnt: int = maxi(1, int(copy.get("count", 1)))
		for existing: Dictionary in _items:
			if bool(existing.get("stackable", false)) and String(existing.get("stack_key", "")) == skey:
				existing["count"] = int(existing.get("count", 1)) + add_cnt
				return {
					"ok": true,
					"stacked": true,
					"item": existing.duplicate(true),
				}
		copy["count"] = add_cnt
		_items.append(copy)
		return {
			"ok": true,
			"stacked": false,
			"item": copy.duplicate(true),
		}

	copy["count"] = 1
	_items.append(copy)
	return {
		"ok": true,
		"stacked": false,
		"item": copy.duplicate(true),
	}


func remove_item(uid: String, count: int = 1) -> Dictionary:
	if uid.is_empty() or count <= 0:
		return {"ok": false, "reason": "invalid_request"}

	for idx: int in range(_items.size()):
		var it: Dictionary = _items[idx]
		if String(it.get("uid", "")) == uid or String(it.get("stack_key", "")) == uid:
			var cur_cnt: int = int(it.get("count", 1))
			var removed_cnt: int = mini(cur_cnt, count)
			var removed_copy: Dictionary = it.duplicate(true)
			removed_copy["count"] = removed_cnt
			if cur_cnt - removed_cnt <= 0:
				_items.remove_at(idx)
			else:
				it["count"] = cur_cnt - removed_cnt
			return {
				"ok": true,
				"removed": removed_copy,
				"remaining": maxi(0, cur_cnt - removed_cnt),
			}

	return {"ok": false, "reason": "not_found"}


func remove_matching_items(base_type_id: String, material_id: String = "", count: int = 1, variant_id: String = "") -> Dictionary:
	if count <= 0:
		return {"ok": false, "reason": "invalid_count"}
	if get_item_count(base_type_id, material_id, variant_id) < count:
		return {"ok": false, "reason": "insufficient_items"}

	var remaining_to_remove: int = count
	var idx: int = 0
	while idx < _items.size() and remaining_to_remove > 0:
		var it: Dictionary = _items[idx]
		if _matches_filter(it, base_type_id, material_id, variant_id):
			var cur_cnt: int = int(it.get("count", 1))
			var take: int = mini(cur_cnt, remaining_to_remove)
			remaining_to_remove -= take
			if cur_cnt - take <= 0:
				_items.remove_at(idx)
				continue
			else:
				it["count"] = cur_cnt - take
		idx += 1

	return {"ok": true, "removed_count": count}


func get_items() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for it: Dictionary in _items:
		copy.append(it.duplicate(true))
	return copy


func get_item_by_uid(uid: String) -> Dictionary:
	for it: Dictionary in _items:
		if String(it.get("uid", "")) == uid or String(it.get("stack_key", "")) == uid:
			return it.duplicate(true)
	return {}


func get_item_count(base_type_id: String, material_id: String = "", variant_id: String = "") -> int:
	var total: int = 0
	for it: Dictionary in _items:
		if _matches_filter(it, base_type_id, material_id, variant_id):
			total += int(it.get("count", 1))
	return total


func has_item(base_type_id: String, material_id: String = "", count: int = 1, variant_id: String = "") -> bool:
	return get_item_count(base_type_id, material_id, variant_id) >= count


func equip_item(uid: String) -> Dictionary:
	var found_idx: int = -1
	for idx: int in range(_items.size()):
		if String(_items[idx].get("uid", "")) == uid:
			found_idx = idx
			break
	if found_idx < 0:
		return {"ok": false, "reason": "not_found"}

	var item: Dictionary = _items[found_idx]
	var slot: String = String(item.get("equip_slot", ""))
	if slot.is_empty() or slot not in EQUIPMENT_SLOTS:
		return {"ok": false, "reason": "not_equippable"}

	_items.remove_at(found_idx)
	var prev: Dictionary = _equipment.get(slot, {})
	if not prev.is_empty():
		add_item(prev)
	_equipment[slot] = item

	return {
		"ok": true,
		"slot": slot,
		"equipped": item.duplicate(true),
		"unequipped": prev.duplicate(true) if not prev.is_empty() else {},
	}


func unequip_slot(slot: String) -> Dictionary:
	if slot not in EQUIPMENT_SLOTS:
		return {"ok": false, "reason": "invalid_slot"}
	var prev: Dictionary = _equipment.get(slot, {})
	if prev.is_empty():
		return {"ok": false, "reason": "slot_empty"}
	_equipment[slot] = {}
	add_item(prev)
	return {
		"ok": true,
		"slot": slot,
		"unequipped": prev.duplicate(true),
	}


func get_equipment() -> Dictionary:
	var out: Dictionary = {}
	for slot: String in EQUIPMENT_SLOTS:
		var eq: Dictionary = _equipment.get(slot, {})
		out[slot] = eq.duplicate(true) if not eq.is_empty() else {}
	return out


func get_equipped_in_slot(slot: String) -> Dictionary:
	var eq: Dictionary = _equipment.get(slot, {})
	return eq.duplicate(true) if not eq.is_empty() else {}


func get_equipment_bonuses() -> Dictionary:
	var total_dv: int = 0
	var total_pv: int = 0
	var total_pen: int = 0
	var total_power: int = 0
	var total_spell_power: int = 0
	var weapon: Dictionary = _equipment.get("weapon", {})

	for slot: String in EQUIPMENT_SLOTS:
		var eq: Dictionary = _equipment.get(slot, {})
		if eq.is_empty():
			continue
		total_dv += int(eq.get("dv", 0))
		total_pv += int(eq.get("pv", 0))
		total_pen += int(eq.get("pen", 0))
		total_power += int(eq.get("power", 0))
		total_spell_power += int(eq.get("spell_power", 0))

	return {
		"dv": total_dv,
		"pv": total_pv,
		"pen": total_pen,
		"power": total_power,
		"spell_power": total_spell_power,
		"weapon_base_type_id": String(weapon.get("base_type_id", "")),
		"weapon_dice_count": int(weapon.get("dice_count", 1)),
		"weapon_dice_sides": int(weapon.get("dice_sides", 4)),
		"weapon_dice_bonus": int(weapon.get("dice_bonus", 0)),
		"weapon_dice_str": String(weapon.get("dice_str", "1d4")),
		"weapon_name": String(weapon.get("display_name", "Unarmed")),
		"weapon_reach": maxi(1, int(weapon.get("reach", 1))),
		"weapon_scaling_attribute": String(weapon.get("scaling_attribute", "strength")),
		"weapon_crit_bonus": float(weapon.get("crit_bonus", 0.0)),
	}


func get_total_weight() -> float:
	var total: float = 0.0
	for it: Dictionary in _items:
		total += float(it.get("weight", 0.0)) * float(int(it.get("count", 1)))
	for slot: String in EQUIPMENT_SLOTS:
		var eq: Dictionary = _equipment.get(slot, {})
		if not eq.is_empty():
			total += float(eq.get("weight", 0.0)) * float(maxi(1, int(eq.get("count", 1))))
	return snappedf(total, 0.01)


func consume_equipped_stack(slot: String, amount: int = 1) -> Dictionary:
	if slot not in EQUIPMENT_SLOTS or amount <= 0:
		return {"ok": false, "reason": "invalid_request"}
	var eq: Dictionary = _equipment.get(slot, {})
	if eq.is_empty():
		return {"ok": false, "reason": "slot_empty"}
	var cur_cnt: int = int(eq.get("count", 1))
	if cur_cnt < amount:
		return {"ok": false, "reason": "insufficient_items", "remaining": cur_cnt}
	var remaining: int = cur_cnt - amount
	var consumed_name: String = String(eq.get("display_name", "Item"))
	if remaining <= 0:
		_equipment[slot] = {}
	else:
		eq["count"] = remaining
	return {
		"ok": true,
		"display_name": consumed_name,
		"remaining": remaining,
		"depleted": remaining <= 0,
	}


func find_best_tool(tool_kind: String) -> Dictionary:
	if tool_kind.is_empty():
		return {}

	var best: Dictionary = {}
	var candidates: Array[Dictionary] = []
	for slot: String in EQUIPMENT_SLOTS:
		var eq: Dictionary = _equipment.get(slot, {})
		if not eq.is_empty() and String(eq.get("tool_kind", "")) == tool_kind and int(eq.get("durability", 0)) > 0:
			candidates.append(eq)
	for it: Dictionary in _items:
		if String(it.get("tool_kind", "")) == tool_kind and int(it.get("durability", 0)) > 0:
			candidates.append(it)

	for cand: Dictionary in candidates:
		if best.is_empty():
			best = cand
			continue
		var c_hard: int = int(cand.get("hardness", 0))
		var b_hard: int = int(best.get("hardness", 0))
		if c_hard > b_hard:
			best = cand
		elif c_hard == b_hard:
			var c_pow: int = int(cand.get("power", 0))
			var b_pow: int = int(best.get("power", 0))
			if c_pow > b_pow:
				best = cand
			elif c_pow == b_pow and int(cand.get("durability", 0)) > int(best.get("durability", 0)):
				best = cand

	return best.duplicate(true) if not best.is_empty() else {}


func damage_tool(uid: String, amount: int = 1) -> Dictionary:
	if uid.is_empty() or amount <= 0:
		return {"ok": false, "reason": "invalid_request"}

	for slot: String in EQUIPMENT_SLOTS:
		var eq: Dictionary = _equipment.get(slot, {})
		if not eq.is_empty() and String(eq.get("uid", "")) == uid:
			var new_dur: int = maxi(0, int(eq.get("durability", 0)) - amount)
			eq["durability"] = new_dur
			var broken: bool = new_dur <= 0
			var name_str: String = String(eq.get("display_name", "Tool"))
			var max_dur: int = int(eq.get("max_durability", 0))
			if broken:
				_equipment[slot] = {}
			return {
				"ok": true,
				"uid": uid,
				"display_name": name_str,
				"durability": new_dur,
				"max_durability": max_dur,
				"broken": broken,
				"was_equipped": true,
			}

	for idx: int in range(_items.size()):
		var it: Dictionary = _items[idx]
		if String(it.get("uid", "")) == uid:
			var new_dur: int = maxi(0, int(it.get("durability", 0)) - amount)
			it["durability"] = new_dur
			var broken: bool = new_dur <= 0
			var name_str: String = String(it.get("display_name", "Tool"))
			var max_dur: int = int(it.get("max_durability", 0))
			if broken:
				_items.remove_at(idx)
			return {
				"ok": true,
				"uid": uid,
				"display_name": name_str,
				"durability": new_dur,
				"max_durability": max_dur,
				"broken": broken,
				"was_equipped": false,
			}

	return {"ok": false, "reason": "not_found"}


func to_dict() -> Dictionary:
	return {
		"items": get_items(),
		"equipment": get_equipment(),
	}


func from_dict(data: Dictionary) -> void:
	clear()
	var raw_items: Variant = data.get("items", [])
	if raw_items is Array:
		for entry: Variant in (raw_items as Array):
			if entry is Dictionary:
				_items.append(normalize_item(entry as Dictionary))
	var raw_eq: Variant = data.get("equipment", {})
	if raw_eq is Dictionary:
		for slot: String in EQUIPMENT_SLOTS:
			var slot_val: Variant = (raw_eq as Dictionary).get(slot, {})
			if slot_val is Dictionary and not (slot_val as Dictionary).is_empty():
				_equipment[slot] = normalize_item(slot_val as Dictionary)


static func normalize_item(raw: Dictionary) -> Dictionary:
	var item: Dictionary = raw.duplicate(true)
	for int_key: String in [
		"hardness", "power", "spell_power", "dice_count", "dice_sides", "dice_bonus",
		"dv", "pv", "pen", "reach", "durability", "max_durability", "value", "count",
		"nutrition", "quality_tier", "yield_bonus", "nutrition_bonus",
		"cooking_skill_used", "range",
	]:
		if item.has(int_key):
			item[int_key] = int(item[int_key])
	for float_key: String in ["weight", "attribute_xp", "potential_restore", "crit_bonus"]:
		if item.has(float_key):
			item[float_key] = float(item[float_key])
	for bool_key: String in ["stackable", "ranged", "consumes_self"]:
		if item.has(bool_key):
			item[bool_key] = bool(item[bool_key])
	if item.has("attribute_xp_map") and item["attribute_xp_map"] is Dictionary:
		var clean_map: Dictionary = {}
		for k: Variant in (item["attribute_xp_map"] as Dictionary).keys():
			clean_map[String(k)] = float((item["attribute_xp_map"] as Dictionary)[k])
		item["attribute_xp_map"] = clean_map
	return item


func _matches_filter(item: Dictionary, base_type_id: String, material_id: String, variant_id: String) -> bool:
	if not base_type_id.is_empty() and String(item.get("base_type_id", "")) != base_type_id:
		return false
	if not material_id.is_empty() and String(item.get("material_id", "")) != material_id:
		return false
	if not variant_id.is_empty() and String(item.get("variant_id", "")) != variant_id:
		return false
	return true
