# Changelog — Echoes of the Wild

Alle belangrijke wijzigingen in dit project worden hier per mijlpaalversie gedocumenteerd.

## [v2.0.0] — Modulaire HUD, Karakterbuilds, Party Symbiose, Magie, Economie & Fog of War
### Toegevoegd
- **Modulaire HUD & Floating Windows:** 7 versleepbare, vergrendelbare **HUD Widgets** (`Vitals`, `Party`, `Hover`, `Minimap`, `World Clock`, `Action Log`, `Hotbar`) opgeslagen via `WidgetLayoutStore`, `WidgetManagerWindow` (`Tab`) en niet-blokkerende **Floating Windows** met formulevrije RPG-proza.
- **Karaktercreatie, Builds & Permadeath:** `CharacterCreation.tscn` met **5 Rassen** (`Human`, `Elf`, `Dwarf`, `Beastkin`, `Fairy`), **5 Klassen** (`Warrior`, `Rogue`, `Ranger`, `Mage`, `Executioner`), **10 mechanische Feats**, `MP`-systeem en `Permadeath` **Run Mode**.
- **Uitgebreide Gevechten, Ranged & Magie:** `Dagger`, `Spear` (2-tegels bereik), `Greataxe`, `Mace`, `Bow` + `Arrows`, `Throwing Knife` met Bresenham-zichtlijn & richt-overlay, `Staff` + **4 Spells** (`Arcane Bolt`, `Ember Burst`, `Mend`, `Phase Step`), **Spellbooks** en persistente vastgezette spreuken op de **Hotbar**.
- **Party, Bond Slots & Companion Gear:** `PartyManager.gd` en `PartyWindow.gd` met 4 rekruteerbare **Companions** (`Loyal Hound`, `Putit Pet`, `Homestead Goat`, `Homestead Chicken`), **Riding** (**Mount**) en **Host** (**Symbiote**, `H`-sneltoets) **Bond Slots**, 3-slots **Companion Gear** en dagelijks **Fresh Egg** verzamelen.
- **Economie, Traveling Merchant & Dismantling:** Gewichtloze **Gold**-valuta, periodieke **Traveling Merchant** (`MerchantSystem.gd`, `MerchantWindow.gd`) met roterende **Merchant Stock** & **Buyback**, vijand-/kist-Gold en **Dismantling** van uitrusting in `InventoryModal`.
- **Fog of War, Dynamische Bedreigingen & Visdiepte:** Drietrap **Fog of War** (`Unexplored` / `Shrouded` / `Visible`) in `WorldRenderer`, `MinimapWidget` en hover-tooltips; dynamische **Vision Radius**; **Nocturnal Prowlers**; **Camp Raids** vanaf Dag 3; en hengel-geschaald vissen met kwaliteitsvangsten, gezonken schatten en zeldzame **Golden Carp**.
- **Art, Audio & Verificatie:** `17` handgemaakte `32×32` sprites (`tools/sprites_art.py`), `31` retro WAV-SFX met eigen spreuk-/boog-/party-/handelgeluiden, `tools/check.ps1`-guardrail (`-Suite`, `-Screenshots`) en **29 geautomatiseerde testsuites (146 tests)**.

