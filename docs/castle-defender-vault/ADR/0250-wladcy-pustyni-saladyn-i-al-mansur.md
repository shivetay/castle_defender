# ADR 0250: Władcy pustyni Saladyn i Al-Mansur: pustynny teren, perki „Hattin” i „Tondibi”

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0252-wladcy-krzyzowcy-de-molay-i-von-jungingen|ADR 0252]] (pkt 3: pustynię mają też krzyżowcy)
- **Data:** 2026-12-29
- **Issue:** #270

## Kontekst

#270 chce frakcji: wiking, arabski, krzyżowcy, słowiański. Są już dwie pary władców ze stylem: Jarl i Konung
([[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]]) oraz Mieszko I i Jan III
([[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]]). Trzecia para ma styl arabski i potrzebuje pustyni zamiast trawy.

Fakty z kodu i vaultu:

- `TerrainRenderer` rysuje ten sam zielony teren każdemu. Od epoki zależą drogi i most, a zima podmienia kolory gotowego
  obrazu ([[ADR/0143-motywy-sezonowe-z-panelu-admina|ADR 0143]]). Władca nie ma wpływu na teren.
- Zieleń podłoża jest też w rysunkach budynków: wał, kopiec, pola, ogródki, darń wałów epok V–VI.
- Perki obrony biorą władcę z zamku, więc działają też w falach Oblężenia. Oddział ataku startuje z 70 morale i ucieka
  poniżej 30.
- Budynki w bitwie płoną i da się je zburzyć. Z budynków wiary płonie tylko drewniana Kapliczka epoki I; Kaplica od
  epoki II jest murowana i nie płonie, ale nadal da się ją zburzyć.

## Decyzja

**1. Zakres.** Powstają dwaj władcy ze stylem: **Saladyn** (obrońca) i **Ahmad al-Mansur**, w grze „Al-Mansur” (atak
strzelcami). Styl nazywa się „władcy pustyni”, bo Saladyn był Kurdem. Krzyżowcy zostają na później. Zasady z ADR 0192
i 0238 obowiązują, chyba że punkty niżej mówią inaczej.

**2. Pustynia to tylko wygląd.** Układ mapy z seeda, miejsca pod budowę, woda i przebieg bitwy się nie zmieniają. Zamiast
trawy jest piasek w 4 odcieniach wysokości, jak wydmy. Woda to oaza z zielonym brzegiem. Zamiast kwiatów i krzaków są
palmy, suche krzewy i kamienie. Drogi zależą od epoki jak dotąd, z piaskiem na brzegach.

**3. Kto ma pustynię.** Tylko zamek Saladyna albo Al-Mansura, we wszystkich epokach. Rywal widzi ją w zwiadzie, planie
ataku, bitwie i powtórce. Zamki-boty zostają zielone. Osobnej skórki pustyni dla innych władców nie ma.

**4. Zima.** Zamek na pustyni nie ma śniegu na ziemi i budynkach ani padającego śniegu. Reszta motywu zostaje:
ekran startowy, ikona, lampki i chłodniejszy odcień pory dnia. Oaza nie zamarza, inaczej niż woda w innych zamkach (ADR 0143).

**5. Perki** (liczby TYMCZASOWE):

| Władca | Plus | Minus |
|---|---|---|
| Saladyn, „Hattin” | oddziały atakujące jego zamek −10 morale na start, także w falach Oblężenia | własna ciężka piechota −10% obrażeń, w ataku i w obronie |
| Al-Mansur, „Tondibi” | klasa strzelecka w ataku +10% obrażeń | własna konnica −10% obrażeń, w ataku i w obronie |

Minus Al-Mansura liczy się tylko dla konnicy w siodle: Dragon, który zsiadł, bije bez niego, tak jak u Jana.

**6. Portrety**, po jednym na władcę. Saladyn: hełm owinięty turbanem, krótka ciemna broda, łuskowa zbroja, szafranowy
płaszcz. Al-Mansur: duży biały turban ze złotą zapinką, siwiejąca broda, biały burnus z zielono-złotym brzegiem.

**7. Dekoracje.** Saladyn: okrągła tarcza z gwiazdą geometryczną, łuk z kołczanem, szafran z czernią. Al-Mansur: ośmiokątna
tarcza, skrzyżowane długie muszkiety, zieleń ze złotem. Chorągwie mają ciemny obrys, żeby nie ginęły na piasku.
Dekoracje działają z każdym władcą, jak w ADR 0192.

**8. Jednostki.** Po cztery nazwy i ikony. Statystyki, koszty i wymagania się nie zmieniają.

| Władca | Jednostka | Nazwa | Epoka |
|---|---|---|---|
| Saladyn | Jeździec | Beduin | I |
| Saladyn | Drużynnik | Mameluk | II |
| Saladyn | Strzelec z łukiem refleksyjnym | Nabbal | II |
| Saladyn | Kopijnik | Faris | II |
| Al-Mansur | Hakownik | Andaluz | IV |
| Al-Mansur | Strzelec konny | Spahis | IV |
| Al-Mansur | Muszkieter | Arma | V |
| Al-Mansur | Gwardzista z partyzaną | Mechazni | V |

