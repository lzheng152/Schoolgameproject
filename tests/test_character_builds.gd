extends RefCounted

## Behavioral tests for Ticket #20:
## Character Build Core — Races, Classes, MP Vital, Character Sheet, and Backward-Compatible Saves.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CharacterSheetModalScript := preload("res://scripts/ui/CharacterSheetModal.gd")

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
	"* 2 =",
]


func _check_prose(text: String, context: String) -> String:
	if text.strip_edges().is_empty():
		return "%s must not be empty" % context
	for tok: String in FORBIDDEN_PROSE_TOKENS:
		if text.contains(tok):
			return "%s contains raw formula token '%s': %s" % [context, tok, text]
	return ""


func test_01_race_and_class_catalogs_loaded_and_formula_free(_tree: SceneTree) -> String:
	var reg: Object = DataRegistryScript.new()
	if not bool(reg.load_all()):
		return "DataRegistry.load_all() failed"

	var expected_races: Array[String] = ["human", "elf", "dwarf", "beastkin", "fairy"]
	var races: Dictionary = reg.get_races()
	if races.size() < expected_races.size():
		return "Expected at least %d races, got %d" % [expected_races.size(), races.size()]

	for rid: String in expected_races:
		var rdef: Dictionary = reg.get_race(rid)
		if rdef.is_empty():
			return "Missing race definition: %s" % rid
		var err: String = _check_prose(String(rdef.get("description", "")), "Race '%s' description" % rid)
		if not err.is_empty():
			return err
		var feats: Array = rdef.get("feats", []) as Array
		if feats.is_empty():
			return "Race '%s' must define at least one Feat" % rid
		for fvar: Variant in feats:
			var f: Dictionary = fvar as Dictionary
			var fid: String = String(f.get("id", ""))
			if fid.is_empty():
				return "Race '%s' feat missing id" % rid
			err = _check_prose(String(f.get("description", "")), "Race feat '%s'" % fid)
			if not err.is_empty():
				return err
			var lookup: Dictionary = reg.get_feat_def(fid)
			if lookup.is_empty():
				return "DataRegistry.get_feat_def('%s') returned empty" % fid

	var expected_classes: Array[String] = ["warrior", "rogue", "ranger", "mage", "executioner"]
	var classes: Dictionary = reg.get_classes()
	if classes.size() < expected_classes.size():
		return "Expected at least %d classes, got %d" % [expected_classes.size(), classes.size()]

	for cid: String in expected_classes:
		var cdef: Dictionary = reg.get_class_def(cid)
		if cdef.is_empty():
			return "Missing class definition: %s" % cid
		var err: String = _check_prose(String(cdef.get("description", "")), "Class '%s' description" % cid)
		if not err.is_empty():
			return err
		var feats: Array = cdef.get("feats", []) as Array
		if feats.is_empty():
			return "Class '%s' must define at least one Feat" % cid
		for fvar: Variant in feats:
			var f: Dictionary = fvar as Dictionary
			var fid: String = String(f.get("id", ""))
			if fid.is_empty():
				return "Class '%s' feat missing id" % cid
			err = _check_prose(String(f.get("description", "")), "Class feat '%s'" % fid)
			if not err.is_empty():
				return err
			var lookup: Dictionary = reg.get_feat_def(fid)
			if lookup.is_empty():
				return "DataRegistry.get_feat_def('%s') returned empty" % fid

	return "OK"


