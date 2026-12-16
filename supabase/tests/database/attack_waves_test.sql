-- Testy fal ataku i rezerw (#691, ADR 0070), uruchamiane przez `supabase test db` (pgTAP). Kryteria: `begin_attack`
-- z `front` przyjmuje 1. falę 1..limit epoki i 2. falę do limitu epoki (razem najwyżej 2 × limit), sprawdza miejsca
-- i utrzymanie dla całej armii, zapisuje fale przy ataku i je oddaje; bez `front` cała armia w limicie epoki jak dotąd.
-- Plan z falami wymaga wersji symulacji z rezerwami, a osłona i start po oddziale nie wychodzą poza falę (rozkazy
-- rezerw: attack_wave_orders_test.sql). Job workera niesie fale, wynik workera
-- `fielded`, a łup unoszą tylko oddziały, które weszły. Bez wyniku workera (shadow/off, `end_attack`) i bez `fielded`
-- capacity łupu ataku z falami liczy najwyżej limit epoki oddziałów. Fale widzi tylko serwer (gracz nie czyta kolumn).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(39);

-- Ranking w paśmie 66 900 (bez prawdziwych graczy), bo testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa. W1: 10 oddziałów po 3 toporniki (Dwór 3, Rybak). W2: 4 × 3 toporniki bez budynków (10 miejsc).
-- W3: 4 × 3 jeźdźców przy Dworze 2 bez Rybaka (20 Ży/h, jeździec je 4). Obcy: gracz bez ataków. Wszyscy w epoce I.
create temp table wave_ids (id uuid primary key) on commit drop;
insert into wave_ids values
  ('00000000-0000-0000-0000-0000000691a1'), ('00000000-0000-0000-0000-0000000691a2'),
  ('00000000-0000-0000-0000-0000000691a3'), ('00000000-0000-0000-0000-0000000691a4');
insert into auth.users (id) select id from wave_ids;
update public.players set attack_rating = 66900, defense_rating = 66900, age = 0 where id in (select id from wave_ids);
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into private.sim_versions (version, supported) values (1000, true), (1001, true)
  on conflict (version) do update set supported = true;

insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000691a1', 6911, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Fale'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [3, 16, 3, 40, 30, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
    'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7"]'::jsonb),
    'recruitment', jsonb_build_object('squads',
      '[[1, 0, 3], [2, 0, 3], [3, 0, 3], [4, 0, 3], [5, 0, 3], [6, 0, 3], [7, 0, 3], [8, 0, 3], [9, 0, 3], [10, 0, 3]]'::jsonb))),
  ('00000000-0000-0000-0000-0000000691a2', 6912, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Ciasny'),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 3], [2, 0, 3], [3, 0, 3], [4, 0, 3]]'::jsonb))),
  ('00000000-0000-0000-0000-0000000691a3', 6913, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Głodny'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 2, 30, 30, 4, 4]]'::jsonb),
    'research', jsonb_build_object('done', '["G18", "G19", "A2", "A43", "A7"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 6, 3], [2, 6, 3], [3, 6, 3], [4, 6, 3]]'::jsonb)));

-- start na bota 0 gracza W1 (poprzednie ataki odsunięte w czasie, żeby limit startów nie blokował kolejnego):
-- wynik jako tekst „front/limit” albo komunikat błędu
create function pg_temp.start(army text, front int) returns text language plpgsql as $$
declare
  r record;
begin
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000000691a1';
  select * into r from public.begin_attack('00000000-0000-0000-0000-0000000691a1', null, 0::smallint, army::jsonb,
    6910, front::smallint);
  return coalesce(r.front::text, 'null') || '/' || coalesce(r.squad_limit::text, 'null');
exception when others then
  return sqlerrm;
end;
$$;
-- start na bota 0 z planem `plan` i wersją symulacji `sim`
create function pg_temp.bot(army text, front int, plan text, sim int) returns text language plpgsql as $$
declare
  r record;
begin
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000000691a1';
  select * into r from public.begin_bot_attack('00000000-0000-0000-0000-0000000691a1', 0::smallint, army::jsonb,
    6910, plan::jsonb, null, sim, front::smallint);
  return coalesce(r.front::text, 'null') || '/' || coalesce(r.squad_limit::text, 'null');
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.err(q text) returns text language plpgsql as $$
begin
  execute q;
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.start(text, int), pg_temp.bot(text, int, text, int), pg_temp.err(text)
  to service_role, authenticated;

