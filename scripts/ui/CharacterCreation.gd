extends Control

## Character Creation Screen: Name, Seed, Run Mode, Race, and Class selection
## with live sprite preview, Player-Facing Stats, starting gear, and formula-free Feats.

const DataRegistryScript := preload("res://scripts/sim/DataRegistry.gd")
const GameSessionScript := preload("res://scripts/sim/GameSession.gd")

const TITLE_SCENE_PATH: String = "res://scenes/TitleScreen.tscn"
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"

const RACE_ORDER: Array[String] = ["human", "elf", "dwarf", "beastkin", "fairy"]
const CLASS_ORDER: Array[String] = ["warrior", "rogue", "ranger", "mage", "executioner"]
const RANDOM_NAMES: Array[String] = [
	"Alden", "Lyra", "Thorin", "Kaelen", "Sylphie", "Rowan", "Bram", "Elara", "Fenris", "Nyx",
]

var _registry: Object = DataRegistryScript.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _selected_race_id: String = "human"
var _selected_class_id: String = "warrior"
var _selected_run_mode: String = "standard"
var _race_buttons: Dictionary = {}
var _class_buttons: Dictionary = {}
var _sprite_cache: Dictionary = {}

@onready var _name_input: LineEdit = %NameInput
@onready var _seed_input: LineEdit = %SeedInput
@onready var _standard_mode_btn: Button = %StandardModeButton
@onready var _permadeath_mode_btn: Button = %PermadeathModeButton
@onready var _run_mode_desc: Label = %RunModeDescription
@onready var _race_buttons_box: GridContainer = %RaceButtons
@onready var _class_buttons_box: GridContainer = %ClassButtons
@onready var _randomize_btn: Button = %RandomizeButton
@onready var _back_btn: Button = %BackButton
@onready var _start_run_btn: Button = %StartRunButton
@onready var _sprite_preview: TextureRect = %SpritePreview
@onready var _build_title_lbl: Label = %BuildTitleLabel
@onready var _build_lore_lbl: Label = %BuildLoreLabel
@onready var _stats_preview_lbl: Label = %StatsPreviewLabel
@onready var _gear_preview_lbl: Label = %GearPreviewLabel
@onready var _feats_preview_lbl: Label = %FeatsPreviewLabel


func _ready() -> void:
	_registry.load_all()
	_rng.randomize()

	_sprite_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_name_input.text = GameSessionScript.DEFAULT_CHARACTER_NAME

	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null and not String(app_state.get("pending_seed_text")).is_empty():
		_seed_input.text = String(app_state.get("pending_seed_text"))

	_build_selector_buttons()

	_name_input.text_changed.connect(_on_name_changed)
	_standard_mode_btn.pressed.connect(func() -> void: select_run_mode("standard"))
	_permadeath_mode_btn.pressed.connect(func() -> void: select_run_mode("permadeath"))
	_randomize_btn.pressed.connect(_on_randomize_pressed)
	_back_btn.pressed.connect(_on_back_pressed)
	_start_run_btn.pressed.connect(_on_start_run_pressed)

	_refresh_preview()


func _build_selector_buttons() -> void:
	for child: Node in _race_buttons_box.get_children():
		child.queue_free()
	for child: Node in _class_buttons_box.get_children():
		child.queue_free()
	_race_buttons.clear()
	_class_buttons.clear()

	for rid: String in RACE_ORDER:
		var rdef: Dictionary = _registry.get_race(rid)
		var btn: Button = Button.new()
		btn.text = String(rdef.get("display_name", rid.capitalize()))
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(96, 34)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			_play_sfx("ui_click")
			select_race(rid)
		)
		_race_buttons_box.add_child(btn)
		_race_buttons[rid] = btn

	for cid: String in CLASS_ORDER:
		var cdef: Dictionary = _registry.get_class_def(cid)
		var btn: Button = Button.new()
		btn.text = String(cdef.get("display_name", cid.capitalize()))
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(96, 34)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			_play_sfx("ui_click")
			select_class(cid)
		)
		_class_buttons_box.add_child(btn)
		_class_buttons[cid] = btn


func set_character_name(name_text: String) -> void:
	if _name_input != null:
		_name_input.text = name_text
	_refresh_preview()


func set_seed_text(seed_text: String) -> void:
	if _seed_input != null:
		_seed_input.text = seed_text