Źródła nazw (sprawdzone 2026-12-29, #1409): Spahis to 500 konnych arkebuzerów w wyprawie Judara obok arkebuzerów andaluzyjskich
([LesEco](https://leseco.ma/maroc/la-ruee-vers-l-or-la-conquete-saadienne-du-soudan.html)). Nabbal to pojedynczy żołnierz
`nabbala`, łuczników w armii Saladyna ([Alukah](https://www.alukah.net/culture/0/306/), tylko fragment z wyszukiwarki).
Mechazni to polski zapis `mkhzani`, szeregowego żołnierza makhzenu ([Guich](https://en.wikipedia.org/wiki/Guich)); źródło nie
mówi wprost o czasach Al-Mansura, a polska pisownia jest nasza. W grze po angielsku: Nabbal, Spahi, Mkhazni.

**9. Budynki.** We wszystkich epokach obaj mają pustynne kolory ścian, dachów i wałów: glina, piaskowiec, piasek zamiast
darni. Własne kształty (kopuły, łuki, płaskie dachy) ma Saladyn w epokach I–III, a Al-Mansur w IV–VI, z zieloną dachówką
i złotem. Obrys w kratkach się nie zmienia.

**10. Nazwy budynków** u obu, we wszystkich epokach: Dwór to „Kasba” (EN „Kasbah”), a Kapliczka i Kaplica to „Dom mądrości”
(EN „House of Wisdom”). Na karcie jest dopisek ze zwykłą nazwą: „(Dwór)”, a w epoce I
„(Kapliczka)”, później „(Kaplica)”. Działanie i warunki budowy się nie zmieniają.

**11. Bez symboli religijnych.** Na budynkach, portretach i dekoracjach nie ma półksiężyców, krzyży,
napisów ani meczetu. Dom mądrości nie ma krzyża na szczycie ani cmentarzyka z krzyżami w żadnej epoce, także tam, gdzie
poza kolorami wygląda jak zwykła Kaplica.

**12. Ostrokół zostaje**, z wyglądem pni palmowych.

**13. Sprzedaż** jak w ADR 0192: prawdziwe pieniądze, na stałe, raz na konto, osobno, wybór tylko przy nowym zamku. Są dwa
produkty, po jednym na władcę. **Ceny są otwarte.** Do czasu ofert z panelu admina gracz ich nie widzi.

**14. Balans.** Próg jak dotąd: najwyżej 5 punktów procentowych wygranych ponad najlepszego władcę sezonowego, osobno
w ataku i w obronie. Osobno liczą się: Al-Mansur z generałami, którzy wzmacniają strzelców (Mistrz kuszników
+15%, Mistrz łuku +15%, Hetman taboru +20% za Wozem, Pułkownik gwardii +10%), fale Oblężenia z Saladynem oraz Mieszko
atakujący Saladyna, bo minusy morale się sumują (start 55).

## Rozważane opcje

- **Pustynia jako sam wygląd** (wybrana): płatny władca nie zmienia terenem ekonomii ani PvP.
- **Pustynia z własnymi zasadami** (mniej wody, wolniejszy marsz): odrzucona z tego powodu.
- **Pustynia jako skórka dla każdego władcy**: odrzucona, teren należy do stylu władcy.
- **Poza epokami władcy tylko akcenty**, jak u Mieszka i Jana: odrzucone, strzechy, łupek i zielona darń nie pasują do piasku.
- **Meczet zamiast Kaplicy**: odrzucony, bo burzony w bitwie mógłby urazić graczy.
- **Dwa portrety na władcę**: odrzucone, jeden to mniej pracy i prostsze zwroty.
- **Bez ostrokołu jak u wikingów**: odrzucone, nie ma powodu w stylu ani w balansie.

## Konsekwencje

- Teren dostaje motyw zależny od władcy właściciela zamku: własny zamek, plan ataku, bitwa, powtórka i scena w ofercie.
  Cache tekstur budynków musi znać pustynię obok zimy.
- Nowe rampy piasku, gliny i dachówki w palecie. Czytelność jasnych budynków, siatki budowy i odznak jednostek na piasku
  sprawdzają makiety przed kodem.
- Perki zmieniają bitwę: nowa `sim_version` i pack weryfikacji. Jeśli nie zdążą przed Sezonem 1, czekają na start kolejnego
  sezonu ([[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]]).
- Ryzyko „pay to win” jest takie samo jak u poprzednich par. Chronią minus perka, symulacje i udział wyborów w panelu admina.
- Serwer: dwaj nowi władcy i dekoracje w katalogu, wybór przy nowym zamku, perk w ataku. Klient nie przyznaje władcy. Nowe
  dane gracza (posiadany i wybrany władca) kasują się razem z kontem.
- Każda kolejna epoka i jednostka musi odpowiedzieć, jak wygląda u sześciu władców ze stylem i na pustyni.
- Kolejność, każdy punkt w osobnym PR: makiety, serwer, portrety i dekoracje, teren, perki i symulacje, jednostki,
  budynki, sprzedaż ze zwrotami. Panel admina to osobna zmiana w jego repo.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Władcy pustyni (plan)”.
- [[Widok zamku]]: pustynny teren w warstwie terenu.
- [[Roadmapa do 1.0]]: trzecia para władców ze stylem.
- [[Otwarte pytania]]: wpis w „Ustalone”; ceny otwarte.
- [[ADR/0143-motywy-sezonowe-z-panelu-admina|ADR 0143]] i [[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]]: linia „Zmieniony przez”.
