-- Pomiń z wynikiem z serwera (ADR 0251, zmienia ADR 0082): telefon nie liczy reszty pominiętej bitwy.
--
-- Bitwę z planem zatwierdzonym na serwerze i tak liczy worker weryfikacji (ADR 0018), a porzucony atak rozstrzyga sam.
-- Pomiń w ataku na gracza i w wyprawie na zamek-bota korzysta z tej samej drogi: atak dostaje `quick` (5 złota) i status
-- `abandoned`, wyzwalacze `attacks_abandon_*` wkładają go od razu do kolejki, a gra pyta o wynik przez `attack_status`.
--
-- - `public.skip_attack(p_attacker, p_attack)`: tylko service_role (Edge Function `finish_attack` z samym `attack_id`
--   i `"quick": true`). True: wynik da serwer. False: nic się nie zmieniło i bitwę liczy telefon jak dotąd (tryb `off`
--   albo `shadow`, atak bez planu na serwerze albo starszy niż 10 minut). Cudzy albo nieznany atak: `attack_not_found`.
--   Wynik liczy tylko worker, więc klient nie wysyła tu niczego, co mogłoby go zmienić.
-- - `attack_status` podaje też ocalałych pominiętej bitwy bez wyniku z telefonu (tylko własny atak).
-- - Pominięta bitwa, której worker nie policzył (3 próby, `failed`), nie zabija armii i nie zmienia rankingu. Porzucony
--   atak bez `quick` dalej liczy się jak przegrana.
-- Nowych kolumn i danych o graczu nie ma.

create function public.skip_attack(p_attacker uuid, p_attack uuid)
returns boolean
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  a public.attacks%rowtype;
begin
  select * into a from public.attacks t
  where t.id = p_attack and t.attacker_id = p_attacker
  for update;
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;
  -- ponowienie: atak już u serwera
  if a.status <> 'started' then
    return true;
  end if;
  if a.launched_at is null or a.sim_version is null or a.started_at < now() - interval '10 minutes'
      or (case when a.defender_id is not null then private.verification_mode()
        else private.bot_verification_mode() end) <> 'enforce' then
    return false;
  end if;
  update public.attacks t set quick = true, status = 'abandoned' where t.id = a.id;
  return true;
end;
$$;

comment on function public.skip_attack(uuid, uuid) is
  'Pomiń z wynikiem z serwera (ADR 0251): własny atak w toku z planem idzie od razu do workera jako szybka bitwa; false: liczy telefon. Tylko dla service_role (Edge Function finish_attack).';
revoke all on function public.skip_attack(uuid, uuid) from public, anon, authenticated;
grant execute on function public.skip_attack(uuid, uuid) to service_role;

