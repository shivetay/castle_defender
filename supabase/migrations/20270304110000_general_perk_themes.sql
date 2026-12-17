-- Perki dodatkowe generałów według tematu (#1184, ADR 0178): każdy rodzaj generała ma cztery perki, po jednym na epokę
-- zamku I–IV, zamiast wspólnej listy, a wybrany perk można zmienić za PERK_CHANGE_GOLD = 50 złota.
--
-- - `general_perks_catalog`: perki 4..14 i ich epoki; `general_kind_perks`: perki dozwolone dla rodzaju.
-- - `checked_generals` (zapis zamku) i `castle_general` (generał ataku) zdejmują perk spoza listy rodzaju.
-- - Gra 0.24.x ma jeszcze wspólną listę perków 0..3 i liczy z nią bitwę u siebie. Dopóki `client_versions.min_code` ją
--   wpuszcza, serwer te cztery przyjmuje u każdego generała (`general_perk_accepted`), bo inaczej worker policzyłby
--   jej atak bez perka i odrzucił uczciwy wynik. Nowa gra i jej pack weryfikacji zdejmują taki perk same
--   (`Generals.general_from`), więc zmodyfikowana nowa gra nic na tym nie zyska.
-- - `generals_change` dolicza płatne zmiany perka do `restored` (też 50 złota), więc znają je bez zmian `other_spend`,
--   `ruler_gold_left`, `checked_generals` i licznik `castles.generals_restored`. Licznik `perk_changes` w zapisie mówi,
--   ile zmian było między zapisami, gdy gracz zmienił perk kilka razy bez sieci (docs/LEKCJE.md, L5).
--
-- Nowe pole zapisu zamku: `generals.perk_changes` (liczba), kasowane razem z zamkiem. Bez nowych tabel i uprawnień graczy.
-- KONTRAKT: Generals.PERK_AGE, THEME_PERKS, KIND_THEME, PERK_CHANGE_GOLD (test_generals_catalog_matches_server).
-- pgTAP: `supabase/tests/database/general_perk_themes_test.sql`.

create or replace function private.general_perks_catalog()
returns table (perk integer, age integer)
language sql
immutable
set search_path = ''
as $$
  -- perk, epoka (0 = I); KONTRAKT: Generals.PERK_AGE
  values (0, 0), (1, 1), (2, 2), (3, 2), (4, 0), (5, 1), (6, 0), (7, 1), (8, 0), (9, 2), (10, 0), (11, 1), (12, 0), (13, 3), (14, 3)
$$;

create function private.general_kind_perks()
returns table (kind integer, perks integer[])
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, perki jego tematu; KONTRAKT: Generals.KIND_THEME i Generals.THEME_PERKS
  values (0, '{4, 1, 2, 13}'::integer[]), (1, '{0, 5, 2, 13}'::integer[]), (2, '{10, 11, 3, 14}'::integer[]), (3, '{12, 1, 2, 13}'::integer[]), (4, '{0, 5, 2, 13}'::integer[]), (5, '{6, 7, 2, 14}'::integer[]), (6, '{10, 11, 3, 14}'::integer[]), (7, '{4, 1, 2, 13}'::integer[]), (8, '{6, 7, 2, 14}'::integer[]), (9, '{10, 11, 3, 14}'::integer[]), (10, '{8, 1, 9, 13}'::integer[]), (11, '{4, 1, 2, 13}'::integer[]), (12, '{8, 1, 9, 13}'::integer[]), (13, '{6, 7, 2, 14}'::integer[]), (14, '{10, 11, 3, 14}'::integer[]), (15, '{4, 1, 2, 13}'::integer[])
$$;

-- Czy perk jest na liście rodzaju (bez względu na epokę); -1 i null: nie.
create function private.general_perk_fits(p_kind integer, p_perk integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce((select p_perk = any (k.perks) from private.general_kind_perks() k where k.kind = p_kind), false)
$$;

-- Perk z listy rodzaju albo, dopóki gra wpuszcza wersje sprzed #1184 (min_code < 2500), jeden z dawnych wspólnych 0..3.
create function private.general_perk_accepted(p_kind integer, p_perk integer)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.general_perk_fits(p_kind, p_perk) or (p_perk between 0 and 3 and private.client_min_code() < 2500)
$$;

-- Licznik płatnych zmian perka z `generals` zapisu; brak albo zły wpis to 0.
create function private.perk_changes(p_generals jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(private.json_int(p_generals -> 'perk_changes', 0, 1000000), 0)
$$;

comment on function private.general_kind_perks() is
  'Perki dodatkowe dozwolone dla rodzaju generała (#1184). Kontrakt z Generals.KIND_THEME i Generals.THEME_PERKS.';
comment on function private.general_perk_accepted(integer, integer) is
  'Czy serwer przyjmuje perk u rodzaju (#1184): z jego listy, a przy min_code < 2500 także dawny wspólny 0..3.';

revoke all on function private.general_kind_perks() from public, anon, authenticated;
revoke all on function private.general_perk_fits(integer, integer) from public, anon, authenticated;
revoke all on function private.general_perk_accepted(integer, integer) from public, anon, authenticated;
revoke all on function private.perk_changes(jsonb) from public, anon, authenticated;
grant execute on function private.general_kind_perks() to service_role;
grant execute on function private.general_perk_fits(integer, integer) to service_role;
grant execute on function private.general_perk_accepted(integer, integer) to service_role;

-- Generał ataku z zamku: jak w `*_generals_catalog.sql`, z perkiem tylko przyjmowanym u tego rodzaju.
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
    select g.v, coalesce(private.json_int(g.v -> 'level', 1, 3), 1)::integer as level,
      coalesce(private.json_int(g.v -> 'perk', 0, private.general_perk_max()), -1)::integer as perk from g
  )
  select jsonb_build_object('kind', p_kind, 'level', l.level,
    'perk', case when l.level >= 3 and l.perk >= 0 and private.general_perk_age(l.perk) <= private.castle_age(p_data)
        and private.general_perk_accepted(p_kind, l.perk)
      then l.perk else -1 end)
  from l
$$;

-- Różnica generałów między zapisami: jak w `*_generals_reserve.sql`, a `restored` to przywrócenia z rezerwy i płatne
-- zmiany perka razem, bo obie kosztują 50 złota (RESTORE_GOLD, PERK_CHANGE_GOLD).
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
        and n.perk <> o.perk, false) as swapped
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
    (count(*) filter (where r.back) + greatest(count(*) filter (where r.swapped and not r.gone),
      private.perk_changes(p_new) - private.perk_changes(p_old)))::integer
  from r
$$;

comment on column public.castles.generals_restored is
  'Liczba przywróceń generała z rezerwy (#788) i płatnych zmian perka (#1184), po 50 złota, do budżetu złota. Zmienia tylko wyzwalacz.';

-- Generałowie z zapisu zamku: jak w `*_defense_xp.sql`, zmiana tylko w perku i liczniku zmian.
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
  v_xp bigint;
  v_perk integer;
  v_attack integer;
  v_cost bigint;
  v_old jsonb;
  v_old_perk integer;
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
  -- #1184: licznik płatnych zmian perka tylko rośnie, więc starszy zapis nie pozwala policzyć ich drugi raz
  v_changes := greatest(private.perk_changes(v_old), private.perk_changes(p_generals));
  -- pusta rezerwa bez klucza: zapis bez kupionych w rezerwie jak przed #788
  return jsonb_build_object('roster', v_out, 'attack', v_attack, 'pvp_gold',
    least(coalesce(private.json_int(p_generals -> 'pvp_gold', 0, 10000000), 0), greatest(0, v_pvp_gold - v_pvp_spent)))
    || case when jsonb_array_length(v_reserve) > 0 then jsonb_build_object('reserve', v_reserve) else '{}'::jsonb end
    || case when v_changes > 0 then jsonb_build_object('perk_changes', v_changes) else '{}'::jsonb end;
end;
$$;
