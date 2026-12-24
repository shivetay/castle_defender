-- Testy artylerii epok I–III (#105 PR (b), ADR 0046, migracja `*_artillery.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: serwer zna 27 rodzajów jednostek; Balista (23) to epoka I, A35, Koszary (18), 40 drewna i cięciwa (14);
-- Perriera (24) epoka II, A36, Koszary, 60 drewna; Mangonela (25) i Trebusz (26) epoka III, A9, Kuźnia (36), drewno
-- i żelazo (23). Drzewko zna A35 (I, A2), A36 (II, A35) i A9 (III, A6). Artyleria ma siłę obrony 0 (także w garnizonie),
-- udźwig 0 i utrzymanie 3, 5, 6 i 8. Te same liczby liczy `tests/test_artillery.gd`. Właściciel zapisuje swój zamek
-- z Balistą, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(32);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #622 Pikinier 29 i Hakownik 30, od #623 Drab 31, od #625 Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(array[private.unit_carry(23), private.unit_carry(24), private.unit_carry(25), private.unit_carry(26)],
  array[0, 0, 0, 0], 'machiny bez łupu');
select is(array[private.unit_upkeep(23), private.unit_upkeep(24), private.unit_upkeep(25), private.unit_upkeep(26)],
  array[6, 10, 12, 16], 'utrzymanie 6, 10, 12 i 16 Ży/h (×2, ADR 0145)');
select is(array[private.unit_class(23), private.unit_class(26)], array[-1, -1], 'artyleria poza klasami bojowymi');
select is(private.unit_res_cost(23), '{40, 0, 0, 0}'::bigint[], 'Balista: 40 drewna');
select is(private.unit_res_cost(26), '{120, 0, 0, 0}'::bigint[], 'Trebusz: 120 drewna');
select is(private.unit_goods_cost(23), '{"14": 1}'::jsonb, 'Balista: cięciwa');
select is(private.unit_goods_cost(24), '{"37": 2}'::jsonb, 'Perriera: 2 liny (od #819)');
select is(private.unit_goods_cost(25), '{"23": 10}'::jsonb, 'Mangonela: 10 żelaza');
select is(private.unit_goods_cost(26), '{"23": 20}'::jsonb, 'Trebusz: 20 żelaza');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
-- od #662 (ADR 0089) artylerię szkoli Warsztat oblężniczy (46)
select is(private.unit_rules() -> 23, '[0, "A35", 46]'::jsonb, 'Balista: epoka I, A35, Warsztat oblężniczy');
select is(private.unit_rules() -> 24, '[1, "A36", 46]'::jsonb, 'Perriera: epoka II, A36, Warsztat oblężniczy');
select is(private.unit_rules() -> 25, '[2, "A9", 46]'::jsonb, 'Mangonela: epoka III, A9, Warsztat oblężniczy');
select is(private.unit_rules() -> 26, '[2, "A9", 46]'::jsonb, 'Trebusz: epoka III, A9, Warsztat oblężniczy');
select is(array[private.train_ms(23, 1), private.train_ms(24, 1), private.train_ms(25, 1), private.train_ms(26, 1)],
  array[60000, 80000, 100000, 120000]::bigint[], 'czasy szkolenia na poziomie 1');
select is(private.unit_upkeep(22), 8, 'Kot bez zmian (8 od ADR 0145)');

-- ---- drzewko ----
select is(private.tech_tree() -> 'A35', '[0, ["A2"]]'::jsonb, 'A35 Balista: epoka I, wymaga A2');
select is(private.tech_tree() -> 'A36', '[1, ["A35"]]'::jsonb, 'A36 Machina naciągowa: epoka II, wymaga A35');
select is(private.tech_tree() -> 'A9', '[2, ["A6"]]'::jsonb, 'A9 Machiny przeciwwagowe: epoka III, wymaga A6');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 23, 10], [2, 26, 10]]}}', null), 0,
  'artyleria w obronie nie walczy: siła 0');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 25, 10]]}}', '{"orders": [[1, 6, 0, 0, []]]}'), 0,
  'w garnizonie też 0');

-- ---- reguły armii w zapisie ----
-- Dwór na poziomie `p_manor` (1 = epoka I, 11 = epoka III z O1, G1, A7 i G6), Koszary 1 i Kuźnia 1.
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), '[2, 18, 1, 10, 10, 3, 3]'::jsonb,
        '[3, 36, 11, 20, 10, 2, 2]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(1, '["A2"]', '[[1, 23, 2]]')), 'unit_locked', 'Balista bez A35 odrzucona');
select is(private.castle_army_problem(pg_temp.army(1, '["A2", "A35"]', '[[1, 23, 2]]')), null::text,
  'Balista z A35 w epoce I przechodzi');
select is(private.castle_army_problem(pg_temp.army(11, '["O1", "G1", "A7", "G6", "A1", "A6"]', '[[1, 26, 1]]')),
  'unit_locked', 'Trebusz bez A9 odrzucony');
select is(private.castle_army_problem(pg_temp.army(11, '["O1", "G1", "A7", "G6", "A1", "A6", "A9"]', '[[1, 25, 1], [2, 26, 1]]')),
  null::text, 'Mangonela i Trebusz z A9 w epoce III przechodzą');

-- ---- bilans towarów (ADR 0035) ----
select is((select array_agg(b.need_units order by b.good) filter (where b.good in (14, 23))
    from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 23, 2], [2, 25, 1], [3, 26, 1]]}}', '[]', 0) b),
  '{2, 30}'::bigint[], '2 Balisty, Mangonela i Trebusz: 2 cięciwy i 30 żelaza');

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

-- Zamek epoki I: Dwór 1, Koszary 1, Warsztat oblężniczy 1 (#662), badania A2 i A35, oddziały `p_squads`, zapas cięciw
-- `p_bowstrings`.
create function pg_temp.castle(p_squads jsonb, p_bowstrings integer) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 1, 30, 30, 2, 2], [2, 18, 1, 10, 10, 3, 3], [3, 46, 1, 20, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["A2", "A35"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select case when g = 14 then p_bowstrings else 0 end from generate_series(0, 29) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, integer) to authenticated;

-- Serwer ustawia zapas cięciw bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_bowstrings integer) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_bowstrings) where player_id = '00000000-0000-0000-0000-0000000a1061';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a1061';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a1061'),
  ('00000000-0000-0000-0000-0000000a1062');
-- konto sprzed 20 dni: badania A2 i A35 z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a1061';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a1062', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a1061", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a1061', 77, 8, pg_temp.castle('[]', 0))$$,
  'gracz zakłada zamek epoki I z Koszarami i A35');
reset role;
-- w zbrojowni 3 cięciwy
select pg_temp.server_goods(3);
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 23, 2]]', 1)
  where player_id = '00000000-0000-0000-0000-0000000a1061'$$, '2 Balisty z 2 cięciw przechodzą');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 23, 2]]', 0)
  where player_id = '00000000-0000-0000-0000-0000000a1062' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
