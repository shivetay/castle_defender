-- Jeńcy (#1424, ADR 0256): za wygrany atak na gracza atakujący dostaje jeńców i wysyła ich do budowy w toku, która od razu
-- skraca się o ich pracę. Liczby TYMCZASOWE, te same co w grze (`CaptivesNet`, pilnuje tego `tests/test_captives.gd`).
--    PER_STAR = 2; DAY_MAX = 24; HELD_MAX = 30; MINUTES_PER_AGE = 5; SEND_GOLD = 15
--
-- - Liczy je serwer w chwili, gdy atak dostaje skutki (`outcome_applied_at`), z wyniku zapisanego na serwerze. Ta chwila jest
--   wspólna dla wyniku z telefonu, weryfikacji, porzuconego ataku i Pomiń. Bez jeńców: zamki-boty, fale, Odwet i przegrana.
-- - Doba limitu to doba Europe/Warsaw na zegarze serwera. Nadmiar ponad limity przepada.
-- - Wiersz należy do zamku na serwerze, więc reset zamku, koniec sezonu i usunięcie konta kasują go razem z zamkiem.
-- - Praca idzie tą samą drogą co skrócenie budowy ze sklepu (`private.add_build_bonus`, ADR 0053).
-- - Wysłanie kosztuje 15 zł bez względu na liczbę jeńców. Cenę zdejmuje serwer jak w sklepie (`castle_loot_pending`),
--   a budżet złota (`private.gold_budget`) odejmuje sumę z `gold_paid`.
-- - Nowe dane o graczu: liczba jeńców, licznik doby, ostatni atak z jeńcami, klucz ostatniego wysłania i suma opłat.

create table private.castle_captives (
  player_id uuid primary key references public.castles (player_id) on delete cascade,
  held smallint not null default 0 check (held between 0 and 30),
  -- doba i jeńcy zdobyci w tej dobie
  day date not null,
  day_gained smallint not null default 0 check (day_gained between 0 and 24),
  -- ostatni atak z jeńcami i ilu naprawdę doszło (okno wyniku w grze)
  last_attack uuid,
  last_gain smallint not null default 0 check (last_gain between 0 and 6),
  -- ostatnie wysłanie: powtórzone żądanie z tym samym kluczem dostaje tę samą odpowiedź
  send_key uuid,
  send_minutes integer,
  -- złoto zapłacone za wysłania od założenia zamku
  gold_paid integer not null default 0 check (gold_paid >= 0),
  updated_at timestamptz not null default now()
);
comment on table private.castle_captives is
  'Jeńcy w zamku (#1424, ADR 0256). Dopisuje wyzwalacz attacks_captives, zużywa captives_send; gracz nie ma dostępu.';
alter table private.castle_captives enable row level security;
revoke all on private.castle_captives from public, anon, authenticated, service_role;
grant select, update on private.castle_captives to service_role;

-- SECURITY DEFINER: wyzwalacz pisze do schematu private także wtedy, gdy atak zmienia rola bez dostępu do tabeli.
create function private.attacks_captives()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'Europe/Warsaw')::date;
  v_won bigint;
  v_held integer;
  v_gained integer;
  v_gain integer;
begin
  select 2 * count(*) into v_won
  from jsonb_array_elements(case when jsonb_typeof(new.result -> 'stars') = 'array' then new.result -> 'stars' else '[]'::jsonb end) s
  where s.value = 'true'::jsonb;
  -- kolejność blokad jak w rankingu: gracze po id, potem reszta
  perform 1 from public.players p where p.id = new.attacker_id or p.id = new.defender_id order by p.id for update;
  insert into private.castle_captives (player_id, day)
  select c.player_id, v_today from public.castles c where c.player_id = new.attacker_id
  on conflict (player_id) do nothing;
  select c.held, case when c.day = v_today then c.day_gained else 0 end into v_held, v_gained
  from private.castle_captives c where c.player_id = new.attacker_id for update;
  if not found then
    return null;
  end if;
  v_gain := least(v_won, 6, 24 - v_gained, 30 - v_held);
  update private.castle_captives c
  set held = v_held + v_gain, day = v_today, day_gained = v_gained + v_gain, last_attack = new.id, last_gain = v_gain,
    updated_at = now()
  where c.player_id = new.attacker_id;
  return null;
end;
$$;
revoke all on function private.attacks_captives() from public, anon, authenticated, service_role;

create trigger attacks_captives
  after update of outcome_applied_at on public.attacks
  for each row
  when (old.outcome_applied_at is null and new.outcome_applied_at is not null and new.status = 'finished'
    and new.defender_id is not null and new.revenge_of is null and new.result -> 'won' = 'true'::jsonb)
  execute function private.attacks_captives();

