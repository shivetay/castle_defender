-- Testy Rajtara (#965, ADR 0205, migracja `*_reiter.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 55 rodzajów jednostek i A27 Pistolet kołowy (epoka V, wymaga A15). Rajtar (54) to klasa szybka (3)
-- epoki V ze Stajni (17) po A27. Koszt 22 żywności, siodło (18), koń (21), 10 kul (34), 2 prochu (35) i 2 pistolety (47),
-- udźwig 10, utrzymanie 4, szkolenie 100 s, siła obrony 23 (w garnizonie 25). Pistolet robi Puszkarz (43) od poziomu 21
-- z 2 żelaza i drewna; to czwarty przepis Puszkarza V.1, więc pełne skupienie mnoży jego tempo ×4. Zbrojownia ma 48 towarów,
-- starszy klient z 47 dalej zapisuje zamek. A27 w zamku epoki IV to `research_age`, bez A15 `research_locked`. Bez towarów
-- zapis odpada (`unit_no_goods`), brakujący pistolet bez żelaza to `goods_no_inputs`, za szybko `goods_too_fast`, zamek
-- epoki IV dostaje `unit_age`, a bez A27 `unit_locked`. Atak z nim i wersją symulacji poniżej 2900 to
-- `unsupported_version`. Te same liczby liczy `tests/test_reiter.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego
-- nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(50);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- drzewko i koszt badań ----
select is(private.tech_tree() -> 'A27', '[4, ["A15"]]'::jsonb, 'A27 Pistolet kołowy: epoka V, wymaga A15');
select is(private.tech_tree() -> 'A26', '[4, ["A22"]]'::jsonb, 'A26 z poprzedniej wersji drzewka zostaje');
select is(private.research_tech_cost('A27'), array[57020, 19005, 50685, 0]::bigint[], 'koszt A27, bez złota');
select ok(not ('A27' = any (private.research_doctrines()) or 'A27' = any (private.research_leveled())),
  'A27 nie jest doktryną');

-- Zamek z Dworem na poziomie `p_manor` i badaniami do epoki V (bez A13, A15 i A27) oraz `p_extra`.
create function pg_temp.research(p_manor integer, p_extra text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', '["O1", "G1", "G18", "G19", "A38", "A45", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A49", "A8", "A23", "A24", "G30", "G31", "G32", "G12", "G33"]'::jsonb
      || p_extra::jsonb), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
select is(private.castle_research_problem(pg_temp.research(20, '["A13", "A15", "A27"]')), 'research_age', 'A27 w epoce IV odrzucona');
select is(private.castle_research_problem(pg_temp.research(21, '["A13", "A27"]')), 'research_locked', 'A27 bez A15 odrzucona');
select is(private.castle_research_problem(pg_temp.research(21, '["A13", "A15", "A27"]')), null, 'A27 w epoce V z A15 przechodzi');

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(54), 10, 'Rajtar: udźwig 10');
select is(private.unit_upkeep(54), 4, 'Rajtar: utrzymanie 4 żywności na godzinę');
select is(private.unit_class(54), 3, 'Rajtar to klasa szybka');
select is(private.unit_res_cost(54), '{0, 0, 22, 0}'::bigint[], 'Rajtar: 22 żywności');
select is(private.unit_goods_cost(54), '{"18": 1, "21": 1, "34": 10, "35": 2, "47": 2}'::jsonb,
  'Rajtar: siodło, koń, 10 kul, 2 prochu i 2 pistolety');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(52), '{"18": 1, "21": 1, "28": 1, "29": 10}'::jsonb, 'Strzelec konny bez zmian');
select is(private.unit_rules() -> 54, '[4, "A27", 17]'::jsonb, 'Rajtar: epoka V, A27, Stajnia');
select is(private.unit_rules() -> 53, '[4, "A26", 17]'::jsonb, 'Husarz bez zmian');
select is(private.train_ms(54, 1), 100000::bigint, 'Rajtar: 100 s na poziomie 1');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 54, 10]]}}', null), 230,
  'Rajtar w obronie: 23 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 54, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 250,
  'Rajtar w garnizonie: 25 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 65, 10]]}}', null), 0, 'rodzaj spoza tablicy: 0');

-- ---- przepis: pistolet z Puszkarza od poziomu 21 ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #965 z pistoletem na końcu)');
select is(private.goods_recipes() -> 46, '[43, 21, 1, {"47": 1}]'::jsonb, 'Puszkarz od 21: 1 cykl po 1 pistolecie');
select is(private.goods_recipe_inputs() -> 46, '{"23": 2}'::jsonb, 'pistolet: 2 żelaza');
select is((select array[min(rate) filter (where good = 47), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}')),
  '{72, 49}'::bigint[], 'Puszkarz V.1: 18 pistoletów na godzinę, ×4 przy pełnym skupieniu (#981), plan wszystkich 49 towarów (od #1091)');
select is((select min(rate) filter (where good = 47)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 25, 0, 0, 2, 2]]}}')),
  88::bigint, 'Puszkarz V.5: 22 pistolety na godzinę, ×4 przy pełnym skupieniu (#981)');
select is((select min(rate) filter (where good = 47)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 20, 0, 0, 2, 2]]}}')),
  0::bigint, 'Puszkarz IV.5: bez pistoletów');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}'), '{72, 0, 0, 0}'::bigint[],
  'Puszkarz V.1: 1 drewno × 18 × 4 przepisy przy pełnym skupieniu (#981), bez złota (ADR 0033)');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 43, 21, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[47]) || 5))), '[]', 3600000) b where b.good = 23),
  10::bigint, '5 pistoletów: zużyte 10 żelaza');

-- ---- zbrojownia ----
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[48]))))), null::text, '48 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[47]))))), null::text, 'starszy klient z 47 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[50]))))), 'bad_goods', '50 towarów odrzucone');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 17, least(p_manor, 21), 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A2", "A43", "A7", "G6", "A1", "A6", "A9", "A12", "O14", "A13", "A15", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 54, 1]]')),
  'unit_locked', 'Rajtar bez A27 odrzucony');
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A2", "A43", "A7", "G6", "A1", "A6", "A9", "A12", "O14", "A13", "A15", "A27", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 54, 1]]')),
  null::text, 'Rajtar z A27 w epoce V przechodzi');
select is(private.castle_army_problem(pg_temp.army(20, '["O1", "G1", "A27"]', '[[1, 54, 1]]')),
  'unit_age', 'Rajtar w epoce IV odrzucony');

-- ---- atak: wersja symulacji ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000c0965'),
  ('00000000-0000-0000-0000-0000000c0966');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c0965', 0, 1, 1, 'abandoned', '[[54, 1], [0, 5]]', 2800)$$,
  'P0001', 'unsupported_version', 'Rajtar ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c0965', 0, 1, 1, 'abandoned', '[[54, 1], [0, 5]]', 2900)$$,
  'Rajtar z wersją 2900 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = null
    where attacker_id = '00000000-0000-0000-0000-0000000c0965' and sim_version = 2900$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu z Rajtarem bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c0966', 0, 1, 1, 'abandoned', '[[37, 1], [0, 5]]', 2800)$$,
  'armia bez Rajtara ze starszą wersją przechodzi');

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

-- Zamek epoki V: Dwór V.5, Stajnia V.1, Puszkarz V.1, badania do A27 (z A55 dla Puszkarza), oddziały `p_squads`
-- i zapas 48 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 17, 21, 10, 10, 2, 2], [3, 43, 21, 14, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A38", "A45", "A2", "A43", "A7", "G4", "G6", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A49", "A55", "A8", "A23", "A24", "A13", "A15", "A27", "G30", "G31", "G32", "G12", "G33"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 47) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000c0965';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000c0965';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- konto sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000c0965';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000c0966', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000c0965", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000c0965', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki V ze Stajnią, Puszkarzem i A27');
reset role;
-- w zbrojowni siodło, koń, 20 kul i 4 prochu, ale bez pistoletów: brakujące pistolety serwer liczy jako robotę Puszkarza,
-- a bez żelaza ich nie zrobi, więc zapis odpada w bilansie towarów (`goods_no_inputs`), zanim dojdzie do kosztu jednostki
select pg_temp.server_goods('{"18": 1, "21": 1, "34": 20, "35": 4}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 54, 1]]', '{"34": 10, "35": 2}')
  where player_id = '00000000-0000-0000-0000-0000000c0965'$$, 'PT422', 'goods_no_inputs',
  'Rajtar z kulami i prochem, ale bez pistoletów odrzucony');
reset role;
-- w zbrojowni 2 siodła, 2 konie, 4 pistolety, 10 kul i 4 prochu; kul nie przybędzie (bez Grotnika)
select pg_temp.server_goods('{"18": 2, "21": 2, "34": 10, "35": 4, "47": 4}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 54, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c0965'$$, 'PT422', 'unit_no_goods',
  '2 Rajtarów z 10 kulami odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 54, 1]]', '{"18": 1, "21": 1, "35": 2, "47": 2}')
  where player_id = '00000000-0000-0000-0000-0000000c0965'$$,
  '1 Rajtar z kompletem towarów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000c0965'),
  '[[1, 54, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 54, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c0966' returning player_id$$, 'cudzy zamek: 0 wierszy');
-- pistolety z Puszkarza w zapisie: zaraz po poprzednim za szybko, po godzinie bez żelaza (pistolet to 2 żelaza)
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 54, 1]]', '{"18": 1, "21": 1, "35": 2, "47": 11}')
  where player_id = '00000000-0000-0000-0000-0000000c0965'$$, 'PT422', 'goods_too_fast',
  '9 pistoletów zaraz po zapisie odrzuconych');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 54, 1]]', '{"18": 1, "21": 1, "35": 2, "47": 11}')
  where player_id = '00000000-0000-0000-0000-0000000c0965'$$, 'PT422', 'goods_no_inputs',
  '9 pistoletów po godzinie bez żelaza odrzuconych');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.attacks_check_reiter()$$, '42501', null,
  'gracz nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
