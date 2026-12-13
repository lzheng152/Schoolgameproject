extends RefCounted

## Behavioral TDD tests for Host (Symbiosis) Bond Slot, Companion Gear, and Homestead Chicken Eggs.
## Tests operate at the GameSession simulation seam and Main/PartyWindow UI seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const MainScene := preload("res://scenes/Main.tscn")


func test_01_host_bond_slot_attach_detach_bonuses_and_auto_detach(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4201)

	if not session.has_method("host_companion"):
		return "GameSession missing host_companion()"

	var pv_base: int = int(session.get_player_defense_stats()["pv"])
	var dv_base: int = int(session.get_player_defense_stats()["dv"])

	# Recruit Homestead Goat (mountable, not hostable) and Putit Pet (hostable)
	session.recruit_companion("homestead_goat")
	session.recruit_companion("putit_pet")

	# Non-hostable companion cannot enter Host slot
	var bad_host: Dictionary = session.host_companion("homestead_goat")
	if bool(bad_host.get("ok", false)):
		return "Non-hostable Homestead Goat must not enter Host slot"

	# Mount Goat AND Host Putit Pet simultaneously
	var mres: Dictionary = session.mount_companion("homestead_goat")
	var hres: Dictionary = session.host_companion("putit_pet")
	if not bool(mres.get("ok", false)) or not bool(hres.get("ok", false)):
		return "Expected both Mount and Host to attach simultaneously: m=%s h=%s" % [str(mres), str(hres)]
	if not bool(session.is_mounted()) or not bool(session.is_hosted()):
		return "Expected is_mounted() and is_hosted() both true"
	if String(session.get_hosted_companion_id()) != "putit_pet":
		return "Expected hosted companion 'putit_pet', got '%s'" % String(session.get_hosted_companion_id())

	# Hosted companion must not appear as a separate map blocker entity
	for ent: Dictionary in session.get_entities():
		if String(ent.get("companion_id", "")) == "putit_pet":
			return "Hosted companion should be hidden from map entities"

	# Putit Pet grants +2 PV while Hosted
	var pv_hosted: int = int(session.get_player_defense_stats()["pv"])
	if pv_hosted != pv_base + 2:
		return "Expected Putit Pet Host bonus +2 PV (base=%d, got=%d)" % [pv_base, pv_hosted]

	# Detach Putit Pet -> PV returns to base, entity returns to map
	var dres: Dictionary = session.detach_host_companion()
	if not bool(dres.get("ok", false)) or bool(session.is_hosted()):
		return "detach_host_companion() failed: %s" % str(dres)
	if int(session.get_player_defense_stats()["pv"]) != pv_base:
		return "PV should return to base after detaching Host"

	# Bench Putit Pet, recruit Homestead Chicken, Host Chicken -> +3 DV
	session.bench_companion("putit_pet")
	var rec_ch: Dictionary = session.recruit_companion("homestead_chicken")
	if not bool(rec_ch.get("ok", false)):
		return "Failed to recruit Homestead Chicken: %s" % str(rec_ch)
	if not bool(session.host_companion("homestead_chicken").get("ok", false)):
		return "Failed to host Homestead Chicken"
	var dv_hosted: int = int(session.get_player_defense_stats()["dv"])
	if dv_hosted != dv_base + 3:
		return "Expected Homestead Chicken Host bonus +3 DV (base=%d, got=%d)" % [dv_base, dv_hosted]

	# Downing the hosted companion auto-detaches it from Host slot
	var dmg_res: Dictionary = session.damage_companion_for_test("homestead_chicken", 999)
	if not bool(dmg_res.get("auto_unhosted", false)) or bool(session.is_hosted()):
		return "Downing a hosted companion must auto-detach it from Host slot: %s" % str(dmg_res)

	return "OK"


func test_02_companion_gear_equip_unequip_stats_bench_and_guards(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4202, {
		"character_name": "Sylph",
		"race_id": "fairy",
		"class_id": "warrior",
		"run_mode": "standard",
	})
	if not session.has_method("equip_companion_item"):
		return "GameSession missing equip_companion_item()"

	session.recruit_companion("loyal_hound")
	var base_combatant: Dictionary = session.get_companion_effective_stats("loyal_hound")

	# Heavy Iron Armor (4.2kg > Fairy 2.5kg cap), Fine Iron Sword, Silver Ring
	var sword: Dictionary = session.create_item("sword", "iron", "fine", 1)
	var armor: Dictionary = session.create_item("armor", "iron", "normal", 1)
	var ring: Dictionary = session.create_item("ring", "silver", "normal", 1)
	var bow: Dictionary = session.create_item("bow", "wood", "normal", 1)
	session.add_item_to_inventory(sword)
	session.add_item_to_inventory(armor)
	session.add_item_to_inventory(ring)
	session.add_item_to_inventory(bow)

	var wt_before: float = float(session.get_vitals()["carry_weight"])

	# Ranged weapon rejected for companion
	if bool(session.equip_companion_item("loyal_hound", String(bow["uid"])).get("ok", false)):
		return "Companions must not equip ranged bows"

	# Equip sword, heavy armor (bypasses Fairy cap!), and ring
	for it: Dictionary in [sword, armor, ring]:
		var er: Dictionary = session.equip_companion_item("loyal_hound", String(it["uid"]))
		if not bool(er.get("ok", false)):
			return "Failed to equip %s on Loyal Hound: %s" % [String(it["display_name"]), str(er)]

	# Items moved out of player backpack -> player carry weight drops
	var wt_after: float = float(session.get_vitals()["carry_weight"])
	if wt_after >= wt_before:
		return "Equipping Companion Gear should reduce player carry weight (before=%.2f, after=%.2f)" % [wt_before, wt_after]

	# Combatant stats reflect equipped gear
	var geared: Dictionary = session.get_companion_effective_stats("loyal_hound")
	if int(geared["pv"]) <= int(base_combatant["pv"]):
		return "Expected equipped Iron Cuirass to boost companion PV"
	if int(geared["dv"]) <= int(base_combatant["dv"]):
		return "Expected equipped Silver Ring + Sword to boost companion DV"
	if int(geared["pen"]) <= int(base_combatant["pen"]):
		return "Expected equipped gear to boost companion Pen"

	# Benching keeps Companion Gear intact
	session.bench_companion("loyal_hound")
	var benched_eq: Dictionary = session.get_companion_equipment("loyal_hound")
	if (benched_eq.get("weapon", {}) as Dictionary).is_empty() or (benched_eq.get("armor", {}) as Dictionary).is_empty():
		return "Benching companion must preserve equipped Companion Gear"

	# Unequipping returns item to player backpack
	var ures: Dictionary = session.unequip_companion_slot("loyal_hound", "armor")
	if not bool(ures.get("ok", false)):
		return "unequip_companion_slot failed: %s" % str(ures)
	if session.get_inventory_item(String(armor["uid"])).is_empty():
		return "Unequipped Companion Gear must return to player backpack"

	return "OK"


