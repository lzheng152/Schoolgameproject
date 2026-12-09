# Technisch Ontwerpdocument (TDD) — Echoes of the Wild

**Versie:** v1.0.0 (Eindversie)  
**Engine & Taal:** Godot 4.7.2 Standard (`GL Compatibility`), statisch getypeerd GDScript  
**Weergave:** `1280×720` (`canvas_items` stretch, `Nearest` standaard textuurfilter voor scherpe `32×32` pixel-art)

---

## 1. Architectuuroverzicht

Het project hanteert een strikte scheiding tussen **Simulatie en Presentatie**:

### Headless Simulatielaag (`scripts/sim/` — 14 modules)
Geen enkele afhankelijkheid van Godot-scenenodes, rendering of audio:
- `GameSession.gd`: Eén publieke facade die de seeded RNG, persistente bovenwereld- en dungeonkaarten (`_maps`), spelerstatus, dag-/beurtklok, vitale waarden, Action/Formula Log en zwevende popup-wachtrij beheert en delegeert aan gespecialiseerde zuivere modules.
- `DataRegistry.gd`: Alleen-lezen JSON-lader voor alle **12 externe JSON-tabellen** in `data/` (`attributes`, `biomes`, `crops`, `enemies`, `ingredients`, `item_types`, `materials`, `qualities`, `recipes`, `skills`, `structures`, `tiles`).
- `OverworldGenerator.gd`: Deterministische `30×30` generator voor twee biomen, tegelhoogte, vijver, startkamp, Camp Mat, Homestead Goat en dungeon-ingang.
- `DungeonGenerator.gd`: Deterministische `20×20` ondergrondse grotgenerator met kamers, trap omhoog, verhoogde richels, Iron-/Silver-/Mithril-aders, schatkist en vijanden.
- `CharacterProgression.gd`: 6 attributen & 8 vaardigheden, Potential-multipliers (`20%–300%`), `round(50 * level^1.35)`-curves, `-15%` level-up afname, `50%` gekoppelde attribuut-XP en `to_dict`/`from_dict`.
- `ItemFactory.gd`: Modulaire itemgenerator voor 16 basis-itemtypes × 8 materialen × 4 kwaliteitsniveaus + 7 ingrediënten, monotone UID's, deterministische `stack_key` en tooltips.
- `InventoryManager.gd`: Stapelbare & unieke items, gewichtsdoorrekening, `Weapon`/`Armor`/`Accessory`-vakken, gevechtsbonussen, auto-beste-gereedschap, duurzaamheid en `to_dict`/`from_dict`.
- `CraftingSystem.gd`: 15 datagedreven recepten, `3×3` werkstation-nabijheid, legeringen, Crafting-skill kwaliteitsworpen en UI-previews.
- `CookingSystem.gd`: 3-ingrediënten koken, Cooking-schaalbonussen, Attribuut-XP en Potential-herstel.
- `FarmingSystem.gd`: Meerdaagse gewasgroei, bodemvalidatie, kwaliteitszaad-veredeling en `to_dict`/`from_dict`.
- `BuildingSystem.gd`: Tweelaagse structuuropslag (`_floors` + `_objects`), botsingen/deuren, station- & bed-nabijheid, per-kist `InventoryManager` en `to_dict`/`from_dict`.
- `CombatSystem.gd`: Solo *Elin* gevechtswiskunde (dobbelstenen `XdY+Z`, `80%` DV-limiet, asymptotische + vlakke PV met Pen, post-hit crits, hoogte-modifiers, Auto-Combat mitigatie, Stamina Withstand en `v2.0+` companion-hooks).
- `EnemyAI.gd`: Stateless RNG-geïnjecteerd AI-gedrag (`Predator`, `Thief`, `Warrior`) met nachtelijke aggro-schaling.
- `SaveSystem.gd`: Schemaversie (`SAVE_VERSION = 1`) single-slot JSON-persistentie (`user://savegame.json` + testpad-override), veilige `JSON.new().parse()` foutafhandeling, metadata-lezen en verliesvrije `Vector2i`/`int`/`RNG`-serialisatie.

### Presentatie- & UI-laag (`scripts/ui/` — 11 modules, `scenes/` — 2 scenes)
- `AppState.gd` (Autoload): Draagt de actieve `GameSession` over tussen `TitleScreen` en `Main`.
- `AudioManager.gd` (Autoload): Speelt gebundelde retro WAV-SFX af en slaat geluid veilig over in headless-modus (`DisplayServer.get_name() == "headless"`).
- `TitleScreen.tscn` / `TitleScreen.gd`: Seed-invoer, New Game, metadata-bewuste Continue, Controls-overlay en Quit.
- `Main.tscn` / `Main.gd` + `WorldRenderer.gd`: `32×32` tegel-/sprite-/structuur-/gewasrenderer (`2×` camerazoom), `CanvasModulate` dag-/nacht-/dungeontint, vijand-HP-balken, zwevende popups, hover-tooltips, HUD vitale waarden & Action/Formula Log, toetsenbord + muis besturing en `F5`/`F9` statusmeldingen.
- Modal-controllers: `CharacterSheetModal.gd` (`K`), `InventoryModal.gd` (`I`), `CraftingModal.gd` (`C`), `BuildModal.gd` (`B`), `ChestModal.gd` en `PauseMenuModal.gd` (`Esc`).

## 2. Reproduceerbare Asset-Pijplijn

`tools/generate_assets.py` is een nul-afhankelijkheden Python 3-script (standaardbibliotheek `struct`, `zlib`, `wave`, `math`) dat deterministisch alle assets genereert:
- **42** `32×32` RGBA PNG terrein-, gewas-, structuur- en dungeontegels in `assets/tiles/`
- **5** `32×32` RGBA PNG entiteitssprites in `assets/sprites/` (`player`, `homestead_goat`, `forest_slime`, `goblin_raider`, `cave_golem`)
- **23** gesynthetiseerde retro WAV-SFX-bestanden in `assets/audio/`

## 3. Geautomatiseerde Test- & Visuele Auditstrategie

Alle tests richten zich op publieke gedragsgrenzen via de headless Godot CLI:
```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd
```
1. **Unit- & Simulatiefacade-suites (8 suites, 40 tests):**
   - `test_game_session.gd` (3), `test_progression_vitals.gd` (5), `test_inventory_gathering.gd` (5), `test_crafting_cooking.gd` (6), `test_farming.gd` (6), `test_base_building.gd` (5), `test_dungeon_combat.gd` (6), `test_save_load.gd` (4).
2. **Echte Scene-Tree & Volledige E2E-doorloop (2 suites, 5 tests):**
   - `test_scenes_e2e.gd` (4): Titelscherm, Main HUD & nachttint, Karakterblad, Inventaris & verzamelen.
   - `test_full_playthrough_e2e.gd` (1): Volledige verbonden v1.0.0 speelsessie van `TitleScreen` → Seeded New Game → Bewegen & Verzamelen → Basisbouw, Kist & Deur → Craften & Uitrusten → 3-Ingrediënten Koken & Eten → Landbouw, Slapen in Bed & Oogsten → Dungeonovergang & Solo *Elin* Gevecht (Tooltip + Auto-Combat) → Karakterblad → F5 Opslaan → F9 Laden → `TitleScreen` Continue.
3. **Visueel Screenshot-harnas (`tests/capture_screenshots.gd`):** Legt 12 gerenderde `1280×720` PNG-screenshots vast van elk scherm en modal voor layout-, z-order-, schaal- en leesbaarheidsinspectie.
