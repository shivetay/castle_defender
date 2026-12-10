-- Testy strony startu ataku (#601, ADR 0084, migracja `*_attack_side.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: `private.side_revealed` liczy odsłonięcie jak gra (te same przypadki co AttackSide.SERVER_CASES
-- w `tests/test_attack_side.gd`); od ADR 0127 `launch_attack` nie przyjmuje żadnej pierwszej strony (`bad_side`),
-- także odsłoniętej zwiadem (zwiad daje tylko drugi start, `second_attack_start_test.sql`); ze starą wersją symulacji
-- nadal `unsupported_version`; brak pola to strona domyślna (null); `begin_bot_attack` też bez strony; powtórka i job
-- workera oddają stronę starych ataków; gracz nie czyta kolumny i nie woła funkcji. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(35);

-- ---- odsłonięcie: te same przypadki co w grze ----
select is(private.side_revealed(array[0, 0, 5, 5], '[0, 0, 1, 1]', 0), true, 'róg: północ');
select is(private.side_revealed(array[0, 0, 5, 5], '[0, 0, 1, 1]', 3), true, 'róg: zachód');
select is(private.side_revealed(array[0, 0, 5, 5], '[0, 0, 1, 1]', 2), false, 'róg: nie południe');
select is(private.side_revealed(array[0, 0, 5, 5], '[0, 0, 1, 1]', 1), false, 'róg: nie wschód');
select is(private.side_revealed(array[0, 0, 5, 5], '[2, 4, 1, 1]', 2), true, 'środek dołu: południe');
select is(private.side_revealed(array[0, 0, 5, 5], '[2, 4, 1, 1]', 1), false, 'środek dołu: nie wschód');
select is(private.side_revealed(array[10, 10, 20, 6], '[10, 12, 2, 2]', 3), true, 'szeroki zamek: zachód');
select is(private.side_revealed(array[10, 10, 20, 6], '[10, 12, 2, 2]', 0), false, 'szeroki zamek: nie północ');
select is(private.side_revealed(array[10, 10, 20, 6], '[28, 15, 2, 1]', 1), true, 'szeroki zamek: wschód');
select is(private.side_revealed(array[10, 10, 8, 8], '[0, 0, 10, 10]', 0), false, 'obszar obok zamku');
select is(private.side_revealed(array[10, 10, 8, 8], '[16, 0, 4, 11]', 1), true, 'obszar wystający: wschód');
select is(private.side_revealed(array[10, 10, 8, 8], '[16, 0, 4, 11]', 2), false, 'obszar wystający: nie południe');
select is(private.side_revealed(array[0, 0, 5, 5], '{}', 0), false, 'zwiad bez obszaru');
select is(private.castle_box('{"grid": {"buildings": [[1, 21, 1, 20, 20, 3, 3], [2, 5, 1, 26, 22, 2, 2]]}}'),
  array[20, 20, 8, 4], 'zabudowa z budynków kopii');

-- A atakuje sześć zamków (jeden atak w toku na obrońcę): `open`, `hidden`, `plain` i `old_sim` po zwiadzie sukces
-- z obszarem w lewym górnym rogu zamku (północ i zachód), `stale` po takim zwiadzie sprzed doby, `detected` po zwiadzie
-- wykrytym (bez danych). Ranking w paśmie 66 010 (bez prawdziwych graczy).
create temp table side_attacks (tag text primary key, id uuid not null, defender uuid not null) on commit drop;
insert into side_attacks values
  ('open', gen_random_uuid(), '00000000-0000-0000-0000-0000000601b1'),
  ('hidden', gen_random_uuid(), '00000000-0000-0000-0000-0000000601b2'),
  ('plain', gen_random_uuid(), '00000000-0000-0000-0000-0000000601b3'),
  ('old_sim', gen_random_uuid(), '00000000-0000-0000-0000-0000000601b4'),
  ('stale', gen_random_uuid(), '00000000-0000-0000-0000-0000000601b5'),
  ('detected', gen_random_uuid(), '00000000-0000-0000-0000-0000000601b6');
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000601a1');
insert into auth.users (id) select defender from side_attacks;
update public.players set attack_rating = 66010, defense_rating = 66010, age = 0
where id in (select defender from side_attacks) or id = '00000000-0000-0000-0000-0000000601a1';
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into private.sim_versions (version, supported) values (1000, true), (1001, true)
  on conflict (version) do update set supported = true;

insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000601a1', 6011, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Strony'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 3], [2, 0, 3]]'::jsonb)));

-- zwiady A: sukces 20% z obszarem [20, 20, 1, 1] zabudowy [20, 20, 5, 5] (sprzed doby przy `stale`), przy `detected`
-- wykryci bez danych
insert into private.scout_missions (attacker_id, defender_id, duration, trackers, scouts, started_at, ends_at, outcome,
  percent, returned, intel)
select '00000000-0000-0000-0000-0000000601a1', s.defender, 0, 1, 0,
  now() - case s.tag when 'stale' then interval '30 hours' else interval '1 hour' end,
  now() - case s.tag when 'stale' then interval '25 hours' else interval '50 minutes' end,
  case s.tag when 'detected' then 2 else 0 end, case s.tag when 'detected' then 0 else 20 end, 1,
  case s.tag when 'detected' then '{}'::jsonb else '{"region": [20, 20, 1, 1]}'::jsonb end
from side_attacks s;

-- ataki A w toku (zarys celu: donżon [20, 20, 5, 5]); wstawione bez wyzwalaczy startu, jak po begin_attack
set local session_replication_role = replica;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, status, started_at, castle_snapshot,
  defense_snapshot, attacker_army)
