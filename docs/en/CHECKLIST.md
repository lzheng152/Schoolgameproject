# Project Checklist — Echoes of the Wild

## Milestone v0.1.0 – v0.2.0: Walking Skeleton (Ticket #2)

- [x] Godot 4.7.2 project configured at `1280×720` with crisp `32×32` `Nearest` pixel-art scaling
- [x] Reproducible Python asset generator (`tools/generate_assets.py`) producing 12 tiles, 2 sprites, and 5 retro WAV SFX
- [x] Headless-safe `AudioManager` autoload (no-ops cleanly in headless mode)
- [x] Data-driven JSON registry (`DataRegistry`) loading `biomes`, `tiles`, `attributes`, `skills`, and `materials`
- [x] Headless `GameSession` simulation facade decoupled from Godot UI
- [x] Title Screen with New Game (optional world seed), Continue (disabled placeholder), Controls overlay, and Quit
- [x] Deterministic seeded `30×30` overworld with Lush Meadow & Forest, water pond, Rocky Highlands with per-tile elevation, starter homestead clearing, Camp Mat, Homestead Goat, and Dungeon Entrance
- [x] Turn-based movement (`WASD`/Arrows, 1 turn) and wait (`Space`/`E`, 1 turn) across a `240`-turn Day/Night cycle (`0–159` Day, `160–239` Night) with atmospheric night tinting
- [x] HUD showing Vitals (HP, Stamina, Hunger, Carry Weight), Day/Turn/Time/Biome/Elevation, quick-key hints, and scrollable Action Log
- [x] Automated headless test suite (`tests/test_runner.gd`) passing for `GameSession` and real Godot scenes (`TitleScreen` + `Main`)
- [x] Initial English and Dutch school documentation (GDD, TDD, Development Log, Checklist, Changelog)

## Milestone v0.3.0: Character Progression, Survival Vitals & Character Sheet (Ticket #3)

- [x] 6 attributes and 8 skills initialized at Level 1 with `100%` Potential (clamped `20%–300%`)
- [x] XP formula `base_xp * (potential / 100.0)` and level threshold `round(50 * level^1.35)`
- [x] Level-up Potential decay `-15%` (min `20%`) and `50%` linked skill XP to parent attribute
- [x] Stamina exhaustion at `0` blocks physical actions with clear warning; Hunger at `0` drains HP and blocks passive recovery
- [x] Dynamic carry capacity `15 + Strength * 2` kg with two-tier encumbrance (`100%–150%` `+2` stamina cost; `>150%` blocks movement)
- [x] Sleeping at Starter Camp Mat (`R` / HUD button) advances `100` turns, restores full Stamina and partial HP, and consumes modest Hunger
- [x] HP reaching `0` triggers soft roguelike recovery at Homestead Camp next morning (`50%` HP/Stamina) without deleting progress
- [x] Character Sheet modal (`K` / HUD button) displays all 6 attributes, 8 skills, XP progress, and Potential %, and Action Log prints live XP/Potential formulas
- [x] Headless `GameSession` and real-scene E2E tests pass (11 passed, 0 failed); EN & NL docs updated for `v0.3.0`

## Milestone v0.4.0: Inventory, Equipment Slots, Modular Item Factory & Resource Gathering (Ticket #4)

- [x] Modular item factory (`ItemFactory.gd`) dynamically generates items from 16 base item types, 8 materials (`Wood`–`Mithril`), and 4 quality tiers (`Normal`–`Masterwork`) in JSON, computing Power, Dice (`XdY+Z`), DV/PV/Pen, Durability, Weight, and Value
- [x] Inventory (`InventoryManager.gd`) supports stacking consumables/resources, per-item carry weight feeding into encumbrance, dropping items, inspection tooltips, and explicit `Weapon`, `Armor`, and `Accessory` equipment slots
- [x] Chopping trees (`3` turns, `4` stamina) and mining rock/ore veins (`3` turns, `5` stamina) auto-select the best valid tool, enforce material hardness gating, consume durability (with breakage), and award Woodcutting/Mining + Strength XP
- [x] Fishing at adjacent water tiles awards River Fish and Fishing + Perception XP; wild forest mushrooms can be foraged; starter Homestead Goat can be milked once per day for Fresh Milk
- [x] Inventory/Equipment modal (`I` / HUD button) supports both keyboard and mouse; gathering plays retro WAV SFX and logs formula/gather feedback
- [x] Headless `GameSession` and real-scene E2E tests pass (17 passed, 0 failed); EN & NL docs updated for `v0.4.0`

## Milestone v0.5.0: Material Crafting, 5 Stations & 3-Ingredient Nutrition Cooking (Ticket #5)

- [x] All 15 recipes across the 8 materials are data-driven in `data/recipes.json`; basic recipes hand-craft anywhere (`5` turns, `3` stamina) while station recipes enforce adjacency to the required placed station (`Workbench`, `Sawmill`, `Furnace`, `Anvil`)
- [x] Crafted tools/weapons/armor dynamically compute material stats and roll quality tier (`Normal`, `Fine`, `Superior`, `Masterwork`) based on Crafting skill, awarding Crafting + linked Dexterity XP
- [x] Cooking at a `Cooking Station` (`5` turns, `2` stamina) combines `1–3` of the `7` ingredients, applies Cooking-skill bonuses, and awards Cooking + linked Learning XP
- [x] Eating cooked meals (`eat_item` / Inventory `Eat [E]`) restores Hunger, grants summed ingredient attribute XP, and restores `+10%` to `+30%` attribute & linked-skill Potential, logged clearly in the Action/Formula Log
- [x] Crafting & Cooking modal (`C` / HUD button) supports keyboard and mouse selection of recipes, materials, and 3-slot cooking ingredients with clear preview tooltips and retro WAV SFX (`craft`, `cook`, `eat`)
- [x] Headless `GameSession` & real-scene E2E tests pass (`tests/test_crafting_cooking.gd`); EN & NL docs updated for `v0.5.0`

