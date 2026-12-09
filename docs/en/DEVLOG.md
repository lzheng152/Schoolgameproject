# Development Log — Echoes of the Wild

## Milestone v0.1.0 – v0.2.0: Walking Skeleton (Ticket #2)

### Goals
- Stand up a runnable Godot 4.7.2 project (`1280×720`, crisp `32×32` pixel art, retro WAV SFX).
- Implement the data-driven JSON registry (`DataRegistry`) and headless simulation facade (`GameSession`).
- Build the Title Screen and deterministically seeded `30×30` two-biome Overworld with movement, waiting, `240`-turn day/night cycle, night tinting, and HUD.
- Establish the automated headless test runner and bilingual school documentation.

### Key Engineering Decisions & Lessons
- **Preloaded Simulation Dependencies:** In headless Godot runs on a fresh checkout (before `.godot/` caches `class_name` globals), preloading sibling scripts (`const DataRegistryScript := preload(...)`) guarantees reliable execution without editor pre-warming.
- **Explicit Test Pass Sentinel:** `tests/test_runner.gd` requires each test method to return `"OK"` so any runtime exception returning `null` is caught immediately as a failure rather than a false positive.
- **Texture Loading Resilience:** `WorldRenderer` loads textures via `ResourceLoader` with an `Image.load_from_file` fallback so newly generated PNGs render crisply even before editor import runs.
- **Visual Verification:** Captured `1280×720` rendered screenshots of Title Screen, Overworld (Day), and Overworld (Night) to confirm crisp pixel scaling, HUD legibility, and atmospheric night tinting.

### Next Milestone
- Ticket #4 (`v0.4.0`): Resource Gathering, Inventory & Equipment.

---

## Milestone v0.3.0: Character Progression, Survival Vitals & Character Sheet (Ticket #3)

### Goals
- Implement the 6 attributes and 8 skills with `Elin`-style Potential multipliers (`20%–300%`), `round(50 * level^1.35)` level thresholds, `-15%` Potential decay on level-up, and `50%` linked XP to parent attributes.
- Enforce survival vitals rules: Stamina exhaustion blocking physical actions, Hunger starvation HP drain & blocked passive recovery, dynamic two-tier Encumbrance (`15 + Strength * 2` kg), 100-turn Camp Mat sleep, and forgiving soft roguelike collapse on HP = 0.
- Build the Character Sheet modal (`K`) with keyboard and mouse support and live XP/Potential formula breakdowns in the HUD Action Log.

### Key Engineering Decisions & Lessons
- **Dedicated Pure Progression Module (`CharacterProgression.gd`):** Isolating attribute/skill state and XP/Potential math inside `CharacterProgression` keeps `GameSession` focused on orchestration and makes future persistence (`v1.0`) and meal Potential boosts (`v0.6`) straightforward.
- **Fractional Hunger Accumulator:** Tracking `_hunger_exact: float` at `0.25`/turn ensures 240-turn day/night cycles drain hunger smoothly without rounding errors, while `int(ceil(_hunger_exact))` guarantees starvation triggers strictly at `0` Hunger.
- **Dynamic Modal Node Ownership:** Setting `owner = self` before `unique_name_in_owner = true` on procedurally constructed modal buttons ensures clean `%NodeName` lookup in Godot 4.
- **Visual Verification:** Captured `character_sheet.png` and `hud_progression_log.png` at `1280×720` to confirm zero overlap, clear Potential color-coding, and readable live formula breakdowns.

---

## Milestone v0.4.0: Inventory, Equipment Slots, Modular Item Factory & Resource Gathering (Ticket #4)

### Goals
- Build a clean, extensible data-driven Modular Item Factory (`16` base types × `8` materials × `4` quality tiers + `7` ingredients) and Inventory/Equipment system (`Weapon`, `Armor`, `Accessory`) that Tickets #5–#8 can build on directly.
- Implement all gathering loops: Woodcutting (chopping trees), Mining (boulders & ore veins with material hardness gating, auto-best-tool selection, and durability exhaustion), Fishing (water tiles → Perception), Wild Mushroom foraging, and daily Homestead Goat milking.
- Deliver the Inventory & Equipment modal (`I`) with full keyboard and mouse interaction plus gathering retro WAV SFX.

### Key Engineering Decisions & Lessons
- **Serializable, Self-Contained Modules (`ItemFactory.gd` & `InventoryManager.gd`):** Separating item generation and inventory/equipment state into dedicated `RefCounted` modules with `to_dict()`/`from_dict()` support gives Crafting (`v0.5`), Cooking/Farming (`v0.6`), Chests (`v0.7`), Combat (`v0.8`), and Persistence (`v1.0`) a clean, stable API.
- **Data-Driven Material Hardness Progression:** Adding `min_tool_hardness` to `data/materials.json` ensures every material tier unlocks the next cleanly (`Wood` mines `Stone`, `Stone` mines `Copper`, `Copper` mines `Iron`, `Iron` mines `Silver`, `Steel/Silver` mines `Mithril`) without hardcoded switch statements.
- **Context-Sensitive Interact (`E`) vs. Wait (`Space`):** Separating `E` (`interact()`) from `Space` (`wait_turn()`) lets players seamlessly milk the Homestead Goat, forage mushrooms, or gather adjacent nodes with one key while preserving pure turn-waiting and bump-to-gather ergonomics.
- **Visual Verification:** Captured `inventory_equipment.png` and updated `overworld_day.png` at `1280×720` confirming crisp wild mushroom sprites, 3-column Inventory/Equipment modal layout, and live encumbrance updates.

