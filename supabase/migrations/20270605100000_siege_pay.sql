-- Opłata zaległego utrzymania machin na żądanie gracza (#1327, ADR 0227; utrzymanie: #535, ADR 0146).
--
-- Nieopłacone machiny (`castles.siege_unpaid`) stały do następnej doby, choć gracz miał już złoto. Teraz telefon
-- prosi o opłatę razem z zapisem zamku: `siege_pay = true` w tym samym UPDATE. Kwotę liczy serwer: jedna doba za
-- nieopłacone sztuki, które zamek jeszcze ma, po stawkach `private.siege_upkeep_rate`. Opłata idzie w całości albo
-- wcale (za mało złota: nic się nie zmienia), tą samą drogą co zwykłe naliczenie: złoto z zapisu, `loot_applied`,
-- `siege_upkeep_charged`, `siege_upkeep_paid` (pokrycie złota). Licznik doby `siege_upkeep_at` się nie przesuwa.
--
-- `siege_pay` to samo żądanie: wyzwalacz zawsze zapisuje false, więc prośba działa raz, a powtórzona po opłacie nie
-- ma już za co pobrać. Gracz może ustawić ją tylko we własnym zamku (polityka „castles: zapis własnego zamku”).

alter table public.castles add column siege_pay boolean not null default false;
comment on column public.castles.siege_pay is
  'Prośba gracza o opłatę nieopłaconych machin w tym zapisie (#1327); wyzwalacz castles_siege_upkeep zawsze ją zeruje.';
grant update (siege_pay) on public.castles to authenticated;

-- Koszt jednej doby za nieopłacone machiny `p_unpaid`, najwyżej tyle sztuk, ile zamek ma w `p_counts`.
create function private.siege_unpaid_cost(p_unpaid jsonb, p_counts jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(least((u.value #>> '{}')::bigint, coalesce((p_counts ->> u.key)::bigint, 0))
    * private.siege_upkeep_rate(u.key::integer)), 0)::bigint
  from jsonb_each(coalesce(p_unpaid, '{}'::jsonb)) u
$$;
revoke all on function private.siege_unpaid_cost(jsonb, jsonb) from public, anon, authenticated;
grant execute on function private.siege_unpaid_cost(jsonb, jsonb) to service_role;

-- Jak w `*_siege_upkeep.sql`, z opłatą na żądanie po zwykłym naliczeniu.
create or replace function private.castle_siege_upkeep()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_pay boolean := coalesce(new.siege_pay, false);
  v_days bigint;
  v_gold bigint;
  v_charge bigint := 0;
  v_cost bigint;
  r record;
begin
  new.siege_pay := false;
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
  v_pay := v_pay and old.siege_unpaid <> '{}'::jsonb;
  if v_days < 1 and not v_pay then
    return new;
  end if;
  v_gold := coalesce(private.json_int(new.data -> 'economy' -> 'amounts' -> 3, 0, 10000000), 0);
  if v_days >= 1 then
    new.siege_upkeep_at := old.siege_upkeep_at + make_interval(days => v_days::integer);
    select * into r from private.siege_accrue(private.siege_counts(old.data), v_gold, least(v_days, 7)::integer);
    new.siege_unpaid := r.unpaid;
    v_charge := r.charge;
  end if;
  -- opłata na żądanie (#1327): w całości albo wcale. Po nowej dobie dotyczy już tylko tego, co ona zostawiła
  if v_pay and new.siege_unpaid <> '{}'::jsonb then
    v_cost := private.siege_unpaid_cost(new.siege_unpaid, private.siege_counts(new.data));
    if v_cost <= v_gold - v_charge then
      new.siege_unpaid := '{}'::jsonb;
      v_charge := v_charge + v_cost;
    end if;
  end if;
  if v_charge > 0 then
    new.data := jsonb_set(new.data, '{economy,amounts,3}', to_jsonb(v_gold - v_charge));
    new.siege_upkeep_paid := old.siege_upkeep_paid + v_charge;
    new.siege_upkeep_charged := v_charge::integer;
    new.loot_applied[4] := coalesce(new.loot_applied[4], 0) - v_charge::integer;
  end if;
  return new;
end;
$$;
comment on function private.castle_siege_upkeep() is
  'Utrzymanie machin (#535, #1327): nalicza pełne doby przy zapisie gracza i opłaca zaległe machiny na jego prośbę (siege_pay); złoto zwraca w loot_applied.';
revoke all on function private.castle_siege_upkeep() from public, anon, authenticated;
