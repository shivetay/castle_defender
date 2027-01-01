# ADR 0254: Władcy Japonii Nobunaga i Ieyasu: wiśnie, perki „Nagashino” i „Sekigahara”

- **Status:** przyjęty
- **Data:** 2027-01-01
- **Issue:** #270

## Kontekst

Cztery frakcje z #270 mają już swoje pary: Jarl i Konung ([[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]]), Mieszko I
i Jan III ([[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]]), Saladyn i Al-Mansur
([[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur|ADR 0250]]) oraz de Molay i von Jungingen
([[ADR/0252-wladcy-krzyzowcy-de-molay-i-von-jungingen|ADR 0252]]). Piąta para to nowy pomysł spoza tej listy.

Fakty z kodu i ticketów:

- Żaden władca nie wzmacnia dziś strzelców w obronie ani nie obniża morale załogi atakowanego zamku. Załoga Starosty ma
  już −10 morale na start (`Rulers.defense_morale`).
- Perki Mieszka I i Jana III (#1353), władców pustyni (#1408) i krzyżowców (#1430) nie mają wyników symulacji balansu.
- Pustynia pokazała, że teren może zmieniać tylko wygląd, bez zmiany układu mapy i bitwy.

## Decyzja

**1. Zakres.** Powstają dwaj władcy ze stylem: **Nobunaga** (Oda Nobunaga, obrona strzelcami) i **Ieyasu** (Tokugawa Ieyasu,
atak). Nazwy są takie same po polsku i angielsku. Zasady z ADR 0192, 0238, 0250 i 0252 obowiązują, chyba że punkty niżej
mówią inaczej.

**2. Perki** (liczby TYMCZASOWE):

| Władca | Plus | Minus |
|---|---|---|
| Nobunaga, „Nagashino” | własna klasa strzelecka w obronie +10% obrażeń | własna konnica −10% obrażeń |
| Ieyasu, „Sekigahara” | załoga atakowanego zamku −10 morale na start | własna lekka piechota −10% obrażeń |

Minusy działają w ataku i w obronie. Pod Nagashino (1575) strzelcy Nobunagi stali za palisadą; salwy w trzech szeregach
są sporne, więc opis perka o nich nie mówi. „Sekigahara” (1600) nawiązuje do przejścia Kobayakawy na stronę Ieyasu.

**3. Kolejność i balans.** ADR i tickety powstają od razu, a kod tej pary dopiero po symulacjach sześciu zaległych władców
(#1353, #1408, #1430). Testy determinizmu i symulacje Nobunagi i Ieyasu są w tym samym PR co ich perki. Próg jak dotąd:
najwyżej 5 punktów procentowych wygranych ponad najlepszego władcę sezonowego, osobno w ataku i w obronie. Osobno liczy się
Ieyasu atakujący Starostę, bo ujemne morale załogi się sumuje.

**Zmiana z 01.01.2027 (decyzja właścicielki):** kod powstaje od razu, bez symulacji zaległych i własnych. Żadnego wyniku
jeszcze nie ma. Testy determinizmu są w PR z perkami. Symulacje według zasad tego punktu są warunkiem sprzedaży (#1457), jak
u krzyżowców ([[ADR/0252-wladcy-krzyzowcy-de-molay-i-von-jungingen|ADR 0252]]): bez wyników w progu nie ma oferty. Do tego
czasu władców daje tylko admin. Całość bez sprzedaży wchodzi jednym PR-em, a makiety zastępują zrzuty z gry w tym PR.
Minus konnicy Nobunagi liczy się tylko w siodle, jak u Al-Mansura: Dragon, który zsiadł, bije bez niego.

**4. Jednostki.** Po cztery nazwy i ikony. Statystyki, koszty i wymagania się nie zmieniają. Późna konnica i działa
zostają europejskie. Każda nazwa potrzebuje źródła przed kodem; bez źródła proponujemy inną.

| Władca | Jednostka | Nazwa | Epoka | Źródło |
|---|---|---|---|---|
| Nobunaga | Włócznik | Ashigaru | II | jest |
| Nobunaga | Drużynnik | Samuraj | II | jest |
| Nobunaga | Kopijnik | Konny samuraj | II | jest |
| Nobunaga | Hakownik | Teppo | IV | jest |
| Ieyasu | Drab | Ashigaru | IV | jest |
| Ieyasu | Pikinier | Nagae-yari | IV | jest |
| Ieyasu | Gwardzista z partyzaną | Hatamoto | V | jest |
| Ieyasu | Muszkieter | Teppo | V | jest |

Linki do źródeł są w #1455. Ashigaru i Teppo są u obu władców.

**5. Budynki.** Własne kształty ma Nobunaga w epokach I–III (drewniany zamek górski ze strzechą), a Ieyasu w IV–VI (biały
donżon z piętrowymi dachami na kamiennej podstawie). Obrys w kratkach się nie zmienia. Dwór to u obu „Goten” (pałac).
Kaplica zachowuje nazwę i nie dostaje bramy torii. Ostrokół zostaje. Źródła wyglądu sprawdzamy przed makietami.

**6. Teren.** Zielony, a część drzew to kwitnące wiśnie. To tylko wygląd: układ mapy i przebieg bitwy się nie zmieniają,
rywal to widzi, a zimą jest zwykły śnieg.

**7. Symbole.** Własne znaki zamiast herbów rodów Oda i Tokugawa: wachlarz u Nobunagi, hełm z rogami u Ieyasu.

**8. Portrety i sprzedaż.** Po jednym portrecie, zestawie portretu i ozdobie na władcę; dekoracje działają z każdym władcą.
Dwa osobne produkty za prawdziwe pieniądze, na stałe, wybór tylko przy nowym zamku. **Ceny są otwarte.** Do czasu ofert
z panelu władcę daje tylko admin.

## Rozważane opcje

- **Mehmed II i Konstantyn XI, Edward I i Robert Bruce, Żiżka i Czyngis-chan**: odłożone do #1447, razem z parą chińską
  (Yongle i Qi Jiguang).
- **Nobunaga w ataku, Ieyasu w obronie**: odrzucone. Al-Mansur wzmacnia już strzelców w ataku, a nazwy bitew pasują do
  odwrotnych ról.
- **Japońskie nazwy dla większej liczby jednostek**: odrzucone, każdy władca poza wikingami ma po cztery.
- **Ronin jako nazwa Draba u Ieyasu**: odrzucony. Pod Osaką (1614–1615) ronini walczyli po stronie Toyotomich, przeciw
  Ieyasu, a do jego wojsk wielu trafiło dopiero po wygranej.
- **Herby rodów**: odrzucone. Herb Tokugawów może być chroniony; tego nie sprawdzono.
- **Kod przed zaległymi symulacjami**: najpierw odrzucony, bo byłoby ośmiu płatnych władców bez sprawdzonego balansu;
  przyjęty zmianą z 01.01.2027 (punkt 3), bo do sprzedaży władców daje tylko admin.

## Konsekwencje

- Perki zmieniają bitwę: nowa `sim_version` i pack weryfikacji. Po starcie Sezonu 1 wchodzą tylko na start sezonu
  ([[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]]).
- Serwer: dwaj nowi władcy i dekoracje w katalogu. Klient nie przyznaje władcy, a dane kasują się razem z kontem.
- Ryzyko „pay to win” jest takie jak u poprzednich par. Chronią minus perka i symulacje.
- Każda kolejna epoka i jednostka musi odpowiedzieć, jak wygląda u dziesięciu władców ze stylem.
- Kolejność (po zmianie z 01.01.2027): jeden PR z serwerem, portretami i dekoracjami, terenem, perkami, jednostkami
  i budynkami, potem symulacje (#1454), a na końcu osobny PR ze sprzedażą i zwrotami (#1457).

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Władcy Japonii”.
- [[Widok zamku]]: wiśnie na zielonym terenie.
- [[Roadmapa do 1.0]]: piąta para władców ze stylem.
- [[Otwarte pytania]]: wpis w „Ustalone”; ceny otwarte.
