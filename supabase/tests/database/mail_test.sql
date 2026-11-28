-- Testy poczty władcy (#411, #422, ADR 0023, migracja `*_mail.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: gracz czyta tylko swoje widoczne wiadomości (bez sent_by i recipient_id), zmienia tylko read_at
-- swoich (czas serwera, bez cofania), nie wysyła i nie odbiera sam; obcy gracz nie widzi i nie odbiera cudzej
-- poczty; anon nic. Wysyłka, wyszukiwanie, lista i wycofanie tylko service_role (Edge Function admin_mail):
-- lista do 50, wszyscy z zamkiem, limit 20 nagród na dobę, CHECK treści i nagrody. Odbiór: drugi odbiór
-- odrzucony (already_claimed), pełny magazyn (storage_full) w całości, nagroda w castle_loot_pending, złoto
-- w private.ruler_gold_left, wygasła i wycofana niedostępna.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(78);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000411f1'),  -- admin
  ('00000000-0000-0000-0000-0000000411a1'),  -- gracz A (zamek)
  ('00000000-0000-0000-0000-0000000411b1'),  -- gracz B (zamek)
  ('00000000-0000-0000-0000-0000000411c1');  -- gracz C (bez zamku)
update public.players set nickname = 'Bolko_Wielki' where id = '00000000-0000-0000-0000-0000000411a1';
update public.players set nickname = 'Mieszko' where id = '00000000-0000-0000-0000-0000000411b1';
update public.players set nickname = 'Bolesław' where id = '00000000-0000-0000-0000-0000000411c1';

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000411f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000411a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000411b1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- Zamek: Dwór 1, donżon, Chata drwala 1 (pojemność 1000), zapasy `p_amounts`.
create function pg_temp.castle(p_amounts jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;
create temp table ids (name text primary key, id bigint, batch uuid);
grant select, insert on ids to authenticated, service_role;

select pg_temp.as_a();
set local role authenticated;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000411a1', 1, 12, pg_temp.castle('[480, 300, 280, 50]'));
reset role;
select pg_temp.as_b();
set local role authenticated;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000411b1', 2, 12, pg_temp.castle('[0, 0, 0, 0]'));
reset role;

-- ---- RLS i uprawnienia ----
select ok((select c.relrowsecurity from pg_class c where c.oid = 'public.mail_messages'::regclass), 'RLS na poczcie');
select ok(not has_table_privilege('authenticated', 'public.mail_messages', 'INSERT'), 'gracz nie dodaje wiadomości');
select ok(not has_table_privilege('authenticated', 'public.mail_messages', 'DELETE'), 'gracz nie usuwa wiadomości');
select ok(not has_column_privilege('authenticated', 'public.mail_messages', 'sent_by', 'SELECT'), 'gracz nie czyta sent_by');
select ok(not has_column_privilege('authenticated', 'public.mail_messages', 'recipient_id', 'SELECT'),
  'gracz nie czyta recipient_id');
select ok(not has_column_privilege('authenticated', 'public.mail_messages', 'batch_id', 'SELECT'),
  'gracz nie czyta batch_id');
select ok(not has_column_privilege('authenticated', 'public.mail_messages', 'claimed_at', 'UPDATE'),
  'gracz nie zmienia claimed_at');
select ok(not has_column_privilege('authenticated', 'public.mail_messages', 'archived_at', 'UPDATE'),
  'gracz nie zmienia archived_at');
select ok(not has_table_privilege('anon', 'public.mail_messages', 'SELECT'), 'anon nie czyta poczty');
select ok(not has_function_privilege('authenticated', 'public.mail_send(uuid, boolean, uuid[], text, text, integer[], integer)', 'EXECUTE'),
  'gracz nie woła mail_send');
select ok(not has_function_privilege('authenticated', 'public.mail_find_players(text)', 'EXECUTE'),
  'gracz nie woła mail_find_players');
select ok(not has_function_privilege('authenticated', 'public.mail_batches()', 'EXECUTE'), 'gracz nie woła mail_batches');
select ok(not has_function_privilege('authenticated', 'public.mail_archive(uuid)', 'EXECUTE'), 'gracz nie woła mail_archive');
select ok(not has_function_privilege('authenticated', 'public.claim_mail(uuid, bigint)', 'EXECUTE'), 'gracz nie woła claim_mail');
select ok(not has_function_privilege('anon', 'public.mail_inbox()', 'EXECUTE'), 'anon nie woła mail_inbox');
select ok(not has_function_privilege('anon', 'public.mail_mark_read(bigint)', 'EXECUTE'), 'anon nie woła mail_mark_read');

-- admin z tokenu też nie pisze przez REST: wysyłka tylko przez Edge Function
select pg_temp.as_admin();
set local role authenticated;
select throws_ok($$insert into public.mail_messages (recipient_id, batch_id, title, body, expires_at)
    values ('00000000-0000-0000-0000-0000000411a1', gen_random_uuid(), 'Hej', 'Treść', now() + interval '1 day')$$,
  '42501', null, 'admin nie dodaje wiadomości przez REST');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', 'B', null, 30)$$,
  '42501', null, 'admin z tokenu nie woła mail_send bezpośrednio');
reset role;

-- ---- wyszukiwanie ----
select pg_temp.as_server();
set local role service_role;
select is((select array_agg(nickname order by nickname) from public.mail_find_players('bol')),
  array['Bolesław', 'Bolko_Wielki'], 'po fragmencie nicku bez wielkości liter');
select is((select nickname from public.mail_find_players('bol') limit 1), 'Bolko_Wielki', 'najpierw gracze z zamkiem');
select is((select count(*)::integer from public.mail_find_players('o_w')), 1, '_ dosłownie, nie jako dowolny znak');
select is((select count(*)::integer from public.mail_find_players('%%')), 0, '% dosłownie, nie jako dowolny ciąg');
select throws_ok($$select * from public.mail_find_players('b')$$, 'P0001', 'bad_query', 'za krótkie zapytanie');
select is((select nickname from public.mail_find_players('00000000-0000-0000-0000-0000000411B1')), 'Mieszko',
  'po pełnym uuid');

-- ---- wysyłka ----
select lives_ok($$insert into ids (name, batch) select 'one', batch_id from public.mail_send('00000000-0000-0000-0000-0000000411f1',
    false, array['00000000-0000-0000-0000-0000000411a1']::uuid[], 'Witaj', 'Dzięki za grę!', null, 30)$$,
  'wiadomość do jednego gracza');
select is((select array[delivered, skipped] from public.mail_send('00000000-0000-0000-0000-0000000411f1', false,
    array['00000000-0000-0000-0000-0000000411a1', '00000000-0000-0000-0000-0000000411c1',
      '00000000-0000-0000-0000-0000000411a1']::uuid[], 'Dar', 'Rekompensata', array[300, 0, 0, 40], 7)),
  array[1, 1], 'lista: duplikat raz, gracz bez zamku pominięty');
insert into ids (name, id) select 'gift_a', max(id) from public.mail_messages where title = 'Dar';
select is((select array[delivered, skipped] from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null,
    'Ogłoszenie', 'Nowa epoka już jest', null, 30)), array[2, 0], 'wszyscy z zamkiem');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', false,
    (select array_agg(gen_random_uuid()) from generate_series(1, 51)), 'T', 'B', null, 30)$$,
  'P0001', 'bad_recipients', 'najwyżej 50 odbiorców');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', false, '{}', 'T', 'B', null, 30)$$,
  'P0001', 'bad_recipients', 'pusta lista');
