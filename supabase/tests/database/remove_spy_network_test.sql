-- Usunięcie S8 Sieci szpiegów (migracja `*_remove_spy_network.sql`): serwer jej nie zna, a
-- `private.refund_spy_network` zwraca koszt zamkom, które za nią zapłaciły, i nie rusza pozostałych.
-- Gracz nie woła tej funkcji. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(15);

select ok(not private.tech_tree() ? 'S8', 'drzewko bez S8');
select ok(not private.research_tech() ? 'S8', 'tabela kosztów bez S8');
select is(private.castle_research_problem('{"research": {"done": ["S8"]}}'), 'bad_research',
  'zapis z S8 jest odrzucony');

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a5801'),
  ('00000000-0000-0000-0000-0000000a5802'),
  ('00000000-0000-0000-0000-0000000a5803'),
  ('00000000-0000-0000-0000-0000000a5804'),
  ('00000000-0000-0000-0000-0000000a5805');
-- zamki sprzed migracji: wyzwalacze wyłączone, bo serwer już nie przyjmie S8
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a5801', 1, 8, '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["S1", "S8"]}, "economy": {"amounts": [10, 20, 30, 40]}}'),
  ('00000000-0000-0000-0000-0000000a5802', 2, 8, '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["S1"], "active": {"code": "S8"}}, "economy": {"amounts": [10, 20, 30, 40]}}'),
  ('00000000-0000-0000-0000-0000000a5803', 3, 8, '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["S1"]}, "economy": {"amounts": [10, 20, 30, 40]}}'),
  -- z Magazynem V.5 (rodzaj 25), żeby pojemność nie przycięła zwrotu
  ('00000000-0000-0000-0000-0000000a5804', 4, 8, '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 25, 20, 10, 10, 2, 2]]},
    "research": {"done": ["S1"], "active": {"code": "A1"}, "queue": ["S8"]}, "economy": {"amounts": [10, 20, 30, 40]}}'),
  ('00000000-0000-0000-0000-0000000a5805', 5, 8, '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 25, 20, 10, 10, 2, 2]]},
    "research": {"done": ["S1"], "active": {"code": "S8"}, "queue": ["A39"]}, "economy": {"amounts": [10, 20, 30, 40]}}');
select private.refund_spy_network();
-- drugi przebieg nic już nie znajduje, więc nie może zwrócić dwa razy
select private.refund_spy_network();
alter table public.castles enable trigger user;

-- oczekiwane zapasy to koszt S8 dodany i przycięty do pojemności magazynu
select is((select data -> 'research' -> 'done' from public.castles where player_id = '00000000-0000-0000-0000-0000000a5801'),
  '["S1"]'::jsonb, 'zbadana S8 znika');
select is((select data -> 'economy' -> 'amounts' from public.castles where player_id = '00000000-0000-0000-0000-0000000a5801'),
  private.amounts_with_delta('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]}, "economy": {"amounts": [10, 20, 30, 40]}}',
    '{5760, 3455, 13820, 0}'), 'zbadana S8: koszt wraca');
select ok(not (select data -> 'research' ? 'active' from public.castles
  where player_id = '00000000-0000-0000-0000-0000000a5802'), 'trwające badanie S8 znika');
select is((select data -> 'economy' -> 'amounts' from public.castles where player_id = '00000000-0000-0000-0000-0000000a5802'),
  (select data -> 'economy' -> 'amounts' from public.castles where player_id = '00000000-0000-0000-0000-0000000a5801'),
  'trwające S8: ten sam zwrot');
select is((select data -> 'economy' -> 'amounts' from public.castles where player_id = '00000000-0000-0000-0000-0000000a5803'),
  '[10, 20, 30, 40]'::jsonb, 'zamek bez S8 bez zmian');

select is((select data -> 'research' -> 'queue' from public.castles where player_id = '00000000-0000-0000-0000-0000000a5804'),
  '[]'::jsonb, 'S8 znika z kolejki, trwające badanie zostaje');
select is((select data -> 'economy' -> 'amounts' from public.castles where player_id = '00000000-0000-0000-0000-0000000a5804'),
  '[5770, 3475, 13850, 40]'::jsonb, 'S8 z kolejki: koszt wraca raz');
select ok(not (select data -> 'research' ?| array['active', 'queue'] from public.castles
  where player_id = '00000000-0000-0000-0000-0000000a5805'), 'trwające S8 bez drugiego slotu: kolejka też znika');
select is((select data -> 'economy' -> 'amounts' from public.castles where player_id = '00000000-0000-0000-0000-0000000a5805'),
  '[5860, 3505, 13930, 40]'::jsonb, 'wraca S8 i koszt badania z kolejki (A39: 90, 30, 80)');
select ok(not has_function_privilege('service_role', 'private.refund_spy_network()', 'execute'),
  'service_role nie wywoła zwrotu');

set local role authenticated;
select throws_ok($$select private.refund_spy_network()$$, '42501', null, 'gracz nie wywoła zwrotu');
reset role;
set local role anon;
select throws_ok($$select private.refund_spy_network()$$, '42501', null, 'anon nie wywoła zwrotu');
reset role;

select * from finish();
rollback;
