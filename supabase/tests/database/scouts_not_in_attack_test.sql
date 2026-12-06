-- Zwiad nie atakuje (#648), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: `begin_attack` z Tropicielem (5) albo Zwiadowcą (14) w armii odrzuca start kodem `bad_army`
-- i niczego nie zapisuje, a ta sama armia bez zwiadu przechodzi. Klient nie woła funkcji wyzwalacza
-- ani nie wstawia ataku sam.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(7);

-- Z = b1: 8 toporników i Tropiciel (S1, bez budynków: 10 miejsc, 20 Ży/h). Zwiadowcy (epoka II)
-- sprawdza wpis ataku wprost, bo wyzwalacz działa na każdy wpis w `public.attacks`. Ranking w paśmie
-- 80 000 (bez prawdziwych graczy), bo testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000b1');
update public.players set attack_rating = 80000, defense_rating = 80000, age = 0 where id = '00000000-0000-0000-0000-0000000000b1';
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000000b1', 31, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Zwiadowczy'),
    'research', jsonb_build_object('done', '["S1"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 8], [2, 5, 1]]'::jsonb)));

-- ---- klient nie woła wyzwalacza i nie zapisuje ataku sam ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000000b1", "role": "authenticated"}', true);
select throws_ok($$select private.attacks_reject_scouts()$$, '42501', null, 'gracz nie woła attacks_reject_scouts');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, attacker_army)
    values ('00000000-0000-0000-0000-0000000000b1', 0, 1, 1, '[[0, 8]]')$$,
  '42501', null, 'gracz nie wstawia ataku sam');
reset role;

set local role service_role;

select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000b1', null, 0::smallint, '[[0, 8], [5, 1]]', 1)$$,
  'P0001', 'bad_army', 'Tropiciel w armii: bad_army');
select is((select count(*)::int from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000000b1'),
  0, 'odrzucony start niczego nie zapisuje');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000b1', null, 0::smallint, '[[0, 8]]', 1)$$,
  'topornicy bez zwiadu przechodzą');
select is((select count(*)::int from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000000b1'),
  1, 'start bez zwiadu zapisany');

reset role;

-- wpis ataku z pominięciem begin_attack (właściciel tabeli): Zwiadowca też odrzucony
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, attacker_army)
    values ('00000000-0000-0000-0000-0000000000b1', 0, 1, 1, '[[0, 1], [14, 1]]')$$,
  'P0001', 'bad_army', 'Zwiadowca w armii: bad_army');

select * from finish();
rollback;
