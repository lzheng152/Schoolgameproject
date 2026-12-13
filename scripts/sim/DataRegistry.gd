class_name DataRegistry
extends RefCounted

## Central read-only JSON data registry for Echoes of the Wild.

const DATA_FILES: Dictionary = {
	"biomes": "res://data/biomes.json",
	"tiles": "res://data/tiles.json",
	"attributes": "res://data/attributes.json",
	"skills": "res://data/skills.json",
	"materials": "res://data/materials.json",
	"item_types": "res://data/item_types.json",
	"qualities": "res://data/qualities.json",
	"ingredients": "res://data/ingredients.json",
	"recipes": "res://data/recipes.json",
	"enemies": "res://data/enemies.json",
	"crops": "res://data/crops.json",
	"structures": "res://data/structures.json",
	"companions": "res://data/companions.json",
	"races": "res://data/races.json",
	"classes": "res://data/classes.json",
	"spells": "res://data/spells.json",
	"dungeons": "res://data/dungeons.json",
	"class_sets": "res://data/class_sets.json",
}

var _biomes: Dictionary = {}
var _tiles: Dictionary = {}
var _attributes: Dictionary = {}
var _skills: Dictionary = {}
var _materials: Dictionary = {}
var _item_types: Dictionary = {}
var _qualities: Dictionary = {}
var _ingredients: Dictionary = {}
var _recipes: Dictionary = {}
var _enemies: Dictionary = {}
var _crops: Dictionary = {}
var _structures: Dictionary = {}
var _companions: Dictionary = {}
var _races: Dictionary = {}
var _classes: Dictionary = {}
var _spells: Dictionary = {}
var _dungeons: Dictionary = {}
var _class_sets: Dictionary = {}
var _reward_tables: Dictionary = {}
var _feats: Dictionary = {}
var _loaded: bool = false


func load_all() -> bool:
	_biomes = _load_indexed_table(DATA_FILES["biomes"], "biomes")
	_tiles = _load_indexed_table(DATA_FILES["tiles"], "tiles")
	_attributes = _load_indexed_table(DATA_FILES["attributes"], "attributes")
	_skills = _load_indexed_table(DATA_FILES["skills"], "skills")
	_materials = _load_indexed_table(DATA_FILES["materials"], "materials")
	_item_types = _load_indexed_table(DATA_FILES["item_types"], "item_types")
	_qualities = _load_indexed_table(DATA_FILES["qualities"], "qualities")
	_ingredients = _load_indexed_table(DATA_FILES["ingredients"], "ingredients")
	_recipes = _load_indexed_table(DATA_FILES["recipes"], "recipes")
	_enemies = _load_indexed_table(DATA_FILES["enemies"], "enemies")
	_crops = _load_indexed_table(DATA_FILES["crops"], "crops")
	_structures = _load_indexed_table(DATA_FILES["structures"], "structures")
	_companions = _load_indexed_table(DATA_FILES["companions"], "companions")
	_races = _load_indexed_table(DATA_FILES["races"], "races")
	_classes = _load_indexed_table(DATA_FILES["classes"], "classes")
	_spells = _load_indexed_table(DATA_FILES["spells"], "spells")
	_dungeons = _load_indexed_table(DATA_FILES["dungeons"], "dungeons")
	_class_sets = _load_indexed_table(DATA_FILES["class_sets"], "class_sets")
	_reward_tables = _load_reward_tables(DATA_FILES["class_sets"])
	_index_feats_from_catalogs()
	_loaded = (
		not _biomes.is_empty()
		and not _tiles.is_empty()
		and not _attributes.is_empty()
		and not _skills.is_empty()
		and not _materials.is_empty()
		and not _item_types.is_empty()
		and not _qualities.is_empty()
		and not _ingredients.is_empty()
		and not _recipes.is_empty()
		and not _enemies.is_empty()
		and not _crops.is_empty()
		and not _structures.is_empty()
		and not _companions.is_empty()
		and not _races.is_empty()
		and not _classes.is_empty()
		and not _spells.is_empty()
		and not _dungeons.is_empty()
		and not _class_sets.is_empty()
	)
	return _loaded


func is_loaded() -> bool:
	return _loaded


func get_biomes() -> Dictionary:
	return _biomes.duplicate(true)


func get_biome(biome_id: String) -> Dictionary:
	return _biomes.get(biome_id, {}).duplicate(true)


func get_tiles() -> Dictionary:
	return _tiles.duplicate(true)


func get_tile_def(tile_id: String) -> Dictionary:
	return _tiles.get(tile_id, {}).duplicate(true)


func is_tile_walkable(tile_id: String) -> bool:
	var def: Dictionary = _tiles.get(tile_id, {})
	return bool(def.get("walkable", false))


func get_attributes() -> Dictionary:
	return _attributes.duplicate(true)


func get_skills() -> Dictionary:
	return _skills.duplicate(true)


func get_materials() -> Dictionary:
	return _materials.duplicate(true)


func get_material(material_id: String) -> Dictionary:
	return _materials.get(material_id, {}).duplicate(true)


func get_item_types() -> Dictionary:
	return _item_types.duplicate(true)


func get_item_type(item_type_id: String) -> Dictionary:
	return _item_types.get(item_type_id, {}).duplicate(true)


func get_qualities() -> Dictionary:
	return _qualities.duplicate(true)


func get_quality(quality_id: String) -> Dictionary:
	return _qualities.get(quality_id, {}).duplicate(true)


