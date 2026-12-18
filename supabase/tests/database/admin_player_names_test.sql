-- Testy nicków dla panelu admina (#895), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: admin dostaje nicki tylko podanych graczy; gracz i anon nie czytają nic; lista id ma granicę 200.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

create function pg_temp.login(p_claims jsonb) returns void language sql as $$
  select set_config('request.jwt.claims', p_claims::text, true)
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000895a1'), ('00000000-0000-0000-0000-0000000895a2'),
  ('00000000-0000-0000-0000-0000000895f1');
update public.players set nickname = 'KupiecA' where id = '00000000-0000-0000-0000-0000000895a1';
update public.players set nickname = 'KupiecB' where id = '00000000-0000-0000-0000-0000000895a2';

select pg_temp.login('{"sub": "00000000-0000-0000-0000-0000000895a1", "role": "authenticated",
  "user_metadata": {"role": "admin"}}');
set local role authenticated;
select throws_ok($$select * from public.admin_player_names(array['00000000-0000-0000-0000-0000000895a2']::uuid[])$$,
  '42501', 'forbidden', 'gracz nie czyta cudzego nicku, także z rolą admin w user_metadata');
select throws_ok($$select * from public.admin_player_names(array['00000000-0000-0000-0000-0000000895a1']::uuid[])$$,
  '42501', 'forbidden', 'gracz nie woła funkcji nawet o siebie');
reset role;

select pg_temp.login('{"role": "anon"}');
set local role anon;
select throws_ok($$select * from public.admin_player_names('{}'::uuid[])$$, '42501', null, 'anon nie ma EXECUTE');
reset role;

select pg_temp.login('{"sub": "00000000-0000-0000-0000-0000000895f1", "role": "authenticated",
  "app_metadata": {"role": "admin"}}');
set local role authenticated;
select results_eq(
  $$select player_id, nickname from public.admin_player_names(array['00000000-0000-0000-0000-0000000895a1',
    '00000000-0000-0000-0000-0000000895a2', '00000000-0000-0000-0000-0000000895ee']::uuid[]) order by nickname$$,
  $$values ('00000000-0000-0000-0000-0000000895a1'::uuid, 'KupiecA'),
    ('00000000-0000-0000-0000-0000000895a2'::uuid, 'KupiecB')$$,
  'admin dostaje nicki podanych graczy, nieznane id znika');
select is_empty($$select * from public.admin_player_names('{}'::uuid[])$$, 'pusta lista: brak wierszy');
select throws_ok($$select * from public.admin_player_names(null)$$, '22023', 'invalid_ids', 'null odrzucony');
select lives_ok($$select * from public.admin_player_names(array(select gen_random_uuid() from generate_series(1, 200)))$$,
  '200 id przechodzi');
select throws_ok(
  $$select * from public.admin_player_names(array(select gen_random_uuid() from generate_series(1, 201)))$$,
  '22023', 'invalid_ids', '201 id odrzucone');
reset role;

select * from finish();
rollback;
