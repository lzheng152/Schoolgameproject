# Echoes of the Wild

A 2D top-down sandbox survival roguelike RPG inspired by *Elin*, with a modular widget-driven interface and hidden-formula presentation.

## UI & Interface

**HUD Widget**:
A self-contained, toggleable, draggable interface panel on the gameplay screen (such as Vitals, **Minimap**, **Hotbar**, World Clock, **Action Log**, or Hover Inspector).
_Avoid_: HUD box, overlay, card, module

**Widget Manager**:
The control panel that lists every **HUD Widget**, toggles its visibility, toggles the **Widget Lock**, and resets the layout to default.
_Avoid_: HUD settings, layout modal

**Widget Lock**:
The layout state that prevents accidental dragging of **HUD Widgets** during normal play.
_Avoid_: Seal, freeze, pin mode

**Floating Window**:
A draggable, non-blocking menu panel (such as Inventory, Character Sheet, Crafting, Build, or Chest) that opens over the live world and can stay open side-by-side with other **Floating Windows**.
_Avoid_: Modal, popup, fullscreen menu

**Hotbar**:
A quick-access **HUD Widget** holding slotted tools, consumables, or actions for single-key or single-click use.
_Avoid_: Toolbelt, quickbar, action bar

**Minimap**:
A compact **HUD Widget** showing the player's position and surrounding terrain on the active Overworld or Underground Cavern map.
_Avoid_: Radar, world map

**Action Log**:
A scrollable **HUD Widget** that narrates gameplay events (combat, gathering, progression, crafting) in plain RPG prose without exposing raw math formulas.
_Avoid_: Formula log, combat math log, console

## Progression & Presentation

**Player-Facing Stat**:
A clean game value shown in menus and tooltips (such as HP, MP, Stamina, Hunger, DV, PV, Dice, Quality, or Carry Weight) while its underlying calculation formula stays hidden.
_Avoid_: Formula breakdown, raw equation

**Potential**:
A growth modifier (`20%–300%`) on each Attribute and Skill that governs how fast it improves and is restored by eating cooked meals or resting.
_Avoid_: XP multiplier, learning formula

## Party & Companions

**Party**:
The active group made up of the player and up to a capped number of **Companions** traveling and fighting together.
_Avoid_: Squad, team, group

**Companion**:
A recruited ally who travels in the **Party**, fights using an autonomous **Stance**, and can optionally fill a **Bond Slot** such as a **Mount**.
_Avoid_: Pet, follower, merc, NPC ally

**Mount**:
A **Companion** with riding capability that carries the player on the same tile while mounted.
_Avoid_: Steed, vehicle, ride

**Bond Slot**:
A shared-tile attachment between the player and a **Companion**: either **Riding** (a **Mount**) or **Host** (a shoulder-perched **Symbiote**).
_Avoid_: Mount slot, link slot

**Host**:
The shoulder **Bond Slot** that carries a small **Symbiote** **Companion** on the player's tile, shielding them from direct attacks while granting their passive **Host** bonus.
_Avoid_: Symbiosis slot, shoulder slot, carry slot

**Symbiote**:
A small **Companion** capable of attaching to the **Host** **Bond Slot** to share the player's tile and lend a passive combat bonus.
_Avoid_: Shoulder pet, parasite, host pet

**Companion Gear**:
Equipment (`weapon`, `armor`, `accessory`) transferred from the player's backpack into a **Companion**'s equipment slots to boost their combat stats.
_Avoid_: Pet gear, ally loadout, follower items

**Stance**:
The tactical behavior setting (`Aggressive`, `Defensive`, `Passive`) that governs how an active **Companion** picks targets and moves in combat.
_Avoid_: Mode, AI preset, tactic

**Downed**:
The incapacitated state of a **Companion** at `0 HP`, removing them from combat until revived by rest or healing.
_Avoid_: Dead, KO, fainted

## Character Creation & Runs

**Run Mode**:
The death-handling rule chosen at character creation: `Standard` (soft-collapse back to camp) or `Permadeath` (character death ends the run and deletes the run save).
_Avoid_: Difficulty mode, hardcore flag, ironman setting

**Race**:
The player's biological lineage chosen at character creation, determining base attributes, **Potential** modifiers, sprite appearance, and permanent racial **Feats**.
_Avoid_: Species, ancestry, origin

