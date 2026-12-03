# ADR 0071: Mroczniejsze budynki epok II–IV: kamień, dachówka i łupek epok

- **Status:** przyjęty
- **Data:** 2026-12-03
- **Issue:** #667 (krok 5)

## Kontekst

Pilot epoki I ([[ADR/0067-czytelne-budynki-z-gory-i-mroczna-paleta|ADR 0067]]) i podłoże
([[ADR/0068-mroczniejsze-podloze-i-siatka-w-trybie-budowy|ADR 0068]]) przeszły na mroczniejsze rampy. Budynki epok
II–IV dalej brały kolory z palet HUD-u `AGE_II`–`AGE_IV`. Kamienne budowle epoki III świeciły prawie białym
wapieniem (`e3dccb`), a dachówka i proporce były jaskrawe, więc na ciemnej trawie odstawały od reszty zamku.
Te same palety są też ramkami HUD-u ([[ADR/0065-pixel-ui-kit-i-ramki-epok|ADR 0065]]), a `FLAG_ACCENTS` służy UI,
więc nie można ich po prostu przyciemnić.

## Decyzja

- Budynki epok II–IV mają osobne, mroczniejsze rampy w `Palette.BUILDING_AGES` (z dala od sekcji `TERRAIN`):
  - epoka II: ciemny gont (`ROOF_GONT`) i ciemny kamień podmurówki (`STONE_DARK`);
  - epoka III: ciemniejszy, lekko szary wapień bez bieli (`LIMESTONE_DARK`, najjaśniejszy ton `bdb6a6`, ciemniejszy
    niż dawny `e3dccb`) i przygaszona ciemna dachówka (`ROOF_TILE_DARK`); epoka III zostaje najjaśniejszą epoką
    kamienia;
  - epoka IV: zimny ciemny kamień (`STONE_COLD`) i łupek (`ROOF_SLATE`).
- Proporce budynków biorą kolory z `BUILDING_FLAGS`. Epoka III ma przygaszoną czerwień (`9a2c36`), pozostałe epoki
  zostają przy dawnych kolorach. `FLAG_ACCENTS` i `AGE_II`–`AGE_IV` zostają bez zmian dla HUD-u.
- Targ ma markizy w przygaszonej czerwieni, ochrze i szaroniebieskim (`AWNING`), a kramy i skrzynie z ciemnego
  drewna.
- Dach zależy od epoki: II gont, III ciemna dachówka, IV łupek (`BuildingArt.age_roof`, `age_roof_tex`,
  `HouseKit.Tex.TILE`/`SLATE`). Kamień daje `BuildingArt.age_stone`, proporzec `age_flag`.
- Obrys wszystkich budynków to `BUILDING_OUTLINE`, a każda kamienna budowla ma 1 px lica od południa.
- Przerysowane są:
  - Dwory II–IV: dach czterospadowy w materiale epoki, ściana od frontu (II drewno na podmurówce, III 3 rzędy,
    IV 4 rzędy kamienia), ganek, tarcze, wieżyczki;
  - kamienne budowle epoki III: donżon, brama, baszta, mur, baszta okrągła, fosa wodna;
  - Młyn, Kaplica, Targ;
  - wytwórcy epoki III;
  - Rusznikarnia.
- Rekwizyty: węglarz ma mielerz z dymem, kopalnia wózek z rudą, kuźnia kowadło i żar, płatnerz zbroję na stojaku,
  warsztat kuszniczy kusze, a rusznikarnia hakownice. Kaplica dostaje cmentarzyk z krzyży z desek, a Młyn stos
  worków.
- Podwórze z ubitej ziemi mają wytwórcy epoki III, Rusznikarnia i Młyn. Dwory, wieże, Kaplica i Targ go nie mają.
- Budynki bez własnych poziomów epoki IV rysują na poziomach 16–20 jeden rysunek epoki IV (zimny kamień i łupek)
  zamiast kopii III.5. Mają jedną teksturę w cache na całą epokę, dopóki #610 nie da im poziomów.

## Rozważane opcje

- **Osobne rampy budynków epok** (wybrana): przyciemnia budynki bez ruszania ramek HUD-u i kolorów UI.
- **Przyciemnienie `AGE_II`–`AGE_IV`**: odrzucone, bo zmieniłoby ramki HUD-u i proporce w UI.
- **Rampa `MASONRY` z epoki I dla wszystkich epok**: odrzucone, bo epoki przestałyby się różnić materiałem.

## Konsekwencje

- `HouseKit` dostaje faktury dachówki i łupku oraz ciosy (`ashlar`, `stone_block`, `stone_front`). `stamp` ma drugą
  rampę dla znaków `5`–`8`.
- `BuildingTextures.art_level` daje budynkom bez rysunku epoki IV jedną teksturę IV na poziomach 16–20.
- Testy rysunków sprawdzają zasady: kolory z palet (`BUILDING_AGES`), materiał epoki (wapień III, zimny kamień
  i łupek IV), podwórze tylko u wytwórców i Młyna, rampy od ciemnego do jasnego i wapień bez bieli. Złoty hash 2×2
  ma nową wartość.

## Dotknięte notatki

- [[Widok zamku]]: materiały budynków epok II–IV.
