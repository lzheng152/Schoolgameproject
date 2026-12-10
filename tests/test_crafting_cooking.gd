extends RefCounted

## Behavioral tests for Ticket #5: Material Crafting, 5 Stations & 3-Ingredient Nutrition Cooking.
## Tests operate exclusively through the GameSession facade seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func test_01_recipes_registry_15_recipes_and_8_materials(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(5001)
	var reg: Object = session.get_registry()

	if not reg.has_method("get_recipes"):
		return "DataRegistry missing get_recipes()"

	var recipes: Dictionary = reg.get_recipes()
	if recipes.size() < 17:
		return "Expected at least 17 data-driven recipes in data/recipes.json, got %d" % recipes.size()

	# Verify all 8 materials are reachable across recipes and hand + 4 crafting stations exist
	var materials_covered: Dictionary = {}
	var stations_covered: Dictionary = {}
	for rec_id: String in recipes.keys():
		var rec: Dictionary = recipes[rec_id]
		var st: String = String(rec.get("station", ""))
		if st.is_empty():
			return "Recipe %s missing station" % rec_id
		stations_covered[st] = true
		var allowed: Variant = rec.get("allowed_materials", [])
		if not (allowed is Array) or (allowed as Array).is_empty():
			return "Recipe %s missing allowed_materials" % rec_id
		for m: Variant in (allowed as Array):
			materials_covered[String(m)] = true

	var expected_materials: Array[String] = ["wood", "stone", "copper", "bronze", "iron", "steel", "silver", "mithril"]
	for mat: String in expected_materials:
		if not materials_covered.has(mat):
			return "Material '%s' is not covered by any recipe" % mat

	for st: String in ["hand", "workbench", "sawmill", "furnace", "anvil"]:
		if not stations_covered.has(st):
			return "Station '%s' has no recipes" % st

	return "OK"


func test_02_hand_crafting_anywhere_and_station_proximity_gating(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(5002)

	if not session.has_method("craft_recipe"):
		return "GameSession missing craft_recipe()"

	# Give 2 wood logs and hand-craft Survival Axe anywhere (no station placed)
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 2))
	var turn_before: int = int(session.get_time_state()["total_turns"])
	var sta_before: int = int(session.get_vitals()["stamina"])
	var craft_xp_before: float = float(session.get_skill("crafting")["xp"])
	var dex_xp_before: float = float(session.get_attribute("dexterity")["xp"])

	var hand_res: Dictionary = session.craft_recipe("hand_axe", "wood")
	if not bool(hand_res.get("ok", false)):
		return "Hand-craft hand_axe failed: %s" % str(hand_res)
	if int(hand_res.get("turns_spent", 0)) != 5:
		return "Expected hand_axe to spend 5 turns, got %d" % int(hand_res.get("turns_spent", 0))
	if int(hand_res.get("stamina_spent", 0)) != 3:
		return "Expected hand_axe to spend 3 stamina, got %d" % int(hand_res.get("stamina_spent", 0))
	if int(session.get_time_state()["total_turns"]) != turn_before + 5:
		return "Total turns did not advance by 5 on hand craft"
	if int(session.get_vitals()["stamina"]) != sta_before - 3:
		return "Stamina did not decrease by 3 on hand craft"
	if session.get_item_count("log", "wood") != 0:
		return "Expected 2 wood logs to be consumed"
	if float(session.get_skill("crafting")["xp"]) <= craft_xp_before:
		return "Crafting XP did not increase after hand craft"
	if float(session.get_attribute("dexterity")["xp"]) <= dex_xp_before:
		return "Linked Dexterity XP did not increase after hand craft"

	# Station gating: workbench_stone_pickaxe fails without adjacent workbench
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 2))
	session.add_item_to_inventory(session.create_item("ore", "stone", "normal", 2))
	var fail_wb: Dictionary = session.craft_recipe("workbench_stone_pickaxe", "stone")
	if bool(fail_wb.get("ok", true)) or String(fail_wb.get("reason", "")) != "missing_station":
		return "Expected missing_station for workbench recipe without workbench, got %s" % str(fail_wb)
	if session.get_item_count("ore", "stone") != 2:
		return "Failed craft should not consume materials"

	# Place workbench 2 tiles away (not adjacent) -> still blocked
	var ppos: Vector2i = session.get_player_pos()
	var far_pos: Vector2i = Vector2i(ppos.x + 2, ppos.y)
	session.set_station_at(far_pos, "workbench")
	var fail_far: Dictionary = session.craft_recipe("workbench_stone_pickaxe", "stone")
	if bool(fail_far.get("ok", true)) or String(fail_far.get("reason", "")) != "missing_station":
		return "Expected missing_station when workbench is 2 tiles away, got %s" % str(fail_far)

	# Place workbench adjacent (1 tile away) -> succeeds
	var adj_pos: Vector2i = Vector2i(ppos.x + 1, ppos.y)
	session.set_station_at(adj_pos, "workbench")
	var ok_wb: Dictionary = session.craft_recipe("workbench_stone_pickaxe", "stone")
	if not bool(ok_wb.get("ok", false)):
		return "Expected workbench_stone_pickaxe to succeed adjacent to workbench, got %s" % str(ok_wb)
	var crafted: Dictionary = ok_wb.get("item", {})
	if String(crafted.get("base_type_id", "")) != "pickaxe" or String(crafted.get("material_id", "")) != "stone":
		return "Expected crafted Stone Pickaxe, got %s" % str(crafted)

	return "OK"


