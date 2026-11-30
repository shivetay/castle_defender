-- Retencja danych ataków (#484, ADR 0039).
--
-- Wiersz `public.attacks` trzyma pełne kopie z chwili ataku: zamek obrońcy (`castle_snapshot`, 2,5–4,3 KB),
-- jego obronę (`defense_snapshot`) i plan (`orders`, do 8 KB). Po zakończeniu ataku czyta je już tylko
-- powtórka obrony (`attack_replay`), więc po 30 dniach je czyścimy. Wynik, łup, armia, generał, perk
-- i badania zostają, bo są małe, a z nich korzysta historia obron.
--
-- Raz na godzinę `private.purge_old_attack_data` w paczkach po `p_limit` wierszy na krok:
-- - kopie i plan ataku zakończonego albo porzuconego 30 dni temu (`finished_at`, bez niego `started_at`);
--   z weryfikacją `mismatch` albo `failed` dopiero po 90 dniach (badanie oszustw);
-- - cały wiersz ataku po 365 dniach (kaskadą wpis w `private.attack_verifications`, jeśli został);
-- - zwiad 7 dni po `ends_at` (raporty czyta się tylko przez 24 h);
-- - zakończone fale PvE po 30 dniach (limity patrzą 10 minut wstecz).
-- Nigdy nie ruszamy ataku w trakcie (`started`), ataku czekającego na worker (`verification = 'pending'`)
-- ani ataku z nierozliczonymi stratami armii (`private.castle_army_pending`, ADR 0019).
-- `private.attack_verifications` sprząta się sama po wyniku workera, a `private.target_searches` ma jeden
-- wiersz na gracza, więc tych tabel nie ruszamy. Usunięcie konta dalej kasuje wszystko kaskadą.

-- Indeksy: kopie szukamy tylko wśród ataków, które je jeszcze mają (indeks maleje razem z czyszczeniem),
-- a wiersze do usunięcia od najstarszego zakończenia.
create index attacks_with_snapshot_ended_idx on public.attacks ((coalesce(finished_at, started_at)))
  where castle_snapshot is not null or defense_snapshot is not null or orders <> '[]'::jsonb;
create index attacks_ended_idx on public.attacks ((coalesce(finished_at, started_at)));
create index scout_missions_ends_idx on private.scout_missions (ends_at);
create index pve_wave_runs_finished_idx on public.pve_wave_runs (finished_at) where finished_at is not null;

-- Atak na gracza musi mieć kopie zamku i obrony tylko w trakcie (`started`): z nich liczą `end_attack`
-- i worker. Zakończony albo porzucony atak może je stracić przez retencję.
alter table public.attacks drop constraint attacks_player_target_snapshots;
alter table public.attacks add constraint attacks_player_target_snapshots check (
  defender_id is null or status <> 'started' or (defense_snapshot is not null and castle_snapshot is not null));

-- Ponowna weryfikacja (ręcznie, ADR 0016/0018) wymaga planu i kopii; po retencji nie ma z czego liczyć.
-- Reszta bez zmian względem `*_abandoned_attack_verification.sql`.
create or replace function private.requeue_verification(p_attack uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  update public.attacks t set verification = 'pending', verified_result = null, verified_at = null
  -- porzucony atak na gracza po `failed` ma już ranking za przegraną; drugi raz by się zdublował
  where t.id = p_attack and t.verification in ('failed', 'pending')
    and (t.status = 'finished' or (t.status = 'abandoned'
      and (t.defender_id is null or t.verification = 'pending')))
    -- #484: plan i kopie po retencji znikają
    and t.orders <> '[]'::jsonb
    and (t.defender_id is null or (t.castle_snapshot is not null and t.defense_snapshot is not null));
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;
  insert into private.attack_verifications (attack_id) values (p_attack)
  on conflict (attack_id) do update set attempts = 0, leased_until = null, leased_by = null, last_error = null,
    not_before = now();
  update private.attack_verifications v set not_before = now() where v.attack_id = p_attack;
end;
$$;

create function private.purge_old_attack_data(p_limit integer default 5000)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_snapshots integer;
  v_attacks integer;
  v_scouts integer;
  v_waves integer;
begin
  if p_limit is null or p_limit < 1 then
    raise exception 'p_limit must be at least 1';
  end if;

  -- SNAPSHOT_DAYS = 30, SUSPECT_SNAPSHOT_DAYS = 90
  with doomed as (
    select a.id
    from public.attacks a
    where (a.castle_snapshot is not null or a.defense_snapshot is not null or a.orders <> '[]'::jsonb)
      and coalesce(a.finished_at, a.started_at) < now() - interval '30 days'
      and a.status <> 'started'
      and a.verification is distinct from 'pending'
      and (a.verification is null or a.verification not in ('mismatch', 'failed')
        or coalesce(a.finished_at, a.started_at) < now() - interval '90 days')
    order by coalesce(a.finished_at, a.started_at)
    limit p_limit
    for update skip locked
  )
  update public.attacks t set castle_snapshot = null, defense_snapshot = null, orders = '[]'::jsonb
  from doomed where t.id = doomed.id;
  get diagnostics v_snapshots = row_count;

  -- ATTACK_DAYS = 365
  with doomed as (
    select a.id
    from public.attacks a
    where coalesce(a.finished_at, a.started_at) < now() - interval '365 days'
      and a.status <> 'started'
      and a.verification is distinct from 'pending'
      and not exists (select 1 from private.castle_army_pending p where p.attack_id = a.id)
    order by coalesce(a.finished_at, a.started_at)
    limit p_limit
    for update skip locked
  )
  delete from public.attacks t using doomed where t.id = doomed.id;
  get diagnostics v_attacks = row_count;

  -- SCOUT_DAYS = 7
  with doomed as (
    select m.id from private.scout_missions m
    where m.ends_at < now() - interval '7 days'
    order by m.ends_at
    limit p_limit
    for update skip locked
  )
  delete from private.scout_missions t using doomed where t.id = doomed.id;
  get diagnostics v_scouts = row_count;

  -- WAVE_DAYS = 30
  with doomed as (
    select w.id from public.pve_wave_runs w
    where w.finished_at is not null and w.finished_at < now() - interval '30 days'
    order by w.finished_at
    limit p_limit
    for update skip locked
  )
  delete from public.pve_wave_runs t using doomed where t.id = doomed.id;
  get diagnostics v_waves = row_count;

  return jsonb_build_object('snapshots', v_snapshots, 'attacks', v_attacks, 'scouts', v_scouts,
    'waves', v_waves);
end;
$$;
revoke all on function private.purge_old_attack_data(integer) from public, anon, authenticated, service_role;
comment on function private.purge_old_attack_data(integer) is
  'Retencja (#484, ADR 0039): czyści kopie ataków po 30 dniach (mismatch/failed po 90), usuwa ataki po 365 dniach, zwiad po 7 i fale PvE po 30, w paczkach po p_limit. pg_cron co godzinę. Zwraca liczby wierszy.';

-- Historia obron (#328): powtórka tylko wtedy, gdy atak ma jeszcze plan i kopie (#484).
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
  select a.id, a.finished_at, a.result, a.attacker_army,
    a.orders <> '[]'::jsonb and a.castle_snapshot is not null and a.defense_snapshot is not null, p.nickname,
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
  'Historia obron (#328): 10 ostatnich zakończonych ataków na p_player ze skutkami (outcome_applied_at, #431) z nickiem napastnika, jego armią i przedziałem siły obrony jego zamku (#293); has_replay tylko z planem i kopiami (#484). Tylko dla service_role (Edge Function defense_history).';

revoke all on function public.defense_history(uuid) from public, anon, authenticated;
grant execute on function public.defense_history(uuid) to service_role;

-- Harmonogram: co godzinę o :41 (poza :00 i poza purge_inactive_guests o 03:23). Nazwa zadania w pg_cron
-- jest unikalna, więc stare zadanie o tej nazwie najpierw znika; migrację da się bezpiecznie powtórzyć.
create extension if not exists pg_cron with schema pg_catalog;
select cron.unschedule(jobid) from cron.job where jobname = 'purge_old_attack_data';
select cron.schedule('purge_old_attack_data', '41 * * * *', 'select private.purge_old_attack_data()');
