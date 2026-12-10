extends RefCounted

## Behavioral tests for Ticket #23: Expanded Melee Weapons & 2-Tile Spear Reach.
## Tests operate through the public GameSession and CombatSystem seams.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CombatSystemScript := preload("res://scripts/sim/CombatSystem.gd")


func test_01_greataxe_and_mace_catalog_scaling_and_crafting(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2301)

	var reg: Object = session.get_registry()
	var greataxe_def: Dictionary = reg.get_item_type("greataxe")
	var mace_def: Dictionary = reg.get_item_type("mace")
	if greataxe_def.is_empty():
		return "Missing 'greataxe' in item_types catalog"
	if mace_def.is_empty():
		return "Missing 'mace' in item_types catalog"

	# Verify greataxe (high damage, heavy weight) and mace (high armor penetration) vs sword
	var iron_sword: Dictionary = session.create_item("sword", "iron", "normal")
	var iron_greataxe: Dictionary = session.create_item("greataxe", "iron", "normal")
	var iron_mace: Dictionary = session.create_item("mace", "iron", "normal")

	if int(iron_greataxe["power"]) <= int(iron_sword["power"]):
		return "Iron Greataxe power (%d) must exceed Iron Sword (%d)" % [int(iron_greataxe["power"]), int(iron_sword["power"])]
	var axe_max_die: int = int(iron_greataxe["dice_count"]) * int(iron_greataxe["dice_sides"]) + int(iron_greataxe["dice_bonus"])
	var sword_max_die: int = int(iron_sword["dice_count"]) * int(iron_sword["dice_sides"]) + int(iron_sword["dice_bonus"])
	if axe_max_die <= sword_max_die:
		return "Iron Greataxe max dice (%d) must exceed Iron Sword (%d)" % [axe_max_die, sword_max_die]
	if float(iron_greataxe["weight"]) <= float(iron_sword["weight"]):
		return "Iron Greataxe weight (%.2f) must be heavier than Iron Sword (%.2f)" % [float(iron_greataxe["weight"]), float(iron_sword["weight"])]

	if int(iron_mace["pen"]) <= int(iron_sword["pen"]):
		return "Iron Mace Pen (%d) must exceed Iron Sword Pen (%d)" % [int(iron_mace["pen"]), int(iron_sword["pen"])]
	if int(iron_mace["pen"]) <= int(iron_greataxe["pen"]):
		return "Iron Mace Pen (%d) must exceed Iron Greataxe Pen (%d)" % [int(iron_mace["pen"]), int(iron_greataxe["pen"])]

	# Verify material and quality scaling across all 8 materials and 4 qualities
	var materials: Array[String] = ["wood", "stone", "copper", "bronze", "iron", "steel", "silver", "mithril"]
	var qualities: Array[String] = ["normal", "fine", "superior", "masterwork"]
	for weapon_id: String in ["greataxe", "mace"]:
		var wood_normal: Dictionary = session.create_item(weapon_id, "wood", "normal")
		var mithril_mw: Dictionary = session.create_item(weapon_id, "mithril", "masterwork")
		if int(mithril_mw["power"]) <= int(wood_normal["power"]):
			return "Masterwork Mithril %s power must exceed Normal Wood" % weapon_id
		if int(mithril_mw["pen"]) <= int(wood_normal["pen"]):
			return "Masterwork Mithril %s Pen must exceed Normal Wood" % weapon_id
		for mat: String in materials:
			for qual: String in qualities:
				var inst: Dictionary = session.create_item(weapon_id, mat, qual)
				if inst.is_empty() or int(inst.get("power", 0)) <= 0 or String(inst.get("dice_str", "")).is_empty():
					return "Failed to generate %s (%s, %s)" % [weapon_id, mat, qual]

	# Verify crafting recipes exist and craft cleanly at Anvil
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "anvil")
	session.add_item_to_inventory(session.create_item("log", "wood", "normal", 6))
	session.add_item_to_inventory(session.create_item("ingot", "iron", "normal", 6))
	session.add_item_to_inventory(session.create_item("ore", "stone", "normal", 4))

	var craft_axe: Dictionary = session.craft_recipe("anvil_greataxe", "iron")
	if not bool(craft_axe.get("ok", false)):
		return "Expected anvil_greataxe crafting to succeed, got %s" % str(craft_axe)
	if String((craft_axe.get("item", {}) as Dictionary).get("base_type_id", "")) != "greataxe":
		return "Expected crafted item to be greataxe, got %s" % str(craft_axe.get("item", {}))

	var craft_mace: Dictionary = session.craft_recipe("anvil_mace", "iron")
	if not bool(craft_mace.get("ok", false)):
		return "Expected anvil_mace crafting to succeed, got %s" % str(craft_mace)
	if String((craft_mace.get("item", {}) as Dictionary).get("base_type_id", "")) != "mace":
		return "Expected crafted item to be mace, got %s" % str(craft_mace.get("item", {}))

	# Executioner class should now start with a greataxe equipped (instead of falling back to sword)
	var exec_session: Object = GameSessionScript.new()
	exec_session.start_new_game(2302, {"race_id": "human", "class_id": "executioner", "run_mode": "standard"})
	var exec_weapon: Dictionary = exec_session.get_equipment().get("weapon", {}) as Dictionary
	if String(exec_weapon.get("base_type_id", "")) != "greataxe":
		return "Expected Executioner to start with greataxe equipped, got %s" % str(exec_weapon)

	return "OK"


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


