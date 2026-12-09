extends Node2D

## Crisp 32x32 pixel-art renderer for the seeded overworld, entities, and player.

const TILE_SIZE: int = 32
const PLAYER_SPRITE_PATH: String = "res://assets/sprites/player.png"

var _session: Object = null
var _textures: Dictionary = {}
var _hovered_tile: Vector2i = Vector2i(-1, -1)
var _active_popups: Array[Dictionary] = []
var _build_preview_active: bool = false
var _build_preview_structure_id: String = ""
var _build_preview_pos: Vector2i = Vector2i.ZERO
var _build_preview_valid: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	if _active_popups.is_empty():
		return
	var kept: Array[Dictionary] = []
	for p: Dictionary in _active_popups:
		p["age"] = float(p.get("age", 0.0)) + delta
		if float(p["age"]) < float(p.get("duration", 0.95)):
			kept.append(p)
	_active_popups = kept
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
		queue_redraw()


func world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_pos.x / float(TILE_SIZE))), int(floor(world_pos.y / float(TILE_SIZE))))


func bind_session(session: Object) -> void:
	_session = session
	_preload_textures()
	queue_redraw()


func refresh() -> void:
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

	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var pos: Vector2i = Vector2i(x, y)
			var tile: Dictionary = _session.get_tile(pos)
			var tile_id: String = String(tile.get("tile_id", "grass"))
			var elev: int = int(tile.get("elevation", 0))
			var rect: Rect2 = Rect2(Vector2(float(x * TILE_SIZE), float(y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))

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
			var frect: Rect2 = Rect2(Vector2(float(fpos.x * TILE_SIZE), float(fpos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			var ftex: Texture2D = _textures.get(String(fl.get("texture", "")), null) as Texture2D
			if ftex != null:
				draw_texture_rect(ftex, frect, false)
			else:
				draw_rect(frect, Color(0.55, 0.38, 0.22, 1.0))

		for obj: Dictionary in _session.get_structure_objects():
			var opos: Vector2i = obj.get("pos", Vector2i.ZERO)
			var orect: Rect2 = Rect2(Vector2(float(opos.x * TILE_SIZE), float(opos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
			var use_open: bool = String(obj.get("interactive", "")) == "toggle_door" and bool(obj.get("is_open", false))
			var tpath: String = String(obj.get("texture_open", "")) if use_open else String(obj.get("texture", ""))
			var otex: Texture2D = _textures.get(tpath, null) as Texture2D
			if otex != null:
				draw_texture_rect(otex, orect, false)
			else:
				draw_rect(orect.grow(-3.0), Color(0.65, 0.45, 0.25, 1.0))

	# Draw entities (e.g., Homestead Goat, enemies)
	var auto_state: Dictionary = _session.get_auto_combat_state()
	var auto_target_uid: String = String(auto_state.get("target_uid", "")) if bool(auto_state.get("enabled", false)) else ""
	for ent: Dictionary in _session.get_entities():
		var epos: Vector2i = ent.get("pos", Vector2i.ZERO)
		var erect: Rect2 = Rect2(Vector2(float(epos.x * TILE_SIZE), float(epos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
		var spath: String = String(ent.get("sprite", ""))
		var stex: Texture2D = _textures.get(spath, null) as Texture2D
		if stex == null and not spath.is_empty():
			stex = _load_texture(spath)
			_textures[spath] = stex
		if stex != null:
			draw_texture_rect(stex, erect, false)
		else:
			draw_rect(erect.grow(-4.0), Color(0.95, 0.92, 0.85, 1.0))

		if String(ent.get("kind", "")) == "enemy":
			var ehp: int = int(ent.get("hp", 0))
			var emax: int = maxi(1, int(ent.get("max_hp", 1)))
			var ratio: float = clampf(float(ehp) / float(emax), 0.0, 1.0)
			var bar_bg: Rect2 = Rect2(erect.position + Vector2(3.0, -4.0), Vector2(float(TILE_SIZE) - 6.0, 4.0))
			draw_rect(bar_bg, Color(0.12, 0.08, 0.08, 0.85))
			draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * ratio, bar_bg.size.y)), Color(0.92, 0.28, 0.24, 1.0))
			if not auto_target_uid.is_empty() and String(ent.get("uid", "")) == auto_target_uid:
				draw_rect(erect.grow(-1.0), Color(1.0, 0.84, 0.25, 0.9), false, 1.5)

	# Draw player
	var ppos: Vector2i = _session.get_player_pos()
	var prect: Rect2 = Rect2(Vector2(float(ppos.x * TILE_SIZE), float(ppos.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
	var ptex: Texture2D = _textures.get(PLAYER_SPRITE_PATH, null) as Texture2D
	if ptex != null:
		draw_texture_rect(ptex, prect, false)
	else:
		draw_rect(prect.grow(-4.0), Color(0.25, 0.65, 0.95, 1.0))

	# Draw hovered tile outline
	if _hovered_tile.x >= 0 and _session.is_in_bounds(_hovered_tile):
		var hrect: Rect2 = Rect2(Vector2(float(_hovered_tile.x * TILE_SIZE), float(_hovered_tile.y * TILE_SIZE)), Vector2(float(TILE_SIZE), float(TILE_SIZE)))
		draw_rect(hrect.grow(-0.5), Color(0.95, 0.95, 0.65, 0.65), false, 1.2)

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