func test_02_build_config_applies_stats_potential_gear_feats_and_default_compat(_tree: SceneTree) -> String:
	# 1. Backward-compatible 1-arg start_new_game(seed)
	var default_session: Object = GameSessionScript.new()
	default_session.start_new_game(1010)
	var def_build: Dictionary = default_session.get_character_build()
	if String(def_build.get("race_id", "")) != "human" or String(def_build.get("class_id", "")) != "warrior":
		return "Default 1-arg session should default to human/warrior, got %s" % str(def_build)
	if String(def_build.get("run_mode", "")) != "standard":
		return "Default 1-arg session should default to standard run_mode, got %s" % str(def_build)
	var def_vitals: Dictionary = default_session.get_vitals()
	if int(def_vitals.get("max_hp", 0)) != 100 or not is_equal_approx(float(def_vitals.get("max_carry_weight", 0.0)), 17.0):
		return "Default 1-arg session broke legacy vitals/carry compat: %s" % str(def_vitals)
	if int(default_session.get_attribute("strength").get("level", 0)) != 1:
		return "Default 1-arg session should keep Lv.1 base attributes for legacy compat"

	# 2. Explicit build_config: Elf Mage Permadeath
	var elf_mage: Object = GameSessionScript.new()
	elf_mage.start_new_game(2020, {
		"character_name": "Lyra",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "permadeath",
	})
	var em_build: Dictionary = elf_mage.get_character_build()
	if String(em_build.get("character_name", "")) != "Lyra":
		return "Expected character_name 'Lyra', got %s" % str(em_build)
	if String(em_build.get("race_id", "")) != "elf" or String(em_build.get("class_id", "")) != "mage":
		return "Expected elf/mage build, got %s" % str(em_build)
	if String(em_build.get("run_mode", "")) != "permadeath":
		return "Expected permadeath run_mode, got %s" % str(em_build)
	# Elf (+2 MAG) + Mage (+3 MAG) on base 1 => Lv.6 Magic
	if int(elf_mage.get_attribute("magic").get("level", 0)) != 6:
		return "Expected Elf Mage Magic Lv.6, got %s" % str(elf_mage.get_attribute("magic"))
	# Elf (+20 MAG pot) => 120% Magic Potential
	if not is_equal_approx(float(elf_mage.get_attribute("magic").get("potential", 0.0)), 120.0):
		return "Expected Elf Mage Magic Potential 120.0, got %s" % str(elf_mage.get_attribute("magic"))
	# Elf (-15 HP) + Mage (-10 HP) => 75 max_hp
	var em_vitals: Dictionary = elf_mage.get_vitals()
	if int(em_vitals.get("max_hp", 0)) != 75 or int(em_vitals.get("hp", 0)) != 75:
		return "Expected Elf Mage HP 75/75, got %s" % str(em_vitals)
	# Active feats: elven_grace + arcane_flow
	if not bool(elf_mage.has_feat("elven_grace")) or not bool(elf_mage.has_feat("arcane_flow")):
		return "Expected Elf Mage to have elven_grace and arcane_flow feats, got %s" % str(em_build.get("active_feats", []))
	# Starting gear: mage ring equipped in accessory slot
	var em_eq: Dictionary = elf_mage.get_equipment()
	if (em_eq.get("accessory", {}) as Dictionary).is_empty():
		return "Expected Mage starting accessory (ring) to be equipped"

	# 3. Explicit build_config: Dwarf Warrior Standard
	var dwarf_war: Object = GameSessionScript.new()
	dwarf_war.start_new_game(3030, {
		"character_name": "Thorin",
		"race_id": "dwarf",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	# Dwarf (+2 STR) + Warrior (+2 STR) on base 1 => Lv.5 Strength
	if int(dwarf_war.get_attribute("strength").get("level", 0)) != 5:
		return "Expected Dwarf Warrior Strength Lv.5, got %s" % str(dwarf_war.get_attribute("strength"))
	# Warrior (+2 swordsmanship) on base 1 => Lv.3 Swordsmanship, +25% Potential => 125%
	var sw: Dictionary = dwarf_war.get_skill("swordsmanship")
	if int(sw.get("level", 0)) != 3 or not is_equal_approx(float(sw.get("potential", 0.0)), 125.0):
		return "Expected Dwarf Warrior Swordsmanship Lv.3 Pot 125, got %s" % str(sw)
	# Dwarf (+25 HP) + Warrior (+15 HP) => 140 max_hp
	var dw_vitals: Dictionary = dwarf_war.get_vitals()
	if int(dw_vitals.get("max_hp", 0)) != 140:
		return "Expected Dwarf Warrior max_hp 140, got %s" % str(dw_vitals)
	# Dwarf carry weight bonus (+8.0) + base (15 + 5*2 = 25) => 33.0
	if not is_equal_approx(float(dw_vitals.get("max_carry_weight", 0.0)), 33.0):
		return "Expected Dwarf Warrior max_carry_weight 33.0, got %s" % str(dw_vitals)
	# Warrior starting sword & armor equipped
	var dw_eq: Dictionary = dwarf_war.get_equipment()
	if String((dw_eq.get("weapon", {}) as Dictionary).get("base_type_id", "")) != "sword":
		return "Expected Warrior starting sword equipped, got %s" % str(dw_eq.get("weapon", {}))
	if String((dw_eq.get("armor", {}) as Dictionary).get("base_type_id", "")) != "armor":
		return "Expected Warrior starting armor equipped, got %s" % str(dw_eq.get("armor", {}))
	if not bool(dwarf_war.has_feat("stout_frame")) or not bool(dwarf_war.has_feat("bulwark")):
		return "Expected Dwarf Warrior feats stout_frame + bulwark"

	# 4. Verify all 5x5 Race x Class pairings initialize cleanly without errors
	for rid: String in ["human", "elf", "dwarf", "beastkin", "fairy"]:
		for cid: String in ["warrior", "rogue", "ranger", "mage", "executioner"]:
			var s: Object = GameSessionScript.new()
			s.start_new_game(4040, {"race_id": rid, "class_id": cid, "run_mode": "standard"})
			var b: Dictionary = s.get_character_build()
			if String(b.get("race_id", "")) != rid or String(b.get("class_id", "")) != cid:
				return "Pair %s/%s failed to initialize" % [rid, cid]
			if (b.get("active_feats", []) as Array).size() < 2:
				return "Pair %s/%s expected at least 2 active feats" % [rid, cid]

	return "OK"


func test_03_mp_vital_scales_with_magic_and_regenerates_over_turns_and_rest(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(5050, {
		"character_name": "Elowen",
		"race_id": "human",
		"class_id": "mage",
		"run_mode": "standard",
	})
	var v0: Dictionary = session.get_vitals()
	var mag_lv0: int = int(session.get_attribute("magic").get("level", 1))
	var max_mp0: int = int(v0.get("max_mp", 0))
	if max_mp0 <= 30 or int(v0.get("mp", 0)) != max_mp0:
		return "Expected Human Mage to start with full boosted MP (>30), got %s" % str(v0)

	# Level up Magic and verify max_mp scales up
	session.gain_attribute_xp("magic", 500.0, "Arcane Study")
	var mag_lv1: int = int(session.get_attribute("magic").get("level", 1))
	var v1: Dictionary = session.get_vitals()
	var max_mp1: int = int(v1.get("max_mp", 0))
	if mag_lv1 <= mag_lv0 or max_mp1 <= max_mp0:
		return "Expected max_mp to scale with Magic level (Lv.%d->Lv.%d, max_mp %d->%d)" % [mag_lv0, mag_lv1, max_mp0, max_mp1]

	# Consume MP and verify wait_turn regenerates MP
	session.consume_mp(25)
	var mp_after_spend: int = int(session.get_vitals().get("mp", 0))
	if mp_after_spend != max_mp1 - 25:
		return "Expected mp=%d after consuming 25, got %d" % [max_mp1 - 25, mp_after_spend]

	session.wait_turn()
	var mp_after_wait: int = int(session.get_vitals().get("mp", 0))
	if mp_after_wait <= mp_after_spend:
		return "Expected wait_turn() to regenerate MP (%d -> %d)" % [mp_after_spend, mp_after_wait]

	# Consume MP and advance non-wait turns (move/physical action) to verify passive turn MP regen
	session.consume_mp(20)
	var mp_before_turns: int = int(session.get_vitals().get("mp", 0))
	session.perform_physical_action("practice", 0, 4)
	var mp_after_turns: int = int(session.get_vitals().get("mp", 0))
	if mp_after_turns <= mp_before_turns:
		return "Expected passive MP regeneration over turns (%d -> %d)" % [mp_before_turns, mp_after_turns]

	# Sleep at camp restores MP to full
	session.consume_mp(30)
	session.set_player_pos_for_test(session.get_camp_mat_pos())
	var sleep_res: Dictionary = session.sleep_at_camp()
	if not bool(sleep_res.get("ok", false)):
		return "sleep_at_camp failed: %s" % str(sleep_res)
	var v_after_sleep: Dictionary = session.get_vitals()
	if int(v_after_sleep.get("mp", 0)) != int(v_after_sleep.get("max_mp", 0)):
		return "Expected sleep_at_camp to restore MP to full, got %s" % str(v_after_sleep)
	if int(sleep_res.get("mp_restored", 0)) <= 0:
		return "Expected sleep_at_camp result to report positive mp_restored, got %s" % str(sleep_res)

	return "OK"


func test_04_save_load_roundtrip_and_legacy_save_defaults(_tree: SceneTree) -> String:
	var save_path: String = "user://test_t20_build_save.json"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	# 1. Full round-trip with customized build + partial MP
	var s1: Object = GameSessionScript.new()
	s1.start_new_game(6060, {
		"character_name": "Kaelen",
		"race_id": "fairy",
		"class_id": "executioner",
		"run_mode": "permadeath",
	})
	s1.consume_mp(18)
	var v_before: Dictionary = s1.get_vitals()
	var save_res: Dictionary = s1.save_to_file(save_path)
	if not bool(save_res.get("ok", false)):
		return "save_to_file failed: %s" % str(save_res)

	var meta: Dictionary = GameSessionScript.peek_save_metadata(save_path)
	if String(meta.get("character_name", "")) != "Kaelen" or String(meta.get("race_id", "")) != "fairy" or String(meta.get("class_id", "")) != "executioner" or String(meta.get("run_mode", "")) != "permadeath":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
		return "peek_save_metadata missing build fields: %s" % str(meta)

	var s2: Object = GameSessionScript.new()
	var load_res: Dictionary = s2.load_from_file(save_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if not bool(load_res.get("ok", false)):
		return "load_from_file failed: %s" % str(load_res)

	var b2: Dictionary = s2.get_character_build()
	if String(b2.get("character_name", "")) != "Kaelen" or String(b2.get("race_id", "")) != "fairy" or String(b2.get("class_id", "")) != "executioner" or String(b2.get("run_mode", "")) != "permadeath":
		return "Build fields did not round-trip: %s" % str(b2)
	if not bool(s2.has_feat("fey_nimbleness")) or not bool(s2.has_feat("mana_body")):
		return "Active feats did not round-trip: %s" % str(b2.get("active_feats", []))
	var v_after: Dictionary = s2.get_vitals()
	if int(v_after.get("mp", -1)) != int(v_before.get("mp", -2)) or int(v_after.get("max_mp", -1)) != int(v_before.get("max_mp", -2)):
		return "MP vital did not round-trip: before=%s after=%s" % [str(v_before), str(v_after)]
	if not is_equal_approx(float(v_after.get("max_carry_weight", 0.0)), float(v_before.get("max_carry_weight", -1.0))):
		return "Race carry weight modifier did not round-trip: before=%s after=%s" % [str(v_before), str(v_after)]

	# 2. Legacy save without build fields or mp/max_mp loads cleanly as Human / Warrior / Standard / full MP
	var legacy_dict: Dictionary = s1.to_save_dict()
	var player_dict: Dictionary = legacy_dict["player"] as Dictionary
	for k: String in ["character_name", "race_id", "class_id", "run_mode", "active_feats", "max_mp_build_bonus", "carry_weight_race_bonus", "mp_regen_accum"]:
		player_dict.erase(k)
	var vitals_dict: Dictionary = player_dict["vitals"] as Dictionary
	vitals_dict.erase("mp")
	vitals_dict.erase("max_mp")

	var s_legacy: Object = GameSessionScript.new()
	var leg_res: Dictionary = s_legacy.from_save_dict(legacy_dict)
	if not bool(leg_res.get("ok", false)):
		return "Legacy save failed to load: %s" % str(leg_res)
	var b_leg: Dictionary = s_legacy.get_character_build()
	if String(b_leg.get("race_id", "")) != "human" or String(b_leg.get("class_id", "")) != "warrior" or String(b_leg.get("run_mode", "")) != "standard":
		return "Legacy save did not default to human/warrior/standard: %s" % str(b_leg)
	if not bool(s_legacy.has_feat("adaptable")) or not bool(s_legacy.has_feat("bulwark")):
		return "Legacy save did not populate default human/warrior feats: %s" % str(b_leg.get("active_feats", []))
	var v_leg: Dictionary = s_legacy.get_vitals()
	if int(v_leg.get("max_mp", 0)) <= 0 or int(v_leg.get("mp", -1)) != int(v_leg.get("max_mp", -2)):
		return "Legacy save did not default to full MP: %s" % str(v_leg)

	return "OK"


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	if node is Label:
		out.append((node as Label).text)
	elif node is RichTextLabel:
		out.append((node as RichTextLabel).text)
	for child: Node in node.get_children():
		_collect_texts(child, out)


func test_05_vitals_hud_mp_bar_and_character_sheet_build_prose_e2e(tree: SceneTree) -> String:
	var layout_path: String = "user://test_t20_hud_layout.json"
	if FileAccess.file_exists(layout_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(layout_path))

	var app_state: Node = tree.root.get_node_or_null("AppState")
	var session: Object = GameSessionScript.new()
	session.start_new_game(7070, {
		"character_name": "Alden",
		"race_id": "dwarf",
		"class_id": "executioner",
		"run_mode": "permadeath",
	})
	if app_state != null:
		app_state.set("active_session", session)

	var packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = packed.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame
	main_scene.call("set_layout_file_path", layout_path)
	await tree.process_frame

	# 1. Verify MP bar & label in Vitals HUD Widget
	var mp_lbl: Label = main_scene.get_node_or_null("%MpLabel") as Label
	var mp_bar: ProgressBar = main_scene.get_node_or_null("%MpBar") as ProgressBar
	if mp_lbl == null or mp_bar == null:
		main_scene.queue_free()
		return "Missing %MpLabel or %MpBar in Vitals HUD Widget"

	var v0: Dictionary = session.get_vitals()
	if int(mp_bar.max_value) != int(v0["max_mp"]) or int(mp_bar.value) != int(v0["mp"]):
		main_scene.queue_free()
		return "MP bar did not initialize to session MP (%d/%d), got %s/%s" % [int(v0["mp"]), int(v0["max_mp"]), str(mp_bar.value), str(mp_bar.max_value)]

	session.consume_mp(15)
	main_scene.call("refresh_ui")
	await tree.process_frame
	var v1: Dictionary = session.get_vitals()
	if int(mp_bar.value) != int(v1["mp"]) or not mp_lbl.text.contains("MP %d/%d" % [int(v1["mp"]), int(v1["max_mp"])]):
		main_scene.queue_free()
		return "MP HUD did not sync after consume_mp: label='%s' bar=%s" % [mp_lbl.text, str(mp_bar.value)]

	# 2. Verify Character Sheet displays Race, Class, Run Mode, MP, and Feats in formula-free prose
	var char_modal: Control = main_scene.get_node_or_null("%CharacterSheetModal") as Control
	if char_modal == null:
		main_scene.queue_free()
		return "Missing %CharacterSheetModal in Main scene"
	char_modal.call("refresh_from_session", session)
	await tree.process_frame

	var labels: PackedStringArray = PackedStringArray()
	_collect_texts(char_modal, labels)
	var full_text: String = String(char_modal.call("get_summary_text")) + "\n" + "\n".join(labels)
	for expected: String in ["Alden", "Dwarf", "Executioner", "Permadeath", "Stout Frame", "Mana Body", "MP:"]:
		if not full_text.contains(expected):
			main_scene.queue_free()
			return "CharacterSheetModal missing expected build info '%s'. Text:\n%s" % [expected, full_text]

	# Formula-free check on Feats prose in Character Sheet
	var feat_text: String = String(char_modal.call("get_feats_text"))
	var err: String = _check_prose(feat_text, "CharacterSheetModal feats prose")
	if not err.is_empty():
		main_scene.queue_free()
		return err

	main_scene.queue_free()
	await tree.process_frame
	if FileAccess.file_exists(layout_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(layout_path))
	return "OK"
