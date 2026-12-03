# ADR 0067: Czytelne budynki z góry i mroczniejsza paleta budynków

- **Status:** przyjęty
- **Data:** 2026-12-03
- **Issue:** #667

## Kontekst

Budynki epoki I (`scripts/gfx/building_art.gd`) rysują się w rzucie z góry w obrysie kratek (8 px na kratkę):
jasna strzecha z `Palette.THATCH`, płaski pomost z desek dla wojska i ten sam szkielet dla wszystkich
warsztatów, a rodzaj rozpoznaje się tylko po małym rekwizycie z prawej. Właścicielka oceniła, że budynki są za
jasne, za płaskie i mało się od siebie różnią, i wskazała referencje w rzucie 3/4 z ciemniejszymi, chłodnymi
cieniami (jak ekran tytułowy, #704). Grillowanie z makietami (komentarz w #667, 3.12.2026) porównało trzy rzuty.

## Decyzja

- Zostaje rzut z góry w obrysie kratek budynku (`BuildingArt.image_size`): rysunek nie wychodzi poza kratki,
  więc dotyk, mgła, bitwa, zapis i siatka budowy się nie zmieniają.
- Budynki mają osobne, mroczniejsze rampy w `Palette.BUILDING` (nazwane widoki: `BUILDING_OUTLINE`, `TIMBER`,
  `ROOF_THATCH`, `ROOF_SHINGLE`, `ROOF_MANOR`, `PLASTER`, `YARD`, `MASONRY`, `HIDE`, `WINDOW_GLOW`). Obrys jest
  chłodny, prawie czarny (`1b1620`), a okna świecą kolorami ognia z `Palette.FIRE`. Teren (`GRASS`, `EARTH`,
  `WATER`) i ramki HUD-u (`WOOD`, `THATCH`, [[ADR/0065-pixel-ui-kit-i-ramki-epok|ADR 0065]]) zostają bez zmian.
- Kolor dachu zależy od rodzaju: gospodarka strzecha, wytwórcy ciemny gont w rzędach, wojsko i Komenda umocnień
  ciemne deski, Dwór najjaśniejszy dach czterospadowy z gontu z flagą epoki i kominem.
- Każdy wytwórca ma inną bryłę (prosty, z dobudówką, L, ze skrzydłem w środku, schodkowy, długi, z paleniskiem)
  i własny rekwizyt na ziemi. Wcięcia bryły są od północy, bo od południa wypełnia je fasada.
- Przy południowej krawędzi korpusu jest pas fasady 2 px: górny rząd w cieniu okapu, drzwi i świecące okna.
  Dach wystaje 1 px nad ścianę z każdej strony (okap).
- Szczyt domu (trójkąt nad drzwiami) mają tylko domy: chaty gospodarki (bez Magazynu), warsztaty i Dwór. Wieże,
  wojsko, stajnia, brama i umocnienia go nie mają.
- Wytwórcy epoki I i stajnia stoją na podwórzu z ubitej ziemi. Podwórze jest osobną warstwą pod cieniem
  (`BuildingTextures.ground`), więc nie zmienia sylwetki, obrysu, cienia ani stanów zniszczeń. Dwór i wieże
  podwórza nie mają.
- Każdy zrzut sprawdza się w dzień i w nocy (`Palette.NIGHT_TINT`). Gdy budynek zlewa się nocą z trawą,
  rozjaśnia się ciemne tony budynków, a `NIGHT_TINT` zostaje.
- Pierwszy PR to pilot epoki I. Epoki II–IV i podłoże przechodzą na nowy wygląd w kolejnych PR-ach po akceptacji
  pilota.

## Rozważane opcje

- **Ulepszony rzut z góry ze szczytami domów** (wybrana): mieści się w kratkach, więc nie rusza logiki gry,
  a fasada, szczyt, dach według rodzaju i rekwizyt dają czytelność bliską referencjom.
- **Izometria**: odrzucona. Wymagałaby przepisania całego rysowania, siatki dotyku i kolejności rysowania,
  a referencje to rzut 3/4, nie izometria.
- **Pełny rzut 3/4** (wysoka przednia ściana): odrzucony. Budynki wychodziłyby poza kratki i zasłaniały
  sąsiadów, więc trzeba by zmienić dotyk, mgłę i podgląd bitwy.

## Konsekwencje

- Nowe prymitywy w `HouseKit` (`scripts/gfx/house_kit.gd`): dach z fakturą, fasada, szczyt, komin, palenisko,
  podwórze i rekwizyty z map znaków. `PixelCanvas.roof_mono` i `roof_hipped` wypadły, bo nikt ich już nie używa.
- Obrys wszystkich budynków z `BuildingArt._outline_and_light` ma kolor `BUILDING_OUTLINE` (także budynków
  epok II–IV, różnica wobec dawnego `SHADOW` jest minimalna).
- Epoki II i III rysują budynek z poziomu 5 epoki I ze znakami epoki, więc nowy wygląd warsztatów przechodzi
  do nich od razu; kamienne budowle epoki III i Dwory epok II–IV zostają bez zmian.
- Testy rysunków sprawdzają zasady (obraz w granicach kratek, determinizm, kolory z palet), a złoty hash
  rysunków 2×2 ma nową wartość.
- Dalej: podłoże (trawa, ziemia) i epoki II–IV w kolejnych PR-ach w #667.

## Uzupełnienie: pozostałe budynki epoki I (#667, krok 4)

- Budynki MVP epoki I (pole i spichlerz, studnia, kamieniołom, wieża sygnałowa, kopiec, fosa sucha), pole lnu i wał
  ziemny rysują się w tym samym stylu: rampy `Palette.BUILDING`, chłodny obrys `BUILDING_OUTLINE`, dach według
  rodzaju (spichlerz i daszek studni strzecha, wieża sygnałowa deski wojska) i fasada 2 px tam, gdzie jest bryła.
- Trawę na kopcu, wale i w rzędach upraw biorą z rampy podłoża `Palette.TERRAIN_GRASS` ([[ADR/0068-mroczniejsze-podloze-i-siatka-w-trybie-budowy|ADR 0068]]),
  ziemię pól i nasypu z `YARD` i `TERRAIN_PATH`, wodę studni z `TERRAIN_WATER`, a kamień studni i kamieniołomu
  z `MASONRY`. Dawna trawa `GRASS` zostaje tylko w ikonach.
- Studnia i kamieniołom (budynki gospodarcze z rekwizytem: koryto, ciosy) stoją na podwórzu z ubitej ziemi
  (`BuildingArt.YARD_OWN_ART`); pola, kopiec, wieża sygnałowa i umocnienia go nie mają.
- Wał ma 1 px ciemnego lica nasypu od południa i suchą fosę liczone z kształtu linii z sąsiadami, więc 16 wariantów
  autotilingu dalej łączy się bez szpar.
- Budynki epok II–IV przeszły na własne mroczniejsze rampy epok w [[ADR/0071-mroczniejsze-budynki-epok-ii-iv|ADR 0071]].

## Dotknięte notatki

- [[Widok zamku]]: rzut z góry w obrysie kratek, rampy budynków, fasada, szczyt, podwórze i sprawdzanie nocą.
