-- Testy perków władcy epoki V (#47, ADR 0224, migracja `*_ruler_perks_age_five.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer liczy poziom 5 linii z badań od epoki V zamku (w epoce IV działa poziom 4);
-- drzewko i koszt znają A66, O32, G35 i U18; Szafarz powiększa pojemność o 20%: jego pełny magazyn przechodzi, ten sam zapas
-- bez perka to `over_capacity`, a ucięcie zapasów po zamianie na A63 nie jest `economy_hidden`; Strateg, Mistrz fortyfikacji
-- i Szafarz zachowują łup, tarczę, produkcję i czas badań poziomu 4; obcy gracz cudzego zamku nie zmieni.
-- Te same liczby pilnuje `tests/test_ruler_perks_age_five.gd`.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(39);

-- Zamek z Dworem na poziomie `p_manor` (21: epoka V), przejściami epok I–V i badaniami `p_done`.
create function pg_temp.aged(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2),
      jsonb_build_array(2, 0, 10, 40, 40, 2, 2))),
    'research', jsonb_build_object('done', '["O1", "G1", "A7", "G30", "G6", "G31", "A12", "G32", "O14", "G33"]'::jsonb || p_done))
$$;

-- ---- perk z badań (RulerPerks.from_done) ----
select is(private.castle_ruler_perk(pg_temp.aged(21, '["A60", "A61", "A62", "A65", "A66"]')), 18::smallint, 'A66: Strateg');
select is(private.castle_ruler_perk(pg_temp.aged(21, '["O23", "O24", "O28", "O31", "O32"]')), 19::smallint,
  'O32: Mistrz fortyfikacji');
select is(private.castle_ruler_perk(pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35"]')), 20::smallint, 'G35: Szafarz');
select is(private.castle_ruler_perk(pg_temp.aged(21, '["U14", "U15", "U16", "U17", "U18"]')), 21::smallint,
  'U18: Żelazna dyscyplina');
select is(private.castle_ruler_perk(pg_temp.aged(20, '["A60", "A61", "A62", "A65", "A66"]')), 14::smallint,
  'poziom 5 w epoce IV: Pogromca murów');
select is(private.castle_ruler_perk(pg_temp.aged(21, '["G25", "G26", "G27", "G35"]')), 10::smallint,
  'poziom 5 bez poziomu 4: Kupiec');
select is(private.castle_ruler_perk(pg_temp.aged(21, '["U14", "U15", "U16", "U17"]')), 17::smallint, 'sam poziom 4: Charyzma');
select is(private.castle_ruler_perk(pg_temp.aged(21, '["U18"]')), (-1)::smallint, 'sam poziom 5: brak perka');
select is(private.castle_ruler_perk(pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35", "S14", "A63"]')), 12::smallint,
  'perk zamiany zastępuje poziom 5');

-- ---- drzewko, koszt i czas ----
select is(private.tech_tree() -> 'A66', '[4, ["A65"]]'::jsonb, 'A66: epoka V, wymaga A65');
select is(private.tech_tree() -> 'O32', '[4, ["O31"]]'::jsonb, 'O32: epoka V, wymaga O31');
select is(private.tech_tree() -> 'G35', '[4, ["G34"]]'::jsonb, 'G35: epoka V, wymaga G34');
select is(private.tech_tree() -> 'U18', '[4, ["U17"]]'::jsonb, 'U18: epoka V, wymaga U17');
select is(private.tech_tree() -> 'O18', '[4, ["O15"]]'::jsonb, 'O18 z poprzedniej wersji drzewka zostaje');
select is(private.research_tech_cost('G35'), array[48960, 24480, 24480, 0]::bigint[], 'koszt G35, bez złota');
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "A39"}, "queue": ["G35"]}}'),
  'bad_research_queue', 'perk władcy poziomu 5 w kolejce odrzucony');

-- ---- efekty poziomu 4 zostają ----
select is(private.research_head_ms(jsonb_set(pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35"]'), '{research,active}',
  '{"code": "A1"}')), 51000::bigint, 'badanie w toku z Szafarzem: 85% z 60 s');
select is(private.research_head_ms(jsonb_set(pg_temp.aged(21, '["G25", "G26", "G27", "G34"]'), '{research,active}',
  '{"code": "G35"}')), 30600000::bigint, 'samo G35 w toku: skraca je Uczony (85% z 10 h)');
