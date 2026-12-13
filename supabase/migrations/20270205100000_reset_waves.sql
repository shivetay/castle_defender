-- „Zacznij od nowa” zeruje też fale Oblężenia (ADR 0152; zmienia w ADR 0050 „nagrody za fale raz na konto”).
--
-- Dotąd reset kasował zamek (a z nim `castles.pve_rewarded`), ale `private.pve_progress` liczył dalej wygrane
-- przebiegi sprzed resetu, więc nowy zamek dostawał `wave_done` na falę 1. Teraz wygrane liczą się od ostatniego
-- resetu albo startu sezonu, licznik nagradzanych fal po samouczku się kasuje, a fala w toku przepada.
-- Limity bez zmian: przebiegi zostają, więc 10 startów na 10 minut i 5 nagrodzonych fal na dobę liczą się dalej,
-- a reset najwyżej raz na 10 minut. Nagrody przepadają razem z zamkiem przy kolejnym resecie.
-- pgTAP: `supabase/tests/database/castle_reset_test.sql`.

-- `greatest` pomija null: gracz bez resetu i bez sezonu ma całą historię.
create or replace function private.pve_progress(p_player uuid)
returns integer
language sql
stable
set search_path = ''
as $$
  select greatest(
    coalesce((select c.pve_rewarded::integer from public.castles c where c.player_id = p_player), 0),
    coalesce((select max(r.wave)::integer + 1 from public.pve_wave_runs r
      where r.player_id = p_player and r.status = 'won'
        and r.finished_at >= coalesce((select greatest(p.castle_reset_at, s.begun_at) from public.players p
          left join public.seasons s on s.number = p.castle_season where p.id = p_player), '-infinity'::timestamptz)), 0))
$$;
revoke all on function private.pve_progress(uuid) from public, anon, authenticated;
grant execute on function private.pve_progress(uuid) to service_role;

-- Jak w `20261214120000_season_castle_reset.sql`, plus licznik fal po samouczku i fala w toku.
create or replace function private.reset_castle_rows(p_player uuid)
returns timestamptz
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_reset timestamptz;
  v_seed bigint;
begin
  -- blokada wiersza gracza: ta sama kolejność co przy atakach i falach, dwa resety naraz idą po kolei
  select p.castle_reset_at into v_reset from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  -- RESET_INTERVAL = 10 minut
  if v_reset is not null and v_reset > now() - interval '10 minutes' then
    raise exception 'reset_rate_limited' using errcode = 'P0001';
  end if;
  -- atak w toku albo w weryfikacji (jak `target_busy`): jego łup i straty muszą trafić w stary zamek
  if exists (select 1 from public.attacks a
      where (a.attacker_id = p_player or a.defender_id = p_player)
        and (a.status = 'started' or (a.verification = 'pending' and a.outcome_applied_at is null))) then
    raise exception 'attack_in_progress' using errcode = 'P0001';
  end if;
  select c.map_seed into v_seed from public.castles c where c.player_id = p_player;
  delete from public.castles c where c.player_id = p_player;
  delete from public.defense_layouts d where d.player_id = p_player;
  delete from public.castle_loot_pending l where l.player_id = p_player;
  delete from private.castle_army_pending a where a.player_id = p_player;
  delete from private.scout_missions s where s.attacker_id = p_player;
  delete from private.pve_endless_progress e where e.player_id = p_player;
  update public.pve_wave_runs r set status = 'abandoned', finished_at = now()
  where r.player_id = p_player and r.status = 'started';
  update public.players p
  set castle_reset_at = now(), reset_map_seed = coalesce(v_seed, p.reset_map_seed), age = 0, bots_beaten = 0,
    season_seed = case when v_seed is null then p.season_seed end
  where p.id = p_player;
  return now();
end;
$$;
revoke all on function private.reset_castle_rows(uuid) from public, anon, authenticated;
grant execute on function private.reset_castle_rows(uuid) to service_role;
