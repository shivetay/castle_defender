-- Testy dokładnego kredytu produkcji (#515), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: seria uczciwych zapisów co 45 s z ułamkową produkcją (telefon przenosi resztę, serwer nie ucina
-- kredytu) przechodzi bez końca, kredyt jest dokładny i nie schodzi poniżej -tolerancji, a zapis z nadmiarem
-- dalej dostaje `economy_too_fast`. Kolumna kredytu ma typ numeric[], a gracz dalej jej nie zapisuje.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000515a1');
update public.players set attack_rating = 5150, defense_rating = 5150, age = 0 where id = '00000000-0000-0000-0000-0000000515a1';

-- Zamek: Dwór 1, donżon i Kamieniołom 1 (kamień 20 + 36 = 56 na godzinę od ADR 0145, czyli 0,7 sztuki
-- na 45 s), zapasy `p_amounts`.
create function pg_temp.castle(p_amounts jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 30, 1, 10, 10, 3, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '["G1", "G4"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

create function pg_temp.push(p_amounts jsonb) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_amounts) where player_id = '00000000-0000-0000-0000-0000000515a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

-- Poprzedni zapis zamku sprzed `p_ago` (zegar serwera): bump_revision ustawia updated_at na teraz.
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000515a1';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000515a1", "role": "authenticated"}', true)
$$;

-- 60 zapisów co 45 s jak z telefonu: kamień rośnie o 7 co 10 zapisów (0,7 sztuki na zapis, reszta zostaje
-- na telefonie). Z kredytem ucinanym w dół (#515) kamień tracił ułamek na każdym zapisie i zapis odpadał
-- po kilkunastu zapisach.
create function pg_temp.honest_run(p_saves integer) returns integer language plpgsql as $$
declare
  v_stone integer := 300;
  v_ok integer := 0;
begin
  for n in 1 .. p_saves loop
    perform pg_temp.age_castle(interval '45 seconds');
    perform pg_temp.as_a();
    v_stone := 300 + 7 * n / 10;
    begin
      execute 'set local role authenticated';
      perform pg_temp.push(jsonb_build_array(500, v_stone, 300, 50));
      execute 'reset role';
      v_ok := v_ok + 1;
    exception when others then
      execute 'reset role';
      return v_ok;
    end;
  end loop;
  return v_ok;
end;
$$;

select is((select data_type from information_schema.columns
    where table_schema = 'public' and table_name = 'castles' and column_name = 'economy_credit'),
  'ARRAY', 'economy_credit to tablica');
select is((select udt_name::text from information_schema.columns
    where table_schema = 'public' and table_name = 'castles' and column_name = 'economy_credit'),
  '_numeric', 'economy_credit ma typ numeric[] (#515)');

-- pierwszy zapis (serwer, bez bilansu), potem zapisy gracza
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000515a1', 5151, 12, pg_temp.castle('[500, 300, 300, 50]'));

select is(pg_temp.honest_run(60), 60, '60 uczciwych zapisów co 45 s z ułamkową produkcją przechodzi');
select is((select economy_credit[2] from public.castles where player_id = '00000000-0000-0000-0000-0000000515a1'),
  0::numeric, 'kredyt kamienia dokładny po 60 zapisach (bez dryfu w dół)');
select pg_temp.age_castle(interval '45 seconds');
select pg_temp.as_a();
set local role authenticated;
select lives_ok($$select pg_temp.push('[500, 342, 300, 50]')$$, 'kolejny zapis bez przyrostu kamienia');
reset role;
select is((select economy_credit[2] from public.castles where player_id = '00000000-0000-0000-0000-0000000515a1'),
  0.7::numeric, 'kredyt trzyma ułamek produkcji (45 s kamienia)');

-- nadmiar dalej odrzucony: 30 sztuk kamienia ponad 45 s produkcji (tolerancja to 5 minut i 2, czyli ok. 6,7 sztuki)
select pg_temp.age_castle(interval '45 seconds');
select pg_temp.as_a();
set local role authenticated;
select throws_ok($$select pg_temp.push('[500, 372, 300, 50]')$$, 'PT422', 'economy_too_fast',
  'kamień ponad produkcję i tolerancję odrzucony');
select throws_ok($$update public.castles set economy_credit = '{999999, 0, 0, 0}'
    where player_id = '00000000-0000-0000-0000-0000000515a1'$$, '42501', null, 'gracz nie ustawi kredytu produkcji');
reset role;

select * from finish();
rollback;
