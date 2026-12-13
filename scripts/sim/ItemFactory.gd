class_name ItemFactory
extends RefCounted

## Modular data-driven Item Factory for Echoes of the Wild.
## Generates item instances from 16 base item types, 8 materials, 4 quality tiers,
## and 7 cooking/gathering ingredients defined in DataRegistry JSON tables.

var _next_uid: int = 1


func reset_uid_counter(start_at: int = 1) -> void:
	_next_uid = maxi(1, start_at)


func get_next_uid_counter() -> int:
	return _next_uid


func allocate_uid() -> String:
	var uid: String = "item_%d" % _next_uid
	_next_uid += 1
	return uid


func create_item(
	registry: Object,
	base_type_id: String,
	material_id: String = "wood",
	quality_id: String = "normal",
	count: int = 1,
	crafting_skill_level: int = 1,
	overrides: Dictionary = {}
) -> Dictionary:
	var type_def: Dictionary = registry.get_item_type(base_type_id)
	if type_def.is_empty():
		return {}

	var qual_def: Dictionary = registry.get_quality(quality_id)
	if qual_def.is_empty():
		qual_def = registry.get_quality("normal")
		quality_id = "normal"

	var material_based: bool = bool(type_def.get("material_based", false))
	var mat_def: Dictionary = {}
	if material_based:
		mat_def = registry.get_material(material_id)
		if mat_def.is_empty():
			mat_def = registry.get_material("wood")
			material_id = "wood"
	else:
		material_id = ""

	var power_mult: float = float(mat_def.get("power_mult", 1.0)) * float(qual_def.get("power_mult", 1.0))
	var dur_mult: float = float(mat_def.get("durability_mult", 1.0)) * float(qual_def.get("durability_mult", 1.0))
	var weight_mult: float = float(mat_def.get("weight_mult", 1.0))
	var value_mult: float = float(mat_def.get("value_mult", 1.0)) * float(qual_def.get("value_mult", 1.0))
	var skill_bonus_mult: float = 1.0 + float(maxi(0, crafting_skill_level - 1)) * 0.03

	var base_power: int = int(type_def.get("base_power", 1))
	var power: int = maxi(1, int(round(float(base_power) * power_mult * skill_bonus_mult)))
	var base_spell_power: int = int(type_def.get("base_spell_power", 0))
	var spell_power: int = maxi(1, int(round(float(base_spell_power) * power_mult * skill_bonus_mult))) if base_spell_power > 0 else 0
	var spell_id: String = String(type_def.get("spell_id", ""))

	var dice_count: int = int(type_def.get("base_dice_count", 0))
	var dice_sides: int = int(type_def.get("base_dice_sides", 0))
	var dice_bonus: int = int(type_def.get("base_dice_bonus", 0))
	var dice_str: String = ""
	if dice_count > 0 and dice_sides > 0:
		dice_sides = maxi(2, int(round(float(dice_sides) * float(mat_def.get("power_mult", 1.0)))))
		dice_bonus = dice_bonus + int(qual_def.get("dice_bonus", 0)) + int(floor(float(maxi(0, crafting_skill_level - 1)) / 4.0))
		dice_str = "%dd%d+%d" % [dice_count, dice_sides, dice_bonus] if dice_bonus > 0 else "%dd%d" % [dice_count, dice_sides]

	var base_dv: int = int(type_def.get("base_dv", 0))
	var base_pv: int = int(type_def.get("base_pv", 0))
	var base_pen: int = int(type_def.get("base_pen", 0))
	var equip_slot: String = String(type_def.get("equip_slot", ""))

	var dv: int = base_dv
	var pv: int = base_pv
	var pen: int = base_pen
	if not equip_slot.is_empty():
		if base_dv > 0 or equip_slot == "accessory":
			dv = maxi(0, int(round(float(base_dv) * sqrt(float(mat_def.get("power_mult", 1.0))))) + int(qual_def.get("dv_bonus", 0)))
		if base_pv > 0 or equip_slot == "armor":
			pv = maxi(0, int(round(float(base_pv) * float(mat_def.get("power_mult", 1.0)))) + int(qual_def.get("pv_bonus", 0)))
		if base_pen > 0 or equip_slot == "weapon":
			pen = maxi(0, int(round(float(base_pen) * float(mat_def.get("power_mult", 1.0)))) + int(qual_def.get("pen_bonus", 0)))

	var base_dur: int = int(type_def.get("base_durability", 0))
	var max_durability: int = int(round(float(base_dur) * dur_mult)) if base_dur > 0 else 0
	var weight: float = snappedf(maxf(0.05, float(type_def.get("base_weight", 0.5)) * weight_mult), 0.01)
	var value: int = maxi(1, int(round(float(type_def.get("base_value", 1)) * value_mult)))
	var stackable: bool = bool(type_def.get("stackable", false))
	var safe_count: int = maxi(1, count) if stackable else 1

	var variant_id: String = String(overrides.get("variant_id", ""))
	var display_name: String = String(overrides.get("display_name", ""))
	if display_name.is_empty():
		var parts: PackedStringArray = PackedStringArray()
		if quality_id != "normal":
			parts.append(String(qual_def.get("display_name", quality_id.capitalize())))
		if material_based and not mat_def.is_empty():
			parts.append(String(mat_def.get("display_name", material_id.capitalize())))
		parts.append(String(type_def.get("display_name", base_type_id.capitalize())))
		display_name = " ".join(parts)

	var stack_key: String = "%s:%s:%s:%s" % [base_type_id, material_id, quality_id, variant_id]
	var uid: String = stack_key if stackable else _allocate_uid()
	var weapon_reach: int = maxi(1, int(type_def.get("reach", 1)))
	var scaling_attr: String = String(type_def.get("scaling_attribute", "strength" if equip_slot == "weapon" else ""))
	var crit_bonus: float = float(type_def.get("crit_bonus", 0.0))

	var item: Dictionary = {
		"uid": uid,
		"stack_key": stack_key,
		"base_type_id": base_type_id,
		"material_id": material_id,
		"material_name": String(mat_def.get("display_name", "")),
		"quality_id": quality_id,
		"quality_name": String(qual_def.get("display_name", "Normal")),
		"variant_id": variant_id,
		"display_name": display_name,
		"category": String(type_def.get("category", "resource")),
		"equip_slot": equip_slot,
		"tool_kind": String(type_def.get("tool_kind", "")),
		"hardness": int(mat_def.get("hardness", 0)),
		"power": power,
		"spell_power": spell_power,
		"spell_id": spell_id,
		"dice_count": dice_count,
		"dice_sides": dice_sides,
		"dice_bonus": dice_bonus,
		"dice_str": dice_str,
		"dv": dv,
		"pv": pv,
		"pen": pen,
		"reach": weapon_reach,
		"scaling_attribute": scaling_attr,
		"crit_bonus": crit_bonus,
		"durability": max_durability,
		"max_durability": max_durability,
		"weight": weight,
		"value": value,
		"stackable": stackable,
		"count": safe_count,
		"ranged": bool(type_def.get("ranged", false)),
		"range": int(type_def.get("range", 0)),
		"ammo_type": String(type_def.get("ammo_type", "")),
		"consumes_self": bool(type_def.get("consumes_self", false)),
		"description": String(overrides.get("description", type_def.get("description", ""))),
	}

	for key: String in overrides.keys():
		if key not in ["uid", "stack_key"]:
			item[key] = overrides[key]
	if bool(item.get("stackable", false)):
		item["stack_key"] = "%s:%s:%s:%s" % [
			String(item.get("base_type_id", "")),
			String(item.get("material_id", "")),
			String(item.get("quality_id", "normal")),
			String(item.get("variant_id", "")),
		]
		item["uid"] = String(item["stack_key"])

	return item


