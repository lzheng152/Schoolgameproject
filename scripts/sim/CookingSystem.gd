class_name CookingSystem
extends RefCounted

## Headless 3-ingredient nutrition cooking simulation module for Echoes of the Wild.
## Combines 1-3 of the 7 data-driven ingredients at a Cooking Station with Cooking-skill scaling.

const COOK_TURNS: int = 5
const COOK_STAMINA_COST: int = 2
const MIN_INGREDIENTS: int = 1
const MAX_INGREDIENTS: int = 3
const MIN_POTENTIAL_RESTORE: float = 10.0
const MAX_POTENTIAL_RESTORE: float = 30.0
const BASE_COOK_XP: float = 12.0
const PER_INGREDIENT_COOK_XP: float = 6.0

const INGREDIENT_ORDER: Array[String] = [
	"wheat",
	"meat",
	"fish",
	"mushroom",
	"carrot",
	"berries",
	"milk",
]


static func get_skill_multiplier(cooking_level: int) -> float:
	return clampf(1.0 + float(maxi(0, cooking_level - 1)) * 0.05, 1.0, 2.0)


static func get_meal_quality_id(cooking_level: int) -> String:
	if cooking_level >= 10:
		return "masterwork"
	if cooking_level >= 6:
		return "superior"
	if cooking_level >= 3:
		return "fine"
	return "normal"


static func validate_ingredients(
	registry: Object,
	inventory: Object,
	ingredient_ids: Array[String]
) -> Dictionary:
	if ingredient_ids.size() < MIN_INGREDIENTS or ingredient_ids.size() > MAX_INGREDIENTS:
		return {"ok": false, "reason": "invalid_ingredient_count"}

	var counts: Dictionary = {}
	for ing_id: String in ingredient_ids:
		var def: Dictionary = registry.get_ingredient(ing_id)
		if def.is_empty():
			return {"ok": false, "reason": "unknown_ingredient", "ingredient_id": ing_id}
		counts[ing_id] = int(counts.get(ing_id, 0)) + 1

	for ing_id: String in counts.keys():
		var need: int = int(counts[ing_id])
		var have: int = inventory.get_item_count("ingredient", "", ing_id)
		if have < need:
			return {
				"ok": false,
				"reason": "missing_ingredients",
				"ingredient_id": ing_id,
				"need": need,
				"have": have,
			}

	return {"ok": true, "counts": counts}


static func compute_meal_stats(
	registry: Object,
	ingredient_ids: Array[String],
	cooking_level: int
) -> Dictionary:
	var skill_mult: float = get_skill_multiplier(cooking_level)
	var raw_nutrition: float = 0.0
	var raw_potential: float = 0.0
	var raw_value: float = 0.0
	var raw_weight: float = 0.0
	var attr_xp_map: Dictionary = {}
	var ing_names: Array[String] = []

	for ing_id: String in ingredient_ids:
		var def: Dictionary = registry.get_ingredient(ing_id)
		if def.is_empty():
			continue
		ing_names.append(String(def.get("display_name", ing_id.capitalize())))
		raw_nutrition += float(def.get("nutrition", 8))
		raw_potential += float(def.get("potential_restore", 6.0))
		raw_value += float(def.get("value", 5))
		raw_weight += float(def.get("weight", 0.3))
		var attr_id: String = String(def.get("attribute_id", ""))
		var attr_xp: float = float(def.get("attribute_xp", 0.0))
		if not attr_id.is_empty() and attr_xp > 0.0:
			attr_xp_map[attr_id] = float(attr_xp_map.get(attr_id, 0.0)) + attr_xp * skill_mult

	for attr_id: String in attr_xp_map.keys():
		attr_xp_map[attr_id] = snappedf(float(attr_xp_map[attr_id]), 0.1)

	var nutrition: int = maxi(1, int(round(raw_nutrition * skill_mult)))
	var pot_scaled: float = raw_potential * (1.0 + float(maxi(0, cooking_level - 1)) * 0.04)
	var potential_restore: float = snappedf(clampf(pot_scaled, MIN_POTENTIAL_RESTORE, MAX_POTENTIAL_RESTORE), 1.0)
	var quality_id: String = get_meal_quality_id(cooking_level)
	var meal_name: String = _build_meal_name(ingredient_ids, ing_names, quality_id)

	var sorted_ids: Array[String] = ingredient_ids.duplicate()
	sorted_ids.sort()
	var variant_id: String = "%s_lv%d" % ["+".join(sorted_ids), cooking_level]

	return {
		"display_name": meal_name,
		"quality_id": quality_id,
		"variant_id": variant_id,
		"nutrition": nutrition,
		"attribute_xp_map": attr_xp_map,
		"potential_restore": potential_restore,
		"ingredients_used": sorted_ids,
		"ingredient_names": ing_names,
		"cooking_skill_used": cooking_level,
		"skill_mult": skill_mult,
		"weight": snappedf(maxf(0.25, raw_weight * 0.8), 0.01),
		"value": maxi(8, int(round(raw_value * 1.4 * skill_mult))),
	}


