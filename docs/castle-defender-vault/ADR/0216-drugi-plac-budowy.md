# ADR 0216: Drugi plac budowy (U6): dwie budowy naraz

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1250

## Kontekst

[[Drzewko technologiczne]] od początku ma U6 „2 budowy jednocześnie” w epoce III. Kolejka i serwer zakładały jedną budowę:
grę ograniczało pierwsze zlecenie, a serwer liczył zabudowę jednym zegarem ([[ADR/0042-miejsca-kolejki-budowy-za-zloto|ADR 0042]]).

## Decyzja

1. U6 (Użyteczne, epoka III, wymaga U4) daje **dwie budowy naraz**, w dowolnym zestawie, także z Dworem.
2. Koszt i czas badania **×3** (`TechTree.COST_FACTOR`, jak S14): 3240 drewna, 2430 kamienia, 10 530 żywności, 10 h 12 min,
   bez złota. TYMCZASOWE.
3. Drugi plac jest dodatkowy: 2 zlecenia w toku, 3 czekające i do 4 kupionych. Wolny plac bierze następne zlecenie
   z kolejki, także offline, a po zbadaniu U6 od chwili końca badania.
4. Skrócenie budowy (sklep, reklama, Dar władcy) dostaje budowa, której zostało **więcej** czasu. Okna wyboru nie ma.
5. Serwer: z U6 w zapisie czas od poprzedniego zapisu liczy się podwójnie, kredyt sięga czasu obu budów, a w kolejce mieści
   się jedno zlecenie więcej. Zapis, w którym U6 dopiero się skończyło, liczy cały odstęp podwójnie
   (jak skrócenie w [[ADR/0209-krotsza-budowa-z-technologii|ADR 0209]]).

## Rozważane opcje

- **Dwie dowolne budowy za ×3 badania** (wybrana): prosta zasada, a cena odpowiada sile.
- **Dwór tylko na pierwszym placu**: odrzucone, dodatkowa reguła bez zysku dla gracza.
- **Drugi plac zamiast miejsca czekającego**: odrzucone, badanie zabierałoby coś, co gracz już ma.
- **Wybór budowy do skrócenia w oknie**: odrzucone, dodatkowy krok przy każdej reklamie.
- **Osobny zegar serwera na każdą budowę**: odrzucone, wymagałby zaufania do czasów z telefonu.

## Konsekwencje

- Serwer zna tylko łączny czas budów. Spreparowany klient z U6 może więc postawić jeden budynek dwa razy szybciej, ale
  nie zbuduje łącznie więcej niż uczciwy gracz z dwiema budowami.
- Procent z reklamy i Daru liczy się przy U6 z czasów, które podaje telefon, najwyżej do czasu zlecenia z tabel serwera.
- Nowy rodzaj budynku dopisuje się w `private.queue_order_ms`, a nie w `private.queue_head_ms`.
- Wtyczka powiadomień ma 9 miejsc zamiast 8. Starsza pomija dziewiąte.
- Migracja `*_second_site.sql` idzie przed wydaniem gry.

## Dotknięte notatki

- [[Drzewko technologiczne]]: U6.
- [[Progresja budowy]]: dwie budowy naraz.
- [[Ekonomia i złoto]]: długość kolejki z U6.
- [[Otwarte pytania]]: wpis w „Ustalone”.
