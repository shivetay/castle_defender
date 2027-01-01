# Ekonomia i złoto

Złoto to waluta premium gry i zarazem surowiec, który zdobywa się samą grą (łup PvP, boty, fale PvE, Targ, poczta). Notatka zbiera, skąd złoto przychodzi, na co idzie i jakie zasady chronią grę przed pay-to-win. Wszystkie ceny i ilości są **wstępne**: do grillowania i do passy balansu po playteście ([[Balans]]).

Stan: sekcja „Ustalone” to decyzje właścicielki z 29.11.2026. Reszta to propozycja do grillowania (skill `grilling`). Przed kodem decyzje trafiają do ADR-a (skill `adr`).

## Ustalone (29.11.2026)

- Gra jest free-to-play: reklamy z nagrodą, które gracz włącza sam, i **dobrowolne zakupy** w grze. Zakupy to zmiana względem [[Model wydania]], gdzie dotąd były tylko reklamy.
- Złoto można zdobyć za darmo w ograniczonej ilości, także z **łupu PvP**, a poza tym z reklam z nagrodą i z zakupu.
- Za złoto: skracanie czasu (budowa, badania, szkolenie), ukryte technologie, jednostki, perki i **szkolenie generałów**.
- Technologie za złoto to **alternatywna ścieżka** (inny styl gry), a nie pay-to-win.

## Jak jest dziś w kodzie

- Złoto to czwarty surowiec: 50 na start, łup z PvP, nagrody za boty (`20 + 10 × bot_idx`, [[ADR/0015-postep-kampanii-botow-na-serwerze|ADR 0015]]), fale PvE (razem 125, raz na zamek: od resetu albo startu sezonu, [[ADR/0152-reset-zamku-zeruje-fale|ADR 0152]], [[ADR/0024-fale-pve-limit-ekonomiczny|ADR 0024]]), darmowe oferty w Targu (do 100 na ofertę, [[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]]) i poczta władcy (do 500, [[ADR/0025-poczta-wladcy|ADR 0025]]).
- Złoto nie ma limitu magazynu. Dają je budynki: Poborca podatkowy (G28, 1 zł na dobę × numer epoki zamku, [[ADR/0090-poborca-podatkowy-zloto-ze-skrzyni|ADR 0090]]) i Kopalnia złota (G30, 2 zł za cykl 24/16/8 h, od poziomu 4 +1 zł, #1036, [[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek|ADR 0148]]). Złoto obu wpada do jednej skrzyni na najwyżej 7 dób (z gotowym Kantorem 10, G33, epoka IV, #1040), jeden odbiór zbiera oba, a liczy i wypłaca serwer. Budynki złota mają 3 poziomy na epokę, a każdy ich poziom kosztuje też złoto; badania kosztują złoto tylko przy technologiach przejścia epoki (5/10/15 zł w II/III/IV, [[ADR/0175-badania-bez-zlota-poza-przejsciem-epoki|ADR 0175]]). Podatek Poborcy (#1037): stawka 0 / +5 / +10% złota Poborcy (nie Kopalni) za −1 morale załogi na start obrony za każdy punkt; stawkę trzyma serwer, zmiana raz na 24 h zamyka bieżącą dobę, a reszta setnych złotego przechodzi do następnego odbioru. Odlewnia złota (G31, epoka II, #1038) podnosi złoto Kopalni o 1 zł na cykl, a od poziomu 7 jako Mennica (G32, epoka III, #1039) o 2 zł. Prawo targowe (G7, epoka III, #449) dodaje 2% złota Poborcy i Kopalni. Ostatnie ogniwo łańcucha to Bank (G15 Bank i weksle, epoka V, #1041): Kantor od poziomu 13 daje +20% złota Kopalni i Poborcy (z podatkiem dodawanie: +10% podatku i Bank to +30%), a łup złota z zamku z Bankiem to 90% zwykłego; liczy serwer. Wytwórcy (łańcuch towarów) go nie zużywają ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]).
- Zmiana doktryny zamku S5 kosztuje 100 zł, pierwszy wybór jest darmowy ([[ADR/0047-doktryny-zamku-s5|ADR 0047]]).
- Zamiana perka władcy z linii na perk z S14 (A63 albo O29) kosztuje 500 zł raz; bez perka z linii jest darmowa ([[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]]).
- Jedyny wydatek to rekrutacja i awans generałów (50 / 80 / 150, tymczasowe, [[Władca i generałowie]]). Żołnierze nie kosztują złota ([[Balans]]).
- Serwer pilnuje pokrycia złota (`private.ruler_gold_left`): zapis zamku z większą ilością złota, niż dały źródła zapisane na serwerze, dostaje odmowę `gold_unbacked`. Po „Zacznij od nowa” źródła liczą się od resetu zamku, a złoto sprzed niego przepada ([[ADR/0050-reset-zamku-na-serwerze|ADR 0050]]). Tak samo po starcie nowego sezonu, który zeruje zamki ([[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]]).

## Zasady: złoto nie kupuje zwycięstwa

1. Złoto kupuje **czas, wygodę i wybór**, a nie surową siłę. Wszystko, co działa w bitwie, da się zdobyć bez płacenia: złotem z gry albo czekaniem.
2. Postęp bez płacenia jest kompletny (zasada z [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]] i [[Balans]]): przejście epoki, technologie ★, pełny limit armii i generał na poziomie 3 bez zakupów.
3. Złotem nie przeskakuje się progów: poziomu Dworu, technologii ★, przejścia epoki, miejsc armii ponad Dwór i Koszary ani PD generałów. PD dają tylko bitwy.
4. Ukryte technologie i jednostki za złoto są **bokiem, a nie stopniem wyżej**. Mają ten sam budżet siły co zwykła technologia albo jednostka tej epoki i wyraźny minus. Zmieniają styl gry, nie jego sufit.
   Wyjątek (#1025): najwyżej +4 miejsca ponad limit budynków produkcji i wytwórców na rodzaj ([[ADR/0150-limit-wytworcow|ADR 0150]]), za 300, 800, 1500 i 2500 zł, do końca sezonu. Płacący kupuje tempo, a nie sufit ([[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]]).
5. Płacący gracz wygrywa tempem, nie siłą. Skracanie czasu ma limity dzienne, żeby kupione tempo nie rozjechało doboru PvP w tej samej epoce ([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]]).
6. Kosmetyka nie zmienia statystyk.
7. Saldo, nagrody i wydatki złota liczy serwer. Telefon tylko pokazuje i prosi.
8. Bez losowych paczek za pieniądze: gracz zawsze wie, co kupuje.

