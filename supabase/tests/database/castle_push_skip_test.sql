-- Szybszy zapis zamku (#483, ADR 0036), uruchamiane przez `supabase test db` (pgTAP).
-- Sprawdzenia pomijają się tylko przy niezmienionej części zapisu. Oszustwo w każdej części (zapasy, siatka,
-- badania, wojsko, towary) jest odrzucane także wtedy, gdy reszta zapisu się nie zmienia; budowa i badania
-- nadal kosztują surowce; kredyt czasu budowy liczy się jak dotąd; część przyjęta wcześniej (także według
-- starszej reguły) zostaje, dopóki gracz jej nie zmieni, a zapis serwera i INSERT idą pełnym sprawdzeniem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(18);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000483a1');
update public.players set attack_rating = 0, defense_rating = 0, age = 0 where id = '00000000-0000-0000-0000-0000000483a1';

-- Zamek: Dwór 1, donżon, Chata drwala 1 i Koszary 1 (74 drewna, 20 kamienia i 20 żywności na godzinę, ADR 0145),
-- bez wojska; `p_extra` nadpisuje części zapisu.
create function pg_temp.castle(p_amounts jsonb, p_extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', '[]'::jsonb),
    'research', jsonb_build_object('done', '["A1"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb)) || p_extra
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Zapis jak z telefonu (PATCH).
create function pg_temp.push(p_amounts jsonb, p_extra jsonb default '{}') returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_amounts, p_extra) where player_id = '00000000-0000-0000-0000-0000000483a1'
$$;
grant execute on function pg_temp.push(jsonb, jsonb) to authenticated;

-- Poprzedni zapis zamku sprzed `p_ago` (zegar serwera), bez okna rate limitu.
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000483a1';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- Stan zamku ustawiony bez wyzwalaczy (jak zamek przyjęty według starszej reguły).
create function pg_temp.set_trusted(p_data jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  update public.castles set data = p_data, updated_at = now() - interval '1 hour'
  where player_id = '00000000-0000-0000-0000-0000000483a1';
  set local session_replication_role = origin;
end;
$$;

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000483a1", "role": "authenticated"}', true)
$$;

-- ---- kolejność wyzwalaczy: stan zamku sprawdzają wyzwalacze przed bilansem surowców ----
-- `check_castle_resources` nie sprawdza stanu zamku, bo robią to wcześniej `castles_check_army` i
-- `castles_check_buildings` (BEFORE, kolejność nazw). Usunięcie, wyłączenie albo przemianowanie ich za
-- `castles_resources` wymaga przywrócenia sprawdzenia stanu w `check_castle_resources` (ADR 0036).
select is((select count(*)::integer from pg_trigger t
    where t.tgrelid = 'public.castles'::regclass and not t.tgisinternal and t.tgenabled = 'O'
      and t.tgname in ('castles_check_army', 'castles_check_buildings')
      and t.tgname collate "C" < 'castles_resources'
      and (t.tgtype & 2) <> 0 and (t.tgtype & 4) <> 0 and (t.tgtype & 16) <> 0
      and t.tgfoid in ('private.check_castle_army'::regproc, 'private.check_castle_buildings'::regproc)),
  2, 'stan zamku sprawdzają włączone wyzwalacze BEFORE INSERT/UPDATE przed castles_resources');
select is((select t.tgenabled::text from pg_trigger t
    where t.tgrelid = 'public.castles'::regclass and t.tgname = 'castles_resources'
      and t.tgfoid = 'private.check_castle_resources'::regproc and (t.tgtype & 2) <> 0),
  'O', 'castles_resources: włączony wyzwalacz BEFORE z bilansem surowców');

-- ---- INSERT: pełne sprawdzenie ----
set local role authenticated;
select pg_temp.as_a();
select throws_ok(
  $$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000483a1', 4831, 12, pg_temp.castle('[320, 280, 230, 50]',
      '{"research": {"done": ["A1", "X9"]}}'))$$,
  'PT422', 'bad_research', 'INSERT: złe badania odrzucone');
select lives_ok(
  $$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000483a1', 4831, 12, pg_temp.castle('[320, 280, 230, 50]'))$$,
  'INSERT: uczciwy zamek');
reset role;

-- ---- zwykły zapis: zmieniają się tylko zapasy ----
select pg_temp.age_castle('1 hour');
set local role authenticated;
select pg_temp.as_a();
select lives_ok($$select pg_temp.push('[390, 290, 240, 50]')$$, 'zwykły zapis: produkcja z godziny przechodzi');
reset role;
select is((select build_credit_ms from public.castles where player_id = '00000000-0000-0000-0000-0000000483a1'), 0::bigint,
  'kredyt budowy bez kolejki: 0 (queue_head_ms), jak przed #483');

select pg_temp.age_castle('1 hour');
set local role authenticated;
select pg_temp.as_a();
select throws_ok($$select pg_temp.push('[700, 290, 240, 50]')$$, 'PT422', 'economy_too_fast',
  'zapasy: przyrost ponad produkcję przy niezmienionej reszcie odrzucony');

-- ---- oszustwo w jednej części, reszta bez zmian ----
select throws_ok($$select pg_temp.push('[400, 290, 240, 50]', '{"research": {"done": ["A1", "X9"]}}')$$,
  'PT422', 'bad_research', 'badania: nieznana technologia odrzucona');
select throws_ok($$select pg_temp.push('[400, 290, 240, 50]', '{"research": {"done": ["A1", "A6"]}}')$$,
  'PT422', 'research_age', 'badania: technologia z późniejszej epoki odrzucona');
select throws_ok($$select pg_temp.push('[400, 290, 240, 50]',
    '{"recruitment": {"squads": [[1, 0, 11]], "orders": []}}')$$,
  'PT422', 'bad_army', 'wojsko: oddział ponad 10 odrzucony');
select throws_ok($$select pg_temp.push('[400, 290, 240, 50]',
    '{"recruitment": {"squads": [[1, 7, 5]], "orders": []}}')$$,
  'PT422', 'unit_age', 'wojsko: jednostka z późniejszej epoki odrzucona');
select throws_ok($$select pg_temp.push('[400, 290, 240, 50]', jsonb_build_object('goods', jsonb_build_object('amounts',
    '[5]'::jsonb || (select jsonb_agg(0) from generate_series(1, 29)))))$$,
  'PT422', 'goods_too_fast', 'towary: przyrost bez wytwórcy odrzucony');
select throws_ok($$select pg_temp.push('[400, 290, 240, 50]', '{"grid": {"buildings":
    [[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3],
     [5, 30, 1, 20, 20, 2, 2]]}}')$$,
  'PT422', 'building_locked', 'siatka: Kamieniołom bez G4 odrzucony');