func create_ingredient(
	registry: Object,
	ingredient_id: String,
	count: int = 1,
	quality_id: String = "normal"
) -> Dictionary:
	var ing_def: Dictionary = registry.get_ingredient(ingredient_id)
	if ing_def.is_empty():
		return {}

	var qual_def: Dictionary = registry.get_quality(quality_id)
	if qual_def.is_empty():
		qual_def = registry.get_quality("normal")
		quality_id = "normal"

	var base_name: String = String(ing_def.get("display_name", ingredient_id.capitalize()))
	var full_name: String = base_name if quality_id == "normal" else "%s %s" % [String(qual_def.get("display_name", "")), base_name]
	var value_mult: float = float(qual_def.get("value_mult", 1.0))

	return create_item(
		registry,
		"ingredient",
		"",
		quality_id,
		count,
		1,
		{
			"variant_id": ingredient_id,
			"display_name": full_name,
			"weight": snappedf(float(ing_def.get("weight", 0.4)), 0.01),
			"value": maxi(1, int(round(float(ing_def.get("value", 5)) * value_mult))),
			"nutrition": int(ing_def.get("nutrition", 10)),
			"attribute_id": String(ing_def.get("attribute_id", "")),
			"attribute_xp": float(ing_def.get("attribute_xp", 0.0)),
			"potential_restore": float(ing_def.get("potential_restore", 0.0)),
			"description": String(ing_def.get("description", "")),
		}
	)