func test_02_dagger_dexterity_scaling_and_elevated_crit_chance(_tree: SceneTree) -> String:
	# Compare a high-Dexterity character wielding an Iron Dagger vs an Iron Sword
	var s_dagger: Object = GameSessionScript.new()
	s_dagger.start_new_game(2310)
	var s_sword: Object = GameSessionScript.new()
	s_sword.start_new_game(2310)

	for _i: int in range(8):
		s_dagger.gain_attribute_xp("dexterity", 200.0, "Agility Drill")
		s_sword.gain_attribute_xp("dexterity", 200.0, "Agility Drill")

	var dex_lv: int = int(s_dagger.get_attribute("dexterity")["level"])
	var str_lv: int = int(s_dagger.get_attribute("strength")["level"])
	if dex_lv <= str_lv + 2:
		return "Expected Dexterity (%d) to significantly exceed Strength (%d)" % [dex_lv, str_lv]

	var dagger: Dictionary = s_dagger.create_item("dagger", "iron", "normal")
	s_dagger.add_item_to_inventory(dagger)
	s_dagger.equip_item(String(dagger["uid"]))

	var sword: Dictionary = s_sword.create_item("sword", "iron", "normal")
	s_sword.add_item_to_inventory(sword)
	s_sword.equip_item(String(sword["uid"]))

	var adj_d: Vector2i = _find_walkable_adjacent(s_dagger, s_dagger.get_player_pos())
	var adj_s: Vector2i = _find_walkable_adjacent(s_sword, s_sword.get_player_pos())
	if adj_d.x < 0 or adj_s.x < 0:
		return "Could not find walkable adjacent tile for combat test"

	# Attack until we get a clean hit on both to inspect hit accuracy, crit_chance, and damage bonus
	var dagger_hit: Dictionary = {}
	for _t: int in range(15):
		var e: Dictionary = s_dagger.spawn_enemy_for_test("forest_slime", adj_d)
		s_dagger.restore_stamina(50)
		var atk: Dictionary = s_dagger.attack_enemy(String(e["uid"]))
		var cres: Dictionary = atk.get("combat_result", {}) as Dictionary
		if bool(cres.get("hit", false)):
			dagger_hit = cres
			break

	var sword_hit: Dictionary = {}
	for _t: int in range(15):
		var e: Dictionary = s_sword.spawn_enemy_for_test("forest_slime", adj_s)
		s_sword.restore_stamina(50)
		var atk: Dictionary = s_sword.attack_enemy(String(e["uid"]))
		var cres: Dictionary = atk.get("combat_result", {}) as Dictionary
		if bool(cres.get("hit", false)):
			sword_hit = cres
			break

	if dagger_hit.is_empty() or sword_hit.is_empty():
		return "Failed to land comparison hits with dagger and sword"

	# 1. Dagger accuracy scales more strongly with Dexterity than sword
	if int(dagger_hit.get("effective_hit", 0)) <= int(sword_hit.get("effective_hit", 0)):
		return "Expected high-Dex dagger effective_hit (%d) > sword (%d)" % [
			int(dagger_hit.get("effective_hit", 0)),
			int(sword_hit.get("effective_hit", 0)),
		]

	# 2. Dagger grants elevated critical strike chance compared to sword
	var d_crit: float = float(dagger_hit.get("crit_chance", 0.0))
	var s_crit: float = float(sword_hit.get("crit_chance", 0.0))
	if d_crit <= s_crit + 0.05:
		return "Expected dagger crit_chance (%.3f) to be meaningfully higher than sword (%.3f)" % [d_crit, s_crit]

	# 3. Dagger damage bonus scales with Dexterity rather than Strength
	var d_bonus_applied: int = int(dagger_hit.get("raw_damage", 0)) - int(dagger_hit.get("dice_roll", 0)) - int(dagger.get("dice_bonus", 0))
	var s_bonus_applied: int = int(sword_hit.get("raw_damage", 0)) - int(sword_hit.get("dice_roll", 0)) - int(sword.get("dice_bonus", 0))
	if d_bonus_applied <= s_bonus_applied:
		return "Expected high-Dex dagger damage bonus (%d) > Strength-scaled sword bonus (%d)" % [d_bonus_applied, s_bonus_applied]

	return "OK"


