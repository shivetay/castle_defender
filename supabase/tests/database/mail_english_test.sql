-- Testy wersji EN listów serwera (migracja `*_mail_english.sql`), `supabase test db` (pgTAP).
-- Kryteria: gracz czyta title_en/body_en swoich listów (także przez mail_inbox), nie czyta cudzych i nie zapisuje
-- tych kolumn; anon nie ma dostępu; CHECK pilnuje długości i znaków sterujących; nazwy EN władców, generałów, draftu i lig. Pełne ścieżki draftu, skrzyń i nagród sprawdzają
-- `hall_of_fame_test`, `season_rulers_test`, `unique_generals_test`, `season_chest_test` i `season_rewards_test`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000949a1'),  -- gracz A
  ('00000000-0000-0000-0000-0000000949b1');  -- gracz B

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;

insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, body_en, expires_at)
values ('00000000-0000-0000-0000-0000000949a1', gen_random_uuid(), 'Nowy władca', 'Treść', 'New ruler', 'Body',
  now() + interval '1 day');
insert into public.mail_messages (recipient_id, batch_id, title, body, expires_at)
values ('00000000-0000-0000-0000-0000000949a1', gen_random_uuid(), 'Od właścicielki', 'Treść', now() + interval '1 day');

-- ---- uprawnienia ----
select ok(has_column_privilege('authenticated', 'public.mail_messages', 'title_en', 'SELECT'), 'gracz czyta title_en');
select ok(has_column_privilege('authenticated', 'public.mail_messages', 'body_en', 'SELECT'), 'gracz czyta body_en');
select ok(not has_column_privilege('authenticated', 'public.mail_messages', 'title_en', 'UPDATE'),
  'gracz nie zmienia title_en');
select ok(not has_column_privilege('authenticated', 'public.mail_messages', 'body_en', 'UPDATE'),
  'gracz nie zmienia body_en');
select ok(not has_column_privilege('authenticated', 'public.mail_messages', 'title_en', 'INSERT'),
  'gracz nie wstawia listów');
select ok(not has_column_privilege('anon', 'public.mail_messages', 'title_en', 'SELECT'), 'anon nie czyta title_en');
select ok(not has_function_privilege('anon', 'public.mail_inbox()', 'EXECUTE'), 'anon nie woła mail_inbox');
select ok(not has_function_privilege('authenticated',
  'private.season_send_reward(integer, uuid, text, integer, text, text, text, text, integer[], integer)', 'EXECUTE'),
  'gracz nie woła season_send_reward');

-- ---- CHECK ----
select throws_ok($$insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, expires_at)
  values ('00000000-0000-0000-0000-0000000949a1', gen_random_uuid(), 'T', 'B', repeat('x', 25), now() + interval '1 day')$$,
  '23514', null, 'title_en najwyżej 24 znaki');
select throws_ok($$insert into public.mail_messages (recipient_id, batch_id, title, body, body_en, expires_at)
  values ('00000000-0000-0000-0000-0000000949a1', gen_random_uuid(), 'T', 'B', E'a\nb', now() + interval '1 day')$$,
  '23514', null, 'body_en bez znaków sterujących');

-- ---- nazwy EN ----
select is(private.ruler_title_en('wodz') || '|' || private.unique_general_title_en(15) || '|' || private.draft_title_en('general')
  || '|' || private.league_name_en(0) || '|' || private.league_name_en(5),
  'Warlord|Shield master Piran|General draft|Wooden|Imperial', 'nazwy po angielsku');

select ok((select bool_and(char_length('Promoted to ' || private.league_name_en(l)) <= 24) from generate_series(0, 5) l),
  'tytuł awansu EN mieści się w 24 znakach dla każdej ligi');

-- ---- gracz czyta swoje, nie cudze ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000949a1');
set local role authenticated;
select is((select title_en from public.mail_inbox() where title = 'Nowy władca'), 'New ruler', 'mail_inbox oddaje title_en');
select is((select body_en from public.mail_inbox() where title = 'Od właścicielki'), null,
  'list z panelu bez wersji EN');
select throws_ok($$update public.mail_messages set title_en = 'Hacked'$$, '42501', null, 'gracz nie nadpisze title_en');
reset role;
select pg_temp.as_player('00000000-0000-0000-0000-0000000949b1');
set local role authenticated;
select is((select count(*)::int from public.mail_inbox()), 0, 'gracz B nie widzi listów A');
reset role;

select * from finish();
rollback;
