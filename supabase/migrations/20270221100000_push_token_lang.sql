-- Push w języku gracza (ADR 0169).
--
-- `push_tokens.lang`: język gry na tym urządzeniu (`pl` albo `en`), w którym Edge Functions piszą push o ataku
-- i o wozie kupca. Dotychczasowe urządzenia i zapisy starszego klienta bez języka: `pl`, jak dotąd; starszy klient
-- nie zmienia zapisanego języka. Dane gracza: jedno pole urządzenia, kasuje się z tokenem i kontem. Tabela dalej
-- bez grantów dla klienta, a funkcje tylko dla service_role.
-- Stara wersja Edge Functions działa z tą migracją (parametr ma wartość domyślną, kolumna wyniku jest dodatkowa).
-- pgTAP: `supabase/tests/database/push_lang_test.sql`.

alter table public.push_tokens add column lang text not null default 'pl' check (lang in ('pl', 'en'));
comment on column public.push_tokens.lang is 'Język pushy na tym urządzeniu: pl albo en (ADR 0169).';

-- Jak w `*_merchant_visit_repeat_push.sql`, z językiem: null (starszy klient) zostawia zapisany, nowy token: pl.
drop function public.push_token_register(uuid, text, boolean, boolean);
create function public.push_token_register(p_player uuid, p_token text, p_attacks boolean,
  p_merchant boolean default null, p_lang text default null)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if p_player is null or p_token is null or p_attacks is null
      or char_length(p_token) not between 20 and 512 or p_token !~ '^[A-Za-z0-9_:-]+$' then
    raise exception 'bad_token' using errcode = 'P0001';
  end if;
  if p_lang is not null and p_lang not in ('pl', 'en') then
    raise exception 'bad_lang' using errcode = 'P0001';
  end if;
  -- PUSH_TOKEN_CALLS_PER_HOUR = 20
  insert into private.push_token_calls as c (player_id, window_start, calls)
  values (p_player, now(), 1)
  on conflict (player_id) do update set
    window_start = case when c.window_start < now() - interval '1 hour' then now() else c.window_start end,
    calls = case when c.window_start < now() - interval '1 hour' then 1 else c.calls + 1 end;
  if (select c.calls from private.push_token_calls c where c.player_id = p_player) > 20 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
  delete from public.push_tokens t where t.token = p_token and t.player_id <> p_player;
  insert into public.push_tokens as t (player_id, token, attacks, merchant, lang, updated_at)
  values (p_player, p_token, p_attacks, coalesce(p_merchant, true), coalesce(p_lang, 'pl'), now())
  on conflict (player_id, token) do update set attacks = excluded.attacks,
    merchant = coalesce(p_merchant, t.merchant), lang = coalesce(p_lang, t.lang), updated_at = excluded.updated_at;
  delete from public.push_tokens t where t.player_id = p_player and t.updated_at < now() - interval '60 days';
  -- MAX_TOKENS = 5
  delete from public.push_tokens t
  where t.player_id = p_player
    and t.token not in (
      select k.token from public.push_tokens k where k.player_id = p_player
      order by k.updated_at desc, k.token limit 5);
end;
$$;
comment on function public.push_token_register(uuid, text, boolean, boolean, text) is
  'Zapis tokenu FCM urządzenia gracza z przełącznikami Ataki i Wóz kupca oraz językiem (#30, #1013, ADR 0169; null: bez zmian). Tylko service_role (Edge Function push_token).';
revoke all on function public.push_token_register(uuid, text, boolean, boolean, text) from public, anon, authenticated;
grant execute on function public.push_token_register(uuid, text, boolean, boolean, text) to service_role;

-- Jak w `*_push_tokens.sql`, z językiem urządzenia.
drop function public.attack_push_claim(uuid, uuid);
create function public.attack_push_claim(p_attacker uuid, p_attack uuid)
returns table (token text, won boolean, percent integer, lang text)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  a public.attacks%rowtype;
begin
  update public.attacks t set push_sent_at = now()
  where t.id = p_attack and t.attacker_id = p_attacker and t.defender_id is not null
    and t.status = 'finished' and t.outcome_applied_at is not null and t.push_sent_at is null
  returning * into a;
  if not found then
    return;
  end if;
  return query
    select k.token, coalesce((a.result ->> 'won')::boolean, false),
      least(greatest(coalesce((a.result ->> 'percent')::integer, 0), 0), 100), k.lang
    from public.push_tokens k
    where k.player_id = a.defender_id and k.attacks
    order by k.updated_at desc, k.token;
