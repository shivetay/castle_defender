-- Testy pierwszego zapisu zamku z nadmiarem surowców (#1336, ADR 0228), pgTAP.
-- Kryteria: przy założeniu zamku nadmiar znika do limitu (zapas startowy i 6 godzin produkcji) i wraca w `loot_applied`
-- jako strata, następny zapis od obciętych zapasów przechodzi, a przyrost ponad produkcję dalej jest odrzucany. Zamek
-- droższy, niż gracz mógł zapłacić, jest odrzucany. Zapis w limicie zostaje bez zmian. Czekająca nagroda dochodzi
-- do obciętych zapasów. Gracz nie ustawi `loot_applied` ani cudzego zamku.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(18);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000001336a1'), ('00000000-0000-0000-0000-0000001336a2'),
  ('00000000-0000-0000-0000-0000001336a3'), ('00000000-0000-0000-0000-0000001336a4');

-- Dwór i donżon (produkcja 20 drewna, 20 kamienia, 20 żywności na godzinę), budynki `p_more`, zapasy `p_amounts`.
create function pg_temp.castle(p_amounts jsonb, p_more jsonb default '[]', p_keep integer default 1) returns jsonb
language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_keep, 30, 30, 4, 4), '[2, 21, 1, 40, 40, 2, 2]'::jsonb) || p_more),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, integer) to authenticated;

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;

create function pg_temp.amounts(p_id uuid) returns jsonb language sql as $$
  select data -> 'economy' -> 'amounts' from public.castles where player_id = p_id
$$;
grant execute on function pg_temp.amounts(uuid) to authenticated;

-- ---- pełny magazyn drewna jak w logach produkcji: 500 + 6 h × 20 = 620 ----
select pg_temp.as_player('00000000-0000-0000-0000-0000001336a1');
set local role authenticated;
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000001336a1', 13361, 12, pg_temp.castle('[1000, 300, 1000, 60]'))$$,
  'zamek z nadmiarem zakłada się zamiast odmowy');
select is(pg_temp.amounts('00000000-0000-0000-0000-0000001336a1'), '[620, 300, 420, 50]'::jsonb,
  'nadmiar obcięty do zapasu startowego i 6 godzin produkcji, kamień bez zmian, złoto bez produkcji');
select is((select loot_applied from public.castles where player_id = '00000000-0000-0000-0000-0000001336a1'),
  '{-380, 0, -580, -10}'::integer[], 'gra dostaje różnicę jako stratę');
select is((select jsonb_array_length(data -> 'grid' -> 'buildings') from public.castles
    where player_id = '00000000-0000-0000-0000-0000001336a1'), 2, 'budynki zostają');

-- ciąg zapisów od obciętych zapasów (LEKCJE, L1)
select throws_ok($$update public.castles set data = pg_temp.castle('[1000, 300, 1000, 60]')
    where player_id = '00000000-0000-0000-0000-0000001336a1'$$, 'PT422', 'economy_too_fast',
  'kolejny zapis z nadmiarem dalej odrzucony, bez obcinania');
select lives_ok($$update public.castles set data = pg_temp.castle('[620, 300, 420, 50]')
    where player_id = '00000000-0000-0000-0000-0000001336a1'$$, 'zapis obciętych zapasów przechodzi');
select is((select loot_applied from public.castles where player_id = '00000000-0000-0000-0000-0000001336a1'),
  '{0, 0, 0, 0}'::integer[], 'następny zapis nic już nie odejmuje');
select lives_ok($$update public.castles set data = pg_temp.castle('[621, 301, 421, 50]')
    where player_id = '00000000-0000-0000-0000-0000001336a1'$$, 'ułamek produkcji mieści się w tolerancji');

-- ---- uprawnienia: `loot_applied` ustawia tylko serwer, a cudzego zamku nie da się założyć ----
select throws_ok($$update public.castles set loot_applied = '{500, 0, 0, 0}'
    where player_id = '00000000-0000-0000-0000-0000001336a1'$$, '42501', null, 'gracz nie ustawi loot_applied');
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000001336a2', 13362, 12, pg_temp.castle('[1000, 300, 300, 50]'))$$,
  '42501', null, 'gracz nie założy zamku innemu kontu');

-- ---- wydatki liczą się do limitu: Kamieniołom 1 (120 drewna) zostawia 500 drewna, a poziom 4 (1080) to odmowa ----
select pg_temp.as_player('00000000-0000-0000-0000-0000001336a2');
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000001336a2', 13362, 12,
      pg_temp.castle('[0, 0, 0, 50]', '[[3, 3, 4, 10, 10, 3, 2]]', 4))$$,
  'PT422', 'economy_too_fast', 'zamek droższy niż wszystkie możliwe surowce dalej odrzucony');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000001336a2', 13362, 12,
      pg_temp.castle('[1000, 260, 260, 50]', '[[3, 3, 1, 10, 10, 3, 2]]'))$$, 'nadmiar z Kamieniołomem się obcina');
select is(pg_temp.amounts('00000000-0000-0000-0000-0000001336a2'), '[500, 260, 260, 50]'::jsonb,
  'koszt budynku zmniejsza limit');

-- ---- uczciwy zamek w limicie bez zmian ----
select pg_temp.as_player('00000000-0000-0000-0000-0000001336a3');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000001336a3', 13363, 12, pg_temp.castle('[620, 420, 420, 50]'))$$,
  'zamek równo w limicie');
select is((select array[(data -> 'economy' -> 'amounts')::text, loot_applied::text] from public.castles
    where player_id = '00000000-0000-0000-0000-0000001336a3'), array['[620, 420, 420, 50]', '{0,0,0,0}'],
  'nic nie znika');
reset role;

-- ---- czekająca nagroda (poczta, sklep) dochodzi do obciętych zapasów, a gra dostaje łączną zmianę ----
select private.add_loot_pending('00000000-0000-0000-0000-0000001336a4', '{100, 0, 0, 0}');
select pg_temp.as_player('00000000-0000-0000-0000-0000001336a4');
set local role authenticated;
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000001336a4', 13364, 12, pg_temp.castle('[1000, 300, 300, 50]'))$$,
  'nadmiar i czekająca nagroda w jednym zapisie');
select is(pg_temp.amounts('00000000-0000-0000-0000-0000001336a4'), '[720, 300, 300, 50]'::jsonb,
  'nagroda dochodzi po obcięciu');
select is((select loot_applied from public.castles where player_id = '00000000-0000-0000-0000-0000001336a4'),
  '{-280, 0, 0, 0}'::integer[], 'gra dostaje łączną zmianę');
reset role;

select * from finish();
rollback;
