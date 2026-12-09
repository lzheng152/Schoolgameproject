# Game Design Document (GDD) — Echoes of the Wild

**Versie:** v0.3.0 (Karakterprogressie, Vitale Overlevingswaarden & Character Sheet)  
**Engine:** Godot 4.7.2 (Standard, statisch getypeerde GDScript)  
**Genre:** 2D Top-Down Sandbox Survival Roguelike RPG (geïnspireerd door *Elin*)

---

## 1. Concept op hoofdlijnen

*Echoes of the Wild* plaatst een solospeler in een deterministisch gegenereerde (`seeded`) bovenwereld van `30×30` tegels met twee biomen, een start-erf (*homestead*) en een aparte ondergrondse grot-dungeon van `20×20` (gepland in latere mijlpalen). Elke actie verbruikt discrete beurten binnen een dag/nachtcyclus van `240` beurten, terwijl de weergave vloeiend draait op 60 FPS in een `1280×720` scherp pixel-art venster (`32×32` tegels).

## 2. Kernpijlers (v1.0 Roadmap)

1. **Deterministische Wereldgeneratie:** Elke wereld is reproduceerbaar via een seed, met *Lush Meadow & Forest* (inclusief watervijver) en hoger gelegen *Rocky Highlands* (met ertsaders en een dungeoningang).
2. **Beurtgebaseerde Overlevingslus:** De wereldtijd tikt alleen vooruit wanneer de speler een actie uitvoert (1 beurt per stap of wachten, 3 beurten voor verzamelen, 5 beurten voor craften/koken, 100 beurten voor slapen).
3. **Verbonden Sandbox-Systemen:** Verzamelen, modulair craften op basis van materialen, koken met 3 ingrediënten, landbouw, basisbouw, attribuut-/vaardigheidsprogressie met *Potential*-vermenigvuldigers en solo *Elin*-stijl beurtgebaseerde gevechten.
4. **Transparantie & Uitlegbaarheid:** Een live *Action & Formula Log* op de HUD maakt formules en spelregels zichtbaar tijdens het spelen en bij schoolpresentaties.

## 3. Geïmplementeerde Scope (v0.1.0 – v0.2.0)

- **Titelscherm (`scenes/TitleScreen.tscn`):**
  - **New Game** met optionele wereld-seed (getal of tekst die deterministisch wordt gehasht, of willekeurig wanneer leeg).
  - **Continue** (uitgeschakelde placeholder totdat JSON opslaan/laden in v1.0 wordt toegevoegd).
  - **Controls**-overlay met toetsenbordbesturing en beurtregels.
  - **Quit**-knop.
- **Seeded `30×30` Bovenwereld (`OverworldGenerator`):**
  - **Lush Meadow & Forest:** Gras, bloemenweiden, bosgrond, bomen, een zoetwatervijver en een 5×5 start-erf met een **Starter Camp Mat** en **Homestead Goat**.
  - **Rocky Highlands:** Hoogte per tegel (`1`–`2`), hooglandruggen, rotsblokken, ertsaders en de **Cavern Dungeon Entrance**.
- **Besturing & Beurtplanning:**
  - `WASD` / Pijltjestoetsen: Tegel voor tegel bewegen (`1` beurt per geldige stap; botsingen kosten `0` beurten).
  - `Space` / `E`: Wachten (`1` beurt).
  - `Esc`: Terug naar het Titelscherm.
- **Dag/Nachtcyclus:**
  - `240` beurten per dag: **Dag** (`0–159`) en **Nacht** (`160–239`) met atmosferische nachtverkleuring (`CanvasModulate`).
- **HUD:**
  - Vitale waarden (Gezondheid, Stamina, Honger, Draaggewicht `15 + Strength * 2` kg met live status Normaal / Overbelast / Te Zwaar).
  - Wereldstatus (Dag, Beurt `X/240`, Dag/Nacht, Bioom, Tegelhoogte, Coördinaten, Seed).
  - Sneltoetshints, klikbare knoppen `[K] Character Sheet` en `[R] Sleep at Camp (100t)`, en een scrollbare, kleurgecodeerde Action & Formula Log.

## 4. Karakterprogressie & Vitale Overlevingswaarden (v0.3.0)

- **6 Attributen & 8 Vaardigheden (`CharacterProgression`):**
  - Attributen: `Strength`, `Endurance`, `Dexterity`, `Perception`, `Learning`, `Magic`.
  - Vaardigheden (met gekoppeld hoofdattribuut): `Mining (STR)`, `Woodcutting (STR)`, `Crafting (DEX)`, `Cooking (LER)`, `Farming (END)`, `Swordsmanship (STR)`, `Evasion (DEX)`, `Fishing (PER)`.
  - Alle attributen en vaardigheden starten op **Level 1** met **100% Potential** (begrensd op `20%–300%`).
  - Effectieve XP-winst: `base_xp * (potential / 100.0)`; drempel voor volgend niveau: `round(50 * level^1.35)` (Lv1: `50`, Lv2: `127`, Lv3: `220`).
  - Bij een level-up daalt de Potential met `-15%` (minimum `20%`). Het gebruiken van een vaardigheid geeft `50%` gekoppelde basis-XP aan het bijbehorende attribuut.
  - Alle XP-winsten, Potential-vermenigvuldigers en level-ups tonen live formule-uitwerkingen in de HUD Action Log.
