extends RefCounted

## Deterministic data-reference integrity suite.
## Catches typos between hardcoded sim ID tables and JSON definitions in data/.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const MerchantSystemScript := preload("res://scripts/sim/MerchantSystem.gd")
const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const AudioManagerScript := preload("res://scripts/ui/AudioManager.gd")


func test_01_merchant_catalog_ids_exist_in_registry(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	reg.load_all()

	for cid: String in MerchantSystemScript.CROP_IDS:
		if reg.get_crop(cid).is_empty():
			return "MerchantSystem.CROP_IDS contains unknown crop '%s'" % cid
	for iid: String in MerchantSystemScript.INGREDIENT_IDS:
		if reg.get_ingredient(iid).is_empty():
			return "MerchantSystem.INGREDIENT_IDS contains unknown ingredient '%s'" % iid
	for gid: String in MerchantSystemScript.GEAR_TYPE_IDS:
		if reg.get_item_type(gid).is_empty():
			return "MerchantSystem.GEAR_TYPE_IDS contains unknown item_type '%s'" % gid
	for sid: String in MerchantSystemScript.SPELLBOOK_IDS:
		if reg.get_item_type(sid).is_empty():
			return "MerchantSystem.SPELLBOOK_IDS contains unknown spellbook '%s'" % sid

	# Verify full 9-item Merchant Stock generates with zero dropped entries across multiple seeds/days
	var session: Object = GameSessionScript.new()
	for s: int in [101, 202, 303]:
		session.start_new_game(s)
		var stock: Array[Dictionary] = session.get_merchant_stock()
		if stock.size() != 9:
			return "Expected exactly 9 Merchant Stock items for seed %d (no silently dropped IDs), got %d" % [s, stock.size()]

	return "OK"


func test_02_enemy_and_companion_data_references_valid(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	reg.load_all()

	for eid_var: Variant in reg.get_enemies().keys():
		var edef: Dictionary = reg.get_enemy(String(eid_var))
		var spath: String = String(edef.get("sprite", ""))
		if not spath.is_empty() and not ResourceLoader.exists(spath):
			return "Enemy '%s' references missing sprite: %s" % [String(eid_var), spath]
		for loot_var: Variant in (edef.get("loot_table", []) as Array):
			if not (loot_var is Dictionary):
				continue
			var loot: Dictionary = loot_var as Dictionary
			if String(loot.get("kind", "item")) == "ingredient":
				var iid: String = String(loot.get("ingredient_id", ""))
				if reg.get_ingredient(iid).is_empty():
					return "Enemy '%s' loot_table references unknown ingredient '%s'" % [String(eid_var), iid]
			else:
				var btid: String = String(loot.get("base_type_id", ""))
				if reg.get_item_type(btid).is_empty():
					return "Enemy '%s' loot_table references unknown item_type '%s'" % [String(eid_var), btid]

	for cid_var: Variant in reg.get_companions().keys():
		var cdef: Dictionary = reg.get_companion(String(cid_var))
		var cpath: String = String(cdef.get("sprite", ""))
		if not cpath.is_empty() and not ResourceLoader.exists(cpath):
			return "Companion '%s' references missing sprite: %s" % [String(cid_var), cpath]

	return "OK"


func test_03_all_audio_sfx_files_exist(_tree: SceneTree) -> String:
	var required_new: Array[String] = [
		"coin", "dismantle", "spell_cast", "spell_heal",
		"spell_blink", "bow_shot", "throw_knife", "party_bond",
	]
	for key: String in required_new:
		if not AudioManagerScript.SFX_PATHS.has(key):
			return "AudioManager.SFX_PATHS missing dedicated SFX '%s'" % key
	for sfx_key: Variant in AudioManagerScript.SFX_PATHS.keys():
		var path: String = String(AudioManagerScript.SFX_PATHS[sfx_key])
		if not FileAccess.file_exists(path):
			return "AudioManager SFX '%s' file missing on disk: %s" % [String(sfx_key), path]
	return "OK"


func test_04_dungeon_catalog_and_tile_textures_valid(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	if not reg.load_all():
		return "DataRegistry.load_all() failed"

	for tid_var: Variant in reg.get_tiles().keys():
		var tdef: Dictionary = reg.get_tile_def(String(tid_var))
		var tpath: String = String(tdef.get("texture", ""))
		if not tpath.is_empty() and not ResourceLoader.exists(tpath):
			return "Tile '%s' references missing texture: %s" % [String(tid_var), tpath]

	var dungeons: Dictionary = reg.get_dungeons()
	if dungeons.is_empty():
		return "Dungeons catalog is empty"
	for did_var: Variant in dungeons.keys():
		var ddef: Dictionary = reg.get_dungeon(String(did_var))
		var reward_table_id: String = String(ddef.get("reward_table_id", ""))
		if reward_table_id.is_empty():
			return "Dungeon '%s' is missing reward_table_id" % String(did_var)
		var raw_tables: Dictionary = reg.get_reward_tables()
		if not raw_tables.has(reward_table_id):
			return "Dungeon '%s' references unknown reward_table_id '%s'" % [String(did_var), reward_table_id]
		var resolved_sets: Array[String] = reg.get_reward_table_class_sets(reward_table_id)
		var raw_list: Array = raw_tables.get(reward_table_id, []) as Array
		if resolved_sets.is_empty() or resolved_sets.size() != raw_list.size():
			return "Dungeon '%s' reward_table_id '%s' has unresolved class set entries" % [String(did_var), reward_table_id]
		var floors_var: Variant = ddef.get("floors", [])
		if not (floors_var is Array) or (floors_var as Array).is_empty():
			return "Dungeon '%s' has no floors" % String(did_var)
		for f_var: Variant in (floors_var as Array):
			if not (f_var is Dictionary):
				return "Dungeon '%s' contains non-Dictionary floor" % String(did_var)
			var f: Dictionary = f_var as Dictionary
			var biome_id: String = String(f.get("biome", ""))
			if reg.get_biome(biome_id).is_empty():
				return "Dungeon '%s' depth %d references unknown biome '%s'" % [String(did_var), int(f.get("depth", 0)), biome_id]
			for eid_var: Variant in (f.get("enemy_pool", []) as Array):
				var eid: String = String(eid_var)
				if reg.get_enemy(eid).is_empty():
					return "Dungeon '%s' depth %d references unknown enemy '%s'" % [String(did_var), int(f.get("depth", 0)), eid]
			for mat_var: Variant in (f.get("ore_veins", []) as Array):
				var mat: String = String(mat_var)
				if reg.get_material(mat).is_empty():
					return "Dungeon '%s' depth %d references unknown ore material '%s'" % [String(did_var), int(f.get("depth", 0)), mat]
			var boss_id: String = String(f.get("boss_id", ""))
			if not boss_id.is_empty() and reg.get_enemy(boss_id).is_empty():
				return "Dungeon '%s' depth %d references unknown boss_id '%s'" % [String(did_var), int(f.get("depth", 0)), boss_id]
	return "OK"


func test_05_class_set_catalog_references_valid(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	if not reg.load_all():
		return "DataRegistry.load_all() failed"

	var expected_classes: Array[String] = ["warrior", "rogue", "ranger", "mage", "executioner"]
	var class_sets: Dictionary = reg.get_class_sets()
	if class_sets.size() < expected_classes.size():
		return "Expected at least %d class sets, got %d" % [expected_classes.size(), class_sets.size()]

	for cid: String in expected_classes:
		var cset: Dictionary = reg.get_class_set(cid)
		if cset.is_empty():
			return "Missing class set for class '%s'" % cid
		if reg.get_class_def(cid).is_empty():
			return "Class set '%s' references unknown class" % cid
		if String(cset.get("display_name", "")).is_empty():
			return "Class set '%s' missing display_name" % cid
		var items_var: Variant = cset.get("items", [])
		if not (items_var is Array) or (items_var as Array).size() < 3:
			return "Class set '%s' must define at least 3 items" % cid
		for item_var: Variant in (items_var as Array):
			if not (item_var is Dictionary):
				return "Class set '%s' contains non-Dictionary item" % cid
			var item_spec: Dictionary = item_var as Dictionary
			if bool(item_spec.get("random_spellbook", false)):
				var pool_var: Variant = item_spec.get("pool", [])
				if not (pool_var is Array) or (pool_var as Array).is_empty():
					return "Class set '%s' random_spellbook missing pool" % cid
				for sb_var: Variant in (pool_var as Array):
					var sbid: String = String(sb_var)
					if reg.get_item_type(sbid).is_empty():
						return "Class set '%s' references unknown spellbook '%s'" % [cid, sbid]
			else:
				var itid: String = String(item_spec.get("item_type_id", ""))
				var mat_id: String = String(item_spec.get("material_id", ""))
				var qual_id: String = String(item_spec.get("quality_id", ""))
				if reg.get_item_type(itid).is_empty():
					return "Class set '%s' references unknown item_type '%s'" % [cid, itid]
				if not mat_id.is_empty() and reg.get_material(mat_id).is_empty():
					return "Class set '%s' references unknown material '%s'" % [cid, mat_id]
				if not qual_id.is_empty() and reg.get_quality(qual_id).is_empty():
					return "Class set '%s' references unknown quality '%s'" % [cid, qual_id]

	return "OK"
