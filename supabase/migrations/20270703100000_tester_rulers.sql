-- Władcy testerów: Żelazny Strażnik, Zegarmistrz i Alchemik (#1390, ADR 0247). Prezent za grę przed Sezonem 1.
--
-- - Katalog: władcy 4, 5 i 6 od admina, a z nimi zestawy portretu 46..48 i ozdoby 33..35 (sposób zdobycia `ruler`, jak
--   u wikingów). Bez `shop` i `cash`, więc nie da się ich wystawić na sprzedaż (`cosmetic_not_for_sale`).
-- - Nadanie: `private.season_reset_castles` na start Sezonu 1 (pierwszego nieanulowanego, bo produkcja ma już anulowany
--   próbny sezon z numerem 1) daje wszystkich trzech i tytuł Wielki Tester (100) każdemu
--   kontu, któremu kasuje zamek. Idempotentne; gracz z atakiem w toku dostaje je w ticku, który zeruje jego zamek.
--   Źródło `admin`, żeby panel mógł je cofnąć. Kolejne sezony nic nie dają.
-- - Wybór, zapis zamku i cofnięcie bez zmian: decyduje `private.castle_ruler_ids`.
-- - Perki poza bitwą. Serwer liczy to, co przyspiesza: Strażnik budowa -5% (`build_time_cut`), Zegarmistrz badania -5%
--   (`research_cut`), Alchemik żywność +5% (`production_max`, `food_production`). Wolniejszych czasów (szkolenie, budowa
--   gospodarcza +5%) serwer nie sprawdza, jak u Komesa. Władcę pilnuje `check_castle_ruler`, więc zapis nie zmyśli perka.
-- - Atak zapisuje ich jak pozostałych władców; bitwa bierze z tego tylko wygląd zamku obrońcy.
--
-- Funkcje jak w `20270602100000_ruler_perks_age_five.sql` (produkcja), `20270702100000_age_leveled_techs.sql` (badania,
-- budowa), `20261214120000_season_castle_reset.sql` (zerowanie) i `20270619100000_polish_rulers.sql` (władcy);
-- `create or replace` zostawia uprawnienia. Bez nowych tabel i nowych rodzajów danych gracza.
-- pgTAP: `supabase/tests/database/tester_rulers_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog i posiadanie
-- ---------------------------------------------------------------------------------------------

create or replace function private.castle_ruler_ids()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['jarl', 'konung', 'mieszko', 'jan', 'straznik', 'zegarmistrz', 'alchemik']
$$;

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained) values
  ('ruler', 4, 'Władcy', 'Testerzy', 'Żelazny Strażnik', 'Iron Warden', '{admin}'),
  ('ruler', 5, 'Władcy', 'Testerzy', 'Zegarmistrz', 'Clockmaster', '{admin}'),
  ('ruler', 6, 'Władcy', 'Testerzy', 'Alchemik', 'Alchemist', '{admin}'),
  ('portrait_set', 46, 'Zestawy portretu', 'Testerzy', 'Tarcza Strażnika', 'Warden''s shield', '{ruler}'),
  ('portrait_set', 47, 'Zestawy portretu', 'Testerzy', 'Tarcza Zegarmistrza', 'Clockmaster''s shield', '{ruler}'),
  ('portrait_set', 48, 'Zestawy portretu', 'Testerzy', 'Tarcza Alchemika', 'Alchemist''s shield', '{ruler}'),
  ('portrait_ornament', 33, 'Ozdoby pod portretem', 'Testerzy', 'Iskrzące ostrza', 'Arc blades', '{ruler}'),
  ('portrait_ornament', 34, 'Ozdoby pod portretem', 'Testerzy', 'Piorunochrony', 'Lightning rods', '{ruler}'),
  ('portrait_ornament', 35, 'Ozdoby pod portretem', 'Testerzy', 'Skrzyżowane fiolki', 'Crossed vials', '{ruler}');

create or replace function private.ruler_looks(p_ruler integer)
returns table (kind text, item smallint)
language sql
immutable
set search_path = ''
as $$
  select l.kind, l.item::smallint
  from (values (0, 'portrait_set', 16), (0, 'portrait_ornament', 3),
    (1, 'portrait_set', 17), (1, 'portrait_ornament', 4),
    (2, 'portrait_set', 18), (2, 'portrait_ornament', 5),
    (3, 'portrait_set', 19), (3, 'portrait_ornament', 6),
    (4, 'portrait_set', 46), (4, 'portrait_ornament', 33),
    (5, 'portrait_set', 47), (5, 'portrait_ornament', 34),
    (6, 'portrait_set', 48), (6, 'portrait_ornament', 35)) as l (ruler, kind, item)
  where l.ruler = p_ruler
$$;

alter table public.castle_rulers
  drop constraint castle_rulers_ruler_check,
  add constraint castle_rulers_ruler_check
    check (ruler in ('kasztelan', 'jarl', 'konung', 'mieszko', 'jan', 'straznik', 'zegarmistrz', 'alchemik'));
comment on table public.castle_rulers is
  'Władca wybrany do obecnego zamku (#1211, ADR 0192; #1351, ADR 0238; #1390, ADR 0247): jarl | konung | mieszko | jan | straznik | zegarmistrz | alchemik, a kasztelan po cofnięciu odblokowania w trakcie zamku. Bez wiersza obowiązuje wybór na sezon (season_rulers). Znika z zamkiem. Pisze tylko serwer (ruler_choose, wyzwalacze).';

-- `private.season_ruler_of` oddaje każdego z `castle_ruler_ids`, więc atak musi ich przyjąć.
alter table public.attacks
  drop constraint attacks_attacker_ruler_check,
  drop constraint attacks_defender_ruler_check,
  add constraint attacks_attacker_ruler_check
    check (attacker_ruler in ('wojewoda', 'starosta', 'komes', 'wodz', 'jarl', 'konung', 'mieszko', 'jan',
      'straznik', 'zegarmistrz', 'alchemik')),
  add constraint attacks_defender_ruler_check
    check (defender_ruler in ('wojewoda', 'starosta', 'komes', 'wodz', 'jarl', 'konung', 'mieszko', 'jan',
      'straznik', 'zegarmistrz', 'alchemik'));

-- ---------------------------------------------------------------------------------------------
-- Prezent na start Sezonu 1
-- ---------------------------------------------------------------------------------------------

create or replace function private.season_reset_castles(p_season integer)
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
  -- Prezent dla testerów (#1390, ADR 0247): konto z zamkiem w chwili startu Sezonu 1, przed usunięciem zamku. Dekoracje
  -- dokłada wyzwalacz władcy. Anulowany sezon zużywa numer, więc liczy się pierwszy nieanulowany, a nie numer 1.
  if not exists (select 1 from public.seasons s where s.number < p_season and s.status <> 'cancelled') then
    insert into public.entitlements (player_id, kind, item, source)
    select c.player_id, g.kind, g.item::smallint, 'admin'
    from public.castles c
    cross join (values ('ruler', 4), ('ruler', 5), ('ruler', 6), ('player_title', 100)) as g (kind, item)
    where c.player_id = any (v_ids)
    on conflict do nothing;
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

-- ---------------------------------------------------------------------------------------------
-- Perki
-- ---------------------------------------------------------------------------------------------

-- Władca z zapisu zamku, którego perk liczy serwer: sezonowy albo tester. Wikingowie i Polacy mają perki tylko w bitwie.
create or replace function private.castle_ruler(p_data jsonb)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when jsonb_typeof(p_data -> 'profile') = 'object'
      and (p_data -> 'profile' ->> 'ruler') = any (array['wojewoda', 'starosta', 'komes', 'wodz',
        'straznik', 'zegarmistrz', 'alchemik'])
    then p_data -> 'profile' ->> 'ruler' end
$$;

-- Skrócenie budowy w pełnych procentach. Strażnik mnoży się z technologiami (Rulers.build_ms: STRAZNIK_BUILD_PERCENT = 95),
-- a dzielenie w dół zaokrągla skrócenie w górę, więc limit jest najwyżej o 1% łagodniejszy niż czas w grze.
create or replace function private.build_time_cut(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select 100 - (100 - t.cut) * case when private.castle_ruler(p_castle) = 'straznik' then 95 else 100 end / 100
  from (select case when private.tech_done(p_castle, 'G9') then 10 else 0 end
    + case when private.tech_done(p_castle, 'G14') then 3 else 0 end
    + private.work_cut(p_castle) as cut) t
$$;

-- Skrócenie badań w procentach: G36 razy Zegarmistrz (Rulers.research_ms: ZEGARMISTRZ_RESEARCH_PERCENT = 95).
create function private.research_cut(p_castle jsonb)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select 100 - (100 - private.work_cut(p_castle))
    * case when private.castle_ruler(p_castle) = 'zegarmistrz' then 95 else 100 end / 100.0
$$;
revoke all on function private.research_cut(jsonb) from public, anon, authenticated;

create or replace function private.research_level_need_ms(p_old jsonb, p_new jsonb)
returns numeric
language sql
stable
set search_path = ''
as $$
  with need as materialized (
    select coalesce((select sum(private.research_step_ms(c, n))
        from unnest(private.research_leveled()) c
        cross join lateral generate_series(greatest(private.tech_level(p_old, c), 1) + 1, private.tech_level(p_new, c)) n), 0)
      - private.research_legacy_discount_ms(p_old, p_new)
      - private.research_scholar_discount_ms(p_old, p_new) as ms, private.research_cut(p_new) as cut)
  select case when cut = 0 then ms else ms - (ms + private.research_need_ms(
      coalesce(private.research_codes(p_old), '{}'), private.research_codes(p_new))) * cut / 100 end
  from need
$$;

create or replace function private.research_job_ms(p_castle jsonb, p_key text)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := coalesce(private.research_codes(p_castle), '{}');
  v_code text;
  v_ms bigint;
begin
  if jsonb_typeof(p_castle -> 'research' -> p_key -> 'code') is distinct from 'string' then
    return 0;
  end if;
  v_code := p_castle -> 'research' -> p_key ->> 'code';
  if not private.tech_tree() ? v_code
      or (v_code = any (v_done) and v_code <> all (private.research_leveled()))
      or exists (select 1 from jsonb_array_elements_text(private.tech_tree() -> v_code -> 1) r where r <> all (v_done)) then
    return 0;
  end if;
  v_ms := private.research_step_ms(v_code, private.tech_level(p_castle, v_code) + 1);
  -- Uczony (#644): badanie trwa krócej, więc i kredyt badania w toku jest krótszy (poza samym G34, który daje perk)
  if private.castle_ruler_perk(p_castle) in (16, 20) and v_code <> 'G34' then
    v_ms := private.research_scholar_ms(v_ms);
  end if;
  -- G36 Organizacja pracy (ADR 0244) i Zegarmistrz (ADR 0247)
  return floor(v_ms * (100 - private.research_cut(p_castle)) / 100)::bigint;
end;
$$;

create or replace function private.production_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  raw as (
    select r, (array[20, 20, 20, 0])[r + 1] + coalesce((select sum((p.v -> 1 ->> (b.level - 1))::bigint)
        from b join jsonb_each('{"4": [0, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376]], "16": [2, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782]], "28": [2, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376]], "30": [1, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782]]}'::jsonb) p(k, v)
          on p.k = b.kind::text and (p.v ->> 0)::integer = r), 0) as amount
    from generate_series(0, 3) r
  ), bonus as (
    select r, coalesce((select sum((t.v ->> 1)::integer
          + 5 * (greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) - 1))
        from jsonb_each('{"G1": [0, 20], "G12": [1, 25], "G2": [2, 15], "G8": [2, 25]}'::jsonb) t(k, v)
        where (t.v ->> 0)::integer = r
          and greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) >= 1), 0)
      + case when private.castle_ruler_perk(p_old) in (3, 4, 10, 16, 20) or private.castle_ruler_perk(p_new) in (3, 4, 10, 16, 20)
          then 10 else 0 end
      -- Starosta (#872): STAROSTA_PRODUCTION_BONUS = 15 do drewna i kamienia, z władcy w nowym zapisie (ruler_locked
      -- odrzuca zapis z władcą innym niż wybór na sezon)
      + case when r in (0, 1) and private.castle_ruler(p_new) = 'starosta' then 15 else 0 end
      -- Alchemik (#1390): ALCHEMIK_FOOD_BONUS = 5 do żywności
      + case when r = 2 and private.castle_ruler(p_new) = 'alchemik' then 5 else 0 end
      + case when r = 2 then private.mill_food_percent((select max(b.level) from b where b.kind = 32)) else 0 end as percent
    from generate_series(0, 3) r
  )
  select array(
    select raw.amount * (100 + bonus.percent) / 100
      -- HUNTER_FOOD = 2 na cykl, 6 cykli na godzinę na poziomie 1 razy LEVEL_PERCENT
      + case when raw.r = 2 then coalesce((select sum(2 * (6 * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250, 2350, 2450, 2550, 2650, 2750])[b.level] / 100))
          from b where b.kind = 6), 0) else 0 end
    from raw join bonus on bonus.r = raw.r
    order by raw.r)::bigint[]
$$;

create or replace function private.food_production(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select ((20 + coalesce((select sum(case b.kind
          when 16 then (array[36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782])[b.level]
          when 28 then (array[54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376])[b.level]
          else 0 end)
        from private.castle_buildings(p_castle) b where b.kind in (16, 28) and b.level >= 1), 0))
      * (100 + case when private.tech_level(p_castle, 'G2') >= 1
          then 15 + 5 * (private.tech_level(p_castle, 'G2') - 1) else 0 end
        + case when private.tech_level(p_castle, 'G8') >= 1 then 25 else 0 end
        + case when private.castle_ruler_perk(p_castle) in (3, 4, 10, 16, 20) then 10 else 0 end
        + case when private.castle_ruler(p_castle) = 'alchemik' then 5 else 0 end
        + private.mill_food_percent((select max(b.level) from private.castle_buildings(p_castle) b where b.kind = 32)))
      / 100)::integer
$$;
