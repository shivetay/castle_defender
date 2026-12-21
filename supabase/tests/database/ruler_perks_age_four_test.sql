-- Testy perków władcy epoki IV (#644, ADR 0203, migracja `*_ruler_perks_age_four.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer liczy poziom 4 linii z badań od epoki IV zamku (w epoce III działa poziom 3);
-- drzewko i koszt znają A65, O31, G34 i U17; Uczony skraca czas badań do 85% w pełnych sekundach, a wyzwalacz przyjmuje
-- krótszy czas tylko u właściciela z Uczonym (bez perka `research_too_fast`), obcy gracz cudzego zamku nie zmieni;
-- Niezłomny daje obrońcy tarczę 12 h zamiast 8 h; Pogromca murów i Uczony liczą łup i złoto jak Łupieżca i Kupiec;
-- perków poziomu 4 nie stawia się w kolejce badań; gracz nie woła nowych funkcji serwera. Te same liczby pilnuje `tests/test_ruler_perks_age_four.gd`.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(40);

-- Zamek z Dworem na poziomie `p_manor` (16: epoka IV), przejściami epok I–IV i badaniami `p_done`.
create function pg_temp.aged(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', '["O1", "G1", "A7", "G6", "A12"]'::jsonb || p_done))
$$;

-- ---- perk z badań (RulerPerks.from_done) ----
select is(private.castle_ruler_perk(pg_temp.aged(16, '["A60", "A61", "A62", "A65"]')), 14::smallint, 'A65: Pogromca murów');
select is(private.castle_ruler_perk(pg_temp.aged(16, '["O23", "O24", "O28", "O31"]')), 15::smallint, 'O31: Niezłomny');
select is(private.castle_ruler_perk(pg_temp.aged(16, '["G25", "G26", "G27", "G34"]')), 16::smallint, 'G34: Uczony');
select is(private.castle_ruler_perk(pg_temp.aged(16, '["U14", "U15", "U16", "U17"]')), 17::smallint, 'U17: Charyzma');
select is(private.castle_ruler_perk(pg_temp.aged(15, '["A60", "A61", "A62", "A65"]')), 8::smallint,
  'poziom 4 w epoce III: Oblegający');
select is(private.castle_ruler_perk(pg_temp.aged(16, '["G25", "G26", "G34"]')), 4::smallint, 'poziom 4 bez poziomu 3: Budowniczy');
select is(private.castle_ruler_perk(pg_temp.aged(16, '["U14", "U15", "U16", "U17", "S14", "A63"]')), 12::smallint,
  'perk zamiany zastępuje poziom 4');

-- ---- drzewko, koszt i czas ----
select is(private.tech_tree() -> 'A65', '[3, ["A62"]]'::jsonb, 'A65: epoka IV, wymaga A62');
select is(private.tech_tree() -> 'O31', '[3, ["O28"]]'::jsonb, 'O31: epoka IV, wymaga O28');
select is(private.tech_tree() -> 'G34', '[3, ["G27"]]'::jsonb, 'G34: epoka IV, wymaga G27');
select is(private.tech_tree() -> 'U17', '[3, ["U16"]]'::jsonb, 'U17: epoka IV, wymaga U16');
select is(private.tech_tree() -> 'U8', '[3, ["U5"]]'::jsonb, 'U8 z poprzedniej wersji drzewka zostaje');
select is(private.research_tech_cost('G34'), array[11520, 5760, 5760, 0]::bigint[], 'koszt G34, bez złota');
select is(private.research_scholar_ms(93000), 79000::bigint, 'Uczony: 93 s × 85% = 79,05 s → 79 s');
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "A39"}, "queue": ["G34"]}}'),
  'bad_research_queue', 'perk władcy poziomu 4 w kolejce odrzucony');

-- ---- Uczony w czasie badań ----
select is(private.research_head_ms(pg_temp.aged(16, '["G25", "G26", "G27", "G34"]') || '{"research": {"done": ["O1", "G1", "A7", "G6", "A12", "G25", "G26", "G27", "G34"], "active": {"code": "A1"}}}'),
  51000::bigint, 'badanie w toku z Uczonym: kredyt 51 s');
select is(private.research_head_ms(pg_temp.aged(16, '[]') || '{"research": {"done": ["O1", "G1", "A7", "G6", "A12", "G25", "G26", "G27"], "active": {"code": "G34"}}}'),
  26640000::bigint, 'samo G34 w toku: pełny czas');
select is(private.research_level_need_ms(pg_temp.aged(16, '["G25", "G26", "G27", "G34"]'),
    pg_temp.aged(16, '["G25", "G26", "G27", "G34", "A1"]')), -9000::numeric, 'A1 z Uczonym: ulga 9 s');
