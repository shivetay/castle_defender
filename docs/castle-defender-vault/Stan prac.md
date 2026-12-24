# Stan prac

Aktualizacja: 27.11.2026 (Europe/Warsaw). Kod: repo `shivetay/castle_defender` (Godot 4.7, GDScript),
wersja gry **0.6.0** (HEAD `77484bd` na `main`). Tickety: issues z labelkami `mvp` / `v1.0` oraz
kamieniami milowymi.

## Wydania

| Wersja | Data | Stan | Co zawiera |
| --- | --- | --- | --- |
| 0.0.1 | 13.11.2026 | wydana | organizacja projektu, CI z debug APK, reguły agenta |
| 0.1.0 | 13.11.2026 | wydana | teren 64×64, siatka budowy, kamera, budynki epoki I z 5 poziomami |
| 0.2.0 | 15.11.2026 | wydana | stany zniszczeń, ekonomia w tle, kolejka budowy, Dwór, zapis lokalny |
| 0.3.0 | 16.11.2026 | wydana | badania, towary i wytwórcy, rekrutacja, klasy jednostek, Chłop |
| 0.4.0 | 17.11.2026 | wydana | bitwa, morale, donżon, samouczek PvE, plan ataku, obrona, pułapki |
| 0.5.x | 24–26.11.2026 | wydane | backend PvP, zwiad, ranking, historia obron, weryfikacja ataków |
| **0.6.0** | 27.11.2026 | na `main` | balans epoki II, boty 20/epoka, same-age PvP, Młyn, sim_version, wymuszenie aktualizacji |

## Co weszło od ostatniej dużej aktualizacji vaultu

### 24–26.11.2026 — serwer, UX, ADR-y

