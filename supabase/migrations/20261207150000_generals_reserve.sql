-- Zwolnienie generała i rezerwa kupionych (#788, ADR 0093, ustalenia z #40, runda 2).
--
-- Gra pozwala zwolnić generała z jednego z 3 miejsc:
-- - zwykły generał znika na dobre: złoto i PD nie wracają, ponowna rekrutacja kosztuje 50 zł od poziomu 1;
-- - generał kupiony w sklepie trafia do rezerwy (`generals.reserve` w zapisie zamku) z poziomem, PD i perkiem.
--   Zdjęcie jest darmowe, przywrócenie z rezerwy na wolne miejsce kosztuje RESTORE_GOLD = 50 (TYMCZASOWE).
--   Rezerwa nie dowodzi atakiem ani obroną (`private.castle_general` czyta tylko skład).
--
-- Serwer liczy to z różnicy generałów między poprzednim a nowym zapisem zamku, nie z pola od klienta:
-- - `castles.generals_dropped` = {złoto, złoto z PvP, PD, PD z PvP} wydane na generałów, którzy zniknęli
--   z zapisu albo zostali zwerbowani od nowa (niższy poziom albo mniej PD łącznie). Bez tego zwolnienie
--   oddawałoby wydatek do górnej granicy złota i PD (`private.ruler_gold_left`, `private.checked_generals`);
-- - `castles.generals_restored` = liczba przywróceń z rezerwy, po 50 zł w tej samej granicy (jak płatna zmiana
--   doktryny, `doctrine_paid`);
-- - bilans zapisu (`private.other_spend`) liczy złoto na generałów osobno dla każdego rodzaju (rekrutacja od nowa
--   po zwolnieniu płaci znowu 50, zwolnienie niczego nie oddaje) i opłatę za przywrócenie.
-- Obie kolumny ustawia tylko wyzwalacz `castles_check_generals`; gracz nie ma do nich uprawnień.
-- Zastępuje `private.generals_gold` (z `*_shop_general_gold.sql`), którą zwalnianie zrobiło nieprzydatną.
-- pgTAP: `supabase/tests/database/generals_reserve_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Kolumny
-- ---------------------------------------------------------------------------------------------

alter table public.castles
  add column generals_dropped bigint[] not null default '{0, 0, 0, 0}'
    check (cardinality(generals_dropped) = 4 and 0 <= all (generals_dropped)),
  add column generals_restored integer not null default 0 check (generals_restored >= 0);

comment on column public.castles.generals_dropped is
  'Wydatki na generałów zwolnionych albo zwerbowanych od nowa (#788): {złoto, złoto z PvP, PD, PD z PvP}, do górnej granicy złota i PD. Zmienia tylko wyzwalacz.';
comment on column public.castles.generals_restored is
  'Liczba przywróceń generała ze sklepu z rezerwy (#788, po 50 złota) do budżetu złota. Zmienia tylko wyzwalacz.';

-- ---------------------------------------------------------------------------------------------
-- Różnica generałów między zapisami
-- ---------------------------------------------------------------------------------------------

-- Generałowie z `generals` zapisu: najpierw skład, potem rezerwa, pierwszy wpis każdego rodzaju z katalogu.
create function private.general_entries(p_generals jsonb)
returns table (kind integer, level integer, xp bigint, perk integer, reserve boolean)
language sql
immutable
set search_path = ''
as $$
  select distinct on (k.kind) k.kind, k.level, k.xp, k.perk, k.reserve
  from (
    select private.json_int(e.v -> 'kind', 0, private.general_max())::integer as kind,
      coalesce(private.json_int(e.v -> 'level', 1, 3), 1)::integer as level,
      coalesce(private.json_int(e.v -> 'xp', 0, 300), 0) as xp,
      coalesce(private.json_int(e.v -> 'perk', 0, private.general_perk_max()), -1)::integer as perk,
      s.reserve, s.part, e.ord
    from (values (false, 'roster', 0), (true, 'reserve', 1)) as s(reserve, key, part)
    cross join lateral jsonb_array_elements(case when jsonb_typeof(p_generals -> s.key) = 'array'
      then p_generals -> s.key else '[]'::jsonb end) with ordinality as e(v, ord)
    where jsonb_typeof(e.v) = 'object'
  ) k
  where k.kind is not null
  order by k.kind, k.part, k.ord
$$;

revoke all on function private.general_entries(jsonb) from public, anon, authenticated;

-- `generals` nowego zapisu `p_new` z kupionymi generałami z `p_old`, których w nim brak, dopisanymi do rezerwy:
-- kupiony zostaje przy zamku na stałe (#788). Bez tego zmodyfikowany klient wyrzuciłby go z zapisu i dopisał
-- znowu na miejsce bez opłaty za przywrócenie. Zawsze zwraca obiekt.
create function private.generals_kept(p_old jsonb, p_new jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when jsonb_typeof(p_new) = 'object' then p_new else '{}'::jsonb end
    || jsonb_build_object('reserve', case when jsonb_typeof(p_new -> 'reserve') = 'array' then p_new -> 'reserve'
        else '[]'::jsonb end
      || coalesce((select jsonb_agg(jsonb_build_object('kind', o.kind, 'level', o.level, 'xp', o.xp, 'perk', o.perk)
          order by o.kind)
        from private.general_entries(p_old) o
        where private.general_is_shop(o.kind)
          and not exists (select 1 from private.general_entries(p_new) n where n.kind = o.kind)), '[]'::jsonb))
$$;

revoke all on function private.generals_kept(jsonb, jsonb) from public, anon, authenticated;

-- Wydatek na generała jak w `private.checked_generals`: {złoto, złoto z PvP, PD, PD z PvP}. Rekrutacja 50 zł
-- tylko zwykłego (sklepowy płaci ceną z odbioru), awans na 2 za 80 zł i 100 PD, na 3 za 150 zł z PvP i 300 PD
-- z PvP; niewydane PD od poziomu 2 są z PvP.
create function private.general_spend(p_kind integer, p_level integer, p_xp bigint)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array[
    case when private.general_is_shop(p_kind) then 0 else 50 end
      + case when p_level >= 2 then 80 else 0 end + case when p_level >= 3 then 150 else 0 end,
    case when p_level >= 3 then 150 else 0 end,
    case when p_level >= 2 then 100 else 0 end + case when p_level >= 3 then 300 else 0 end + p_xp,
    case when p_level >= 3 then 300 else 0 end + case when p_level >= 2 then p_xp else 0 end]::bigint[]
$$;

revoke all on function private.general_spend(integer, integer, bigint) from public, anon, authenticated;

-- Zmiana generałów z `p_old` na `p_new` (oba to `generals` zapisu):
-- - dropped: wydatki generałów, którzy zniknęli albo wrócili od nowa (niższy poziom albo mniej PD łącznie, czyli
--   zwolniony i zwerbowany ponownie); przesunięcie do rezerwy i z powrotem niczego nie zwalnia;
-- - gold: złoto wydane w tej zmianie na rekrutację i awanse, osobno dla każdego rodzaju;
-- - restored: generałowie z rezerwy `p_old` w składzie `p_new` (przywrócenia, po 50 zł).
create function private.generals_change(p_old jsonb, p_new jsonb)
returns table (dropped bigint[], gold bigint, restored integer)
language sql
immutable
set search_path = ''
as $$
  with j as (
    select o.kind is not null as had, n.kind is not null as has,
      coalesce(o.reserve, false) and not coalesce(n.reserve, true) as back,
      case when o.kind is not null then private.general_spend(o.kind, o.level, o.xp) else '{0, 0, 0, 0}' end as os,
      case when n.kind is not null then private.general_spend(n.kind, n.level, n.xp) else '{0, 0, 0, 0}' end as ns,
      o.level as ol, n.level as nl
    from private.general_entries(p_old) o
    full join private.general_entries(p_new) n on n.kind = o.kind
  ), r as (
    select j.*, j.had and (not j.has or j.nl < j.ol or j.ns[3] < j.os[3]) as gone from j
  )
  select array[
      coalesce(sum(case when r.gone then r.os[1] else 0 end), 0),
      coalesce(sum(case when r.gone then r.os[2] else 0 end), 0),
      coalesce(sum(case when r.gone then r.os[3] else 0 end), 0),
      coalesce(sum(case when r.gone then r.os[4] else 0 end), 0)]::bigint[],
    coalesce(sum(case when not r.has then 0 when r.gone or not r.had then r.ns[1]
      else greatest(r.ns[1] - r.os[1], 0) end), 0)::bigint,
    count(*) filter (where r.back)::integer
  from r
$$;

revoke all on function private.generals_change(jsonb, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Bilans zapisu
-- ---------------------------------------------------------------------------------------------

-- Wydatki widoczne w `p_new` względem `p_old` (jak w `*_economy_growth.sql`); złoto na generałów z
-- `private.generals_change`: rekrutacja i awanse każdego rodzaju plus RESTORE_GOLD = 50 za przywrócenie z rezerwy.
create or replace function private.other_spend(p_old jsonb, p_new jsonb)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_out bigint[] := private.research_spend(p_old, p_new);
  v_old bigint[] := private.army_paid(p_old);
  v_new bigint[] := private.army_paid(p_new);
  v_ot bigint[] := private.trap_counts(p_old);
  v_nt bigint[] := private.trap_counts(p_new);
  v_cost bigint[];
  v_scouts bigint;
begin
  for u in 0 .. private.unit_count() - 1 loop
    if v_new[u + 1] > v_old[u + 1] then
      v_cost := private.unit_res_cost(u);
      for i in 1 .. 4 loop
        v_out[i] := v_out[i] + (v_new[u + 1] - v_old[u + 1]) * v_cost[i];
      end loop;
    end if;
  end loop;
  for k in 0 .. 4 loop
    if v_nt[k + 1] > v_ot[k + 1] then
      v_cost := array(select (e #>> '{}')::bigint from jsonb_array_elements(
        '[[30, 0, 10, 0], [20, 20, 0, 0], [50, 0, 0, 0], [20, 0, 0, 0], [40, 0, 0, 0]]'::jsonb -> k) e);
      for i in 1 .. 4 loop
        v_out[i] := v_out[i] + (v_nt[k + 1] - v_ot[k + 1]) * v_cost[i];
      end loop;
    end if;
  end loop;
  -- nowa misja zwiadu: tylko gdy poprzedni zapis był bez misji (inna misja w miejscu starej to niepewny wydatek)
  if private.scouts_out(p_old) = 0 then
    v_scouts := private.scouts_out(p_new);
    v_out[3] := v_out[3] + 10 * v_scouts;
    v_out[4] := v_out[4] + 10 * v_scouts;
  end if;
  v_out[4] := v_out[4] + (select c.gold + 50 * c.restored
    from private.generals_change(p_old -> 'generals', p_new -> 'generals') c);
  return v_out;
end;
$$;

revoke all on function private.other_spend(jsonb, jsonb) from public, anon, authenticated;

drop function private.generals_gold(jsonb);

-- ---------------------------------------------------------------------------------------------
-- Górna granica złota
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_shop_general.sql`; wydatek na generałów liczy też rezerwę, zwolnionych (`generals_dropped` i zmiana
-- względem zamku na serwerze w tym zapisie) i przywrócenia z rezerwy. Woła ją wyzwalacz zapisu zamku przed
-- zapisem, więc wiersz `castles` to jeszcze poprzedni zapis.
create or replace function private.ruler_gold_left(p_player uuid, p_generals jsonb, p_paid integer)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select 50 + 125
    -- Kupiecka (#107): dodatek do złota z fal PvE ponad PveWaves.REWARDS, tyle, ile naprawdę dał end_wave
    + coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(coalesce(a.loot[4], 0)) from public.attacks a
        where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player)), 0)
    -- sklep: oferta złota (kind 0, resource 3) i złoto z pakietu (kind 1, bundle[4]), #577
    + coalesce((select sum(case when c.kind = 1 then coalesce(c.bundle[4], 0)
          when c.resource = 3 then c.amount else 0 end) from public.shop_claims c
        where c.player_id = p_player and c.claimed_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(m.reward[4]) from public.mail_messages m
        where m.recipient_id = p_player and m.claimed_at >= private.castle_epoch(p_player)), 0)
    -- Poborca podatkowy (#372): złoto wypłacone ze skrzyni przez claim_tax; reset zamku kasuje wiersz
    -- zamku razem z sumą, więc liczy się od nowa
    + coalesce((select t.paid from public.castle_tax t where t.player_id = p_player), 0)
    -- generałowie w składzie i w rezerwie (#788, kupieni z zamku na serwerze zostają): rekrutacja 50 tylko
    -- zwykłego, sklepowy jest opłacony ceną z odbioru
    - coalesce((select sum((private.general_spend(e.kind, e.level, e.xp))[1])
        from private.general_entries(private.generals_kept(
          (select c.data -> 'generals' from public.castles c where c.player_id = p_player), p_generals)) e), 0)
    -- zwolnieni i przywróceni z rezerwy (#788): zapisani przez wyzwalacz i zmiana w tym zapisie, RESTORE_GOLD = 50
    - coalesce((select c.generals_dropped[1] + 50 * c.generals_restored + ch.dropped[1] + 50 * ch.restored
        from public.castles c cross join private.generals_change(c.data -> 'generals',
          private.generals_kept(c.data -> 'generals', p_generals)) ch
        where c.player_id = p_player), 0)
    - 50 * coalesce(p_paid, 0)
    -- generał ze sklepu (#599): cena w złocie z odbioru oferty (kind 5) od początku liczenia
    - coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.claimed_at >= private.castle_epoch(p_player)), 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500 raz, stan zapisany przez wyzwalacz
    - 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    -- szybka bitwa (#260): QUICK_BATTLE_GOLD = 5 za każdy szybki atak (PvP i zamek-bot) i każdą szybką falę PvE
    -- od początku liczenia; po resecie zamku liczy się od nowa
    - 5 * (select count(*) from public.attacks a
        where a.attacker_id = p_player and a.quick and a.started_at >= private.castle_epoch(p_player))
    - 5 * (select count(*) from public.pve_wave_runs r
        where r.player_id = p_player and r.quick and r.started_at >= private.castle_epoch(p_player))
$$;

revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Generałowie przy zapisie zamku
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_shop_general.sql`, z rezerwą i zwolnionymi (#788). Najpierw skład (do 3), potem rezerwa: tylko
-- generałowie ze sklepu z odbiorem oferty, bez limitu miejsc, z poziomem, PD i perkiem przyciętymi tak jak
-- w składzie; kupiony z zamku na serwerze, którego brak w zapisie, wraca do rezerwy (`private.generals_kept`).
-- Wydatki zwolnionych i przywrócenia zmniejszają złoto i PD do podziału. Generał ataku tylko ze składu.
-- Woła ją wyzwalacz zapisu zamku przed zapisem, więc wiersz `castles` to jeszcze poprzedni zapis.
create or replace function private.checked_generals(p_player uuid, p_generals jsonb, p_age integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_gold bigint;
  v_pvp_gold bigint;
  v_battles bigint;
  v_pvp_battles bigint;
  v_xp_cap bigint;
  v_pvp_xp_cap bigint;
  v_spent bigint := 0;
  v_pvp_spent bigint := 0;
  v_out jsonb := '[]'::jsonb;
  v_reserve jsonb := '[]'::jsonb;
  v_seen integer[] := '{}';
  v_roster integer[] := '{}';
  v_dropped bigint[] := '{0, 0, 0, 0}';
  v_restored integer := 0;
  e jsonb;
  v_in_reserve boolean;
  v_kind integer;
  v_level integer;
  v_xp bigint;
  v_perk integer;
  v_attack integer;
  v_cost bigint;
  v_old jsonb;
begin
  -- kupieni z zamku na serwerze, których brak w zapisie, wracają do rezerwy (#788)
  select c.data -> 'generals' into v_old from public.castles c where c.player_id = p_player;
  p_generals := private.generals_kept(v_old, p_generals);
  select coalesce(sum(coalesce(a.loot[4], 0)), 0),
    coalesce(sum(coalesce(a.loot[4], 0)) filter (where a.defender_id is not null), 0),
    count(*), count(*) filter (where a.defender_id is not null)
  into v_gold, v_pvp_gold, v_battles, v_pvp_battles
  from public.attacks a
  where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player);
  v_gold := v_gold + 50 + 125;
  -- zwolnieni i przywróceni (#788): zapisani przez wyzwalacz i zmiana względem zamku na serwerze w tym zapisie
  select array[c.generals_dropped[1] + ch.dropped[1], c.generals_dropped[2] + ch.dropped[2],
      c.generals_dropped[3] + ch.dropped[3], c.generals_dropped[4] + ch.dropped[4]],
    c.generals_restored + ch.restored
  into v_dropped, v_restored
  from public.castles c cross join private.generals_change(c.data -> 'generals', p_generals) ch
  where c.player_id = p_player;
  v_dropped := coalesce(v_dropped, '{0, 0, 0, 0}');
  -- płatne zmiany perka władcy (#32) zużyły już złoto z tej samej górnej granicy
  v_spent := 50 * coalesce((select c.ruler_perk_paid from public.castles c where c.player_id = p_player), 0)
    -- płatne zmiany doktryny (#107) i dodatek Kupieckiej z fal PvE: ta sama górna granica co ruler_gold_left
    + 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500, ta sama górna granica co ruler_gold_left
    + 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    - coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0)
    -- generał ze sklepu (#599): cena w złocie z odbioru, ta sama górna granica co ruler_gold_left
    + coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.claimed_at >= private.castle_epoch(p_player)), 0)
    -- zwolnieni (#788) i RESTORE_GOLD = 50 za przywrócenie z rezerwy
    + v_dropped[1] + 50 * coalesce(v_restored, 0);
  v_pvp_spent := v_dropped[2];
  v_xp_cap := (v_battles + 5) * 40 - v_dropped[3];
  v_pvp_xp_cap := v_pvp_battles * 40 - v_dropped[4];

  for e, v_in_reserve in
    select x.v, s.reserve
    from (values (false, 'roster', 0), (true, 'reserve', 1)) as s(reserve, key, part)
    cross join lateral jsonb_array_elements(case when jsonb_typeof(p_generals -> s.key) = 'array'
        then p_generals -> s.key else '[]'::jsonb end) with ordinality as x(v, ord)
    order by s.part, x.ord
  loop
    if jsonb_typeof(e) <> 'object' or (not v_in_reserve and jsonb_array_length(v_out) >= 3) then
      continue;
    end if;
    -- #596: rodzaj z katalogu i z epoki nie wyższej niż epoka zamku, inaczej wpis odpada jak zły wpis
    v_kind := private.json_int(e -> 'kind', 0, private.general_max())::integer;
    if v_kind is null or v_kind = any (v_seen) or private.general_age(v_kind) > p_age then
      continue;
    end if;
    -- #788: w rezerwie tylko generał ze sklepu
    if v_in_reserve and not private.general_is_shop(v_kind) then
      continue;
    end if;
    -- #599: generał ze sklepu tylko z odbiorem oferty od początku liczenia; jego rekrutacja to cena z odbioru
    -- (już w v_spent), więc nie płaci 50
    if private.general_is_shop(v_kind) and not exists (select 1 from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.general = v_kind
          and c.claimed_at >= private.castle_epoch(p_player)) then
      continue;
    end if;
    v_cost := case when private.general_is_shop(v_kind) then 0 else 50 end;
    -- rekrutacja: bez złota na nią ten i kolejni generałowie odpadają
    exit when v_spent + v_cost > v_gold;
    v_level := coalesce(private.json_int(e -> 'level', 1, 3), 1)::integer;
    -- v_xp_cap i v_pvp_xp_cap to PD jeszcze nieprzydzielone: każdy przyjęty generał je zmniejsza (review #273),
    -- bo PD z jednej bitwy dostaje jeden generał. PD z PvP liczą się w obu pulach.
    -- poziom 2: złoto ogółem i 100 PD z dowolnych bitew
    if v_level >= 2 and (v_spent + v_cost + 80 > v_gold or v_xp_cap < 100) then
      v_level := 1;
    elsif v_level >= 2 then
      v_cost := v_cost + 80;
    end if;
    -- poziom 3: 150 złota z PvP (też w złocie ogółem) i 300 PD z PvP (też w PD ogółem, po poziomie 2)
    if v_level >= 3 and (v_spent + v_cost + 150 > v_gold or v_pvp_spent + 150 > v_pvp_gold
        or v_pvp_xp_cap < 300 or v_xp_cap - 100 < 300) then
      v_level := 2;
    elsif v_level >= 3 then
      v_cost := v_cost + 150;
      v_pvp_spent := v_pvp_spent + 150;
    end if;
    v_xp_cap := v_xp_cap - case when v_level >= 2 then 100 else 0 end - case when v_level >= 3 then 300 else 0 end;
    v_pvp_xp_cap := v_pvp_xp_cap - case when v_level >= 3 then 300 else 0 end;
    -- niewydane PD: na poziomie 1 z dowolnych bitew, wyżej boty już ich nie dają (tylko PvP); PD zwolnionych
    -- (#788) mogą zejść pule poniżej zera, więc PD nie mniej niż 0
    v_xp := coalesce(private.json_int(e -> 'xp', 0, 300), 0);
    if v_level = 1 then
      v_xp := greatest(least(v_xp, v_xp_cap), 0);
    else
      v_xp := greatest(least(v_xp, v_pvp_xp_cap, v_xp_cap), 0);
      v_pvp_xp_cap := v_pvp_xp_cap - v_xp;
    end if;
    v_xp_cap := v_xp_cap - v_xp;
    -- #596: perk z katalogu i z epoki nie wyższej niż epoka zamku, inaczej generał zostaje bez perka
    v_perk := case when v_level >= 3 then coalesce(private.json_int(e -> 'perk', 0, private.general_perk_max()), -1)::integer
      else -1 end;
    if v_perk >= 0 and private.general_perk_age(v_perk) > p_age then
      v_perk := -1;
    end if;
    v_spent := v_spent + v_cost;
    v_seen := v_seen || v_kind;
    if v_in_reserve then
      v_reserve := v_reserve || jsonb_build_array(jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp,
        'perk', v_perk));
    else
      v_roster := v_roster || v_kind;
      v_out := v_out || jsonb_build_array(jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp,
        'perk', v_perk));
    end if;
  end loop;

  -- generał ataku tylko ze składu: rezerwa nie dowodzi (#788)
  v_attack := private.json_int(p_generals -> 'attack', 0, private.general_max())::integer;
  if v_attack is null or not (v_attack = any (v_roster)) then
    v_attack := -1;
  end if;
  -- pusta rezerwa bez klucza: zapis bez kupionych w rezerwie jak przed #788
  return jsonb_build_object('roster', v_out, 'attack', v_attack, 'pvp_gold',
    least(coalesce(private.json_int(p_generals -> 'pvp_gold', 0, 10000000), 0), greatest(0, v_pvp_gold - v_pvp_spent)))
    || case when jsonb_array_length(v_reserve) > 0 then jsonb_build_object('reserve', v_reserve) else '{}'::jsonb end;
end;
$$;

comment on function private.checked_generals(uuid, jsonb, integer) is
  'Generałowie z zapisu zamku (skład i rezerwa kupionych, #788) przycięci do złota i PD, które gracz mógł zdobyć według serwera (#31), bez wydatków na zwolnionych, do katalogu i do epoki zamku p_age (#596).';
revoke all on function private.checked_generals(uuid, jsonb, integer) from public, anon, authenticated;

-- Przed zapisem zamku (jak w `*_generals_catalog.sql`): generałowie z pokryciem, a przy zmianie zamku zwolnieni
-- i przywróceni z rezerwy do liczników (#788), z różnicy przyjętych generałów względem poprzedniego zapisu.
-- Zapis bez `generals` zwalnia zwykłych (gra zawsze je zapisuje); kupieni zostają w rezerwie.
create or replace function private.check_castle_generals()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_change record;
begin
  if new.data ? 'generals' or (tg_op = 'UPDATE' and old.data ? 'generals') then
    new.data := jsonb_set(new.data, '{generals}',
      private.checked_generals(new.player_id, new.data -> 'generals', private.castle_age(new.data)::integer));
  end if;
  if tg_op = 'UPDATE' then
    select * into v_change from private.generals_change(old.data -> 'generals', new.data -> 'generals');
    new.generals_dropped := array[old.generals_dropped[1] + v_change.dropped[1],
      old.generals_dropped[2] + v_change.dropped[2], old.generals_dropped[3] + v_change.dropped[3],
      old.generals_dropped[4] + v_change.dropped[4]];
    new.generals_restored := old.generals_restored + v_change.restored;
  end if;
  return new;
end;
$$;

revoke all on function private.check_castle_generals() from public, anon, authenticated;
