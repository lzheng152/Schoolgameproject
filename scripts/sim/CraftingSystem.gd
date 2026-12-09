class_name CraftingSystem
extends RefCounted

## Headless crafting simulation module for Echoes of the Wild.
## Handles recipe validation across 5 crafting stations + hand-crafting,
## material input resolution, Crafting-skill quality rolling, and UI previews.

const DEFAULT_CRAFT_TURNS: int = 5
const DEFAULT_CRAFT_STAMINA: int = 3
const DEFAULT_CRAFT_XP: float = 18.0

const STATION_ORDER: Array[String] = [
	"hand",
	"workbench",
	"sawmill",
	"furnace",
	"anvil",
	"cooking_station",
]

const STATION_DISPLAY_NAMES: Dictionary = {
	"hand": "Hand-Craft",
	"workbench": "Workbench",
	"sawmill": "Sawmill",
	"furnace": "Furnace",
	"anvil": "Anvil",
	"cooking_station": "Cooking Station",
}


static func get_station_display_name(station_id: String) -> String:
	return String(STATION_DISPLAY_NAMES.get(station_id, station_id.capitalize()))


static func resolve_material(recipe: Dictionary, requested_material: String) -> String:
	var allowed: Array = recipe.get("allowed_materials", [])
	if not requested_material.is_empty() and requested_material in allowed:
		return requested_material
	var def_mat: String = String(recipe.get("default_material", ""))
	if not def_mat.is_empty() and def_mat in allowed:
		return def_mat
	if not allowed.is_empty():
		return String(allowed[0])
	return "wood"


static func resolve_recipe_inputs(recipe: Dictionary, material_id: String) -> Array[Dictionary]:
	var raw_inputs: Array = []
	var mat_inputs: Variant = recipe.get("material_inputs", {})
	if mat_inputs is Dictionary and (mat_inputs as Dictionary).has(material_id):
		var override_list: Variant = (mat_inputs as Dictionary)[material_id]
		if override_list is Array:
			raw_inputs = override_list as Array
	if raw_inputs.is_empty():
		var base_list: Variant = recipe.get("inputs", [])
		if base_list is Array:
			raw_inputs = base_list as Array

	var resolved: Array[Dictionary] = []
	for entry: Variant in raw_inputs:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var mat: String = String(d.get("material_id", ""))
		if mat == "$selected":
			mat = material_id
		resolved.append({
			"base_type_id": String(d.get("base_type_id", "")),
			"material_id": mat,
			"variant_id": String(d.get("variant_id", "")),
			"count": maxi(1, int(d.get("count", 1))),
		})
	return resolved


static func get_quality_chances(crafting_level: int) -> Dictionary:
	var lv_bonus: int = maxi(0, crafting_level - 1)
	var masterwork: float = clampf(0.01 + float(lv_bonus) * 0.025, 0.01, 0.35)
	var superior: float = clampf(0.04 + float(lv_bonus) * 0.04, 0.04, 0.35)
	var fine: float = clampf(0.20 + float(lv_bonus) * 0.02, 0.20, 0.30)
	var total_non_normal: float = masterwork + superior + fine
	if total_non_normal > 0.95:
		var scale: float = 0.95 / total_non_normal
		masterwork *= scale
		superior *= scale
		fine *= scale
	var normal: float = maxf(0.0, 1.0 - (masterwork + superior + fine))
	return {
		"normal": normal,
		"fine": fine,
		"superior": superior,
		"masterwork": masterwork,
	}


static func roll_quality(rng: RandomNumberGenerator, crafting_level: int) -> Dictionary:
	var chances: Dictionary = get_quality_chances(crafting_level)
	var r: float = rng.randf()
	var mw: float = float(chances["masterwork"])
	var sup: float = float(chances["superior"])
	var fine: float = float(chances["fine"])
	var qid: String = "normal"
	if r < mw:
		qid = "masterwork"
	elif r < mw + sup:
		qid = "superior"
	elif r < mw + sup + fine:
		qid = "fine"
	return {
		"quality_id": qid,
		"roll": r,
		"roll_pct": int(round(r * 100.0)),
		"chances": chances,
	}


static func check_can_craft(
	registry: Object,
	inventory: Object,
	nearby_stations: Array[String],
	recipe_id: String,
	material_id: String = ""
) -> Dictionary:
	var recipe: Dictionary = registry.get_recipe(recipe_id)
	if recipe.is_empty():
		return {"ok": false, "reason": "unknown_recipe"}

	var allowed: Array = recipe.get("allowed_materials", [])
	var chosen_mat: String = resolve_material(recipe, material_id)
	if not material_id.is_empty() and not (material_id in allowed):
		return {"ok": false, "reason": "invalid_material", "material_id": material_id}

	var req_station: String = String(recipe.get("station", "hand"))
	var station_ok: bool = (req_station == "hand" or req_station.is_empty() or req_station in nearby_stations)

	var inputs: Array[Dictionary] = resolve_recipe_inputs(recipe, chosen_mat)
	var inputs_status: Array[Dictionary] = []
	var has_all_inputs: bool = true
	for inp: Dictionary in inputs:
		var btype: String = String(inp["base_type_id"])
		var mat: String = String(inp["material_id"])
		var var_id: String = String(inp["variant_id"])
		var need: int = int(inp["count"])
		var have: int = inventory.get_item_count(btype, mat, var_id)
		var enough: bool = have >= need
		if not enough:
			has_all_inputs = false
		inputs_status.append({
			"base_type_id": btype,
			"material_id": mat,
			"variant_id": var_id,
			"need": need,
			"have": have,
			"enough": enough,
			"label": _format_input_label(registry, btype, mat, var_id),
		})

	if not station_ok:
		return {
			"ok": false,
			"reason": "missing_station",
			"required_station": req_station,
			"material_id": chosen_mat,
			"inputs_status": inputs_status,
			"recipe": recipe,
		}

	if not has_all_inputs:
		return {
			"ok": false,
			"reason": "missing_materials",
			"required_station": req_station,
			"material_id": chosen_mat,
			"inputs_status": inputs_status,
			"recipe": recipe,
		}

	return {
		"ok": true,
		"reason": "",
		"required_station": req_station,
		"material_id": chosen_mat,
		"inputs_status": inputs_status,
		"recipe": recipe,
	}


