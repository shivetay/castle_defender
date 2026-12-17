# ADR 0184: Artyleria epoki VI: rozstawianie dział, kartacze, Bombardowanie i rozrzut Rakiet

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** #1089

## Kontekst

[[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]] dał epoce VI cztery jednostki artylerii i manewr Bombardowanie. Notatka [[Jednostki]]
ma ich statystyki, ale zostawia otwarte: budynek (Odlewnia dział nie szkoli, Sztabu nie ma), koszty, kartacze,
„rozstawianie o 50% szybciej” z A20 (rozstawiania w grze nie było), rozrzut Rakiet i to, czy Haubica może zburzyć donżon
zza murów. A18 wymaga A16 z #113, którego jeszcze nie ma. Epoka VI jest zamknięta.

## Decyzja

Wszystkie liczby są TYMCZASOWE.

1. **A16 Szkoła saperów** wchodzi do drzewka w epoce V (po A14) z opisem „efekt wkrótce”, jak O16. Saper i szybszy Podkop zostają w #113.
2. **Prochownia** szkoli wszystkie cztery, jak działa epoki IV ([[ADR/0078-dziala-epoki-iv|ADR 0078]]). Starsze działa zostają do szkolenia.
3. **Technologie:** Działo 12-funtowe A14 i epoka VI, Haubica A18 (po A16), Artyleria konna A20 (po A18), Rakiety A37 (po A18).
4. **Rozstawianie:** działo epoki VI stoi 4 s przed pierwszym strzałem, a z A20 2 s. Każdy ruch liczy to od nowa. Starsze działa
   strzelają od razu jak dotąd.
5. **Działo 12-funtowe** (2–14, co 6 s): wroga najdalej o 5 kratek bije kartaczami (obszar 3×3, cel całe obrażenia, sąsiedzi
   połowa, budynki nic). Dalej strzela kulą jak Kolubryna. Robi też Wybicie wyłomu.
6. **Artyleria konna** (3–12, co 4 s) strzela jak Taraśnica i jedzie z szybkością 4.
7. **Haubica** (4–13, co 6 s, 3×3) bije budynki za murami jak Mangonela. Granat to ogień stromy: Stok go nie osłabia, Kazamata dostaje 40%,
   a tabela kul i A14 go nie dotyczą.
8. **Bombardowanie** (manewr 13, A18, tylko Haubica): pełny zasięg od wskazanego budynku za murami, ostrzał aż padnie, potem
   najbliższy następny. Cel jest obowiązkowy.
9. **Donżon jest wyjęty:** Haubica i Rakiety nigdy w niego nie celują, także gdy stoi im na drodze, a Bombardowanie na donżonie
   działa jak Szturm frontalny. Odłamek obszaru może go zahaczyć.
10. **Rakiety** (5–15, co 6 s, 3×3) celują jak Haubica. Każda spada do 2 kratek od celu w każdej osi, z RNG bitwy. Podpala drewno
    jak garnek Ogniomistrza, ale nie bije go mocniej. To nie kula ani ogień stromy.
11. **Koszty** (szkolenie 120 s, udźwig 0):

    | Jednostka | Drewno | Żelazo | Proch | Inne | Żywność/h | Złoto/dobę |
    |---|---|---|---|---|---|---|
    | Działo 12-funtowe | 120 | 40 | 5 | – | 8 | 3 |
    | Haubica | 120 | 35 | 6 | – | 8 | 3 |
    | Artyleria konna | 100 | 25 | 4 | koń, uprząż | 6 | 3 |
    | Rakiety | 60 | 10 | 8 | – | 4 | 1 |

12. **Reszta jak artyleria:** w obronie nie walczą (siła 0), konnica na nie poluje, Woltyżer dostaje od nich −30%.
13. **Wnętrze murów liczy się na starcie bitwy**, gdy w armii (także w rezerwie) jest machina bijąca budynki za murami. Przedtem Mangonela,
    która weszła z rezerwy po wyłomie, nie widziała już żadnego „wnętrza”.
14. **Serwer:** migracja `20270501140000_age_six_artillery.sql` zna 50 jednostek, cztery technologie, manewr 13 (przy znanej armii tylko
    dla Haubicy) i utrzymanie nowych machin w złocie.

## Rozważane opcje

- **Czekanie na #113:** odrzucone, jedna technologia bez efektu odblokowuje całą artylerię epoki VI.
- **Rozstawianie wszystkich dział:** odrzucone, zmieniłoby bitwy epok I–V.
- **Premia do szybkości zamiast rozstawiania w A20:** odrzucona, notatka mówi o rozstawianiu.
- **Haubica bijąca donżon:** odrzucona, atak kończyłby się bez wyłomu i bez walki.
- **Rozrzut Rakiet z osobnego seeda:** odrzucony, RNG bitwy już jest wspólny dla telefonu i weryfikatora.

## Konsekwencje

- Wydanie dostaje nowy `sim_version`. Pack weryfikatora z CI liczy nowe jednostki tym samym kodem.
- Migracja idzie przed klientem z #1089, inaczej serwer odrzuci zapis z jednostkami 46–49 i plan z manewrem 13.
- Armia z samych Haubic i Rakiet nie zdobędzie donżonu: bitwa skończy się limitem czasu.
- Boty i fale epoki VI zostają w #1092, otwarcie epoki w #1093.
- Liczby pilnują `tests/test_age_six_artillery.gd` i `supabase/tests/database/age_six_artillery_test.sql`.
- Jeśli cofniemy: usuwamy wiersze jednostek i manewru z końca list, bo zapis indeksuje je pozycją.
