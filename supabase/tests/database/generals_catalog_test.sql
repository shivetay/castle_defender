-- Testy katalogu generałów na serwerze (#596), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: zakresy rodzaju i perka biorą się z katalogu; rodzaj spoza katalogu odpada przy zapisie zamku,
-- w generale ataku i w żądaniu ataku (`bad_general`); perk z epoki wyższej niż zamek jest zdejmowany, a generał
-- zostaje; komendant obrony spoza katalogu to `bad_defense`; gracz nie czyta katalogu i nie woła funkcji sam.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values ('00000000-0000-0000-0000-0000000596a1'), ('00000000-0000-0000-0000-0000000596b1');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 63300, defense_rating = 63300, age = 0 where id in (select id from test_ids);

-- zamek epoki I i zamek epoki II (Dwór poz. 6 i badania O1, G1, A7), oba z Łowczym poz. 3 z perkiem Ostrożny (1, epoka II)
create temp table castles_596 on commit drop as select
  '{"grid": {"buildings": [[1, 5, 3, 0, 0, 4, 4]]}, "research": {"done": []},
    "generals": {"roster": [{"kind": 1, "level": 3, "perk": 1}, {"kind": 99, "level": 1}]}}'::jsonb as age1,
  '{"grid": {"buildings": [[1, 5, 6, 0, 0, 4, 4]]}, "research": {"done": ["O1", "G1", "A7"]},
    "generals": {"roster": [{"kind": 1, "level": 3, "perk": 1}]}}'::jsonb as age2;

-- ---- katalog ----
select is(private.general_max(), 27, 'rodzaje 0..27 (Wieszcz #599, epoka II #600, epoka III #789, unikalni #826, epoka IV #111, epoka V #114, epoka VI #117)');
select is(private.general_perk_max(), 17, 'perki 0..17 (#117)');
select is(private.general_age(0), 0, 'Wódz z epoki I');
select is(private.general_perk_age(1), 1, 'Ostrożny z epoki II');
select is(private.general_age(99), 2147483647, 'rodzaj spoza katalogu niedostępny');
select is((select count(*)::integer from private.generals_catalog() where shop), 9, 'generałowie ze sklepu: Wieszcz, Rycerz najemny, Komtur, Kondotier, Starosta barbakanu, Rotmistrz najemny, Obrońca bastionu, Generał artylerii i Pułkownik gwardii (#599, #600, #789, #111, #114, #117)');

-- ---- generał ataku ----
select is(private.castle_age((select age1 from castles_596)), 0::smallint, 'zamek epoki I');
select is(private.castle_age((select age2 from castles_596)), 1::smallint, 'zamek epoki II');
select is(private.castle_general((select age1 from castles_596), 1), '{"kind": 1, "level": 3, "perk": -1}'::jsonb,
  'perk z epoki II w zamku epoki I zdjęty');
select is(private.castle_general((select age2 from castles_596), 1), '{"kind": 1, "level": 3, "perk": 1}'::jsonb,
  'perk z epoki II w zamku epoki II zostaje');
select is(private.castle_general((select age1 from castles_596), 99), null, 'rodzaj spoza katalogu: bez generała');

-- ---- zapis zamku ----
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000596a1',
  '{"roster": [{"kind": 99, "level": 1}, {"kind": 0, "level": 1}], "attack": 99}', 0) -> 'roster'), 1,
  'rodzaj spoza katalogu odpada, Wódz zostaje');
select is(private.checked_generals('00000000-0000-0000-0000-0000000596a1',
  '{"roster": [{"kind": 0, "level": 1}], "attack": 99}', 0) -> 'attack', '-1'::jsonb, 'atak rodzajem spoza katalogu: -1');

-- ---- żądanie ataku i obrona ----
set local role service_role;
select throws_ok($$select * from public.launch_attack('00000000-0000-0000-0000-0000000596a1',
    gen_random_uuid(), '[]', 99)$$, 'P0001', 'bad_general', 'launch_attack: rodzaj spoza katalogu');
reset role;
select is(private.defense_problem('{"defense": {"commander": 2}}'), null, 'komendant z katalogu');
select is(private.defense_problem('{"defense": {"commander": 99}}'), 'bad_defense', 'komendant spoza katalogu');

-- ---- uprawnienia ----
set local role authenticated;
select throws_ok($$select * from private.generals_catalog()$$, '42501', null, 'gracz nie czyta katalogu');
reset role;

select * from finish();
rollback;
