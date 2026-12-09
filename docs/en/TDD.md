# Technical Design Document (TDD) — Echoes of the Wild

**Version:** v0.3.0  
**Engine & Language:** Godot 4.7.2 Standard (`GL Compatibility`), statically typed GDScript  
**Display:** `1280×720` (`canvas_items` stretch, `Nearest` default texture filter for crisp `32×32` pixel art)

---

## 1. Architecture Overview

The project enforces a strict **Simulation / Presentation Separation**:

- **Headless Simulation Layer (`scripts/sim/`):**
  - `GameSession.gd`: Single facade owning seeded RNG, map grid, entities, player position, vitals (Stamina exhaustion, Hunger starvation, two-tier Encumbrance, 100-turn Camp Mat sleep, soft collapse), progression facade, turn/day clock, and Action/Formula Log. Zero dependency on Godot scene nodes or rendering.
  - `CharacterProgression.gd`: Pure simulation module managing the 6 attributes and 8 skills, Potential multipliers (`20%–300%`), `round(50 * level^1.35)` thresholds, `-15%` level-up Potential decay, and `50%` linked parent attribute XP.
  - `DataRegistry.gd`: Read-only JSON loader reading external content tables from `data/` (`biomes.json`, `tiles.json`, `attributes.json`, `skills.json`, `materials.json`).
  - `OverworldGenerator.gd`: Deterministic seeded `30×30` generator producing two biomes, per-tile elevation, pond, starter homestead clearing, camp mat, Homestead Goat, and dungeon entrance with guaranteed connectivity.
- **Presentation & UI Layer (`scripts/ui/`, `scenes/`):**
  - `AppState.gd` (Autoload): Passes the active `GameSession` between `TitleScreen` and `Main`.
  - `AudioManager.gd` (Autoload): Plays bundled retro WAV SFX and safely no-ops when `DisplayServer.get_name() == "headless"`.
  - `TitleScreen.tscn` / `TitleScreen.gd`: Seed entry, New Game, Continue placeholder, Controls overlay, Quit.
  - `Main.tscn` / `Main.gd` + `WorldRenderer.gd` + `CharacterSheetModal.gd`: Renders the `30×30` tile grid at `32×32` px (`2×` camera zoom), applies atmospheric `CanvasModulate` night tinting, binds keyboard & mouse controls (`WASD`/Arrows, `Space`/`E`, `K`, `R`, `Esc`), renders the `CharacterSheetModal`, and refreshes the color-coded HUD & Action Log.

## 2. Reproducible Asset Pipeline

`tools/generate_assets.py` is a zero-dependency Python 3 script (standard library `struct`, `zlib`, `wave`, `math`) that deterministically generates:
- 12 `32×32` RGBA PNG terrain tiles in `assets/tiles/`
- 2 `32×32` RGBA PNG entity sprites in `assets/sprites/`
- 5 synthesized retro WAV SFX files in `assets/audio/`

## 3. Automated Testing Strategy

Tests target public behavioral seams via Godot's headless CLI (`Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd`):
1. **Simulation Seam (`tests/test_game_session.gd`, `tests/test_progression_vitals.gd`):** Verifies JSON registry loading, deterministic seeded world generation, movement/blocking, turn advancement, 240-turn day/night cycle, attribute/skill XP curves, Potential clamping/decay, linked attribute XP, stamina exhaustion, hunger starvation, two-tier encumbrance, 100-turn camp sleep, and HP=0 soft collapse.
2. **Real Scene Tree Seam (`tests/test_scenes_e2e.gd`):** Instantiates `TitleScreen.tscn` and `Main.tscn` in the real `SceneTree`, verifies UI controls, seed handoff, headless audio no-op, HUD vitals/encumbrance updates, Character Sheet modal (`K` + mouse buttons), Sleep button, live XP formula log, and night tint modulation.
3. **Visual Verification (`tests/capture_screenshots.gd`):** Renders `TitleScreen`, `Main` (Day, HUD Progression/Encumbrance Log, Night), `CharacterSheetModal`, and `InventoryModal` at `1280×720` for pixel-art and layout inspection.

## 5. Inventory, Modular Item Factory & Gathering Architecture (v0.4.0)

- **`ItemFactory.gd`:** Pure `RefCounted` factory reading `item_types.json` (16), `materials.json` (8), `qualities.json` (4), and `ingredients.json` (7) via `DataRegistry`. Assigns deterministic `stack_key` to stackable resources/consumables and monotonic `uid` to unique gear/tools, and provides `format_tooltip(item)`.
- **`InventoryManager.gd`:** Pure `RefCounted` manager storing `_items: Array[Dictionary]` and `_equipment: Dictionary` (`weapon`, `armor`, `accessory`), computing `get_total_weight()`, `get_equipment_bonuses()`, `find_best_tool(tool_kind)` (sorted by hardness → power → durability), `damage_tool(uid, amount)` (removing broken tools at 0 durability), and `to_dict()`/`from_dict()` for persistence.
- **Gathering Pipeline (`GameSession.gd`):** Exposes `chop_tree`, `mine_tile`, `fish_at`, `forage_at`, `milk_goat`, `gather_at`, and context-sensitive `interact()`, plus bump-to-gather integration in `move_player()`. All actions log formula/durability/hardness details and return retro SFX cues (`chop`, `mine`, `fish`, `gather`, `equip`).
- **Automated Verification (`tests/test_inventory_gathering.gd` & `tests/test_scenes_e2e.gd`):** 17 headless tests cover modular item scaling, stacking, encumbrance, equipment slots, auto-best-tool selection, hardness gating, durability exhaustion, fishing, foraging, daily goat milking, and Inventory modal keyboard/mouse flows.

## 6. JSON Persistence & Pause Menu Architecture (v0.9.0)

- **`SaveSystem.gd`:** Pure headless persistence module defining `SAVE_VERSION = 1` and `DEFAULT_SAVE_PATH = "user://savegame.json"`. Provides `write_json_file`, `read_json_file` (using `JSON.new().parse()` for clean error handling), `peek_save_metadata`, `serialize_map`/`deserialize_map`, `serialize_action_log`/`deserialize_action_log`, and `Vector2i <-> [x, y]` helpers.
- **`GameSession.gd` Persistence Facade:** Exposes `to_save_dict()`, `from_save_dict(data)`, `save_to_file(path)`, `load_from_file(path)`, `load_session_from_file(path)`, `has_save_file(path)`, and `delete_save_file(path)`. Syncs active map state into `_maps` prior to serialization and delegates subsystem state to `CharacterProgression`, `InventoryManager`, `FarmingSystem`, and `BuildingSystem` (`to_dict`/`from_dict`), preserving `ItemFactory` UID counters and 64-bit `RNG` state.
- **UI & Input Integration:** `PauseMenuModal.gd` (`Esc` in `Main.tscn`), `F5`/`F9` quick-save/load handlers with HUD toast banners in `Main.gd`, `save.wav` in `AudioManager.gd`, and `TitleScreen.gd`'s `prepare_continue_session()` + `refresh_continue_button()`.
- **Automated Verification (`tests/test_save_load.gd`):** 4 headless tests verify save/load file lifecycle & corrupt JSON resilience, full cross-system round-trip equality across both overworld and dungeon maps, `Main.tscn` Pause Menu + F5/F9 quick-save/load E2E, and `TitleScreen.tscn` Continue E2E (44 total tests passing, 0 failed).
