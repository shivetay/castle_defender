-- Testy skali armii (#862, ADR 0121, migracja `*_army_scale.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer liczy nowe koszty strzelców (×1,5) i lekkiej piechoty (×1,25): żywność, towary i utrzymanie, a reszta
-- jednostek zostaje bez zmian. Gracz (anon, authenticated) nie woła funkcji tabel jednostek.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

-- ---- żywność za rekrutację ----
select is(private.unit_res_cost(0), '{0, 0, 13, 0}'::bigint[], 'Topornik 13 żywności (lekka ×1,25)');
select is(private.unit_res_cost(13), '{0, 0, 6, 0}'::bigint[], 'Kmieć 6 żywności');
select is(private.unit_res_cost(2), '{0, 0, 15, 0}'::bigint[], 'Łucznik 15 żywności (strzelecka ×1,5)');
select is(private.unit_res_cost(18), '{0, 0, 23, 0}'::bigint[], 'Kusznik 23 żywności');
select is(private.unit_res_cost(19), '{0, 0, 19, 0}'::bigint[], 'Puklerznik 19 żywności');
select is(private.unit_res_cost(3), '{0, 0, 10, 0}'::bigint[], 'Tarczownik bez zmian (ciężka ×1)');
select is(private.unit_res_cost(6), '{0, 0, 15, 0}'::bigint[], 'Jeździec bez zmian (konnica nie tanieje)');
select is(private.unit_res_cost(11), '{60, 0, 0, 0}'::bigint[], 'Taran bez zmian (machina)');

-- ---- towary ----
select is(private.unit_goods_cost(2), '{"15": 1, "17": 30}'::jsonb, 'Łucznik: łuk i 30 strzał');
select is(private.unit_goods_cost(18), '{"28": 1, "29": 15}'::jsonb, 'Kusznik: kusza i 15 bełtów');
select is(private.unit_goods_cost(30), '{"30": 1, "34": 15, "35": 3}'::jsonb, 'Hakownik: hakownica, 15 kul, 3 prochu');
select is(private.unit_goods_cost(1), '{"11": 2}'::jsonb, 'Oszczepnik: 2 oszczepy (2,5 w połowie w dół)');

-- ---- utrzymanie ----
select is(array[private.unit_upkeep(18), private.unit_upkeep(30)], array[6, 6], 'Kusznik i Hakownik 6 Ży/h (3, od ADR 0145 ×2)');
select is(array[private.unit_upkeep(0), private.unit_upkeep(2), private.unit_upkeep(6)], array[2, 2, 4],
  'Topornik, Łucznik i Jeździec bez zmian skali armii (×2 z ADR 0145)');

-- ---- uprawnienia ----
select ok(not has_function_privilege('authenticated', 'private.unit_res_cost(integer)', 'execute')
  and not has_function_privilege('anon', 'private.unit_goods_cost(integer)', 'execute'),
  'gracz nie woła funkcji kosztów jednostek');
select ok(not has_function_privilege('authenticated', 'private.unit_upkeep(integer)', 'execute')
  and has_function_privilege('service_role', 'private.unit_upkeep(integer)', 'execute'),
  'utrzymanie tylko dla serwera');

select * from finish();
rollback;
