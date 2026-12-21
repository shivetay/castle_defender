# ADR 0055: Generałowie: 3 na epokę, generał ze sklepu za złoto, imię i portret

- **Status:** przyjęty; generałów tylko za pieniądze dodaje [[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]; od epoki IV 2 zwykłych i 2 ze sklepu oraz imiona słowiańskie albo frankijskie: [[ADR/0201-generalowie-epoki-iv-dwoch-zwyklych-dwoch-ze-sklepu|ADR 0201]]
- **Data:** 2026-12-02
- **Issue:** #589

## Kontekst

W grze są 3 rodzaje generałów, wszyscy od epoki I (`scripts/world/generals.gd`, #31). Nie mają imion ani
portretów. `PortraitArt` rysuje tylko portrety władców. Notatka [[Władca i generałowie]] miała 12 postaci,
po 1–2 na epokę. Przy pracy nad #40 (generałowie epoki III) właścicielka wstrzymała dodawanie kolejnych
rodzajów i poprosiła o plan dla wszystkich epok. Serwer ma zakres rodzaju 0..2 i perka 0..1 wpisany
na sztywno w kilku migracjach i w Edge Functions `launch_attack` i `start_attack`. Nie sprawdza też,
od której epoki jest generał. Sklep w Targu ma dziś tylko darmowe oferty
([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]], [[ADR/0053-sklep-pakiety-i-skrocenie-budowy|ADR 0053]]).

## Decyzja

1. **Każda epoka ma 3 generałów**: jeden od ataku, jeden od obrony, a trzeci mieszany albo od zwiadu.
   Do tego w sklepie jest **1 generał na każdą epokę** (6 razem). Plan postaci jest w #589 i w notatce
   [[Władca i generałowie]]. Bonusy i liczby są TYMCZASOWE.
2. **Każdy generał ma imię, specjalizację, bonus (perk główny) i portret.** Imię jest stałe i neutralne,
   bez narodowości. Gracz go nie zmienia. Portret ma 22×22 px, jest rysowany w kodzie (`PortraitArt`,
   kolory z palety epoki), tak jak portrety władców.
3. **Portret widać w ataku i w obronie**: przy wyborze dowódcy ataku, przy komendancie na ekranie Obrona,
   w panelu Generałowie i w raporcie. W bitwie widać go **przez cały czas, pod przyciskiem przyspieszenia**
   (Tempo).
4. **Generała ze sklepu kupuje się na razie za złoto z gry.** Ofertą jest nowy typ oferty sklepu
   (`shop_offers.kind`), a kupno przechodzi przez `claim_offer` na serwerze. Cenę w złocie ustawia właścicielka
   w panelu admina (`castle_defender_admin`). Oferty nie chowamy za flagą z panelu admina, bo ofertę i tak
   włącza się i wyłącza w panelu.
5. **Generał ze sklepu działa jak zwykły**: ma tę samą siłę i te same zasady awansu, PD i perków.
   Zajmuje miejsce w tym samym limicie 3 generałów. Nie jest silniejszy, więc nie robi z PvP pay-to-win.
6. **Obecni generałowie** (Wódz drużyny, Łowczy, Budowniczy kopców) dostają imię i portret. Gdy przy
   nowym planie trzeba im zmienić bonus albo specjalizację, robimy to.
7. **Numery rodzajów (`Generals.Kind`) i perków dopisujemy na końcu.** Zamki na serwerze trzymają je jako
   liczby. Epokę rodzaju trzyma osobna tabela (`KIND_AGE`).

## Rozważane opcje

- **1 generał ze sklepu na każdą epokę** (wybrana): każda epoka ma coś do kupienia.
- **1 generał ze sklepu w ogóle**: odrzucona przez właścicielkę.
- **Generał ze sklepu za złoto z gry, cena z panelu admina** (wybrana): bez Google Play. Cenę da się zmieniać
  bez nowego APK.
- **Generał ze sklepu za prawdziwe pieniądze**: na razie nie. Wymaga płatności w Google Play.
- **Generał ze sklepu silniejszy od zwykłych albo poza limitem 3**: odrzucona, bo daje przewagę w PvP za zakup.
- **Nowy typ oferty w obecnym sklepie** (wybrana): ten sam formularz w panelu admina, a złoto pobiera
  i generała dopisuje serwer.
- **Osobna funkcja zakupu generała**: odrzucona, bo dubluje sklep i panel.
- **Oferta za flagą z panelu admina**: odrzucona, bo oferta ma już własny przełącznik aktywności.
- **Imiona polskie lub słowiańskie**: odrzucona. Generałowie są archetypami bez narodowości.
- **Portret w bitwie tylko na starcie**: odrzucona. Portret jest widoczny cały czas, pod przyciskiem tempa.

## Konsekwencje

- Gra: 18 zwykłych i 6 sklepowych generałów przy 3 miejscach. Panel Generałowie potrzebuje nowego układu
  (lista albo zakładki osiągniętych epok, [[ADR/0052-widocznosc-tresci-do-epoki-gracza|ADR 0052]]).
- Kod: `Generals` dostaje imiona, specjalizacje i portrety, a `PortraitArt` portrety generałów.
  HUD bitwy, ekran planu ataku i ekran Obrona pokazują portret.
- Serwer i bezpieczeństwo: zakresy rodzaju i perka trzeba brać z jednego miejsca, a nie ze stałych
  w migracjach i Edge Functions. Serwer pomija generała i perk z epoki wyższej niż epoka zamku.
  Generała ze sklepu dopisuje serwer, a jego cena wchodzi do wydatków w `private.ruler_gold_left`.
  Bez tego zapis zamku z kupionym generałem nie miałby pokrycia w złocie albo dałby generała za darmo.
  Testy pgTAP: właściciel kupuje, obcy gracz nie, nie da się kupić dwa razy ani bez złota.
- Panel admina: formularz oferty dostaje typ „generał” i cenę w złocie (kontrakt w migracji).
- Dalej: sub-issues z #589, potem aktualizacja #40, #111, #114, #117.

## Dotknięte notatki

- [[Władca i generałowie]]: plan generałów na epoki, imię, portret, generał ze sklepu.
- [[Ekonomia i złoto]]: zakup generała ze sklepu za złoto.
- [[Otwarte pytania]]: ustalenie z #589.
