-- Testy Wieści z panelu admina (#761, ADR 0086, migracja `*_news.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: gracz (authenticated) czyta tylko wpisy niezarchiwizowane z datą ≤ dziś (Europe/Warsaw), bez `updated_by`,
-- i nic nie doda ani nie zmieni; anon nic; admin (app_metadata.role = admin) czyta wszystkie, dodaje, poprawia
-- i archiwizuje, ale nie ustawia `id` ani `updated_by` (wyzwalacz), a usuwać nie może nikt. CHECK: tytuł 1–24,
-- treść 1–240, bez znaków sterujących. Pierwsze ogłoszenie (id 1) jest z migracji.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(27);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000761f1'),  -- admin
  ('00000000-0000-0000-0000-0000000761a2'),  -- gracz
  ('00000000-0000-0000-0000-0000000761b2');  -- gracz z user_metadata.role = admin

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000761f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000761a2", "role": "authenticated"}', true)
$$;
create function pg_temp.as_fake_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000761b2", "role": "authenticated",
    "user_metadata": {"role": "admin"}}', true)
$$;
-- dziś w Europe/Warsaw, jak w polityce gracza
create function pg_temp.today() returns date language sql as $$
  select (now() at time zone 'Europe/Warsaw')::date
$$;
grant execute on function pg_temp.today() to authenticated;

-- ---- schemat i pierwsze ogłoszenie ----
select ok((select c.relrowsecurity from pg_class c where c.oid = 'public.news'::regclass), 'RLS na news');
select is((select count(*)::int from pg_policies where tablename = 'news' and cmd = 'DELETE'), 0, 'bez polityki DELETE');
select is((select title from public.news where id = 1), 'Tablica przy Dworze', 'pierwsze ogłoszenie z migracji');
select is((select published_on from public.news where id = 1), date '2026-12-04', 'data pierwszego ogłoszenia');

-- ---- admin ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$insert into public.news (title, body) values ('Nowa wieść', 'Treść nowej wieści.')$$,
  'admin dodaje wieść (data domyślnie dziś)');
select is((select published_on from public.news where title = 'Nowa wieść'), pg_temp.today(), 'data domyślna to dziś');
select ok((select id from public.news where title = 'Nowa wieść') > 1, 'id nowej wieści po pierwszym ogłoszeniu');
select lives_ok($$insert into public.news (published_on, title, body)
    values (pg_temp.today() + 10, 'Zaplanowana', 'Za dziesięć dni.')$$, 'admin planuje wieść na przyszłość');
select lives_ok($$insert into public.news (published_on, title, body)
    values (pg_temp.today() - 1, 'Do archiwum', 'Wczorajsza.')$$, 'admin dodaje wczorajszą wieść');
select lives_ok($$update public.news set archived_at = now() where title = 'Do archiwum'$$, 'admin archiwizuje');
select lives_ok($$update public.news set body = 'Poprawiona treść.' where title = 'Nowa wieść'$$, 'admin poprawia treść');
select throws_ok($$insert into public.news (id, title, body) values (99, 'Z id', 'x')$$, '42501', null,
  'admin nie ustawia id');
select throws_ok($$update public.news set id = 99 where title = 'Nowa wieść'$$, '42501', null, 'id się nie zmienia');
select throws_ok($$update public.news set updated_by = '00000000-0000-0000-0000-0000000761a2'
    where title = 'Nowa wieść'$$, '42501', null, 'admin nie ustawia updated_by');
select throws_ok(format($$insert into public.news (title, body) values (%L, 'x')$$, repeat('a', 25)), '23514', null,
  'tytuł ponad 24 znaki odrzucony');
select throws_ok(format($$insert into public.news (title, body) values ('T', %L)$$, repeat('a', 241)), '23514', null,
  'treść ponad 240 znaków odrzucona');
select throws_ok($$insert into public.news (title, body) values ('', 'x')$$, '23514', null, 'pusty tytuł odrzucony');
select throws_ok($$insert into public.news (title, body) values ('T', E'dwie\nlinie')$$, '23514', null,
  'znak sterujący odrzucony');
select is((select count(*)::int from public.news), 4, 'admin widzi wszystkie, także zaplanowane i archiwalne');
select throws_ok($$delete from public.news where id = 1$$, '42501', null, 'admin też nie usuwa');
reset role;
select is((select updated_by from public.news where title = 'Nowa wieść'),
  '00000000-0000-0000-0000-0000000761f1'::uuid, 'updated_by z tokenu admina');

-- ---- gracz czyta opublikowane, ale nie zmienia ----
select pg_temp.as_player();
set local role authenticated;
select is((select array_agg(title order by id) from public.news), array['Tablica przy Dworze', 'Nowa wieść'],
  'gracz widzi tylko opublikowane i niezarchiwizowane');
select throws_ok($$select updated_by from public.news$$, '42501', null, 'gracz nie czyta updated_by');
select throws_ok($$insert into public.news (title, body) values ('Hack', 'x')$$, '42501', null, 'gracz nie dodaje');
update public.news set title = 'Zmieniona' where id = 1;
reset role;
select is((select title from public.news where id = 1), 'Tablica przy Dworze', 'gracz nie zmienił wieści');

select pg_temp.as_fake_admin();
set local role authenticated;
update public.news set title = 'Zmieniona' where id = 1;
reset role;
select is((select title from public.news where id = 1), 'Tablica przy Dworze', 'user_metadata nie daje admina');

-- ---- anon nic ----
select set_config('request.jwt.claims', '{"role": "anon"}', true);
set local role anon;
select throws_ok($$select title from public.news$$, '42501', null, 'anon nie czyta');
reset role;

select * from finish();
rollback;
