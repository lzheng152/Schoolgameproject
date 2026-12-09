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
- Ticket #4 (`v0.4.0`): Grondstoffen Verzamelen, Inventaris & Uitrusting.

---

## Mijlpaal v0.3.0: Karakterprogressie, Vitale Overlevingswaarden & Character Sheet (Ticket #3)

### Doelen
- De 6 attributen en 8 vaardigheden implementeren met *Elin*-stijl Potential-vermenigvuldigers (`20%–300%`), `round(50 * level^1.35)`-drempels, `-15%` Potential-daling bij level-up en `50%` gekoppelde XP naar het hoofdattribuut.
- De faalregels voor vitale waarden afdwingen: Stamina-uitputting, uithongering (HP-verlies & blokkade passief herstel), dynamisch tweetraps draaggewicht (`15 + Strength * 2` kg), 100-beurten slapen bij de slaapmat en vergevingsgezinde soft collapse bij HP = 0.
- De Character Sheet modal (`K`) bouwen met toetsenbord- en muisondersteuning en live XP/Potential-formules in de HUD Action Log.

### Belangrijke Technische Keuzes & Lessen
- **Zuivere Progressiemodule (`CharacterProgression.gd`):** Door attribuut-/vaardigheidsstatus en XP/Potential-wiskunde onder te brengen in `CharacterProgression`, blijft `GameSession` overzichtelijk en klaar voor maaltijd-Potential-boosts (`v0.6`) en opslaan/laden (`v1.0`).
- **Fractionele Honger-accumulator:** Door `_hunger_exact: float` op `0.25`/beurt bij te houden, verloopt de hongerafname over 240 beurten exact zonder afrondfouten, terwijl `int(ceil(_hunger_exact))` garandeert dat uithongering pas exact bij `0` Honger intreedt.
- **Dynamisch Modal-eigenaarschap:** Het instellen van `owner = self` vóór `unique_name_in_owner = true` op dynamisch aangemaakte modalknoppen zorgt voor betrouwbare `%NodeName`-opzoeking in Godot 4.
- **Visuele Verificatie:** `character_sheet.png` en `hud_progression_log.png` op `1280×720` gegenereerd en geïnspecteerd op leesbaarheid, kleurcodering van Potential en schone uitlijning zonder overlap.
