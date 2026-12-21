-- Testy reklam z nagrodą (#33, ADR 0074, migracja `*_ad_rewards.sql`), pgTAP.
-- Kryteria: admin dodaje oferty za reklamę (rodzaje 0..4, limit doby; odnowienie od ADR 0202, bez pieczęci), CHECK pilnuje pól;
-- gracz nie woła ad_start ani ad_grant i nie pisze ad_rewards ani castle_boosts; zwykły sklep nie widzi ofert za
-- reklamę, a claim_offer ich nie odbiera. Nonce: flaga ads, limit doby oferty i łączny (30), budowa w toku,
-- miejsce w magazynie, wybór surowca. Nagroda: tylko po ad_grant z nonce gracza, jeden raz na transakcję i na nonce,
-- przeterminowany nonce bez nagrody i bez zużycia limitu, surowiec przycięty do magazynu, złoto w budżecie złota,
-- skrócenie procentowe z minimum, okno ×2 przedłużane od końca i doliczane w bilansie zapisu zamku.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(68);

-- startowa grupa „Reklamy” i flaga z migracji; dalej testy dodają własne oferty
select is((select array_agg(row(o.name, o.kind, o.daily_limit, o.build_percent, o.build_minutes, o.boost_minutes, o.resource)::text
    order by o.slot) from public.shop_offers o join public.shop_groups g on g.id = o.group_id where g.name = 'Reklamy' and o.ad and o.active),
  '{"(\"Przyspieszenie budowy\",3,6,25,15,,)","(\"Podwójne zbiory\",4,3,,,60,)"}'::text[],
  'startowe oferty: −25% (min. 15 min, 6/dzień) i ×2 na 60 min z wyborem surowca (3/dzień)');
select is((select enabled from public.feature_flags where key = 'ads'), false, 'flaga ads startuje wyłączona');
delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000033f1'),  -- admin
  ('00000000-0000-0000-0000-0000000033a1'),  -- gracz A
  ('00000000-0000-0000-0000-0000000033b1');  -- gracz B

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000033f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000033a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000033b1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- Zamek: Dwór 1, donżon, Chata drwala 1 (pojemność 1000; produkcja 74 drewna (ADR 0145), 20 kamienia, 20 żywności
-- na godzinę), zapasy `p_amounts`, bez kolejki.
create function pg_temp.castle(p_amounts jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '[]'::jsonb))
$$;
-- Ten sam zamek z Dworem 2 w budowie (zlecenie w toku).
create function pg_temp.building(p_amounts jsonb) returns jsonb language sql as $$
  select pg_temp.castle(p_amounts) || jsonb_build_object('queue', jsonb_build_object('orders',
    '[{"building_id": 1, "kind": 5, "level": 2, "cost": [0, 0, 0, 0], "start_ms": 0, "duration_ms": 1}]'::jsonb))
$$;
-- Poprzedni zapis zamku sprzed `p_ago` (bump_revision ustawia updated_at na teraz).
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000033a1';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated, service_role;
grant execute on function pg_temp.building(jsonb) to authenticated, service_role;
create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated, service_role;
create temp table nonces (name text primary key, nonce uuid);
grant select, insert on nonces to authenticated, service_role;

-- Nonce A dla oferty `p_offer` (z wyborem surowca) zapamiętany pod nazwą.
create function pg_temp.start(p_name text, p_offer text, p_resource smallint default null) returns void language sql as $$
  insert into nonces select p_name, s.nonce
  from public.ad_start('00000000-0000-0000-0000-0000000033a1', (select id from ids where name = p_offer), p_resource) s
$$;
create function pg_temp.grant_ad(p_name text, p_tx text) returns text language sql as $$
  select g.status || coalesce(':' || g.reason, '')
  from public.ad_grant('00000000-0000-0000-0000-0000000033a1', (select nonce from nonces where name = p_name), p_tx) g