select s.id, '00000000-0000-0000-0000-0000000601a1', s.defender, 1, 1, 'started', now(),
  '{"grid": {"buildings": [[1, 21, 1, 20, 20, 5, 5]]}}', '{}', '[[0, 3]]'
from side_attacks s;
set local session_replication_role = origin;

create function pg_temp.launch(tag text, side int, sim int default 1001) returns text language plpgsql as $$
declare
  r record;
begin
  select * into r from public.launch_attack('00000000-0000-0000-0000-0000000601a1',
    (select s.id from side_attacks s where s.tag = launch.tag),
    '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0,
      "flank_left": true}]', null, sim, side::smallint);
  return coalesce(r.side::text, 'null');
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.stored(tag text) returns smallint language sql as $$
  select a.attack_side from public.attacks a where a.id = (select s.id from side_attacks s where s.tag = stored.tag)
$$;
grant select on side_attacks to service_role;
grant execute on function pg_temp.launch(text, int, int), pg_temp.stored(text) to service_role;

set local role service_role;

-- ---- atak na gracza ----
select is(pg_temp.launch('hidden', 4), 'bad_side', 'strona spoza 0..3');
select is(pg_temp.launch('hidden', -1), 'bad_side', 'ujemna strona');
select is(pg_temp.launch('hidden', 2), 'bad_side', 'ADR 0127: południe bez zwiadu odrzucone');
select is(pg_temp.stored('hidden'), null::smallint, 'odrzucona strona niczego nie zapisuje');
select is(pg_temp.launch('open', 3), 'bad_side', 'ADR 0127: zachód odsłonięty zwiadem też odrzucony');
select is(pg_temp.stored('open'), null::smallint, 'strona niezapisana');
select is(pg_temp.launch('open', null), 'null', 'po odrzuceniu atak startuje bez strony');
select is(pg_temp.launch('plain', null), 'null', 'bez pola: strona domyślna jak dotąd');
select is(pg_temp.launch('old_sim', 0, 1000), 'unsupported_version', 'strona ze starą wersją symulacji');
select is(pg_temp.launch('stale', 0), 'bad_side', 'ADR 0127: strona po starym zwiadzie odrzucona');
select is(pg_temp.launch('detected', 0), 'bad_side', 'ADR 0127: strona po zwiadzie bez danych odrzucona');

-- ---- zamek-bot: też bez strony (ADR 0127) ----
create function pg_temp.bot(side int) returns text language plpgsql as $$
declare
  r record;
begin
  -- 6 ataków na graczy i ten start mieszczą się w limicie startów (10 na 10 minut)
  select * into r from public.begin_bot_attack('00000000-0000-0000-0000-0000000601a1', 0::smallint, '[[0, 3]]', 6010,
    '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0,
      "flank_left": true}]', null, 1001, null, side::smallint);
  return coalesce(r.side::text, 'null');
exception when others then
  return sqlerrm;
end;
$$;
reset role;
grant execute on function pg_temp.bot(int) to service_role;
set local role service_role;
select is(pg_temp.bot(5), 'bad_side', 'bot: strona spoza 0..3');
select is(pg_temp.bot(1), 'bad_side', 'ADR 0127: bot bez wyboru strony');
select is(pg_temp.bot(null), 'null', 'bot: strona domyślna');
reset role;

-- ---- powtórka i job workera: stare ataki ze stroną (zapisaną przed ADR 0127, bez wyzwalaczy) ----
set local session_replication_role = replica;
update public.attacks set status = 'finished', finished_at = now(), attacker_techs = '{}', attack_side = 3,
  result = '{"won": false, "percent": 0, "stars": [false, false, false]}', loot = array[0, 0, 0, 0]
where id = (select id from side_attacks where tag = 'open');
set local session_replication_role = origin;
set local role service_role;
select is((select side from public.attack_replay('00000000-0000-0000-0000-0000000601b1',
  (select id from side_attacks where tag = 'open'))), 3::smallint, 'powtórka u obrońcy ze stroną');
reset role;
create temp table bot_attack on commit drop as
  select a.id from public.attacks a
  where a.attacker_id = '00000000-0000-0000-0000-0000000601a1' and a.bot_idx is not null
  order by a.started_at desc limit 1;
-- w kolejce tylko ten atak (jak po końcu bitwy), od razu do wzięcia
set local session_replication_role = replica;
update public.attacks set attack_side = 1 where id = (select id from bot_attack);
set local session_replication_role = origin;
delete from private.attack_verifications;
insert into private.attack_verifications (attack_id, not_before) select id, now() - interval '1 minute' from bot_attack;
select is((select (private.claim_verification('worker-601') ->> 'side')::int), 1, 'job workera niesie stronę');

-- ---- gracz nie czyta strony i nie woła funkcji ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000601a1"}', true);
select throws_ok($$select attack_side from public.attacks$$, '42501', null, 'gracz nie czyta strony ataku');
select lives_ok($$select id, status from public.attacks$$, 'gracz czyta swoje ataki jak dotąd');
select throws_ok($$select private.side_revealed(array[0, 0, 5, 5], '[0, 0, 1, 1]', 0)$$, '42501', null,
  'gracz nie woła side_revealed');
select throws_ok($$select * from public.launch_attack('00000000-0000-0000-0000-0000000601a1', gen_random_uuid(), '[]',
    null, 1001, 0::smallint)$$, '42501', null, 'gracz nie woła launch_attack');
select throws_ok($$select * from public.begin_bot_attack('00000000-0000-0000-0000-0000000601a1', 0::smallint, '[]', 1,
    '[]', null, 1001, null, 0::smallint)$$, '42501', null, 'gracz nie woła begin_bot_attack');
reset role;

select * from finish();
rollback;
