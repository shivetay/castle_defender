# ADR 0094: Priorytety celów atakującego

- **Status:** przyjęty, część zmieniona przez [[ADR/0257-donzon-pierwszy-od-98-sekundy|ADR 0257]]
- **Data:** 2026-12-05
- **Issue:** #756

## Kontekst

Atakujący bez rozkazu i w Szturmie frontalnym robił dwie rzeczy: bił najbliższego wroga w polu
widzenia (`Battle._enemy_for`) albo szedł ścieżką A* na donżon, burząc budynek, który stał mu na
ścieżce (`Battle._walk` z `breach`). Baszta strzela na `BattleConfig.TOWER_RANGE` kratek (z premią
Kopca), a atakujący bił ją tylko wtedy, gdy stała mu na drodze. Oddziały ginęły więc od ostrzału
baszt, obok których przechodziły.

## Decyzja

- Atakujący wybiera cel w kolejności:
  1. wróg w zasięgu ciosu albo strzału: bije go od razu (samoobrona);
  2. baszta (`BuildingTypes.is_tower`: wieża drewniana / czworoboczna, Baszta okrągła i artyleryjska),
     w której zasięgu (`Battle.tower_range`) stoi; z kilku najbliższa, przy remisie niższe id. Strzelec
     ostrzeliwuje ją z miejsca, gdy ma ją w swoim zasięgu, a inaczej podchodzi. Piechota idzie pod nią
     i burzy ją, rozbijając też umocnienie na drodze;
  3. wróg w polu widzenia: pościg jak dotąd;
  4. marsz na donżon; umocnienie na ścieżce burzy jak dotąd.
- Baszta raz wybrana zostaje celem jednostki (`Fighter.tower`), aż padnie albo jednostka się wycofa.
- Zasada działa bez rozkazu oraz w Szturmie frontalnym i Oskrzydleniu (po obejściu), ale tylko wtedy,
  gdy celem jest donżon z automatu. Budynek wskazany w planie i pozostałe manewry (Ostrzał, Drabiny,
  Taran, Podpalenie, Wyłom, Podkop, Wieża oblężnicza, Na machiny, Osłona, Tabor) zostają bez zmian.
  Oddział, którego cel padł, walczy dalej jak bez rozkazu, więc też według tej kolejności.
- Baszty biorą na cel tylko piechota lekka, ciężka i strzelcy z atakiem. Konnica, jednostki specjalne
  i machiny (Taran, Wóz, artyleria, Trebusz, Wieża oblężnicza) mają własne cele.
- Donżon zostaje celem końcowym. Nie ma ustawień priorytetów dla gracza.
- Ta sama zasada obowiązuje wszystkich atakujących: ataki gracza, ataki botów i fale PvE. Nie ma flagi.

## Rozważane opcje

- **Baszta po samoobronie, przed pościgiem** (wybrana): piechur nie odwraca się od wroga, który go bije,
  ale nie stoi pod ostrzałem i nie goni obrońców, kiedy baszta go razi.
- **Kolejność z ticketu (wieże → umocnienia → jednostki → donżon)**: odrzucona, bo jednostka szłaby pod
  basztę, mając wroga przy sobie.
- **Każda baszta po drodze, bez względu na zasięg**: odrzucona, bo oddziały rozbiegałyby się po całym
  zamku zamiast iść na cel.
- **Baszta w zasięgu z zapasem kilku kratek**: odrzucona, bo próg „w jej zasięgu” jest czytelny dla
  gracza i zgadza się z zasięgiem rysowanym na planie (#730).
- **Także konnica**: odrzucona, bo konnica nie służy do burzenia budynków (por. [[ADR/0087-konnica-na-machiny|ADR 0087]]).
- **Wyjątek dla fal PvE**: odrzucony, jedna symulacja ma jedne zasady.

## Konsekwencje

- Baszty obrońcy padają częściej, także w obronie przed falami PvE i botami. Wynik bitwy zmienia się
  dla tych samych danych, więc nowa wersja symulacji idzie z nową wersją gry
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]); weryfikacja na serwerze liczy ją nowym packiem.
- Wybór celu jest deterministyczny (stała kolejność id baszt, odległość w całych podjednostkach).
- Bez nowych danych gracza i bez zmian w Supabase.
- Testy: `tests/test_attack_targets.gd`.

## Dotknięte notatki

- [[Manewry i zadania]]: Szturm frontalny i kolejność celów atakującego.
