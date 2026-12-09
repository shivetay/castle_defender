-- Listy pisane przez serwer także po angielsku (po #949): draft (list do top 4, nowy władca, nowy generał),
-- skrzynie sezonu, awans ligi i skrzynka tygodnia. Serwer zapisuje obie wersje, gra pokazuje angielską,
-- gdy gracz ma angielski. Listy z panelu admina (`mail_send`) zostają bez wersji EN: właścicielka pisze je sama.
-- Polski tytuł się nie zmienia, bo gra rozpoznaje po nim list o drafcie (RulerNet.is_draft).
-- W polskich treściach „Serwer” zastępuje „Kancelaria” (komunikaty w klimacie gry, #949).

alter table public.mail_messages
  add column title_en text
    check (title_en is null or (char_length(title_en) between 1 and 24 and title_en !~ '[[:cntrl:]]')),
  add column body_en text
    check (body_en is null or (char_length(body_en) between 1 and 240 and body_en !~ '[[:cntrl:]]'));
comment on column public.mail_messages.title_en is
  'Tytuł po angielsku albo null (list bez wersji EN). Pisze tylko serwer.';
comment on column public.mail_messages.body_en is
  'Treść po angielsku albo null (list bez wersji EN). Pisze tylko serwer.';

-- gracz czyta obie kolumny swoich listów (polityka SELECT bez zmian); zapisu nie dostaje
grant select (title_en, body_en) on public.mail_messages to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Skrzynka: zmiana zwracanych kolumn wymaga drop + create.
drop function public.mail_inbox();
create function public.mail_inbox()
returns table (
  id bigint,
  title text,
  body text,
  title_en text,
  body_en text,
  reward integer[],
  created_at timestamptz,
  expires_at timestamptz,
  read_at timestamptz,
  claimed_at timestamptz,
  server_now timestamptz
)
language sql
stable
security invoker
set search_path = ''
as $$
  select m.id, m.title, m.body, m.title_en, m.body_en, m.reward, m.created_at, m.expires_at, m.read_at,
    m.claimed_at, now()
  from public.mail_messages m
  order by m.created_at desc, m.id desc
  limit 30
$$;
comment on function public.mail_inbox() is
  'Poczta władcy (#411): 30 najnowszych widocznych wiadomości gracza z czasem serwera i wersją EN listów serwera.';
revoke all on function public.mail_inbox() from public, anon, authenticated;
grant execute on function public.mail_inbox() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Nazwy po angielsku, jak w `localization/strings.csv`.
create function private.ruler_title_en(p_ruler text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_ruler
    when 'wojewoda' then 'Voivode' when 'starosta' then 'Starost' when 'komes' then 'Comes'
    when 'wodz' then 'Warlord' else 'Castellan' end
$$;
revoke all on function private.ruler_title_en(text) from public, anon, authenticated;

create function private.unique_general_title_en(p_kind integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_kind
    when 12 then 'Bow master Maren' when 13 then 'Fire master Nolt' when 14 then 'Gate warden Osric'
    when 15 then 'Shield master Piran' else 'General' end
$$;
revoke all on function private.unique_general_title_en(integer) from public, anon, authenticated;

create function private.draft_title_en(p_kind text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_kind when 'general' then 'General draft' else 'Ruler draft' end
$$;
revoke all on function private.draft_title_en(text) from public, anon, authenticated;

-- Liga 0..5 (Drewniana..Cesarska) po angielsku.
create function private.league_name_en(p_league integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select (array['Wooden', 'Stone', 'Iron', 'Steel', 'Golden', 'Imperial'])[p_league + 1]
$$;
revoke all on function private.league_name_en(integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Jak w `*_unique_generals.sql`, z wersją EN.
create or replace function private.draft_announce(p_season integer)
returns void
language plpgsql
set search_path = ''
as $$
declare
  s public.seasons;
  v_kind text;
  v_title text;
begin
  select * into s from public.seasons x where x.number = p_season;
  v_kind := coalesce((select d.kind from private.season_drafts d where d.season = p_season),
    private.season_top_reward(p_season));
  v_title := private.draft_title(v_kind);
  insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, body_en, expires_at)
  select r.player_id, b.id, v_title,
    case v_kind
      when 'general' then format('Jesteś w top 4 Sezonu %s. Przez 48 h od końca sezonu ustaw kolejność '
        || 'unikalnych generałów. Kancelaria przydzieli ich według miejsc. Nowy generał dołączy od razu po drafcie.',
        s.number)
      else format('Jesteś w top 4 Sezonu %s. Przez 48 h od końca sezonu ustaw w panelu władcy kolejność władców. '
        || 'Kancelaria przydzieli ich według miejsc. Nowy władca dołączy od kolejnego sezonu.', s.number) end,
    private.draft_title_en(v_kind),
    case v_kind
      when 'general' then format('You are in the top 4 of Season %s. Within 48 h of the season''s end, set the order '
        || 'of unique generals. The chancery assigns them by place. The new general joins right after the draft.',
        s.number)
      else format('You are in the top 4 of Season %s. Within 48 h of the season''s end, set the order of rulers '
        || 'in the ruler panel. The chancery assigns them by place. The new ruler joins from the next season.',
        s.number) end,
    now() + interval '30 days'
  from public.season_results r, (select gen_random_uuid() as id) b
  where r.season = s.number and r.top_place is not null
    and not exists (select 1 from public.mail_messages m
      where m.recipient_id = r.player_id and m.title = v_title and m.created_at >= s.settled_at);
end;
$$;

-- Jak w `*_unique_generals.sql`, z wersją EN listów do zwycięzców.
create or replace function private.season_draft_tick()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  d private.season_drafts;
  a record;
begin
  -- jedno przebiegnięcie naraz (pg_cron co minutę)
  if not pg_try_advisory_xact_lock(hashtext('season_draft_tick')) then
    return;
  end if;
  select * into s from public.seasons x where x.status = 'settled' order by x.number desc limit 1;
  if not found then
    return;
  end if;
  select * into d from private.season_drafts x where x.season = s.number for update;
  if not found then
    insert into private.season_drafts (season, kind) values (s.number, private.season_top_reward(s.number));
    perform private.draft_announce(s.number);
    return;
  end if;
  if d.resolved_at is not null or now() < s.settled_at + interval '48 hours' then
    return;
  end if;
  for a in select * from private.top4_draft(s.number, d.kind, private.draft_variants(d.kind)) loop
    if d.kind = 'ruler' then
      insert into public.player_rulers (player_id, ruler, season, place)
      values (a.winner, a.variant, s.number, a.place)
      on conflict do nothing;
      insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, body_en, expires_at)
      values (a.winner, gen_random_uuid(), 'Nowy władca',
        format('W drafcie Sezonu %s dostajesz władcę: %s. Wybierzesz go na starcie kolejnego sezonu.',
          s.number, private.ruler_title(a.variant)),
        'New ruler',
        format('In the Season %s draft you get a ruler: %s. You can pick them at the start of the next season.',
          s.number, private.ruler_title_en(a.variant)),
        now() + interval '30 days');
    elsif d.kind = 'general' then
      insert into public.player_generals (player_id, kind, season, place)
      values (a.winner, a.variant::smallint, s.number, a.place)
      on conflict do nothing;
      insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, body_en, expires_at)
      values (a.winner, gen_random_uuid(), 'Nowy generał',
        format('W drafcie Sezonu %s dostajesz generała: %s. Czeka w rezerwie w Dworze i zostaje z Tobą na stałe.',
          s.number, private.unique_general_title(a.variant::integer)),
        'New general',
        format('In the Season %s draft you get a general: %s. They wait in the reserve at the Manor and stay for good.',
          s.number, private.unique_general_title_en(a.variant::integer)),
        now() + interval '30 days');
    end if;
  end loop;

  insert into public.hall_of_fame (season, place, player_id, league)
  select r.season, r.top_place, r.player_id, r.league
  from public.season_results r
  where r.season = s.number and r.top_place is not null
  on conflict do nothing;

  insert into public.player_rewards (player_id, season, kind, league, place)
  select r.player_id, r.season, 'top_trophy', r.league, r.top_place
  from public.season_results r
  where r.season = s.number and r.top_place is not null
  on conflict do nothing;

  update private.season_drafts x set resolved_at = now() where x.season = s.number;
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- Nagrody sezonu z wersją EN listu. Nowa sygnatura, więc stara znika po przepisaniu wszystkich wywołań.
drop function private.season_send_reward(integer, uuid, text, integer, text, text, integer[], integer);
create function private.season_send_reward(p_season integer, p_player uuid, p_kind text, p_slot integer,
  p_title text, p_body text, p_title_en text, p_body_en text, p_reward integer[], p_days integer)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  insert into private.season_rewards (season, player_id, kind, slot)
  values (p_season, p_player, p_kind, p_slot)
  on conflict do nothing;
  if not found then
    return false;
  end if;
  if p_reward[1] + p_reward[2] + p_reward[3] + p_reward[4] > 0 then
    insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, body_en, reward, expires_at)
    values (p_player, gen_random_uuid(), p_title, p_body, p_title_en, p_body_en, p_reward,
      now() + make_interval(days => p_days));
  end if;
  return true;
end;
$$;
revoke all on function private.season_send_reward(integer, uuid, text, integer, text, text, text, text, integer[], integer)
  from public, anon, authenticated;

-- Jak w `*_season_rewards.sql`, z wersją EN.
create or replace function private.season_league_rewards(p_season integer, p_player uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_settings jsonb;
  v_start smallint;
  v_now smallint;
  v_gold integer;
  v_name text;
begin
  select s.settings into v_settings from public.seasons s where s.number = p_season;
  select e.start_league into v_start from private.season_elo_at e where e.season = p_season and e.player_id = p_player;
  select private.season_league(v_settings, greatest(p.attack_rating, p.defense_rating)) into v_now
  from public.players p where p.id = p_player;
  if v_settings is null or v_start is null or v_now is null then
    return;
  end if;
  for l in (v_start + 1)..v_now loop
    v_gold := private.json_int(v_settings -> 'league_gold' -> (l - 1), 0, 500);
    v_name := (array['Kamienna', 'Żelazna', 'Stalowa', 'Złota', 'Cesarska'])[l];
    perform private.season_send_reward(p_season, p_player, 'league', l, 'Awans: liga ' || v_name,
      format('Pierwszy awans do ligi %s w %s. sezonie. Nagroda: %s zł.',
        (array['Kamiennej', 'Żelaznej', 'Stalowej', 'Złotej', 'Cesarskiej'])[l], p_season, v_gold),
      'Promoted: ' || private.league_name_en(l) || ' league',
      format('First promotion to the %s league in season %s. Reward: %s gold.',
        private.league_name_en(l), p_season, v_gold),
      array[0, 0, 0, coalesce(v_gold, 0)], 30);
  end loop;
end;
$$;

-- Jak w `*_season_rewards.sql`, z wersją EN.
create or replace function private.season_week_crate()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  v_week integer;
  v_from timestamptz;
  v_wins integer;
  v_need integer;
  v_res integer;
  v_mult integer;
begin
  select * into s from public.seasons x
  where x.status = 'open' and x.begun_at is not null and new.started_at >= x.starts_at and new.started_at < x.ends_at;
  if not found then
    return null;
  end if;
  v_need := private.json_int(s.settings -> 'week_wins', 0, 100);
  if v_need is null or v_need = 0 then
    return null;
  end if;
  v_week := floor(extract(epoch from new.started_at - s.starts_at) / 604800)::integer + 1;
  v_from := s.starts_at + make_interval(days => 7 * (v_week - 1));
  -- dwie wygrane zaliczane naraz nie mogą się nawzajem przegapić: blokada wiersza atakującego
  perform 1 from public.players p where p.id = new.attacker_id for update;
  select count(distinct a.defender_id) into v_wins from public.attacks a
  where a.attacker_id = new.attacker_id and a.defender_id is not null
    and a.started_at >= v_from and a.started_at < least(v_from + interval '7 days', s.ends_at)
    and a.status = 'finished' and a.outcome_applied_at is not null
    and (a.verification is null or a.verification = 'verified')
    and coalesce((a.result ->> 'won')::boolean, false);
  if v_wins < v_need then
    return null;
  end if;
  select p.age + 1 into v_mult from public.players p where p.id = new.attacker_id;
  v_res := private.json_int(s.settings -> 'week_crate_res', 0, 500)::integer * v_mult;
  perform private.season_send_reward(s.number, new.attacker_id, 'week', v_week, 'Skrzynka tygodnia',
    format('Za %s wygranych PvP w %s. tygodniu %s. sezonu.', v_need, v_week, s.number),
    'Weekly crate',
    format('For %s PvP wins in week %s of season %s.', v_need, v_week, s.number),
    array[v_res, v_res, v_res, private.json_int(s.settings -> 'week_crate_gold', 0, 500)::integer],
    private.json_int(s.settings -> 'week_crate_days', 1, 30)::integer);
  return null;
end;
$$;

-- Jak w `*_season_chest.sql`, z wersją EN.
create or replace function private.season_chest_send(p_season integer, p_player uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  k public.season_perks;
  v_settings jsonb;
  v_res integer;
  v_gold integer;
  v_mult integer;
  v_days integer;
  v_name text;
  v_body text;
  v_name_en text;
  v_body_en text;
begin
  select * into k from public.season_perks x where x.season = p_season and x.player_id = p_player;
  if not found then
    return;
  end if;
  select s.settings into v_settings from public.seasons s where s.number = p_season;
  v_res := private.json_int(v_settings -> 'chest_res', 0, 1000)::integer;
  v_gold := private.json_int(v_settings -> 'chest_gold', 0, 100)::integer;
  v_days := private.json_int(v_settings -> 'chest_days', 1, 30)::integer;
  v_name := case when k.welcome then 'Skrzynia powitalna' else 'Skrzynia sezonu' end;
  v_name_en := case when k.welcome then 'Welcome chest' else 'Season chest' end;
  for n in 1..3 loop
    exit when now() < k.chest_from + make_interval(days => n - 1);
    v_mult := case when n = 1 then 100 else k.chest_mult end;
    v_body := case
      when k.welcome then format('Na dobry start w %s. sezonie, paczka %s z 3.', p_season, n)
      else format('Za ligę %s z poprzedniego sezonu, paczka %s z 3%s.',
        (array['Drewnianą', 'Kamienną', 'Żelazną', 'Stalową', 'Złotą', 'Cesarską'])[k.league + 1], n,
        case when n = 1 then '' else format(' (×%s%%)', k.chest_mult) end)
    end || ' Odbierz, gdy zrobisz miejsce w magazynie.';
    v_body_en := case
      when k.welcome then format('For a good start in season %s, pack %s of 3.', p_season, n)
      else format('For the %s league last season, pack %s of 3%s.', private.league_name_en(k.league), n,
        case when n = 1 then '' else format(' (×%s%%)', k.chest_mult) end)
    end || ' Claim it once you have room in storage.';
    perform private.season_send_reward(p_season, p_player, 'chest', n, format('%s %s/3', v_name, n), v_body,
      format('%s %s/3', v_name_en, n), v_body_en,
      array[v_res * v_mult / 100, v_res * v_mult / 100, v_res * v_mult / 100, v_gold * v_mult / 100], v_days);
  end loop;
end;
$$;
