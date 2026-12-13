# Changelog — Echoes of the Wild

All notable changes to this project are documented here by milestone version.

## [v2.0.0] — Modular HUD, Character Builds, Party Symbiosis, Magic, Economy & Fog of War
### Added
- **Modular HUD & Floating Windows:** 7 draggable, toggleable, lockable **HUD Widgets** (`Vitals`, `Party`, `Hover`, `Minimap`, `World Clock`, `Action Log`, `Hotbar`) persisted via `WidgetLayoutStore`, `WidgetManagerWindow` (`Tab`), and non-blocking **Floating Windows** with formula-free RPG prose.
- **Character Creation, Builds & Permadeath:** `CharacterCreation.tscn` with **5 Races** (`Human`, `Elf`, `Dwarf`, `Beastkin`, `Fairy`), **5 Classes** (`Warrior`, `Rogue`, `Ranger`, `Mage`, `Executioner`), **10 mechanical Feats**, `MP` vital & regen, and `Permadeath` **Run Mode** with run-over epitaph & save deletion.
- **Expanded Combat, Ranged & Magic:** `Dagger`, `Spear` (2-tile reach), `Greataxe`, `Mace`, `Bow` + `Arrows`, `Throwing Knife` with Bresenham LOS & targeting overlay, `Staff` + **4 Spells** (`Arcane Bolt`, `Ember Burst`, `Mend`, `Phase Step`), readable **Spellbooks**, and persistent **Hotbar** pinned spells across save/load.
- **Party, Bond Slots & Companion Gear:** `PartyManager.gd` and `PartyWindow.gd` with 4 recruitable **Companions** (`Loyal Hound`, `Putit Pet`, `Homestead Goat`, `Homestead Chicken`), **Riding** (**Mount**) and **Host** (**Symbiote**, `H` hotkey) **Bond Slots**, 3-slot **Companion Gear**, and daily **Fresh Egg** gathering.
- **Economy, Traveling Merchant & Dismantling:** Weightless **Gold** wallet, scheduled **Traveling Merchant** (`MerchantSystem.gd`, `MerchantWindow.gd`) with rotating 9-item **Merchant Stock** & same-visit **Buyback**, enemy & dungeon chest Gold drops, and **Dismantling** surplus gear into raw materials in `InventoryModal`.
- **Real Fog of War, Dynamic Threats & Fishing Depth:** Three-state **Fog of War** (`Unexplored` / `Shrouded` / `Visible`) across `WorldRenderer`, `MinimapWidget`, and hover tooltips; dynamic **Vision Radius**; **Nocturnal Prowlers** at nightfall/dawn; escalating **Camp Raids** every 3rd night starting Day 3; and rod-scaled **Fishing** with quality catches, sunken Gold/trinkets, and rare **Golden Carp**.
- **Art, Audio & Verification:** `17` hand-crafted `32×32` sprites (`tools/sprites_art.py`), `31` retro WAV SFX including dedicated spell/ranged/party/trade audio, `tools/check.ps1` guardrail (`-Suite`, `-Screenshots`), and **29 automated test suites (146 tests)**.

## [v1.0.0] — Final Release: Full E2E Playthrough, Visual UI Audit & Bilingual Docs
### Added
- Full connected real-scene E2E playthrough suite (`tests/test_full_playthrough_e2e.gd`) registered in `tests/test_runner.gd` verifying the entire v1.0.0 gameplay loop end-to-end (`TitleScreen` → Seeded New Game → Movement & Gathering → Base Building, Chest & Door → Crafting & Equipping → 3-Ingredient Cooking & Eating → Farming, Bed Sleep & Harvest → Dungeon Transition & Solo *Elin* Combat → F5 Save → F9 Reload → `TitleScreen` Continue; **45 passed, 0 failed**).
- Unified 12-screen v1.0.0 visual verification harness (`tests/capture_screenshots.gd`) capturing `TitleScreen`, Overworld Day/Night, Character Sheet, Inventory/Equipment, Crafting, Cooking, Build Menu, Built Base & Farm Preview, Storage Chest, Dungeon Combat + Hover Tooltip, and Pause Menu at `1280×720`.
### Fixed
- Resolved HUD z-order overlap where `AutoCombatPanel` and `HoverTooltipPanel` rendered above open modal dialogs in `Main.gd` by placing them ahead of modal nodes in the `HUD` CanvasLayer.
- Resolved bottom HUD overlap between `BottomLeftHints` QuickBar buttons and `BottomRightLog` Action Log panel in `Main.tscn` and tightened `BuildBanner` spacing so top-center build prompts have clean margins beside `TopRightInfo`.
- Updated `Main.toggle_crafting()` to cancel active build placement and close all other modals consistently.
- Updated release version strings to `v1.0.0` across `project.godot`, `scenes/TitleScreen.tscn`, and `scripts/ui/PauseMenuModal.gd`, and finalized all bilingual English & Dutch school deliverables (`GDD`, `TDD`, `DEVLOG`, `CHECKLIST`, `CHANGELOG`).