## [v1.0.0] — Eindversie: Volledige E2E-doorloop, Visuele UI-Audit & Tweetalige Documentatie
### Toegevoegd
- Volledige verbonden echte scene-E2E-doorloopsuite (`tests/test_full_playthrough_e2e.gd`) geregistreerd in `tests/test_runner.gd` die de complete v1.0.0 spelloop end-to-end verifieert (`TitleScreen` → Seeded New Game → Bewegen & Verzamelen → Basisbouw, Kist & Deur → Craften & Uitrusten → 3-Ingrediënten Koken & Eten → Landbouw, Slapen in Bed & Oogsten → Dungeonovergang & Solo *Elin* Gevecht → F5 Opslaan → F9 Laden → `TitleScreen` Continue; **45 geslaagd, 0 gefaald**).
- Geünificeerd 12-schermen v1.0.0 visueel verificatieharnas (`tests/capture_screenshots.gd`) voor `TitleScreen`, Bovenwereld Dag/Nacht, Karakterblad, Inventaris/Uitrusting, Craften, Koken, Bouwmenu, Gebouwde Basis & Boerderij-preview, Opslagkist, Dungeon-gevecht + Hover-tooltip en Pauzemenu op `1280×720`.
### Opgelost
- HUD z-order-overlap opgelost waarbij `AutoCombatPanel` en `HoverTooltipPanel` boven geopende modals werden getekend in `Main.gd` door ze vóór de modalnodes in de `HUD` CanvasLayer te plaatsen.
- Onderste HUD-overlap opgelost tussen de knoppen van `BottomLeftHints` en het `BottomRightLog`-paneel in `Main.tscn` en de marges van `BuildBanner` naast `TopRightInfo` aangescherpt.
- `Main.toggle_crafting()` bijgewerkt zodat actieve bouwplaatsing en alle andere modals consistent worden gesloten.
- Versielabels bijgewerkt naar `v1.0.0` in `project.godot`, `scenes/TitleScreen.tscn` en `scripts/ui/PauseMenuModal.gd`, en alle tweetalige Engelse & Nederlandse schooldocumenten (`GDD`, `TDD`, `DEVLOG`, `CHECKLIST`, `CHANGELOG`) afgerond.

## [v0.9.0] — Volledige JSON Opslaan/Laden Persistentie & Pauzemenu
### Toegevoegd
- `SaveSystem.gd`: zelfstandige single-slot JSON-persistentiemodule (`user://savegame.json`, met instelbaar pad voor geïsoleerde tests) met schemaversie (`save_version = 1`), metadata-lezen (`peek_save_metadata`), veilige JSON-validatie en verliesvrije `int`/`float`/`Vector2i`-normalisatie.
- Volledige `GameSession`-serialisatie (`to_save_dict`, `from_save_dict`, `save_to_file`, `load_from_file`, `load_session_from_file`, `has_save_file`, `delete_save_file`) die elk spelsysteem opslaat en herstelt: wereld-seed, RNG-status, zowel bovenwereld- als dungeonkaarten (tegelwijzigingen, gehakte bomen/gemijnde aders, verkende tegels, schatkist, Homestead Goat en vijanden met HP/AI/status), dag-/beurtteller, spelerpositie & actieve kaart, vitale waarden & collapse-teller, 6 attributen + 8 vaardigheden (`CharacterProgression.to_dict`/`from_dict`), inventaris & uitrustingsvakken, groeiende gewassen & kwaliteitszaden, geplaatste bouwwerken & kistinhoud, auto-combat status, ItemFactory UID-teller en de Action Log.
- `PauseMenuModal.gd` (`Esc`-toets in `Main.tscn`): volledig met toetsenbord en muis bedienbaar Pauzemenu met `Resume Game`, `Save Game [F5]`, `Load Game [F9]` (uitgeschakeld zonder opgeslagen spel), ingebouwde `Controls`-overlay en `Return to Title Screen`.
- Quick-Save (`F5`) en Quick-Load (`F9`) in `project.godot` en `Main.gd` met HUD-statusmeldingen, zwevende `SAVED!`/`LOADED!`-popups, `[Save]`-meldingen in de Action Log en nieuwe retro `save.wav`-geluidseffecten in `tools/generate_assets.py` en `AudioManager.gd`.
- Werkende `Continue`-knop op `TitleScreen.gd` / `TitleScreen.tscn` met opgeslagen Dag/Beurt-metadata die de opgeslagen `GameSession` in `AppState.active_session` herstelt.
- Uitgebreide TDD-testsuite `tests/test_save_load.gd` (4 tests: bestandslevenscyclus & corrupte JSON, volledige round-trip over bovenwereld & dungeon, Pauzemenu + F5/F9 E2E en Titelscherm Continue E2E; volledige suite 44 geslaagd, 0 gefaald) en bijgewerkte tweetalige (EN/NL) documentatie.