select throws_ok($$select * from public.mail_send(null, true, null, 'T', 'B', null, 30)$$, 'P0001', 'not_admin', 'bez admina');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', 'B', null, 366)$$,
  'P0001', 'bad_expiry', 'wygasanie najpóźniej po 365 dniach');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', 'B', array[5001, 0, 0, 0], 30)$$,
  '23514', null, 'drewno do 5000');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', 'B', array[0, 0, 0, 501], 30)$$,
  '23514', null, 'złoto do 500');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', 'B', array[0, 0, 0, 0], 30)$$,
  '23514', null, 'pusta nagroda odrzucona');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', 'B', array[1, 0, 0], 30)$$,
  '23514', null, 'nagroda to 4 liczby');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', 'B', array[-1, 5, 0, 0], 30)$$,
  '23514', null, 'bez ujemnych');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, repeat('x', 25), 'B', null, 30)$$,
  '23514', null, 'tytuł do 24 znaków');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', repeat('x', 241), null, 30)$$,
  '23514', null, 'treść do 240 znaków');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, 'T', E'a\nb', null, 30)$$,
  '23514', null, 'bez znaków sterujących');
select throws_ok($$select * from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null, '', 'B', null, 30)$$,
  '23514', null, 'pusty tytuł');
select is((select sent_by from public.mail_messages where title = 'Witaj'), '00000000-0000-0000-0000-0000000411f1'::uuid,
  'serwer zapisuje, kto wysłał');