$$;
grant execute on function pg_temp.start(text, text, smallint) to service_role;
grant execute on function pg_temp.grant_ad(text, text) to service_role;

-- ---- admin: oferty za reklamę i CHECK ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Reklamy', 0, true) returning id)
    insert into ids select 'g', id from g;
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Więcej', 1, true) returning id)
    insert into ids select 'g2', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, build_percent, build_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Szybciej', 3, true, 6, 25, 15, true) returning id)
    insert into ids select 'o_speed', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, boost_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Zbiory', 4, true, 3, 60, true) returning id)
    insert into ids select 'o_boost', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, resource, amount, active)
    values ((select id from ids where name = 'g'), 3, 'Skarb', 0, true, 20, 3, 5000, true) returning id)
    insert into ids select 'o_gold', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, resource, amount, active)
    values ((select id from ids where name = 'g2'), 1, 'Las', 0, true, 2, 0, 5000, true) returning id)
    insert into ids select 'o_wood', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, resource, amount, cooldown_minutes, active)
    values ((select id from ids where name = 'g2'), 2, 'Zwykła', 0, 1, 99999, 60, true) returning id)
    insert into ids select 'o_plain', id from x$$,
  'admin dodaje oferty za reklamę (skrócenie %, ×2, złoto, drewno) i zwykłą bez górnej granicy');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, build_percent, build_minutes, cooldown_minutes)
    values ((select id from ids where name = 'g2'), 3, 'X', 3, 25, 15, 60)$$, '23514', null,
  'skrócenie procentowe tylko za reklamę');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, resource, amount)
    values ((select id from ids where name = 'g2'), 3, 'X', 0, true, 0, 10)$$, '23514', null,
  'reklama bez limitu doby odrzucona');
-- odnowienie przy reklamie tylko w zwykłej ofercie Targu (ADR 0202), pieczęć ma sam limit doby
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, resource, amount, cooldown_minutes, seal)
    values ((select id from ids where name = 'g2'), 3, 'X', 0, true, 1, 0, 10, 60, true)$$, '23514', null,
  'pieczęć z odnowieniem odrzucona');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, resource, boost_minutes)
    values ((select id from ids where name = 'g2'), 3, 'X', 4, true, 1, 3, 60)$$, '23514', null,
  '×2 złota odrzucone (złoto nie ma produkcji)');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, build_percent, build_minutes)
    values ((select id from ids where name = 'g2'), 3, 'X', 3, true, 1, 101, 15)$$, '23514', null,
  'skrócenie ponad 100% odrzucone');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, build_percent, build_minutes)
    values ((select id from ids where name = 'g2'), 3, 'X', 3, true, 0, 25, 15)$$, '23514', null,
  'limit doby 0 odrzucony');
reset role;

-- ---- gracz: katalogi i brak dostępu do zapisu ----
select pg_temp.as_a();
set local role authenticated;
select is((select array_agg(name order by name) from public.shop_catalog()), '{Zwykła}'::text[],
  'zwykły sklep nie pokazuje ofert za reklamę');
select is((select array_agg(name order by sort_order, slot) from public.ad_catalog()), '{Szybciej,Zbiory,Skarb,Las}'::text[],
  'katalog reklam w kolejności grup i slotów');
select is((select row(build_percent, build_minutes, daily_limit, used_today, total_today, total_limit)::text
    from public.ad_catalog() where name = 'Szybciej'), '(25,15,6,0,0,30)', 'katalog reklam podaje pola i liczniki');
select ok((select day_ends_at > now() and day_ends_at <= now() + interval '25 hours' from public.ad_catalog() limit 1),
  'koniec doby po teraz');
select throws_ok($$select * from public.ad_start('00000000-0000-0000-0000-0000000033a1', 1, null)$$, '42501', null,
  'gracz nie woła ad_start');
select throws_ok($$select * from public.ad_grant('00000000-0000-0000-0000-0000000033a1', gen_random_uuid(), 'tx')$$, '42501', null,
  'gracz nie woła ad_grant');