## [v0.9.0] — Full JSON Save/Load Persistence & Pause Menu
### Added
- `SaveSystem.gd`: dedicated single-slot JSON persistence module (`user://savegame.json`, with configurable path override for isolated tests) supporting schema versioning (`save_version = 1`), metadata peeking (`peek_save_metadata`), safe JSON validation, and lossless `int`/`float`/`Vector2i` normalization.
- Full `GameSession` serialization (`to_save_dict`, `from_save_dict`, `save_to_file`, `load_from_file`, `load_session_from_file`, `has_save_file`, `delete_save_file`) persisting and restoring every gameplay system: world seed, RNG state, both overworld and dungeon maps (tile edits, depleted trees/ores, explored flags, treasure chest, Homestead Goat, and enemies with HP/AI/status), day/turn counter, player position & active map, vitals & collapse count, 6 attributes + 8 skills (`CharacterProgression.to_dict`/`from_dict`), inventory & equipment slots, growing crops & quality-tiered seeds, placed structures & per-chest storage contents, auto-combat state, ItemFactory UID counter, and the Action Log.
- `PauseMenuModal.gd` (`Esc` key in `Main.tscn`): full keyboard and mouse Pause Menu with `Resume Game`, `Save Game [F5]`, `Load Game [F9]` (disabled when no save exists), inline `Controls` overlay, and `Return to Title Screen`.
- Quick-Save (`F5`) and Quick-Load (`F9`) actions in `project.godot` and `Main.gd` with HUD status toast banners, floating `SAVED!`/`LOADED!` popups, Action Log `[Save]` feedback, and new retro `save.wav` chime SFX in `tools/generate_assets.py` and `AudioManager.gd`.
- Working `Continue` button on `TitleScreen.gd` / `TitleScreen.tscn` showing saved Day/Turn metadata and restoring the saved `GameSession` into `AppState.active_session`.
- Comprehensive TDD test suite `tests/test_save_load.gd` (4 tests: file lifecycle & corrupt JSON handling, full cross-system round-trip equality across overworld & dungeon, Pause Menu + F5/F9 E2E, and Title Screen Continue E2E; full suite 44 passed, 0 failed) and updated bilingual (EN/NL) documentation.

## [v0.8.0] — Persistent Underground Dungeon & Solo Elin Combat
### Added
- `DungeonGenerator.gd`: deterministic seeded `20×20` multi-room underground cavern with `dungeon_stairs_up`, elevated `cavern_ledge` tiles, guaranteed `Iron`, `Silver`, and `Mithril` ore veins, a lootable reward `treasure_chest`, and tougher enemies (`Goblin Raider`, `Cave Golem`). Both overworld and dungeon maps persist explored, depleted, slain, and looted states across seamless stair transitions (`E` / `descend_dungeon` / `ascend_dungeon`).
- `data/enemies.json` loaded by `DataRegistry.gd` and `EnemyAI.gd`: defines `Forest Slime` (`Predator` AI), `Goblin Raider` (`Thief` AI with supply pilfering and wounded/post-theft retreat), and `Cave Golem` (`Warrior` AI with heavy Daze-inflicting blows), plus heightened nighttime overworld aggro range.
- `CombatSystem.gd`: full solo *Elin* combat pipeline implementing tabletop dice damage (`XdY+Z`), To-Hit vs. DV (`80%` dodge cap), PV asymptotic + flat mitigation partially bypassed by weapon `Pen`, post-hit Critical Hits (maximum weapon die roll, `Perception` scaling, `+25%` vs. Dazed, `100%` vs. Asleep), tile elevation Height Adjustment (`Higher Ground` / `Lower Ground` Hit & DV modifiers), Auto-Combat incoming mitigation, and clean `v2.0+` companion extension hooks (`pre_target_selection`, `pre_hit_redirect`, `post_mitigation_absorb`).
- Auto-Combat (`F` hotkey, right-click enemy, or HUD button) with selectable strategy (`Balanced`, `Aggressive`, `Defensive` via `G` / HUD button) and **Stamina Withstand** (survive lethal blows at `1 HP` by spending `15` Stamina).
- Hover tooltips displaying `(Higher Ground)` / `(Lower Ground)` and enemy stats, floating damage/crit/dodge/withstand/loot popups, enemy HP bars in `WorldRenderer.gd`, live `[Combat]` Formula Log entries, 6 dungeon tiles, 3 enemy sprites, and 7 combat/dungeon retro WAV SFX.
- Comprehensive TDD test suite `tests/test_dungeon_combat.gd` (6 behavioral + real-scene E2E tests) and updated bilingual (EN/NL) documentation.

