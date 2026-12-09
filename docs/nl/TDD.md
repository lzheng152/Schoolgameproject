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
3. **Visuele Verificatie (`tests/capture_screenshots.gd`):** Rendert `TitleScreen`, `Main` (Dag, HUD Progressie-/Draaggewicht-log, Nacht), `CharacterSheetModal` en `InventoryModal` op `1280×720` voor inspectie van pixel art en lay-out.

## 5. Architectuur voor Inventaris, Modulaire Item Factory & Verzamelen (v0.4.0)

- **`ItemFactory.gd`:** Zuivere `RefCounted`-factory die `item_types.json` (16), `materials.json` (8), `qualities.json` (4) en `ingredients.json` (7) leest via `DataRegistry`. Kent deterministische `stack_key`-waarden toe aan stapelbare items en unieke `uid`-waarden aan uitrusting/gereedschap, en levert `format_tooltip(item)`.
- **`InventoryManager.gd`:** Zuivere `RefCounted`-manager met `_items: Array[Dictionary]` en `_equipment: Dictionary` (`weapon`, `armor`, `accessory`), met `get_total_weight()`, `get_equipment_bonuses()`, `find_best_tool(tool_kind)` (gesorteerd op hardheid → power → duurzaamheid), `damage_tool(uid, amount)` (verwijdert gebroken gereedschap bij 0 duurzaamheid) en `to_dict()`/`from_dict()` voor opslag.
- **Verzamel-pipeline (`GameSession.gd`):** Biedt `chop_tree`, `mine_tile`, `fish_at`, `forage_at`, `milk_goat`, `gather_at` en contextgevoelige `interact()`, plus bump-to-gather in `move_player()`. Alle acties loggen formule-/duurzaamheids-/hardheidsdetails en retourneren retro SFX-signalen (`chop`, `mine`, `fish`, `gather`, `equip`).
- **Geautomatiseerde Verificatie (`tests/test_inventory_gathering.gd` & `tests/test_scenes_e2e.gd`):** 17 headless tests dekken modulaire item-schaling, stapelen, encumbrance, uitrustingsvakken, automatische beste gereedschapskeuze, hardheidscontrole, duurzaamheidsbreuk, vissen, paddenstoelen plukken, dagelijks melken en toetsenbord-/muisbediening van de Inventory modal.

## 6. Architectuur voor JSON-Persistentie & Pauzemenu (v0.9.0)

- **`SaveSystem.gd`:** Zuivere headless persistentiemodule met `SAVE_VERSION = 1` en `DEFAULT_SAVE_PATH = "user://savegame.json"`. Levert `write_json_file`, `read_json_file` (met `JSON.new().parse()` voor schone foutafhandeling), `peek_save_metadata`, `serialize_map`/`deserialize_map`, `serialize_action_log`/`deserialize_action_log` en `Vector2i <-> [x, y]`-hulpfuncties.
- **`GameSession.gd` Persistentie-facade:** Biedt `to_save_dict()`, `from_save_dict(data)`, `save_to_file(path)`, `load_from_file(path)`, `load_session_from_file(path)`, `has_save_file(path)` en `delete_save_file(path)`. Synchroniseert de actieve kaart in `_maps` vóór serialisatie en delegeert subsysteemstatus naar `CharacterProgression`, `InventoryManager`, `FarmingSystem` en `BuildingSystem` (`to_dict`/`from_dict`), met behoud van `ItemFactory` UID-tellers en 64-bits `RNG`-status.
- **UI- & Invoerintegratie:** `PauseMenuModal.gd` (`Esc` in `Main.tscn`), `F5`/`F9` quick-save/load-afhandeling met HUD-statusmeldingen in `Main.gd`, `save.wav` in `AudioManager.gd` en `TitleScreen.gd`'s `prepare_continue_session()` + `refresh_continue_button()`.
- **Geautomatiseerde Verificatie (`tests/test_save_load.gd`):** 4 headless tests verifiëren bestandslevenscyclus & corrupte JSON-afhandeling, volledige cross-systeem round-trip gelijkheid over bovenwereld en dungeon, `Main.tscn` Pauzemenu + F5/F9 E2E en `TitleScreen.tscn` Continue E2E (44 tests totaal geslaagd, 0 gefaald).
