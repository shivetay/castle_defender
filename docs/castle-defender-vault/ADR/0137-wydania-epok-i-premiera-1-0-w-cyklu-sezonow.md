# ADR 0137: Wydania epok i premiera 1.0 w cyklu sezonów

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #66, #137 (powiązane #835, #45)

## Kontekst

Gra jest w Google Play we wczesnym dostępie (wersja 0.14.3, epoki I–V). Właścicielka zapytała, jak wydawać
kolejne epoki, jak dojść do 1.0 i czy po dużym wydaniu z nową epoką warto zerować konta.

Fakty z vaultu i kodu, które zawężają decyzję:

- Start każdego sezonu, także pierwszego, zeruje zamki. Konto, nick, odznaki, władcy, generałowie, jednostki
  dziedzictwa i trwałe odblokowania zostają
  ([[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]],
  [[ADR/0107-zerowanie-zamkow-na-start-sezonu|ADR 0107]]). Pytanie o osobny reset kont jest więc w praktyce
  rozstrzygnięte: resetem jest start sezonu.
- Sezon trwa 6 tygodni z przerwą 7–14 dni, a tworzy go admin
  ([[ADR/0106-sezony-na-serwerze|ADR 0106]]).
- Sezon 1 jeszcze nie wystartował, bo graczy jest za mało. Właścicielka planuje start w styczniu 2027,
  z możliwym przesunięciem.
- Treść z epoki N widać dopiero od epoki N ([[ADR/0052-widocznosc-tresci-do-epoki-gracza|ADR 0052]]).
- Progi wersji klienta `recommended_code` i `min_code` ustawia się w Supabase
  ([[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]]).
- Złoto kupione za PLN przepada z resetem sezonu, a płatności są za flagą `purchases`, dziś wyłączoną
  ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).
- Ticket #137 zbiera zadania wersji 1.0, a #66 to sama premiera w Google Play.

## Decyzja

**1. Kiedy wychodzi nowa epoka**

- Do startu Sezonu 1 nowe epoki i zmiany `sim_version` wychodzą wtedy, gdy są gotowe.
- Od Sezonu 1 nowa epoka, duża zmiana balansu i zmiana `sim_version` wchodzą tylko na start sezonu, czyli
  wychodzą w przerwie. W trakcie sezonu idą tylko poprawki i treści, które nie zmieniają symulacji. Wyjątek to
  pilna poprawka błędu w symulacji.
- Nowa epoka nie dostaje flagi `feature.*`. Wystarcza widoczność do epoki gracza (ADR 0052) i zerowanie zamków
  na start sezonu: przez pierwsze dni nikt do niej nie dojdzie.