## [v0.8.0] — Persistente Ondergrondse Dungeon & Solo Elin Gevechten
### Toegevoegd
- `DungeonGenerator.gd`: deterministische `20×20` ondergrondse grot met meerdere kamers, `dungeon_stairs_up`, verhoogde `cavern_ledge`-tegels, gegarandeerde `Iron`-, `Silver`- en `Mithril`-ertsaders, een openbare schatkist (`treasure_chest`) en sterkere vijanden (`Goblin Raider`, `Cave Golem`). Zowel de bovenwereld als de dungeon behouden verkende, gemijnde, verslagen en geloote status over naadloze trapovergangen (`E` / `descend_dungeon` / `ascend_dungeon`).
- `data/enemies.json` geladen via `DataRegistry.gd` en `EnemyAI.gd`: definieert `Forest Slime` (`Predator`-AI), `Goblin Raider` (`Thief`-AI met diefstal en terugtrekken bij lage HP of na diefstal) en `Cave Golem` (`Warrior`-AI met zware Daze-aanvallen), plus verhoogde nachtelijke aggro-afstand in de bovenwereld.
- `CombatSystem.gd`: volledige solo *Elin*-gevechtspijplijn met dobbelsteenschade (`XdY+Z`), To-Hit vs. DV (`80%` ontwijklimiet), asymptotische + vlakke PV-mitigatie deels omzeild door wapen-`Pen`, post-hit Critical Hits (maximale dobbelsteenworp, `Perception`-schaling, `+25%` tegen Dazed, `100%` tegen Asleep), tegelhoogte-modifiers (`Higher Ground` / `Lower Ground` Hit & DV), Auto-Combat mitigatie en schone `v2.0+` extensiehooks voor toekomstige companions (`pre_target_selection`, `pre_hit_redirect`, `post_mitigation_absorb`).
- Auto-Combat (`F`-sneltoets, rechtsklik op vijand of HUD-knop) met kiesbare strategie (`Balanced`, `Aggressive`, `Defensive` via `G` / HUD-knop) en **Stamina Withstand** (overleef dodelijke klap op `1 HP` door `15` Stamina te verbruiken).
- Hover-tooltips met `(Higher Ground)` / `(Lower Ground)` en vijandstatistieken, zwevende schade-/crit-/dodge-/withstand-/loot-popups, vijand-HP-balken in `WorldRenderer.gd`, live `[Combat]` Formulelog-regels, 6 dungeon-tegels, 3 vijandsprites en 7 retro gevechts-/dungeon-WAV-SFX.
- Uitgebreide TDD-testsuite `tests/test_dungeon_combat.gd` (6 gedrags- + scene-E2E-tests) en bijgewerkte tweetalige (EN/NL) documentatie.

## [v0.7.0] — Basisbouw, Opslagkisten & Slapen in Bed
### Toegevoegd
- Externe JSON-structuurcatalogus (`data/structures.json`) met alle `10` bouwwerken (`Wood Floor`, `Wood Wall`, `Door`, `Storage Chest`, `Bed`, `Cooking Station`, `Workbench`, `Sawmill`, `Furnace`, `Anvil`) inclusief materiaalkosten, laag (`floor` vs. `object`), beloopbaarheid, interactief gedrag en station-ID's, geladen via `DataRegistry.gd`.
- `BuildingSystem.gd`: beheert tweelaagse nederzettingsstructuren (vloeren onder muren/deuren/werkstations), tegel- en bereikvalidatie, open/dicht schakelen van deuren, nabijheidscontroles voor werkstations (`has_nearby_station`, `get_nearby_stations`), bed-nabijheid, opslag per kist via `InventoryManager` en JSON-serialisatie (`to_dict`/`from_dict`).
- `GameSession.gd` bouwfacade: `can_place_structure`, `place_structure`, `toggle_door`, `interact_structure`, `deposit_to_chest`, `withdraw_from_chest`, `get_chest_items`, werkstation-nabijheid en 100-beurten slaapherstel in een geplaatst Bed geïntegreerd met `interact()` en `sleep_at_camp()`.
- `BuildModal.gd` (`B`-toets / `[B] Build`-knop op de HUD) en live toetsenbord-/muis-plaatsingspreview in `Main.gd` & `WorldRenderer.gd` (groene/rode ghost-highlight + bovenste HUD-statusbalk).
- `ChestModal.gd`: tweekoloms Rugzak ↔ Opslagkist modal voor storten en opnemen met directe herberekening van draaggewicht en encumbrance.
- `11` nieuwe `32×32` pixel-art structuurtegels (`wood_floor`, `wood_wall`, `door_closed`, `door_open`, `storage_chest`, `bed`, `cooking_station`, `workbench`, `sawmill`, `furnace`, `anvil`) en `3` retro WAV-SFX (`build.wav`, `door.wav`, `chest.wav`) in `tools/generate_assets.py` en `AudioManager.gd`.
- Gedragstestsuite `tests/test_base_building.gd` (alle 10 bouwwerken, plaatsingsregels, muur-/deurcollisie, werkstation-nabijheid, kist-overdracht & draaggewicht, bed-slapen, serialisatie en echte scene-UI E2E) en visuele capture-harness `tests/capture_base_building_screenshots.gd`.
- Tweetalige (EN/NL) schooldocumentatie bijgewerkt voor `v0.7.0`.