## [v0.7.0] — Base Building, Storage Chests & Bed Sleeping
### Added
- External JSON structure catalog (`data/structures.json`) defining all `10` buildables (`Wood Floor`, `Wood Wall`, `Door`, `Storage Chest`, `Bed`, `Cooking Station`, `Workbench`, `Sawmill`, `Furnace`, `Anvil`) with material costs, layer (`floor` vs. `object`), walkability, interactive behavior, and station IDs, loaded via `DataRegistry.gd`.
- `BuildingSystem.gd`: manages two-layer homestead structures (floors beneath walls/doors/stations), tile eligibility and range validation, door open/close passability toggling, station proximity queries (`has_nearby_station`, `get_nearby_stations`), Bed proximity checks, per-chest `InventoryManager` storage, and JSON serialization (`to_dict`/`from_dict`).
- `GameSession.gd` building facade: `can_place_structure`, `place_structure`, `toggle_door`, `interact_structure`, `deposit_to_chest`, `withdraw_from_chest`, `get_chest_items`, station proximity helpers, and Bed 100-turn sleep recovery integrated with `interact()` and `sleep_at_camp()`.
- `BuildModal.gd` (`B` key / `[B] Build` HUD button) and live keyboard/mouse placement preview mode in `Main.gd` & `WorldRenderer.gd` (green/red ghost highlight + top HUD status banner).
- `ChestModal.gd`: two-column Backpack ↔ Storage Chest deposit/withdraw modal with live Carry Weight and Encumbrance recalculation.
- `11` new `32×32` pixel-art structure tiles (`wood_floor`, `wood_wall`, `door_closed`, `door_open`, `storage_chest`, `bed`, `cooking_station`, `workbench`, `sawmill`, `furnace`, `anvil`) and `3` retro WAV SFX (`build.wav`, `door.wav`, `chest.wav`) in `tools/generate_assets.py` and `AudioManager.gd`.
- Behavioral test suite `tests/test_base_building.gd` (covering all 10 buildables, placement rules, wall/door collision, station proximity, chest transfer & carry weight, bed sleep, serialization, and real-scene Build/Chest modal E2E) and visual capture script `tests/capture_base_building_screenshots.gd`.
- Updated bilingual (EN/NL) school documentation for `v0.7.0`.

## [v0.6.0] — Farming & Improved Seed Breeding
### Added
- External JSON crop table (`data/crops.json`) loaded by `DataRegistry.gd` defining all 3 farmable crops (`Wheat`, `Carrot`, `Berry Bush`) with 4 visual growth stages (`Planted` → `Sprout` → `Growing` → `Mature`), turn/day growth cadence (`1`/`2`/`3` days), base harvest yields, valid fertile soil tiles, and Farming-skill-scaled seed quality breeding parameters.
- Dedicated `FarmingSystem.gd` simulation module with JSON-serializable plot state (`to_dict`/`from_dict`), quality-tiered seed creation (`Normal` → `Fine` → `Superior` → `Masterwork` stored in distinct inventory stacks), turn-based growth progression, and harvest breeding rolls (`base_upgrade_chance + (Farming Lv - 1) * 5%`, capped at `85%`).
- `GameSession.gd` farming facade (`create_seed`, `plant_seed`, `plant_seed_by_crop`, `harvest_crop_at`, `get_crop_at`, `get_crops`, `get_seed_upgrade_chance`), starter seeds in new games, automatic crop growth on turn advancement/collapse, and context-sensitive `E` (`interact()`) harvesting of mature crops granting ingredients + Farming & linked Endurance XP.
- Improved-quality seeds persist their quality tier in inventory and grant `+tier` bonus harvest yield and `+tier*3` ingredient nutrition (plus `+tier*2%` Potential restore) when grown and harvested.
- 12 new `32×32` pixel-art tilled-soil & crop growth-stage tiles (`crop_wheat_0..3.png`, `crop_carrot_0..3.png`, `crop_berry_bush_0..3.png`) in `tools/generate_assets.py`, rendered in `WorldRenderer.gd` with maturity border and quality badge cues, plus `Plant [P]` support in `InventoryModal.gd`.
- Behavioral & scene E2E test suite `tests/test_farming.gd` (6 tests) and visual verification screenshot `farming_homestead.png`.
- Updated bilingual (EN/NL) school documentation for `v0.6.0`.