- Gdy dane progresji (#812) pokażą, że najlepsi gracze dochodzą do ostatniej epoki za wcześnie, skraca się
  sezon. Nowej epoki nie otwiera się w trakcie sezonu.

**2. Wydanie w przerwie między sezonami**

- Przerwa trwa co najmniej 10 dni (zmienia dolną granicę 7 dni z ADR 0095).
- APK z nową epoką idzie najpierw na zamknięte testy na 2–3 dni, potem do produkcji z rolloutem etapowym
  20% → 100% w ok. 3 dni.
- Przed startem sezonu `min_code` rośnie do nowej wersji (ADR 0006), żeby nikt nie zaczął sezonu na starym
  kliencie.

**3. Start Sezonu 1**

- Sezon 1 startuje, gdy przez 2 kolejne tygodnie co najmniej 30 graczy tygodniowo robi co najmniej 3 ataki PvP
  (TYMCZASOWE) i gotowe są funkcje konieczne przed sezonem. Ich listę właścicielka spisuje w tickecie.
  Plan to styczeń 2027, a start może się przesunąć.
- Od najbliższego wydania gracze wiedzą, że start Sezonu 1 wyzeruje zamki: zdanie w opisie gry w Google Play,
  list w Poczcie władcy do wszystkich i linijka w Wiki. Sens: „Wczesny dostęp: na start Sezonu 1 zamki zaczną
  od nowa. Konto i nick zostają”.
- Przy starcie Sezonu 1 serwer przyznaje odznakę „Założyciel” przy nicku kontom założonym przed startem, które
  mają Dwór na poziomie co najmniej 5 albo co najmniej 10 bitew. Odznaka jest wyłącznie kosmetyczna.

**4. Premiera 1.0**

- Sezon 1 odbywa się jeszcze we wczesnym dostępie. Premiera 1.0 (wyjście z wczesnego dostępu, karta w sklepie,
  promocja) to start Sezonu 2.
- Poza zwykłym zerowaniem na start sezonu nie ma żadnego dodatkowego resetu kont ani zamków z okazji 1.0.
- Kryteria 1.0: zamknięte zadania #137, co najmniej jeden pełny sezon bez anulowania i zdrowe wskaźniki awarii
  i ANR w Android Vitals. 1.0 nie czeka na wszystkie epoki ani na płatności.
- Kolejne epoki po premierze wychodzą jako wersje 1.x, zawsze na start sezonu.

**5. Co zostaje na zawsze**

- Od 1.0 opis w sklepie, regulamin i ekran „Nowy sezon” mówią wprost, co przetrwa każdy sezon: konto, nick,
  odznaki, władcy, generałowie, jednostki dziedzictwa i kupione trwałe odblokowania. Wszystko inne zeruje się
  na start sezonu.
- Dziedzictwo zdobyte w sezonach przed 1.0 zostaje i nie jest cofane.

**6. Ogłoszenia**

- 7 dni przed końcem sezonu: zapowiedź w Poczcie władcy i na Discordzie (#patch-notes) z datą końca i nowościami
  następnego sezonu.
- Przy starcie ekran „Nowy sezon” pokazuje nową epokę w nagłówku, gdy sezon ją przynosi.

**7. Płatności**

- Flaga `purchases` zostaje wyłączona co najmniej do startu Sezonu 1. Złoto kupione przed nim przepadłoby razem
  z zamkiem.
- Płatności włącza się tylko na start sezonu, nigdy w jego trakcie ani tuż przed końcem.
- Moment włączenia wybiera właścicielka, gdy uzna, że w grze jest dość treści, za którą warto płacić. ADR nie
  ustala na to progu.

## Rozważane opcje

- **Bez resetów, tylko miękki reset Elo w sezonach**: odrzucona, bo ADR 0095 już ustalił, że sezon zeruje zamki.
  Ta decyzja nie jest zmieniana.
- **Osobny „wipe” przed 1.0**: odrzucona. Start sezonu i tak zeruje zamki, a drugi reset zabrałby więcej, niż
  daje.
- **Nowa epoka w trakcie sezonu za flagą**: odrzucona, bo psuje wyścig sezonu, bo daje przewagę tym,
  którzy już są w ostatniej epoce. Wybrano krótszy sezon z danych #812.
- **1.0 razem ze startem Sezonu 1**: odrzucona. System sezonów nie byłby sprawdzony na produkcji przed promocją.
  Wybrano Sezon 1 we wczesnym dostępie i 1.0 ze startem Sezonu 2.
- **1.0 dopiero po wszystkich epokach (do napoleońskiej)**: odrzucona. Opóźniłaby premierę bez potrzeby, a epoki
  i tak wychodzą co sezon.
- **Płatności jako warunek 1.0**: odrzucona. Właścicielka chce najpierw mieć w grze dość treści.
- **Start Sezonu 1 „gdy będzie dość graczy” bez liczby**: odrzucona, bo start mógłby się przesuwać bez końca.

## Konsekwencje

- Wersje: nowa epoka to wersja minor (0.x, po premierze 1.x), poprawki to patch. Numer wydania nadal wybiera
  właścicielka.
- Przerwa między sezonami wydłuża się do co najmniej 10 dni. Ustawienie w panelu admina i ADR 0095 trzeba czytać
  razem z tym ADR-em.
- Odznaka „Założyciel” to nowa nagroda na serwerze. Potrzebny jest ticket: serwer (przyznanie przy starcie
  Sezonu 1 w `season_tick`, warunki z `players.created_at`, poziomu Dworu i liczby bitew), pgTAP i rysunek
  odznaki w kodzie z palety. Bez nowych danych osobowych.
- Potrzebny jest ticket na uprzedzenie graczy (tekst w Google Play, list w Poczcie, Wiki) i ticket z listą
  funkcji koniecznych przed Sezonem 1 wraz z pomiarem progu aktywności PvP.
- #137 dostaje kryteria 1.0 z punktu 4, a #66 informację, że premiera to start Sezonu 2.

## Dotknięte notatki

- [[Model wydania]]: nowa sekcja „Wydania, sezony i 1.0”.
- [[Otwarte pytania]]: wpis w „Ustalone”.