reset role;

-- ---- gracz czyta ----
select pg_temp.as_a();
set local role authenticated;
select is((select array_agg(title order by id) from public.mail_inbox()), array['Witaj', 'Dar', 'Ogłoszenie'],
  'gracz A widzi swoje 3 wiadomości');
select is((select title from public.mail_inbox() limit 1), 'Ogłoszenie', 'najnowsza pierwsza');
select ok((select bool_and(read_at is null and claimed_at is null) from public.mail_inbox()), 'wszystko nowe');
select throws_ok($$select sent_by from public.mail_messages$$, '42501', null, 'gracz nie czyta sent_by');
select throws_ok($$select * from public.mail_messages$$, '42501', null, 'select * zawiera sent_by, więc odmowa');
select ok(public.mail_mark_read((select id from public.mail_inbox() where title = 'Witaj')), 'oznacza swoją jako przeczytaną');
select isnt((select read_at from public.mail_inbox() where title = 'Witaj'), null, 'read_at ustawione');
select lives_ok($$update public.mail_messages set read_at = null where title = 'Witaj'$$, 'próba cofnięcia odczytu');
select isnt((select read_at from public.mail_inbox() where title = 'Witaj'), null, 'odczytu nie da się cofnąć');
select lives_ok($$update public.mail_messages set read_at = '2000-01-01' where title = 'Ogłoszenie'$$, 'odczyt z czasem z telefonu');
select ok((select read_at > now() - interval '1 minute' from public.mail_inbox() where title = 'Ogłoszenie'),
  'czas odczytu z serwera, nie z telefonu');
select throws_ok($$update public.mail_messages set claimed_at = now()$$, '42501', null, 'gracz nie oznaczy odbioru');
select throws_ok($$update public.mail_messages set reward = array[5000, 5000, 5000, 500]$$, '42501', null,
  'gracz nie zmieni nagrody');
select throws_ok($$delete from public.mail_messages$$, '42501', null, 'gracz nie usuwa');
select throws_ok($$insert into public.mail_messages (recipient_id, batch_id, title, body, expires_at)
    values ('00000000-0000-0000-0000-0000000411a1', gen_random_uuid(), 'Ja', 'Sobie', now() + interval '1 day')$$,
  '42501', null, 'gracz nie wyśle sobie');
reset role;

-- obcy gracz nie widzi i nie oznacza cudzej
select pg_temp.as_b();
set local role authenticated;
select is((select array_agg(title) from public.mail_inbox()), array['Ogłoszenie'], 'gracz B widzi tylko swoje');
select ok(not public.mail_mark_read((select id from ids where name = 'gift_a')), 'B nie oznaczy wiadomości A');
reset role;
select is((select read_at from public.mail_messages where id = (select id from ids where name = 'gift_a')), null,
  'wiadomość A nietknięta');

-- ---- odbiór ----
select pg_temp.as_server();
set local role service_role;
select throws_ok($$select * from public.claim_mail('00000000-0000-0000-0000-0000000411b1', (select id from ids where name = 'gift_a'))$$,
  'P0001', 'mail_unavailable', 'B nie odbierze nagrody A');
