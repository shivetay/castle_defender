# ADR 0213: Arsenał nie powstaje, jego jednostki szkolą istniejące budynki

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1258

## Kontekst

Notatka [[Budynki/Załoga i administracja|Załoga i administracja]] miała w epoce V budynek Arsenał: strzelcy z bronią palną,
kanonierzy, Strzelec wyborowy i badania gałęzi Atak. Zanim przyszła na niego kolej, jego jednostki dostały inne budynki:
Muszkieter Plac łuczniczy ([[ADR/0135-muszkieter-nastepca-hakownika|ADR 0135]]), Strzelec wyborowy Puszkarza
([[ADR/0136-strzelec-wyborowy-celuje-w-machiny-i-strzelcow|ADR 0136]]), Fizylier Plac łuczniczy i Woltyżer Kwatery
([[ADR/0179-piechota-epoki-vi-bagnet-szyk-granaty|ADR 0179]]), a działa Prochownia. ADR 0135 i 0136 odrzuciły Arsenał „na teraz”.
Bez budynku zostały tylko planowane Saper (#1261) i Petardier (#1262).

## Decyzja

1. Arsenał nie powstaje.
2. Strzelcy z bronią palną, Strzelec wyborowy, Woltyżer i działa zostają w swoich obecnych budynkach.
3. Sapera i Petardiera szkoli Kuźnia, jak Górnika. Ich koszty i działanie ustalają #1261 i #1262.
4. Gałąź Atak badają Kwatery we wszystkich epokach.
5. Limit armii zostaje bez zmian ([[ADR/0168-limit-armii-z-budynkow-klas|ADR 0168]]).

## Rozważane opcje

- **Rezygnacja** (wybrana): każda jednostka ma już budynek, a gracz nie stawia kolejnego, żeby szkolić to samo.
- **Arsenał przejmuje strzelców z bronią palną:** odrzucona. Plac łuczniczy traci sens w epoce V, a trwające szkolenia,
  zapis zamku i serwer wymagałyby przenosin.
- **Arsenał tylko dla Sapera i Petardiera:** odrzucona, nowy budynek dla dwóch jednostek.
- **Saper i Petardier w Prochowni albo Warsztacie machin:** odrzucone, kopacze zostają w jednym miejscu z Górnikiem.

## Konsekwencje

- Gra, serwer, zapis zamku i Wiki działają jak dotąd, migracji nie ma. W kodzie zmieniają się tylko komentarze.
- #1261 i #1262 mają ustalony budynek szkolenia.
- Nagroda „Arsenał” w Darze władcy ([[ADR/0119-dar-wladcy-nagroda-za-logowanie|ADR 0119]]) to nazwa paczki towarów i zostaje.

## Dotknięte notatki

- [[Budynki/Załoga i administracja|Załoga i administracja]]: bez wiersza Arsenału.
- [[Drzewko technologiczne]]: budynek badań Ataku.
- [[Jednostki]], [[Klasy jednostek i produkcja]]: budynki szkolenia.
- [[Otwarte pytania]]: wpis w „Ustalone”.
