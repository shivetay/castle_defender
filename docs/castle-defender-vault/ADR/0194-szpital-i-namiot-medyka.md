# ADR 0194: Szpital w epoce III i namiot medyka

- **Status:** przyjęty
- **Data:** 2026-12-19
- **Issue:** #642

## Kontekst

Plan miał Szpital (U7) dopiero w epoce IV, a po bitwie wraca dziś tylko 10% poległych z U2
([[ADR/0058-ranni-po-bitwie-zielarstwo|ADR 0058]]). Cyrulik i Zielarnia
([[ADR/0190-cyrulik-i-zielarnia-leczenie-w-bitwie|ADR 0190]]) leczą w samej bitwie i robią opatrunki oraz zioła.
Ustalenia z właścicielką: 19.12.2026 w
[#642](https://github.com/shivetay/castle_defender/issues/642#issuecomment-7875308827).

## Decyzja

1. **Szpital** to budynek 2×2 epoki III (od poziomu 11), jeden na zamek, po U7. Technologia U7 przechodzi z epoki IV
   do III i wymaga U2 i U13. Szpital szkoli namiot medyka; kolejne poziomy działają jak w innych budynkach szkolenia.
   Sam nie podnosi procentu rannych.
2. **Namiot medyka** to jednostka, która nie wchodzi do armii ataku ani do obrony. Koszt: 60 drewna, 25 złota,
   6 opatrunków i 4 zioła, szkolenie 10 minut. To pierwsza jednostka za złoto. Zamek ma najwyżej 3 namioty, razem
   z szkolonymi. Namiot zjada 2 żywności na godzinę, nie zajmuje miejsc w armii, a głód go nie zabiera.
3. **W ataku** gracz zaznacza w Składzie wyprawy, czy jedzie z nią jeden namiot. Symulacja bitwy go nie zna; ekran bitwy
   tylko go rysuje przy starcie atakującego. Działa w ataku na gracza i na zamek-bota. Nie działa w obronie, w falach
   PvE ani w zwiadzie.
4. **Leczenie:** wygrana z namiotem dodaje 15 punktów do procentu rannych z technologii (10% → 25%), w dół, osobno
   w każdym oddziale. Po wygranej namiot wraca.
5. **Przegrana**, także porzucona bitwa, niszczy namiot, a ranni wracają tylko z technologii. Atak porzucony na
   etapie planu, czyli przed startem bitwy, nie kosztuje nic, jak przy armii.
6. **Serwer rozstrzyga.** Telefon wysyła tylko tak albo nie. Serwer szuka wolnego namiotu w swojej kopii zamku, zapisuje
   go przy ataku i sam liczy rannych oraz stratę z wyniku, który przyjął. Namiot z ataku bez rozliczenia jest zajęty.
7. **30% rannych** da Szpital od poziomu 16 (epoka IV) w #617, a 50% zostaje przy U11 (#794).
8. Liczby są **tymczasowe** ([[Balans]]). Treść wchodzi bez flagi z panelu admina.

## Rozważane opcje

- **Jednostka poza armią i pole „z namiotem”** (wybrana): używa gotowego szkolenia, kosztów i rozliczenia poległych,
  a symulacja się nie zmienia.
- **Namiot jako jednostka na polu bitwy**: odrzucony, bo zajmowałby miejsce oddziału w fali i zmieniał symulację.
- **Namiot jako towar albo licznik**: odrzucony, bo wymagałby osobnej kolejki, kosztów i osobnego bilansu na serwerze.
- **30% rannych od samego Szpitala w epoce III**: odrzucone, bo odebrałoby sens namiotowi i zostawiło epokę IV bez nagrody.

## Konsekwencje

- **Gra:** opatrunki i zioła mają drugiego odbiorcę, a złoto nowy wydatek. Przegrany atak z namiotem kosztuje więcej.
- **Kod:** `Unit.MEDIC_TENT` (51), `Kind.HOSPITAL` (63), `UnitTypes.SUPPORT` (jednostki spoza armii), pole `tent`
  w `start_attack`.
- **Serwer:** migracja `*_medic_tent.sql` zna budynek, jednostkę, koszt w złocie i namiot w ataku. Musi wejść przed
  wydaniem gry, bo bez niej serwer odrzuca zapis z namiotem. Starszy klient nie wysyła pola i atakuje jak dotąd.
- **Bezpieczeństwo:** kolumny namiotu w `attacks` nie mają uprawnień dla klienta. Bez namiotu w kopii zamku start
  odpada z `tent_not_owned`.
- **Bitwa bez serwera** (z zamkiem-botem, bez sieci) liczy namiot na telefonie tą samą regułą, tak jak dziś straty.
- **Dane graczy:** przy ataku dochodzi informacja, czy jechał namiot i z którego oddziału; kasuje się z atakiem.

## Dotknięte notatki

- [[Jednostki]], [[Budynki/Załoga i administracja]], [[Drzewko technologiczne]]: namiot medyka, Szpital i U7 w epoce III.
- [[Balans]]: pierwsza jednostka za złoto.
- [[Otwarte pytania]]: wpis w „Ustalone”.
