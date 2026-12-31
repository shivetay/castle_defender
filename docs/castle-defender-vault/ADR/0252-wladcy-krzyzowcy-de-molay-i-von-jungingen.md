# ADR 0252: Władcy krzyżowcy de Molay i von Jungingen: krzyże zakonów, pustynia, perki „Montgisard” i „Montfort”

- **Status:** przyjęty
- **Data:** 2026-12-30
- **Issue:** #270

## Kontekst

#270 chce frakcji: wiking, arabski, krzyżowcy, słowiański. Zostali krzyżowcy. Wcześniejsze pary to Jarl i Konung
([[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]]), Mieszko I i Jan III ([[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]])
oraz Saladyn i Al-Mansur ([[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur|ADR 0250]]).

Fakty z kodu i vaultu:

- ADR 0250 daje pustynię tylko Saladynowi i Al-Mansurowi i zakazuje im symboli religijnych.
- Teren pustyni zależy od `Rulers.is_desert`, zmienia tylko kolory i rośliny, a układ mapy i bitwa zostają.
- Zwykła Kapliczka i Kaplica mają już krzyż i cmentarzyk z krzyżami.
- Perki Saladyna i Al-Mansura są na `main` bez testów determinizmu i bez symulacji balansu (#1408).

## Decyzja

**1. Zakres.** Powstają dwaj władcy ze stylem: templariusz **de Molay** (atak konnicą) i Krzyżak **von Jungingen** (obrona
murów). Nazwy w grze są bez imion i takie same po polsku i angielsku. Chodzi o Jakuba de Molay, ostatniego wielkiego mistrza
templariuszy, i Ulricha von Jungingen, wielkiego mistrza Krzyżaków poległego pod Grunwaldem. Zasady z ADR 0192, 0238 i 0250
obowiązują, chyba że punkty niżej mówią inaczej.

**2. Pustynia.** Obaj mają ten sam pustynny teren co Saladyn i Al-Mansur: tylko wygląd, we wszystkich epokach, widoczny dla
rywala, zimą bez śniegu i lodu. Nowego wariantu terenu nie ma. To zmienia punkt 3 ADR 0250.

**3. Krzyże.** Są na tarczach, płaszczach i chorągwiach: czerwony rozszerzany krzyż na bieli u de Molaya, czarny na bieli
u von Jungingena. Czerwony krzyż o prostych ramionach na bieli to chroniony znak Czerwonego Krzyża, więc ramiona muszą się
wyraźnie rozszerzać. Gdzie w małej skali tego nie widać, zamiast krzyża jest czarno-biała chorągiew templariuszy. Saladyn
i Al-Mansur zostają bez symboli religijnych.

**4. Perki** (liczby TYMCZASOWE):

| Władca | Plus | Minus |
|---|---|---|
| de Molay, „Montgisard” | konnica w ataku +10% obrażeń | własna klasa strzelecka −10% obrażeń, w ataku i w obronie |
| von Jungingen, „Montfort” | własna linia murów i brama +10% wytrzymałości | własna lekka piechota −10% obrażeń, w ataku i w obronie |

Premia konnicy liczy się tylko w siodle: Dragon, który zsiadł, bije bez niej. Nazwy perków pochodzą od bitwy i zamku
zakonów, a nie z życia obu postaci.

**5. Balans.** Testy determinizmu i symulacje są w tym samym PR co perki. Próg jak dotąd: najwyżej 5 punktów procentowych
wygranych ponad najlepszego władcę sezonowego, osobno w ataku i w obronie. Osobno liczą się: de Molay z generałami, którzy
wzmacniają konnicę, oraz fale Oblężenia z von Jungingenem.

**Zmiana z 31.12.2026 (decyzja właścicielki):** perki (#1430) scalają się bez symulacji, na założeniu, że mieszczą się w progu.
Żadnego wyniku jeszcze nie ma. Testy determinizmu są w PR z perkami. Symulacje według zasad tego punktu są warunkiem
sprzedaży (#1433): bez wyników w progu nie ma oferty. Gdy próg padnie, poprawiamy liczby TYMCZASOWE. Do tego czasu
władców daje tylko admin.

**6. Jednostki.** Po cztery nazwy i ikony. Statystyki, koszty i wymagania się nie zmieniają. Każda nazwa potrzebuje źródła
przed kodem; bez źródła proponujemy inną.

| Władca | Jednostka | Nazwa | Epoka |
|---|---|---|---|
| de Molay | Topornik | Giermek (propozycja) | I |
| de Molay | Jeździec | Turkopol | I |
| de Molay | Drużynnik | Serwient | II |
| de Molay | Kopijnik | Brat rycerz | II |
| von Jungingen | Topornik | Knecht | I |
| von Jungingen | Drużynnik | Półbrat | II |
| von Jungingen | Rycerz | Rycerz zakonny | III |
| von Jungingen | Drab | Zaciężny (propozycja) | IV |

**7. Budynki.** Pustynne kolory we wszystkich epokach. Własne kształty ma de Molay w epokach I–III (jasny kamień, okrągły
donżon), a von Jungingen w IV–VI (ceglany zamek zakonny). Obrys w kratkach się nie zmienia. Dwór to u obu „Komandoria”
(EN „Commandery”). Kapliczka i Kaplica zachowują nazwę i krzyż. Ostrokół zostaje, z wyglądem pni palmowych.

**8. Portrety i dekoracje.** Po jednym portrecie, zestawie portretu i ozdobie na władcę. Dekoracje działają z każdym władcą.

**9. Sprzedaż** jak w ADR 0192: prawdziwe pieniądze, na stałe, raz na konto, osobno, wybór tylko przy nowym zamku. Są dwa
produkty. **Ceny są otwarte.** Do czasu ofert z panelu władcę daje tylko admin.

## Rozważane opcje

- **Tytuły „Templariusz” i „Krzyżak”**: odrzucone, właścicielka wybrała postacie historyczne.
- **Zakony bez krzyży, same barwy**: odrzucone, bez krzyża zakony są nieczytelne.
- **Osobny teren dla krzyżowców**: odrzucony, pustynia już jest.
- **Perki bez symulacji, jak w #1408**: odrzucone, płatny władca nie może wejść bez sprawdzonego balansu.
  Od 31.12.2026 dotyczy to sprzedaży, a nie scalenia perków (pkt 5).

## Konsekwencje

- Pustynny teren i styl arabski przestają iść w parze: kod musi rozdzielić „ma pustynię” od „ma Kasbę, Dom mądrości
  i płaskie dachy”.
- Perki zmieniają bitwę: nowa `sim_version` i pack weryfikacji. Jeśli nie zdążą przed Sezonem 1, czekają na start kolejnego
  sezonu ([[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]]).
- Serwer: dwaj nowi władcy i dekoracje w katalogu. Klient nie przyznaje władcy, a dane kasują się razem z kontem.
- Ryzyko „pay to win” jest takie jak u poprzednich par. Chronią minus perka i symulacje przed
  sprzedażą (pkt 5).
- Każda kolejna epoka i jednostka musi odpowiedzieć, jak wygląda u ośmiu władców ze stylem.
- Kolejność, każdy punkt w osobnym PR: makiety, serwer, portrety i dekoracje, teren, perki i symulacje, jednostki,
  budynki, sprzedaż ze zwrotami.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Krzyżowcy (plan)”.
- [[Widok zamku]]: pustynia także u krzyżowców.
- [[Roadmapa do 1.0]]: czwarta para władców ze stylem.
- [[Otwarte pytania]]: wpis w „Ustalone”; ceny otwarte.
- [[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur|ADR 0250]]: linia „Zmieniony przez”.
