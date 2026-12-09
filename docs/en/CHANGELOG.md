# Changelog — Echoes of the Wild

All notable changes to this project are documented here by milestone version.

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
