# Technical Design Document (TDD) — Echoes of the Wild

**Version:** v1.0.0 (Final Release)  
**Engine & Language:** Godot 4.7.2 Standard (`GL Compatibility`), statically typed GDScript  
**Display:** `1280×720` (`canvas_items` stretch, `Nearest` default texture filter for crisp `32×32` pixel art)

---

## 1. Architecture Overview

The project enforces a strict **Simulation / Presentation Separation**:

### Headless Simulation Layer (`scripts/sim/` — 14 modules)
Zero dependency on Godot scene nodes, rendering, or audio:
- `GameSession.gd`: Single public facade owning seeded RNG, persistent overworld & dungeon maps (`_maps`), player state, turn/day clock, vitals, Action/Formula Log, floating popup queue, and delegating to specialized pure modules.
- `DataRegistry.gd`: Read-only loader reading all **12 external JSON tables** from `data/` (`attributes`, `biomes`, `crops`, `enemies`, `ingredients`, `item_types`, `materials`, `qualities`, `recipes`, `skills`, `structures`, `tiles`).
- `OverworldGenerator.gd`: Deterministic seeded `30×30` two-biome generator (Lush Meadow & Forest + elevated Rocky Highlands, pond, homestead clearing, Camp Mat, Homestead Goat, Dungeon Entrance).
- `DungeonGenerator.gd`: Deterministic seeded `20×20` multi-room underground cavern generator (stairs up, elevated ledges, Iron/Silver/Mithril ore veins, reward chest, enemies).
- `CharacterProgression.gd`: 6 attributes & 8 skills, Potential multipliers (`20%–300%`), `round(50 * level^1.35)` curves, `-15%` level-up decay, `50%` linked parent XP, and `to_dict`/`from_dict`.
- `ItemFactory.gd`: Modular item generator combining 16 base item types × 8 materials × 4 quality tiers + 7 ingredients, monotonic UIDs, deterministic `stack_key`, and formatted tooltips.
- `InventoryManager.gd`: Stackable & unique items, per-item weight, `Weapon`/`Armor`/`Accessory` slots, combat bonus aggregation, auto-best-tool lookup, durability/breakage, and `to_dict`/`from_dict`.
- `CraftingSystem.gd`: 15 data-driven recipes, `3×3` station proximity validation, alloy inputs, Crafting-skill quality rolling, and UI previews.
- `CookingSystem.gd`: 3-ingredient nutrition cooking, Cooking-skill scaling, Attribute XP & Potential restoration math.
- `FarmingSystem.gd`: Multi-day crop growth plots, soil validation, quality-tiered seed breeding, and `to_dict`/`from_dict`.
- `BuildingSystem.gd`: Two-layer homestead structures (`_floors` + `_objects`), collision/door toggling, station & bed proximity queries, per-chest `InventoryManager` instances, and `to_dict`/`from_dict`.
- `CombatSystem.gd`: Solo *Elin* combat math (dice `XdY+Z`, DV `80%` cap, asymptotic + flat PV with Pen, post-hit crits, elevation Height Adjustment, Auto-Combat mitigation, Stamina Withstand, and `v2.0+` companion hooks).
- `EnemyAI.gd`: Stateless RNG-injected AI behaviors (`Predator`, `Thief`, `Warrior`) with nocturnal aggro scaling.
- `SaveSystem.gd`: Schema-versioned (`SAVE_VERSION = 1`) single-slot JSON persistence (`user://savegame.json` + test path override), safe `JSON.new().parse()` error handling, metadata peeking, and lossless `Vector2i`/`int`/`RNG` serialization.

