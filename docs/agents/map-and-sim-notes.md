# Map & Simulation Notes

Quick navigation notes for placing homestead entities and working in `scripts/sim/`.

## Reserved Homestead Coordinates

`OverworldGenerator.HOMESTEAD_CENTER` is `Vector2i(8, 12)` (`5×5` clearing `x: 6..10, y: 10..14`). Several integration tests assume specific tiles around the homestead are clear:

- `(6, 11)` — `test_save_load.gd` places `wood_floor` at `camp_mat + (-1, 0)`.
- `(10, 12)` — `test_hud_layout.gd` and `test_review_fixes.gd` build structures and spawn test enemies at `player_start + (2, 0)`.
- Occupied by default: `camp_mat` `(7, 11)`, `player_start` `(8, 12)`, `homestead_goat` `(9, 11)`, `homestead_chicken` `(10, 10)`, `loyal_hound` `(6, 14)`, `putit_pet` `(10, 14)`, `traveling_merchant` `(7, 14)`.

Place new homestead NPCs or landmarks away from `(6, 11)` and `(10, 12)`.

## Simulation Module Ownership (`scripts/sim/`)

- `GameSession.gd`: Top-level facade (turn loop, map state, Fog of War visibility, Night Threats, Dismantling, Save/Load orchestration).
- `MerchantSystem.gd`: Traveling Merchant visit schedule, deterministic Merchant Stock, Buyback, and Buy/Sell pricing.
- `PartyManager.gd`: Companion roster, active Party, Bond Slots (`riding`, `host`), Companion Gear, and combat defense hooks.
- `CombatSystem.gd` / `EnemyAI.gd`: Tabletop combat resolution and enemy AI behaviors.
- `InventoryManager.gd` / `ItemFactory.gd` / `CraftingSystem.gd` / `CookingSystem.gd`: Items, stacking, equipment, recipes, meals.
- `FarmingSystem.gd` / `BuildingSystem.gd` / `SaveSystem.gd`: Crops, structures/chests, JSON persistence (including per-map metadata).
- `DataRegistry.gd` / `DungeonGenerator.gd`: JSON catalog loading (`data/*.json`) and deterministic multi-floor cavern / `boss_sanctum` generation.

## Dungeon & Boss Seams

- **Catalogs:** `data/dungeons.json` (ordered **Floors**, `reset_policy`, `reward_table_id`), `data/class_sets.json` (**Class Set** reward tables), `data/enemies.json` (including reusable **Boss** phases/telegraphs).
- **Map identity & persistence:** `GameSession.is_in_dungeon()` reads active map metadata (`is_dungeon`, `dungeon_id`, `depth`, landmark coords) persisted by `SaveSystem`; see `docs/adr/0004-data-driven-multi-floor-dungeons-and-boss-rewards.md`.
