# ADR 0251: Pomiń z wynikiem z serwera

- **Status:** przyjęty
- **Data:** 2026-12-30
- **Issue:** brak (rozmowa z właścicielką 30.12.2026)

## Kontekst

[[ADR/0082-szybka-bitwa-za-zloto|ADR 0082]] (punkt 3) każe telefonowi policzyć resztę pominiętej bitwy. Przy dużych armiach
trwa to długo i wygląda na zawieszenie gry, a armie będą rosnąć z epokami. Tę samą bitwę i tak liczy worker weryfikacji:
w PvP i w wyprawach działa `enforce`, a porzucony atak worker rozstrzyga sam
([[ADR/0018-porzucony-atak-rozstrzyga-serwer|ADR 0018]]). Z 14 dni na produkcji wynik workera był po 5–7 s (mediana),
w 90% bitew do 13–17 s.

## Decyzja

1. **Kto liczy:** po Pomiń w ataku na gracza i w wyprawie na zamek-bota bitwę kończy serwer. Fale PvE dalej liczy telefon,
   bo nie idą do workera. Cena (5 zł), przycisk i drugie dotknięcie bez zmian.
2. **Czekanie:** zasłona z pojedynkiem stoi najwyżej 10 s od Pomiń. Potem gracz wraca do zamku z komunikatem, a okno wyniku
   otwiera się samo, gdy wynik jest gotowy. Telefon pyta co 2 s (10 razy), potem jak w
   [[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]].
3. **Bez serwera:** gdy serwer nie odpowie w 5 s, odmówi albo nie działa w `enforce`, resztę liczy telefon jak dotąd.
4. **Nowy atak:** do wyniku, najwyżej 2 minuty, nie da się otworzyć Wyprawy. Poległych zna na razie tylko serwer, więc gracz
   wysłałby drugi raz tych samych żołnierzy.
5. **Droga na serwerze:** `finish_attack` z `{"attack_id", "quick": true}` woła `public.skip_attack`: atak dostaje `quick`
   i status `abandoned`, a istniejące wyzwalacze wkładają go od razu do kolejki. Klient nie wysyła wyniku.
6. **Gdy worker nie policzy (3 próby):** pominięta bitwa nie daje łupu, ale armia, namiot i wozy wracają, a ranking się nie
   zmienia. Gracz nie ma wpływu na taką awarię. Porzucony atak bez Pomiń dalej liczy się jak przegrana.
   Właścicielka potwierdziła ten punkt 30.12.2026.
   Limit czasu jednej próby workera rośnie ze 120 do 240 s.

## Rozważane opcje

- **Wynik z workera** (wybrana): telefon nie liczy nic, a serwer nie liczy więcej niż dotąd.
- **Czekanie bez limitu na zasłonie:** odrzucone, bo najdłuższe weryfikacje trwają ponad minutę.
- **Od razu do zamku, bez zasłony:** odrzucone, bo zwykle wynik jest po kilku sekundach.
- **Odmowa Pomiń bez sieci:** odrzucona, bo telefon umie policzyć bitwę sam.

## Konsekwencje

- Okno wyniku pominiętej bitwy nie ma wiersza o zabitych wrogach i straconych jednostkach, bo worker podaje tylko ocalałych.
  Poległych, rannych, łup, gwiazdki i PD generała pokazuje jak dotąd. Po ponownym starcie gry okno jest bez poległych.
- Serwer: migracja `20270709100000_skip_attack.sql` i testy `skip_attack_test.sql`; `attack_status` podaje ocalałych
  tylko po pominiętej bitwie bez wyniku z telefonu. Nowych danych o graczu nie ma.
- Kolejność wdrożenia dowolna: starsza Edge Function odrzuca nowe żądanie, a wtedy liczy telefon.
- Zmienia punkt 3 ADR 0082 i, tylko dla pominiętych bitew, skutek `failed` z ADR 0018.

## Dotknięte notatki

- [[Interfejs]]: Pomiń na ekranie bitwy.
- [[Serwer]]: pominięte ataki.
- [[Otwarte pytania]]: ustalenie.
