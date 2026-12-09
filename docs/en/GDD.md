# Game Design Document (GDD) — Echoes of the Wild

**Version:** v0.3.0 (Character Progression, Survival Vitals & Character Sheet)  
**Engine:** Godot 4.7.2 (Standard, statically typed GDScript)  
**Genre:** 2D Top-Down Sandbox Survival Roguelike RPG (inspired by *Elin*)

---

## 1. High-Level Concept

*Echoes of the Wild* places a solo player in a deterministically seeded `30×30` two-biome overworld with a starter homestead clearing and a separate `20×20` underground cavern dungeon (planned in later milestones). Every action consumes discrete turns within a `240`-turn day/night cycle while rendering runs smoothly at 60 FPS in a `1280×720` crisp pixel-art viewport (`32×32` tiles).

## 2. Core Pillars (v1.0 Roadmap)

1. **Deterministic Seeded Exploration:** Every world can be reproduced via a seed, featuring Lush Meadow & Forest (with a freshwater pond) and elevated Rocky Highlands (with ore veins and a dungeon entrance).
2. **Turn-Based Survival Loop:** World time advances strictly when the player acts (1 turn per step/wait, 3 turns for gathering, 5 turns for crafting/cooking, 100 turns for sleeping).
3. **Interconnected Sandbox Systems:** Gathering, modular material crafting, 3-ingredient cooking, crop farming, base building, attribute/skill progression with Potential multipliers, and solo *Elin*-style turn-based combat.
4. **Transparency & Explainability:** A live Action & Formula Log on the HUD makes mechanics and calculations visible during play and presentations.

## 3. Implemented Scope (v0.1.0 – v0.2.0)

- **Title Screen (`scenes/TitleScreen.tscn`):**
  - **New Game** with optional world seed (integer or text hashed deterministically, or random if blank).
  - **Continue** (disabled placeholder until single-slot JSON save/load lands in v1.0).
  - **Controls** overlay documenting keyboard bindings and turn rules.
  - **Quit** button.
- **Seeded `30×30` Overworld (`OverworldGenerator`):**
  - **Lush Meadow & Forest:** Grass, wildflower meadows, forest floor, timber trees, freshwater pond, and a 5×5 starter homestead clearing with a **Starter Camp Mat** and **Homestead Goat**.
  - **Rocky Highlands:** Per-tile elevation (`1`–`2`), highland ridges, boulder outcrops, ore veins, and the **Cavern Dungeon Entrance**.
- **Controls & Turn Scheduling:**
  - `WASD` / Arrow Keys: Move tile-by-tile (`1` turn per valid step; blocked bumps spend `0` turns).
  - `Space` / `E`: Wait (`1` turn).
  - `Esc`: Return to Title Screen.
- **Day/Night Cycle:**
  - `240` turns per day: **Day** (`0–159`) and **Night** (`160–239`) with smooth dusk/dawn atmospheric night tinting (`CanvasModulate`).
- **HUD:**
  - Vitals bars & values (Health, Stamina, Hunger, Carry Weight `15 + Strength * 2` kg with live Normal / Encumbered / Overburdened status).
  - World status (Day, Turn `X/240`, Day/Night, Biome, Tile Elevation, Coordinates, Seed).
  - Quick-key hints, clickable `[K] Character Sheet` and `[R] Sleep at Camp (100t)` buttons, and a color-coded scrollable Action & Formula Log.

## 4. Character Progression & Survival Vitals (v0.3.0)

- **6 Attributes & 8 Skills (`CharacterProgression`):**
  - Attributes: `Strength`, `Endurance`, `Dexterity`, `Perception`, `Learning`, `Magic`.
  - Skills (with linked parent attribute): `Mining (STR)`, `Woodcutting (STR)`, `Crafting (DEX)`, `Cooking (LER)`, `Farming (END)`, `Swordsmanship (STR)`, `Evasion (DEX)`, `Fishing (PER)`.
  - Every attribute and skill starts at **Level 1** with **100% Potential** (clamped `20%–300%`).
  - Effective XP gain: `base_xp * (potential / 100.0)`; level threshold: `round(50 * level^1.35)` (Lv1: `50`, Lv2: `127`, Lv3: `220`).
  - Leveling up reduces Potential by `-15%` (minimum `20%`). Using a skill grants `50%` linked base XP to its parent attribute.
  - All XP gains, Potential multipliers, and level-ups print live formula breakdowns in the HUD Action Log.
