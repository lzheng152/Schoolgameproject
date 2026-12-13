extends Node2D

## Crisp 32x32 pixel-art renderer for the seeded overworld, entities, and player.

const TILE_SIZE: int = 32
const PLAYER_SPRITE_PATH: String = "res://assets/sprites/player.png"
const PLAYER_VIS_KEY: String = "__player__"
const MOVE_ANIM_DURATION: float = 0.14
const LUNGE_ANIM_DURATION: float = 0.16
const HOP_HEIGHT_PX: float = 5.0
const LUNGE_DIST_PX: float = 6.0

var _session: Object = null
var _textures: Dictionary = {}
var _hovered_tile: Vector2i = Vector2i(-1, -1)
var _active_popups: Array[Dictionary] = []
var _build_preview_active: bool = false
var _build_preview_structure_id: String = ""
var _build_preview_pos: Vector2i = Vector2i.ZERO
var _build_preview_valid: bool = false
var _targeting_active: bool = false
var _targeting_range_tiles: Array[Vector2i] = []
var _targeting_los_tiles: Array[Vector2i] = []
var _targeting_aoe_tiles: Array[Vector2i] = []
var _targeting_target_pos: Vector2i = Vector2i(-1, -1)
var _targeting_los_clear: bool = true
var _anim_time: float = 0.0
var _last_map_id: String = ""
var _entity_visuals: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	_anim_time += delta
	if not _active_popups.is_empty():
		var kept: Array[Dictionary] = []
		for p: Dictionary in _active_popups:
			p["age"] = float(p.get("age", 0.0)) + delta
			if float(p["age"]) < float(p.get("duration", 0.95)):
				kept.append(p)
		_active_popups = kept
	for key: Variant in _entity_visuals.keys():
		var st: Dictionary = _entity_visuals[key] as Dictionary
		if float(st.get("move_t", 1.0)) < 1.0:
			st["move_t"] = minf(1.0, float(st["move_t"]) + delta / MOVE_ANIM_DURATION)
		if float(st.get("lunge_t", 1.0)) < 1.0:
			st["lunge_t"] = minf(1.0, float(st["lunge_t"]) + delta / LUNGE_ANIM_DURATION)
	if _session != null:
		queue_redraw()


func set_hovered_tile(pos: Vector2i) -> void:
	if _hovered_tile != pos:
		_hovered_tile = pos
		queue_redraw()


func add_popups(popups: Array) -> void:
	var per_tile_count: Dictionary = {}
	for existing: Dictionary in _active_popups:
		var ep: Vector2i = existing.get("pos", Vector2i.ZERO)
		per_tile_count[ep] = int(per_tile_count.get(ep, 0)) + 1
	for p: Variant in popups:
		if p is Dictionary:
			var entry: Dictionary = (p as Dictionary).duplicate(true)
			var tp: Vector2i = entry.get("pos", Vector2i.ZERO)
			var stack_idx: int = int(per_tile_count.get(tp, 0))
			per_tile_count[tp] = stack_idx + 1
			entry["stack_idx"] = stack_idx
			entry["age"] = 0.0
			entry["duration"] = 0.95
			_active_popups.append(entry)
	if not popups.is_empty():
		_trigger_combat_lunges(popups)
		queue_redraw()


func world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_pos.x / float(TILE_SIZE))), int(floor(world_pos.y / float(TILE_SIZE))))


func bind_session(session: Object) -> void:
	_session = session
	_entity_visuals.clear()
	_last_map_id = String(_session.get_active_map_id()) if _session != null else ""
	_preload_textures()
	_sync_entity_visuals(true)
	queue_redraw()


func refresh() -> void:
	_sync_entity_visuals(false)
	queue_redraw()


func get_player_world_position() -> Vector2:
	if _session == null:
		return Vector2.ZERO
	var p: Vector2i = _session.get_player_pos()
	return Vector2(float(p.x * TILE_SIZE + TILE_SIZE / 2), float(p.y * TILE_SIZE + TILE_SIZE / 2))


func set_build_preview(active: bool, structure_id: String = "", target_pos: Vector2i = Vector2i.ZERO, is_valid: bool = false) -> void:
	_build_preview_active = active
	_build_preview_structure_id = structure_id
	_build_preview_pos = target_pos
	_build_preview_valid = is_valid
	queue_redraw()


