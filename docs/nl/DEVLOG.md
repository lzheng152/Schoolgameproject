# Ontwikkellogboek — Echoes of the Wild

## Mijlpaal v0.1.0 – v0.2.0: Walking Skeleton (Ticket #2)

### Doelen
- Een uitvoerbaar Godot 4.7.2-project opzetten (`1280×720`, scherpe `32×32` pixel art, retro WAV-SFX).
- De datagedreven JSON-registry (`DataRegistry`) en headless simulatiefacade (`GameSession`) implementeren.
- Het Titelscherm en de deterministische `30×30` bovenwereld met twee biomen, beweging, wachten, `240`-beurten dag/nachtcyclus, nachttint en HUD bouwen.
- De geautomatiseerde headless testrunner en tweetalige schooldocumentatie opzetten.

### Belangrijke Technische Keuzes & Lessen
- **Gepreloade Simulatie-afhankelijkheden:** Bij headless Godot-runs op een schone checkout (voordat `.godot/` globale `class_name`-verwijzingen cached) voorkomt expliciet preloaden (`const DataRegistryScript := preload(...)`) compileerfouten zonder de editor eerst te hoeven openen.
- **Expliciet Test-slaagsignaal:** `tests/test_runner.gd` vereist dat elke test `"OK"` retourneert, zodat een runtime-fout die `null` oplevert direct als fout wordt gemeld in plaats van een vals-positieve pass.
- **Robuust Laden van Textures:** `WorldRenderer` laadt textures via `ResourceLoader` met een fallback naar `Image.load_from_file`, zodat nieuw gegenereerde PNG's direct scherp worden getekend.
- **Visuele Verificatie:** Gerenderde `1280×720` screenshots gemaakt van het Titelscherm, de Bovenwereld (Dag) en de Bovenwereld (Nacht) om pixel-schaling, HUD-leesbaarheid en nachttint te controleren.

### Volgende Mijlpaal
- Ticket #3 (`v0.3.0`): Overlevingsregels voor vitale waarden, draaggewicht, zachte kamp-respawn en het Attribuut-/Vaardigheids-/Potential-progressiesysteem.
