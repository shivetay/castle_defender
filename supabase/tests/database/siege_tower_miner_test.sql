-- Testy Wieży oblężniczej i Górnika (#105 PR (c), ADR 0046, migracja `*_siege_tower_miner.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer zna 33 rodzaje jednostek (29 od tej migracji, Pikinier i Hakownik od #622, Drab od #623, Ogniomistrz od #625); Wieża oblężnicza (27) to epoka III, A10, Kuźnia
-- (36), 150 drewna i 2 mokre skóry (9), utrzymanie 20, udźwig 0, siła obrony 0; Górnik (28) epoka III, A30, Kuźnia,
-- 15 żywności, utrzymanie 2, udźwig 5, siła obrony ze wzoru. Drzewko zna A10 (III, A5) i A30 (III, A6). Te same liczby
-- liczy `tests/test_siege_tower_miner.gd`. Gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #622 Pikinier 29 i Hakownik 30, od #623 Drab 31, od #625 Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(array[private.unit_carry(27), private.unit_carry(28)], array[0, 5], 'udźwig: Wieża 0, Górnik 5');
select is(array[private.unit_upkeep(27), private.unit_upkeep(28)], array[20, 2], 'utrzymanie: Wieża 20, Górnik 2 (×2 z ADR 0145)');
select is(array[private.unit_class(27), private.unit_class(28)], array[-1, -1], 'inżynieria poza klasami bojowymi');
select is(private.unit_res_cost(27), '{150, 0, 0, 0}'::bigint[], 'Wieża: 150 drewna');
select is(private.unit_res_cost(28), '{0, 0, 15, 0}'::bigint[], 'Górnik: 15 żywności');
select is(private.unit_goods_cost(27), '{"9": 2}'::jsonb, 'Wieża: 2 mokre skóry');
select is(private.unit_goods_cost(28), '{}'::jsonb, 'Górnik bez towarów');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 27, '[2, "A10", 46]'::jsonb, 'Wieża: epoka III, A10, Warsztat oblężniczy (#662)');
select is(private.unit_rules() -> 28, '[2, "A30", 36]'::jsonb, 'Górnik: epoka III, A30, Kuźnia');
select is(array[private.train_ms(27, 1), private.train_ms(28, 1)], array[150000, 30000]::bigint[],
  'czasy szkolenia na poziomie 1');
select is(private.unit_upkeep(26), 16, 'Trebusz bez zmian (16 od ADR 0145)');

-- ---- drzewko ----
select is(private.tech_tree() -> 'A10', '[2, ["A5"]]'::jsonb, 'A10 Wieże oblężnicze: epoka III, wymaga A5');
select is(private.tech_tree() -> 'A30', '[2, ["A6"]]'::jsonb, 'A30 Sztuka minierska: epoka III, wymaga A6');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 27, 10]]}}', '{"orders": [[1, 6, 0, 0, []]]}'), 0,
  'Wieża w garnizonie nie walczy: siła 0');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 28, 10]]}}', null), 90, 'Górnik: 9 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 28, 10]]}}', '{"orders": [[1, 6, 0, 0, []]]}'), 100,
  'Górnik w garnizonie: 10 na jednostkę');

-- ---- reguły armii w zapisie ----
-- Dwór III.1 (z O1, G1, A7 i G6) i Kuźnia III.1.
create function pg_temp.army(p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 36, 11, 20, 10, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "A1", "A6"]', '[[1, 28, 5]]')), 'unit_locked',
  'Górnik bez A30 odrzucony');
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "A1", "A4", "A5", "A6", "A10", "A30"]',
    '[[1, 27, 1], [2, 28, 5]]')), null::text, 'Wieża z A10 i Górnik z A30 w epoce III przechodzą');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a1071", "role": "authenticated"}', true);
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