func set_targeting_overlay(
	active: bool,
	range_tiles: Array[Vector2i] = [],
	los_tiles: Array[Vector2i] = [],
	target_pos: Vector2i = Vector2i(-1, -1),
	los_clear: bool = true,
	aoe_tiles: Array[Vector2i] = []
) -> void:
	_targeting_active = active
	_targeting_range_tiles.clear()
	_targeting_los_tiles.clear()
	_targeting_aoe_tiles.clear()
	if active:
		for rt: Vector2i in range_tiles:
			_targeting_range_tiles.append(rt)
		for lt: Vector2i in los_tiles:
			_targeting_los_tiles.append(lt)
		for at: Vector2i in aoe_tiles:
			_targeting_aoe_tiles.append(at)
		_targeting_target_pos = target_pos
	else:
		_targeting_target_pos = Vector2i(-1, -1)
	_targeting_los_clear = los_clear
	queue_redraw()


func get_targeting_overlay_state() -> Dictionary:
	return {
		"active": _targeting_active,
		"range_tiles": _targeting_range_tiles.duplicate(),
		"los_tiles": _targeting_los_tiles.duplicate(),
		"aoe_tiles": _targeting_aoe_tiles.duplicate(),
		"target_pos": _targeting_target_pos,
		"los_clear": _targeting_los_clear,
	}


func _preload_textures() -> void:
	if _session == null:
		return
	var reg: Object = _session.get_registry()
	var tiles_dict: Dictionary = reg.get_tiles()
	for tile_id: String in tiles_dict.keys():
		var path: String = String(tiles_dict[tile_id].get("texture", ""))
		if not path.is_empty():
			_textures[path] = _load_texture(path)
	_textures[PLAYER_SPRITE_PATH] = _load_texture(PLAYER_SPRITE_PATH)
	var races_dict: Dictionary = reg.get_races()
	for rid: String in races_dict.keys():
		var rpath: String = String((races_dict[rid] as Dictionary).get("sprite_path", ""))
		if not rpath.is_empty():
			_textures[rpath] = _load_texture(rpath)
	var enemies_dict: Dictionary = reg.get_enemies()
	for eid: String in enemies_dict.keys():
		var epath: String = String(enemies_dict[eid].get("sprite", ""))
		if not epath.is_empty():
			_textures[epath] = _load_texture(epath)
	for ent: Dictionary in _session.get_entities():
		var spath: String = String(ent.get("sprite", ""))
		if not spath.is_empty():
			_textures[spath] = _load_texture(spath)
	var crops_dict: Dictionary = reg.get_crops()
	for crop_id: String in crops_dict.keys():
		var stage_texs: Array = crops_dict[crop_id].get("stage_textures", [])
		for st_path_v: Variant in stage_texs:
			var st_path: String = String(st_path_v)
			if not st_path.is_empty():
				_textures[st_path] = _load_texture(st_path)
	var structs_dict: Dictionary = reg.get_structures()
	for sid: String in structs_dict.keys():
		var sdef: Dictionary = structs_dict[sid] as Dictionary
		var tpath: String = String(sdef.get("texture", ""))
		if not tpath.is_empty():
			_textures[tpath] = _load_texture(tpath)
		var topen: String = String(sdef.get("texture_open", ""))
		if not topen.is_empty():
			_textures[topen] = _load_texture(topen)


func get_active_player_sprite_path() -> String:
	if _session == null:
		return PLAYER_SPRITE_PATH
	var build: Dictionary = _session.get_character_build()
	var spath: String = String(build.get("sprite_path", ""))
	if spath.is_empty():
		var reg: Object = _session.get_registry()
		if reg != null:
			var rdef: Dictionary = reg.get_race(String(build.get("race_id", "human")))
			spath = String(rdef.get("sprite_path", ""))
	return spath if not spath.is_empty() else PLAYER_SPRITE_PATH


func get_active_player_texture() -> Texture2D:
	var spath: String = get_active_player_sprite_path()
	var tex: Texture2D = _textures.get(spath, null) as Texture2D
	if tex == null and not spath.is_empty():
		tex = _load_texture(spath)
		if tex != null:
			_textures[spath] = tex
	if tex == null:
		tex = _textures.get(PLAYER_SPRITE_PATH, null) as Texture2D
	return tex


