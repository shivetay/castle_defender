-- #1037 (spec #1035, ADR 0148): podatek Poborcy. Gracz ustawia stawkę 0 / +5 / +10% (TAX_PERCENTS = [0, 5, 10]) złota
-- Poborcy podatkowego (nie Kopalni złota). Każdy punkt procentowy to −1 punkt morale załogi na start bitwy obrony
-- (TAX_MORALE_PER_PERCENT = 1, BattleConfig.tax_morale). Liczby TYMCZASOWE.
--
-- Decyzje właścicielki (#1035, „Ustalenia” Q10–Q13):
-- - stawkę trzyma serwer (`public.castle_tax.tax_percent`), a zmienia ją tylko Edge Function `tax_set`
--   (`public.set_tax_percent`, rola service_role, id gracza z tokenu); kolejna zmiana najwcześniej TAX_COOLDOWN_S =
--   86400 s (24 h) po poprzedniej, według zegara serwera;
-- - zmiana stawki zamyka okres jak zmiana epoki (ADR 0090): pełne doby idą do skrzyni po starej stawce, niepełna doba
--   przepada, a zegar rusza od nowa po nowej stawce;
-- - złoto Poborcy za okres: pełne doby × stawka epoki × (100 + podatek) setnych złotego. Wypłata i zamknięcie okresu
--   biorą z tego całe złote w dół, a resztę (0..99 setnych) przenoszą do następnego rachunku (`tax_cents`), więc
--   gracz, który odbiera skrzynię codziennie, dostaje tyle samo co ten, który odbiera raz na tydzień. Bez podatku
--   rachunek jest dokładnie taki jak dotąd (reszta zawsze 0);
-- - obrona bierze stawkę z kopii serwera: wyzwalacz `attacks_tax` przy starcie ataku wpisuje do kopii zamku obrońcy
--   (`attacks.castle_snapshot`) klucz `tax_percent` ze skrzyni na serwerze (0, gdy Poborcy nie ma: zegar stoi).
--   Wartość z zapisu telefonu zawsze się nadpisuje, a atakujący nie ma na nią wpływu. Kopia idzie dalej tą samą drogą
--   co zamek: `launch_attack`, `attack_replay` i job weryfikacji (`private.claim_verification`), więc bitwa
--   u atakującego, powtórka u obrońcy i worker liczą z tej samej stawki. Zmiana stawki w trakcie ataku nic nie zmienia.
--
-- Nowe dane to stan budynku zamku (stawka, chwila ostatniej zmiany, reszta setnych złotego), bez danych osobowych;
-- kasują się z zamkiem (`on delete cascade`). Tabelę dalej pisze tylko wyzwalacz `castles_tax` (SECURITY DEFINER),
-- `public.claim_tax` i `public.set_tax_percent` (service_role); gracz czyta własny wiersz (RLS bez zmian).
--
-- Antycheat: telefon nie zmieni stawki bez Edge Function (gracz nie pisze `castle_tax`), nie ominie 24 h (zegar
-- serwera) i nie poda stawki obrony (kopia z serwera). Przełączenie tuż przed atakiem nie pomaga: cooldown 24 h,
-- a atak bierze stawkę z chwili startu. Złoto podatku wchodzi do `castle_tax.paid`, a więc do pokrycia złota
-- (`private.gold_budget`), jak dotąd; zapis z większym złotem kończy się `gold_unbacked`.
--
-- Zgodność: `tax_status` dostaje nowe kolumny (drop + create, bo zmienia się typ wyniku); stare kolumny znaczą to samo,
-- więc starszy klient czyta je jak dotąd. Starszy klient i starszy pack weryfikacji nie znają klucza `tax_percent`
-- i liczą bitwę bez kary morale: wynik zgadza się z weryfikacją tej samej wersji (ADR 0008), a obrońca wychodzi na
-- tym lepiej, nie atakujący. Bitwa z karą to nowy `sim_version` (wydanie z #1037). Migrację wgrywa CI („Wdrożenie
-- Supabase”, ADR 0124) PRZED wydaniem klienta z #1037.
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie. Liczby pilnują testy gry
-- (`tests/test_tax_rate.gd`) po znacznikach, a pgTAP `supabase/tests/database/tax_rate_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Skrzynia: stawka podatku
-- ---------------------------------------------------------------------------------------------
alter table public.castle_tax
  -- podatek Poborcy w punktach procentowych (TAX_PERCENTS = [0, 5, 10])
  add column tax_percent smallint not null default 0 check (tax_percent in (0, 5, 10)),
  -- chwila ostatniej zmiany stawki (null: nigdy), od niej liczy się TAX_COOLDOWN_S
  add column tax_changed_at timestamptz,
  -- reszta złota Poborcy w setnych złotego (0..99), przenoszona do następnego rachunku
  add column tax_cents smallint not null default 0 check (tax_cents between 0 and 99);
comment on table public.castle_tax is
  'Skrzynia złota: Poborca podatkowy (#372, ADR 0090) z podatkiem (#1037) i Kopalnia złota (#1036, ADR 0148). Pisze tylko wyzwalacz castles_tax, public.claim_tax i public.set_tax_percent; gracz czyta własny wiersz.';
revoke all on public.castle_tax from anon, authenticated;
grant select on public.castle_tax to authenticated;
grant select, insert, update, delete on public.castle_tax to service_role;

-- Złoto Poborcy w setnych złotego za `p_days` pełnych dób w epoce `p_age` z podatkiem `p_percent`
-- (TaxCollector.gold_cents): doby × (epoka + 1) × (100 + podatek).
create function private.tax_gold_cents(p_days integer, p_age integer, p_percent integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(coalesce(p_days, 0), 0) * private.tax_rate(p_age) * (100 + coalesce(p_percent, 0))
$$;
revoke all on function private.tax_gold_cents(integer, integer, integer) from public, anon, authenticated;
grant execute on function private.tax_gold_cents(integer, integer, integer) to service_role;

-- Po zapisie zamku: jak w `*_gold_mine.sql`, a zamknięcie okresu Poborcy (zmiana epoki, wyburzenie) liczy złoto
-- z podatkiem bieżącego okresu i przenosi resztę setnych (`tax_cents`).
create or replace function private.track_castle_tax()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_has boolean := exists (select 1 from private.castle_levels(new.data) b where b.kind = 47 and b.level >= 1);
  v_age smallint := private.castle_age(new.data);
  v_mine smallint := least(coalesce((select max(b.level) from private.castle_levels(new.data) b
    where b.kind = 53 and b.level >= 1), 0), 15);
  t public.castle_tax%rowtype;
  v_open integer;
  v_cents integer;
begin
  select * into t from public.castle_tax c where c.player_id = new.player_id for update;
  if not found then
    if v_has or v_mine >= 1 then
      insert into public.castle_tax (player_id, since, age, mine_since, mine_level)
      values (new.player_id, case when v_has then now() end, v_age, case when v_mine >= 1 then now() end, v_mine);
    end if;
    return null;
  end if;
  if t.since is not null and (not v_has or v_age <> t.age) then
    v_open := private.tax_open_days(t.since, t.banked_days, now());
    v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent);
    t.banked_days := t.banked_days + v_open;
    t.banked_gold := t.banked_gold + v_cents / 100;
    t.tax_cents := v_cents % 100;
    t.since := null;
  end if;
  if v_has and t.since is null then
    t.since := now();
    t.age := v_age;
  end if;
  if t.mine_since is not null and v_mine <> t.mine_level then
    v_open := private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, now());
    t.mine_banked_s := t.mine_banked_s + v_open * private.mine_cycle_s(t.mine_level);
    t.mine_banked_gold := t.mine_banked_gold + v_open * private.mine_gold(t.mine_level);
    t.mine_since := null;
  end if;
  if t.mine_since is null then
    t.mine_level := v_mine;
    if v_mine >= 1 then
      t.mine_since := now();
    end if;
  end if;
  update public.castle_tax c set since = t.since, age = t.age, banked_days = t.banked_days,
    banked_gold = t.banked_gold, tax_cents = t.tax_cents, mine_since = t.mine_since, mine_level = t.mine_level,
    mine_banked_s = t.mine_banked_s, mine_banked_gold = t.mine_banked_gold, updated_at = now()
  where c.player_id = new.player_id
    and (c.since, c.age, c.banked_days, c.banked_gold, c.tax_cents, c.mine_since, c.mine_level, c.mine_banked_s,
        c.mine_banked_gold)
      is distinct from (t.since, t.age, t.banked_days, t.banked_gold, t.tax_cents, t.mine_since, t.mine_level,
        t.mine_banked_s, t.mine_banked_gold);
  return null;
end;
$$;
revoke all on function private.track_castle_tax() from public, anon, authenticated;

-- Stan własnej skrzyni (REST RPC z telefonu). Kolumny jak w `*_gold_mine.sql` (złoto Poborcy już z podatkiem i resztą
-- setnych; `rate` to dalej stawka epoki bez podatku), a za nimi podatek: stawka w punktach procentowych i sekundy do
-- chwili, od której wolno ją zmienić (null: można już teraz). Zmienia się typ wyniku, więc drop + create.
drop function public.tax_status();
create function public.tax_status()
returns table (
  gold integer,
  days integer,
  cap_days integer,
  rate integer,
  next_in_s integer,
  server_now timestamptz,
  mine_gold integer,
  mine_rate integer,
  mine_next_in_s integer,
  tax_percent integer,
  tax_change_in_s integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  -- rachunek jak private.tax_rate, private.tax_open_days, private.tax_gold_cents, private.mine_cycle_s,
  -- private.mine_gold i private.mine_open_cycles, wpisany wprost: rola `authenticated` nie ma dostępu do schematu
  -- private; TAX_COOLDOWN_S = 86400
  select t.banked_gold + (t.tax_cents + o.open * (t.age + 1) * (100 + t.tax_percent)) / 100,
    t.banked_days + o.open,
    7,
    t.age + 1,
    case when t.since is null or t.banked_days + o.open >= 7 then null
      else (86400 - floor(extract(epoch from (now() - t.since)))::bigint % 86400)::integer end,
    now(),
    t.mine_banked_gold + m.open * m.gold,
    case when t.mine_since is null then 0 else m.gold end,
    case when t.mine_since is null or m.cycle = 0 or m.open >= m.room then null
      else (m.cycle - floor(extract(epoch from (now() - t.mine_since)))::bigint % m.cycle)::integer end,
    -- bez gotowego Poborcy stawka nie działa (jak w private.attacks_tax): Statystyki i fale PvE bez kary
    case when t.since is null then 0 else t.tax_percent::integer end,
    case when t.tax_changed_at is null or now() >= t.tax_changed_at + interval '86400 seconds' then null
      else ceil(extract(epoch from (t.tax_changed_at + interval '86400 seconds' - now())))::integer end
  from public.castle_tax t
  cross join lateral (select case when t.since is null or now() <= t.since then 0
    else least(floor(extract(epoch from (now() - t.since)) / 86400)::integer, greatest(7 - t.banked_days, 0))
    end as open) o
  cross join lateral (select c.cycle, c.gold, c.room,
      case when t.mine_since is null or c.cycle = 0 or now() <= t.mine_since then 0
        else least(floor(extract(epoch from (now() - t.mine_since)) / c.cycle)::integer, c.room) end as open
    from (select k.cycle, k.gold, case when k.cycle = 0 then 0 else greatest(604800 - t.mine_banked_s, 0) / k.cycle end as room
      from (select case when t.mine_level < 1 then 0 when t.mine_level = 1 then 86400 when t.mine_level = 2 then 57600
          else 28800 end as cycle,
        case when t.mine_level < 1 then 0 else 2 + greatest(t.mine_level - 3, 0) end as gold) k) c) m
  where t.player_id = (select auth.uid())
$$;
comment on function public.tax_status() is
  'Skrzynia złota (#372, #1036, #1037): złoto Poborcy podatkowego (z podatkiem) i Kopalni złota do odebrania według zegara serwera, stawka podatku i czas do jej zmiany. Gracz widzi tylko swoją (RLS).';
revoke all on function public.tax_status() from public, anon, authenticated;
grant execute on function public.tax_status() to authenticated;

-- Odbiór skrzyni jak w `*_gold_mine.sql`; złoto Poborcy bieżącego okresu z podatkiem, reszta setnych zostaje.
create or replace function public.claim_tax(p_player uuid)
returns table (
  gold integer,
  days integer,
  claimed_at timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  t public.castle_tax%rowtype;
  v_at timestamptz := now();
  v_full integer;
  v_open integer;
  v_cents integer;
  v_gold integer;
  v_cycle integer;
  v_mine_full integer;
  v_mine_gold integer;
begin
  -- jeden odbiór naraz na gracza: blokada wiersza gracza (jak claim_mail)
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select * into t from public.castle_tax c where c.player_id = p_player for update;
  if not found then
    raise exception 'tax_empty' using errcode = 'P0001';
  end if;
  v_full := case when t.since is null or v_at <= t.since then 0
    else floor(extract(epoch from (v_at - t.since)) / 86400)::integer end;
  v_open := least(v_full, greatest(7 - t.banked_days, 0));
  v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent);
  v_gold := t.banked_gold + v_cents / 100;
  v_cycle := private.mine_cycle_s(t.mine_level);
  v_mine_full := case when t.mine_since is null or v_cycle = 0 or v_at <= t.mine_since then 0
    else floor(extract(epoch from (v_at - t.mine_since)) / v_cycle)::integer end;
  v_mine_gold := t.mine_banked_gold
    + private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, v_at) * private.mine_gold(t.mine_level);
  if v_gold + v_mine_gold <= 0 then
    raise exception 'tax_empty' using errcode = 'P0001';
  end if;
  update public.castle_tax c set banked_days = 0, banked_gold = 0, tax_cents = v_cents % 100,
    since = case when c.since is null then null else c.since + make_interval(days => v_full) end,
    mine_banked_s = 0, mine_banked_gold = 0,
    mine_since = case when c.mine_since is null then null else c.mine_since + make_interval(secs => v_mine_full * v_cycle) end,
    paid = c.paid + v_gold + v_mine_gold, updated_at = v_at
  where c.player_id = p_player;
  perform private.add_loot_pending(p_player, array[0, 0, 0, v_gold + v_mine_gold]::bigint[]);
  return query select v_gold + v_mine_gold, t.banked_days + v_open, v_at;
end;
$$;
comment on function public.claim_tax(uuid) is
  'Odbiór skrzyni złota (#372, #1036, #1037): złoto Poborcy podatkowego (z podatkiem) i Kopalni złota do castle_loot_pending. Tylko dla service_role (Edge Function tax_claim).';
revoke all on function public.claim_tax(uuid) from public, anon, authenticated;
grant execute on function public.claim_tax(uuid) to service_role;

-- Zmiana podatku (Edge Function `tax_set`, rola service_role; id gracza wyłącznie z tokenu). Stawka spoza
-- TAX_PERCENTS: `bad_tax_percent`; zamek bez gotowego Poborcy (zegar stoi): `no_tax_collector`; ta sama stawka:
-- `tax_unchanged`; przed upływem TAX_COOLDOWN_S od poprzedniej zmiany: `tax_cooldown`. Zmiana zamyka okres: pełne doby
-- do skrzyni po starej stawce (w granicy 7 dób), niepełna doba przepada, zegar od teraz po nowej stawce.
create function public.set_tax_percent(p_player uuid, p_percent integer)
returns table (
  tax_percent integer,
  changed_at timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  t public.castle_tax%rowtype;
  v_at timestamptz := now();
  v_open integer;
  v_cents integer;
begin
  if p_percent is null or p_percent not in (0, 5, 10) then
    raise exception 'bad_tax_percent' using errcode = 'P0001';
  end if;
  -- jedna zmiana naraz na gracza i bez wyścigu z odbiorem skrzyni: blokada wiersza gracza (jak claim_tax)
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select * into t from public.castle_tax c where c.player_id = p_player for update;
  if not found or t.since is null then
    raise exception 'no_tax_collector' using errcode = 'P0001';
  end if;
  if t.tax_percent = p_percent then
    raise exception 'tax_unchanged' using errcode = 'P0001';
  end if;
  if t.tax_changed_at is not null and v_at < t.tax_changed_at + interval '86400 seconds' then
    raise exception 'tax_cooldown' using errcode = 'P0001';
  end if;
  v_open := private.tax_open_days(t.since, t.banked_days, v_at);
  v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent);
  update public.castle_tax c set banked_days = c.banked_days + v_open, banked_gold = c.banked_gold + v_cents / 100,
    tax_cents = v_cents % 100, since = v_at, tax_percent = p_percent, tax_changed_at = v_at, updated_at = v_at
  where c.player_id = p_player;
  return query select p_percent, v_at;
end;
$$;
comment on function public.set_tax_percent(uuid, integer) is
  'Podatek Poborcy (#1037, ADR 0148): stawka 0, 5 albo 10%, zmiana raz na 24 h zamyka okres skrzyni. Tylko dla service_role (Edge Function tax_set).';
revoke all on function public.set_tax_percent(uuid, integer) from public, anon, authenticated;
grant execute on function public.set_tax_percent(uuid, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Bitwa: stawka obrońcy w kopii zamku
-- ---------------------------------------------------------------------------------------------

-- Przy starcie ataku na gracza: do kopii zamku obrońcy klucz `tax_percent` ze skrzyni na serwerze (0 bez gotowego
-- Poborcy albo bez skrzyni). Nadpisuje każdą wartość z zapisu telefonu. Zamek-bot (defender_id null) bez zmian.
-- SECURITY DEFINER, bo czyta skrzynię obrońcy niezależnie od roli wstawiającej atak; zmienia tylko wstawiany wiersz.
create function private.attacks_tax()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.defender_id is not null and jsonb_typeof(new.castle_snapshot) = 'object' then
    new.castle_snapshot := new.castle_snapshot || jsonb_build_object('tax_percent', coalesce(
      (select case when c.since is null then 0 else c.tax_percent end
        from public.castle_tax c where c.player_id = new.defender_id), 0));
  end if;
  return new;
end;
$$;
comment on function private.attacks_tax() is
  'Podatek Poborcy (#1037): wpisuje stawkę obrońcy z serwera do kopii zamku przy starcie ataku (kara morale załogi w bitwie).';
revoke all on function private.attacks_tax() from public, anon, authenticated;

create trigger attacks_tax
  before insert on public.attacks
  for each row execute function private.attacks_tax();