**Class**:
The player's starting profession chosen at character creation, acting as an *Elin*-style launchpad that sets starting skills, **Potential** boosts, starting equipment, and permanent class **Feats** without locking out future skills.
_Avoid_: Job, vocation, archetype, build

**Feat**:
A permanent passive or active trait granted by a **Race** or **Class** (such as *Mana Body* or equipment weight limits) that defines a build's unique mechanics.
_Avoid_: Perk, talent, passive, quirk

**Spell**:
An active magical ability fueled by MP that can be slotted on the **Hotbar** and cast on the grid.
_Avoid_: Skill, magic move, incantation

**Spellbook**:
A readable item that permanently teaches a **Spell** to the player regardless of starting **Class**.
_Avoid_: Tome, scroll, grimoire

## Economy & Trade

**Gold**:
The weightless currency (`g`) carried by the player and spent or earned when trading with the **Traveling Merchant**.
_Avoid_: Coins, money, cash, gp, wallet

**Traveling Merchant**:
A scheduled camp visitor who arrives near the homestead on alternating days during daytime to buy player items and offer rotating **Merchant Stock**.
_Avoid_: Shopkeeper, vendor, trader, peddler

**Merchant Stock**:
The rotating set of supplies, seeds, gear, materials, and **Spellbooks** offered by the **Traveling Merchant** during a single visit.
_Avoid_: Shop inventory, wares, catalog

**Buyback**:
The same-visit list of items the player sold to the **Traveling Merchant**, reclaimable at their original sell price until the merchant departs.
_Avoid_: Undo sale, refund list, return bin

**Dismantling**:
Breaking down a material-based piece of equipment or tool into a portion of its primary raw material instead of selling it for **Gold**.
_Avoid_: Salvaging, scrapping, recycling, deconstructing

## Exploration & Threats

**Fog of War**:
The three-state tile visibility system (**Unexplored**, **Shrouded**, **Visible**) that conceals unseen terrain and hides roaming enemies outside active **Vision Radius**.
_Avoid_: Shadow map, visibility mask, darkness overlay

**Vision Radius**:
The maximum tile distance the player can currently see with clear line of sight, shaped by time of day, Underground Cavern depth, and **Perception**.
_Avoid_: Sight range, view distance, light radius

**Nocturnal Prowler**:
A roaming enemy that spawns in the wilds at nightfall and slips back into the wilds at dawn if unengaged.
_Avoid_: Night mob, night spawn, nocturnal monster

**Camp Raid**:
A periodic night-time assault every third night starting Day 3 in which raiders march toward the player's homestead camp.
_Avoid_: Base attack, siege, wave event

## Dungeons & Bosses

**Dungeon**:
A named multi-floor underground site entered from the Overworld, containing progressively tougher **Floors** and culminating in a **Boss** encounter.
_Avoid_: Instance, cave, nefia, zone

**Floor**:
A single level inside a **Dungeon**, identified by depth, persistent during an expedition, and connected to neighboring levels by stairs.
_Avoid_: Level, stage, layer, room

**Boss**:
A unique multi-phase guardian stationed on a **Dungeon**'s deepest **Floor**, featuring telegraphed special attacks and a dedicated health bar.
_Avoid_: Miniboss, elite, champion, final mob

**Return Portal**:
A surface exit unlocked in the **Boss** chamber upon defeat that brings the **Party** straight back to the **Dungeon**'s Overworld entrance.
_Avoid_: Escape rope, teleporter, warp pad, fast travel

**Telegraph**:
A one-turn ground warning highlighting the exact tiles a **Boss**'s special attack will strike on the following turn.
_Avoid_: AoE indicator, danger zone, cast preview

**Boss Reward Chest**:
A locked chest in the **Boss** chamber that unlocks upon defeating the **Boss** to award a **Class Set** and display the dungeon clear summary.
_Avoid_: Boss loot box, victory chest, clear cache

**Class Set**:
A cohesive three-piece set of high-tier equipment (weapon, armor, and accessory) tailored to a **Class** and rolled from a weighted **Boss** reward table upon clearing a **Dungeon**.
_Avoid_: Starter kit, tier set, boss bundle, relic set