### Presentation & UI Layer (`scripts/ui/` — 11 modules, `scenes/` — 2 scenes)
- `AppState.gd` (Autoload): Hands off the active `GameSession` between `TitleScreen` and `Main`.
- `AudioManager.gd` (Autoload): Plays bundled retro WAV SFX and safely no-ops in headless mode (`DisplayServer.get_name() == "headless"`).
- `TitleScreen.tscn` / `TitleScreen.gd`: Seed input, New Game, metadata-aware Continue, Controls overlay, Quit.
- `Main.tscn` / `Main.gd` + `WorldRenderer.gd`: `32×32` tile/sprite/structure/crop renderer with `2×` camera zoom, `CanvasModulate` day/night/dungeon tinting, enemy HP bars, floating combat/save popups, hover tooltips, HUD vitals & Action/Formula Log, keyboard + mouse input dispatch, and `F5`/`F9` quick-save/load toasts.
- Modal Controllers: `CharacterSheetModal.gd` (`K`), `InventoryModal.gd` (`I`), `CraftingModal.gd` (`C`), `BuildModal.gd` (`B`), `ChestModal.gd`, and `PauseMenuModal.gd` (`Esc`).

## 2. Reproducible Asset Pipeline

`tools/generate_assets.py` is a zero-dependency Python 3 script (standard library `struct`, `zlib`, `wave`, `math`) that deterministically generates all game assets:
- **42** `32×32` RGBA PNG terrain, crop, structure, and dungeon tiles in `assets/tiles/`
- **5** `32×32` RGBA PNG entity sprites in `assets/sprites/` (`player`, `homestead_goat`, `forest_slime`, `goblin_raider`, `cave_golem`)
- **23** synthesized retro WAV SFX files in `assets/audio/`

## 3. Automated Testing & Visual Audit Strategy

All tests target public behavioral seams via Godot's headless CLI:
```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd
```
1. **Unit & Simulation Facade Suites (8 suites, 40 tests):**
   - `test_game_session.gd` (3): Registry, seeded overworld, movement/blocking, 240-turn cycle.
   - `test_progression_vitals.gd` (5): Attributes/skills, Potential decay/clamping, exhaustion/starvation, two-tier encumbrance, camp sleep & soft collapse.
   - `test_inventory_gathering.gd` (5): Modular ItemFactory, stacking/equipment, chopping, mining hardness gating, fishing/foraging/goat milking.
   - `test_crafting_cooking.gd` (6): 15 recipes, station proximity, quality scaling, 3-ingredient cooking, eating meals, CraftingModal E2E.
   - `test_farming.gd` (6): Crop registry, planting/growth, harvesting XP, seed quality breeding, persistent quality yield/nutrition bonuses, scene E2E.
   - `test_base_building.gd` (5): 10 buildables, wall/door collision, station proximity, storage chest & bed sleep + serialization, Build/Chest UI E2E.
   - `test_dungeon_combat.gd` (6): 20×20 dungeon gen, *Elin* combat formulas & companion hooks, 3 enemy AIs, persistent transitions, Auto-Combat & Withstand, scene E2E.
   - `test_save_load.gd` (4): Save lifecycle & corrupt JSON safety, full cross-system round-trip, Pause Menu & F5/F9 E2E, Title Screen Continue E2E.
2. **Real Scene Tree & Full Playthrough E2E Suites (2 suites, 5 tests):**
   - `test_scenes_e2e.gd` (4): TitleScreen, Main HUD & night tint, CharacterSheet, Inventory & gathering.
   - `test_full_playthrough_e2e.gd` (1): Complete connected v1.0.0 playthrough from `TitleScreen` → Seeded New Game → Movement & Gathering → Base Building, Chest Deposit/Withdraw & Door Toggle → Crafting & Equipping → 3-Ingredient Cooking & Eating → Farming, Bed Sleep & Harvest → Dungeon Transition & Solo *Elin* Combat (Tooltip + Auto-Combat) → Character Sheet → F5 Save → F9 Reload → `TitleScreen` Continue.
3. **Visual Verification Harness (`tests/capture_screenshots.gd`):** Captures 12 rendered `1280×720` PNG screenshots covering every game screen and modal for layout, z-order, scaling, and legibility inspection.
