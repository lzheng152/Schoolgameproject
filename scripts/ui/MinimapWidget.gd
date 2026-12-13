extends Control

## Live production pixel-crisp Minimap HUD Widget for Echoes of the Wild (Variant E).
## Reads active Overworld or Underground Cavern tiles, structures, stairs/camp,
## entities, and player marker directly from GameSession.

const MinimalistTheme := preload("res://scripts/ui/MinimalistTheme.gd")

const MARKER_STAIRS_UP_COLOR: Color = Color(0.76, 0.46, 0.92, 1.0)
const MARKER_STAIRS_DOWN_COLOR: Color = Color(0.28, 0.88, 0.96, 1.0)
const MARKER_CHEST_COLOR: Color = Color(0.98, 0.84, 0.32, 1.0)
const MARKER_CAMP_COLOR: Color = Color(0.95, 0.78, 0.42, 1.0)
const MARKER_ENTRANCE_COLOR: Color = Color(0.76, 0.42, 0.90, 1.0)
const MARKER_BOSS_COLOR: Color = Color(1.0, 0.24, 0.44, 1.0)
const MARKER_BOSS_CHEST_COLOR: Color = Color(1.0, 0.84, 0.24, 1.0)
const MARKER_RETURN_PORTAL_COLOR: Color = Color(0.36, 0.92, 1.0, 1.0)

var _session: Object = null
var _border_color: Color = MinimalistTheme.COLOR_BORDER
var _bg_color: Color = MinimalistTheme.COLOR_BAR_BG
var _refresh_count: int = 0
var _last_snapshot: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func bind_session(session: Object, map_px_size: Vector2 = Vector2(128, 128)) -> void:
	_session = session
	custom_minimum_size = map_px_size
	size = map_px_size
	refresh()


func refresh() -> void:
	_refresh_count += 1
	_update_snapshot()
	queue_redraw()


func get_snapshot() -> Dictionary:
	return _last_snapshot.duplicate(true)


func get_header_text() -> String:
	if _session == null or not bool(_session.is_in_dungeon()):
		return "Overworld"
	var d_name: String = String(_session.get_active_dungeon_name())
	if d_name.is_empty():
		d_name = "Dungeon"
	var depth: int = maxi(1, int(_session.get_active_dungeon_depth()))
	return "%s — Depth %d" % [d_name, depth]


