-- #457: push o ataku po wyniku workera (ADR 0029).
--
-- Dotąd push wysyłała tylko Edge Function `finish_attack` (ADR 0012), a `attack_push_claim` wymaga, żeby wołał
-- atakujący. Porzucony atak rozstrzygany przez worker (ADR 0018) nigdy więc nie dawał pusha, a atak w enforce
-- dawał go dopiero przy odpytaniu przez atakującego (ADR 0023).
--
-- Teraz `pg_cron` co minutę woła `private.attack_push_tick()`, który przez `pg_net` wywołuje Edge Function
-- `attack_push` z sekretem z Vault. Edge Function woła `public.attack_push_due` (tylko service_role, jak `attack_push_claim`):
-- ataki na gracza zakończone ze skutkami w ostatnich 6 h i bez pusha, najstarsze pierwsze, najwyżej 100.
-- `push_sent_at` łączy obie ścieżki, więc na atak idzie jeden push, kto pierwszy ten wysyła.
--
-- Sekrety ustawia właścicielka (nie ma ich w repo): w Vault `project_url` (https://<ref>.supabase.co)
-- i `push_cron_secret`, a w Edge Functions ten sam sekret jako `PUSH_CRON_SECRET`. Bez nich tick nic nie wysyła.

-- pg_net jest na każdym projekcie Supabase; w CI (czysty Postgres) go nie ma i tick o tym mówi
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_net') then
    create extension if not exists pg_net with schema extensions;
  end if;
end;
$$;

-- sweep co minutę przegląda tylko ataki na gracza bez pusha
create index if not exists attacks_push_due on public.attacks (outcome_applied_at)
  where push_sent_at is null and defender_id is not null;

-- Jednorazowo: odbiorcy pushy o atakach z wynikiem i bez pusha. Oznacza do p_limit ataków (1–100)
-- jako powiadomione i oddaje tokeny ich obrońców z włączonymi Atakami, wynik (`won` z perspektywy
-- atakującego) i procent. Atak, którego obrońca nie ma tokenów, też jest oznaczany.
create function public.attack_push_due(p_limit integer)
returns table (attack_id uuid, token text, won boolean, percent integer)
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
      least(greatest(coalesce((m.result ->> 'percent')::integer, 0), 0), 100)
    from marked m
    join public.push_tokens k on k.player_id = m.defender_id and k.attacks
    order by m.outcome_applied_at, m.id, k.updated_at desc, k.token;
end;
$$;
comment on function public.attack_push_due(integer) is
  'Sweep pushy o atakach po wyniku workera (#457, ADR 0029): do 100 ataków na gracza ze skutkami z ostatnich 6 h, jednorazowo. Tylko service_role (Edge Function attack_push).';
revoke all on function public.attack_push_due(integer) from public, anon, authenticated;
grant execute on function public.attack_push_due(integer) to service_role;

-- Wywołanie Edge Function `attack_push` z crona. Zwraca, co zrobił: `no_pg_net`, `no_secret` albo `queued`.
-- Odpowiedzi pg_net nie czytamy: wynik wysyłki zna tylko Edge Function (bez tokenów w logach).
create function private.attack_push_tick()
returns text
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_url text;
  v_secret text;
begin
  if to_regproc('net.http_post') is null then
    return 'no_pg_net';
  end if;
  if to_regclass('vault.decrypted_secrets') is null then
    return 'no_secret';
  end if;
  execute $q$select max(s.decrypted_secret) filter (where s.name = 'project_url'),
      max(s.decrypted_secret) filter (where s.name = 'push_cron_secret')
    from vault.decrypted_secrets s where s.name in ('project_url', 'push_cron_secret')$q$
    into v_url, v_secret;
  if coalesce(v_url, '') !~ '^https://' or coalesce(v_secret, '') = '' then
    return 'no_secret';
  end if;
  execute $q$select net.http_post(url := $1, body := '{}'::jsonb,
      headers := jsonb_build_object('Content-Type', 'application/json', 'X-Push-Secret', $2),
      timeout_milliseconds := 10000)$q$
    using rtrim(v_url, '/') || '/functions/v1/attack_push', v_secret;
  return 'queued';
end;
$$;
comment on function private.attack_push_tick() is
  'Cron (#457, ADR 0029): co minutę woła Edge Function attack_push przez pg_net z sekretem z Vault. Tylko właściciel (pg_cron).';
revoke all on function private.attack_push_tick() from public, anon, authenticated, service_role;

-- Harmonogram: co minutę. Nazwa zadania w pg_cron jest unikalna, więc najpierw usuwamy poprzednie.
create extension if not exists pg_cron with schema pg_catalog;
select cron.unschedule(jobid) from cron.job where jobname = 'attack_push';
select cron.schedule('attack_push', '* * * * *', 'select private.attack_push_tick()');