select is(private.research_level_need_ms(pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35"]'),
    pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35", "A1"]')), -9000::numeric, 'A1 z Szafarzem: ulga 9 s');
select is(private.production_max(pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35"]'),
    pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35"]')),
  private.production_max(pg_temp.aged(21, '["G25", "G26", "G27", "G34"]'), pg_temp.aged(21, '["G25", "G26", "G27", "G34"]')),
  'produkcja Szafarza jak Uczonego');
select isnt(private.production_max(pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35"]'),
    pg_temp.aged(21, '["G25", "G26", "G27", "G34", "G35"]')),
  private.production_max(pg_temp.aged(21, '[]'), pg_temp.aged(21, '[]')), 'produkcja Szafarza większa niż bez perka');

-- ---- Szafarz: pojemność magazynów ----
-- Dwór V i Magazyn (rodzaj 25) na poziomie 18: 1000 + 23000 = 24000, z Szafarzem 28800. Badania z wymaganiami drzewka.
create function pg_temp.store(p_done jsonb, p_amount integer, p_active text default null) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', '[[1, 5, 21, 30, 30, 2, 2], [2, 25, 18, 10, 10, 2, 2]]'::jsonb),
    'research', jsonb_build_object('done', '["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4", "G30", "G6", "G31", "A1", "A6", "A9", "A12", "G22", "G23", "G32", "O11", "O13", "O14", "G12", "G33", "S1", "S3", "S5", "S14", "G25", "G26", "G27", "G34"]'::jsonb
      || p_done) || case when p_active is null then '{}'::jsonb else jsonb_build_object('active', jsonb_build_object('code', p_active)) end,
    'economy', jsonb_build_object('amounts', jsonb_build_array(p_amount, p_amount, p_amount, 50)))
$$;
grant execute on function pg_temp.store(jsonb, integer, text) to authenticated;

select is(private.castle_capacity(pg_temp.store('[]', 0)), 24000, 'Uczony: zwykła pojemność');
select is(private.castle_capacity(pg_temp.store('["G35"]', 0)), 28800, 'Szafarz: pojemność +20%');
select is(private.castle_capacity(pg_temp.store('["G35", "A63"]', 0)), 24000, 'po zamianie na A63 zwykła pojemność');
select is(private.castle_capacity('{}'), 1000, 'zamek bez budynków i badań: sam zapas Dworu');

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000047a1'),  -- gracz z Szafarzem
  ('00000000-0000-0000-0000-0000000047b1'),  -- gracz z Uczonym
  ('00000000-0000-0000-0000-0000000047c1'),  -- gracz, który kończy zamianę Szafarza na A63
  ('00000000-0000-0000-0000-0000000047d1'),  -- obrońca z Mistrzem fortyfikacji
  ('00000000-0000-0000-0000-0000000047e1');  -- atakujący
-- zamki zastane na serwerze, bez kredytu bilansu: liczy się tylko kolejny zapis gracza
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, updated_at) values
  ('00000000-0000-0000-0000-0000000047a1', 471, 12, pg_temp.store('["G35"]', 28800), now() - interval '1 hour'),
  ('00000000-0000-0000-0000-0000000047b1', 472, 12, pg_temp.store('[]', 24000), now() - interval '1 hour'),
  ('00000000-0000-0000-0000-0000000047c1', 473, 12, pg_temp.store('["G35"]', 28800, 'A63'), now() - interval '3 days'),
  ('00000000-0000-0000-0000-0000000047d1', 474, 12, pg_temp.aged(21, '["O23", "O24", "O28", "O31", "O32"]'), now()),
  ('00000000-0000-0000-0000-0000000047e1', 475, 12, pg_temp.aged(21, '[]'), now());
-- zamiana na A63 jest w toku, więc 500 zł zapłacono już w poprzednim zapisie (ruler_perk_swap = 2); złoto na nią
-- dał łup z zakończonego ataku, jak w `ruler_perks_age_three_test.sql`
update public.castles set ruler_perk_swap = 2 where player_id = '00000000-0000-0000-0000-0000000047c1';
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army, status, result, loot, finished_at, bot_idx)
  values ('00000000-0000-0000-0000-00000047ccc1', '00000000-0000-0000-0000-0000000047c1', null, 1, 1, '{}', '{}',
    '[[0, 1]]', 'finished', '{"won": true}', '{0, 0, 0, 1000}', now() - interval '4 days', 0);
