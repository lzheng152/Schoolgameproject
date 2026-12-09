class_name FarmingSystem
extends RefCounted

## Headless Farming & Improved Seed Breeding system for Echoes of the Wild.
## Manages planted crop plots, turn/day growth stage progression, harvesting,
## and Farming-skill-scaled seed quality breeding.

const QUALITY_ORDER: Array[String] = ["normal", "fine", "superior", "masterwork"]

var _crops: Dictionary = {}  # Key: Vector2i -> Dictionary plot state


func clear() -> void:
	_crops.clear()


func create_seed(
	registry: Object,
	item_factory: Object,
	crop_id: String,
	count: int = 1,
	quality_id: String = "normal"
) -> Dictionary:
	var crop_def: Dictionary = registry.get_crop(crop_id)
	if crop_def.is_empty():
		return {}

	var qual_def: Dictionary = registry.get_quality(quality_id)
	if qual_def.is_empty():
		qual_def = registry.get_quality("normal")
		quality_id = "normal"

	var tier: int = int(qual_def.get("tier", 0))
	var base_seed_name: String = String(crop_def.get("seed_name", "%s Seed" % String(crop_def.get("display_name", crop_id.capitalize()))))
	var full_name: String = base_seed_name if quality_id == "normal" else "%s %s" % [String(qual_def.get("display_name", quality_id.capitalize())), base_seed_name]
	var value_mult: float = float(qual_def.get("value_mult", 1.0))

	return item_factory.create_item(
		registry,
		"seed",
		"",
		quality_id,
		count,
		1,
		{
			"variant_id": crop_id,
			"crop_id": crop_id,
			"display_name": full_name,
			"quality_tier": tier,
			"yield_bonus": tier,
			"nutrition_bonus": tier * 3,
			"value": maxi(1, int(round(4.0 * value_mult))),
			"description": String(crop_def.get("description", "Plantable crop seed.")),
		}
	)


func get_crop_at(pos: Vector2i) -> Dictionary:
	if not _crops.has(pos):
		return {}
	return (_crops[pos] as Dictionary).duplicate(true)


func get_all_crops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pos: Variant in _crops.keys():
		out.append((_crops[pos] as Dictionary).duplicate(true))
	return out


func is_crop_mature(pos: Vector2i) -> bool:
	if not _crops.has(pos):
		return false
	var plot: Dictionary = _crops[pos]
	return int(plot.get("stage", 0)) >= int(plot.get("max_stage", 3))


func can_plant_at(
	registry: Object,
	tile: Dictionary,
	pos: Vector2i,
	entity_at_pos: Dictionary,
	crop_id: String
) -> Dictionary:
	var crop_def: Dictionary = registry.get_crop(crop_id)
	if crop_def.is_empty():
		return {"ok": false, "reason": "unknown_crop"}
	if _crops.has(pos):
		return {"ok": false, "reason": "already_planted"}
	if not entity_at_pos.is_empty():
		return {"ok": false, "reason": "entity_blocking"}
	var tile_id: String = String(tile.get("tile_id", ""))
	var valid_soils: Array = crop_def.get("valid_soil_tiles", [])
	if tile_id not in valid_soils:
		return {"ok": false, "reason": "invalid_soil", "tile_id": tile_id}
	return {"ok": true}