func test_03_homestead_chicken_daily_egg_and_save_roundtrip(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4203)

	if session.get_registry().get_ingredient("egg").is_empty():
		return "Missing 'egg' ingredient in DataRegistry"
	if not session.has_method("collect_chicken_egg"):
		return "GameSession missing collect_chicken_egg()"

	# Move beside Homestead Chicken and collect daily Fresh Egg
	var cpos: Vector2i = session.get_homestead_chicken_pos()
	session.set_player_pos_for_test(cpos + Vector2i(-1, 0))
	var res1: Dictionary = session.collect_chicken_egg()
	if not bool(res1.get("ok", false)):
		return "collect_chicken_egg() failed: %s" % str(res1)
	if int(session.get_item_count("ingredient", "", "egg")) != 1:
		return "Expected 1 Fresh Egg in inventory after collecting"

	# Second attempt same day fails
	if bool(session.collect_chicken_egg().get("ok", false)):
		return "Collecting Fresh Egg twice on the same day must fail"

	# Recruit, Host, and equip Homestead Chicken, then save & reload
	session.recruit_companion("homestead_chicken")
	session.host_companion("homestead_chicken")
	var charm: Dictionary = session.create_item("amulet", "copper", "fine", 1)
	session.add_item_to_inventory(charm)
	session.equip_companion_item("homestead_chicken", String(charm["uid"]))

	var saved: Dictionary = session.to_save_dict()
	var loaded: Object = GameSessionScript.new()
	var lres: Dictionary = loaded.from_save_dict(saved)
	if not bool(lres.get("ok", false)):
		return "from_save_dict failed: %s" % str(lres)
	if String(loaded.get_hosted_companion_id()) != "homestead_chicken":
		return "Loaded session did not restore hosted companion"
	if bool(loaded.can_collect_egg_today()):
		return "Loaded session should remember chicken egg already collected today"
	var loaded_eq: Dictionary = loaded.get_companion_equipment("homestead_chicken")
	if String((loaded_eq.get("accessory", {}) as Dictionary).get("uid", "")) != String(charm["uid"]):
		return "Loaded session did not restore Companion Gear accessory"

	return "OK"


func test_04_party_window_host_hotkey_gear_and_hud_e2e(tree: SceneTree) -> String:
	var main: Node = MainScene.instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	var session: Object = main.call("get_session")
	session.start_new_game(4204)
	session.recruit_companion("putit_pet")
	session.recruit_companion("homestead_chicken")
	main.call("_sync_all_views")
	await tree.process_frame

	# Toggle Host via Main.execute_toggle_host() (bound to H)
	var hres: Dictionary = main.call("execute_toggle_host")
	await tree.process_frame
	if not bool(hres.get("ok", false)) or not bool(session.is_hosted()):
		main.queue_free()
		await tree.process_frame
		return "execute_toggle_host() failed: %s" % str(hres)

	# Open PartyWindow and verify Host summary & Companion Gear controls render
	main.call("toggle_party")
	await tree.process_frame
	var party_modal: Control = main.get_node("%PartyModal") as Control
	if party_modal == null or not party_modal.visible:
		main.queue_free()
		await tree.process_frame
		return "PartyModal did not open"

	var summary_txt: String = String(party_modal.call("get_summary_text"))
	if not summary_txt.contains("Host:"):
		main.queue_free()
		await tree.process_frame
		return "Expected PartyWindow summary to display Host status, got '%s'" % summary_txt

	# Equip an item on Putit Pet and refresh PartyWindow
	var ring: Dictionary = session.create_item("ring", "copper", "fine", 1)
	session.add_item_to_inventory(ring)
	var eq_res: Dictionary = session.equip_companion_item("putit_pet", String(ring["uid"]))
	main.call("_sync_all_views")
	await tree.process_frame
	if not bool(eq_res.get("ok", false)):
		main.queue_free()
		await tree.process_frame
		return "equip_companion_item failed in Main E2E: %s" % str(eq_res)

	# Detach via H hotkey inside PartyWindow
	var h_ev: InputEventKey = InputEventKey.new()
	h_ev.keycode = KEY_H
	h_ev.physical_keycode = KEY_H
	h_ev.pressed = true
	var handled: bool = bool(party_modal.call("handle_modal_key_event", h_ev))
	await tree.process_frame
	if not handled or bool(session.is_hosted()):
		main.queue_free()
		await tree.process_frame
		return "Pressing H inside PartyWindow should detach Host"

	main.queue_free()
	await tree.process_frame
	return "OK"
