class_name CombatSystem
extends RefCounted

## Solo Elin:Combat resolution module for Echoes of the Wild.
## Implements tabletop dice damage (XdY+Z), To-Hit vs DV (80% dodge cap),
## PV asymptotic + flat mitigation with weapon Pen, post-hit Critical Hits
## (max weapon die, Perception scaling, +25% vs Dazed, 100% vs Asleep),
## tile elevation Height Adjustment, Auto-Combat mitigation, and clean v2.0+
## extension hooks for future companion/pet mechanics (Symbiosis, Taunt, Absorb).

const MAX_DODGE_CHANCE: float = 0.80
const BASE_CRIT_CHANCE: float = 0.05
const CRIT_PER_PERCEPTION: float = 0.015
const MAX_BASE_CRIT_CHANCE: float = 0.50
const DAZED_CRIT_BONUS: float = 0.25
const ELEVATION_HIT_PER_LEVEL: int = 4
const ELEVATION_DV_PER_LEVEL: int = 3


static func compute_elevation_modifiers(attacker_elev: int, defender_elev: int) -> Dictionary:
	var diff: int = attacker_elev - defender_elev
	var label: String = ""
	if diff > 0:
		label = "(Higher Ground)"
	elif diff < 0:
		label = "(Lower Ground)"
	return {
		"diff": diff,
		"hit_mod": diff * ELEVATION_HIT_PER_LEVEL,
		"dv_mod": diff * ELEVATION_DV_PER_LEVEL,
		"label": label,
	}


static func compute_dodge_chance(effective_hit: int, effective_dv: int) -> float:
	if effective_dv <= 0:
		return 0.0
	var denom: float = float(maxi(1, effective_dv + maxi(1, effective_hit)))
	return clampf(float(effective_dv) / denom, 0.0, MAX_DODGE_CHANCE)


static func compute_crit_chance(
	attacker_perception: int,
	defender_dazed: bool,
	defender_asleep: bool,
	crit_bonus: float = 0.0
) -> float:
	if defender_asleep:
		return 1.0
	var base: float = clampf(BASE_CRIT_CHANCE + float(maxi(0, attacker_perception)) * CRIT_PER_PERCEPTION, BASE_CRIT_CHANCE, MAX_BASE_CRIT_CHANCE)
	var total: float = clampf(base + maxf(0.0, crit_bonus), BASE_CRIT_CHANCE, 0.85) if crit_bonus > 0.0 else base
	if defender_dazed:
		total += DAZED_CRIT_BONUS
	return clampf(total, BASE_CRIT_CHANCE, 0.95)


static func apply_pv_mitigation(raw_damage: int, defender_pv: int, attacker_pen: int) -> Dictionary:
	var safe_raw: int = maxi(1, raw_damage)
	var effective_pv: int = maxi(0, defender_pv - maxi(0, attacker_pen))
	var asymp_mult: float = 100.0 / (100.0 + float(effective_pv) * 3.0)
	var after_asymp: int = int(round(float(safe_raw) * asymp_mult))
	var flat_mit: int = int(floor(float(effective_pv) * 0.25))
	var final_dmg: int = maxi(1, after_asymp - flat_mit)
	return {
		"effective_pv": effective_pv,
		"asymp_mult": asymp_mult,
		"flat_mit": flat_mit,
		"final_damage": final_dmg,
	}