func test_03_material_stats_quality_tiers_and_crafting_skill_scaling(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(5003)

	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "furnace")
	session.set_station_at(Vector2i(ppos.x - 1, ppos.y), "anvil")

	# Smelt Iron Ingot and Alloy Bronze Ingot at Furnace
	session.add_item_to_inventory(session.create_item("ore", "iron", "normal", 4))
	session.add_item_to_inventory(session.create_item("ore", "copper", "normal", 2))
	session.add_item_to_inventory(session.create_item("ore", "stone", "normal", 1))
	var smelt_iron: Dictionary = session.craft_recipe("furnace_smelt_ingot", "iron")
	if not bool(smelt_iron.get("ok", false)) or session.get_item_count("ingot", "iron") != 1:
		return "Furnace iron smelting failed: %s" % str(smelt_iron)
	var smelt_bronze: Dictionary = session.craft_recipe("furnace_smelt_ingot", "bronze")
	if not bool(smelt_bronze.get("ok", false)) or session.get_item_count("ingot", "bronze") != 1:
		return "Furnace bronze alloying failed: %s" % str(smelt_bronze)

	# Compare Iron Sword vs Mithril Sword stats forged at Anvil
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 10))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 10))
	session.add_item_to_inventory(session.create_item("ingot", "mithril", "normal", 10))
	session.restore_stamina(100)
	var iron_res: Dictionary = session.craft_recipe("anvil_sword", "iron")
	var mithril_res: Dictionary = session.craft_recipe("anvil_sword", "mithril")
	if not bool(iron_res.get("ok", false)) or not bool(mithril_res.get("ok", false)):
		return "Anvil sword forging failed"

	var iron_sword: Dictionary = iron_res["item"]
	var mithril_sword: Dictionary = mithril_res["item"]
	if int(mithril_sword["dice_sides"]) <= int(iron_sword["dice_sides"]):
		return "Expected Mithril Sword dice_sides (%d) > Iron Sword (%d)" % [int(mithril_sword["dice_sides"]), int(iron_sword["dice_sides"])]
	if float(mithril_sword["weight"]) >= float(iron_sword["weight"]):
		return "Expected Mithril Sword weight (%.2f) < Iron Sword (%.2f)" % [float(mithril_sword["weight"]), float(iron_sword["weight"])]

	# Boost Crafting skill to high level and craft multiple times to verify quality tiers roll above Normal
	for _i: int in range(15):
		session.gain_skill_xp("crafting", 120.0, "Test")
	var crafted_qualities: Dictionary = {}
	for _j: int in range(12):
		session.restore_stamina(100)
		session.restore_hunger(100.0)
		session.add_item_to_inventory(session.create_item("log", "wood", "normal", 1))
		session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 2))
		var r: Dictionary = session.craft_recipe("anvil_sword", "iron")
		if bool(r.get("ok", false)):
			var qid: String = String(r["item"]["quality_id"])
			crafted_qualities[qid] = int(crafted_qualities.get(qid, 0)) + 1

	var has_high_quality: bool = (
		crafted_qualities.has("fine")
		or crafted_qualities.has("superior")
		or crafted_qualities.has("masterwork")
	)
	if not has_high_quality:
		return "Expected high-skill crafting to produce Fine/Superior/Masterwork items, got %s" % str(crafted_qualities)

	return "OK"


