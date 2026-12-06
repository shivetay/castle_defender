# ADR 0103: Odwet

- **Status:** przyjęty
- **Data:** 2026-12-06
- **Issue:** #41

## Kontekst

[[Roadmapa do 1.0]] zapowiada Odwet w wersji 0.2: raz na 24 h można zaatakować gracza, który Cię napadł, mimo jego
tarczy. Dziś `begin_attack` odrzuca cel z tarczą (8 h po ≥30% zniszczeń), spoza Elo ±100
([[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]]), z innej epoki
([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]], pkt 3 zapowiada, że Odwet też trzyma się epoki),
zaatakowany przez Ciebie w ostatnich 24 h albo zajęty. Historia obron (`defense_history`, #328) celowo nie oddaje
id napastnika, tylko nick. [[Ekonomia i złoto]] mówi, że Odwet nie daje złota.

## Decyzja

1. Odwet zaczyna się z Historii obron: wiersz ataku, który da się pomścić, ma przycisk „Odwet” (po prawej, na całą
   wysokość wiersza). Dotknięcie reszty wiersza dalej włącza powtórkę. Gdy limit jest zużyty, przycisk jest
   wyszarzony z czasem do następnego Odwetu („za 4h”).
2. Pomścić można zakończony atak gracza na mój zamek, którego skutki weszły, zakończony w ciągu ostatnich 24 h.
   Napastnik musi mieć zamek i być w mojej epoce (ADR 0010). Każdy atak można pomścić raz.
3. Jeden Odwet na gracza na 24 h, na kogokolwiek, liczony od startu ataku odwetowego (także porzuconego).
4. Odwet omija tarczę napastnika i warunek Elo ±100. Zostają: ta sama epoka, cel zajęty innym atakiem, poprawny
   zamek i obrona, limity armii i tempa oraz blokada „atakowałeś go w ostatnich 24 h”.
5. Odwet daje drewno, kamień i żywność jak zwykły atak, złoto 0. Elo obu stron zmienia się jak zwykle.
   ≥30% zniszczeń daje napastnikowi tarczę 8 h jak zwykle (dłuższa z dwóch tarcz zostaje).
6. Zwiad na napastnika działa jak dotąd (zwiad nie sprawdza tarczy) i nie zużywa limitu Odwetu.
7. Klient wskazuje Odwet id ataku z historii (`revenge_of`), a nie id gracza; napastnika ustala serwer. Karta celu
   z `find_targets` (`revenge_card`) podaje id napastnika tak jak zwykła karta celu. Historia dalej nie oddaje
   id napastnika.
8. Napastnik widzi w swojej Historii obron dopisek „Odwet” przy ataku, który był Odwetem. Odwetu nie da się
   pomścić (bez ataków w kółko mimo tarcz).
9. Bez flagi w panelu admina, od epoki I.

## Rozważane opcje

- **Limit raz na 24 h na gracza** (wybrana): prosto i zgodnie z roadmapą. Odrzucona: raz na 24 h na każdego
  napastnika, bo przy wielu napastnikach Odwet stałby się zwykłym atakiem bez tarcz.
- **Odwet omija tarczę i Elo** (wybrana): napastnik sam wybrał ten cel, a Elo mogło się od tego czasu zmienić.
  Odrzucona: tylko tarcza, bo po zmianie Elo przycisk często by nie działał.
- **Złoto 0 przez kopię zamku z 0 złota** (wybrana): łup liczony z kopii w `end_attack`, `private.attack_loot`
  i na telefonie (`PlayerCastle.stash_of`) daje wtedy 0 złota bez zmian w trzech miejscach liczenia łupu.
  Odrzucona: osobny warunek Odwetu w każdym miejscu liczenia łupu (trzy kopie tej samej reguły).
- **Id ataku zamiast id gracza w żądaniu** (wybrana): historia nie musi oddawać id napastnika, a serwer i tak
  musi sprawdzić, że cel to napastnik z tego ataku.
- **Ślad Odwetu u napastnika** (wybrana na prośbę właścicielki): dopisek „Odwet” w jego historii. Odrzucona:
  osobny ticket.

## Konsekwencje

- Baza: `attacks.revenge_of` (indeks unikalny: każdy atak raz), `private.revenge_wait_s`, `private.revenge_open`,
  `private.revenge_target`, `public.revenge_card`, `begin_attack` z `p_revenge`, `defense_history` z `revenge_s`
  i `was_revenge`. Karta celu liczy się we wspólnej `private.target_card` (też w `match_targets`). Testy:
  `supabase/tests/database/revenge_test.sql`.
- Edge Functions: `start_attack` przyjmuje `revenge_of` obok `defender_id`, `find_targets` z `revenge_of` oddaje
  jedną kartę, `defense_history` oddaje `revenge_s` i `was_revenge`. Odmowy: `404 revenge_not_found`,
  `409 revenge_taken`, `409 revenge_cooldown`.
- Klient: przycisk w `ReplayPanel`, karta napastnika na ekranie Wyprawy (`TargetPicker`, „Odwet:” przed nazwą zamku),
  `TargetSearch.Target.revenge_of` w `start_attack`. Hasło „Odwet” w Wiki stoi w dziale Klasy obok innych reguł,
  bo szósta zakładka nie mieści się w 320 px.
- Nowe pole ataku nie jest daną osobową; znika z atakiem (retencja ataków).
- Migrację wgrywa się na projekt w chmurze osobno, za zgodą właścicielki.

## Dotknięte notatki

- [[Roadmapa do 1.0]]: link do tego ADR przy Odwecie.
- [[Backend PvP]]: Odwet w doborze i przebiegu ataku.
- [[Ekonomia i złoto]]: link przy „Odwet nie daje złota”.
