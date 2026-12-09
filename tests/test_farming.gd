extends RefCounted

## Behavioral tests for Farming & Improved Seed Breeding (Ticket #6)
## at the GameSession simulation facade seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func test_01_crops_json_registry_and_seed_quality_creation(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	var reg: Object = session.get_registry()
	var crops: Dictionary = reg.get_crops()
	if crops.size() != 3:
		return "Expected 3 farmable crops in DataRegistry, got %d" % crops.size()

	for crop_id: String in ["wheat", "carrot", "berry_bush"]:
		if not crops.has(crop_id):
			return "Missing crop definition '%s' in data/crops.json" % crop_id
		var cdef: Dictionary = reg.get_crop(crop_id)
		if int(cdef.get("growth_stages", 0)) < 3:
			return "Crop '%s' must define at least 3 growth_stages" % crop_id
		if int(cdef.get("turns_per_stage", 0)) <= 0:
			return "Crop '%s' must define positive turns_per_stage" % crop_id
		if int(cdef.get("base_yield", 0)) <= 0:
			return "Crop '%s' must define positive base_yield" % crop_id
		if float(cdef.get("base_upgrade_chance", 0.0)) <= 0.0:
			return "Crop '%s' must define positive base_upgrade_chance" % crop_id
		if String(cdef.get("ingredient_id", "")).is_empty():
			return "Crop '%s' must map to a valid ingredient_id" % crop_id
		var ing_def: Dictionary = reg.get_ingredient(String(cdef["ingredient_id"]))
		if ing_def.is_empty():
			return "Crop '%s' ingredient_id '%s' not found in ingredients.json" % [crop_id, String(cdef["ingredient_id"])]

	# Starter inventory should include starter seeds for all 3 crops
	if int(session.get_item_count("seed", "", "wheat")) < 1:
		return "Expected starter inventory to contain Wheat Seeds"
	if int(session.get_item_count("seed", "", "carrot")) < 1:
		return "Expected starter inventory to contain Carrot Seeds"
	if int(session.get_item_count("seed", "", "berry_bush")) < 1:
		return "Expected starter inventory to contain Berry Bush Seeds"

	# Quality-tiered seeds must persist their quality tier separately in inventory
	var normal_seed: Dictionary = session.create_seed("wheat", 2, "normal")
	var fine_seed: Dictionary = session.create_seed("wheat", 1, "fine")
	var superior_seed: Dictionary = session.create_seed("wheat", 1, "superior")
	if String(normal_seed.get("display_name", "")) != "Wheat Seed":
		return "Expected Normal wheat seed name 'Wheat Seed', got '%s'" % String(normal_seed.get("display_name", ""))
	if String(fine_seed.get("display_name", "")) != "Fine Wheat Seed":
		return "Expected Fine wheat seed name 'Fine Wheat Seed', got '%s'" % String(fine_seed.get("display_name", ""))
	if String(superior_seed.get("quality_id", "")) != "superior":
		return "Expected Superior wheat seed quality_id == 'superior'"

	session.add_item_to_inventory(fine_seed)
	session.add_item_to_inventory(superior_seed)
	var wheat_seed_stacks: Array[Dictionary] = []
	for it: Dictionary in session.get_inventory_items():
		if String(it.get("base_type_id", "")) == "seed" and String(it.get("variant_id", "")) == "wheat":
			wheat_seed_stacks.append(it)
	if wheat_seed_stacks.size() != 3:
		return "Expected Normal, Fine, and Superior Wheat Seeds to occupy 3 distinct stacks, got %d" % wheat_seed_stacks.size()

	return "OK"


func _find_tile_pos(session: Object, target_tile_id: String, exclude: Array[Vector2i] = []) -> Vector2i:
	var map_size: Vector2i = session.get_map_size()
	for y: int in range(1, map_size.y - 1):
		for x: int in range(1, map_size.x - 1):
			var pos: Vector2i = Vector2i(x, y)
			if pos in exclude:
				continue
			var tile: Dictionary = session.get_tile(pos)
			if String(tile.get("tile_id", "")) == target_tile_id and session.get_entity_at(pos).is_empty():
				return pos
	return Vector2i(-1, -1)


