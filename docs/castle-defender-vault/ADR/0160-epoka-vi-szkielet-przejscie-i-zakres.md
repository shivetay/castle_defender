# ADR 0160: Epoka VI: szkielet, przejście V → VI i zakres #51

- **Status:** przyjęty (punkt 1 i złoto G15 z punktu 4 zmienia [[ADR/0178-epoka-vi-szkielet-cytadela-i-krzywa|ADR 0178]])
- **Data:** 2026-12-14
- **Issue:** #51 (epoka VI, zadanie zbiorcze), powiązane #115, #96, #116, #117, #46, #956

## Kontekst

Na `main` działają epoki I–IV ([[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]), a epoka V jest w szkielecie
([[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]): `Ages.COUNT` = 5, ale `OPEN_COUNT` = 4, więc epoka V jest
jeszcze zamknięta dla graczy. W kodzie nie ma niczego z epoki VI. Paleta `AGE_V` ma już cegłę (`BRICK_RED`) i piaskowiec
(`SANDSTONE`), które VI dziedziczy.

Zakres #51 był niejasny, bo w vaulcie stały dwie liczby technologii: 101 w [[Roadmapa do 1.0|Roadmapie]] i 131 w
[[Drzewko technologiczne|Drzewku]]. Zapis „63 jednostki w 5 klasach na epokę” nie miał listy, która by go potwierdzała.
W [[Progresja budowy|Progresji budowy]] wiersz V → VI podawał Dwór na poziomie 5 zamiast 25 i „druga tech (do dopięcia)”.
Zadania #52 i #55 są zamknięte. #53 (Kronika) i #54 (pogoda, animacja przebudowy) przechodzą do #137 (zadania 1.0).

## Decyzja

1. **Kolejność.** Teraz powstają tylko specyfikacja, ten ADR i tickety. Kod epoki VI zaczyna się dopiero po otwarciu
   epoki V (`OPEN_COUNT` = 5), żeby dwie epoki naraz nie zmieniały `sim_version`, balansu i botów.
2. **Zakres #51** to tylko treść epoki VI: budynki, jednostki, technologie, paleta, krzywa, przejście, boty i fale.
   #52 i #55 są zamknięte. #53 (Kronika) i #54 (pogoda, animacja przebudowy) idą do #137.
3. **Liczby.** Źródłem prawdy jest [[Drzewko technologiczne]]: **131 technologii**. Zamiast „63 jednostek” obowiązuje
   kryterium: każda z 6 epok ma jednostkę w każdej z 5 klas, plus lista jednostek epoki VI w [[Jednostki]].
4. **Przejście V → VI:** Dwór na poziomie **25** (V.5) oraz dwie technologie ★: **O19** System fortów zewnętrznych
   (gałąź Obrona) i **G15** Bank i weksle (gałąź Gospodarka, epoka V). G15 dostaje gwiazdkę. Jak G30–G33 z
   [[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek|ADR 0148]] sprawdza się tylko dla zamku, który
   jeszcze jest w epoce V. Dopłata za G15 zostaje 400 zł. Warunki przejścia są zawsze z epoki, z której się wychodzi.
   **G17** Intendentura zostaje zwykłą technologią VI.
5. **Krzywa.** Dwór 25 → 30, przejście ok. **140 h** (×1,63 względem 86 h przy V). Mnożniki poziomów VI
   **×9000 … ×15000** czasu poziomu 1. Wszystko **TYMCZASOWE**, do strojenia z danymi progresji (#812).
   Najwyższy poziom gry (`MAX_TOTAL_LEVEL`) = 30.
6. **Paleta VI** dziedziczy cegłę i piaskowiec z V. Dokłada zieleń darni (glacis), jasny ciosowy wapień (kazamaty,
   cytadela), ciemny łupek (dachy), akcent flagi granat i biel. Konkretne kolory powstają na makiecie w tickecie
   szkieletu (skill `pixel-ui-design`), nie w tym ADR.
7. **Cytadela** to nazwa **Dworu** w epoce VI. Nie ma osobnego budynku obrony o tej nazwie. Obrona VI: Stok (glacis),
   Kazamata, Fort zewnętrzny (lunet), Reduta. Dowodzenie i gospodarka: Sztab, Magazyn kazamatowy. Zwiad: Kontrwywiad sztabu.
8. **Nazwy botów.** Nazwy botów epoki V w `bot_roster.gd` zostają. Boty VI dostają nowe nazwy w swoim tickecie.
9. **Generałowie VI** (#117) są ostatni w #51. Generałowie IV i V idą w swoich epokach. Otwarcie epoki VI nie czeka na #117.
10. **Symulacja i PvP.** Rozrzut Rakiet idzie wyłącznie z seeda bitwy. Każda nowa jednostka i manewr ma test
    determinizmu oraz test w packu weryfikatora. Artyleria VI wchodzi od razu z minimalnym zasięgiem
    ([[ADR/0088-minimalny-zasieg-artylerii|ADR 0088]]). Epoka VI wchodzi z nowym `sim_version`
    ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).
11. **Wydanie.** Cel to przerwa przed Sezonem 2, czyli premiera 1.0. Jeśli epoka nie zdąży, wychodzi jako wersja 1.x
    na start kolejnego sezonu ([[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]]). Bez flagi.
12. **Rozbicie na tickety** (wzorzec #956), w tej kolejności. Artylerię i inżynierię rozdzielono przy rozbiciu, więc
    ticketów jest 10:
    1. #1084 szkielet VI: `Ages.COUNT` = 6, paleta, Cytadela (Dwór), krzywa, przejście z O19 i G15;
    2. #1085 budynki obrony: Stok, Kazamata, Fort zewnętrzny, Reduta;
    3. #1086 Sztab, Magazyn kazamatowy, Kontrwywiad sztabu, S12 i S13;
    4. #1087 piechota: Fizylier, Woltyżer, Grenadier;
    5. #1088 jazda: Ułan, Kirasjer;
    6. #1089 artyleria i manewr Bombardowanie;
    7. #1090 inżynieria: Minier, Pontonier;
    8. #1091 Dobosz i towar bęben (Rymarz);
    9. #1092 boty i fale PvE epoki VI, jak [[ADR/0141-boty-epoki-v-z-bastionami-i-fale-z-prochem|ADR 0141]];
    10. #1093 otwarcie epoki VI: migracja `v_ages`, progi wersji.
    Szkielet czeka na otwarcie epoki V (#1082) i Rawelin O16 (#112). Kontrwywiad czeka na S10 Szyfr (#1083).
    U12 Ordre de bataille dołącza do #794 (U11, U12 i G17).
    Wiki w Ustawieniach (`scripts/ui/wiki_text.gd`) aktualizuje każdy ticket razem z treścią.

## Rozważane opcje

- **Kod VI od razu, równolegle z V** (wybór: po otwarciu V): odrzucone. Dwie epoki naraz zmieniałyby `sim_version`,
  balans i boty.
- **Osobny budynek obrony „Cytadela” obok Dworu**: odrzucony. W VI Dwór nosi tę nazwę.
- **Liczba „63 jednostki”**: odrzucona, bo nie ma listy, która by ją potwierdzała. Zamiast niej kryterium klas i epok.
- **Kronika i pogoda w zadaniach 0.5**: odrzucone. Przechodzą do #137 (zadania 1.0).
- **Flaga epoki VI**: odrzucona, jak przy III–V i w [[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]].
- **Generałowie VI przed otwarciem epoki**: odrzucone. #117 jest ostatni w #51 i nie blokuje otwarcia.

## Konsekwencje

- **Gra i balans:** do otwarcia epoki V nic się w grze nie zmienia. Po otwarciu VI to krzywa 26–30 (TYMCZASOWA,
  ok. 140 h przejścia) i przejście przez O19 i G15.
- **Kod:** ten ADR nic w kodzie nie zmienia. Zmiany idą dopiero w ticketach 1–10.
- **Serwer i dane:** epoka VI wchodzi z nowym `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]])
  i migracją z testami pgTAP, jak w [[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]. Decyzja nie dodaje pól o graczu.
- **Do ustalenia w tickecie szkieletu:** nazwa donżonu w VI (notatki piszą „donżon VI” do czasu decyzji), lata epoki VI
  na pasku (jak 1580 w V) oraz kolory palety na makiecie.
- **Co dalej:** tickety 1–10 jak w punkcie 12. Zbiorcze #51 zostaje do ich zamknięcia.

## Dotknięte notatki

- [[Progresja budowy]]: wiersz VI w tabeli krzywej (25 → 30, ok. 140 h, ×9000 … ×15000, TYMCZASOWE), przejście V → VI
  (Dwór 25, O19 ★ i G15 ★), Dwór VI jako Cytadela, donżon VI bez nazwy.
- [[Drzewko technologiczne]]: G15 ★ z warunkiem V → VI, zdanie wprowadzające o przejściach.
- [[Roadmapa do 1.0]]: 131 technologii, kryterium jednostek zamiast „63 jednostek”, Kronika i pogoda poza zadaniami 0.5.
- [[Jednostki]]: kryterium jednostek zamiast liczby 63.
- [[Epoki]]: Dwór VI na poziomie 30 i przejście V → VI.
- [[Obrona]]: Cytadela to nazwa Dworu w VI, nie osobny budynek obrony.
- [[Koncept gry]] i [[Model wydania]]: donżon w VI bez nazwy Cytadela.
- [[Otwarte pytania]]: wpis w „Ustalone”.
