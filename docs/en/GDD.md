# Game Design Document (GDD) — Echoes of the Wild

**Version:** v0.2.0 (Walking Skeleton Milestone)  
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
  - Vitals bars & values (Health, Stamina, Hunger, Carry Weight `15 + Strength * 2` kg).
  - World status (Day, Turn `X/240`, Day/Night, Biome, Tile Elevation, Coordinates, Seed).
  - Quick-key hints and a color-coded scrollable Action Log.
