extends RefCounted

## Behavioral TDD tests for Ticket #25:
## Magic System — Staves, 4 Spells, Spellbooks, Casting Skill, and Hotbar Casting.
## Tests operate at the GameSession simulation seam and Main/WorldRenderer UI seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const CharacterSheetModalScript := preload("res://scripts/ui/CharacterSheetModal.gd")
const MainScene := preload("res://scenes/Main.tscn")

const FORBIDDEN_PROSE_TOKENS: Array[String] = [
	"->",
	"%",
	"base_xp",
	"1d4+",
	"1d6+",
	"1d8+",
	"2d6+",
	"x0.",
	"x1.",
	"x2.",
	"Lv^",
	"round(",
	"* 2 =",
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


func test_01_spell_catalog_staff_spellbooks_casting_skill_and_starters(tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2501, {
		"character_name": "Merlin",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "standard",
	})
	var reg: Object = session.get_registry()

	# 1. Verify DataRegistry loads 4 spells with formula-free descriptions
	if not reg.has_method("get_spells") or not reg.has_method("get_spell"):
		return "DataRegistry missing get_spells() or get_spell()"
	var spells: Dictionary = reg.get_spells()
	for sid: String in ["arcane_bolt", "ember_burst", "mend", "phase_step"]:
		var sdef: Dictionary = reg.get_spell(sid)
		if sdef.is_empty():
			return "Missing spell '%s' in DataRegistry" % sid
		var err: String = _check_prose(String(sdef.get("description", "")), "Spell '%s' description" % sid)
		if not err.is_empty():
			return err
	if spells.size() < 4:
		return "Expected at least 4 spells in registry, got %d" % spells.size()

	# 2. Verify staff & spellbooks in item catalog and material/quality scaling for staff
	if reg.get_item_type("staff").is_empty():
		return "Missing 'staff' item type in DataRegistry"
	var wood_staff: Dictionary = session.create_item("staff", "wood", "normal")
	var mithril_mw_staff: Dictionary = session.create_item("staff", "mithril", "masterwork")
	if int(mithril_mw_staff.get("power", 0)) <= int(wood_staff.get("power", 0)):
		return "Expected Masterwork Mithril Staff power > Wood Staff power"
	if int(mithril_mw_staff.get("spell_power", 0)) <= int(wood_staff.get("spell_power", 0)):
		return "Expected Masterwork Mithril Staff spell_power > Wood Staff spell_power"

	for sb_id: String in ["spellbook_arcane_bolt", "spellbook_ember_burst", "spellbook_mend", "spellbook_phase_step"]:
		var sb_def: Dictionary = reg.get_item_type(sb_id)
		if sb_def.is_empty():
			return "Missing spellbook item type '%s'" % sb_id
		var sb_err: String = _check_prose(String(sb_def.get("description", "")), "Item '%s' description" % sb_id)
		if not sb_err.is_empty():
			return sb_err

	# 3. Verify crafting recipes for staff and spellbooks
	var recipes: Dictionary = reg.get_recipes()
	var found_staff_rec: bool = false
	var spellbook_recipes: int = 0
	for rec_id: String in recipes.keys():
		var rec: Dictionary = recipes[rec_id]
		var out_id: String = String(rec.get("output_type_id", ""))
		if out_id == "staff":
			found_staff_rec = true
		elif out_id.begins_with("spellbook_"):
			spellbook_recipes += 1
	if not found_staff_rec:
		return "Expected crafting recipe for staff"
	if spellbook_recipes < 4:
		return "Expected at least 4 spellbook crafting recipes, got %d" % spellbook_recipes

	# 4. Verify Mage starts with equipped staff, casting Lv.3 (Pot 130%), and 3 starter spells
	var mage_wep: Dictionary = (session.get_equipment().get("weapon", {}) as Dictionary)
	if String(mage_wep.get("base_type_id", "")) != "staff":
		return "Expected Mage to start with equipped staff, got %s" % str(mage_wep)

	var casting_skill: Dictionary = session.get_skill("casting")
	if casting_skill.is_empty():
		return "Expected 'casting' skill in CharacterProgression"
	if String(casting_skill.get("parent_attribute", "")) != "magic":
		return "Expected 'casting' parent_attribute to be 'magic', got %s" % str(casting_skill)
	if int(casting_skill.get("level", 0)) != 3 or not is_equal_approx(float(casting_skill.get("potential", 0.0)), 150.0):
		return "Expected Elf Mage Casting Lv.3 Pot 150%%, got %s" % str(casting_skill)

	var mage_spells: Array = session.get_known_spells()
	for expected_sid: String in ["arcane_bolt", "ember_burst", "mend"]:
		if not mage_spells.has(expected_sid):
			return "Expected Mage to start knowing '%s', got %s" % [expected_sid, str(mage_spells)]
	if mage_spells.has("phase_step"):
		return "Mage should not start knowing phase_step"

	# 5. Verify Executioner starts knowing arcane_bolt and phase_step
	var exec_session: Object = GameSessionScript.new()
	exec_session.start_new_game(2502, {
		"character_name": "Kaine",
		"race_id": "human",
		"class_id": "executioner",
		"run_mode": "standard",
	})
	var exec_spells: Array = exec_session.get_known_spells()
	if not exec_spells.has("arcane_bolt") or not exec_spells.has("phase_step") or exec_spells.size() != 2:
		return "Expected Executioner starter spells [arcane_bolt, phase_step], got %s" % str(exec_spells)

	# 6. Verify CharacterSheetModal displays Casting skill
	var modal: Control = CharacterSheetModalScript.new()
	tree.root.add_child(modal)
	await tree.process_frame
	modal.call("refresh_from_session", session)
	var summary: String = String(modal.call("get_summary_text"))
	modal.queue_free()
	await tree.process_frame
	if not summary.contains("Casting"):
		return "Expected CharacterSheetModal to display Casting skill, got:\n%s" % summary

	return "OK"


func test_02_all_four_spells_mp_cost_aoe_teleport_and_casting_xp(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2510, {
		"character_name": "Lyra",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "standard",
	})
	session.learn_spell("phase_step", true)

	# 1. Arcane Flow reduces spell MP cost for Mage
	var raw_bolt_cost: int = int(session.get_registry().get_spell("arcane_bolt").get("mp_cost", 4))
	var eff_bolt_cost: int = int(session.get_spell_mp_cost("arcane_bolt"))
	if eff_bolt_cost >= raw_bolt_cost:
		return "Expected Arcane Flow to reduce arcane_bolt MP cost below %d, got %d" % [raw_bolt_cost, eff_bolt_cost]

	# 2. Mend: self-heal HP for MP, trains casting
	session.apply_damage(35, "test")
	var hp_before: int = int(session.get_vitals()["hp"])
	var mp_before: int = int(session.get_vitals()["mp"])
	var cast_xp_before: float = float(session.get_skill("casting").get("xp", 0.0))
	var mend_res: Dictionary = session.cast_spell("mend")
	if not bool(mend_res.get("ok", false)):
		return "Expected Mend to succeed, got %s" % str(mend_res)
	if int(session.get_vitals()["hp"]) <= hp_before:
		return "Expected Mend to restore HP (%d -> %d)" % [hp_before, int(session.get_vitals()["hp"])]
	if int(session.get_vitals()["mp"]) >= mp_before:
		return "Expected Mend to consume MP (%d -> %d)" % [mp_before, int(session.get_vitals()["mp"])]
	if float(session.get_skill("casting").get("xp", 0.0)) <= cast_xp_before and int(session.get_skill("casting").get("level", 0)) == 3:
		return "Expected Mend to grant casting XP"

	# 3. Find clear open area for Arcane Bolt, Ember Burst, and Phase Step
	var ppos: Vector2i = session.get_player_pos()
	var dir: Vector2i = Vector2i(1, 0)
	var found_dir: bool = false
	for cand: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if (
			session.is_in_bounds(ppos + cand * 4)
			and not session.is_tile_blocking_los(ppos + cand)
			and not session.is_tile_blocking_los(ppos + cand * 2)
			and not session.is_tile_blocking_los(ppos + cand * 3)
		):
			dir = cand
			found_dir = true
			break
	if not found_dir:
		return "Could not find clear 4-tile line from player pos %s" % str(ppos)

	# 4. Arcane Bolt: single-target at range 3, consumes MP, damages enemy
	var bolt_pos: Vector2i = ppos + dir * 3
	var e1: Dictionary = session.spawn_enemy_for_test("forest_slime", bolt_pos)
	var e1_hp_before: int = int(e1.get("hp", 18))
	var mp_before_bolt: int = int(session.get_vitals()["mp"])
	var bolt_res: Dictionary = session.cast_spell("arcane_bolt", bolt_pos)
	if not bool(bolt_res.get("ok", false)):
		return "Expected arcane_bolt to succeed at range 3, got %s" % str(bolt_res)
	if int(session.get_vitals()["mp"]) >= mp_before_bolt:
		return "Expected arcane_bolt to consume MP"
	var e1_after: Dictionary = session.get_entity_at(bolt_pos)
	if not e1_after.is_empty() and int(e1_after.get("hp", e1_hp_before)) >= e1_hp_before and bool(bolt_res.get("hit", true)):
		return "Expected arcane_bolt hit to damage enemy"

	# 5. Ember Burst: 3x3 AoE damages multiple enemies in the 3x3 footprint
	var center_pos: Vector2i = ppos + dir * 3
	var perp: Vector2i = Vector2i(-dir.y, dir.x)
	var aoe_tiles: Array[Vector2i] = session.get_spell_aoe_tiles("ember_burst", center_pos)
	if aoe_tiles.size() != 9:
		return "Expected 9 tiles in 3x3 ember_burst AoE footprint, got %d" % aoe_tiles.size()
	var aoe_pos1: Vector2i = center_pos
	var aoe_pos2: Vector2i = center_pos + perp
	if session.get_entity_at(aoe_pos1).is_empty():
		session.spawn_enemy_for_test("forest_slime", aoe_pos1)
	if session.get_entity_at(aoe_pos2).is_empty():
		session.spawn_enemy_for_test("forest_slime", aoe_pos2)
	var ember_res: Dictionary = session.cast_spell("ember_burst", center_pos)
	if not bool(ember_res.get("ok", false)):
		return "Expected ember_burst to succeed, got %s" % str(ember_res)
	var hits: Array = ember_res.get("targets_hit", []) as Array
	if hits.size() < 2:
		return "Expected ember_burst 3x3 AoE to strike at least 2 enemies, got %s" % str(ember_res)

	# 6. Phase Step: valid unobstructed 2-3 tile teleport succeeds; 1-tile or blocked/out-of-range fails
	var valid_tp: Array[Vector2i] = session.get_spell_target_tiles("phase_step")
	if valid_tp.is_empty():
		return "Expected at least one valid phase_step teleport tile"
	# Reject distance 1
	var bad_close: Dictionary = session.cast_spell("phase_step", ppos + dir)
	if bool(bad_close.get("ok", false)):
		return "Phase Step should reject distance-1 tile"
	# Reject distance 4
	var bad_far: Dictionary = session.cast_spell("phase_step", ppos + dir * 4)
	if bool(bad_far.get("ok", false)):
		return "Phase Step should reject distance-4 tile"
	# Accept a valid tile from get_spell_target_tiles
	var dest: Vector2i = valid_tp[0]
	var tp_res: Dictionary = session.cast_spell("phase_step", dest)
	if not bool(tp_res.get("ok", false)):
		return "Expected Phase Step to valid tile %s to succeed, got %s" % [str(dest), str(tp_res)]
	if session.get_player_pos() != dest:
		return "Expected player to teleport to %s, got %s" % [str(dest), str(session.get_player_pos())]

	# 7. Formula-free prose check on recent action log entries
	var logs: Array = session.get_action_log()
	var checked_logs: int = 0
	for entry: Dictionary in logs:
		var msg: String = String(entry.get("text", ""))
		var err: String = _check_prose(msg, "Action Log spell entry")
		if not err.is_empty():
			return err
		checked_logs += 1
	if checked_logs == 0:
		return "Expected spell action log entries"

	return "OK"


func test_03_staff_basic_arcane_bolt_spell_power_and_auto_combat(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2520, {
		"character_name": "Aurelia",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "standard",
	})

	# 1. Equipped staff exposes ranged info at range 4 with no ammo required
	var rinfo: Dictionary = session.get_equipped_ranged_info()
	if not bool(rinfo.get("is_ranged", false)) or String(rinfo.get("weapon_type_id", "")) != "staff":
		return "Expected equipped staff to report as ranged weapon, got %s" % str(rinfo)
	if int(rinfo.get("range", 0)) != 4:
		return "Expected staff basic Arcane Bolt range 4, got %d" % int(rinfo.get("range", 0))
	if not bool(rinfo.get("has_ammo", false)):
		return "Expected staff basic Arcane Bolt to not require arrows/ammo"

	# 2. Higher material/quality staff increases get_spell_power()
	var sp_wood: int = int(session.get_spell_power())
	var mw_staff: Dictionary = session.create_item("staff", "mithril", "masterwork")
	session.add_item_to_inventory(mw_staff)
	session.equip_item(String(mw_staff["uid"]))
	var sp_mithril: int = int(session.get_spell_power())
	if sp_mithril <= sp_wood:
		return "Expected Masterwork Mithril Staff to boost spell power (%d -> %d)" % [sp_wood, sp_mithril]

	# 3. Auto-Combat uses equipped staff to fire Arcane Bolt at range without stepping into melee
	var ppos: Vector2i = session.get_player_pos()
	var target_pos: Vector2i = Vector2i(-1, -1)
	for cand: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var tp: Vector2i = ppos + cand * 3
		if session.is_in_bounds(tp) and session.has_line_of_sight(ppos, tp) and not session.is_tile_blocking_los(tp):
			target_pos = tp
			break
	if target_pos.x < 0:
		return "Could not find clear range-3 tile for staff Auto-Combat test"

	var enemy: Dictionary = session.spawn_enemy_for_test("forest_slime", target_pos)
	var euid: String = String(enemy["uid"])
	var cast_xp_before: float = float(session.get_skill("casting").get("xp", 0.0))
	session.set_auto_combat(true, euid, "balanced")
	var step_res: Dictionary = session.step_auto_combat()
	if not bool(step_res.get("ok", false)) or String(step_res.get("action", "")) != "ranged_attack":
		return "Expected Auto-Combat with staff to fire ranged Arcane Bolt, got %s" % str(step_res)
	if session.get_player_pos() != ppos:
		return "Expected Auto-Combat with staff to fire from range without moving"
	if float(session.get_skill("casting").get("xp", 0.0)) <= cast_xp_before and int(session.get_skill("casting").get("level", 0)) == 3:
		return "Expected staff basic Arcane Bolt to train casting skill"

	return "OK"


func test_04_spellbooks_teach_any_class_dungeon_chest_and_save_roundtrip(_tree: SceneTree) -> String:
	# 1. Dwarf Warrior starts with 0 known spells, can read a Spellbook to learn Mend permanently
	var warrior: Object = GameSessionScript.new()
	warrior.start_new_game(2530, {
		"character_name": "Thorin",
		"race_id": "dwarf",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	if not (warrior.get_known_spells() as Array).is_empty():
		return "Expected Dwarf Warrior to start with no known spells, got %s" % str(warrior.get_known_spells())

	var sb1: Dictionary = warrior.create_item("spellbook_mend", "", "normal", 2)
	warrior.add_item_to_inventory(sb1)
	var sb_uid: String = String(sb1["uid"])
	var read_res: Dictionary = warrior.read_spellbook(sb_uid)
	if not bool(read_res.get("ok", false)):
		return "Expected Warrior to read Spellbook: Mend successfully, got %s" % str(read_res)
	if not bool(warrior.knows_spell("mend")):
		return "Expected Warrior to permanently know 'mend' after reading Spellbook"
	if int(warrior.get_item_count("spellbook_mend")) != 1:
		return "Expected reading Spellbook to consume 1 copy (2 -> 1), got %d" % int(warrior.get_item_count("spellbook_mend"))

	# 2. Reading a duplicate Spellbook for an already-known spell fails cleanly without consuming the book
	var dup_res: Dictionary = warrior.read_spellbook(sb_uid)
	if bool(dup_res.get("ok", true)) or String(dup_res.get("reason", "")) != "already_known":
		return "Expected duplicate Spellbook read to return already_known, got %s" % str(dup_res)
	if int(warrior.get_item_count("spellbook_mend")) != 1:
		return "Duplicate Spellbook read must not consume the book"

	# 3. Warrior can now cast Mend!
	warrior.apply_damage(20, "test")
	var hp_b: int = int(warrior.get_vitals()["hp"])
	var cast_res: Dictionary = warrior.cast_spell("mend")
	if not bool(cast_res.get("ok", false)) or int(warrior.get_vitals()["hp"]) <= hp_b:
		return "Expected Warrior to cast newly learned Mend, got %s" % str(cast_res)

	# 4. Save / Load round-trip preserves known_spells, and legacy save without known_spells loads safely
	var save_dict: Dictionary = warrior.to_save_dict()
	var loaded: Object = GameSessionScript.new()
	var load_res: Dictionary = loaded.from_save_dict(save_dict)
	if not bool(load_res.get("ok", false)):
		return "Failed to load saved session: %s" % str(load_res)
	if not bool(loaded.knows_spell("mend")):
		return "Expected loaded session to preserve known_spells ['mend'], got %s" % str(loaded.get_known_spells())

	var legacy_dict: Dictionary = save_dict.duplicate(true)
	(legacy_dict["player"] as Dictionary).erase("known_spells")
	var legacy_prog: Dictionary = legacy_dict.get("progression", {}) as Dictionary
	if legacy_prog.has("skills"):
		(legacy_prog["skills"] as Dictionary).erase("casting")
	var legacy_session: Object = GameSessionScript.new()
	var leg_res: Dictionary = legacy_session.from_save_dict(legacy_dict)
	if not bool(leg_res.get("ok", false)):
		return "Legacy save without known_spells/casting failed to load: %s" % str(leg_res)
	if not (legacy_session.get_known_spells() as Array).is_empty():
		return "Legacy save should default known_spells to empty array"
	if legacy_session.get_skill("casting").is_empty():
		return "Legacy save should synthesize default casting skill"

	# 5. Dungeon chest loot table includes a readable Spellbook
	warrior.set_player_pos_for_test(warrior.get_dungeon_entrance_pos())
	warrior.descend_dungeon()
	var chest_pos: Vector2i = warrior.get_dungeon_chest_pos()
	warrior.set_player_pos_for_test(chest_pos + Vector2i(-1, 0))
	if not warrior.is_in_bounds(warrior.get_player_pos()):
		warrior.set_player_pos_for_test(chest_pos)
	var chest_res: Dictionary = warrior.open_treasure_chest(chest_pos)
	if not bool(chest_res.get("ok", false)):
		return "Failed to open dungeon treasure chest: %s" % str(chest_res)
	var found_spellbook_reward: bool = false
	for rew: Dictionary in (chest_res.get("rewards", []) as Array):
		if String(rew.get("category", "")) == "spellbook":
			found_spellbook_reward = true
			break
	if not found_spellbook_reward:
		return "Expected dungeon treasure chest to include a readable Spellbook reward, got %s" % str(chest_res.get("rewards", []))

	return "OK"


func test_05_hotbar_spell_slotting_aoe_targeting_overlay_and_spellbook_ui_e2e(tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(2540, {
		"character_name": "Seraphina",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "standard",
	})
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state != null:
		app_state.set("active_session", session)

	var main_scene: Node = MainScene.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame
	main_scene.call("refresh_ui")
	await tree.process_frame

	# 1. Verify Mage starter spells are slotted on the Hotbar
	var slots: Array = main_scene.call("get_hotbar_slots") as Array
	var mend_idx: int = -1
	var ember_idx: int = -1
	for i: int in range(slots.size()):
		var entry: Dictionary = slots[i] as Dictionary
		if String(entry.get("kind", "")) == "spell":
			if String(entry.get("spell_id", "")) == "mend":
				mend_idx = i
			elif String(entry.get("spell_id", "")) == "ember_burst":
				ember_idx = i
	if mend_idx < 0 or ember_idx < 0:
		main_scene.queue_free()
		return "Expected Mage starter spells (mend, ember_burst) on Hotbar, got %s" % str(slots)

	# 2. Trigger Mend directly from Hotbar
	session.apply_damage(25, "test")
	var hp_before: int = int(session.get_vitals()["hp"])
	var mend_res: Dictionary = main_scene.call("use_hotbar_slot", mend_idx) as Dictionary
	await tree.process_frame
	if not bool(mend_res.get("ok", false)) or int(session.get_vitals()["hp"]) <= hp_before:
		main_scene.queue_free()
		return "Expected Hotbar Mend slot to heal HP immediately, got %s" % str(mend_res)

	# 3. Trigger Ember Burst from Hotbar -> enters targeting mode with 3x3 AoE overlay
	var ember_res: Dictionary = main_scene.call("use_hotbar_slot", ember_idx) as Dictionary
	await tree.process_frame
	if not bool(ember_res.get("ok", false)) or not bool(main_scene.call("is_ranged_targeting_active")):
		main_scene.queue_free()
		return "Expected Hotbar Ember Burst slot to enter grid targeting mode, got %s" % str(ember_res)

	var tstate: Dictionary = main_scene.call("get_ranged_targeting_state") as Dictionary
	if String(tstate.get("spell_id", "")) != "ember_burst":
		main_scene.queue_free()
		return "Expected targeting state spell_id 'ember_burst', got %s" % str(tstate)

	var ppos: Vector2i = session.get_player_pos()
	var target_tile: Vector2i = Vector2i(-1, -1)
	var valid_ember_tiles: Array[Vector2i] = session.get_spell_target_tiles("ember_burst")
	for vt: Vector2i in valid_ember_tiles:
		if (session.get_spell_aoe_tiles("ember_burst", vt) as Array).size() == 9 and vt != ppos:
			target_tile = vt
			break
	if target_tile.x < 0:
		main_scene.queue_free()
		return "Could not find valid 3x3 ember_burst target tile"

	session.spawn_enemy_for_test("forest_slime", target_tile)
	main_scene.call("set_ranged_cursor", target_tile)
	await tree.process_frame

	var renderer: Node = main_scene.get_node_or_null("WorldRenderer")
	if renderer == null:
		main_scene.queue_free()
		return "Missing WorldRenderer in Main scene"
	var ov: Dictionary = renderer.call("get_targeting_overlay_state") as Dictionary
	if not bool(ov.get("active", false)):
		main_scene.queue_free()
		return "Expected WorldRenderer targeting overlay active for Ember Burst"
	if (ov.get("aoe_tiles", []) as Array).size() != 9:
		main_scene.queue_free()
		return "Expected 9 AoE tiles in WorldRenderer overlay for Ember Burst 3x3, got %s" % str(ov)

	var confirm_res: Dictionary = main_scene.call("confirm_ranged_target", target_tile) as Dictionary
	await tree.process_frame
	if not bool(confirm_res.get("ok", false)) or String(confirm_res.get("spell_id", "")) != "ember_burst":
		main_scene.queue_free()
		return "Expected confirming Ember Burst target to cast spell, got %s" % str(confirm_res)

	# 4. Read Spellbook: Phase Step via InventoryModal, slot onto Hotbar, and teleport via targeting UX
	var sb_ps: Dictionary = session.create_item("spellbook_phase_step", "", "normal", 1)
	session.add_item_to_inventory(sb_ps)
	var inv_modal: Control = main_scene.get_node_or_null("%InventoryModal") as Control
	if inv_modal == null:
		main_scene.queue_free()
		return "Missing InventoryModal in Main scene"
	inv_modal.call("refresh_from_session", session)
	var inv_items: Array = session.get_inventory_items()
	var sb_idx: int = -1
	for i: int in range(inv_items.size()):
		if String((inv_items[i] as Dictionary).get("base_type_id", "")) == "spellbook_phase_step":
			sb_idx = i
			break
	if sb_idx < 0:
		main_scene.queue_free()
		return "Spellbook: Phase Step not found in inventory"
	inv_modal.call("select_item_index", sb_idx)
	var ui_read_res: Dictionary = inv_modal.call("read_selected") as Dictionary
	await tree.process_frame
	if not bool(ui_read_res.get("ok", false)) or not bool(session.knows_spell("phase_step")):
		main_scene.queue_free()
		return "Expected InventoryModal.read_selected() to teach phase_step, got %s" % str(ui_read_res)

	if not bool(main_scene.call("slot_spell_on_hotbar", 5, "phase_step")):
		main_scene.queue_free()
		return "Expected slot_spell_on_hotbar(5, 'phase_step') to succeed"
	main_scene.call("use_hotbar_slot", 5)
	await tree.process_frame
	var tp_ov: Dictionary = renderer.call("get_targeting_overlay_state") as Dictionary
	var tp_range: Array = tp_ov.get("range_tiles", []) as Array
	if not bool(tp_ov.get("active", false)) or tp_range.is_empty():
		main_scene.queue_free()
		return "Expected Phase Step targeting overlay to highlight valid teleport tiles"
	var tp_dest: Vector2i = tp_range[0] as Vector2i
	var tp_confirm: Dictionary = main_scene.call("confirm_ranged_target", tp_dest) as Dictionary
	await tree.process_frame
	if not bool(tp_confirm.get("ok", false)) or session.get_player_pos() != tp_dest:
		main_scene.queue_free()
		return "Expected Phase Step confirm to teleport player to %s, got %s" % [str(tp_dest), str(tp_confirm)]

	main_scene.queue_free()
	await tree.process_frame
	return "OK"


func test_06_hotbar_pinned_spells_persist_across_save_load_e2e(tree: SceneTree) -> String:
	var main1: Node = MainScene.instantiate()
	tree.root.add_child(main1)
	await tree.process_frame
	var s1: Object = main1.call("get_session")
	s1.start_new_game(2506, {
		"character_name": "Lyra",
		"race_id": "elf",
		"class_id": "mage",
		"run_mode": "standard",
	})
	main1.call("_sync_all_views")
	await tree.process_frame

	# Pin Arcane Bolt to slot 3 and Mend to slot 5
	if not bool(main1.call("slot_spell_on_hotbar", 3, "arcane_bolt")):
		main1.queue_free()
		return "Failed to pin arcane_bolt to slot 3"
	if not bool(main1.call("slot_spell_on_hotbar", 5, "mend")):
		main1.queue_free()
		return "Failed to pin mend to slot 5"

	var save_dict: Dictionary = s1.to_save_dict()
	main1.queue_free()
	await tree.process_frame

	# Boot a fresh Main scene, load the saved session, and verify pins survive on the Hotbar
	var main2: Node = MainScene.instantiate()
	tree.root.add_child(main2)
	await tree.process_frame
	var s2: Object = main2.call("get_session")
	var lres: Dictionary = s2.from_save_dict(save_dict)
	if not bool(lres.get("ok", false)):
		main2.queue_free()
		return "from_save_dict failed: %s" % str(lres)
	main2.call("_sync_all_views")
	await tree.process_frame

	var slot3: Dictionary = main2.call("select_hotbar_slot", 3) as Dictionary
	var slot5: Dictionary = main2.call("select_hotbar_slot", 5) as Dictionary
	if String(slot3.get("kind", "")) != "spell" or String(slot3.get("spell_id", "")) != "arcane_bolt":
		main2.queue_free()
		return "Expected slot 3 to restore pinned arcane_bolt after reload, got %s" % str(slot3)
	if String(slot5.get("kind", "")) != "spell" or String(slot5.get("spell_id", "")) != "mend":
		main2.queue_free()
		return "Expected slot 5 to restore pinned mend after reload, got %s" % str(slot5)

	# Legacy save without hotbar_pinned_spells loads cleanly with empty pins
	var legacy: Dictionary = save_dict.duplicate(true)
	(legacy["player"] as Dictionary).erase("hotbar_pinned_spells")
	var s_leg: Object = GameSessionScript.new()
	if not bool(s_leg.from_save_dict(legacy).get("ok", false)):
		main2.queue_free()
		return "Legacy save without hotbar_pinned_spells failed to load"
	if not s_leg.has_method("get_hotbar_pinned_spells") or not (s_leg.get_hotbar_pinned_spells() as Dictionary).is_empty():
		main2.queue_free()
		return "Legacy save should default hotbar_pinned_spells to empty"

	main2.queue_free()
	await tree.process_frame
	return "OK"