reset role;

-- ---- budowa i badania nadal kosztują (wydatki liczą się przy zmianie części) ----
select pg_temp.age_castle('1 minute');
set local role authenticated;
select pg_temp.as_a();
select throws_ok($$select pg_temp.push('[390, 290, 240, 50]', '{"grid": {"buildings":
    [[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3],
     [5, 4, 1, 14, 10, 2, 2]]}}')$$,
  'PT422', 'economy_too_fast', 'budowa: nowa Chata drwala bez wydatku surowców odrzucona');
select throws_ok($$select pg_temp.push('[390, 290, 240, 50]', '{"research": {"done": ["A1", "A2"]}}')$$,
  'PT422', 'economy_too_fast', 'badania: nowa technologia bez wydatku surowców odrzucona');
reset role;

-- ---- część przyjęta wcześniej zostaje do zmiany; serwer pisze pełnym sprawdzeniem ----
select pg_temp.set_trusted(pg_temp.castle('[390, 290, 240, 50]', '{"recruitment": {"squads": [[1, 0, 11]], "orders": []}}'));
set local role authenticated;
select pg_temp.as_a();
select lives_ok($$select pg_temp.push('[400, 290, 240, 50]', '{"recruitment": {"squads": [[1, 0, 11]], "orders": []}}')$$,
  'niezmienione wojsko przyjęte wcześniej zostaje (ADR 0036)');
select throws_ok($$select pg_temp.push('[410, 290, 240, 50]', '{"recruitment": {"squads": [[1, 0, 12]], "orders": []}}')$$,
  'PT422', 'bad_army', 'zmienione wojsko idzie pełnym sprawdzeniem');
reset role;
select set_config('request.jwt.claims', '', true);
select throws_ok($$update public.castles set data = pg_temp.castle('[400, 290, 240, 50]',
    '{"recruitment": {"squads": [[1, 0, 11]], "orders": []}}') where player_id = '00000000-0000-0000-0000-0000000483a1'$$,
  'PT422', 'bad_army', 'zapis serwera (bez roli gracza) idzie pełnym sprawdzeniem');

select * from finish();
rollback;
