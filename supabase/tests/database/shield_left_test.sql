-- Testy czasu tarczy po obronie (#1234), pgTAP: gracz widzi sekundy swojej tarczy, nigdy cudzej, a anon nic.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(6);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001234a1'), ('00000000-0000-0000-0000-0000001234b1'),
  ('00000000-0000-0000-0000-0000001234c1');
insert into public.shields (player_id, until) values
  ('00000000-0000-0000-0000-0000001234a1', now() + interval '8 hours'),
  ('00000000-0000-0000-0000-0000001234c1', now() - interval '1 hour');

create function pg_temp.act_as(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_id is null then ''
    else jsonb_build_object('sub', p_id, 'role', 'authenticated')::text end, true)
$$;

select is((select p.prosecdef from pg_proc p where p.oid = 'public.shield_left()'::regprocedure), false,
  'funkcja działa z prawami gracza, więc obowiązuje RLS');

select pg_temp.act_as('00000000-0000-0000-0000-0000001234a1');
set local role authenticated;
select is(public.shield_left(), 28800, 'właściciel widzi 8 h swojej tarczy');
reset role;
select pg_temp.act_as('00000000-0000-0000-0000-0000001234b1');
set local role authenticated;
select is(public.shield_left(), 0, 'obcy gracz nie dostaje cudzej tarczy');
reset role;
select pg_temp.act_as('00000000-0000-0000-0000-0000001234c1');
set local role authenticated;
select is(public.shield_left(), 0, 'miniona tarcza: 0 s, nigdy mniej');
reset role;

select pg_temp.act_as(null);
set local role authenticated;
select is(public.shield_left(), 0, 'bez konta w tokenie: 0 s');
reset role;
set local role anon;
select throws_ok($$select public.shield_left()$$, '42501', null, 'anon nie woła funkcji');
reset role;

select * from finish();
rollback;