func test_02_planting_validation_and_multi_day_growth_stages(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# 1. Invalid soil rejection: Camp Mat and Highland Stone cannot be planted on
	var camp_pos: Vector2i = session.get_camp_mat_pos()
	session.set_player_pos_for_test(camp_pos)
	var bad_camp: Dictionary = session.plant_seed_by_crop("wheat", camp_pos)
	if bool(bad_camp.get("ok", true)) or String(bad_camp.get("reason", "")) != "invalid_soil":
		return "Expected planting on camp_mat to fail with 'invalid_soil', got %s" % str(bad_camp)

	var rock_ground: Vector2i = _find_tile_pos(session, "highland_ground")
	if rock_ground.x < 0:
		return "Could not find highland_ground tile on seed 12345"
	session.set_player_pos_for_test(rock_ground)
	var bad_rock: Dictionary = session.plant_seed_by_crop("wheat", rock_ground)
	if bool(bad_rock.get("ok", true)) or String(bad_rock.get("reason", "")) != "invalid_soil":
		return "Expected planting on highland_ground to fail with 'invalid_soil', got %s" % str(bad_rock)

	# 2. Plant all 3 crops on valid homestead_dirt tiles
	var p_wheat: Vector2i = _find_tile_pos(session, "homestead_dirt")
	var p_carrot: Vector2i = _find_tile_pos(session, "homestead_dirt", [p_wheat])
	var p_berry: Vector2i = _find_tile_pos(session, "homestead_dirt", [p_wheat, p_carrot])
	if p_wheat.x < 0 or p_carrot.x < 0 or p_berry.x < 0:
		return "Could not find 3 free homestead_dirt tiles"

	var wheat_seeds_before: int = int(session.get_item_count("seed", "", "wheat"))
	session.set_player_pos_for_test(p_wheat)
	var r_wheat: Dictionary = session.plant_seed_by_crop("wheat", p_wheat)
	if not bool(r_wheat.get("ok", false)):
		return "Expected planting Wheat on homestead_dirt to succeed, got %s" % str(r_wheat)
	if int(session.get_item_count("seed", "", "wheat")) != wheat_seeds_before - 1:
		return "Planting Wheat must consume 1 Wheat Seed"

	# Double-planting on same tile must fail with 'already_planted'
	var dup: Dictionary = session.plant_seed_by_crop("wheat", p_wheat)
	if bool(dup.get("ok", true)) or String(dup.get("reason", "")) != "already_planted":
		return "Expected double-planting on same tile to fail with 'already_planted', got %s" % str(dup)

	# Immature harvest must fail with 'not_mature'
	var early_harvest: Dictionary = session.harvest_crop_at(p_wheat)
	if bool(early_harvest.get("ok", true)) or String(early_harvest.get("reason", "")) != "not_mature":
		return "Expected harvesting stage-0 crop to fail with 'not_mature', got %s" % str(early_harvest)

	session.set_player_pos_for_test(p_carrot)
	var r_carrot: Dictionary = session.plant_seed_by_crop("carrot", p_carrot)
	if not bool(r_carrot.get("ok", false)):
		return "Expected planting Carrot to succeed, got %s" % str(r_carrot)

	session.set_player_pos_for_test(p_berry)
	var r_berry: Dictionary = session.plant_seed_by_crop("berry_bush", p_berry)
	if not bool(r_berry.get("ok", false)):
		return "Expected planting Berry Bush to succeed, got %s" % str(r_berry)

	# 3. Advance 1 full day (240 turns via camp sleep/waits) -> Wheat matures (stage 3), Carrot at stage 1, Berry Bush at stage 1
	session.set_player_pos_for_test(camp_pos)
	session.sleep_at_camp()  # +100t
	session.sleep_at_camp()  # +200t
	for _i: int in range(40):
		session.restore_hunger(10.0)
		session.wait_turn()

	var wheat_d2: Dictionary = session.get_crop_at(p_wheat)
	var carrot_d2: Dictionary = session.get_crop_at(p_carrot)
	var berry_d2: Dictionary = session.get_crop_at(p_berry)
	if not bool(wheat_d2.get("mature", false)) or int(wheat_d2.get("stage", 0)) != 3:
		return "Expected Wheat to be Mature (stage 3) after 240+ turns, got %s" % str(wheat_d2)
	if int(carrot_d2.get("stage", 0)) < 1 or bool(carrot_d2.get("mature", false)):
		return "Expected Carrot to be mid-growth (stage 1..2) after 1 day, got %s" % str(carrot_d2)
	if int(berry_d2.get("stage", 0)) < 1 or bool(berry_d2.get("mature", false)):
		return "Expected Berry Bush to be stage 1 after 1 day, got %s" % str(berry_d2)

	# 4. Advance another 240 turns (Day 3) -> Carrot matures (480t), Berry Bush at stage 2 (480t)
	session.restore_hunger(100.0)
	session.sleep_at_camp()
	session.sleep_at_camp()
	for _i: int in range(40):
		session.restore_hunger(10.0)
		session.wait_turn()

	var carrot_d3: Dictionary = session.get_crop_at(p_carrot)
	var berry_d3: Dictionary = session.get_crop_at(p_berry)
	if not bool(carrot_d3.get("mature", false)) or int(carrot_d3.get("stage", 0)) != 3:
		return "Expected Carrot to be Mature after 2 days (480t), got %s" % str(carrot_d3)
	if int(berry_d3.get("stage", 0)) != 2 or bool(berry_d3.get("mature", false)):
		return "Expected Berry Bush to be stage 2 after 2 days (480t), got %s" % str(berry_d3)

	# 5. Advance a 3rd day (720t total) -> Berry Bush matures!
	session.restore_hunger(100.0)
	session.sleep_at_camp()
	session.sleep_at_camp()
	for _i: int in range(40):
		session.restore_hunger(10.0)
		session.wait_turn()

	var berry_d4: Dictionary = session.get_crop_at(p_berry)
	if not bool(berry_d4.get("mature", false)) or int(berry_d4.get("stage", 0)) != 3:
		return "Expected Berry Bush to be Mature after 3 days (720t), got %s" % str(berry_d4)

	return "OK"


func test_03_harvesting_yields_farming_and_endurance_xp(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	var p_wheat: Vector2i = _find_tile_pos(session, "homestead_dirt")
	var p_carrot: Vector2i = _find_tile_pos(session, "homestead_dirt", [p_wheat])
	var p_berry: Vector2i = _find_tile_pos(session, "homestead_dirt", [p_wheat, p_carrot])

	session.set_player_pos_for_test(p_wheat)
	session.plant_seed_by_crop("wheat", p_wheat)
	session.set_player_pos_for_test(p_carrot)
	session.plant_seed_by_crop("carrot", p_carrot)
	session.set_player_pos_for_test(p_berry)
	session.plant_seed_by_crop("berry_bush", p_berry)

	# Grow all 3 to maturity (720+ turns)
	session.set_player_pos_for_test(session.get_camp_mat_pos())
	for _s: int in range(8):
		session.restore_hunger(100.0)
		session.sleep_at_camp()

	var farm_xp_before: float = float(session.get_skill("farming")["xp"])
	var end_xp_before: float = float(session.get_attribute("endurance")["xp"])

	# Harvest Wheat via interact() while standing on it
	session.set_player_pos_for_test(p_wheat)
	var hw: Dictionary = session.interact()
	if not bool(hw.get("ok", false)) or String(hw.get("action", "")) != "harvest":
		return "Expected interact() on mature Wheat to harvest it, got %s" % str(hw)
	if int(session.get_item_count("ingredient", "", "wheat")) < 2:
		return "Expected at least 2 Wheat ingredients after harvest, got %d" % int(session.get_item_count("ingredient", "", "wheat"))
	if not session.get_crop_at(p_wheat).is_empty():
		return "Expected harvested plot to be cleared for replanting"

	# Verify Farming skill XP and linked Endurance attribute XP increased
	var farm_after: Dictionary = session.get_skill("farming")
	var end_after: Dictionary = session.get_attribute("endurance")
	var farm_gained: bool = int(farm_after["level"]) > 1 or float(farm_after["xp"]) > farm_xp_before
	var end_gained: bool = int(end_after["level"]) > 1 or float(end_after["xp"]) > end_xp_before
	if not farm_gained or not end_gained:
		return "Expected Harvesting to grant both Farming and Endurance XP (farm=%s, end=%s)" % [str(farm_after), str(end_after)]

	# Harvest Carrot and Berry Bush
	session.set_player_pos_for_test(p_carrot)
	var hc: Dictionary = session.harvest_crop_at(p_carrot)
	if not bool(hc.get("ok", false)) or int(session.get_item_count("ingredient", "", "carrot")) < 2:
		return "Expected Carrot harvest to grant Carrot ingredients, got %s" % str(hc)

	session.set_player_pos_for_test(p_berry)
	var hb: Dictionary = session.harvest_crop_at(p_berry)
	if not bool(hb.get("ok", false)) or int(session.get_item_count("ingredient", "", "berries")) < 3:
		return "Expected Berry Bush harvest to grant Wild Berries ingredients, got %s" % str(hb)

	return "OK"


func test_04_seed_quality_breeding_scales_with_farming_skill(_tree: SceneTree) -> String:
	var low_session: Object = GameSessionScript.new()
	low_session.start_new_game(77777)

	var high_session: Object = GameSessionScript.new()
	high_session.start_new_game(77777)
	# Level up Farming skill significantly on high_session
	for _i: int in range(30):
		high_session.gain_skill_xp("farming", 80.0, "Training")

	var low_chance: float = float(low_session.get_seed_upgrade_chance("wheat"))
	var high_chance: float = float(high_session.get_seed_upgrade_chance("wheat"))
	if high_chance <= low_chance + 0.15:
		return "Expected higher Farming skill to raise seed upgrade chance (low=%.2f, high=%.2f)" % [low_chance, high_chance]

	# Run 25 deterministic harvests on each session and count upgraded seeds
	var plot_low: Vector2i = _find_tile_pos(low_session, "homestead_dirt")
	var plot_high: Vector2i = _find_tile_pos(high_session, "homestead_dirt")
	var low_upgrades: int = 0
	var high_upgrades: int = 0

	for _trial: int in range(25):
		low_session.restore_stamina(100)
		low_session.restore_hunger(100.0)
		var ls: Dictionary = low_session.create_seed("wheat", 1, "normal")
		low_session.add_item_to_inventory(ls)
		low_session.set_player_pos_for_test(plot_low)
		low_session.plant_seed(String(ls["uid"]), plot_low)
		low_session.set_player_pos_for_test(low_session.get_camp_mat_pos())
		for _s: int in range(3):
			low_session.restore_hunger(100.0)
			low_session.sleep_at_camp()
		low_session.set_player_pos_for_test(plot_low)
		var lres: Dictionary = low_session.harvest_crop_at(plot_low)
		if bool(lres.get("seed_upgraded", false)):
			low_upgrades += 1

		high_session.restore_stamina(100)
		high_session.restore_hunger(100.0)
		var hs: Dictionary = high_session.create_seed("wheat", 1, "normal")
		high_session.add_item_to_inventory(hs)
		high_session.set_player_pos_for_test(plot_high)
		high_session.plant_seed(String(hs["uid"]), plot_high)
		high_session.set_player_pos_for_test(high_session.get_camp_mat_pos())
		for _s: int in range(3):
			high_session.restore_hunger(100.0)
			high_session.sleep_at_camp()
		high_session.set_player_pos_for_test(plot_high)
		var hres: Dictionary = high_session.harvest_crop_at(plot_high)
		if bool(hres.get("seed_upgraded", false)):
			high_upgrades += 1

	if high_upgrades <= low_upgrades:
		return "Expected high Farming skill to yield strictly more upgraded seeds over 25 harvests (low=%d, high=%d)" % [low_upgrades, high_upgrades]

	return "OK"


func test_05_improved_seeds_persist_and_boost_harvest_yield_and_nutrition(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	var p_norm: Vector2i = _find_tile_pos(session, "homestead_dirt")
	var p_sup: Vector2i = _find_tile_pos(session, "homestead_dirt", [p_norm])

	var norm_seed: Dictionary = session.create_seed("carrot", 1, "normal")
	var sup_seed: Dictionary = session.create_seed("carrot", 1, "superior")
	session.add_item_to_inventory(norm_seed)
	session.add_item_to_inventory(sup_seed)

	# Verify Superior seed persisted its quality tier in inventory
	var stored_sup: Dictionary = session.get_inventory_item(String(sup_seed["uid"]))
	if stored_sup.is_empty() or String(stored_sup.get("quality_id", "")) != "superior" or int(stored_sup.get("quality_tier", 0)) != 2:
		return "Expected Superior Carrot Seed to persist quality_id='superior' and quality_tier=2 in inventory, got %s" % str(stored_sup)

	# Plant both and grow to maturity (480+ turns)
	session.set_player_pos_for_test(p_norm)
	session.plant_seed(String(norm_seed["uid"]), p_norm)
	session.set_player_pos_for_test(p_sup)
	session.plant_seed(String(sup_seed["uid"]), p_sup)

	session.set_player_pos_for_test(session.get_camp_mat_pos())
	for _s: int in range(5):
		session.restore_hunger(100.0)
		session.sleep_at_camp()

	session.set_player_pos_for_test(p_norm)
	var h_norm: Dictionary = session.harvest_crop_at(p_norm)
	session.set_player_pos_for_test(p_sup)
	var h_sup: Dictionary = session.harvest_crop_at(p_sup)

	if not bool(h_norm.get("ok", false)) or not bool(h_sup.get("ok", false)):
		return "Expected both Normal and Superior Carrot harvests to succeed"

	var norm_yield: int = int(h_norm.get("yield_count", 0))
	var sup_yield: int = int(h_sup.get("yield_count", 0))
	if sup_yield <= norm_yield:
		return "Expected Superior seed harvest yield (%d) to exceed Normal seed yield (%d)" % [sup_yield, norm_yield]

	var norm_ing: Dictionary = h_norm.get("ingredient_item", {})
	var sup_ing: Dictionary = h_sup.get("ingredient_item", {})
	if int(sup_ing.get("nutrition", 0)) <= int(norm_ing.get("nutrition", 0)):
		return "Expected Superior crop nutrition (%d) to exceed Normal crop nutrition (%d)" % [
			int(sup_ing.get("nutrition", 0)),
			int(norm_ing.get("nutrition", 0)),
		]
	if String(sup_ing.get("quality_id", "")) != "superior":
		return "Expected harvested Superior Carrot to carry quality_id='superior', got %s" % str(sup_ing)

	return "OK"


func test_06_farming_scene_planting_growth_and_harvest_e2e(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"

	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var plot_pos: Vector2i = _find_tile_pos(session, "homestead_dirt")
	if plot_pos.x < 0:
		return "Could not find homestead_dirt plot"
	session.set_player_pos_for_test(plot_pos)
	app_state.set("active_session", session)

	var packed: Resource = load("res://scenes/Main.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/Main.tscn"

	var main_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var inv_modal: Control = main_scene.get_node_or_null("%InventoryModal") as Control
	var inv_btn: Button = main_scene.get_node_or_null("%InventoryButton") as Button
	var interact_btn: Button = main_scene.get_node_or_null("%InteractButton") as Button
	var log_box: RichTextLabel = main_scene.get_node_or_null("%ActionLogText") as RichTextLabel

	if inv_modal == null or inv_btn == null or interact_btn == null or log_box == null:
		main_scene.queue_free()
		return "Missing required Main scene UI nodes"

	# Open InventoryModal and select Wheat Seed
	inv_btn.emit_signal("pressed")
	await tree.process_frame

	var items: Array[Dictionary] = session.get_inventory_items()
	var seed_idx: int = -1
	for i: int in range(items.size()):
		if String(items[i].get("base_type_id", "")) == "seed" and String(items[i].get("variant_id", "")) == "wheat":
			seed_idx = i
			break
	if seed_idx < 0:
		main_scene.queue_free()
		return "Could not find Wheat Seed in inventory"

	inv_modal.call("select_item_index", seed_idx)
	var plant_btn: Button = inv_modal.get_node_or_null("%PlantButton") as Button
	if plant_btn == null or plant_btn.disabled:
		main_scene.queue_free()
		return "Expected enabled PlantButton inside InventoryModal when a Seed is selected"

	plant_btn.emit_signal("pressed")
	await tree.process_frame

	if session.get_crop_at(plot_pos).is_empty():
		main_scene.queue_free()
		return "Pressing PlantButton did not plant Wheat Seed at player position"

	# Close inventory, advance turns until Wheat is mature, then harvest via InteractButton
	main_scene.call("toggle_inventory")
	await tree.process_frame

	session.set_player_pos_for_test(session.get_camp_mat_pos())
	for _s: int in range(3):
		session.restore_hunger(100.0)
		session.sleep_at_camp()
	session.set_player_pos_for_test(plot_pos)
	main_scene.call("refresh_ui")
	await tree.process_frame

	interact_btn.emit_signal("pressed")
	await tree.process_frame

	if not session.get_crop_at(plot_pos).is_empty():
		main_scene.queue_free()
		return "InteractButton on mature Wheat should harvest and clear the plot"
	if int(session.get_item_count("ingredient", "", "wheat")) < 2:
		main_scene.queue_free()
		return "Expected harvested Wheat ingredients in inventory after UI harvest"
	if not log_box.text.contains("Farming: Harvest"):
		main_scene.queue_free()
		return "Expected ActionLogText to record '[Farming: Harvest]'"

	main_scene.queue_free()
	await tree.process_frame
	return "OK"
