# Game Design Document (GDD) — Echoes of the Wild

**Versie:** v1.0.0 (Eindversie)  
**Engine:** Godot 4.7.2 (Standard, statisch getypeerd GDScript)  
**Genre:** 2D Top-Down Sandbox Survival Roguelike RPG (geïnspireerd door *Elin*)

---

## 1. Concept op Hoofdlijnen

*Echoes of the Wild* plaatst een solospeler in een deterministisch gegenereerde `30×30` bovenwereld met twee biomen, een startnederzetting en een aparte `20×20` persistente ondergrondse grot-dungeon. Elke actie verbruikt discrete beurten binnen een dag-/nachtcyclus van `240` beurten, terwijl de weergave vloeiend draait op 60 FPS in een `1280×720` scherpe pixel-art viewport (`32×32` tegels). Verzamelen, modulair materiaal-craften, 3-ingrediënten voedingskoken, landbouw met zaadveredeling, basisbouw, karakterprogressie met *Elin*-Potential-multipliers, solo *Elin*-gevechten en single-slot JSON opslaan/laden vormen één samenhangende overlevingslus.

## 2. Kernpijlers

1. **Deterministische Verkenning via Seed:** Elke wereld is reproduceerbaar via een seed, met Lush Meadow & Forest (zoetwatervijver, wilde paddenstoelen, bomen en startkamp) en verhoogde Rocky Highlands (ertsaders en grot-ingang).
2. **Beurtgebaseerde Overlevingslus:** Wereldtijd verstrijkt uitsluitend wanneer de speler handelt (`1` beurt per stap/aanval/wachten, `3` beurten voor verzamelen, `5` beurten voor craften/koken, `100` beurten voor slapen).
3. **Verbonden Sandbox-Systemen:** Verzamelen voedt craften en basisbouw; landbouw en verzamelen voeden 3-ingrediënten koken; maaltijden herstellen Honger, leveren Attribuut-XP en vullen Potential aan; gesmede uitrusting en hogere vaardigheden bereiden de speler voor op de ondergrondse dungeon.
4. **Transparantie & Uitlegbaarheid:** Een kleurgecodeerde live Action & Formula Log op de HUD toont XP-, Potential-, craft-, kook- en *Elin*-gevechtsberekeningen in real time voor spelers en de schoolpresentatie.

## 3. Wereld, Besturing & Dag-/Nachtcyclus

- **Titelscherm (`scenes/TitleScreen.tscn`):**
  - **New Game** met optionele wereld-seed (getal of tekst deterministisch gehasht, of willekeurig indien leeg).
  - **Continue** (detecteert automatisch `user://savegame.json`, toont opgeslagen Dag/Beurt-metadata en hervat de opgeslagen sessie).
  - **Controls**-overlay met toetsenbordbindingen en beurtregels.
  - **Quit**-knop.
- **Seeded `30×30` Bovenwereld (`OverworldGenerator`):**
  - **Lush Meadow & Forest:** Gras, bloemenweiden, bosgrond, bomen, wilde paddenstoelen, zoetwatervijver en een `5×5` startkamp met een **Starter Camp Mat** en **Homestead Goat**.
  - **Rocky Highlands:** Hoogte per tegel (`1–2`), richels, rotsblokken, koper-/ijzeraders en de **Cavern Dungeon Entrance**.
- **Besturing (Toetsenbord-eerst + Volledige Muisondersteuning):**
  - `WASD` / Pijltjestoetsen: Tegel-voor-tegel bewegen (`1` beurt) of tegen grondstoffen/vijanden/kisten lopen voor directe interactie.
  - `E`: Contextgevoelig Interacteren / Verzamelen / Oogsten / Melken / Trappen.
  - `Space`: Wachten (`1` beurt).
  - `I`: Inventaris & Uitrusting (`Weapon`, `Armor`, `Accessory`).
  - `C`: Craften & 3-Slot Voedingskoken.
  - `K`: Karakterblad (6 Attributen, 8 Vaardigheden, Potential %).
  - `B`: Bouwmenu & live plaatsingspreview.
  - `R`: Slapen (`100` beurten) nabij Starter Camp Mat of geplaatst Bed.
  - `F` / `G` (of Rechtsklik op vijand): Auto-Combat aan/uit / Strategie wisselen (`Balanced`, `Aggressive`, `Defensive`).
  - `F5` / `F9`: Quick-Save / Quick-Load (`user://savegame.json`).
  - `Esc`: Sluit actief venster/bouwmodus of open Pauzemenu.
