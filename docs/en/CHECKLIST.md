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

## Upcoming Milestones (v0.4.0 – v1.0.0)

- [ ] Ticket #4: Resource Gathering, Inventory & Equipment (`v0.4.0`)
- [ ] Ticket #5: Modular Material Crafting & Stations (`v0.5.0`)
- [ ] Ticket #6: Cooking & Farming Systems (`v0.6.0`)
- [ ] Ticket #7: Base Building, Storage Chest & Sleeping (`v0.7.0`)
- [ ] Ticket #8: Solo *Elin*-Style Turn-Based Combat & Enemy AI (`v0.8.0`)
- [ ] Ticket #9: Underground Cavern Dungeon (`20×20`) & Transitions (`v0.9.0`)
- [ ] Ticket #10: Single-Slot JSON Save/Load, Full E2E & Polish (`v1.0.0`)