select throws_ok($$insert into public.ad_rewards (player_id, offer_id) values ('00000000-0000-0000-0000-0000000033a1', 1)$$,
  '42501', null, 'gracz nie dopisze nagrody');
select throws_ok($$insert into public.castle_boosts (player_id, resource, starts_at, ends_at)
    values ('00000000-0000-0000-0000-0000000033a1', 0, now(), now() + interval '1 hour')$$, '42501', null,
  'gracz nie dopisze okna ×2');
reset role;

-- zamek A zapisuje serwer: drewno 300 z 1000, bez kolejki
select pg_temp.as_server();
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000033a1', 1, 12, pg_temp.castle('[300, 100, 100, 0]'));

-- ---- nonce ----
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000033a1', (select id from ids where name = 'o_gold'))$$,
  'P0001', 'offer_unavailable', 'oferty za reklamę nie odbiera zwykły sklep');
select throws_ok($$select pg_temp.start('x', 'o_gold')$$, 'P0001', 'ads_disabled', 'bez flagi ads nie ma nonce');
reset role;
insert into public.feature_flags (key, kind, label, enabled) values ('ads', 'feature', 'Reklamy', true)
on conflict (key) do update set enabled = true;
set local role service_role;
select throws_ok($$select pg_temp.start('x', 'o_speed')$$, 'P0001', 'no_build', 'skrócenie bez budowy: bez nonce');
select throws_ok($$select pg_temp.start('x', 'o_boost')$$, 'P0001', 'bad_resource', '×2 bez wyboru surowca: bez nonce');
select throws_ok($$select pg_temp.start('x', 'o_boost', 3::smallint)$$, 'P0001', 'bad_resource', '×2 złota: bez nonce');
select throws_ok($$select * from public.ad_start('00000000-0000-0000-0000-0000000033a1', (select id from ids where name = 'o_plain'), null)$$,
  'P0001', 'offer_unavailable', 'zwykła oferta nie ma nonce');
select lives_ok($$select pg_temp.start('gold1', 'o_gold')$$, 'nonce dla złota');
select lives_ok($$select pg_temp.start('wood1', 'o_wood')$$, 'nonce dla drewna');
reset role;

-- ---- nagroda po SSV ----
set local role service_role;
select is(pg_temp.grant_ad('gold1', 'tx-gold-1'), 'granted', 'SSV przyznaje złoto');
select is(pg_temp.grant_ad('gold1', 'tx-gold-1'), 'duplicate', 'ta sama transakcja drugi raz bez nagrody');
select is(pg_temp.grant_ad('gold1', 'tx-gold-2'), 'duplicate', 'ten sam nonce z inną transakcją bez nagrody');
select is((select g.status from public.ad_grant('00000000-0000-0000-0000-0000000033b1',
    (select nonce from nonces where name = 'wood1'), 'tx-b') g), 'unknown', 'nonce A z id gracza B nie daje nagrody');
select is((select g.status from public.ad_grant('00000000-0000-0000-0000-0000000033a1', gen_random_uuid(), 'tx-x') g), 'unknown',
  'nieznany nonce bez nagrody');
select is(pg_temp.grant_ad('wood1', 'tx-wood-1'), 'granted', 'SSV przyznaje drewno');
reset role;
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000033a1'),
  '{700, 0, 0, 5000}'::bigint[], 'drewno przycięte do miejsca (1000 - 300), złoto bez granicy');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000033a1', '{}', 0), 5175::bigint,
  'złoto z reklamy w budżecie złota');
select is((select array_agg(row(kind, resource, amount)::text order by id) from public.shop_claims
    where player_id = '00000000-0000-0000-0000-0000000033a1'), '{"(0,3,5000)","(0,0,700)"}'::text[],
  'odbiory z kopią przyznanej nagrody');