func test_03_mace_armor_penetration_and_greataxe_heavy_damage(_tree: SceneTree) -> String:
	var s_mace: Object = GameSessionScript.new()
	s_mace.start_new_game(2320)
	var s_sword: Object = GameSessionScript.new()
	s_sword.start_new_game(2320)

	var mace: Dictionary = s_mace.create_item("mace", "iron", "normal")
	s_mace.add_item_to_inventory(mace)
	s_mace.equip_item(String(mace["uid"]))

	var sword: Dictionary = s_sword.create_item("sword", "iron", "normal")
	s_sword.add_item_to_inventory(sword)
	s_sword.equip_item(String(sword["uid"]))

	var adj_m: Vector2i = _find_walkable_adjacent(s_mace, s_mace.get_player_pos())
	var adj_s: Vector2i = _find_walkable_adjacent(s_sword, s_sword.get_player_pos())
	var golem_m: Dictionary = s_mace.spawn_enemy_for_test("cave_golem", adj_m)
	var golem_s: Dictionary = s_sword.spawn_enemy_for_test("cave_golem", adj_s)

	var mace_hit: Dictionary = {}
	for _i: int in range(20):
		s_mace.restore_stamina(50)
		var r: Dictionary = s_mace.attack_enemy(String(golem_m["uid"]))
		var cr: Dictionary = r.get("combat_result", {}) as Dictionary
		if bool(cr.get("hit", false)):
			mace_hit = cr
			break
		if bool(r.get("enemy_defeated", false)):
			break

	var sword_hit: Dictionary = {}
	for _i: int in range(20):
		s_sword.restore_stamina(50)
		var r: Dictionary = s_sword.attack_enemy(String(golem_s["uid"]))
		var cr: Dictionary = r.get("combat_result", {}) as Dictionary
		if bool(cr.get("hit", false)):
			sword_hit = cr
			break
		if bool(r.get("enemy_defeated", false)):
			break

	if mace_hit.is_empty() or sword_hit.is_empty():
		return "Failed to land hits against Cave Golem"

	if int(mace_hit.get("effective_pv", 99)) >= int(sword_hit.get("effective_pv", 0)):
		return "Expected Iron Mace effective_pv (%d) < Iron Sword (%d) vs Cave Golem" % [
			int(mace_hit.get("effective_pv", 99)),
			int(sword_hit.get("effective_pv", 0)),
		]

	# Greataxe carry weight impact and high dice ceiling
	var s_axe: Object = GameSessionScript.new()
	s_axe.start_new_game(2321)
	var wt_before: float = float(s_axe.get_vitals()["carry_weight"])
	var greataxe: Dictionary = s_axe.create_item("greataxe", "iron", "normal")
	s_axe.add_item_to_inventory(greataxe)
	s_axe.equip_item(String(greataxe["uid"]))
	var wt_after: float = float(s_axe.get_vitals()["carry_weight"])
	if wt_after - wt_before < 4.5:
		return "Expected Iron Greataxe to add substantial weight (>= 4.5 kg), added %.2f kg" % (wt_after - wt_before)

	return "OK"


