-- Testy unikalnych generałów (#826, migracja `*_unique_generals.sql`, ADR 0115), `supabase test db` (pgTAP).
-- Kryteria: rodzaje 12–15 są unikalne (bez rekrutacji w Dworze, jak generał ze sklepu); oferty Targu z nimi nie ma. Draft `general` po sezonie z `top_reward = general`: list „Draft generałów”, kolejność tylko z wariantów
-- generałów, po 48 h przydział (gracz z kompletem odpada, wariant przechodzi dalej) i list „Nowy generał”.
-- Zapis zamku z unikalnym generałem sprawdza test migracji katalogu (rodzaje 12–15 w grze). Atak z niezdobytym to
-- `general_not_owned`, ze starszą wersją symulacji `unsupported_version`. Gracz czyta tylko swoje, nic nie pisze;
-- zdobycze kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(30);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- ---- katalog ----
select is(array[private.general_is_unique(12), private.general_is_unique(15), private.general_is_unique(3),
    private.general_is_unique(null)], array[true, true, false, false], 'unikalni to 12–15');
select is(array[private.general_is_shop(12), private.general_is_shop(3), private.general_is_shop(0)],
  array[true, true, false], 'unikalny, jak ze sklepu, nie werbuje się w Dworze');

insert into public.shop_groups (name, sort_order, active) values ('Dwór 826', 99, true);
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes)
    values ((select id from public.shop_groups where name = 'Dwór 826'), 1, 'Maren', 5, 12, 100, 60)$$,
  '23514', null, 'unikalnego generała nie da się wystawić w Targu');

-- ---- Sezon 1 z nagrodą `general` rozliczony godzinę temu, Sezon 2 trwa od doby ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '50 days', now() - interval '2 hours');
update public.seasons set status = 'settled', settled_at = now() - interval '1 hour',
  settings = settings || '{"top_reward": "general"}' where number = 1;
insert into public.seasons (starts_at, ends_at) values (now() - interval '1 day', now() + interval '30 days');
select private.season_tick();

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000826a1'), ('00000000-0000-0000-0000-0000000826b1'),
  ('00000000-0000-0000-0000-0000000826c1'), ('00000000-0000-0000-0000-0000000826d1'),
  ('00000000-0000-0000-0000-0000000826e1');
update public.players set age = 0 where id::text like '00000000-0000-0000-0000-0000000826%';

-- top 4: A, B, C, D; E z minimum w Złotej poza top 4
insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible, top_place)
values
  (1, '00000000-0000-0000-0000-0000000826a1', 1500, 1500, 1000, 4, false, 20, true, 1),
  (1, '00000000-0000-0000-0000-0000000826b1', 1450, 1450, 1000, 5, false, 20, true, 2),
  (1, '00000000-0000-0000-0000-0000000826c1', 1400, 1400, 1000, 4, false, 20, true, 3),
  (1, '00000000-0000-0000-0000-0000000826d1', 1350, 1350, 1000, 4, false, 20, true, 4),
  (1, '00000000-0000-0000-0000-0000000826e1', 1300, 1300, 1000, 4, false, 20, true, null);

-- C ma już Maren (12), D ma komplet
insert into public.player_generals (player_id, kind, season, place) values
  ('00000000-0000-0000-0000-0000000826c1', 12, 1, 1),
  ('00000000-0000-0000-0000-0000000826d1', 12, 1, 1), ('00000000-0000-0000-0000-0000000826d1', 13, 1, 1),
  ('00000000-0000-0000-0000-0000000826d1', 14, 1, 1), ('00000000-0000-0000-0000-0000000826d1', 15, 1, 1);

-- ---- ogłoszenie draftu ----
select private.season_draft_tick();
select is((select count(*)::int from public.mail_messages where title = 'Draft generałów'
    and recipient_id::text like '00000000-0000-0000-0000-0000000826%'), 4, 'list „Draft generałów” do top 4');
select is((select count(*)::int from public.mail_messages where title = 'Draft władców'
    and recipient_id::text like '00000000-0000-0000-0000-0000000826%'), 0, 'bez listu o draftcie władców');
select is((select (public.ruler_state('00000000-0000-0000-0000-0000000826a1') -> 'draft') - 'closes_at'),
  '{"season": 1, "kind": "general", "place": 1, "resolved": false, "prefs": [], "variants": ["12", "13", "14", "15"]}'::jsonb,
  'stan draftu generałów');

-- ---- preferencje ----
select lives_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000826a1', array['15', '12'])$$,
  'top 4 ustawia kolejność generałów');
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000826b1', array['wodz'])$$,
  'P0001', 'bad_prefs', 'władca w drafcie generałów odrzucony');
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000826b1', array['3'])$$,
  'P0001', 'bad_prefs', 'generał spoza nagrody odrzucony');
select is((select count(*)::int from public.player_generals where season = 1 and unlocked_at > now() - interval '1 minute'),
  5, 'przed 48 h nikt nie dostaje generała');

