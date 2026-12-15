-- Ochrona nowego gracza: 24 h bez ataków innych graczy (#1124, #329, ADR 0166).
--
-- - Zaczyna się od pierwszego zapisu zamku przez gracza, raz na konto. Wiersz zostaje po resecie zamku i sezonu, więc
--   „Zacznij od nowa” niczego nie odnawia. Zamek założony przez serwer (bez `auth.uid()`) ochrony nie daje.
-- - Kończy się wcześniej po wygranej 5. fali samouczka, po starcie ataku na innego gracza (zamki-boty się nie liczą)
--   i gdy gracz z niej zrezygnuje, wyłączając samouczek (`end_newcomer_protection`).
-- - Chroni w doborze i zwiadzie (`private.match_candidates`) oraz przy starcie ataku (wyzwalacz na `attacks`, kod
--   `target_shielded`, który znają starsze wersje gry). Tarcza po przegranej obronie (`shields`) działa osobno.
-- - Klient może tylko skończyć własną ochronę: polityki przepuszczają wyłącznie `until` nie późniejsze niż teraz.
-- Gracze sprzed migracji ochrony nie dostają. Nowe dane gracza: chwila końca ochrony, znika z kontem.
-- pgTAP: `supabase/tests/database/newcomer_protection_test.sql`.

create table public.newcomer_protection (
  player_id uuid primary key references public.players (id) on delete cascade,
  until timestamptz not null
);
comment on table public.newcomer_protection is
  'Ochrona nowego gracza (ADR 0166): do `until` nikt go nie zaatakuje. Jeden wiersz na konto; klient może ją tylko skończyć.';

alter table public.newcomer_protection enable row level security;
revoke all on public.newcomer_protection from public, anon, authenticated, service_role;
grant select, insert (player_id, until), update (until) on public.newcomer_protection to authenticated;
grant select on public.newcomer_protection to service_role;

create policy "newcomer_protection: odczyt własnej" on public.newcomer_protection
  for select to authenticated
  using ((select auth.uid()) = player_id);
create policy "newcomer_protection: rezygnacja przed pierwszym zapisem" on public.newcomer_protection
  for insert to authenticated
  with check ((select auth.uid()) = player_id and until <= now());
create policy "newcomer_protection: rezygnacja" on public.newcomer_protection
  for update to authenticated
  using ((select auth.uid()) = player_id)
  with check ((select auth.uid()) = player_id and until <= now());

insert into public.newcomer_protection (player_id, until)
select p.id, now() from public.players p
where p.castle_reset_at is not null or exists (select 1 from public.castles c where c.player_id = p.id);

-- ---------------------------------------------------------------------------------------------
-- Początek i koniec ochrony
-- ---------------------------------------------------------------------------------------------

-- SECURITY DEFINER w wyzwalaczach, bo klient nie może ustawić `until` w przyszłości, a serwer nie ma prawa zapisu.
create function private.castles_newcomer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- NEWCOMER_HOURS = 24
  insert into public.newcomer_protection (player_id, until) values (new.player_id, now() + interval '24 hours')
  on conflict (player_id) do nothing;
  return null;
end;
$$;
comment on function private.castles_newcomer() is
  'Pierwszy zapis zamku przez gracza zaczyna 24 h ochrony, raz na konto (ADR 0166).';
revoke all on function private.castles_newcomer() from public, anon, authenticated, service_role;

create trigger castles_newcomer
  after insert on public.castles
  for each row
  when (auth.uid() = new.player_id)
  execute function private.castles_newcomer();

create function private.attacks_newcomer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Odwet (#41) omija ochronę jak tarczę: dotyczy tylko gracza, który sam zaatakował
  if new.revenge_of is null and exists (select 1 from public.newcomer_protection n
      where n.player_id = new.defender_id and n.until > now()) then
    raise exception 'target_shielded' using errcode = 'P0001';
  end if;
  update public.newcomer_protection n set until = now()
  where n.player_id = new.attacker_id and n.until > now();
  return new;
end;
$$;
comment on function private.attacks_newcomer() is
  'Start ataku na gracza: cel z ochroną nowego gracza odpada, a atakujący traci swoją (ADR 0166).';
revoke all on function private.attacks_newcomer() from public, anon, authenticated, service_role;

create trigger attacks_newcomer
  before insert on public.attacks
  for each row
  when (new.defender_id is not null)
  execute function private.attacks_newcomer();

create function private.pve_wave_runs_newcomer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.newcomer_protection n set until = now()
  where n.player_id = new.player_id and n.until > now();
  return null;
end;
$$;
comment on function private.pve_wave_runs_newcomer() is
  'Wygrana ostatnia fala samouczka kończy ochronę nowego gracza (ADR 0166).';
revoke all on function private.pve_wave_runs_newcomer() from public, anon, authenticated, service_role;

-- fale od 0: PveWaves.COUNT = 5, więc ostatnia fala samouczka to 4
create trigger pve_wave_runs_newcomer
  after update of status on public.pve_wave_runs
  for each row
  when (new.status = 'won' and old.status is distinct from new.status and new.wave >= 4)
  execute function private.pve_wave_runs_newcomer();

-- ---------------------------------------------------------------------------------------------
-- RPC gry
-- ---------------------------------------------------------------------------------------------

create function public.newcomer_protection_left()
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(
    (select greatest(0, ceil(extract(epoch from n.until - now())))::integer
      from public.newcomer_protection n where n.player_id = (select auth.uid())),
    -- bez wiersza i bez zamku ochrona dopiero się zacznie
    case when exists (select 1 from public.castles c where c.player_id = (select auth.uid())) then 0 else 86400 end)
$$;
comment on function public.newcomer_protection_left() is
  'Ile sekund ochrony nowego gracza zostało wołającemu (ADR 0166); przed pierwszym zapisem zamku pełne 24 h.';
revoke all on function public.newcomer_protection_left() from public, anon, authenticated, service_role;
grant execute on function public.newcomer_protection_left() to authenticated;

create function public.end_newcomer_protection()
returns void
language sql
volatile
security invoker
set search_path = ''
as $$
  insert into public.newcomer_protection as n (player_id, until) values ((select auth.uid()), now())
  on conflict (player_id) do update set until = least(n.until, excluded.until)
$$;
comment on function public.end_newcomer_protection() is
  'Gracz wyłączył samouczek i rezygnuje z ochrony (ADR 0166). Także przed pierwszym zapisem zamku; nieodwracalne.';
revoke all on function public.end_newcomer_protection() from public, anon, authenticated, service_role;
grant execute on function public.end_newcomer_protection() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Dobór: jak w `20270206100000_match_nearest_elo.sql`, plus ochrona nowego gracza
-- ---------------------------------------------------------------------------------------------

create or replace function private.match_candidates(p_attacker uuid)
returns table (id uuid, gap integer)
language sql
stable
set search_path = ''
as $$
  select p.id, abs(p.defense_rating - me.attack_rating)
  from public.players me
  join public.players p on p.age = me.age and p.id <> me.id
  join public.castles c on c.player_id = p.id
  where me.id = p_attacker
    and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
    and not exists (
      select 1 from public.shields s where s.player_id = p.id and s.until > now()
    )
    -- ADR 0166: nowy gracz w ochronie nie jest celem
    and not exists (
      select 1 from public.newcomer_protection n where n.player_id = p.id and n.until > now()
    )
    -- #284: cel z atakiem w weryfikacji (enforce) czeka, aż wejdą skutki tamtego ataku
    and not exists (
      select 1 from public.attacks a
      where a.defender_id = p.id and a.verification = 'pending' and a.outcome_applied_at is null
    )
    and not exists (
      select 1 from public.attacks a
      where a.attacker_id = p_attacker and a.defender_id = p.id
        and a.started_at > now() - interval '24 hours'
    )
$$;
comment on function private.match_candidates(uuid) is
  'Dostępne cele doboru (#24, ADR 0154): gracze z tej samej epoki (#383) z nazwanym zamkiem, bez tarczy, bez ochrony nowego gracza (ADR 0166), bez ataku w weryfikacji (#284) i bez ataku od p_attacker w 24 h; gap = |Elo obrony celu − Elo ataku p_attacker| (#811). Wspólne dla match_targets i begin_attack.';
revoke all on function private.match_candidates(uuid) from public, anon, authenticated;
grant execute on function private.match_candidates(uuid) to service_role;