func plant_crop(
	registry: Object,
	pos: Vector2i,
	crop_id: String,
	quality_id: String,
	planted_day: int,
	planted_turn: int
) -> Dictionary:
	var crop_def: Dictionary = registry.get_crop(crop_id)
	if crop_def.is_empty():
		return {"ok": false, "reason": "unknown_crop"}

	var qual_def: Dictionary = registry.get_quality(quality_id)
	if qual_def.is_empty():
		qual_def = registry.get_quality("normal")
		quality_id = "normal"

	var max_stage: int = maxi(1, int(crop_def.get("growth_stages", 3)))
	var turns_per_stage: int = maxi(1, int(crop_def.get("turns_per_stage", 80)))
	var stage_names: Array = crop_def.get("stage_names", ["Planted", "Sprout", "Growing", "Mature"])
	var stage_name: String = String(stage_names[0]) if not stage_names.is_empty() else "Planted"

	var plot: Dictionary = {
		"pos": pos,
		"crop_id": crop_id,
		"display_name": String(crop_def.get("display_name", crop_id.capitalize())),
		"quality_id": quality_id,
		"quality_name": String(qual_def.get("display_name", "Normal")),
		"quality_tier": int(qual_def.get("tier", 0)),
		"stage": 0,
		"max_stage": max_stage,
		"stage_name": stage_name,
		"growth_turns": 0,
		"turns_per_stage": turns_per_stage,
		"total_turns_required": max_stage * turns_per_stage,
		"planted_day": planted_day,
		"planted_turn": planted_turn,
		"mature": false,
	}
	_crops[pos] = plot
	return {"ok": true, "plot": plot.duplicate(true)}