set local session_replication_role = origin;
select is((select c.updated_at from public.castles c where c.player_id = '00000000-0000-0000-0000-0000000047c1'),
  now() - interval '3 days', 'zamiana trwa od 3 dni');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000047a1", "role": "authenticated"}', true);
select lives_ok($$update public.castles set data = pg_temp.store('["G35"]', 28800)
  where player_id = '00000000-0000-0000-0000-0000000047a1'$$, 'Szafarz: pełny większy magazyn przechodzi');
select throws_ok($$update public.castles set data = pg_temp.store('["G35"]', 28801)
  where player_id = '00000000-0000-0000-0000-0000000047a1'$$, 'PT422', 'over_capacity', 'Szafarz: ponad +20% odrzucone');
select is_empty($$update public.castles set data = pg_temp.store('["G35"]', 0)
  where player_id = '00000000-0000-0000-0000-0000000047b1' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.castle_capacity('{}')$$, '42501', null, 'gracz nie wywoła castle_capacity');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000047b1", "role": "authenticated"}', true);
select lives_ok($$update public.castles set data = pg_temp.store('[]', 24000)
  where player_id = '00000000-0000-0000-0000-0000000047b1'$$, 'Uczony: pełny zwykły magazyn przechodzi');
select throws_ok($$update public.castles set data = pg_temp.store('[]', 28800)
  where player_id = '00000000-0000-0000-0000-0000000047b1'$$, 'PT422', 'over_capacity', 'bez Szafarza ten sam zapas odrzucony');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000047c1", "role": "authenticated"}', true);
select throws_ok($$update public.castles set data = pg_temp.store('["G35", "A63"]', 28800)
  where player_id = '00000000-0000-0000-0000-0000000047c1'$$, 'PT422', 'over_capacity',
  'po zamianie zapas ponad zwykłą pojemność odrzucony');
select lives_ok($$update public.castles set data = pg_temp.store('["G35", "A63"]', 24000)
  where player_id = '00000000-0000-0000-0000-0000000047c1'$$, 'po zamianie zapas ucięty do pojemności przechodzi (bez economy_hidden)');
reset role;

-- ---- Mistrz fortyfikacji: tarcza, Strateg: łup ----
select is(private.defense_shield_hours('00000000-0000-0000-0000-0000000047d1'), 12, 'Mistrz fortyfikacji: tarcza 12 h');
select is(private.defense_shield_hours('00000000-0000-0000-0000-0000000047e1'), 8, 'bez perka 8 h');

insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot, attacker_army)
  values ('00000000-0000-0000-0000-00000047aaa1', '00000000-0000-0000-0000-0000000047e1',
    '00000000-0000-0000-0000-0000000047d1', 474, 1, '{}', pg_temp.aged(21, '["O23", "O24", "O28", "O31", "O32"]'),
    '[[0, 10], [0, 10]]');
-- zapasy jak w `ruler_perks_age_four_test.sql`: bez perka 18 każdego surowca, z +15% 20, poniżej udźwigu 100
create function pg_temp.loot(p_perk integer) returns integer[] language sql as $$
  select private.attack_loot(jsonb_populate_record(t, jsonb_build_object('attacker_ruler_perk', p_perk,
      'castle_snapshot', pg_temp.aged(21, '[]') || '{"economy": {"amounts": [300, 300, 300, 300]}}'::jsonb)),
    true, 60, '[10, 10]')
  from public.attacks t where t.id = '00000000-0000-0000-0000-00000047aaa1'
$$;
select is(pg_temp.loot(18), array[20, 20, 20, 20], 'Strateg: łup +15% jak Łupieżca');
select lives_ok($$update public.attacks set attacker_ruler_perk = 21 where id = '00000000-0000-0000-0000-00000047aaa1'$$,
  'atak przyjmuje perk 21');
select throws_ok($$update public.attacks set attacker_ruler_perk = 22 where id = '00000000-0000-0000-0000-00000047aaa1'$$,
  '23514', null, 'perk 22 nie istnieje');

select * from finish();
rollback;