func select_run_mode(run_mode: String) -> void:
	var norm: String = run_mode.strip_edges().to_lower()
	if norm in GameSessionScript.RUN_MODES:
		_selected_run_mode = norm
	_refresh_preview()


func select_race(race_id: String) -> void:
	var norm: String = race_id.strip_edges().to_lower()
	if not _registry.get_race(norm).is_empty():
		_selected_race_id = norm
	_refresh_preview()


func select_class(class_id: String) -> void:
	var norm: String = class_id.strip_edges().to_lower()
	if not _registry.get_class_def(norm).is_empty():
		_selected_class_id = norm
	_refresh_preview()


func randomize_build() -> void:
	var prev_race: String = _selected_race_id
	var prev_class: String = _selected_class_id
	var next_race: String = RACE_ORDER[_rng.randi_range(0, RACE_ORDER.size() - 1)]
	var next_class: String = CLASS_ORDER[_rng.randi_range(0, CLASS_ORDER.size() - 1)]
	if next_race == prev_race and next_class == prev_class:
		next_race = RACE_ORDER[(RACE_ORDER.find(prev_race) + 1) % RACE_ORDER.size()]
	_selected_race_id = next_race
	_selected_class_id = next_class
	_selected_run_mode = GameSessionScript.RUN_MODES[_rng.randi_range(0, GameSessionScript.RUN_MODES.size() - 1)]
	if _name_input != null:
		_name_input.text = RANDOM_NAMES[_rng.randi_range(0, RANDOM_NAMES.size() - 1)]
	_refresh_preview()


func get_selected_config() -> Dictionary:
	var raw_name: String = _name_input.text.strip_edges() if _name_input != null else ""
	return {
		"character_name": raw_name if not raw_name.is_empty() else GameSessionScript.DEFAULT_CHARACTER_NAME,
		"seed_text": _seed_input.text.strip_edges() if _seed_input != null else "",
		"race_id": _selected_race_id,
		"class_id": _selected_class_id,
		"run_mode": _selected_run_mode,
	}


func get_preview_summary_text() -> String:
	return "%s\n%s\n%s\n%s" % [
		_build_title_lbl.text,
		_stats_preview_lbl.text,
		_gear_preview_lbl.text,
		_feats_preview_lbl.text,
	]


func prepare_run_session() -> Object:
	var cfg: Dictionary = get_selected_config()
	var seed_val: int = GameSessionScript.parse_seed_text(String(cfg.get("seed_text", "")))
	var session: Object = GameSessionScript.new()
	session.start_new_game(seed_val, {
		"character_name": String(cfg["character_name"]),
		"race_id": String(cfg["race_id"]),
		"class_id": String(cfg["class_id"]),
		"run_mode": String(cfg["run_mode"]),
	})
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null:
		app_state.set("active_session", session)
		app_state.set("pending_seed_text", String(cfg.get("seed_text", "")))
	return session


