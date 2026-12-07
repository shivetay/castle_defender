-- Zerowanie zamków na start sezonu (#813, ADR 0107; rozszerza ADR 0050 i ADR 0095 pkt 6).
--
-- - `private.season_tick` po przetworzeniu startu sezonu (`begun_at`) woła co minutę `private.season_reset_castles`.
--   Zeruje zamek każdemu graczowi, którego `players.castle_season` nie jest bieżącym sezonem, o ile nie ma ataku
--   w toku albo w weryfikacji (warunek `attack_in_progress` z ADR 0050). Taki gracz dostaje zerowanie w kolejnym
--   ticku po końcu ataku.
-- - Zerowanie usuwa to samo co „Zacznij od nowa” (zamek, obrona, łup i armia w drodze, zwiad; znaczniki progresji
--   i podatek kasują wyzwalacze zamku), a do tego ranking PvE (`pve_points`, `pve_wins`, `private.pve_awards`),
--   licznik fal Oblężenia, boosty z reklam, bonus budowy ze sklepu i tarczę. Nieodebrane paczki z nagrodą wysłane
--   przed startem sezonu wygasają z chwilą startu. Zostają konto, nick, Elo, wyniki sezonów, historia ataków
--   i poczta bez nagród.
-- - `castle_reset_at` = `begun_at`: od startu sezonu liczą się pokrycie złota, budżet generałów i czas pierwszego
--   zapisu. Nagrody fal PvE liczą się od startu sezonu zamku (`private.pve_progress`).
-- - Seed: `players.season_seed` = pierwsze 31 bitów md5 z numeru sezonu i id gracza (0 → 1337). Nowy zamek musi
--   mieć seed z łańcucha `WorldSeed.first_playable(season_seed)`: sam `season_seed`, `next_candidate(season_seed,
--   1..31)` albo zapasowy 1337 (`map_seed_changed`). `private.hash2` liczy `PixelCanvas.hash2` z zawijaniem
--   64-bitowym jak w GDScript; te same wektory sprawdzają `tests/test_world_seed.gd` i pgTAP.
--   „Zacznij od nowa” po założeniu zamku kasuje `season_seed` i wraca do zasady „ten sam seed” z ADR 0050.
-- - Nowy gracz w trwającym sezonie dostaje `castle_season` od razu (wyzwalacz), więc jego zamek się nie zeruje.
-- - Gracz czeka na zerowanie (atak w toku przy starcie): nie zaczyna ataku i nikt go nie atakuje
--   (`season_reset_pending`).
--
-- Dane gracza: dwie kolumny w `players` (sezon zamku i seed sezonu), które gracz czyta tylko u siebie (RLS),
-- zmienia tylko serwer i które kasują się z kontem. pgTAP: `supabase/tests/database/season_castle_reset_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Kolumny gracza
-- ---------------------------------------------------------------------------------------------

alter table public.players
  add column castle_season integer check (castle_season is null or castle_season >= 1),
  add column season_seed bigint check (season_seed is null or season_seed between 1 and 2147483647);
comment on column public.players.castle_season is
  'Sezon, z którego jest zamek gracza (#813, ADR 0107); null: zamek sprzed sezonów. Pisze tylko serwer.';
comment on column public.players.season_seed is
  'Początek łańcucha seedów terenu po zerowaniu przez sezon (#813, ADR 0107); null: obowiązuje reset_map_seed. Pisze tylko serwer.';
-- gracz ma UPDATE tylko na `nickname` (grant kolumnowy z init_pvp_schema), więc tych kolumn nie zmieni

-- Bieżący sezon, w którym zamki są już wyzerowane (start przetworzony, przed rozliczeniem); null: brak.
create function private.castle_season_now()
returns integer
language sql
stable
set search_path = ''
as $$
  select s.number from public.seasons s where s.status = 'open' and s.begun_at is not null
$$;
revoke all on function private.castle_season_now() from public, anon, authenticated;

-- Nowe konto w trwającym sezonie: zamek od razu należy do tego sezonu (inaczej tick by go wyzerował).
create function private.players_castle_season()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.castle_season := private.castle_season_now();
  return new;
end;
$$;
revoke all on function private.players_castle_season() from public, anon, authenticated;

create trigger players_castle_season
  before insert on public.players
  for each row execute function private.players_castle_season();

-- ---------------------------------------------------------------------------------------------
-- Seed sezonu
-- ---------------------------------------------------------------------------------------------

-- Liczba całkowita zawinięta do 64 bitów ze znakiem (jak `int` w GDScript).
create function private.wrap64(p numeric)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select (case when m >= 9223372036854775808 then m - 18446744073709551616 else m end)::bigint
  from (select mod(mod(p, 18446744073709551616) + 18446744073709551616, 18446744073709551616) as m) t
$$;
revoke all on function private.wrap64(numeric) from public, anon, authenticated;

-- `PixelCanvas.hash2` (scripts/gfx/pixel_canvas.gd): mnożenia z zawijaniem 64-bitowym, przesunięcia arytmetyczne.
create function private.hash2(p_x bigint, p_y bigint, p_seed bigint)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  h bigint;
begin
  h := private.wrap64(p_x::numeric * 374761393 + p_y::numeric * 668265263 + p_seed::numeric * 982451653);
  h := private.wrap64((h # (h >> 13))::numeric * 1274126177);
  return (h # (h >> 16)) & 2147483647;
end;
$$;
revoke all on function private.hash2(bigint, bigint, bigint) from public, anon, authenticated;

-- `WorldSeed.next_candidate`: kolejny kandydat łańcucha (0x5eed5 = 388821, FALLBACK_SEED = 1337).
create function private.seed_candidate(p_first bigint, p_attempt integer)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case when v = 0 then 1337 else v end from (select private.hash2(p_first, p_attempt, 388821) as v) t
$$;
revoke all on function private.seed_candidate(bigint, integer) from public, anon, authenticated;

-- Seed sezonu gracza: pierwsze 31 bitów md5('<sezon>:<id gracza>'), 0 → 1337.
create function private.season_seed(p_season integer, p_player uuid)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case when v = 0 then 1337 else v end
  from (select (('x' || substr(md5(p_season::text || ':' || p_player::text), 1, 8))::bit(32)::bigint & 2147483647) as v) t
$$;
revoke all on function private.season_seed(integer, uuid) from public, anon, authenticated;

-- Czy `p_seed` może wyjść z `WorldSeed.first_playable(p_first)`: pierwszy, kandydaci 1..31 (MAX_ATTEMPTS = 32)
-- albo zapasowy.
create function private.season_seed_ok(p_first bigint, p_seed bigint)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_seed = p_first or p_seed = 1337
    or exists (select 1 from generate_series(1, 31) a where private.seed_candidate(p_first, a) = p_seed)
$$;
revoke all on function private.season_seed_ok(bigint, bigint) from public, anon, authenticated;

-- Nowy zamek: po zerowaniu przez sezon seed z łańcucha, po „Zacznij od nowa” ten sam co stary (ADR 0050).
create or replace function private.check_castle_reset_seed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_seed bigint;
  v_first bigint;
begin
  select p.reset_map_seed, p.season_seed into v_seed, v_first from public.players p where p.id = new.player_id;
  if v_first is not null then
    if not private.season_seed_ok(v_first, new.map_seed) then
      raise exception 'map_seed_changed' using errcode = 'PT422';
    end if;
  elsif v_seed is not null and new.map_seed <> v_seed then
    raise exception 'map_seed_changed' using errcode = 'PT422';
  end if;
  return new;
end;
$$;
revoke all on function private.check_castle_reset_seed() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- „Zacznij od nowa” (ADR 0050) z seedem sezonu
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261202120000_castle_reset.sql`, plus: reset zamku założonego po zerowaniu kasuje `season_seed`
-- (od teraz obowiązuje seed tego zamku). Bez zamku na serwerze łańcuch sezonu zostaje.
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
  update public.players p
  set castle_reset_at = now(), reset_map_seed = coalesce(v_seed, p.reset_map_seed), age = 0, bots_beaten = 0,
    season_seed = case when v_seed is null then p.season_seed end
  where p.id = p_player;
  return now();
end;
$$;
revoke all on function private.reset_castle_rows(uuid) from public, anon, authenticated;
grant execute on function private.reset_castle_rows(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zerowanie
-- ---------------------------------------------------------------------------------------------

-- Zeruje zamki graczy spoza sezonu `p_season` (bez ataku w toku). Zwraca liczbę wyzerowanych graczy.
create function private.season_reset_castles(p_season integer)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_begun timestamptz;
  v_ids uuid[];
begin
  select s.begun_at into v_begun from public.seasons s
  where s.number = p_season and s.status = 'open' and s.begun_at is not null;
  if not found then
    return 0;
  end if;
  -- blokada wierszy graczy w tej samej kolejności co reset zamku; gracz z atakiem w toku czeka na kolejny tick
  select coalesce(array_agg(x.id), '{}') into v_ids from (
    select p.id from public.players p
    where p.castle_season is distinct from p_season
      and not exists (select 1 from public.attacks a
        where (a.attacker_id = p.id or a.defender_id = p.id)
          and (a.status = 'started' or (a.verification = 'pending' and a.outcome_applied_at is null)))
    order by p.id
    for update of p
  ) x;
  if cardinality(v_ids) = 0 then
    return 0;
  end if;
  delete from public.castles c where c.player_id = any (v_ids);
  delete from public.defense_layouts d where d.player_id = any (v_ids);
  delete from public.castle_loot_pending l where l.player_id = any (v_ids);
  delete from private.castle_army_pending a where a.player_id = any (v_ids);
  delete from private.scout_missions s where s.attacker_id = any (v_ids);
  delete from private.pve_awards w where w.player_id = any (v_ids);
  delete from private.pve_endless_progress e where e.player_id = any (v_ids);
  delete from public.castle_boosts b where b.player_id = any (v_ids);
  delete from private.castle_build_bonus b where b.player_id = any (v_ids);
  delete from public.shields s where s.player_id = any (v_ids);
  -- paczki sprzed sezonu nie przechodzą na nowy zamek
  update public.mail_messages m set expires_at = v_begun
  where m.recipient_id = any (v_ids) and m.reward is not null and m.claimed_at is null
    and m.created_at < v_begun and m.expires_at > v_begun;
  update public.players p
  set castle_season = p_season, season_seed = private.season_seed(p_season, p.id), castle_reset_at = v_begun,
    age = 0, bots_beaten = 0, pve_points = 0, pve_wins = 0
  where p.id = any (v_ids);
  return cardinality(v_ids);
end;
$$;
revoke all on function private.season_reset_castles(integer) from public, anon, authenticated;

-- Jak w `20261214100000_seasons.sql`, plus zerowanie zamków od przetworzenia startu do rozliczenia.
create or replace function private.season_tick()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
begin
  select * into s from public.seasons x where x.status = 'open' for update;
  if not found or now() < s.starts_at then
    return;
  end if;
  if s.begun_at is null then
    if not exists (select 1 from public.seasons x where x.status = 'settled') then
      update public.players p set attack_rating = 1000, defense_rating = 1000, attack_games = 0, defense_games = 0
      where p.attack_rating <> 1000 or p.defense_rating <> 1000 or p.attack_games > 0 or p.defense_games > 0;
    end if;
    update public.seasons x set begun_at = now() where x.number = s.number;
  end if;
  -- także gracze, którzy przy starcie mieli atak w toku
  perform private.season_reset_castles(s.number);
  if now() >= s.ends_at then
    perform private.settle_season(s.number);
  end if;
end;
$$;
revoke all on function private.season_tick() from public, anon, authenticated;

-- Gracz czekający na zerowanie nie zaczyna ataku i nie jest celem: łup trafiłby w zamek, który zaraz zniknie.
create function private.attacks_season_reset_pending()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_season integer := private.castle_season_now();
begin
  if v_season is not null and exists (select 1 from public.players p
      where p.id in (new.attacker_id, new.defender_id) and p.castle_season is distinct from v_season) then
    raise exception 'season_reset_pending' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function private.attacks_season_reset_pending() from public, anon, authenticated;

create trigger attacks_season_reset_pending
  before insert on public.attacks
  for each row execute function private.attacks_season_reset_pending();

-- ---------------------------------------------------------------------------------------------
-- Nagrody fal PvE od startu sezonu zamku
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261125090000_pve_wave_results.sql`, ale wygrane fale liczą się od startu sezonu, z którego jest zamek
-- (przed sezonami cała historia).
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
        and r.finished_at >= coalesce((select s.begun_at from public.players p
          join public.seasons s on s.number = p.castle_season where p.id = p_player), '-infinity'::timestamptz)), 0))
$$;
revoke all on function private.pve_progress(uuid) from public, anon, authenticated;
grant execute on function private.pve_progress(uuid) to service_role;