-- Jak w `*_purchases.sql`, plus opłaty za wysłanych jeńców.
create or replace function private.gold_budget(p_player uuid, p_paid integer)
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
    -- zakupy za pieniądze (#893) od początku liczenia; zwrot złota nie zabiera, więc liczy się każdy status
    + coalesce((select sum(p.gold) from public.purchases p
        where p.player_id = p_player and p.granted_at >= private.castle_epoch(p_player)), 0)
    - 50 * coalesce(p_paid, 0)
    -- cena w złocie z odbioru oferty od początku liczenia: generał ze sklepu (#599) i oferta wozu kupca (#268)
    - coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.price_gold is not null
          and c.claimed_at >= private.castle_epoch(p_player)), 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- miejsca ponad limit budynków (#1025): BUILDING_SLOT_GOLD narastająco, zapisane przez wyzwalacz. Przy zapisie,
    -- który kupuje miejsce, wiersz zamku ma jeszcze stare `building_slots`, więc ten zapis budżet liczy bez nowego
    -- zakupu; cenę i tak wymusza bilans (`private.build_flow`: złoto musi zejść o cenę), a kolejny zapis widzi pełny koszt
    - coalesce((select private.building_slots_gold(c.building_slots) from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500 raz, stan zapisany przez wyzwalacz
    - 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    -- szybka bitwa (#260): QUICK_BATTLE_GOLD = 5 za każdy szybki atak (PvP i zamek-bot) i każdą szybką falę PvE
    -- od początku liczenia; po resecie zamku liczy się od nowa
    - 5 * (select count(*) from public.attacks a
        where a.attacker_id = p_player and a.quick and a.started_at >= private.castle_epoch(p_player))
    - 5 * (select count(*) from public.pve_wave_runs r
        where r.player_id = p_player and r.quick and r.started_at >= private.castle_epoch(p_player))
    -- utrzymanie machin (#535): suma opłat zapisana przez wyzwalacz castles_siege_upkeep
    - coalesce((select c.siege_upkeep_paid from public.castles c where c.player_id = p_player), 0)
    -- jeńcy (#1424): SEND_GOLD = 15 za każde wysłanie do budowy; wiersz znika z zamkiem, więc liczy się od nowa
    - coalesce((select k.gold_paid from private.castle_captives k where k.player_id = p_player), 0)
$$;

-- Stan jeńców zamku gracza; pusty wynik, gdy na serwerze nie ma zamku.
create function public.captives_status(p_player uuid)
returns table (
  held integer,
  day_left integer,
  last_attack uuid,
  last_gain integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(k.held, 0)::integer,
    24 - case when k.day = (now() at time zone 'Europe/Warsaw')::date then k.day_gained else 0 end::integer,
    k.last_attack, coalesce(k.last_gain, 0)::integer
  from public.castles c left join private.castle_captives k on k.player_id = c.player_id
  where c.player_id = p_player
$$;
comment on function public.captives_status(uuid) is
  'Jeńcy (#1424, ADR 0256): ilu jest w zamku, ilu jeszcze można zdobyć dziś i ilu dał ostatni atak. Tylko service_role (Edge Function captives).';
revoke all on function public.captives_status(uuid) from public, anon, authenticated;
grant execute on function public.captives_status(uuid) to service_role;

-- Wysyła `p_count` jeńców do budowy w toku: praca 5 minut razy numer epoki zamku z serwera za każdego, od razu do
-- `private.castle_build_bonus`. Każde wysłanie kosztuje 15 zł. Powtórka z tym samym `p_key` (utracona odpowiedź) niczego
-- nie zużywa i nie pobiera drugi raz.
create function public.captives_send(p_player uuid, p_count integer, p_key uuid)
returns table (
  held integer,
  build_minutes integer
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  k private.castle_captives%rowtype;
  v_castle jsonb;
  v_minutes integer;
begin
  if p_count is null or p_count not between 1 and 30 or p_key is null then
    raise exception 'bad_count' using errcode = 'P0001';
  end if;
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select t.* into k from private.castle_captives t where t.player_id = p_player for update;
  if k.send_key = p_key then
    return query select k.held::integer, k.send_minutes;
    return;
  end if;
  -- opłata zdjęta ze starego zamku obciążyłaby nowy (jak w claim_offer)
  if private.season_reset_waiting(p_player) then
    raise exception 'season_reset_pending' using errcode = 'P0001';
  end if;
  if coalesce(k.held, 0) < p_count then
    raise exception 'not_enough_captives' using errcode = 'P0001';
  end if;
  select c.data into v_castle from public.castles c where c.player_id = p_player;
  if not private.castle_building_now(v_castle) then
    raise exception 'no_build' using errcode = 'P0001';
  end if;
  -- złoto z ostatniego zapisu zamku razem ze zmianami czekającymi na zapis
  if coalesce(private.json_int(private.castle_with_pending(p_player, v_castle) -> 'economy' -> 'amounts' -> 3, 0, 10000000), 0) < 15 then
    raise exception 'no_gold' using errcode = 'P0001';
  end if;
  v_minutes := p_count * 5 * (private.castle_age(v_castle) + 1);
  perform private.add_build_bonus(p_player, v_minutes::bigint * 60 * 1000);
  perform private.add_loot_pending(p_player, array[0, 0, 0, -15]::bigint[]);
  update private.castle_captives t
  set held = k.held - p_count, send_key = p_key, send_minutes = v_minutes, gold_paid = k.gold_paid + 15,
    updated_at = now()
  where t.player_id = p_player;
  return query select k.held - p_count, v_minutes;
end;
$$;
comment on function public.captives_send(uuid, integer, uuid) is
  'Jeńcy (#1424, ADR 0256): za 15 zł praca wysłanych skraca budowę w toku (castle_build_bonus), jeden raz na klucz żądania. Tylko service_role (Edge Function captives).';
revoke all on function public.captives_send(uuid, integer, uuid) from public, anon, authenticated;
grant execute on function public.captives_send(uuid, integer, uuid) to service_role;
