-- Testy nagród za reklamy w PvP (#44, ADR 0144, migracja `*_ad_scout_and_guard.sql`), pgTAP.
-- Kryteria: talon na zwiad (kind 6) i ochrona magazynu (kind 7) tylko za reklamę i bez pól nagrody; katalog podaje
-- oferty, talon i koniec ochrony tylko właścicielowi; nagroda dopiero po SSV, poza łącznym limitem 15, z własnym
-- limitem doby (3 i 1); najwyżej jeden niezużyty talon (`voucher_waiting`); nieudany zwiad nie zużywa talonu, a udany
-- zużywa go raz: pewny sukces i zwrot kosztu; w trakcie ochrony nowa próba to `protection_active`; atak zapisuje
-- ochronę obrońcy (gracz jej nie czyta), a łup z PvP liczy się z 60% ochrony (telefon sprawdzony z 50, przycięty).
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(37);

-- skutki ataków od razu (tryb shadow), także gdy projekt w chmurze ma enforce
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into public.feature_flags (key, kind, label, enabled) values ('ads', 'feature', 'Reklamy', true)
on conflict (key) do update set enabled = true, starts_at = null, ends_at = null;

-- A: zwiadowca i atakujący, B: cel i obrońca, X: obcy gracz. Ranking w paśmie 90 636 (bez prawdziwych graczy).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000636a1'),
  ('00000000-0000-0000-0000-0000000636b1'),
  ('00000000-0000-0000-0000-0000000636c1');
update public.players set attack_rating = 90636, defense_rating = 90636, age = 0
where id in ('00000000-0000-0000-0000-0000000636a1', '00000000-0000-0000-0000-0000000636b1',
  '00000000-0000-0000-0000-0000000636c1');

-- zamki wpisane wprost (bez wyzwalaczy bilansu): A ma Stanicę zwiadu (22), S1 i 2 Tropicieli (5);
-- B ma w magazynie 1000 drewna i 100 złota
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000636a1', 6361, 12, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Zwiad'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 2, 2], [2, 22, 1, 34, 30, 2, 2]]'::jsonb),
    'research', jsonb_build_object('done', '["S1"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 5, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[100, 100, 100, 100]'::jsonb))),
  ('00000000-0000-0000-0000-0000000636b1', 6362, 12, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Cel'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 2, 2], [2, 21, 1, 10, 10, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[1000, 0, 0, 100]'::jsonb))),
  ('00000000-0000-0000-0000-0000000636c1', 6363, 12, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Obcy'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[1000, 0, 0, 100]'::jsonb)));
set local session_replication_role = origin;

create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated, service_role;
insert into ids select 'voucher', o.id from public.shop_offers o where o.kind = 6 and o.ad order by o.id limit 1;
insert into ids select 'guard', o.id from public.shop_offers o where o.kind = 7 and o.ad order by o.id limit 1;
create temp table nonces (name text primary key, nonce uuid);
grant select, insert on nonces to service_role;

create function pg_temp.start(p_name text, p_player uuid, p_offer text) returns void language sql as $$
  insert into nonces select p_name, s.nonce from public.ad_start(p_player, (select id from ids where name = p_offer), null) s
$$;
create function pg_temp.grant_ad(p_name text, p_player uuid, p_tx text) returns text language sql as $$
  select g.status || coalesce(':' || g.reason, '')
  from public.ad_grant(p_player, (select nonce from nonces where name = p_name), p_tx) g
$$;
grant execute on function pg_temp.start(text, uuid, text) to service_role;
grant execute on function pg_temp.grant_ad(text, uuid, text) to service_role;

-- ---- oferty: tylko reklama, bez pól nagrody, bez pieczęci ----
select is((select array_agg(o.daily_limit order by o.kind) from public.shop_offers o
    where o.id in (select id from ids)), '{3,1}'::integer[], 'migracja wstawia talon (3 na dobę) i ochronę (1 na dobę)');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, resource, amount)
    values ((select group_id from public.shop_offers where id = (select id from ids where name = 'voucher')), 3, 'X', 6,
      true, 1, 0, 10)$$, '23514', null, 'talon bez pól nagrody');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, seal, daily_limit)
    values ((select group_id from public.shop_offers where id = (select id from ids where name = 'voucher')), 3, 'X', 7,
      true, true, 1)$$, '23514', null, 'ochrona nie jest ofertą pieczęci');

-- ---- katalog gracza ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000636a1", "role": "authenticated"}', true);
set local role authenticated;
select is((select array_agg(kind || ':' || daily_limit order by kind) from public.ad_catalog() where kind in (6, 7)),
  '{6:3,7:1}'::text[], 'katalog podaje talon i ochronę');
