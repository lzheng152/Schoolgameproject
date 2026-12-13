extends RefCounted

## Headless Traveling Merchant schedule, deterministic Merchant Stock generation,
## Buyback storage, and Buy/Sell pricing for Echoes of the Wild.

const VISIT_INTERVAL_DAYS: int = 2
const SELL_PRICE_RATIO: float = 0.5
const MERCHANT_ENTITY_ID: String = "traveling_merchant"
const MERCHANT_DISPLAY_NAME: String = "Traveling Merchant"
const MERCHANT_SPRITE_PATH: String = "res://assets/sprites/traveling_merchant.png"

const CROP_IDS: Array[String] = ["wheat", "carrot", "berry_bush"]
const INGREDIENT_IDS: Array[String] = ["wheat", "meat", "fish", "mushroom", "carrot", "berries", "milk", "egg"]
const GEAR_TYPE_IDS: Array[String] = [
	"sword", "dagger", "spear", "bow", "staff", "mace", "greataxe",
	"armor", "helm", "ring", "amulet", "pickaxe", "axe",
]
const SPELLBOOK_IDS: Array[String] = [
	"spellbook_arcane_bolt",
	"spellbook_ember_burst",
	"spellbook_mend",
	"spellbook_phase_step",
]

var _present: bool = false
var _last_stocked_day: int = 0
var _next_entry_uid: int = 1
var _stock: Array[Dictionary] = []
var _buyback: Array[Dictionary] = []


func clear() -> void:
	_present = false
	_last_stocked_day = 0
	_next_entry_uid = 1
	_stock.clear()
	_buyback.clear()


func is_present() -> bool:
	return _present


func is_visit_day(day: int) -> bool:
	return day >= 1 and ((day - 1) % VISIT_INTERVAL_DAYS == 0)


func get_next_visit_day(day: int, is_night: bool) -> int:
	if is_visit_day(day) and not is_night:
		return day
	var candidate: int = day + 1
	while not is_visit_day(candidate):
		candidate += 1
	return candidate


func get_buy_price(item: Dictionary) -> int:
	return maxi(1, int(item.get("value", 1)))


func get_sell_price(item: Dictionary) -> int:
	return maxi(1, int(floor(float(int(item.get("value", 1))) * SELL_PRICE_RATIO)))


func get_status(day: int, is_night: bool) -> Dictionary:
	return {
		"present": _present,
		"last_stocked_day": _last_stocked_day,
		"next_visit_day": get_next_visit_day(day, is_night),
		"stock_count": _stock.size(),
		"buyback_count": _buyback.size(),
	}


func get_stock() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _stock:
		out.append(entry.duplicate(true))
	return out


func get_buyback() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _buyback:
		out.append(entry.duplicate(true))
	return out


func sync_visit(
	day: int,
	is_night: bool,
	world_seed: int,
	registry: Object,
	item_factory: Object,
	farming: Object
) -> Dictionary:
	var should_be_present: bool = is_visit_day(day) and not is_night
	var arrived: bool = false
	var departed: bool = false

	if should_be_present:
		if not _present:
			_present = true
			arrived = true
		if _last_stocked_day != day:
			_generate_stock(world_seed, day, registry, item_factory, farming)
			_buyback.clear()
			_last_stocked_day = day
	else:
		if _present:
			_present = false
			departed = true
			_buyback.clear()

	return {
		"arrived": arrived,
		"departed": departed,
		"present": _present,
		"visit_day": day,
	}


func _allocate_entry_id(prefix: String) -> String:
	var eid: String = "%s_%d" % [prefix, _next_entry_uid]
	_next_entry_uid += 1
	return eid


func _pick_material_for_day(rng: RandomNumberGenerator, day: int) -> String:
	var pool: Array[String]
	if day <= 2:
		pool = ["copper", "bronze"]
	elif day <= 4:
		pool = ["bronze", "iron"]
	elif day <= 6:
		pool = ["iron", "steel", "silver"]
	else:
		pool = ["steel", "silver", "mithril"]
	return pool[rng.randi_range(0, pool.size() - 1)]


