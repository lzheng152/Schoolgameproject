# Development Log — Echoes of the Wild

## Milestone v0.1.0 – v0.2.0: Walking Skeleton (Ticket #2)

### Goals
- Stand up a runnable Godot 4.7.2 project (`1280×720`, crisp `32×32` pixel art, retro WAV SFX).
- Implement the data-driven JSON registry (`DataRegistry`) and headless simulation facade (`GameSession`).
- Build the Title Screen and deterministically seeded `30×30` two-biome Overworld with movement, waiting, `240`-turn day/night cycle, night tinting, and HUD.
- Establish the automated headless test runner and bilingual school documentation.

### Key Engineering Decisions & Lessons
- **Preloaded Simulation Dependencies:** In headless Godot runs on a fresh checkout (before `.godot/` caches `class_name` globals), preloading sibling scripts (`const DataRegistryScript := preload(...)`) guarantees reliable execution without editor pre-warming.
- **Explicit Test Pass Sentinel:** `tests/test_runner.gd` requires each test method to return `"OK"` so any runtime exception returning `null` is caught immediately as a failure rather than a false positive.
- **Texture Loading Resilience:** `WorldRenderer` loads textures via `ResourceLoader` with an `Image.load_from_file` fallback so newly generated PNGs render crisply even before editor import runs.
- **Visual Verification:** Captured `1280×720` rendered screenshots of Title Screen, Overworld (Day), and Overworld (Night) to confirm crisp pixel scaling, HUD legibility, and atmospheric night tinting.

### Next Milestone
- Ticket #3 (`v0.3.0`): Survival vitals mechanics, encumbrance, soft camp respawn, and Attribute/Skill/Potential progression system.