---

## Milestone v0.5.0: Material Crafting, 5 Stations & 3-Ingredient Nutrition Cooking (Ticket #5)

### Goals
- Deliver all 15 data-driven material recipes across hand-crafting and the 4 crafting stations (`Workbench`, `Sawmill`, `Furnace`, `Anvil`) with Crafting-skill quality rolling (`Normal`–`Masterwork`).
- Deliver 3-ingredient nutrition cooking at a `Cooking Station` (`5` turns, `2` stamina) and meal consumption restoring Hunger, summed attribute XP, and `+10%`–`+30%` attribute & linked-skill Potential.
- Build the keyboard + mouse Crafting & Cooking modal (`C`) with live preview tooltips, plus `Eat [E]` in Inventory and retro WAV SFX.

### Key Engineering Decisions & Lessons
- **Forward-Compatible Station Proximity (`get_nearby_stations`):** Checking `station_id`, `building_id`, `tile_id`, and adjacent entities within the `3×3` neighborhood allows Ticket #5 crafting/cooking to interoperate seamlessly with Ticket #7 base building without coupling data structures.
- **Typed-Array Facade Resilience:** Accepting `Array` at the `GameSession.cook_meal()` / `preview_cook()` boundary and normalizing to `Array[String]` prevents GDScript strict-array errors when callers pass inline literals.
- **Visual Verification:** Captured `crafting_modal.png` and `cooking_modal.png` at `1280×720` confirming crisp typography, station readiness indicators, quality chance breakdown, and 3-slot cooking preview.

---

## Milestone v0.6.0: Farming & Improved Seed Breeding (Ticket #6)

### Goals
- Deliver a complete data-driven farming loop for `Wheat` (1 day), `Carrot` (2 days), and `Berry Bush` (3 days) defined in `data/crops.json`.
- Enable planting seeds on valid fertile soil tiles, multi-day visual growth stage progression, mature harvesting for Cooking ingredients + Farming & Endurance XP, and Farming-skill-scaled seed quality breeding (`Normal` → `Fine` → `Superior` → `Masterwork`).
- Ensure improved seeds persist their quality tier in inventory and deliver measurably better harvest yield and nutrition when grown.

### Key Engineering Decisions & Lessons
- **Isolated `FarmingSystem.gd` Module:** Encapsulating plot storage, growth advancement, and seed breeding math in `FarmingSystem.gd` keeps `GameSession.gd` changes minimal and provides clean `to_dict()`/`from_dict()` hooks for `v1.0` JSON persistence.
- **Quality-Tiered Seed Stacking:** Leveraging `ItemFactory`'s `stack_key = "seed::quality:crop_id"` ensures Normal, Fine, Superior, and Masterwork seeds stack cleanly without colliding and preserve their `quality_tier`, `yield_bonus`, and `nutrition_bonus` metadata in inventory.
- **Visual Clarity:** Added 12 `32×32` furrowed-soil crop stage sprites to `tools/generate_assets.py` plus maturity border highlights and quality corner badges in `WorldRenderer.gd`, verified via `farming_homestead.png`.

---

## Milestone v0.7.0: Base Building, Storage Chests & Bed Sleeping (Ticket #7)

### Goals
- Deliver end-to-end homestead construction with all 10 data-driven buildables in `data/structures.json`, keyboard & mouse placement previews (`B`), interactive structures (Doors, Storage Chests, Beds), and station proximity checks for Crafting & Cooking.

### Key Engineering Decisions & Lessons
- **Two-Layer Structure Model (`BuildingSystem.gd`):** Separating placed structures into `_floors` (`Wood Floor`) and `_objects` (`Wood Wall`, `Door`, `Storage Chest`, `Bed`, and 5 crafting/cooking stations) lets players lay wooden cabin floors beneath walls, doors, furniture, and stations while preserving clean collision and serialization (`to_dict`/`from_dict`).
- **Per-Chest `InventoryManager` Instances:** Reusing `InventoryManager` inside each placed Storage Chest guarantees identical stacking, weight calculation, and JSON serialization fidelity when transferring items between Backpack and Chest.
- **Unified Sleep Spot Detection:** Updating `GameSession.sleep_at_camp()` to check `is_near_sleep_spot()` (Starter Camp Mat or any placed Bed) keeps the `R` hotkey, HUD `[R] Sleep` button, and `E` Bed interaction consistent while delivering full 100-turn sleep recovery.
- **Visual Verification:** Captured `build_menu.png`, `built_base_preview.png`, and `chest_modal.png` at `1280×720` confirming crisp 32×32 structure sprites, green placement preview highlights, and live carry-weight recalculation in the Chest modal.

---

