-- Utrzymanie machin oblężniczych w złocie (#535, ADR 0045, ADR 0146).
--
-- Przy każdym zapisie zamku z telefonu serwer nalicza pełne doby (24 h zegara serwera) od ostatniego naliczenia,
-- najwyżej MAX_DAYS = 7 naraz (TYMCZASOWE; starsze przepadają), według machin z oddziałów poprzedniego zapisu
-- (także w garnizonie; zlecenia w kolejce nie płacą). Stawki: małe 1 złota na dobę (Taran 11, Kot 22, Balista 23,
-- Perriera 24, Wóz bojowy 36), duże 3 (Mangonela 25, Trebusz 26, Wieża oblężnicza 27, Taraśnica 33, Kolubryna 34,
-- Bombarda 35). W każdej dobie najpierw małe, potem duże, w obu grupach po numerze jednostki; saldo nie schodzi
-- poniżej 0. Opłatę serwer odejmuje z zapasu złota w zapisie i dopisuje do `loot_applied` (telefon ją dolicza, jak
-- stratę po najeździe), kwotę z tego zapisu podaje w `castles.siege_upkeep_charged` (telefon pokazuje ją osobnym
-- komunikatem, starszy klient jako stratę), a sumę trzyma w `castles.siege_upkeep_paid`, która pomniejsza
-- `private.gold_budget`.
-- Machiny nieopłacone w ostatniej naliczonej dobie (`castles.siege_unpaid`, {numer: sztuki}) nie idą do ataku:
-- wyzwalacz na `attacks` odrzuca plan błędem `army_siege_unpaid`. Bronią dalej, a nieopłacone liczą się najpierw
-- jako te z garnizonu.
--
-- Bez naliczeń wstecz: pierwszy zapis po migracji tylko ustawia `siege_upkeep_at`. Liczą tylko zapisy gracza
-- (serwer pisze zamek bez odpowiedzi do telefonu, więc opłaty by nie doliczył). Reset zamku kasuje wiersz razem
-- z licznikami.

alter table public.castles
  add column siege_upkeep_at timestamptz,
  add column siege_upkeep_paid bigint not null default 0 check (siege_upkeep_paid >= 0),
  add column siege_unpaid jsonb not null default '{}'::jsonb check (jsonb_typeof(siege_unpaid) = 'object'),
  add column siege_upkeep_charged integer not null default 0 check (siege_upkeep_charged >= 0);
comment on column public.castles.siege_upkeep_at is
  'Chwila ostatniego naliczenia utrzymania machin (#535, ADR 0146); pisze tylko wyzwalacz castles_siege_upkeep.';
comment on column public.castles.siege_upkeep_paid is
  'Złoto zapłacone za utrzymanie machin od początku liczenia zamku (#535); pomniejsza private.gold_budget.';
comment on column public.castles.siege_upkeep_charged is
  'Złoto odjęte za utrzymanie machin w tym zapisie (#535): telefon oddziela je od łupu w loot_applied (komunikat).';
comment on column public.castles.siege_unpaid is
  'Machiny nieopłacone w ostatniej naliczonej dobie, {numer jednostki: sztuki} (#535); nie idą do ataku.';

-- ---------------------------------------------------------------------------------------------
-- Stawki i naliczenie (SiegeUpkeep w telefonie)
-- ---------------------------------------------------------------------------------------------

-- Złoto na dobę za jedną machinę; 0 dla jednostek, które nie płacą.
create function private.siege_upkeep_rate(p_unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_unit in (11, 22, 23, 24, 36) then 1
    when p_unit in (25, 26, 27, 33, 34, 35) then 3 else 0 end
$$;

-- Machiny z oddziałów zapisu, {numer: sztuki}; zły wpis odpada.
create function private.siege_counts(p_data jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce(jsonb_object_agg(s.unit::text, s.n), '{}'::jsonb)
  from (
    select private.json_int(q -> 1, 0, private.unit_count() - 1)::integer as unit,
      sum(coalesce(private.json_int(q -> 2, 0, 10), 0)) as n
    from jsonb_array_elements(case when jsonb_typeof(p_data -> 'recruitment' -> 'squads') = 'array'
        then p_data -> 'recruitment' -> 'squads' else '[]'::jsonb end) q
    where jsonb_typeof(q) = 'array'
    group by 1
  ) s
  where s.unit is not null and private.siege_upkeep_rate(s.unit) > 0 and s.n > 0
$$;

-- Naliczenie `p_days` dób za machiny `p_counts` ze złota `p_gold`: opłata i nieopłacone w ostatniej dobie.
create function private.siege_accrue(p_counts jsonb, p_gold bigint, p_days integer, out charge bigint,
  out unpaid jsonb)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_gold bigint := greatest(coalesce(p_gold, 0), 0);
  v_units integer[];
  v_unit integer;
  v_n bigint;
  v_rate integer;
  v_pay bigint;
begin
  charge := 0;
  unpaid := '{}'::jsonb;
  -- najpierw małe, potem duże, w obu grupach po numerze jednostki
  select coalesce(array_agg(k.key::integer order by private.siege_upkeep_rate(k.key::integer), k.key::integer),
    '{}') into v_units
  from jsonb_each(coalesce(p_counts, '{}'::jsonb)) k;
  for d in 1 .. coalesce(p_days, 0) loop
    unpaid := '{}'::jsonb;
    foreach v_unit in array v_units loop
      v_n := (p_counts ->> v_unit::text)::bigint;
      v_rate := private.siege_upkeep_rate(v_unit);
      v_pay := least(v_n, v_gold / v_rate);
      v_gold := v_gold - v_pay * v_rate;
      charge := charge + v_pay * v_rate;
      if v_pay < v_n then
        unpaid := unpaid || jsonb_build_object(v_unit::text, v_n - v_pay);
      end if;
    end loop;
  end loop;
end;
$$;

revoke all on function private.siege_upkeep_rate(integer) from public, anon, authenticated;
revoke all on function private.siege_counts(jsonb) from public, anon, authenticated;
revoke all on function private.siege_accrue(jsonb, bigint, integer) from public, anon, authenticated;
grant execute on function private.siege_upkeep_rate(integer) to service_role;
grant execute on function private.siege_counts(jsonb) to service_role;
grant execute on function private.siege_accrue(jsonb, bigint, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis zamku: po bilansie i scaleniu łupu (`castles_resources` biegnie wcześniej, kolejność nazw)
-- ---------------------------------------------------------------------------------------------

create function private.castle_siege_upkeep()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_days bigint;
  v_gold bigint;
  r record;
begin
  if tg_op = 'INSERT' then
    new.siege_upkeep_at := now();
    new.siege_upkeep_paid := 0;
    new.siege_upkeep_charged := 0;
    new.siege_unpaid := '{}'::jsonb;
    return new;
  end if;
  new.siege_upkeep_at := old.siege_upkeep_at;
  new.siege_upkeep_paid := old.siege_upkeep_paid;
  new.siege_unpaid := old.siege_unpaid;
  new.siege_upkeep_charged := 0;
  if v_role not in ('authenticated', 'anon') or not (new.data ? 'economy') then
    return new;
  end if;
  -- pierwszy zapis po migracji: bez naliczeń wstecz
  if old.siege_upkeep_at is null then
    new.siege_upkeep_at := now();
    return new;
  end if;
  v_days := floor(extract(epoch from now() - old.siege_upkeep_at) / 86400);
  if v_days < 1 then
    return new;
  end if;
  new.siege_upkeep_at := old.siege_upkeep_at + make_interval(days => v_days::integer);
  v_gold := coalesce(private.json_int(new.data -> 'economy' -> 'amounts' -> 3, 0, 10000000), 0);
  select * into r from private.siege_accrue(private.siege_counts(old.data), v_gold, least(v_days, 7)::integer);
  new.siege_unpaid := r.unpaid;
  if r.charge > 0 then
    new.data := jsonb_set(new.data, '{economy,amounts,3}', to_jsonb(v_gold - r.charge));
    new.siege_upkeep_paid := old.siege_upkeep_paid + r.charge;
    new.siege_upkeep_charged := r.charge::integer;
    new.loot_applied[4] := coalesce(new.loot_applied[4], 0) - r.charge::integer;
  end if;
  return new;
end;
$$;
comment on function private.castle_siege_upkeep() is
  'Utrzymanie machin (#535, ADR 0146): nalicza pełne doby przy zapisie gracza, odejmuje złoto i zwraca je w loot_applied.';
revoke all on function private.castle_siege_upkeep() from public, anon, authenticated;

create trigger castles_siege_upkeep
  before insert or update on public.castles
  for each row execute function private.castle_siege_upkeep();

-- ---------------------------------------------------------------------------------------------
-- Pokrycie złota (jak w `*_building_limits.sql`, minus utrzymanie machin)
-- ---------------------------------------------------------------------------------------------

create or replace function private.gold_budget(p_player uuid, p_paid integer)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select 50 + 125
    -- Kupiecka (#107): dodatek do złota z fal PvE ponad PveWaves.REWARDS, tyle, ile naprawdę dał end_wave
    + coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(coalesce(a.loot[4], 0)) from public.attacks a
        where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player)), 0)
    -- sklep: oferta złota (kind 0, resource 3) i złoto z pakietu (kind 1, bundle[4]), #577
    + coalesce((select sum(case when c.kind = 1 then coalesce(c.bundle[4], 0)
          when c.resource = 3 then c.amount else 0 end) from public.shop_claims c
        where c.player_id = p_player and c.claimed_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(m.reward[4]) from public.mail_messages m
        where m.recipient_id = p_player and m.claimed_at >= private.castle_epoch(p_player)), 0)
    -- Poborca podatkowy (#372): złoto wypłacone ze skrzyni przez claim_tax; reset zamku kasuje wiersz
    -- zamku razem z sumą, więc liczy się od nowa
    + coalesce((select t.paid from public.castle_tax t where t.player_id = p_player), 0)
    -- Dar władcy (#49): złoto z odbiorów od początku liczenia zamku
    + coalesce((select sum(l.reward[4]) from public.login_reward_claims l
        where l.player_id = p_player and l.claimed_at >= private.castle_epoch(p_player)), 0)
    - 50 * coalesce(p_paid, 0)
    -- cena w złocie z odbioru oferty od początku liczenia: generał ze sklepu (#599) i oferta wozu kupca (#268)
    - coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.price_gold is not null
          and c.claimed_at >= private.castle_epoch(p_player)), 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- miejsca ponad limit budynków (#1025): BUILDING_SLOT_GOLD narastająco, zapisane przez wyzwalacz. Przy zapisie,
    -- który kupuje miejsce, wiersz zamku ma jeszcze stare `building_slots`, więc ten zapis budżet liczy bez nowego
    -- zakupu; cenę i tak wymusza bilans (`private.build_flow`: złoto musi zejść o cenę), a kolejny zapis widzi pełny koszt
    - coalesce((select private.building_slots_gold(c.building_slots) from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500 raz, stan zapisany przez wyzwalacz
    - 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    -- szybka bitwa (#260): QUICK_BATTLE_GOLD = 5 za każdy szybki atak (PvP i zamek-bot) i każdą szybką falę PvE
    -- od początku liczenia; po resecie zamku liczy się od nowa
    - 5 * (select count(*) from public.attacks a
        where a.attacker_id = p_player and a.quick and a.started_at >= private.castle_epoch(p_player))
    - 5 * (select count(*) from public.pve_wave_runs r
        where r.player_id = p_player and r.quick and r.started_at >= private.castle_epoch(p_player))
    -- utrzymanie machin (#535): suma opłat zapisana przez wyzwalacz castles_siege_upkeep
    - coalesce((select c.siege_upkeep_paid from public.castles c where c.player_id = p_player), 0)
$$;

-- ---------------------------------------------------------------------------------------------
-- Start ataku: nieopłacone machiny nie idą (begin_attack sprawdził już posiadanie bez garnizonu)
-- ---------------------------------------------------------------------------------------------

create function private.attacks_siege_unpaid()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_castle record;
  v_owned jsonb;
  v_want jsonb;
  k record;
begin
  if jsonb_typeof(new.attacker_army) <> 'array' then
    return new;
  end if;
  select c.data, c.siege_unpaid into v_castle from public.castles c where c.player_id = new.attacker_id;
  if v_castle.siege_unpaid is null or v_castle.siege_unpaid = '{}'::jsonb then
    return new;
  end if;
  v_owned := private.siege_counts(v_castle.data);
  select coalesce(jsonb_object_agg(s.unit::text, s.n), '{}'::jsonb) into v_want
  from (select private.json_int(e -> 0, 0, private.unit_count() - 1)::integer as unit,
      sum(coalesce(private.json_int(e -> 1, 0, 10), 0)) as n
    from jsonb_array_elements(new.attacker_army) e where jsonb_typeof(e) = 'array' group by 1) s
  where s.unit is not null;
  -- nieopłacone liczą się najpierw jako machiny z garnizonu: do ataku najwyżej posiadane minus nieopłacone
  for k in select x.key, x.value from jsonb_each(v_castle.siege_unpaid) x loop
    if coalesce((v_want ->> k.key)::bigint, 0) > 0 and coalesce((v_want ->> k.key)::bigint, 0)
        > coalesce((v_owned ->> k.key)::bigint, 0) - (k.value #>> '{}')::bigint then
      raise exception 'army_siege_unpaid' using errcode = 'P0001';
    end if;
  end loop;
  return new;
end;
$$;
comment on function private.attacks_siege_unpaid() is
  'Utrzymanie machin (#535, ADR 0146): plan ataku z machiną nieopłaconą w ostatniej dobie dostaje army_siege_unpaid.';
revoke all on function private.attacks_siege_unpaid() from public, anon, authenticated;

create trigger attacks_siege_unpaid
  before insert on public.attacks
  for each row execute function private.attacks_siege_unpaid();
