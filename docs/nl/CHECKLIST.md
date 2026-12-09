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

## Mijlpaal v0.3.0: Karakterprogressie, Vitale Overlevingswaarden & Character Sheet (Ticket #3)

- [x] 6 attributen en 8 vaardigheden geïnitialiseerd op Level 1 met `100%` Potential (begrensd `20%–300%`)
- [x] XP-formule `base_xp * (potential / 100.0)` en level-drempel `round(50 * level^1.35)`
- [x] Potential-daling van `-15%` bij level-up (min `20%`) en `50%` gekoppelde vaardigheids-XP naar het hoofdattribuut
- [x] Stamina-uitputting bij `0` blokkeert fysieke acties met waarschuwing; Honger bij `0` verlaagt HP en blokkeert passief herstel
- [x] Dynamische draagcapaciteit `15 + Strength * 2` kg met tweetraps encumbrance (`100%–150%` `+2` stamina; `>150%` blokkeert beweging)
- [x] Slapen op de Starter Camp Mat (`R` / HUD-knop) spoelt `100` beurten vooruit, herstelt volledige Stamina en gedeeltelijke HP, en verbruikt beperkt Honger
- [x] HP = `0` activeert zachte roguelike recovery bij het startkamp de volgende ochtend (`50%` HP/Stamina) met behoud van alle voortgang
- [x] Character Sheet modal (`K` / HUD-knop) toont alle 6 attributen, 8 vaardigheden, XP-voortgang en Potential %, en Action Log toont live XP/Potential-formules
- [x] Headless `GameSession`- en scene-E2E-tests geslaagd (11 geslaagd, 0 gefaald); EN & NL documentatie bijgewerkt voor `v0.3.0`

## Mijlpaal v0.4.0: Inventaris, Uitrustingsvakken, Modulaire Item Factory & Grondstoffen Verzamelen (Ticket #4)

- [x] Modulaire item factory (`ItemFactory.gd`) genereert dynamisch items uit 16 basis-itemtypes, 8 materialen (`Wood`–`Mithril`) en 4 kwaliteitsniveaus (`Normal`–`Masterwork`) in JSON met Power, Dice (`XdY+Z`), DV/PV/Pen, Durability, Weight en Value
- [x] Inventaris (`InventoryManager.gd`) ondersteunt stapelen van verbruiksartikelen/grondstoffen, gewicht per item gekoppeld aan encumbrance, items laten vallen, inspectie-tooltips en expliciete `Weapon`, `Armor` en `Accessory` uitrustingsvakken
- [x] Bomen hakken (`3` beurten, `4` stamina) en rotsen/ertsaders mijnen (`3` beurten, `5` stamina) kiezen automatisch het beste geldige gereedschap, handhaven materiaalhardheid-gating, verbruiken duurzaamheid (met breken) en geven Woodcutting/Mining + Strength XP
- [x] Vissen bij aangrenzend water geeft River Fish en Fishing + Perception XP; wilde bospaddenstoelen kunnen worden geplukt; de Homestead Goat kan éénmaal per dag worden gemolken voor Fresh Milk
- [x] Inventory/Equipment modal (`I` / HUD-knop) werkt met zowel toetsenbord als muis; verzamelen speelt retro WAV-SFX af en logt formule-/verzameldetails
- [x] Headless `GameSession`- en scene-E2E-tests geslaagd (17 geslaagd, 0 gefaald); EN & NL documentatie bijgewerkt voor `v0.4.0`

## Mijlpaal v0.5.0: Materiaal-Craften, 5 Werkstations & 3-Ingrediënten Voedingskoken (Ticket #5)

- [x] Alle 15 recepten over de 8 materialen zijn datagedreven in `data/recipes.json`; basisrecepten zijn overal met de hand te craften (`5` beurten, `3` stamina), terwijl stationrecepten nabijheid van het vereiste werkstation (`Workbench`, `Sawmill`, `Furnace`, `Anvil`) afdwingen
- [x] Gecrafte gereedschappen/wapens/pantsers berekenen dynamisch materiaalstatistieken en rollen kwaliteitsniveaus (`Normal`, `Fine`, `Superior`, `Masterwork`) op basis van Crafting-skill met Crafting + gekoppelde Dexterity XP
- [x] Koken bij een `Cooking Station` (`5` beurten, `2` stamina) combineert `1–3` van de `7` ingrediënten, past Cooking-skill bonussen toe en geeft Cooking + gekoppelde Learning XP
- [x] Het eten van gekookte maaltijden (`eat_item` / Inventaris `Eat [E]`) herstelt Honger, geeft gesommeerde attribuut-XP en herstelt `+10%` tot `+30%` attribuut- & vaardigheids-Potential, helder gelogd in de Action/Formula Log
- [x] Crafting & Cooking modal (`C` / HUD-knop) ondersteunt toetsenbord- en muisselectie van recepten, materialen en 3-slot kookingrediënten met duidelijke preview-tooltips en retro WAV-SFX (`craft`, `cook`, `eat`)
- [x] Headless `GameSession`- & scene-E2E-tests geslaagd (`tests/test_crafting_cooking.gd`); EN & NL documentatie bijgewerkt voor `v0.5.0`

## Mijlpaal v0.6.0: Landbouw & Verbeterde Zaadveredeling (Ticket #6)