select is((select voucher_ready::text || ':' || coalesce(guard_ends_at::text, '-') from public.ad_catalog() limit 1),
  'false:-', 'bez nagród: bez talonu i ochrony');
select throws_ok($$update public.ad_rewards set used_at = null$$, '42501', null, 'gracz nie zmienia talonu');
reset role;

-- ---- talon: nagroda po SSV, poza łącznym limitem, jeden naraz ----
set local role service_role;
select lives_ok($$select pg_temp.start('v1', '00000000-0000-0000-0000-0000000636a1', 'voucher')$$, 'nonce talonu');
select is(pg_temp.grant_ad('v1', '00000000-0000-0000-0000-0000000636a1', 'tx-636-1'), 'granted', 'SSV przyznaje talon');
select throws_ok($$select pg_temp.start('v2', '00000000-0000-0000-0000-0000000636a1', 'voucher')$$, 'P0001',
  'voucher_waiting', 'drugi talon, gdy pierwszy czeka: odmowa');
reset role;
select is(private.ads_used_today('00000000-0000-0000-0000-0000000636a1', null), 0, 'talon poza łącznym limitem 15');
select is((select reward || ':' || (used_at is null)::text from public.ad_rewards
    where player_id = '00000000-0000-0000-0000-0000000636a1' and status = 'granted'), 'voucher:true',
  'talon czeka na zwiad, bez kopii w shop_claims');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000636a1", "role": "authenticated"}', true);
set local role authenticated;
select is((select voucher_ready from public.ad_catalog() limit 1), true, 'katalog: talon czeka');
reset role;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000636c1", "role": "authenticated"}', true);
set local role authenticated;
select is((select voucher_ready from public.ad_catalog() limit 1), false, 'obcy nie widzi cudzego talonu');
select is((select count(*)::integer from public.ad_rewards where player_id = '00000000-0000-0000-0000-0000000636a1'), 0,
  'obcy nie czyta cudzych nagród');
reset role;

-- ---- zwiad z talonem ----
select set_config('request.jwt.claims', '', true);
set local role service_role;
select throws_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000636a1',
    '00000000-0000-0000-0000-00000063dead', 0::smallint, 99)$$, 'P0001', 'target_not_found', 'zwiad na zły cel odrzucony');
reset role;
select is((select count(*)::integer from public.ad_rewards where player_id = '00000000-0000-0000-0000-0000000636a1'
    and used_at is null and status = 'granted'), 1, 'nieudana wysyłka nie zużywa talonu');
-- seed 99: rzut 99 bez talonu to porażka (szanse 60/20/10/10)
set local role service_role;
create temp table sent1 on commit drop as
  select * from public.begin_scout('00000000-0000-0000-0000-0000000636a1', '00000000-0000-0000-0000-0000000636b1',
    0::smallint, 99);
reset role;
select is((select voucher from sent1), true, 'zwiad zużył talon');
select is((select m.outcome || ':' || m.returned from private.scout_missions m where m.id = (select mission_id from sent1)),
  '0:2', 'talon: pewny sukces, wszyscy wracają');
select is((select count(*)::integer from public.ad_rewards where player_id = '00000000-0000-0000-0000-0000000636a1'
    and used_at is not null), 1, 'talon zużyty raz');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000636a1'),
  '{0,0,20,20}'::bigint[], 'zwrot kosztu: 10 Ży i 10 Zł na zwiadowcę');
-- następny zwiad (po końcu misji) już bez talonu
update private.scout_missions set started_at = now() - interval '11 minutes', ends_at = now() - interval '1 minute'
where attacker_id = '00000000-0000-0000-0000-0000000636a1';
set local role service_role;
create temp table sent2 on commit drop as
  select * from public.begin_scout('00000000-0000-0000-0000-0000000636a1', '00000000-0000-0000-0000-0000000636b1',
    0::smallint, 99);
reset role;
select is((select voucher::text || ':' || m.outcome from sent2 join private.scout_missions m on m.id = sent2.mission_id),
  'false:3', 'bez talonu zwykły rzut');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000636a1'),
  '{0,0,20,20}'::bigint[], 'bez talonu bez zwrotu');

-- ---- limit doby talonu: 3 ----
insert into public.ad_rewards (player_id, offer_id, status, granted_at, used_at, reward)
select '00000000-0000-0000-0000-0000000636a1', (select id from ids where name = 'voucher'), 'granted', now(), now(), 'voucher'
from generate_series(1, 2);
set local role service_role;
select throws_ok($$select pg_temp.start('v3', '00000000-0000-0000-0000-0000000636a1', 'voucher')$$, 'P0001',
  'daily_limit', 'czwarty talon w dobie: odmowa');