func _pick_quality_for_day(rng: RandomNumberGenerator, day: int) -> String:
	var roll: int = rng.randi_range(1, 100)
	if day >= 5 and roll <= 20:
		return "superior"
	if roll <= 55:
		return "fine"
	return "normal"


func _shuffle_strings(rng: RandomNumberGenerator, source: Array[String]) -> Array[String]:
	var arr: Array[String] = source.duplicate()
	for i: int in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
	return arr


func _pick_seed_quality_for_day(rng: RandomNumberGenerator, day: int) -> String:
	var superior_chance: int = 45 if day >= 5 else 30
	return "superior" if rng.randi_range(1, 100) <= superior_chance else "fine"


func _generate_stock(
	world_seed: int,
	day: int,
	registry: Object,
	item_factory: Object,
	farming: Object
) -> void:
	_stock.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = abs(world_seed * 1009 + day * 97 + 42)

	# 1. Two Fine/Superior Seed entries
	var shuffled_crops: Array[String] = _shuffle_strings(rng, CROP_IDS)
	for s_idx: int in range(2):
		var crop_id: String = shuffled_crops[s_idx]
		var seed_qual: String = _pick_seed_quality_for_day(rng, day)
		var seed_item: Dictionary = farming.create_seed(registry, item_factory, crop_id, 1, seed_qual)
		_append_stock_entry(seed_item, rng.randi_range(2, 3))

	# 2. Two Cooking Ingredient entries
	var shuffled_ings: Array[String] = _shuffle_strings(rng, INGREDIENT_IDS)
	for i_idx: int in range(2):
		var ing_id: String = shuffled_ings[i_idx]
		var ing_qual: String = "fine" if rng.randi_range(1, 100) <= 35 else "normal"
		var ing_item: Dictionary = item_factory.create_ingredient(registry, ing_id, 1, ing_qual)
		_append_stock_entry(ing_item, rng.randi_range(2, 4))

	# 3. One Ranged Ammo / Throwing Knife entry
	var ammo_mat: String = _pick_material_for_day(rng, day)
	if rng.randi_range(0, 1) == 0:
		var arrow_item: Dictionary = item_factory.create_item(registry, "arrows", ammo_mat, "normal", 1)
		_append_stock_entry(arrow_item, 6)
	else:
		var knife_item: Dictionary = item_factory.create_item(registry, "throwing_knife", ammo_mat, "normal", 1)
		_append_stock_entry(knife_item, 3)

	# 4. One Raw Material Ingot entry
	var mat_id: String = _pick_material_for_day(rng, day)
	var ingot_item: Dictionary = item_factory.create_item(registry, "ingot", mat_id, "normal", 1)
	_append_stock_entry(ingot_item, 2)

	# 5. Two Equipment / Tool entries
	var shuffled_gear: Array[String] = _shuffle_strings(rng, GEAR_TYPE_IDS)
	for g_idx: int in range(2):
		var gtype: String = shuffled_gear[g_idx]
		var gmat: String = _pick_material_for_day(rng, day)
		var gqual: String = _pick_quality_for_day(rng, day)
		var gear_item: Dictionary = item_factory.create_item(registry, gtype, gmat, gqual, 1)
		_append_stock_entry(gear_item, 1)

	# 6. One Spellbook entry
	var book_id: String = SPELLBOOK_IDS[rng.randi_range(0, SPELLBOOK_IDS.size() - 1)]
	var book_item: Dictionary = item_factory.create_item(registry, book_id, "", "normal", 1)
	_append_stock_entry(book_item, 1)


func _append_stock_entry(item: Dictionary, quantity: int) -> void:
	if item.is_empty():
		return
	var clean_item: Dictionary = item.duplicate(true)
	clean_item["count"] = 1
	_stock.append({
		"entry_id": _allocate_entry_id("stock"),
		"item": clean_item,
		"price": get_buy_price(clean_item),
		"quantity": maxi(1, quantity),
	})


func find_stock_entry(entry_id: String) -> Dictionary:
	for entry: Dictionary in _stock:
		if String(entry.get("entry_id", "")) == entry_id:
			return entry.duplicate(true)
	return {}


