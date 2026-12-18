# ADR 0179: Piechota epoki VI: Fizylier z bagnetem, Woltyżer w szyku rozproszonym i Grenadier z granatami

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** #1087

## Kontekst

[[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]] dał epoce VI trzy jednostki piechoty, a [[ADR/0182-epoka-vi-szkielet-cytadela-i-krzywa|ADR 0182]]
samą epokę bez jednostek. Notatka [[Jednostki]] ma ich statystyki, ale zostawia otwarte: budynki (Arsenału i Sztabu nie ma
w grze), koszt w towarach, działanie bagnetu, granatów i „+15 morale oddziałów szturmowych” oraz A17 Bagnet, której
w drzewku nie było, a wymagają jej A19 i A29. Epoka VI jest jeszcze zamknięta.

## Decyzja

Wszystkie liczby są TYMCZASOWE.

1. **Budynki klas.** Fizylier (strzelec) w Placu łuczniczym, Woltyżer (lekka) w Kwaterach, Grenadier (ciężka) w Dworze drużyny.
   Arsenał i Sztab z notatki nie powstają.
2. **Ewolucje:** Muszkieter → Fizylier, Hajduk → Woltyżer, Gwardzista → Grenadier. Starsze jednostki zostają do szkolenia
   ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]).
3. **A17 Bagnet** wchodzi w epoce V (po A15). Muszkieter i Fizylier biją wroga o 1 kratkę **+20%** i odnawiają cios jak wręcz,
   bez wolnego przeładowania. Nie działa ze stanowiska na murze ani w cel na stanowisku. Każda strona potrzebuje własnego A17.
4. **A29 Strzelcy lekcy** (epoka VI, po A17): Woltyżer w szyku rozproszonym dostaje **−30%** obrażeń od artylerii i dział
   w basztach. Od reszty tyle co każdy.
5. **A19 Kolumna szturmowa** (epoka VI, po A17): Grenadier oraz **+15 morale** na starcie dla oddziałów ataku złożonych
   tylko z lekkiej i ciężkiej piechoty. Obrona premii nie dostaje.
6. **Granat** trafia obszar 3×3: cel dostaje całe obrażenia, inni wrogowie połowę, a budynki całe. Nie podpala
   i nie bije drewna mocniej. Osłony murów, tarcz i Kota działają na niego jak na strzał. Grenadier w obronie nie bije
   własnych budynków (inaczej niż Ogniomistrz, który przez to nie broni, [[ADR/0077-prochownia-i-ogniomistrz|ADR 0077]]). Premia na Kazamaty i Reduty przyjdzie z #1085.
7. **Przeładowanie:** Fizylier i Woltyżer wolno jak Muszkieter. Salwa piechoty zostaje w #1001.
8. **Towary od poziomu 26, bez złota** ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]): karabin z Puszkarza (4 żelaza i drewno)
   i granat z Prochowni (żelazo i proch), po 23–27 na godzinę. Prochownia ma od VI.1 dwa przepisy, więc wchodzi do skupienia produkcji.
9. **Koszty:** Fizylier 24 żywności, karabin, 15 kul i 3 prochu; Woltyżer 19 żywności, karabin, 10 kul i 2 prochu; Grenadier
   20 żywności, miecz i 3 granaty. Wszyscy: utrzymanie 2 na godzinę, udźwig 5, szkolenie 100 s.
10. **Serwer:** migracja `20270501110000_age_six_infantry.sql` zna 47 jednostek, 46 towarów, 45 przepisów i trzy technologie. Zapis
    starszej gry z 42 albo 44 towarami dalej przechodzi. Boty i fale epoki VI zostają w #1092, a otwarcie epoki w #1093.

## Rozważane opcje

- **Arsenał i Sztab:** odrzucone, dwa budynki tylko dla trzech jednostek, a budynki klas już są.
- **A17 dopiero w epoce VI:** odrzucona. Notatka stawia ją w epoce V, a bagnet daje Muszkieterowi coś po badaniu.
- **Bagnet jako drugi profil broni (jak salwa Hajduka):** odrzucony. Hajduk po salwie walczy tylko wręcz, a Fizylier ma dalej strzelać.
- **Pełne obrażenia granatu w całym obszarze:** odrzucone, Grenadier czyściłby zbite oddziały jednym rzutem.
- **Premia morale dla każdego oddziału z piechotą:** odrzucona, łatwo ją obejść jednym piechurem w oddziale.

## Konsekwencje

- A17 działa też w epoce V, więc Muszkieter po badaniu jest mocniejszy z bliska. Balans sprawdzi testerka po otwarciu V.
- Walka z bliska zmienia przebieg bitew po A17, więc wydanie dostaje nowy `sim_version`.
- Migracja idzie po `*_age_six_balance.sql` i przed klientem z #1087, inaczej serwer odrzuci zapis z 46 towarami (`bad_goods`).
- Liczby pilnują `tests/test_age_six_infantry.gd` i `supabase/tests/database/age_six_infantry_test.sql`.
- Jeśli cofniemy: usuwamy wiersze jednostek, towarów i technologii z końca list, bo zapis indeksuje je pozycją.
