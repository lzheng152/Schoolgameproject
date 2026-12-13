# Data-Driven Multi-Floor Dungeons & Class-Weighted Boss Rewards

We model every **Dungeon** in `data/dungeons.json` as an ordered list of **Floor** definitions generated lazily on first descent, stored in `_maps` with per-map metadata (`is_dungeon`, `dungeon_id`, `depth`, landmark coordinates) rather than a single hardcoded `"dungeon"` map ID. Defeating a **Dungeon**'s final **Boss** unlocks a **Return Portal** and a **Boss Reward Chest** that rolls a 3-piece **Class Set** (weighted 60% toward the player's **Class**, 10% for each other **Class**) instead of ending the game, and **Dungeons** with `reset_policy: "on_clear"` regenerate with a fresh seed on the next Overworld entry after a clear so players can farm sets and future expansions can add new **Dungeons** or **Floors** purely via JSON and sprites.

## Considered Options

- **One-shot Victory Screen ending**: Rejected because *Echoes of the Wild* is a sandbox survival roguelike; a repeatable **Class Set** power-up gives immediate progression value and leaves room for future higher-tier **Dungeons**.
- **Regenerating Floors on every exit**: Rejected because players need to retreat to camp mid-expedition to craft, cook, and rest without losing Depth 1–2 progress; resetting only after a full **Boss** clear (`reset_policy: "on_clear"`) balances expedition persistence with farmability.
- **Pre-generating all Floors at new-game startup**: Rejected to keep save files compact and let legacy v2.0 saves migrate cleanly by mapping `"dungeon"` to Depth 1 and generating deeper **Floors** on demand.

## Consequences

- `GameSession.is_in_dungeon()` checks map metadata instead of `_active_map_id == "dungeon"`.
- `SaveSystem` must serialize and deserialize per-map metadata alongside tiles and entities, and migrate legacy `"dungeon"` saves to Depth 1 (placing stairs down if absent).
- Leaving the **Boss** **Floor** before defeating the **Boss** resets the **Boss** to full HP and Phase 1 on re-entry to prevent hit-and-run cheese, while keeping cleared rooms persistent.
