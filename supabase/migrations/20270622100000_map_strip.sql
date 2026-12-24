-- Mapa 72×72 z pasem bez zabudowy (#1364, ADR 0240).
--
-- Kratki planu ataku (`attacks.orders`) liczą się na całej mapie bitwy: od wersji symulacji 3100 (wydanie 0.31.0,
-- `BattleConfig.STRIP_SIM_VERSION`) to 0..71, a wcześniej 0..63. Zamek, układ obrony, zarys i raport zwiadu zostają
-- w kratkach terenu zamku 0..63: pas nie ma w nich numerów, więc budynku, stanowiska ani pułapki na pasie nie da się
-- zapisać, a zapisane zamki się nie zmieniają. Przesunięcie o 4 kratki robi gra (`TerrainMap.from_save`).
--
-- 1. `private.plan_cell` przyjmuje kratki do 71 (woła ją `private.check_plan`, która nie zna wersji symulacji).
-- 2. Wyzwalacz `attacks_check_plan_cells` odrzuca (`bad_plan`) kratkę ponad 63 w planie starszej albo nieznanej wersji.
-- 3. `public.defense_history` oddaje `old_map`: atak sprzed pasa, którego nowa gra nie odtworzy. Wynik, łup i `has_replay`
--    bez zmian, więc gra sprzed pasa ogląda takie powtórki dalej.
--
-- Bez nowych tabel, kolumn i danych gracza. pgTAP: `supabase/tests/database/map_strip_test.sql`.

create or replace function private.plan_cell(p jsonb, lo integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(jsonb_typeof(p) = 'array' and jsonb_array_length(p) = 2
    and private.json_int(p -> 0, lo, 71) is not null and private.json_int(p -> 1, lo, 71) is not null
    and ((p ->> 0)::numeric >= 0) = ((p ->> 1)::numeric >= 0), false)
$$;
comment on function private.plan_cell(jsonb, integer) is
  'Kratka planu ataku [x, y] od lo do 71 (CELL_MAX, mapa z pasem #1364); (-1, -1) to brak. Limit 63 starszych wersji symulacji pilnuje attacks_check_plan_cells.';
revoke all on function private.plan_cell(jsonb, integer) from public, anon, authenticated;
grant execute on function private.plan_cell(jsonb, integer) to service_role;

create function private.attacks_check_plan_cells()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(new.sim_version, 0) < 3100 and jsonb_path_exists(new.orders,
      '$[*] ? (@.target[*] > 63 || @.hold[*] > 63 || @.waypoints[*][*] > 63)') then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_check_plan_cells() is
  'Plan ataku (#1364): kratki 64..71 (pas dookoła zamku) tylko od wersji symulacji 3100, inaczej bad_plan.';
revoke all on function private.attacks_check_plan_cells() from public, anon, authenticated, service_role;

create trigger attacks_check_plan_cells
  before insert or update of orders, sim_version on public.attacks
  for each row execute function private.attacks_check_plan_cells();

-- Jak w `20261216100000_league_rewards.sql`, plus `old_map`.
drop function public.defense_history(uuid);

create function public.defense_history(p_player uuid)
returns table (
  id uuid,
  finished_at timestamptz,
  result jsonb,
  attacker_army jsonb,
  has_replay boolean,
  nickname text,
  defense integer,
  revenge_s integer,
  was_revenge boolean,
  showcase jsonb,
  old_map boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  -- HISTORY_LIMIT = 10
  select a.id, a.finished_at, a.result, a.attacker_army,
    a.orders <> '[]'::jsonb and a.castle_snapshot is not null and a.defense_snapshot is not null, p.nickname,
    -- aktualna siła obrony zamku napastnika, tylko jako dolna granica przedziału; bez zamku null
    case when c.player_id is not null then private.strength_range_low(private.defense_strength(c.data,
      (select d.data from public.defense_layouts d where d.player_id = c.player_id))) end,
    -- #41: za ile sekund można pomścić ten atak (limit raz na 24 h); null, gdy nie można albo okno minie wcześniej
    case when private.revenge_open(a, p_player)
        and not exists (select 1 from public.attacks r where r.revenge_of = a.id)
        and w.s < extract(epoch from a.finished_at + interval '24 hours' - now())
      then w.s end,
    a.revenge_of is not null,
    -- #641: nagrody za ligę napastnika; konto usunięte: null
    case when p.id is not null then private.player_showcase(p.id) end,
    -- #1364: bitwa na mapie bez pasa, której nowa gra już nie odtworzy
    coalesce(a.sim_version, 0) < 3100
  from public.attacks a
  cross join (select private.revenge_wait_s(p_player) as s) w
  left join public.players p on p.id = a.attacker_id
  left join public.castles c on c.player_id = a.attacker_id
  where p_player is not null
    and a.defender_id = p_player
    and a.status = 'finished'
    -- #431: atak w weryfikacji (enforce) albo z nieudaną weryfikacją nie ma skutków, więc go nie pokazujemy;
    -- atak bez weryfikacji (off, sprzed #284) skutki ma zawsze
    and (a.outcome_applied_at is not null or a.verification is null)
  order by a.finished_at desc, a.id
  limit 10
$$;

comment on function public.defense_history(uuid) is
  'Historia obron (#328): 10 ostatnich zakończonych ataków na p_player ze skutkami (outcome_applied_at, #431) z nickiem napastnika, jego armią i przedziałem siły obrony jego zamku (#293); has_replay tylko z planem i kopiami (#484); revenge_s: za ile sekund można pomścić atak (0 teraz, null wcale) i was_revenge: atak był Odwetem (#41); showcase: nagrody za ligę napastnika (#641); old_map: bitwa na mapie sprzed pasa (#1364). Tylko dla service_role (Edge Function defense_history).';
revoke all on function public.defense_history(uuid) from public, anon, authenticated;
grant execute on function public.defense_history(uuid) to service_role;
