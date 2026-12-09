# Ontwikkellogboek — Echoes of the Wild

## Mijlpaal v0.1.0 – v0.2.0: Walking Skeleton (Ticket #2)

### Doelen
- Een uitvoerbaar Godot 4.7.2-project opzetten (`1280×720`, scherpe `32×32` pixel art, retro WAV-SFX).
- De datagedreven JSON-registry (`DataRegistry`) en headless simulatiefacade (`GameSession`) implementeren.
- Het Titelscherm en de deterministische `30×30` bovenwereld met twee biomen, beweging, wachten, `240`-beurten dag/nachtcyclus, nachttint en HUD bouwen.
- De geautomatiseerde headless testrunner en tweetalige schooldocumentatie opzetten.

### Belangrijke Technische Keuzes & Lessen
- **Gepreloade Simulatie-afhankelijkheden:** Bij headless Godot-runs op een schone checkout (voordat `.godot/` globale `class_name`-verwijzingen cached) voorkomt expliciet preloaden (`const DataRegistryScript := preload(...)`) compileerfouten zonder de editor eerst te hoeven openen.
- **Expliciet Test-slaagsignaal:** `tests/test_runner.gd` vereist dat elke test `"OK"` retourneert, zodat een runtime-fout die `null` oplevert direct als fout wordt gemeld in plaats van een vals-positieve pass.
- **Robuust Laden van Textures:** `WorldRenderer` laadt textures via `ResourceLoader` met een fallback naar `Image.load_from_file`, zodat nieuw gegenereerde PNG's direct scherp worden getekend.
- **Visuele Verificatie:** Gerenderde `1280×720` screenshots gemaakt van het Titelscherm, de Bovenwereld (Dag) en de Bovenwereld (Nacht) om pixel-schaling, HUD-leesbaarheid en nachttint te controleren.

### Volgende Mijlpaal
- Ticket #4 (`v0.4.0`): Grondstoffen Verzamelen, Inventaris & Uitrusting.

---

## Mijlpaal v0.3.0: Karakterprogressie, Vitale Overlevingswaarden & Character Sheet (Ticket #3)

### Doelen
- De 6 attributen en 8 vaardigheden implementeren met *Elin*-stijl Potential-vermenigvuldigers (`20%–300%`), `round(50 * level^1.35)`-drempels, `-15%` Potential-daling bij level-up en `50%` gekoppelde XP naar het hoofdattribuut.
- De faalregels voor vitale waarden afdwingen: Stamina-uitputting, uithongering (HP-verlies & blokkade passief herstel), dynamisch tweetraps draaggewicht (`15 + Strength * 2` kg), 100-beurten slapen bij de slaapmat en vergevingsgezinde soft collapse bij HP = 0.
- De Character Sheet modal (`K`) bouwen met toetsenbord- en muisondersteuning en live XP/Potential-formules in de HUD Action Log.

### Belangrijke Technische Keuzes & Lessen
- **Zuivere Progressiemodule (`CharacterProgression.gd`):** Door attribuut-/vaardigheidsstatus en XP/Potential-wiskunde onder te brengen in `CharacterProgression`, blijft `GameSession` overzichtelijk en klaar voor maaltijd-Potential-boosts (`v0.6`) en opslaan/laden (`v1.0`).
- **Fractionele Honger-accumulator:** Door `_hunger_exact: float` op `0.25`/beurt bij te houden, verloopt de hongerafname over 240 beurten exact zonder afrondfouten, terwijl `int(ceil(_hunger_exact))` garandeert dat uithongering pas exact bij `0` Honger intreedt.
- **Dynamisch Modal-eigenaarschap:** Het instellen van `owner = self` vóór `unique_name_in_owner = true` op dynamisch aangemaakte modalknoppen zorgt voor betrouwbare `%NodeName`-opzoeking in Godot 4.
- **Visuele Verificatie:** `character_sheet.png` en `hud_progression_log.png` op `1280×720` gegenereerd en geïnspecteerd op leesbaarheid, kleurcodering van Potential en schone uitlijning zonder overlap.

---

## Mijlpaal v0.4.0: Inventaris, Uitrustingsvakken, Modulaire Item Factory & Grondstoffen Verzamelen (Ticket #4)