-- Status ataku jak w `20261129120000_attack_status.sql`, z ocalałymi pominiętej bitwy bez wyniku z telefonu.
create or replace function public.attack_status(p_attacker uuid, p_attack uuid)
returns table (
  status text,
  result jsonb,
  loot integer[]
)
language sql
stable
security invoker
set search_path = ''
as $$
  select s.status,
    -- ADR 0251: pominiętą bitwę policzył worker, więc ocalałych gra zna tylko stąd (polegli w oknie wyniku)
    case when s.status = 'finished' and a.quick and a.claimed_result is null and a.verified_result ? 'survivors'
        then a.result || jsonb_build_object('survivors', a.verified_result -> 'survivors')
      when s.status = 'finished' then a.result end,
    case when s.status = 'finished' then a.loot end
  from public.attacks a
  cross join lateral (select case
      when a.status = 'finished' and a.outcome_applied_at is not null then 'finished'
      when a.status = 'finished' and a.verification = 'failed' then 'failed'
      when a.status = 'finished' then 'verifying'
      -- porzucony atak na gracza po 3 nieudanych próbach liczy się jako przegrana (#425), bez łupu
      when a.status = 'abandoned' and a.verification = 'failed' then 'failed'
      when a.status = 'abandoned' and a.verification is null then 'abandoned'
      when a.status = 'abandoned' then 'verifying'
      -- w toku: w 10 minut gracz może jeszcze wysłać wynik
      when a.started_at >= now() - interval '10 minutes' then 'verifying'
      -- wygasły, jeszcze nieporzucony: tak samo jak wyzwalacz attacks_abandon_verify
      when a.launched_at is not null and a.sim_version is not null
        and (case when a.defender_id is not null then private.verification_mode()
          else private.bot_verification_mode() end) in ('shadow', 'enforce') then 'verifying'
      else 'abandoned' end as status) s
  where p_attacker is not null
    and a.id = p_attack
    and a.attacker_id = p_attacker
$$;

-- Straty armii jak w `20270701100000_expedition_wagons.sql`, bez strat w pominiętej bitwie, której serwer nie policzył.
create or replace function private.attacks_army_losses()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_alive jsonb;
  v_won boolean;
  v_pct integer;
begin
  if new.outcome_applied_at is not null and new.verified_result is not null
      and new.verification in ('verified', 'mismatch') then
    v_alive := new.verified_result -> 'survivors';
    v_won := coalesce(new.verified_result -> 'won' = 'true'::jsonb, false);
  else
    -- shadow (skutki z wyniku telefonu) albo failed w enforce; porzucony atak bez wyniku telefonu: wszyscy polegli
    v_alive := new.claimed_result -> 'survivors';
    v_won := coalesce(new.claimed_result -> 'won' = 'true'::jsonb, false);
    -- ADR 0251: pominięta bitwa, której serwer nie policzył (failed), to nie wina gracza: wraca cała armia z namiotem i wozami
    if new.status = 'abandoned' and new.quick and new.claimed_result is null then
      v_won := true;
      select jsonb_agg(coalesce(private.json_int(q.value -> 1, 0, 10), 0) order by q.i) into v_alive
      from jsonb_array_elements(new.attacker_army) with ordinality as q(value, i);
    end if;
  end if;
  -- #642 (ADR 0194): namiot medyka po wygranej dodaje 15 punktów (RecruitmentConfig.TENT_WOUNDED_PERCENT)
  v_pct := least(100, new.attacker_wounded_pct + case when new.attacker_tent and v_won then 15 else 0 end);
  -- #1343: pomocnicy z jednego oddziału to osobne wpisy armii, więc polegli sumują się w oddziale zamku. Jedno polecenie,
  -- bo `on conflict do nothing` pilnuje, żeby ten sam atak nie odjął strat dwa razy.
  -- #108: ranni wracają, w dół, osobno w każdym oddziale (jak Recruitment.wounded_back)
  insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
  select new.id, new.attacker_id, q.squad_id, q.fallen - (q.fallen * v_pct) / 100
  from (
    select x.squad_id, least(sum(x.sent - x.back), 10)::integer as fallen
    from (
      select s.squad_id, c.sent,
        case when jsonb_typeof(v_alive) = 'array'
          then least(greatest(coalesce(private.json_int(v_alive -> (s.i - 1)::integer, 0, 10), 0), 0), c.sent) else 0 end as back
      from unnest(new.attacker_squads) with ordinality as s(squad_id, i)
      cross join lateral (select coalesce(private.json_int(new.attacker_army -> (s.i - 1)::integer -> 1, 0, 10), 0) as sent) c
      where s.squad_id is not null and s.i <= coalesce(jsonb_array_length(new.attacker_army), 0)
    ) x
    group by x.squad_id
  ) q
  on conflict (attack_id, squad_id) do nothing;
  -- przegrana niszczy namiot; wpis powstaje też po wygranej (0), żeby telefon wiedział, że namiot wrócił
  if new.attacker_tent and new.attacker_tent_squad is not null then
    insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
    values (new.id, new.attacker_id, new.attacker_tent_squad, case when v_won then 0 else 1 end)
    on conflict (attack_id, squad_id) do nothing;
  end if;
  -- #1377 (ADR 0245): tak samo wozy: po przegranej wszystkie, po wygranej 0. Ranni ich nie dotyczą
  if new.attacker_wagons > 0 then
    insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
    select new.id, new.attacker_id, (w.value ->> 0)::integer, case when v_won then 0 else (w.value ->> 1)::integer end
    from jsonb_array_elements(new.attacker_wagon_squads) as w
    on conflict (attack_id, squad_id) do nothing;
  end if;
  return null;
end;
$$;
revoke all on function private.attacks_army_losses() from public, anon, authenticated, service_role;

-- Ranking PvP jak w `20261128120000_abandoned_attack_verification.sql`, bez kary za taką bitwę.
drop trigger attacks_pvp_rating on public.attacks;
create trigger attacks_pvp_rating
  after update of status, outcome_applied_at, verification on public.attacks
  for each row
  when (new.defender_id is not null and (
    (old.status = 'started' and new.status = 'abandoned' and new.verification is null)
    or (old.status = 'abandoned' and new.status = 'abandoned' and old.verification = 'pending'
      and new.verification = 'failed' and not new.quick)
    or (old.outcome_applied_at is null and new.outcome_applied_at is not null and new.status = 'finished')))
  execute function private.apply_pvp_rating();
