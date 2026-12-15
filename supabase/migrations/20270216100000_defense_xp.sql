-- PD komendanta za obronę przed atakiem gracza (ADR 0163).
--
-- Dotąd PD generała dawały tylko bitwy liczone na telefonie gracza (fale PvE, ataki). Obrona przed graczem toczy się
-- u napastnika, więc obrońca nie dostawał nic, a `private.checked_generals` liczyła PD tylko z jego własnych ataków.
--
-- - `public.defense_xp`: jeden wiersz na obronę, za którą komendant dostał PD. Zapisuje go wyzwalacz w chwili wejścia
--   skutków ataku (`outcome_applied_at`, w trybie enforce po wyniku workera): XP_BATTLE = 20 i XP_WIN = 20 za odpartą.
--   Komendant z kopii obrony z chwili startu ataku, tylko gdy był w składzie w kopii zamku (wtedy walczył).
-- - DEFENSE_XP_DAILY = 20 obron na dobę (24 h wstecz), żeby dwa konta nie nabijały sobie PD (TYMCZASOWE).
-- - Gracz czyta tylko swoje wiersze i niczego nie zapisuje. Telefon dopisuje PD komendantowi raz, po numerze wiersza
--   (`defense_xp` w zapisie zamku). Cofnięcie numeru nic nie daje: `checked_generals` tnie PD do sumy z tej tabeli.
-- - Porzucony atak i wynik, którego worker nie policzył, nie dają PD. Wiersz znika z kontem
--   gracza i przy resecie zamku. Zostaje, gdy znika atak (retencja, usunięte konto napastnika), bo generał już z niego awansował.
-- `checked_generals`: ciało z `20261231100000_generals_gold_budget.sql`, zmiana tylko w granicach PD.
-- Nowe dane gracza: rodzaj generała, PD i chwila przyznania. pgTAP: `supabase/tests/database/defense_xp_test.sql`.

create table public.defense_xp (
  id bigint generated always as identity primary key,
  -- null po usunięciu ataku; unikalny, więc atak daje PD raz
  attack_id uuid unique references public.attacks (id) on delete set null,
  player_id uuid not null references public.players (id) on delete cascade,
  general smallint not null check (general >= 0),
  xp smallint not null check (xp between 1 and 40),
  granted_at timestamptz not null default now()
);
comment on table public.defense_xp is
  'PD komendanta za obrony przed graczami (ADR 0163). Zapisuje tylko wyzwalacz attacks_defense_xp, właściciel czyta.';
create index defense_xp_player_idx on public.defense_xp (player_id, id);

alter table public.defense_xp enable row level security;
revoke all on public.defense_xp from public, anon, authenticated, service_role;
grant select (id, player_id, general, xp) on public.defense_xp to authenticated;
grant select on public.defense_xp to service_role;
create policy "defense_xp: odczyt własnych" on public.defense_xp
  for select to authenticated
  using ((select auth.uid()) = player_id);

-- SECURITY DEFINER, bo nikt poza właścicielem tabeli nie zapisuje `defense_xp`. Dane tylko z wiersza ataku.
create function private.attacks_defense_xp()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_general integer := private.json_int(new.defense_snapshot -> 'commander', 0, private.general_max())::integer;
begin
  if v_general is null or private.castle_general(new.castle_snapshot, v_general) is null then
    return null;
  end if;
  -- limit doby i rosnące numery: obrony jednego gracza rozliczają się po kolei. Blokada obu graczy w tej samej
  -- kolejności co w `apply_pvp_rating` (biegnie po tym wyzwalaczu), żeby wzajemne ataki się nie zakleszczyły.
  perform 1 from public.players p
  where p.id = new.attacker_id or p.id = new.defender_id
  order by p.id
  for update;
  -- DEFENSE_XP_DAILY = 20
  if (select count(*) from public.defense_xp d
      where d.player_id = new.defender_id and d.granted_at > now() - interval '24 hours') >= 20 then
    return null;
  end if;
  -- XP_BATTLE = 20, XP_WIN = 20; `won` to wygrana atakującego
  insert into public.defense_xp (attack_id, player_id, general, xp)
  values (new.id, new.defender_id, v_general,
    case when coalesce((new.result ->> 'won')::boolean, true) then 20 else 20 + 20 end)
  on conflict (attack_id) do nothing;
  return null;
end;
$$;
comment on function private.attacks_defense_xp() is
  'Po wejściu skutków ataku na gracza przyznaje PD komendantowi obrony (ADR 0163), najwyżej 20 obron na dobę.';
revoke all on function private.attacks_defense_xp() from public, anon, authenticated, service_role;

create trigger attacks_defense_xp
  after update of outcome_applied_at on public.attacks
  for each row
  when (new.defender_id is not null and new.status = 'finished'
    and old.outcome_applied_at is null and new.outcome_applied_at is not null)
  execute function private.attacks_defense_xp();

-- Reset zamku (gracza albo przez sezon): PD starego zamku znikają, żeby nowy zamek ich nie pobrał.
create function private.players_clear_defense_xp()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.defense_xp d where d.player_id = new.id and d.granted_at < new.castle_reset_at;
  return null;
end;
$$;
comment on function private.players_clear_defense_xp() is
  'Przy resecie zamku kasuje PD komendanta przyznane staremu zamkowi (ADR 0163).';
revoke all on function private.players_clear_defense_xp() from public, anon, authenticated, service_role;

create trigger players_clear_defense_xp
  after update of castle_reset_at on public.players
  for each row
  when (new.castle_reset_at is distinct from old.castle_reset_at)
  execute function private.players_clear_defense_xp();

-- ---------------------------------------------------------------------------------------------
-- Zapis zamku: PD z obron w granicach PD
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
  'Generałowie z zapisu zamku (skład i rezerwa kupionych i unikalnych, #788, #826) przycięci do złota z gold_budget (#925) i PD, które gracz mógł zdobyć według serwera (#31, z obron: defense_xp, ADR 0163), bez wydatków na zwolnionych, do katalogu, do epoki zamku p_age (#596) i do zdobytych unikalnych.';
revoke all on function private.checked_generals(uuid, jsonb, integer) from public, anon, authenticated;
