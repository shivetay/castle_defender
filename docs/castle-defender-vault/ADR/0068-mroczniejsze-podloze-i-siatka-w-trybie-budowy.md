# ADR 0068: Mroczniejsze podłoże i siatka budowy tylko w trybie budowy

- **Status:** przyjęty
- **Data:** 2026-12-03
- **Issue:** #667

## Kontekst

Po pilocie budynków epoki I ([[ADR/0067-czytelne-budynki-z-gory-i-mroczna-paleta|ADR 0067]], PR #714) jasna,
nasycona trawa z `Palette.GRASS` przestała pasować do ciemniejszych budynków: budynki gubiły się w szumie 1 px,
pierścienie wysokości wyglądały jak płaskie pasy, a rzeka i ścieżki miały kanciaste schodki. Terenu nie
widać było też jako siatki budowy: gracz nie miał podpowiedzi, gdzie kończy się kratka. Grillowanie z makietą
(komentarz w #667, 3.12.2026) ustaliło wygląd podłoża i siatki. ADR 0067 dotyczy budynków; podłoże i siatka to
osobna decyzja (inne rampy, nowa warstwa i nowy stan widoku), więc ma własny ADR.

## Decyzja

- Podłoże ma osobne rampy `Palette.TERRAIN` z nazwanymi widokami: `TERRAIN_GRASS` (7 tonów od cienia stoku
  `243020` do źdźbła `62764a`), `TERRAIN_PATH` (ubita ziemia `2b2119`–`5b4832`), `TERRAIN_WATER` (od głębi
  `141f29` do refleksu `56747c`) i `TERRAIN_FLOWER` (stonowane `8c7346` i `7a4038`). `GRASS`, `EARTH`, `WATER`
  i `AGE_I` się nie zmieniają, bo używają ich ikony, budynki MVP i epoki III, panel badań i bitwa.
- Trawa wysokości h ma bazę `TERRAIN_GRASS[1 + h]`, ciemny ton `[h]` i jasny `[2 + h]`. Faktura to plamy 3×3
  ciemniejszego tonu, rzadkie gęste płaty i źdźbła (jasny piksel nad ciemnym), bez szumu 1 px.
- Pierścienie wysokości mają poszarpane przejście w blokach 2×2 px (interpolacja wysokości plus szum z seeda),
  cień stoku na niższym terenie od wyższego z północnego zachodu i jasną krawędź wyższego od strony S/E.
- Ścieżki zmieniają tylko wygląd: ciemniejsza ziemia z koleinami wzdłuż drogi i kamykami z `MASONRY`,
  poszarpany brzeg z trawą odcinkami 2 px. Generator, `TerrainMap` i szerokość ścieżek bez zmian.
- Woda: głęboka toń, jaśniejszy pas przy brzegu, błotny brzeg na trawie, trzcina 2 px, refleksy w kreskach
  2 px, most z ciemnych desek `TIMBER`. Błyski z `AmbientView` mają kolory `TERRAIN_WATER`.
- Narożniki rzeki i ścieżek są zaokrąglone z obu stron (wypukłe trójkątem trawy, wklęsłe trójkątem ziemi
  albo wody), więc schodki wychodzą łagodne.
- Ozdoby: kępy, skupiska kamieni, krzaki z obrysem `BUILDING_OUTLINE`, suche łaty ziemi i rzadkie kwiatki.
  Bez drzew (wymagałyby zmiany generatora, osobny ticket). Progi kęp, kwiatków, kamieni i krzaków zostają,
  suche łaty dochodzą jako nowy próg (`DECOR_DRY`, 3 % kratek otwartej trawy).
- Renderer zostaje przy kafelkach bazowych kopiowanych przez `blit_rect`; piksel po pikselu liczy tylko
  zbocza, brzegi, mosty i ozdoby. Czas `TerrainRenderer.render` na komputerze nie rośnie (ok. 40 ms przed i po).
- Siatka budowy to krzyżyki na rogach kratek (piksel rogu i po 1 px w każdą stronę), tylko na kratkach trawy,
  w kolorze `Color(TERRAIN_GRASS[0], 0.6)`. To osobna warstwa nad terenem i pod budynkami: obraz generowany raz
  z mapy (`TerrainRenderer.build_grid`) i trzymany jako tekstura.
- Siatkę widać tylko w trybie budowy (`Hud.build_grid_visible`: tryb budowy, bez bitwy i bez nakładki na całą
  mapę). W bitwie, w planie ataku i w podglądzie cudzego zamku (`AttackPlanner`) jej nie ma.
- Ten sam renderer rysuje teren własnego zamku, zamku-celu w planie ataku i obu bitew.

## Rozważane opcje

- **Osobne rampy podłoża** (wybrana): zmiana wyglądu terenu nie rusza ikon, budynków ani paneli.
- **Przyciemnienie `GRASS`, `EARTH`, `WATER`**: odrzucone. Zmieniłoby ikony, budynki MVP i epoki III, panel
  badań i bitwę, które nie były częścią tej decyzji.
- **Siatka: pełne linie, kropki na rogach, krzyżyki** (makieta): wybrane krzyżyki. Linie dzieliły trawę na
  kafle i dominowały nad budynkami, kropki ginęły w fakturze trawy.
- **Siatka zawsze widoczna**: odrzucona. Poza budową tylko zaszumia teren; w bitwie i w planie ataku nie
  ma czego budować.
- **Liczenie każdego piksela mapy**: odrzucone. Mapa 512×512 px generowałaby się na telefonie zauważalnie
  dłużej; kafelki plus brzegi dają ten sam wygląd.

## Konsekwencje

- `TerrainRenderer` ma nowe rampy, kafelki ścieżki zależne od osi drogi, bufor poziomów zboczy w blokach 2×2
  i `build_grid`; `decor_at` zwraca też `Decor.DRY`.
- `Main` trzyma teksturę siatki obok tekstury terenu i przerysowuje widok, gdy zmienia się jej widoczność.
- Testy terenu sprawdzają zasady (kolory z ramp podłoża, każdy piksel pełny, determinizm), a nowe testy siatkę
  (tylko na trawie, tylko krzyżyki na rogach, determinizm) i jej widoczność.
- Budynki, które same rysują kawałek trawy (`Palette.GRASS`, np. wał, pole lnu), mogą odcinać się od nowej
  trawy; to do sprawdzenia przy kolejnych krokach #667 (epoki II–IV).

## Dotknięte notatki

- [[Widok zamku]]: warstwa terenu (rampy podłoża, faktura, brzegi) i warstwa siatki budowy.