- [x] Alle 3 gewassen (`Wheat`, `Carrot`, `Berry Bush`) gedefinieerd in `data/crops.json` met groeifasen, opbrengsten en zaadveredelingsparameters
- [x] Zaden planten op geldige vruchtbare bovenwereldtegels, visuele groeifasen over dagen/beurten in `WorldRenderer.gd` en rijpe gewassen oogsten (`E` / `InventoryModal` `Plant [P]`)
- [x] Oogsten geeft Cooking-ingrediënten, Farming + gekoppelde Endurance XP en rolt verbeterde zaadkwaliteit op basis van Farming-vaardigheid
- [x] Verbeterde zaden behouden hun kwaliteitsniveau in de inventaris en verhogen de oogstopbrengst en voedingswaarde
- [x] Headless `GameSession`- en scene-E2E-tests geslaagd (`tests/test_farming.gd`); EN & NL documentatie bijgewerkt voor `v0.6.0`

## Mijlpaal v0.7.0: Basisbouw, Opslagkisten & Slapen in Bed (Ticket #7)

- [x] Alle 10 bouwwerken (`Wood Floor`, `Wood Wall`, `Door`, `Storage Chest`, `Bed`, `Cooking Station`, `Workbench`, `Sawmill`, `Furnace`, `Anvil`) gedefinieerd in `data/structures.json` met materiaalkosten, beloopbaarheid en interactief gedrag
- [x] Bouwmenu (`B` / `[B] Build`-knop) ondersteunt toetsenbord- en muis-plaatsingspreviews met validatie van tegels, materiaalkosten en bouw-SFX
- [x] Houten muren blokkeren beweging; deuren schakelen doorgang (`door`-SFX); geplaatste werkstations voldoen aan nabijheidscontroles; bedden activeren 100-beurten slaapherstel
- [x] Interactie met een geplaatste Opslagkist opent `ChestModal` voor storten en opnemen met directe herberekening van draaggewicht & encumbrance
- [x] Headless `GameSession`- en echte scene-UI-tests (`tests/test_base_building.gd`) geslaagd; EN & NL documentatie bijgewerkt voor `v0.7.0`

## Mijlpaal v0.8.0: Persistente Ondergrondse Dungeon & Solo Elin Gevechten (Ticket #8)

- [x] Deterministische `20×20` grot met Iron-/Silver-/Mithril-aders, verhoogde richels, vijanden, schatkist en persistente bovenwereld↔dungeon overgangen
- [x] 3 vijanden in JSON (`Forest Slime` Predator, `Goblin Raider` Thief, `Cave Golem` Warrior) met eigen AI-patronen
- [x] Dobbelsteenschade (`XdY+Z`), To-Hit vs. DV (`80%` ontwijklimiet), asymptotische+vlakke PV-mitigatie met Pen, post-hit crits (max die, Perception, `+25%` Dazed, `100%` Asleep), Swordsmanship & Evasion XP
- [x] Tegelhoogte-modifiers (`Higher Ground` / `Lower Ground`) in gevechten en zichtbaar in hover-tooltips
- [x] Auto-Combat (`F` / rechtsklik vijand / HUD) met strategie-keuze, schademitigatie en Stamina Withstand (`1 HP` overleving)
- [x] Schone `v2.0+` companion-hooks, zwevende popups, gevechts-SFX, loot drops, live Formulelog en headless tests geslaagd (`tests/test_dungeon_combat.gd`)

## Mijlpaal v0.9.0: Volledige JSON Opslaan/Laden Persistentie & Pauzemenu (Ticket #9)

- [x] Single-slot JSON-persistentie (`SaveSystem.gd`, `user://savegame.json` + instelbaar testpad) serialiseert en herstelt de volledige `GameSession` over zowel bovenwereld- als dungeonkaarten
- [x] Exacte round-trip gelijkheid geverifieerd voor wereld-seed, RNG-status, tegelwijzigingen & uitgeputte grondstoffen, geplaatste bouwwerken & deurstatus, Opslagkist-inhoud, groeiende gewassen & kwaliteitszaden, Homestead Goat melk-cooldown, spelerpositie/kaart/vitale waarden/collapse/attributen/vaardigheden/potential/inventaris/uitrusting, actieve vijanden/AI/statussen, auto-combat status en Action Log
- [x] Quick-Save (`F5`), Quick-Load (`F9`), `Esc` Pauzemenu (`Resume`, `Save Game`, `Load Game`, `Controls`, `Return to Title Screen` met toetsenbord + muis) en Titelscherm `Continue`-knop werken vlekkeloos met visuele feedback en `save.wav`-SFX
- [x] Headless round-trip en echte scene-E2E-tests geslaagd (`tests/test_save_load.gd`; 44 geslaagd, 0 gefaald); EN & NL documentatie bijgewerkt voor `v0.9.0`

## Mijlpaal v1.0.0: Volledige E2E-doorloop, Visuele Audit & Eindoplevering (Ticket #10)

- [x] Volledige verbonden headless echte scene-E2E-doorloop (`tests/test_full_playthrough_e2e.gd`) geverifieerd van `TitleScreen` door elk spelsysteem, F5 Quick-Save, F9 Quick-Load en `TitleScreen` Continue zonder fouten
- [x] Geünificeerde 12-schermen screenshot-vastlegging (`tests/capture_screenshots.gd`) visueel gecontroleerd op alle schermen en modals; overlap van QuickBar/ActionLog, modal z-order van Auto-Combat en BuildBanner-marges opgelost (nul overlappende of afgesneden UI)
- [x] Complete headless geautomatiseerde testsuite slaagt 100% (`45 geslaagd, 0 gefaald` over 10 suites)
- [x] Versie bijgewerkt naar `v1.0.0` en alle tweetalige Engelse & Nederlandse schooldocumentatie (`GDD`, `TDD`, `DEVLOG`, `CHECKLIST`, `CHANGELOG`) volledig bijgewerkt en lokaal gecommit
