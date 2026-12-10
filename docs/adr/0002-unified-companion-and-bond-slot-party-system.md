# Unified Companion and Bond Slot Party System

We need a companion, mount, and party combat system that fits *Echoes of the Wild*'s turn-based grid architecture and scales to future additions (more companions, Host symbiosis, companion gear) without rewriting core combat or map serialization.

We decided to:
1. **Unify Companions and Mounts** under one data-driven `Companion` schema (`data/companions.json` via `DataRegistry`), where a **Mount** is any **Companion** with `mountable: true` placed into a generic **Bond Slot** (`"riding"` now, extensible to `"host"` later).
2. **Own party state in `PartyManager`** (`scripts/sim/PartyManager.gd`) as the single source of truth for recruited roster, active party, camp bench, **Bond Slots**, and cross-map placement, rather than storing companion progression inside per-map entity arrays.
3. **Wire all party combat defense mechanics through `CombatSystem`'s three hook stages** (`pre_target_selection`, `pre_hit_redirect`, `post_mitigation_absorb`) instead of branching on companion logic inside `CombatSystem.resolve_attack`.

## Considered Options

- **Separate Mount & Pet classes**: Rejected because duplicating stats, HP, save serialization, and rendering across two hierarchies makes future *Elin*-style mechanics (mountable combat allies, Host symbiotes) brittle.
- **Map-entity-owned companions**: Rejected because Overworld ↔ Dungeon transitions, mounting (hiding map blocker), and camp benching would risk duplicating or losing companion XP/HP across `_maps`.

## Consequences

- `GameSession` registers party combat hooks automatically and syncs active unmounted companions onto the active map's entity list.
- `SaveSystem` serializes `party` as a top-level dictionary with backwards-compatible defaults when loading older saves.
- Future expansions (new companions, Host slot, companion equipment/attributes) extend `data/companions.json` and `PartyManager` without changing `CombatSystem.resolve_attack`.
