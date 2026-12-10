extends RefCounted

## Behavioral tests for Ticket #22:
## Racial & Class Feats Enforcement (Mana Body, Fairy Weight Cap & Combat Hooks).

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CombatSystemScript := preload("res://scripts/sim/CombatSystem.gd")

const FORBIDDEN_PROSE_TOKENS: Array[String] = [
	"->",
	"%",
	"base_xp",
	"1d4+",
	"1d6+",
	"1d8+",
	"x0.",
	"x1.",
	"x2.",
	"Lv^",
	"round(",
	"<=",
	">=",
	"[Combat]",
	"[XP",
]


func _check_prose(text: String, context: String) -> String:
	if text.strip_edges().is_empty():
		return "%s must not be empty" % context
	for tok: String in FORBIDDEN_PROSE_TOKENS:
		if text.contains(tok):
			return "%s contains raw formula token '%s': %s" % [context, tok, text]
	return ""


func _find_walkable_adjacent(session: Object, pos: Vector2i) -> Vector2i:
	var reg: Object = session.get_registry()
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cand: Vector2i = pos + d
		if not session.is_in_bounds(cand):
			continue
		var t: Dictionary = session.get_tile(cand)
		if reg.is_tile_walkable(String(t.get("tile_id", ""))) and session.get_entity_at(cand).is_empty():
			return cand
	return Vector2i(-1, -1)