static func format_tooltip(item: Dictionary) -> String:
	if item.is_empty():
		return "No item selected."

	var lines: PackedStringArray = PackedStringArray()
	var name_str: String = String(item.get("display_name", "Unknown Item"))
	var cnt: int = int(item.get("count", 1))
	lines.append("%s%s" % [name_str, " (x%d)" % cnt if cnt > 1 else ""])

	var cat: String = String(item.get("category", "item")).capitalize()
	var qual: String = String(item.get("quality_name", "Normal"))
	var mat: String = String(item.get("material_name", ""))
	if not mat.is_empty():
		lines.append("Type: %s  |  Material: %s (Hardness %d)  |  Quality: %s" % [cat, mat, int(item.get("hardness", 0)), qual])
	else:
		lines.append("Type: %s  |  Quality: %s" % [cat, qual])

	var slot: String = String(item.get("equip_slot", ""))
	if not slot.is_empty():
		lines.append("Slot: %s  |  Power: %d" % [slot.capitalize(), int(item.get("power", 0))])
		var combat_parts: PackedStringArray = PackedStringArray()
		var dice_str: String = String(item.get("dice_str", ""))
		if not dice_str.is_empty():
			combat_parts.append("Dice: %s" % dice_str)
		combat_parts.append("DV: %+d" % int(item.get("dv", 0)))
		combat_parts.append("PV: %+d" % int(item.get("pv", 0)))
		combat_parts.append("Pen: %d" % int(item.get("pen", 0)))
		var item_reach: int = int(item.get("reach", 1))
		if slot == "weapon" and item_reach > 1:
			combat_parts.append("Reach: %d tiles" % item_reach)
		var wep_range: int = int(item.get("range", 0))
		if wep_range > 0:
			combat_parts.append("Range: %d" % wep_range)
		var sp_pow: int = int(item.get("spell_power", 0))
		if sp_pow > 0:
			combat_parts.append("Spell Power: +%d" % sp_pow)
		lines.append("Stats: " + "  |  ".join(combat_parts))
		if slot == "weapon":
			var traits: PackedStringArray = PackedStringArray()
			if String(item.get("scaling_attribute", "")) == "dexterity":
				traits.append("Agile (Dexterity)")
			elif String(item.get("scaling_attribute", "")) == "magic":
				traits.append("Arcane Focus (Magic)")
			if float(item.get("crit_bonus", 0.0)) > 0.0:
				traits.append("Keen Criticals")
			if not traits.is_empty():
				lines.append("Traits: " + ", ".join(traits))
		var ammo_t: String = String(item.get("ammo_type", ""))
		if not ammo_t.is_empty():
			lines.append("Ammo: %s" % ammo_t.capitalize())
		elif bool(item.get("consumes_self", false)):
			lines.append("Thrown: Consumes 1 from stack per throw.")

	var max_dur: int = int(item.get("max_durability", 0))
	if max_dur > 0:
		lines.append("Durability: %d / %d" % [int(item.get("durability", 0)), max_dur])

	var unit_wt: float = float(item.get("weight", 0.0))
	var total_wt: float = unit_wt * float(cnt)
	var val: int = int(item.get("value", 0))
	if cnt > 1:
		lines.append("Weight: %.2f kg each (%.2f kg total)  |  Value: %d g" % [unit_wt, total_wt, val])
	else:
		lines.append("Weight: %.2f kg  |  Value: %d g" % [unit_wt, val])

	if int(item.get("nutrition", 0)) > 0:
		var xp_map: Variant = item.get("attribute_xp_map", {})
		if xp_map is Dictionary and not (xp_map as Dictionary).is_empty():
			var xp_parts: PackedStringArray = PackedStringArray()
			for attr_id: String in (xp_map as Dictionary).keys():
				xp_parts.append("%s +%.1f XP" % [attr_id.capitalize(), float((xp_map as Dictionary)[attr_id])])
			lines.append("Nutrition: +%d Hunger  |  Potential: +%.0f%%" % [
				int(item.get("nutrition", 0)),
				float(item.get("potential_restore", 0.0)),
			])
			lines.append("Meal XP: " + ", ".join(xp_parts))
		else:
			lines.append("Nutrition: +%d Hunger  |  Boosts: %s (+%.0f%% Pot)" % [
				int(item.get("nutrition", 0)),
				String(item.get("attribute_id", "")).capitalize(),
				float(item.get("potential_restore", 0.0)),
			])

	if String(item.get("category", "")) == "spellbook" or not String(item.get("spell_id", "")).is_empty():
		var taught_id: String = String(item.get("spell_id", ""))
		if not taught_id.is_empty():
			lines.append("Teaches Spell: %s (Read from Backpack or Hotbar)" % taught_id.replace("_", " ").capitalize())

	if String(item.get("base_type_id", "")) == "seed":
		var y_bonus: int = int(item.get("yield_bonus", 0))
		var n_bonus: int = int(item.get("nutrition_bonus", 0))
		if y_bonus > 0 or n_bonus > 0:
			lines.append("Seed Bonus: +%d Harvest Yield  |  +%d Ingredient Nutrition" % [y_bonus, n_bonus])
		else:
			lines.append("Plantable on fertile meadow or homestead soil.")

	var desc: String = String(item.get("description", ""))
	if not desc.is_empty():
		lines.append("")
		lines.append(desc)

	return "\n".join(lines)


func _allocate_uid() -> String:
	var uid: String = "item_%d" % _next_uid
	_next_uid += 1
	return uid
