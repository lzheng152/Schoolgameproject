class_name BuildingSystem
extends RefCounted

## Manages placed homestead structures (floor and object layers), door passability,
## station proximity checks, bed detection, per-chest storage inventories, and serialization.

const InventoryManagerScript := preload("res://scripts/sim/InventoryManager.gd")

const PROTECTED_TILES: Array[String] = ["camp_mat", "dungeon_entrance"]
const DEFAULT_BUILD_RANGE: int = 3
const DEFAULT_STATION_RADIUS: int = 2

var _floors: Dictionary = {}  # Vector2i -> Dictionary
var _objects: Dictionary = {}  # Vector2i -> Dictionary
var _chests: Dictionary = {}  # Vector2i -> InventoryManagerScript


func clear() -> void:
	_floors.clear()
	_objects.clear()
	_chests.clear()


func has_floor_at(pos: Vector2i) -> bool:
	return _floors.has(pos)


func get_floor_at(pos: Vector2i) -> Dictionary:
	if not _floors.has(pos):
		return {}
	return (_floors[pos] as Dictionary).duplicate(true)


func has_object_at(pos: Vector2i) -> bool:
	return _objects.has(pos)


func get_object_at(pos: Vector2i) -> Dictionary:
	if not _objects.has(pos):
		return {}
	return (_objects[pos] as Dictionary).duplicate(true)


func has_structure_at(pos: Vector2i) -> bool:
	return _objects.has(pos) or _floors.has(pos)


func get_structure_at(pos: Vector2i) -> Dictionary:
	if _objects.has(pos):
		return (_objects[pos] as Dictionary).duplicate(true)
	if _floors.has(pos):
		return (_floors[pos] as Dictionary).duplicate(true)
	return {}


func get_structures() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pos: Vector2i in _floors.keys():
		out.append((_floors[pos] as Dictionary).duplicate(true))
	for pos: Vector2i in _objects.keys():
		out.append((_objects[pos] as Dictionary).duplicate(true))
	return out


func get_floors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pos: Vector2i in _floors.keys():
		out.append((_floors[pos] as Dictionary).duplicate(true))
	return out


func get_objects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pos: Vector2i in _objects.keys():
		out.append((_objects[pos] as Dictionary).duplicate(true))
	return out


func is_tile_blocked(pos: Vector2i) -> bool:
	if not _objects.has(pos):
		return false
	var obj: Dictionary = _objects[pos] as Dictionary
	if bool(obj.get("walkable", false)):
		return false
	if String(obj.get("interactive", "")) == "toggle_door" and bool(obj.get("is_open", false)):
		return false
	return true


func check_materials(def: Dictionary, inventory: InventoryManagerScript) -> Dictionary:
	var missing: Array[Dictionary] = []
	var costs: Variant = def.get("costs", [])
	if costs is Array:
		for c: Variant in (costs as Array):
			if not (c is Dictionary):
				continue
			var cd: Dictionary = c as Dictionary
			var btype: String = String(cd.get("base_type_id", ""))
			var mat_id: String = String(cd.get("material_id", ""))
			var need: int = int(cd.get("count", 1))
			var have: int = inventory.get_item_count(btype, mat_id)
			if have < need:
				missing.append({
					"base_type_id": btype,
					"material_id": mat_id,
					"label": String(cd.get("label", btype)),
					"have": have,
					"need": need,
				})
	return {
		"ok": missing.is_empty(),
		"missing": missing,
	}


