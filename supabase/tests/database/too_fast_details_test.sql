-- Testy szczegółów odrzuconych zapisów zamku (migracja `*_too_fast_details.sql`), pgTAP.
-- Kryteria: `economy_too_fast` i `build_too_fast` mają ten sam kod i komunikat co wcześniej, a DETAIL podaje
-- liczby z bilansu (surowiec, nadmiar, tolerancja, czas od zapisu, produkcja). Skrócenie budowy ze sklepu
-- (`private.castle_build_bonus`) zużyte w zapisie widać w DETAIL obu sprawdzeń. Odrzucony zapis dalej cofa
-- skasowanie premii, a uczciwy zapis przechodzi jak dotąd.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(11);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000d7a11');

-- Zamek: Dwór `p_manor`, donżon i Kamieniołom 1 (kamień 20 + 40 = 60 na godzinę), zapasy `p_amounts`.
create function pg_temp.castle(p_amounts jsonb, p_manor integer default 1) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), '[2, 21, 1, 40, 40, 2, 2]'::jsonb, '[3, 30, 1, 10, 10, 3, 2]'::jsonb)),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '["G1", "G4"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, integer) to authenticated;

create function pg_temp.push(p_amounts jsonb, p_manor integer default 1) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_amounts, p_manor) where player_id = '00000000-0000-0000-0000-0000000d7a11'
$$;
grant execute on function pg_temp.push(jsonb, integer) to authenticated;

-- Komunikat i DETAIL błędu zapisu (null: zapis przeszedł).
create function pg_temp.error_of(p_sql text) returns text language plpgsql as $$
declare
  v_detail text;
begin
  execute p_sql;
  return null;
exception when others then
  get stacked diagnostics v_detail = pg_exception_detail;
  return sqlstate || ' ' || sqlerrm || ' | ' || coalesce(v_detail, '');
end;
$$;
grant execute on function pg_temp.error_of(text) to authenticated;
create temp table details (d text);
grant insert on details to authenticated;

-- Poprzedni zapis zamku sprzed `p_ago` (zegar serwera): bump_revision ustawia updated_at na teraz.
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000d7a11';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000d7a11", "role": "authenticated"}', true)
$$;

-- pierwszy zapis (serwer, bez bilansu)
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000d7a11', 7311, 12, pg_temp.castle('[500, 300, 300, 50]'));

-- ---- economy_too_fast: kamień o 45 ponad 15 s produkcji (0,25 sztuki), tolerancja 5 minut = 5 + 2 ----
select pg_temp.age_castle(interval '15 seconds');
select pg_temp.as_a();
set local role authenticated;
select throws_ok($$select pg_temp.push('[500, 345, 300, 50]')$$, 'PT422', 'economy_too_fast',
  'nadmiar kamienia dalej odrzucony tym samym kodem i komunikatem');
select matches(pg_temp.error_of($$select pg_temp.push('[500, 345, 300, 50]')$$),
  '^PT422 economy_too_fast \| res=1 slack=-44\.75 tol=7\.00 elapsed_ms=15000 prod_per_h=60 boost_ms=0 credit=0(\.00)? '
    || 'gained=45 spend=0 refund=0 shop_bonus_ms=0 op=update$',
  'DETAIL: surowiec, nadmiar, tolerancja, czas, produkcja, przyrost i brak premii ze sklepu');
reset role;

-- ---- premia ze sklepu w DETAIL bilansu surowców (zapis bez zmiany budynków też ją zużywa) ----
select private.add_build_bonus('00000000-0000-0000-0000-0000000d7a11', 600000);
select pg_temp.as_a();
set local role authenticated;
select matches(pg_temp.error_of($$select pg_temp.push('[500, 345, 300, 50]')$$),
  ' shop_bonus_ms=600000 op=update$', 'DETAIL bilansu pokazuje premię ze sklepu zużytą w tym zapisie');
reset role;
select is((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000d7a11'),
  600000::bigint, 'odrzucony zapis nie zużywa premii');

-- ---- build_too_fast: Dwór 2 bez czasu na budowę ----
delete from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000d7a11';
select private.add_build_bonus('00000000-0000-0000-0000-0000000d7a11', 60000);
select pg_temp.as_a();
set local role authenticated;
select throws_ok($$select pg_temp.push('[500, 300, 300, 50]', 2)$$, 'PT422', 'build_too_fast',
  'Dwór 2 bez czasu budowy dalej odrzucony tym samym kodem i komunikatem');
select matches(pg_temp.error_of($$select pg_temp.push('[500, 300, 300, 50]', 2)$$),
  '^PT422 build_too_fast \| need_ms=[0-9]+ avail_ms=75000 elapsed_ms=15000 credit_ms=0 shop_bonus_ms=60000 '
    || 'tolerance_ms=300000 op=update$',
  'DETAIL budowy: czas potrzebny i dostępny, czas od zapisu, kredyt i premia ze sklepu');
reset role;
select ok((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000d7a11') = 60000,
  'odrzucona budowa nie zużywa premii');

-- need_ms z DETAIL zgadza się z regułą (90% czasu budowy)
select pg_temp.as_a();
set local role authenticated;
insert into details select pg_temp.error_of($$select pg_temp.push('[500, 300, 300, 50]', 2)$$);
reset role;
select is((select substring(d from 'need_ms=([0-9]+)')::bigint from details),
  (select private.build_need_ms(pg_temp.castle('[500, 300, 300, 50]'), pg_temp.castle('[500, 300, 300, 50]', 2)) * 90 / 100),
  'need_ms to 90% czasu budowy z build_need_ms');

-- ---- uczciwy zapis przechodzi i zużywa premię; ustawienie nie zostaje z poprzedniego zapisu ----
select pg_temp.as_a();
set local role authenticated;
select lives_ok($$select pg_temp.push('[500, 300, 300, 50]')$$, 'uczciwy zapis przechodzi');
reset role;
select is((select count(*)::integer from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000d7a11'),
  0, 'uczciwy zapis zużywa premię');
select pg_temp.age_castle(interval '15 seconds');
select pg_temp.as_a();
set local role authenticated;
select matches(pg_temp.error_of($$select pg_temp.push('[500, 345, 300, 50]')$$),
  ' shop_bonus_ms=0 op=update$', 'następny zapis bez premii pokazuje shop_bonus_ms=0');
reset role;

select * from finish();
rollback;