static func build_meal_item(
	registry: Object,
	item_factory: Object,
	ingredient_ids: Array[String],
	cooking_level: int
) -> Dictionary:
	var stats: Dictionary = compute_meal_stats(registry, ingredient_ids, cooking_level)
	var ing_names_str: String = ", ".join(stats["ingredient_names"])
	var desc: String = "Cooked from %s (Cooking Lv.%d). Restores +%d Hunger and +%.0f%% Potential." % [
		ing_names_str,
		cooking_level,
		int(stats["nutrition"]),
		float(stats["potential_restore"]),
	]
	return item_factory.create_item(
		registry,
		"meal",
		"",
		String(stats["quality_id"]),
		1,
		cooking_level,
		{
			"variant_id": String(stats["variant_id"]),
			"display_name": String(stats["display_name"]),
			"nutrition": int(stats["nutrition"]),
			"attribute_xp_map": (stats["attribute_xp_map"] as Dictionary).duplicate(true),
			"potential_restore": float(stats["potential_restore"]),
			"ingredients_used": (stats["ingredients_used"] as Array).duplicate(),
			"cooking_skill_used": cooking_level,
			"weight": float(stats["weight"]),
			"value": int(stats["value"]),
			"description": desc,
		}
	)


static func build_preview(
	registry: Object,
	inventory: Object,
	has_cooking_station: bool,
	cooking_level: int,
	ingredient_ids: Array[String]
) -> Dictionary:
	if ingredient_ids.is_empty():
		return {
			"ok": false,
			"reason": "empty_slots",
			"tooltip": "Select 1 to 3 ingredients from your backpack to preview a cooked meal.\n\nCooking Station: %s\nCost: %d Turns | %d Stamina" % [
				"Ready Nearby" if has_cooking_station else "Required Nearby",
				COOK_TURNS,
				COOK_STAMINA_COST,
			],
		}

	var val: Dictionary = validate_ingredients(registry, inventory, ingredient_ids)
	var stats: Dictionary = compute_meal_stats(registry, ingredient_ids, cooking_level)
	var can_cook: bool = has_cooking_station and bool(val.get("ok", false))
	var reason: String = ""
	if not has_cooking_station:
		reason = "missing_station"
	elif not bool(val.get("ok", false)):
		reason = String(val.get("reason", "invalid"))

	var lines: PackedStringArray = PackedStringArray()
	lines.append(String(stats["display_name"]))
	lines.append("Station: Cooking Station [%s]" % ("Ready" if has_cooking_station else "Required Nearby"))
	lines.append("Cost: %d Turns  |  %d Stamina  |  +%.0f Cooking XP" % [
		COOK_TURNS,
		COOK_STAMINA_COST,
		BASE_COOK_XP + float(ingredient_ids.size()) * PER_INGREDIENT_COOK_XP,
	])
	lines.append("Cooking Bonus: Lv.%d (x%.2f nutrition/XP)" % [cooking_level, float(stats["skill_mult"])])
	lines.append("")
	lines.append("Nutrition: +%d Hunger" % int(stats["nutrition"]))
	lines.append("Potential Restore: +%.0f%% (to meal attributes & linked skills)" % float(stats["potential_restore"]))
	lines.append("")
	lines.append("Attribute XP on Eating:")
	var xp_map: Dictionary = stats["attribute_xp_map"]
	for attr_id: String in xp_map.keys():
		lines.append("  +%0.1f %s XP" % [float(xp_map[attr_id]), attr_id.capitalize()])

	return {
		"ok": can_cook,
		"reason": reason,
		"stats": stats,
		"tooltip": "\n".join(lines),
	}


static func _build_meal_name(ingredient_ids: Array[String], ing_names: Array[String], quality_id: String) -> String:
	var dish_type: String = "Dish"
	if ingredient_ids.size() == 1:
		dish_type = "Roast" if ingredient_ids[0] in ["meat", "fish"] else "Snack"
	elif ingredient_ids.size() == 2:
		dish_type = "Stew"
	else:
		dish_type = "Feast"

	var unique_short: Array[String] = []
	for n: String in ing_names:
		var parts: PackedStringArray = n.split(" ")
		var short_n: String = parts[parts.size() - 1]
		if not (short_n in unique_short):
			unique_short.append(short_n)

	var core: String = " & ".join(unique_short)
	var prefix: String = ""
	if quality_id != "normal":
		prefix = quality_id.capitalize() + " "
	return "%s%s %s" % [prefix, core, dish_type]
