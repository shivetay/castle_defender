# ADR 0186: Zasięg zwiadu rośnie z poziomem, a budynki zwiadu stoją po jednym na zamek

- **Status:** przyjęty
- **Data:** 2026-12-18
- **Issue:** #392

## Kontekst

Dom zwiadowców miał dawać „większy zasięg z poziomem” ([[Zwiad i kontrwywiad]]), a ustalenia z #102 mówiły o +5% na
poziom. Wtedy budynki epoki II kończyły się na poziomie 10. Dziś budynek rośnie do poziomu 25, a zwiad odsłania
najwyżej 80% zamku, więc przy +5% krótki zwiad z pełnym składem i S3 dochodziłby do limitu już na poziomie 7, a dalsze
ulepszenia i dłuższe misje nic by nie dawały. Budynków zwiadu można było też stawiać dowolnie wiele.

## Decyzja

- Każdy poziom Stanicy zwiadu (Domu zwiadowców) ponad pierwszy: **+1% zamku**. Limit 80% zostaje.
- Liczy się poziom z chwili wysłania zwiadu. Przy zwiadzie na gracza poziom czyta serwer z zapisu zamku.
- Stanica zwiadu (Dom zwiadowców) i Wieża ogniowa: **po jednej na zamek**, z placem budowy i ruiną, bez miejsc za złoto.
- Zamek, który ma ich więcej, traci nadmiarowe. Zostaje budynek o najwyższym poziomie, a pełny koszt pozostałych
  (wszystkie poziomy i zlecenia w toku) wraca listem w poczcie, ważnym rok. Szkolenie przechodzi do budynku, który zostaje.

## Rozważane opcje

- **+1% na poziom** (wybrana): premia działa przez wszystkie epoki, a długość misji dalej ma znaczenie.
- **+5% na poziom** (ustalenie z #102): odrzucona, bo limit 80% zjadał ją od poziomu 7.
- **Limit tylko na Stanicę zwiadu**: odrzucona przez właścicielkę; druga Wieża ogniowa i tak nie wzmacnia wykrywania.
- **Nadmiarowe budynki zostają, jak w ADR 0145 i 0150**: odrzucona przez właścicielkę; każdy zamek ma mieć po jednym.
- **Zwrot prosto do magazynu**: odrzucona, bo to, co się nie mieści, przepada. List czeka na wolne miejsce.

## Konsekwencje

- Najdłuższy zwiad z pięcioma zwiadowcami i S3 ma 80% już na poziomie 1, więc poziom budynku mu nie pomaga.
- Migracja zmienia zapisy zamków: podnosi rewizję, więc telefon pobiera zamek z serwera, a postęp niewysłany przed
  migracją przepada w tych zamkach. 18.12.2026 na produkcji był to jeden zamek (druga Wieża ogniowa, poziom 1).
- Starsza wersja gry nie zna limitu: zapis z drugim budynkiem wraca z `building_limit`, a telefon przywraca zamek.
- Bez nowych danych o graczu.

## Dotknięte notatki

- [[Zwiad i kontrwywiad]]: zasięg z poziomem i limit budynków.