-- rozkaz oddziału `squad` z dopiskiem `extra` (osłona albo start po oddziale)
create function pg_temp.order_of(squad int, extra text default '') returns text language sql as $$
  select '{"squad": ' || squad || ', "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, '
    || '"start_value": 0, "retreat": 0, "flank_left": true' || extra || '}'
$$;
grant execute on function pg_temp.order_of(int, text) to service_role;

set local role service_role;

-- ---- limity fal w begin_attack ----
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 5), '5/5',
  '5 + 5 przy limicie epoki I: przyjęte, fale w odpowiedzi');
select is((select array[a.attacker_front, a.attacker_squad_limit] from public.attacks a
    where a.attacker_id = '00000000-0000-0000-0000-0000000691a1' order by a.started_at desc limit 1),
  array[5, 5]::smallint[], 'fale zapisane przy ataku');
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 2), '2/5', '2 + 5: krótsza 1. fala');
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3]]', 3), '3/5', 'z frontem bez rezerw też przyjęte');
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 5), 'bad_army',
  '11 oddziałów ponad 2 × limit epoki');
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 6), 'bad_army', '1. fala ponad limit epoki');
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 2), 'bad_army', '2. fala ponad limit epoki');
select is(pg_temp.start('[[0, 3], [0, 3]]', 3), 'bad_army', '1. fala większa niż armia');
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3]]', 0), 'bad_army', 'pusta 1. fala');
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', null), 'bad_army',
  'bez frontu (starszy klient) cała armia w limicie epoki');
select is(pg_temp.start('[[0, 3], [0, 3], [0, 3]]', null), 'null/null', 'bez frontu w limicie: jak dotąd, bez fal');
select is((select a.attacker_front from public.attacks a
    where a.attacker_id = '00000000-0000-0000-0000-0000000691a1' order by a.started_at desc limit 1),
  null::smallint, 'bez frontu fal nie ma');
