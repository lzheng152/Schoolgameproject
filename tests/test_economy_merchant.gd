extends RefCounted

## Behavioral TDD tests for Economy, Traveling Merchant, Buyback, and Dismantling.
## Tests operate at the GameSession simulation seam and Main/FloatingWindow UI seam.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const MainScene := preload("res://scenes/Main.tscn")
const AudioManagerScript := preload("res://scripts/ui/AudioManager.gd")


func test_01_gold_wallet_and_collapse_preservation(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4101)

	if not session.has_method("get_gold"):
		return "GameSession missing get_gold()"
	if int(session.get_gold()) != 0:
		return "Expected new run to start with 0 Gold, got %d" % int(session.get_gold())

	session.add_gold(75)
	if int(session.get_gold()) != 75:
		return "Expected 75 Gold after add_gold(75), got %d" % int(session.get_gold())

	# Gold is weightless — carry weight must not change when adding Gold
	var w_before: float = float(session.get_vitals().get("carry_weight", 0.0))
	session.add_gold(500)
	var w_after: float = float(session.get_vitals().get("carry_weight", 0.0))
	if not is_equal_approx(w_before, w_after):
		return "Gold must be weightless (before=%.2f, after=%.2f)" % [w_before, w_after]

	if not session.spend_gold(125):
		return "spend_gold(125) should succeed when holding 575 Gold"
	if int(session.get_gold()) != 450:
		return "Expected 450 Gold after spend_gold(125), got %d" % int(session.get_gold())
	if session.spend_gold(999):
		return "spend_gold(999) should fail when holding 450 Gold"
	if int(session.get_gold()) != 450:
		return "Gold should remain 450 after failed spend_gold"

	# Standard collapse must preserve 100% of Gold AND sync Traveling Merchant schedule for Day 2 morning
	session.apply_damage(9999, "hazard")
	if int(session.get_gold()) != 450:
		return "Standard collapse must preserve 100%% of Gold, got %d" % int(session.get_gold())
	if bool(session.is_merchant_present()):
		return "Traveling Merchant must be synced absent immediately after collapsing from Day 1 to Day 2 morning"

	return "OK"


