# ADR 0092: Częstokół rani i spowalnia konnicę atakującego

- **Status:** przyjęty; stawianie pojedynczo (punkt 1) zastąpione przez [[ADR/0193-odcinki-zasiekow|ADR 0193]]
- **Data:** 2026-12-04
- **Issue:** #390 (z #102; uzupełnia [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]])

## Kontekst

Ustalenia z #102 i [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]] dawały Częstokołowi (O4, epoka II, wymaga O3)
kratkę 1×1 przechodnią jak Fosa sucha, start od poziomu 6 i 6/8/10/12/14 HP/s dla konnicy z −50% szybkości.
Od tamtej pory budynki rosną z Dworem do poziomu 20 (epoki III–IV), konnica dostała kolczatki (spowolnienie 50%),
a fosa kolce O3. O4 nie było jeszcze w drzewku gry ani na serwerze. Ustalenia grillowania z 04.12.2026 są w #390.

## Decyzja

1. **Nowy rodzaj budynku** `BuildingTypes.Kind.STAKES` (rodzaj 48) w zakładce Umocnienia, za Fosą wodną. Kratka **1×1**,
   stawiana pojedynczo (bez odcinków 2–3 kratek), tam gdzie Fosa sucha.
2. Stawia się po **O4 Częstokół** (Obrona, epoka II, wymaga O3) od razu na **poziomie 6** i ulepsza **tylko do 10**
   (`BuildConfig.LAST_LEVEL`): pierwszy budynek z ostatnim poziomem przed ostatnią epoką. Serwer odrzuca zapis
   z Częstokołem na poziomie 1–5 albo ponad 10 (`bad_building`).
3. **Bitwa:** Częstokół nie jest budynkiem bitwy (jak fosa): nie blokuje drogi, Taran przejeżdża, nie da się go zburzyć.
   Konnica atakującego (`UnitClass.FAST`, także konni strzelcy) na jego kratce co sekundę traci **6/8/10/12/14 HP**
   (poziomy 6–10), w stałej kolejności jednostek, i idzie z **50% szybkości**. Spowolnienie mnoży się z kolczatkami
   (razem 25%). Piechoty, konnicy obrońcy i jednostek na pokładzie nie rusza. Strażnik motte go nie wzmacnia, Cieśla
   nie buduje na nim kładki.
4. Nie liczy się do siły obrony celu PvP (`Strength`, `private.defense_strength`), jak Fosa sucha. Bot-zamki go nie mają.
5. Koszt poziomu 1: **20 Dr, 0 Ka, 10 Ży** (jak Palisada), czas **10 s** na krzywej umocnień (`FORT_KINDS`):
   II.1 = 170 / 0 / 85 i 10 s × 110 ≈ 18 min.
6. Grafika z kodu (`AgeIiBuildingArt.draw_stakes`): pas ziemi z ukośnymi palami, po rysunku na każdy poziom epoki II
   (3, 4, 6, 8 pali, żerdź, proporzec) i 4 stany zniszczeń; bez obrysu i cienia, żeby sąsiednie kratki tworzyły pas.
7. Serwer (migracja `20261208100000_stakes.sql`): koszt, czas, O4 dla nowego budynku, start od 6 i koniec na 10,
   O4 w `private.tech_tree`. Bez flagi w panelu admina.

Liczby (obrażenia, spowolnienie, koszt, czas) są tymczasowe.

## Rozważane opcje

- **Ostatni poziom 10** (wybrana): zgodnie z ticketem; Częstokół w epokach III–IV to osobna decyzja.
- **Dalsza skala do 20** (+2 HP/s na poziom): odrzucona na teraz, wymaga rysunków i balansu dalszych epok.
- **Odcinki 2–3 kratek jak fosa** (#665): odrzucona, ticket mówi o kratce 1×1.

## Konsekwencje

- Wydanie dostaje nowy `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), bo zmienia się
  bitwa. Migrację wgrywa się przed wydaniem klienta, za zgodą właścicielki.
- Bez nowych danych o graczu; nowy rodzaj budynku i nowa technologia w zapisie zamku.
- `BuildConfig.max_level` i `build_ages` biorą odtąd pod uwagę `LAST_LEVEL`.

## Dotknięte notatki

- [[Budynki/Obrona]]: wiersz Częstokół.
- [[Drzewko technologiczne]]: O4 z efektem i linkiem do ADR.
- [[Stan prac]]: wpis z 04.12.2026.
