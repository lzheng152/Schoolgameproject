extends RefCounted

## Behavioral tests for Formula-Free Action Log & Crafting/Cooking Prose (Issue #14).
## Verifies that player-facing Action Log entries and crafting/cooking preview strings
## read as clean RPG prose without raw formulas, while all underlying simulation math
## remains completely unchanged.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CombatSystemScript := preload("res://scripts/sim/CombatSystem.gd")
const CraftingSystemScript := preload("res://scripts/sim/CraftingSystem.gd")
const CookingSystemScript := preload("res://scripts/sim/CookingSystem.gd")


func _check_forbidden(text: String, forbidden: Array[String], context: String) -> String:
	for token: String in forbidden:
		if text.contains(token):
			return "%s contains raw formula artifact '%s': %s" % [context, token, text]
	return ""


func _find_tile_pos(session: Object, tile_id: String, min_dist: int = 0) -> Vector2i:
	var size: Vector2i = session.get_map_size()
	var ppos: Vector2i = session.get_player_pos()
	for y: int in range(1, size.y - 1):
		for x: int in range(1, size.x - 1):
			var p: Vector2i = Vector2i(x, y)
			if absi(p.x - ppos.x) + absi(p.y - ppos.y) < min_dist:
				continue
			var t: Dictionary = session.get_tile(p)
			if String(t.get("tile_id", "")) == tile_id:
				return p
	return Vector2i(-1, -1)


func _find_walkable_adjacent(session: Object, pos: Vector2i) -> Vector2i:
	var reg: Object = session.get_registry()
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		var cand: Vector2i = pos + d
		if not session.is_in_bounds(cand):
			continue
		var t: Dictionary = session.get_tile(cand)
		if reg.is_tile_walkable(String(t.get("tile_id", ""))) and session.get_entity_at(cand).is_empty():
			return cand
	return Vector2i(-1, -1)


func test_01_combat_log_prose_and_math_preserved(_tree: SceneTree) -> String:
	var combat_forbidden: Array[String] = [
		"[Combat]",
		"->",
		"DV ",
		"PV ",
		"Pen ",
		"EffPV",
		"Max Die",
		"AutoMit",
		"%",
		"1d4+",
		"2d8+",
		"1d6+",
		"x0.",
		"x1.",
		"[WITHSTAND]",
		"[Warrior AI]",
		"[Thief AI]",
		"[Auto-Combat]",
	]

	# 1. Verify CombatSystem.resolve_attack math + prose for crit from higher ground
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 101
	var attacker: Dictionary = {
		"name": "Player",
		"to_hit": 20,
		"dice_count": 2,
		"dice_sides": 8,
		"dice_bonus": 2,
		"damage_bonus": 4,
		"pen": 2,
		"perception": 5,
		"elevation": 2,
	}
	var sleeping_defender: Dictionary = {
		"name": "Cave Golem",
		"dv": 0,
		"pv": 5,
		"elevation": 0,
		"dazed": false,
		"asleep": true,
	}
	var crit_res: Dictionary = CombatSystemScript.resolve_attack(attacker, sleeping_defender, rng, {})
	if not bool(crit_res.get("hit", false)) or not bool(crit_res.get("is_crit", false)):
		return "Combat math broken: expected guaranteed crit vs 0-DV asleep defender"
	if int(crit_res.get("dice_roll", 0)) != 16:
		return "Combat math broken: expected max die 16, got %d" % int(crit_res.get("dice_roll", 0))
	if int(crit_res.get("effective_pv", -1)) != 3:
		return "Combat math broken: expected effective_pv 3, got %d" % int(crit_res.get("effective_pv", -1))

	var crit_text: String = String(crit_res.get("formula_text", ""))
	var err: String = _check_forbidden(crit_text, combat_forbidden, "Combat crit prose")
	if not err.is_empty():
		return err
	if not crit_text.contains("Cave Golem") or not crit_text.to_lower().contains("higher ground"):
		return "Combat crit prose missing target name or higher ground context: %s" % crit_text

	# 2. Verify dodge math + prose
	var dodge_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	dodge_rng.seed = 7
	var dodge_defender: Dictionary = {
		"name": "Forest Slime",
		"dv": 500,
		"pv": 0,
		"elevation": 0,
		"dazed": false,
		"asleep": false,
	}
	var saw_dodge: bool = false
	for _i: int in range(25):
		var dres: Dictionary = CombatSystemScript.resolve_attack(attacker, dodge_defender, dodge_rng, {})
		if bool(dres.get("dodged", false)):
			saw_dodge = true
			var dtext: String = String(dres.get("formula_text", ""))
			err = _check_forbidden(dtext, combat_forbidden, "Combat dodge prose")
			if not err.is_empty():
				return err
			if not dtext.to_lower().contains("dodge") or not dtext.contains("Forest Slime"):
				return "Combat dodge prose missing dodge/target text: %s" % dtext
			break
	if not saw_dodge:
		return "Combat math broken: expected at least one dodge vs 500 DV"

	# 3. Verify GameSession live combat + Auto-Combat Stamina Withstand prose
	var session: Object = GameSessionScript.new()
	session.start_new_game(4242)
	var ppos: Vector2i = session.get_player_pos()
	var adj: Vector2i = _find_walkable_adjacent(session, ppos)
	var enemy: Dictionary = session.spawn_enemy_for_test("forest_slime", adj)
	var log_before: int = session.get_action_log().size()

	session.set_auto_combat(true, String(enemy["uid"]), "balanced")
	session.attack_enemy(String(enemy["uid"]))
	var ws_res: Dictionary = session.apply_combat_damage_to_player(999, "Cave Golem")
	if not bool(ws_res.get("withstood", false)) or int(session.get_vitals()["hp"]) != 1:
		return "Stamina Withstand math broken: expected survival at 1 HP"

	var logs: Array[Dictionary] = session.get_action_log()
	for idx: int in range(log_before, logs.size()):
		var txt: String = String(logs[idx].get("text", ""))
		err = _check_forbidden(txt, combat_forbidden, "Session combat log")
		if not err.is_empty():
			return err

	return "OK"


