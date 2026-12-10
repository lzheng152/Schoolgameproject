extends RefCounted

## Behavioral tests for Character Progression, Potential, and Survival Vitals at the GameSession seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")


func test_01_attributes_and_skills_initial_state_and_xp_thresholds(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	var attrs: Dictionary = session.get_attributes()
	var skills: Dictionary = session.get_skills()

	var expected_attrs: Array[String] = ["strength", "endurance", "dexterity", "perception", "learning", "magic"]
	if attrs.size() != 6:
		return "Expected 6 attributes, got %d" % attrs.size()
	for attr_id: String in expected_attrs:
		if not attrs.has(attr_id):
			return "Missing attribute: %s" % attr_id
		var a: Dictionary = attrs[attr_id]
		if int(a.get("level", 0)) != 1:
			return "Expected attribute %s to start at Level 1, got %s" % [attr_id, str(a.get("level"))]
		if not is_equal_approx(float(a.get("potential", 0.0)), 100.0):
			return "Expected attribute %s to start at 100%% Potential, got %s" % [attr_id, str(a.get("potential"))]
		if int(a.get("required_xp", 0)) != 50:
			return "Expected Level 1 required_xp == 50 (round(50 * 1^1.35)), got %s" % str(a.get("required_xp"))

	var expected_skills: Array[String] = [
		"mining", "woodcutting", "crafting", "cooking",
		"farming", "swordsmanship", "archery", "evasion", "fishing",
	]
	if skills.size() < expected_skills.size():
		return "Expected at least %d skills, got %d" % [expected_skills.size(), skills.size()]
	for skill_id: String in expected_skills:
		if not skills.has(skill_id):
			return "Missing skill: %s" % skill_id
		var s: Dictionary = skills[skill_id]
		if int(s.get("level", 0)) != 1:
			return "Expected skill %s to start at Level 1, got %s" % [skill_id, str(s.get("level"))]
		if not is_equal_approx(float(s.get("potential", 0.0)), 100.0):
			return "Expected skill %s to start at 100%% Potential, got %s" % [skill_id, str(s.get("potential"))]
		if int(s.get("required_xp", 0)) != 50:
			return "Expected Level 1 skill required_xp == 50, got %s" % str(s.get("required_xp"))

	# Verify worked threshold examples: Lv1=50, Lv2=127, Lv3=220
	if int(session.get_required_xp_for_level(1)) != 50:
		return "Expected required XP for Lv1 = 50"
	if int(session.get_required_xp_for_level(2)) != 127:
		return "Expected required XP for Lv2 = 127, got %d" % int(session.get_required_xp_for_level(2))
	if int(session.get_required_xp_for_level(3)) != 220:
		return "Expected required XP for Lv3 = 220, got %d" % int(session.get_required_xp_for_level(3))

	return "OK"


func test_02_potential_multiplier_clamping_decay_and_linked_attribute_xp(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# Clamping checks: upper cap 300%, lower floor 20%
	session.modify_skill_potential("mining", 500.0, "test_boost")
	var mining_capped: Dictionary = session.get_skill("mining")
	if not is_equal_approx(float(mining_capped.get("potential", 0.0)), 300.0):
		return "Expected potential upper clamp at 300%%, got %s" % str(mining_capped.get("potential"))

	session.modify_skill_potential("mining", -1000.0, "test_drain")
	var mining_floored: Dictionary = session.get_skill("mining")
	if not is_equal_approx(float(mining_floored.get("potential", 0.0)), 20.0):
		return "Expected potential lower clamp at 20%%, got %s" % str(mining_floored.get("potential"))

	# Set Mining back to 150% Potential: 20 base XP * 1.5 = 30 effective XP.
	# Linked parent attribute (Strength, at 100% Potential) gets 50% of base XP = 10 base XP * 1.0 = 10 effective XP.
	session.modify_skill_potential("mining", 130.0, "set_150")
	var xp_res: Dictionary = session.gain_skill_xp("mining", 20.0, "Mining Ore")
	if not bool(xp_res.get("ok", false)):
		return "Expected gain_skill_xp to succeed"
	var mining_after: Dictionary = session.get_skill("mining")
	var str_after: Dictionary = session.get_attribute("strength")
	if not is_equal_approx(float(mining_after.get("xp", -1.0)), 30.0):
		return "Expected Mining XP == 30.0 (20 * 150%%), got %s" % str(mining_after.get("xp"))
	if not is_equal_approx(float(str_after.get("xp", -1.0)), 10.0):
		return "Expected Strength linked XP == 10.0 (20 * 50%% * 100%%), got %s" % str(str_after.get("xp"))

	# Verify Action Log contains clean RPG progression prose for Mining and linked Strength
	var found_prose_log: bool = false
	for entry: Dictionary in session.get_action_log():
		var txt: String = String(entry.get("text", ""))
		if txt.contains("Mining") and txt.contains("Strength"):
			found_prose_log = true
			break
	if not found_prose_log:
		return "Expected Action Log to include progression prose for Mining and linked Strength"

	# Level up Woodcutting (Lv1, 100% Pot -> needs 50 XP): grant 50 base XP -> Lv2, Potential drops 100% -> 85%, req XP 127
	session.gain_skill_xp("woodcutting", 50.0, "Chopping Timber")
	var wc_lv2: Dictionary = session.get_skill("woodcutting")
	if int(wc_lv2.get("level", 0)) != 2:
		return "Expected Woodcutting to reach Lv2, got %s" % str(wc_lv2.get("level"))
	if not is_equal_approx(float(wc_lv2.get("potential", 0.0)), 85.0):
		return "Expected Woodcutting Potential to decay to 85%% on level-up, got %s" % str(wc_lv2.get("potential"))
	if int(wc_lv2.get("required_xp", 0)) != 127:
		return "Expected Woodcutting Lv2 required_xp == 127, got %s" % str(wc_lv2.get("required_xp"))

	# Repeated level-ups on Magic attribute must decay Potential by 15% per level and stop at 20% minimum
	for _i: int in range(8):
		var cur_mag: Dictionary = session.get_attribute("magic")
		var req: float = float(cur_mag.get("required_xp", 50))
		var pot: float = float(cur_mag.get("potential", 100.0))
		var needed_base: float = (req / (pot / 100.0)) + 1.0
		session.gain_attribute_xp("magic", needed_base, "Arcane Study")
	var mag_final: Dictionary = session.get_attribute("magic")
	if int(mag_final.get("level", 0)) < 9:
		return "Expected Magic to level up 8 times to Lv9+, got %s" % str(mag_final.get("level"))
	if not is_equal_approx(float(mag_final.get("potential", 0.0)), 20.0):
		return "Expected Magic Potential floor at 20%% after repeated level-ups, got %s" % str(mag_final.get("potential"))

	return "OK"


func test_03_stamina_exhaustion_and_hunger_starvation(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# Drain stamina to 0
	session.consume_stamina(100)
	if int(session.get_vitals()["stamina"]) != 0:
		return "Expected stamina == 0 after consuming 100"

	# Physical movement must be blocked at 0 stamina with a clear log warning
	var pos_before: Vector2i = session.get_player_pos()
	var move_res: Dictionary = session.move_player(Vector2i(1, 0))
	if bool(move_res.get("ok", true)) or String(move_res.get("reason", "")) != "exhausted":
		return "Expected move_player to be blocked with reason 'exhausted' at 0 stamina, got %s" % str(move_res)
	if session.get_player_pos() != pos_before:
		return "Player must not move when exhausted"

	var act_res: Dictionary = session.perform_physical_action("Chop Tree", 5, 3, "woodcutting", 15.0)
	if bool(act_res.get("ok", true)) or String(act_res.get("reason", "")) != "exhausted":
		return "Expected physical action to be blocked when exhausted, got %s" % str(act_res)

	var found_exhaust_warn: bool = false
	for entry: Dictionary in session.get_action_log():
		if String(entry.get("text", "")).to_lower().contains("stamina"):
			found_exhaust_warn = true
			break
	if not found_exhaust_warn:
		return "Expected clear stamina exhaustion warning in Action Log"

	# Waiting while Hunger > 0 restores stamina and allows movement again
	session.wait_turn()
	if int(session.get_vitals()["stamina"]) <= 0:
		return "Expected waiting with Hunger > 0 to passively restore stamina"
	var move_after_rest: Dictionary = session.move_player(Vector2i(1, 0))
	if not bool(move_after_rest.get("ok", false)):
		return "Expected movement to succeed after recovering stamina, got %s" % str(move_after_rest)

	# Starvation: Hunger == 0 blocks passive recovery and drains HP gradually
	session.consume_stamina(50)
	session.apply_damage(20, "test_scrape")
	session.consume_hunger(200.0)
	var v_before_starve: Dictionary = session.get_vitals()
	if int(v_before_starve["hunger"]) != 0:
		return "Expected hunger == 0, got %s" % str(v_before_starve["hunger"])
	var hp_before_starve: int = int(v_before_starve["hp"])
	var sta_before_starve: int = int(v_before_starve["stamina"])

	session.wait_turn()
	var v_after_starve: Dictionary = session.get_vitals()
	if int(v_after_starve["stamina"]) > sta_before_starve:
		return "Passive stamina recovery must be blocked when Hunger == 0"
	if int(v_after_starve["hp"]) >= hp_before_starve:
		return "Expected gradual HP drain when Hunger == 0 (before=%d, after=%d)" % [hp_before_starve, int(v_after_starve["hp"])]

	return "OK"


func test_04_two_tier_encumbrance_and_strength_scaling(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# Strength Lv 1 -> carry capacity = 15 + 1*2 = 17.0 kg
	if not is_equal_approx(float(session.get_vitals()["max_carry_weight"]), 17.0):
		return "Expected 17.0 kg carry capacity at Strength Lv1"

	# Level up Strength to Lv 2 -> carry capacity = 15 + 2*2 = 19.0 kg
	session.gain_attribute_xp("strength", 50.0, "Heavy Lifting")
	if int(session.get_attribute("strength")["level"]) != 2:
		return "Expected Strength Lv2"
	if not is_equal_approx(float(session.get_vitals()["max_carry_weight"]), 19.0):
		return "Expected 19.0 kg carry capacity at Strength Lv2, got %s" % str(session.get_vitals()["max_carry_weight"])

	# Normal load (<100%): 10.0 kg -> 1 stamina per move
	session.set_carry_weight(10.0)
	if String(session.get_encumbrance_state()["tier"]) != "normal":
		return "Expected 'normal' encumbrance tier at 10.0/19.0 kg"
	var sta0: int = int(session.get_vitals()["stamina"])
	session.move_player(Vector2i(1, 0))
	var normal_cost: int = sta0 - int(session.get_vitals()["stamina"])
	if normal_cost != 1:
		return "Expected normal move to cost 1 stamina, cost was %d" % normal_cost

	# Tier 1 Encumbered (100%..150%): 19.0 kg -> +2 stamina cost per move (total 3)
	session.set_carry_weight(19.0)
	var enc1: Dictionary = session.get_encumbrance_state()
	if String(enc1["tier"]) != "encumbered" or int(enc1["extra_stamina_cost"]) != 2:
		return "Expected 'encumbered' tier with +2 stamina cost at 100%% load, got %s" % str(enc1)
	var sta1: int = int(session.get_vitals()["stamina"])
	var enc_move: Dictionary = session.move_player(Vector2i(-1, 0))
	if not bool(enc_move.get("ok", false)):
		return "Expected movement at 100%%-150%% encumbrance to still succeed"
	var enc_cost: int = sta1 - int(session.get_vitals()["stamina"])
	if enc_cost != normal_cost + 2:
		return "Expected encumbered move to cost normal+2 (%d) stamina, got %d" % [normal_cost + 2, enc_cost]

	# Tier 2 Overburdened (>150%): 28.6 kg (> 19.0 * 1.5 = 28.5) -> blocks movement
	session.set_carry_weight(28.6)
	var enc2: Dictionary = session.get_encumbrance_state()
	if String(enc2["tier"]) != "overburdened" or not bool(enc2["movement_blocked"]):
		return "Expected 'overburdened' tier blocking movement above 150%%, got %s" % str(enc2)
	var pos_before: Vector2i = session.get_player_pos()
	var blocked_move: Dictionary = session.move_player(Vector2i(1, 0))
	if bool(blocked_move.get("ok", true)) or String(blocked_move.get("reason", "")) != "overburdened":
		return "Expected movement above 150%% to fail with reason 'overburdened', got %s" % str(blocked_move)
	if session.get_player_pos() != pos_before:
		return "Overburdened player must not move"

	return "OK"


func test_05_camp_mat_sleep_and_soft_roguelike_collapse(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)

	# Damage HP and drain stamina, then sleep at starter camp mat
	session.apply_damage(40, "test_injury")  # HP -> 60
	session.consume_stamina(70)  # Stamina -> 30
	var hunger_before: int = int(session.get_vitals()["hunger"])
	var turn_before: int = int(session.get_time_state()["total_turns"])

	var sleep_res: Dictionary = session.sleep_at_camp()
	if not bool(sleep_res.get("ok", false)):
		return "Expected sleep_at_camp to succeed near starter camp mat, got %s" % str(sleep_res)
	if int(sleep_res.get("turns_spent", 0)) != 100:
		return "Expected sleep_at_camp to spend 100 turns, got %s" % str(sleep_res.get("turns_spent"))
	if int(session.get_time_state()["total_turns"]) != turn_before + 100:
		return "Expected total_turns to advance by 100 on sleep"

	var v_after_sleep: Dictionary = session.get_vitals()
	if int(v_after_sleep["stamina"]) != int(v_after_sleep["max_stamina"]):
		return "Expected sleep to restore Stamina to full, got %s" % str(v_after_sleep["stamina"])
	if int(v_after_sleep["hp"]) <= 60 or int(v_after_sleep["hp"]) >= int(v_after_sleep["max_hp"]):
		return "Expected sleep to restore partial Health (between 61 and 99), got %s" % str(v_after_sleep["hp"])
	if int(v_after_sleep["hunger"]) >= hunger_before or int(v_after_sleep["hunger"]) <= 0:
		return "Expected sleep to consume modest Hunger (before=%d, after=%d)" % [hunger_before, int(v_after_sleep["hunger"])]

	# Walk away from camp mat, gain skill progress, then trigger HP=0 collapse
	session.move_player(Vector2i(1, 0))
	session.move_player(Vector2i(1, 0))
	session.move_player(Vector2i(1, 0))
	var far_sleep: Dictionary = session.sleep_at_camp()
	if bool(far_sleep.get("ok", true)):
		return "Expected sleep_at_camp to fail when far from Camp Mat"

	session.gain_skill_xp("mining", 50.0, "Rock Test")  # Mining -> Lv 2
	var day_before_collapse: int = int(session.get_time_state()["day"])
	var dmg_res: Dictionary = session.apply_damage(999, "Cave-in")
	if not bool(dmg_res.get("collapsed", false)):
		return "Expected HP=0 to trigger collapse, got %s" % str(dmg_res)

	# Verify soft roguelike recovery: homestead camp, next morning (day+1, turn 0), 50% HP/Stamina, progress preserved
	if session.get_player_pos() != session.get_camp_mat_pos():
		return "Expected collapsed player to wake at homestead camp_mat %s, got %s" % [str(session.get_camp_mat_pos()), str(session.get_player_pos())]
	var t_after: Dictionary = session.get_time_state()
	if int(t_after["day"]) != day_before_collapse + 1 or int(t_after["turn_in_day"]) != 0 or bool(t_after["is_night"]):
		return "Expected player to wake the next morning (Day %d Turn 0), got %s" % [day_before_collapse + 1, str(t_after)]
	var v_collapse: Dictionary = session.get_vitals()
	if int(v_collapse["hp"]) != 50 or int(v_collapse["stamina"]) != 50:
		return "Expected 50%% HP and 50%% Stamina after collapse, got HP=%s Sta=%s" % [str(v_collapse["hp"]), str(v_collapse["stamina"])]
	if int(session.get_skill("mining")["level"]) != 2:
		return "Collapse must NOT delete character progression (expected Mining Lv2)"

	return "OK"
