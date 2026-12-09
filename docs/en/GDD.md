# Game Design Document (GDD) — Echoes of the Wild

**Version:** v1.0.0 (Final Release)  
**Engine:** Godot 4.7.2 (Standard, statically typed GDScript)  
**Genre:** 2D Top-Down Sandbox Survival Roguelike RPG (inspired by *Elin*)

---

## 1. High-Level Concept

*Echoes of the Wild* places a solo player in a deterministically seeded `30×30` two-biome overworld with a starter homestead clearing and a separate `20×20` persistent underground cavern dungeon. Every action consumes discrete turns within a `240`-turn day/night cycle while rendering runs smoothly at 60 FPS in a `1280×720` crisp pixel-art viewport (`32×32` tiles). Gathering, modular material crafting, 3-ingredient nutrition cooking, crop farming with seed breeding, base building, character progression with *Elin*-style Potential multipliers, solo *Elin* combat, and single-slot JSON save/load form one interconnected survival loop.

## 2. Core Pillars

1. **Deterministic Seeded Exploration:** Every world can be reproduced via a seed, featuring Lush Meadow & Forest (with a freshwater pond, wild mushrooms, timber trees, and starter homestead) and elevated Rocky Highlands (with ore veins and a Cavern Dungeon Entrance).
2. **Turn-Based Survival Loop:** World time advances strictly when the player acts (`1` turn per step/attack/wait, `3` turns for gathering, `5` turns for crafting/cooking, `100` turns for sleeping).
3. **Interconnected Sandbox Systems:** Gathering feeds crafting and base building; farming and hunting/foraging feed 3-ingredient cooking; meals restore Hunger, award Attribute XP, and replenish Potential; forged gear and higher skills prepare the player for the underground dungeon.
4. **Transparency & Explainability:** A color-coded live Action & Formula Log on the HUD prints XP, Potential, crafting, cooking, and *Elin* combat calculations in real time for playability and school presentation.

## 3. World, Controls & Day/Night Cycle

- **Title Screen (`scenes/TitleScreen.tscn`):**
  - **New Game** with optional world seed (integer or text hashed deterministically, or random if blank).
  - **Continue** (automatically detects `user://savegame.json`, displays saved Day/Turn metadata, and resumes the saved session).
  - **Controls** overlay documenting keyboard bindings and turn rules.
  - **Quit** button.
- **Seeded `30×30` Overworld (`OverworldGenerator`):**
  - **Lush Meadow & Forest:** Grass, wildflower meadows, forest floor, timber trees, wild mushrooms, freshwater pond, and a `5×5` starter homestead clearing with a **Starter Camp Mat** and **Homestead Goat**.
  - **Rocky Highlands:** Per-tile elevation (`1–2`), highland ridges, boulder outcrops, copper/iron ore veins, and the **Cavern Dungeon Entrance**.
- **Controls (Keyboard-First + Full Mouse Support):**
  - `WASD` / Arrow Keys: Move tile-by-tile (`1` turn) or bump to gather/attack/open chests.
  - `E`: Context-sensitive Interact / Gather / Harvest / Milk / Stairs.
  - `Space`: Wait (`1` turn).
  - `I`: Inventory & Equipment modal (`Weapon`, `Armor`, `Accessory`).
  - `C`: Crafting & 3-Slot Nutrition Cooking modal.
  - `K`: Character Sheet modal (6 Attributes, 8 Skills, Potential %).
  - `B`: Homestead Build Menu & live placement preview.
  - `R`: Sleep (`100` turns) near Starter Camp Mat or placed Bed.
  - `F` / `G` (or Right-Click Enemy): Toggle Auto-Combat / Cycle Strategy (`Balanced`, `Aggressive`, `Defensive`).
  - `F5` / `F9`: Quick-Save / Quick-Load (`user://savegame.json`).
  - `Esc`: Close active modal/placement or open Pause Menu.
