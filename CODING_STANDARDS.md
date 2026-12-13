# Coding Standards

Judgement-call standards enforced during `/code-review`. Mechanical checks (`class_name` safety, `test_runner.gd` registration, headless tests) run via `tools/check.ps1`.

## GDScript & Architecture

- **Static typing:** Type all variables, parameters, and return values in GDScript (`Godot 4.7.2`).
- **Simulation / UI boundary:** Keep game rules, math, and state mutations under `scripts/sim/`. Keep `scripts/ui/` focused on rendering, layout, and dispatching user intent to `GameSession`.
- **Preload dependencies:** Reference UI and test scripts via `const Foo := preload("res://...")` so headless CLI runs stay independent of editor class-cache refreshes.
- **State-transition completeness:** Any path that advances day/time (including rest and collapse) or mutates tile walkability/LOS (doors, building, chopping, mining) must resync dependent world systems (Traveling Merchant schedule, Fog of War visibility, Party positions). Alternate combat/damage paths (spells, **Telegraphs**, hazards) must route through the shared player/companion damage aftermath helper so `Mana Body`, `Withstand`, Bond Slot auto-detach, carry-weight sync, and Permadeath stay unified.

## UI Layering & Input Discipline

- **Shared Floating Window layer:** Mount every **Floating Window** (including `WidgetManagerWindow`) as a direct child of `HUD/FloatingWindowsLayer` so `raise_window()` / `move_to_front()` orders all windows consistently. Keep toast notifications above `FloatingWindowsLayer`.
- **Non-blocking Floating Windows:** Set `MOUSE_FILTER_IGNORE` on each non-pause Floating Window's full-rect root `Control` and `MOUSE_FILTER_STOP` on the `FloatingWindowFrame` panel itself so clicks on empty viewport reach the world and clicks on HUD widgets never leak through.
- **Z-order input & dismissal:** Dispatch modal keyboard events in topmost-to-bottommost z-order, consuming only events that `handle_modal_key_event()` handles (preserving sibling shortcuts like `Tab` in Crafting/Chest and live world hover). Dismiss the topmost visible Floating Window on `Esc` before opening Pause.
- **Drag & layout safety:** Reset drag state when a window or widget hides, verify left-mouse-button state during drag motion, apply lock state before viewport clamping, and clamp widgets inside viewport bounds whenever drag cues expand their size.

## Rendering & Multi-Map Safety

- **Overworld vs. Dungeon guards:** Every renderer and tooltip (`WorldRenderer`, `MinimapWidget`, hover tooltips) must guard Overworld-only state (`crops`, `structures`) with `if not in_dungeon:` and bounds-check all tile coordinates against the active map size.

## Player-Facing Presentation

- **Formula-free prose:** Keep simulation formulas active in `scripts/sim/`, and present menus, tooltips, and the **Action Log** in clean RPG prose with standard **Player-Facing Stats** (`HP`, `Stamina`, `Hunger`, `Carry Weight`, `Power`, `Dice`, `DV`, `PV`, `Pen`, `Quality`, `Potential %`).
- **Canonical vocabulary:** Use terms defined in `GLOSSARY.md` consistently across UI labels, docs, and code comments.
