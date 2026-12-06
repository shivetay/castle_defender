-- Znaczniki progresji (#812, ADR 0095 pkt 10): dane do ustalenia długości sezonu. Serwer przy zapisie zamku
-- zapisuje pierwszy czas osiągnięcia epoki i poziomu Dworu, liczony od startu gracza. Do czasu sezonów (#639)
-- start to `coalesce(players.castle_reset_at, players.created_at)`.
--
-- - Wiersz to (gracz, rodzaj, wartość): `age` 1..3 to epoka II..IV z `private.castle_age`, `manor` 2..20 to poziom
--   Dworu. `elapsed_s` to sekundy od startu, `reached_at` to chwila, w której serwer pierwszy raz zobaczył ten próg.
-- - Pisze tylko wyzwalacz `castles_progress_marks` po zapisie zamku (AFTER, więc po strażnikach: zapis odrzucony
--   przez sanity nie zostawia znacznika). Gdy jeden zapis przeskakuje kilka progów (gra bez sieci), wszystkie
--   brakujące dostają ten sam czas.
-- - Zamki sprzed tej migracji: osiągnięte progi z `elapsed_s = null` (czas nieznany), pomijane w statystykach.
-- - Usunięcie zamku („Zacznij od nowa”, ADR 0050; później zerowanie na start sezonu) kasuje znaczniki gracza,
--   a usunięcie konta kasuje je kaskadowo z `players`.
-- - Gracz czyta tylko swoje wiersze (RLS) i niczego nie zmienia. Admin (`public.is_admin()`) czyta wszystkie
--   i woła `public.admin_progress_stats`: liczba graczy i percentyle czasu dla każdego progu, bez nicków i id;
--   grupa poniżej 5 graczy ma percentyle `null`.
--
-- Dane gracza: tylko znaczniki czasu postępu, bez danych osobowych. pgTAP:
-- `supabase/tests/database/progress_marks_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Tabela
-- ---------------------------------------------------------------------------------------------

create table public.progress_marks (
  player_id uuid not null references public.players (id) on delete cascade,
  kind text not null check (kind in ('age', 'manor')),
  value smallint not null,
  elapsed_s integer check (elapsed_s is null or elapsed_s >= 0),
  reached_at timestamptz not null default now(),
  primary key (player_id, kind, value),
  check ((kind = 'age' and value between 1 and 9) or (kind = 'manor' and value between 2 and 20))
);
comment on table public.progress_marks is
  'Znaczniki progresji (#812, ADR 0095): pierwszy czas epoki i poziomu Dworu od startu gracza. Pisze tylko serwer.';
comment on column public.progress_marks.elapsed_s is
  'Sekundy od coalesce(castle_reset_at, created_at) gracza; null = próg osiągnięty przed migracją (czas nieznany).';

alter table public.progress_marks enable row level security;

revoke all on public.progress_marks from public, anon, authenticated;
grant select on public.progress_marks to authenticated;
grant select, insert, update, delete on public.progress_marks to service_role;

create policy "progress_marks: odczyt własnych" on public.progress_marks
  for select to authenticated
  using ((select auth.uid()) = player_id);

create policy "progress_marks: odczyt admina" on public.progress_marks
  for select to authenticated
  using ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Poziom Dworu z zapisu
-- ---------------------------------------------------------------------------------------------

-- Poziom Dworu (rodzaj 5, najniższe id jak BuildGrid.manor_id) w zakresie 0..20, ten sam odczyt co w
-- `private.castle_age` (`*_age_four_balance.sql`).
create function private.castle_manor_level(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
      select least(greatest(private.json_int(x.e -> 2, -2147483648, 2147483647), 0), 20)
      from jsonb_array_elements(
          case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
        and private.json_int(x.e -> 1, 0, 2147483647) = 5
        and private.json_int(x.e -> 0, 1, 2147483647) is not null
        and private.json_int(x.e -> 2, -2147483648, 2147483647) is not null
      order by private.json_int(x.e -> 0, 1, 2147483647)
      limit 1), 0)::smallint
$$;
revoke all on function private.castle_manor_level(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Wyzwalacze
-- ---------------------------------------------------------------------------------------------

-- Dopisuje brakujące progi z zapisu. SECURITY DEFINER, bo gracz zapisuje zamek jako `authenticated`, a ta rola
-- nie pisze do `progress_marks`. Zmienia tylko wiersze właściciela zapisanego zamku (new.player_id).
create function private.record_progress_marks()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_start timestamptz;
  v_elapsed integer;
  v_manor smallint := private.castle_manor_level(new.data);
  v_age smallint := private.castle_age(new.data);
  v_manor_done smallint;
  v_age_done smallint;
begin
  if v_manor < 2 and v_age < 1 then
    return null;
  end if;
  select coalesce(max(m.value) filter (where m.kind = 'manor'), 1), coalesce(max(m.value) filter (where m.kind = 'age'), 0)
  into v_manor_done, v_age_done
  from public.progress_marks m where m.player_id = new.player_id;
  if v_manor <= v_manor_done and v_age <= v_age_done then
    return null;
  end if;
  select coalesce(p.castle_reset_at, p.created_at) into v_start from public.players p where p.id = new.player_id;
  v_elapsed := greatest(floor(extract(epoch from now() - v_start)), 0)::integer;
  insert into public.progress_marks (player_id, kind, value, elapsed_s)
  select new.player_id, 'manor', g::smallint, v_elapsed from generate_series(v_manor_done + 1, v_manor) g
  union all
  select new.player_id, 'age', g::smallint, v_elapsed from generate_series(v_age_done + 1, v_age) g
  on conflict do nothing;
  return null;
end;
$$;
revoke all on function private.record_progress_marks() from public, anon, authenticated;

create trigger castles_progress_marks
  after insert or update of data on public.castles
  for each row execute function private.record_progress_marks();

-- Usunięcie zamku (reset, później start sezonu) zaczyna wyścig od nowa.
create function private.clear_progress_marks()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.progress_marks m where m.player_id = old.player_id;
  return null;
end;
$$;
revoke all on function private.clear_progress_marks() from public, anon, authenticated;

create trigger castles_clear_progress_marks
  after delete on public.castles
  for each row execute function private.clear_progress_marks();

-- Zamki sprzed migracji: progi już osiągnięte, czas nieznany.
insert into public.progress_marks (player_id, kind, value, elapsed_s)
select c.player_id, 'manor', g::smallint, null::integer
from public.castles c, generate_series(2, private.castle_manor_level(c.data)) g
union all
select c.player_id, 'age', g::smallint, null::integer
from public.castles c, generate_series(1, private.castle_age(c.data)) g;

-- ---------------------------------------------------------------------------------------------
-- Statystyki dla panelu admina
-- ---------------------------------------------------------------------------------------------

-- Dla każdego progu: liczba graczy ze znanym czasem i percentyle 10/25/50/75/90 w sekundach od startu.
-- `p_since` bierze tylko graczy ze startem od tej chwili. MIN_GROUP = 5: mniejsza grupa ma percentyle null.
create function public.admin_progress_stats(p_since timestamptz default null)
returns table (
  kind text,
  value smallint,
  players bigint,
  p10_s integer,
  p25_s integer,
  p50_s integer,
  p75_s integer,
  p90_s integer
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  return query
  with s as (
    select m.kind, m.value, count(*)::bigint as n,
      percentile_disc(array[0.1, 0.25, 0.5, 0.75, 0.9]) within group (order by m.elapsed_s) as q
    from public.progress_marks m
    where m.elapsed_s is not null
      -- start gracza to reached_at − elapsed_s (bez złączenia z `players`, którego RLS pokazuje adminowi tylko jego konto)
      and (p_since is null or m.reached_at - make_interval(secs => m.elapsed_s) >= p_since - interval '1 second')
    group by m.kind, m.value
  )
  select s.kind, s.value, s.n,
    case when s.n >= 5 then s.q[1] end, case when s.n >= 5 then s.q[2] end, case when s.n >= 5 then s.q[3] end,
    case when s.n >= 5 then s.q[4] end, case when s.n >= 5 then s.q[5] end
  from s
  order by s.kind, s.value;
end;
$$;

comment on function public.admin_progress_stats(timestamptz) is
  'Znaczniki progresji (#812): liczba graczy i percentyle czasu do epoki i poziomu Dworu, bez nicków i id. Tylko admin.';
revoke all on function public.admin_progress_stats(timestamptz) from public, anon, authenticated;
grant execute on function public.admin_progress_stats(timestamptz) to authenticated;