select is(private.research_level_need_ms(pg_temp.aged(16, '["G25", "G26", "G27"]'),
    pg_temp.aged(16, '["G25", "G26", "G27", "A1"]')), 0::numeric, 'A1 z Kupcem: bez ulgi');
select is(private.research_level_need_ms(pg_temp.aged(16, '["G25", "G26", "G27"]'),
    pg_temp.aged(16, '["G25", "G26", "G27", "G34", "A1"]')), -9000::numeric, 'G34 i A1 w jednym zapisie: ulga tylko za A1');

-- ---- zapis zamku przez gracza: właściciel z Uczonym tak, bez perka za szybko, obcy nie ----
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

-- Dwór (rodzaj 5) na poziomie `p_manor` z badaniami epok I–III (z A12, G32, U1–U3 i U5), linią Gospodarnego do G27
-- oraz `p_extra`.
create function pg_temp.castle(p_manor integer, p_extra text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "U1", "U3", "G30", "G31", "G22", "G23", "G32", "U5", "G25", "G26", "G27"]'::jsonb
      || p_extra::jsonb), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
grant execute on function pg_temp.castle(integer, text) to authenticated;

create function pg_temp.age_castle(p_player uuid, p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = p_player;
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000644a1'),  -- gracz z Uczonym
  ('00000000-0000-0000-0000-0000000644b1');  -- gracz z Kupcem
-- konta sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days'
  where id in ('00000000-0000-0000-0000-0000000644a1', '00000000-0000-0000-0000-0000000644b1');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000644a1", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000644a1', 6441, 8,
   pg_temp.castle(15, '[]') || '{"queue": {"orders": [{"building_id": 1, "level": 16}]}}'::jsonb)$$,
  'A zakłada zamek z Dworem III.5 i Kupcem');
select lives_ok($$update public.castles set data = pg_temp.castle(16, '[]')
  where player_id = '00000000-0000-0000-0000-0000000644a1'$$, 'A przebudowuje Dwór na IV.1');
reset role;
-- G34 trwa 7,4 h: pełny czas, bo perk daje dopiero koniec badania
select pg_temp.age_castle('00000000-0000-0000-0000-0000000644a1', interval '8 hours');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["G34"]')
  where player_id = '00000000-0000-0000-0000-0000000644a1'$$, 'A kończy G34 po 8 h');
reset role;
select is(private.castle_ruler_perk((select c.data from public.castles c
  where c.player_id = '00000000-0000-0000-0000-0000000644a1')), 16::smallint, 'A ma Uczonego');
-- U8 trwa 7,4 h, z Uczonym 6 h 17 min 24 s; po 6,5 h przechodzi tylko z Uczonym (tolerancja 5 minut)
select pg_temp.age_castle('00000000-0000-0000-0000-0000000644a1', interval '6 hours 30 minutes');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["G34", "U8"]')
  where player_id = '00000000-0000-0000-0000-0000000644a1'$$, 'Uczony: U8 po 6,5 h przechodzi');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000644b1", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000644b1', 6442, 8,
   pg_temp.castle(15, '[]') || '{"queue": {"orders": [{"building_id": 1, "level": 16}]}}'::jsonb)$$,
  'B zakłada zamek z Dworem III.5 i Kupcem');
select lives_ok($$update public.castles set data = pg_temp.castle(16, '[]')
  where player_id = '00000000-0000-0000-0000-0000000644b1'$$, 'B przebudowuje Dwór na IV.1');
reset role;
select pg_temp.age_castle('00000000-0000-0000-0000-0000000644b1', interval '6 hours 30 minutes');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(16, '["U8"]')
  where player_id = '00000000-0000-0000-0000-0000000644b1'$$, 'PT422', 'research_too_fast',
  'bez Uczonego U8 po 6,5 h odrzucona');
select is_empty($$update public.castles set data = pg_temp.castle(16, '["G34", "U8", "U17"]')
  where player_id = '00000000-0000-0000-0000-0000000644a1' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.research_scholar_ms(1000)$$, '42501', null, 'gracz nie wywoła research_scholar_ms');
select throws_ok($$select private.defense_shield_hours('00000000-0000-0000-0000-0000000644b1')$$, '42501', null,
  'gracz nie wywoła defense_shield_hours');
select throws_ok($$select private.research_scholar_discount_ms('{}', '{}')$$, '42501', null,
  'gracz nie wywoła research_scholar_discount_ms');
reset role;

-- ---- Niezłomny: tarcza po przegranej obronie 12 h zamiast 8 h ----
-- skutki ataków od razu (tryb shadow), także gdy projekt w chmurze ma enforce
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000644c1'),  -- atakujący
  ('00000000-0000-0000-0000-0000000644d1'),  -- obrońca z Niezłomnym
  ('00000000-0000-0000-0000-0000000644e1');  -- obrońca z Gospodarzem grodu III
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000644c1', 6443, 12, pg_temp.aged(16, '[]')),
  ('00000000-0000-0000-0000-0000000644d1', 6444, 12, pg_temp.aged(16, '["O23", "O24", "O28", "O31"]')),
  ('00000000-0000-0000-0000-0000000644e1', 6445, 12, pg_temp.aged(16, '["O23", "O24", "O28"]'));