select is((select array_agg(status || '/' || coalesce(reward, '-') order by id) from public.ad_rewards
    where player_id = '00000000-0000-0000-0000-0000000033a1'), '{granted/resource,granted/resource}'::text[],
  'nonce rozpatrzone jako nagrody');

-- magazyn drewna pełny (z łupem czekającym): bez nonce
set local role service_role;
select throws_ok($$select pg_temp.start('x', 'o_wood')$$, 'P0001', 'storage_full', 'pełny magazyn: bez nonce');
reset role;

-- ---- gracz czyta tylko własne ----
select pg_temp.as_b();
set local role authenticated;
select is((select count(*)::integer from public.ad_rewards), 0, 'gracz B nie widzi nagród A');
reset role;
select pg_temp.as_a();
set local role authenticated;
select is((select status from public.ad_rewards where nonce = (select nonce from nonces where name = 'gold1')), 'granted',
  'gracz A czyta status swojego nonce');
select is((select used_today from public.ad_catalog() where name = 'Skarb'), 1, 'licznik doby oferty');
select is((select total_today from public.ad_catalog() limit 1), 2, 'licznik doby łączny');
reset role;

-- ---- przeterminowany nonce ----
select pg_temp.as_server();
set local role service_role;
select lives_ok($$select pg_temp.start('gold_old', 'o_gold')$$, 'nonce do przeterminowania');
reset role;
update public.ad_rewards set created_at = now() - interval '61 minutes'
where nonce = (select nonce from nonces where name = 'gold_old');
set local role service_role;
select is(pg_temp.grant_ad('gold_old', 'tx-old'), 'rejected:expired', 'nonce po 60 minutach bez nagrody');
reset role;
select is(private.ads_used_today('00000000-0000-0000-0000-0000000033a1', null), 2, 'odmowa nie zużywa limitu');

-- ---- skrócenie procentowe ----
select pg_temp.as_server();
update public.castles set data = pg_temp.building('[300, 100, 100, 0]') where player_id = '00000000-0000-0000-0000-0000000033a1';
set local role service_role;
select lives_ok($$select pg_temp.start('speed1', 'o_speed')$$, 'nonce skrócenia przy budowie');
select is(pg_temp.grant_ad('speed1', 'tx-speed-1'), 'granted', 'SSV przyznaje skrócenie');
reset role;
select is((select build_minutes from public.shop_claims where offer_id = (select id from ids where name = 'o_speed')),
  greatest(15, ceil(private.queue_head_ms(pg_temp.building('[300, 100, 100, 0]')) * 25 / 100.0 / 60000)::integer),
  'skrócenie: 25% pozostałego czasu, najmniej 15 minut');
select is((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000033a1'),
  (select build_minutes::bigint * 60000 from public.shop_claims where offer_id = (select id from ids where name = 'o_speed')),
  'minuty czekają na zapis zamku');
select is(private.ad_build_minutes('00000000-0000-0000-0000-0000000033a1', 1, 15), 15, 'minimum, gdy procent daje mniej');

-- ---- ×2: okno i przedłużenie ----
set local role service_role;
select lives_ok($$select pg_temp.start('boost1', 'o_boost', 1::smallint)$$, 'nonce ×2 kamienia');
select is(pg_temp.grant_ad('boost1', 'tx-boost-1'), 'granted', 'SSV przyznaje ×2');
select lives_ok($$select pg_temp.start('boost2', 'o_boost', 1::smallint)$$, 'drugi nonce ×2 kamienia');
select is(pg_temp.grant_ad('boost2', 'tx-boost-2'), 'granted', 'drugie ×2 kamienia');
reset role;
select is((select array_agg(round(extract(epoch from ends_at - starts_at) / 60)::integer) from public.castle_boosts
    where player_id = '00000000-0000-0000-0000-0000000033a1'), '{120}'::integer[],
  'drugie ×2 tego samego surowca przedłuża okno do 120 minut, bez drugiego okna');
select is((select array_agg(row(kind, resource, boost_minutes)::text) from public.shop_claims
    where offer_id = (select id from ids where name = 'o_boost')), '{"(4,1,60)","(4,1,60)"}'::text[], 'odbiory ×2 z surowcem');
select pg_temp.as_a();
set local role authenticated;
select is((select count(*)::integer from public.castle_boosts), 1, 'gracz czyta swoje okno ×2');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*)::integer from public.castle_boosts), 0, 'gracz B nie widzi okien ×2 gracza A');
reset role;