func _load_texture(res_path: String) -> Texture2D:
	if _textures.has(res_path) and _textures[res_path] != null:
		return _textures[res_path]
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _draw() -> void:
	if _session == null:
		return
	var map_size: Vector2i = _session.get_map_size()
	var reg: Object = _session.get_registry()
	var tiles_def: Dictionary = reg.get_tiles()

	const FOG_UNEXPLORED_COLOR: Color = Color(0.05, 0.06, 0.09, 1.0)
	const FOG_SHROUD_OVERLAY: Color = Color(0.06, 0.08, 0.13, 0.56)

	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var pos: Vector2i = Vector2i(x, y)
			var rect: Rect2 = Rect2(Vector2(float(x * TILE_SIZE), float(y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			var vis: int = int(_session.get_tile_visibility(pos))
			if vis == 0:
				draw_rect(rect, FOG_UNEXPLORED_COLOR)
				continue
			var tile: Dictionary = _session.get_tile(pos)
			var tile_id: String = String(tile.get("tile_id", "grass"))
			var elev: int = int(tile.get("elevation", 0))

			var tex_path: String = String(tiles_def.get(tile_id, {}).get("texture", ""))
			var tex: Texture2D = _textures.get(tex_path, null) as Texture2D
			if tex != null:
				var tint: Color = Color(1.0, 1.0, 1.0, 1.0)
				if elev >= 2:
					tint = Color(1.08, 1.08, 1.05, 1.0)
				draw_texture_rect(tex, rect, false, tint)
			else:
				draw_rect(rect, Color(0.25, 0.45, 0.25, 1.0))

			# Subtle grid & elevation edge cues
			if elev >= 1:
				draw_rect(Rect2(rect.position, Vector2(float(TILE_SIZE), 2.0)), Color(1.0, 1.0, 1.0, 0.14))

	# Draw planted crops (growth stages + maturity & quality cues) on overworld
	if not bool(_session.is_in_dungeon()):
		var crops_def: Dictionary = reg.get_crops()
		for plot: Dictionary in _session.get_crops():
			var cpos: Vector2i = plot.get("pos", Vector2i.ZERO)
			if int(_session.get_tile_visibility(cpos)) == 0:
				continue
			var crect: Rect2 = Rect2(Vector2(float(cpos.x * TILE_SIZE), float(cpos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			var cid: String = String(plot.get("crop_id", ""))
			var stage: int = int(plot.get("stage", 0))
			var stage_texs: Array = crops_def.get(cid, {}).get("stage_textures", [])
			var ctex: Texture2D = null
			if not stage_texs.is_empty():
				var st_idx: int = clampi(stage, 0, stage_texs.size() - 1)
				ctex = _textures.get(String(stage_texs[st_idx]), null) as Texture2D
			if ctex != null:
				draw_texture_rect(ctex, crect, false)
			else:
				draw_rect(crect.grow(-3.0), Color(0.45, 0.32, 0.18, 1.0))
			if bool(plot.get("mature", false)):
				draw_rect(Rect2(crect.position + Vector2(2.0, 2.0), Vector2(float(TILE_SIZE - 4), float(TILE_SIZE - 4))), Color(1.0, 0.88, 0.35, 0.72), false, 1.5)
			var qtier: int = int(plot.get("quality_tier", 0))
			if qtier > 0:
				var qcolor: Color = Color(0.45, 0.88, 1.0, 0.95) if qtier == 1 else (Color(0.85, 0.55, 1.0, 0.95) if qtier == 2 else Color(1.0, 0.84, 0.25, 0.98))
				draw_rect(Rect2(crect.position + Vector2(float(TILE_SIZE - 7), 3.0), Vector2(4.0, 4.0)), qcolor)

	# Draw placed structures on overworld
	if not bool(_session.is_in_dungeon()):
		for fl: Dictionary in _session.get_structure_floors():
			var fpos: Vector2i = fl.get("pos", Vector2i.ZERO)
			if int(_session.get_tile_visibility(fpos)) == 0:
				continue
			var frect: Rect2 = Rect2(Vector2(float(fpos.x * TILE_SIZE), float(fpos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			var ftex: Texture2D = _textures.get(String(fl.get("texture", "")), null) as Texture2D
			if ftex != null:
				draw_texture_rect(ftex, frect, false)
			else:
				draw_rect(frect, Color(0.55, 0.38, 0.22, 1.0))

		for obj: Dictionary in _session.get_structure_objects():
			var opos: Vector2i = obj.get("pos", Vector2i.ZERO)
			if int(_session.get_tile_visibility(opos)) == 0:
				continue
			var orect: Rect2 = Rect2(Vector2(float(opos.x * TILE_SIZE), float(opos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			var use_open: bool = String(obj.get("interactive", "")) == "toggle_door" and bool(obj.get("is_open", false))
			var tpath: String = String(obj.get("texture_open", "")) if use_open else String(obj.get("texture", ""))
			var otex: Texture2D = _textures.get(tpath, null) as Texture2D
			if otex != null:
				draw_texture_rect(otex, orect, false)
			else:
				draw_rect(orect.grow(-3.0), Color(0.65, 0.45, 0.25, 1.0))

	# Dim explored-but-Shrouded tiles (terrain, crops, structures) under Fog of War
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var sp: Vector2i = Vector2i(x, y)
			if int(_session.get_tile_visibility(sp)) == 1:
				var srect: Rect2 = Rect2(Vector2(float(x * TILE_SIZE), float(y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
				draw_rect(srect, FOG_SHROUD_OVERLAY)

	# Draw active Boss Telegraph warning overlays (pulsing crimson/amber hazard tiles)
	if _session.has_method("get_active_telegraphs"):
		var telegraphs: Array = _session.get_active_telegraphs()
		if not telegraphs.is_empty():
			var pulse: float = 0.5 + 0.5 * sin(_anim_time * 7.0)
			var fill_col: Color = Color(0.96, 0.24, 0.14, 0.24 + 0.20 * pulse)
			var border_col: Color = Color(1.0, 0.64, 0.20, 0.72 + 0.25 * pulse)
			for t_var: Variant in telegraphs:
				if not (t_var is Dictionary):
					continue
				var t_tiles: Array = (t_var as Dictionary).get("tiles", []) as Array
				for tp_var: Variant in t_tiles:
					if not (tp_var is Vector2i):
						continue
					var tp: Vector2i = tp_var as Vector2i
					if tp.x < 0 or tp.y < 0 or tp.x >= map_size.x or tp.y >= map_size.y:
						continue
					if int(_session.get_tile_visibility(tp)) == 0:
						continue
					var trect: Rect2 = Rect2(
						Vector2(float(tp.x * TILE_SIZE), float(tp.y * TILE_SIZE)),
						Vector2(float(TILE_SIZE), float(TILE_SIZE))
					)
					draw_rect(trect, fill_col, true)
					draw_rect(trect.grow(-1.0), border_col, false, 2.0)

	# Sync visual animation states (hop, facing, dungeon switch) and draw Y-sorted entities + player
	_sync_entity_visuals(false)
	var auto_state: Dictionary = _session.get_auto_combat_state()
	var auto_target_uid: String = String(auto_state.get("target_uid", "")) if bool(auto_state.get("enabled", false)) else ""
	var draw_list: Array[Dictionary] = []
	for ent: Dictionary in _session.get_entities():
		var epos: Vector2i = ent.get("pos", Vector2i.ZERO)
		if int(_session.get_tile_visibility(epos)) < 2:
			continue
		draw_list.append({
			"is_player": false,
			"y": epos.y,
			"x": epos.x,
			"ent": ent,
		})
	var ppos: Vector2i = _session.get_player_pos()
	draw_list.append({
		"is_player": true,
		"y": ppos.y,
		"x": ppos.x,
		"pos": ppos,
	})
	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ay: int = int(a["y"])
		var by: int = int(b["y"])
		if ay != by:
			return ay < by
		var a_is_p: bool = bool(a["is_player"])
		var b_is_p: bool = bool(b["is_player"])
		if a_is_p != b_is_p:
			return not a_is_p
		return int(a["x"]) < int(b["x"])
	)

	for item: Dictionary in draw_list:
		if bool(item["is_player"]):
			var player_pos: Vector2i = item["pos"] as Vector2i
			var ptex: Texture2D = get_active_player_texture()
			if bool(_session.is_mounted()):
				var mount: Dictionary = _session.get_mounted_companion()
				var mpath: String = String(mount.get("sprite", ""))
				var mtex: Texture2D = _textures.get(mpath, null) as Texture2D
				if mtex == null and not mpath.is_empty():
					mtex = _load_texture(mpath)
					_textures[mpath] = mtex
				_draw_entity_sprite(PLAYER_VIS_KEY, player_pos, mtex, Color(0.85, 0.78, 0.65, 1.0), 0.0, true, Color.WHITE)
				_draw_entity_sprite(PLAYER_VIS_KEY, player_pos, ptex, Color(0.25, 0.65, 0.95, 1.0), -6.0, false, Color.WHITE)
			else:
				_draw_entity_sprite(PLAYER_VIS_KEY, player_pos, ptex, Color(0.25, 0.65, 0.95, 1.0))
			if bool(_session.is_hosted()):
				var host_comp: Dictionary = _session.get_hosted_companion()
				var hpath: String = String(host_comp.get("sprite", ""))
				var htex: Texture2D = _textures.get(hpath, null) as Texture2D
				if htex == null and not hpath.is_empty():
					htex = _load_texture(hpath)
					_textures[hpath] = htex
				if htex != null:
					var h_origin: Vector2 = Vector2(float(player_pos.x * TILE_SIZE) + 12.0, float(player_pos.y * TILE_SIZE) + (-16.0 if bool(_session.is_mounted()) else -10.0))
					var h_size: Vector2 = Vector2(float(TILE_SIZE) * 0.65, float(TILE_SIZE) * 0.65)
					draw_texture_rect(htex, Rect2(h_origin, h_size), false, Color.WHITE)
		else:
			var ent: Dictionary = item["ent"] as Dictionary
			var epos: Vector2i = ent.get("pos", Vector2i.ZERO)
			var vis_key: String = _entity_vis_key(ent)
			var spath: String = String(ent.get("sprite", ""))
			var stex: Texture2D = _textures.get(spath, null) as Texture2D
			if stex == null and not spath.is_empty():
				stex = _load_texture(spath)
				_textures[spath] = stex
			var ent_kind: String = String(ent.get("kind", ""))
			var ent_modulate: Color = Color(0.55, 0.55, 0.62, 0.72) if (ent_kind == "party_companion" and bool(ent.get("downed", false))) else Color.WHITE
			var draw_origin: Vector2 = _draw_entity_sprite(vis_key, epos, stex, Color(0.95, 0.92, 0.85, 1.0), 0.0, true, ent_modulate)

			if ent_kind == "enemy":
				var erect: Rect2 = Rect2(draw_origin, Vector2(float(TILE_SIZE), float(TILE_SIZE)))
				var ehp: int = int(ent.get("hp", 0))
				var emax: int = maxi(1, int(ent.get("max_hp", 1)))
				var ratio: float = clampf(float(ehp) / float(emax), 0.0, 1.0)
				var bar_bg: Rect2 = Rect2(erect.position + Vector2(3.0, -4.0), Vector2(float(TILE_SIZE) - 6.0, 4.0))
				draw_rect(bar_bg, Color(0.12, 0.08, 0.08, 0.85))
				draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * ratio, bar_bg.size.y)), Color(0.92, 0.28, 0.24, 1.0))
				if not auto_target_uid.is_empty() and String(ent.get("uid", "")) == auto_target_uid:
					draw_rect(erect.grow(-1.0), Color(1.0, 0.84, 0.25, 0.9), false, 1.5)
			elif ent_kind == "party_companion":
				var crect: Rect2 = Rect2(draw_origin, Vector2(float(TILE_SIZE), float(TILE_SIZE)))
				var chp: int = int(ent.get("hp", 0))
				var cmax: int = maxi(1, int(ent.get("max_hp", 1)))
				var cratio: float = clampf(float(chp) / float(cmax), 0.0, 1.0)
				var cbar_bg: Rect2 = Rect2(crect.position + Vector2(3.0, -4.0), Vector2(float(TILE_SIZE) - 6.0, 4.0))
				draw_rect(cbar_bg, Color(0.08, 0.12, 0.14, 0.85))
				var cbar_col: Color = Color(0.55, 0.55, 0.62, 1.0) if bool(ent.get("downed", false)) else Color(0.32, 0.86, 0.68, 1.0)
				draw_rect(Rect2(cbar_bg.position, Vector2(cbar_bg.size.x * cratio, cbar_bg.size.y)), cbar_col)

	# Draw hovered tile outline
	if _hovered_tile.x >= 0 and _session.is_in_bounds(_hovered_tile):
		var hrect: Rect2 = Rect2(Vector2(float(_hovered_tile.x * TILE_SIZE), float(_hovered_tile.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
		draw_rect(hrect.grow(-0.5), Color(0.95, 0.95, 0.65, 0.65), false, 1.2)

	# Draw ranged / grid targeting overlay (range tiles + LOS path + target reticle)
	if _targeting_active:
		for rpos: Vector2i in _targeting_range_tiles:
			if not _session.is_in_bounds(rpos):
				continue
			var rrect: Rect2 = Rect2(Vector2(float(rpos.x * TILE_SIZE), float(rpos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			draw_rect(rrect, Color(0.24, 0.78, 0.92, 0.16), true)
			draw_rect(rrect.grow(-1.0), Color(0.36, 0.88, 1.0, 0.35), false, 1.0)
		var los_fill: Color = Color(0.32, 0.96, 0.56, 0.28) if _targeting_los_clear else Color(0.96, 0.28, 0.28, 0.32)
		var los_border: Color = Color(0.45, 1.0, 0.68, 0.75) if _targeting_los_clear else Color(1.0, 0.38, 0.36, 0.82)
		for lpos: Vector2i in _targeting_los_tiles:
			if not _session.is_in_bounds(lpos):
				continue
			var lrect: Rect2 = Rect2(Vector2(float(lpos.x * TILE_SIZE), float(lpos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			draw_rect(lrect.grow(-3.0), los_fill, true)
			draw_rect(lrect.grow(-3.0), los_border, false, 1.2)
		for apos: Vector2i in _targeting_aoe_tiles:
			if not _session.is_in_bounds(apos):
				continue
			var arect: Rect2 = Rect2(Vector2(float(apos.x * TILE_SIZE), float(apos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			draw_rect(arect.grow(-1.0), Color(1.0, 0.42, 0.14, 0.34), true)
			draw_rect(arect.grow(-1.0), Color(1.0, 0.65, 0.22, 0.88), false, 1.5)
		if _targeting_target_pos.x >= 0 and _session.is_in_bounds(_targeting_target_pos):
			var trect: Rect2 = Rect2(Vector2(float(_targeting_target_pos.x * TILE_SIZE), float(_targeting_target_pos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			var ret_col: Color = Color(1.0, 0.88, 0.28, 0.98) if _targeting_los_clear else Color(1.0, 0.32, 0.30, 0.98)
			draw_rect(trect.grow(-1.0), ret_col, false, 2.0)

	# Draw build placement preview overlay
	if _build_preview_active and not _build_preview_structure_id.is_empty():
		var bdef: Dictionary = reg.get_structure_def(_build_preview_structure_id)
		var bpos: Vector2i = _build_preview_pos
		var brect: Rect2 = Rect2(Vector2(float(bpos.x * TILE_SIZE), float(bpos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
		var btex: Texture2D = _textures.get(String(bdef.get("texture", "")), null) as Texture2D
		var ghost_tint: Color = Color(0.45, 1.0, 0.58, 0.72) if _build_preview_valid else Color(1.0, 0.35, 0.35, 0.72)
		if btex != null:
			draw_texture_rect(btex, brect, false, ghost_tint)
		var fill_col: Color = Color(0.20, 0.90, 0.42, 0.22) if _build_preview_valid else Color(0.95, 0.22, 0.22, 0.28)
		var border_col: Color = Color(0.32, 0.98, 0.52, 0.95) if _build_preview_valid else Color(0.98, 0.34, 0.30, 0.95)
		draw_rect(brect, fill_col, true)
		draw_rect(brect, border_col, false, 2.0)

	# Draw floating damage / crit / withstand / loot popups
	var font: Font = ThemeDB.fallback_font
	if font != null:
		for pop: Dictionary in _active_popups:
			var tile_p: Vector2i = pop.get("pos", Vector2i.ZERO)
			var age: float = float(pop.get("age", 0.0))
			var dur: float = maxf(0.1, float(pop.get("duration", 0.95)))
			var alpha: float = clampf(1.0 - (age / dur), 0.0, 1.0)
			var col: Color = pop.get("color", Color(1.0, 0.9, 0.6, 1.0))
			col.a = alpha
			var stack_idx: int = int(pop.get("stack_idx", 0))
			var draw_pos: Vector2 = Vector2(
				float(tile_p.x * TILE_SIZE) + 2.0,
				float(tile_p.y * TILE_SIZE) - 6.0 - float(stack_idx) * 11.0 - age * 18.0
			)
			draw_string(font, draw_pos + Vector2(1.0, 1.0), String(pop.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.05, 0.05, 0.08, alpha))
			draw_string(font, draw_pos, String(pop.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)


func _entity_vis_key(ent: Dictionary) -> String:
	var uid: String = String(ent.get("uid", ""))
	if not uid.is_empty():
		return uid
	var eid: String = String(ent.get("id", ent.get("name", "entity")))
	var epos: Vector2i = ent.get("pos", Vector2i.ZERO)
	return "%s_%d_%d" % [eid, epos.x, epos.y]


func _sync_entity_visuals(snap: bool) -> void:
	if _session == null:
		return
	var cur_map_id: String = String(_session.get_active_map_id())
	if cur_map_id != _last_map_id:
		_last_map_id = cur_map_id
		_entity_visuals.clear()
		snap = true

	var seen: Dictionary = {}
	var ppos: Vector2i = _session.get_player_pos()
	_update_single_visual(PLAYER_VIS_KEY, ppos, snap)
	seen[PLAYER_VIS_KEY] = true

	for ent: Dictionary in _session.get_entities():
		var key: String = _entity_vis_key(ent)
		var epos: Vector2i = ent.get("pos", Vector2i.ZERO)
		_update_single_visual(key, epos, snap)
		seen[key] = true

	var stale: Array[String] = []
	for k: Variant in _entity_visuals.keys():
		if not seen.has(k):
			stale.append(String(k))
	for k: String in stale:
		_entity_visuals.erase(k)


func _update_single_visual(key: String, tile_pos: Vector2i, snap: bool) -> void:
	var world_origin: Vector2 = Vector2(float(tile_pos.x * TILE_SIZE), float(tile_pos.y * TILE_SIZE))
	if not _entity_visuals.has(key) or snap:
		var phase: float = float(abs(key.hash()) % 628) / 100.0
		_entity_visuals[key] = {
			"tile": tile_pos,
			"from": world_origin,
			"to": world_origin,
			"move_t": 1.0,
			"lunge_dir": Vector2.ZERO,
			"lunge_t": 1.0,
			"facing_left": false,
			"phase": phase,
		}
		return

	var st: Dictionary = _entity_visuals[key] as Dictionary
	var prev_tile: Vector2i = st.get("tile", tile_pos)
	if prev_tile == tile_pos:
		return
	var dx: int = tile_pos.x - prev_tile.x
	var dy: int = tile_pos.y - prev_tile.y
	if dx < 0:
		st["facing_left"] = true
	elif dx > 0:
		st["facing_left"] = false

	st["tile"] = tile_pos
	if abs(dx) + abs(dy) <= 2:
		st["from"] = Vector2(float(prev_tile.x * TILE_SIZE), float(prev_tile.y * TILE_SIZE))
		st["to"] = world_origin
		st["move_t"] = 0.0
	else:
		st["from"] = world_origin
		st["to"] = world_origin
		st["move_t"] = 1.0


func _trigger_combat_lunges(popups: Array) -> void:
	if _session == null:
		return
	var ppos: Vector2i = _session.get_player_pos()
	var entities: Array = _session.get_entities()
	for p: Variant in popups:
		if not (p is Dictionary):
			continue
		var target_pos: Vector2i = (p as Dictionary).get("pos", Vector2i(-999, -999))
		if target_pos == ppos:
			# An adjacent enemy struck the player: lunge the nearest adjacent enemy toward the player
			for ent: Dictionary in entities:
				if String(ent.get("kind", "")) != "enemy":
					continue
				var epos: Vector2i = ent.get("pos", Vector2i.ZERO)
				if abs(epos.x - ppos.x) <= 1 and abs(epos.y - ppos.y) <= 1 and epos != ppos:
					_start_lunge(_entity_vis_key(ent), Vector2(float(ppos.x - epos.x), float(ppos.y - epos.y)))
					break
		elif abs(target_pos.x - ppos.x) <= 1 and abs(target_pos.y - ppos.y) <= 1 and target_pos != ppos:
			# Player struck an adjacent tile: lunge the player toward the target
			_start_lunge(PLAYER_VIS_KEY, Vector2(float(target_pos.x - ppos.x), float(target_pos.y - ppos.y)))


func _start_lunge(key: String, dir: Vector2) -> void:
	if not _entity_visuals.has(key) or dir.length_squared() <= 0.0001:
		return
	var st: Dictionary = _entity_visuals[key] as Dictionary
	var norm_dir: Vector2 = dir.normalized()
	st["lunge_dir"] = norm_dir
	st["lunge_t"] = 0.0
	if norm_dir.x < -0.1:
		st["facing_left"] = true
	elif norm_dir.x > 0.1:
		st["facing_left"] = false


func _draw_entity_sprite(
	key: String,
	tile_pos: Vector2i,
	tex: Texture2D,
	fallback_color: Color,
	y_lift: float = 0.0,
	draw_shadow: bool = true,
	modulate: Color = Color.WHITE
) -> Vector2:
	var base_origin: Vector2 = Vector2(float(tile_pos.x * TILE_SIZE), float(tile_pos.y * TILE_SIZE))
	var st: Dictionary = _entity_visuals.get(key, {}) as Dictionary
	var move_t: float = clampf(float(st.get("move_t", 1.0)), 0.0, 1.0)
	var lunge_t: float = clampf(float(st.get("lunge_t", 1.0)), 0.0, 1.0)
	var facing_left: bool = bool(st.get("facing_left", false))
	var phase: float = float(st.get("phase", 0.0))

	var interp_origin: Vector2 = base_origin
	var hop_offset: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0

	if move_t < 1.0:
		var from_v: Vector2 = st.get("from", base_origin)
		var to_v: Vector2 = st.get("to", base_origin)
		interp_origin = from_v.lerp(to_v, move_t)
		var hop_arc: float = sin(move_t * PI)
		hop_offset = -hop_arc * HOP_HEIGHT_PX
		# Crisp Elin-style squash-and-stretch on hop
		sy = 1.0 + hop_arc * 0.08 - (1.0 - hop_arc) * 0.05
		sx = 1.0 - hop_arc * 0.05 + (1.0 - hop_arc) * 0.04
	else:
		# Subtle idle breathing bob
		var breathe: float = sin(_anim_time * 3.2 + phase)
		sy = 1.0 + breathe * 0.025
		sx = 1.0 - breathe * 0.015

	var lunge_offset: Vector2 = Vector2.ZERO
	if lunge_t < 1.0:
		var ldir: Vector2 = st.get("lunge_dir", Vector2.ZERO)
		lunge_offset = ldir * (sin(lunge_t * PI) * LUNGE_DIST_PX)

	# 1. Grounded contact shadow (stays on floor while sprite hops)
	if draw_shadow:
		var hop_ratio: float = clampf(-hop_offset / maxf(1.0, HOP_HEIGHT_PX), 0.0, 1.0)
		var shadow_center: Vector2 = interp_origin + Vector2(float(TILE_SIZE) * 0.5, float(TILE_SIZE) - 3.5) + lunge_offset * 0.45
		var shadow_rx: float = 8.5 * (1.0 - hop_ratio * 0.20)
		var shadow_ry: float = 3.2 * (1.0 - hop_ratio * 0.20)
		_draw_ellipse_shadow(shadow_center, shadow_rx, shadow_ry, Color(0.04, 0.06, 0.08, 0.38))

	# 2. Sprite drawn around foot pivot with flip_h + hop + squash-and-stretch
	var foot_pivot: Vector2 = interp_origin + Vector2(float(TILE_SIZE) * 0.5, float(TILE_SIZE) - 3.0) + Vector2(0.0, hop_offset + y_lift) + lunge_offset
	var scale_x: float = -sx if facing_left else sx
	draw_set_transform(foot_pivot, 0.0, Vector2(scale_x, sy))
	var local_rect: Rect2 = Rect2(Vector2(-float(TILE_SIZE) * 0.5, -(float(TILE_SIZE) - 3.0)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
	if tex != null:
		draw_texture_rect(tex, local_rect, false, modulate)
	else:
		draw_rect(local_rect.grow(-4.0), fallback_color * modulate)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	return interp_origin + lunge_offset


func _draw_ellipse_shadow(center: Vector2, rx: float, ry: float, color: Color) -> void:
	const SEGMENTS: int = 16
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(SEGMENTS)
	for i: int in range(SEGMENTS):
		var ang: float = (float(i) / float(SEGMENTS)) * TAU
		pts[i] = center + Vector2(cos(ang) * rx, sin(ang) * ry)
	draw_colored_polygon(pts, color)