## Źródła złota

| Źródło | Ilość (wstępna) | Limit | Stan |
| --- | --- | --- | --- |
| Start gry | 50 | raz | jest |
| Boty z Wyprawy | `20 + 10 × bot_idx` | raz na bota | jest (#386) |
| Fale PvE | razem 125 | raz na falę i konto | jest (#288) |
| Darmowe oferty w Targu | do 100 na ofertę | odnowienie od 1 h | jest (#408) |
| Poczta władcy | do 500 na wiadomość | z panelu admina | jest (#411) |
| Łup PvP | 5 / 10 / 20 za 1 / 2 / 3 gwiazdki, mnożnik za siłę celu | dzienny limit, np. 100 | jest prosty łup; zasady niżej |
| Poborca podatkowy | 1 zł na dobę × numer epoki zamku, z podatkiem +5/+10% (całe złote w dół, reszta setnych dalej; #1037) | skrzynia na 7 dób, odbiór ręczny; podatek: −1 morale załogi za punkt, zmiana raz na 24 h | #372, [[ADR/0090-poborca-podatkowy-zloto-ze-skrzyni\|ADR 0090]] |
| Kopalnia złota | 2 zł za cykl (24 h / 16 h / 8 h na poz. 1 / 2 / 3+), od poz. 4 +1 zł na poziom | ta sama skrzynia na 7 dób, jeden odbiór z Poborcą | #1036, [[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek\|ADR 0148]], TYMCZASOWE |
| Odlewnia złota | +1 zł do każdego cyklu Kopalni złota (3 zł zamiast 2 na poz. 1–3) | zmiana (postawienie, rozbiórka) zamyka cykl Kopalni w toku | #1038, [[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek\|ADR 0148]], TYMCZASOWE |
| Mennica | +2 zł do każdego cyklu Kopalni złota (4 zł zamiast 2 na poz. 1–3); Odlewnia złota od poziomu 7 po G32 | przebudowa na Mennicę zamyka cykl Kopalni w toku | #1039, [[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek\|ADR 0148]], TYMCZASOWE |
| Kantor | skrzynia Poborcy i Kopalni na 10 dób zamiast 7 | zmiana (postawienie, rozbiórka) zamyka dobę Poborcy i cykl Kopalni w toku po starej pojemności | #1040, [[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek\|ADR 0148]], TYMCZASOWE |
| Bank (Kantor od poziomu 13) | +20% złota Kopalni i Poborcy (z podatkiem dodawanie), łup złota z zamku −10% | przebudowa na Bank i jego utrata zamykają dobę Poborcy i cykl Kopalni w toku po starej premii; reszta setnych złota Kopalni przechodzi dalej | #1041, [[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek\|ADR 0148]], TYMCZASOWE |
| Sezon | skrzynia na nowy sezon 90–150 (3 paczki), awans ligi 20–50, cotygodniowa skrzynka | raz na sezon / ligę / tydzień | TYMCZASOWE, [[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa\|ADR 0095]]; od Stalowej +1 miejsce w kolejce na 14 dni, od Żelaznej darmowy generał ze sklepu, poza bilansem złota ([[ADR/0098-drabinka-nagrod-lig\|ADR 0098]]); cotygodniowa skrzynka za 5 wygranych: 300/300/300 × epoka i 20 zł; awans: Żelazna 20, Stalowa 30, Złota 40, Cesarska 50, tylko powyżej ligi startowej ([[ADR/0099-progi-sezonu\|ADR 0099]]) |
| Kamienie milowe | np. 25 za poziom Dworu, 200 za przejście epoki | raz | propozycja |
| Logowanie dzienne (Dar władcy) | dzień 1: 10 zł + 200 Dr + 200 Ka; dni 2–7 koło lub paczka z serwera (złoto 15–50 w polach) | raz na dobę Europe/Warsaw, seria 7 dni, przerwa cofa do dnia 1 | TYMCZASOWE pule, #49, [[ADR/0119-dar-wladcy-nagroda-za-logowanie\|ADR 0119]] |
| Zadania dzienne i tygodniowe | 3 × 10 dziennie, 50 tygodniowo | dzienne, tygodniowe | propozycja (0.4) |
| Osiągnięcia | 10–100 | raz | propozycja (0.4) |
| Reklama z nagrodą | ustawia panel admina (sztywna ilość); od #1424 razem do 125 zł na dobę zamiast 240, TYMCZASOWE ([[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty\|ADR 0255]]) | limit doby oferty, łącznie tyle, ile ustawi panel (na start 30, [[ADR/0151-laczny-limit-reklam-z-panelu|ADR 0151]]) | [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]] |
| Zakup w grze | paczki (niżej) | 1000 zł na sezon, paczka 6 razy w tygodniu | [[ADR/0167-platnosci-serwer-zgoda-limity-retencja\|ADR 0167]] |

## Na co idzie złoto

| Wydatek | Koszt (wstępny) | Granice |
| --- | --- | --- |
| Szkolenie generałów | rekrutacja 50, poziom 2: 80, poziom 3: 150, poziomy 4 i 5: np. 300 i 500 | do awansu potrzebne też PD z bitew; złoto bez PD nic nie daje |
| Generał ze sklepu | 1 na epokę, cena w złocie z panelu admina | działa jak zwykły generał i zajmuje miejsce w limicie 3 ([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu\|ADR 0055]]) |
| Wóz kupca | opcjonalna cena w złocie przy każdej ofercie z panelu admina | tylko w czasie wizyty, każda oferta raz na wizytę; zamiast ceny oferta może być za reklamę ([[ADR/0174-oferty-wozu-kupca-za-reklame\|ADR 0174]]); sprzedaje serwer ([[ADR/0120-woz-kupca-wizyta-z-panelu-admina\|ADR 0120]]) |
| Szybka bitwa (pominięcie oglądania) | 5 zł za bitwę: PvP, wyprawa, fala PvE (TYMCZASOWE) | wynik ten sam co po obejrzeniu; serwer liczy opłatę w granicy złota ([[ADR/0082-szybka-bitwa-za-zloto\|ADR 0082]]) |
| Skrócenie budowy, badania, szkolenia | 1 zł za każde rozpoczęte 5 min do 1 h, potem 1 zł za 10 min; dokończenie od razu po cenie pozostałego czasu | dzienny limit, np. 24 h skróconego czasu; wymagań nie omija |
| Ukryte technologie | badanie: złoto (np. 100–300 w epokach I–II) plus surowce | sidegrade, bez ★, nie liczy się do przejścia epoki |
| Jednostki za złoto | odblokowanie raz za złoto; rekrutacja dalej za surowce i towary | w limicie miejsc armii, profil inny, nie silniejszy |
| Perki | wybór albo zmiana perka dodatkowego generała (poziom 3 i 5), np. 50 | perk władcy z technologii zostaje wyborem na stałe ([[ADR/0002-perki-wladcy-z-technologii\|ADR 0002]]) |
| Dodatkowe miejsca kolejki budowy | 100, potem każde +25%: 100, 125, 156, 195, razem 576 (TYMCZASOWE) | najwyżej 4 miejsca czekające (kolejka 4 → 8, z U6 5 → 9), na stałe, od epoki I; serwer odejmuje je od pokrycia złota ([[ADR/0042-miejsca-kolejki-budowy-za-zloto\|ADR 0042]]) |
| Dodatkowe miejsca kolejki badań | 100, 125, 156, 195, razem 576 (TYMCZASOWE), osobna pula od budowy | najwyżej 4 miejsca czekające (kolejka badań 1 → 5), na stałe, od epoki I; serwer odejmuje je od pokrycia złota ([[ADR/0102-kolejka-badan-z-miejscami-za-zloto\|ADR 0102]]) |
| Zamiana perka władcy | 500 zł, raz (TYMCZASOWE) | tylko z S14 (koszt ×3), na A63 albo O29; serwer odejmuje ją od pokrycia złota ([[ADR/0054-perki-wladcy-epoki-iii-i-zamiana\|ADR 0054]]) |
| Utrzymanie machin | małe 1 zł na dobę (Taran, Kot, Balista, Perriera, Wóz bojowy, Rakiety), duże 3 zł (Mangonela, Trebusz, Wieża oblężnicza, Taraśnica, Kolubryna, Bombarda, Działo 12-funtowe, Haubica, Artyleria konna) | odejmuje serwer przy zapisie zamku, najwyżej 7 dób naraz (TYMCZASOWE); bez długu: nieopłacona machina nie idzie do ataku, ale broni, a przycisk Opłać na Składzie wyprawy odblokowuje ją od razu za jedną dobę ([[ADR/0227-oplata-machin-na-zadanie\|ADR 0227]], #1327) ([[ADR/0045-utrzymanie-machin-w-zlocie\|ADR 0045]], [[ADR/0146-utrzymanie-machin-odejmuje-serwer\|ADR 0146]], #535) |
| Przejście Dworu do nowej epoki | 20 / 40 / 60 / 80 / 100 zł (epoki II–VI, TYMCZASOWE) | raz na epokę ([[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty\|ADR 0255]]) |
| Odbudowa ruin od razu | 3 zł × epoka za wszystkie ruiny (TYMCZASOWE) | dobrowolna, ekran Zniszczenia z karty Kasztelanii; bez niej ruiny odbudowują się same ([[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty\|ADR 0255]]) |
| Technologie przejścia epoki | 10 / 20 / 30 / 40 zł (II–V, TYMCZASOWE) | dwa razy więcej niż przed #1424 ([[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty\|ADR 0255]]) |
| Wysłanie jeńców do budowy | 15 zł za wysłanie, bez względu na liczbę (TYMCZASOWE) | jeńcy tylko z wygranych ataków na graczy, najwyżej 24 na dobę ([[ADR/0256-jency-z-atakow-na-graczy\|ADR 0256]]) |
| Kosmetyka | sztandary, kolory dachów i murów, portrety | bez statystyk; raz odblokowana zostaje na zawsze; zestawy portretu za ligę nie są na sprzedaż, sklep sprzeda inne ([[ADR/0157-kosmetyka-proporzec-ligi-i-zestawy-portretu\|ADR 0157]]); ozdoby pod portretem tylko w sklepie (#1069) i od admina (#1068) ([[ADR/0158-wyglad-wladcy-ozdoby-i-katalog-kosmetyki\|ADR 0158]]); sklep za złoto: 10 zestawów z postrzępionym dołem tarczy po 250 zł i 3 ozdoby po 150 zł, ceny TYMCZASOWE ([[ADR/0159-sklep-kosmetyki-za-zloto\|ADR 0159]]); tytuły gracza tylko za ligę i od admina, nie na sprzedaż ([[ADR/0208-tytuly-gracza\|ADR 0208]]); za pieniądze: chorągiew 9,99 zł, flaga zamku 7,99 zł, ozdoba 4,99 zł ([[ADR/0241-dekoracje-za-pieniadze-i-flagi-zamku\|ADR 0241]]) |

## Ukryte technologie: alternatywna ścieżka

- To osobne węzły w [[Drzewko technologiczne|drzewku]], widoczne jako zakryte, dopóki gracz ich nie odkryje. Kody do nadania przy pierwszym tickecie.
- Każda zmienia styl gry: coś zyskujesz, coś tracisz. Bilans ma być taki, że gracz bez niej nie jest słabszy, tylko gra inaczej.
- Nie są warunkiem przejścia epoki i nie dają dostępu do technologii z wyższej epoki.
- Przykłady do dyskusji (nie ustalone): Tani zaciąg (I): piechota szkoli się 20% szybciej, ale ma −10% obrażeń. Wojna podjazdowa (II): konnica +15% szybkości, −10% HP. Ziemianki (I): +1 pułapka w limicie, mury −5% wytrzymałości.
- Efekty działają w symulacji bitwy, więc każda nowa ukryta technologia to nowy `sim_version` i wpis w `tech_tree` na serwerze ([[Serwer]]).

## Złoto z łupu PvP i farmienie

Propozycja:

- Złoto za atak przyznaje serwer z wyniku zweryfikowanego przez workera (`enforce`, [[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]]), nigdy z liczby z telefonu. Porzucony atak rozstrzyga worker jak dziś ([[ADR/0018-porzucony-atak-rozstrzyga-serwer|ADR 0018]]).
- **Obrońca nie traci kupionego złota.** Rekomendacja: złoto za atak to nagroda z serwera za gwiazdki i siłę celu, a nie złoto zabrane z zamku obrońcy. Płacący gracz nie zostaje okradziony, a farmienie nie przelewa złota między kontami.
- Dzienny limit złota z PvP (np. 100 na dobę czasu serwera) i osobno z botów.
- Złoto tylko z pierwszego ataku na ten sam zamek w ciągu 24 h (dobór już nie podsuwa tego samego celu przez 24 h, [[Backend PvP]]).
- Mniej albo zero złota za cel dużo słabszy od własnej armii (przedział siły z [[ADR/0004-sila-celu-pvp-przedzial-z-serwera|ADR 0004]]) i za zamek nieaktywny od wielu dni.
- Konto musi mieć minimalny postęp (np. Dwór 3), żeby atak na jego zamek dawał złoto. Utrudnia to farmienie świeżymi kontami bez zbierania identyfikatorów urządzeń.
- Odwet, Test obrony i sparing nie dają złota (Odwet: [[ADR/0105-odwet|ADR 0105]]).
- Nagrodą za atak na gracza poza łupem są jeńcy: skracają budowę w toku, nie dają złota, a ich wysłanie kosztuje 15 zł (TYMCZASOWE) (#1424, [[ADR/0256-jency-z-atakow-na-graczy|ADR 0256]]).

## Reklamy i zakupy

- Reklamy tylko z nagrodą, włączane przyciskiem, nigdy wymuszone ani pełnoekranowe ([[Model wydania]]). Złoto za reklamę to 2–3 obejrzenia dziennie. Nagrodę przyznaje serwer po weryfikacji AdMob SSV (`ad_reward`, [[Backend PvP]]).
- Zakupy przez Google Play Billing ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]), za flagą `purchases`, tylko po zalogowaniu kontem Google:
  - v1: 3 paczki: 50, 500 i 1000 złota (4,99, 12,99 i 29,99 PLN), każda najwyżej 6 razy w tygodniu,
    razem najwyżej 3000 kupionego złota na sezon (obie liczby z panelu admina, [[ADR/0249-paczki-zlota-500-i-1000-limit-3000|ADR 0249]]); kupić można w każdej chwili, a okienko przed zapłatą
    ostrzega, że złoto przepadnie z końcem sezonu ([[ADR/0167-platnosci-serwer-zgoda-limity-retencja|ADR 0167]]),
  - później: generałowie tylko za pieniądze (unikalni, ale równi), władcy z puli kupieckiej i kosmetyka, jako
    trwałe odblokowania przechodzące przez sezony,
  - Jarl i Konung (#1217, [[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]]): dwa trwałe produkty, każdy raz na konto, poza limitami złota; zwrot zabiera władcę. Serwer i karta w Targu (zakładka „Władcy”, tylko w czasie sprzedaży) są gotowe, sprzedaż ukryta, cena otwarta,
  - poza planem: karta miesięczna, bonus za pierwszy zakup, przepustka, „bez reklam”.
- Ceny pokazane w złocie i w walucie sklepu. Bez losowych paczek i bez sztucznych ponagleń w stylu „oferta znika za 5 min”.

## Wymagania dla backendu

- Saldo złota trzyma serwer. Propozycja: księga transakcji `gold_ledger` (konto, zmiana ±, źródło, id źródła, czas). Zapis tylko przez funkcje z `service_role`, gracz czyta wyłącznie własne wiersze (RLS), a saldo wynika z sumy. Do decyzji, czy księga zastępuje `private.ruler_gold_left`, czy go zasila.
- Każdy wydatek złota idzie przez Edge Function albo RPC (np. `gold_spend`) z kluczem idempotencji. Klient nie odejmuje złota sam.
- Zakupy: serwer daje zgodę przed zapłatą, a opłacony zakup ze zgodą zawsze daje złoto ([[ADR/0167-platnosci-serwer-zgoda-limity-retencja|ADR 0167]]). Edge Function weryfikuje token zakupu w Google Play Developer API, przyznaje złoto raz na token i obsługuje zwroty z powiadomień Google (Real-time Developer Notifications). Konto serwisowe Google tylko w sekrecie, nigdy w kliencie. Zwrot za złoto niczego nie zabiera, zwrot za trwałe odblokowanie zabiera odblokowanie, po 3 zwrotach w sezonie blokada zakupów ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).
- Reklamy: `ad_reward` z AdMob SSV, nonce i nagrody w `ad_rewards`, oferty w `shop_offers` z limitem doby [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]].
- Limity dzienne liczy serwer na swoim zegarze: złoto z PvP, z reklam i skracanie czasu.
- Analityka bilansu: dzienne sumy źródeł i wydatków złota (agregaty, bez danych osobowych) oraz alarm na konta z nienaturalnym przyrostem złota.
- Testy pgTAP: właściciel czyta swoje transakcje, obcy gracz nie, klient nic nie zapisuje.
- Prywatność: nowe dane to transakcje złota i zakupy; zakres i usuwanie z kontem według skilla `user-data-privacy`. Google Play Billing i nagrody za reklamy to nowe usługi, więc wymagają zgody właścicielki i opisu wysyłanych danych.

## Otwarte pytania

- [ ] Jedno saldo złota (z gry i kupione razem) czy dwie waluty? Rekomendacja: jedno saldo, ale łup PvP nie zabiera złota obrońcy.
- [ ] Złoto z PvP: nagroda generowana przez serwer czy część złota obrońcy? Rekomendacja: generowana.
- [ ] Wysokość dziennego limitu złota z PvP. Złoto z reklam ustawia panel admina, z limitem doby oferty i łącznym limitem z panelu ([[ADR/0151-laczny-limit-reklam-z-panelu|ADR 0151]]).
- [ ] Czy skracanie czasu ma dzienny limit i czy działa na przebudowę Dworu przy przejściu epoki?
- [ ] Ile ukrytych technologii na epokę i czy da się je odkryć bez złota, np. osiągnięciem?
- [ ] Jednostki za złoto: osobne jednostki czy warianty istniejących z innym profilem?
- [x] Perki za złoto: władca raz, przez zamianę na perk z S14 za 500 zł ([[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]]); linii nie da się zmienić.
- [x] Kosmetyka: będzie też do kupienia za pieniądze, osobny ticket ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]). Za złoto z gry: też, zestawy portretu w sklepie, osobny ticket ([[ADR/0157-kosmetyka-proporzec-ligi-i-zestawy-portretu|ADR 0157]]).
- [x] Ceny paczek: 3 paczki, TYMCZASOWE; karta miesięczna i bonus za pierwszy zakup poza planem ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).
- [x] Zwrot zakupu przy wydanym złocie: nic nie zabieramy, blokada zakupów po 3 zwrotach w sezonie ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).
- [x] UI: osobna grupa płatnych ofert w sklepie w Targu ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).
- [x] Termin: testy z testerami licencji w zamkniętych testach (#37) ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).

Powiązane: [[Model wydania]], [[Balans]], [[Władca i generałowie]], [[Drzewko technologiczne]], [[Backend PvP]], [[Serwer]], [[Otwarte pytania]]
