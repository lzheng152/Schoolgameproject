# Projectchecklist — Echoes of the Wild

## Mijlpaal v0.1.0 – v0.2.0: Walking Skeleton (Ticket #2)

- [x] Godot 4.7.2-project geconfigureerd op `1280×720` met scherpe `32×32` `Nearest` pixel-art schaling
- [x] Reproduceerbare Python asset-generator (`tools/generate_assets.py`) voor 12 tegels, 2 sprites en 5 retro WAV-SFX
- [x] Headless-veilige `AudioManager` autoload (veilige no-op in headless modus)
- [x] Datagedreven JSON-registry (`DataRegistry`) die `biomes`, `tiles`, `attributes`, `skills` en `materials` laadt
- [x] Headless `GameSession` simulatiefacade losgekoppeld van Godot UI
- [x] Titelscherm met New Game (optionele wereld-seed), Continue (uitgeschakelde placeholder), Controls-overlay en Quit
- [x] Deterministische `30×30` bovenwereld met Lush Meadow & Forest, watervijver, Rocky Highlands met tegelhoogte, start-erf, slaapmat, Homestead Goat en dungeoningang
- [x] Beurtgebaseerde beweging (`WASD`/Pijltjes, 1 beurt) en wachten (`Space`/`E`, 1 beurt) binnen een `240`-beurten dag/nachtcyclus (`0–159` Dag, `160–239` Nacht) met atmosferische nachttint
- [x] HUD met vitale waarden (HP, Stamina, Honger, Draaggewicht), Dag/Beurt/Tijd/Bioom/Hoogte, sneltoetshints en scrollbare Action Log
- [x] Geautomatiseerde headless testsuite (`tests/test_runner.gd`) geslaagd voor `GameSession` en echte Godot-scenes (`TitleScreen` + `Main`)
- [x] Initiële Engelse en Nederlandse schooldocumentatie (GDD, TDD, Ontwikkellogboek, Checklist, Changelog)

## Komende Mijlpalen (v0.3.0 – v1.0.0)

- [ ] Ticket #3: Faalregels Vitale Waarden & Attribuut-/Vaardigheids-/Potential-progressie (`v0.3.0`)
- [ ] Ticket #4: Grondstoffen Verzamelen, Inventaris & Uitrusting (`v0.4.0`)
- [ ] Ticket #5: Modulair Materiaal-Craften & Werkstations (`v0.5.0`)
- [ ] Ticket #6: Koken & Landbouwsystemen (`v0.6.0`)
- [ ] Ticket #7: Basisbouw, Opslagkist & Slapen (`v0.7.0`)
- [ ] Ticket #8: Solo *Elin*-stijl Beurtgebaseerde Gevechten & Vijand-AI (`v0.8.0`)
- [ ] Ticket #9: Ondergrondse Grot-Dungeon (`20×20`) & Overgangen (`v0.9.0`)
- [ ] Ticket #10: Single-Slot JSON Opslaan/Laden, Volledige E2E & Afwerking (`v1.0.0`)