func test_02_progression_and_levelup_prose_and_math_preserved(_tree: SceneTree) -> String:
	var prog_forbidden: Array[String] = [
		"[XP",
		"[LEVEL UP]",
		"[Potential]",
		"base_xp",
		"* ",
		"Pot)",
		"Next:",
		"->",
		"%",
	]

	var session: Object = GameSessionScript.new()
	session.start_new_game(5151)
	var log_before: int = session.get_action_log().size()

	session.modify_skill_potential("mining", 50.0, "Meal")
	session.gain_skill_xp("mining", 20.0, "Mining")
	var mining: Dictionary = session.get_skill("mining")
	var strength: Dictionary = session.get_attribute("strength")
	if not is_equal_approx(float(mining.get("xp", -1.0)), 30.0):
		return "Progression math broken: expected Mining XP 30.0, got %s" % str(mining.get("xp"))
	if not is_equal_approx(float(strength.get("xp", -1.0)), 10.0):
		return "Progression math broken: expected linked Strength XP 10.0, got %s" % str(strength.get("xp"))

	# Level up Woodcutting to Lv.2
	session.gain_skill_xp("woodcutting", 50.0, "Chopping")
	var wc: Dictionary = session.get_skill("woodcutting")
	if int(wc.get("level", 0)) != 2 or int(wc.get("required_xp", 0)) != 127:
		return "Level-up math broken: expected Woodcutting Lv.2 req 127, got %s" % str(wc)
	if not is_equal_approx(float(wc.get("potential", 0.0)), 85.0):
		return "Potential decay math broken: expected 85.0, got %s" % str(wc.get("potential"))

	var logs: Array[Dictionary] = session.get_action_log()
	var saw_mining_prose: bool = false
	var saw_levelup_prose: bool = false
	for idx: int in range(log_before, logs.size()):
		var txt: String = String(logs[idx].get("text", ""))
		var err: String = _check_forbidden(txt, prog_forbidden, "Progression log")
		if not err.is_empty():
			return err
		if txt.contains("Mining") and txt.contains("Strength"):
			saw_mining_prose = true
		if txt.contains("Woodcutting") and txt.contains("Lv.2"):
			saw_levelup_prose = true

	if not saw_mining_prose:
		return "Expected clean RPG prose mentioning Mining and Strength growth"
	if not saw_levelup_prose:
		return "Expected clean RPG prose mentioning Woodcutting reached Lv.2"

	return "OK"


