extends RefCounted

## Behavioral tests for Modular Item Factory, Inventory/Equipment, and Resource Gathering
## at the GameSession simulation facade seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func test_01_modular_item_factory_16_types_8_materials_4_qualities(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	var reg: Object = session.get_registry()
	if reg.get_item_types().size() < 21:
		return "Expected at least 21 base item types in registry, got %d" % reg.get_item_types().size()
	if reg.get_materials().size() != 8:
		return "Expected 8 materials in registry, got %d" % reg.get_materials().size()
	if reg.get_qualities().size() != 4:
		return "Expected 4 quality tiers in registry, got %d" % reg.get_qualities().size()
	if reg.get_ingredients().size() < 7:
		return "Expected at least 7 ingredients in registry, got %d" % reg.get_ingredients().size()

	# Compare Normal Wood Sword vs Normal Iron Sword vs Masterwork Mithril Sword
	var wood_sword: Dictionary = session.create_item("sword", "wood", "normal")
	var iron_sword: Dictionary = session.create_item("sword", "iron", "normal")
	var mithril_mw_sword: Dictionary = session.create_item("sword", "mithril", "masterwork")

	if wood_sword.is_empty() or iron_sword.is_empty() or mithril_mw_sword.is_empty():
		return "Expected ItemFactory to generate valid sword instances"

	if String(wood_sword.get("display_name", "")) != "Wood Sword":
		return "Expected Normal Wood Sword name 'Wood Sword', got '%s'" % String(wood_sword.get("display_name", ""))
	if String(mithril_mw_sword.get("display_name", "")) != "Masterwork Mithril Sword":
		return "Expected 'Masterwork Mithril Sword', got '%s'" % String(mithril_mw_sword.get("display_name", ""))

	# Verify Power, Dice, Pen, Durability, Weight, and Value scaling
	if int(iron_sword["power"]) <= int(wood_sword["power"]):
		return "Iron Sword power (%d) must exceed Wood Sword (%d)" % [int(iron_sword["power"]), int(wood_sword["power"])]
	if int(mithril_mw_sword["power"]) <= int(iron_sword["power"]):
		return "Masterwork Mithril Sword power (%d) must exceed Iron Sword (%d)" % [int(mithril_mw_sword["power"]), int(iron_sword["power"])]
	if int(mithril_mw_sword["max_durability"]) <= int(iron_sword["max_durability"]):
		return "Masterwork Mithril durability must exceed Iron"
	if int(mithril_mw_sword["value"]) <= int(iron_sword["value"]):
		return "Masterwork Mithril value must exceed Iron"
	if float(mithril_mw_sword["weight"]) >= float(iron_sword["weight"]):
		return "Mithril (weight_mult 0.75) should be lighter than Iron (weight_mult 1.25)"
	if String(wood_sword.get("dice_str", "")).is_empty() or not String(mithril_mw_sword.get("dice_str", "")).contains("d"):
		return "Expected valid XdY+Z dice notation on swords, got '%s'" % String(mithril_mw_sword.get("dice_str", ""))
	if int(mithril_mw_sword["pen"]) <= int(wood_sword["pen"]):
		return "Masterwork Mithril Sword Pen must exceed Normal Wood Sword Pen"

	# Verify Armor PV and Accessory DV scaling
	var wood_armor: Dictionary = session.create_item("armor", "wood", "normal")
	var steel_sup_armor: Dictionary = session.create_item("armor", "steel", "superior")
	if int(steel_sup_armor["pv"]) <= int(wood_armor["pv"]):
		return "Superior Steel Cuirass PV (%d) must exceed Wood Cuirass PV (%d)" % [int(steel_sup_armor["pv"]), int(wood_armor["pv"])]

	var fine_ring: Dictionary = session.create_item("ring", "silver", "fine")
	if String(fine_ring.get("equip_slot", "")) != "accessory" or int(fine_ring["dv"]) <= 0:
		return "Expected Fine Silver Ring to have equip_slot 'accessory' and positive DV, got %s" % str(fine_ring)

	# Verify ingredient creation
	var milk: Dictionary = session.create_ingredient("milk", 2)
	if String(milk.get("display_name", "")) != "Fresh Milk" or int(milk.get("count", 0)) != 2 or not bool(milk.get("stackable", false)):
		return "Expected stackable Fresh Milk x2, got %s" % str(milk)

	return "OK"


