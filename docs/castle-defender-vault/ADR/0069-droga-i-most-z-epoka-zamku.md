# ADR 0069: Droga i most zmieniają się z epoką zamku

- **Status:** przyjęty
- **Data:** 2026-12-03
- **Issue:** #667

## Kontekst

Po mroczniejszym podłożu ([[ADR/0068-mroczniejsze-podloze-i-siatka-w-trybie-budowy|ADR 0068]], PR #716)
drogi i most wyglądały tak samo od grodu do zamku późnogotyckiego, choć budynki zmieniają się z epoką.
Grillowanie (komentarz w #667, 3.12.2026) ustaliło nawierzchnię według epoki. To osobna decyzja niż ADR 0068:
teren zaczyna zależeć od stanu zamku (epoki Dworu), a nie tylko od seeda, więc trzeba ustalić, czyją epokę
rysuje mapa celu ataku i kiedy teren rysuje się na nowo.

## Decyzja

- Nawierzchnia dróg według epoki zamku: I ubita ziemia (jak w ADR 0068), II żwir z dwiema koleinami wzdłuż osi
  drogi, III bruk z kamienia polnego (kamienie 2 px wysokości i 2–3 px szerokości w rzędach z przesunięciem,
  ciemna fuga, jaśniejszy piksel od lewej góry), IV kamienne płyty 3×3 px z równą fugą 1 px (po dwie na bok
  kratki), z jaśniejszą krawędzią od lewej góry.
- Kształt drogi, poszarpany brzeg z trawą i zaokrąglone narożniki są te same we wszystkich epokach. Wklęsły
  narożnik na trawie od epoki II przedłuża nawierzchnię drogi zamiast płaskiej ziemi.
- Most: epoki I–II z ciemnych desek `TIMBER`, III–IV kamienny z balustradą (murki z `MASONRY`, pomost z płyt).
- Nowe kolory to nazwane widoki `Palette.TERRAIN`: `TERRAIN_GRAVEL` (`4a4236`, `5a5143`, `6b6252`, koleina
  `3a3329`), `TERRAIN_COBBLE` (`44434d`–`7a7880`), `TERRAIN_SLAB` (`4c4f55`–`7e8288`). Fuga z `TERRAIN_PATH[0..1]`.
  Istniejące wartości się nie zmieniają.
- Epoka zamku to epoka Dworu (`BuildGrid.age()`, to samo źródło co „EPOKA I” w HUD). Własny zamek rysuje teren
  od nowa raz, gdy epoka się zmieni; nie co klatkę.
- Mapa celu ataku (plan, bitwa i powtórka na mapie obrońcy) rysuje drogi w epoce obrońcy: epoka Dworu celu
  (`AttackPlanner.terrain_age`), tak samo dla bota i gracza.
- Tylko wygląd: generator mapy, `TerrainMap`, budowanie, symulacja bitwy i weryfikator na serwerze bez zmian.

## Rozważane opcje

- **Nawierzchnia według epoki zamku** (wybrana): droga rośnie razem z zamkiem, tak jak budynki.
- **Jedna nawierzchnia przez całą grę**: odrzucona, bo zamek epoki IV z błotnistą drogą nie pasuje do epoki.
- **Mapa celu w epoce atakującego**: odrzucona. Teren należy do zamku obrońcy, więc ma wyglądać jak u niego.
- **Bruk jako kafelki 8×8**: odrzucone. 8 px nie dzieli się na rzędy 3 px, więc na granicach kratek byłyby szwy;
  bruk i płyty to okresowy wzór 48×48 px, z którego kratka bierze wycinek według pozycji na mapie.

## Konsekwencje

- `TerrainRenderer.render(map, age)` ma parametr epoki (domyślnie epoka I, piksel w piksel jak przed zmianą).
- `Main` pamięta epokę narysowanego terenu i przerysowuje go przy zmianie epoki Dworu; `AttackPlanner`
  przerysowuje teren celu, gdy zmieni się cel albo jego epoka.
- Czas `render()` się nie zmienia (ok. 40 ms na komputerze we wszystkich epokach).
- Siatka budowy (`build_grid`) nie zależy od epoki.

## Dotknięte notatki

- [[Widok zamku]]: warstwa terenu (nawierzchnia dróg i most według epoki).