## [v0.5.0] — Material Crafting, 5 Stations & 3-Ingredient Nutrition Cooking
### Added
- External JSON recipe table (`data/recipes.json`) containing all `15` data-driven recipes spanning all `8` materials (`Wood`–`Mithril`), hand-crafting (`5t`, `3 Sta`), and the 4 crafting stations (`Workbench`, `Sawmill`, `Furnace`, `Anvil`), loaded via `DataRegistry.gd`.
- `CraftingSystem.gd`: pure headless crafting module validating station adjacency (`3×3` neighborhood), material input resolution (including Bronze and Steel alloys), Crafting-skill quality tier rolling (`Normal`, `Fine`, `Superior`, `Masterwork`), and live UI preview tooltips.
- `CookingSystem.gd`: 3-ingredient nutrition cooking module at a `Cooking Station` (`5t`, `2 Sta`) combining `1–3` of the `7` ingredients with Cooking-skill scaling, Cooking + linked Learning XP, and `+10%` to `+30%` Potential restoration.
- `GameSession.gd` crafting, cooking, station proximity (`get_nearby_stations`, `has_nearby_station`, `set_station_at`), and meal consumption (`eat_item`) restoring Hunger, granting summed ingredient attribute XP, restoring attribute & linked-skill Potential, and logging `[Craft]`, `[Cook]`, and `[Eat]` formulas.
- `CraftingModal.gd` (`C` key & `[C] Craft / Cook` HUD button) with Crafting and 3-Slot Cooking tabs, keyboard and mouse controls, material selector, and live preview tooltips; plus `Eat [E]` button in `InventoryModal.gd` and 3 new retro WAV SFX (`craft.wav`, `cook.wav`, `eat.wav`).
- Behavioral & E2E test suite `tests/test_crafting_cooking.gd` (6 new tests; full suite 29 passed, 0 failed) and visual verification captures (`crafting_modal.png`, `cooking_modal.png`).
- Updated bilingual (EN/NL) school documentation for `v0.5.0`.

## [v0.4.0] — Inventory, Equipment Slots, Modular Item Factory & Resource Gathering
### Added
- External JSON tables for `16` base item types (`data/item_types.json`), `4` quality tiers (`data/qualities.json`), `7` ingredients (`data/ingredients.json`), material `min_tool_hardness` gating (`data/materials.json`), and `wild_mushroom` tiles (`data/tiles.json`), loaded via `DataRegistry.gd`.
- `ItemFactory.gd`: modular item generator dynamically computing Power, Dice (`XdY+Z`), DV/PV/Pen, Durability, Weight, Value, and formatted tooltips from `Base Item Type + Material + Quality + Crafting Skill`.
- `InventoryManager.gd`: manages stackable and unique items, per-item weight feeding directly into encumbrance, dropping, explicit `Weapon`, `Armor`, and `Accessory` equipment slots, aggregated combat bonuses, auto-best-tool lookup (`find_best_tool`), and tool durability consumption/breakage (`damage_tool`).
- Resource gathering in `GameSession.gd` (bump or `E` interact): chopping trees (`3t`, `4 Sta`, Woodcutting + Strength XP), mining boulders/ore veins (`3t`, `5 Sta`, Mining + Strength XP, material hardness gating, auto-best-pickaxe), fishing at water tiles (`3t`, `3 Sta`, Fishing + Perception XP), foraging wild forest mushrooms (`1t`, `1 Sta`, Perception XP), and milking the starter Homestead Goat once per day for `Fresh Milk`.
- `InventoryModal.gd` (`I` key and `[I] Inventory` HUD button) with full keyboard & mouse support for Equipment Slots, Backpack list, Item Inspector tooltips, Equip/Unequip, and Drop, plus `[E] Interact / Gather` HUD button.
- New `32×32` `wild_mushroom.png` tile and 5 retro WAV SFX (`chop.wav`, `mine.wav`, `fish.wav`, `gather.wav`, `equip.wav`) in `tools/generate_assets.py` and `AudioManager.gd`.
- Behavioral test suite `tests/test_inventory_gathering.gd`, expanded `tests/test_scenes_e2e.gd` (17 passed, 0 failed), and updated `inventory_equipment.png` screenshot capture.
- Updated bilingual (EN/NL) school documentation for `v0.4.0`.

