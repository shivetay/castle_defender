-- Testy Wozu bojowego (#627, ADR 0080, migracja `*_war_wagon.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 37 rodzajów jednostek; Wóz bojowy (36) to inżynieria epoki IV z Kuźni (36) po A25 Tabor wozowy
-- (epoka IV, po A12). Koszt 120 drewna, 20 żelaza (23), koń (21) i uprząż (19), udźwig 0, utrzymanie 8, szkolenie 90 s,
-- siła obrony 0. Osłona (manewr 7) oddziałem z wozem wymaga A25 zamiast A21, a Kot i Taran dalej A6. Bez towarów zapis
-- odpada (`unit_no_goods`), zamek epoki III dostaje `unit_age`, a bez A25 `unit_locked`. Te same liczby liczy
-- `tests/test_war_wagon.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji
-- serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(33);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(36), 0, 'Wóz bojowy: udźwig 0');
select is(private.unit_upkeep(36), 8, 'Wóz bojowy: utrzymanie 8 żywności na godzinę (ADR 0145)');
select is(private.unit_class(36), -1, 'Wóz bojowy to inżynieria');
select is(private.unit_res_cost(36), '{120, 0, 0, 0}'::bigint[], 'Wóz bojowy: 120 drewna');
select is(private.unit_goods_cost(36), '{"19": 1, "21": 1, "23": 20}'::jsonb, 'Wóz bojowy: uprząż, koń i 20 żelaza');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(35), '{"23": 40, "35": 5}'::jsonb, 'Bombarda bez zmian');
select is(private.unit_goods_cost_at(36, 3), '{"19": 1, "21": 1, "23": 20}'::jsonb, 'Wóz bojowy w epoce IV: ten sam koszt (#534)');
select is(private.unit_goods_cost_at(19, 3), '{"24": 1, "36": 1}'::jsonb, 'Puklerznik w epoce IV dalej z puklerzem żelaznym (#534)');
select is(private.unit_rules() -> 36, '[3, "A25", 46]'::jsonb, 'Wóz bojowy: epoka IV, A25, Warsztat oblężniczy (#662)');
select is(private.train_ms(36, 1), 90000::bigint, 'Wóz bojowy: 90 s na poziomie 1');

-- ---- drzewko ----
select is(private.tech_tree() -> 'A25', '[3, ["A12"]]'::jsonb, 'A25 Tabor wozowy: epoka IV, po A12');
select is(private.tech_tree() -> 'A14', '[3, ["A13"]]'::jsonb, 'A14 dalej w drzewku');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 36, 10]]}}', null), 0,
  'Wóz bojowy w obronie nie walczy: siła 0');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 32, 10]]}}', null), 150,
  'Ogniomistrz dalej 15 na jednostkę');

-- ---- Osłona wozem w planie ataku ----
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A25"]', 3, '[[30, 4], [36, 1]]'), null::text,
  'Osłona wozem po A25, bez A21');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A21"]', 3, '[[30, 4], [36, 1]]'), 'bad_plan',
  'Osłona wozem bez A25 odrzucona');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A6"]', 3, '[[30, 4], [22, 1]]'), null::text,
  'Osłona Kotem dalej po A6');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 7}]', '["A25"]', 3, '[[30, 4], [36, 1]]'), 'bad_plan',
  'Osłona strzelcami dalej wymaga A21');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A25"]', 3), 'bad_plan',
  'wersja bez armii: Osłona zawsze z A21');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), '[2, 36, 16, 10, 10, 2, 2]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]', '[[1, 36, 1]]')),
  'unit_locked', 'Wóz bojowy bez A25 odrzucony');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "A25", "G4", "G30", "G31", "G32"]', '[[1, 36, 1]]')),
  null::text, 'Wóz bojowy z A25 w epoce IV przechodzi');
select is(private.castle_army_problem(pg_temp.army(15, '["O1", "G1", "A12", "A25"]', '[[1, 36, 1]]')),
  'unit_age', 'Wóz bojowy w epoce III odrzucony');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- Bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt bez limitu.
create function pg_temp.economy_free() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and tg_when = 'BEFORE' then
    new.economy_credit := '{1000000000, 1000000000, 1000000000, 1000000000}';
    return new;
  end if;
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set economy_credit = '{1000000000, 1000000000, 1000000000, 1000000000}',
    hide_credit = '{1000000000, 1000000000, 1000000000, 1000000000}' where player_id = new.player_id;
  perform set_config('session_replication_role', 'origin', true);
  return null;
end;
$$;
create trigger castles_economy_free before insert on public.castles
  for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles
  for each row execute function pg_temp.economy_free();

-- Zamek epoki IV: Dwór IV.1, Kuźnia IV.1, Warsztat oblężniczy IV.1 (#662), badania do A25, oddziały `p_squads` i zapas
-- 37 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 36, 16, 10, 10, 2, 2], [3, 46, 16, 14, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A38", "A45", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G24", "A25", "G30", "G31", "G32"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 36) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a6271';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6271';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6271'),
  ('00000000-0000-0000-0000-0000000a6272');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6271';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6272', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6271", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6271', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki IV z Kuźnią i A25');
reset role;
-- w zbrojowni 40 żelaza, 2 konie i 1 uprząż (Stajni, Rymarza i Kopalni nie ma, więc nic nie przybędzie)
select pg_temp.server_goods('{"23": 40, "21": 2, "19": 1}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 36, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6271'$$, 'PT422', 'unit_no_goods',
  '2 Wozy bojowe z 1 uprzężą odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 36, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6271'$$,
  '1 Wóz bojowy z żelaza, konia i uprzęży w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6271'),
  '[[1, 36, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 36, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6272' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(36)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 3, '[]')$$, '42501', null, 'gracz nie wywoła plan_techs_problem');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