func _find_clear_line(session: Object, length: int) -> Array[Vector2i]:
	var map_size: Vector2i = session.get_map_size()
	var reg: Object = session.get_registry()
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
	for y: int in range(2, map_size.y - 4):
		for x: int in range(2, map_size.x - 4):
			for d: Vector2i in dirs:
				var line: Array[Vector2i] = []
				var ok: bool = true
				for step: int in range(length):
					var p: Vector2i = Vector2i(x, y) + d * step
					var tile: Dictionary = session.get_tile(p)
					if not reg.is_tile_walkable(String(tile.get("tile_id", ""))) or not session.get_entity_at(p).is_empty() or session.has_structure_at(p):
						ok = false
						break
					line.append(p)
				if ok:
					return line
	return []


func _find_blocked_mid_line(session: Object) -> Dictionary:
	var map_size: Vector2i = session.get_map_size()
	var reg: Object = session.get_registry()
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
	for y: int in range(2, map_size.y - 3):
		for x: int in range(2, map_size.x - 3):
			var mid: Vector2i = Vector2i(x, y)
			var mid_tile: Dictionary = session.get_tile(mid)
			if reg.is_tile_walkable(String(mid_tile.get("tile_id", ""))):
				continue
			for d: Vector2i in dirs:
				var p0: Vector2i = mid - d
				var p2: Vector2i = mid + d
				if not session.is_in_bounds(p0) or not session.is_in_bounds(p2):
					continue
				var t0: Dictionary = session.get_tile(p0)
				var t2: Dictionary = session.get_tile(p2)
				if reg.is_tile_walkable(String(t0.get("tile_id", ""))) and reg.is_tile_walkable(String(t2.get("tile_id", ""))):
					if session.get_entity_at(p0).is_empty() and session.get_entity_at(p2).is_empty():
						return {"stand": p0, "mid": mid, "target": p2}
	return {}