- **Day/Night Cycle:** `240` turns per day — **Day** (`0–159`) and **Night** (`160–239`) with smooth dusk/dawn atmospheric tinting (`CanvasModulate`), daily crop growth, and heightened nocturnal enemy aggro.

## 4. Character Progression & Survival Vitals

- **6 Attributes & 8 Skills (`CharacterProgression`):**
  - Attributes: `Strength`, `Endurance`, `Dexterity`, `Perception`, `Learning`, `Magic`.
  - Skills (parent attribute): `Mining (STR)`, `Woodcutting (STR)`, `Crafting (DEX)`, `Cooking (LER)`, `Farming (END)`, `Swordsmanship (STR)`, `Evasion (DEX)`, `Fishing (PER)`.
  - Initial state: Level `1`, `100%` Potential (clamped `20%–300%`).
  - Effective XP: `base_xp * (potential / 100.0)`; next-level threshold: `round(50 * level^1.35)` (Lv1: `50`, Lv2: `127`, Lv3: `220`).
  - Level-up decays Potential by `-15%` (floor `20%`). Using a skill grants `50%` linked base XP to its parent attribute.
- **Survival Vitals & Forgiving Failure Rules:**
  - **Stamina Exhaustion:** Reaching `0` Stamina blocks movement and physical actions until restored by resting/eating/sleeping.
  - **Hunger & Starvation:** Drains `0.25`/turn. At `0` Hunger, passive recovery is blocked and starvation drains HP each turn.
  - **Two-Tier Encumbrance:** Carry capacity is `15 + Strength * 2` kg. `100%–150%` load adds `+2` stamina cost per move/action; `>150%` blocks movement.
  - **Camp Mat / Bed Sleep (`R`):** Advances `100` turns, restores full Stamina and partial HP (`+30`), and consumes modest Hunger (`-15`).
  - **Soft Roguelike Collapse (HP = 0):** Player awakens at the overworld Homestead Camp next morning (`Day + 1`, `Turn 0`) at `50%` HP and `50%` Stamina without deleting any progress.

## 5. Modular Items, Inventory & Resource Gathering

- **Modular Item Factory (`ItemFactory`):** Combines **16 base item types**, **8 materials** (`Wood`, `Stone`, `Copper`, `Bronze`, `Iron`, `Steel`, `Silver`, `Mithril`), and **4 quality tiers** (`Normal`, `Fine`, `Superior`, `Masterwork`) to dynamically compute Power, tabletop weapon dice (`XdY+Z`), DV, PV, Pen, Durability, Weight, and Value.
- **Inventory & Equipment (`InventoryManager`, `InventoryModal`):** Stackable resources/consumables, unique gear instances, per-item weight feeding Encumbrance, item dropping, rich Inspector tooltips, and 3 equipment slots (`Weapon`, `Armor`, `Accessory`).
- **Gathering Loops:**
  - **Woodcutting:** Chop trees (`3t`, `4 Sta`) → `Wood Log` + Woodcutting/Strength XP (auto-best Axe, consumes durability).
  - **Mining:** Mine boulders & ore veins (`3t`, `5 Sta`) → Stone/Copper/Iron/Silver/Mithril Ore + Mining/Strength XP (auto-best Pickaxe, enforces material hardness gating).
  - **Fishing:** Fish at water (`3t`, `3 Sta`) → `River Fish` + Fishing/Perception XP.
  - **Foraging & Milking:** Forage `Wild Mushroom` (`1t`, `1 Sta`, Perception XP); milk the starter `Homestead Goat` once per day (`1t`, `1 Sta`) for `Fresh Milk`.

## 6. Material Crafting & 3-Ingredient Nutrition Cooking

