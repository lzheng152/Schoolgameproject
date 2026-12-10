extends RefCounted

## Behavioral tests for Ticket #21:
## Race Sprites (ADR-0001), WorldRenderer race sprite resolution (on foot & mounted),
## TitleScreen -> Character Creation flow, live preview, Randomize, and Start Run.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const WorldRendererScript := preload("res://scripts/ui/WorldRenderer.gd")

const RACE_SPRITE_PATHS: Dictionary = {
	"human": "res://assets/sprites/player_human.png",
	"elf": "res://assets/sprites/player_elf.png",
	"dwarf": "res://assets/sprites/player_dwarf.png",
	"beastkin": "res://assets/sprites/player_beastkin.png",
	"fairy": "res://assets/sprites/player_fairy.png",
}


func test_01_five_race_sprites_comply_with_adr0001_and_are_distinct(_tree: SceneTree) -> String:
	var seen_hashes: Dictionary = {}
	for race_id: String in RACE_SPRITE_PATHS.keys():
		var res_path: String = String(RACE_SPRITE_PATHS[race_id])
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if not FileAccess.file_exists(abs_path):
			return "Missing race sprite on disk for '%s': %s" % [race_id, res_path]
		var img: Image = Image.load_from_file(abs_path)
		if img == null or img.is_empty():
			return "Failed to decode race sprite PNG for '%s': %s" % [race_id, res_path]
		if img.get_width() != 32 or img.get_height() != 32:
			return "Race sprite '%s' must be 32x32, got %dx%d" % [race_id, img.get_width(), img.get_height()]

		# ADR-0001: transparent background (all 4 corners transparent, no baked shadow on bottom row)
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(31, 0), Vector2i(0, 31), Vector2i(31, 31)]:
			if img.get_pixelv(corner).a > 0.01:
				return "Race sprite '%s' corner %s must be transparent (ADR-0001)" % [race_id, str(corner)]
		var opaque_count: int = 0
		var bottom_row_opaque: int = 0
		for y: int in range(32):
			for x: int in range(32):
				var a: float = img.get_pixel(x, y).a
				if a > 0.5:
					opaque_count += 1
					if y == 31:
						bottom_row_opaque += 1
		if opaque_count < 80:
			return "Race sprite '%s' has too few opaque pixels (%d)" % [race_id, opaque_count]
		if bottom_row_opaque > 0:
			return "Race sprite '%s' has opaque pixels on row 31 (possible baked shadow; ADR-0001)" % race_id

		var raw_bytes: PackedByteArray = img.get_data()
		var digest: String = raw_bytes.hex_encode().md5_text()
		if seen_hashes.has(digest):
			return "Race sprite '%s' is identical to '%s' — all 5 race sprites must be distinct" % [race_id, String(seen_hashes[digest])]
		seen_hashes[digest] = race_id

	# Ensure default player.png remains intact for backward compatibility
	var legacy_abs: String = ProjectSettings.globalize_path("res://assets/sprites/player.png")
	if not FileAccess.file_exists(legacy_abs):
		return "Legacy res://assets/sprites/player.png must remain intact"

	return "OK"


