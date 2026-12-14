# ADR 0095: Sezon zeruje zamki, nagrody dziedzictwa

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]] (władcy: draft top 4 zamiast „liga daje więcej do wyboru”), [[ADR/0098-drabinka-nagrod-lig|ADR 0098]] (jednostka dziedzictwa od Złotej, drabinka nagród lig), [[ADR/0154-dobor-najblizsze-elo|ADR 0154]] (punkt 9: przy mniej niż 3 celach w ±100 dobór dokłada najbliższe Elo)
- **Data:** 2026-12-05
- **Issue:** #45, #319 (zastępuje część), #639, #640, #641, #440, #556

## Kontekst

#319 zakładał sezony 28-dniowe z miękkim resetem Elo, w których zamek, epoka, wojsko, technologie,
złoto i generałowie zostają, a nagrody są wyłącznie kosmetyczne. Kosmetyki nie ma (#641 odłożone w #43).

Właścicielka chce, żeby sezon zerował zamki. Każdy sezon to wtedy nowy wyścig, a nagrody muszą
być warte gry i wpływać na nowy zamek. Nie mogą przy tym dawać weteranom przewagi, przez którą
nowi gracze odpadają.

Fakty z kodu i vaultu, które zawężają decyzję:

- Ranking PvP to dwa wskaźniki Elo w `players`: `attack_rating` i `defense_rating` (K = 32, start 1000),
  bez resetu. Ranking PvE to punkty za boty. Tabele pokazują graczy z tej samej epoki.
- Dobór przeciwnika (`match_targets`) filtruje ±100 po kolumnie `players.rating`, która po bitwach się
  nie zmienia. Warunek nie odpowiada więc prawdziwej sile.
- ADR 0050 już resetuje zamek na serwerze (`private.reset_castle_rows`, `castle_reset_at`) i przesuwa
  liczniki pokrycia złota (`ruler_gold_left`) na chwilę resetu.
- ADR 0002 przewiduje 0–1 perk wrodzony władcy z osobnej puli, „dojdzie z nowymi władcami”.
- Poczta (ADR 0025) przyznaje pakiety surowców (do 5000 na surowiec i do 500 zł). Odbiór się nie uda,
  gdy brakuje miejsca w magazynie. Na starcie magazyn mieści 1000 każdego surowca, a zapasy startowe
  to 500/300/300 i 50 zł (`EconomyConfig.START`, `CAPACITY`).
- Zasady „złoto nie kupuje zwycięstwa” (Ekonomia i złoto) i „bok, a nie stopień wyżej” zakazują stałych
  +% statystyk i przeskakiwania progów.
- #556 (kampania botów) już planuje unikalne jednostki jako nagrodę, z tymi samymi otwartymi pytaniami.

## Decyzja

**1. Cykl sezonu**

- Sezon ma numer, datę startu i datę końca. Pierwszy to **Sezon 1**. Domyślna długość to **6 tygodni**
  (TYMCZASOWE, do korekty po danych o tempie progresji).
- Między sezonami zawsze jest **przerwa 7–14 dni** na wdrożenie i zmiany balansu. Nowy sezon zaczyna się
  tylko wtedy, gdy admin go utworzy. Serwer nie startuje go sam.
- Sezon zamyka się **automatycznie po dacie końca** (pg_cron). Admin może go też:
  - **zakończyć teraz**: pełne zamknięcie z nagrodami, jak przy dacie końca;
  - **anulować**: bez nagród, bez zmian w Elo i zamkach, na wypadek awarii;
  - **przesunąć datę końca**: najpóźniej 24 h przed obecnym końcem.
  Każda z tych akcji wymaga potwierdzenia i zostawia wpis w logu audytu na serwerze.

**2. Zamknięcie sezonu (kolejność na serwerze)**

1. Godzinę przed końcem nie można zacząć nowego ataku (`season_closing`). Trwające ataki kończą
   weryfikację.
2. Po dacie końca serwer zamraża ranking i liczy ligi oraz nagrody (punkty 3–5).
3. Nagrody czekają na start następnego sezonu (punkt 6).

**3. Ligi**

- 6 lig według progów Elo z `max(attack_rating, defense_rating)` na koniec sezonu: Drewniana < 900,
  Kamienna 900–1049, Żelazna 1050–1149, Stalowa 1150–1249, Złota 1250–1399, Cesarska ≥ 1400 (TYMCZASOWE).
- **Wymóg aktywności:** gracz, który w ostatnim tygodniu sezonu nie zrobił minimum M ataków PvP
  (TYMCZASOWE: 3), spada o jedną ligę.
- **Minimum udziału:** bez N zweryfikowanych bitew PvP w sezonie (TYMCZASOWE: 10) gracz nie dostaje
  nagród końca sezonu.
- Po zamknięciu Elo dostaje miękki reset: `1000 + 0,3 × (rating − 1000)` dla ataku i obrony.

**4. Nagrody w trakcie sezonu** (przepadają z sezonem)

- **Co tydzień:** skrzynka w poczcie za X wygranych PvP w tygodniu (TYMCZASOWE: 5).
- **Pierwszy awans do danej ligi w sezonie:** jednorazowo 20–50 zł (TYMCZASOWE).
- Liczy i wysyła wyłącznie serwer, ze zweryfikowanych bitew.

**5. Nagrody końca sezonu (dziedzictwo, przenoszone na nowy zamek)**

| Nagroda | Kto | Na stałe? | Wpływ na siłę |
|---|---|---|---|
| Odznaka ligi przy nicku i proporzec ligi na Dworze | każdy z minimum udziału | tak | brak |
| Odznaka „Pionier” | uczestnicy Sezonu 1 z minimum udziału | tak | brak |
| Nowy władca z perkiem wrodzonym | wyższa liga = więcej władców do wyboru | tak | bok: plus i wyraźny minus |
| Odblokowani generałowie | dostępni od startu, ale od poziomu 1 | tak | brak przewagi poziomu |
| Jednostka dziedzictwa sezonu | każdy od Żelaznej w górę; wyższe ligi mają inny wygląd | tak (odblokowanie) | bok: budżet zwykłej jednostki epoki |
| Skrzynia na nowy sezon | według ligi | jednorazowo | tylko szybszy start |
| Odznaka top 10 PvE epoki | top 10 rankingu PvE w każdej epoce | tak | brak |

**6. Start nowego sezonu**

- Serwer zeruje zamki graczy (rozszerzenie ADR 0050): budynki, epoka, wojsko, surowce, złoto, technologie,
  poziomy i PD generałów, postęp kampanii botów i ranking PvE.
- Zostają konto, nick, historia rankingów, odznaki, odblokowani władcy, generałowie i jednostki dziedzictwa.
- **Nowy teren:** seed liczy serwer deterministycznie z numeru sezonu i id gracza, więc gracz nie może
  losować terenu od nowa.
- `castle_reset_at` = start sezonu, więc pokrycie złota liczy się od nowa i złoto sprzed sezonu nie przechodzi.
- **Skrzynia** przychodzi w poczcie jako 3 paczki, każda ważna 14 dni:
  - dzień 1: 400 drewna, 400 kamienia, 400 żywności i 30 zł, tak samo dla wszystkich (mieści się
    w magazynie startowym);
  - dzień 2 i 3: to samo razy mnożnik ligi, od Drewnianej do Cesarskiej: ×1,0 / 1,2 / 1,4 / 1,6 / 1,8 / 2,0.
  - Złota razem od 90 do 150 zł (TYMCZASOWE).
- **Skrzynia powitalna:** gracz, który zaczyna w trakcie sezonu albo nie miał minimum udziału, dostaje
  skrzynię na poziomie Drewnianej.
- **Klient** po połączeniu porównuje numer sezonu z serwera z zapisem na telefonie. Gdy numer się zmienił,
  pokazuje ekran „Nowy sezon” (liga, nagrody, wybór władcy). Dopiero potem kasuje lokalny zamek
  i zakłada nowy.

**7. Jednostki dziedzictwa (wspólne z #556)**

- Jedna lista jednostek, które odblokowuje sezon albo kampania botów. Każda należy do jakiejś epoki,
  ma budżet siły zwykłej jednostki tej epoki, wyraźną cechę i wyraźny minus.
- Szkoli je jeden nowy budynek: **Kwatera weteranów**. Można go postawić od epoki najwcześniejszej
  odblokowanej jednostki. Rysunek w kodzie, kolory z palety.
- W armii najwyżej **1 oddział dziedzictwa w ataku i 1 w obronie**. Działają w PvP i PvE.
- Serwer odrzuca armię z jednostką, której gracz nie odblokował (`bad_army`, jak w ADR 0061).
  Nowa jednostka zmienia symulację, więc wymaga nowej `sim_version` i packa weryfikacji.

**8. Władcy z perkiem wrodzonym**

- Pula perków wrodzonych z ADR 0002. Każdy władca ma jeden perk z plusem i minusem
  (np. „+15% łupu, −10% wytrzymałości murów”). Perk z technologii działa obok, bez zmian.
- Gracz wybiera władcę na starcie sezonu i nie zmienia go do końca sezonu. Kasztelan, bez perka,
  jest zawsze dostępny.

**9. Dobór przeciwnika**

- Warunek ±100 przechodzi z `players.rating` na prawdziwe Elo: `attack_rating` atakującego wobec
  `defense_rating` celu. Ta zmiana blokuje start sezonów.

**10. Dane o progresji**

- Serwer zapisuje przy zapisie zamku pierwszy czas osiągnięcia epoki II, III, IV… i kolejnych poziomów
  Dworu, liczony od startu sezonu.
- Panel admina pokazuje tylko mediany i rozkład, bez nicków. Nic poza znacznikami czasu.
  Dane kasują się z kontem (RODO, skill `user-data-privacy`).

**11. Bezpieczeństwo (klient niezaufany)**

- Ligi, nagrody, wymóg aktywności, zerowanie zamków i seed liczy wyłącznie serwer.
- Klient tylko czyta swoją ligę, sezon i nagrody, a odbiera je przez Edge Function z id gracza z tokenu.
- Akcje sezonu w panelu tylko dla `app_metadata.role = 'admin'`, z wpisem w logu audytu.
- Każda nowa tabela ma RLS, jawne GRANT-y i testy pgTAP: właściciel tak, obcy nie, nie-admin nie steruje
  sezonem, klient nie zmieni ligi, nagrody ani odblokowań.

## Rozważane opcje

- **Postęp zostaje, reset tylko Elo (#319)**: odrzucone. Sezon nie daje nowego startu, a przewaga
  weteranów rośnie bez końca.
- **Stałe premie +% za ligi**: odrzucone. Weterani odjeżdżają, łamie to zasadę „złoto i nagrody nie kupują
  siły”.
- **Liga z osobnych „punktów sezonu” za wygrane**: odrzucone. To drugi licznik obok Elo i łatwo go
  wyfarmować na słabych celach. Aktywność wymusza wymóg ostatniego tygodnia i cotygodniowa skrzynka.
- **Generałowie zachowują poziom**: odrzucone, bo przenosi siłę.
- **Jedna duża skrzynia**: odrzucone, bo nie mieści się w magazynie startowym (odbiór wszystko albo nic).
- **Osobny budynek dla każdej jednostki dziedzictwa**: odrzucone. Kosztuje dużo rysowania i miejsca na siatce.
- **Automatyczny start kolejnego sezonu**: odrzucone. Właścicielka chce przerwy na wdrożenie i zmiany.

## Konsekwencje

- Zastępuje część #319: pkt „Progress konta zostaje” i „Nagrody tylko kosmetyka”. Reszta #319 zostaje
  (6 lig, miękki reset Elo, `max(atak, obrona)`, anti-whale).
- Rozszerza [[ADR/0050-reset-zamku-na-serwerze|ADR 0050]]: zerowanie zamku przez sezon, nie tylko „Zacznij od nowa”. Seed tym razem może
  się zmienić, ale liczy go serwer.
- Zmienia #440: zamiast „reset postępu rankingowego” są start, koniec, anulowanie i przesunięcie daty sezonu.
- Nowe dane gracza: liga i odznaki w sezonach, odblokowania, wybrany władca, znaczniki progresji.
  Wszystko kasuje się z kontem.
- Nowa jednostka zmienia symulację: nowa `sim_version` i pack weryfikacji.
- Dobór przeciwnika na prawdziwym Elo zmienia, kogo gracze spotykają. To osobny ticket przed sezonami (#811).
- Tickety: #811 dobór po Elo, #812 znaczniki progresji, #639 sezony na serwerze, #813 zerowanie zamków,
  #440 panel admina, #814 nagrody w trakcie, #815 skrzynia, #641 odznaki, #816 władcy, #817 Kwatera
  weteranów i jednostki dziedzictwa, #640 ekran „Nowy sezon”.

## Dotknięte notatki

- [[Roadmapa do 1.0]]: sezony zerują zamki, 6 tygodni, przerwa 7–14 dni, nagrody dziedzictwa.
- [[Władca i generałowie]]: władcy z perkiem wrodzonym jako nagroda, generałowie po sezonie od poziomu 1.
- [[Ekonomia i złoto]]: skrzynia sezonowa jako źródło złota, pokrycie od startu sezonu.
- [[Backend PvP]]: dobór po prawdziwym Elo, cykl sezonu w pg_cron, `season_closing`.
- [[Jednostki]]: jednostki dziedzictwa, limit 1+1, Kwatera weteranów.
- [[Załoga i administracja]]: Kwatera weteranów.
- [[Otwarte pytania]]: „Czy ranking PvP ma sezony z resetem?” przechodzi do „Ustalone”, nowe otwarte pytania o treść Sezonu 1.