select is(pg_temp.err($$select * from public.begin_attack('00000000-0000-0000-0000-0000000691a1', null, 0::smallint,
    '[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 1, 5::smallint)$$), 'bad_army',
  'więcej oddziałów niż pozwalają fale: odrzucone przed zapisem');
select is(pg_temp.err($$select * from public.begin_attack('00000000-0000-0000-0000-0000000691a2', null, 0::smallint,
    '[[0, 3], [0, 3], [0, 3], [0, 3]]', 1, 2::smallint)$$), 'army_over_limit',
  '12 toporników w dwóch falach przy 10 miejscach: miejsca liczą się dla obu fal');
select is(pg_temp.err($$select * from public.begin_attack('00000000-0000-0000-0000-0000000691a3', null, 0::smallint,
    '[[6, 3], [6, 3], [6, 3], [6, 3]]', 1, 2::smallint)$$), 'army_over_upkeep',
  '12 jeźdźców je 48 przy 20 Ży/h: utrzymanie liczy się dla obu fal');
select is((select count(*)::int from public.attacks
    where attacker_id in ('00000000-0000-0000-0000-0000000691a2', '00000000-0000-0000-0000-0000000691a3')),
  0, 'odrzucony start niczego nie zapisuje');

-- ---- plan tylko dla 1. fali (begin_bot_attack = begin_attack + launch_attack) ----
select is(pg_temp.bot('[[0, 3], [0, 3], [0, 3], [0, 3]]', 2, '[' || pg_temp.order_of(1) || ', '
    || pg_temp.order_of(3) || ']', 1001), 'unsupported_version', 'rozkaz dla rezerwy ze starszym packiem (ADR 0174)');
select is(pg_temp.bot('[[0, 3], [0, 3], [0, 3], [0, 3]]', 2, '[' || pg_temp.order_of(1) || ']'
    , 1001) || pg_temp.bot('[[0, 3], [0, 3], [0, 3], [0, 3]]', 2, '[' || pg_temp.order_of(1, ', "escort": 3') || ']', 1001),
  '2/5bad_plan', 'osłona rezerwy');
select is(pg_temp.bot('[[0, 3], [0, 3], [0, 3], [0, 3]]', 2,
    '[' || replace(pg_temp.order_of(1), '"start": 0, "start_value": 0', '"start": 2, "start_value": 3') || ']', 1001),
  'bad_plan', 'start po rezerwie');
select is(pg_temp.bot('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 2, '[' || pg_temp.order_of(1) || ', '
    || replace(pg_temp.order_of(2), '"start": 0, "start_value": 0', '"start": 2, "start_value": 1') || ']', 1001),
  '2/5', 'plan 1. fali ze startem po oddziale 1: przyjęty, fale w odpowiedzi');
select is(pg_temp.bot('[[0, 3], [0, 3], [0, 3], [0, 3]]', 2, '[' || pg_temp.order_of(1) || ']', 1000),
  'unsupported_version', 'fale wymagają symulacji z rezerwami');
select is(pg_temp.bot('[[0, 3], [0, 3]]', null, '[' || pg_temp.order_of(1) || ']', 1000),
  'null/null', 'bez fal stara wersja symulacji jak dotąd');
reset role;

-- ---- worker: fale w jobie, fielded w wyniku, łup tylko z oddziałów na polu ----
create temp table wave_attack on commit drop as
  select a.id from public.attacks a
  where a.attacker_id = '00000000-0000-0000-0000-0000000691a1' and a.attacker_front = 2 and a.orders is not null
  order by a.started_at desc limit 1;
-- zatwierdzony plan w trybie shadow już czeka w kolejce; bez czekania na ruiny
update private.attack_verifications set not_before = now() - interval '1 minute'
where attack_id in (select id from wave_attack);
select is((select array[(j ->> 'front')::int, (j ->> 'squad_limit')::int]
    from (select private.claim_verification('worker-691') as j) q), array[2, 5], 'job workera niesie fale');

select is((select private.checked_verified_result(t, '{"won": true, "percent": 100, "stars": [true, true, true],
    "destroyed_ids": [], "survivors": [3, 3, 3, 3, 3, 3], "ticks": 10, "checksum": 1, "sim_version": 1001, "fielded": 2}') ->> 'fielded'
    from public.attacks t where t.id = (select id from wave_attack)), '2', 'wynik workera zachowuje fielded');
select is((select private.checked_verified_result(t, '{"won": true, "percent": 100, "stars": [true, true, true],
    "destroyed_ids": [], "survivors": [3, 3, 3, 3, 3, 3], "ticks": 10, "checksum": 1, "sim_version": 1001, "fielded": 7}')
    from public.attacks t where t.id = (select id from wave_attack)), null, 'fielded ponad armię: zły wynik');

-- CARRY toporka = 5: 6 oddziałów po 3 unosi 90, 2 oddziały na polu 30 (łup zamku-bota 0 jest większy)
select cmp_ok((select (l[1] + l[2] + l[3] + l[4])::int from (select private.attack_loot(
      jsonb_populate_record(t, jsonb_build_object('verified_result', '{"fielded": 2}'::jsonb)),
      true, 100, '[3, 3, 3, 3, 3, 3]') as l from public.attacks t where t.id = (select id from wave_attack)) q),
  '<=', 30, 'rezerwy, które nie weszły, nie unoszą łupu');
select cmp_ok((select (l[1] + l[2] + l[3] + l[4])::int from (select private.attack_loot(
      jsonb_populate_record(t, jsonb_build_object('verified_result', '{"fielded": 4}'::jsonb)),
      true, 100, '[3, 3, 3, 3, 3, 3]') as l from public.attacks t where t.id = (select id from wave_attack)) q),
  '>', 30, 'rezerwy na polu unoszą łup');

-- bez `fielded` (wynik starszego packa) atak z falami liczy najwyżej limit epoki (5) oddziałów: 75, a nie całą armię
select cmp_ok((select (l[1] + l[2] + l[3] + l[4])::int from (select private.attack_loot(
      jsonb_populate_record(t, jsonb_build_object('verified_result', '{}'::jsonb)),
      true, 100, '[3, 3, 3, 3, 3, 3]') as l from public.attacks t where t.id = (select id from wave_attack)) q),
  '<=', 75, 'brak fielded przy falach: capacity z limitu epoki oddziałów');
select cmp_ok((select (l[1] + l[2] + l[3] + l[4])::int from (select private.attack_loot(
      jsonb_populate_record(t, jsonb_build_object('verified_result', '{}'::jsonb)),
      true, 100, '[3, 3, 3, 3, 3, 3]') as l from public.attacks t where t.id = (select id from wave_attack)) q),
  '>', 60, 'brak fielded przy falach: limit epoki oddziałów unosi łup');
select cmp_ok((select (l[1] + l[2] + l[3] + l[4])::int from (select private.attack_loot(
      jsonb_populate_record(t, jsonb_build_object('verified_result', '{}'::jsonb, 'attacker_front', null,
        'attacker_squad_limit', null)),
      true, 100, '[3, 3, 3, 3, 3, 3]') as l from public.attacks t where t.id = (select id from wave_attack)) q),
  '>', 75, 'atak bez fal bez fielded: cała armia jak dotąd');

-- ---- end_attack (shadow/off, łup z telefonu): capacity najwyżej z limitu epoki oddziałów ----
-- start i koniec ataku W1 na bota 0 (wygrana 100%): suma łupu przyjętego przez serwer albo komunikat błędu.
-- Bot 0 daje najwyżej 100 drewna, kamienia i żywności; 6 × 3 toporniki unoszą 90, 5 oddziałów (limit epoki I) 75.
create function pg_temp.finish(army text, front int, survivors text, loot text, no_front boolean default false)
returns text language plpgsql as $$
declare
  r record;
  v_id uuid;
begin
  perform pg_temp.start(army, front);
  select a.id into v_id from public.attacks a where a.attacker_id = '00000000-0000-0000-0000-0000000691a1'
  order by a.started_at desc limit 1;
  if no_front then
    update public.attacks set attacker_front = null, attacker_squad_limit = null where id = v_id;
  end if;
  select * into r from public.end_attack('00000000-0000-0000-0000-0000000691a1', v_id,
    '{"won": true, "percent": 100, "stars": [true, true, true]}', loot::jsonb, survivors::jsonb);
  return r.status || ' ' || (select sum(x) from unnest(r.loot) x)::text
    || ' ' || (select (l[1] + l[2] + l[3] + l[4])::text from (select a.loot as l from public.attacks a where a.id = v_id) q);
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.finish(text, int, text, text, boolean) to service_role;

set local role service_role;
select is(pg_temp.finish('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 3, '[3, 3, 3, 3, 3, 3]',
    '[30, 30, 30, 0]'), 'finished 75 75', 'shadow: rezerwy spoza pola w survivors nie podbijają łupu');
select is(pg_temp.finish('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 3, '[0, 0, 0, 3, 3, 3]',
    '[15, 15, 15, 0]'), 'finished 45 45', 'shadow: uczciwy wynik (1. fala zginęła, rezerwy weszły) bez zmian');
select is(pg_temp.finish('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 3, '[0, 0, 0, 3, 3, 3]',
    '[30, 30, 30, 0]'), 'loot_too_high', 'łup ponad capacity ocalałych dalej odrzucony');
select is(pg_temp.finish('[[0, 3], [0, 3], [0, 3]]', null, '[3, 3, 3]', '[15, 15, 15, 0]'), 'finished 45 45',
  'bez fal w limicie epoki jak dotąd');
reset role;
-- atak bez fal (attacker_front is null) liczy całą armię jak dotąd: frontu nie zmienia gracz, tylko test
select is(pg_temp.finish('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 3, '[3, 3, 3, 3, 3, 3]',
    '[30, 30, 30, 0]', true), 'finished 90 90', 'bez fal capacity z całej armii jak dotąd');
update private.settings set value = 'off' where key = 'bot_verification_mode';
set local role service_role;
select is(pg_temp.finish('[[0, 3], [0, 3], [0, 3], [0, 3], [0, 3], [0, 3]]', 3, '[3, 3, 3, 3, 3, 3]',
    '[30, 30, 30, 0]'), 'finished 75 75', 'off: rezerwy spoza pola w survivors nie podbijają łupu');
reset role;

-- ---- gracz nie widzi fal ani nie woła funkcji ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000691a1", "role": "authenticated"}', true);
select is(pg_temp.err($$select attacker_front from public.attacks$$),
  'permission denied for table attacks', 'atakujący nie czyta fal (tylko serwer)');
select is(pg_temp.err($$select * from public.begin_attack('00000000-0000-0000-0000-0000000691a1', null, 0::smallint,
    '[[0, 3]]', 1, 1::smallint)$$), 'permission denied for function begin_attack', 'gracz nie zaczyna ataku z pominięciem Edge Function');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000691a4", "role": "authenticated"}', true);
select is((select count(*)::int from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000691a1'), 0,
  'obcy gracz nie widzi cudzych ataków');
reset role;

select * from finish();
rollback;