func test_02_world_renderer_resolves_active_race_sprite_on_foot_and_mounted(tree: SceneTree) -> String:
	var renderer: Node2D = WorldRendererScript.new() as Node2D
	tree.root.add_child(renderer)
	await tree.process_frame

	for race_id: String in RACE_SPRITE_PATHS.keys():
		var session: Object = GameSessionScript.new()
		session.start_new_game(12345, {
			"character_name": "Tester",
			"race_id": race_id,
			"class_id": "warrior",
			"run_mode": "standard",
		})
		renderer.call("bind_session", session)
		await tree.process_frame

		var expected_path: String = String(RACE_SPRITE_PATHS[race_id])
		var active_path: String = String(renderer.call("get_active_player_sprite_path"))
		if active_path != expected_path:
			renderer.queue_free()
			return "WorldRenderer resolved '%s' instead of '%s' for race '%s'" % [active_path, expected_path, race_id]
		var tex: Texture2D = renderer.call("get_active_player_texture") as Texture2D
		if tex == null:
			renderer.queue_free()
			return "WorldRenderer returned null texture for race '%s' (%s)" % [race_id, expected_path]

	# Also verify mounting a companion keeps the active Race sprite resolved and draws cleanly
	var mounted_session: Object = GameSessionScript.new()
	mounted_session.start_new_game(12345, {
		"character_name": "FaeRider",
		"race_id": "fairy",
		"class_id": "ranger",
		"run_mode": "standard",
	})
	var recruit_res: Dictionary = mounted_session.recruit_companion("homestead_goat")
	if not bool(recruit_res.get("ok", false)):
		renderer.queue_free()
		return "Failed to recruit homestead_goat for mount test: %s" % str(recruit_res)
	var mount_res: Dictionary = mounted_session.mount_companion("homestead_goat")
	if not bool(mount_res.get("ok", false)) or not bool(mounted_session.is_mounted()):
		renderer.queue_free()
		return "Failed to mount homestead_goat: %s" % str(mount_res)

	renderer.call("bind_session", mounted_session)
	renderer.queue_redraw()
	await tree.process_frame

	var mounted_path: String = String(renderer.call("get_active_player_sprite_path"))
	if mounted_path != String(RACE_SPRITE_PATHS["fairy"]):
		renderer.queue_free()
		return "Mounted WorldRenderer resolved '%s' instead of fairy sprite" % mounted_path
	var mounted_tex: Texture2D = renderer.call("get_active_player_texture") as Texture2D
	if mounted_tex == null:
		renderer.queue_free()
		return "Mounted WorldRenderer returned null texture for fairy"

	renderer.queue_free()
	await tree.process_frame
	return "OK"