- **Vitale Overlevingswaarden & Faalregels:**
  - **Stamina-uitputting:** Bij `0` Stamina worden beweging en fysieke acties geblokkeerd met een duidelijke waarschuwing totdat de speler rust (`Space`/`E` indien gevoed) of slaapt.
  - **Honger & Uithongering:** Honger neemt geleidelijk af per beurt (`0.25`/beurt). Bij `0` Honger wordt passief herstel geblokkeerd en verliest de speler geleidelijk HP.
  - **Tweetraps Draaggewicht (Encumbrance):** Draagcapaciteit is `15 + Strength * 2` kg (groeit dynamisch mee met Strength). Bij `100%–150%` belasting kost elke beweging/actie `+2` extra stamina; boven `150%` wordt beweging geblokkeerd.
  - **Slapen op de Slaapmat (`R`):** Slapen op of naast de Starter Camp Mat spoelt `100` beurten vooruit, herstelt volledige Stamina en gedeeltelijke Gezondheid (`+30` HP), en verbruikt beperkt Honger (`-15`).
  - **Vergevingsgezinde Soft Collapse (HP = 0):** De speler ontwaakt de volgende ochtend (`Dag + 1`, `Beurt 0`) bij de Starter Camp Mat met `50%` HP en `50%` Stamina zonder enige voortgang te verliezen.
- **Character Sheet Modal (`K`):**
  - Opent/sluit via `K`, `Esc` of muisklik op `[K] Character Sheet` / `Close [K / Esc]`, en toont alle 6 attributen, 8 vaardigheden, XP-voortgangsbalken, kleurgecodeerde Potential %, draagcapaciteit-formule en actuele vitale status.

## 5. Inventaris, Uitrusting, Modulaire Items & Verzamelen (v0.4.0)

- **Modulaire Item Factory (`ItemFactory`):**
  - Genereert dynamisch items uit **16 basis-itemtypes** (`axe`, `pickaxe`, `fishing_rod`, `sword`, `dagger`, `spear`, `armor`, `helm`, `ring`, `amulet`, `log`, `ore`, `ingot`, `ingredient`, `meal`, `seed`), **8 materialen** (`Wood` t/m `Mithril`) en **4 kwaliteitsniveaus** (`Normal`, `Fine`, `Superior`, `Masterwork`).
  - Berekent Power, dobbelsteenschade (`XdY+Z`), DV, PV, Pen, Durability, Weight en Value dynamisch uit JSON-vermenigvuldigers.
- **Inventaris & Uitrusting (`InventoryManager` & `InventoryModal`):**
  - Ondersteunt stapelen van grondstoffen/verbruiksartikelen, unieke uitrustingsstukken, gewicht per item gekoppeld aan Draaggewicht & Encumbrance, items laten vallen, uitgebreide Inspector-tooltips en 3 expliciete uitrustingsvakken (`Weapon`, `Armor`, `Accessory`).
  - Opent via `I` of de `[I] Inventory`-knop met volledige toetsenbord- (`Omhoog`/`Omlaag`, `Enter` uitrusten, `X` laten vallen, `I`/`Esc` sluiten) en muisondersteuning.
- **Grondstoffen Verzamelen:**
  - **Bomen Hakken:** Botsen of `E` (`3` beurten, `4` stamina) — kiest automatisch de beste Bijl, verbruikt duurzaamheid, levert `Wood Log` en geeft `Woodcutting` + gekoppelde `Strength` XP.
  - **Rotsen & Ertsaders Mijnen:** Botsen of `E` (`3` beurten, `5` stamina) — kiest automatisch het beste Pikhouweel, controleert materiaalhardheid (`tool_hardness >= min_tool_hardness`), verbruikt duurzaamheid, levert Stone/Copper/Iron/Silver/Mithril Ore en geeft `Mining` + gekoppelde `Strength` XP.
  - **Vissen:** Botsen tegen water of `E` (`3` beurten, `3` stamina) — kiest automatisch de beste Vishengel, levert `River Fish` en geeft `Fishing` + gekoppelde `Perception` XP.
  - **Plukken & Melken:** Pluk wilde `Wild Mushroom`-plekken (`1` beurt, `1` stamina, `Perception` XP); melk de `Homestead Goat` éénmaal per dag (`1` beurt, `1` stamina) voor `Fresh Milk`.

## 6. Opslaan/Laden Persistentie & Pauzemenu (v0.9.0)

- **Single-Slot JSON Opslaan/Laden (`user://savegame.json`):**
  - **Quick-Save (`F5`) & Quick-Load (`F9`):** Slaat direct de volledige voortgang op of herstelt deze met HUD-statusmeldingen, zwevende `SAVED!`/`LOADED!`-popups, Action Log-bevestiging en een retro `save.wav`-geluidseffect.
  - **Pauzemenu (`Esc`):** Drukken op `Esc` wanneer er geen spelmodal open staat opent het Pauzemenu (`Resume Game`, `Save Game [F5]`, `Load Game [F9]`, `Controls` en `Return to Title Screen`) met volledige toetsenbord- (`W`/`S`/Pijltjes + `Enter`/`Space`) en muisondersteuning.
  - **Titelscherm `Continue`:** Detecteert automatisch een bestaand save-bestand, toont opgeslagen `Dag`- en `Beurt`-metadata op de knop en hervat exact de opgeslagen wereldstatus over bovenwereld en dungeon.
