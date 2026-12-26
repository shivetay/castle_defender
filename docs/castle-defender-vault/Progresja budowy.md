# Progresja budowy

Nazwy budynków, jednostek i technologii według [[ADR/0117-staropolskie-nazwy-i-marka-dunholm|ADR 0117]] (#400).

Poziomy są narastające: epoka I to poziomy 1–5, II 6–10, III 11–15, IV 16–20, V 21–25, VI 26–30 (Dwór i budynki, [[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]], [[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]). Przejście do kolejnej epoki wymaga Dworu na ostatnim poziomie epoki (I → II: 5, II → III: 10, III → IV: 15, IV → V: 20, V → VI: 25) oraz konkretnych technologii (I → II: **trzy**, po jednej z Obrony, Gospodarki i Ataku; II → III: **G6**, [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]; III → IV: **A12**, [[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]; IV → V: **O14**, [[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]; V → VI: **O19** i **G15**, [[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]]). Ticket: #34, #38.

## Zasada projektowa
**Nie niszczymy postępu.** Gracz kontynuuje to, co już ma, i ulepsza, żeby być silniejszym. Przejście epoki nie kasuje zamku, budynków ani zebranych bonusów.

## Zasady
- Poziom zamku = poziom Dworu (siedziba władcy, administracja, garnizon). Dwór zmienia nazwę i wygląd z epoką: Dwór grodowy (I–II) → Dom kasztelana (III–IV) → Dom komendanta (V) → Cytadela (VI, [[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]]).
- Osobno stoi **donżon**, ostatnia linia obrony i cel każdego ataku: Donżon (I) → Wieża na kopcu (II) → Donżon (III–V); w VI dalej Donżon, na poziomie 26 ([[ADR/0182-epoka-vi-szkielet-cytadela-i-krzywa|ADR 0182]]). Jego upadek albo zdobycie kończy bitwę zwycięstwem atakującego. Donżonu się nie ulepsza: stoi na pierwszym poziomie epoki (1 / 6 / 11 / 16, na karcie „poziom 1 / 2 / 3 / 4”, [[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]) i rośnie sam, za darmo, gdy Dwór kończy przebudowę na nową epokę ([[ADR/0027-donzon-rosnie-z-epoka|ADR 0027]]).
- Każdy budynek ma poziomy narastające (w epoce III 11–15) i nie może mieć wyższego poziomu niż zamek. Wyjątek: budynek, który pojawia się dopiero w epoce II (pierwszy: Młyn), stawia się od razu na poziomie narastającym 6 i ulepsza do 10 ([[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]], #102).
- Każdy poziom zmienia wygląd budynku (wyższa wieża, więcej okien, lepszy materiał) i daje premię: wytrzymałość, zasięg, produkcja albo nowa jednostka.
- Koszt i czas to **jedna ciągła krzywa przez poziomy narastająco** (`BuildConfig`, [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]], #262): koszt 100 / 150 / 250 / 400 / 600% kosztu poziomu 1 w epoce I i dalej 850 / 1150 / 1500 / 1950 / 2500% w epoce II; czas ×1 / 3 / 10 / 30 / 90 i dalej ×130 / 180 / 240 / 320 / 420. Na przejściu epoki nic nie tanieje. Umocnienia (wał, palisada, fosa, brama) w epoce II biorą połowę przyrostu krzywej ponad poziom 5 (×110, 135, 165, 205, 255). Epoka III (poziomy 11–15, [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]): koszt 3200 / 4000 / 5000 / 6200 / 7600%, czas ×550 / 700 / 880 / 1100 / 1350. Epoka IV (poziomy 16–20, [[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]): koszt 9300 / 11300 / 13700 / 16500 / 19800%, czas ×1650 / 2000 / 2400 / 2900 / 3500. Liczby epok II–IV są tymczasowe; szczegóły: [[Balans]].
- Rozmiar mówi o roli budynku: Kwatery 3×3; Dwór drużyny, Plac łuczniczy, Masztalnia, Magazyn, Pole lnu, Pole i spichlerz i Kamieniołom 3×2; reszta 2×2, umocnienia i fosa 1×1, brama 3×1. Budynek postawiony wcześniej zostaje w starym rozmiarze ([[ADR/0005-rozmiary-budynkow|ADR 0005]], #340).
- Technologie są w 5 gałęziach drzewka. Przejście epoki opiera się na konkretnych techach kluczowych ★ (I → II: O1, G1, A7, a od #1036 także G30 dla zamku, który jeszcze nie przeszedł; II → III: G6, a od #1038 także G31 na tej samej zasadzie; III → IV: A12, a od #1039 także G32 na tej samej zasadzie; IV → V: O14, a od #1040 także G33 na tej samej zasadzie). Pełna lista: [[Drzewko technologiczne]].

## Budynki a epoka
- Budynek przechodzi do kolejnej epoki dopiero po osiągnięciu **max poziomu** (5) w bieżącej epoce.
- Po przejściu epoki progresja tego budynku idzie dalej narastająco (II.1 to poziom 6, III.1 to poziom 11) i nie zaczyna się od **poziomu 1**.
- Bonusy zdobyte w poprzedniej epoce **zostają** — nowa epoka dokłada kolejne ulepszenia, nie zeruje starych. Premie (produkcja, Magazyn, limit armii, wytrzymałość) liczą się z poziomu narastająco do 10 i rosną dalej w epoce II ([[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]).

## Skok epoki a budowa od zera (koszt)

Skok epoki budynku (I.5 → II.1, II.5 → III.1) to zwykły następny poziom na tej samej kratce, bez burzenia,
przestawiania i bez akcji „Przebuduj / Zastępuje” (#104). Budynki wcześniejszych epok można stawiać dalej
po awansie zamku. Porównanie kosztu z krzywej `BuildConfig` (w % kosztu i krotnościach czasu poziomu 1 tego
samego budynku; czas dla zwykłych budynków, umocnienia mają łagodniejszą krzywą czasu):

| Droga do poziomu | Skok z max poprzedniej epoki | Nowy budynek tego samego rodzaju od zera |
| --- | --- | --- |
| II.1 (poziom 6) | koszt 850%, czas ×130 | koszt 2350% (poziomy 1–6), czas ×264 |
| III.1 (poziom 11) | koszt 3200%, czas ×550 | koszt 12650% (poziomy 1–11), czas ×1974 |

- **Skok jest zawsze tańszy** niż dojście nowym budynkiem tego samego rodzaju od zera: koszt skoku to
  ok. 36% (II.1) i 25% (III.1) sumy. Krzywa jest ciągła ([[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]),
  więc na przejściu nic nie tanieje i nie ma „skoku w dół”, który kusiłby burzeniem.
- **Budowa od zera w nowej epoce** to postawienie rodzaju, który dopiero tam się pojawia: stawia się go od razu
  na pierwszym poziomie epoki (`BuildConfig.start_level`: 6 albo 11, [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]])
  i płaci tylko ten poziom, czyli ten sam procent krzywej co skok (850% albo 3200% kosztu poziomu 1 swojego
  rodzaju). Tu koszty upgrade i budowy od zera są zbliżone z założenia.
- Nowy budynek starszego rodzaju ma sens, gdy gracz chce **kolejną** sztukę (np. drugą wieżę), a nie zamiennik
  istniejącej: płaci wtedy całą drogę od poziomu 1 **naraz, jednym zleceniem**, i nie może przerosnąć Dworu
  ([[ADR/0064-nowy-budynek-od-wybranej-epoki-zamku|ADR 0064]], #664). Na karcie budowy i w trybie budowy wybiera
  epokę (od epoki rodzaju do epoki Dworu, domyślnie epoka zamku), a budynek staje od razu na jej pierwszym
  poziomie (1 / 6 / 11 / 16, np. Ostrokół jako Mur kurtynowy na 11 za 2530 Dr i 630 Ży, sumę poziomów 1–11).
  Wcześniejszej epoki nie blokujemy; epoka, której poziomy wymagają technologii (Kaplica: U3), pojawia się dopiero
  po jej zbadaniu. Rodzaj nowej epoki (Młyn, Mielerz) liczy sumę od swojego poziomu startowego.
- Liczby epok II i III są tymczasowe; zmiana krzywej zmienia tabelę, ale nie zasadę (skok ≤ suma od zera).

## Technologie a epoka
- Technologie następnej epoki są dostępne dopiero po odblokowaniu wcześniejszych technologii blokujących / wymaganych (prerequisites w kolumnie „Wymaga” oraz techy kluczowe przejścia).
- Nie da się badać techów z wyższej epoki przed spełnieniem warunków przejścia.

## Przykład: Ostrokół w epokach I i II (liczby z kodu)

Koszt poziomu 1: 20 Dr i 5 Ży, czas 10 s. W epoce II czas umocnień to połowa przyrostu krzywej ponad poziom 5.

| Poziom | Koszt (drewno) | Czas budowy | Wytrzymałość |
| --- | --- | --- | --- |
| 1 | 20 | 10 s | 100 |
| 2 | 30 | 30 s | 150 |
| 3 | 50 | 1 min 40 s | 220 |
| 4 | 80 | 5 min | 320 |
| 5 | 120 | 15 min | 450 |
| II.1 | 170 | 18 min 20 s | 560 |
| II.2 | 230 | 22 min 30 s | 680 |
| II.3 | 300 | 27 min 30 s | 810 |
| II.4 | 390 | 34 min 10 s | 950 |
| II.5 | 500 | 42 min 30 s | 1100 |

## Typowe czasy budowy (z kodu)

Czasy bez premii. Cechy rzemieślnicze (G9) skracają je o 10%, z Manufakturami (G14) o 13%, Organizacja pracy (G36, [[ADR/0244-technologie-z-poziomem-na-epoke|ADR 0244]]) dokłada 1% na poziom, a wynik mnoży się z perkiem
Budowniczy ([[ADR/0209-krotsza-budowa-z-technologii|ADR 0209]]). Technologia U6 Drugi plac budowy (epoka III) pozwala na dwie
budowy naraz, także z Dworem ([[ADR/0216-drugi-plac-budowy|ADR 0216]]).

Zwykłe budynki mają czas poziomu 1 od 30 s (Studnia, Pole lnu) do 90 s (Donżon); Wieża 60 s,
Chata rębacza 45 s. Dwór ma własną tabelę.

| Epoka | Poziom 1 | Poziom 5 | Przebudowa Dworu na tę epokę ([[ADR/0123-dwor-jeden-poziom-na-epoke|ADR 0123]], [[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]]) |
| --- | --- | --- | --- |
| I. Gród | 30 s – 1 min 30 s | 45 min – 2 h 15 min | — (Dwór startuje na poziomie 5) |
| II. Zamek drewniano-ziemny | 1 h 5 min – 3 h 15 min | 3 h 30 min – 10 h 30 min | 5 → 10: 10 h |
| III (poz. 11–15) | — | ×550 … ×1350 czasu poziomu 1 | 10 → 15: 26 h ([[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]) |
| IV (poz. 16–20) | — | ×1650 … ×3500 czasu poziomu 1 | 15 → 20: 50 h ([[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]) |
| V (poz. 21–25) | — | ×4200 … ×8700 czasu poziomu 1 | 20 → 25: 86 h ([[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]) |
| VI (poz. 26–30) | — | ×9000 … ×15000 czasu poziomu 1 (TYMCZASOWE) | 25 → 30: 140 h ([[ADR/0182-epoka-vi-szkielet-cytadela-i-krzywa\|ADR 0182]]) |

## Wymagania przejścia

Warunki wspólne dla każdego przejścia: **Dwór na ostatnim poziomie epoki** (I → II: 5; II → III: 10; III → IV: 15; IV → V: 20; V → VI: 25) + konkretne technologie kluczowe ★ (I → II: **trzy**, po jednej z Obrony, Gospodarki i Ataku). Dawne wymagania „rozbuduj wskazane budynki do X” nie obowiązują — budynki idą własną ścieżką max → lvl 1 w nowej epoce.

| Przejście | Dwór | Technologie | Uwagi |
| --- | --- | --- | --- |
| I → II | 5 | O1 ★ Sypanie kopców + G1 ★ Karczowanie lasu + A7 ★ Strzemię (Obrona, Gospodarka, Atak) | MVP / #34 |
| II → III | 10 (II.5) | G6 ★ Zaprawa wapienna (tylko ta) | [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]], #38 / #104 |
| III → IV | 15 (III.5) | A12 ★ Proch strzelniczy (tylko ta) | [[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]], #43 / #607 |
| IV → V | 20 (IV.5) | O14 ★ Szkoła włoska, od #1040 także G33 ★ Bankowość (tylko dla zamku jeszcze w epoce IV) | [[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]], #46 / #956 |
| V → VI | 25 (V.5) | O19 ★ System fortów zewnętrznych, G15 ★ Bank i weksle (tylko dla zamków jeszcze w epoce V) | [[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]], #51 |

Przejście to osobna budowa / przebudowa Dworu, zakończona animacją — bez kasowania osiągnięć. Po poziomie 5 epoki VI zostaje ranking PvP i kosmetyczne warianty zamku.

Powiązane: [[Epoki]], [[Obrona]], [[Model wydania]], [[Plan MVP]], [[Balans]]