## Milestone v0.8.0: Persistent Underground Dungeon & Solo Elin Combat (Ticket #8)

### Goals
- Build a deterministic `20×20` multi-room underground cavern dungeon (`DungeonGenerator.gd`) with Iron/Silver/Mithril veins, elevated ledges, enemies, and a reward treasure chest, preserving full state on both maps across transitions.
- Deliver the complete solo *Elin* combat pipeline (`CombatSystem.gd`), three JSON-driven enemy archetypes (`data/enemies.json`, `EnemyAI.gd`), tile elevation Height Adjustment with hover tooltips, Auto-Combat with Stamina Withstand, floating combat popups, loot drops, and live Formula Log entries while reserving clean `v2.0+` companion hooks.

### Key Engineering Decisions & Lessons
- **Pure Combat & AI Modules (`CombatSystem.gd`, `EnemyAI.gd`):** Keeping combat math and AI decisions stateless and RNG-injected made every *Elin* formula (80% DV cap, asymptotic+flat PV with Pen bypass, post-hit max-die crits, elevation modifiers, and companion hook stages) directly testable with deterministic unit and behavioral assertions.
- **Persistent Multi-Map Dictionary in `GameSession`:** Storing `_maps["overworld"]` and `_maps["dungeon"]` as full map records allows seamless stair transitions and guarantees depleted ore veins, slain enemies, explored tiles, and looted chests persist across visits — and ensures collapse in the dungeon safely returns the player to the overworld Homestead Camp.
- **Additive HUD Controls for Parallel Merge Hygiene:** Constructing the Auto-Combat buttons and Hover Tooltip panel cleanly in `Main.gd` avoided invasive `.tscn` diffs while delivering full keyboard (`F`/`G`) and mouse (right-click enemy, hover tile) ergonomics.

---

## Milestone v0.9.0: Full JSON Save/Load Persistence & Pause Menu (Ticket #9)

### Goals
- Deliver complete single-slot JSON save/load persistence (`user://savegame.json` with configurable test path) preserving every simulation system across both the overworld and underground dungeon maps with exact fidelity.
- Build the `Esc` Pause Menu (`PauseMenuModal.gd`) with Resume, Save Game (`F5`), Load Game (`F9`), Controls overlay, and Return to Title Screen, plus a working `Continue` button on `TitleScreen.tscn`.

### Key Engineering Decisions & Lessons
- **Type-Safe JSON Round-Trip Normalization (`SaveSystem.gd`):** Godot's `JSON` parser deserializes all JSON numbers as `float` and does not natively represent `Vector2i`. Centralizing `Vector2i <-> [x, y]` conversion and integer-field normalization across `SaveSystem`, `CharacterProgression`, `InventoryManager`, and `FarmingSystem` guarantees that loaded state matches live state cleanly, while storing `RandomNumberGenerator.state` as a string avoids 64-bit IEEE-754 precision loss.
- **Quiet Error Handling with `JSON.new()`:** Using an explicit `JSON.new().parse()` instance instead of `JSON.parse_string()` allows corrupt save files to fail gracefully (`ok: false, reason: "invalid_json"`) without emitting noisy engine `ERROR:` lines to stderr.
- **Isolated Save Paths in Tests:** Exposing `set_save_file_path()` on `Main` and `TitleScreen` and an optional `path` parameter on `GameSession` persistence methods keeps automated E2E tests completely isolated from the player's `user://savegame.json`.

---

## Milestone v1.0.0: Full E2E Playthrough, Visual UI Audit & Release Polish (Ticket #10)

### Goals
- Verify every interconnected gameplay system in a single continuous real-scene headless E2E playthrough from `TitleScreen` to Dungeon Combat, Save/Reload, and `TitleScreen` Continue.
- Visually audit all 12 live rendered `1280×720` screens and modals to eliminate any UI overlap, z-order bugs, or clipping.
- Finalize `v1.0.0` version labels and all bilingual English & Dutch school deliverables (`GDD`, `TDD`, `DEVLOG`, `CHECKLIST`, `CHANGELOG`).

### Key Engineering Decisions & Lessons
- **Connected Real-Scene Playthrough (`tests/test_full_playthrough_e2e.gd`):** Running a single continuous session across all systems surfaced real cross-system interactions (such as carrying bulk construction materials triggering Overburdened until deposited in the newly built Storage Chest, and material hardness gating on Highland ore veins vs. rock outcrops).
- **High-Value Visual Screenshot Audit:** Capturing and inspecting all 12 screens via `tests/capture_screenshots.gd` immediately caught three subtle layout issues that headless unit tests alone could not see: (1) dynamically added `AutoCombatPanel` drawing on top of open modals, (2) the 6-button QuickBar colliding with the Action Log panel at `1280×720`, and (3) `BuildBanner` touching `TopRightInfo`. Fixing all three and re-auditing confirmed zero overlap across every screen.
- **Final Release Verification:** All **10** test suites (**45** tests) pass with 0 failures and 0 errors, and all 42 tiles, 5 sprites, 23 retro SFX, 12 JSON tables, 14 simulation modules, 11 UI modules, and bilingual docs are in sync for `v1.0.0`.
