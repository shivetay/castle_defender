# ADR 0165: Limit pułapek rośnie z poziomem Warsztatu oblężniczego

- **Status:** przyjęty
- **Data:** 2026-12-15
- **Issue:** #1120

## Kontekst

Limit pułapek to 2 na poziom Dworu, a Dwór rośnie raz na epokę ([[ADR/0123-dwor-jeden-poziom-na-epoke|ADR 0123]]).
W obrębie epoki gracz nie miał jak go podnieść. Serwer odrzuca zapis zamku z układem ponad limit (`bad_defense`).

## Decyzja

1. Gotowy Warsztat oblężniczy dokłada 1 pułapkę za poziom, najwyżej 5. Limit z Warsztatem: 15 / 25 / 35 / 45
   w epokach I–IV. Liczby są tymczasowe.
2. Liczy się poziom narastająco, więc premia nie spada po przebudowie Dworu. Poziomy ponad 5 nie dają kolejnych pułapek.
   Plac budowy nie daje premii.
3. Po rozbiórce Warsztatu ostatnio postawione pułapki ponad limit znikają z układu bez zwrotu kosztu, jak przy ręcznym usunięciu.
4. Ten sam limit liczy serwer (`private.trap_limit`). Nowe rodzaje pułapek z Warsztatu zostają w #779.

## Rozważane opcje

- **Warsztat oblężniczy, najwyżej +5** (wybrana): jeden na zamek, od epoki I, łączy machiny z pułapkami.
- **Chata łowczego**: odrzucona przez właścicielkę, Warsztat pasuje bardziej.
- **+1 za każdy poziom bez górnej granicy**: odrzucona, w epoce IV dałaby 60 pułapek, które odnawiają się za darmo.

## Konsekwencje

- Migracja musi być na produkcji przed wydaniem gry: bez niej serwer odrzuci zapis z pułapkami ponad limit Dworu.
- Wynik bitwy zależy od limitu, więc atak weryfikuje pack z tej samej wersji gry, jak dotąd.

## Dotknięte notatki

- [[Budynki/Obrona|Obrona]], [[Budynki/Załoga i administracja|Załoga i administracja]], [[Balans]].
