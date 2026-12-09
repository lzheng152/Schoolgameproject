# Technical Design Document (TDD) — Echoes of the Wild

**Version:** v0.2.0  
**Engine & Language:** Godot 4.7.2 Standard (`GL Compatibility`), statically typed GDScript  
**Display:** `1280×720` (`canvas_items` stretch, `Nearest` default texture filter for crisp `32×32` pixel art)

---

## 1. Architecture Overview

The project enforces a strict **Simulation / Presentation Separation**:

- **Headless Simulation Layer (`scripts/sim/`):**
  - `GameSession.gd`: Single facade owning seeded RNG, map grid, entities, player position, vitals, turn/day clock, and action log. Zero dependency on Godot scene nodes or rendering.
  - `DataRegistry.gd`: Read-only JSON loader reading external content tables from `data/` (`biomes.json`, `tiles.json`, `attributes.json`, `skills.json`, `materials.json`).
  - `OverworldGenerator.gd`: Deterministic seeded `30×30` generator producing two biomes, per-tile elevation, pond, starter homestead clearing, camp mat, Homestead Goat, and dungeon entrance with guaranteed connectivity.
- **Presentation & UI Layer (`scripts/ui/`, `scenes/`):**
  - `AppState.gd` (Autoload): Passes the active `GameSession` between `TitleScreen` and `Main`.
  - `AudioManager.gd` (Autoload): Plays bundled retro WAV SFX and safely no-ops when `DisplayServer.get_name() == "headless"`.
  - `TitleScreen.tscn` / `TitleScreen.gd`: Seed entry, New Game, Continue placeholder, Controls overlay, Quit.
  - `Main.tscn` / `Main.gd` + `WorldRenderer.gd`: Renders the `30×30` tile grid at `32×32` px (`2×` camera zoom), applies atmospheric `CanvasModulate` night tinting, binds keyboard controls, and refreshes the HUD.

## 2. Reproducible Asset Pipeline

`tools/generate_assets.py` is a zero-dependency Python 3 script (standard library `struct`, `zlib`, `wave`, `math`) that deterministically generates:
- 12 `32×32` RGBA PNG terrain tiles in `assets/tiles/`
- 2 `32×32` RGBA PNG entity sprites in `assets/sprites/`
- 5 synthesized retro WAV SFX files in `assets/audio/`

## 3. Automated Testing Strategy

Tests target public behavioral seams via Godot's headless CLI (`Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd`):
1. **Simulation Seam (`tests/test_game_session.gd`):** Verifies JSON registry loading, deterministic seeded world generation, movement/blocking, turn advancement, 240-turn day/night cycle, vitals, and action log.
2. **Real Scene Tree Seam (`tests/test_scenes_e2e.gd`):** Instantiates `TitleScreen.tscn` and `Main.tscn` in the real `SceneTree`, verifies UI controls, seed handoff, headless audio no-op, HUD updates, and night tint modulation.
3. **Visual Verification (`tests/capture_screenshots.gd`):** Renders `TitleScreen` and `Main` (Day & Night) at `1280×720` for pixel-art and layout inspection.
