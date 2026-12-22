# ADR 0210: Droga kryta: strzelcy przed fosą

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #1257 (rodzic #112, technologia O16 z [[ADR/0207-rawelin-oslona-kurtyny|ADR 0207]])

## Kontekst

[[Budynki/Obrona]] opisywała w epoce V „przeciwskarpę i drogę krytą”: strzelców, którzy stoją przed fosą. Zasięg przed
murem dają już Rawelin i Fort zewnętrzny, a Stok (epoka VI, [[ADR/0180-obrona-epoki-vi-stok-kazamata-reduta-fort|ADR 0180]])
zmienia teren przed fosą. Strzelcy obrońcy mieli dotąd miejsca tylko na murze, baszcie, Pomoście, Kopcu i donżonie
([[ADR/0017-obrona-murow-strzelcy-i-piechota|ADR 0017]]), więc nikt nie bił wroga, zanim ten doszedł do fosy.

## Decyzja

Liczby są TYMCZASOWE.

1. **Jeden nowy budynek „Droga kryta”**, rodzaj 67 (`BuildingTypes.Kind.COVERED_WAY`), po O16 od poziomu 21 (V.1), bez nowej
   technologii. Przeciwskarpa to tylko ceglana krawędź rysunku od strony fosy.
2. **Kształt.** Kratki 1×1 w odcinkach 1–3 jak fosy. Odcinek musi dotykać bokiem Suchego rowu albo Fosy zalewowej.
   Jest przejściem dla obu stron i nie da się go zburzyć.
3. **Strzelcy.** Gracz wskazuje kratkę w planie obrony istniejącym zadaniem: Obrona odcinka, Obrona murów albo Odwrót do
   donżonu. Tylko klasa strzelców, dwóch na kratce, nadwyżka staje obok. Domyślne rozkazy się nie zmieniają.
4. **Osłona.** Strzały i kule ręczne zadają im 60% na V.1 i o 4 punkty mniej na poziom, 44% od V.5. O5 i O6 jej nie
   wzmacniają, zasięg się nie zmienia, a wręcz bije się ich normalnie. Atakujący na tej kratce nie ma osłony ani nie zwalnia.
5. **Do końca albo odwrót.** Strzelcy nie schodzą z Drogi krytej za wrogiem. Z Odwrotem do donżonu cały oddział wycofuje
   się, gdy wróg podejdzie na 2 kratki, a nie dopiero po wyłomie. Idzie przez własną bramę i po drodze nie walczy. Gdy
   nie ma którędy wrócić, zostaje i walczy.
6. **Limit w kratkach** z poziomu Dworu: 6, 8, 10, 12, 14 w epoce V i 14 w epoce VI. Koszt kratki Dr/Ka/Ży/Zł
   `[15, 20, 10, 0]`, czas 10 s na krzywej umocnień.
7. **Serwer** zna koszt i czas każdej kratki odcinka, O16, poziom od 21, kształt 1×1 i limit. Sąsiedztwa fosy nie sprawdza:
   gracz może później fosę rozebrać, a kratka bez fosy nie daje więcej niż przy fosie. Nowe reguły bitwy dostają nowy
   `sim_version`.
8. **Wygląd** z kodu, paleta AGE_V, 5 poziomów epoki V, bez stanów zniszczeń; w epoce VI rysunek V.5.

## Rozważane opcje

- **Budynek z istniejącymi zadaniami** (wybrana): gracz używa planu obrony, który zna.
- **Osobna Przeciwskarpa i Droga kryta**: odrzucona, dwa budynki na jedną rolę.
- **Nowe zadanie „Droga kryta”**: odrzucona, Obrona odcinka i Odwrót robią to samo.
- **Ulepszenie fosy**: odrzucona, zmieniłoby koszt i zapis fos stojących od epoki I.

## Konsekwencje

- Nowy rodzaj budynku w zapisie (indeks 67), na pasku budowy, w Wiki i w opisie panelu budowy.
- Droga kryta nie liczy się do siły obrony, jak fosy (`Strength.FORTS`, `defense_strength`).
- Zamki-boty z Drogą krytą: #1306, [[ADR/0211-boty-epoki-v-droga-kryta-i-rawelin|ADR 0211]].
- Migrację wgrywa CI po merge'u, przed wydaniem klienta; testy pgTAP pilnują kosztu, O16, poziomu, kształtu i limitu.

## Dotknięte notatki

- [[Budynki/Obrona]]: wiersz „Przeciwskarpa i droga kryta” z mechaniką.
- [[Drzewko technologiczne]]: O16 daje też Drogę krytą.
- [[Otwarte pytania]]: Droga kryta w „Ustalone”.
