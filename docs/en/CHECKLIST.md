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

## Upcoming Milestones (v0.3.0 – v1.0.0)

- [ ] Ticket #3: Vitals Failure Rules & Attribute/Skill/Potential Progression (`v0.3.0`)
- [ ] Ticket #4: Resource Gathering, Inventory & Equipment (`v0.4.0`)
- [ ] Ticket #5: Modular Material Crafting & Stations (`v0.5.0`)
- [ ] Ticket #6: Cooking & Farming Systems (`v0.6.0`)
- [ ] Ticket #7: Base Building, Storage Chest & Sleeping (`v0.7.0`)
- [ ] Ticket #8: Solo *Elin*-Style Turn-Based Combat & Enemy AI (`v0.8.0`)
- [ ] Ticket #9: Underground Cavern Dungeon (`20×20`) & Transitions (`v0.9.0`)
- [ ] Ticket #10: Single-Slot JSON Save/Load, Full E2E & Polish (`v1.0.0`)