-- ---- limit doby oferty ----
select pg_temp.as_server();
set local role service_role;
select lives_ok($$select pg_temp.start('boost3', 'o_boost', 0::smallint)$$, 'trzeci nonce ×2');
select is(pg_temp.grant_ad('boost3', 'tx-boost-3'), 'granted', 'trzecie ×2 (drewno, osobne okno)');
select throws_ok($$select pg_temp.start('x', 'o_boost', 0::smallint)$$, 'P0001', 'daily_limit', 'czwarte ×2: limit doby 3');
reset role;

-- ---- bilans zapisu zamku z oknem ×2 ----
-- okna kamienia i drewna przesunięte tak, żeby pokrywały całą ostatnią godzinę
update public.castle_boosts set starts_at = now() - interval '1 hour', ends_at = now() + interval '1 hour'
where player_id = '00000000-0000-0000-0000-0000000033a1';
delete from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000033a1';
delete from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000033a1';
update public.castles set data = pg_temp.castle('[300, 100, 100, 0]') where player_id = '00000000-0000-0000-0000-0000000033a1';
select pg_temp.age_castle(interval '1 hour');
select pg_temp.as_a();
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[300, 100, 140, 0]')
    where player_id = '00000000-0000-0000-0000-0000000033a1'$$, 'PT422', 'economy_too_fast',
  'żywność bez okna: dwie godziny produkcji w godzinę odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle('[448, 140, 120, 0]')
    where player_id = '00000000-0000-0000-0000-0000000033a1'$$,
  'drewno i kamień w oknie ×2: podwójna produkcja przyjęta (2 × 74 drewna, 2 × 20 kamienia)');
reset role;
select is(private.boost_overlap_ms('00000000-0000-0000-0000-0000000033a1', 2, now() - interval '1 hour', now()), 0::numeric,
  'żywność bez okna');

-- ---- łączny limit doby ----
select pg_temp.as_server();
update public.shop_offers set daily_limit = 50 where id = (select id from ids where name = 'o_gold');
set local role service_role;
select lives_ok($q$
  do $do$
  begin
    for i in 1..24 loop
      perform pg_temp.start('g' || i, 'o_gold');
      perform pg_temp.grant_ad('g' || i, 'tx-g-' || i);
    end loop;
  end;
  $do$$q$, 'kolejne nagrody do łącznego limitu');
reset role;
select is(private.ads_used_today('00000000-0000-0000-0000-0000000033a1', null), 30, '30 nagród w dobie');
set local role service_role;
select throws_ok($$select pg_temp.start('x', 'o_gold')$$, 'P0001', 'total_limit', 'trzydziesta pierwsza reklama: łączny limit 30');
reset role;
insert into public.ad_rewards (player_id, offer_id)
select '00000000-0000-0000-0000-0000000033a1', (select id from ids where name = 'o_gold') from generate_series(1, 10);
set local role service_role;
select throws_ok($$select pg_temp.start('x', 'o_gold')$$, 'P0001', 'too_many_pending', '10 nonce bez SSV w 10 minut: bez kolejnego');
reset role;

-- ---- doba Europe/Warsaw ----
select is(private.ad_day_start('2026-07-01 21:30:00+00'), '2026-07-01 22:00:00+00'::timestamptz - interval '1 day',
  'lato: doba od 22:00 UTC');
select is(private.ad_day_start('2026-12-04 23:30:00+00'), '2026-12-04 23:00:00+00'::timestamptz,
  'zima: doba od 23:00 UTC');

select * from finish();
rollback;