func _refresh_preview() -> void:
	if _build_title_lbl == null:
		return

	_standard_mode_btn.set_pressed_no_signal(_selected_run_mode == "standard")
	_permadeath_mode_btn.set_pressed_no_signal(_selected_run_mode == "permadeath")
	if _selected_run_mode == "permadeath":
		_run_mode_desc.text = "Permadeath: Falling in battle ends the run permanently and clears its save."
	else:
		_run_mode_desc.text = "Standard: Collapsing returns you to camp so your homestead adventure continues."

	for rid: String in _race_buttons.keys():
		(_race_buttons[rid] as Button).set_pressed_no_signal(rid == _selected_race_id)
	for cid: String in _class_buttons.keys():
		(_class_buttons[cid] as Button).set_pressed_no_signal(cid == _selected_class_id)

	var cfg: Dictionary = get_selected_config()
	var preview: Dictionary = GameSessionScript.preview_character_build(cfg)

	var spath: String = String(preview.get("sprite_path", "res://assets/sprites/player.png"))
	_sprite_preview.texture = _load_sprite_texture(spath)

	_build_title_lbl.text = "%s — %s %s (%s)" % [
		String(preview.get("character_name", GameSessionScript.DEFAULT_CHARACTER_NAME)),
		String(preview.get("race_name", "Human")),
		String(preview.get("class_name", "Warrior")),
		String(preview.get("run_mode_name", "Standard")),
	]
	_build_lore_lbl.text = "%s\n%s" % [
		String(preview.get("race_description", "")),
		String(preview.get("class_description", "")),
	]

	var vitals: Dictionary = preview.get("vitals", {}) as Dictionary
	var stat_lines: PackedStringArray = PackedStringArray()
	stat_lines.append("HP: %d   MP: %d   Stamina: %d   Carry Weight: %.1f kg" % [
		int(vitals.get("max_hp", 100)),
		int(vitals.get("max_mp", 30)),
		int(vitals.get("max_stamina", 100)),
		float(vitals.get("max_carry_weight", 17.0)),
	])

	var attrs: Array = preview.get("attributes", []) as Array
	var attr_parts: PackedStringArray = PackedStringArray()
	for avar: Variant in attrs:
		if avar is Dictionary:
			var a: Dictionary = avar as Dictionary
			attr_parts.append("%s Lv.%d (%d%%)" % [
				String(a.get("short_name", String(a.get("display_name", "")).left(3).to_upper())),
				int(a.get("level", 1)),
				int(round(float(a.get("potential", 100.0)))),
			])
	if not attr_parts.is_empty():
		stat_lines.append("Attributes: " + "  ".join(attr_parts))

	var skills: Array = preview.get("skills", []) as Array
	var notable_skills: PackedStringArray = PackedStringArray()
	for svar: Variant in skills:
		if svar is Dictionary:
			var s: Dictionary = svar as Dictionary
			var slv: int = int(s.get("level", 1))
			var spot: int = int(round(float(s.get("potential", 100.0))))
			if slv > 1 or spot != 100:
				notable_skills.append("%s Lv.%d (%d%%)" % [String(s.get("display_name", "")), slv, spot])
	if not notable_skills.is_empty():
		stat_lines.append("Notable Skills: " + ", ".join(notable_skills))
	_stats_preview_lbl.text = "\n".join(stat_lines)

	var gear_entries: Array = preview.get("starting_gear", []) as Array
	var gear_parts: PackedStringArray = PackedStringArray()
	for gvar: Variant in gear_entries:
		if gvar is Dictionary:
			var g: Dictionary = gvar as Dictionary
			var gname: String = String(g.get("display_name", ""))
			var gcnt: int = int(g.get("count", 1))
			var label: String = ("%s x%d" % [gname, gcnt]) if gcnt > 1 else gname
			if bool(g.get("equip", false)):
				label += " (Equipped)"
			gear_parts.append(label)
	var gear_lines: PackedStringArray = PackedStringArray()
	if not gear_parts.is_empty():
		gear_lines.append("Class Kit: " + ", ".join(gear_parts))
	gear_lines.append("Homestead Kit: Wooden Axe, Wooden Pickaxe, Fishing Rod, Starter Seeds")
	var spells: Array = preview.get("starting_spells", []) as Array
	if not spells.is_empty():
		var spell_names: PackedStringArray = PackedStringArray()
		for sp_v: Variant in spells:
			spell_names.append(String(sp_v).replace("_", " ").capitalize())
		gear_lines.append("Starter Spells: " + ", ".join(spell_names))
	_gear_preview_lbl.text = "\n".join(gear_lines)

	var feats: Array = preview.get("feats", []) as Array
	var feat_lines: PackedStringArray = PackedStringArray()
	for fvar: Variant in feats:
		if fvar is Dictionary:
			var f: Dictionary = fvar as Dictionary
			feat_lines.append("• %s — %s" % [
				String(f.get("display_name", "")),
				String(f.get("description", "")),
			])
	_feats_preview_lbl.text = "\n".join(feat_lines)


func _load_sprite_texture(res_path: String) -> Texture2D:
	if _sprite_cache.has(res_path) and _sprite_cache[res_path] != null:
		return _sprite_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_sprite_cache[res_path] = tex
	return tex


func _on_name_changed(_new_text: String) -> void:
	_refresh_preview()


func _on_randomize_pressed() -> void:
	_play_sfx("ui_click")
	randomize_build()


func _on_back_pressed() -> void:
	_play_sfx("ui_click")
	var app_state: Node = get_node_or_null("/root/AppState")
	if app_state != null and _seed_input != null:
		app_state.set("pending_seed_text", _seed_input.text)
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func _on_start_run_pressed() -> void:
	_play_sfx("ui_click")
	prepare_run_session()
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)


func _play_sfx(sfx_name: String) -> void:
	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		audio_mgr.call("play_sfx", sfx_name)
