-- Testy nowego budynku od wybranej epoki zamku (#664, ADR 0064, migracja `*_build_from_age_level.sql`), uruchamiane
-- przez `supabase test db` (pgTAP). Kryteria: zlecenie nowego budynku (plac budowy, poziom 0 w siatce) liczy wszystkie
-- poziomy od startu rodzaju do poziomu zlecenia w koszcie (`private.build_paid`, `private.build_flow`), a czas
-- zlecenia w toku (`private.queue_head_ms`) to poziom wejścia ×2 (#950), tak samo jak postawiony budynek po ukończeniu, więc ukończenie niczego nie
-- dolicza, a anulowanie zwraca całość. Ulepszenie liczy dalej jeden poziom, a zlecenie starszego klienta (poziom
-- startowy rodzaju) to samo co dotąd. Odcinek wału i palisady od epoki III płaci sumę ×3 i dopłatę w złocie. Gracz
-- nie zapisze nowej Palisady na poziomie 11 taniej niż suma, zapis z sumą przechodzi i przechodzi też ukończenie,
-- a budynek wyższy niż Dwór dalej jest odrzucany. Te same liczby liczy `tests/test_build_age_choice.gd`. Gracz nie
-- woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(24);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000664a1');
update public.players set attack_rating = 66410, defense_rating = 66410, age = 2 where id = '00000000-0000-0000-0000-0000000664a1';

-- Zamek epoki III: Dwór 11, donżon 11, Magazyn 11 (pojemność 8500) i budynki `p_more`, zapasy `p_amounts`
-- i kolejka `p_queue`. Badania przejść epok I → II → III z wymaganiami z drzewka.
create function pg_temp.castle(p_amounts jsonb, p_more jsonb default '[]', p_queue jsonb default '[]') returns jsonb
language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 11, 30, 30, 4, 4], [2, 21, 11, 40, 40, 2, 2], [3, 25, 11, 10, 10, 2, 2]]'::jsonb || p_more),
    'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', p_queue),
    'research', jsonb_build_object('done', '["O1", "G1", "G4", "G6", "A2", "A7", "A43", "G18", "G19"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, jsonb) to authenticated;

create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000664a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000664a1", "role": "authenticated"}', true)
$$;

-- Plac budowy Palisady (rodzaj 1, id 10) i jej zlecenie na poziom 11 (Mur kurtynowy).
create function pg_temp.site() returns jsonb language sql as $$
  select '[[10, 1, 0, 20, 20, 1, 1]]'::jsonb
$$;
create function pg_temp.order11() returns jsonb language sql as $$
  select '[{"building_id": 10, "kind": 1, "level": 11, "cost": [2530, 0, 630, 0], "duration_ms": 6400000, "start_ms": 0}]'::jsonb
$$;
grant execute on function pg_temp.site() to authenticated;
grant execute on function pg_temp.order11() to authenticated;

-- ---- koszt i czas zlecenia nowego budynku ----
select is((select count(*) from private.build_paid(pg_temp.castle('[0, 0, 0, 0]', pg_temp.site(), pg_temp.order11())) p
    where p.queued and p.id = 10), 11::bigint, 'nowa Palisada na 11: w kolejce opłacone poziomy 1..11');
select is((select f.spend from private.build_flow(pg_temp.castle('[0, 0, 0, 0]'),
    pg_temp.castle('[0, 0, 0, 0]', pg_temp.site(), pg_temp.order11())) f), '{2530, 0, 630, 0}'::bigint[],
  'wydatek zlecenia: suma 1..11 (2530 Dr, 630 Ży)');
select is((select f.spend from private.build_flow(pg_temp.castle('[0, 0, 0, 0]', pg_temp.site(), pg_temp.order11()),
    pg_temp.castle('[0, 0, 0, 0]', '[[10, 1, 11, 20, 20, 1, 1]]')) f), '{0, 0, 0, 0}'::bigint[],
  'ukończenie: bez nowego wydatku (ten sam zakres poziomów)');
select is((select f.refund from private.build_flow(pg_temp.castle('[0, 0, 0, 0]', pg_temp.site(), pg_temp.order11()),
    pg_temp.castle('[0, 0, 0, 0]', '[[10, 1, 11, 20, 20, 1, 1]]')) f), '{0, 0, 0, 0}'::bigint[],
  'ukończenie: bez zwrotu');
select is((select f.refund from private.build_flow(pg_temp.castle('[0, 0, 0, 0]', pg_temp.site(), pg_temp.order11()),
    pg_temp.castle('[0, 0, 0, 0]')) f), '{2530, 0, 630, 0}'::bigint[], 'anulowanie: zwrot całej sumy');
select is((select f.spend from private.build_flow(pg_temp.castle('[0, 0, 0, 0]'),
    pg_temp.castle('[0, 0, 0, 0]', '[[10, 1, 11, 20, 20, 1, 1]]')) f), '{2530, 0, 630, 0}'::bigint[],
  'postawiony budynek bez kolejki: ta sama suma co dotąd');
select is(private.queue_head_ms(pg_temp.castle('[0, 0, 0, 0]', pg_temp.site(), pg_temp.order11())), 6400000::bigint,
  'zlecenie w toku: czas poziomu 11 ×2 (#950)');
select is(private.build_need_ms(pg_temp.castle('[0, 0, 0, 0]', pg_temp.site(), pg_temp.order11()),
    pg_temp.castle('[0, 0, 0, 0]', '[[10, 1, 11, 20, 20, 1, 1]]')), 6400000::bigint,
  'ukończenie potrzebuje tego samego czasu');

-- ---- ulepszenie, starszy klient, rodzaje od wyższej epoki ----
select is((select count(*) from private.build_paid(pg_temp.castle('[0, 0, 0, 0]', '[[10, 1, 10, 20, 20, 1, 1]]',
    '[{"building_id": 10, "level": 11}]')) p where p.queued), 1::bigint, 'ulepszenie 10 → 11: jeden poziom');
select is(private.queue_head_ms(pg_temp.castle('[0, 0, 0, 0]', '[[10, 1, 10, 20, 20, 1, 1]]',
    '[{"building_id": 10, "level": 11}]')), 3200000::bigint, 'ulepszenie w toku: czas samego poziomu 11');
select is((select count(*) from private.build_paid(pg_temp.castle('[0, 0, 0, 0]', pg_temp.site(),
    '[{"building_id": 10, "level": 1}]')) p where p.queued), 1::bigint, 'zlecenie starszego klienta na poziom 1 jak dotąd');
select is((select array_agg(p.level order by p.level) from private.build_paid(pg_temp.castle('[0, 0, 0, 0]',
    '[[11, 32, 0, 20, 24, 2, 2]]', '[{"building_id": 11, "level": 11}]')) p where p.queued), '{6, 7, 8, 9, 10, 11}'::bigint[],
  'nowy Młyn na 11: poziomy od startu rodzaju (6)');
select is((select array_agg(p.level order by p.level) from private.build_paid(pg_temp.castle('[0, 0, 0, 0]',
    '[[11, 32, 0, 20, 24, 2, 2]]', '[{"building_id": 11, "level": 6}]')) p where p.queued), '{6}'::bigint[],
  'nowy Młyn na 6 jak dotąd');
select is((select array_agg(p.level order by p.level) from private.build_paid(pg_temp.castle('[0, 0, 0, 0]',
    '[[11, 34, 0, 20, 24, 2, 2]]', '[{"building_id": 11, "level": 11}]')) p where p.queued), '{11}'::bigint[],
  'Węglarz na 11 jak dotąd');

-- ---- odcinek palisady od epoki III ----
create function pg_temp.sites() returns jsonb language sql as $$
  select '[[10, 1, 0, 20, 20, 1, 1], [11, 1, 0, 21, 20, 1, 1], [12, 1, 0, 22, 20, 1, 1]]'::jsonb
$$;
create function pg_temp.segment11() returns jsonb language sql as $$
  select '[{"building_id": 10, "extra_ids": [11, 12], "kind": 1, "level": 11}]'::jsonb
$$;
select is((select s.gold from private.segment_orders(pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment11())) s),
  3::bigint, 'odcinek 3 kratek na 11: dopłata 3 zł jak przy postawieniu');
