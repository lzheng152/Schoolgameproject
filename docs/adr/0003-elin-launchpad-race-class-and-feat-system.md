# Elin-Style Launchpad Race, Class, and Feat System

We chose an *Elin*/DCSS-style soft launchpad model for **Races** and **Classes** over rigid class locks: any character can eventually train any skill, equip any gear (unless restricted by a racial **Feat** like Fairy's weight cap), and learn any **Spell** from **Spellbooks**, while starting **Race** and **Class** permanently define base stats, **Potential** nudges, starting gear, and signature **Feats**. This fits the game's existing **Potential**-driven sandbox progression and enables emergent hybrid builds without duplicating skill trees.

## Considered Options

- **Rigid class archetypes (ToME-style)**: Hard weapon/armor restrictions and locked class talent trees. Rejected because it clashes with the existing sandbox crafting/gathering loop and makes every new class expensive to maintain.
- **Classless point-buy (Caves of Qud-style)**: Full mutation/stat allocation at creation. Rejected for V1 because discrete **Race** × **Class** pairings are faster to pick, easier to randomize, and clearer to read in plain RPG prose.

## Consequences

- Character identity relies on mechanically distinct **Feats** (e.g., *Mana Body*, *Ambush*, *Fairy Weight Cap*) rather than equipment prohibitions.
- Data definitions live in JSON (`data/races.json`, `data/classes.json`, `data/spells.json`) alongside existing `data/item_types.json`, keeping simulation headless and testable.