func test_04_spear_two_tile_unobstructed_reach_manual_and_auto_combat(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2330)

	var line: Array[Vector2i] = _find_clear_line(session, 4)
	if line.size() < 4:
		return "Could not find a 4-tile clear line on seed 2330"

	var stand: Vector2i = line[0]
	var mid: Vector2i = line[1]
	var target2: Vector2i = line[2]
	var target3: Vector2i = line[3]
	session.set_player_pos_for_test(stand)

	# 1. With sword equipped (reach 1), enemy 2 tiles away is out of range
	var sword: Dictionary = session.create_item("sword", "iron", "normal")
	session.add_item_to_inventory(sword)
	session.equip_item(String(sword["uid"]))
	var golem: Dictionary = session.spawn_enemy_for_test("cave_golem", target2)
	var sword_far: Dictionary = session.attack_enemy(String(golem["uid"]))
	if bool(sword_far.get("ok", true)) or String(sword_far.get("reason", "")) != "out_of_range":
		return "Expected sword to fail at 2 tiles with out_of_range, got %s" % str(sword_far)

	# 2. Equip spear (reach 2) -> manual attack succeeds across unobstructed mid tile
	var spear: Dictionary = session.create_item("spear", "iron", "normal")
	session.add_item_to_inventory(spear)
	session.equip_item(String(spear["uid"]))
	if int(session.get_melee_reach()) != 2:
		return "Expected spear get_melee_reach() == 2, got %d" % int(session.get_melee_reach())

	var manual_res: Dictionary = session.attack_enemy(String(golem["uid"]))
	if not bool(manual_res.get("ok", false)) or String(manual_res.get("action", "")) != "attack":
		return "Expected manual spear attack at 2 tiles to succeed, got %s" % str(manual_res)

	# 3. Auto-Combat with spear strikes from 2 tiles away without stepping closer
	var auto_session: Object = GameSessionScript.new()
	auto_session.start_new_game(2331)
	var auto_line: Array[Vector2i] = _find_clear_line(auto_session, 3)
	if auto_line.size() < 3:
		return "Could not find a 3-tile clear line on seed 2331"
	var auto_stand: Vector2i = auto_line[0]
	var auto_target: Vector2i = auto_line[2]
	auto_session.set_player_pos_for_test(auto_stand)
	var auto_spear: Dictionary = auto_session.create_item("spear", "iron", "normal")
	auto_session.add_item_to_inventory(auto_spear)
	auto_session.equip_item(String(auto_spear["uid"]))
	var golem2: Dictionary = auto_session.spawn_enemy_for_test("cave_golem", auto_target)
	auto_session.set_auto_combat(true, String(golem2["uid"]), "balanced")
	var auto_res: Dictionary = auto_session.step_auto_combat()
	if not bool(auto_res.get("ok", false)) or String(auto_res.get("action", "")) != "attack":
		return "Expected Auto-Combat with spear to attack from 2 tiles away, got %s" % str(auto_res)
	if auto_session.get_player_pos() != auto_stand:
		return "Expected Auto-Combat spear strike to hold position at %s, moved to %s" % [str(auto_stand), str(auto_session.get_player_pos())]
	auto_session.set_auto_combat(false)

	# 4. Enemy 3 tiles away is still out_of_range even with spear
	var far_slime: Dictionary = session.spawn_enemy_for_test("forest_slime", target3)
	var spear_too_far: Dictionary = session.attack_enemy(String(far_slime["uid"]))
	if bool(spear_too_far.get("ok", true)) or String(spear_too_far.get("reason", "")) != "out_of_range":
		return "Expected spear attack at 3 tiles to fail with out_of_range, got %s" % str(spear_too_far)

	# 5. Blocking entity at mid prevents 2-tile spear strike through it
	var blocker: Dictionary = session.spawn_enemy_for_test("forest_slime", mid)
	var behind: Dictionary = session.spawn_enemy_for_test("cave_golem", target2)
	var blocked_by_ent: Dictionary = session.attack_enemy(String(behind["uid"]))
	if bool(blocked_by_ent.get("ok", true)) or String(blocked_by_ent.get("reason", "")) != "blocked":
		return "Expected spear attack blocked by intervening entity at %s, got %s" % [str(mid), str(blocked_by_ent)]
	if blocker.is_empty():
		return "Blocker spawn failed"

	# 6. Blocking terrain obstacle between player and target prevents both manual and Auto-Combat spear strike
	var blocked_setup: Dictionary = _find_blocked_mid_line(session)
	if blocked_setup.is_empty():
		return "Could not find a non-walkable terrain tile flanked by walkable tiles"
	var b_stand: Vector2i = blocked_setup["stand"] as Vector2i
	var b_target: Vector2i = blocked_setup["target"] as Vector2i
	session.set_player_pos_for_test(b_stand)
	var obs_golem: Dictionary = session.spawn_enemy_for_test("cave_golem", b_target)
	var blocked_terrain: Dictionary = session.attack_enemy(String(obs_golem["uid"]))
	if bool(blocked_terrain.get("ok", true)) or String(blocked_terrain.get("reason", "")) != "blocked":
		return "Expected spear attack blocked by terrain obstacle, got %s" % str(blocked_terrain)

	session.restore_stamina(50)
	session.set_auto_combat(true, String(obs_golem["uid"]), "balanced")
	var auto_blocked: Dictionary = session.step_auto_combat()
	if String(auto_blocked.get("action", "")) == "attack":
		return "Auto-Combat must not spear-attack through a blocking terrain obstacle"
	session.set_auto_combat(false)

	return "OK"


