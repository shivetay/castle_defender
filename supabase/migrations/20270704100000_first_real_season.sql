-- Nagrody Sezonu 1 idą za pierwszym nieanulowanym sezonem, a nie za numerem 1 (LEKCJE, L35).
--
-- `private.seasons_guard` nadaje numer max + 1 i liczy też anulowane sezony. Na produkcji numer 1 zużył anulowany sezon
-- próbny, więc prawdziwy Sezon 1 dostanie numer 2 i nikt nie dostałby Pioniera (odznaka i tytuł 101) ani Harcownika
-- (jednostka dziedzictwa Sezonu 1, #817).
--
-- - `private.season_ordinal(sezon)`: który to nieanulowany sezon z kolei. Późniejsze anulowanie nie zmienia wcześniejszych.
-- - `private.grant_season_rewards` jak w `20270518100000_player_titles.sql`; Pionier i `private.season_legacy_unit` biorą
--   ten numer. W `player_rewards.season` zostaje numer z tabeli `seasons`.
--
-- Bez zmian danych: żaden sezon nie był jeszcze rozliczony na produkcji. pgTAP: `supabase/tests/database/season_ordinal_test.sql`.

create function private.season_ordinal(p_season integer)
returns integer
language sql
stable
set search_path = ''
as $$
  select count(*)::integer from public.seasons s where s.number <= p_season and s.status <> 'cancelled'
$$;
comment on function private.season_ordinal(integer) is
  'Który to nieanulowany sezon z kolei (LEKCJE, L35). Nagrody Sezonu 1 sprawdzają to, a nie seasons.number.';
revoke all on function private.season_ordinal(integer) from public, anon, authenticated;

create or replace function private.grant_season_rewards(p_season integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  -- który to prawdziwy sezon: anulowane zużywają numer, ale się nie liczą
  v_ordinal integer := private.season_ordinal(p_season);
begin
  -- herb, odznaka ligi i trofeum sezonu: każdy z minimum udziału, liga po spadku za brak aktywności
  insert into public.player_rewards (player_id, season, kind, league)
  select r.player_id, p_season, k.kind, r.league
  from public.season_results r
  cross join (values ('crest'), ('league_badge'), ('trophy')) as k(kind)
  where r.season = p_season and r.eligible
  on conflict do nothing;

  -- tytuł: Złota (4) i Cesarska (5), obowiązuje do rozliczenia następnego sezonu
  insert into public.player_rewards (player_id, season, kind, league)
  select r.player_id, p_season, 'title', r.league
  from public.season_results r
  where r.season = p_season and r.eligible and r.league >= 4
  on conflict do nothing;

  -- jednostka dziedzictwa sezonu (#817): z minimum udziału, od ligi progowej sezonu, wariant według ligi
  insert into public.player_rewards (player_id, season, kind, league, unit)
  select r.player_id, p_season, 'legacy_unit', r.league, l.unit
  from public.season_results r
  cross join private.season_legacy_unit(v_ordinal) l
  where r.season = p_season and r.eligible and r.league >= l.min_league
  on conflict do nothing;

  -- zestawy portretu (#60, ADR 0157): z minimum udziału zestaw ligi po spadku i wszystkich niższych, na stałe
  insert into public.entitlements (player_id, kind, item, source)
  select r.player_id, 'portrait_set', l.item, 'league'
  from public.season_results r
  cross join lateral generate_series(0, r.league::integer) as l(item)
  where r.season = p_season and r.eligible
  on conflict do nothing;

  -- tytuły gracza (#1292, ADR 0208): z minimum udziału tytuł ligi po spadku i wszystkich niższych, na stałe
  insert into public.entitlements (player_id, kind, item, source)
  select r.player_id, 'player_title', l.item, 'league'
  from public.season_results r
  cross join lateral generate_series(0, r.league::integer) as l(item)
  where r.season = p_season and r.eligible
  on conflict do nothing;

  -- „Pionier”: uczestnicy Sezonu 1 z minimum udziału (odznaka i tytuł gracza 101, #1292)
  if v_ordinal = 1 then
    insert into public.player_rewards (player_id, season, kind)
    select r.player_id, p_season, 'pioneer'
    from public.season_results r
    where r.season = p_season and r.eligible
    on conflict do nothing;

    insert into public.entitlements (player_id, kind, item, source)
    select r.player_id, 'player_title', 101, 'league'
    from public.season_results r
    where r.season = p_season and r.eligible
    on conflict do nothing;
  end if;

  -- top 10 PvE w każdej epoce (remis: to samo miejsce, jak w `pve_ranking`), z zamkiem z tego sezonu
  insert into public.player_rewards (player_id, season, kind, age)
  select t.id, p_season, 'pve_top10', t.age
  from (
    select p.id, p.age, rank() over (partition by p.age order by p.pve_points desc) as place
    from public.players p
    join public.castles c on c.player_id = p.id
    where p.castle_season = p_season
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
      and p.pve_wins > 0 and p.pve_points > 0
  ) t
  where t.place <= 10
  on conflict do nothing;
end;
$$;
comment on function private.season_legacy_unit(integer) is
  'Jednostka dziedzictwa sezonu (#817, ADR 0113) według kolejności bez anulowanych (private.season_ordinal): pierwszy Harcownik (38) od Stalowej (3). Kolejne sezony dopisuje nowa migracja.';
