# ADR 0161: Straty ataku schodzą z oddziałów tego rodzaju, gdy oddziału o ich id brakuje

- **Status:** przyjęty
- **Data:** 2026-12-14
- **Issue:** brak (review PR #1080)

## Kontekst

[[ADR/0019-straty-armii-liczy-serwer|ADR 0019]] kazał serwerowi odejmować poległych z `private.castle_army_pending`
tylko z oddziału o tym samym id, do zera, „bez przenoszenia na inne oddziały”. W review łączenia oddziałów (PR #1080)
wyszło, że spreparowany klient może przed zapisem zamku przenumerować oddział albo przenieść jego jednostki do nowego
oddziału tego rodzaju. Wyzwalacz `castles_army_losses` nie znajdował wtedy id albo odejmował tylko tyle, ile zostało
w oddziale, a reszta poległych wracała do armii.

Uczciwy telefon odsyła poległych w ich oddziale (`Recruitment.server_data`), dopóki serwer ich nie rozliczy, więc
reszty u niego nie ma. Jest jeden wyjątek: telefon zapominał czekających poległych (`Recruitment.held`) po dobie już
przy wczytaniu gry, przed pierwszym zapisem. Gracz, który nie włączył gry przez dobę po ataku, wysyłał zamek bez
nich, a serwer odejmował ich drugi raz (od #428, wydanie 0.7.0).

## Decyzja

1. Wyzwalacz `castles_army_losses` odejmuje poległych najpierw z oddziału o ich id. Resztę odejmuje z innych
   oddziałów tego samego rodzaju: najpierw spoza garnizonu Dworu (zadanie GARRISON = 6), potem z garnizonu, w obu
   grupach w kolejności zamku. Rodzaj pochodzi z wpisu armii ataku (`attacks.attacker_army`) na miejscu oddziału
   w `attacks.attacker_squads`. Bez tego wpisu reszta przepada jak dotąd.
2. `castles.army_applied` ma jeden wpis na parę (atak, oddział), także dla oddziałów, z których zeszła reszta.
   Wpis oddziału o id z kolejki jest zawsze, także z zerem. Telefon odejmuje je u siebie przez
   `Recruitment.settle_losses`, jak każde rozliczenie bez `held`.
3. Telefon zapomina poległych czekających dłużej niż doba (`RecruitmentConfig.HELD_TTL_MS`) dopiero w odpowiedzi
   na udany zapis zamku, po jej rozliczeniu (`Recruitment.expire_held`), a nie przy wczytaniu gry.

Zmienia punkt 1 (zdanie o przenoszeniu) i ostatnie zdanie punktu 3 z [[ADR/0019-straty-armii-liczy-serwer|ADR 0019]].

## Rozważane opcje

- **Reszta z oddziałów tego rodzaju** (wybrana): polegli nie wracają do armii, a uczciwy gracz nie widzi zmiany.
- **Odrzucenie zapisu, gdy oddziału z poległymi brakuje**: odrzucona. Gracz z błędem po stronie telefonu
  (np. zapomnianymi poległymi) utknąłby bez możliwości zapisu zamku.
- **Poprawka zapominania po dobie w osobnym PR**: odrzucona. Bez niej nowa reguła zabierałaby uczciwemu graczowi,
  który nie grał przez dobę, jeszcze więcej wojska.

## Konsekwencje

- Przenumerowanie albo rozbicie oddziału nie ratuje poległych. Straty spadają najpierw na zwykłe oddziały,
  garnizon traci jednostki dopiero wtedy, gdy innych oddziałów tego rodzaju brakuje.
- Łączenie oddziałów (PR #1080) jest zablokowane, dopóki straty czekają na serwer, więc uczciwy gracz nie trafia
  w regułę.
- Nowych danych o graczu nie ma. Migracja `20270213100000_army_losses_by_kind.sql` wymienia tylko ciało funkcji.
- Wpisów w `army_applied` może być więcej niż oddziałów ataku. Telefon przyjmuje do `CastleSync.MAX_ARMY_APPLIED`
  (64) wpisów.

## Dotknięte notatki

- [[Backend PvP]]: zdanie o stratach armii linkuje do tego ADR.
- [[ADR/0019-straty-armii-liczy-serwer|ADR 0019]]: linia statusu wskazuje zmienione punkty.