func test_04_cooking_station_gating_3_ingredients_and_cooking_xp(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(5004)

	if not session.has_method("cook_meal"):
		return "GameSession missing cook_meal()"

	session.add_item_to_inventory(session.create_ingredient("meat", 2))
	session.add_item_to_inventory(session.create_ingredient("carrot", 2))
	session.add_item_to_inventory(session.create_ingredient("mushroom", 2))
	session.add_item_to_inventory(session.create_ingredient("wheat", 2))

	# Without Cooking Station -> missing_station
	var fail_no_st: Dictionary = session.cook_meal(["meat", "carrot", "mushroom"])
	if bool(fail_no_st.get("ok", true)) or String(fail_no_st.get("reason", "")) != "missing_station":
		return "Expected missing_station when cooking without Cooking Station, got %s" % str(fail_no_st)

	# Place Cooking Station adjacent
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "cooking_station")

	# Reject 0 or 4 ingredients
	var fail_empty: Dictionary = session.cook_meal([])
	var fail_four: Dictionary = session.cook_meal(["meat", "carrot", "mushroom", "wheat"])
	if bool(fail_empty.get("ok", true)) or bool(fail_four.get("ok", true)):
		return "Expected cook_meal to reject 0 or 4 ingredients"

	var turn_before: int = int(session.get_time_state()["total_turns"])
	var sta_before: int = int(session.get_vitals()["stamina"])
	var cook_xp_before: float = float(session.get_skill("cooking")["xp"])
	var lrn_xp_before: float = float(session.get_attribute("learning")["xp"])

	var cook_res: Dictionary = session.cook_meal(["meat", "carrot", "mushroom"])
	if not bool(cook_res.get("ok", false)):
		return "cook_meal failed: %s" % str(cook_res)
	if int(cook_res.get("turns_spent", 0)) != 5:
		return "Expected cooking to spend 5 turns, got %d" % int(cook_res.get("turns_spent", 0))
	if int(cook_res.get("stamina_spent", 0)) != 2:
		return "Expected cooking to spend 2 stamina, got %d" % int(cook_res.get("stamina_spent", 0))
	if int(session.get_time_state()["total_turns"]) != turn_before + 5:
		return "Total turns did not advance by 5 on cooking"
	if int(session.get_vitals()["stamina"]) != sta_before - 2:
		return "Stamina did not decrease by 2 on cooking"
	if session.get_item_count("ingredient", "", "meat") != 1:
		return "Expected 1 meat consumed"
	if float(session.get_skill("cooking")["xp"]) <= cook_xp_before:
		return "Cooking XP did not increase"
	if float(session.get_attribute("learning")["xp"]) <= lrn_xp_before:
		return "Linked Learning XP did not increase"

	var meal_lv1: Dictionary = cook_res["meal"]
	var pot_lv1: float = float(meal_lv1.get("potential_restore", 0.0))
	if pot_lv1 < 10.0 or pot_lv1 > 30.0:
		return "Expected meal potential_restore in [10, 30], got %.1f" % pot_lv1

	# Raise Cooking skill and verify bonus scaling
	for _i: int in range(10):
		session.gain_skill_xp("cooking", 120.0, "Test")
	session.restore_stamina(100)
	var cook_res_hi: Dictionary = session.cook_meal(["meat", "carrot", "mushroom"])
	if not bool(cook_res_hi.get("ok", false)):
		return "High-skill cook_meal failed: %s" % str(cook_res_hi)
	var meal_hi: Dictionary = cook_res_hi["meal"]
	if int(meal_hi["nutrition"]) <= int(meal_lv1["nutrition"]):
		return "Expected high Cooking skill meal nutrition (%d) > Lv.1 (%d)" % [int(meal_hi["nutrition"]), int(meal_lv1["nutrition"])]
	var pot_hi: float = float(meal_hi.get("potential_restore", 0.0))
	if pot_hi < pot_lv1 or pot_hi > 30.0:
		return "Expected high Cooking skill potential_restore (%.1f) >= Lv.1 (%.1f) and <= 30.0" % [pot_hi, pot_lv1]

	return "OK"