func test_03_gathering_farming_and_eating_prose_and_math_preserved(_tree: SceneTree) -> String:
	var gather_forbidden: Array[String] = [
		"[Gather:",
		"[Farming:",
		"[Eat]",
		"Hardness >=",
		"Hardness check",
		"Dur ",
		"Sta,",
		"t).",
		"% chance",
		"IMPROVED SEED!",
		"->",
		"%",
	]

	var session: Object = GameSessionScript.new()
	session.start_new_game(6161)

	# 1. Chop a tree
	var tree_pos: Vector2i = _find_tile_pos(session, "tree")
	var adj_tree: Vector2i = _find_walkable_adjacent(session, tree_pos)
	var log_before: int = session.get_action_log().size()
	if adj_tree.x >= 0:
		session.set_player_pos_for_test(adj_tree)
		var chop_res: Dictionary = session.chop_tree(tree_pos)
		if not bool(chop_res.get("ok", false)):
			return "Chop tree failed unexpectedly: %s" % str(chop_res)

	# 2. Mine hardness failure (wood pickaxe vs iron ore) then success (stone/iron pickaxe)
	var ore_pos: Vector2i = _find_tile_pos(session, "ore_vein")
	var adj_ore: Vector2i = _find_walkable_adjacent(session, ore_pos)
	if adj_ore.x >= 0:
		session.set_player_pos_for_test(adj_ore)
		session.set_tile_ore_material_for_test(ore_pos, "iron")
		var fail_mine: Dictionary = session.mine_tile(ore_pos)
		if bool(fail_mine.get("ok", true)) or String(fail_mine.get("reason", "")) != "hardness_too_low":
			return "Hardness gating math broken: wood pickaxe should fail on iron vein"
		session.add_item_to_inventory(session.create_item("pickaxe", "iron", "normal", 1))
		var ok_mine: Dictionary = session.mine_tile(ore_pos)
		if not bool(ok_mine.get("ok", false)):
			return "Iron pickaxe should mine iron vein, got %s" % str(ok_mine)

	# 3. Plant & harvest crop
	var soil_pos: Vector2i = _find_tile_pos(session, "homestead_grass")
	if soil_pos.x >= 0:
		session.set_player_pos_for_test(soil_pos)
		var plant_res: Dictionary = session.plant_seed_by_crop("wheat", soil_pos)
		if not bool(plant_res.get("ok", false)):
			return "Planting wheat failed: %s" % str(plant_res)
		# Advance turns to mature wheat
		for _w: int in range(3):
			session.set_player_pos_for_test(session.get_camp_mat_pos())
			session.sleep_at_camp()
		session.set_player_pos_for_test(soil_pos)
		var harvest_res: Dictionary = session.harvest_crop_at(soil_pos)
		if not bool(harvest_res.get("ok", false)):
			return "Harvesting mature wheat failed: %s" % str(harvest_res)

	# 4. Eat a cooked meal
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "cooking_station")
	session.add_item_to_inventory(session.create_ingredient("meat", 1))
	session.add_item_to_inventory(session.create_ingredient("carrot", 1))
	var cook_res: Dictionary = session.cook_meal(["meat", "carrot"])
	if not bool(cook_res.get("ok", false)):
		return "Cooking meal failed: %s" % str(cook_res)
	session.consume_hunger(30.0)
	var meal_uid: String = String((cook_res["meal"] as Dictionary)["uid"])
	var eat_res: Dictionary = session.eat_item(meal_uid)
	if not bool(eat_res.get("ok", false)) or int(eat_res.get("hunger_restored", 0)) <= 0:
		return "Eating meal math broken: %s" % str(eat_res)

	var logs: Array[Dictionary] = session.get_action_log()
	for idx: int in range(log_before, logs.size()):
		var txt: String = String(logs[idx].get("text", ""))
		var err: String = _check_forbidden(txt, gather_forbidden, "Gather/Farm/Eat log")
		if not err.is_empty():
			return err

	return "OK"