func test_02_inventory_stacking_encumbrance_dropping_and_equipment_slots(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	var initial_wt: float = float(session.get_vitals()["carry_weight"])
	if initial_wt <= 0.0:
		return "Expected starter tools in inventory to contribute positive carry weight, got %.2f" % initial_wt

	# Stacking resources: add 3 Wood Logs then 4 more Wood Logs -> single stack of 7
	var log_a: Dictionary = session.create_item("log", "wood", "normal", 3)
	var log_b: Dictionary = session.create_item("log", "wood", "normal", 4)
	session.add_item_to_inventory(log_a)
	session.add_item_to_inventory(log_b)

	if int(session.get_item_count("log", "wood")) != 7:
		return "Expected stacked Wood Log count == 7, got %d" % int(session.get_item_count("log", "wood"))

	var log_stacks: int = 0
	var log_uid: String = ""
	for it: Dictionary in session.get_inventory_items():
		if String(it.get("base_type_id", "")) == "log" and String(it.get("material_id", "")) == "wood":
			log_stacks += 1
			log_uid = String(it["uid"])
	if log_stacks != 1:
		return "Expected Wood Logs to merge into 1 stack, found %d" % log_stacks

	var wt_after_logs: float = float(session.get_vitals()["carry_weight"])
	if wt_after_logs <= initial_wt:
		return "Adding Wood Logs must increase carry_weight (before=%.2f, after=%.2f)" % [initial_wt, wt_after_logs]

	# Add heavy ore until encumbered (>= 17.0 kg)
	session.add_item_to_inventory(session.create_item("ore", "iron", "normal", 8))
	var enc: Dictionary = session.get_encumbrance_state()
	if String(enc["tier"]) == "normal":
		return "Expected heavy Iron Ore load to trigger encumbrance, got %s" % str(enc)

	# Drop 3 Wood Logs -> count drops to 4 and carry_weight decreases
	var wt_before_drop: float = float(session.get_vitals()["carry_weight"])
	var drop_res: Dictionary = session.drop_item(log_uid, 3)
	if not bool(drop_res.get("ok", false)):
		return "Expected drop_item to succeed, got %s" % str(drop_res)
	if int(session.get_item_count("log", "wood")) != 4:
		return "Expected 4 Wood Logs remaining after dropping 3, got %d" % int(session.get_item_count("log", "wood"))
	if float(session.get_vitals()["carry_weight"]) >= wt_before_drop:
		return "Dropping items must decrease carry_weight"

	# Equip Weapon, Armor, Accessory
	var sword: Dictionary = session.create_item("sword", "iron", "fine")
	var cuirass: Dictionary = session.create_item("armor", "bronze", "normal")
	var amulet: Dictionary = session.create_item("amulet", "silver", "superior")
	session.add_item_to_inventory(sword)
	session.add_item_to_inventory(cuirass)
	session.add_item_to_inventory(amulet)

	var eq_w: Dictionary = session.equip_item(String(sword["uid"]))
	var eq_a: Dictionary = session.equip_item(String(cuirass["uid"]))
	var eq_acc: Dictionary = session.equip_item(String(amulet["uid"]))
	if not bool(eq_w.get("ok", false)) or not bool(eq_a.get("ok", false)) or not bool(eq_acc.get("ok", false)):
		return "Expected Weapon, Armor, and Accessory equip to succeed"

	var equipped: Dictionary = session.get_equipment()
	if String((equipped["weapon"] as Dictionary).get("uid", "")) != String(sword["uid"]):
		return "Weapon slot did not store equipped Iron Sword"
	if String((equipped["armor"] as Dictionary).get("uid", "")) != String(cuirass["uid"]):
		return "Armor slot did not store equipped Bronze Cuirass"
	if String((equipped["accessory"] as Dictionary).get("uid", "")) != String(amulet["uid"]):
		return "Accessory slot did not store equipped Silver Amulet"

	var bonuses: Dictionary = session.get_equipment_bonuses()
	if int(bonuses.get("pv", 0)) <= 0 or int(bonuses.get("dv", 0)) <= 0 or int(bonuses.get("pen", 0)) <= 0:
		return "Expected positive aggregated DV/PV/Pen from equipped gear, got %s" % str(bonuses)

	# Swapping weapon returns previous weapon to inventory
	var dagger: Dictionary = session.create_item("dagger", "steel", "normal")
	session.add_item_to_inventory(dagger)
	var swap_res: Dictionary = session.equip_item(String(dagger["uid"]))
	if not bool(swap_res.get("ok", false)):
		return "Expected swapping weapon to succeed"
	if String((session.get_equipment()["weapon"] as Dictionary).get("uid", "")) != String(dagger["uid"]):
		return "Weapon slot did not update to Steel Dagger"
	if session.get_inventory_item(String(sword["uid"])).is_empty():
		return "Previously equipped Iron Sword should return to inventory on swap"

	# Unequip armor slot returns cuirass to inventory
	var un_res: Dictionary = session.unequip_slot("armor")
	if not bool(un_res.get("ok", false)):
		return "Expected unequip_slot('armor') to succeed"
	if not (session.get_equipment()["armor"] as Dictionary).is_empty():
		return "Armor slot should be empty after unequip"
	if session.get_inventory_item(String(cuirass["uid"])).is_empty():
		return "Unequipped Bronze Cuirass should return to inventory"

	return "OK"


func _find_tile_and_adjacent_walkable(session: Object, target_tile_id: String) -> Dictionary:
	var map_size: Vector2i = session.get_map_size()
	var reg: Object = session.get_registry()
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for y: int in range(1, map_size.y - 1):
		for x: int in range(1, map_size.x - 1):
			var pos: Vector2i = Vector2i(x, y)
			var tile: Dictionary = session.get_tile(pos)
			if String(tile.get("tile_id", "")) != target_tile_id:
				continue
			for d: Vector2i in dirs:
				var adj: Vector2i = pos + d
				var adj_tile: Dictionary = session.get_tile(adj)
				if reg.is_tile_walkable(String(adj_tile.get("tile_id", ""))) and session.get_entity_at(adj).is_empty():
					return {"target": pos, "stand": adj, "dir": pos - adj}
	return {}


func test_03_chopping_trees_auto_tool_durability_and_woodcutting_xp(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	var found: Dictionary = _find_tile_and_adjacent_walkable(session, "tree")
	if found.is_empty():
		return "Could not find a tree adjacent to a walkable tile on seed 12345"

	var tree_pos: Vector2i = found["target"]
	var stand_pos: Vector2i = found["stand"]
	var bump_dir: Vector2i = found["dir"]
	session.set_player_pos_for_test(stand_pos)

	# Add a superior Iron Axe alongside starter Wood Axe -> auto-selection must pick Iron Axe
	var iron_axe: Dictionary = session.create_item("axe", "iron", "normal")
	session.add_item_to_inventory(iron_axe)
	var iron_axe_uid: String = String(iron_axe["uid"])
	var iron_dur_before: int = int(iron_axe["durability"])

	var turns_before: int = int(session.get_time_state()["total_turns"])
	var sta_before: int = int(session.get_vitals()["stamina"])

	# Bump into the tree to chop it!
	var chop_res: Dictionary = session.move_player(bump_dir)
	if not bool(chop_res.get("ok", false)) or String(chop_res.get("action", "")) != "chop":
		return "Expected bumping tree to chop it, got %s" % str(chop_res)
	if int(chop_res.get("turns_spent", 0)) != 3:
		return "Expected chopping tree to spend 3 turns, got %s" % str(chop_res.get("turns_spent"))
	if int(session.get_time_state()["total_turns"]) != turns_before + 3:
		return "Total turns did not advance by 3 on chop"
	if sta_before - int(session.get_vitals()["stamina"]) != 4:
		return "Expected chopping tree at normal weight to spend 4 stamina, spent %d" % (sta_before - int(session.get_vitals()["stamina"]))
	if String(chop_res.get("tool_uid", "")) != iron_axe_uid:
		return "Expected auto-tool selection to choose Iron Axe (%s), chose %s" % [iron_axe_uid, String(chop_res.get("tool_uid", ""))]

	var iron_after: Dictionary = session.get_inventory_item(iron_axe_uid)
	if int(iron_after.get("durability", -1)) != iron_dur_before - 1:
		return "Expected Iron Axe durability to decrease by 1 (%d -> %d), got %s" % [iron_dur_before, iron_dur_before - 1, str(iron_after.get("durability"))]
	if int(session.get_item_count("log", "wood")) < 1:
		return "Expected at least 1 Wood Log in inventory after chopping tree"
	if String(session.get_tile(tree_pos).get("tile_id", "")) != "forest_floor":
		return "Expected chopped tree tile to become 'forest_floor', got '%s'" % String(session.get_tile(tree_pos).get("tile_id", ""))
	if float(session.get_skill("woodcutting")["xp"]) <= 0.0:
		return "Expected Woodcutting XP to increase after chopping tree"
	if float(session.get_attribute("strength")["xp"]) <= 0.0:
		return "Expected linked Strength XP to increase after chopping tree"

	# Test durability exhaustion: remove all axes, add a 1-durability Wood Axe, chop another tree -> tool breaks
	for it: Dictionary in session.get_inventory_items():
		if String(it.get("tool_kind", "")) == "axe":
			session.drop_item(String(it["uid"]), 1)
	var fragile_axe: Dictionary = session.create_item("axe", "wood", "normal", 1, 1, {"durability": 1})
	session.add_item_to_inventory(fragile_axe)

	var found2: Dictionary = _find_tile_and_adjacent_walkable(session, "tree")
	if found2.is_empty():
		return "Could not find second tree"
	session.set_player_pos_for_test(found2["stand"])
	var break_res: Dictionary = session.move_player(found2["dir"])
	if not bool(break_res.get("ok", false)) or not bool(break_res.get("tool_broken", false)):
		return "Expected 1-durability axe to break on chop, got %s" % str(break_res)
	if not session.get_inventory_item(String(fragile_axe["uid"])).is_empty():
		return "Broken axe must be removed from inventory"

	# Attempting to chop a third tree with no axe must fail cleanly
	var found3: Dictionary = _find_tile_and_adjacent_walkable(session, "tree")
	if found3.is_empty():
		return "Could not find third tree"
	session.set_player_pos_for_test(found3["stand"])
	var no_tool_res: Dictionary = session.move_player(found3["dir"])
	if bool(no_tool_res.get("ok", true)) or String(no_tool_res.get("reason", "")) != "no_tool":
		return "Expected chopping without an axe to fail with reason 'no_tool', got %s" % str(no_tool_res)

	return "OK"


func test_04_mining_hardness_gating_auto_tool_and_mining_xp(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# 1. Starter Wood Pickaxe (hardness 1) can mine Stone (rock_wall, min_tool_hardness 1)
	var found_rock: Dictionary = _find_tile_and_adjacent_walkable(session, "rock_wall")
	if found_rock.is_empty():
		return "Could not find a rock_wall adjacent to a walkable tile"

	session.set_player_pos_for_test(found_rock["stand"])
	var turns0: int = int(session.get_time_state()["total_turns"])
	var sta0: int = int(session.get_vitals()["stamina"])
	var mine_stone: Dictionary = session.move_player(found_rock["dir"])
	if not bool(mine_stone.get("ok", false)) or String(mine_stone.get("action", "")) != "mine":
		return "Expected Wood Pickaxe to mine rock_wall, got %s" % str(mine_stone)
	if int(mine_stone.get("turns_spent", 0)) != 3 or int(session.get_time_state()["total_turns"]) != turns0 + 3:
		return "Expected mining to spend 3 turns"
	if sta0 - int(session.get_vitals()["stamina"]) != 5:
		return "Expected mining at normal weight to spend 5 stamina, spent %d" % (sta0 - int(session.get_vitals()["stamina"]))
	if int(session.get_item_count("ore", "stone")) < 1:
		return "Expected Stone Ore in inventory after mining rock_wall"
	if float(session.get_skill("mining")["xp"]) <= 0.0 or float(session.get_attribute("strength")["xp"]) <= 0.0:
		return "Expected Mining and linked Strength XP after mining"

	# 2. Hardness gating: Wood Pickaxe (hardness 1) CANNOT mine a Mithril Ore Vein (min_tool_hardness 6)
	var found_vein: Dictionary = _find_tile_and_adjacent_walkable(session, "ore_vein")
	if found_vein.is_empty():
		return "Could not find an ore_vein adjacent to a walkable tile"
	var vein_pos: Vector2i = found_vein["target"]
	session.set_tile_ore_material_for_test(vein_pos, "mithril")
	session.set_player_pos_for_test(found_vein["stand"])

	var turns_before_fail: int = int(session.get_time_state()["total_turns"])
	var fail_mithril: Dictionary = session.move_player(found_vein["dir"])
	if bool(fail_mithril.get("ok", true)) or String(fail_mithril.get("reason", "")) != "hardness_too_low":
		return "Expected Wood Pickaxe to be blocked by Mithril hardness gating, got %s" % str(fail_mithril)
	if int(session.get_time_state()["total_turns"]) != turns_before_fail:
		return "Failed hardness check must spend 0 turns"
	if String(session.get_tile(vein_pos).get("tile_id", "")) != "ore_vein":
		return "Failed hardness check must not deplete ore_vein"

	# 3. Add a Steel Pickaxe (hardness 6) -> auto-selects Steel Pickaxe and mines Mithril Ore!
	var steel_pick: Dictionary = session.create_item("pickaxe", "steel", "normal")
	session.add_item_to_inventory(steel_pick)
	var ok_mithril: Dictionary = session.move_player(found_vein["dir"])
	if not bool(ok_mithril.get("ok", false)) or String(ok_mithril.get("tool_uid", "")) != String(steel_pick["uid"]):
		return "Expected Steel Pickaxe to auto-select and mine Mithril Ore Vein, got %s" % str(ok_mithril)
	if int(session.get_item_count("ore", "mithril")) < 1:
		return "Expected Mithril Ore in inventory after mining Mithril vein"

	return "OK"


func test_05_fishing_foraging_mushrooms_and_daily_goat_milking(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# 1. Fishing at adjacent water tile -> Fish + Fishing & linked Perception XP
	var found_water: Dictionary = _find_tile_and_adjacent_walkable(session, "water")
	if found_water.is_empty():
		return "Could not find a water tile adjacent to a walkable tile"
	session.set_player_pos_for_test(found_water["stand"])

	var fish_res: Dictionary = session.move_player(found_water["dir"])
	if not bool(fish_res.get("ok", false)) or String(fish_res.get("action", "")) != "fish":
		return "Expected bumping water tile with Fishing Rod to fish, got %s" % str(fish_res)
	if int(session.get_item_count("ingredient", "", "fish")) < 1:
		return "Expected River Fish in inventory after fishing"
	if float(session.get_skill("fishing")["xp"]) <= 0.0:
		return "Expected Fishing XP to increase after fishing"
	if float(session.get_attribute("perception")["xp"]) <= 0.0:
		return "Expected linked Perception XP to increase after fishing"
	if String(session.get_tile(found_water["target"]).get("tile_id", "")) != "water":
		return "Water tile must remain water after fishing"

	# 2. Foraging wild forest mushrooms -> Wild Mushroom + tile becomes forest_floor
	var found_mush: Dictionary = _find_tile_and_adjacent_walkable(session, "wild_mushroom")
	if found_mush.is_empty():
		return "Could not find a wild_mushroom tile on seed 12345"
	var mush_pos: Vector2i = found_mush["target"]
	session.set_player_pos_for_test(found_mush["stand"])
	var forage_res: Dictionary = session.forage_at(mush_pos)
	if not bool(forage_res.get("ok", false)) or String(forage_res.get("action", "")) != "forage":
		return "Expected foraging wild_mushroom to succeed, got %s" % str(forage_res)
	if int(session.get_item_count("ingredient", "", "mushroom")) < 1:
		return "Expected Wild Mushroom in inventory after foraging"
	if String(session.get_tile(mush_pos).get("tile_id", "")) != "forest_floor":
		return "Expected foraged wild_mushroom tile to become 'forest_floor'"

	# 3. Milking starter Homestead Goat once per day
	var goat_pos: Vector2i = Vector2i(-1, -1)
	for ent: Dictionary in session.get_entities():
		if String(ent.get("id", "")) == "homestead_goat":
			goat_pos = ent["pos"]
			break
	if goat_pos.x < 0:
		return "Could not find Homestead Goat"
	session.set_player_pos_for_test(goat_pos + Vector2i(0, 1))

	var milk1: Dictionary = session.milk_goat()
	if not bool(milk1.get("ok", false)) or String(milk1.get("action", "")) != "milk":
		return "Expected milking Homestead Goat on Day 1 to succeed, got %s" % str(milk1)
	if int(session.get_item_count("ingredient", "", "milk")) != 1:
		return "Expected 1 Fresh Milk after milking goat"

	var milk2: Dictionary = session.milk_goat()
	if bool(milk2.get("ok", true)) or String(milk2.get("reason", "")) != "already_milked_today":
		return "Expected second milk attempt on same day to fail with 'already_milked_today', got %s" % str(milk2)

	# Advance to Day 2 -> goat can be milked again
	while int(session.get_time_state()["day"]) < 2:
		session.wait_turn()
	var milk3: Dictionary = session.milk_goat()
	if not bool(milk3.get("ok", false)):
		return "Expected milking Homestead Goat on Day 2 to succeed, got %s" % str(milk3)
	if int(session.get_item_count("ingredient", "", "milk")) != 2:
		return "Expected 2 Fresh Milk after milking on Day 1 and Day 2"

	return "OK"


func test_06_fishing_depth_rod_scaling_quality_and_bonus_catches(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4406)

	if session.get_registry().get_ingredient("golden_carp").is_empty():
		return "Missing 'golden_carp' ingredient in DataRegistry"
	if not session.has_method("get_fishing_odds"):
		return "GameSession missing get_fishing_odds()"

	var wood_rod: Dictionary = session.create_item("fishing_rod", "wood", "normal")
	var mithril_rod: Dictionary = session.create_item("fishing_rod", "mithril", "fine")
	var wood_odds: Dictionary = session.get_fishing_odds(wood_rod)
	var mithril_odds: Dictionary = session.get_fishing_odds(mithril_rod)
	if float(mithril_odds.get("bonus_chance", 0.0)) <= float(wood_odds.get("bonus_chance", 0.0)):
		return "Expected Mithril Fishing Rod bonus_chance > Wood Rod (wood=%s, mithril=%s)" % [str(wood_odds), str(mithril_odds)]
	if float(mithril_odds.get("high_quality_chance", 0.0)) <= float(wood_odds.get("high_quality_chance", 0.0)):
		return "Expected Mithril Fishing Rod high_quality_chance > Wood Rod"

	# Equip a Mithril Fishing Rod and cast 25 times (keeping stamina/hunger topped off)
	var found_water: Dictionary = _find_tile_and_adjacent_walkable(session, "water")
	if found_water.is_empty():
		return "Could not find a water tile on seed 4406"
	session.set_player_pos_for_test(found_water["stand"])
	session.add_item_to_inventory(mithril_rod)

	var saw_high_quality_fish: bool = false
	var saw_bonus_catch: bool = false
	for _cast: int in range(25):
		session.restore_stamina(100)
		session.restore_hunger(100.0)
		var res: Dictionary = session.fish_at(found_water["target"])
		if not bool(res.get("ok", false)):
			return "fish_at failed during depth loop: %s" % str(res)
		var caught: Dictionary = res.get("item_gained", {}) as Dictionary
		if String(caught.get("quality_id", "normal")) != "normal":
			saw_high_quality_fish = true
		var bonus: Dictionary = res.get("bonus_catch", {}) as Dictionary
		if not bonus.is_empty():
			saw_bonus_catch = true

	if not saw_high_quality_fish:
		return "Expected Mithril Fishing Rod to land at least one Fine/Superior/Masterwork fish over 25 casts"
	if not saw_bonus_catch:
		return "Expected Mithril Fishing Rod to land at least one bonus catch (Gold, Golden Carp, or sunken loot) over 25 casts"

	return "OK"
