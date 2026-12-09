# Echoes of the Wild (`v1.0.0`)

A 2D top-down sandbox survival roguelike RPG inspired by *Elin*, built in **Godot 4.7.2** with statically typed GDScript and a data-driven JSON architecture.

## Highlights
- **Deterministic Seeded Worlds:** `30×30` two-biome Overworld (Lush Meadow & Forest + elevated Rocky Highlands) and persistent `20×20` Underground Cavern Dungeon.
- **Turn-Based Survival & Progression:** `240`-turn Day/Night cycle, 4 survival vitals (HP, Stamina, Hunger, two-tier Encumbrance), 6 Attributes, 8 Skills, and *Elin*-style Potential multipliers (`20%–300%`) with live HUD Formula Logs.
- **Interconnected Sandbox Systems:** Resource gathering (chopping, hardness-gated mining, fishing, foraging, daily goat milking), modular item factory (16 types × 8 materials × 4 quality tiers), 15 crafting recipes across 5 stations, 3-ingredient nutrition cooking, crop farming with seed quality breeding, 10-structure base building with Storage Chests & Bed sleeping, solo *Elin* combat (dice, DV/PV/Pen, crits, elevation, Auto-Combat + Stamina Withstand), and single-slot JSON save/load (`F5`/`F9`, `Esc` Pause Menu, Title Screen `Continue`).
- **Crisp Pixel Art & Retro Audio:** `42` tiles, `5` entity sprites, and `23` retro WAV SFX generated reproducibly via `tools/generate_assets.py`.

## Running the Game & Automated Tests
- **Play:** Open `project.godot` in Godot `4.7.2` and run (`scenes/TitleScreen.tscn`).
- **Headless Test Suite (10 suites, 45 tests):**
  ```powershell
  Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd
  ```
- **Visual Screenshot Harness (12 screens at `1280×720`):**
  ```powershell
  $env:SCREENSHOT_OUT_DIR = "./screenshots"
  Godot_v4.7.2-stable_win64_console.exe --path . --script res://tests/capture_screenshots.gd
  ```

## Bilingual School Documentation
- **English:** [`docs/en/GDD.md`](docs/en/GDD.md) · [`docs/en/TDD.md`](docs/en/TDD.md) · [`docs/en/DEVLOG.md`](docs/en/DEVLOG.md) · [`docs/en/CHECKLIST.md`](docs/en/CHECKLIST.md) · [`docs/en/CHANGELOG.md`](docs/en/CHANGELOG.md)
- **Nederlands:** [`docs/nl/GDD.md`](docs/nl/GDD.md) · [`docs/nl/TDD.md`](docs/nl/TDD.md) · [`docs/nl/DEVLOG.md`](docs/nl/DEVLOG.md) · [`docs/nl/CHECKLIST.md`](docs/nl/CHECKLIST.md) · [`docs/nl/CHANGELOG.md`](docs/nl/CHANGELOG.md)