## Milestone v0.6.0: Farming & Improved Seed Breeding (Ticket #6)

- [x] All 3 crops (`Wheat`, `Carrot`, `Berry Bush`) defined in `data/crops.json` with growth stages, yields, and seed breeding parameters
- [x] Planting on valid overworld soil tiles, visual growth stage progression across days/turns in `WorldRenderer.gd`, and mature crop harvesting (`E` / `InventoryModal` `Plant [P]`)
- [x] Harvesting grants Cooking ingredients, awards Farming + linked Endurance XP, and rolls Farming-skill-scaled improved seed quality
- [x] Improved seeds persist quality tier in inventory and boost harvest yield and ingredient nutrition when grown
- [x] Headless `GameSession` and real-scene E2E tests pass (`tests/test_farming.gd`); EN & NL docs updated for `v0.6.0`

## Milestone v0.7.0: Base Building, Storage Chests & Bed Sleeping (Ticket #7)

- [x] All 10 buildables (`Wood Floor`, `Wood Wall`, `Door`, `Storage Chest`, `Bed`, `Cooking Station`, `Workbench`, `Sawmill`, `Furnace`, `Anvil`) defined in `data/structures.json` with material costs, walkability, and interactive behavior
- [x] Build Menu (`B` / `[B] Build` button) supports keyboard and mouse placement previews, validating tile eligibility and material costs with build SFX
- [x] Wood Walls block movement; Doors toggle passability (`door` SFX); placed crafting/cooking stations satisfy station proximity checks; Beds trigger 100-turn sleep recovery
- [x] Interacting with a placed Storage Chest opens `ChestModal` allowing item deposit and withdrawal with live Carry Weight & Encumbrance recalculation
- [x] Headless `GameSession` and real-scene UI tests (`tests/test_base_building.gd`) pass; EN & NL docs updated for `v0.7.0`

## Milestone v0.8.0: Persistent Underground Dungeon & Solo Elin Combat (Ticket #8)

- [x] Seeded `20×20` multi-room cavern with Iron/Silver/Mithril veins, elevated ledges, enemies, reward chest, and persistent overworld↔dungeon transitions
- [x] 3 JSON-defined enemies (`Forest Slime` Predator, `Goblin Raider` Thief, `Cave Golem` Warrior) with distinct AI patterns
- [x] Tabletop dice (`XdY+Z`), To-Hit vs. DV (`80%` dodge cap), PV asymptotic+flat mitigation with Pen, post-hit crits (max die, Perception, `+25%` Dazed, `100%` Asleep), Swordsmanship & Evasion XP
- [x] Tile elevation Height Adjustment (`Higher Ground` / `Lower Ground`) applied in combat and shown in hover tooltips
- [x] Auto-Combat (`F` / right-click enemy / HUD) with selectable style, damage mitigation, and Stamina Withstand (`1 HP` survival)
- [x] Clean `v2.0+` companion hooks, floating popups, combat SFX, loot drops, live Formula Log, and headless tests passing (`tests/test_dungeon_combat.gd`)

## Milestone v0.9.0: Full JSON Save/Load Persistence & Pause Menu (Ticket #9)

- [x] Single-slot JSON persistence (`SaveSystem.gd`, `user://savegame.json` + configurable test path) serializes and restores the entire `GameSession` across both overworld and dungeon maps
- [x] Exact round-trip fidelity verified for world seed, RNG state, map tile edits & depleted nodes, placed buildables & door states, Storage Chest inventories, growing crops & quality-tiered seeds, Homestead Goat milk cooldown, player position/map/vitals/collapse/attributes/skills/potential/inventory/equipment, active enemies/AI/statuses, auto-combat state, and Action Log
- [x] Quick-Save (`F5`), Quick-Load (`F9`), `Esc` Pause Menu (`Resume`, `Save Game`, `Load Game`, `Controls`, `Return to Title Screen` with keyboard + mouse), and Title Screen `Continue` button operate cleanly with visual feedback and `save.wav` SFX
- [x] Headless round-trip and real-scene E2E tests pass (`tests/test_save_load.gd`; 44 passed, 0 failed); EN & NL docs updated for `v0.9.0`

## Milestone v1.0.0: Final E2E Playthrough, Visual Audit & Release Polish (Ticket #10)

- [x] Full connected headless real-scene E2E playthrough (`tests/test_full_playthrough_e2e.gd`) verified from `TitleScreen` through every interconnected gameplay system, F5 Quick-Save, F9 Quick-Load, and `TitleScreen` Continue with zero errors
- [x] Unified 12-screen rendered screenshot capture (`tests/capture_screenshots.gd`) visually audited across all screens and modals; fixed QuickBar/ActionLog overlap, modal z-order for Auto-Combat panel, and BuildBanner spacing (zero overlapping or clipped UI)
- [x] Complete headless automated test suite passes 100% (`45 passed, 0 failed` across 10 suites)
- [x] Release version updated to `v1.0.0` and all bilingual English & Dutch school documentation (`GDD`, `TDD`, `DEVLOG`, `CHECKLIST`, `CHANGELOG`) finalized and committed locally