func _collect_landmark_markers(map_size: Vector2i, in_dungeon: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _session == null:
		return out
	if in_dungeon:
		var stairs_up: Vector2i = _session.get_dungeon_stairs_up_pos()
		if _in_map_bounds(stairs_up, map_size) and int(_session.get_tile_visibility(stairs_up)) > 0:
			out.append({"kind": "stairs_up", "pos": stairs_up, "color": MARKER_STAIRS_UP_COLOR})
		var stairs_down: Vector2i = _session.get_dungeon_stairs_down_pos()
		if _in_map_bounds(stairs_down, map_size) and int(_session.get_tile_visibility(stairs_down)) > 0:
			out.append({"kind": "stairs_down", "pos": stairs_down, "color": MARKER_STAIRS_DOWN_COLOR})
		var dchest_pos: Vector2i = _session.get_dungeon_chest_pos()
		if _in_map_bounds(dchest_pos, map_size) and int(_session.get_tile_visibility(dchest_pos)) > 0:
			var ctile: Dictionary = _session.get_tile(dchest_pos)
			if String(ctile.get("tile_id", "")) == "treasure_chest" and not bool(ctile.get("chest_looted", false)):
				out.append({"kind": "chest", "pos": dchest_pos, "color": MARKER_CHEST_COLOR})
		if _session.has_method("get_dungeon_boss_reward_chest_pos"):
			var bchest_pos: Vector2i = _session.get_dungeon_boss_reward_chest_pos()
			if _in_map_bounds(bchest_pos, map_size) and int(_session.get_tile_visibility(bchest_pos)) > 0:
				var bctile: Dictionary = _session.get_tile(bchest_pos)
				if String(bctile.get("tile_id", "")) == "boss_reward_chest" and not bool(bctile.get("chest_looted", false)):
					out.append({"kind": "boss_reward_chest", "pos": bchest_pos, "color": MARKER_BOSS_CHEST_COLOR})
		if _session.has_method("get_dungeon_return_portal_pos"):
			var rportal_pos: Vector2i = _session.get_dungeon_return_portal_pos()
			if _in_map_bounds(rportal_pos, map_size) and int(_session.get_tile_visibility(rportal_pos)) > 0:
				var rptile: Dictionary = _session.get_tile(rportal_pos)
				if String(rptile.get("tile_id", "")) == "return_portal":
					out.append({"kind": "return_portal", "pos": rportal_pos, "color": MARKER_RETURN_PORTAL_COLOR})
		if _session.has_method("get_active_boss"):
			var boss: Dictionary = _session.get_active_boss() as Dictionary
			if not boss.is_empty():
				var bpos: Vector2i = boss.get("pos", Vector2i(-1, -1)) as Vector2i
				if _in_map_bounds(bpos, map_size) and int(_session.get_tile_visibility(bpos)) > 0:
					out.append({"kind": "boss", "pos": bpos, "color": MARKER_BOSS_COLOR})
	else:
		var camp_pos: Vector2i = _session.get_camp_mat_pos()
		if _in_map_bounds(camp_pos, map_size) and int(_session.get_tile_visibility(camp_pos)) > 0:
			out.append({"kind": "camp_mat", "pos": camp_pos, "color": MARKER_CAMP_COLOR})
		var dent_pos: Vector2i = _session.get_dungeon_entrance_pos()
		if _in_map_bounds(dent_pos, map_size) and int(_session.get_tile_visibility(dent_pos)) > 0:
			out.append({"kind": "dungeon_entrance", "pos": dent_pos, "color": MARKER_ENTRANCE_COLOR})
	return out


func _update_snapshot() -> void:
	if _session == null:
		_last_snapshot = {
			"map_id": "",
			"is_dungeon": false,
			"header_text": "Overworld",
			"map_size": Vector2i.ZERO,
			"player_pos": Vector2i(-1, -1),
			"enemy_count": 0,
			"entity_count": 0,
			"structure_count": 0,
			"markers": [],
			"refresh_count": _refresh_count,
		}
		return

	var entities: Array = _session.get_entities()
	var enemy_count: int = 0
	for ent_var: Variant in entities:
		if ent_var is Dictionary:
			var ent: Dictionary = ent_var as Dictionary
			if bool(ent.get("hostile", false)) or String(ent.get("kind", "")) == "enemy":
				enemy_count += 1

	var in_dungeon: bool = bool(_session.is_in_dungeon())
	var map_size: Vector2i = _session.get_map_size() as Vector2i
	var structures: Array = [] if in_dungeon else _session.get_structures()
	_last_snapshot = {
		"map_id": String(_session.get_active_map_id()),
		"is_dungeon": in_dungeon,
		"header_text": get_header_text(),
		"map_size": map_size,
		"player_pos": _session.get_player_pos() as Vector2i,
		"enemy_count": enemy_count,
		"entity_count": entities.size(),
		"structure_count": structures.size(),
		"markers": _collect_landmark_markers(map_size, in_dungeon),
		"refresh_count": _refresh_count,
	}


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(rect, _bg_color)
	if _session == null:
		draw_rect(rect, _border_color, false, 1.0)
		return

	var map_size: Vector2i = _session.get_map_size()
	if map_size.x <= 0 or map_size.y <= 0:
		draw_rect(rect, _border_color, false, 1.0)
		return

	var pad: float = 2.0
	var inner_w: float = maxf(1.0, size.x - pad * 2.0)
	var inner_h: float = maxf(1.0, size.y - pad * 2.0)
	var cell_w: float = inner_w / float(map_size.x)
	var cell_h: float = inner_h / float(map_size.y)
	var in_dungeon: bool = bool(_session.is_in_dungeon())

	# 1. Terrain tiles (three-state Fog of War: Unexplored / Shrouded / Visible)
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var tpos: Vector2i = Vector2i(x, y)
			var vis: int = int(_session.get_tile_visibility(tpos))
			var col: Color = Color(0.05, 0.06, 0.09, 1.0)
			if vis > 0:
				var tile: Dictionary = _session.get_tile(tpos)
				var tid: String = String(tile.get("tile_id", "grass"))
				var elev: int = int(tile.get("elevation", 0))
				col = _tile_color(tid, elev, in_dungeon)
				if vis == 1:
					col = col.darkened(0.45)
			draw_rect(
				Rect2(
					Vector2(pad + float(x) * cell_w, pad + float(y) * cell_h),
					Vector2(ceilf(cell_w), ceilf(cell_h))
				),
				col
			)

	# 2. Crops & 3. Structures (overworld only)
	if not in_dungeon:
		var crops: Array = _session.get_crops()
		for crop_var: Variant in crops:
			if not (crop_var is Dictionary):
				continue
			var crop: Dictionary = crop_var as Dictionary
			var cpos: Vector2i = crop.get("pos", Vector2i(-1, -1))
			if not _in_map_bounds(cpos, map_size):
				continue
			var cvis: int = int(_session.get_tile_visibility(cpos))
			if cvis == 0:
				continue
			var ccol: Color = Color(0.62, 0.88, 0.36, 1.0)
			if cvis == 1:
				ccol = ccol.darkened(0.45)
			draw_rect(
				Rect2(
					Vector2(pad + float(cpos.x) * cell_w, pad + float(cpos.y) * cell_h),
					Vector2(maxf(2.0, cell_w), maxf(2.0, cell_h))
				),
				ccol
			)

		var structures: Array = _session.get_structures()
		for st_var: Variant in structures:
			if not (st_var is Dictionary):
				continue
			var st: Dictionary = st_var as Dictionary
			var spos: Vector2i = st.get("pos", Vector2i(-1, -1))
			if not _in_map_bounds(spos, map_size):
				continue
			var svis: int = int(_session.get_tile_visibility(spos))
			if svis == 0:
				continue
			var sid: String = String(st.get("structure_id", ""))
			var scol: Color = Color(0.84, 0.66, 0.38, 1.0)
			if sid == "storage_chest":
				scol = Color(0.95, 0.80, 0.35, 1.0)
			elif sid == "bed":
				scol = Color(0.68, 0.84, 0.96, 1.0)
			if svis == 1:
				scol = scol.darkened(0.45)
			draw_rect(
				Rect2(
					Vector2(pad + float(spos.x) * cell_w, pad + float(spos.y) * cell_h),
					Vector2(maxf(2.5, cell_w), maxf(2.5, cell_h))
				),
				scol
			)

	# 4. Key landmarks (only shown once explored)
	var landmarks: Array[Dictionary] = _collect_landmark_markers(map_size, in_dungeon)
	for lm: Dictionary in landmarks:
		var lm_pos: Vector2i = lm["pos"] as Vector2i
		var lm_col: Color = lm["color"] as Color
		var lm_kind: String = String(lm.get("kind", ""))
		if lm_kind == "boss":
			var bx: float = pad + (float(lm_pos.x) + 0.5) * cell_w
			var by: float = pad + (float(lm_pos.y) + 0.5) * cell_h
			draw_circle(Vector2(bx, by), maxf(4.2, cell_w * 0.85), Color(1.0, 0.84, 0.34, 1.0))
			draw_circle(Vector2(bx, by), maxf(2.6, cell_w * 0.55), lm_col)
		elif lm_kind == "boss_reward_chest":
			var cx: float = pad + (float(lm_pos.x) + 0.5) * cell_w
			var cy: float = pad + (float(lm_pos.y) + 0.5) * cell_h
			draw_circle(Vector2(cx, cy), maxf(3.8, cell_w * 0.78), Color(1.0, 0.96, 0.65, 1.0))
			draw_circle(Vector2(cx, cy), maxf(2.4, cell_w * 0.50), lm_col)
		elif lm_kind == "return_portal":
			var px2: float = pad + (float(lm_pos.x) + 0.5) * cell_w
			var py2: float = pad + (float(lm_pos.y) + 0.5) * cell_h
			draw_circle(Vector2(px2, py2), maxf(3.8, cell_w * 0.78), Color(0.68, 0.46, 0.98, 1.0))
			draw_circle(Vector2(px2, py2), maxf(2.4, cell_w * 0.50), lm_col)
		else:
			_draw_marker(lm_pos, pad, cell_w, cell_h, lm_col)

	# 5. Entities (only shown on Visible tiles under Fog of War)
	for ent_var: Variant in _session.get_entities():
		if not (ent_var is Dictionary):
			continue
		var ent: Dictionary = ent_var as Dictionary
		var epos: Vector2i = ent.get("pos", Vector2i(-1, -1))
		if not _in_map_bounds(epos, map_size) or int(_session.get_tile_visibility(epos)) < 2:
			continue
		var is_hostile: bool = bool(ent.get("hostile", false)) or String(ent.get("kind", "")) == "enemy"
		var ecol: Color = MinimalistTheme.COLOR_DANGER if is_hostile else MinimalistTheme.COLOR_ACCENT
		draw_rect(
			Rect2(
				Vector2(pad + float(epos.x) * cell_w, pad + float(epos.y) * cell_h),
				Vector2(maxf(3.0, cell_w), maxf(3.0, cell_h))
			),
			ecol
		)

	# 6. Player marker (crisp white halo + bright cyan core)
	var ppos: Vector2i = _session.get_player_pos()
	if _in_map_bounds(ppos, map_size):
		var px: float = pad + (float(ppos.x) + 0.5) * cell_w
		var py: float = pad + (float(ppos.y) + 0.5) * cell_h
		draw_circle(Vector2(px, py), maxf(3.2, cell_w * 0.65), Color(1.0, 1.0, 1.0, 1.0))
		draw_circle(Vector2(px, py), maxf(1.8, cell_w * 0.38), Color(0.24, 0.76, 1.0, 1.0))

	# 7. Variant E 1px warm-gold hairline border
	draw_rect(rect, _border_color, false, 1.0)


func _in_map_bounds(pos: Vector2i, map_size: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < map_size.x and pos.y < map_size.y


func _draw_marker(pos: Vector2i, pad: float, cell_w: float, cell_h: float, col: Color) -> void:
	draw_rect(
		Rect2(
			Vector2(pad + float(pos.x) * cell_w, pad + float(pos.y) * cell_h),
			Vector2(maxf(3.0, cell_w), maxf(3.0, cell_h))
		),
		col
	)


func _tile_color(tile_id: String, elev: int, in_dungeon: bool) -> Color:
	var c: Color = Color(0.24, 0.24, 0.28, 1.0) if in_dungeon else Color(0.28, 0.50, 0.25, 1.0)
	if tile_id.contains("water"):
		c = Color(0.18, 0.42, 0.68, 1.0)
	elif tile_id.contains("tree") or tile_id.contains("forest"):
		c = Color(0.16, 0.34, 0.16, 1.0)
	elif tile_id.contains("ore") or tile_id.contains("vein"):
		c = Color(0.76, 0.58, 0.34, 1.0)
	elif tile_id == "return_portal":
		c = Color(0.32, 0.84, 0.96, 1.0)
	elif tile_id.contains("boss_reward_chest"):
		c = Color(0.96, 0.78, 0.24, 1.0)
	elif tile_id.contains("dungeon") or tile_id.contains("stair"):
		c = Color(0.68, 0.36, 0.80, 1.0)
	elif tile_id.contains("wall") or tile_id.contains("cliff"):
		c = Color(0.14, 0.14, 0.16, 1.0) if in_dungeon else Color(0.36, 0.35, 0.34, 1.0)
	elif tile_id.contains("rock") or tile_id.contains("stone"):
		c = Color(0.46, 0.45, 0.44, 1.0)
	elif tile_id.contains("dirt") or tile_id.contains("soil") or tile_id.contains("sand") or tile_id.contains("farmland"):
		c = Color(0.54, 0.42, 0.28, 1.0)
	elif tile_id.contains("floor"):
		c = Color(0.32, 0.31, 0.36, 1.0)

	if elev >= 2:
		c = c.lightened(0.14)
	elif elev == 1:
		c = c.lightened(0.06)
	return c
