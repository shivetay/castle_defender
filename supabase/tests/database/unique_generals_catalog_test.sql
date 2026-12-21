-- Testy unikalnych generałów w katalogu (#826, migracja `*_unique_generals_catalog.sql`, ADR 0115), pgTAP.
-- Kryteria: rodzaje 12–15 z epoki I w katalogu, nie ze sklepu. Zapis zamku przepuszcza zdobytego (w składzie i
-- w rezerwie, bez opłaty rekrutacji 50), a niezdobytego wycina. Atak dowodzi zdobytym, a komendant obrony może być
-- unikalny. Kontrakt z grą pilnuje test Godota `test_generals_catalog_matches_server`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(10);

select cmp_ok(private.general_max(), '>=', 15, 'rodzaje co najmniej 0..15');
select is(array[private.general_age(12), private.general_age(13), private.general_age(14), private.general_age(15)],
  array[0, 0, 0, 0], 'unikalni z epoki I');
select is((select bool_or(c.shop) from private.generals_catalog() c where c.kind between 12 and 15), false,
  'unikalni (12..15) w katalogu nie są generałami ze sklepu');

insert into public.seasons (starts_at, ends_at) values (now() - interval '50 days', now() - interval '2 hours');
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000826f1');
update public.players set age = 0 where id = '00000000-0000-0000-0000-0000000826f1';
insert into public.player_generals (player_id, kind, season, place)
  values ('00000000-0000-0000-0000-0000000826f1', 15, 1, 1);

select is(private.checked_generals('00000000-0000-0000-0000-0000000826f1',
    '{"roster": [{"kind": 15, "level": 1}, {"kind": 13, "level": 1}], "attack": 15}', 0),
  '{"roster": [{"kind": 15, "level": 1, "xp": 0, "perk": -1}], "attack": 15, "pvp_gold": 0}'::jsonb,
  'zdobyty zostaje, niezdobyty odpada');
select is(private.checked_generals('00000000-0000-0000-0000-0000000826f1',
    '{"roster": [{"kind": 0, "level": 1}], "reserve": [{"kind": 15, "level": 1}], "attack": 0}', 0),
  '{"roster": [{"kind": 0, "level": 1, "xp": 0, "perk": -1}], "attack": 0, "pvp_gold": 0,
    "reserve": [{"kind": 15, "level": 1, "xp": 0, "perk": -1}]}'::jsonb,
  'zdobyty może czekać w rezerwie');
select is(private.checked_generals('00000000-0000-0000-0000-0000000826f1',
    '{"roster": [], "reserve": [{"kind": 14, "level": 1}], "attack": -1}', 0) -> 'reserve', null,
  'niezdobyty nie czeka w rezerwie');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000826f1', '{"roster": [{"kind": 15, "level": 1}]}', 0),
  175::bigint, 'unikalny bez opłaty rekrutacji');
select is(private.castle_general('{"grid": {"buildings": [[1, 5, 1, 30, 30, 4, 4]]},
    "generals": {"roster": [{"kind": 12, "level": 2}]}}', 12),
  '{"kind": 12, "level": 2, "perk": -1}'::jsonb, 'unikalny dowodzi atakiem');
select is(private.defense_problem('{"defense": {"commander": 14}}'), null, 'unikalny komendant obrony w zakresie');
select is(private.defense_problem('{"defense": {"commander": 99}}'), 'bad_defense', 'rodzaj 99 poza katalogiem');

select * from finish();
rollback;