- **Dag-/Nachtcyclus:** `240` beurten per dag — **Dag** (`0–159`) en **Nacht** (`160–239`) met atmosferische nachttint (`CanvasModulate`), dagelijkse gewasgroei en verhoogde nachtelijke vijand-aggro.

## 4. Karakterprogressie & Vitale Waarden

- **6 Attributen & 8 Vaardigheden (`CharacterProgression`):**
  - Attributen: `Strength`, `Endurance`, `Dexterity`, `Perception`, `Learning`, `Magic`.
  - Vaardigheden (bovenliggend attribuut): `Mining (STR)`, `Woodcutting (STR)`, `Crafting (DEX)`, `Cooking (LER)`, `Farming (END)`, `Swordsmanship (STR)`, `Evasion (DEX)`, `Fishing (PER)`.
  - Startstatus: Level `1`, `100%` Potential (begrensd op `20%–300%`).
  - Effectieve XP: `base_xp * (potential / 100.0)`; leveldrempel: `round(50 * level^1.35)` (Lv1: `50`, Lv2: `127`, Lv3: `220`).
  - Level-up verlaagt Potential met `-15%` (minimum `20%`). Vaardigheidsgebruik levert `50%` gekoppelde basis-XP op aan het bovenliggende attribuut.
- **Overlevingsregels:**
  - **Stamina-uitputting:** Bij `0` Stamina worden beweging en fysieke acties geblokkeerd tot herstel door rusten/eten/slapen.
  - **Honger & Uithongering:** Daalt `0.25`/beurt. Bij `0` Honger vervalt passief herstel en veroorzaakt honger HP-verlies.
  - **Tweelaagse Encumbrance:** Draagcapaciteit is `15 + Strength * 2` kg. `100%–150%` kost `+2` extra stamina per actie; `>150%` blokkeert beweging.
  - **Slapen (`R`):** Verstrijkt `100` beurten, herstelt volledige Stamina en gedeeltelijk HP (`+30`) tegen beperkte Honger (`-15`).
  - **Zachte Roguelike Collapse (HP = 0):** Speler ontwaakt de volgende ochtend (`Dag + 1`, `Beurt 0`) op het startkamp met `50%` HP en `50%` Stamina zonder verlies van voortgang.

## 5. Modulaire Items, Inventaris & Verzamelen

- **Modulaire Item Factory (`ItemFactory`):** Combineert **16 basis-itemtypes**, **8 materialen** (`Wood` t/m `Mithril`) en **4 kwaliteitsniveaus** (`Normal`, `Fine`, `Superior`, `Masterwork`) om Power, dobbelstenen (`XdY+Z`), DV, PV, Pen, Durability, Gewicht en Waarde dynamisch te berekenen.
- **Inventaris & Uitrusting (`InventoryManager`, `InventoryModal`):** Stapelbare grondstoffen/verbruiksartikelen, unieke uitrusting, gewichtsdoorrekening naar Encumbrance, laten vallen, Inspector-tooltips en 3 uitrustingsvakken (`Weapon`, `Armor`, `Accessory`).
- **Verzamel-loops:** Houthakken (`3b`, `4 Sta`), Mijnen met hardheidscontrole (`3b`, `5 Sta`), Vissen (`3b`, `3 Sta`), Wilde paddenstoelen plukken (`1b`, `1 Sta`) en de Homestead Goat dagelijks melken (`1b`, `1 Sta`).