### Doelen
- Een schone, uitbreidbare datagedreven Modulaire Item Factory (`16` basistypes × `8` materialen × `4` kwaliteitsniveaus + `7` ingrediënten) en Inventaris-/Uitrustingssysteem (`Weapon`, `Armor`, `Accessory`) bouwen waarop Tickets #5–#8 direct kunnen voortbouwen.
- Alle verzamelacties implementeren: Woodcutting (bomen hakken), Mining (rotsen & ertsaders met materiaalhardheid-gating, automatische beste gereedschapskeuze en duurzaamheidsverlies), Fishing (watertegels → Perception), wilde paddenstoelen plukken en dagelijks de Homestead Goat melken.
- De Inventory & Equipment modal (`I`) opleveren met volledige toetsenbord- en muisbediening plus retro WAV-SFX voor verzamelen.

### Belangrijke Technische Keuzes & Lessen
- **Serialiseerbare, Zelfstandige Modules (`ItemFactory.gd` & `InventoryManager.gd`):** Het scheiden van item-generatie en inventaris-/uitrustingsstatus in eigen `RefCounted`-modules met `to_dict()`/`from_dict()` biedt Craften (`v0.5`), Koken/Landbouw (`v0.6`), Kisten (`v0.7`), Gevechten (`v0.8`) en Opslaan/Laden (`v1.0`) een stabiele API.
- **Datagedreven Materiaalhardheid-progressie:** Door `min_tool_hardness` in `data/materials.json` op te nemen ontgrendelt elke materiaalklasse netjes de volgende (`Wood` mijnt `Stone`, `Stone` mijnt `Copper`, `Copper` mijnt `Iron`, `Iron` mijnt `Silver`, `Steel/Silver` mijnt `Mithril`) zonder hardgecodeerde uitzonderingen.
- **Contextgevoelige Interactie (`E`) vs. Wachten (`Space`):** Door `E` (`interact()`) te scheiden van `Space` (`wait_turn()`) kunnen spelers met één toets de geit melken, paddenstoelen plukken of aangrenzende bronnen verzamelen, terwijl puur wachten en bump-to-gather behouden blijven.
- **Visuele Verificatie:** `inventory_equipment.png` en bijgewerkte `overworld_day.png` op `1280×720` gegenereerd en geïnspecteerd op scherpe paddenstoelsprites, 3-koloms Inventaris-lay-out en live encumbrance-updates.

---

## Mijlpaal v0.5.0: Materiaal-Craften, 5 Werkstations & 3-Ingrediënten Voedingskoken (Ticket #5)

### Doelen
- Alle 15 datagedreven materiaalrecepten leveren voor hand-craften en de 4 craftstations (`Workbench`, `Sawmill`, `Furnace`, `Anvil`) met kwaliteitsworpen op basis van Crafting-skill (`Normal`–`Masterwork`).
- 3-ingrediënten voedingskoken leveren bij een `Cooking Station` (`5` beurten, `2` stamina) en maaltijden eten met herstel van Honger, gesommeerde attribuut-XP en `+10%`–`+30%` attribuut- & vaardigheids-Potential.
- De Crafting & Cooking modal (`C`) bouwen met volledige toetsenbord- en muisondersteuning, live preview-tooltips, `Eat [E]` in de Inventaris en retro WAV-SFX.

### Belangrijke Technische Keuzes & Lessen
- **Toekomstbestendige Station-detectie (`get_nearby_stations`):** Door binnen de `3×3`-omgeving te controleren op `station_id`, `building_id`, `tile_id` en aangrenzende entiteiten werkt Ticket #5 direct samen met geplaatste gebouwen uit Ticket #7 zonder strakke koppeling.
- **Robuuste Facade-API voor Arrays:** Door `Array` te accepteren op `GameSession.cook_meal()` / `preview_cook()` en intern te normaliseren naar `Array[String]` ontstaan er geen GDScript-typefouten bij aanroepers met array-literals.
- **Visuele Verificatie:** `crafting_modal.png` en `cooking_modal.png` op `1280×720` gegenereerd en geïnspecteerd op scherpe typografie, station-status, kwaliteitskansen en 3-slot kookpreview.

---

## Mijlpaal v0.6.0: Landbouw & Verbeterde Zaadveredeling (Ticket #6)

### Doelen
- Een volledige datagedreven landbouwcyclus opleveren voor `Wheat` (1 dag), `Carrot` (2 dagen) en `Berry Bush` (3 dagen) in `data/crops.json`.
- Zaden planten op geldige vruchtbare grondtegels, visuele groeifasen over meerdere dagen, rijpe oogst voor Cooking-ingrediënten + Farming- & Endurance-XP en Farming-geschaalde zaadveredeling (`Normal` → `Fine` → `Superior` → `Masterwork`).
- Garanderen dat verbeterde zaden hun kwaliteitsniveau behouden in de inventaris en meetbaar betere opbrengst en voedingswaarde opleveren.

