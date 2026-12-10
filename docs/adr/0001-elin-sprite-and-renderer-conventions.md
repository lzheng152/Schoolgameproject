# ADR-0001: Elin-Inspired Sprite & Procedural Renderer Conventions

- **Status:** Accepted
- **Date:** 2026-12-10
- **Context:** Echoes of the Wild renders a `32×32` top-down/oblique pixel-art grid at `2×` camera zoom (`64×64` screen pixels) via `WorldRenderer` (`scripts/ui/WorldRenderer.gd`). Previously, all 5 entity sprites (`player`, `homestead_goat`, `forest_slime`, `goblin_raider`, `cave_golem`) were procedurally generated single-frame PNGs in `tools/generate_assets.py` with inconsistent baked shadows, no outlines, no directional facing, no motion feedback, and no Y-sorting.

## Decision

### 1. Sprite Canvas & Visual Style
- **Dimensions & Format:** `32×32` RGBA PNGs in `assets/sprites/` (crisp nearest-neighbor, lossless import).
- **Proportions & Palette:** Elin-inspired chibi proportions that read cleanly against the game's earthy, moderately desaturated terrain tiles.
- **Outlines:** Every entity sprite uses a `1px` dark-tinted outline (hue-shifted darker than the adjacent fill rather than pure black) for crisp silhouette readability in both daylight overworld and dark dungeon lighting.
- **Uniform Facing:** All entity sprites are authored **facing right** so `WorldRenderer` can apply `flip_h` consistently whenever an entity moves or attacks left.
- **No Baked Shadows:** Entity PNGs do **not** include baked ground shadows. Shadows are drawn by `WorldRenderer` directly on the tile floor so they stay grounded while sprites hop and bob.

### 2. Art Pipeline & Generator Hygiene
- Entity sprites in `assets/sprites/` are hand-crafted pixel art (authored via `bitstitch` MCP).
- `tools/generate_assets.py` skips generating `assets/sprites/` by default (unless explicitly requested via `--include-sprites`) so re-running the terrain/audio asset pipeline never overwrites hand-crafted entity sprites.

### 3. WorldRenderer Motion & Draw Order (`scripts/ui/WorldRenderer.gd`)
- **Y-Sorting:** All entities (player, NPCs/animals, monsters) are collected and sorted by tile `y` (with player drawn after co-located entities on the same row) so foreground characters naturally overlap those standing behind them.
- **Grounded Shadows:** `WorldRenderer` draws a soft translucent elliptical shadow at the base of each entity's tile before drawing the sprite.
- **Facing (`flip_h`):** `WorldRenderer` tracks each entity's horizontal facing from tile-position deltas and attack targets, flipping the sprite horizontally when facing left.
- **Procedural Elin-Feel Motion (UI-only visual state):**
  - **Idle breathing bob:** Subtle, phase-offset vertical bob + micro squash-and-stretch so every living entity feels alive.
  - **Movement hop:** Short parabolic hop + squash-and-stretch when an entity's tile position changes.
  - **Attack lunge:** Brief directional lunge toward the target tile when combat popups/attacks occur.
  - All visual interpolation/animation state lives strictly in `scripts/ui/WorldRenderer.gd` (preserving the `scripts/sim/` vs. `scripts/ui/` boundary in `CODING_STANDARDS.md`).

### 4. Entity Roster (v1.1 Sprite Pass)
- **Player (1):** `player.png` — Iconic Elin wanderer (teal/forest cloak, warm leather tunic & boots, backpack, expressive eyes; single sprite without paper-doll layering).
- **Monsters (6):** `forest_slime.png`, `goblin_raider.png`, `cave_golem.png` (upgraded) + `wild_wolf.png`, `cave_bat.png`, `dungeon_skeleton.png` (new, wired into `data/enemies.json` and spawners).
- **Animals & Companions (4):** `homestead_goat.png` (upgraded) + `homestead_chicken.png`, `loyal_hound.png`, `putit_pet.png` (new, placed as friendly homestead NPCs with Elin-style flavor-text interactions in the Action Log).

## Consequences
- **Positive:** Cohesive Elin-inspired silhouette and lively motion without multiplying art production cost by 4×/8× directional sprite sheets.
- **Trade-off:** Equipped gear does not visually change the player sprite (paper-doll layering deferred to a future ADR).
- **Reversibility:** Two-way door — `WorldRenderer` remains texture-driven, so multi-frame sheets or tall sprites can be added later without changing simulation data.