select throws_ok($$select * from public.claim_mail('00000000-0000-0000-0000-0000000411a1', (select min(id) from public.mail_messages where title = 'Witaj'))$$,
  'P0001', 'no_reward', 'wiadomość bez nagrody');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000411a1', '{}', 0), 175::bigint, 'złoto przed pocztą');
select is((select reward from public.claim_mail('00000000-0000-0000-0000-0000000411a1', (select id from ids where name = 'gift_a'))),
  array[300, 0, 0, 40], 'odbiór nagrody');
select throws_ok($$select * from public.claim_mail('00000000-0000-0000-0000-0000000411a1', (select id from ids where name = 'gift_a'))$$,
  'P0001', 'already_claimed', 'drugi odbiór odrzucony');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000411a1'),
  '{300, 0, 0, 40}'::bigint[], 'nagroda czeka na zapis zamku');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000411a1', '{}', 0), 215::bigint,
  'złoto z poczty w private.ruler_gold_left');
-- pełny magazyn: 480 + 300 czekające + 300 > 1000; całość odrzucona, także złoto
select lives_ok($$insert into ids (name, id) select 'big', null from public.mail_send('00000000-0000-0000-0000-0000000411f1', false,
    array['00000000-0000-0000-0000-0000000411a1']::uuid[], 'Duży dar', 'Dużo', array[300, 0, 0, 10], 30)$$, 'drugi dar');
select throws_ok($$select * from public.claim_mail('00000000-0000-0000-0000-0000000411a1', (select max(id) from public.mail_messages))$$,
  'P0001', 'storage_full', 'nagroda ponad magazyn odrzucona w całości');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000411a1'),
  '{300, 0, 0, 40}'::bigint[], 'po storage_full nic nie doszło');
reset role;

-- wygasła i wycofana niedostępne
update public.mail_messages set created_at = now() - interval '10 days', expires_at = now() - interval '1 second'
where id = (select max(id) from public.mail_messages);
set local role service_role;
select throws_ok($$select * from public.claim_mail('00000000-0000-0000-0000-0000000411a1', (select max(id) from public.mail_messages))$$,
  'P0001', 'mail_unavailable', 'wygasła nagroda niedostępna');
select is(public.mail_archive((select batch from ids where name = 'one')), 1, 'wycofanie wysyłki');
reset role;
select pg_temp.as_a();
set local role authenticated;
select is((select array_agg(title order by id) from public.mail_inbox()), array['Dar', 'Ogłoszenie'],
  'wygasła i wycofana znikają z poczty');
reset role;
set local role service_role;
select is((select array[recipients, claimed] from public.mail_batches() where title = 'Dar'), array[1, 1],
  'lista wysyłek z liczbą odebranych');
select isnt((select archived_at from public.mail_batches() where title = 'Witaj'), null, 'wycofana na liście wysyłek');

-- ---- limit 20 nagród na dobę ----
select lives_ok($$select public.mail_send('00000000-0000-0000-0000-0000000411f1', false,
    array['00000000-0000-0000-0000-0000000411b1']::uuid[], 'Dar ' || g, 'B', array[1, 0, 0, 0], 30)
  from generate_series(1, 20) g$$, '20 nagród dla B');
select is((select array[delivered, skipped] from public.mail_send('00000000-0000-0000-0000-0000000411f1', true, null,
    'Dar 21', 'B', array[1, 0, 0, 0], 30)), array[1, 1], 'wszyscy: B ponad limit pominięty, A dostaje');
select is((select delivered from public.mail_send('00000000-0000-0000-0000-0000000411f1', false,
    array['00000000-0000-0000-0000-0000000411b1']::uuid[], 'Info', 'Bez nagrody', null, 30)), 1,
  'wiadomość bez nagrody nie ma limitu');
reset role;

-- ---- konto usunięte: poczta znika ----
delete from auth.users where id = '00000000-0000-0000-0000-0000000411b1';
select is((select count(*)::integer from public.mail_messages where recipient_id = '00000000-0000-0000-0000-0000000411b1'), 0,
  'poczta kasuje się z kontem');

select * from finish();
rollback;