### Belangrijke Technische Keuzes & Lessen
- **Geïsoleerde `FarmingSystem.gd`-module:** Door akkerstatus, groeivoortgang en veredelingswiskunde onder te brengen in `FarmingSystem.gd` blijven wijzigingen in `GameSession.gd` minimaal en staan `to_dict()`/`from_dict()`-hooks klaar voor `v1.0` JSON-opslag.
- **Kwaliteitsgestapelde Zaden:** Via `ItemFactory`'s `stack_key = "seed::quality:crop_id"` stapelen Normal-, Fine-, Superior- en Masterwork-zaden netjes gescheiden met behoud van `quality_tier`, `yield_bonus` en `nutrition_bonus`.
- **Visuele Duidelijkheid:** 12 `32×32` geploegde akker- en groeifasetegels toegevoegd aan `tools/generate_assets.py` plus oogstranden en kwaliteitsmarkeringen in `WorldRenderer.gd`, geverifieerd met `farming_homestead.png`.

---

## Mijlpaal v0.7.0: Basisbouw, Opslagkisten & Slapen in Bed (Ticket #7)

### Doelen
- End-to-end nederzettingsbouw opleveren met alle 10 datagedreven bouwwerken in `data/structures.json`, toetsenbord- en muis-plaatsingspreviews (`B`), interactieve structuren (Deuren, Opslagkisten, Bedden) en werkstation-nabijheidscontroles voor Craften & Koken.

### Belangrijke Technische Keuzes & Lessen
- **Tweelaags Structuurmodel (`BuildingSystem.gd`):** Door geplaatste structuren te scheiden in `_floors` (`Wood Floor`) en `_objects` (`Wood Wall`, `Door`, `Storage Chest`, `Bed` en 5 werkstations) kunnen spelers houten vloeren onder muren, deuren, meubels en stations leggen met zuivere collisie en serialisatie (`to_dict`/`from_dict`).
- **`InventoryManager`-instantie per Kist:** Het hergebruiken van `InventoryManager` in elke geplaatste Opslagkist garandeert identiek stapelen, gewichtsberekening en JSON-serialisatie bij overdrachten tussen Rugzak en Kist.
- **Geünificeerde Slaapplek-detectie:** Door `GameSession.sleep_at_camp()` te laten controleren op `is_near_sleep_spot()` (Starter Camp Mat of elk geplaatst Bed) blijven de `R`-sneltoets, HUD `[R] Sleep`-knop en `E`-interactie met een Bed volledig consistent met 100-beurten slaapherstel.
- **Visuele Verificatie:** `build_menu.png`, `built_base_preview.png` en `chest_modal.png` op `1280×720` gegenereerd en geïnspecteerd op scherpe 32×32 structuursprites, groene plaatsingspreview en directe herberekening van draaggewicht in de Kist-modal.

---

## Mijlpaal v0.8.0: Persistente Ondergrondse Dungeon & Solo Elin Gevechten (Ticket #8)

### Doelen
- Een deterministische `20×20` ondergrondse grot-dungeon (`DungeonGenerator.gd`) bouwen met Iron-/Silver-/Mithril-aders, verhoogde richels, vijanden en een schatkist, waarbij beide kaarten hun volledige status behouden.
- De volledige solo *Elin*-gevechtspijplijn (`CombatSystem.gd`), drie JSON-gedreven vijandtypes (`data/enemies.json`, `EnemyAI.gd`), tegelhoogte-modifiers met hover-tooltips, Auto-Combat met Stamina Withstand, zwevende popups, loot drops en live Formulelog opleveren met schone `v2.0+` companion-hooks.

### Belangrijke Technische Keuzes & Lessen
- **Zuivere Gevechts- & AI-modules (`CombatSystem.gd`, `EnemyAI.gd`):** Door gevechtsformules en AI-beslissingen zuiver en RNG-geïnjecteerd te houden, is elke *Elin*-formule (80% DV-limiet, asymptotische+vlakke PV met Pen, post-hit max-die crits, hoogte-modifiers en companion-hooks) deterministisch en betrouwbaar getest.
- **Persistente Multi-Map-opslag in `GameSession`:** Door `_maps["overworld"]` en `_maps["dungeon"]` volledig bij te houden blijven gemijnde aders, verslagen vijanden, verkende tegels en geopende schatkisten behouden over trapovergangen, en keert de speler bij collapse in de dungeon veilig terug naar het startkamp in de bovenwereld.
- **Additieve HUD-bediening voor Parallelle Merge-hygiëne:** Het dynamisch aanmaken van de Auto-Combat-knoppen en Hover-tooltip in `Main.gd` voorkomt conflicten in `Main.tscn` terwijl zowel toetsenbord (`F`/`G`) als muis (rechtsklik op vijand, hover) direct werken.