## [v0.6.0] — Landbouw & Verbeterde Zaadveredeling
### Toegevoegd
- Externe JSON-gewasstabel (`data/crops.json`) geladen via `DataRegistry.gd` voor alle 3 landbouwgewassen (`Wheat`, `Carrot`, `Berry Bush`) met 4 visuele groeifasen (`Planted` → `Sprout` → `Growing` → `Mature`), groeiduur in beurten/dagen (`1`/`2`/`3` dagen), basisopbrengst, geldige vruchtbare grondtegels en Farming-geschaalde zaadveredelingsparameters.
- Zelfstandige simulatiemodule `FarmingSystem.gd` met JSON-serialiseerbare akkerstatus (`to_dict`/`from_dict`), kwaliteitszaden (`Normal` → `Fine` → `Superior` → `Masterwork` in afzonderlijke inventarisstapels), beurtgebaseerde groeivoortgang en veredelingskansen (`base_upgrade_chance + (Farming Lv - 1) * 5%`, max `85%`).
- `GameSession.gd` landbouw-facade (`create_seed`, `plant_seed`, `plant_seed_by_crop`, `harvest_crop_at`, `get_crop_at`, `get_crops`, `get_seed_upgrade_chance`), startzaden bij een nieuw spel, automatische gewasgroei bij beurtvoortgang/collapse en contextgevoelig oogsten met `E` (`interact()`) voor ingrediënten + Farming- en gekoppelde Endurance-XP.
- Verbeterde zaden behouden hun kwaliteitsniveau in de inventaris en leveren bij oogst `+tier` extra opbrengst en `+tier*3` extra voedingswaarde (plus `+tier*2%` Potential-herstel) op.
- 12 nieuwe `32×32` pixel-art akker- en groeifasetegels (`crop_wheat_0..3.png`, `crop_carrot_0..3.png`, `crop_berry_bush_0..3.png`) in `tools/generate_assets.py`, getekend in `WorldRenderer.gd` met oogstranden en kwaliteitsmarkeringen, plus `Plant [P]`-knop in `InventoryModal.gd`.
- Gedrags- en scene-E2E-testsuite `tests/test_farming.gd` (6 tests) en visuele verificatie-screenshot `farming_homestead.png`.
- Tweetalige (EN/NL) schooldocumentatie bijgewerkt voor `v0.6.0`.