reset role;

-- ---- ochrona magazynu: 8 h, jedna naraz, raz na dobę ----
set local role service_role;
select lives_ok($$select pg_temp.start('g1', '00000000-0000-0000-0000-0000000636b1', 'guard')$$, 'nonce ochrony');
select is(pg_temp.grant_ad('g1', '00000000-0000-0000-0000-0000000636b1', 'tx-638-1'), 'granted', 'SSV przyznaje ochronę');
select throws_ok($$select pg_temp.start('g2', '00000000-0000-0000-0000-0000000636b1', 'guard')$$, 'P0001',
  'daily_limit', 'druga ochrona w dobie: odmowa');
reset role;
update public.shop_offers set daily_limit = 2 where id = (select id from ids where name = 'guard');
set local role service_role;
select throws_ok($$select pg_temp.start('g3', '00000000-0000-0000-0000-0000000636b1', 'guard')$$, 'P0001',
  'protection_active', 'w trakcie ochrony nowa próba: odmowa');
reset role;
update public.shop_offers set daily_limit = 1 where id = (select id from ids where name = 'guard');
select is(private.ads_used_today('00000000-0000-0000-0000-0000000636b1', null), 0, 'ochrona poza łącznym limitem 15');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000636b1", "role": "authenticated"}', true);
set local role authenticated;
select is((select guard_ends_at from public.ad_catalog() limit 1), now() + interval '8 hours',
  'katalog: ochrona do 8 h od nagrody');
reset role;

-- ---- atak na chroniony magazyn ----
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00000636aaa1', '00000000-0000-0000-0000-0000000636a1',
    '00000000-0000-0000-0000-0000000636b1', 6362, 1, '{}', '{"economy": {"amounts": [1000, 0, 0, 100]}}',
    '[[0, 10], [0, 10]]'),
  ('00000000-0000-0000-0000-00000636aaa2', '00000000-0000-0000-0000-0000000636a1',
    '00000000-0000-0000-0000-0000000636c1', 6363, 1, '{}', '{"economy": {"amounts": [1000, 0, 0, 100]}}',
    '[[0, 10], [0, 10]]');
select is((select array_agg(defender_guarded order by id) from public.attacks
    where id in ('00000000-0000-0000-0000-00000636aaa1', '00000000-0000-0000-0000-00000636aaa2')),
  '{true,false}'::boolean[], 'atak zapisuje ochronę obrońcy');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000636a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select defender_guarded from public.attacks limit 1$$, '42501', null,
  'atakujący nie czyta ochrony obrońcy');
reset role;
select set_config('request.jwt.claims', '', true);
set local role service_role;
select lives_ok($$select * from public.launch_attack('00000000-0000-0000-0000-0000000636a1',
    '00000000-0000-0000-0000-00000636aaa1',
    '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]',
    null)$$, 'plan ataku zatwierdzony');
-- limit drewna przy 60%: z ochroną 50% 1000 * 50 / 100 * 20 / 100 * 60 / 100 = 60, z 60% 1000 * 40 / 100 * 20 / 100
-- * 60 / 100 = 48; złoto 6 i 4
select throws_ok($$select * from public.end_attack('00000000-0000-0000-0000-0000000636a1',
    '00000000-0000-0000-0000-00000636aaa1', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[61, 0, 0, 6]', '[10, 10]')$$, 'P0001', 'loot_too_high', 'łup z telefonu sprawdzany ze zwykłej ochrony');
select is((select loot from public.end_attack('00000000-0000-0000-0000-0000000636a1',
    '00000000-0000-0000-0000-00000636aaa1', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[60, 0, 0, 6]', '[10, 10]')), '{48,0,0,4}'::integer[], 'łup przycięty do ochrony 60%');
reset role;
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000636b1'),
  '{-48,0,0,-4}'::bigint[], 'obrońca traci tylko łup z ochroną');
select is((select private.attack_loot(t, true, 60, '[10, 10]') from public.attacks t
    where t.id = '00000000-0000-0000-0000-00000636aaa1'), '{48,0,0,4}'::integer[], 'łup z wyniku workera z ochroną');
select is((select private.attack_loot(t, true, 60, '[10, 10]') from public.attacks t
    where t.id = '00000000-0000-0000-0000-00000636aaa2'), '{60,0,0,6}'::integer[], 'bez ochrony zwykły łup');

select * from finish();
rollback;