---

## Mijlpaal v0.9.0: Volledige JSON Opslaan/Laden Persistentie & Pauzemenu (Ticket #9)

### Doelen
- Volledige single-slot JSON opslaan/laden-persistentie opleveren (`user://savegame.json` met instelbaar testpad) die elk simulatiesysteem over zowel de bovenwereld als de ondergrondse dungeon exact bewaart en herstelt.
- Het `Esc` Pauzemenu (`PauseMenuModal.gd`) bouwen met Resume, Save Game (`F5`), Load Game (`F9`), Controls-overlay en Return to Title Screen, plus een werkende `Continue`-knop op `TitleScreen.tscn`.

### Belangrijke Technische Keuzes & Lessen
- **Type-veilige JSON Round-Trip Normalisatie (`SaveSystem.gd`):** De JSON-parser van Godot leest alle getallen in als `float` en kent geen native `Vector2i`. Door `Vector2i <-> [x, y]`-conversie en integer-normalisatie te centraliseren in `SaveSystem`, `CharacterProgression`, `InventoryManager` en `FarmingSystem` blijft geladen spelstatus volledig identiek aan live status, terwijl `RandomNumberGenerator.state` als string wordt opgeslagen om 64-bits precisieverlies te voorkomen.
- **Stille Foutafhandeling met `JSON.new()`:** Door een expliciete `JSON.new().parse()`-instantie te gebruiken in plaats van `JSON.parse_string()` falen corrupte save-bestanden netjes (`ok: false, reason: "invalid_json"`) zonder engine-foutregels op stderr.
- **Geïsoleerde Save-paden voor Tests:** Door `set_save_file_path()` op `Main` en `TitleScreen` en een optionele `path`-parameter op `GameSession` aan te bieden, blijven geautomatiseerde E2E-tests volledig gescheiden van `user://savegame.json`.

---

## Mijlpaal v1.0.0: Volledige E2E-doorloop, Visuele UI-Audit & Eindoplevering (Ticket #10)

### Doelen
- Elk onderling verbonden spelsysteem verifiëren in één doorlopende echte scene-headless E2E-doorloop van `TitleScreen` tot Dungeon-gevechten, Opslaan/Laden en `TitleScreen` Continue.
- Alle 12 live gerenderde `1280×720` schermen en modals visueel inspecteren om elke UI-overlap, z-order-fout of tekstafsnijding te verhelpen.
- Versielabels (`v1.0.0`) en alle tweetalige Engelse & Nederlandse schooldocumenten (`GDD`, `TDD`, `DEVLOG`, `CHECKLIST`, `CHANGELOG`) afronden.

### Belangrijke Technische Keuzes & Lessen
- **Verbonden Echte Scene-doorloop (`tests/test_full_playthrough_e2e.gd`):** Het uitvoeren van één ononderbroken sessie over alle systemen legde realistische wisselwerkingen bloot (zoals het overbeladen raken bij bouwmaterialen totdat ze in de nieuw gebouwde Opslagkist worden gestort, en hardheidscontrole bij mijnbouw).
- **Waardevolle Visuele Screenshot-Audit:** Het vastleggen en inspecteren van alle 12 schermen via `tests/capture_screenshots.gd` ontdekte direct drie subtiele layoutfouten die headless unittests niet zien: (1) het dynamisch toegevoegde `AutoCombatPanel` werd boven geopende modals getekend, (2) de QuickBar-knoppen overlapten het Action Log-paneel op `1280×720`, en (3) `BuildBanner` raakte `TopRightInfo`. Na herstel en herinspectie waren alle 12 schermen volledig vrij van overlap.
- **Eindverificatie:** Alle **10** testsuites (**45** tests) slagen met 0 fouten, en alle 42 tegels, 5 sprites, 23 retro SFX, 12 JSON-tabellen, 14 simulatiemodules, 11 UI-modules en tweetalige documenten zijn volledig in lijn voor `v1.0.0`.