## [v0.5.0] — Materiaal-Craften, 5 Werkstations & 3-Ingrediënten Voedingskoken
### Toegevoegd
- Externe JSON-receptentabel (`data/recipes.json`) met alle `15` datagedreven recepten over alle `8` materialen (`Wood`–`Mithril`), hand-craften (`5t`, `3 Sta`) en de 4 craftstations (`Workbench`, `Sawmill`, `Furnace`, `Anvil`), geladen via `DataRegistry.gd`.
- `CraftingSystem.gd`: headless crafting-module voor station-nabijheidscontrole (`3×3`-omgeving), materiaal-invoerresolutie (inclusief Bronze- en Steel-legeringen), kwaliteitsworpen op basis van Crafting-skill (`Normal`, `Fine`, `Superior`, `Masterwork`) en live preview-tooltips.
- `CookingSystem.gd`: 3-ingrediënten voedingskookmodule bij een `Cooking Station` (`5t`, `2 Sta`) die `1–3` van de `7` ingrediënten combineert met Cooking-skill bonussen, Cooking + gekoppelde Learning XP en `+10%` tot `+30%` Potential-herstel.
- `GameSession.gd` uitgebreid met craften, koken, station-nabijheid (`get_nearby_stations`, `has_nearby_station`, `set_station_at`) en maaltijden eten (`eat_item`) voor Hongerherstel, gesommeerde attribuut-XP, attribuut- & vaardigheids-Potential-herstel en `[Craft]`/`[Cook]`/`[Eat]`-logformules.
- `CraftingModal.gd` (`C`-toets & `[C] Craft / Cook`-knop) met Crafting- en 3-Slot Cooking-tabbladen, toetsenbord- en muisbediening, materiaalkeuze en live preview-tooltips; plus `Eat [E]`-knop in `InventoryModal.gd` en 3 nieuwe retro WAV-SFX (`craft.wav`, `cook.wav`, `eat.wav`).
- Gedrags- & E2E-testsuite `tests/test_crafting_cooking.gd` (6 nieuwe tests; volledige suite 29 geslaagd, 0 gefaald) en visuele verificatie-screenshots (`crafting_modal.png`, `cooking_modal.png`).
- Tweetalige (EN/NL) schooldocumentatie bijgewerkt voor `v0.5.0`.

## [v0.4.0] — Inventaris, Uitrustingsvakken, Modulaire Item Factory & Grondstoffen Verzamelen
### Toegevoegd
- Externe JSON-tabellen voor `16` basis-itemtypes (`data/item_types.json`), `4` kwaliteitsniveaus (`data/qualities.json`), `7` ingrediënten (`data/ingredients.json`), `min_tool_hardness` hardheidscontrole (`data/materials.json`) en `wild_mushroom`-tegels (`data/tiles.json`), geladen via `DataRegistry.gd`.
- `ItemFactory.gd`: modulaire item-generator die dynamisch Power, Dice (`XdY+Z`), DV/PV/Pen, Durability, Weight, Value en geformatteerde tooltips berekent op basis van `Basis-itemtype + Materiaal + Kwaliteit + Crafting Skill`.
- `InventoryManager.gd`: beheert stapelbare en unieke items, draaggewicht per item gekoppeld aan encumbrance, items laten vallen, expliciete `Weapon`, `Armor` en `Accessory` uitrustingsvakken, geaggregeerde gevechtsbonussen, automatische keuze van het beste gereedschap (`find_best_tool`) en duurzaamheidsverlies/breken (`damage_tool`).
- Grondstoffen verzamelen in `GameSession.gd` (botsen of `E` interactie): bomen hakken (`3t`, `4 Sta`, Woodcutting + Strength XP), rotsen/ertsaders mijnen (`3t`, `5 Sta`, Mining + Strength XP, materiaalhardheid-gating, beste pikhouweel), vissen bij water (`3t`, `3 Sta`, Fishing + Perception XP), wilde bospaddenstoelen plukken (`1t`, `1 Sta`, Perception XP) en de Homestead Goat éénmaal per dag melken voor `Fresh Milk`.
- `InventoryModal.gd` (`I`-toets en `[I] Inventory`-knop op de HUD) met volledige toetsenbord- en muisondersteuning voor Uitrustingsvakken, Rugzaklijst, Item Inspector-tooltips, Uitrusten/Afdoen en Laten vallen, plus `[E] Interact / Gather`-knop op de HUD.
- Nieuwe `32×32` `wild_mushroom.png`-tegel en 5 retro WAV-SFX (`chop.wav`, `mine.wav`, `fish.wav`, `gather.wav`, `equip.wav`) in `tools/generate_assets.py` en `AudioManager.gd`.
- Gedragstestsuite `tests/test_inventory_gathering.gd`, uitgebreide `tests/test_scenes_e2e.gd` (17 geslaagd, 0 gefaald) en bijgewerkte `inventory_equipment.png` screenshot-capture.
- Tweetalige (EN/NL) schooldocumentatie bijgewerkt voor `v0.4.0`.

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
