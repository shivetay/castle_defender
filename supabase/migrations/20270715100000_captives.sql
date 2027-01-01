-- Jeńcy (#1424, ADR 0256): za wygrany atak na gracza atakujący dostaje jeńców i wysyła ich do budowy w toku, która od razu
-- skraca się o ich pracę. Liczby TYMCZASOWE, te same co w grze (`CaptivesNet`, pilnuje tego `tests/test_captives.gd`).
--    PER_STAR = 2; DAY_MAX = 24; HELD_MAX = 30; MINUTES_PER_AGE = 5
--
-- - Liczy je serwer w chwili, gdy atak dostaje skutki (`outcome_applied_at`), z wyniku zapisanego na serwerze. Ta chwila jest
--   wspólna dla wyniku z telefonu, weryfikacji, porzuconego ataku i Pomiń. Bez jeńców: zamki-boty, fale, Odwet i przegrana.
-- - Doba limitu to doba Europe/Warsaw na zegarze serwera. Nadmiar ponad limity przepada.
-- - Wiersz należy do zamku na serwerze, więc reset zamku, koniec sezonu i usunięcie konta kasują go razem z zamkiem.
-- - Praca idzie tą samą drogą co skrócenie budowy ze sklepu (`private.add_build_bonus`, ADR 0053).
-- - Nowe dane o graczu: liczba jeńców, licznik doby, ostatni atak z jeńcami i klucz ostatniego wysłania.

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
-- `private.castle_build_bonus`. Powtórka z tym samym `p_key` (utracona odpowiedź) niczego nie zużywa drugi raz.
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
  if coalesce(k.held, 0) < p_count then
    raise exception 'not_enough_captives' using errcode = 'P0001';
  end if;
  select c.data into v_castle from public.castles c where c.player_id = p_player;
  if not private.castle_building_now(v_castle) then
    raise exception 'no_build' using errcode = 'P0001';
  end if;
  v_minutes := p_count * 5 * (private.castle_age(v_castle) + 1);
  perform private.add_build_bonus(p_player, v_minutes::bigint * 60 * 1000);
  update private.castle_captives t
  set held = k.held - p_count, send_key = p_key, send_minutes = v_minutes, updated_at = now()
  where t.player_id = p_player;
  return query select k.held - p_count, v_minutes;
end;
$$;
comment on function public.captives_send(uuid, integer, uuid) is
  'Jeńcy (#1424, ADR 0256): praca wysłanych skraca budowę w toku (castle_build_bonus), jeden raz na klucz żądania. Tylko service_role (Edge Function captives).';
revoke all on function public.captives_send(uuid, integer, uuid) from public, anon, authenticated;
grant execute on function public.captives_send(uuid, integer, uuid) to service_role;