select is((select f.spend from private.build_flow(pg_temp.castle('[0, 0, 0, 0]'),
    pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment11())) f), '{7590, 0, 1890, 3}'::bigint[],
  'wydatek odcinka: suma 1..11 ×3 i 3 zł');
select is((select f.refund from private.build_flow(pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment11()),
    pg_temp.castle('[0, 0, 0, 0]')) f), '{7590, 0, 1890, 3}'::bigint[], 'anulowany odcinek: zwrot całości ze złotem');
select is(private.queue_head_ms(pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment11())), 19200000::bigint,
  'odcinek w toku: czas wejścia ×3');

-- ---- poziomy i Dwór ----
select is(private.castle_buildings_problem(pg_temp.castle('[0, 0, 0, 0]', '[[10, 1, 11, 20, 20, 1, 1]]')), null::text,
  'Mur kurtynowy III.1 przy Dworze III.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[0, 0, 0, 0]', '[[10, 1, 12, 20, 20, 1, 1]]')),
  'building_over_manor', 'budynek wyższy niż Dwór dalej odrzucony');

-- ---- zapis gracza ----
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000664a1', 6641, 12, pg_temp.castle('[3000, 300, 1000, 50]'));

set local role authenticated;
select pg_temp.as_a();
select throws_ok($$select pg_temp.push(pg_temp.castle('[2360, 300, 840, 50]', pg_temp.site(), pg_temp.order11()))$$,
  'PT422', 'economy_too_fast', 'nowa Palisada na 11 za koszt samego poziomu 11 odrzucona');
select lives_ok($$select pg_temp.push(pg_temp.castle('[470, 300, 370, 50]', pg_temp.site(), pg_temp.order11()))$$,
  'nowa Palisada na 11 za sumę 1..11 przyjęta');
reset role;
-- czas budowy minął (kredyt czasu ustawia serwer; zapis bez roli gracza jest zaufany)
update public.castles set build_credit_ms = 100000000 where player_id = '00000000-0000-0000-0000-0000000664a1';
set local role authenticated;
select pg_temp.as_a();
select lives_ok($$select pg_temp.push(pg_temp.castle('[470, 300, 370, 50]', '[[10, 1, 11, 20, 20, 1, 1]]'))$$,
  'ukończenie: Mur kurtynowy III.1 bez dopłaty i bez economy_too_fast');
select throws_ok($$select pg_temp.push(pg_temp.castle('[470, 300, 370, 50]', '[[10, 1, 12, 20, 20, 1, 1]]'))$$,
  'PT422', 'building_over_manor', 'zapis budynku wyższego niż Dwór odrzucony');
reset role;

select * from finish();
rollback;
