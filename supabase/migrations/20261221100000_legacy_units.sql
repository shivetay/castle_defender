-- Jednostki dziedzictwa (#817, ADR 0095, ADR 0097, ADR 0113): odblokowanie na serwerze.
--
-- - `public.player_rewards` dostaje rodzaj `legacy_unit` z jednostką (`unit`, rodzaj z UnitTypes) i ligą wariantu
--   (proporzec według ligi). Przyznaje go `private.grant_season_rewards` przy rozliczeniu sezonu graczom z minimum
--   udziału w lidze co najmniej progowej. Kolekcja zostaje na stałe (zerowanie zamków jej nie dotyka) i kasuje się
--   z kontem jak reszta nagród. Gracz zachowuje najlepszy wariant: klient bierze najwyższą ligę z wierszy danej
--   jednostki. Pisze tylko serwer, gracz czyta swoje wiersze (polityki z `*_league_rewards.sql`).
-- - `private.season_legacy_unit(sezon)`: jednostka dziedzictwa sezonu i najniższa liga, która ją dostaje. Ustala się
--   osobno dla każdego sezonu (ADR 0098) nową migracją. Sezon 1: Harcownik (HARCOWNIK = 38) od Stalowej (3),
--   czyli Stalowa, Złota i Cesarska (ADR 0113). Inne sezony: brak jednostki, nic się nie przyznaje.
--
-- Harcownika w grze, jego reguły w tabelach jednostek i `bad_army` przy nieodblokowanej jednostce dodaje osobna
-- migracja razem z jednostką (#817, PR B). Ta migracja niczego w symulacji nie zmienia. Odblokowanie za kampanię
-- botów (#556) dopisze własne przyznawanie do tej samej kolekcji. pgTAP: `supabase/tests/database/legacy_units_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Rodzaj `legacy_unit` w kolekcji
-- ---------------------------------------------------------------------------------------------

alter table public.player_rewards add column unit smallint check (unit >= 0);
comment on column public.player_rewards.unit is
  'Jednostka dziedzictwa (#817): rodzaj jednostki (UnitTypes.Unit) przy kind legacy_unit, inaczej null.';

alter table public.player_rewards drop constraint player_rewards_kind_check;
alter table public.player_rewards add constraint player_rewards_kind_check
  check (kind in ('crest', 'league_badge', 'pioneer', 'pve_top10', 'title', 'trophy', 'legacy_unit'));
alter table public.player_rewards drop constraint player_rewards_league_kind_check;
alter table public.player_rewards add constraint player_rewards_league_kind_check
  check ((kind in ('crest', 'league_badge', 'title', 'trophy', 'legacy_unit')) = (league is not null));
alter table public.player_rewards add constraint player_rewards_unit_kind_check
  check ((kind = 'legacy_unit') = (unit is not null));
comment on table public.player_rewards is
  'Nagrody za sezon (#641, ADR 0108; #822; #817): herb, odznaka ligi, Pionier, top 10 PvE epoki, tytuł, trofeum sezonu, jednostka dziedzictwa. league 0 Drewniana..5 Cesarska, age: epoka top 10 PvE, unit: jednostka dziedzictwa. Pisze tylko serwer przy rozliczeniu.';

-- ---------------------------------------------------------------------------------------------
-- Jednostka dziedzictwa sezonu
-- ---------------------------------------------------------------------------------------------

-- Jednostka dziedzictwa sezonu (UnitTypes.Unit) i najniższa liga, która ją dostaje (0 Drewniana..5 Cesarska).
-- Brak wiersza: sezon bez jednostki dziedzictwa.
create function private.season_legacy_unit(p_season integer)
returns table (unit smallint, min_league smallint)
language sql
immutable
set search_path = ''
as $$
  select v.unit, v.min_league
  from (values (1, 38::smallint, 3::smallint)) as v(season, unit, min_league)
  where v.season = p_season
$$;
comment on function private.season_legacy_unit(integer) is
  'Jednostka dziedzictwa sezonu (#817, ADR 0113): Sezon 1 Harcownik (38) od Stalowej (3). Kolejne sezony dopisuje nowa migracja.';
revoke all on function private.season_legacy_unit(integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Przyznawanie przy rozliczeniu
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261217100000_season_trophies.sql`, plus jednostka dziedzictwa sezonu od ligi progowej.
create or replace function private.grant_season_rewards(p_season integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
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
  cross join private.season_legacy_unit(p_season) l
  where r.season = p_season and r.eligible and r.league >= l.min_league
  on conflict do nothing;

  -- „Pionier”: uczestnicy Sezonu 1 z minimum udziału
  if p_season = 1 then
    insert into public.player_rewards (player_id, season, kind)
    select r.player_id, p_season, 'pioneer'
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
comment on function private.grant_season_rewards(integer) is
  'Nagrody za ligę (#641, ADR 0108; #822; #817): herb, odznaka, trofeum sezonu, tytuł (od Złotej), jednostka dziedzictwa (private.season_legacy_unit), Pionier (Sezon 1) z season_results z minimum udziału i top 10 PvE każdej epoki. Woła private.settle_season.';
revoke all on function private.grant_season_rewards(integer) from public, anon, authenticated;