func take_stock_entry(entry_id: String, item_factory: Object) -> Dictionary:
	for idx: int in range(_stock.size()):
		var entry: Dictionary = _stock[idx]
		if String(entry.get("entry_id", "")) != entry_id:
			continue
		var price: int = maxi(1, int(entry.get("price", 1)))
		var qty: int = int(entry.get("quantity", 1))
		var purchased: Dictionary = (entry["item"] as Dictionary).duplicate(true)
		purchased["count"] = 1
		if not bool(purchased.get("stackable", false)):
			purchased["uid"] = item_factory.allocate_uid()
		if qty <= 1:
			_stock.remove_at(idx)
		else:
			entry["quantity"] = qty - 1
		return {
			"ok": true,
			"item": purchased,
			"price": price,
			"remaining": maxi(0, qty - 1),
		}
	return {"ok": false, "reason": "not_found"}


func add_buyback(sold_item: Dictionary, unit_sell_price: int) -> Dictionary:
	var copy: Dictionary = sold_item.duplicate(true)
	var cnt: int = maxi(1, int(copy.get("count", 1)))
	var total_price: int = maxi(1, unit_sell_price * cnt)
	var entry: Dictionary = {
		"entry_id": _allocate_entry_id("buyback"),
		"item": copy,
		"unit_price": maxi(1, unit_sell_price),
		"price": total_price,
		"quantity": cnt,
	}
	_buyback.append(entry)
	return entry.duplicate(true)


func find_buyback_entry(entry_id: String) -> Dictionary:
	for entry: Dictionary in _buyback:
		if String(entry.get("entry_id", "")) == entry_id:
			return entry.duplicate(true)
	return {}


func take_buyback_entry(entry_id: String) -> Dictionary:
	for idx: int in range(_buyback.size()):
		var entry: Dictionary = _buyback[idx]
		if String(entry.get("entry_id", "")) != entry_id:
			continue
		_buyback.remove_at(idx)
		return {
			"ok": true,
			"item": (entry["item"] as Dictionary).duplicate(true),
			"price": maxi(1, int(entry.get("price", 1))),
		}
	return {"ok": false, "reason": "not_found"}


func to_dict() -> Dictionary:
	var stock_out: Array[Dictionary] = []
	for e: Dictionary in _stock:
		stock_out.append(e.duplicate(true))
	var buyback_out: Array[Dictionary] = []
	for b: Dictionary in _buyback:
		buyback_out.append(b.duplicate(true))
	return {
		"present": _present,
		"last_stocked_day": _last_stocked_day,
		"next_entry_uid": _next_entry_uid,
		"stock": stock_out,
		"buyback": buyback_out,
	}


func from_dict(data: Dictionary, inventory_manager: Object) -> void:
	clear()
	if data.is_empty():
		return
	_present = bool(data.get("present", false))
	_last_stocked_day = maxi(0, int(data.get("last_stocked_day", 0)))
	_next_entry_uid = maxi(1, int(data.get("next_entry_uid", 1)))

	var raw_stock: Variant = data.get("stock", [])
	if raw_stock is Array:
		for raw_e: Variant in (raw_stock as Array):
			if raw_e is Dictionary:
				var e: Dictionary = (raw_e as Dictionary).duplicate(true)
				if e.has("item") and e["item"] is Dictionary:
					e["item"] = inventory_manager.normalize_item(e["item"] as Dictionary)
				e["price"] = maxi(1, int(e.get("price", 1)))
				e["quantity"] = maxi(1, int(e.get("quantity", 1)))
				_stock.append(e)

	var raw_bb: Variant = data.get("buyback", [])
	if raw_bb is Array:
		for raw_b: Variant in (raw_bb as Array):
			if raw_b is Dictionary:
				var b: Dictionary = (raw_b as Dictionary).duplicate(true)
				if b.has("item") and b["item"] is Dictionary:
					b["item"] = inventory_manager.normalize_item(b["item"] as Dictionary)
				b["unit_price"] = maxi(1, int(b.get("unit_price", 1)))
				b["price"] = maxi(1, int(b.get("price", 1)))
				b["quantity"] = maxi(1, int(b.get("quantity", 1)))
				_buyback.append(b)
