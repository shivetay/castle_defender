# ADR 0076: Prochownia robi proch i wybucha, Ogniomistrz rzuca garnki tylko w ataku

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #616, #625

## Kontekst

Epoka IV ma już broń palną (Rusznikarnia, hakownice, kule) bez prochu. Notatka [[Klasy jednostek i produkcja]]
zapowiadała Prochownię z węgla drzewnego i złota, a drzewko miało A54 Ogniomistrzostwo „(efekt wkrótce)”. Złoto
nie idzie na towary ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]), a Węglarz robi węgiel drzewny od epoki III. Podpalacz
z epoki III podpala budynki pochodnią, a machiny (Perriera, Mangonela) biją obszar 3×3.

## Decyzja

Wszystkie liczby są TYMCZASOWE.

- **G10 Saletra:** nowa technologia Gospodarki epoki IV, wymaga A12 Proch strzelniczy. Odblokowuje Prochownię.
- **Prochownia** (rodzaj 44): wytwórca 2×2 z kamienia, od poziomu IV.1 (narastająco 16), koszt bazowy
  120 Dr / 80 Ka / 30 Że, czas bazowy 65 s, na pasku budowy i w Wytwórcach za Rusznikarnią. Własny rysunek na każdym
  poziomie IV.1–IV.5.
- **Proch** (towar 35): przepis `2 węgla drzewnego + 1 kamień → 1 proch`, 1 cykl na poziom jak Rusznikarnia
  (13–17 na godzinę na IV.1–IV.5). Leży w zbrojowni.
- **Hakownik** zużywa dodatkowo 2 prochu (hakownica, 10 kul i 2 prochu), na kliencie i na serwerze.
- **Wybuch Prochowni:** zburzona w bitwie Prochownia wybucha raz. Każdy inny żywy budynek, który zachodzi na jej
  prostokąt powiększony o 1 kratkę, i każda żywa jednostka obu stron na nim (poza jadącymi w Wieży oblężniczej) dostaje
  60 obrażeń bez rozrzutu (`BattleConfig.POWDER_BLAST_DAMAGE`). Kolejność jest stała (budynki, potem jednostki).
  Sąsiednia Prochownia, która padnie od wybuchu, wybucha od razu, ale każda tylko raz, więc łańcuch się kończy.
- **Ogniomistrz** (jednostka 32): klasa specjalna, epoka IV, A54, szkoli się w Prochowni. HP 50, atak 20, zasięg 4,
  szybkość 3. Koszt 15 żywności + 2 prochu + 2 smoły, utrzymanie 1 Ży/h, udźwig 5, szkolenie 60 s.
- **Garnek z prochem i smołą:** obszar 3×3 jak machiny (`AREA_UNITS`, jednostki dostają połowę), ×2 przeciw drewnu
  (`FIRE_POT_VS_WOOD_PERCENT`) i podpala żywe drewniane budynki w obszarze, które jeszcze nie płoną. Kamienia nie
  podpala.
- **Tylko do ataku:** Ogniomistrz jest na liście `UnitTypes.NOT_IN_DEFENSE`, jak Podpalacz.
- **Serwer:** migracje `20261204190000_powder_house.sql` (budynek, towar, przepis, G10, proch Hakownika) i
  `20261204200000_fire_master.sql` (tabele jednostek z Ogniomistrzem). Wybuch i garnek liczy ten sam kod GDScript,
  więc wydanie dostaje nowy `sim_version`.

## Rozważane opcje

- **Wybuch dopiero po zburzeniu** (wybrana): nagradza zniszczenie budynku i jest przewidywalny dla obrońcy.
- **Wybuch przy pierwszym trafieniu:** odrzucona. Jedna strzała wysadzałaby budynek, a obrońca nie miałby powodu
  go chronić.
- **Proch 2:1, 1 węgiel i 1 kamień → 2 prochu:** odrzucona. Proch byłby za tani wobec hakownic i kul, a węgiel
  drzewny przestałby ograniczać broń palną.
- **Proch z węgla drzewnego i złota** (dawna notatka): odrzucona. Towary nie biorą złota ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]).
- **Ogniomistrz także w obronie:** odrzucona. Garnki ze smołą na własnych murach podpalałyby drewniany zamek
  obrońcy, a rolą jednostki jest szturm, jak u Podpalacza.

## Konsekwencje

- Serwer potrzebuje obu migracji przed klientem z #616 i #625. Po wgraniu starszy klient, który zrekrutuje nowego
  Hakownika bez prochu, dostaje odmowę `unit_no_goods`; jego zapisy z 35 towarami dalej przechodzą.
- Obrońca, który stawia Prochownię przy murach, ryzykuje szkody we własnym zamku. To świadomy koszt budynku.
- Atakujący też traci jednostki przy wybuchu, więc szturm na Prochownię wymaga dystansu.

## Dotknięte notatki

- [[Budynki/Gospodarka]]: wiersz Prochowni.
- [[Klasy jednostek i produkcja]]: przepis prochu, Ogniomistrz, proch w koszcie Hakownika.
- [[Drzewko technologiczne]]: G10 Saletra, A54 odblokowuje Ogniomistrza.
- [[Jednostki]]: Ogniomistrz.
- [[Otwarte pytania]]: ustalenie z #616 i #625 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0076.