end;
$$;
comment on function public.attack_push_claim(uuid, uuid) is
  'Jednorazowo: tokeny FCM obrońcy z językiem i wynik zakończonego ataku do pusha (#30, ADR 0169). Tylko service_role (finish_attack).';
revoke all on function public.attack_push_claim(uuid, uuid) from public, anon, authenticated;
grant execute on function public.attack_push_claim(uuid, uuid) to service_role;

-- Jak w `*_attack_push_sweep.sql`, z językiem urządzenia.
drop function public.attack_push_due(integer);
create function public.attack_push_due(p_limit integer)
returns table (attack_id uuid, token text, won boolean, percent integer, lang text)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
begin
  return query
    with due as (
      select t.id from public.attacks t
      where t.defender_id is not null and t.status = 'finished' and t.push_sent_at is null
        and t.outcome_applied_at is not null and t.outcome_applied_at > now() - interval '6 hours'
      order by t.outcome_applied_at, t.id
      -- PUSH_SWEEP_LIMIT = 100
      limit least(greatest(coalesce(p_limit, 1), 1), 100)
      for update skip locked
    ), marked as (
      update public.attacks t set push_sent_at = now()
      from due where t.id = due.id
      returning t.id, t.defender_id, t.result, t.outcome_applied_at
    )
    select m.id, k.token, coalesce((m.result ->> 'won')::boolean, false),
      least(greatest(coalesce((m.result ->> 'percent')::integer, 0), 0), 100), k.lang
    from marked m
    join public.push_tokens k on k.player_id = m.defender_id and k.attacks
    order by m.outcome_applied_at, m.id, k.updated_at desc, k.token;
end;
$$;
comment on function public.attack_push_due(integer) is
  'Sweep pushy o atakach po wyniku workera (#457, ADR 0029): do 100 ataków na gracza ze skutkami z ostatnich 6 h, jednorazowo, z językiem urządzenia (ADR 0169). Tylko service_role (Edge Function attack_push).';
revoke all on function public.attack_push_due(integer) from public, anon, authenticated;
grant execute on function public.attack_push_due(integer) to service_role;

-- Jak w `*_merchant_visit_repeat_push.sql`, z językiem urządzenia.
drop function public.merchant_push_due(integer);
create function public.merchant_push_due(p_limit integer)
returns table (kind text, token text, visit_ends_at timestamptz, lang text)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_kind text;
  v_visit timestamptz;
  v_ends timestamptz;
  v_last text;
  v_limit integer := least(greatest(coalesce(p_limit, 1), 1), 500);
  v_tokens text[];
begin
  perform private.merchant_roll();
  select d.o_kind, d.o_visit, d.o_ends into v_kind, v_visit, v_ends from private.merchant_push_kind() d;
  if v_kind is null then
    return;
  end if;
  insert into private.merchant_pushes (visit_start, kind) values (v_visit, v_kind) on conflict do nothing;
  -- jedna partia naraz: blokada wiersza wysyłki
  select p.last_token into v_last from private.merchant_pushes p
  where p.visit_start = v_visit and p.kind = v_kind and not p.done for update;
  if not found then
    return;
  end if;
  select array_agg(t.token order by t.token collate "C") into v_tokens from (
    select k.token from public.push_tokens k
    where k.merchant and (v_last is null or k.token collate "C" > v_last collate "C")
    order by k.token collate "C" limit v_limit) t;
  -- po ostatniej partii kursor (token urządzenia) nie zostaje w bazie
  update private.merchant_pushes p set
    last_token = case when coalesce(cardinality(v_tokens), 0) < v_limit then null else v_tokens[cardinality(v_tokens)] end,
    done = coalesce(cardinality(v_tokens), 0) < v_limit
  where p.visit_start = v_visit and p.kind = v_kind;
  -- stare znaczniki (powtarzanie co tydzień) nie rosną bez końca
  delete from private.merchant_pushes p where p.created_at < now() - interval '30 days';
  -- left join: token usunięty w trakcie partii nie skraca odpowiedzi (pusta kończy wysyłkę)
  return query select v_kind, u.token, v_ends, coalesce(k.lang, 'pl')
    from unnest(v_tokens) u (token) left join public.push_tokens k on k.token = u.token;
end;
$$;
comment on function public.merchant_push_due(integer) is
  'Push o wozie kupca (#1013, ADR 0140): następna partia tokenów z włączonym przełącznikiem Wóz kupca do pusha przy przyjeździe albo godzinę przed odjazdem, raz na wizytę, z językiem urządzenia (ADR 0169). Tylko service_role (Edge Function merchant_push).';
revoke all on function public.merchant_push_due(integer) from public, anon, authenticated;
grant execute on function public.merchant_push_due(integer) to service_role;