- **15 Data-Driven Recipes (`data/recipes.json`):** Basic survival tools hand-craft anywhere (`5t`, `3 Sta`), while advanced smelting, woodworking, and forging require `3×3` adjacency to placed stations (`Workbench`, `Sawmill`, `Furnace`, `Anvil`). Quality tier rolls scale with Crafting skill and award Crafting + linked Dexterity XP.
- **3-Ingredient Cooking (`CookingSystem`):** At a `Cooking Station` (`5t`, `2 Sta`), combine `1–3` of `7` ingredients (`Wheat`, `Meat`, `Fish`, `Mushroom`, `Carrot`, `Berries`, `Milk`) with Cooking-skill scaling and Cooking + Learning XP.
- **Eating Meals:** Restores Hunger, awards summed ingredient Attribute XP, and restores `+10%` to `+30%` Potential to the meal's attributes and their linked skills, logged with `[Eat]` breakdowns.

## 7. Farming & Improved Seed Breeding

- **3 Farmable Crops (`data/crops.json`):** `Wheat` (1 day), `Carrot` (2 days), and `Berry Bush` (3 days), each progressing across 4 visual growth stages (`Planted` → `Sprout` → `Growing` → `Mature`) on fertile overworld soil.
- **Seed Breeding:** Harvesting mature crops yields Cooking ingredients, awards Farming + Endurance XP, and rolls Farming-skill-scaled seed quality upgrades (`Normal` → `Fine` → `Superior` → `Masterwork`). Improved seeds persist their quality tier in distinct inventory stacks and grant bonus harvest yield and ingredient nutrition when grown.

## 8. Base Building, Storage Chests & Bed Sleeping

- **10 Data-Driven Buildables (`data/structures.json`):** `Wood Floor` (floor layer), `Wood Wall` (impassable), `Door` (passability toggle), `Storage Chest` (per-chest inventory modal), `Bed` (100-turn sleep recovery), and 5 stations (`Cooking Station`, `Workbench`, `Sawmill`, `Furnace`, `Anvil`).
- **Build Menu (`B`):** Keyboard and mouse placement preview with green/red validity highlight and top HUD status banner. Placed stations automatically satisfy Crafting/Cooking proximity checks.

## 9. Persistent Underground Dungeon & Solo *Elin* Combat

- **Seeded `20×20` Cavern (`DungeonGenerator`):** Multi-room underground dungeon featuring `dungeon_stairs_up`, elevated `cavern_ledge` tiles, `Iron`/`Silver`/`Mithril` ore veins, a reward `treasure_chest`, and enemies. Both maps persist depleted nodes, explored tiles, slain enemies, and looted chests across transitions.
- **3 Enemy Archetypes (`data/enemies.json`, `EnemyAI`):** `Forest Slime` (`Predator` AI), `Goblin Raider` (`Thief` AI with pilfering and retreat), and `Cave Golem` (`Warrior` AI with heavy Daze blows).
- **Solo *Elin* Combat Pipeline (`CombatSystem`):** Tabletop dice (`XdY+Z`), To-Hit vs. DV (`80%` dodge cap), asymptotic + flat PV mitigation partially bypassed by `Pen`, post-hit Critical Hits (max weapon die, `Perception` scaling, `+25%` vs. Dazed, `100%` vs. Asleep), tile elevation Height Adjustment (`Higher Ground` / `Lower Ground`), Auto-Combat (`Balanced`/`Aggressive`/`Defensive`) with incoming mitigation and **Stamina Withstand** (survive lethal hits at `1 HP` by spending `15` Stamina), and clean `v2.0+` companion hooks (`pre_target_selection`, `pre_hit_redirect`, `post_mitigation_absorb`).

## 10. Save/Load Persistence & Pause Menu

- **Single-Slot JSON Persistence (`user://savegame.json`):** Quick-Save (`F5`), Quick-Load (`F9`), `Esc` Pause Menu (`Resume`, `Save Game`, `Load Game`, `Controls`, `Return to Title Screen`), and Title Screen `Continue` restore the entire simulation state losslessly across both overworld and dungeon maps.
