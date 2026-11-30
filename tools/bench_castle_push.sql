-- Benchmark zapisu zamku (#483): duży zamek epoki I (~4 KB `data`, ~100 budynków) i zapisy jak z telefonu.
-- Uruchamia `tools/bench_castle_push.sh` na świeżym klastrze z migracjami; nie na projekcie w chmurze.
-- Scenariusze (każdy :n zapisów, każdy od zamku sprzed godziny):
--   periodic  zwykły zapis co PUSH_INTERVAL_S: zmieniają się tylko zapasy i towary,
--   build     zapis z nowym odcinkiem palisady (zmienia się `grid`),
--   army      zapis z jednym toporem mniej w oddziale 2 (zmienia się `recruitment`).
-- Wynik: średni czas UPDATE (pg_stat_statements) i kredyty po ostatnim zapisie (do porównania wersji).

\set ON_ERROR_STOP 1
set client_min_messages = warning;

insert into auth.users (id) values ('00000000-0000-0000-0000-00000000b483');
update public.players set rating = 0, age = 0 where id = '00000000-0000-0000-0000-00000000b483';

-- `p_wood`: zapas drewna, `p_extra`: dodatkowe odcinki palisady, `p_axe`: toporników w oddziale 2 (start 8),
-- `p_goods`: towar 0 (zmienia się w każdym zapisie, jak postęp wytwórców w grze).
create function public.bench_castle(p_wood int, p_extra int, p_axe int, p_goods int) returns jsonb
language sql immutable as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('next_id', 400, 'buildings',
      '[[1,5,5,32,32,2,2],[2,21,1,34,31,2,2],[3,23,1,35,34,2,2],[4,33,1,28,35,4,4],
        [5,4,3,10,10,2,2],[6,4,3,13,10,2,2],[7,4,2,16,10,2,2],[8,6,2,10,14,2,2],[9,28,2,14,14,3,3],
        [10,18,2,40,40,2,2],[11,25,1,44,40,2,2],[12,29,1,46,44,1,1]]'::jsonb
      || (select jsonb_agg(jsonb_build_array(100 + i, 1, 1, 20 + i, 20, 1, 1)) from generate_series(0, 29) i)
      || (select jsonb_agg(jsonb_build_array(150 + i, 1, 1, 20, 21 + i, 1, 1)) from generate_series(0, 19) i)
      || (select jsonb_agg(jsonb_build_array(200 + i, 1, 1, 50, 21 + i, 1, 1)) from generate_series(0, 39) i)
      || coalesce((select jsonb_agg(jsonb_build_array(300 + i, 1, 1, 21 + i, 49, 1, 1))
        from generate_series(0, p_extra - 1) i), '[]'::jsonb)
      || '[[180,3,2,20,45,2,2],[181,3,2,50,20,2,2],[182,2,1,35,20,2,1]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(p_wood, 300, 300, 50), 'last_update_ms', 1796069676574,
      'remainder', '[0, 0, 0, 0]'::jsonb, 'starved_ms', 0),
    'queue', '{"orders": []}'::jsonb,
    'research', '{"done": ["A1"]}'::jsonb,
    'goods', jsonb_build_object('amounts', jsonb_build_array(p_goods) || (select jsonb_agg(0) from generate_series(1, 29)),
      'last_update_ms', 1796069676574, 'progress', (select jsonb_agg(0) from generate_series(1, 29))),
    'recruitment', jsonb_build_object('held', '[]'::jsonb, 'next_squad', 3, 'orders', '[]'::jsonb,
      'squads', jsonb_build_array('[1, 0, 10]'::jsonb, jsonb_build_array(2, 0, p_axe))),
    'pve', '{"cleared": 0}'::jsonb,
    'attack', '{"beaten": 0, "plan": {"orders": []}, "target": 0}'::jsonb,
    'defense', '{"commander": -1, "orders": [[1, 0, 31, 33, []], [2, 0, 28, 28, [[34, 34], [28, 34]]]], "tower_priority": 0, "traps": []}'::jsonb,
    'scout', '{"reports": [], "sent": 0}'::jsonb,
    'generals', '{"attack": -1, "pvp_gold": 0, "roster": []}'::jsonb,
    'refresh', '{"count": 0, "day": -1}'::jsonb)
$$;
grant execute on function public.bench_castle(int, int, int, int) to authenticated;

-- Zamek startowy bez wyzwalaczy (jak przywrócony z serwera), zapisany godzinę temu.
create function public.bench_reset() returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  delete from public.castles where player_id = '00000000-0000-0000-0000-00000000b483';
  insert into public.castles (player_id, map_seed, save_version, data, updated_at)
    values ('00000000-0000-0000-0000-00000000b483', 4831, 12, public.bench_castle(300, 0, 8, 0), now() - interval '1 hour');
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

-- Poprzedni zapis sprzed godziny i bez okna rate limitu, bez wyzwalaczy (żeby nie mierzyć tego kroku).
create function public.bench_age() returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set updated_at = now() - interval '1 hour', push_window_at = null
  where player_id = '00000000-0000-0000-0000-00000000b483';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

-- Jeden zapis z telefonu (PATCH przez PostgREST: rola authenticated i claims w transakcji).
create function public.bench_push(p_data jsonb) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000b483", "role": "authenticated"}', true);
  perform set_config('role', 'authenticated', true);
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-00000000b483';
  perform set_config('role', 'postgres', true);
end;
$$;

create temp table bench_result (scenario text, pushes int, mean_ms numeric, castle_bytes int,
  economy_credit numeric[], build_credit_ms bigint, research_credit_ms bigint, train_credit_ms jsonb, goods_credit jsonb);

-- Scenariusz: :n zapisów; `p_kind` wybiera, co zmienia się w kolejnym zapisie.
create function pg_temp.run(p_kind text, p_n int) returns void language plpgsql as $$
declare
  t0 timestamptz;
  v_total numeric := 0;
  v_data jsonb;
begin
  perform public.bench_reset();
  for i in 1 .. p_n loop
    perform public.bench_age();
    v_data := public.bench_castle(300 + i, case when p_kind = 'build' then i else 0 end,
      case when p_kind = 'army' then 8 - i else 8 end, 0);
    t0 := clock_timestamp();
    perform public.bench_push(v_data);
    v_total := v_total + extract(epoch from clock_timestamp() - t0) * 1000;
  end loop;
  insert into bench_result
  select p_kind, p_n, round(v_total / p_n, 2), length(c.data::text), c.economy_credit, c.build_credit_ms,
    c.research_credit_ms, c.train_credit_ms, c.goods_credit
  from public.castles c where c.player_id = '00000000-0000-0000-0000-00000000b483';
end;
$$;

\o /dev/null
-- rozgrzewka (plany w cache sesji, jak w długo żyjącym połączeniu PostgREST)
select pg_temp.run('periodic', 5);
truncate bench_result;
select pg_stat_reset();
select pg_temp.run('periodic', :n);
select pg_temp.run('build', least(:n, 8));
select pg_temp.run('army', least(:n, 8));
\o

\pset footer off
\echo
\echo 'Średni czas zapisu zamku (ms) i kredyty po ostatnim zapisie:'
select scenario, pushes, mean_ms, castle_bytes, economy_credit, build_credit_ms, research_credit_ms,
  train_credit_ms, goods_credit from bench_result order by scenario;
\echo 'Najdroższe funkcje (łącznie dla wszystkich scenariuszy, ms własne):'
select funcname, calls, round(self_time::numeric, 1) as self_ms, round(total_time::numeric, 1) as total_ms
from pg_stat_user_functions order by self_time desc limit 12;