func test_04_crafting_and_cooking_previews_and_logs_formula_free(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(7171)
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "anvil")
	session.set_station_at(Vector2i(ppos.x - 1, ppos.y), "cooking_station")
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 4))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 4))
	session.add_item_to_inventory(session.create_ingredient("meat", 2))
	session.add_item_to_inventory(session.create_ingredient("carrot", 2))

	# 1. Crafting preview: verify math dictionary intact AND tooltip is formula-free
	var cprev: Dictionary = session.preview_craft("anvil_sword", "iron")
	var chances: Dictionary = cprev.get("quality_chances", {})
	var chance_sum: float = float(chances.get("normal", 0.0)) + float(chances.get("fine", 0.0)) + float(chances.get("superior", 0.0)) + float(chances.get("masterwork", 0.0))
	if not is_equal_approx(chance_sum, 1.0):
		return "Crafting quality_chances math broken: sum=%.3f" % chance_sum

	var ctip: String = String(cprev.get("tooltip", ""))
	var craft_preview_forbidden: Array[String] = [
		"Quality Roll Chances",
		"%",
		"Crafting XP",
		"base_xp",
		"Roll ",
	]
	var err: String = _check_forbidden(ctip, craft_preview_forbidden, "Crafting preview tooltip")
	if not err.is_empty():
		return err
	for expected_stat: String in ["Station:", "Power ", "Dice ", "DV ", "PV ", "Pen ", "Durability:", "Weight:"]:
		if not ctip.contains(expected_stat):
			return "Crafting preview missing Player-Facing Stat '%s': %s" % [expected_stat, ctip]

	# 2. Cooking preview: verify math dictionary intact AND tooltip is formula-free
	var kprev: Dictionary = session.preview_cook(["meat", "carrot"])
	var kstats: Dictionary = kprev.get("stats", {})
	if int(kstats.get("nutrition", 0)) <= 0 or float(kstats.get("skill_mult", 0.0)) < 1.0:
		return "Cooking stats math broken: %s" % str(kstats)

	var ktip: String = String(kprev.get("tooltip", ""))
	var cook_preview_forbidden: Array[String] = [
		"Cooking Bonus",
		"x1.",
		"x2.",
		"nutrition/XP",
		"Cooking XP",
		"Attribute XP on Eating",
		"base_xp",
	]
	err = _check_forbidden(ktip, cook_preview_forbidden, "Cooking preview tooltip")
	if not err.is_empty():
		return err
	for expected_cook: String in ["Station:", "Nutrition:", "Hunger", "Potential Restore:"]:
		if not ktip.contains(expected_cook):
			return "Cooking preview missing Player-Facing Stat '%s': %s" % [expected_cook, ktip]

	# 3. Craft & cook live Action Log entries must be formula-free
	var log_before: int = session.get_action_log().size()
	var cres: Dictionary = session.craft_recipe("anvil_sword", "iron")
	if not bool(cres.get("ok", false)):
		return "craft_recipe failed: %s" % str(cres)
	var kres: Dictionary = session.cook_meal(["meat", "carrot"])
	if not bool(kres.get("ok", false)):
		return "cook_meal failed: %s" % str(kres)

	var craft_log_forbidden: Array[String] = [
		"[Craft]",
		"[Cook]",
		"Roll ",
		"Pow ",
		"Dur ",
		"Sta,",
		"t).",
		"%",
		"->",
		"|",
	]
	var logs: Array[Dictionary] = session.get_action_log()
	for idx: int in range(log_before, logs.size()):
		var txt: String = String(logs[idx].get("text", ""))
		err = _check_forbidden(txt, craft_log_forbidden, "Craft/Cook Action Log")
		if not err.is_empty():
			return err

	return "OK"