- Wymuszenie aktualizacji klienta (#370 / [[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]]).
- Rozmiary budynków (#369 / [[ADR/0005-rozmiary-budynkow|ADR 0005]]).
- Siła celu PvP jako przedział z serwera (#367 / [[ADR/0004-sila-celu-pvp-przedzial-z-serwera|ADR 0004]]).
- Historia obron z nickiem (#365 / [[ADR/0003-historia-obron-z-nickiem-i-sila-napastnika|ADR 0003]]).
- Strefa obrony z Dworu i O25 (#373 / [[ADR/0007-strefa-obrony-z-dworu-i-technologii|ADR 0007]]);
  pułapki i zadania obrony poza strefą / klasą (#377, #380).
- Lista po wydaniu: `docs/PO-WYDANIU.md` (#353).

### 27.11.2026 — balans, boty, PvP, Młyn

- **Balans epoki II** (#384 / #262 / [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]): ciągła
  krzywa kosztu i czasu przez 10 poziomów, premie 6–10, Dwór II.1–II.5; umocnienia w II biorą
  połowę przyrostu ponad L5. Migracja `age_two_balance`; przy wydaniu klienta `min_code` od razu.
- **Wersja symulacji** (#382 / [[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]): atak z
  `sim_version` z telefonu; pack na VPS przed APK.
- **Wyprawa:** 20 zamków-botów na każdą epokę I–VI (#385, #433, #608, #966, #1092; test #394); boty epoki V mają Bastiony ([[ADR/0141-boty-epoki-v-z-bastionami-i-fale-z-prochem|ADR 0141]]), od zamku 85 Drogę krytą z Muszkieterami, a od 89 Rawelin (#1306, [[ADR/0211-boty-epoki-v-droga-kryta-i-rawelin|ADR 0211]]); boty epoki VI mają też Stok, Kazamaty, Forty i strzelające Reduty ([[ADR/0236-boty-epoki-vi-i-fale-z-artyleria|ADR 0236]]), a gracz zobaczy je po otwarciu epoki VI.
- **Dobór PvP tylko w tej samej epoce** (#395 / #383 /
  [[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]]).
- **Młyn** (#396 / #388 / [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]]): G5, start od
  poziomu 6, premia +4…20% żywności, przy rzece. Numer ADR: po kolizji z #395 mill = **0011**,
  same-age = **0010**.
- UI: ikony surowców (#398), ekran tytułowy Dunholm + Discord (#397), lista wojska tylko
  szkolalne (#381).

### 28.11.2026 — szkielet epoki III

- **Szkielet epoki III** (#104 / [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]], gałąź
  `feat/epoka-iii-szkielet`): poziomy 11–15 (III.1–III.5, 1230–1400 r.), przejście II → III z Dworem II.5
  i G6, krzywa i premie do 15 (limit armii do 120), paleta `AGE_III`, Dwór z rysunkiem na każdym poziomie
  epoki III. Migracja `age_three_balance` + pgTAP; wgranie i `min_code` w dniu wydania (za zgodą
  właścicielki), nowy `sim_version`. Dalej #102, potem #103.

### 4.12.2026 — technologie Obrony epoki IV

- **O11–O13 w drzewku** (#611, gałąź `feat/technologie-obrony-epoki-iv`): O11 Otwory strzelnicze (po A12),
  O12 Barbakan (po O7) i O13 Mury obniżone i pogrubione (po O11), koszt i czas epoki IV, na razie bez efektów
  (#614, #615, #613). Migracja `defense_techs_age_four` + pgTAP, wgrana na projekt 4.12.2026 za zgodą
  właścicielki, bez nowego `sim_version`.

### 29.11.2026 — technologie Obrony epoki III

- **O5–O10 w drzewku** (#442, #103 PR 2 z 9, [[ADR/0026-budynki-epoki-iii-kamien-od-poziomu-11|ADR 0026]], gałąź
  `feat/technologie-obrony-epoki-iii`): O5 Hurdycje (II) i O6 Blanki i krenelaż (III) działają w bitwie
  (obrońca na stanowisku od strzał 60% → 54% / 45% / 40%), O7–O10 na razie tylko w drzewku. Badania epoki III
  1600/1200/800/0 i 2 h. Migracja `defense_techs_age_three` + pgTAP; wgranie w dniu wydania (za zgodą
  właścicielki), nowy `sim_version` i pack przed APK.
- **Technologie żelaza epoki III w drzewku** (#461, gałąź `feat/technologie-zelaza-epoki-iii`): G22 Węglarstwo,
  G23 Górnictwo rudy, A48 Kowalstwo, A49 Płatnerstwo, A50 Szermierka z puklerzem, A51 Rycerstwo, A8 Kusza z korbą
  (wymaga też A48) i U13 Zielarnia, z wymaganiami U2 Zielarstwo (I) i U3 Wiara (II). Na razie bez efektów
  („efekt wkrótce”, U2 w #108, U3 w #391), stały koszt epoki. Ekran drzewka ma 9 kolumn kafelków. Migracja
  `iron_techs_age_three` (tylko `private.tech_tree`) + pgTAP; wgranie w dniu wydania (za zgodą właścicielki).

### 02.12.2026 — ranni po bitwie

- **U2 Zielarstwo działa** (#108, część, [[ADR/0058-ranni-po-bitwie-zielarstwo|ADR 0058]], gałąź
  `feat/ranni-po-bitwie-zielarstwo`): po ataku (bot, PvP) i obronie przed falą 10% poległych wraca do swojego
  oddziału, w dół osobno w każdym oddziale; zwiad bez leczenia. Okno wyniku: „Ranni wrócili: N”. Przy stratach
  od serwera (#427) leczenie liczy serwer (procent z zamku przy starcie ataku). Migracja `wounded_return` + pgTAP;
  wgranie w dniu wydania (za zgodą właścicielki). U7, U11 i G17 osobno (U11 i G17 z U12: #794, [[ADR/0237-chirurgia-ordre-de-bataille-i-intendentura|ADR 0237]]).
- **Ranni po fali i w wyniku wznowionym** (#108, runda 2, gałąź `fix/ranni-po-fali-i-wznowionym-wyniku`): po fali
  pasek komunikatu ma „polegli: N (+R)”; wynik ataku z pliku i okno poprawionego wyniku po weryfikacji pamiętają
  rannych (lokalne pole `healed`, bez serwera).

### 02.12.2026 — Kapliczka i Kaplica

- **Kapliczka / Kaplica** (#391, [[ADR/0059-kapliczka-i-kaplica-morale-zalogi|ADR 0059]], gałąź
  `feat/kaplica-morale-zalogi`): kratka 1×1 po U1, od poziomu 6 (po U3) Kaplica. Załoga dostaje na start bitwy
  +1 morale za poziom (najwyżej +10), U3 osobno +10. Migracja `chapel` + pgTAP; wgranie przed wydaniem (za zgodą
  właścicielki), nowy `sim_version`.

### 04.12.2026 — Częstokół

- **Częstokół** (#390, [[ADR/0092-czestokol-rani-konnice|ADR 0092]], gałąź `feat/czestokol-rani-konnice`): kratka
  1×1 po O4, od II.1 do II.5. Konnica atakującego traci na nim 6–14 HP/s i idzie 2× wolniej. Migracja `stakes`
  + pgTAP; wgrana 04.12.2026 za zgodą właścicielki; przy wydaniu nowy `sim_version`.

### 23.12.2026 — Sieć szpiegów wypada z drzewka

- **S8 usunięta**: nie miała efektu, a kosztowała surowce. Migracja `remove_spy_network` zwraca koszt zamkom,
  które za nią zapłaciły, i usuwa ją z drzewka serwera. Sabotaż (#637) może ją przywrócić.

### 05.12.2026 — Kopalnie i Sieć szpiegów

- **G12 Kopalnie i S8 Sieć szpiegów** (#609, gałąź `feat/technologie-epoki-iv-kopalnie-siec-szpiegow`): G12 daje
  +25% kamienia (zwykła technologia, bez poziomów), S8 jest w drzewku, a jej efekt wejdzie z sabotażem w #44.
  G11 (+15 pkt ochrony łupu) i U8 czekają na G8 i U5 z #606. Migracja `mines_spy_network` + pgTAP; wgrana 05.12.2026
  na `castle_defender` za zgodą właścicielki.

Starsza chronologia (12–23.11): etapy 1–11 jak w historii git / CHANGELOG — nie powtarzana tu w całości.
Wcześniej: backend PvP, zwiad, epoka II (mechanika #261), utrzymanie Ży (#247), generałowie (#273).

## Etapy MVP

**Bieżący nacisk:** resztki etapów 10–13 (push, perki władcy, życie w zamku, reklamy) oraz ops
staging/prod ([[Serwer]]); balans #262 **zamknięty** w kodzie.

| Etap | Stan |
| --- | --- |
| 1–3 (#123–#125) | gotowe w kodzie; wygląd #150 nadal otwarty |
| 4 (#126) | kod gotowy; #81 (wygląd Dworu / garnizon) do domknięcia checklisty |
| 5 (#127) | prawie: #12 (pełne efekty badań) otwarte; rekrutacja #89 zamknięta |
| 6–8 (#128–#130) | kod gotowy |
| 9 (#131) | rdzeń PvP na `main` + same-age (#395); część checklist w issue |
| 10 (#132) | zwiad + powtórka + historia; #99 (UI wyniku) i #30 (push) otwarte |
| 11 (#133) | generałowie #31 zamknięte; perki władcy #32 otwarte |
| 12 (#134) | reklamy #33 otwarte |
| 13 (#135) | mechanika #261 + balans #262 + Młyn #388; Pomost/Częstokół/Kaplica (#102) i #36 otwarte |
| 14 (#136) | zamknięte testy — później |

Pełna lista: [[Plan MVP]]. Pytania: [[Otwarte pytania]]. Koszty: [[Balans]]. Backend: [[Serwer]].
Bugi UX: [[Bugs]].

## Decyzje (narosłe)

### 13.11.2026

- 5 klas jednostek; rekrutacja zużywa towary; Stajnia i Jeździec w epoce I; od III żelazo.
- MVP: 25+ budynków i 13 jednostek; losowy seed mapy; celem ataku jest donżon (#120).

### Od 16.11.2026 (z kodu)

- Limit oddziałów w planie ataku: **3 w epoce I … 8 w epoce VI**.
- Bitwą nikt nie steruje; plan i zadania obrony wykonują się same.

### 20–21.11.2026 — przejście epoki (#34 / #261)

- I → II: O1 + G1 + A7 oraz Dwór poziom 5 → przebudowa L6.
- Budynki: max → poziom 1 nowej epoki z zachowaniem bonusów; premie rosną z krzywą (#262).

### 21–22.11.2026 — generałowie (#31 / #273)

- Bez postaci na siatce; dowodzą całą stroną. Koszty tymczasowe (50 / 80+100 PD / 150+300 PD). PvE max poziom 2.

### 21–27.11.2026 — balans

- 21.11: „balans zrobimy później” → #262; A/B jako skrajne odniesienia w [[Balans]].
- 23.11: feedback — bez głodu, bez spamu, F2P kompletny → vault proponował **Opcję C**.
- 27.11: grillowanie → [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]] (ciągła krzywa,
  premie 6–10). Z Opcji C została tylko zasada reklam i sklepu. Kod #384; #262 zamknięte.
- 27.11: same-age PvP ([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]]); budynki epoki II
  od poziomu 6 + Młyn ([[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]]).

### 29.11.2026 — złoto i model F2P

- Gra darmowa z reklamami z nagrodą i dobrowolnymi zakupami. Złoto także z łupu PvP; za złoto skracanie czasu, ukryte technologie (alternatywna ścieżka, nie pay-to-win), jednostki, perki i szkolenie generałów. Propozycja liczb i backendu do grillowania: [[Ekonomia i złoto]].

## Następne kroki

1. Ops: wgrać migracje / EF Młyna i same-age na staging (jeśli jeszcze nie); pack `sim_version` +
   `min_code` przy wydaniu klienta — [[Serwer]], `docs/PO-WYDANIU.md`.
2. Pozostały budynek #102: zasięg Domu zwiadowców (#392).
3. Perki władcy (#32), push (#30), UI wyniku bitwy (#99), życie w zamku (#36), reklamy (#33).
4. Split staging/prod Supabase, gdy startują testerzy w Play.

Powiązane: [[Plan MVP]], [[Roadmapa do 1.0]], [[Otwarte pytania]], [[Balans]], [[Serwer]],
[[ADR/README|ADR]], [[00 Start]]
