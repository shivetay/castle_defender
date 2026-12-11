-- #1013: wóz kupca: zapis wizyty z panelu admina, powtarzanie i push o przyjeździe (ADR 0139, wizyta z ADR 0120).
--
-- 1. Zapis wizyty. Panel admina wołał `update(...).select("key")` na `public.feature_flags`, a PostgREST robi przy
--    tym `RETURNING feature_flags.*`. Kolumn `id` i `updated_by` nikt poza serwerem nie czyta (`*_feature_flags.sql`),
--    więc zapis padał na grancie (42501, `permission denied for table feature_flags`), a panel pokazywał „RLS”.
--    Teraz panel woła `public.set_merchant_visit` (security invoker: zapis grantami i RLS admina, jak dotąd, a funkcja
--    sama sprawdza `public.is_admin()`, okno i powtarzanie). Grantów tabeli nie poszerzamy: uuid admina dalej nie
--    wychodzi do gracza. Serię z przeszłym oknem przesuwa najbliższy tick crona (do minuty).
-- 2. Powtarzanie: brak (`none`), co tydzień (`week`), co miesiąc (`month`). Trzymane w `metadata` flagi
--    (`repeat` i `anchor`, czyli pierwszy przyjazd). Wizyta trwa tyle, ile pierwsze okno, i jest krótsza niż okres
--    (tydzień: < 7 dni, miesiąc: < 28 dni), więc wizyty na siebie nie zachodzą. Po odjeździe cron przesuwa okno
--    flagi na następną wizytę liczoną od `anchor` w czasie polskim (miesiąc: ten sam dzień miesiąca, 31. →
--    ostatni dzień krótszego miesiąca, bez przesuwania się kolejnych). Gra, `merchant_catalog`, `claim_offer`
--    i „raz na wizytę” (od `starts_at`) działają bez zmian, także w starszym kliencie.
-- 3. Push: dwa na wizytę, każdy raz na wizytę (także powtórzoną): przy przyjeździe (`arrive`, do 1 h po przyjeździe)
--    i godzinę przed odjazdem (`leave`, tylko gdy wizyta trwa dłużej niż godzinę). Odbiorcy: urządzenia
--    z włączonym przełącznikiem „Wóz kupca” w Ustawieniach (`push_tokens.merchant`, domyślnie włączony; dotychczasowe
--    urządzenia biorą wartość z Ataków). Starszy klient nie wysyła przełącznika: jego zapis tokenu go nie zmienia.
--    Wysyłka jak push o atakach
--    (ADR 0029): `pg_cron` co minutę → `private.merchant_tick()` → `pg_net` → Edge Function `merchant_push`
--    z sekretem `push_cron_secret` z Vault → `public.merchant_push_due` (tylko service_role) partiami po tokenie.
--    Tick woła Edge Function tylko, gdy jakiś push czeka.
--
-- Dane gracza: jedno pole urządzenia, `push_tokens.merchant` (przełącznik, kasuje się z tokenem i kontem). `private.merchant_pushes` trzyma tylko początek wizyty, rodzaj pusha i ostatni
-- wysłany token partii (kursor tylko w trakcie wysyłki: po ostatniej partii wraca do null; wiersze znikają po 30 dniach).
-- pgTAP: `supabase/tests/database/merchant_visit_repeat_test.sql`.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`, zakładka Wóz): `rpc('set_merchant_visit', {p_starts, p_ends,
-- p_enabled, p_repeat})`, błędy `forbidden` (42501), `bad_window`, `bad_repeat`, `visit_too_long` (P0001); panel
-- czyta `metadata.repeat`. Migrację wgrywa się PRZED wydaniem panelu.
-- ---------------------------------------------------------------------------------------------

-- ---------------------------------------------------------------------------------------------
-- Powtarzanie
-- ---------------------------------------------------------------------------------------------

-- Początek pierwszej wizyty z serii (od `p_anchor`, krok tydzień albo miesiąc w czasie polskim), która jeszcze się
-- nie skończyła w chwili `p_at` (koniec = początek + `p_length`, włącznie). Przed `p_anchor`: `p_anchor`.
create function private.merchant_next(p_anchor timestamptz, p_length interval, p_repeat text, p_at timestamptz)
returns timestamptz
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_local timestamp := p_anchor at time zone 'Europe/Warsaw';
  v_step interval := case p_repeat when 'week' then interval '7 days' when 'month' then interval '1 month' end;
  v_n integer;
  v_start timestamptz;
begin
  if v_step is null or p_length is null or p_at is null then
    return null;
  end if;
  -- przybliżenie, potem dokładnie w obie strony (miesiące mają różną długość, czas letni przesuwa godzinę UTC)
  v_n := greatest(floor(extract(epoch from (p_at - p_length - p_anchor))
    / extract(epoch from case p_repeat when 'week' then interval '7 days' else interval '30 days' end))::integer, 0);
  loop
    v_start := (v_local + v_n * v_step) at time zone 'Europe/Warsaw';
    exit when v_start + p_length >= p_at;
    v_n := v_n + 1;
  end loop;
  while v_n > 0 and ((v_local + (v_n - 1) * v_step) at time zone 'Europe/Warsaw') + p_length >= p_at loop
    v_n := v_n - 1;
  end loop;
  return (v_local + v_n * v_step) at time zone 'Europe/Warsaw';
end;
$$;
revoke all on function private.merchant_next(timestamptz, interval, text, timestamptz) from public, anon, authenticated;

-- Po odjeździe wizyty z powtarzaniem przesuwa okno flagi na następną wizytę (długość bez zmian). Także przy
-- wyłączonej wizycie, żeby po włączeniu seria szła dalej. Zły `anchor` w metadata (ręczny zapis) liczy się jak
-- obecny przyjazd.
create function private.merchant_roll()
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  f public.feature_flags%rowtype;
  v_anchor timestamptz;
  v_start timestamptz;
begin
  select * into f from public.feature_flags where key = 'offer.merchant_wagon' for update;
  if not found or f.starts_at is null or f.ends_at is null or f.ends_at >= now()
      or coalesce(f.metadata ->> 'repeat', 'none') not in ('week', 'month') then
    return;
  end if;
  begin
    v_anchor := least((f.metadata ->> 'anchor')::timestamptz, f.starts_at);
  exception when others then
    v_anchor := null;
  end;
  v_start := private.merchant_next(coalesce(v_anchor, f.starts_at), f.ends_at - f.starts_at, f.metadata ->> 'repeat',
    now());
  update public.feature_flags set starts_at = v_start, ends_at = v_start + (f.ends_at - f.starts_at)
  where key = 'offer.merchant_wagon';
end;
$$;
revoke all on function private.merchant_roll() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Zapis wizyty z panelu admina
-- ---------------------------------------------------------------------------------------------

create function public.set_merchant_visit(p_starts timestamptz, p_ends timestamptz, p_enabled boolean, p_repeat text)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_starts is null or p_ends is null or p_enabled is null or p_ends <= p_starts then
    raise exception 'bad_window' using errcode = 'P0001';
  end if;
  if coalesce(p_repeat, '') not in ('none', 'week', 'month') then
    raise exception 'bad_repeat' using errcode = 'P0001';
  end if;
  -- wizyty z serii nie zachodzą na siebie (najkrótszy miesiąc ma 28 dni)
  if (p_repeat = 'week' and p_ends - p_starts >= interval '7 days')
      or (p_repeat = 'month' and p_ends - p_starts >= interval '28 days') then
    raise exception 'visit_too_long' using errcode = 'P0001';
  end if;
  insert into public.feature_flags as f (key, kind, label, description, enabled, starts_at, ends_at, metadata)
  values ('offer.merchant_wagon', 'offer', 'Wóz kupca',
    'Wizyta wozu kupca w Targu (#268, #1013). Okno i powtarzanie ustawia zakładka Wóz.', p_enabled, p_starts, p_ends,
    case when p_repeat = 'none' then '{}'::jsonb
      else jsonb_build_object('repeat', p_repeat, 'anchor', p_starts) end)
  on conflict (key) do update set enabled = excluded.enabled, starts_at = excluded.starts_at,
    ends_at = excluded.ends_at, metadata = (f.metadata - 'repeat' - 'anchor') || excluded.metadata;
  -- seria ustawiona z przeszłym oknem: następną wizytę wskaże najbliższy tick crona (private.merchant_roll)
end;
$$;
comment on function public.set_merchant_visit(timestamptz, timestamptz, boolean, text) is
  'Wizyta wozu kupca z panelu admina (#1013, ADR 0139): okno, włączenie i powtarzanie (none, week, month) flagi offer.merchant_wagon. Tylko admin (forbidden), błędy bad_window, bad_repeat, visit_too_long.';
revoke all on function public.set_merchant_visit(timestamptz, timestamptz, boolean, text) from public, anon, authenticated;
grant execute on function public.set_merchant_visit(timestamptz, timestamptz, boolean, text) to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Push
-- ---------------------------------------------------------------------------------------------

-- Przełącznik „Wóz kupca” urządzenia, obok „Ataki”. Dotychczasowe urządzenia: jak Ataki (gracz, który wyłączył
-- powiadomienia o atakach, nie dostaje nagle nowych).
alter table public.push_tokens add column merchant boolean not null default true;
comment on column public.push_tokens.merchant is 'Przełącznik „Wóz kupca” na tym urządzeniu (#1013).';
update public.push_tokens set merchant = attacks;

-- Jak w `*_push_tokens.sql`, z przełącznikiem wozu: null (starszy klient) zostawia zapisany, nowy token: włączony.
drop function public.push_token_register(uuid, text, boolean);
create function public.push_token_register(p_player uuid, p_token text, p_attacks boolean,
  p_merchant boolean default null)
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
  insert into public.push_tokens as t (player_id, token, attacks, merchant, updated_at)
  values (p_player, p_token, p_attacks, coalesce(p_merchant, true), now())
  on conflict (player_id, token) do update set attacks = excluded.attacks,
    merchant = coalesce(p_merchant, t.merchant), updated_at = excluded.updated_at;
  delete from public.push_tokens t where t.player_id = p_player and t.updated_at < now() - interval '60 days';
  -- MAX_TOKENS = 5
  delete from public.push_tokens t
  where t.player_id = p_player
    and t.token not in (
      select k.token from public.push_tokens k where k.player_id = p_player
      order by k.updated_at desc, k.token limit 5);
end;
$$;
comment on function public.push_token_register(uuid, text, boolean, boolean) is
  'Zapis tokenu FCM urządzenia gracza z przełącznikami Ataki i Wóz kupca (#30, #1013; null: wóz bez zmian). Tylko service_role (Edge Function push_token).';
revoke all on function public.push_token_register(uuid, text, boolean, boolean) from public, anon, authenticated;
grant execute on function public.push_token_register(uuid, text, boolean, boolean) to service_role;

-- Wysyłka pusha danej wizyty: kursor partii (ostatni wysłany token) i znacznik końca.
create table private.merchant_pushes (
  visit_start timestamptz not null,
  kind text not null check (kind in ('arrive', 'leave')),
  last_token text,
  done boolean not null default false,
  created_at timestamptz not null default now(),
  primary key (visit_start, kind)
);
comment on table private.merchant_pushes is
  'Pushe o wozie kupca (#1013): który push której wizyty wyszedł, kursor partii po tokenie. Tylko serwer.';
alter table private.merchant_pushes enable row level security;
revoke all on private.merchant_pushes from public, anon, authenticated;
grant select, insert, update, delete on private.merchant_pushes to service_role;

-- Rodzaj pusha, który teraz czeka (`arrive` przed `leave`), początek i koniec wizyty; null, gdy nic nie czeka.
create function private.merchant_push_kind(out o_kind text, out o_visit timestamptz, out o_ends timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select k.kind, f.starts_at, f.ends_at
  from public.feature_flags f
  cross join lateral (values (1, 'arrive'), (2, 'leave')) k (ord, kind)
  where f.key = 'offer.merchant_wagon' and f.enabled and f.starts_at is not null and f.ends_at is not null
    and now() between f.starts_at and f.ends_at
    and case k.kind
      when 'arrive' then now() <= f.starts_at + interval '1 hour'
      else f.ends_at - interval '1 hour' > f.starts_at and now() >= f.ends_at - interval '1 hour' end
    and not exists (select 1 from private.merchant_pushes p
      where p.visit_start = f.starts_at and p.kind = k.kind and p.done)
  order by k.ord
  limit 1
$$;
revoke all on function private.merchant_push_kind() from public, anon, authenticated;
grant execute on function private.merchant_push_kind() to service_role;
grant execute on function private.merchant_roll() to service_role;

-- Jednorazowo: następna partia (1–500) tokenów z włączonym Wozem kupca do czekającego pusha, z rodzajem i końcem
-- wizyty. Pusta odpowiedź: nic nie czeka albo partie się skończyły (wtedy push oznaczony jako wysłany).
create function public.merchant_push_due(p_limit integer)
returns table (kind text, token text, visit_ends_at timestamptz)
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
  return query select v_kind, u.token, v_ends from unnest(v_tokens) u (token);
end;
$$;
comment on function public.merchant_push_due(integer) is
  'Push o wozie kupca (#1013, ADR 0139): następna partia tokenów z włączonym przełącznikiem Wóz kupca do pusha przy przyjeździe albo godzinę przed odjazdem, raz na wizytę. Tylko service_role (Edge Function merchant_push).';
revoke all on function public.merchant_push_due(integer) from public, anon, authenticated;
grant execute on function public.merchant_push_due(integer) to service_role;

-- Cron co minutę: przesuwa wizytę z powtarzaniem i, gdy push czeka, woła Edge Function `merchant_push` przez pg_net
-- z sekretem z Vault (jak `private.attack_push_tick`). Zwraca `idle`, `no_pg_net`, `no_secret` albo `queued`.
create function private.merchant_tick()
returns text
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_kind text;
  v_url text;
  v_secret text;
begin
  perform private.merchant_roll();
  select d.o_kind into v_kind from private.merchant_push_kind() d;
  if v_kind is null then
    return 'idle';
  end if;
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
    using rtrim(v_url, '/') || '/functions/v1/merchant_push', v_secret;
  return 'queued';
end;
$$;
comment on function private.merchant_tick() is
  'Cron (#1013, ADR 0139): co minutę przesuwa wizytę wozu z powtarzaniem i woła Edge Function merchant_push, gdy push czeka. Tylko właściciel (pg_cron).';
revoke all on function private.merchant_tick() from public, anon, authenticated, service_role;

create extension if not exists pg_cron with schema pg_catalog;
select cron.unschedule(jobid) from cron.job where jobname = 'merchant_wagon';
select cron.schedule('merchant_wagon', '* * * * *', 'select private.merchant_tick()');
