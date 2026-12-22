-- Użycie jednostek w panelu admina (zakładka „Jednostki”).
--
-- `public.admin_unit_usage(p_days)`: po jednym wierszu na każdy rodzaj jednostki (`UnitTypes.Unit`), także z zerami,
-- w oknie 7, 30 albo 90 dni:
-- - `owners`, `owned`: gracze, którzy mają jednostkę, i ile jej mają. To stan ostatniego zapisu zamków zapisanych
--   w oknie, bez historii; `castles` to liczba tych zamków (także bez armii), ta sama w każdym wierszu;
-- - `attacks`, `attackers`, `sent`: ataki rozpoczęte w oknie z tą jednostką, ich gracze i suma wysłanych jednostek;
--   `total_attacks` to wszystkie ataki w oknie, ta sama w każdym wierszu;
-- - `finished`, `wins`: z tych ataków zakończone z wynikiem i wygrane. Porzucony atak nie ma wyniku, więc liczy się
--   w `attacks`, a nie w odsetku wygranych.
-- Liczby to miejsca w oddziale, nie ludzie (ADR 0121). Nazwy jednostek zna panel; baza ma tylko numery.
--
-- SECURITY DEFINER jak `admin_active_players`: admin nie czyta cudzych zamków ani ataków, a grant dla `authenticated`
-- odsłoniłby je graczom. Funkcja sprawdza `public.is_admin()` przed odczytem; `anon` nie ma EXECUTE. Bez nowej tabeli
-- i bez nowych danych o graczu; wynik to same sumy, bez id i nicków.
-- Testy: `supabase/tests/database/admin_unit_usage_test.sql`.

create function public.admin_unit_usage(p_days integer default 30)
returns table (
  unit integer,
  owners integer,
  owned integer,
  castles integer,
  attacks integer,
  attackers integer,
  sent integer,
  finished integer,
  wins integer,
  total_attacks integer
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_since timestamptz;
begin
  if not coalesce((select public.is_admin()), false) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_days is null or p_days not in (7, 30, 90) then
    raise exception 'invalid_days' using errcode = '22023';
  end if;
  v_since := now() - make_interval(days => p_days);
  return query
  with castle as (
    select c.player_id, c.data -> 'recruitment' -> 'squads' as squads
    from public.castles c where c.updated_at > v_since
  ), squad as (
    -- zapis pisze telefon, więc zły wiersz pomijamy zamiast przerywać raport
    select c.player_id, private.json_int(s.value -> 1, 0, 32767) as kind, private.json_int(s.value -> 2, 1, 1000) as n
    from castle c
    cross join lateral jsonb_array_elements(
      case when jsonb_typeof(c.squads) = 'array' then c.squads else '[]'::jsonb end) s
  ), army as (
    select q.kind, count(distinct q.player_id) as owners, sum(q.n) as owned
    from squad q where q.n is not null group by q.kind
  ), attack as (
    select a.id, a.attacker_id, a.attacker_army,
      a.status = 'finished' and coalesce(jsonb_typeof(a.result -> 'won') = 'boolean', false) as done,
      coalesce(a.result -> 'won' = 'true'::jsonb, false) as won
    from public.attacks a where a.started_at > v_since
  ), sent_unit as (
    -- jeden wiersz na atak i rodzaj: kilka oddziałów tego samego rodzaju to nadal jeden atak
    select a.id, a.attacker_id, a.done, a.won, private.json_int(e.value -> 0, 0, 32767) as kind,
      sum(private.json_int(e.value -> 1, 1, 1000)) as n
    from attack a cross join lateral jsonb_array_elements(a.attacker_army) e
    group by a.id, a.attacker_id, a.done, a.won, 5
  ), used as (
    select s.kind, count(*) as attacks, count(distinct s.attacker_id) as attackers, sum(s.n) as sent,
      count(*) filter (where s.done) as finished, count(*) filter (where s.done and s.won) as wins
    from sent_unit s where s.n is not null group by s.kind
  )
  select k.kind, coalesce(m.owners, 0)::integer, coalesce(m.owned, 0)::integer,
    (select count(*) from castle)::integer,
    coalesce(u.attacks, 0)::integer, coalesce(u.attackers, 0)::integer, coalesce(u.sent, 0)::integer,
    coalesce(u.finished, 0)::integer, coalesce(u.wins, 0)::integer,
    (select count(*) from attack)::integer
  from generate_series(0, private.unit_count() - 1) as k(kind)
  left join army m on m.kind = k.kind
  left join used u on u.kind = k.kind
  order by k.kind;
end;
$$;
comment on function public.admin_unit_usage(integer) is
  'Użycie jednostek dla panelu admina: posiadacze, stan, ataki i wygrane na rodzaj w oknie 7, 30 albo 90 dni, bez graczy. Tylko admin.';
revoke all on function public.admin_unit_usage(integer) from public, anon, authenticated;
grant execute on function public.admin_unit_usage(integer) to authenticated;
