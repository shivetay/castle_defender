-- Wspólny bilans złota dla generałów (#925).
--
-- `private.checked_generals` przycinała generałów do złota ze startu, łupów i dodatku Kupieckiej, a od tamtej pory
-- `private.ruler_gold_left` (górna granica złota w zapisie) doliczyła sklep (oferta złota, pakiety, #577), pocztę
-- (#411), Poborcę (#372), Dar władcy (#49), a z wydatków wóz kupca (#268) i szybkie bitwy (#260). Gracz ze złotem
-- z tych źródeł werbował generała w Dworze, `checked_generals` po cichu go wycinała, a telefon odjął już 50 zł:
-- bilans widział spadek złota bez wydatku (`economy_hidden`, PT422) i zamek wracał z serwera.
--
-- `private.gold_budget(gracz, płatne zmiany perka)`: wpływy złota minus wydatki poza generałami, od początku liczenia
-- zamku. `ruler_gold_left` = gold_budget minus generałowie (skład, rezerwa, zwolnieni, przywróceni), bez zmiany
-- wyniku. `checked_generals` bierze z niej złoto ogółem; pule PvP (złoto i PD) i PD bez zmian.
-- Nowa funkcja ma te same uprawnienia co `ruler_gold_left` (tylko serwer). Bez nowych danych gracza.
-- pgTAP: `supabase/tests/database/generals_gold_budget_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Bilans złota
-- ---------------------------------------------------------------------------------------------

-- Złoto, które gracz mógł zdobyć według serwera, minus wydatki poza generałami (`p_paid`: płatne zmiany perka
-- władcy, wiersz zapisu). KONTRAKT: każde nowe źródło albo wydatek złota trafia tutaj, a nie do jednej z funkcji niżej.
create function private.gold_budget(p_player uuid, p_paid integer)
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
    -- Dar władcy (#49): złoto z odbiorów od początku liczenia zamku
    + coalesce((select sum(l.reward[4]) from public.login_reward_claims l
        where l.player_id = p_player and l.claimed_at >= private.castle_epoch(p_player)), 0)
    - 50 * coalesce(p_paid, 0)
    -- cena w złocie z odbioru oferty od początku liczenia: generał ze sklepu (#599) i oferta wozu kupca (#268)
    - coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.price_gold is not null
          and c.claimed_at >= private.castle_epoch(p_player)), 0)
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
comment on function private.gold_budget(uuid, integer) is
  'Złoto zdobyte według serwera minus wydatki poza generałami, od początku liczenia zamku (#925). Wspólne dla ruler_gold_left i checked_generals.';
revoke all on function private.gold_budget(uuid, integer) from public, anon, authenticated;
grant execute on function private.gold_budget(uuid, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Górna granica złota (wynik bez zmian, jak w `*_merchant_wagon.sql`)
-- ---------------------------------------------------------------------------------------------

create or replace function private.ruler_gold_left(p_player uuid, p_generals jsonb, p_paid integer)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select private.gold_budget(p_player, p_paid)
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
$$;
revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis zamku (jak w `*_unique_generals.sql`, złoto ogółem z `gold_budget`)
-- ---------------------------------------------------------------------------------------------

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
  select coalesce(sum(coalesce(a.loot[4], 0)) filter (where a.defender_id is not null), 0),
    count(*), count(*) filter (where a.defender_id is not null)
  into v_pvp_gold, v_battles, v_pvp_battles
  from public.attacks a
  where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player);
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
  'Generałowie z zapisu zamku (skład i rezerwa kupionych i unikalnych, #788, #826) przycięci do złota z gold_budget (#925) i PD, które gracz mógł zdobyć według serwera (#31), bez wydatków na zwolnionych, do katalogu, do epoki zamku p_age (#596) i do zdobytych unikalnych.';
revoke all on function private.checked_generals(uuid, jsonb, integer) from public, anon, authenticated;