static func resolve_attack(
	attacker: Dictionary,
	defender: Dictionary,
	rng: RandomNumberGenerator,
	hooks: Dictionary = {}
) -> Dictionary:
	var atk: Dictionary = attacker.duplicate(true)
	var defn: Dictionary = defender.duplicate(true)

	# v2.0+ Companion Hook Stage 1: Riding / Host (Symbiosis) target selection
	if hooks.has("pre_target_selection") and hooks["pre_target_selection"] is Callable:
		var hooked_target: Variant = (hooks["pre_target_selection"] as Callable).call(atk, defn)
		if hooked_target is Dictionary and not (hooked_target as Dictionary).is_empty():
			defn = (hooked_target as Dictionary).duplicate(true)

	# v2.0+ Companion Hook Stage 2: Ally Shielding (Taunt / Loyal) hit redirect
	if hooks.has("pre_hit_redirect") and hooks["pre_hit_redirect"] is Callable:
		var redirected: Variant = (hooks["pre_hit_redirect"] as Callable).call(atk, defn)
		if redirected is Dictionary and not (redirected as Dictionary).is_empty():
			defn = (redirected as Dictionary).duplicate(true)

	var atk_name: String = String(atk.get("name", "Attacker"))
	var def_name: String = String(defn.get("name", "Defender"))

	var atk_elev: int = int(atk.get("elevation", 0))
	var def_elev: int = int(defn.get("elevation", 0))
	var elev_mod: Dictionary = compute_elevation_modifiers(atk_elev, def_elev)
	var def_elev_mod: Dictionary = compute_elevation_modifiers(def_elev, atk_elev)

	var base_hit: int = int(atk.get("to_hit", 10))
	var base_dv: int = int(defn.get("dv", 0))
	var effective_hit: int = maxi(1, base_hit + int(elev_mod["hit_mod"]))
	var effective_dv: int = maxi(0, base_dv + int(def_elev_mod["dv_mod"]))
	var dodge_chance: float = compute_dodge_chance(effective_hit, effective_dv)
	var hit_chance: float = 1.0 - dodge_chance

	var elev_diff: int = int(elev_mod["diff"])
	var elev_phrase: String = ""
	if elev_diff > 0:
		elev_phrase = " from higher ground"
	elif elev_diff < 0:
		elev_phrase = " from lower ground"
	var is_heavy: bool = bool(atk.get("is_heavy", false)) or float(atk.get("heavy_mult", 1.0)) > 1.0
	var heavy_adj: String = " heavy" if is_heavy else ""

	# Roll To-Hit vs DV
	var hit_roll: float = rng.randf()
	if hit_roll < dodge_chance:
		var miss_prose: String = ""
		if atk_name == "Player":
			miss_prose = "The %s dodges your attack%s." % [def_name, elev_phrase]
		elif def_name == "Player":
			miss_prose = "You dodge the %s's%s attack%s." % [atk_name, heavy_adj, elev_phrase]
		else:
			miss_prose = "%s dodges %s's%s attack%s." % [def_name, atk_name, heavy_adj, elev_phrase]
		return {
			"hit": false,
			"dodged": true,
			"is_crit": false,
			"dodge_chance": dodge_chance,
			"hit_chance": hit_chance,
			"effective_hit": effective_hit,
			"effective_dv": effective_dv,
			"elevation_label": String(elev_mod["label"]),
			"dice_roll": 0,
			"raw_damage": 0,
			"effective_pv": int(defn.get("pv", 0)),
			"final_damage": 0,
			"absorbed_by_hook": 0,
			"absorber_id": "",
			"absorber_name": "",
			"defender_name": def_name,
			"defender_companion_id": String(defn.get("companion_id", "")),
			"hook_reason": String(defn.get("hook_reason", "")),
			"formula_text": miss_prose,
		}

	# Post-hit Critical Check
	var perception: int = int(atk.get("perception", 1))
	var crit_bonus: float = float(atk.get("crit_bonus", 0.0))
	var def_dazed: bool = bool(defn.get("dazed", false))
	var def_asleep: bool = bool(defn.get("asleep", false))
	var crit_chance: float = compute_crit_chance(perception, def_dazed, def_asleep, crit_bonus)
	var crit_roll: float = rng.randf()
	var is_crit: bool = crit_roll < crit_chance

	# Tabletop Dice Damage (XdY+Z)
	var dice_count: int = maxi(1, int(atk.get("dice_count", 1)))
	var dice_sides: int = maxi(2, int(atk.get("dice_sides", 4)))
	var dice_bonus: int = int(atk.get("dice_bonus", 0))
	var damage_bonus: int = int(atk.get("damage_bonus", 0))

	var dice_roll: int = 0
	if is_crit:
		dice_roll = dice_count * dice_sides
	else:
		for _i: int in range(dice_count):
			dice_roll += rng.randi_range(1, dice_sides)

	var raw_damage: int = maxi(1, dice_roll + dice_bonus + damage_bonus)
	var heavy_mult: float = float(atk.get("heavy_mult", 1.0))
	if heavy_mult > 1.0:
		raw_damage = maxi(1, int(round(float(raw_damage) * heavy_mult)))

	# PV Asymptotic + Flat Mitigation with Weapon Pen
	var defender_pv: int = maxi(0, int(defn.get("pv", 0)))
	var attacker_pen: int = maxi(0, int(atk.get("pen", 0)))
	var mit: Dictionary = apply_pv_mitigation(raw_damage, defender_pv, attacker_pen)
	var final_damage: int = int(mit["final_damage"])

	# Optional Auto-Combat incoming damage mitigation
	var auto_mit: float = clampf(float(defn.get("auto_combat_mitigation", 0.0)), 0.0, 0.30)
	if auto_mit > 0.0:
		final_damage = maxi(1, int(round(float(final_damage) * (1.0 - auto_mit))))

	# v2.0+ Companion Hook Stage 3: Ally Damage Absorption (Flesh Wall / Blood Bond / Knight Spirit)
	var absorbed_by_hook: int = 0
	var absorber_id: String = ""
	var absorber_name: String = ""
	if hooks.has("post_mitigation_absorb") and hooks["post_mitigation_absorb"] is Callable:
		var abs_res: Variant = (hooks["post_mitigation_absorb"] as Callable).call(final_damage, atk, defn)
		if abs_res is Dictionary:
			var abs_dict: Dictionary = abs_res as Dictionary
			if abs_dict.has("damage"):
				final_damage = maxi(0, int(abs_dict["damage"]))
			absorbed_by_hook = int(abs_dict.get("absorbed", 0))
			absorber_id = String(abs_dict.get("absorber_id", ""))
			absorber_name = String(abs_dict.get("absorber_name", ""))

	var absorb_phrase: String = " (%d absorbed)" % absorbed_by_hook if absorbed_by_hook > 0 else ""
	var heavy_phrase: String = " with a heavy blow" if is_heavy else ""
	var formula_text: String = ""
	if atk_name == "Player":
		if is_crit:
			formula_text = "Critical hit! You strike the %s%s for %d damage%s." % [def_name, elev_phrase, final_damage, absorb_phrase]
		else:
			formula_text = "You strike the %s%s for %d damage%s." % [def_name, elev_phrase, final_damage, absorb_phrase]
	elif def_name == "Player":
		if is_crit:
			formula_text = "Critical hit! The %s strikes you%s%s for %d damage%s." % [atk_name, heavy_phrase, elev_phrase, final_damage, absorb_phrase]
		else:
			formula_text = "The %s strikes you%s%s for %d damage%s." % [atk_name, heavy_phrase, elev_phrase, final_damage, absorb_phrase]
	else:
		if is_crit:
			formula_text = "Critical hit! %s strikes %s%s%s for %d damage%s." % [atk_name, def_name, heavy_phrase, elev_phrase, final_damage, absorb_phrase]
		else:
			formula_text = "%s strikes %s%s%s for %d damage%s." % [atk_name, def_name, heavy_phrase, elev_phrase, final_damage, absorb_phrase]

	return {
		"hit": true,
		"dodged": false,
		"is_crit": is_crit,
		"crit_chance": crit_chance,
		"dodge_chance": dodge_chance,
		"hit_chance": hit_chance,
		"effective_hit": effective_hit,
		"effective_dv": effective_dv,
		"elevation_label": String(elev_mod["label"]),
		"dice_roll": dice_roll,
		"raw_damage": raw_damage,
		"effective_pv": int(mit["effective_pv"]),
		"asymp_mult": float(mit["asymp_mult"]),
		"flat_mit": int(mit["flat_mit"]),
		"final_damage": final_damage,
		"absorbed_by_hook": absorbed_by_hook,
		"absorber_id": absorber_id,
		"absorber_name": absorber_name,
		"defender_name": def_name,
		"defender_companion_id": String(defn.get("companion_id", "")),
		"hook_reason": String(defn.get("hook_reason", "")),
		"formula_text": formula_text,
	}
