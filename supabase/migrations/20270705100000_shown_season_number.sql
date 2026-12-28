-- Gracz widzi numer sezonu bez anulowanych (LEKCJE, L35).
--
-- Anulowany sezon zużywa numer w `seasons` i ten numer zostaje kluczem wszędzie: w tabelach, żądaniach i w zapisie
-- zamku (trofea). Zmienia się tylko to, co gracz czyta: pierwszy prawdziwy sezon to „Sezon 1”, także z numerem 2.
--
-- - `public.season_me` jak w `20261218110000_season_me.sql` plus `cancelled`: numery anulowanych sezonów, z których
--   klient liczy numer do pokazania (`SeasonNumbers`). To nie są dane o graczu.
-- - `private.draft_announce` i `private.season_draft_tick` jak w `20270103100000_mail_english.sql`, a numer w treści
--   listów liczy `private.season_ordinal` (`20270704100000_first_real_season.sql`).
--
-- Uprawnienia bez zmian (`create or replace` je zachowuje). Bez zmian danych. pgTAP: `season_ordinal_test.sql`,
-- `season_me_test.sql`.

comment on function private.season_ordinal(integer) is
  'Który to nieanulowany sezon z kolei (LEKCJE, L35): nagrody Sezonu 1 i numer w listach, nie seasons.number. Tylko dla nieanulowanego sezonu; dla anulowanego zwraca kolejność poprzedniego.';

create or replace function public.season_me(p_player uuid)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  s public.seasons;
  v_now timestamptz := now();
  v_last integer;
  v_running boolean := false;
  v_season jsonb;
  v_me jsonb;
  v_prev jsonb;
  v_perks jsonb;
  v_rating integer;
  v_att integer;
  v_late integer;
  v_week integer;
  v_wins integer;
begin
  if p_player is null then
    raise exception 'bad_player' using errcode = 'P0001';
  end if;
  select max(x.number) into v_last from public.seasons x where x.status = 'settled';

  select * into s from public.seasons x where x.status = 'open';
  if found then
    v_running := s.begun_at is not null and v_now < s.ends_at;
    v_season := jsonb_build_object(
      'number', s.number,
      'starts_at', floor(extract(epoch from s.starts_at))::bigint,
      'ends_at', floor(extract(epoch from s.ends_at))::bigint,
      'running', v_running,
      'league_min', s.settings -> 'league_min',
      'min_attacks', private.json_int(s.settings -> 'min_attacks', 0, 1000),
      'activity_attacks', private.json_int(s.settings -> 'activity_attacks', 0, 100),
      'activity_days', private.json_int(s.settings -> 'activity_days', 1, 60),
      'week_wins', private.json_int(s.settings -> 'week_wins', 0, 100),
      'chest_mult', s.settings -> 'chest_mult',
      'general_league', private.json_int(s.settings -> 'general_league', 0, 6),
      'slot_league', private.json_int(s.settings -> 'slot_league', 0, 6),
      'slot_days', private.json_int(s.settings -> 'slot_days', 0, 60));

    select r.perk into v_perks from (
      select jsonb_build_object('welcome', k.welcome, 'league', k.league, 'chest_mult', k.chest_mult,
        'free_general', k.free_general,
        'extra_slot_until', floor(extract(epoch from k.extra_slot_until))::bigint) as perk
      from public.season_perks k where k.season = s.number and k.player_id = p_player
    ) r;
  end if;

  if v_running then
    select greatest(p.attack_rating, p.defense_rating) into v_rating from public.players p where p.id = p_player;
    if v_rating is not null then
      select a.attacks, a.late_attacks into v_att, v_late
      from private.season_player_attacks(s.number, p_player, v_now) a;
      select w.week, w.wins into v_week, v_wins from private.season_player_week(s.number, p_player, v_now) w;
      v_me := jsonb_build_object('rating', v_rating, 'league', private.season_league(s.settings, v_rating),
        'attacks', v_att, 'late_attacks', v_late, 'week', v_week, 'week_wins', v_wins);
    end if;
  end if;

  if v_last is not null then
    select jsonb_build_object('season', r.season, 'league', r.league, 'eligible', r.eligible, 'attacks', r.attacks,
      'demoted', r.demoted, 'top_place', r.top_place) into v_prev
    from public.season_results r where r.season = v_last and r.player_id = p_player;
  end if;

  return jsonb_build_object('now', floor(extract(epoch from v_now))::bigint, 'last_settled', coalesce(v_last, 0),
    'season', v_season, 'me', v_me, 'prev', v_prev, 'perks', v_perks,
    'cancelled', coalesce((select jsonb_agg(x.number order by x.number) from public.seasons x
      where x.status = 'cancelled'), '[]'::jsonb));
end;
$$;

create or replace function private.draft_announce(p_season integer)
returns void
language plpgsql
set search_path = ''
as $$
declare
  s public.seasons;
  v_kind text;
  v_title text;
  -- numer dla gracza: bez anulowanych sezonów
  v_shown integer := private.season_ordinal(p_season);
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
        v_shown)
      else format('Jesteś w top 4 Sezonu %s. Przez 48 h od końca sezonu ustaw w panelu władcy kolejność władców. '
        || 'Kancelaria przydzieli ich według miejsc. Nowy władca dołączy od kolejnego sezonu.', v_shown) end,
    private.draft_title_en(v_kind),
    case v_kind
      when 'general' then format('You are in the top 4 of Season %s. Within 48 h of the season''s end, set the order '
        || 'of unique generals. The chancery assigns them by place. The new general joins right after the draft.',
        v_shown)
      else format('You are in the top 4 of Season %s. Within 48 h of the season''s end, set the order of rulers '
        || 'in the ruler panel. The chancery assigns them by place. The new ruler joins from the next season.',
        v_shown) end,
    now() + interval '30 days'
  from public.season_results r, (select gen_random_uuid() as id) b
  where r.season = s.number and r.top_place is not null
    and not exists (select 1 from public.mail_messages m
      where m.recipient_id = r.player_id and m.title = v_title and m.created_at >= s.settled_at);
end;
$$;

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
  v_shown integer;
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
  v_shown := private.season_ordinal(s.number);  -- numer dla gracza: bez anulowanych sezonów
  for a in select * from private.top4_draft(s.number, d.kind, private.draft_variants(d.kind)) loop
    if d.kind = 'ruler' then
      insert into public.player_rulers (player_id, ruler, season, place)
      values (a.winner, a.variant, s.number, a.place)
      on conflict do nothing;
      insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, body_en, expires_at)
      values (a.winner, gen_random_uuid(), 'Nowy władca',
        format('W drafcie Sezonu %s dostajesz władcę: %s. Wybierzesz go na starcie kolejnego sezonu.',
          v_shown, private.ruler_title(a.variant)),
        'New ruler',
        format('In the Season %s draft you get a ruler: %s. You can pick them at the start of the next season.',
          v_shown, private.ruler_title_en(a.variant)),
        now() + interval '30 days');
    elsif d.kind = 'general' then
      insert into public.player_generals (player_id, kind, season, place)
      values (a.winner, a.variant::smallint, s.number, a.place)
      on conflict do nothing;
      insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, body_en, expires_at)
      values (a.winner, gen_random_uuid(), 'Nowy generał',
        format('W drafcie Sezonu %s dostajesz generała: %s. Czeka w rezerwie w Dworze i zostaje z Tobą na stałe.',
          v_shown, private.unique_general_title(a.variant::integer)),
        'New general',
        format('In the Season %s draft you get a general: %s. They wait in the reserve at the Manor and stay for good.',
          v_shown, private.unique_general_title_en(a.variant::integer)),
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
