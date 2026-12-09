# Technical Design Document (TDD) — Echoes of the Wild

**Versie:** v0.3.0  
**Engine & Taal:** Godot 4.7.2 Standard (`GL Compatibility`), statisch getypeerde GDScript  
**Weergave:** `1280×720` (`canvas_items` schaling, `Nearest` standaard texture-filter voor scherpe `32×32` pixel art)

---

## 1. Architectuuroverzicht

Het project hanteert een strikte scheiding tussen **Simulatie** en **Presentatie**:

- **Headless Simulatielaag (`scripts/sim/`):**
  - `GameSession.gd`: Enkele facade die de seeded RNG, kaartgrid, entiteiten, spelerpositie, vitale waarden (Stamina-uitputting, uithongering, tweetraps draaggewicht, 100-beurten slapen, soft collapse), progressie-facade, beurt-/dagklok en Action/Formula Log beheert. Geen enkele afhankelijkheid van Godot scene-nodes of rendering.
  - `CharacterProgression.gd`: Zuivere simulatiemodule voor de 6 attributen en 8 vaardigheden, Potential-vermenigvuldigers (`20%–300%`), `round(50 * level^1.35)`-drempels, `-15%` Potential-daling bij level-up en `50%` gekoppelde XP naar het hoofdattribuut.
  - `DataRegistry.gd`: Read-only JSON-lader die externe inhoudstabellen leest uit `data/` (`biomes.json`, `tiles.json`, `attributes.json`, `skills.json`, `materials.json`).
  - `OverworldGenerator.gd`: Deterministische `30×30` generator die twee biomen, tegelhoogte, vijver, start-erf, slaapmat, Homestead Goat en dungeoningang met gegarandeerde bereikbaarheid genereert.
- **Presentatie- & UI-laag (`scripts/ui/`, `scenes/`):**
  - `AppState.gd` (Autoload): Draagt de actieve `GameSession` over tussen `TitleScreen` en `Main`.
  - `AudioManager.gd` (Autoload): Speelt meegeleverde retro WAV-geluidseffecten af en voert veilig een no-op uit wanneer `DisplayServer.get_name() == "headless"`.
  - `TitleScreen.tscn` / `TitleScreen.gd`: Seed-invoer, New Game, Continue-placeholder, Controls-overlay en Quit.
  - `Main.tscn` / `Main.gd` + `WorldRenderer.gd` + `CharacterSheetModal.gd`: Rendert het `30×30` grid op `32×32` px (`2×` camerazoom), past atmosferische `CanvasModulate`-nachtkleuring toe, verwerkt toetsenbord- & muisinvoer (`WASD`/Pijltjes, `Space`/`E`, `K`, `R`, `Esc`), toont de `CharacterSheetModal` en werkt de kleurgecodeerde HUD & Action Log bij.

## 2. Reproduceerbare Asset-Pipeline

`tools/generate_assets.py` is een Python 3-script zonder externe afhankelijkheden (alleen standaardbibliotheek `struct`, `zlib`, `wave`, `math`) dat deterministisch genereert:
- 12 `32×32` RGBA PNG terreintegels in `assets/tiles/`
- 2 `32×32` RGBA PNG entiteit-sprites in `assets/sprites/`
- 5 gesynthetiseerde retro WAV-geluidseffecten in `assets/audio/`

## 3. Geautomatiseerde Teststrategie

Tests controleren publiek waarneembaar gedrag via de headless CLI van Godot (`Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd`):
1. **Simulatie-seam (`tests/test_game_session.gd`, `tests/test_progression_vitals.gd`):** Test het laden van de JSON-registry, deterministische wereldgeneratie, beweging/blokkades, beurtverloop, 240-beurten dag/nachtcyclus, attribuut-/vaardigheids-XP-curves, Potential-clamping/daling, gekoppelde attribuut-XP, stamina-uitputting, uithongering, tweetraps draaggewicht, 100-beurten slapen en HP=0 soft collapse.
2. **Echte Scene Tree-seam (`tests/test_scenes_e2e.gd`):** Instantieert `TitleScreen.tscn` en `Main.tscn` in de echte `SceneTree`, test UI-knoppen, seed-overdracht, headless audio no-op, HUD-vitale/draaggewicht-updates, Character Sheet modal (`K` + muisknoppen), slaapknop, live XP-formulelog en nachtverkleuring.
3. **Visuele Verificatie (`tests/capture_screenshots.gd`):** Rendert `TitleScreen`, `Main` (Dag, HUD Progressie-/Draaggewicht-log, Nacht) en `CharacterSheetModal` op `1280×720` voor inspectie van pixel art en lay-out.
