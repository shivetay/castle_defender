# ADR 0130: Odlewnia dział podwaja wyjście Kopalni rudy

- **Status:** przyjęty
- **Data:** 2026-12-10
- **Issue:** #46 (epoka V), #960 (Odlewnia dział)

## Kontekst

Roadmapa 0.4 obiecuje, że w epoce V „Odlewnia podwaja żelazo” ([[Roadmapa do 1.0]]). #957 dodało do drzewka G13 Wielki
piec bez efektu. Kopalnia rudy ([[Klasy jednostek i produkcja]], #462) robi 1 żelazo z cyklu z 2 kamieni i węgla
drzewnego, a w epokach IV–V wytwórcy z żelaza zjadają go więcej, niż daje jedna Kopalnia. Serwer pilnuje przyrostu
towarów (`goods_too_fast`) i zużycia wejść (`goods_no_inputs`, [[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow|ADR 0035]]) z własnej kopii
przepisów, więc mnożnik musi liczyć się tak samo po obu stronach. Trzeba było ustalić, co znaczy „podwaja”, czy premia
rośnie z poziomem, ile Odlewni stoi i jak serwer ją sprawdza.

## Decyzja

- Gotowa Odlewnia dział (`BuildingTypes.Kind.FOUNDRY` = 51) podwaja **wyjście** przepisów Kopalni rudy: cykl daje
  2 żelaza zamiast 1 przy tych samych wejściach (`GoodsConfig.output_factor`, `FOUNDRY_IRON_FACTOR` = 2). Liczba cykli
  i zużycie kamienia oraz węgla się nie zmieniają.
- Mnożnik jest ×2 od V.1, na każdym poziomie Odlewni. Ulepszanie daje na razie tylko wytrzymałość; poziomy nabiorą
  znaczenia, gdy Odlewnia zacznie odlewać działa (poza #960).
- Najwyżej jedna Odlewnia na zamek (`BuildingTypes.one_per_castle`, także plac budowy i ruina), a premia obejmuje
  wszystkie Kopalnie rudy. Druga nie dałaby ×4.
- Odlewnia stoi od poziomu 21 (V.1), po G13, ma 3×2 kratki, TYMCZASOWY koszt i czas jak Prochownia (baza
  [120, 80, 30, 0], 65 s), bez złota ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]). Nie ma przepisów. W bitwie to
  zwykły budynek bez wybuchu.
- Premia działa tylko przy gotowej Odlewni; plac budowy nie podwaja. Serwer (`private.goods_recipes_for`) liczy ×2, gdy
  gotowa Odlewnia jest w poprzednim albo bieżącym zapisie, tak jak górna granica bierze najwyższy poziom wytwórcy z obu
  zapisów. Fałszywej Odlewni nie da się wpisać: zabudowę sprawdzają `castle_buildings_problem` (poziom 21+, jedna),
  `locked_new_building` (G13), `building_over_manor` i bilans kosztu budowy.
- Bez flagi w panelu admina i bez nowego `sim_version` (bitwa się nie zmienia).

## Rozważane opcje

- **×2 wyjścia z cyklu** (wybrana): żelaza jest naprawdę dwa razy więcej bez drugiego Mielerza, a serwer mnoży tylko
  wyjście przepisu.
- **×2 cykli**: odrzucone, bo podwaja też zużycie kamienia i węgla, więc bez dodatkowych Mielerzy nic by nie dawało.
- **Premia rosnąca z poziomem (V.1 +60% … V.5 +100%)**: odrzucone, bo roadmapa mówi o podwojeniu, a ułamkowe wyjście
  komplikuje rachunek całkowity.
- **Kilka Odlewni z sumującą się premią**: odrzucone, bo jedna budowla rozwiązuje cel, a ×4 rozbija ekonomię żelaza.

## Konsekwencje

- Mnożnik i koszt są TYMCZASOWE. Zmiana mnożnika wymaga migracji (`FOUNDRY_IRON_FACTOR` w `private.goods_recipes_for`).
- Starszy klient nie zna rodzaju 51. Migrację `20270111100000_foundry.sql` wgrywa się przed wydaniem klienta z #960;
  bez niej serwer odrzuca podwojone żelazo jako `goods_too_fast`.
- Testy: `tests/test_foundry.gd` (budynek, koszt, technologia, jedna na zamek, ×2 tylko dla Kopalni, pojemność
  zbrojowni, determinizm, rysunek, wiki, znaczniki migracji) i pgTAP `supabase/tests/database/foundry_test.sql`.
