-- #411 (i serwerowa część #422): poczta władcy, czyli wiadomości i nagrody od twórców (ADR 0024).
--
-- Kanał jest jednokierunkowy: admin (panel `castle_defender_admin`, ten sam projekt Supabase) wysyła, gracz czyta
-- i odbiera nagrodę, nie odpisuje. Schemat, RLS i testy są w repo gry; panel to tylko UI. Ten schemat i Edge
-- Function `admin_mail` są KONTRAKTEM z panelem.
--
-- Tabela `public.mail_messages`: jeden wiersz na odbiorcę. Wysyłka do kilku graczy albo do wszystkich rozpisuje
-- się na wiersze z tym samym `batch_id` (fan-out). Tytuł 1–24 znaki, treść 1–240 znaków, bez znaków sterujących.
-- Nagroda `reward` to 4 liczby w kolejności EconomyConfig.Res (drewno, kamień, żywność, złoto) albo null:
-- MAIL_RES_MAX = 5000, MAIL_GOLD_MAX = 500, co najmniej jedna większa od 0. Wiadomość wygasa (`expires_at`)
-- domyślnie po 30 dniach, najpóźniej po 365; wygasłej albo wycofanej (`archived_at`) gracz nie widzi i nie odbiera.
--
-- Uprawnienia:
-- - gracz (authenticated, także konto anonimowe) czyta tylko swoje widoczne wiadomości, bez `sent_by` (uuid
--   admina), `recipient_id` i `batch_id`; zmienia tylko `read_at` swoich wiadomości (wyzwalacz ustawia czas serwera i nie
--   pozwala cofnąć odczytu). Nie dodaje, nie usuwa i nie odbiera nagrody sam;
-- - odbiór idzie przez Edge Function `mail_claim` i `public.claim_mail` (tylko service_role, id gracza z tokenu);
-- - wysyłka, wyszukiwanie graczy, lista wysyłek i wycofanie idą przez Edge Function `admin_mail`, która sprawdza
--   `app_metadata.role = 'admin'` w tokenie z Supabase Auth, i funkcje `public.mail_*` (tylko service_role).
--   Admin nie dostaje przez REST odczytu cudzych zamków ani poczty;
-- - anon nie ma dostępu.
--
-- Limity wysyłki: lista najwyżej MAIL_LIST_MAX = 50 odbiorców (albo wszyscy z zamkiem), najwyżej
-- MAIL_REWARD_DAILY = 20 wiadomości z nagrodą na odbiorcę w ciągu doby; odbiorców ponad limit, bez konta albo
-- bez zamku wysyłka pomija i podaje ich liczbę. Gra pokazuje MAIL_INBOX_MAX = 30 najnowszych.
--
-- Odbiór (`public.claim_mail`): wiadomość własna, z nagrodą, nieodebrana, widoczna. Blokada wiersza gracza
-- szereguje odbiory, więc drugi odbiór tej samej wiadomości kończy się `already_claimed`. Drewno, kamień
-- i żywność muszą się zmieścić w magazynie razem z łupem czekającym, inaczej cały odbiór kończy się `storage_full`.
-- Nagroda trafia do `castle_loot_pending` (jak sklep, #408), a złoto z poczty wlicza się do
-- `private.ruler_gold_left`.
--
-- Dane gracza: wiadomości do gracza (tytuł, treść, nagroda, czasy). Kasują się z kontem (on delete cascade przez
-- `public.players`). Liczby pilnuje test gry (`tests/test_mail.gd`) po znacznikach w komentarzach, a pgTAP
-- `supabase/tests/database/mail_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Tabela
-- ---------------------------------------------------------------------------------------------

create table public.mail_messages (
  id bigint generated always as identity primary key,
  recipient_id uuid not null references public.players (id) on delete cascade,
  batch_id uuid not null,
  title text not null check (char_length(title) between 1 and 24 and title !~ '[[:cntrl:]]'),
  body text not null check (char_length(body) between 1 and 240 and body !~ '[[:cntrl:]]'),
  -- EconomyConfig.Res: drewno, kamień, żywność, złoto; MAIL_RES_MAX = 5000, MAIL_GOLD_MAX = 500
  reward integer[] check (reward is null or (array_ndims(reward) = 1 and array_lower(reward, 1) = 1
    and array_length(reward, 1) = 4 and array_position(reward, null) is null
    and reward[1] between 0 and 5000 and reward[2] between 0 and 5000 and reward[3] between 0 and 5000
    and reward[4] between 0 and 500 and reward[1] + reward[2] + reward[3] + reward[4] > 0)),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  read_at timestamptz,
  claimed_at timestamptz,
  archived_at timestamptz,
  sent_by uuid references auth.users (id) on delete set null,
  constraint mail_messages_expiry check (expires_at > created_at and expires_at <= created_at + interval '365 days'),
  constraint mail_messages_claim check (claimed_at is null or reward is not null)
);
comment on table public.mail_messages is
  'Poczta władcy (#411, ADR 0024): wiadomość i opcjonalna nagroda od admina, wiersz na odbiorcę. Gracz czyta swoje i zmienia tylko read_at; resztę pisze serwer.';

create index mail_messages_recipient_idx on public.mail_messages (recipient_id, created_at desc);
create index mail_messages_batch_idx on public.mail_messages (batch_id);
create index mail_messages_sent_by_idx on public.mail_messages (sent_by);

-- ---------------------------------------------------------------------------------------------
-- Wyzwalacz: odczyt na czasie serwera, bez cofania
-- ---------------------------------------------------------------------------------------------

create function private.mail_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.read_at is not null then
    new.read_at := old.read_at;
  elsif new.read_at is not null then
    new.read_at := now();
  end if;
  return new;
end;
$$;

revoke all on function private.mail_touch() from public, anon, authenticated;

create trigger mail_messages_touch before update on public.mail_messages
  for each row execute function private.mail_touch();

-- ---------------------------------------------------------------------------------------------
-- RLS i uprawnienia
-- ---------------------------------------------------------------------------------------------

alter table public.mail_messages enable row level security;

revoke all on public.mail_messages from public, anon, authenticated, service_role;

-- gracz: SELECT kolumnowy bez `sent_by`, `recipient_id`, `batch_id` i `archived_at`, UPDATE tylko `read_at`
grant select (id, title, body, reward, created_at, expires_at, read_at, claimed_at)
  on public.mail_messages to authenticated;
grant update (read_at) on public.mail_messages to authenticated;
-- serwer (funkcje `mail_*` i `claim_mail` jako service_role)
grant select, insert, update on public.mail_messages to service_role;

create policy "mail_messages: gracz czyta własne widoczne" on public.mail_messages
  for select to authenticated
  using ((select auth.uid()) = recipient_id and archived_at is null and expires_at > now());
create policy "mail_messages: gracz oznacza własne jako przeczytane" on public.mail_messages
  for update to authenticated
  using ((select auth.uid()) = recipient_id and archived_at is null and expires_at > now())
  with check ((select auth.uid()) = recipient_id);

-- ---------------------------------------------------------------------------------------------
-- Gracz (REST: POST /rest/v1/rpc/mail_inbox, /rest/v1/rpc/mail_mark_read)
-- ---------------------------------------------------------------------------------------------

-- MAIL_INBOX_MAX = 30 najnowszych widocznych wiadomości gracza z czasem serwera. SECURITY INVOKER: RLS przepuszcza
-- tylko własne, niewygasłe i niewycofane.
create function public.mail_inbox()
returns table (
  id bigint,
  title text,
  body text,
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
  select m.id, m.title, m.body, m.reward, m.created_at, m.expires_at, m.read_at, m.claimed_at, now()
  from public.mail_messages m
  order by m.created_at desc, m.id desc
  limit 30
$$;

comment on function public.mail_inbox() is
  'Poczta władcy (#411): 30 najnowszych widocznych wiadomości gracza z czasem serwera.';
revoke all on function public.mail_inbox() from public, anon, authenticated;
grant execute on function public.mail_inbox() to authenticated;

-- Oznacza własną wiadomość jako przeczytaną (czas ustawia wyzwalacz). Zwraca true, gdy wiadomość jest widoczna.
create function public.mail_mark_read(p_id bigint)
returns boolean
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  -- RLS ogranicza zmianę do własnych widocznych wiadomości (gracz nie czyta kolumny recipient_id)
  update public.mail_messages set read_at = now()
  where id = p_id and read_at is null;
  return exists (select 1 from public.mail_messages m where m.id = p_id);
end;
$$;

comment on function public.mail_mark_read(bigint) is
  'Poczta władcy (#411): oznacza własną widoczną wiadomość jako przeczytaną (czas serwera).';
revoke all on function public.mail_mark_read(bigint) from public, anon, authenticated;
grant execute on function public.mail_mark_read(bigint) to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odbiór nagrody (Edge Function `mail_claim`, rola service_role; id gracza wyłącznie z tokenu)
-- ---------------------------------------------------------------------------------------------

create function public.claim_mail(p_player uuid, p_message bigint)
returns table (
  message_id bigint,
  reward integer[],
  claimed_at timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  m public.mail_messages%rowtype;
  v_castle jsonb;
  v_cap bigint;
  v_have bigint;
  v_at timestamptz := now();
begin
  -- jeden odbiór naraz na gracza: blokada wiersza gracza (jak claim_offer)
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select c.data into v_castle from public.castles c where c.player_id = p_player;
  if v_castle is null then
    raise exception 'no_castle' using errcode = 'P0001';
  end if;
  select t.* into m from public.mail_messages t
  where t.id = p_message and t.recipient_id = p_player and t.archived_at is null and t.expires_at > v_at
  for update;
  if not found then
    raise exception 'mail_unavailable' using errcode = 'P0001';
  end if;
  if m.reward is null then
    raise exception 'no_reward' using errcode = 'P0001';
  end if;
  if m.claimed_at is not null then
    raise exception 'already_claimed' using errcode = 'P0001';
  end if;
  -- magazyn: drewno, kamień i żywność razem z łupem czekającym; złoto nie ma magazynu
  v_castle := private.castle_with_pending(p_player, v_castle);
  v_cap := private.castle_capacity(v_castle);
  for i in 1..3 loop
    if m.reward[i] > 0 then
      v_have := private.json_int(v_castle -> 'economy' -> 'amounts' -> (i - 1), 0, 10000000);
      if v_have is null or v_have + m.reward[i] > v_cap then
        raise exception 'storage_full' using errcode = 'P0001';
      end if;
    end if;
  end loop;
  update public.mail_messages t set claimed_at = v_at, read_at = v_at where t.id = m.id;
  perform private.add_loot_pending(p_player, m.reward::bigint[]);
  return query select m.id, m.reward, v_at;
end;
$$;

comment on function public.claim_mail(uuid, bigint) is
  'Odbiór nagrody z poczty (#411): własna, widoczna, nieodebrana (already_claimed), magazyn (storage_full); nagroda do castle_loot_pending. Tylko dla service_role (Edge Function mail_claim).';
revoke all on function public.claim_mail(uuid, bigint) from public, anon, authenticated;
grant execute on function public.claim_mail(uuid, bigint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Admin (Edge Function `admin_mail` po sprawdzeniu roli admina, rola service_role)
-- ---------------------------------------------------------------------------------------------

-- Gracze po fragmencie nicku (2–20 znaków, bez rozróżniania wielkości liter, znaki % i _ dosłownie) albo po
-- pełnym uuid; najwyżej 20 wyników, najpierw gracze z zamkiem i ostatnio założeni.
create function public.mail_find_players(p_query text)
returns table (
  id uuid,
  nickname text,
  age smallint,
  rating integer,
  created_at timestamptz,
  has_castle boolean
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_q text := btrim(coalesce(p_query, ''));
begin
  if char_length(v_q) < 2 or char_length(v_q) > 36 then
    raise exception 'bad_query' using errcode = 'P0001';
  end if;
  return query
  select p.id, p.nickname, p.age, p.rating, p.created_at,
    exists (select 1 from public.castles c where c.player_id = p.id)
  from public.players p
  where p.id::text = lower(v_q)
    or (char_length(v_q) <= 20
      and p.nickname ilike '%' || replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_') || '%')
  order by 6 desc, p.created_at desc
  limit 20;
end;
$$;

comment on function public.mail_find_players(text) is
  'Poczta władcy (#411): wyszukiwanie odbiorców po nicku albo uuid dla panelu admina. Tylko service_role (Edge Function admin_mail).';
revoke all on function public.mail_find_players(text) from public, anon, authenticated;
grant execute on function public.mail_find_players(text) to service_role;

-- Wysyłka: `p_all` = wszyscy gracze z zamkiem w chwili wysyłki, inaczej lista `p_recipients` (1..50 uuid).
-- Pomija odbiorców bez zamku i, przy nagrodzie, tych z MAIL_REWARD_DAILY = 20 wiadomościami z nagrodą w ciągu
-- doby. Zwraca id wysyłki, liczbę dostarczonych i pominiętych.
create function public.mail_send(p_admin uuid, p_all boolean, p_recipients uuid[], p_title text, p_body text,
  p_reward integer[], p_days integer)
returns table (
  batch_id uuid,
  delivered integer,
  skipped integer
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_batch uuid := gen_random_uuid();
  v_at timestamptz := now();
  v_targets uuid[];
  v_wanted integer;
  v_done integer;
begin
  if p_admin is null then
    raise exception 'not_admin' using errcode = 'P0001';
  end if;
  if p_days is null or p_days < 1 or p_days > 365 then
    raise exception 'bad_expiry' using errcode = 'P0001';
  end if;
  if coalesce(p_all, false) then
    select array_agg(c.player_id) into v_targets from public.castles c;
    v_targets := coalesce(v_targets, '{}');
  else
    if p_recipients is null or cardinality(p_recipients) < 1 or cardinality(p_recipients) > 50
        or array_position(p_recipients, null) is not null then
      raise exception 'bad_recipients' using errcode = 'P0001';
    end if;
    select array_agg(distinct r) into v_targets from unnest(p_recipients) r;
  end if;
  v_wanted := cardinality(v_targets);
  -- treść i nagrodę sprawdzają CHECK-i tabeli (błąd 23514 przy złej wartości)
  insert into public.mail_messages (recipient_id, batch_id, title, body, reward, created_at, expires_at, sent_by)
  select c.player_id, v_batch, p_title, p_body, p_reward, v_at, v_at + make_interval(days => p_days), p_admin
  from public.castles c
  where c.player_id = any (v_targets)
    and (p_reward is null or (select count(*) from public.mail_messages d
      where d.recipient_id = c.player_id and d.reward is not null and d.created_at > v_at - interval '1 day') < 20);
  get diagnostics v_done = row_count;
  return query select v_batch, v_done, v_wanted - v_done;
end;
$$;

comment on function public.mail_send(uuid, boolean, uuid[], text, text, integer[], integer) is
  'Poczta władcy (#411, #422): wysyłka do listy (do 50) albo do wszystkich z zamkiem, limit 20 nagród na dobę. Tylko service_role (Edge Function admin_mail).';
revoke all on function public.mail_send(uuid, boolean, uuid[], text, text, integer[], integer)
  from public, anon, authenticated;
grant execute on function public.mail_send(uuid, boolean, uuid[], text, text, integer[], integer) to service_role;

-- Ostatnie wysyłki (najwyżej 50) z liczbą odbiorców, przeczytanych i odebranych, dla listy w panelu.
create function public.mail_batches()
returns table (
  batch_id uuid,
  title text,
  body text,
  reward integer[],
  created_at timestamptz,
  expires_at timestamptz,
  archived_at timestamptz,
  recipients integer,
  read integer,
  claimed integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  select m.batch_id, min(m.title), min(m.body), min(m.reward), min(m.created_at), min(m.expires_at),
    min(m.archived_at), count(*)::integer, count(m.read_at)::integer, count(m.claimed_at)::integer
  from public.mail_messages m
  group by m.batch_id
  order by min(m.created_at) desc
  limit 50
$$;

comment on function public.mail_batches() is
  'Poczta władcy (#411): ostatnie wysyłki dla panelu admina. Tylko service_role (Edge Function admin_mail).';
revoke all on function public.mail_batches() from public, anon, authenticated;
grant execute on function public.mail_batches() to service_role;

-- Wycofanie wysyłki: wiadomości znikają z poczty graczy, nieodebranych nagród nie da się już odebrać
-- (odebrane zostają w zamku). Zwraca liczbę wycofanych wiadomości.
create function public.mail_archive(p_batch uuid)
returns integer
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_n integer;
begin
  update public.mail_messages set archived_at = now() where batch_id = p_batch and archived_at is null;
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

comment on function public.mail_archive(uuid) is
  'Poczta władcy (#411): wycofuje wysyłkę. Tylko service_role (Edge Function admin_mail).';
revoke all on function public.mail_archive(uuid) from public, anon, authenticated;
grant execute on function public.mail_archive(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Złoto z poczty w budżecie złota (jak sklep w `*_shop.sql`)
-- ---------------------------------------------------------------------------------------------

-- Złoto, które gracz mógł jeszcze wydać według serwera: start (50) + fale PvE (125) + łupy z zakończonych
-- ataków + złoto ze sklepu (#408) + złoto odebrane z poczty (#411), minus generałowie z `p_generals` i `p_paid`
-- płatnych zmian perka.
create or replace function private.ruler_gold_left(p_player uuid, p_generals jsonb, p_paid integer)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select 50 + 125
    + coalesce((select sum(coalesce(a.loot[4], 0)) from public.attacks a
        where a.attacker_id = p_player and a.status = 'finished'), 0)
    + coalesce((select sum(c.amount) from public.shop_claims c
        where c.player_id = p_player and c.resource = 3), 0)
    + coalesce((select sum(m.reward[4]) from public.mail_messages m
        where m.recipient_id = p_player and m.claimed_at is not null), 0)
    - coalesce((select sum(50
          + case when private.json_int(g -> 'level', 1, 3) >= 2 then 80 else 0 end
          + case when private.json_int(g -> 'level', 1, 3) >= 3 then 150 else 0 end)
        from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
          then p_generals -> 'roster' else '[]'::jsonb end) g), 0)
    - 50 * coalesce(p_paid, 0)
$$;

revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;