const FORBIDDEN_FEAT_PROSE_TOKENS: Array[String] = [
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


func _check_feat_prose(text: String, context: String) -> String:
	if text.strip_edges().is_empty():
		return "%s must not be empty" % context
	for tok: String in FORBIDDEN_FEAT_PROSE_TOKENS:
		if text.contains(tok):
			return "%s contains raw formula token '%s': %s" % [context, tok, text]
	return ""


func test_03_build_preview_matches_actual_session_stats_and_gear(_tree: SceneTree) -> String:
	var combos: Array[Dictionary] = [
		{"character_name": "Lyra", "race_id": "elf", "class_id": "mage", "run_mode": "permadeath"},
		{"character_name": "Thorin", "race_id": "dwarf", "class_id": "warrior", "run_mode": "standard"},
		{"character_name": "Pix", "race_id": "fairy", "class_id": "executioner", "run_mode": "permadeath"},
	]
	for cfg: Dictionary in combos:
		var preview: Dictionary = GameSessionScript.preview_character_build(cfg)
		var session: Object = GameSessionScript.new()
		session.start_new_game(9090, cfg)
		var vitals: Dictionary = session.get_vitals()
		var prev_vitals: Dictionary = preview.get("vitals", {}) as Dictionary
		if int(prev_vitals.get("max_hp", -1)) != int(vitals.get("max_hp", -2)):
			return "Preview max_hp mismatch for %s: preview=%s actual=%s" % [str(cfg), str(prev_vitals), str(vitals)]
		if int(prev_vitals.get("max_mp", -1)) != int(vitals.get("max_mp", -2)):
			return "Preview max_mp mismatch for %s: preview=%s actual=%s" % [str(cfg), str(prev_vitals), str(vitals)]
		if not is_equal_approx(float(prev_vitals.get("max_carry_weight", -1.0)), float(vitals.get("max_carry_weight", -2.0))):
			return "Preview max_carry_weight mismatch for %s: preview=%s actual=%s" % [str(cfg), str(prev_vitals), str(vitals)]
		if String(preview.get("sprite_path", "")) != String(session.get_character_build().get("sprite_path", "")):
			return "Preview sprite_path mismatch for %s" % str(cfg)
		var prev_feats: Array = preview.get("feats", []) as Array
		if prev_feats.size() < 2:
			return "Expected at least 2 feats in preview for %s, got %s" % [str(cfg), str(prev_feats)]
		var prev_gear: Array = preview.get("starting_gear", []) as Array
		if prev_gear.is_empty():
			return "Expected starting_gear list in preview for %s" % str(cfg)
	return "OK"


func test_04_title_screen_routes_new_game_to_character_creation_with_seed(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"
	app_state.set("pending_seed_text", "")

	var packed: Resource = load("res://scenes/TitleScreen.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/TitleScreen.tscn"
	var title_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(title_scene)
	await tree.process_frame

	var target_scene: String = String(title_scene.call("get_new_game_target_scene"))
	if target_scene != "res://scenes/CharacterCreation.tscn":
		title_scene.queue_free()
		return "TitleScreen New Game should target res://scenes/CharacterCreation.tscn, got '%s'" % target_scene

	var seed_input: LineEdit = title_scene.get_node_or_null("%SeedInput") as LineEdit
	seed_input.text = "54321"
	var next_path: String = String(title_scene.call("prepare_character_creation"))
	if next_path != "res://scenes/CharacterCreation.tscn":
		title_scene.queue_free()
		return "prepare_character_creation returned '%s'" % next_path
	if String(app_state.get("pending_seed_text")) != "54321":
		title_scene.queue_free()
		return "TitleScreen did not carry seed text '54321' to AppState.pending_seed_text"

	title_scene.queue_free()
	await tree.process_frame
	return "OK"


func test_05_character_creation_live_preview_randomize_and_start_run_e2e(tree: SceneTree) -> String:
	var app_state: Node = tree.root.get_node_or_null("AppState")
	if app_state == null:
		return "Autoload AppState must be present"
	app_state.set("pending_seed_text", "42424")
	app_state.set("active_session", null)

	var packed: Resource = load("res://scenes/CharacterCreation.tscn")
	if packed == null or not (packed is PackedScene):
		return "Failed to load res://scenes/CharacterCreation.tscn"

	var cc_scene: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(cc_scene)
	await tree.process_frame

	var name_input: LineEdit = cc_scene.get_node_or_null("%NameInput") as LineEdit
	var seed_input: LineEdit = cc_scene.get_node_or_null("%SeedInput") as LineEdit
	var sprite_preview: TextureRect = cc_scene.get_node_or_null("%SpritePreview") as TextureRect
	var title_lbl: Label = cc_scene.get_node_or_null("%BuildTitleLabel") as Label
	var stats_lbl: Label = cc_scene.get_node_or_null("%StatsPreviewLabel") as Label
	var gear_lbl: Label = cc_scene.get_node_or_null("%GearPreviewLabel") as Label
	var feats_lbl: Label = cc_scene.get_node_or_null("%FeatsPreviewLabel") as Label
	var rand_btn: Button = cc_scene.get_node_or_null("%RandomizeButton") as Button
	var start_btn: Button = cc_scene.get_node_or_null("%StartRunButton") as Button

	if name_input == null or seed_input == null or sprite_preview == null or title_lbl == null or stats_lbl == null or gear_lbl == null or feats_lbl == null or rand_btn == null or start_btn == null:
		cc_scene.queue_free()
		return "Missing required CharacterCreation UI controls"

	if seed_input.text != "42424":
		cc_scene.queue_free()
		return "CharacterCreation did not inherit pending_seed_text '42424', got '%s'" % seed_input.text

	# Verify initial live preview has sprite texture, stats, gear, and formula-free feats
	var initial_tex: Texture2D = sprite_preview.texture
	if initial_tex == null:
		cc_scene.queue_free()
		return "Initial SpritePreview texture is null"

	# Switch Name, Run Mode, Race, Class and verify live preview updates
	cc_scene.call("set_character_name", "Sylphie")
	cc_scene.call("select_run_mode", "permadeath")
	cc_scene.call("select_race", "fairy")
	cc_scene.call("select_class", "mage")
	await tree.process_frame

	if sprite_preview.texture == null or sprite_preview.texture == initial_tex:
		cc_scene.queue_free()
		return "SpritePreview texture did not update when switching from Human to Fairy"
	if not title_lbl.text.contains("Sylphie") or not title_lbl.text.contains("Fairy") or not title_lbl.text.contains("Mage") or not title_lbl.text.contains("Permadeath"):
		cc_scene.queue_free()
		return "BuildTitleLabel did not update live: %s" % title_lbl.text
	if not stats_lbl.text.contains("HP") or not stats_lbl.text.contains("MP") or not stats_lbl.text.contains("Carry Weight"):
		cc_scene.queue_free()
		return "StatsPreviewLabel missing Player-Facing Stats: %s" % stats_lbl.text
	if not feats_lbl.text.contains("Fey Nimbleness") or not feats_lbl.text.contains("Arcane Flow"):
		cc_scene.queue_free()
		return "FeatsPreviewLabel missing Fairy/Mage feats: %s" % feats_lbl.text
	var prose_err: String = _check_feat_prose(feats_lbl.text, "CharacterCreation FeatsPreviewLabel")
	if not prose_err.is_empty():
		cc_scene.queue_free()
		return prose_err

	# Press Randomize button and verify valid build & live preview update
	var before_cfg: Dictionary = cc_scene.call("get_selected_config") as Dictionary
	var changed: bool = false
	for _attempt: int in range(6):
		rand_btn.emit_signal("pressed")
		await tree.process_frame
		var after_cfg: Dictionary = cc_scene.call("get_selected_config") as Dictionary
		if after_cfg != before_cfg:
			changed = true
			break
	if not changed:
		cc_scene.queue_free()
		return "Randomize button did not alter build selection"
	if sprite_preview.texture == null:
		cc_scene.queue_free()
		return "SpritePreview texture became null after Randomize"

	# Select explicit build, prepare Start Run session, and verify transition into Main.tscn
	cc_scene.call("set_character_name", "Aldric")
	cc_scene.call("set_seed_text", "77777")
	cc_scene.call("select_run_mode", "permadeath")
	cc_scene.call("select_race", "elf")
	cc_scene.call("select_class", "executioner")
	await tree.process_frame

	var session: Object = cc_scene.call("prepare_run_session")
	if session == null:
		cc_scene.queue_free()
		return "CharacterCreation.prepare_run_session() returned null"
	if app_state.get("active_session") != session:
		cc_scene.queue_free()
		return "prepare_run_session() did not store session in AppState.active_session"
	if int(session.get_world_seed()) != 77777:
		cc_scene.queue_free()
		return "Expected session world_seed 77777, got %d" % int(session.get_world_seed())
	var build: Dictionary = session.get_character_build()
	if String(build.get("character_name", "")) != "Aldric" or String(build.get("race_id", "")) != "elf" or String(build.get("class_id", "")) != "executioner" or String(build.get("run_mode", "")) != "permadeath":
		cc_scene.queue_free()
		return "Started session build mismatch: %s" % str(build)

	cc_scene.queue_free()
	await tree.process_frame

	# Verify Main.tscn binds the created session and WorldRenderer uses the Elf race sprite
	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	tree.root.add_child(main_scene)
	await tree.process_frame

	var world_renderer: Node = main_scene.get_node_or_null("%WorldRenderer")
	if world_renderer == null:
		world_renderer = main_scene.find_child("WorldRenderer", true, false)
	if world_renderer == null:
		main_scene.queue_free()
		return "Could not find WorldRenderer in Main scene"
	var rendered_path: String = String(world_renderer.call("get_active_player_sprite_path"))
	if rendered_path != "res://assets/sprites/player_elf.png":
		main_scene.queue_free()
		return "Main scene WorldRenderer did not use Elf sprite, got '%s'" % rendered_path

	main_scene.queue_free()
	await tree.process_frame
	return "OK"