func can_place(
	registry: Object,
	inventory: InventoryManagerScript,
	structure_id: String,
	pos: Vector2i,
	in_bounds: bool,
	tile_walkable: bool,
	tile_id: String,
	player_pos: Vector2i,
	has_blocking_entity: bool,
	max_range: int = DEFAULT_BUILD_RANGE
) -> Dictionary:
	var def: Dictionary = registry.get_structure_def(structure_id)
	if def.is_empty():
		return {"ok": false, "reason": "unknown_structure"}
	if not in_bounds:
		return {"ok": false, "reason": "out_of_bounds"}

	var dist: int = maxi(absi(player_pos.x - pos.x), absi(player_pos.y - pos.y))
	if dist > max_range:
		return {"ok": false, "reason": "out_of_range", "max_range": max_range}

	if not tile_walkable:
		return {"ok": false, "reason": "terrain_blocked", "tile_id": tile_id}
	if tile_id in PROTECTED_TILES:
		return {"ok": false, "reason": "protected_tile", "tile_id": tile_id}
	if has_blocking_entity:
		return {"ok": false, "reason": "entity_blocked"}

	var layer: String = String(def.get("layer", "object"))
	if layer == "floor":
		if _floors.has(pos):
			return {"ok": false, "reason": "already_occupied"}
	else:
		if _objects.has(pos):
			return {"ok": false, "reason": "already_occupied"}
		if not bool(def.get("walkable", false)) and pos == player_pos:
			return {"ok": false, "reason": "player_blocking"}

	var mat_check: Dictionary = check_materials(def, inventory)
	if not bool(mat_check["ok"]):
		return {
			"ok": false,
			"reason": "insufficient_materials",
			"missing": mat_check["missing"],
		}

	return {
		"ok": true,
		"structure_id": structure_id,
		"pos": pos,
		"def": def,
	}


func place_structure(registry: Object, structure_id: String, pos: Vector2i) -> Dictionary:
	var def: Dictionary = registry.get_structure_def(structure_id)
	if def.is_empty():
		return {}

	var layer: String = String(def.get("layer", "object"))
	var record: Dictionary = {
		"id": structure_id,
		"display_name": String(def.get("display_name", structure_id)),
		"category": String(def.get("category", "structural")),
		"layer": layer,
		"pos": pos,
		"walkable": bool(def.get("walkable", false)),
		"interactive": String(def.get("interactive", "none")),
		"station_id": String(def.get("station_id", "")),
		"texture": String(def.get("texture", "")),
		"texture_open": String(def.get("texture_open", "")),
		"is_open": false,
	}

	if layer == "floor":
		_floors[pos] = record
	else:
		_objects[pos] = record
		if String(record["interactive"]) == "open_chest":
			_chests[pos] = InventoryManagerScript.new()

	return record.duplicate(true)


func toggle_door(pos: Vector2i) -> Dictionary:
	if not _objects.has(pos):
		return {"ok": false, "reason": "not_a_door"}
	var obj: Dictionary = _objects[pos] as Dictionary
	if String(obj.get("interactive", "")) != "toggle_door":
		return {"ok": false, "reason": "not_a_door"}
	var next_open: bool = not bool(obj.get("is_open", false))
	obj["is_open"] = next_open
	return {
		"ok": true,
		"pos": pos,
		"is_open": next_open,
		"display_name": String(obj.get("display_name", "Door")),
	}


func has_nearby_station(player_pos: Vector2i, station_id: String, radius: int = DEFAULT_STATION_RADIUS) -> bool:
	if station_id.is_empty():
		return false
	for pos: Vector2i in _objects.keys():
		var obj: Dictionary = _objects[pos] as Dictionary
		if String(obj.get("station_id", "")) == station_id:
			var dist: int = maxi(absi(player_pos.x - pos.x), absi(player_pos.y - pos.y))
			if dist <= radius:
				return true
	return false


func get_nearby_stations(player_pos: Vector2i, radius: int = DEFAULT_STATION_RADIUS) -> Array[String]:
	var found: Dictionary = {}
	for pos: Vector2i in _objects.keys():
		var obj: Dictionary = _objects[pos] as Dictionary
		var sid: String = String(obj.get("station_id", ""))
		if sid.is_empty():
			continue
		var dist: int = maxi(absi(player_pos.x - pos.x), absi(player_pos.y - pos.y))
		if dist <= radius:
			found[sid] = true
	var out: Array[String] = []
	for sid: String in found.keys():
		out.append(sid)
	out.sort()
	return out


func is_near_bed(player_pos: Vector2i, radius: int = 1) -> bool:
	for pos: Vector2i in _objects.keys():
		var obj: Dictionary = _objects[pos] as Dictionary
		if String(obj.get("interactive", "")) == "sleep":
			var dist: int = maxi(absi(player_pos.x - pos.x), absi(player_pos.y - pos.y))
			if dist <= radius:
				return true
	return false