func advance_turns(registry: Object, amount: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if amount <= 0 or _crops.is_empty():
		return events

	for pos: Variant in _crops.keys():
		var plot: Dictionary = _crops[pos]
		var cur_stage: int = int(plot.get("stage", 0))
		var max_stage: int = int(plot.get("max_stage", 3))
		if cur_stage >= max_stage:
			continue

		var new_growth: int = int(plot.get("growth_turns", 0)) + amount
		var tps: int = maxi(1, int(plot.get("turns_per_stage", 80)))
		var new_stage: int = mini(max_stage, int(floor(float(new_growth) / float(tps))))
		plot["growth_turns"] = new_growth

		if new_stage > cur_stage:
			plot["stage"] = new_stage
			plot["mature"] = new_stage >= max_stage
			var crop_def: Dictionary = registry.get_crop(String(plot.get("crop_id", "")))
			var stage_names: Array = crop_def.get("stage_names", ["Planted", "Sprout", "Growing", "Mature"])
			var sname: String = String(stage_names[mini(new_stage, stage_names.size() - 1)]) if not stage_names.is_empty() else "Stage %d" % new_stage
			plot["stage_name"] = sname
			events.append({
				"pos": plot["pos"],
				"crop_id": String(plot["crop_id"]),
				"display_name": String(plot["display_name"]),
				"quality_id": String(plot["quality_id"]),
				"old_stage": cur_stage,
				"new_stage": new_stage,
				"max_stage": max_stage,
				"stage_name": sname,
				"became_mature": new_stage >= max_stage,
			})

	return events


func get_seed_upgrade_chance(registry: Object, crop_id: String, farming_skill_level: int) -> float:
	var crop_def: Dictionary = registry.get_crop(crop_id)
	if crop_def.is_empty():
		return 0.0
	var base_chance: float = float(crop_def.get("base_upgrade_chance", 0.15))
	var per_lv: float = float(crop_def.get("skill_upgrade_bonus_per_level", 0.05))
	var max_chance: float = float(crop_def.get("max_upgrade_chance", 0.85))
	return clampf(base_chance + float(maxi(0, farming_skill_level - 1)) * per_lv, 0.0, max_chance)


func get_next_quality_id(quality_id: String) -> String:
	var idx: int = QUALITY_ORDER.find(quality_id)
	if idx < 0:
		return "fine"
	if idx + 1 < QUALITY_ORDER.size():
		return QUALITY_ORDER[idx + 1]
	return QUALITY_ORDER[QUALITY_ORDER.size() - 1]


func harvest_crop(
	registry: Object,
	item_factory: Object,
	pos: Vector2i,
	farming_skill_level: int,
	rng: RandomNumberGenerator
) -> Dictionary:
	if not _crops.has(pos):
		return {"ok": false, "reason": "no_crop"}
	var plot: Dictionary = _crops[pos]
	var cur_stage: int = int(plot.get("stage", 0))
	var max_stage: int = int(plot.get("max_stage", 3))
	if cur_stage < max_stage:
		return {
			"ok": false,
			"reason": "not_mature",
			"stage": cur_stage,
			"max_stage": max_stage,
			"stage_name": String(plot.get("stage_name", "Growing")),
		}

	var crop_id: String = String(plot.get("crop_id", ""))
	var crop_def: Dictionary = registry.get_crop(crop_id)
	if crop_def.is_empty():
		return {"ok": false, "reason": "unknown_crop"}

	var planted_quality_id: String = String(plot.get("quality_id", "normal"))
	var quality_tier: int = int(plot.get("quality_tier", 0))

	# Yield scales with planted seed quality tier (+1 per tier above Normal)
	var base_yield: int = maxi(1, int(crop_def.get("base_yield", 2)))
	var yield_count: int = base_yield + quality_tier

	# Produce harvested crop ingredient with quality-scaled nutrition & potential bonus
	var ingredient_id: String = String(crop_def.get("ingredient_id", crop_id))
	var ingredient_item: Dictionary = item_factory.create_ingredient(registry, ingredient_id, yield_count, planted_quality_id)
	var nutrition_bonus: int = quality_tier * 3
	if nutrition_bonus > 0 and not ingredient_item.is_empty():
		ingredient_item["nutrition"] = int(ingredient_item.get("nutrition", 10)) + nutrition_bonus
		ingredient_item["potential_restore"] = float(ingredient_item.get("potential_restore", 6.0)) + float(quality_tier * 2)

	# Roll for improved-quality seed breeding scaled by Farming skill
	var upgrade_chance: float = get_seed_upgrade_chance(registry, crop_id, farming_skill_level)
	var upgrade_roll: float = rng.randf()
	var next_quality_id: String = get_next_quality_id(planted_quality_id)
	var seed_return_count: int = maxi(1, int(crop_def.get("seed_return_count", 1)))
	var seed_upgraded: bool = false
	var result_seed_quality_id: String = planted_quality_id

	if upgrade_roll < upgrade_chance:
		if next_quality_id != planted_quality_id:
			result_seed_quality_id = next_quality_id
			seed_upgraded = true
		else:
			# Already Masterwork: breeding proc grants a bonus Masterwork seed
			seed_return_count += 1
			seed_upgraded = true

	var seed_item: Dictionary = create_seed(registry, item_factory, crop_id, seed_return_count, result_seed_quality_id)
	_crops.erase(pos)

	return {
		"ok": true,
		"pos": pos,
		"crop_id": crop_id,
		"display_name": String(crop_def.get("display_name", crop_id.capitalize())),
		"planted_quality_id": planted_quality_id,
		"quality_tier": quality_tier,
		"ingredient_id": ingredient_id,
		"ingredient_item": ingredient_item,
		"yield_count": yield_count,
		"nutrition_bonus": nutrition_bonus,
		"seed_item": seed_item,
		"seed_count": seed_return_count,
		"seed_upgraded": seed_upgraded,
		"new_seed_quality_id": result_seed_quality_id,
		"upgrade_chance": upgrade_chance,
		"upgrade_roll": upgrade_roll,
		"harvest_xp": float(crop_def.get("harvest_xp", 24.0)),
	}


func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for pos: Variant in _crops.keys():
		var p: Dictionary = (_crops[pos] as Dictionary).duplicate(true)
		var v: Vector2i = p.get("pos", Vector2i.ZERO)
		p["pos_x"] = v.x
		p["pos_y"] = v.y
		p.erase("pos")
		list.append(p)
	return {"crops": list}


func from_dict(data: Dictionary) -> void:
	clear()
	var raw: Variant = data.get("crops", [])
	if raw is Array:
		for entry: Variant in (raw as Array):
			if entry is Dictionary:
				var d: Dictionary = (entry as Dictionary).duplicate(true)
				var pos: Vector2i = Vector2i(int(d.get("pos_x", 0)), int(d.get("pos_y", 0)))
				d.erase("pos_x")
				d.erase("pos_y")
				d["pos"] = pos
				for int_key: String in [
					"quality_tier", "stage", "max_stage", "growth_turns",
					"turns_per_stage", "total_turns_required", "planted_day", "planted_turn",
				]:
					if d.has(int_key):
						d[int_key] = int(d[int_key])
				if d.has("mature"):
					d["mature"] = bool(d["mature"])
				_crops[pos] = d