func test_01_human_adaptable_xp_and_potential(_tree: SceneTree) -> String:
	var human: Object = GameSessionScript.new()
	human.start_new_game(2201, {
		"character_name": "Rowan",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	var dwarf: Object = GameSessionScript.new()
	dwarf.start_new_game(2201, {
		"character_name": "Bram",
		"race_id": "dwarf",
		"class_id": "warrior",
		"run_mode": "standard",
	})

	# Human starts with higher baseline attribute Potential across all attributes (e.g. Learning 120% vs 100%)
	var h_learn_pot: float = float(human.get_attribute("learning").get("potential", 0.0))
	var d_learn_pot: float = float(dwarf.get_attribute("learning").get("potential", 0.0))
	if h_learn_pot <= d_learn_pot:
		return "Expected Human baseline Learning Potential (%.1f) > Dwarf (%.1f)" % [h_learn_pot, d_learn_pot]

	# Normalize woodcutting potential to 100% on both to isolate Human's Adaptable XP bonus
	var h_wc_pot: float = float(human.get_skill("woodcutting").get("potential", 100.0))
	var d_wc_pot: float = float(dwarf.get_skill("woodcutting").get("potential", 100.0))
	if not is_equal_approx(h_wc_pot, 100.0):
		human.modify_skill_potential("woodcutting", 100.0 - h_wc_pot)
	if not is_equal_approx(d_wc_pot, 100.0):
		dwarf.modify_skill_potential("woodcutting", 100.0 - d_wc_pot)

	human.gain_skill_xp("woodcutting", 20.0, "Chopping")
	dwarf.gain_skill_xp("woodcutting", 20.0, "Chopping")

	var h_xp: float = float(human.get_skill("woodcutting").get("xp", 0.0))
	var d_xp: float = float(dwarf.get_skill("woodcutting").get("xp", 0.0))
	if h_xp <= d_xp:
		return "Expected Human Adaptable feat to grant bonus skill XP (human=%.2f, dwarf=%.2f)" % [h_xp, d_xp]
	if not is_equal_approx(d_xp, 20.0):
		return "Expected non-Human base skill XP to remain 20.0, got %.2f" % d_xp

	return "OK"


func test_02_elf_elven_grace_mp_regen_and_accuracy(_tree: SceneTree) -> String:
	var elf: Object = GameSessionScript.new()
	elf.start_new_game(2202, {
		"character_name": "Sylvi",
		"race_id": "elf",
		"class_id": "ranger",
		"run_mode": "standard",
	})
	var human: Object = GameSessionScript.new()
	human.start_new_game(2202, {
		"character_name": "Aric",
		"race_id": "human",
		"class_id": "ranger",
		"run_mode": "standard",
	})

	# Ranged & magic accuracy bonuses via Elven Grace
	var elf_ranged_mod: int = int(elf.compute_ranged_to_hit_modifier(3))
	var hum_ranged_mod: int = int(human.compute_ranged_to_hit_modifier(3))
	if elf_ranged_mod <= hum_ranged_mod:
		return "Expected Elf Elven Grace ranged accuracy (%d) > Human (%d)" % [elf_ranged_mod, hum_ranged_mod]

	var elf_magic_mod: int = int(elf.compute_magic_to_hit_modifier())
	var hum_magic_mod: int = int(human.compute_magic_to_hit_modifier())
	if elf_magic_mod <= hum_magic_mod:
		return "Expected Elf Elven Grace magic accuracy (%d) > Human (%d)" % [elf_magic_mod, hum_magic_mod]

	# Faster passive MP regen over turns
	elf.consume_mp(20)
	human.consume_mp(20)
	var elf_mp0: int = int(elf.get_vitals().get("mp", 0))
	var hum_mp0: int = int(human.get_vitals().get("mp", 0))
	elf.perform_physical_action("scout", 0, 4)
	human.perform_physical_action("scout", 0, 4)
	var elf_gain: int = int(elf.get_vitals().get("mp", 0)) - elf_mp0
	var hum_gain: int = int(human.get_vitals().get("mp", 0)) - hum_mp0
	if elf_gain <= hum_gain:
		return "Expected Elf passive MP regen (%d) > Human (%d) over 4 turns" % [elf_gain, hum_gain]

	return "OK"


func test_03_dwarf_stout_frame_potential_and_encumbrance(_tree: SceneTree) -> String:
	var dwarf: Object = GameSessionScript.new()
	dwarf.start_new_game(2203, {
		"character_name": "Dain",
		"race_id": "dwarf",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	var human: Object = GameSessionScript.new()
	human.start_new_game(2203, {
		"character_name": "Garrick",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})

	# Mining & Crafting Potential boost
	var d_mine_pot: float = float(dwarf.get_skill("mining").get("potential", 0.0))
	var d_craft_pot: float = float(dwarf.get_skill("crafting").get("potential", 0.0))
	if d_mine_pot < 125.0 or d_craft_pot < 125.0:
		return "Expected Dwarf mining/crafting Potential >= 125%%, got mining=%.1f crafting=%.1f" % [d_mine_pot, d_craft_pot]

	# Reduced encumbrance stamina penalty at 105% load
	var d_max_wt: float = float(dwarf.get_vitals().get("max_carry_weight", 25.0))
	var h_max_wt: float = float(human.get_vitals().get("max_carry_weight", 25.0))
	dwarf.set_carry_weight(d_max_wt * 1.05)
	human.set_carry_weight(h_max_wt * 1.05)
	var d_enc: Dictionary = dwarf.get_encumbrance_state()
	var h_enc: Dictionary = human.get_encumbrance_state()
	if String(d_enc.get("tier", "")) != "encumbered":
		return "Expected Dwarf at 105%% load to be encumbered, got %s" % str(d_enc)
	if int(d_enc.get("extra_stamina_cost", 99)) >= int(h_enc.get("extra_stamina_cost", 0)):
		return "Expected Dwarf reduced encumbrance stamina penalty (%d) < Human (%d)" % [
			int(d_enc.get("extra_stamina_cost", 99)),
			int(h_enc.get("extra_stamina_cost", 0)),
		]

	# Higher overburdened threshold: at 160% load, Human is blocked while Dwarf can still move
	dwarf.set_carry_weight(d_max_wt * 1.60)
	human.set_carry_weight(h_max_wt * 1.60)
	if not bool(human.get_encumbrance_state().get("movement_blocked", false)):
		return "Expected Human at 160%% load to be overburdened/blocked"
	if bool(dwarf.get_encumbrance_state().get("movement_blocked", true)):
		return "Expected Dwarf Stout Frame at 160%% load to still allow movement"

	return "OK"


func test_04_beastkin_ferocity_hunger_and_melee_combat(_tree: SceneTree) -> String:
	var beast: Object = GameSessionScript.new()
	beast.start_new_game(2204, {
		"character_name": "Fenris",
		"race_id": "beastkin",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	var human: Object = GameSessionScript.new()
	human.start_new_game(2204, {
		"character_name": "Aldric",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})

	# 1. Faster hunger drain over 20 turns
	var b_h0: int = int(beast.get_vitals().get("hunger", 100))
	var h_h0: int = int(human.get_vitals().get("hunger", 100))
	for _i: int in range(20):
		beast.wait_turn()
		human.wait_turn()
	var b_drain: int = b_h0 - int(beast.get_vitals().get("hunger", 100))
	var h_drain: int = h_h0 - int(human.get_vitals().get("hunger", 100))
	if b_drain <= h_drain:
		return "Expected Beastkin faster hunger drain (%d) > Human (%d) over 20 turns" % [b_drain, h_drain]

	# 2. Melee crit bonus + low-HP ferocity damage bonus below 50% HP
	var b_mods_full: Dictionary = beast.get_melee_feat_modifiers(false)
	var h_mods_full: Dictionary = human.get_melee_feat_modifiers(false)
	if float(b_mods_full.get("crit_bonus", 0.0)) <= float(h_mods_full.get("crit_bonus", 0.0)):
		return "Expected Beastkin melee crit bonus > Human: beast=%s human=%s" % [str(b_mods_full), str(h_mods_full)]
	if int(b_mods_full.get("damage_bonus", 0)) != 0:
		return "Expected Beastkin ferocity damage bonus to be 0 at full HP, got %s" % str(b_mods_full)

	# Drop Beastkin below 50% HP and attack an enemy
	var max_hp: int = int(beast.get_vitals().get("max_hp", 100))
	var cur_hp: int = int(beast.get_vitals().get("hp", 100))
	var drop_amt: int = cur_hp - int(floor(float(max_hp) * 0.40))
	beast.apply_damage(drop_amt, "test_wound")
	var b_mods_low: Dictionary = beast.get_melee_feat_modifiers(false)
	if int(b_mods_low.get("damage_bonus", 0)) <= 0 or not bool(b_mods_low.get("ferocity_active", false)):
		return "Expected Beastkin low-HP ferocity damage bonus below 50%% HP, got %s" % str(b_mods_low)

	# Live melee attack below 50% HP triggers ferocity
	var adj: Vector2i = _find_walkable_adjacent(beast, beast.get_player_pos())
	var enemy: Dictionary = beast.spawn_enemy_for_test("forest_slime", adj)
	var saw_ferocity_hit: bool = false
	for _try: int in range(6):
		var atk: Dictionary = beast.attack_enemy(String(enemy["uid"]))
		var cres: Dictionary = atk.get("combat_result", {})
		if bool(cres.get("hit", false)):
			if bool(cres.get("ferocity_triggered", false)):
				saw_ferocity_hit = true
			break
	if not saw_ferocity_hit:
		return "Expected live melee hit below 50%% HP to trigger Beastkin Ferocity"

	return "OK"


func test_05_fairy_fey_nimbleness_dv_and_weight_cap_prose(_tree: SceneTree) -> String:
	var fairy: Object = GameSessionScript.new()
	fairy.start_new_game(2205, {
		"character_name": "Pip",
		"race_id": "fairy",
		"class_id": "rogue",
		"run_mode": "standard",
	})
	var human: Object = GameSessionScript.new()
	human.start_new_game(2205, {
		"character_name": "Bryn",
		"race_id": "human",
		"class_id": "rogue",
		"run_mode": "standard",
	})

	# 1. Natural DV evasion bonus
	var f_def: Dictionary = fairy.get_player_defense_stats()
	var h_def: Dictionary = human.get_player_defense_stats()
	if int(f_def.get("feat_dv", 0)) <= 0 or int(f_def.get("dv", 0)) <= int(h_def.get("dv", 0)):
		return "Expected Fairy natural DV bonus > 0 and total DV > Human: fairy=%s human=%s" % [str(f_def), str(h_def)]

	# 2. Heavy armor (>2.5 kg) and heavy weapon (>2.5 kg) are blocked for Fairy with plain-prose Action Log & tooltip
	var heavy_armor: Dictionary = fairy.create_item("armor", "iron", "normal")
	if float(heavy_armor.get("weight", 0.0)) <= 2.5:
		return "Test setup error: expected iron cuirass weight > 2.5, got %.2f" % float(heavy_armor.get("weight", 0.0))
	fairy.add_item_to_inventory(heavy_armor)

	var log_before: int = fairy.get_action_log().size()
	var eq_res: Dictionary = fairy.equip_item(String(heavy_armor["uid"]))
	if bool(eq_res.get("ok", true)) or String(eq_res.get("reason", "")) != "too_heavy_for_fairy":
		return "Expected Fairy equip of >2.5 kg armor to fail with 'too_heavy_for_fairy', got %s" % str(eq_res)
	if not (fairy.get_equipment().get("armor", {}) as Dictionary).is_empty():
		return "Blocked heavy armor must not be equipped in armor slot"

	# Verify plain-prose Action Log message
	var logs: Array[Dictionary] = fairy.get_action_log()
	var saw_block_log: bool = false
	for idx: int in range(log_before, logs.size()):
		var txt: String = String(logs[idx].get("text", ""))
		var err: String = _check_prose(txt, "Fairy equip block Action Log")
		if not err.is_empty():
			return err
		if txt.to_lower().contains("heavy") and txt.to_lower().contains("fairy"):
			saw_block_log = true
	if not saw_block_log:
		return "Expected plain-prose Action Log explaining Fairy cannot equip heavy gear"

	# Verify plain-prose tooltip message on heavy item
	var heavy_tip: String = String(fairy.format_item_tooltip(heavy_armor))
	if not heavy_tip.to_lower().contains("heavy") or not heavy_tip.to_lower().contains("fairy"):
		return "Expected heavy item tooltip for Fairy to explain weight restriction: %s" % heavy_tip
	var tip_err: String = _check_prose(heavy_tip, "Fairy heavy item tooltip")
	if not tip_err.is_empty():
		return tip_err

	# 3. Light gear (<= 2.5 kg, e.g. wooden helm 2.0 kg or iron dagger 0.9 kg) CAN be equipped by Fairy
	var light_helm: Dictionary = fairy.create_item("helm", "wood", "normal")
	if float(light_helm.get("weight", 99.0)) > 2.5:
		return "Test setup error: expected wood helm weight <= 2.5, got %.2f" % float(light_helm.get("weight", 99.0))
	fairy.add_item_to_inventory(light_helm)
	var light_res: Dictionary = fairy.equip_item(String(light_helm["uid"]))
	if not bool(light_res.get("ok", false)):
		return "Expected Fairy to equip <=2.5 kg helm, got %s" % str(light_res)

	# 4. Fairy Warrior starting heavy armor (>2.5 kg) must not be auto-equipped illegally
	var fairy_war: Object = GameSessionScript.new()
	fairy_war.start_new_game(2205, {
		"character_name": "Tink",
		"race_id": "fairy",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	var fw_armor: Dictionary = fairy_war.get_equipment().get("armor", {})
	if not fw_armor.is_empty() and float(fw_armor.get("weight", 0.0)) > 2.5:
		return "Fairy Warrior must not auto-equip starting armor heavier than 2.5 kg: %s" % str(fw_armor)

	return "OK"


func test_06_warrior_bulwark_pv_and_cheaper_withstand(_tree: SceneTree) -> String:
	var warrior: Object = GameSessionScript.new()
	warrior.start_new_game(2206, {
		"character_name": "Gideon",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	var rogue: Object = GameSessionScript.new()
	rogue.start_new_game(2206, {
		"character_name": "Vex",
		"race_id": "human",
		"class_id": "rogue",
		"run_mode": "standard",
	})

	# Unequip armor on warrior so we compare pure Bulwark feat PV bonus
	warrior.unequip_slot("armor")
	var w_def: Dictionary = warrior.get_player_defense_stats()
	var r_def: Dictionary = rogue.get_player_defense_stats()
	if int(w_def.get("feat_pv", 0)) <= 0 or int(w_def.get("pv", 0)) <= int(r_def.get("pv", 0)):
		return "Expected Warrior Bulwark bonus PV > 0 and > Rogue: warrior=%s rogue=%s" % [str(w_def), str(r_def)]

	# Cheaper Stamina Withstand
	var w_cost: int = int(warrior.get_withstand_stamina_cost())
	var r_cost: int = int(rogue.get_withstand_stamina_cost())
	if w_cost >= r_cost or w_cost <= 0:
		return "Expected Warrior Bulwark Withstand cost (%d) < Rogue (%d)" % [w_cost, r_cost]

	# Verify live Stamina Withstand consumes Warrior's cheaper cost (and succeeds at stamina between w_cost and r_cost - 1)
	warrior.set_auto_combat(true, "", "defensive")
	var cur_sta: int = int(warrior.get_vitals().get("stamina", 100))
	warrior.consume_stamina(cur_sta - w_cost)
	var ws_res: Dictionary = warrior.apply_combat_damage_to_player(999, "Cave Golem")
	if not bool(ws_res.get("withstood", false)) or int(warrior.get_vitals().get("hp", 0)) != 1:
		return "Expected Warrior Bulwark to withstand lethal blow with exactly %d stamina, got %s" % [w_cost, str(ws_res)]
	if int(warrior.get_vitals().get("stamina", -1)) != 0:
		return "Expected Warrior Stamina to drop to 0 after spending %d on Withstand" % w_cost

	return "OK"


func test_07_rogue_ambush_crit_and_undamaged_first_hit(_tree: SceneTree) -> String:
	var rogue: Object = GameSessionScript.new()
	rogue.start_new_game(2207, {
		"character_name": "Nyx",
		"race_id": "human",
		"class_id": "rogue",
		"run_mode": "standard",
	})
	var warrior: Object = GameSessionScript.new()
	warrior.start_new_game(2207, {
		"character_name": "Tor",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})

	# Bonus crit chance and undamaged first-hit damage bonus
	var r_undamaged: Dictionary = rogue.get_melee_feat_modifiers(true)
	var r_wounded: Dictionary = rogue.get_melee_feat_modifiers(false)
	var w_undamaged: Dictionary = warrior.get_melee_feat_modifiers(true)
	if float(r_undamaged.get("crit_bonus", 0.0)) <= float(w_undamaged.get("crit_bonus", 0.0)):
		return "Expected Rogue Ambush crit bonus > Warrior: rogue=%s warrior=%s" % [str(r_undamaged), str(w_undamaged)]
	if int(r_undamaged.get("damage_bonus", 0)) <= int(r_wounded.get("damage_bonus", 0)):
		return "Expected Rogue Ambush extra damage on undamaged foe (%s) > wounded foe (%s)" % [str(r_undamaged), str(r_wounded)]
	if not bool(r_undamaged.get("ambush_active", false)) or bool(r_wounded.get("ambush_active", true)):
		return "Expected ambush_active true only for undamaged target"

	# Live combat: first hit on undamaged Cave Golem triggers Ambush; second hit on wounded Cave Golem does NOT
	var adj: Vector2i = _find_walkable_adjacent(rogue, rogue.get_player_pos())
	var golem: Dictionary = rogue.spawn_enemy_for_test("cave_golem", adj)
	var euid: String = String(golem["uid"])

	var first_hit_ambushed: bool = false
	var second_hit_ambushed: bool = true
	var hits_landed: int = 0
	for _i: int in range(12):
		var atk: Dictionary = rogue.attack_enemy(euid)
		if not bool(atk.get("ok", false)):
			break
		var cres: Dictionary = atk.get("combat_result", {})
		if bool(cres.get("hit", false)):
			hits_landed += 1
			if hits_landed == 1:
				first_hit_ambushed = bool(cres.get("ambush_triggered", false))
			elif hits_landed == 2:
				second_hit_ambushed = bool(cres.get("ambush_triggered", false))
				break
	if hits_landed < 2:
		return "Test setup: expected at least 2 hits landed on Cave Golem, got %d" % hits_landed
	if not first_hit_ambushed:
		return "Expected first hit against undamaged Cave Golem to trigger Rogue Ambush"
	if second_hit_ambushed:
		return "Expected second hit against already-wounded Cave Golem NOT to trigger Rogue Ambush"

	return "OK"


func test_08_ranger_eagle_eye_and_mage_arcane_flow(_tree: SceneTree) -> String:
	var ranger: Object = GameSessionScript.new()
	ranger.start_new_game(2208, {
		"character_name": "Kestrel",
		"race_id": "human",
		"class_id": "ranger",
		"run_mode": "standard",
	})
	var warrior: Object = GameSessionScript.new()
	warrior.start_new_game(2208, {
		"character_name": "Bryn",
		"race_id": "human",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	var mage: Object = GameSessionScript.new()
	mage.start_new_game(2208, {
		"character_name": "Sera",
		"race_id": "human",
		"class_id": "mage",
		"run_mode": "standard",
	})

	# Ranger Eagle Eye: +1 ranged reach and reduced distance accuracy penalty
	if int(ranger.get_ranged_reach_bonus()) != 1 or int(warrior.get_ranged_reach_bonus()) != 0:
		return "Expected Ranger +1 ranged reach bonus vs Warrior 0"
	if int(ranger.get_effective_weapon_range(4)) != 5 or int(warrior.get_effective_weapon_range(4)) != 4:
		return "Expected Ranger effective range 5 for base-4 bow vs Warrior 4"
	if int(ranger.get_effective_weapon_range(1)) != 1:
		return "Eagle Eye must not extend melee (range 1) reach"
	var r_pen: int = int(ranger.compute_ranged_distance_penalty(4))
	var w_pen: int = int(warrior.compute_ranged_distance_penalty(4))
	if r_pen >= w_pen:
		return "Expected Ranger Eagle Eye distance accuracy penalty (%d) < Warrior (%d) at range 4" % [r_pen, w_pen]

	# Mage Arcane Flow: larger MP pool and reduced Spell MP costs
	var mage_max_mp: int = int(mage.get_vitals().get("max_mp", 0))
	var war_max_mp: int = int(warrior.get_vitals().get("max_mp", 0))
	if mage_max_mp <= war_max_mp + 20:
		return "Expected Mage Arcane Flow max_mp (%d) significantly larger than Warrior (%d)" % [mage_max_mp, war_max_mp]

	var mage_cost_10: int = int(mage.get_effective_spell_mp_cost(10))
	var war_cost_10: int = int(warrior.get_effective_spell_mp_cost(10))
	if mage_cost_10 >= war_cost_10 or mage_cost_10 <= 0:
		return "Expected Mage Arcane Flow to reduce 10 MP spell cost (%d) < Warrior (%d)" % [mage_cost_10, war_cost_10]

	return "OK"


func test_09_executioner_mana_body_overflow_priority_and_party_hooks(_tree: SceneTree) -> String:
	var exec: Object = GameSessionScript.new()
	exec.start_new_game(2209, {
		"character_name": "Malakor",
		"race_id": "human",
		"class_id": "executioner",
		"run_mode": "standard",
	})

	# 1. Lethal blow with Auto-Combat ON and plenty of MP + Stamina:
	# Mana Body MUST redirect overflow to MP BEFORE Stamina Withstand or collapse!
	exec.set_auto_combat(true, "", "defensive")
	var v0: Dictionary = exec.get_vitals()
	var hp0: int = int(v0["hp"])
	var mp0: int = int(v0["mp"])
	var sta0: int = int(v0["stamina"])
	if hp0 > 10:
		exec.apply_damage(hp0 - 10, "test_setup")

	# Take 25 damage at 10 HP: 9 HP taken (down to 1 HP), 16 overflow drained from MP
	var mb_res: Dictionary = exec.apply_combat_damage_to_player(25, "Cave Golem")
	if not bool(mb_res.get("mana_body_triggered", false)):
		return "Expected Executioner Mana Body to trigger on lethal blow, got %s" % str(mb_res)
	if bool(mb_res.get("withstood", false)) or bool(mb_res.get("collapsed", false)):
		return "Mana Body must preempt Stamina Withstand and collapse, got %s" % str(mb_res)
	var v1: Dictionary = exec.get_vitals()
	if int(v1["hp"]) != 1:
		return "Expected Mana Body to leave player at 1 HP, got %d" % int(v1["hp"])
	if int(v1["mp"]) != mp0 - 16:
		return "Expected Mana Body to drain 16 overflow MP (%d -> %d), got %d" % [mp0, mp0 - 16, int(v1["mp"])]
	if int(v1["stamina"]) != sta0:
		return "Expected Stamina to remain untouched (%d) when Mana Body absorbs lethal blow, got %d" % [sta0, int(v1["stamina"])]

	# 2. Lethal blow exceeding remaining MP falls through to Stamina Withstand when Auto-Combat ON
	var mp_before_fallthrough: int = int(exec.get_vitals()["mp"])
	var sta_before_fallthrough: int = int(exec.get_vitals()["stamina"])
	var huge_dmg: int = mp_before_fallthrough + 40
	var ft_res: Dictionary = exec.apply_combat_damage_to_player(huge_dmg, "Cave Golem")
	if not bool(ft_res.get("withstood", false)) or bool(ft_res.get("collapsed", false)):
		return "Expected Stamina Withstand to catch overflow after Mana Body empties MP, got %s" % str(ft_res)
	var v2: Dictionary = exec.get_vitals()
	if int(v2["mp"]) != 0 or int(v2["hp"]) != 1 or int(v2["stamina"]) >= sta_before_fallthrough:
		return "Expected MP=0, HP=1, and Stamina consumed after Mana Body -> Withstand fallback, got %s" % str(v2)

	# 3. With MP=0 and Auto-Combat OFF, lethal blow triggers normal collapse
	exec.set_auto_combat(false)
	var collapses_before: int = int(exec.get_collapse_count())
	var col_res: Dictionary = exec.apply_combat_damage_to_player(50, "Cave Golem")
	if not bool(col_res.get("collapsed", false)) or int(exec.get_collapse_count()) != collapses_before + 1:
		return "Expected normal collapse when MP is 0 and Stamina Withstand is unavailable, got %s" % str(col_res)

	# 4. Respects ADR-0002 Party/Companion combat hooks:
	# When a companion absorbs part of a hit (post_mitigation_absorb) or redirects it (pre_hit_redirect),
	# Mana Body only sees the post-hook damage (or none at all when redirected).
	var exec2: Object = GameSessionScript.new()
	exec2.start_new_game(2210, {
		"character_name": "Vael",
		"race_id": "human",
		"class_id": "executioner",
		"run_mode": "standard",
	})
	exec2.recruit_companion("homestead_goat")
	exec2.mount_companion("homestead_goat")
	var v_hook0: Dictionary = exec2.get_vitals()
	exec2.apply_damage(int(v_hook0["hp"]) - 5, "test_setup")
	var mp_hook0: int = int(exec2.get_vitals()["mp"])
	# Force mount intercept hook deterministically via register_combat_hook to verify Mana Body is NOT invoked on redirected hit
	var goat: Dictionary = exec2.get_companion_state("homestead_goat")
	exec2.register_combat_hook("pre_target_selection", func(_atk: Dictionary, _def: Dictionary) -> Dictionary:
		return {
			"name": String(goat.get("name", "Homestead Goat")),
			"companion_id": "homestead_goat",
			"hook_reason": "mount_intercept",
			"dv": 0,
			"pv": 0,
			"elevation": 0,
		}
	)
	var adj: Vector2i = _find_walkable_adjacent(exec2, exec2.get_player_pos())
	var golem: Dictionary = exec2.spawn_enemy_for_test("cave_golem", adj)
	# Let enemy take a turn adjacent to mounted Executioner
	exec2.wait_turn()
	var mp_hook1: int = int(exec2.get_vitals()["mp"])
	if mp_hook1 < mp_hook0:
		return "Mana Body must NOT drain player MP when Mount/Companion hook redirected the enemy hit (%d -> %d)" % [mp_hook0, mp_hook1]
	var goat_after: Dictionary = exec2.get_companion_state("homestead_goat")
	if int(goat_after.get("hp", 999)) >= int(goat.get("hp", 0)):
		return "Expected mounted companion to take the redirected hit instead of player"

	return "OK"


func test_10_all_feat_logs_and_tooltips_formula_free(_tree: SceneTree) -> String:
	var exec: Object = GameSessionScript.new()
	exec.start_new_game(2211, {
		"character_name": "Kael",
		"race_id": "beastkin",
		"class_id": "executioner",
		"run_mode": "standard",
	})
	var log_start: int = exec.get_action_log().size()
	var hp0: int = int(exec.get_vitals()["hp"])
	exec.apply_damage(hp0 - 5, "test_wound")
	exec.apply_combat_damage_to_player(20, "Cave Golem")

	var adj: Vector2i = _find_walkable_adjacent(exec, exec.get_player_pos())
	var slime: Dictionary = exec.spawn_enemy_for_test("forest_slime", adj)
	exec.attack_enemy(String(slime["uid"]))

	var logs: Array[Dictionary] = exec.get_action_log()
	var saw_mana_body_log: bool = false
	for idx: int in range(log_start, logs.size()):
		var txt: String = String(logs[idx].get("text", ""))
		var err: String = _check_prose(txt, "Feat Action Log")
		if not err.is_empty():
			return err
		if txt.to_lower().contains("mana"):
			saw_mana_body_log = true
	if not saw_mana_body_log:
		return "Expected plain-prose Action Log entry when Executioner Mana Body triggers"

	return "OK"