func find_adjacent_interactive(player_pos: Vector2i) -> Dictionary:
	# 1. Standing on a bed
	if _objects.has(player_pos):
		var here: Dictionary = _objects[player_pos] as Dictionary
		if String(here.get("interactive", "")) == "sleep":
			return here.duplicate(true)

	# 2. Adjacent chest, door, or bed (cardinal order)
	var dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d: Vector2i in dirs:
		var adj: Vector2i = player_pos + d
		if _objects.has(adj):
			var obj: Dictionary = _objects[adj] as Dictionary
			var inter: String = String(obj.get("interactive", "none"))
			if inter in ["open_chest", "toggle_door", "sleep"]:
				return obj.duplicate(true)
	return {}


func is_chest_at(pos: Vector2i) -> bool:
	return _chests.has(pos)


func get_chest_items(pos: Vector2i) -> Array[Dictionary]:
	if not _chests.has(pos):
		return []
	var chest_inv: InventoryManagerScript = _chests[pos] as InventoryManagerScript
	return chest_inv.get_items()


func deposit_to_chest(pos: Vector2i, player_inventory: InventoryManagerScript, uid: String, count: int = 1) -> Dictionary:
	if not _chests.has(pos):
		return {"ok": false, "reason": "no_chest"}
	var rem_res: Dictionary = player_inventory.remove_item(uid, count)
	if not bool(rem_res.get("ok", false)):
		return rem_res
	var item_copy: Dictionary = rem_res["removed"] as Dictionary
	var chest_inv: InventoryManagerScript = _chests[pos] as InventoryManagerScript
	var add_res: Dictionary = chest_inv.add_item(item_copy)
	return {
		"ok": true,
		"pos": pos,
		"item": item_copy,
		"stacked": bool(add_res.get("stacked", false)),
	}


func withdraw_from_chest(pos: Vector2i, player_inventory: InventoryManagerScript, uid: String, count: int = 1) -> Dictionary:
	if not _chests.has(pos):
		return {"ok": false, "reason": "no_chest"}
	var chest_inv: InventoryManagerScript = _chests[pos] as InventoryManagerScript
	var rem_res: Dictionary = chest_inv.remove_item(uid, count)
	if not bool(rem_res.get("ok", false)):
		return rem_res
	var item_copy: Dictionary = rem_res["removed"] as Dictionary
	var add_res: Dictionary = player_inventory.add_item(item_copy)
	return {
		"ok": true,
		"pos": pos,
		"item": item_copy,
		"stacked": bool(add_res.get("stacked", false)),
	}


func to_dict() -> Dictionary:
	var floors_arr: Array[Dictionary] = []
	for pos: Vector2i in _floors.keys():
		var f: Dictionary = (_floors[pos] as Dictionary).duplicate(true)
		f["pos"] = [pos.x, pos.y]
		floors_arr.append(f)

	var objects_arr: Array[Dictionary] = []
	for pos: Vector2i in _objects.keys():
		var o: Dictionary = (_objects[pos] as Dictionary).duplicate(true)
		o["pos"] = [pos.x, pos.y]
		if _chests.has(pos):
			o["chest_data"] = (_chests[pos] as InventoryManagerScript).to_dict()
		objects_arr.append(o)

	return {
		"floors": floors_arr,
		"objects": objects_arr,
	}


func from_dict(data: Dictionary) -> void:
	clear()
	var raw_floors: Variant = data.get("floors", [])
	if raw_floors is Array:
		for entry: Variant in (raw_floors as Array):
			if entry is Dictionary:
				var f: Dictionary = (entry as Dictionary).duplicate(true)
				var pos: Vector2i = _parse_pos(f.get("pos", [0, 0]))
				f["pos"] = pos
				_floors[pos] = f

	var raw_objects: Variant = data.get("objects", [])
	if raw_objects is Array:
		for entry: Variant in (raw_objects as Array):
			if entry is Dictionary:
				var o: Dictionary = (entry as Dictionary).duplicate(true)
				var pos: Vector2i = _parse_pos(o.get("pos", [0, 0]))
				o["pos"] = pos
				var chest_data: Variant = o.get("chest_data", null)
				o.erase("chest_data")
				_objects[pos] = o
				if String(o.get("interactive", "")) == "open_chest":
					var chest_inv: InventoryManagerScript = InventoryManagerScript.new()
					if chest_data is Dictionary:
						chest_inv.from_dict(chest_data as Dictionary)
					_chests[pos] = chest_inv


func _parse_pos(raw: Variant) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2i(int((raw as Array)[0]), int((raw as Array)[1]))
	return Vector2i.ZERO
