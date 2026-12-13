extends SceneTree

## Headless automated test runner for Echoes of the Wild.
## Run: Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd

const SUITE_PATHS: Array[String] = [
	"res://tests/test_game_session.gd",
	"res://tests/test_progression_vitals.gd",
	"res://tests/test_inventory_gathering.gd",
	"res://tests/test_crafting_cooking.gd",
	"res://tests/test_farming.gd",
	"res://tests/test_base_building.gd",
	"res://tests/test_dungeon_combat.gd",
	"res://tests/test_save_load.gd",
	"res://tests/test_scenes_e2e.gd",
	"res://tests/test_full_playthrough_e2e.gd",
	"res://tests/test_ui_widgets.gd",
	"res://tests/test_formula_free_prose.gd",
	"res://tests/test_hud_layout.gd",
	"res://tests/test_floating_char_inv.gd",
	"res://tests/test_floating_craft_build_pause.gd",
	"res://tests/test_sprites_and_roster.gd",
	"res://tests/test_party_companions.gd",
	"res://tests/test_character_builds.gd",
	"res://tests/test_character_creation_and_sprites.gd",
	"res://tests/test_feats_enforcement.gd",
	"res://tests/test_melee_weapons.gd",
	"res://tests/test_ranged_combat.gd",
	"res://tests/test_permadeath_run_over.gd",
	"res://tests/test_magic_spells.gd",
	"res://tests/test_review_fixes.gd",
	"res://tests/test_economy_merchant.gd",
	"res://tests/test_host_and_companion_gear.gd",
	"res://tests/test_fog_and_threats.gd",
	"res://tests/test_data_integrity.gd",
	"res://tests/test_multi_floor_dungeon.gd",
	"res://tests/test_depth_escalation.gd",
	"res://tests/test_boss_and_telegraphs.gd",
	"res://tests/test_boss_rewards.gd",
	"res://tests/test_multi_floor_boss_e2e.gd",
]


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var suite_filter: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--suite="):
			suite_filter = arg.substr("--suite=".length()).strip_edges().to_lower()

	var total_passed: int = 0
	var total_failed: int = 0
	var failures: Array[String] = []
	var suites_run: int = 0

	for path: String in SUITE_PATHS:
		if not suite_filter.is_empty() and not path.to_lower().contains(suite_filter):
			continue
		suites_run += 1
		var script_res: Resource = load(path)
		if script_res == null or not (script_res is GDScript) or not (script_res as GDScript).can_instantiate():
			total_failed += 1
			failures.append("Failed to load test suite: %s" % path)
			continue

		var suite: Object = script_res.new()
		var test_methods: Array[String] = []
		for m: Dictionary in suite.get_method_list():
			var mname: String = m["name"]
			if mname.begins_with("test_"):
				test_methods.append(mname)
		test_methods.sort()

		print("=== Suite: %s (%d tests) ===" % [path, test_methods.size()])
		for method_name: String in test_methods:
			var raw_result: Variant = await suite.call(method_name, self)
			if raw_result is String and (raw_result as String) == "OK":
				total_passed += 1
				print("  [PASS] %s" % method_name)
			else:
				total_failed += 1
				var err_msg: String = String(raw_result) if raw_result is String else "Test crashed or returned non-String (%s)" % str(raw_result)
				var full_msg: String = "%s::%s -> %s" % [path, method_name, err_msg]
				failures.append(full_msg)
				print("  [FAIL] %s: %s" % [method_name, err_msg])

	if not suite_filter.is_empty() and suites_run == 0:
		printerr("FAILURE: No test suite matched --suite=%s" % suite_filter)
		quit(1)
		return
	print("\n=== Test Summary: %d passed, %d failed ===" % [total_passed, total_failed])
	if total_failed > 0:
		for f: String in failures:
			printerr("FAILURE: %s" % f)
		quit(1)
	else:
		quit(0)