set local session_replication_role = origin;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00000644aaa1', '00000000-0000-0000-0000-0000000644c1',
    '00000000-0000-0000-0000-0000000644d1', 6444, 1, '{}', pg_temp.aged(16, '["O23", "O24", "O28", "O31"]'),
    '[[0, 10], [0, 10]]');
update public.attacks set launched_at = now() where id = '00000000-0000-0000-0000-00000644aaa1';
set local role service_role;
select is((select shield_until from public.end_attack('00000000-0000-0000-0000-0000000644c1',
    '00000000-0000-0000-0000-00000644aaa1', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[0, 0, 0, 0]', '[10, 10]')), now() + interval '12 hours', 'Niezłomny: tarcza 12 h');
reset role;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00000644aaa2', '00000000-0000-0000-0000-0000000644c1',
    '00000000-0000-0000-0000-0000000644e1', 6445, 1, '{}', pg_temp.aged(16, '["O23", "O24", "O28"]'),
    '[[0, 10], [0, 10]]');
update public.attacks set launched_at = now() where id = '00000000-0000-0000-0000-00000644aaa2';
set local role service_role;
select is((select shield_until from public.end_attack('00000000-0000-0000-0000-0000000644c1',
    '00000000-0000-0000-0000-00000644aaa2', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[0, 0, 0, 0]', '[10, 10]')), now() + interval '8 hours', 'Gospodarz grodu III: tarcza 8 h');
reset role;
select is((select s.until from public.shields s where s.player_id = '00000000-0000-0000-0000-0000000644d1'),
  now() + interval '12 hours', 'tarcza Niezłomnego zapisana');
select is(private.defense_shield_hours('00000000-0000-0000-0000-0000000644e1'), 8, 'bez Niezłomnego 8 h');

-- ---- Pogromca murów w łupie ----
-- Pogromca murów jak Łupieżca (+15% łupu z PvP): ten sam atak w wyniku workera, z kopią zamku z zapasami.
-- Zapasy są małe, żeby łup nie doszedł do udźwigu armii (2 × 10 ludzi unosi 100): bez perka 300 × 50% × 20% × 60%
-- = 18 każdego surowca (72), z perkiem 18 × 115 / 100 = 20 (80). Przy 1000 oba łupy ucina udźwig do 25.
create function pg_temp.loot(p_perk integer) returns integer[] language sql as $$
  select private.attack_loot(jsonb_populate_record(t, jsonb_build_object('attacker_ruler_perk', p_perk,
      'castle_snapshot', pg_temp.aged(16, '[]') || '{"economy": {"amounts": [300, 300, 300, 300]}}'::jsonb)),
    true, 60, '[10, 10]')
  from public.attacks t where t.id = '00000000-0000-0000-0000-00000644aaa1'
$$;
select is(pg_temp.loot(14), pg_temp.loot(1), 'Pogromca murów: łup jak Łupieżca');
select is(pg_temp.loot(14), array[20, 20, 20, 20], 'Pogromca murów: łup +15% (bez perka 18 każdego surowca)');

-- ---- Niezłomny w wyniku workera ----
-- `apply_attack_outcome` (tryb enforce) daje tarczę z tego samego `private.defense_shield_hours` co `end_attack`.
-- Atak `finished` ma już wynik klienta i czas końca (CHECK `attacks_finished_has_result` działa też w trybie replica).
delete from public.shields where player_id = '00000000-0000-0000-0000-0000000644d1';
set local session_replication_role = replica;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army, status, result, finished_at, verification, verified_result)
  values ('00000000-0000-0000-0000-00000644aaa3', '00000000-0000-0000-0000-0000000644c1',
    '00000000-0000-0000-0000-0000000644d1', 6444, 1, '{}', pg_temp.aged(16, '["O23", "O24", "O28", "O31"]'),
    '[[0, 10], [0, 10]]', 'finished', '{"won": true, "percent": 60, "stars": [false, true, true]}', now(), 'verified',
    '{"won": true, "percent": 60, "stars": [false, true, true], "survivors": [10, 10], "destroyed_ids": []}');
set local session_replication_role = origin;
select ok(private.apply_attack_outcome('00000000-0000-0000-0000-00000644aaa3'), 'wynik workera przyjęty');
select is((select s.until from public.shields s where s.player_id = '00000000-0000-0000-0000-0000000644d1'),
  now() + interval '12 hours', 'Niezłomny: tarcza 12 h z wyniku workera');

select * from finish();
rollback;
