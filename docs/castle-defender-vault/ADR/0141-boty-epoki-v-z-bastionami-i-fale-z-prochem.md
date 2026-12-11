# ADR 0141: Boty epoki V z Bastionami i fale PvE epoki V z prochem

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #966

## Kontekst

Epoka V ([[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]) miała już poziomy 21–25, Kurtynę ziemną
([[ADR/0129-kurtyna-ziemna-w-tabeli-kul|ADR 0129]]), Bastion ([[ADR/0139-bastion-grot-i-szyja|ADR 0139]]) i jednostki
Hajduk, Gwardzista, Muszkieter i Strzelec wyborowy, ale nie miała zamków-botów, a fale PvE po samouczku miały w epoce V
skład i towary epoki IV. Ticket #966 mówił, że Bastiony dojdą do botów później; Bastion trafił na `main` wcześniej.
Rajtar (#965), szybka jednostka epoki V, jeszcze nie jest w grze.

## Decyzja

Decyzje właścicielki (grillowanie w #966, 11.12.2026):

- **20 zamków-botów epoki V** (`BotRoster` 80–99, `BotRoster.AGES = 5`): jak epoka IV (siła 19, Fosa wodna przed
  bramą, bez Baszt artyleryjskich), na poziomach 21–25 (21 + ranga/4), więc mur to Kurtyna ziemna. Załoga: tło
  z garnizonu epoki IV rangi 10, Hajduk od rangi 0, Muszkieter od 3, Gwardzista od 6 i Strzelec wyborowy od 10
  (najwyżej 11).
- **Bastiony w botach już teraz.** Bot ma tyle Bastionów, ile wynosi limit gracza przy poziomie zamku
  (`BuildConfig.count_limit`: 2 na V.1, 6 na V.5). Kolejność miejsc na wewnętrznym pierścieniu: dwa narożniki od strony
  bramy, dwa dalsze, potem środki boków bez bramy (lewy, prawy, dalszy od bramy). Narożny Bastion ma grot po skosie
  na zewnątrz i szyję w rogu pierścienia, boczny grot prosto na zewnątrz i szyję na dwóch kratkach boku. Miejsce, na którym
  Bastion nie stanie (droga, woda, krawędź mapy), zostaje murem, a Bastion idzie na następne. Boty nie mają badań, więc
  ich Bastiony nie mają dział (O11) ani Krzyżowego ognia (O17).
- **Fala epoki V:** 8 Hajduków, 3 Muszkieterów, 3 Gwardzistów i 1 Rycerz. Rycerz stoi w miejscu Rajtara do #965;
  liczby (8, 3, 3, 1) i pułap wzrostu zostają, więc serwer liczy rozmiar fali jak dotąd.
- **Towary fali epoki V:** len, surowe skóry, węgiel drzewny, żelazo i proch, każdy po rozmiar fali / 5.
- **Nic z epoki V przed otwarciem epoki V.** Treść epoki V ma być dostępna dopiero wtedy, gdy da się zlecić przebudowę
  Dworu na V (`Ages.OPEN_COUNT`). Boty pilnuje epoka zamku (klient pokazuje boty do `grid.age()`, serwer `bot_locked`).
  Fale szły dotąd przez wszystkie epoki z `AGE_BASES` bez względu na epokę gracza, więc po pułapie epoki IV fala byłaby
  z epoki V. Teraz idą tylko przez epoki otwarte (`PveWaves.open_ages`, na serwerze `v_ages` w
  `private.pve_endless_wave` = 4): pułap wzrostu stoi w epoce IV (80 wrogów, nagroda ×4, towary IV), a skład i proch
  epoki V wejdą razem z otwarciem epoki V. To cofa przesunięcie pułapu na epokę V z
  [[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]] do czasu otwarcia epoki.
- **Serwer** (migracja `20270118100000_age_five_bots_and_waves.sql`): wiersze `bot_castles` 80–99, `bots_beaten` do 100,
  `private.pve_wave_goods` z prochem; `start_attack` przyjmuje `bot_idx` 0–99. Bramka epoki bota
  ([[ADR/0083-bot-nie-z-wyzszej-epoki-na-serwerze|ADR 0083]]) zostaje bez zmian, więc boty epoki V atakuje tylko gracz
  w epoce V.

## Rozważane opcje

- **Bez Bastionów do osobnego ticketu** (tak mówił #966): odrzucona, bo Bastion był już na `main`.
- **Tylko narożniki (2–4)** albo **zawsze 4 narożniki**: odrzucone; bot ma mieć tyle Bastionów, ile gracz.
- **Te same towary co w epokach III–IV** albo **proch zamiast węgla**: odrzucone; proch dochodzi jako piąty towar.
- **Czekać na Rajtara**: odrzucona; Rajtar podmieni Rycerza w swoim PR-ze bez zmian na serwerze.

## Konsekwencje

- Zamki-boty epok I–IV zostają bit w bit takie same (test sum kontrolnych), więc powtórki starych ataków się nie zmieniają.
  Boty epoki V są nowe, więc worker weryfikacji potrzebuje packa z tej wersji gry.
- Migrację wgrywa właścicielka razem z wydaniem klienta. Starszy klient nie zna botów 80–99 i nie wyśle ich `bot_idx`.
- PR Rajtara (#965) zmienia tylko jednostkę w `PveWaves.AGE_BASES[4]` (i opis w tym ADR).
- Otwarcie epoki V to `Ages.OPEN_COUNT = 5` w grze i migracja z `v_ages` = 5 w `private.pve_endless_wave`; test
  `test_pve_endless_rewards` pilnuje, że obie liczby są równe.

## Dotknięte notatki

- [[Stan prac]]: Wyprawa z botami epok I–V.
- [[Backend PvP]]: kampania botów do 100.
