# ADR 0173: Zapis zamku co 45 s i bez osobnego zapisu obrony

- **Status:** przyjęty
- **Data:** 2026-12-16
- **Issue:** brak
- **Zastępuje częściowo:** [[ADR/0036-zapis-zamku-pomija-niezmienione-czesci|ADR 0036]] (odrzucona tam rzadsza wysyłka z telefonu)

## Kontekst

Zapis zamku to najdroższa rzecz w bazie: co najmniej 57% czasu zapytań na produkcji. Zapis ma wysoki koszt stały,
także dla małego zamku, a na nowym połączeniu kosztuje ponad dwa razy więcej niż na rozgrzanym. Najwięcej daje więc
mniej żądań.

Logi produkcji z 16.12.2026 (07:00–19:45 UTC): 1365 zapisów zamku i 1314 zapisów `defense_layouts`. 38% zapisów zamku
szło 14–20 s po poprzednim, czyli wymuszał je odstęp 15 s. Osobny zapis obrony niczego nie zmieniał: od
[[ADR/0051-obrona-do-ataku-zapisuje-serwer-z-zamkiem|ADR 0051]] serwer ustawia `defense_layouts` przy każdym zapisie zamku.

## Decyzja

1. Telefon zapisuje zamek najwyżej co 45 s (`SupabaseClient.PUSH_INTERVAL_S`, było 15 s).
2. Zapis od razu (`flush()`) zostaje: wyjście z gry, atak, zwiad, sklep i reklamy. Dochodzą
   odbiór poczty (serwer liczy wolne miejsce w magazynie), odbiór Daru władcy i przyspieszenie budowy z daru: żądanie
   czeka na zapis zamku (`CastleWait`). Dar czekał dotąd stałe 20 s, co przy odstępie 45 s już nie wystarcza.
3. Telefon nie wysyła `defense_layouts`. Po zapisie zamku idzie najwyżej nick, gdy się zmienił.
4. Zapis wywołany w obsłudze odpowiedzi na zapis zamku (#801) czeka na jej koniec (`_castle_settling`). Wcześniej
   pilnowało tego zajęcie kanału żądaniem obrony.

## Rozważane opcje

- **45 s** (wybrana przez właścicielkę): szacunkowo 25–30% mniej zapisów zamku.
- **30 s:** szacunkowo ok. 20% mniej zapisów.
- **Większa instancja Supabase:** nie usuwa przyczyny.

## Konsekwencje

- Inni gracze mogą widzieć zamek starszy o najwyżej 45 s gry. Zapis na telefonie działa jak dotąd, więc awaria gry nie
  cofa postępu na tym samym telefonie.
- Łup i straty, które serwer dopisuje przy zapisie, mogą dojść do gry do 45 s później, gdy gracz nic nie robi.
- Starsze wersje gry dalej zapisują co 15 s i wysyłają obronę. Uprawnienia i wyzwalacze `defense_layouts` zostają dla nich.
- Limit serwera (90 zapisów w 10 minut) się nie zmienia.
- Po wydaniu trzeba porównać z logami liczbę zapisów na gracza.

## Dotknięte notatki

- [[Serwer]]: odstęp zapisu zamku.