func test_02_traveling_merchant_schedule_stock_and_trading(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4102)

	# Day 1 daytime: Traveling Merchant is present near camp
	if not session.has_method("is_merchant_present"):
		return "GameSession missing is_merchant_present()"
	if not bool(session.is_merchant_present()):
		return "Expected Traveling Merchant present on Day 1 daytime"

	var mstatus: Dictionary = session.get_merchant_status()
	if not bool(mstatus.get("present", false)):
		return "get_merchant_status() should report present=true on Day 1"

	var stock: Array[Dictionary] = session.get_merchant_stock()
	if stock.size() < 8 or stock.size() > 10:
		return "Expected 8-10 Merchant Stock items, got %d" % stock.size()

	# Stock must contain at least 1 Spellbook and all seeds must be Fine or Superior
	var has_spellbook: bool = false
	for entry: Dictionary in stock:
		var it: Dictionary = entry.get("item", {}) as Dictionary
		if String(it.get("base_type_id", "")).begins_with("spellbook_"):
			has_spellbook = true
		if String(it.get("base_type_id", "")) == "seed":
			var sq: String = String(it.get("quality_id", ""))
			if sq not in ["fine", "superior"]:
				return "Expected Merchant Stock seed quality to be fine/superior, got '%s'" % sq
	if not has_spellbook:
		return "Expected Merchant Stock to include at least 1 Spellbook"

	# Verify entity exists on overworld map and bump / E opens merchant
	var merchant_ent: Dictionary = {}
	for ent: Dictionary in session.get_entities():
		if String(ent.get("id", "")) == "traveling_merchant":
			merchant_ent = ent
			break
	if merchant_ent.is_empty():
		return "Expected traveling_merchant entity on Overworld map on Day 1"

	# Sell an unequipped item at 50% (min 1 g) and verify Buyback at same sell price
	var sword: Dictionary = session.create_item("sword", "iron", "normal", 1)
	session.add_item_to_inventory(sword)
	var expected_sell: int = maxi(1, int(floor(float(int(sword["value"])) * 0.5)))
	if int(session.get_sell_price(sword)) != expected_sell:
		return "Expected sell price %d, got %d" % [expected_sell, int(session.get_sell_price(sword))]

	# Equipped item cannot be sold
	session.equip_item(String(sword["uid"]))
	var eq_sell: Dictionary = session.sell_to_merchant(String(sword["uid"]), 1)
	if bool(eq_sell.get("ok", false)):
		return "Selling an equipped item must fail"

	# Unequip and sell
	session.unequip_slot("weapon")
	var sell_res: Dictionary = session.sell_to_merchant(String(sword["uid"]), 1)
	if not bool(sell_res.get("ok", false)):
		return "sell_to_merchant failed: %s" % str(sell_res)
	if int(session.get_gold()) != expected_sell:
		return "Expected %d Gold after selling sword, got %d" % [expected_sell, int(session.get_gold())]
	if String(sell_res.get("sfx", "")) != "coin":
		return "Expected 'coin' sfx on sell, got '%s'" % String(sell_res.get("sfx", ""))

	# Buyback restores the item for the exact sell price
	var buyback: Array[Dictionary] = session.get_merchant_buyback()
	if buyback.size() != 1:
		return "Expected 1 Buyback entry after selling sword, got %d" % buyback.size()
	var bb_id: String = String(buyback[0].get("entry_id", ""))
	var bb_res: Dictionary = session.buyback_from_merchant(bb_id)
	if not bool(bb_res.get("ok", false)):
		return "buyback_from_merchant failed: %s" % str(bb_res)
	if int(session.get_gold()) != 0:
		return "Expected 0 Gold after buying back sword, got %d" % int(session.get_gold())
	if session.get_merchant_buyback().size() != 0:
		return "Expected empty Buyback after reclaiming item"

	# Buy an item from Merchant Stock at 100% value
	var target_entry: Dictionary = stock[0]
	var buy_price: int = int(target_entry.get("price", 0))
	var buy_id: String = String(target_entry.get("entry_id", ""))
	# Insufficient gold fails
	var poor_res: Dictionary = session.buy_from_merchant(buy_id)
	if bool(poor_res.get("ok", false)):
		return "Buying without enough Gold must fail"
	session.add_gold(buy_price + 10)
	var buy_res: Dictionary = session.buy_from_merchant(buy_id)
	if not bool(buy_res.get("ok", false)):
		return "buy_from_merchant failed: %s" % str(buy_res)
	if int(session.get_gold()) != 10:
		return "Expected 10 Gold remaining after purchase, got %d" % int(session.get_gold())

	# Put something in Buyback, then advance to Dusk (turn 160) -> merchant departs & Buyback clears
	session.sell_to_merchant(String(sword["uid"]), 1)
	if session.get_merchant_buyback().size() != 1:
		return "Expected 1 Buyback item before dusk"
	for _i: int in range(160):
		session.wait_turn()
	if bool(session.is_merchant_present()):
		return "Expected Traveling Merchant to depart at Dusk (turn 160)"
	if not session.get_merchant_buyback().is_empty():
		return "Expected Buyback to clear when Traveling Merchant departs"

	# Advance into Day 2 daytime -> absent
	for _i: int in range(85):
		session.wait_turn()
	if int(session.get_time_state()["day"]) != 2:
		return "Expected Day 2, got %d" % int(session.get_time_state()["day"])
	if bool(session.is_merchant_present()):
		return "Expected Traveling Merchant absent on Day 2"
	var day2_status: Dictionary = session.get_merchant_status()
	if int(day2_status.get("next_visit_day", 0)) != 3:
		return "Expected next_visit_day=3 on Day 2, got %d" % int(day2_status.get("next_visit_day", 0))

	# Advance into Day 3 daytime -> returns with fresh stock
	for _i: int in range(240):
		session.wait_turn()
	if int(session.get_time_state()["day"]) != 3:
		return "Expected Day 3, got %d" % int(session.get_time_state()["day"])
	if not bool(session.is_merchant_present()):
		return "Expected Traveling Merchant present again on Day 3 daytime"
	var stock_day3: Array[Dictionary] = session.get_merchant_stock()
	if stock_day3.size() < 8 or stock_day3.size() > 10:
		return "Expected 8-10 refreshed Merchant Stock items on Day 3, got %d" % stock_day3.size()

	return "OK"


