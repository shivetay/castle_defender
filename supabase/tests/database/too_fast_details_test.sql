-- Testy szczegółów odrzuconych zapisów zamku (migracja `*_too_fast_details.sql`), pgTAP.
-- Kryteria: `economy_too_fast` i `build_too_fast` mają ten sam kod i komunikat co wcześniej i nie oddają
-- klientowi DETAIL: liczby z bilansu i premia ze sklepu idą tylko do logu serwera (`raise log`, poza zasięgiem
-- pgTAP). Odrzucony zapis dalej cofa skasowanie premii ze sklepu, a uczciwy zapis przechodzi i ją zużywa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(9);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000d7a11');

-- Zamek: Dwór epoki I (5, ADR 0123), donżon i Kamieniołom `p_quarry` (na poziomie 1 kamień 20 + 36 = 56 na godzinę,
-- ADR 0145), zapasy `p_amounts`.
create function pg_temp.castle(p_amounts jsonb, p_quarry integer default 1) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', jsonb_build_array(
      '[1, 5, 5, 30, 30, 4, 4]'::jsonb, '[2, 21, 1, 40, 40, 2, 2]'::jsonb, jsonb_build_array(3, 30, p_quarry, 10, 10, 3, 2))),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '["G1", "G4"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, integer) to authenticated;

create function pg_temp.push(p_amounts jsonb, p_quarry integer default 1) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_amounts, p_quarry) where player_id = '00000000-0000-0000-0000-0000000d7a11'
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

-- ---- economy_too_fast: kamień o 45 ponad 15 s produkcji (ok. 0,23 sztuki), tolerancja 5 minut = ok. 4,7 + 2 ----
select pg_temp.age_castle(interval '15 seconds');
select pg_temp.as_a();
set local role authenticated;
select throws_ok($$select pg_temp.push('[500, 345, 300, 50]')$$, 'PT422', 'economy_too_fast',
  'nadmiar kamienia dalej odrzucony tym samym kodem i komunikatem');
select is(pg_temp.error_of($$select pg_temp.push('[500, 345, 300, 50]')$$), 'PT422 economy_too_fast | ',
  'klient nie dostaje szczegółów bilansu (są tylko w logu serwera)');
reset role;

-- ---- premia ze sklepu przy odrzuconym bilansie surowców (zapis bez zmiany budynków też ją zużywa) ----
select private.add_build_bonus('00000000-0000-0000-0000-0000000d7a11', 600000);
select pg_temp.as_a();
set local role authenticated;
select is(pg_temp.error_of($$select pg_temp.push('[500, 345, 300, 50]')$$), 'PT422 economy_too_fast | ',
  'z premią ze sklepu ten sam błąd, bez szczegółów dla klienta');
reset role;
select is((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000d7a11'),
  600000::bigint, 'odrzucony zapis nie zużywa premii');

-- ---- build_too_fast: Kamieniołom 3 bez czasu na budowę (150 s + 500 s, więcej niż premia i tolerancja) ----
delete from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000d7a11';
select private.add_build_bonus('00000000-0000-0000-0000-0000000d7a11', 60000);
select pg_temp.as_a();
set local role authenticated;
select throws_ok($$select pg_temp.push('[500, 300, 300, 50]', 3)$$, 'PT422', 'build_too_fast',
  'Kamieniołom 3 bez czasu budowy dalej odrzucony tym samym kodem i komunikatem');
select is(pg_temp.error_of($$select pg_temp.push('[500, 300, 300, 50]', 3)$$), 'PT422 build_too_fast | ',
  'klient nie dostaje szczegółów czasu budowy (są tylko w logu serwera)');
reset role;
select ok((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000d7a11') = 60000,
  'odrzucona budowa nie zużywa premii');


-- ---- uczciwy zapis przechodzi i zużywa premię ----
select pg_temp.as_a();
set local role authenticated;
select lives_ok($$select pg_temp.push('[500, 300, 300, 50]')$$, 'uczciwy zapis przechodzi');
reset role;
select is((select count(*)::integer from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000d7a11'),
  0, 'uczciwy zapis zużywa premię');

select * from finish();
rollback;