func get_ingredients() -> Dictionary:
	return _ingredients.duplicate(true)


func get_ingredient(ingredient_id: String) -> Dictionary:
	return _ingredients.get(ingredient_id, {}).duplicate(true)


func get_recipes() -> Dictionary:
	return _recipes.duplicate(true)


func get_recipe(recipe_id: String) -> Dictionary:
	return _recipes.get(recipe_id, {}).duplicate(true)


func get_enemies() -> Dictionary:
	return _enemies.duplicate(true)


func get_enemy(enemy_id: String) -> Dictionary:
	return _enemies.get(enemy_id, {}).duplicate(true)


func get_crops() -> Dictionary:
	return _crops.duplicate(true)


func get_crop(crop_id: String) -> Dictionary:
	return _crops.get(crop_id, {}).duplicate(true)


func get_structures() -> Dictionary:
	return _structures.duplicate(true)


func get_structure_def(structure_id: String) -> Dictionary:
	return _structures.get(structure_id, {}).duplicate(true)


func get_companions() -> Dictionary:
	return _companions.duplicate(true)


func get_companion(companion_id: String) -> Dictionary:
	return _companions.get(companion_id, {}).duplicate(true)


func get_races() -> Dictionary:
	return _races.duplicate(true)


func get_race(race_id: String) -> Dictionary:
	return _races.get(race_id, {}).duplicate(true)


func get_classes() -> Dictionary:
	return _classes.duplicate(true)


func get_class_def(class_id: String) -> Dictionary:
	return _classes.get(class_id, {}).duplicate(true)


func get_feats() -> Dictionary:
	return _feats.duplicate(true)


func get_feat_def(feat_id: String) -> Dictionary:
	return _feats.get(feat_id, {}).duplicate(true)


func get_spells() -> Dictionary:
	return _spells.duplicate(true)


func get_spell(spell_id: String) -> Dictionary:
	return _spells.get(spell_id, {}).duplicate(true)


func get_dungeons() -> Dictionary:
	return _dungeons.duplicate(true)


func get_dungeon(dungeon_id: String) -> Dictionary:
	return _dungeons.get(dungeon_id, {}).duplicate(true)


func get_class_sets() -> Dictionary:
	return _class_sets.duplicate(true)


func get_class_set(class_id: String) -> Dictionary:
	return _class_sets.get(class_id, {}).duplicate(true)


func get_reward_tables() -> Dictionary:
	return _reward_tables.duplicate(true)


func get_reward_table_class_sets(reward_table_id: String) -> Array[String]:
	var out: Array[String] = []
	var raw_var: Variant = _reward_tables.get(reward_table_id, [])
	if raw_var is Array:
		for cid_var: Variant in (raw_var as Array):
			var cid: String = String(cid_var)
			if not cid.is_empty() and _class_sets.has(cid):
				out.append(cid)
	return out


func get_dungeon_floor(dungeon_id: String, depth: int) -> Dictionary:
	var dungeon: Dictionary = _dungeons.get(dungeon_id, {}) as Dictionary
	if dungeon.is_empty():
		return {}
	var floors_var: Variant = dungeon.get("floors", [])
	if floors_var is Array:
		for f_var: Variant in (floors_var as Array):
			if f_var is Dictionary and int((f_var as Dictionary).get("depth", 0)) == depth:
				return (f_var as Dictionary).duplicate(true)
	return {}


func _index_feats_from_catalogs() -> void:
	_feats.clear()
	for source_table: Dictionary in [_races, _classes]:
		for entry_var: Variant in source_table.values():
			if not (entry_var is Dictionary):
				continue
			var feats_var: Variant = (entry_var as Dictionary).get("feats", [])
			if not (feats_var is Array):
				continue
			for feat_var: Variant in (feats_var as Array):
				if feat_var is Dictionary and (feat_var as Dictionary).has("id"):
					var fdict: Dictionary = (feat_var as Dictionary).duplicate(true)
					_feats[String(fdict["id"])] = fdict


func _load_indexed_table(path: String, root_key: String) -> Dictionary:
	var result: Dictionary = {}
	if not FileAccess.file_exists(path):
		push_error("DataRegistry: Missing JSON file '%s'" % path)
		return result
	var raw_text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("DataRegistry: Invalid JSON object in '%s'" % path)
		return result
	var entries: Variant = (parsed as Dictionary).get(root_key, [])
	if not (entries is Array):
		push_error("DataRegistry: Missing array '%s' in '%s'" % [root_key, path])
		return result
	for entry: Variant in entries:
		if entry is Dictionary and (entry as Dictionary).has("id"):
			var entry_dict: Dictionary = entry as Dictionary
			result[String(entry_dict["id"])] = entry_dict
	return result


func _load_reward_tables(path: String) -> Dictionary:
	var result: Dictionary = {}
	if not FileAccess.file_exists(path):
		return result
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return result
	var raw_tables: Variant = (parsed as Dictionary).get("reward_tables", {})
	if raw_tables is Dictionary:
		for table_key: Variant in (raw_tables as Dictionary).keys():
			var raw_list: Variant = (raw_tables as Dictionary)[table_key]
			var ids: Array[String] = []
			if raw_list is Array:
				for cid_var: Variant in (raw_list as Array):
					var cid: String = String(cid_var)
					if not cid.is_empty():
						ids.append(cid)
			result[String(table_key)] = ids
	return result
