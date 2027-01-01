# ADR 0253: Rozwiązywanie oddziałów

- **Status:** przyjęty
- **Data:** 2027-01-01
- **Issue:** brak (rozmowa z właścicielką 01.01.2027)

## Kontekst

Oddziały da się łączyć i dzielić, ale nie da się odesłać niepotrzebnych, więc zajmują limit armii i jedzą żywność. Serwer
liczy koszt, czas i towary szkolenia ze wzrostu armii między zapisami zamku. Gdyby gracz rozwiązał oddział i wyszkolił
takie same jednostki przed następnym zapisem, serwer zobaczyłby spadek surowców bez przyrostu armii i odrzucił zamek
(`economy_hidden`, jak L5 w `docs/LEKCJE.md`).

## Decyzja

1. **Bez zwrotu:** koszt szkolenia nie wraca.
2. **Cały oddział:** Rozwiąż na ekranie Wojsko odsyła wszystkie wyszkolone jednostki wybranego oddziału. Kto chce odesłać
   część, najpierw dzieli oddział. Jednostki w szkoleniu zostają w kolejce i trafiają do tego oddziału.
3. **Potwierdzenie:** osobny ekran mówi, kto odchodzi, bo cofnąć się tego nie da.
4. **Blokada:** póki serwer nie rozliczył strat ataku albo atak się zaczyna, nic się nie rozwiązuje, jak przy Połącz.
5. **Serwer:** zapis ma licznik `recruitment.disbanded` (rodzaj → liczba od początku zamku). Serwer dolicza go do armii
   w starym i nowym zapisie, gdy liczy szkolenie. Licznik nie maleje: mniejszy albo brakujący serwer zastępuje poprzednim.
   Do zużycia żywności liczą się tylko rozwiązani od poprzedniego zapisu, bo do tej chwili mogli jeść.

## Rozważane opcje

- **Zwrot części surowców:** odrzucony, bo wymaga limitów przeciw nadużyciom, a rozbiórka też nie zwraca szkolenia.
- **Blokada szkolenia do zapisu na serwerze:** odrzucona, bo bez sieci gracz nie mógłby szkolić.
- **Licznik w zapisie** (wybrana): działa też bez sieci i nie osłabia limitów.

## Konsekwencje

- Zawyżony licznik kosztuje oszusta tyle, co szkolenie tych jednostek; zaniżony nie przechodzi.
- Migracja `20270711100000_disband_squads.sql` musi być na serwerze przed wydaniem gry z tym przyciskiem.
- Licznik to liczby z gry, bez danych osobowych, i znika razem z zamkiem.
- Na ekranie Wojsko da się teraz wybrać też pełny oddział; Szkol jest wtedy przygaszony.

## Dotknięte notatki

- [[Serwer]]: licznik rozwiązanych jednostek.
- [[Otwarte pytania]]: ustalenie.
