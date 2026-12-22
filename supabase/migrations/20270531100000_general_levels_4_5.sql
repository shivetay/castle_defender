-- Poziomy generała 4 i 5 oraz drugi perk dodatkowy (#1264, ADR 0222).
--
-- - `general_levels`: koszt w złocie i PD oraz epoka zamku każdego poziomu. Poziom 4 od epoki IV, poziom 5 od epoki V.
--   Złoto i PD na poziomy od 3 w górę tylko z PvP, jak dotąd na poziom 3.
-- - `checked_generals` liczy poziomy pętlą po tej tabeli zamiast warunkiem na każdy poziom, a PD niewydane do 800.
-- - Drugi perk (`perk2` we wpisie generała) działa od poziomu 5: z tematu rodzaju, z epoki zamku, inny niż pierwszy.
--   Pierwszy wybór jest darmowy, zmiana kosztuje 50 złota i liczy się tym samym licznikiem `generals_restored`
--   (docs/LEKCJE.md, L5). Wpis bez drugiego perka nie ma klucza `perk2`, więc wygląda jak przed zmianą.
-- - `castle_general` oddaje oba perki generała ataku, więc worker liczy bitwę z tym samym generałem co gra.
--
-- Nowe pole zapisu zamku: `generals.roster[].perk2` (i w rezerwie), kasowane razem z zamkiem. Bez nowych tabel i
-- uprawnień graczy.
-- KONTRAKT: Generals.LEVEL_XP, LEVEL_GOLD, LEVEL_AGE, PERK2_LEVEL, XP_MAX (test `test_generals_levels`).
-- pgTAP: `supabase/tests/database/general_levels_test.sql`.

create function private.general_levels()
returns table (level integer, xp bigint, gold bigint, age integer)
language sql
immutable
set search_path = ''
as $$
  -- poziom, PD, złoto, epoka zamku (0 = I); KONTRAKT: Generals.LEVEL_XP, LEVEL_GOLD, LEVEL_AGE
  values (2, 100::bigint, 80::bigint, 0), (3, 300, 150, 0), (4, 500, 250, 3), (5, 800, 400, 4)
$$;

comment on function private.general_levels() is
  'Koszt i epoka zamku każdego poziomu generała (#1264). Kontrakt z Generals.LEVEL_XP, LEVEL_GOLD i LEVEL_AGE.';

revoke all on function private.general_levels() from public, anon, authenticated;

-- Generałowie z `generals` zapisu: jak w `*_generals_reserve.sql`, poziom do 5, PD do 800 i drugi perk. Nowa kolumna
-- wyniku wymaga usunięcia starej funkcji. Wołające ją funkcje biorą kolumny po nazwie, więc nowa im nie przeszkadza.
drop function private.general_entries(jsonb);

create function private.general_entries(p_generals jsonb)
returns table (kind integer, level integer, xp bigint, perk integer, reserve boolean, perk2 integer)
language sql
immutable
set search_path = ''
as $$
  select distinct on (k.kind) k.kind, k.level, k.xp, k.perk, k.reserve, k.perk2
  from (
    select private.json_int(e.v -> 'kind', 0, private.general_max())::integer as kind,
      coalesce(private.json_int(e.v -> 'level', 1, 5), 1)::integer as level,
      coalesce(private.json_int(e.v -> 'xp', 0, 800), 0) as xp,
      coalesce(private.json_int(e.v -> 'perk', 0, private.general_perk_max()), -1)::integer as perk,
      coalesce(private.json_int(e.v -> 'perk2', 0, private.general_perk_max()), -1)::integer as perk2,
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

-- Kupieni, których brak w zapisie, wracają do rezerwy: jak w `*_generals_reserve.sql`, z drugim perkiem.
create or replace function private.generals_kept(p_old jsonb, p_new jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when jsonb_typeof(p_new) = 'object' then p_new else '{}'::jsonb end
    || jsonb_build_object('reserve', case when jsonb_typeof(p_new -> 'reserve') = 'array' then p_new -> 'reserve'
        else '[]'::jsonb end
      || coalesce((select jsonb_agg(jsonb_build_object('kind', o.kind, 'level', o.level, 'xp', o.xp, 'perk', o.perk)
            || case when o.perk2 >= 0 then jsonb_build_object('perk2', o.perk2) else '{}'::jsonb end
          order by o.kind)
        from private.general_entries(p_old) o
        where private.general_is_shop(o.kind)
          and not exists (select 1 from private.general_entries(p_new) n where n.kind = o.kind)), '[]'::jsonb))
$$;

-- Wydatek na generała: {złoto, złoto z PvP, PD, PD z PvP}, jak w `*_generals_reserve.sql`, z tabeli poziomów.
create or replace function private.general_spend(p_kind integer, p_level integer, p_xp bigint)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array[
    case when private.general_is_shop(p_kind) then 0 else 50 end + coalesce(sum(l.gold), 0),
    coalesce(sum(l.gold) filter (where l.level >= 3), 0),
    coalesce(sum(l.xp), 0) + p_xp,
    coalesce(sum(l.xp) filter (where l.level >= 3), 0) + case when p_level >= 2 then p_xp else 0 end]::bigint[]
  from private.general_levels() l
  where l.level <= p_level
$$;

-- Różnica generałów między zapisami: jak w `*_general_perk_themes.sql`, płatna zmiana liczy się na każdym miejscu perka.
create or replace function private.generals_change(p_old jsonb, p_new jsonb)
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
      o.level as ol, n.level as nl,
      -- #1184: inny perk zamiast już wybranego; perk spoza tematu (sprzed #1184) wymienia się za darmo
      coalesce(o.level >= 3 and n.level >= 3 and private.general_perk_fits(o.kind, o.perk) and n.perk >= 0
        and n.perk <> o.perk, false)::integer
      -- #1264: to samo na miejscu drugiego perka
      + coalesce(o.level >= 5 and n.level >= 5 and private.general_perk_fits(o.kind, o.perk2) and n.perk2 >= 0
        and n.perk2 <> o.perk2, false)::integer as swapped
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
    -- kilka zmian perka między zapisami widać tylko w liczniku z gry; pominięty licznik nic nie daje, bo widoczna
    -- zmiana i tak się liczy, a zawyżony kosztuje gracza złoto
    (count(*) filter (where r.back) + greatest(coalesce(sum(r.swapped) filter (where not r.gone), 0),
      private.perk_changes(p_new) - private.perk_changes(p_old)))::integer
  from r
$$;

-- Generał ataku z zamku: jak w `*_general_perk_themes.sql`, poziom do 5 i drugi perk.
create or replace function private.castle_general(p_data jsonb, p_kind integer)
returns jsonb
language sql
stable
set search_path = ''
as $$
  with g as (
    select e.v
    from jsonb_array_elements(case when jsonb_typeof(p_data -> 'generals' -> 'roster') = 'array'
        then p_data -> 'generals' -> 'roster' else '[]'::jsonb end) with ordinality as e(v, ord)
    where jsonb_typeof(e.v) = 'object' and private.json_int(e.v -> 'kind', 0, private.general_max()) = p_kind
      and private.general_age(p_kind) <= private.castle_age(p_data)
    order by e.ord
    limit 1
  ), l as (
    select g.v, coalesce(private.json_int(g.v -> 'level', 1, 5), 1)::integer as level,
      coalesce(private.json_int(g.v -> 'perk', 0, private.general_perk_max()), -1)::integer as perk,
      coalesce(private.json_int(g.v -> 'perk2', 0, private.general_perk_max()), -1)::integer as perk2 from g
  ), p as (
    select l.level, l.perk2, case when l.level >= 3 and l.perk >= 0 and private.general_perk_age(l.perk) <= private.castle_age(p_data)
        and private.general_perk_accepted(p_kind, l.perk)
      then l.perk else -1 end as perk
    from l
  )
  select jsonb_build_object('kind', p_kind, 'level', p.level, 'perk', p.perk)
    || case when p.level >= 5 and p.perk2 >= 0 and p.perk2 <> p.perk and private.general_perk_fits(p_kind, p.perk2)
        and private.general_perk_age(p.perk2) <= private.castle_age(p_data)
      then jsonb_build_object('perk2', p.perk2) else '{}'::jsonb end
  from p
$$;

-- Generałowie z zapisu zamku: jak w `*_general_perk_themes.sql`, zmiana w poziomach, granicy PD i drugim perku.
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
  v_defense_xp bigint;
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
  v_want integer;
  v_step record;
  v_xp bigint;
  v_perk integer;
  v_perk2 integer;
  v_entry jsonb;
  v_attack integer;
  v_cost bigint;
  v_old jsonb;
  v_old_perk integer;
  v_old_perk2 integer;
  v_changes bigint;
begin
  -- kupieni z zamku na serwerze, których brak w zapisie, wracają do rezerwy (#788)
  select c.data -> 'generals' into v_old from public.castles c where c.player_id = p_player;
  p_generals := private.generals_kept(v_old, p_generals);
  select coalesce(sum(coalesce(a.loot[4], 0)) filter (where a.defender_id is not null), 0),
    count(*), count(*) filter (where a.defender_id is not null)
  into v_pvp_gold, v_battles, v_pvp_battles
  from public.attacks a
  where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player);
  -- PD komendanta z obron przed graczami: dokładnie tyle, ile serwer przyznał temu zamkowi (ADR 0163)
  select coalesce(sum(d.xp), 0) into v_defense_xp
  from public.defense_xp d
  where d.player_id = p_player;
  -- #925: złoto ogółem z tego samego bilansu co `ruler_gold_left` (wpływy minus wydatki poza generałami)
  v_gold := private.gold_budget(p_player,
    coalesce((select c.ruler_perk_paid from public.castles c where c.player_id = p_player), 0));
  -- zwolnieni i przywróceni (#788): zapisani przez wyzwalacz i zmiana względem zamku na serwerze w tym zapisie
  select array[c.generals_dropped[1] + ch.dropped[1], c.generals_dropped[2] + ch.dropped[2],
      c.generals_dropped[3] + ch.dropped[3], c.generals_dropped[4] + ch.dropped[4]],
    c.generals_restored + ch.restored
  into v_dropped, v_restored
  from public.castles c cross join private.generals_change(c.data -> 'generals', p_generals) ch
  where c.player_id = p_player;
  v_dropped := coalesce(v_dropped, '{0, 0, 0, 0}');
  -- zwolnieni (#788) i RESTORE_GOLD = 50 za przywrócenie z rezerwy; reszta wydatków jest już w v_gold
  v_spent := v_dropped[1] + 50 * coalesce(v_restored, 0);
  v_pvp_spent := v_dropped[2];
  v_xp_cap := (v_battles + 5) * 40 + v_defense_xp - v_dropped[3];
  v_pvp_xp_cap := v_pvp_battles * 40 + v_defense_xp - v_dropped[4];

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
    -- #788: w rezerwie tylko generał ze sklepu (#826: albo unikalny, `general_is_shop` obejmuje oba)
    if v_in_reserve and not private.general_is_shop(v_kind) then
      continue;
    end if;
    -- #599: generał ze sklepu tylko z odbiorem oferty od początku liczenia; jego rekrutacja to cena z odbioru
    -- (już w v_gold), więc nie płaci 50
    if private.general_is_shop(v_kind) and not private.general_is_unique(v_kind) and not exists (
        select 1 from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.general = v_kind
          and c.claimed_at >= private.castle_epoch(p_player)) then
      continue;
    end if;
    -- #826: unikalny generał tylko zdobyty w drafcie top 4 (na stałe, bez względu na sezon), bez opłaty
    if private.general_is_unique(v_kind) and not exists (select 1 from public.player_generals g
        where g.player_id = p_player and g.kind = v_kind) then
      continue;
    end if;
    v_cost := case when private.general_is_shop(v_kind) then 0 else 50 end;
    -- rekrutacja: bez złota na nią ten i kolejni generałowie odpadają
    exit when v_spent + v_cost > v_gold;
    v_want := coalesce(private.json_int(e -> 'level', 1, 5), 1)::integer;
    v_level := 1;
    -- v_xp_cap i v_pvp_xp_cap to PD jeszcze nieprzydzielone: każdy przyjęty generał je zmniejsza (review #273),
    -- bo PD z jednej bitwy dostaje jeden generał. PD z PvP liczą się w obu pulach.
    -- Poziom 2: złoto i PD z dowolnych bitew. Od poziomu 3 złoto i PD z PvP (też w puli ogółem), a poziomy 4 i 5 od
    -- epoki zamku (#1264). Generał zostaje na ostatnim poziomie, który ma pokrycie.
    for v_step in select l.* from private.general_levels() l where l.level between 2 and v_want order by l.level loop
      exit when v_step.age > p_age or v_spent + v_cost + v_step.gold > v_gold or v_xp_cap < v_step.xp
        or (v_step.level >= 3 and (v_pvp_spent + v_step.gold > v_pvp_gold or v_pvp_xp_cap < v_step.xp));
      v_level := v_step.level;
      v_cost := v_cost + v_step.gold;
      v_xp_cap := v_xp_cap - v_step.xp;
      if v_step.level >= 3 then
        v_pvp_spent := v_pvp_spent + v_step.gold;
        v_pvp_xp_cap := v_pvp_xp_cap - v_step.xp;
      end if;
    end loop;
    -- niewydane PD: na poziomie 1 z dowolnych bitew, wyżej boty już ich nie dają (tylko PvP); PD zwolnionych
    -- (#788) mogą zejść pule poniżej zera, więc PD nie mniej niż 0
    v_xp := coalesce(private.json_int(e -> 'xp', 0, 800), 0);
    if v_level = 1 then
      v_xp := greatest(least(v_xp, v_xp_cap), 0);
    else
      v_xp := greatest(least(v_xp, v_pvp_xp_cap, v_xp_cap), 0);
      v_pvp_xp_cap := v_pvp_xp_cap - v_xp;
    end if;
    v_xp_cap := v_xp_cap - v_xp;
    -- #596, #1184: perk z katalogu, z tematu rodzaju i z epoki nie wyższej niż epoka zamku, inaczej generał zostaje
    -- bez perka. Wybranego perka nie da się zdjąć bez opłaty: zapis bez perka albo ze złym
    -- zostawia ten z zamku na serwerze.
    v_perk := case when v_level >= 3 then coalesce(private.json_int(e -> 'perk', 0, private.general_perk_max()), -1)::integer
      else -1 end;
    if v_perk >= 0 and (private.general_perk_age(v_perk) > p_age or not private.general_perk_accepted(v_kind, v_perk)) then
      v_perk := -1;
    end if;
    if v_perk < 0 and v_level >= 3 then
      select o.perk into v_old_perk from private.general_entries(v_old) o
      where o.kind = v_kind and o.level >= 3 and private.general_perk_fits(v_kind, o.perk);
      v_perk := coalesce(v_old_perk, -1);
    end if;
    -- #1264: drugi perk od poziomu 5, z tego samego tematu i inny niż pierwszy; tak samo nie da się go zdjąć za darmo
    v_perk2 := -1;
    if v_level >= 5 then
      v_perk2 := coalesce(private.json_int(e -> 'perk2', 0, private.general_perk_max()), -1)::integer;
      if v_perk2 >= 0 and (v_perk2 = v_perk or private.general_perk_age(v_perk2) > p_age
          or not private.general_perk_fits(v_kind, v_perk2)) then
        v_perk2 := -1;
      end if;
      if v_perk2 < 0 then
        select o.perk2 into v_old_perk2 from private.general_entries(v_old) o
        where o.kind = v_kind and o.level >= 5 and o.perk2 <> v_perk and private.general_perk_fits(v_kind, o.perk2);
        v_perk2 := coalesce(v_old_perk2, -1);
      end if;
    end if;
    v_entry := jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp, 'perk', v_perk)
      || case when v_perk2 >= 0 then jsonb_build_object('perk2', v_perk2) else '{}'::jsonb end;
    v_spent := v_spent + v_cost;
    v_seen := v_seen || v_kind;
    if v_in_reserve then
      v_reserve := v_reserve || jsonb_build_array(v_entry);
    else
      v_roster := v_roster || v_kind;
      v_out := v_out || jsonb_build_array(v_entry);
    end if;
  end loop;

  -- generał ataku tylko ze składu: rezerwa nie dowodzi (#788)
  v_attack := private.json_int(p_generals -> 'attack', 0, private.general_max())::integer;
  if v_attack is null or not (v_attack = any (v_roster)) then
    v_attack := -1;
  end if;
  -- #1184: licznik płatnych zmian perka tylko rośnie, więc starszy zapis nie pozwala policzyć ich drugi raz
  v_changes := greatest(private.perk_changes(v_old), private.perk_changes(p_generals));
  -- pusta rezerwa bez klucza: zapis bez kupionych w rezerwie jak przed #788
  return jsonb_build_object('roster', v_out, 'attack', v_attack, 'pvp_gold',
    least(coalesce(private.json_int(p_generals -> 'pvp_gold', 0, 10000000), 0), greatest(0, v_pvp_gold - v_pvp_spent)))
    || case when jsonb_array_length(v_reserve) > 0 then jsonb_build_object('reserve', v_reserve) else '{}'::jsonb end
    || case when v_changes > 0 then jsonb_build_object('perk_changes', v_changes) else '{}'::jsonb end;
end;
$$;
