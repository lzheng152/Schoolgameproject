extends RefCounted

## Verifies the 11 Elin-inspired 32x32 entity sprites, expanded enemy roster,
## and friendly homestead animal/companion NPC interactions.

const GameSessionScript := preload("res://scripts/sim/GameSession.gd")
const DungeonGeneratorScript := preload("res://scripts/sim/DungeonGenerator.gd")

const EXPECTED_SPRITES: Array[String] = [
	"res://assets/sprites/player.png",
	"res://assets/sprites/forest_slime.png",
	"res://assets/sprites/goblin_raider.png",
	"res://assets/sprites/cave_golem.png",
	"res://assets/sprites/wild_wolf.png",
	"res://assets/sprites/cave_bat.png",
	"res://assets/sprites/dungeon_skeleton.png",
	"res://assets/sprites/homestead_goat.png",
	"res://assets/sprites/homestead_chicken.png",
	"res://assets/sprites/loyal_hound.png",
	"res://assets/sprites/putit_pet.png",
]


func test_01_all_11_entity_sprites_exist_and_are_32x32(_tree: SceneTree) -> String:
	for res_path: String in EXPECTED_SPRITES:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if not FileAccess.file_exists(abs_path):
			return "Missing sprite file on disk: %s" % res_path
		var img: Image = Image.load_from_file(abs_path)
		if img == null or img.is_empty():
			return "Failed to decode sprite PNG: %s" % res_path
		if img.get_width() != 32 or img.get_height() != 32:
			return "Sprite %s must be 32x32, got %dx%d" % [res_path, img.get_width(), img.get_height()]
	return "OK"


func test_02_expanded_monster_roster_and_spawners(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var reg: Object = session.get_registry()
	var enemies: Dictionary = reg.get_enemies()
	var expected_enemies: Array[String] = [
		"forest_slime",
		"goblin_raider",
		"cave_golem",
		"wild_wolf",
		"cave_bat",
		"dungeon_skeleton",
	]
	for eid: String in expected_enemies:
		if not enemies.has(eid):
			return "Enemy '%s' missing from data/enemies.json" % eid
		var spath: String = String((enemies[eid] as Dictionary).get("sprite", ""))
		if not EXPECTED_SPRITES.has(spath):
			return "Enemy '%s' has unexpected sprite path '%s'" % [eid, spath]

	# Overworld should spawn a Wild Wolf in meadow_forest
	var found_wolf: bool = false
	for ent: Dictionary in session.get_entities():
		if String(ent.get("enemy_id", "")) == "wild_wolf":
			found_wolf = true
			break
	if not found_wolf:
		return "Expected at least one Wild Wolf spawned in the overworld"

	# Dungeon should include Cave Bat and Dungeon Skeleton alongside classics
	var dungeon_data: Dictionary = DungeonGeneratorScript.generate(12345, reg)
	var dungeon_ids: Dictionary = {}
	for ent: Dictionary in dungeon_data.get("entities", []):
		if String(ent.get("kind", "")) == "enemy":
			dungeon_ids[String(ent.get("enemy_id", ""))] = true
	for required_id: String in ["cave_bat", "dungeon_skeleton", "goblin_raider", "cave_golem"]:
		if not dungeon_ids.has(required_id):
			return "Expected '%s' spawned in dungeon, found %s" % [required_id, str(dungeon_ids.keys())]
	return "OK"


func test_03_homestead_animals_and_companions_flavor_interactions(_tree: SceneTree) -> String:
	var session: Object = GameSessionScript.new()
	session.start_new_game(12345)
	var found_npcs: Dictionary = {}
	for ent: Dictionary in session.get_entities():
		var eid: String = String(ent.get("id", ""))
		if eid in ["homestead_goat", "homestead_chicken", "loyal_hound", "putit_pet"]:
			found_npcs[eid] = ent.get("pos", Vector2i.ZERO)
	for req_npc: String in ["homestead_goat", "homestead_chicken", "loyal_hound", "putit_pet"]:
		if not found_npcs.has(req_npc):
			return "Missing homestead NPC '%s' in overworld" % req_npc

	# Walk adjacent to Putit Pet (at +2, +2) and interact via gather_at()
	var putit_pos: Vector2i = found_npcs["putit_pet"] as Vector2i
	session.move_player(Vector2i(1, 0))
	session.move_player(Vector2i(0, 1))
	var res: Dictionary = session.gather_at(putit_pos)
	if not bool(res.get("ok", false)) or String(res.get("action", "")) != "pet_npc":
		return "Expected pet_npc interaction for Putit Pet, got %s" % str(res)
	var logs: Array = session.get_action_log()
	var saw_boing: bool = false
	for entry: Variant in logs:
		if entry is Dictionary and String((entry as Dictionary).get("text", "")).contains("boing"):
			saw_boing = true
			break
	if not saw_boing:
		return "Expected Elin-style flavor message for Putit Pet in Action Log"
	return "OK"