func test_05_eating_cooked_meal_hunger_attribute_xp_potential_and_log(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(5005)

	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "cooking_station")
	session.add_item_to_inventory(session.create_ingredient("meat", 1))
	session.add_item_to_inventory(session.create_ingredient("fish", 1))
	session.add_item_to_inventory(session.create_ingredient("berries", 1))

	var cook_res: Dictionary = session.cook_meal(["meat", "fish", "berries"])
	if not bool(cook_res.get("ok", false)):
		return "cook_meal failed: %s" % str(cook_res)
	var meal: Dictionary = cook_res["meal"]
	var meal_uid: String = String(meal["uid"])

	# Drain hunger and decay potentials before eating
	session.consume_hunger(55.0)
	session.modify_attribute_potential("strength", -30.0, "Test")
	session.modify_attribute_potential("dexterity", -30.0, "Test")
	session.modify_attribute_potential("magic", -30.0, "Test")
	session.modify_skill_potential("mining", -30.0, "Test")

	var hunger_before: int = int(session.get_vitals()["hunger"])
	var str_xp_before: float = float(session.get_attribute("strength")["xp"])
	var dex_xp_before: float = float(session.get_attribute("dexterity")["xp"])
	var mag_xp_before: float = float(session.get_attribute("magic")["xp"])
	var str_pot_before: float = float(session.get_attribute("strength")["potential"])
	var mine_pot_before: float = float(session.get_skill("mining")["potential"])

	var eat_res: Dictionary = session.eat_item(meal_uid)
	if not bool(eat_res.get("ok", false)):
		return "eat_item failed: %s" % str(eat_res)

	if int(session.get_vitals()["hunger"]) <= hunger_before:
		return "Eating meal did not restore Hunger"
	if float(session.get_attribute("strength")["xp"]) <= str_xp_before:
		return "Eating meal with Meat did not grant Strength XP"
	if float(session.get_attribute("dexterity")["xp"]) <= dex_xp_before:
		return "Eating meal with Fish did not grant Dexterity XP"
	if float(session.get_attribute("magic")["xp"]) <= mag_xp_before:
		return "Eating meal with Berries did not grant Magic XP"

	var pot_gain: float = float(session.get_attribute("strength")["potential"]) - str_pot_before
	if pot_gain < 10.0 or pot_gain > 30.0:
		return "Expected Strength Potential restoration in [10, 30], got %.1f" % pot_gain
	var skill_pot_gain: float = float(session.get_skill("mining")["potential"]) - mine_pot_before
	if skill_pot_gain < 10.0 or skill_pot_gain > 30.0:
		return "Expected linked Mining skill Potential restoration in [10, 30], got %.1f" % skill_pot_gain

	# Verify meal was consumed and Action Log recorded eating prose
	if session.get_item_count("meal") != 0:
		return "Meal was not consumed from inventory"
	var found_log: bool = false
	for entry: Dictionary in session.get_action_log():
		var txt: String = String(entry.get("text", ""))
		if txt.contains("eat") and txt.contains("Hunger") and txt.to_lower().contains("potential"):
			found_log = true
			break
	if not found_log:
		return "Action Log missing clean eating nutrition/potential prose entry"

	return "OK"