func test_03_dismantling_yields_xp_and_guards(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4103)

	if not session.has_method("dismantle_item"):
		return "GameSession missing dismantle_item()"

	# 1. Wood tool -> 1 Wood Log, 1 turn, 0 Stamina, Crafting XP
	var wood_axe: Dictionary = session.create_item("axe", "wood", "normal", 1)
	session.add_item_to_inventory(wood_axe)
	var sta_before: int = int(session.get_vitals()["stamina"])
	var turns_before: int = int(session.get_time_state()["total_turns"])
	var res_wood: Dictionary = session.dismantle_item(String(wood_axe["uid"]))
	if not bool(res_wood.get("ok", false)):
		return "Dismantling Wood Axe failed: %s" % str(res_wood)
	if String(res_wood.get("sfx", "")) != "dismantle":
		return "Expected 'dismantle' sfx, got '%s'" % String(res_wood.get("sfx", ""))
	if int(session.get_item_count("log", "wood")) != 1:
		return "Expected 1 Wood Log from dismantling Wood Axe, got %d" % int(session.get_item_count("log", "wood"))
	if int(session.get_vitals()["stamina"]) != sta_before:
		return "Dismantling must cost 0 Stamina"
	if int(session.get_time_state()["total_turns"]) != turns_before + 1:
		return "Dismantling must cost 1 turn"
	if float(res_wood.get("xp_gained", 0.0)) <= 0.0:
		return "Expected positive Crafting XP gained from dismantling"

	# 2. Stone weapon -> 1 Stone Ore
	var stone_mace: Dictionary = session.create_item("mace", "stone", "normal", 1)
	session.add_item_to_inventory(stone_mace)
	var res_stone: Dictionary = session.dismantle_item(String(stone_mace["uid"]))
	if not bool(res_stone.get("ok", false)):
		return "Dismantling Stone Mace failed: %s" % str(res_stone)
	if int(session.get_item_count("ore", "stone")) != 1:
		return "Expected 1 Stone Ore from dismantling Stone Mace"

	# 3. Normal Iron Sword -> 1 Iron Ingot; Superior Silver Armor -> 2 Silver Ingots; Masterwork Mithril Dagger -> 2 Mithril Ingots
	var iron_sword: Dictionary = session.create_item("sword", "iron", "normal", 1)
	var silver_armor: Dictionary = session.create_item("armor", "silver", "superior", 1)
	var mithril_dagger: Dictionary = session.create_item("dagger", "mithril", "masterwork", 1)
	session.add_item_to_inventory(iron_sword)
	session.add_item_to_inventory(silver_armor)
	session.add_item_to_inventory(mithril_dagger)
	if not bool(session.dismantle_item(String(iron_sword["uid"])).get("ok", false)):
		return "Dismantling Iron Sword failed"
	if int(session.get_item_count("ingot", "iron")) != 1:
		return "Expected 1 Iron Ingot from Normal Iron Sword"
	if not bool(session.dismantle_item(String(silver_armor["uid"])).get("ok", false)):
		return "Dismantling Superior Silver Armor failed"
	if int(session.get_item_count("ingot", "silver")) != 2:
		return "Expected 2 Silver Ingots from Superior Silver Armor"
	if not bool(session.dismantle_item(String(mithril_dagger["uid"])).get("ok", false)):
		return "Dismantling Masterwork Mithril Dagger failed"
	if int(session.get_item_count("ingot", "mithril")) != 2:
		return "Expected 2 Mithril Ingots from Masterwork Mithril Dagger"

	# 4. Guards: equipped items and non-material items (Spellbook / Ingredient) cannot be dismantled
	var eq_sword: Dictionary = session.create_item("sword", "copper", "normal", 1)
	session.add_item_to_inventory(eq_sword)
	session.equip_item(String(eq_sword["uid"]))
	if bool(session.dismantle_item(String(eq_sword["uid"])).get("ok", false)):
		return "Dismantling an equipped item must fail"

	var book: Dictionary = session.create_item("spellbook_mend", "", "normal", 1)
	session.add_item_to_inventory(book)
	if bool(session.dismantle_item(String(book["uid"])).get("ok", false)):
		return "Dismantling a non-material Spellbook must fail"

	return "OK"


