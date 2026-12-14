# Echoes of the Wild (`v2.0.0`)

A 2D top-down sandbox survival roguelike RPG inspired by *Elin*, built in **Godot 4.7.2** with statically typed GDScript, a modular HUD/Floating Window interface, and a data-driven JSON architecture.

## Download & Play (Windows — No Godot Required)
- **Download Latest Release (`v2.0.0`):** https://github.com/lzheng152/Schoolgameproject/releases/tag/v2.0.0
  - **Quick Play:** Download `Echoes_of_the_Wild.exe` and double-click to play immediately.
  - **Install with Desktop & Start Menu Shortcut:** Download `Echoes_of_the_Wild_v2.0.0_Windows.zip`, unzip it, and run `Install_Desktop_Shortcut.bat`.

## Highlights
- **Character Creation & Builds:** Choose Name, optional World Seed, **Run Mode** (`Standard` soft-collapse vs. `Permadeath` run-over epitaph deleting save), **5 Races** (`Human`, `Elf`, `Dwarf`, `Beastkin`, `Fairy`), **5 Classes** (*Elin*-style launchpads: `Warrior`, `Rogue`, `Ranger`, `Mage`, `Executioner`), and **10 mechanical Feats**.
- **Deterministic Seeded Worlds & Real Fog of War:** `30×30` two-biome Overworld (Lush Meadow & Forest + elevated Rocky Highlands) and persistent `20×20` Underground Cavern Dungeon with three-state **Fog of War** (`Unexplored` / `Shrouded` / `Visible`), dynamic **Vision Radius** (Day/Night/Dungeon + Perception), **Nocturnal Prowlers**, and periodic **Camp Raids** starting Day 3.
- **Turn-Based Survival & Progression:** `240`-turn Day/Night cycle, 5 vitals (`HP`, `MP`, `Stamina`, `Hunger`, two-tier `Carry Weight`), 6 Attributes, 10 Skills (`Mining`, `Woodcutting`, `Crafting`, `Cooking`, `Farming`, `Swordsmanship`, `Archery`, `Casting`, `Evasion`, `Fishing`), and *Elin*-style **Potential** multipliers (`20%–300%`) with formula-free RPG prose.
- **Combat, Ranged & Magic:** Melee weapons (`Sword`, `Dagger`, `Spear` 2-tile reach, `Greataxe`, `Mace`), Ranged combat (`Bow` + `Arrows`, `Throwing Knife`, Bresenham LOS & targeting overlay), and Magic (`Staff` + 4 **Spells**: `Arcane Bolt`, `Ember Burst` 3×3 AoE, `Mend`, `Phase Step`, learnable via **Spellbooks** and persistently pinnable to the **Hotbar**).
- **Party, Bond Slots & Companion Gear:** 4 recruitable **Companions** (`Loyal Hound`, `Putit Pet`, `Homestead Goat`, `Homestead Chicken`) with autonomous **Stances**, **Riding** (**Mount**) and **Host** (**Symbiote**) **Bond Slots**, 3-slot **Companion Gear** (`Weapon`, `Armor`, `Accessory`), and daily **Fresh Milk** & **Fresh Egg** gathering.
- **Economy, Crafting, Farming & Fishing:** Weightless **Gold** currency, scheduled **Traveling Merchant** with rotating **Merchant Stock** & same-visit **Buyback**, **Dismantling** surplus gear into raw materials, 25 crafting recipes across 5 stations, 3-ingredient nutrition cooking across 9 ingredients, crop farming with seed breeding, rod-scaled **Fishing** with quality catches & sunken loot/Golden Carp, 10-structure base building, and single-slot JSON save/load (`F5`/`F9`).
- **Modular UI, Pixel Art & Retro Audio:** 7 draggable/lockable **HUD Widgets**, 7 non-blocking **Floating Windows**, `42` tiles, `17` hand-crafted `32×32` sprites (`tools/sprites_art.py`), and `31` retro WAV SFX (`tools/generate_assets.py`).

## Running the Game & Automated Tests
- **Play:** Open `project.godot` in Godot `4.7.2` and run (`scenes/TitleScreen.tscn`).
- **Static Checks & Headless Test Suite (29 suites, 146 tests):**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\tools\check.ps1
  ```
  Run a single suite during TDD with `-Suite <pattern>`, or capture screenshots with `-Screenshots`.

## Documentation & School Deliverables
- **Word Documents (`.docx`):**
  - [English Deliverables Portfolio (`Echoes_of_the_Wild_Deliverables_EN.docx`)](docs/en/Echoes_of_the_Wild_Deliverables_EN.docx)
  - [Nederlands Overzicht Schoolproducten (`Echoes_of_the_Wild_Deliverables_NL.docx`)](docs/nl/Echoes_of_the_Wild_Deliverables_NL.docx)
  - [Code Guide & Live Demo Cheat Sheet (`Echoes_of_the_Wild_Code_Guide_and_Demo_Cheat_Sheet.docx`)](docs/Echoes_of_the_Wild_Code_Guide_and_Demo_Cheat_Sheet.docx)
- **Domain & Standards:** [`GLOSSARY.md`](GLOSSARY.md) · [`CODING_STANDARDS.md`](CODING_STANDARDS.md) · [`docs/adr/`](docs/adr/)
- **English (Markdown):** [`docs/en/GDD.md`](docs/en/GDD.md) · [`docs/en/TDD.md`](docs/en/TDD.md) · [`docs/en/DEVLOG.md`](docs/en/DEVLOG.md) · [`docs/en/CHECKLIST.md`](docs/en/CHECKLIST.md) · [`docs/en/CHANGELOG.md`](docs/en/CHANGELOG.md)
- **Nederlands (Markdown):** [`docs/nl/GDD.md`](docs/nl/GDD.md) · [`docs/nl/TDD.md`](docs/nl/TDD.md) · [`docs/nl/DEVLOG.md`](docs/nl/DEVLOG.md) · [`docs/nl/CHECKLIST.md`](docs/nl/CHECKLIST.md) · [`docs/nl/CHANGELOG.md`](docs/nl/CHANGELOG.md)