- **Survival Vitals & Failure Rules:**
  - **Stamina Exhaustion:** Reaching `0` Stamina blocks movement and physical actions with a clear warning until restored via waiting (`Space`/`E` when fed) or sleeping.
  - **Hunger & Starvation:** Hunger drains gradually over turns (`0.25`/turn). At `0` Hunger, passive recovery is blocked and starvation drains HP each turn.
  - **Two-Tier Encumbrance:** Capacity is `15 + Strength * 2` kg (scaling dynamically as Strength levels up). `100%–150%` load adds `+2` stamina cost per move/action; `>150%` blocks movement.
  - **Camp Mat Sleep (`R`):** Sleeping on or beside the Starter Camp Mat advances `100` turns, restores full Stamina and partial Health (`+30` HP), and consumes modest Hunger (`-15`).
  - **Forgiving Soft Collapse (HP = 0):** Player awakens at the Starter Camp Mat the next morning (`Day + 1`, `Turn 0`) at `50%` HP and `50%` Stamina without deleting any progression or world state.
- **Character Sheet Modal (`K`):**
  - Opens/closes via `K`, `Esc`, or mouse click on `[K] Character Sheet` / `Close [K / Esc]`, displaying all 6 attributes, 8 skills, XP progress bars, color-coded Potential %, carry capacity formula, and live vitals summary.

## 5. Inventory, Equipment, Modular Items & Gathering (v0.4.0)

- **Modular Item Factory (`ItemFactory`):**
  - Dynamically generates items from **16 base item types** (`axe`, `pickaxe`, `fishing_rod`, `sword`, `dagger`, `spear`, `armor`, `helm`, `ring`, `amulet`, `log`, `ore`, `ingot`, `ingredient`, `meal`, `seed`), **8 materials** (`Wood` through `Mithril`), and **4 quality tiers** (`Normal`, `Fine`, `Superior`, `Masterwork`).
  - Computes Power, tabletop weapon dice (`XdY+Z`), DV, PV, Pen, Durability, Weight, and Value dynamically from JSON multipliers.
- **Inventory & Equipment (`InventoryManager` & `InventoryModal`):**
  - Supports stacking resources/consumables, unique gear instances, per-item weight feeding into Carry Weight & Encumbrance, item dropping, rich Inspector tooltips, and 3 explicit equipment slots (`Weapon`, `Armor`, `Accessory`).
  - Opened via `I` or `[I] Inventory` HUD button with full keyboard (`Up`/`Down`, `Enter` to equip, `X` to drop, `I`/`Esc` to close) and mouse support.
- **Resource Gathering:**
  - **Chopping Trees:** Bump or `E` (`3` turns, `4` stamina) — auto-selects best Axe, consumes durability, yields `Wood Log`, awards `Woodcutting` + linked `Strength` XP.
  - **Mining Boulders & Ore Veins:** Bump or `E` (`3` turns, `5` stamina) — auto-selects best Pickaxe, enforces material hardness gating (`tool_hardness >= min_tool_hardness`), consumes durability, yields Stone/Copper/Iron/Silver/Mithril Ore, awards `Mining` + linked `Strength` XP.
  - **Fishing:** Bump water or `E` (`3` turns, `3` stamina) — auto-selects best Fishing Rod, yields `River Fish`, awards `Fishing` + linked `Perception` XP.
  - **Foraging & Milking:** Forage `Wild Mushroom` patches (`1` turn, `1` stamina, `Perception` XP); milk the starter `Homestead Goat` once per day (`1` turn, `1` stamina) for `Fresh Milk`.

## 6. Save/Load Persistence & Pause Menu (v0.9.0)

- **Single-Slot JSON Save/Load (`user://savegame.json`):**
  - **Quick-Save (`F5`) & Quick-Load (`F9`):** Instantly serialize or restore the entire playthrough with HUD toast feedback, floating `SAVED!`/`LOADED!` popups, Action Log confirmation, and a retro chime SFX (`save.wav`).
  - **Pause Menu (`Esc`):** Pressing `Esc` when no gameplay modal is open opens the Pause Menu (`Resume Game`, `Save Game [F5]`, `Load Game [F9]`, `Controls`, and `Return to Title Screen`) with full keyboard (`W`/`S`/Arrows + `Enter`/`Space`) and mouse support.
  - **Title Screen `Continue`:** Automatically detects an existing save file, displays saved `Day` and `Turn` metadata on the button, and resumes the exact saved world state across overworld and dungeon maps.