func test_04_enemy_and_chest_gold_drops_and_save_roundtrip(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(4104)

	# 1. Defeating an enemy awards Gold
	var ppos: Vector2i = session.get_player_pos()
	var epos: Vector2i = ppos + Vector2i(0, -1)
	var enemy: Dictionary = session.spawn_enemy_for_test("dungeon_skeleton", epos)
	var euid: String = String(enemy.get("uid", ""))
	var strong_sword: Dictionary = session.create_item("greataxe", "mithril", "masterwork", 1)
	session.add_item_to_inventory(strong_sword)
	session.equip_item(String(strong_sword["uid"]))
	for _hit: int in range(20):
		var found: bool = false
		for ent: Dictionary in session.get_entities():
			if String(ent.get("uid", "")) == euid:
				found = true
				break
		if not found:
			break
		session.attack_enemy(euid)
	var gold_after_kill: int = int(session.get_gold())
	if gold_after_kill < 10 or gold_after_kill > 18:
		return "Expected Dungeon Skeleton defeat to award 10-18 Gold, got %d" % gold_after_kill

	# 2. Dungeon treasure chest awards 25-45 Gold bonus
	session.set_player_pos_for_test(session.get_dungeon_entrance_pos())
	session.descend_dungeon()
	var cpos: Vector2i = session.get_dungeon_chest_pos()
	session.set_player_pos_for_test(cpos + Vector2i(0, 1))
	var gold_before_chest: int = int(session.get_gold())
	var chest_res: Dictionary = session.open_treasure_chest(cpos)
	if not bool(chest_res.get("ok", false)):
		return "open_treasure_chest failed: %s" % str(chest_res)
	var chest_gold: int = int(session.get_gold()) - gold_before_chest
	if chest_gold < 25 or chest_gold > 45:
		return "Expected dungeon chest Gold bonus in 25-45, got %d" % chest_gold

	# 3. Save/Load roundtrip preserves Gold, Merchant Stock, and Buyback
	session.set_player_pos_for_test(session.get_dungeon_stairs_up_pos())
	session.ascend_dungeon()
	var junk: Dictionary = session.create_item("dagger", "copper", "normal", 1)
	session.add_item_to_inventory(junk)
	session.sell_to_merchant(String(junk["uid"]), 1)
	var expected_gold: int = int(session.get_gold())
	var expected_stock_n: int = session.get_merchant_stock().size()
	var expected_bb_n: int = session.get_merchant_buyback().size()

	var saved: Dictionary = session.to_save_dict()
	var loaded: Object = GameSessionScript.new()
	var lres: Dictionary = loaded.from_save_dict(saved)
	if not bool(lres.get("ok", false)):
		return "from_save_dict failed: %s" % str(lres)
	if int(loaded.get_gold()) != expected_gold:
		return "Loaded Gold mismatch: expected %d, got %d" % [expected_gold, int(loaded.get_gold())]
	if not bool(loaded.is_merchant_present()):
		return "Loaded merchant presence should be true"
	if loaded.get_merchant_stock().size() != expected_stock_n:
		return "Loaded Merchant Stock count mismatch"
	if loaded.get_merchant_buyback().size() != expected_bb_n:
		return "Loaded Buyback count mismatch"

	# Legacy save without gold/merchant keys loads cleanly
	var legacy: Dictionary = saved.duplicate(true)
	(legacy["player"] as Dictionary).erase("gold")
	legacy.erase("merchant")
	var leg_sess: Object = GameSessionScript.new()
	if not bool(leg_sess.from_save_dict(legacy).get("ok", false)):
		return "Legacy save without gold/merchant failed to load"
	if int(leg_sess.get_gold()) != 0:
		return "Legacy save should default Gold to 0"

	return "OK"


func test_05_merchant_window_inventory_dismantle_and_hud_e2e(tree: SceneTree) -> String:
	# 1. Verify Traveling Merchant sprite is 32x32 and new SFX are registered
	var img: Image = Image.new()
	var img_err: Error = img.load("res://assets/sprites/traveling_merchant.png")
	if img_err != OK or img.get_width() != 32 or img.get_height() != 32:
		return "Expected 32x32 traveling_merchant.png sprite"
	if not AudioManagerScript.SFX_PATHS.has("coin") or not AudioManagerScript.SFX_PATHS.has("dismantle"):
		return "Expected coin and dismantle SFX registered in AudioManager"

	# 2. Boot Main scene and verify Vitals GoldLabel + World Clock MerchantStatusLabel
	var main: Node = MainScene.instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	var session: Object = main.call("get_session")
	session.start_new_game(4105)
	main.call("_sync_all_views")
	await tree.process_frame
	var gold_lbl: Label = main.get_node("%GoldLabel") as Label
	var mstat_lbl: Label = main.get_node("%MerchantStatusLabel") as Label
	var merchant_modal: Control = main.get_node("%MerchantModal") as Control
	var inv_modal: Control = main.get_node("%InventoryModal") as Control

	if gold_lbl == null or gold_lbl.text != "Gold: 0 g":
		main.queue_free()
		await tree.process_frame
		return "Expected GoldLabel 'Gold: 0 g', got '%s'" % (gold_lbl.text if gold_lbl != null else "null")
	if mstat_lbl == null or mstat_lbl.text != "Merchant in camp":
		main.queue_free()
		await tree.process_frame
		return "Expected MerchantStatusLabel 'Merchant in camp', got '%s'" % (mstat_lbl.text if mstat_lbl != null else "null")
	if merchant_modal == null or merchant_modal.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		main.queue_free()
		await tree.process_frame
		return "MerchantModal must exist with MOUSE_FILTER_IGNORE on root"

	# 3. Walk adjacent to Traveling Merchant and bump to open MerchantModal
	var mpos: Vector2i = Vector2i(-1, -1)
	for ent: Dictionary in session.get_entities():
		if String(ent.get("id", "")) == "traveling_merchant":
			mpos = ent["pos"] as Vector2i
			break
	if mpos.x < 0:
		main.queue_free()
		await tree.process_frame
		return "Could not find traveling_merchant entity in Main scene"
	session.set_player_pos_for_test(mpos + Vector2i(0, -1))
	main.call("execute_move", Vector2i(0, 1))
	await tree.process_frame
	if not merchant_modal.visible:
		main.queue_free()
		await tree.process_frame
		return "Bumping Traveling Merchant should open MerchantModal"

	# 4. Sell an item through MerchantModal, verify GoldLabel updates, then Buyback
	var dagger: Dictionary = session.create_item("dagger", "iron", "normal", 1)
	session.add_item_to_inventory(dagger)
	merchant_modal.call("refresh_from_session", session)
	var items: Array[Dictionary] = session.get_inventory_items()
	var dag_idx: int = -1
	for i: int in range(items.size()):
		if String(items[i].get("uid", "")) == String(dagger["uid"]):
			dag_idx = i
			break
	merchant_modal.call("select_player_index", dag_idx)
	var sres: Dictionary = merchant_modal.call("sell_selected", 1)
	await tree.process_frame
	if not bool(sres.get("ok", false)) or int(session.get_gold()) <= 0:
		main.queue_free()
		await tree.process_frame
		return "Selling via MerchantModal failed: %s" % str(sres)
	if gold_lbl.text != "Gold: %d g" % int(session.get_gold()):
		main.queue_free()
		await tree.process_frame
		return "GoldLabel did not update after sell: '%s'" % gold_lbl.text

	merchant_modal.call("set_left_tab", "buyback")
	merchant_modal.call("select_merchant_index", 0)
	var bres: Dictionary = merchant_modal.call("buy_selected")
	await tree.process_frame
	if not bool(bres.get("ok", false)) or int(session.get_gold()) != 0:
		main.queue_free()
		await tree.process_frame
		return "Buyback via MerchantModal failed: %s" % str(bres)

	# 5. Dismantle via InventoryModal
	main.call("toggle_inventory")
	await tree.process_frame
	items = session.get_inventory_items()
	dag_idx = -1
	for i: int in range(items.size()):
		if String(items[i].get("uid", "")) == String(dagger["uid"]):
			dag_idx = i
			break
	inv_modal.call("select_item_index", dag_idx)
	var dres: Dictionary = inv_modal.call("dismantle_selected")
	await tree.process_frame
	if not bool(dres.get("ok", false)) or int(session.get_item_count("ingot", "iron")) != 1:
		main.queue_free()
		await tree.process_frame
		return "Dismantle via InventoryModal failed: %s" % str(dres)

	# 6. Dusk auto-closes MerchantModal and updates MerchantStatusLabel
	if not merchant_modal.visible:
		main.call("open_merchant_modal")
	for _t: int in range(160):
		session.wait_turn()
	main.call("_sync_all_views")
	await tree.process_frame
	if merchant_modal.visible:
		main.queue_free()
		await tree.process_frame
		return "MerchantModal should auto-close when Traveling Merchant departs at Dusk"
	if mstat_lbl.text != "Merchant: Day 3":
		main.queue_free()
		await tree.process_frame
		return "Expected MerchantStatusLabel 'Merchant: Day 3' after dusk, got '%s'" % mstat_lbl.text

	main.queue_free()
	await tree.process_frame
	return "OK"

