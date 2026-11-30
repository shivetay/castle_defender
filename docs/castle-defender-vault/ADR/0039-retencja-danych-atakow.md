# ADR 0039: Retencja danych ataków: kopie zamków po 30 dniach, wiersze po roku

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #484

## Kontekst

Wiersz `public.attacks` trzyma pełne kopie z chwili ataku: `castle_snapshot` (zamek to 2,5–4,3 KB),
`defense_snapshot` i `orders` (plan, do 8 KB). Nic ich nie czyściło, a `purge_inactive_guests` usuwa tylko
konta gości bez gry. Przy 10 tys. DAU i ~5 atakach na gracza dziennie przyrost to ~5–10 GB miesięcznie,
a plan Pro ma 8 GB dysku w cenie.

Kopie czytają tylko świeże ataki: `end_attack` (limit łupu ze skarbca w kopii), worker weryfikacji
(`claim_verification`, ADR 0016, ADR 0018), podgląd zwiadu i po zakończeniu już tylko powtórka obrony
(`attack_replay`). Rankingi są w `players`, limity dzienne patrzą 24 h wstecz na `started_at`
i `defender_id`, historia obron pokazuje 10 ostatnich obron (ADR 0003). `private.attack_verifications`
sprząta się sama po wyniku workera, a `private.target_searches` ma jeden wiersz na gracza. Raporty zwiadu
(`private.scout_missions`, `intel` do 64 KB) i fale PvE (`public.pve_wave_runs`) czyta się tylko
w oknach 24 h i 10 min.

## Decyzja

Funkcja `private.purge_old_attack_data(p_limit integer default 5000)` w `pg_cron` co godzinę (`41 * * * *`)
sprząta w paczkach po `p_limit` wierszy na każdy krok:

- **Kopie ataku:** `castle_snapshot` i `defense_snapshot` stają się `null`, a `orders` stają się `'[]'`
  30 dni po zakończeniu ataku (`finished_at`, a w porzuconym bez niego `started_at`). Ataki ze statusem
  `started` i z `verification = 'pending'` zostają nietknięte. Ataki z `verification` równym `mismatch` albo
  `failed` tracą kopie dopiero po 90 dniach, żeby dało się zbadać podejrzenie oszustwa.
- **Zostają w wierszu:** `attacker_army`, `result`, `loot`, `destroyed`, `claimed_result`, `verified_result`,
  generał, perk władcy i badania atakującego.
- **Całe wiersze ataków** (status inny niż `started`, bez `pending`) znikają 365 dni od zakończenia.
  Atak z nierozliczonymi stratami armii (`private.castle_army_pending`, ADR 0019) czeka, aż serwer je
  rozliczy przy zapisie zamku atakującego.
- **Zwiad:** wiersze `private.scout_missions` znikają 7 dni po `ends_at`.
- **Fale PvE:** wiersze `public.pve_wave_runs` ze statusem innym niż `started` znikają 30 dni
  od `finished_at`. Zakończona fala zawsze ma `finished_at` (ograniczenie `pve_wave_runs_finished`), a fala
  `started` zostaje, aż rozstrzygnie ją `pve_wave`.
- `private.attack_verifications` i `private.target_searches` zostają bez zmian, bo nie rosną.

Powtórka bez kopii odpowiada jak dotąd `replay_missing` (410). Gra pokazuje wtedy „Powtórka tej obrony
wygasła”, a w historii obron atak bez kopii ma `has_replay = false` (szara karta bez powtórki).

Retencji nie chowa flaga w `feature_flags`. Okresy zmienia się migracją.

## Rozważane opcje

- **Kopie po 30 dniach, wiersze po roku, `mismatch`/`failed` po 90 dniach** (wybrana): największe pola
  znikają szybko, wynik i łup zostają dla historii obron, a materiał do badania oszustw jest dłużej.
- **Wiersze ataków na zawsze:** odrzucone, bo sam wiersz bez kopii to ~0,5 KB, czyli przy 10 tys. DAU
  dalej ~750 MB miesięcznie.
- **Osobny kod `replay_expired`:** odrzucony; ten sam `replay_missing` wystarczy, bo ataki sprzed #29
  i tak są starsze niż 30 dni.
- **Raz na dobę:** odrzucone, bo przy 50 tys. ataków dziennie jedna paczka by nie nadążała; co godzinę
  po 5000 wierszy nie blokuje tabeli na długo.

## Konsekwencje

- Gracz nie obejrzy powtórki obrony starszej niż 30 dni, a obrony starsze niż rok wypadają z historii.
- Admin bada `mismatch`/`failed` najwyżej do 90 dni po ataku; `requeue_verification` po tym czasie nie
  ma z czego liczyć.
- Usunięcie konta dalej kasuje kaskadą wszystko (skill `user-data-privacy`); retencja to dodatkowe
  sprzątanie. Gość, którego jedyną grą były stare fale PvE albo zwiad, może po ich zniknięciu wpaść
  w `purge_inactive_guests`, co zgadza się z minimalizacją danych.
- Funkcja działa tylko w `private`, bez uprawnień dla `anon`, `authenticated` i `service_role`.

## Dotknięte notatki

- [[Backend PvP]]: wiersz „Powtórki” i „Historia obron” z okresem retencji.
- [[Otwarte pytania]]: decyzja w „Ustalone”.
