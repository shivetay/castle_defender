# ADR 0024: Fale PvE bez weryfikacji wyniku, z limitem ekonomicznym

- **Status:** przyjęty; punkt 5 dla fal po samouczku zastąpiony przez [[ADR/0104-nagrody-fal-po-samouczku|ADR 0104]]
- **Data:** 2026-11-28
- **Issue:** #420

## Kontekst

Od #288 fala PvE idzie przez serwer: Edge Function `pve_wave` woła `public.begin_wave` przy starcie
i `public.end_wave(p_won)` po bitwie (migracja `20261125090000_pve_wave_results.sql`). Nagrodę dopisuje
serwer do `castle_loot_pending`, raz na falę i konto. Wynik `won` przychodzi jednak z telefonu.
Spreparowany klient może wysłać `won=true` bez bitwy, najwcześniej 5 s po starcie (`WAVE_MIN_S`).

Fakty z kodu:

- Bitwa z falą jest deterministyczna, a gracz nie steruje nią w trakcie (zmienia tylko tempo). Seed to
  `PveWaves.battle_seed(world_seed, wave)`, a obronę tworzą zamek, armia, `defense`, badania i komendant.
  Worker mógłby więc ją odtworzyć, jak ataki na boty ([[ADR/0016-weryfikacja-atakow-na-zamki-boty|ADR 0016]]).
- Serwer zna obronę tylko z ostatniego zapisu zamku. Wariant twardy wymaga snapshotu armii przy `begin_wave`,
  nowego rodzaju zadania dla workera, trybu `shadow` / `enforce`, czekania na wynik w kliencie
  ([[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]]) i podniesienia `min_code`.
- Fal jest 5 (`PveWaves.COUNT`) i nie są powtarzalne. Nie dają punktów rankingu. Suma nagród
  (`PveWaves.REWARDS`) wynosi 1250 drewna, 800 kamienia, 1250 żywności i 125 złota, raz na konto.
  To około 20 h pracy Chaty drwala na poziomie 1 albo kilka godzin produkcji w środku gry.
- Samouczek ma działać bez sieci. Fala wygrana bez sieci odblokowuje następną, ale nie daje nagrody.

## Decyzja

1. Serwer nie weryfikuje wyniku fali PvE. Zostaje limit ekonomiczny z #288: każda fala daje nagrodę najwyżej
   raz na konto, wygrana jest przyjmowana najwcześniej 5 s po prawdziwym starcie, a wynik najpóźniej 10 min
   po nim, przy 10 startach na 10 minut. Zysk z oszustwa ma twardą górną granicę `sum(PveWaves.REWARDS)` na konto.
2. Ryzyko jest świadomie przyjęte na MVP: spreparowany klient dostaje jednorazowo pełne nagrody samouczka
   bez walki.
3. `begin_wave` nie sprawdza dodatkowo armii w kopii zamku na serwerze. Uczciwy gracz, który wyszkolił
   wojsko po ostatnim zapisie, dostałby fałszywą odmowę, a oszust i tak wyśle zapis z armią.
4. Granicę przyjętego ryzyka pokazuje test pgTAP (`supabase/tests/database/pve_wave_test.sql`): `won=true`
   bez walki dla wszystkich 5 fal daje w sumie dokładnie `sum(PveWaves.REWARDS)`, a kolejne próby nic.
5. Na wariant twardy (worker odtwarza falę jak atak na bota, najpierw w `shadow`) przechodzimy, gdy zajdzie
   choć jeden z warunków:
   - fale stają się powtarzalne (np. fale epoki II / III albo eventy),
   - nagroda za fale przestaje być jednorazowa,
   - suma nagród fal przekroczy 2× obecną (2500 drewna, 1600 kamienia, 2500 żywności, 250 złota).

## Rozważane opcje

- **Wariant miękki: limit ekonomiczny z #288 i ten ADR** (wybrany). Zysk z oszustwa jest jednorazowy i mały,
  a koszt wariantu twardego duży. Samouczek dalej działa bez sieci i bez czekania na serwer.
- **Wariant twardy: worker odtwarza falę, nagroda dopiero po `verified`**: odłożony. Wymaga snapshotu armii przy
  starcie, nowego zadania w kolejce, statusu „verifying” w kliencie i `min_code`, w skali #413 + #417, dla
  nagrody, której górna granica jest już ustalona.
- **Dodatkowe sprawdzenie armii w `begin_wave`**: odrzucone. Fałszywe odmowy dla uczciwych graczy, a oszusta
  to nie zatrzymuje.

## Konsekwencje

- Kod gry, migracje i Edge Functions się nie zmieniają. Na projekcie Supabase nie ma nic do wgrania.
- Spreparowany klient może zebrać wszystkie nagrody fal bez bitwy, raz na konto. Konto-farma nie przekaże ich
  dalej inaczej niż przez łup z ataku PvP w tej samej epoce, czyli tylko część zapasów.
- Każda zmiana fal lub ich nagród (nowe fale, powtarzalność, wyższe nagrody) wymaga sprawdzenia warunków z punktu 5.
  Jeśli któryś zajdzie, potrzebny jest ticket na wariant twardy.
- Nowych danych o graczu nie ma.

## Dotknięte notatki

- [[Serwer]]: wpis o falach PvE w sekcji o verifierze (fale PvE nie idą do workera).
- [[Otwarte pytania]]: wpis w „Ustalone”.
