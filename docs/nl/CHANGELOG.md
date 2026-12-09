# Changelog — Echoes of the Wild

Alle belangrijke wijzigingen in dit project worden hier per mijlpaalversie gedocumenteerd.

## [v0.2.0] — Walking Skeleton: Titelscherm & Seeded Bovenwereld
### Toegevoegd
- `GameSession` headless simulatiefacade en `OverworldGenerator` deterministische `30×30` wereldgenerator met twee biomen (Lush Meadow & Forest + Rocky Highlands met tegelhoogte, watervijver, start-slaapmat, Homestead Goat en dungeoningang).
- `TitleScreen.tscn` met optionele wereld-seed, New Game, uitgeschakelde Continue-placeholder, Controls-overlay en Quit.
- `Main.tscn` en `WorldRenderer.gd` voor scherpe `32×32` pixel art met `Camera2D`, `240`-beurten dag/nachtcyclus (`0–159` Dag, `160–239` Nacht), atmosferische `CanvasModulate`-nachttint en HUD (Vitale waarden, Dag/Beurt/Tijd/Bioom, Sneltoetshints, Scrollbare Action Log).
- Geautomatiseerde headless testsuite (`tests/test_runner.gd`, `tests/test_game_session.gd`, `tests/test_scenes_e2e.gd`) en visuele screenshot-harness (`tests/capture_screenshots.gd`).
- Initiële tweetalige (Engels & Nederlands) schooldocumentatie (`GDD`, `TDD`, `DEVLOG`, `CHECKLIST`, `CHANGELOG`).

## [v0.1.0] — Projectopzet, JSON-Registry & Asset-Pipeline
### Toegevoegd
- Godot 4.7.2 projectconfiguratie (`project.godot`) op `1280×720` met `Nearest` texture-filtering en roguelike input-mapping (`WASD`/Pijltjes, `Space`/`E`, `Esc`).
- Python asset-generator zonder externe afhankelijkheden (`tools/generate_assets.py`) voor `32×32` pixel-art tegels, sprites en retro WAV-SFX.
- Externe JSON-datatabellen (`data/biomes.json`, `data/tiles.json`, `data/attributes.json`, `data/skills.json`, `data/materials.json`) en `DataRegistry.gd`.
- Headless-veilige `AudioManager.gd` en `AppState.gd` autoloads.
