# Balans

Stan liczb z kodu na `main` (HEAD `77484bd`, 27.11.2026, wersja **0.6.0**). **Wszystkie wartości poniżej są tymczasowe.** Model balansu epok: #262 / #384 / [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]] — ciągła krzywa kosztu i czasu przez 10 poziomów i premie 6–10 (§ 1.7). Młyn: #388 / #396 / [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]] (§ 1.8). Opcje A/B/C z § 3 to zapis rozważań sprzed decyzji.

Źródła kodu: `scripts/world/unit_types.gd`, `recruitment_config.gd`, `build_config.gd`, `economy_config.gd`, `goods_config.gd`, `research_config.gd`, `generals.gd`, `ages.gd`. Issue: #214 (utrzymanie Ży — zamknięte przez #247), #262 (balans epoki II — **zamknięte** przez #384), #273 (generałowie), #388 (Młyn).

Powiązane: [[Jednostki]], [[Klasy jednostek i produkcja]], [[Progresja budowy]], [[Władca i generałowie]], [[Epoki]], [[Otwarte pytania]], [[Stan prac]], [[Serwer]]

---

## 1. Tabele aktualnego stanu

### 1.1 Jednostki — rekrutacja i utrzymanie

Skala armii (#862, [[ADR/0121-skala-armii-ludzie-na-miejsce|ADR 0121]]): jedno miejsce w oddziale to kilku ludzi (strzelcy 20, lekka 15, ciężka 10, szybka 5, specjalni i inżynierowie 2, machiny 1 sztuka), tylko w UI; z tej skali koszty strzelców ×1,5 i lekkiej piechoty ×1,25 (żywność, towary, utrzymanie). Koszt rekrutacji = surowce + towary ze zbrojowni. **Nie ma osobnego złota za żołnierza** (złoto idzie na generałów); wyjątek to namiot medyka, 25 złota, który nie jest żołnierzem (#642, [[ADR/0194-szpital-i-namiot-medyka|ADR 0194]]). Utrzymanie (#214 / #247): Ży/h na jednostkę; suma ≤ produkcja żywności zamku. Limit miejsc (Dwór + budynki klas, [[ADR/0168-limit-armii-z-budynkow-klas|ADR 0168]]) działa osobno.

**Atak a obrona (#691, [[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]]):** limit oddziałów epoki (wtedy 3–6, od [[ADR/0168-limit-armii-z-budynkow-klas|ADR 0168]] 5–8) dawał atakowi ok. 36% liczebności obrońcy od epoki II. Atak może wysłać do 4 fal po limit epoki (najpierw 2, od [[ADR/0172-cztery-fale-ataku|ADR 0172]] 4), razem w limicie miejsc i żywności (rezerwa wchodzi na miejsce rozbitego lub wycofanego oddziału), więc liczebnością dochodzi do obrońcy; przewaga obrony zostaje w umocnieniach. Cel: pełna armia z dobrym planem wygrywa ~40–50% (TYMCZASOWE, do pomiaru). Rozkazy rezerw ([[ADR/0176-rozkazy-kazdej-fali|ADR 0176]]): zmierzone 17.12.2026 na mocnych botach (19. zamek epok I–III, 17. epoki III; 3 fale, bez badań i generała, armia na granicy wygranej). Epoki I–II: bez wyraźnej różnicy. Epoka III, zamek 19: strzelcy dalszych fal ze startem 10 s po wejściu podnoszą wygrane z 2/10 do 9/10 (oddziały po 11), a przy oddziałach po 10 z 0/4 do 4/4; bez rozkazów rezerw pewna wygrana wymagała oddziałów po 12. Zamek 17 epoki III: 0 wygranych z rozkazami i bez (oddziały po 10–12). Decyzja właścicielki (17.12.2026): balans bez zmian, bo przewagę daje dobry plan.

| Jednostka | Epoka | Surowce | Towary | Utrzym. Ży/h (×2 od [[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki\|ADR 0145]]) | Czas szkol. poz.1 | Vault vs kod |
| --- | --- | --- | --- | --- | --- | --- |
| Chłop | I* | 6 Ży ([[ADR/0121-skala-armii-ludzie-na-miejsce\|ADR 0121]]) | — | 2 | 10 s | tylko w kodzie (epoka I only); vault bez osobnej tabeli kosztów |
| Wojownik z toporem | I | 13 Ży ([[ADR/0121-skala-armii-ludzie-na-miejsce\|ADR 0121]]) | 1 topór kamienny | 2 | 20 s | zgodne z [[Klasy jednostek i produkcja]] (towary); ilości Ży tymczasowe w kodzie |
| Oszczepnik | I | 13 Ży | 2 oszczepy | 2 | 20 s | j.w. |
| Łucznik | I | 15 Ży | 1 łuk + 30 strzał | 2 | 25 s | skala armii [[ADR/0121-skala-armii-ludzie-na-miejsce\|ADR 0121]] (było 10 Ży + 20 strzał) |
| Tarczownik | I | 10 Ży | 1 tarcza + 1 zbroja skórzana | 2 | 40 s | zgodne (A21) |
| Podpalacz | I | 10 Ży | 2 smoła | 2 | 30 s | zgodne |
| Tropiciel | I | 15 Ży | 2 surowe skóry | 2 | 30 s | zgodne (S1, Chata tropicieli) |
| Jeździec | I | 15 Ży | 1 koń + 1 siodło | 4 | 45 s | zgodne |
| Kopacz | I | 10 Ży | — | 2 | 15 s | zgodne |
| Wóz | I | 40 Dr | 1 koń + 1 uprząż | 4 | 45 s | vault [[Jednostki]] ma carry/utrzymanie — **zgodne**; na wyprawę 5 (I) do 10 (VI), po przegranej przepadają wszystkie (#1377, tymczasowe) |
| Włócznik | II | 13 Ży | 1 włócznia | 2 | 25 s | zgodne |
| Drużynnik w przeszywanicy | II | 15 Ży | przeszywanica + zbroja sk. + tarcza | 2 | 50 s | zgodne |
| Strzelec z łukiem refleksyjnym | II | 15 Ży | łuk refl. + 30 strzał | 2 | 35 s | zgodne |
| Kopijnik | II | 20 Ży | koń + siodło + kopia | 4 | 60 s | zgodne |
| Taran | II | 60 Dr | 2 mokre skóry + 1 lina ([[ADR/0101-powroznik-i-lina\|ADR 0101]]) | 10 | 90 s | obsługa machiny 5 Ży ([[ADR/0046-inzynieria-i-artyleria-epok-i-iii\|ADR 0046]]), ×2 |
| Zwiadowca | II | 15 Ży | koń + siodło | 4 | 40 s | zgodne (S3) |

\*Chłop: tylko epoka I (`ERA_I_ONLY`). Carry łupu: piechota 5, konnica/zwiadowca 10, taran 0, wóz 50.

**Limity armii (kod):** `ARMY_PER_MANOR_LEVEL = 10`, `ARMY_PER_LEVEL`: Kwatery 4, Dwór drużyny, Plac łuczniczy i Masztalnia po 2 za poziom każdego budynku ([[ADR/0168-limit-armii-z-budynkow-klas|ADR 0168]], TYMCZASOWE; premie od `Ages.bonus_level`); od #262 Dwór w epoce II +8 za poziom (do 90) ([[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]). Głód: 1 jednostka / `DESERT_MS` = 1 h na zerze Ży. Oddział max 10.

### 1.2 Budynki — budowa poziomu 1 (epoka I)

Kolejność surowców: Dr / Ka / Ży / Zł. Poziomy 2–5: mnożniki kosztu **100 / 150 / 250 / 400 / 600%**, czasu **1 / 3 / 10 / 30 / 90**. Epoka II (#262, [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]): krzywa ciągnie się dalej, koszt **850 / 1150 / 1500 / 1950 / 2500%**, czas **130 / 180 / 240 / 320 / 420** (umocnienia: połowa przyrostu ponad poziom 5, ×110 … ×255); mnożnik epoki ×2 usunięty.

| Budynek | Koszt L1 (Dr/Ka/Ży/Zł) | Czas L1 | Tech | Vault |
| --- | --- | --- | --- | --- |
| Wał | 10 / 0 / 10 / 0 | 5 s | — | [[Progresja budowy]] zgodna z kodem |
| Palisada | 20 / 0 / 5 / 0 | 10 s | — | przykład L1–II.5 w [[Progresja budowy]] |
| Brama | 60 / 20 / 20 / 0 | 30 s | — | — |
| Wieża | 120 / 40 / 40 / 0 | 60 s | — | — |
| Fosa sucha | 5 / 0 / 15 / 0 | 5 s | — | #35 |
| Kopiec | 60 / 40 / 40 / 0 | 60 s | O1 | #35 |
| Chata drwala | 80 / 0 / 30 / 0 | 45 s | — | skala bazowa |
| Pole i spichlerz | 60 / 0 / 20 / 0 | 40 s | — | produkcja Ży § 1.4 / 1.7 |
| Studnia | 40 / 30 / 10 / 0 | 30 s | — | #35 |
| Kamieniołom | 100 / 0 / 30 / 0 | 50 s | G4 | #35; epoka I od #315 |
| Magazyn | 100 / 40 / 0 / 0 | 45 s | — | pojemność +500…+6000 (L1–10) |
| Koszary | 100 / 20 / 40 / 0 | 60 s | — | — |
| Karczma | 80 / 20 / 40 / 0 | 45 s | — | #525, [[ADR/0242-karczma-odwaga-zalogi\|ADR 0242]] |
| Dom drużyny | 140 / 30 / 40 / 0 | 75 s | A45 | — |
| Strzelnica | 120 / 10 / 40 / 0 | 70 s | A44 | — |
| Stajnia | 100 / 20 / 40 / 0 | 60 s | — | — |
| Chata tropicieli | 120 / 20 / 40 / 10 | 70 s | S1 | — |
| Dom umocnień | 100 / 40 / 30 / 0 | 60 s | O2 | — |
| Wieża sygnałowa | 100 / 20 / 30 / 0 | 50 s | S2 | #35 |
| Wieża grodowa | 150 / 60 / 40 / 0 | 90 s | — | donżon |
| Młyn | 120 / 60 / 20 / 0 | 50 s | G5 | epoka II, start od poz. 6 (§ 1.8) |
| Wytwórcy (myśliwy…smolarnia, len, rybak) | 60–100 Dr (+ Ka/Ży wg `BASE_COST`) | 30–60 s | G18–G24 / A38–A43 | koszty tylko w kodzie |

Pełna lista w `BuildConfig.BASE_COST`.

### 1.3 Dwór — ulepszenia i przebudowa (restrukturyzacja epoki)

| Poziom (narastająco) | Znaczenie | Koszt Dr/Ka/Ży | Czas |
| --- | --- | --- | --- |
| 1 | start | 0 | 0 |
| 2 | I.2 | 300 / 200 / 200 | 10 min |
| 3 | I.3 | 500 / 350 / 350 | 1 h |
| 4 | I.4 | 750 / 550 / 550 | 4 h |
| 5 | I.5 | 1000 / 800 / 800 | 12 h |
| **6** | **przebudowa → epoka II** | **1000 / 1000 / 1000** | **14 h** |
| 7 | II.2 | 1300 / 1100 / 1100 | 18 h |
| 8 | II.3 | 1700 / 1400 / 1400 | 24 h |
| 9 | II.4 | 2200 / 1800 / 1800 | 30 h |
| 10 | II.5 | 2800 / 2300 / 2300 | 40 h |

Przebudowa L6 wymaga techów **O1 + G1 + A7** (`Ages.TRANSITION_TECHS`). Mieści się w magazynie grodu (1000) bez Magazynu. Poziomy 7–10 wymagają Magazynu. Poziomy 6–10 z ustaleń #262 ([[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]); premie poziomów epoki II rosną dalej (§ 1.7).

### 1.4 Produkcja surowców i badania

| Źródło | Stawka / h (poz. 1→5) | Epoka II (poz. 6→10) |
| --- | --- | --- |
| Baza grodu | +20 Dr, +20 Ka, +20 Ży | bez zmian |
| Chata drwala | 60 / 90 / 120 / 160 / 200 Dr | 240 / 280 / 330 / 380 / 440 |
| Pole i spichlerz | 60 / 90 / 120 / 160 / 200 Ży | 240 / 280 / 330 / 380 / 440 |
| Rybak | 40 / 60 / 80 / 110 / 140 Ży | 170 / 200 / 230 / 270 / 310 |
| Kamieniołom | 40 / 60 / 80 / 110 / 140 Ka | 170 / 200 / 230 / 270 / 310 |
| Start zapasu | 500 Dr, 300 Ka, 300 Ży, 50 Zł | — |
| Pojemność grodu | 1000 / 1000 / 1000 / ∞ (złoto) | Magazyn +500…+6000 (sumuje się) |
| Młyn | — | +4 / 8 / 12 / 16 / 20% całej produkcji Ży (§ 1.8) |

Badania (`ResearchConfig`): baza epoki I **100/50/50/0**, 60 s; epoka II **400/300/200/0**, 30 min; koszt i czas z miejsca w drzewku i gałęzi od [[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]] (baza to technologia bez wymagań), bez złota poza technologiami przejścia epoki (10/20/30/40 zł w II/III/IV/V, [[ADR/0175-badania-bez-zlota-poza-przejsciem-epoki|ADR 0175]], [[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty|ADR 0255]]), a ×1,6 kosztu tylko dla doktryn (A1, A2, G1, G2: sama procentowa premia) za każdą wcześniejszą doktrynę epoki. Doktryny A1, A2, G1 i G2 mają poziomy (A1 115 → 120 → 125% obrażeń toporów w drewno, A2 120 → 125 → 130% zasięgu łuków, w całych kratkach w dół): +5 pkt proc. premii za poziom, najwyżej 3 w epoce I i 5 w epoce II, każdy poziom kosztuje jak kolejna doktryna epoki. G5 Młyn wodny: epoka II, wymaga G2.

Doktryny zamku S5 ([[ADR/0047-doktryny-zamku-s5|ADR 0047]], tymczasowe): Rycerska ×1,20 szybkości i obrażeń konnicy atakującego, Murów ×1,15 wytrzymałości murów i baszt, Kupiecka ×1,15 łupu z PvP i ×1,10 złota z botów i fal PvE; zmiana 100 zł, blokada 8 h.

Perki władcy epoki III ([[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]], tymczasowe): Oblegający machiny ataku ×1,15 HP, Gospodarz grodu III ×1,20 wytrzymałości budynków, Kupiec ×1,10 złota z botów i fal PvE (przed Kupiecką), Ukochany władca III +20 morale załogi; S14 Kancelaria władcy ×3 kosztu i czasu technologii epoki III (4800/3600/2400, 6 h); perki zamiany Wódz-uzdrowiciel (+10% obrażeń, 1% HP co 2 s) i Pan na zamku (×1,15 wytrzymałości, +15 morale); zamiana 500 zł. Perki władcy epoki IV ([[ADR/0203-perki-wladcy-epoki-iv-poziom-4-linii|ADR 0203]], tymczasowe): Pogromca murów ×1,15 obrażeń ataku w budynki, Niezłomny tarcza 12 h zamiast 8 h, Uczony ×0,85 czasu badań, Charyzma +10 morale oddziałów ataku.

Perki władcy epoki V ([[ADR/0224-perki-wladcy-epoki-v-poziom-5-linii|ADR 0224]], tymczasowe): Strateg ×1,10 obrażeń oddziałów z fal 2–4 (razem z Pogromcą murów), Mistrz fortyfikacji ×1,10 wytrzymałości linii muru, bram, baszt i dzieł przed murem po ×1,20 budynków, Szafarz ×1,20 pojemności Dworu i Magazynów, Żelazna dyscyplina próg wycofania 20 morale zamiast 30. Do sprawdzenia: perki zamiany nie rosną od epoki III, więc coraz bardziej odstają od linii.

### 1.5 Generałowie

| Akcja | Koszt | PD |
| --- | --- | --- |
| Rekrutacja | 50 Zł | — |
| Awans → 2 | 80 Zł | 100 |
| Awans → 3 | 150 Zł (z puli PvP) | 300 |
| PD za bitwę / wygraną | — | 20 / +20 |

PvE wystarcza najwyżej do poziomu 2 (`PVE_LEVEL`). Vault [[Władca i generałowie]] — **zgodny** z kodem po #273.

### 1.6 Rozjazdy vault ↔ kod (skrót)

| Temat | Vault | Kod | Status |
| --- | --- | --- | --- |
| Przykład palisady / typowe czasy | [[Progresja budowy]] = kod | 10 s L1; ciągła krzywa 1…420 | zgodne (#262 / #384) |
| Premie poziomów 6–10 | tablice w § 1.7 | `EconomyConfig` / `Ages.bonus_level` do 10 | zgodne |
| Młyn | [[Gospodarka]] + § 1.8 | `MILL_FOOD_PERCENT`, start 6 | zgodne (#396) |
| Koszty jednostek Ży | ta notatka § 1.1 | 5–20 Ży | zgodne |
| Generałowie | [[Władca i generałowie]] | #273 | zgodne |
| Utrzymanie Ży | § 1.1 | `UPKEEP` | zgodne |

### 1.7 Premie poziomów epoki II (#262 / #384)

Tymczasowe liczby z ustaleń 27.11.2026 ([[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]). Poziomy 1–5 bez zmian.

| Premia | II.1 | II.2 | II.3 | II.4 | II.5 |
| --- | --- | --- | --- | --- | --- |
| Chata drwala, Pole i spichlerz (na godzinę) | 240 | 280 | 330 | 380 | 440 |
| Rybak, Kamieniołom (na godzinę) | 170 | 200 | 230 | 270 | 310 |
| Wytwórcy, także żywność Chaty myśliwego (% tempa poz. 1) | 425 | 500 | 575 | 650 | 750 |
| Wytrzymałość w bitwie (% poz. 1) | 560 | 680 | 810 | 950 | 1100 |
| Magazyn (pojemność) | 2500 | 3000 | 3500 | 4500 | 6000 |
| Limit armii z Dworu | 58 | 66 | 74 | 82 | 90 |
| Garnizon Dworu | 24 | 28 | 32 | 36 | 40 |
| Limit pułapek z Dworu (Warsztat oblężniczy dokłada do 5, [[ADR/0165-limit-pulapek-z-warsztatu-oblezniczego\|ADR 0165]], a O33 po 4 na poziom, [[ADR/0244-technologie-z-poziomem-na-epoke\|ADR 0244]]) | 12 | 14 | 16 | 18 | 20 |
| Miejsca w kolejce szkolenia ([[ADR/0013-premie-szkolenia-fosy-i-kopca-w-epoce-ii\|ADR 0013]]) | 7 | 8 | 9 | 10 | 11 |
| Tempo szkolenia (% poz. 1, ADR 0013) | 230 | 260 | 300 | 340 | 400 |
| Kolce w Fosie suchej (HP/s, ADR 0013) | 7 | 8 | 9 | 10 | 11 |
| Zasięg z Kopca (kratki, ADR 0013) | +2 | +2 | +2 | +3 | +3 |

Kwatery dają 4 miejsca za każdy poziom, a Dwór drużyny, Plac łuczniczy i Masztalnia po 2 ([[ADR/0168-limit-armii-z-budynkow-klas|ADR 0168]]). Strefa obrony rośnie z Dworem i O25 ([[ADR/0007-strefa-obrony-z-dworu-i-technologii|ADR 0007]]); wzór bierze `bonus_level` do 10. Badania epoki II i rok na pasku bez zmian względem ADR 0009. Szkolenie, kolce w fosie i Kopiec rosną dalej od #387 ([[ADR/0013-premie-szkolenia-fosy-i-kopca-w-epoce-ii|ADR 0013]]).

### 1.8 Młyn (#388 / #396)

Budynek epoki II: technologia G5, 2×2 przy rzece, stawia się od poziomu narastającego **6**
([[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]]). Koszt L1 = 120/60/20/0, czas L1 = 50 s;
płaci się od razu krzywą od poziomu 6 (1020/510/170 przy ×130). Premia żywności z jednego
najwyższego Młyna: +4 / 8 / 12 / 16 / 20% (`EconomyConfig.MILL_FOOD_PERCENT`); w ruinie ×75%.
Serwer: migracja `*_mill.sql` — parity kosztów, `mill_food_percent`, odrzut poziomów 1–5.

Wyprawa / PvP (kontekst balansu): 20 botów na epokę (#385); dobór graczy tylko w tej samej epoce
([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]] / #395).

### 1.9 Epoka III (ADR 0022, tymczasowe)

Decyzja 28.11.2026 (#38, #104, [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]): poziomy 11–15 to III.1–III.5, krzywa ciągnie się bez spadku na przejściu. Na `main` tych liczb jeszcze nie ma; wejdą z szkieletem #104.

| Poziom | Ekran | Koszt (% kosztu poz. 1) | Czas (× czas poz. 1) | Dwór Dr/Ka/Ży i czas |
| --- | --- | --- | --- | --- |
| 11 | III.1 | 3200 | ×550 | 3500 / 2900 / 2900, 48 h |
| 12 | III.2 | 4000 | ×700 | 4300 / 3600 / 3600, 56 h |
| 13 | III.3 | 5000 | ×880 | 5300 / 4400 / 4400, 64 h |
| 14 | III.4 | 6200 | ×1100 | 6500 / 5400 / 5400, 72 h |
| 15 | III.5 | 7600 | ×1350 | 8000 / 6600 / 6600, 84 h (górna granica) |

Umocnienia: mnożnik z poziomu 10 (×255) plus połowa przyrostu krzywej ponad ten poziom. Przejście II → III: Dwór 10 i G6 ★ (tylko ta technologia). Premie poziomów 11–15 rosną w tempie 6–10; pełna tabela idzie w PR z kodem. Test pilnuje, że koszt każdego poziomu mieści się w Magazynie.

### 1.10 Epoka IV (ADR 0060, tymczasowe)

Decyzja 02.12.2026 (#43, #607, [[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]): poziomy 16–20 to IV.1–IV.5, krzywa ciągnie się bez spadku na przejściu.

| Poziom | Ekran | Koszt (% kosztu poz. 1) | Czas (× czas poz. 1) | Dwór Dr/Ka/Ży i czas |
| --- | --- | --- | --- | --- |
| 16 | IV.1 | 9300 | ×1650 | 9800 / 8100 / 8100, 84 h |
| 17 | IV.2 | 11300 | ×2000 | 12000 / 9900 / 9900, 84 h |
| 18 | IV.3 | 13700 | ×2400 | 14600 / 12000 / 12000, 84 h |
| 19 | IV.4 | 16500 | ×2900 | 17700 / 14600 / 14600, 84 h |
| 20 | IV.5 | 19800 | ×3500 | 21400 / 17600 / 17600, 84 h (górna granica) |

Umocnienia: mnożnik z poziomu 15 (×720) plus połowa przyrostu krzywej ponad ten poziom (×870 … ×1795). Przejście III → IV: Dwór 15 i A12 ★ (tylko ta technologia). Premie 16–20 rosną w tempie 11–15 (Magazyn 17500 … 29500, wytrzymałość 2210 … 3150%, tempo szkolenia 820 … 1200%). Limit armii: 5 miejsc za poziom Dworu IV (najwyżej 145). Badania epoki IV: 6400 / 4800 / 3200, 4 h. Doktryny do poziomu 5.

Obrażenia kul według materiału celu (#612, [[ADR/0076-tabela-obrazen-kul|ADR 0076]], tymczasowe): drewno 100%, ziemia 60%, kamień 100% (z A14 130%), mur obniżony z O13 60% (z A14 78%). Machin I–III tabela nie dotyczy.

Działa epoki IV (#626, [[ADR/0078-dziala-epoki-iv|ADR 0078]], tymczasowe): przeładowanie Taraśnica 3 s, Kolubryna 5 s, Bombarda 7 s; koszt 60/80/150 drewna, 15/25/40 żelaza i 2/3/5 prochu; utrzymanie 8/12/16 żywności na godzinę (4/6/8 przed [[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]]), szkolenie 120 s.

Minimalny zasięg artylerii (#751, [[ADR/0088-minimalny-zasieg-artylerii|ADR 0088]], tymczasowe), min–max w kratkach: Balista 2–8, Perriera 3–8, Mangonela 3–9, Trebusz 4–12, Taraśnica 2–9, Kolubryna 4–13, Bombarda 3–10, działo w baszcie 2–10.

Wóz bojowy (#627, [[ADR/0080-woz-bojowy|ADR 0080]], tymczasowe): osłania najwyżej 4 najbliższych strzelców o kratkę od siebie, osłonięty dostaje 50% obrażeń od strzał, kul i smoły; koszt 120 drewna, 20 żelaza, koń i uprząż; utrzymanie 8 żywności na godzinę (4 przed [[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]]), szkolenie 90 s.

Działo w Baszcie artyleryjskiej (#629, [[ADR/0081-dziala-obroncy-w-basztach|ADR 0081]], tymczasowe): z O11 i przy żywej Prochowni, obok strzał baszty; kula 40 obrażeń, zasięg 10 kratek, przeładowanie 5 s, inni atakujący w obszarze 3×3 dostają 50%; najpierw machiny. W zamku z Dworem epoki V kula zadaje 30, a z Dworem epoki VI 15 ([[ADR/0248-szturm-epok-v-i-vi|ADR 0248]]).

Szturm epok V i VI ([[ADR/0248-szturm-epok-v-i-vi|ADR 0248]], tymczasowe): jednostki epok V i VI biją budynki na poziomach 21–30 za 300%, artyleria tych epok za 500%. Petarda (600) i mina (2000) bez premii, epoki I–IV bez zmian.

### 1.11 Epoka V (ADR 0126, tymczasowe)

Decyzja z #46 i #956 ([[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]): poziomy 21–25 to V.1–V.5, krzywa ciągnie się bez spadku na przejściu, w tempie epoki IV (ok. +20% kosztu na poziom). Dwór ma jeden poziom na epokę ([[ADR/0123-dwor-jeden-poziom-na-epoke|ADR 0123]]): 21–24 za darmo, przebudowa na V to poziom 25.

| Poziom | Ekran | Koszt (% kosztu poz. 1) | Czas (× czas poz. 1) | Umocnienia (× czas poz. 1) |
| --- | --- | --- | --- | --- |
| 21 | V.1 | 23800 | ×4200 | ×2145 |
| 22 | V.2 | 28600 | ×5050 | ×2570 |
| 23 | V.3 | 34300 | ×6050 | ×3070 |
| 24 | V.4 | 41200 | ×7250 | ×3670 |
| 25 | V.5 | 49400 | ×8700 (Wieża 145 h) | ×4395 |

Przebudowa Dworu na V: 148000 / 122000 / 122000 (Dr/Ka/Ży), 80 zł (przejścia do II–VI: 20/40/60/80/100 zł, [[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty|ADR 0255]]) i 86 h (84 h przed [[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]]); tyle mieści gród z 5 Magazynami IV.5 (suma pięciu dalszych poziomów by się nie zmieściła). Przejście IV → V: Dwór 20 i O14 ★ Szkoła włoska (tylko ta technologia). Premie 21–25 rosną w tempie 16–20 (Magazyn 35000 … 74000, wytrzymałość 3410 … 4550%, tempo szkolenia 1310 … 1790%, Młyn +64 … +80%). Limit armii: 4 miejsca za poziom Dworu V (najwyżej 165). Baza badań epoki V: 25600 / 19200 / 12800 i 5 h (doktryny i technologie bez wymagań, reszta z miejsca w drzewku, ADR 0125). Doktryny do poziomu 5. Fale po samouczku: pułap wzrostu w epoce V, nagroda ×5, skład i towary jak w IV do czasu jednostek epoki V.

#### Epoka VI (ADR 0182, tymczasowe)

Decyzja z #1084 ([[ADR/0182-epoka-vi-szkielet-cytadela-i-krzywa|ADR 0182]]): poziomy 26–30 to VI.1–VI.5. Epoka jest jeszcze zamknięta.

| Poziom | Ekran | Koszt (% kosztu poz. 1) | Czas (× czas poz. 1) | Umocnienia (× czas poz. 1) |
| --- | --- | --- | --- | --- |
| 26 | VI.1 | 59300 | ×9000 | ×4545 |
| 27 | VI.2 | 71200 | ×10300 | ×5195 |
| 28 | VI.3 | 85400 | ×11700 | ×5895 |
| 29 | VI.4 | 102500 | ×13300 | ×6695 |
| 30 | VI.5 | 123000 | ×15000 (Wieża 250 h) | ×7545 |

Przebudowa Dworu na VI: 368000 / 303000 / 303000 (Dr/Ka/Ży), 100 zł i 140 h. Przejście V → VI: Dwór 25, O19 ★ i G15 ★, po 40 zł ([[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty|ADR 0255]]). Magazyn 88500 … 184500, wytrzymałość 4860 … 6200%, tempo szkolenia 1920 … 2500%, Młyn +84 … +100%. Limit armii: 3 miejsca za poziom Dworu VI (najwyżej 180). Baza badań epoki VI: 102400 / 76800 / 51200 i 6 h. Limity budynków: produkcja surowców 14, Magazyny 10. Budynki złota do poziomu 18.

Saletrzarnia (#643, [[ADR/0183-saletra-i-saletrzarnia-w-dwoch-krokach|ADR 0183]]): koszt bazowy 100/60/30 (IV.1: 9300/5580/2790), czas bazowy 45 s (IV.1: 20 h 37 min); 2 Ży + 1 Dr → 1 saletra, 27–35 na godzinę na IV.1–IV.5. Proch z 1 węgla drzewnego i 2 saletr, 13–17 na godzinę na IV.1–IV.5 (26–34 saletry).

Piechota epoki VI (#1087, [[ADR/0179-piechota-epoki-vi-bagnet-szyk-granaty|ADR 0179]]), wszyscy: utrzymanie 2 Ży/h, udźwig 5, szkolenie 100 s.

| Jednostka | Koszt | Siła obrony (w garnizonie) |
| --- | --- | --- |
| Fizylier | 24 Ży, karabin, 15 kul, 3 prochu | 22 (24) |
| Woltyżer | 19 Ży, karabin, 10 kul, 2 prochu | 18 (19) |
| Grenadier | 20 Ży, miecz, 3 granaty | 30 (32) |

Karabin (4 żelaza i drewno) i granat (żelazo i proch): po 23–27 na godzinę na VI.1–VI.5. Bagnet (A17) +20% obrażeń o 1 kratkę, Woltyżer −30% obrażeń od artylerii, granat 50% obrażeń sąsiadom celu, A19 +15 morale.

Artyleria epoki VI (#1089, [[ADR/0184-artyleria-epoki-vi-i-bombardowanie|ADR 0184]]), wszyscy: szkolenie 120 s, udźwig 0, siła obrony 0 (walczą tylko w ataku).

| Jednostka | Koszt | Utrzymanie | Ogień |
| --- | --- | --- | --- |
| Działo 12-funtowe | 120 Dr, 40 żelaza, 5 prochu | 8 Ży/h, 3 zł/dobę | co 6 s; kartacze do 5 kratek: cel 100%, sąsiedzi 50% |
| Haubica | 120 Dr, 35 żelaza, 6 prochu | 8 Ży/h, 3 zł/dobę | co 6 s, obszar 3×3, w Kazamatę 40% |
| Artyleria konna | 100 Dr, 25 żelaza, 4 prochu, koń, uprząż | 6 Ży/h, 3 zł/dobę | co 4 s |
| Rakiety | 60 Dr, 10 żelaza, 8 prochu | 4 Ży/h, 1 zł/dobę | co 6 s, obszar 3×3, rozrzut do 2 kratek |

Rozstawianie: 4 s po każdym ruchu, z A20 2 s.

Obrona epoki VI (#1085, [[ADR/0180-obrona-epoki-vi-stok-kazamata-reduta-fort|ADR 0180]]), koszt bazowy Dr/Ka/Ży/Zł i czas:

| Budynek | Koszt | Czas | Wytrzymałość | Ogień |
| --- | --- | --- | --- | --- |
| Stok | 10/20/5/0 | 10 s | nie do zburzenia | kule nad nim 75%, wróg na nim +15 … +35% |
| Kazamata | 150/150/100/12 | 70 s | ×400% | strzały i 3 działa |
| Reduta | 130/90/60/6 | 50 s | ×300% | 1 działo bez Prochowni |
| Fort zewnętrzny | 140/110/70/8 | 60 s | ×350% | strzały i 1 działo, zasięg 12 |

---

Artyleria epoki V (#1260, [[ADR/0212-mozdzierz-i-kartauna-artyleria-epoki-v|ADR 0212]], tymczasowe): szkolenie 120 s, udźwig 0, siła obrony 0 (walczy tylko w ataku), bez rozstawiania.

| Jednostka | Koszt | Utrzymanie | Ogień |
| --- | --- | --- | --- |
| Moździerz | 100 Dr, 30 żelaza, 5 prochu | 12 Ży/h, 3 zł/dobę | 4–11 kratek co 6 s, obszar 3×3, w Kazamatę 40% |
| Kartauna | 180 Dr, 50 żelaza, 7 prochu | 20 Ży/h, 3 zł/dobę | 4–11 kratek co 8 s; Kurtyna ziemna 63, Bastion 140 (z A14 182), przed premią ×5 z ADR 0248 |

Saper (#1261, [[ADR/0214-saper-podkop-bastionu-i-pulapki|ADR 0214]], tymczasowe): 20 żywności, 5 żelaza, 45 s, utrzymanie 2 Ży/h, udźwig 5. Podkop: mur 30 sapero-sekund (Górnik 60), Bastion 60. Pułapki rozbraja do 2 kratek od siebie.

Kontrminy (#1263, [[ADR/0220-kontrminy-zadanie-obrony|ADR 0220]], tymczasowe): O18 41470 Dr, 69120 Ka, 27645 Ży i 15 h. Słuch do 5 kratek, 20 górniko-sekund, 40 obrażeń dla każdego kopiącego (Górnik ma 60 HP, Saper 70).

Petardier (#1262, [[ADR/0217-petardier-petarda-na-brame|ADR 0217]], tymczasowe): 15 żywności, 5 żelaza, 4 prochu, 60 s, utrzymanie 2 Ży/h. Petarda 600 w bramę albo Barbakan: Brama V.1 pada po ok. 12, z Broną po ok. 18, V.5 po ok. 16.

Zaopatrzenie armii (#1376, [[ADR/0243-zaopatrzenie-armii-z-nadwyzek|ADR 0243]], tymczasowe, `army_supply.gd`): od epoki II na dobę 50% kosztu szkolenia armii w towarach, bez koni i machin; nietykalne 300 sztuk każdego towaru; przy średnim pokryciu co najmniej 50% szkolenie trwa 90% czasu przez 24 h.

Inżynieria epoki VI (#1090, [[ADR/0235-minier-i-pontonier-mina-i-most|ADR 0235]], tymczasowe): Minier 20 żywności, 5 żelaza, 10 prochu; Pontonier 20 żywności, 40 drewna, 2 liny; oba 100 s i 2 Ży/h, bez złota. Mina 2000: Ostrokół VI.1 (4860 HP) pada po 3, Wał VI.1 (7290) po 4, Bastion VI.1 (17 010) po ok. 9, Kazamata VI.1 (19 440) po ok. 10. Most: 20 s na kratkę Fosy zalewowej.

### 1.12 Tempo epok (#1025, ADR 0145, tymczasowe)

Decyzja 11.12.2026 ([[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]]): pierwszy tester doszedł do epoki II w 50 h, bo budował wszerz (nowy budynek L1 był 3–9× tańszy za +1/h niż ulepszenie), a nic nie limitowało liczby budynków.

| Zmiana | Liczby |
| --- | --- |
| Limit na rodzaj (Chata drwala, Pole i spichlerz, Kamieniołom, Rybak) | 4 / 6 / 8 / 10 / 12 w epokach I–V |
| Limit Magazynów | 5 / 6 / 7 / 8 / 9 |
| Limit wytwórców na rodzaj ([[ADR/0150-limit-wytworcow\|ADR 0150]], bez Odlewni dział, która stoi jedna) | 4 w każdej epoce |
| Miejsca ponad limit za złoto | najwyżej +4 na rodzaj: 300, 800, 1500 i 2500 zł; na stałe, zerowane z sezonem |
| Przebudowa Dworu | 10 h / 26 h / 50 h / 86 h (koszt bez zmian) |
| Produkcja tych czterech budynków | −10% na każdym poziomie (baza grodu 20/h bez zmian) |
| Utrzymanie jednostek | ×2 w żywności |

Place budowy i ruiny liczą się do limitu. Zamki ponad limitem zostają, ale nie stawiają nowych.

Armie ponad nowym limitem utrzymania nie mają okresu ochronnego: po wydaniu tracą jednostki z głodu jak zwykle,
a notatka do wydania o tym ostrzega (decyzja po review PR #1027).

## 2. Krótka analiza problemów

Fakty z kodu — stan po #384 / #396:

1. **Armia vs żywność.** Limit utrzymania działa (#247), ale piechota kosztowała tylko **1 Ży/h** (od [[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]] 2 Ży/h, a produkcja Pola −10%) przy produkcji Pola 60–200/h (i 240–440 w epoce II) + Rybak + baza 20 + opcjonalnie Młyn. Dwór 5 + Koszary 5 ≈ **60 miejsc** (od [[ADR/0168-limit-armii-z-budynkow-klas|ADR 0168]] 70, a z trzema budynkami klas na 5 100) — spożywanie nadal nie jest wąskim gardłem przy spamie taniej piechoty.
2. **Złoto prawie nie hamuje armii.** Żołnierze nie biorą Zł; 50 start + łup. Generałowie są tani (50 / 80 / 150). Tempo złota zależy od PvP/PvE, nie od produkcji.
3. **Epoka II ma ciągłą krzywą i premie** (#262 / #384). Przebudowa 1000/1000/1000 + 14 h; budynki droższe i dłuższe niż I.5; premie 6–10 rosną. Liczby nadal tymczasowe — kolejna passa po playteście.
4. **Skala czasów = kod.** Vault ([[Progresja budowy]]) idzie za `TIME_MULT` / umocnieniami II (×110…255). Wieża L5 = 90 min; Wieża II.1 = 2 h 10 min.
5. **Łańcuch towarów** jest prawdziwym kosztem armii (łuki, konie, skóry), ale tempo przepisów jest tymczasowe i łatwo zapełnia zbrojownię offline (limit catch-up 30 dni).
6. **Generałowie (#273):** XP 20+20 i cap PvE na L2 pchają w PvP — OK projektowo; liczby nadal tymczasowe.
7. **Deploy bilansu** wymaga migracji + EF + `min_code` od razu ([[Serwer]]); stary klient inaczej dostaje `economy_too_fast` / `build_too_fast`.

---

## 3. Opcje balansu (zapis rozważań 21–23.11)

A i B to skrajne odniesienia. **Opcja C** była propozycją środka (feedback 23.11.2026). **27.11 właścicielka wybrała ciągłą krzywą** ([[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]] / #384): z C została tylko zasada monetyzacji; liczby C (m.in. Dwór 800/8 h, `TIME_MULT` [1,2,6,20,55], premie lokalne L6→1) **odrzucone**. Poniższe tabele zostają jako historia grillowania.

### Opcja A — „Szybki gród” (łatwiejszy early, miększa epoka II) — odniesienie

Cel: pierwsza sesja daje armię i umocnienia w minutach; epoka II nie wymaga Magazynu na pierwsze ulepszenia; żywność nadal limituje, ale nie dusi.

| Parametr | Teraz | Opcja A |
| --- | --- | --- |
| Utrzymanie piechoty / konnicy / wozu | 1 / 2 / 2 | **1 / 2 / 2** (bez zmian) |
| Koszt Ży rekrutacji (Topornik…Łucznik) | 10 | **8** |
| Chłop | 5 Ży | **4 Ży** |
| `ARMY_PER_MANOR_LEVEL` | 10 | **12** |
| Przebudowa Dworu L6 | 1000/1000/1000, 12 h | **600/600/600, 4 h** |
| `AGE_COST_PERCENT` / `AGE_TIME_MULT` ep. II | 200 / 2 | **150 / 1,5** |
| Premie poziomów 6–10 | jak 5 | **jak lokalny poziom epoki** (L6→1 … L10→5) — klient + serwer |
| Czas szkolenia (mnożnik) | 100% | **80%** (`TRAIN_TIME_S` ×0,8) |
| Generał: rekrutacja / L2 / L3 | 50 / 80+100PD / 150+300PD | **40 / 60+80PD / 120+250PD** |
| Typowe czasy budowy w notatce | rozjazd | **dostosować vault do kodu** (kod zostaje skalą) |

**Tradeoffy:** szybszy onboarding i mniej frustracji Magazynem; ryzyko spamu armii i krótszego „głodzenia” przeciwnika; PvP early mocniejsze; mniej presji na budowę żywności.

### Opcja B — „Głód i złoto” (twardszy anti-spam, epoka II jako próg) — odniesienie

Cel: żywność i złoto realnie ograniczają armię; epoka II zostaje droga i wymusza Magazyn; premie II nagradzają przebudowę.

| Parametr | Teraz | Opcja B |
| --- | --- | --- |
| Utrzymanie piechoty / konnicy / wozu | 1 / 2 / 2 | **2 / 4 / 3** |
| Koszt Ży rekrutacji bazowej piechoty | 10 | **15** |
| Chłop | 5 Ży, utrzym. 1 | **8 Ży, utrzym. 2** (albo usunąć Chłopa z MVP) |
| `ARMY_PER_MANOR_LEVEL` | 10 | **8** |
| Produkcja Pola L1 | 60 Ży/h | **40 Ży/h** (L5: 140 zamiast 200) |
| Przebudowa Dworu L6 | 1000/1000/1000, 12 h | **pozostaje**; dodać **200 Zł** |
| `AGE_COST_*` ep. II | ×2 / ×2 | **pozostaje**; Magazyn wymagany świadomie |
| Premie poziomów 6–10 | jak 5 | **tablica `per_level` do 10** (+produkcja / limit armii / HP murów rosną co poziom) |
| Generał: rekrutacja / L2 / L3 | 50 / 80 / 150 | **100 / 150+150PD / 300+400PD** |
| Czas szkolenia | 100% | **120%** |
| Skala czasów budowy | kod długi vs notatka krótka | **skrócić `TIME_MULT` do [1,2,5,15,40]** i zsynchronizować [[Progresja budowy]] |

**Tradeoffy:** mniejszy spam, większa waga Pol / Rybaka / Magazynu; wolniejszy early i trudniejszy samouczek (#251); wymaga migracji serwera dla premii i limitów (`army_limit`, `food_production`); wyższe koszty generałów mocniej wiążą z PvP.

### Opcja C — „Spokojny rytm” (propozycja z 23.11, rozstrzygnięta 27.11)

> **Rozstrzygnięcie (#262, [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]):** z Opcji C przyjęto tylko zasadę monetyzacji (reklamy i sklep przyspieszają, nie odblokowują). Odrzucono: `AGE_COST_PERCENT = 175`, `TIME_MULT = [1, 2, 6, 20, 55]`, przebudowę Dworu 800/800/800 w 8 h i premie „L6→1 … L10→5” (lokalny poziom epoki), bo premie i koszty spadałyby na przejściu. Zmiany jednostek z C (Chłop 8 Ży, dłuższe szkolenie tanich jednostek) nie weszły: epoka I zostaje bez zmian.

Cel: komfortowy F2P bez poczucia głodu i bez spamu taniej piechoty; wąskie gardło to **towary + miejsca + czas**, nie Ży/h. Reklamy i sklep przyspieszają / upiększają — nigdy nie odblokowują tego, czego nie da się dostać za darmo czekając.

| Parametr | Teraz | Opcja A | Opcja B | **Opcja C** |
| --- | --- | --- | --- | --- |
| Utrzymanie piechoty / konnicy / wozu | 1 / 2 / 2 | 1 / 2 / 2 | 2 / 4 / 3 | **1 / 2 / 2** (bez zmian — zero „głodówki”) |
| Koszt Ży rekrutacji (Topornik…Łucznik) | 10 | 8 | 15 | **10** (bez zmian) |
| Chłop | 5 Ży, utrzym. 1 | 4 Ży | 8 Ży / utrzym. 2 | **8 Ży, utrzym. 1** (anti-spam startu, bez karania Ży/h) |
| Kopacz / Taran Ży | 10 / 0 Dr60 | — | — | **bez zmian** |
| Jeździec / Kopijnik Ży | 15 / 20 | — | — | **bez zmian** (konnica już droga w towarach) |
| `ARMY_PER_MANOR_LEVEL` | 10 | 12 | 8 | **10** |
| `ARMY_PER_BARRACKS_LEVEL` | 2 | 2 | 2 | **2** |
| Produkcja Pola L1→L5 | 60…200 | bez zmian | 40…140 | **60…200** (bez cięcia Ży) |
| Przebudowa Dworu L6 | 1000/1000/1000, 12 h | 600/600/600, 4 h | 1000+200 Zł, 12 h | **800/800/800, 8 h**, **0 Zł** |
| `AGE_COST_PERCENT` / `AGE_TIME_MULT` ep. II | 200 / 2 | 150 / 1,5 | 200 / 2 | **175 / 2** (koszt −12,5% vs teraz; czas ×2 zostaje) |
| Premie poziomów 6–10 | jak 5 | lokalny 1…5 | pełna tablica do 10 | **lokalny poziom epoki** (L6→1 … L10→5), klient + serwer |
| `TIME_MULT` budowy L1…L5 | [1, 3, 10, 30, 90] | zostaje (vault→kod) | [1, 2, 5, 15, 40] | **[1, 2, 6, 20, 55]** (Wieża L5 ≈ 55 min zamiast 90; sesja offline wystarcza) |
| Czas szkolenia (mnożnik) | 100% | 80% | 120% | **100%**; Chłop / Topornik / Oszczepnik **×1,25** (`TRAIN_TIME_S` tylko tych trzech) |
| Generał: rekrutacja / L2 / L3 | 50 / 80+100PD / 150+300PD | taniej | drożej | **50 / 80+100PD / 150+300PD** (bez zmian) |
| `DESERT_MS` (głód) | 1 h | — | — | **1 h** (zostaje jako awaryjny zawór, nie główny balans) |

**Anti-spam bez głodu (reguły C):**

1. Utrzymanie Ży/h **nie rośnie** — gracz z Polem L3+ komfortowo trzyma pełny limit miejsc.
2. Spam Chłopami / tanią piechotą hamują: wyższy koszt Ży Chłopa (8), dłuższe szkolenie tanich trzech, oraz **łańcuch towarów** dla reszty (bez zmian przepisów).
3. Limit miejsc (Dwór 10 + Koszary 2/poziom) zostaje — nie dokręcamy slotów jak w B. Od [[ADR/0168-limit-armii-z-budynkow-klas|ADR 0168]] limit jest wyższy.
4. Epoka II: przebudowa osiągalna z magazynu grodu (800 < 1000); Magazyn nadal potrzebny na L8–L10 (1500+).

#### Monetizacja w Opcji C (zasada)

Złoto jako waluta premium (29.11.2026): [[Ekonomia i złoto]].

**Zasada:** postęp bez reklam i bez sklepu jest **kompletny** (epoka II, pełna armia w limicie, generał L3 z PvP). Reklamy i sklep **przyspieszają albo upiększają** — nigdy nie są jedyną drogą przez próg (tech, Dwór 5, O1/G1/A7, miejsca armii).

| Warstwa | Co dostaje F2P w wygodnym tempie | Czego nie wymaga |
| --- | --- | --- |
| Budowa / badania | L1–L3 w sesji; L4–L5 i L6 Dworu przez offline (`TIME_MULT` C + catch-up) | oglądania reklamy, żeby dokończyć |
| Armia | pełny limit miejsc przy 1–2 źródłach Ży; jakość przez towary | płacenia Ży/h „pod korek” ani złota za żołnierza |
| Epoka II | L6 za 800/800/800 w 8 h offline + techy | Zł z sklepu / reklamy |
| Generałowie | L1–L2 z PvE; L3 z PvP (jak #273) | reklamy na PD |

| Reklama z nagrodą ([[Model wydania]], #33) | Efekt w C | Soft-lock? |
| --- | --- | --- |
| Przyspieszenie budowy / badania | −25% pozostałego czasu (min. −15 min), max 6/dzień | **nie** — bez ads czeka się dłużej na L4–L6 |
| ×2 produkcji surowca 1 h | max 3/dzień; przyśpiesza zapełnienie Magazynu pod L8+ | **nie** — produkcja bazowa wystarcza na L6 |
| Talon na zwiad (pewny zwiad bez kosztu, 3/dzień) i ochrona magazynu (60% zamiast 50% na 8 h, 1/dzień), ADR 0144 | wygoda PvP, nie siła stała | **nie** — zwiad i atak działają bez ads |
| (później) skrócenie do ataku / sabotaż | wygoda PvP, nie siła stała | **nie** — atak działa bez ads |

| Sklep (#174) | Propozycja pod C | Soft-lock? |
| --- | --- | --- |
| Darmowe oferty w Targu (#408) | jeden surowiec na ofertę: złoto do 100, inne do 2000, odnowienie od 1 h, grupy po 3 z panelu admina; pełny magazyn blokuje odbiór ([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem\|ADR 0014]]) | **nie** — dodatek, bez progów |
| Pakiet „wóz” i skrócenie budowy (#577) | pakiet: ilości drewna, kamienia, żywności i złota, co najmniej dwie > 0, magazyn wszystko albo nic; skrócenie: od 5 min w zleceniu w toku, nie więcej niż odnowienie, tylko budowa ([[ADR/0053-sklep-pakiety-i-skrocenie-budowy\|ADR 0053]]); bez górnych granic ilości i minut ([[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina\|ADR 0074]]) | **nie** — dodatek, bez progów |
| Reklamy z nagrodą (#33) | oferty sklepu z `ad`: surowiec, pakiet, skrócenie o minuty albo −P% (min. M min), ×2 surowca na N min; limit doby oferty i łącznie 30 ([[ADR/0149-lacznie-30-reklam-na-dobe\|ADR 0149]]); start: −25% (min. 15 min, 6/dzień) i ×2 na 60 min (3/dzień) ([[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina\|ADR 0074]]) | **nie** — przyspieszenie, bez progów |
| Pakiet startowy / „wesprzyj twórcę” | złoto startowe + kosmetyczny sztandar / flaga (nie mnożnik obrażeń) | **nie** |
| Wygoda | np. +1 miejsce w kolejce budowy **albo** jeden jednorazowy −50% czasu na wybrane zlecenie / dzień (limit serwerowy) | **nie** — kolejka 1+3 działa bez zakupu |
| Kosmetyka | skóry Dworu / baner rankingu / portret | **nie** |
| Zakazane w C | permanentny +% obrażeń, pomijanie techów przejścia, kupowanie miejsc armii ponad Dwór, „odblokuj epokę” | — |

**Tradeoffy C:** wolniejszy early niż A (Chłop droższy, tania piechota dłużej się szkoli); łagodniejszy niż B (Ży/h i Pole bez nerfu). Reklamy mają sens głównie na długich timerach L4–L6 i Magazynie — gracz **widzi** korzyść, ale F2P kończy to samo wieczorem / rano. Wymaga tej samej migracji premii 6–10 co A (klient + serwer).

---

## 4. Stan po decyzji (27.11.2026)

**Przyjęte:** [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]] w kodzie (#384) i na serwerze
(migracja `age_two_balance`); Młyn (#396); same-age PvP (#395). #262 zamknięte.

**Dalej (bez nowej decyzji o modelu):**

1. Playtest liczb epoki II na telefonie; ewentualna druga passa liczb (nadal tymczasowe).
2. Ops przy wydaniu klienta: pack `sim_version`, `min_code` od razu — [[Serwer]].
3. Trzymać nagrady ads i sklep w limicie zasady z § Monetizacja C; ticket #33 / #174.
4. Pozostałe budynki #102 (Częstokół, Kaplica) na tej samej krzywej od poziomu 6. Pomost strzelecki jest w epoce I i stoi
   od poziomu 1 (30 Dr, 10 Ży, 20 s, czas jak umocnienia; [[ADR/0043-pomost-strzelecki-kratka-walu|ADR 0043]], #389).

Powiązane: [[00 Start]], [[Plan MVP]], [[Bugs]], [[Model wydania]], [[Serwer]], [[ADR/README|ADR]]
