-- Czas szkolenia, towary i zakaz jednostek epoki I zaraz po bitwie ze stratami (#1231, docs/LEKCJE.md, L26).
--
-- `castles_army_losses` odejmuje poległych przed `castles_check_army`, więc przyrost armii wychodził mniejszy o poległych
-- tego samego rodzaju i zmieniony klient mógł odtworzyć ich bez czasu i towarów. Koszt w surowcach liczy już z armii
-- wysłanej przez telefon `20270503100000_recruit_after_losses.sql` (#1228); tu to samo w kontroli wojska.

-- Jak w `20270503100000_recruit_after_losses.sql`, ale id oddziału porównywane jako liczba: `1.0` to też oddział 1.
create or replace function private.castle_with_fallen(p_castle jsonb, p_applied jsonb)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
begin
  if coalesce(p_applied, '[]'::jsonb) = '[]'::jsonb
      or jsonb_typeof(p_castle -> 'recruitment' -> 'squads') is distinct from 'array'
      or jsonb_array_length(p_castle -> 'recruitment' -> 'squads') = 0 then
    return p_castle;
  end if;
  return jsonb_set(p_castle, '{recruitment,squads}', (
    select jsonb_agg(case when t.n > 0 then jsonb_set(s.e, '{2}', to_jsonb((s.e ->> 2)::bigint + t.n)) else s.e end
      order by s.ord)
    from jsonb_array_elements(p_castle -> 'recruitment' -> 'squads') with ordinality as s(e, ord)
    left join (
      select (a ->> 1)::bigint as squad, sum((a ->> 2)::bigint) as n from jsonb_array_elements(p_applied) a group by 1
    ) t on t.squad = private.json_int(s.e -> 0, 1, 2147483647)));
end;
$$;
revoke all on function private.castle_with_fallen(jsonb, jsonb) from public, anon, authenticated;

-- Jak w `20270225120000_cheaper_castle_save.sql`, z przyrostem armii liczonym z `v_sent`.
create or replace function private.check_castle_army()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_update boolean := tg_op = 'UPDATE' and v_role in ('authenticated', 'anon');
  v_same_research boolean := v_update and private.castle_parts_same(old.data, new.data, array['grid', 'research']);
  -- zamek z telefonu, przed odjęciem poległych (castles_army_losses): przyrost armii liczy się z niego (#1231)
  v_sent jsonb := private.castle_with_fallen(new.data, new.army_applied);
  v_same_army boolean := v_same_research
    and private.castle_parts_same(old.data, v_sent, array['recruitment', 'scout']);
  v_same_goods boolean := v_update and private.castle_parts_same(old.data, new.data, array['goods']);
  v_old jsonb;
  v_elapsed numeric;
  v_research_credit numeric := 0;
  v_train_credit jsonb := '{}';
  v_goods_credit jsonb := '[]';
  v_avail numeric;
  v_need numeric := 0;
  v_tol numeric;
  v_stage integer := 5;
  v_train jsonb := '{}';
  v_goods jsonb := '[]';
  -- skupienie produkcji (#981): potrzeba każdego towaru z tego samego bilansu i kredyt mocy rodzajów wytwórców
  v_focus jsonb := new.data -> 'goods' -> 'focus';
  v_focus_credit jsonb := '{}';
  v_focus_out jsonb := '{}';
  v_goods_need bigint[] := '{}';
  r record;
begin
  v_problem := coalesce(case when not v_same_research then private.castle_research_problem(new.data) end,
    case when not v_same_army then private.castle_army_problem(new.data) end,
    case when not v_same_goods then private.castle_goods_problem(new.data) end);
  if v_problem is not null then
    raise exception '%', v_problem using errcode = 'PT422';
  end if;
  -- wagi skupienia: tablica najwyżej FOCUS_RECIPES_MAX = 64 liczb 0..FOCUS_MAX (4); serwer ich nie liczy, ale trafiają
  -- do zamku, który widzą inni gracze
  if v_focus is not null and (jsonb_typeof(v_focus) <> 'array' or jsonb_array_length(v_focus) > 64
      or exists (select 1 from jsonb_array_elements(v_focus) e where private.json_int(e, 0, 4) is null)) then
    raise exception 'bad_goods' using errcode = 'PT422';
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limity przyrostu dotyczą gracza
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if tg_op = 'INSERT' then
    -- nowa gra: bez badań, wojska i towarów; INSERT_GRACE = 6 godzin
    v_old := '{}'::jsonb;
    select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_elapsed
    from public.players p where p.id = new.player_id;
    v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_elapsed := extract(epoch from now() - old.updated_at) * 1000;
    v_research_credit := old.research_credit_ms;
    v_train_credit := old.train_credit_ms;
    v_goods_credit := old.goods_credit;
    v_focus_credit := case when jsonb_typeof(old.focus_credit) = 'object' then old.focus_credit else '{}'::jsonb end;
  end if;

  -- badania: jeden badacz, także kolejne poziomy doktryn; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
  v_avail := v_elapsed + v_research_credit;
  if not v_same_research then
    v_need := private.research_need_ms(coalesce(private.research_codes(v_old), '{}'), private.research_codes(new.data))
      + private.research_level_need_ms(v_old, new.data);
    if v_avail - v_need < -5 * 60 * 1000 then
      raise exception 'research_too_fast' using errcode = 'PT422';
    end if;
  end if;
  new.research_credit_ms := least(v_avail - v_need, private.research_head_ms(new.data))::bigint;

  -- wojsko: limit miejsc bez poległych (gracz szkoli w ich miejsce), gdy armia urosła, i czas szkolenia w każdym rodzaju budynku
  if not v_same_army then
    if private.army_total(new.data - 'scout') > private.army_limit(new.data)
        and private.army_total(new.data) > private.army_total(v_old) then
      raise exception 'army_over_limit' using errcode = 'PT422';
    end if;
    if private.castle_age(v_old) > 0 and private.era_i_units(v_sent) > private.era_i_units(v_old) then
      raise exception 'unit_era_passed' using errcode = 'PT422';
    end if;
  end if;
  for r in select * from private.train_plan(v_old, v_sent) loop
    if r.missing then
      raise exception 'unit_no_building' using errcode = 'PT422';
    end if;
    v_avail := v_elapsed + coalesce((v_train_credit ->> r.kind::text)::numeric, 0);
    if v_avail - r.need_ms < -5 * 60 * 1000 then
      raise exception 'train_too_fast' using errcode = 'PT422';
    end if;
    v_train := v_train || jsonb_build_object(r.kind::text, least(v_avail - r.need_ms, r.head_ms)::bigint);
  end loop;
  new.train_credit_ms := v_train;

  -- towary (#493): przyrost plus zużycie najwyżej z produkcji wytwórców; tolerancja 5 minut produkcji łącznie
  -- kod: pierwszy etap (przyrost, jednostki, pułapki, wejścia), który przekracza limit w którymkolwiek towarze
  for r in select * from private.goods_balance(v_old, v_sent, v_goods_credit, v_elapsed) loop
    v_tol := -r.rate * 5 * 60 * 1000;
    if r.avail - r.need_all * 3600000 < v_tol then
      v_stage := least(v_stage, case when r.avail - r.need_inc * 3600000 < v_tol then 1
        when r.avail - r.need_units * 3600000 < v_tol then 2
        when r.avail - r.need_traps * 3600000 < v_tol then 3 else 4 end);
    end if;
    v_goods_need := v_goods_need || r.need_all;
    v_goods := v_goods || to_jsonb(least(r.avail - r.need_all * 3600000, r.cap)::bigint);
  end loop;
  if v_stage < 5 then
    raise exception '%', (array['goods_too_fast', 'unit_no_goods', 'trap_no_goods', 'goods_no_inputs'])[v_stage]
      using errcode = 'PT422';
  end if;
  new.goods_credit := v_goods;

  -- moc wytwórców ze skupieniem (#981, ADR 0147), po limicie tempa pojedynczego towaru
  for r in select * from private.focus_need(v_old, new.data, v_goods_need) loop
    v_avail := coalesce(case when jsonb_typeof(v_focus_credit -> r.kind::text) = 'number'
      then (v_focus_credit ->> r.kind::text)::numeric end, 0) + v_elapsed * r.buildings;
    -- TOLERANCE = 5 minut pracy każdego budynku łącznie (kredyt najwyżej -5 minut na budynek)
    if v_avail - r.need_ms < -5 * 60 * 1000 * r.buildings then
      raise exception 'focus_too_fast' using errcode = 'PT422';
    end if;
    v_focus_out := v_focus_out || jsonb_build_object(r.kind::text, floor(least(v_avail - r.need_ms, r.cap_ms))::bigint);
  end loop;
  new.focus_credit := v_focus_out;
  return new;
end;
$$;
revoke all on function private.check_castle_army() from public, anon, authenticated;