-- ---- rozliczenie po 48 h ----
update public.seasons set settled_at = now() - interval '49 hours' where number = 1;
select private.season_draft_tick();
select results_eq($$select player_id::text, kind::int, place::int from public.player_generals
    where player_id::text like '00000000-0000-0000-0000-0000000826%' and player_id::text <> '00000000-0000-0000-0000-0000000826d1'
      and not (player_id::text = '00000000-0000-0000-0000-0000000826c1' and kind = 12)
    order by place$$,
  $$values ('00000000-0000-0000-0000-0000000826a1', 15, 1), ('00000000-0000-0000-0000-0000000826b1', 12, 2),
    ('00000000-0000-0000-0000-0000000826c1', 13, 3), ('00000000-0000-0000-0000-0000000826e1', 14, 5)$$,
  'A z listy, B pierwszy wolny, C bez posiadanego, D z kompletem odpada, wariant przechodzi na E');
select is((select count(*)::int from public.player_rulers where season = 1
    and player_id::text like '00000000-0000-0000-0000-0000000826%'), 0, 'bez władców w drafcie generałów');
select is((select count(*)::int from public.mail_messages where title = 'Nowy generał'
    and recipient_id::text like '00000000-0000-0000-0000-0000000826%'), 4, 'list do każdego zwycięzcy');
select ok((select body from public.mail_messages where title = 'Nowy generał'
    and recipient_id = '00000000-0000-0000-0000-0000000826a1') like '%generała: Mistrz tarcz Piran.%',
  'list z imieniem generała');
select ok((select title_en = 'New general' and body_en like '%a general: Shield master Piran.%' from public.mail_messages
    where title = 'Nowy generał' and recipient_id = '00000000-0000-0000-0000-0000000826a1'), 'list o generale po angielsku');
select is((select count(*)::int from public.hall_of_fame where season = 1), 4, 'Sala chwały jak przy władcach');
select is(public.ruler_state('00000000-0000-0000-0000-0000000826a1') -> 'generals',
  '[{"kind": 15, "season": 1}]'::jsonb, 'stan oddaje zdobytych generałów');

-- ---- atak ----
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, attacker_general,
      sim_version)
    values ('00000000-0000-0000-0000-0000000826a1', 0, 1, 1, 'abandoned', '[[0, 1]]', '{"kind": 13, "level": 1, "perk": -1}',
      1200)$$,
  'P0001', 'general_not_owned', 'niezdobyty unikalny generał ataku: general_not_owned');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, attacker_general,
      sim_version)
    values ('00000000-0000-0000-0000-0000000826a1', 0, 1, 1, 'abandoned', '[[0, 1]]', '{"kind": 15, "level": 1, "perk": -1}',
      1101)$$,
  'P0001', 'unsupported_version', 'unikalny generał ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, attacker_general,
      sim_version)
    values ('00000000-0000-0000-0000-0000000826a1', 0, 1, 1, 'abandoned', '[[0, 1]]', '{"kind": 15, "level": 1, "perk": -1}',
      1200)$$,
  'zdobyty z wersją 1200 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = 1101 where attacker_id = '00000000-0000-0000-0000-0000000826a1'$$,
  'P0001', 'unsupported_version', 'zmiana wersji na starszą: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, attacker_general,
      sim_version)
    values ('00000000-0000-0000-0000-0000000826b1', 0, 1, 1, 'abandoned', '[[0, 1]]', '{"kind": 0, "level": 1, "perk": -1}',
      1101)$$,
  'zwykły generał ze starszą wersją jak dotąd');

-- ---- RLS i uprawnienia ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000826a1');
select results_eq($$select kind::int from public.player_generals$$, $$values (15)$$,
  'gracz widzi tylko swoich generałów');
select throws_ok($$insert into public.player_generals (player_id, kind, season, place)
    values ('00000000-0000-0000-0000-0000000826a1', 13, 1, 1)$$, '42501', null, 'gracz nie dopisze sobie generała');
select throws_ok($$update public.player_generals set kind = 13$$, '42501', null, 'gracz nie zmieni generała');
select throws_ok($$select private.general_is_unique(12)$$, '42501', null, 'gracz nie woła funkcji katalogu');
reset role;
set local role anon;
select throws_ok($$select * from public.player_generals$$, '42501', null, 'anon nie czyta generałów');
reset role;

-- ---- ustawienia sezonu ----
select is(private.season_settings_ok(private.season_default_settings() || '{"top_reward": "general"}'), true,
  'nagroda główna `general` dozwolona');
select is(private.season_settings_ok(private.season_default_settings() || '{"top_reward": "skin"}'), false,
  'nieznany rodzaj nagrody odrzucony');

-- ---- usunięcie konta ----
select pg_temp.as_server();
delete from auth.users where id = '00000000-0000-0000-0000-0000000826a1';
select is((select count(*)::int from public.player_generals where player_id = '00000000-0000-0000-0000-0000000826a1'),
  0, 'zdobyci generałowie kasują się z kontem');

select * from finish();
rollback;