## 6. Materiaal-Craften & 3-Ingrediënten Koken

- **15 Datagedreven Recepten (`data/recipes.json`):** Basisgereedschap kan overal met de hand worden gemaakt (`5b`, `3 Sta`); geavanceerde recepten vereisen `3×3`-nabijheid van geplaatste werkstations (`Workbench`, `Sawmill`, `Furnace`, `Anvil`). Kwaliteitsworpen schalen met Crafting-skill en leveren Crafting + Dexterity XP op.
- **3-Ingrediënten Koken (`CookingSystem`):** Bij een `Cooking Station` (`5b`, `2 Sta`) combineer je `1–3` van de `7` ingrediënten (`Wheat`, `Meat`, `Fish`, `Mushroom`, `Carrot`, `Berries`, `Milk`) met Cooking-schaalbonussen en Cooking + Learning XP.
- **Maaltijden Eten:** Herstelt Honger, kent opgetelde Attribuut-XP toe en herstelt `+10%` tot `+30%` Potential op de betrokken attributen en gekoppelde vaardigheden.

## 7. Landbouw & Zaadveredeling

- **3 Gewassen (`data/crops.json`):** `Wheat` (1 dag), `Carrot` (2 dagen) en `Berry Bush` (3 dagen), elk met 4 visuele groeifasen (`Planted` → `Sprout` → `Growing` → `Mature`) op vruchtbare bovenwereldgrond.
- **Zaadveredeling:** Oogsten levert kookingrediënten, Farming + Endurance XP en een met Farming-skill schalende kans op betere zaadkwaliteit (`Normal` → `Fine` → `Superior` → `Masterwork`), die extra oogstopbrengst en hogere voedingswaarde oplevert.

## 8. Basisbouw, Opslagkisten & Slapen in Bed

- **10 Datagedreven Bouwwerken (`data/structures.json`):** `Wood Floor`, `Wood Wall`, `Door`, `Storage Chest`, `Bed` en 5 werkstations (`Cooking Station`, `Workbench`, `Sawmill`, `Furnace`, `Anvil`).
- **Bouwmenu (`B`):** Plaatsingspreview met toetsenbord en muis (groene/rode geldigheidshighlight). Geplaatste werkstations ontgrendelen direct recepten en geplaatste Bedden bieden 100-beurten slaapherstel.

## 9. Persistente Ondergrondse Dungeon & Solo *Elin* Gevechten

- **Seeded `20×20` Grot (`DungeonGenerator`):** Meerdere kamers met `dungeon_stairs_up`, verhoogde `cavern_ledge`-tegels, `Iron`/`Silver`/`Mithril`-aders, een `treasure_chest` en vijanden. Beide kaarten bewaren volledige status over overgangen.
- **3 Vijandtypes (`data/enemies.json`, `EnemyAI`):** `Forest Slime` (`Predator`), `Goblin Raider` (`Thief`) en `Cave Golem` (`Warrior`).
- **Solo *Elin* Gevechtspijplijn (`CombatSystem`):** Dobbelstenen (`XdY+Z`), To-Hit vs. DV (`80%` limiet), asymptotische + vlakke PV-mitigatie met `Pen`, post-hit Critical Hits, tegelhoogte (`Higher Ground` / `Lower Ground`), Auto-Combat (`Balanced`/`Aggressive`/`Defensive`) met **Stamina Withstand** (`1 HP` overleving voor `15` Stamina) en schone `v2.0+` companion-hooks.

## 10. Opslaan/Laden Persistentie & Pauzemenu

- **Single-Slot JSON Persistentie (`user://savegame.json`):** Quick-Save (`F5`), Quick-Load (`F9`), `Esc` Pauzemenu (`Resume`, `Save Game`, `Load Game`, `Controls`, `Return to Title Screen`) en Titelscherm `Continue` herstellen de gehele simulatiestatus verliesvrij over bovenwereld en dungeon.
