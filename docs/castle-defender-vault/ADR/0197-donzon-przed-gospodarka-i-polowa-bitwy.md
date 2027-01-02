# ADR 0197: Donżon w polu widzenia przed Gospodarką, a od połowy bitwy marsz na donżon

- **Status:** przyjęty, część zmieniona przez [[ADR/0257-donzon-pierwszy-od-98-sekundy|ADR 0257]]
- **Data:** 2026-12-20
- **Issue:** brak (zgłoszenie właścicielki z testów; uzupełnia #1195)

## Kontekst

Po [[ADR/0185-atakujacy-burzy-gospodarke-i-wytworcow|ADR 0185]] piechota i strzelcy bez wroga w polu widzenia burzą
Gospodarkę i Wytwórców, zanim pójdą na donżon. Zasada nie sprawdzała, gdzie jest donżon, więc oddział stojący tuż przy
nim odchodził do chat. W symulacji z 12 chatami obok pierwszy cios w donżon padał po 45 s (piechota) i 56 s (strzelcy)
zamiast po 3,5 s.

Bitwa trwa najwyżej 180 s, a po tym czasie wygrywa obrońca. 10 wojowników z toporem przegrywało przez czas z zamkiem
bez obrońców, gdy przed donżonem poziomu 10 stało 30 chat, a donżon nie był nawet draśnięty.

## Decyzja

- **Donżon w polu widzenia ma pierwszeństwo przed Gospodarką i Wytwórcami.** Pole widzenia jak w ADR 0185: zasięg
  jednostki + `BattleConfig.AGGRO_EXTRA` (3 kratki) do najbliższej kratki donżonu. Jednostka, która burzy już chatę,
  porzuca ją. Kto raz zobaczył donżon (`Fighter.saw_objective`), nie wraca do chat, także gdy obejście muru go odsunie.
- **Od 90. sekundy bitwy** (`BattleConfig.ECONOMY_LIMIT_S`, połowa limitu) nikt nie bierze Gospodarki ani Wytwórców,
  a trzymany cel przepada. Liczy się czas bitwy, więc fala, która wchodzi później, idzie od razu na donżon.
- Pełna kolejność: wróg w zasięgu ciosu albo strzału → baszta, w której zasięgu stoi → wróg w polu widzenia →
  Gospodarka albo Wytwórcy w polu widzenia (do zobaczenia donżonu i do 90. sekundy) → marsz na donżon.
- Budynek, który stoi na ścieżce do donżonu, jednostka burzy jak dotąd. Reszta ADR 0185 i ADR 0094 bez zmian.

## Rozważane opcje

- **Obie zasady razem** (wybrana): pierwsza usuwa odchodzenie spod donżonu, druga pilnuje czasu w gęstym zamku.
- **Tylko donżon w polu widzenia**: odrzucona, bo w gęstym zamku armia traci czas, zanim zobaczy donżon.
- **Bez zmian**: odrzucona, bo obrońca mógłby wygrywać czasem, zastawiając dojście tanimi budynkami.

## Konsekwencje

- W tej samej symulacji (15–60 chat, poziomy 3 i 10, 10 i 30 wojowników) atakujący wygrywa zawsze, najpóźniej po 132 s.
  To zamki bez obrońców, murów i baszt; w pełnym zamku limit czasu nadal może dać wygraną obrońcy.
- Armia burzy mniej budynków, więc wygrana może dać niższy procent zniszczenia, mniej łupu i gwiazdek niż po ADR 0185.
- Wynik bitwy zmienia się dla tych samych danych, więc nowa wersja symulacji idzie z nową wersją gry
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]) i nowym packiem weryfikacji.
- Wybór celu jest deterministyczny (odległość w całych podjednostkach, czas w tickach).
- Bez nowych danych gracza i bez zmian w Supabase.
- Testy: `tests/test_attack_targets.gd`.

## Dotknięte notatki

- [[Manewry i zadania]]: kolejność celów atakującego.
- [[Otwarte pytania]]: wpis w „Ustalone”.