## [v0.3.0] — Character Progression, Survival Vitals & Character Sheet
### Added
- `CharacterProgression.gd` simulation module implementing all 6 attributes and 8 skills starting at Level 1 with `100%` Potential (clamped `20%–300%`), `base_xp * (potential / 100.0)` XP gain, `round(50 * level^1.35)` level thresholds, `-15%` Potential decay on level-up (floor `20%`), and `50%` linked XP to each skill's parent attribute.
- Survival vitals mechanics in `GameSession.gd`: Stamina exhaustion blocking movement and physical actions, Hunger drain & starvation HP loss blocking passive recovery, dynamic carry capacity (`15 + Strength * 2` kg) with two-tier encumbrance (`100%–150%` `+2` stamina cost, `>150%` blocks movement), `100`-turn Starter Camp Mat sleep (`R`), and forgiving soft roguelike collapse on HP=0 (wake at Homestead Camp next morning at `50%` HP/Stamina with all progress preserved).
- `CharacterSheetModal.gd` (`K` key and clickable `[K] Character Sheet` HUD button) showing all 6 attributes, 8 skills, XP progress bars, color-coded Potential %, carry capacity formula, and vitals summary, plus clickable `[R] Sleep at Camp (100t)` HUD button and color-coded live XP/Potential formula breakdowns in the Action Log.
- Behavioral test suite `tests/test_progression_vitals.gd`, expanded `tests/test_scenes_e2e.gd`, and updated visual verification captures (`character_sheet.png`, `hud_progression_log.png`).
- Updated bilingual (EN/NL) school documentation for `v0.3.0`.

## [v0.2.0] — Walking Skeleton: Title Screen & Seeded Overworld
### Added
- `GameSession` headless simulation facade and `OverworldGenerator` deterministic `30×30` two-biome world generator (Lush Meadow & Forest + Rocky Highlands with per-tile elevation, water pond, starter Camp Mat, Homestead Goat, and Dungeon Entrance).
- `TitleScreen.tscn` with optional World Seed input, New Game, disabled Continue placeholder, Controls overlay, and Quit.
- `Main.tscn` and `WorldRenderer.gd` rendering crisp `32×32` pixel art with `Camera2D`, `240`-turn Day/Night cycle (`0–159` Day, `160–239` Night), atmospheric `CanvasModulate` night tinting, and HUD (Vitals, Day/Turn/Time/Biome, Quick-Key Hints, Scrollable Action Log).
- Headless automated test suite (`tests/test_runner.gd`, `tests/test_game_session.gd`, `tests/test_scenes_e2e.gd`) and visual screenshot capture harness (`tests/capture_screenshots.gd`).
- Initial bilingual (English & Dutch) school documentation (`GDD`, `TDD`, `DEVLOG`, `CHECKLIST`, `CHANGELOG`).

## [v0.1.0] — Project Setup, JSON Registry & Asset Pipeline
### Added
- Godot 4.7.2 project configuration (`project.godot`) at `1280×720` with `Nearest` texture filtering and roguelike input map (`WASD`/Arrows, `Space`/`E`, `Esc`).
- Zero-dependency Python asset generator (`tools/generate_assets.py`) producing `32×32` pixel-art tiles, sprites, and retro WAV SFX.
- External JSON data tables (`data/biomes.json`, `data/tiles.json`, `data/attributes.json`, `data/skills.json`, `data/materials.json`) and `DataRegistry.gd`.
- Headless-safe `AudioManager.gd` and `AppState.gd` autoloads.
