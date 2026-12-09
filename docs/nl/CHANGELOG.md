# Changelog — Echoes of the Wild

Alle belangrijke wijzigingen in dit project worden hier per mijlpaalversie gedocumenteerd.

## [v0.3.0] — Karakterprogressie, Vitale Overlevingswaarden & Character Sheet
### Toegevoegd
- `CharacterProgression.gd` simulatiemodule met alle 6 attributen en 8 vaardigheden startend op Level 1 met `100%` Potential (begrensd `20%–300%`), `base_xp * (potential / 100.0)` XP-winst, `round(50 * level^1.35)`-drempels, `-15%` Potential-daling bij level-up (min `20%`) en `50%` gekoppelde XP naar het hoofdattribuut.
- Vitale overlevingsmechanieken in `GameSession.gd`: Stamina-uitputting blokkeert beweging en fysieke acties, hongerafname & uithongering (HP-verlies en blokkade van passief herstel), dynamische draagcapaciteit (`15 + Strength * 2` kg) met tweetraps encumbrance (`100%–150%` `+2` stamina, `>150%` blokkeert beweging), `100`-beurten slapen bij de Starter Camp Mat (`R`), en vergevingsgezinde soft collapse bij HP=0 (ontwaken bij het kamp de volgende ochtend op `50%` HP/Stamina met behoud van alle voortgang).
- `CharacterSheetModal.gd` (`K`-toets en klikbare `[K] Character Sheet`-knop op de HUD) met alle 6 attributen, 8 vaardigheden, XP-voortgangsbalken, kleurgecodeerde Potential %, draagcapaciteit-formule en vitale samenvatting, plus klikbare `[R] Sleep at Camp (100t)`-knop en kleurgecodeerde live XP/Potential-formules in de Action Log.
- Gedragstestsuite `tests/test_progression_vitals.gd`, uitgebreide `tests/test_scenes_e2e.gd` en bijgewerkte visuele verificatie-screenshots (`character_sheet.png`, `hud_progression_log.png`).
- Tweetalige (EN/NL) schooldocumentatie bijgewerkt voor `v0.3.0`.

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
