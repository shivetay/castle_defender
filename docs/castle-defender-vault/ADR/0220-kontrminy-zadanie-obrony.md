# ADR 0220: Kontrminy (O18): Górnik i Saper niszczą podkop z posterunku

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1263 (rodzic #113)

## Kontekst

[[Manewry i zadania]] i [[Drzewko technologiczne]] mają Kontrminy w epoce V, ale technologii O18 i zadania nie było w grze.
Podkop jest szybki: 10 Górników wali odcinek muru w 6 s, a 10 Saperów w 3 s
([[ADR/0214-saper-podkop-bastionu-i-pulapki|ADR 0214]]). Obrońca nie miał na niego odpowiedzi poza strzelcami i wypadem.
Zadania obrony były dotąd przypisane do klas, a Górnik i Saper dzielą klasę z Cieślą i machinami.

## Decyzja

Liczby są TYMCZASOWE.

- **Technologia O18:** epoka V, gałąź Obrona, wymaga O15. Koszt i czas ze wzoru drzewka, bez złota, nie ★.
- **Zadanie `COUNTERMINE` (11):** tylko Górnik i Saper, po O18. To pierwsze zadanie zależne od jednostki, a nie od klasy.
- **Zasięg:** oddział stoi na wskazanej kratce strefy obrony i nie wychodzi. Słyszy każdy podkop do 5 kratek od niej
  (`COUNTERMINE_RADIUS`), od pierwszego ticku kopania.
- **Praca:** 20 górniko-sekund (`COUNTERMINE_S`), Saper liczy się podwójnie. Jeden podkop naraz, najbliższy. Praca kilku
  oddziałów przy tym samym podkopie się sumuje.
- **Skutek:** postęp podkopu przepada, odcinka nie da się już podkopać w tej bitwie, a każdy kopiący pod nim dostaje
  40 obrażeń (`COUNTERMINE_DAMAGE`). Potem walczy jak bez rozkazu.
- **Wróg obok:** z wrogiem w zasięgu ciosu oddział walczy i nie kopie.
- **Serwer:** zapis zamku z zadaniem 11 bez O18 to `bad_defense`. Symulacja też pomija takie zadanie i zadanie innej jednostki.

## Rozważane opcje

- **Oddział sam idzie do podkopu:** odrzucone. Przy obecnym tempie Podkopu nie zdążyłby dojść.
- **Kontrmina tylko cofa postęp:** odrzucone. Atakujący kopałby dalej, a obrońca nic by nie zyskał.
- **Zadanie dla całej klasy inżynierów:** odrzucone. Cieśla i machiny nie kopią.
- **Osobna bramka wersji symulacji:** niepotrzebna. Bitwy bez Kontrmin liczą się jak dotąd, a starsza gra pomija nieznane zadanie.

## Konsekwencje

- Miejsce ma znaczenie: jeden oddział pilnuje ok. 11 kratek muru, więc atakujący może kopać gdzie indziej.
- 10 Saperów niszczy podkop w 1 s, a 5 Górników w 4 s, więc mały oddział nie zatrzyma dużej grupy Saperów.
- Boty Kontrmin nie dostają, wskaźnik siły obrony ich nie liczy, a generał Quen (Inżynier fortyfikacji) czeka na osobne zadanie.
- O18 i zadania uczy serwer migracja `*_countermines.sql`, a testy pgTAP sprawdzają drzewko, epokę, O15 i O18 przy zadaniu.

## Dotknięte notatki

- [[Drzewko technologiczne]], [[Manewry i zadania]], [[Balans]].
- [[Otwarte pytania]]: wpis w „Ustalone”.
