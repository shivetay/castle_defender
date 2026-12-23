# ADR 0127: Pierwszy start ataku zawsze z dołu mapy, wybór strony tylko po zwiadzie

- **Status:** częściowo zastąpiony przez [[ADR/0232-strona-startu-dla-obu-grup-fal|ADR 0232]]
- **Data:** 2026-12-10
- **Zastępuje częściowo:** [[ADR/0110-pierwszy-start-bez-zwiadu-drugi-po-zwiadzie|ADR 0110]] (pkt 1 i przycisk pierwszego startu z pkt 10)

## Kontekst

Od [[ADR/0110-pierwszy-start-bez-zwiadu-drugi-po-zwiadzie|ADR 0110]] (#834) gracz wybierał pierwszą stronę startu
ataku na każdej krawędzi z lądem, także bez zwiadu. Właścicielka uznała to za błąd: bez wysłania zwiadowców gracz nie
powinien wybierać, skąd atakuje. Wybór miejsca ataku ma być nagrodą za udany zwiad. Na pytanie, gdzie może stać
pierwszy start po zwiadzie, odpowiedziała: „pierwszy atak zawsze idzie z dołu ekranu”.

## Decyzja

1. Pierwszy start jest zawsze domyślny: z drogi wejścia (`BotCastle.edge_road`), która leży u dołu mapy. Gracz go nie
   wybiera, ani bez zwiadu, ani po zwiadzie, ani na zamku-bocie. Przycisk „Obóz: <strona> ▸” znika z planu ataku.
2. Drugi start zostaje jak w ADR 0110 (pkt 2–8): tylko po udanym zwiadzie (dane z ostatniej doby), na stronie
   odsłoniętej i innej niż pierwsza; na zamkach-botach go nie ma. Udany zwiad jest więc jedynym sposobem, by wybrać
   miejsce ataku.
3. Klient nie wysyła pola `side` (`AttackPlan.put_side` usunięte), a plan z zapisu gry ani z ekranu planu go nie ma.
   Pole `side` zostaje w `AttackPlan.from_server`, bo powtórka i weryfikacja odtwarzają stare ataki z zapisaną stroną.
4. Serwer odrzuca każdą pierwszą stronę jako `bad_side`: wyzwalacz `attacks_side_default` na `public.attacks`
   (migracja `20270109100000_first_start_default.sql`) nie pozwala ustawić `attack_side` na inną niż null. Stare ataki
   ze stroną zostają bez zmian. Funkcje startu ataku i Edge Functions się nie zmieniają (znają już `bad_side`).
5. Bitwa i symulacja się nie zmieniają: atak bez strony startował z drogi już wcześniej, więc nie ma nowego
   `sim_version` ani packa weryfikacji.
6. Wiki: hasło „Obóz ataku” mówi, że pierwszy obóz jest zawsze u dołu mapy, a drugi daje udany zwiad.

## Wdrożenie

Migrację wgrywa właścicielka po merge'u. Do tego czasu serwer przyjmuje pierwszą stronę ze starszych wersji gry,
a nowa wersja i tak jej nie wysyła. Starsza gra z wybraną stroną dostaje po migracji `bad_side` i może zaatakować
bez wyboru strony.

## Rozważane opcje

- **Pierwszy start zawsze z drogi u dołu, wybór tylko drugiego po zwiadzie** (wybrana): dosłownie reguła
  właścicielki, najprostsza dla gracza i bez zmian w bitwie.
- **Po zwiadzie wybór pierwszego startu wśród stron odsłoniętych** (stan z ADR 0084): odrzucone, bo pierwszy start
  ma zawsze iść z dołu.
- **Sprawdzenie w `launch_attack` zamiast wyzwalacza**: wymagałoby kopii całej funkcji z ostatniej migracji; wyzwalacz
  daje tę samą ochronę na każdej drodze zapisu przy mniejszym ryzyku rozjazdu.

## Dotknięte notatki

- [[Zwiad i kontrwywiad]]
- [[Koncept gry]]
- [[Interfejs]]
- [[Backend PvP]]
- [[Otwarte pytania]]
