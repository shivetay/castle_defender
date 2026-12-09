-- Testy nagród w trakcie sezonu (#814, ADR 0099), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: skrzynka tygodnia przy 5 zaliczonych wygranych w tygodniu (różne cele, tylko zweryfikowane albo bez
-- weryfikacji, bez porażek), raz na tydzień, z zasobami razy epoka zamku; złoto za awans raz na ligę w sezonie,
-- tylko ponad ligę startową, także za awans przez obronę; poza sezonem nic; liczby z ustawień sezonu i ich
-- walidacja; gracz widzi tylko swoją pocztę, nie czyta dziennika wypłat i nie zmieni nagrody; usunięcie konta
-- kasuje dziennik.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(29);

-- A = a1 (atakujący), B..G = b1..g1 (cele), H = 1a (gracz z Złotej)
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000814a1'), ('00000000-0000-0000-0000-0000000814b1'),
  ('00000000-0000-0000-0000-0000000814c1'), ('00000000-0000-0000-0000-0000000814d1'),
  ('00000000-0000-0000-0000-0000000814e1'), ('00000000-0000-0000-0000-0000000814f1'),
  ('00000000-0000-0000-0000-000000081401'), ('00000000-0000-0000-0000-00000008141a');

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
-- Bitwa PvP ze skutkami; `p_ver` to stan weryfikacji po końcu, `p_ago` przesuwa start ataku wstecz.
create function pg_temp.fight(p_att uuid, p_def uuid, p_won boolean, p_ver text default null,
  p_ago interval default '0'::interval) returns uuid language plpgsql as $$
declare
  v uuid;
begin
  insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    started_at)
  values (p_att, p_def, 1, 1, '{}', '{}', now() - p_ago) returning id into v;
  update public.attacks set launched_at = now() where id = v;
  update public.attacks set status = 'finished', result = jsonb_build_object('won', p_won), finished_at = now(),
    outcome_applied_at = now(), verification = p_ver
  where id = v;
  return v;
end;
$$;
create function pg_temp.mails(p_id uuid, p_title text) returns integer language sql as $$
  select count(*)::integer from public.mail_messages where recipient_id = p_id and title = p_title
$$;

-- ---- ustawienia ----
select ok(private.season_settings_ok(private.season_default_settings()), 'domyślne ustawienia z nagrodami');
select is(private.season_default_settings() -> 'league_gold', '[0, 20, 30, 40, 50]'::jsonb,
  'złoto za awans z ADR 0099');
select ok(not private.season_settings_ok(private.season_default_settings() || '{"league_gold": [0, 20, 30, 40]}'),
  'złoto za awans: pięć lig');
select ok(not private.season_settings_ok(private.season_default_settings() || '{"week_crate_res": 501}'),
  'skrzynka mieści się w limicie poczty');
select ok(not private.season_settings_ok(private.season_default_settings() - 'week_wins'), 'brak klucza');
select is(private.season_league(private.season_default_settings(), 1050), 2::smallint, '1050 Elo to Żelazna');

-- ---- poza sezonem nic ----
reset role;
select pg_temp.as_server();
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814b1', true);
select is((select count(*)::int from private.season_rewards), 0, 'przed sezonem bez nagród');

-- ---- sezon trwa od 9 dni: tydzień 1 to dni 1–7, teraz tydzień 2 ----
insert into public.seasons (starts_at, ends_at) values (now() - interval '9 days', now() + interval '20 days');
select private.season_tick();
update public.players set age = 1 where id = '00000000-0000-0000-0000-0000000814a1';

-- tydzień 1 (start ataku 3 dni temu): 4 różne cele, powtórka celu, porażka, niezgodna weryfikacja
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814b1', true, 'verified', '3 days');
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814c1', true, null, '3 days');
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814d1', true, 'verified', '3 days');
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814e1', true, 'verified', '3 days');
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814b1', true, 'verified', '3 days');
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814f1', false, 'verified', '3 days');
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-000000081401', true, 'mismatch', '3 days');
select is(pg_temp.mails('00000000-0000-0000-0000-0000000814a1', 'Skrzynka tygodnia'), 0,
  'powtórka celu, porażka i niezgodna weryfikacja się nie liczą');

-- piąta wygrana czeka na weryfikację, liczy się dopiero po `verified`
create temp table w5 as select pg_temp.fight('00000000-0000-0000-0000-0000000814a1',
  '00000000-0000-0000-0000-0000000814f1', true, 'pending', '3 days') as id;
select is(pg_temp.mails('00000000-0000-0000-0000-0000000814a1', 'Skrzynka tygodnia'), 0, 'weryfikacja w toku się nie liczy');
update public.attacks set verification = 'verified' where id = (select id from w5);
select is(pg_temp.mails('00000000-0000-0000-0000-0000000814a1', 'Skrzynka tygodnia'), 1, 'skrzynka przy 5. wygranej');
select results_eq($$select reward, expires_at - created_at from public.mail_messages
    where recipient_id = '00000000-0000-0000-0000-0000000814a1' and title = 'Skrzynka tygodnia'$$,
  $$values ('{600, 600, 600, 20}'::integer[], interval '7 days')$$, '300 razy epoka II i 20 zł, ważna 7 dni');