func test_05_melee_weapon_tooltips_previews_and_combat_log_formula_free(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2340)

	var forbidden_tooltip: Array[String] = [
		"->",
		"%",
		"base_xp",
		"crit_bonus",
		"x0.",
		"x1.",
		"x2.",
		"round(",
		"Roll ",
	]

	# 1. Weapon tooltips expose Player-Facing Stats and formula-free traits
	for wid: String in ["sword", "dagger", "spear", "greataxe", "mace"]:
		var item: Dictionary = session.create_item(wid, "iron", "fine")
		var tip: String = String(session.format_item_tooltip(item))
		for expected_stat: String in ["Power:", "Dice:", "DV:", "PV:", "Pen:", "Weight:"]:
			if not tip.contains(expected_stat):
				return "Tooltip for %s missing Player-Facing Stat '%s':\n%s" % [wid, expected_stat, tip]
		for tok: String in forbidden_tooltip:
			if tip.contains(tok):
				return "Tooltip for %s contains raw formula token '%s':\n%s" % [wid, tok, tip]
		if wid == "spear" and not tip.contains("Reach: 2"):
			return "Spear tooltip must show Player-Facing Reach: 2, got:\n%s" % tip
		if wid == "dagger" and not (tip.to_lower().contains("dexterity") or tip.to_lower().contains("agile")):
			return "Dagger tooltip should describe Dexterity/Agile trait in RPG prose, got:\n%s" % tip

	# 2. Crafting previews for greataxe, mace, dagger, spear are formula-free
	var ppos: Vector2i = session.get_player_pos()
	session.set_station_at(Vector2i(ppos.x + 1, ppos.y), "anvil")
	session.set_station_at(Vector2i(ppos.x - 1, ppos.y), "sawmill")
	for rec_id: String in ["anvil_greataxe", "anvil_mace", "anvil_dagger", "sawmill_spear"]:
		var prev: Dictionary = session.preview_craft(rec_id, "iron")
		var ptip: String = String(prev.get("tooltip", ""))
		if ptip.is_empty():
			return "Empty crafting preview for %s" % rec_id
		for tok: String in forbidden_tooltip:
			if ptip.contains(tok):
				return "Crafting preview for %s contains raw formula token '%s':\n%s" % [rec_id, tok, ptip]
		if rec_id == "sawmill_spear" and not ptip.contains("Reach 2"):
			return "Spear crafting preview should show Reach 2, got:\n%s" % ptip

	# 3. Combat Action Log entries for all melee weapons stay formula-free
	var log_forbidden: Array[String] = [
		"[Combat]",
		"->",
		"%",
		"EffPV",
		"Max Die",
		"1d4+",
		"1d8+",
		"2d7+",
	]
	var line: Array[Vector2i] = _find_clear_line(session, 3)
	if line.size() < 3:
		return "Could not find clear line for Action Log test"
	session.set_player_pos_for_test(line[0])
	var log_start: int = session.get_action_log().size()
	for wid: String in ["greataxe", "mace", "dagger", "spear"]:
		var w: Dictionary = session.create_item(wid, "iron", "normal")
		session.add_item_to_inventory(w)
		session.equip_item(String(w["uid"]))
		var target_pos: Vector2i = line[2] if wid == "spear" else line[1]
		var enemy: Dictionary = session.spawn_enemy_for_test("cave_golem", target_pos)
		session.restore_stamina(50)
		session.attack_enemy(String(enemy["uid"]))

	var logs: Array[Dictionary] = session.get_action_log()
	for idx: int in range(log_start, logs.size()):
		var txt: String = String(logs[idx].get("text", ""))
		for tok: String in log_forbidden:
			if txt.contains(tok):
				return "Combat Action Log contains raw formula token '%s': %s" % [tok, txt]

	return "OK"
