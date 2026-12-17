-- Testy progu siły w doborze i ochrony do gotowości zamku (#1185, ADR 0181, migracja `*_weak_castle_protection.sql`), pgTAP.
-- Kryteria: cel ma co najmniej 10% siły atakującego w doborze, zwiadzie i przy starcie ataku, także gdy innych celów
-- nie ma; siła liczy się z każdego zapisu zamku, a klient jej nie czyta i nie zmienia. Ochrona trwa co najmniej 24 h,
-- potem do siły 50, 15 budynków albo epoki II, a raz osiągnięta gotowość się nie cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(38);

-- Elo w paśmie 110 000, w którym nie ma prawdziwych graczy (jak w match_targets_test.sql).
-- S = 85a1 (siła 1000), W = 85b1 (siła 99), G = 85b2 (siła 100), N = 85c1 (nowy gracz).
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids select ('00000000-0000-0000-0000-00000118' || k)::uuid
from unnest(array['85a1', '85b1', '85b2', '85c1']) k;
insert into auth.users (id) select id from test_ids;

create function pg_temp.castle(p_men integer, p_buildings integer, p_done jsonb default '[]') returns jsonb
language sql as $$
  select jsonb_build_object(
    'profile', '{"castle_name": "Gród"}'::jsonb,
    'grid', jsonb_build_object('buildings',
      (select jsonb_agg(jsonb_build_array(i, case when i = 1 then 5 else 25 end, 1, i * 3, 10, 2, 2))
        from generate_series(1, p_buildings) i)),
    'research', jsonb_build_object('done', p_done),
    'recruitment', jsonb_build_object('squads', jsonb_build_array(jsonb_build_array(1, 0, p_men))))
$$;
create function pg_temp.until_of(p_id uuid) returns timestamptz language sql as $$
  select n.until from public.newcomer_protection n where n.player_id = p_id
$$;
-- Zapis zamku nowego gracza. Reguły zapisu (bilans, budowa) mają własne testy, więc zostaje tylko badany wyzwalacz.
create function pg_temp.save(p_data jsonb) returns void language plpgsql as $$
begin
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-0000011885c1';
end;
$$;
create function pg_temp.protect(p_min interval) returns void language sql as $$
  update public.newcomer_protection set until = 'infinity', min_until = now() + p_min
  where player_id = '00000000-0000-0000-0000-0000011885c1'
$$;

-- ---- rozbudowany zamek: granice ----
select ok(not private.castle_grown(pg_temp.castle(0, 14)), '14 budynków: jeszcze nie');
select ok(private.castle_grown(pg_temp.castle(0, 15)), '15 budynków');
select ok(private.castle_grown('{"grid": {"buildings": [[1, 5, 6, 30, 30, 4, 4]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14"]}}')
  = (private.castle_age('{"grid": {"buildings": [[1, 5, 6, 30, 30, 4, 4]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14"]}}') >= 1),
  'epoka zamku decyduje tak samo jak castle_age');
select ok(not private.castle_grown('{"grid": {"buildings": 5}}'), 'zepsuta siatka nie rzuca błędu');
select ok(not private.castle_grown('{}'), 'pusty zapis: nie');

-- ---- zapis zamku ----
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_newcomer;
alter table public.castles enable trigger castles_strength;

insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 1185, 12, pg_temp.castle(1, 1) from test_ids t where t.id <> '00000000-0000-0000-0000-0000011885c1';
select is((select strength from private.castle_strength where player_id = '00000000-0000-0000-0000-0000011885a1'), 11,
  'siła z pierwszego zapisu (1 Chłop = 11)');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000011885c1", "role": "authenticated"}', true);
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000011885c1', 1185, 12, pg_temp.castle(1, 5));
select is(pg_temp.until_of('00000000-0000-0000-0000-0000011885c1'), 'infinity'::timestamptz, 'słaby zamek: ochrona bez końca');
select is(public.newcomer_protection_left(), 86400, 'gra dostaje najwyżej 24 h');
select pg_temp.save(pg_temp.castle(5, 5));
select is((select strength from private.castle_strength where player_id = '00000000-0000-0000-0000-0000011885c1'), 55,
  'siła odświeża się z zapisem');
select is(pg_temp.until_of('00000000-0000-0000-0000-0000011885c1'), now() + interval '24 hours',
  'gotowy w pierwszej dobie: ochrona do końca 24 h');
select pg_temp.save(pg_temp.castle(0, 5));
select is(pg_temp.until_of('00000000-0000-0000-0000-0000011885c1'), now() + interval '24 hours',
  'spadek siły nie przedłuża ochrony');

select pg_temp.protect(interval '-1 hour');
select pg_temp.save(pg_temp.castle(4, 14));
select is(pg_temp.until_of('00000000-0000-0000-0000-0000011885c1'), 'infinity'::timestamptz, 'po dobie zamek z siłą 44 i 14 budynkami dalej chroniony');
select is((select count(*)::int from private.match_candidates('00000000-0000-0000-0000-0000011885a1')
  where id = '00000000-0000-0000-0000-0000011885c1'), 0, 'i nie jest celem');
select pg_temp.save(pg_temp.castle(0, 15));
select is(pg_temp.until_of('00000000-0000-0000-0000-0000011885c1'), now(), 'po dobie gotowy zamek: koniec od razu');
select ok((select grown from private.castle_strength where player_id = '00000000-0000-0000-0000-0000011885c1'),
  'zamek z 15 budynkami jest rozbudowany');
select is(public.newcomer_protection_left(), 0, 'gra widzi koniec');
select pg_temp.save(pg_temp.castle(0, 1));
select is(pg_temp.until_of('00000000-0000-0000-0000-0000011885c1'), now(), 'rozbiórka nie przywraca ochrony');
select set_config('request.jwt.claims', '', true);

-- ---- siła liczy się tylko wtedy, gdy zmieniło się to, od czego zależy ----
update private.castle_strength set strength = 7 where player_id = '00000000-0000-0000-0000-0000011885c1';
select pg_temp.save(pg_temp.castle(0, 1) || '{"economy": {"amounts": [5, 0, 0, 0]}}');
select is((select strength from private.castle_strength where player_id = '00000000-0000-0000-0000-0000011885c1'), 7,
  'zapis samych zapasów nie liczy siły');
select pg_temp.save(pg_temp.castle(0, 1) || '{"defense": {"traps": [[0, 12, 12, 0]]}}');
select is((select strength from private.castle_strength where player_id = '00000000-0000-0000-0000-0000011885c1'), 6,
  'zmiana pułapek liczy siłę od nowa');
delete from private.castle_strength where player_id = '00000000-0000-0000-0000-0000011885c1';
select pg_temp.save(pg_temp.castle(0, 1) || '{"defense": {"traps": [[0, 12, 12, 0]]}}');
select is((select strength from private.castle_strength where player_id = '00000000-0000-0000-0000-0000011885c1'), 6,
  'brak wiersza siły uzupełnia każdy zapis');

-- ---- próg siły ----
update public.players set age = 0, attack_rating = 110000, defense_rating = 110000 where id in (select id from test_ids);
delete from public.castles where player_id = '00000000-0000-0000-0000-0000011885c1';
update private.castle_strength s set strength = v.n
from (values ('a1', 1000), ('b1', 99), ('b2', 100)) v(k, n)
where s.player_id = ('00000000-0000-0000-0000-0000011885' || v.k)::uuid;
create function pg_temp.sees(p_from text, p_to text) returns boolean language sql as $$
  select exists (select 1 from private.match_candidates(('00000000-0000-0000-0000-0000011885' || p_from)::uuid) c
    where c.id = ('00000000-0000-0000-0000-0000011885' || p_to)::uuid)
$$;
create function pg_temp.opens(p_from text, p_to text) returns boolean language sql as $$
  select private.match_open(('00000000-0000-0000-0000-0000011885' || p_from)::uuid,
    ('00000000-0000-0000-0000-0000011885' || p_to)::uuid)
$$;
select ok(not pg_temp.sees('a1', 'b1'), '9,9% siły: nie jest celem, choć Elo równe');
select ok(pg_temp.sees('a1', 'b2'), 'równo 10% siły: jest celem');
select ok(not pg_temp.opens('a1', 'b1'), 'start na za słabego odpada, choć celów jest mniej niż 3');
select ok(pg_temp.opens('a1', 'b2'), 'start na 10% przechodzi');
select ok(pg_temp.opens('b1', 'a1'), 'słabszy może zaatakować mocniejszego');
select ok(not private.scout_target_open('00000000-0000-0000-0000-0000011885a1', '00000000-0000-0000-0000-0000011885b1'),
  'zwiad na za słabego odpada');
select ok(not private.match_open('00000000-0000-0000-0000-0000011885a1', gen_random_uuid()), 'nieznany cel: nie');
select ok(private.match_fair(2147483647, 2147483647, true) and not private.match_fair(2147483647, 0, false), 'bez przepełnienia');
-- rozbudowany zamek bez obrony liczy się jak siła 50
update private.castle_strength set strength = 0, grown = true where player_id = '00000000-0000-0000-0000-0000011885b1';
update private.castle_strength set strength = 500 where player_id = '00000000-0000-0000-0000-0000011885a1';
select ok(pg_temp.sees('a1', 'b1') and pg_temp.opens('a1', 'b1'), 'rozbudowany zamek bez obrony jest celem dla siły 500');
update private.castle_strength set strength = 501 where player_id = '00000000-0000-0000-0000-0000011885a1';
select ok(not pg_temp.sees('a1', 'b1') and not pg_temp.opens('a1', 'b1'), 'a dla siły 501 już nie');
update private.castle_strength set strength = 500 where player_id = '00000000-0000-0000-0000-0000011885a1';
update private.castle_strength set grown = false where player_id = '00000000-0000-0000-0000-0000011885b1';
select ok(not pg_temp.sees('a1', 'b1'), 'mały zamek bez obrony nie jest celem');
select is(array[private.match_gap(-100, 5000), private.match_gap(101, 0), private.match_gap(-300, -40),
  private.match_gap(500, 2147483647)], array[100, 101, 141, 2147483646], 'odległość: Elo do 100, dalej różnica siły');

-- ---- uprawnienia ----
set local role authenticated;
select throws_ok($$select * from private.castle_strength$$, '42501', null, 'gracz nie czyta siły zamków');
select throws_ok($$select private.match_open('00000000-0000-0000-0000-0000011885a1', '00000000-0000-0000-0000-0000011885b2')$$,
  '42501', null, 'gracz nie woła match_open');
select throws_ok($$update public.newcomer_protection set min_until = now() + interval '1 year'$$, '42501', null,
  'gracz nie zmieni min_until');
reset role;
set local role service_role;
select lives_ok($$select private.match_open('00000000-0000-0000-0000-0000011885a1', '00000000-0000-0000-0000-0000011885b2')$$,
  'service_role liczy zasięg');
select throws_ok($$update private.castle_strength set strength = 0$$, '42501', null, 'service_role nie zapisuje siły');
reset role;

-- siła znika z kontem
delete from auth.users where id = '00000000-0000-0000-0000-0000011885b1';
select is((select count(*)::int from private.castle_strength where player_id = '00000000-0000-0000-0000-0000011885b1'), 0,
  'usunięte konto nie zostawia siły');

select * from finish();
rollback;
