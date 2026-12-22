# ADR 0219: Musztra (U9): szybszy marsz i praca przy każdym manewrze ataku

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1252 (rodzic #967)

## Kontekst

[[Drzewko technologiczne]] opisywało U9 jako „manewry wykonywane 15% szybciej”. Rozkaz w bitwie składa się z czekania na
start, marszu i pracy na miejscu (kopanie, drabina, wysiadanie z Wieży), więc trzeba było wybrać, co się skraca.

## Decyzja

1. U9 (Użyteczne, epoka V, wymaga U8) daje oddziałom atakującego **×1,15** (TYMCZASOWE) do szybkości marszu i do tempa
   pracy: kopania Podkopu, wspinaczki po drabinie i wysiadania z Wieży oblężniczej. Podkop jednego Górnika trwa ok. 52 s
   zamiast 60 s.
2. Działa przy **każdym manewrze**, także w Szturmie frontalnym, Taborze i u oddziału bez rozkazu, w PvP i w ataku na boty.
   Mnoży się z innymi premiami (np. A7 i generałowie).
3. Bez zmian zostają: przeładowanie, obrażenia, rozstawianie dział (A20), 15 s Fałszywego ataku, czekanie na start z planu,
   wejście rezerw, start Wozu, ucieczka oddziału bez morale i załoga zamku.
4. Koszt i czas ze wzoru ([[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]]), bez złota i bez ★.

## Rozważane opcje

- **Marsz i praca** (wybrana): Podkop i drabiny też zyskują.
- **Tylko marsz**, jak w Rogach bojowych ([[ADR/0215-rogi-bojowe-szybsza-zaloga|ADR 0215]]): odrzucone, Podkop prawie nic by
  nie zyskał, bo większość czasu to kopanie.
- **Także krótsze czekanie na start**: odrzucone, czas ustawia gracz i skracanie psułoby plan.
- **Bez Szturmu frontalnego**: odrzucone, trudniej to wyjaśnić graczowi.

## Konsekwencje

- Prawie cała armia ataku jest szybsza, więc atak w epoce V może wyjść za mocny. Liczba to jedna stała
  (`BattleConfig.DRILL_PERCENT`), do korekty po pomiarze balansu.
- Bitwa się zmienia, więc wydanie potrzebuje nowego `sim_version` i packa weryfikacji.
- Serwer dostaje tylko wpis w drzewku i koszt: migracja `*_drill.sql`, przed wydaniem gry.

## Dotknięte notatki

- [[Drzewko technologiczne]]: U9.
- [[Manewry i zadania]]: zdanie pod tabelą manewrów.
- [[Otwarte pytania]]: rozstrzygnięcie.