static func build_preview(
	registry: Object,
	item_factory: Object,
	inventory: Object,
	nearby_stations: Array[String],
	crafting_level: int,
	recipe_id: String,
	material_id: String = ""
) -> Dictionary:
	var check: Dictionary = check_can_craft(registry, inventory, nearby_stations, recipe_id, material_id)
	var recipe: Dictionary = check.get("recipe", registry.get_recipe(recipe_id))
	if recipe.is_empty():
		return {"ok": false, "reason": "unknown_recipe", "tooltip": "Unknown recipe."}

	var chosen_mat: String = String(check.get("material_id", resolve_material(recipe, material_id)))
	var out_type: String = String(recipe.get("output_type_id", ""))
	var out_count: int = maxi(1, int(recipe.get("output_count", 1)))
	var sample_item: Dictionary = item_factory.create_item(
		registry,
		out_type,
		chosen_mat,
		"normal",
		out_count,
		crafting_level
	)
	var rolls_qual: bool = bool(recipe.get("rolls_quality", false))
	var chances: Dictionary = get_quality_chances(crafting_level)

	var lines: PackedStringArray = PackedStringArray()
	lines.append("%s (%s)" % [String(recipe.get("display_name", recipe_id)), get_station_display_name(String(recipe.get("station", "hand")))])
	var req_station: String = String(recipe.get("station", "hand"))
	var st_ok: bool = (req_station == "hand" or req_station.is_empty() or req_station in nearby_stations)
	lines.append("Station: %s [%s]" % [get_station_display_name(req_station), "Ready" if st_ok else "Required Nearby"])
	lines.append("Cost: %d Turns  |  %d Stamina  |  +%.0f Crafting XP" % [
		int(recipe.get("turns", DEFAULT_CRAFT_TURNS)),
		int(recipe.get("stamina_cost", DEFAULT_CRAFT_STAMINA)),
		float(recipe.get("base_xp", DEFAULT_CRAFT_XP)),
	])
	lines.append("")
	lines.append("Ingredients Required:")
	for inp: Dictionary in check.get("inputs_status", []):
		var mark: String = "[OK]" if bool(inp["enough"]) else "[NEED]"
		lines.append("  %s %s: %d / %d" % [mark, String(inp["label"]), int(inp["have"]), int(inp["need"])])

	if not sample_item.is_empty():
		lines.append("")
		lines.append("Output Preview (Normal, Crafting Lv.%d):" % crafting_level)
		lines.append("  %s%s" % [String(sample_item.get("display_name", "")), " x%d" % out_count if out_count > 1 else ""])
		if not String(sample_item.get("equip_slot", "")).is_empty():
			var dice_txt: String = String(sample_item.get("dice_str", ""))
			var stat_parts: PackedStringArray = PackedStringArray()
			stat_parts.append("Power %d" % int(sample_item.get("power", 0)))
			if not dice_txt.is_empty():
				stat_parts.append("Dice %s" % dice_txt)
			stat_parts.append("DV %+d" % int(sample_item.get("dv", 0)))
			stat_parts.append("PV %+d" % int(sample_item.get("pv", 0)))
			stat_parts.append("Pen %d" % int(sample_item.get("pen", 0)))
			lines.append("  " + " | ".join(stat_parts))
			lines.append("  Durability: %d  |  Weight: %.2f kg" % [int(sample_item.get("max_durability", 0)), float(sample_item.get("weight", 0.0))])
		else:
			lines.append("  Weight: %.2f kg each  |  Value: %d g" % [float(sample_item.get("weight", 0.0)), int(sample_item.get("value", 0))])

	if rolls_qual:
		lines.append("")
		lines.append("Quality Roll Chances (Crafting Lv.%d):" % crafting_level)
		lines.append("  Normal %.0f%% | Fine %.0f%% | Superior %.0f%% | Masterwork %.0f%%" % [
			float(chances["normal"]) * 100.0,
			float(chances["fine"]) * 100.0,
			float(chances["superior"]) * 100.0,
			float(chances["masterwork"]) * 100.0,
		])

	var desc: String = String(recipe.get("description", ""))
	if not desc.is_empty():
		lines.append("")
		lines.append(desc)

	return {
		"ok": bool(check["ok"]),
		"reason": String(check.get("reason", "")),
		"material_id": chosen_mat,
		"inputs_status": check.get("inputs_status", []),
		"sample_item": sample_item,
		"quality_chances": chances,
		"tooltip": "\n".join(lines),
	}


static func _format_input_label(registry: Object, base_type_id: String, material_id: String, variant_id: String) -> String:
	if base_type_id == "ingredient" and not variant_id.is_empty():
		var ing: Dictionary = registry.get_ingredient(variant_id)
		return String(ing.get("display_name", variant_id.capitalize()))
	var type_def: Dictionary = registry.get_item_type(base_type_id)
	var type_name: String = String(type_def.get("display_name", base_type_id.capitalize()))
	if not material_id.is_empty():
		var mat_def: Dictionary = registry.get_material(material_id)
		var mat_name: String = String(mat_def.get("display_name", material_id.capitalize()))
		if base_type_id == "ingot" and material_id == "wood":
			return "Wood Plank"
		return "%s %s" % [mat_name, type_name]
	return type_name