func test_06_crafting_cooking_modal_and_inventory_eat_e2e(tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(5006)
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "anvil")
	session.set_station_at(Vector2i(ppos.x - 1, ppos.y), "cooking_station")
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 2))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 2))
	session.add_item_to_inventory(session.create_ingredient("meat", 1))
	session.add_item_to_inventory(session.create_ingredient("carrot", 1))

	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state != null:
		app_state.set("active_session", session)

	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame
	await tree.process_frame

	# Open Crafting modal via Main.toggle_crafting()
	main_scene.call("toggle_crafting")
	await tree.process_frame
	var craft_modal: Control = main_scene.get_node("%CraftingModal") as Control
	if craft_modal == null or not craft_modal.visible:
		main_scene.queue_free()
		return "CraftingModal did not become visible on toggle_crafting()"

	# Select anvil_sword + iron and craft via modal
	if not bool(craft_modal.call("select_recipe_by_id", "anvil_sword")):
		main_scene.queue_free()
		return "CraftingModal failed to select anvil_sword"
	if not bool(craft_modal.call("select_material", "iron")):
		main_scene.queue_free()
		return "CraftingModal failed to select iron material"
	var craft_res: Dictionary = craft_modal.call("craft_selected")
	if not bool(craft_res.get("ok", false)):
		main_scene.queue_free()
		return "CraftingModal craft_selected failed: %s" % str(craft_res)

	# Switch to Cooking tab, add 2 ingredients, cook meal
	craft_modal.call("set_active_tab", "cook")
	await tree.process_frame
	if String(craft_modal.call("get_active_tab")) != "cook":
		main_scene.queue_free()
		return "CraftingModal failed to switch to cook tab"
	if not bool(craft_modal.call("add_cooking_ingredient", "meat")) or not bool(craft_modal.call("add_cooking_ingredient", "carrot")):
		main_scene.queue_free()
		return "CraftingModal failed to add cooking ingredients"
	var cook_res: Dictionary = craft_modal.call("cook_selected")
	if not bool(cook_res.get("ok", false)):
		main_scene.queue_free()
		return "CraftingModal cook_selected failed: %s" % str(cook_res)

	# Close Crafting modal, open Inventory modal, select cooked meal and eat it
	session.consume_hunger(40.0)
	var hunger_before: int = int(session.get_vitals()["hunger"])
	main_scene.call("toggle_inventory")
	await tree.process_frame
	var inv_modal: Control = main_scene.get_node("%InventoryModal") as Control
	var items: Array[Dictionary] = session.get_inventory_items()
	var meal_idx: int = -1
	for i: int in range(items.size()):
		if String(items[i].get("base_type_id", "")) == "meal":
			meal_idx = i
			break
	if meal_idx < 0:
		main_scene.queue_free()
		return "Cooked meal not found in inventory"
	inv_modal.call("select_item_index", meal_idx)
	var eat_res: Dictionary = inv_modal.call("eat_selected")
	if not bool(eat_res.get("ok", false)):
		main_scene.queue_free()
		return "InventoryModal eat_selected failed: %s" % str(eat_res)
	if int(session.get_vitals()["hunger"]) <= hunger_before:
		main_scene.queue_free()
		return "Hunger did not increase after eating meal via InventoryModal"

	main_scene.queue_free()
	await tree.process_frame
	return "OK"
