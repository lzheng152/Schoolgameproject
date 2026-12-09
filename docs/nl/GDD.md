# Game Design Document (GDD) — Echoes of the Wild

**Versie:** v0.2.0 (Walking Skeleton Mijlpaal)  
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
  - Vitale waarden (Gezondheid, Stamina, Honger, Draaggewicht `15 + Strength * 2` kg).
  - Wereldstatus (Dag, Beurt `X/240`, Dag/Nacht, Bioom, Tegelhoogte, Coördinaten, Seed).
  - Sneltoetshints en een scrollbare, kleurgecodeerde Action Log.