select results_eq($$select kind, slot from private.season_rewards
    where player_id = '00000000-0000-0000-0000-0000000814a1' and kind = 'week'$$,
  $$values ('week'::text, 1::smallint)$$, 'wypłata za tydzień 1');
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-000000081401', true, null, '3 days');
select is(pg_temp.mails('00000000-0000-0000-0000-0000000814a1', 'Skrzynka tygodnia'), 1, 'raz na tydzień');

-- tydzień 2 (teraz): liczy się od nowa
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814b1', true);
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814c1', true);
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814d1', true);
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814e1', true);
select is(pg_temp.mails('00000000-0000-0000-0000-0000000814a1', 'Skrzynka tygodnia'), 1, 'tydzień 2: 4 wygrane');
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-0000000814f1', true);
select is(pg_temp.mails('00000000-0000-0000-0000-0000000814a1', 'Skrzynka tygodnia'), 2, 'tydzień 2: skrzynka');

-- ---- złoto za awans ----
select is((select start_league from private.season_elo_at
    where season = 1 and player_id = '00000000-0000-0000-0000-0000000814a1'), 1::smallint,
  'liga startowa A: Kamienna');
select is(pg_temp.mails('00000000-0000-0000-0000-0000000814a1', 'Awans: liga Żelazna'), 1, 'awans do Żelaznej');
select is((select reward from public.mail_messages
    where recipient_id = '00000000-0000-0000-0000-0000000814a1' and title = 'Awans: liga Żelazna'),
  '{0, 0, 0, 20}'::integer[], 'Żelazna: 20 zł');
-- skok o dwie ligi płaci za obie
update public.players set attack_rating = 1245 where id = '00000000-0000-0000-0000-0000000814a1';
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-00000008141a', true);
select results_eq($$select title, reward from public.mail_messages
    where recipient_id = '00000000-0000-0000-0000-0000000814a1' and title like 'Awans%' order by id$$,
  $$values ('Awans: liga Żelazna'::text, '{0, 0, 0, 20}'::integer[]), ('Awans: liga Stalowa', '{0, 0, 0, 30}'),
    ('Awans: liga Złota', '{0, 0, 0, 40}')$$, 'skok przez Stalową płaci za Stalową i Złotą');
-- spadek i ponowny awans bez drugiej wypłaty
update public.players set attack_rating = 1000 where id = '00000000-0000-0000-0000-0000000814a1';
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-00000008141a', false);
update public.players set attack_rating = 1300 where id = '00000000-0000-0000-0000-0000000814a1';
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-00000008141a', true);
select is((select count(*)::int from public.mail_messages
    where recipient_id = '00000000-0000-0000-0000-0000000814a1' and title like 'Awans%'), 3,
  'ponowny awans bez drugiej wypłaty');
-- H zaczyna sezon w Złotej (pierwsza zmiana Elo przy 1390 obrony): złoto tylko za Cesarską, po wygranej obronie
update public.players set defense_rating = 1390 where id = '00000000-0000-0000-0000-00000008141a';
update public.season_pairs set elo_count = 0;
delete from private.season_elo_at where player_id = '00000000-0000-0000-0000-00000008141a';
select pg_temp.fight('00000000-0000-0000-0000-0000000814a1', '00000000-0000-0000-0000-00000008141a', false);
select is((select start_league from private.season_elo_at
    where season = 1 and player_id = '00000000-0000-0000-0000-00000008141a'), 4::smallint, 'liga startowa H: Złota');
select results_eq($$select title from public.mail_messages
    where recipient_id = '00000000-0000-0000-0000-00000008141a' and title like 'Awans%'$$,
  $$values ('Awans: liga Cesarska'::text)$$, 'obrona daje awans do Cesarskiej, bez lig poniżej startowej');

-- ---- gracz ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000814a1');
select is((select count(*)::int from public.mail_inbox() where title like 'Awans%' or title = 'Skrzynka tygodnia'), 5,
  'gracz widzi swoje nagrody w poczcie');
select is((select count(*)::int from public.mail_inbox() where (title like 'Awans%' and title_en like 'Promoted: % league')
    or (title = 'Skrzynka tygodnia' and title_en = 'Weekly crate' and body_en like 'For % PvP wins in week %')), 5,
  'nagrody także po angielsku');
select throws_ok($$select * from private.season_rewards$$, '42501', null, 'gracz nie czyta dziennika wypłat');
select throws_ok($$update public.mail_messages set reward = '{0, 0, 0, 500}'$$, '42501', null,
  'gracz nie zmieni nagrody');
select pg_temp.as_player('00000000-0000-0000-0000-0000000814b1');
select is((select count(*)::int from public.mail_inbox() where title = 'Skrzynka tygodnia'), 0,
  'obcy gracz nie widzi cudzej skrzynki');

-- ---- usunięcie konta ----
reset role;
delete from auth.users where id = '00000000-0000-0000-0000-0000000814a1';
select is((select count(*)::int from private.season_rewards where player_id = '00000000-0000-0000-0000-0000000814a1'),
  0, 'usunięcie konta kasuje dziennik wypłat');
select is((select count(*)::int from public.season_audit where season = 1 and action = 'begin'), 1, 'start w logu');

select * from finish();
