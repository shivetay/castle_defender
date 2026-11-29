-- #431 (ADR 0018, ADR 0023): raport porzuconego ataku dla atakującego i historia obron bez ataków bez skutków.
--
-- 1. `public.attack_status(p_attacker, p_attack)`: sam status własnego ataku, bez żadnej zmiany w bazie. Woła ją
--    Edge Function `finish_attack`, gdy żądanie ma samo `attack_id` (bez `result`). Tak telefon, który zgasł
--    w trakcie bitwy z planem zatwierdzonym na serwerze, poznaje wynik ataku rozstrzygniętego przez worker
--    (porzucony atak z planem, ADR 0018). Statusy:
--    - `verifying`: atak w toku (gracz może go jeszcze dokończyć albo trafi do workera), porzucony i w kolejce
--      workera, albo zakończony i czeka na weryfikację (enforce);
--    - `finished`: skutki weszły (`outcome_applied_at`), z wynikiem i łupem z serwera;
--    - `failed`: worker 3 razy nie dał wyniku (`verification = 'failed'`), skutków nie ma;
--    - `abandoned`: porzucony bez weryfikacji (tryb `off` albo atak bez zatwierdzonego planu).
--    Atak w toku starszy niż 10 minut liczy się tak, jak go porzuci `claim_verification` albo `begin_attack`
--    (wyzwalacz `attacks_abandon_verify`), ale bez zapisu: z planem w trybie shadow/enforce `verifying`, inaczej
--    `abandoned`. Cudzy albo nieznany atak nie daje wiersza (Edge Function: 404 `attack_not_found`). Id atakującego
--    tylko z tokenu (Edge Function). Wynik z telefonu (`claimed_result`) i wynik workera przed skutkami nie wychodzą.
-- 2. `public.defense_history`: obrońca widzi tylko ataki, których skutki już weszły. Atak w weryfikacji w enforce
--    (`verification = 'pending'`, bez łupu, tarczy i ruin) albo z nieudaną weryfikacją (`'failed'`, skutków nie będzie)
--    nie pokazuje się w historii ani w komunikacie „Zaatakowano Cię N×” (gra liczy go z tej samej funkcji). Nic nie
--    znika niesłusznie: w trybach off i shadow `end_attack` ustawia `outcome_applied_at` w tym samym update co
--    `status = 'finished'`, worker w `apply_attack_outcome`, a zakończone ataki sprzed kolumny dostały
--    `outcome_applied_at = finished_at` (`20261125211238_attack_verification.sql`). Warunek przepuszcza też każdy
--    atak bez weryfikacji (`verification is null`), bo taki skutki ma zawsze, nawet gdyby kolumna była pusta.
--
-- Ciało `defense_history` skopiowane z `20261126200000_target_strength.sql` (późniejsze migracje go nie zmieniały);
-- zmienia się tylko warunek. Sygnatury i uprawnienia bez zmian, nowa funkcja tylko dla service_role.
-- Nowych tabel, kolumn i danych o graczu nie ma.

create function public.attack_status(p_attacker uuid, p_attack uuid)
returns table (
  status text,
  result jsonb,
  loot integer[]
)
language sql
stable
security invoker
set search_path = ''
as $$
  select s.status,
    case when s.status = 'finished' then a.result end,
    case when s.status = 'finished' then a.loot end
  from public.attacks a
  cross join lateral (select case
      when a.status = 'finished' and a.outcome_applied_at is not null then 'finished'
      when a.status = 'finished' and a.verification = 'failed' then 'failed'
      when a.status = 'finished' then 'verifying'
      -- porzucony atak na gracza po 3 nieudanych próbach liczy się jako przegrana (#425), bez łupu
      when a.status = 'abandoned' and a.verification = 'failed' then 'failed'
      when a.status = 'abandoned' and a.verification is null then 'abandoned'
      when a.status = 'abandoned' then 'verifying'
      -- w toku: w 10 minut gracz może jeszcze wysłać wynik
      when a.started_at >= now() - interval '10 minutes' then 'verifying'
      -- wygasły, jeszcze nieporzucony: tak samo jak wyzwalacz attacks_abandon_verify
      when a.launched_at is not null and a.sim_version is not null
        and (case when a.defender_id is not null then private.verification_mode()
          else private.bot_verification_mode() end) in ('shadow', 'enforce') then 'verifying'
      else 'abandoned' end as status) s
  where p_attacker is not null
    and a.id = p_attack
    and a.attacker_id = p_attacker
$$;

comment on function public.attack_status(uuid, uuid) is
  'Status własnego ataku bez zmian w bazie (#431): verifying, finished (wynik i łup z serwera), failed albo abandoned. Cudzy atak: brak wiersza. Tylko dla service_role (Edge Function finish_attack bez wyniku w treści).';

revoke all on function public.attack_status(uuid, uuid) from public, anon, authenticated;
grant execute on function public.attack_status(uuid, uuid) to service_role;

create or replace function public.defense_history(p_player uuid)
returns table (
  id uuid,
  finished_at timestamptz,
  result jsonb,
  attacker_army jsonb,
  has_replay boolean,
  nickname text,
  defense integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  -- HISTORY_LIMIT = 10
  select a.id, a.finished_at, a.result, a.attacker_army, a.orders <> '[]'::jsonb, p.nickname,
    -- aktualna siła obrony zamku napastnika, tylko jako dolna granica przedziału; bez zamku null
    case when c.player_id is not null then private.strength_range_low(private.defense_strength(c.data,
      (select d.data from public.defense_layouts d where d.player_id = c.player_id))) end
  from public.attacks a
  left join public.players p on p.id = a.attacker_id
  left join public.castles c on c.player_id = a.attacker_id
  where p_player is not null
    and a.defender_id = p_player
    and a.status = 'finished'
    -- #431: atak w weryfikacji (enforce) albo z nieudaną weryfikacją nie ma skutków, więc go nie pokazujemy;
    -- atak bez weryfikacji (off, sprzed #284) skutki ma zawsze
    and (a.outcome_applied_at is not null or a.verification is null)
  order by a.finished_at desc, a.id
  limit 10
$$;

comment on function public.defense_history(uuid) is
  'Historia obron (#328): 10 ostatnich zakończonych ataków na p_player ze skutkami (outcome_applied_at, #431) z nickiem napastnika, jego armią i przedziałem siły obrony jego zamku (#293). Tylko dla service_role (Edge Function defense_history).';

revoke all on function public.defense_history(uuid) from public, anon, authenticated;
grant execute on function public.defense_history(uuid) to service_role;
