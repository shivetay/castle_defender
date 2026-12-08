-- Lista podejrzanych kont z powtarzających się niezgodności weryfikacji (#432, ADR 0122).
--
-- Worker weryfikacji (#284, boty #413) oznacza pojedynczy atak jako `mismatch`, gdy wynik z telefonu różni się
-- od przeliczonego przez serwer. `private.verification_health` pokazuje tylko łączne `mismatch_24h`; ta migracja
-- pokazuje, które konto regularnie zgłasza inne wyniki niż serwer.
--
-- - `private.suspicious_players_in(p_days)`: atakujący (`attacker_id`, nigdy obrońca) z liczbą `mismatch` (PvP
--   i boty osobno), zweryfikowanych ataków (`verified` + `mismatch`), odsetkiem, ostatnim `mismatch`, jego
--   `sim_version` i id 5 ostatnich ataków z `mismatch`. Okno liczy się od `verified_at`. Na listę trafia konto
--   z co najmniej 3 `mismatch` albo z co najmniej 20 % `mismatch` przy co najmniej 5 zweryfikowanych atakach.
--   Porzucony atak rozstrzygnięty przez serwer (ADR 0018) nie jest `mismatch` (`submit_verification` daje mu
--   `verified`), więc nie trafia do licznika.
-- - `private.suspicious_players`: to samo dla okna 7 dni, do SQL Editora (`docs/PO-WYDANIU.md`).
-- - `private.verification_by_version_in(p_days)`: `verified`, `mismatch`, `failed` i liczba kont z `mismatch`
--   według `sim_version`. Gdy jedna wersja ma dużo `mismatch` u wielu graczy, to błąd wydania, nie oszust.
-- - `public.admin_suspicious_players(p_days)` i `public.admin_verification_by_version(p_days)`: zakładka
--   „Podejrzane konta” w panelu admina, okno 7 albo 30 dni. Admin (JWT z `app_metadata.role = 'admin'`) nie ma
--   RLS do `public.attacks`, a nadanie kolumn weryfikacji `authenticated` pokazałoby oszustowi, który atak
--   wykryto. Dlatego RPC są SECURITY DEFINER, sprawdzają `public.is_admin()` przed odczytem i rzucają `forbidden`
--   (42501) każdemu innemu. EXECUTE ma tylko `authenticated`; `anon` nie.
--
-- Bez nowej tabeli i bez nowych danych: liczniki liczą się na żywo z `public.attacks`, nick czyta się
-- z `public.players` przy odczycie. Wiersze znikają razem z kontem (kaskada ataków). Bez automatycznego bana:
-- decyzja jest ręczna, jak w #284.
-- Testy: `supabase/tests/database/suspicious_players_test.sql`.

-- Szukanie po oknie weryfikacji (ataki zweryfikowane i z niezgodnością).
create index attacks_verified_at_idx on public.attacks (verified_at)
  where verification in ('verified', 'mismatch', 'failed');

create function private.suspicious_players_in(p_days integer)
returns table (
  player_id uuid,
  mismatch_pvp integer,
  mismatch_bot integer,
  verified integer,
  mismatch_percent integer,
  last_mismatch_at timestamptz,
  last_mismatch_sim_version integer,
  recent_mismatch_ids uuid[]
)
language sql
stable
set search_path = ''
as $$
  with w as (
    select t.id, t.attacker_id, t.defender_id, t.verification, t.verified_at, t.sim_version
    from public.attacks t
    where t.verification in ('verified', 'mismatch')
      and t.verified_at > now() - make_interval(days => p_days)
  ),
  s as (
    select w.attacker_id,
      count(*) filter (where w.verification = 'mismatch' and w.defender_id is not null)::integer as mismatch_pvp,
      count(*) filter (where w.verification = 'mismatch' and w.defender_id is null)::integer as mismatch_bot,
      count(*)::integer as verified
    from w
    group by w.attacker_id
  )
  select s.attacker_id, s.mismatch_pvp, s.mismatch_bot, s.verified,
    ((s.mismatch_pvp + s.mismatch_bot) * 100 / s.verified)::integer,
    last.verified_at, last.sim_version,
    array(select w.id from w where w.attacker_id = s.attacker_id and w.verification = 'mismatch'
      order by w.verified_at desc, w.id limit 5)
  from s
  cross join lateral (
    select w.verified_at, w.sim_version from w
    where w.attacker_id = s.attacker_id and w.verification = 'mismatch'
    order by w.verified_at desc, w.id
    limit 1
  ) last
  where s.mismatch_pvp + s.mismatch_bot >= 3
    or (s.verified >= 5 and (s.mismatch_pvp + s.mismatch_bot) * 100 >= s.verified * 20)
$$;
comment on function private.suspicious_players_in(integer) is
  'Podejrzane konta (#432, ADR 0122): atakujący z >= 3 mismatch albo >= 20 % mismatch przy >= 5 zweryfikowanych atakach w oknie p_days (od verified_at).';
revoke all on function private.suspicious_players_in(integer) from public, anon, authenticated, service_role;

create view private.suspicious_players
with (security_invoker = true)
as
select * from private.suspicious_players_in(7);
comment on view private.suspicious_players is
  'Podejrzane konta z ostatnich 7 dni (#432, ADR 0122). Tylko właścicielka (SQL Editor); bez kar, decyzja ręczna.';
revoke all on private.suspicious_players from public, anon, authenticated, service_role;

create function private.verification_by_version_in(p_days integer)
returns table (
  sim_version integer,
  verified integer,
  mismatch integer,
  failed integer,
  mismatch_players integer
)
language sql
stable
set search_path = ''
as $$
  select t.sim_version,
    count(*) filter (where t.verification in ('verified', 'mismatch'))::integer,
    count(*) filter (where t.verification = 'mismatch')::integer,
    count(*) filter (where t.verification = 'failed')::integer,
    count(distinct t.attacker_id) filter (where t.verification = 'mismatch')::integer
  from public.attacks t
  where t.verification in ('verified', 'mismatch', 'failed')
    and t.verified_at > now() - make_interval(days => p_days)
  group by t.sim_version
$$;
comment on function private.verification_by_version_in(integer) is
  'Wyniki workera według sim_version w oknie p_days (#432, ADR 0122): odróżnia błąd wydania od oszusta.';
revoke all on function private.verification_by_version_in(integer) from public, anon, authenticated, service_role;

-- ---- RPC panelu admina ----

create function public.admin_suspicious_players(p_days integer default 7)
returns table (
  player_id uuid,
  nickname text,
  mismatch_pvp integer,
  mismatch_bot integer,
  verified integer,
  mismatch_percent integer,
  last_mismatch_at timestamptz,
  last_mismatch_sim_version integer,
  recent_mismatch_ids uuid[]
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_days is null or p_days not in (7, 30) then
    raise exception 'invalid_window' using errcode = '22023';
  end if;
  return query
  select s.player_id, p.nickname, s.mismatch_pvp, s.mismatch_bot, s.verified, s.mismatch_percent,
    s.last_mismatch_at, s.last_mismatch_sim_version, s.recent_mismatch_ids
  from private.suspicious_players_in(p_days) s
  left join public.players p on p.id = s.player_id
  order by s.mismatch_pvp + s.mismatch_bot desc, s.mismatch_percent desc, s.last_mismatch_at desc, s.player_id;
end;
$$;
comment on function public.admin_suspicious_players(integer) is
  'Podejrzane konta (#432, ADR 0122) dla panelu admina: okno 7 albo 30 dni, nick, liczniki mismatch i id ostatnich ataków. Tylko admin.';
revoke all on function public.admin_suspicious_players(integer) from public, anon, authenticated;
grant execute on function public.admin_suspicious_players(integer) to authenticated;

create function public.admin_verification_by_version(p_days integer default 7)
returns table (
  sim_version integer,
  verified integer,
  mismatch integer,
  failed integer,
  mismatch_players integer
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_days is null or p_days not in (7, 30) then
    raise exception 'invalid_window' using errcode = '22023';
  end if;
  return query
  select v.sim_version, v.verified, v.mismatch, v.failed, v.mismatch_players
  from private.verification_by_version_in(p_days) v
  order by v.sim_version desc nulls last;
end;
$$;
comment on function public.admin_verification_by_version(integer) is
  'Wyniki weryfikacji według sim_version (#432, ADR 0122) dla panelu admina: okno 7 albo 30 dni. Tylko admin.';
revoke all on function public.admin_verification_by_version(integer) from public, anon, authenticated;
grant execute on function public.admin_verification_by_version(integer) to authenticated;
