-- Testy motywów sezonowych z panelu admina (#729, ADR 0143, migracje `*_theme_flags.sql` i `*_theme_icon.sql`),
-- uruchamiane przez `supabase test db`. Kryteria: wiersz zimy jest i jest wyłączony; admin zapisuje dobre ustawienia
-- motywu, także przełącznik ikony `icon` (ADR 0155); zły
-- `metadata` (typ przełącznika, za długi baner, znak sterujący, obcy klucz, nie obiekt) i rodzaj inny niż `event`
-- dają `bad_theme_metadata`; inne flagi wyzwalacz przepuszcza; gracz nie zmienia motywu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000729f1'),  -- admin
  ('00000000-0000-0000-0000-0000000729a2');  -- gracz

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000729f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000729a2", "role": "authenticated"}', true)
$$;

select ok((select not enabled and kind = 'event' from public.feature_flags where key = 'event.theme.winter'),
  'wiersz zimy jest i jest wyłączony');

-- ---- admin ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$update public.feature_flags set enabled = true, starts_at = now(), ends_at = now() + interval '30 days',
    metadata = '{"title": true, "terrain": true, "buildings": false, "snowfall": true, "festive": true,
      "banner_pl": "Wesołych Świąt!", "banner_en": "Merry Christmas!"}'::jsonb
    where key = 'event.theme.winter'$$, 'admin zapisuje ustawienia motywu');
select lives_ok($$update public.feature_flags set metadata = '{"icon": false}'::jsonb where key = 'event.theme.winter'$$,
  'przełącznik ikony wyłączony');
select lives_ok($$update public.feature_flags set metadata = '{"title": true, "terrain": true, "buildings": true,
    "snowfall": true, "festive": true, "icon": true}'::jsonb where key = 'event.theme.winter'$$,
  'wszystkie przełączniki z ikoną');
select throws_ok($$update public.feature_flags set metadata = '{"icon": "winter"}'::jsonb
    where key = 'event.theme.winter'$$, '22023', 'bad_theme_metadata', 'przełącznik ikony nie boolean');
select lives_ok($$update public.feature_flags set metadata = '{}'::jsonb where key = 'event.theme.winter'$$,
  'puste ustawienia są dobre');
select lives_ok($$update public.feature_flags set metadata = '{"banner_pl": "123456789012345678901234567890123456"}'::jsonb
    where key = 'event.theme.winter'$$, 'baner 36 znaków');
select throws_ok($$update public.feature_flags set metadata = '{"banner_pl": "1234567890123456789012345678901234567"}'::jsonb
    where key = 'event.theme.winter'$$, '22023', 'bad_theme_metadata', 'baner 37 znaków');
select throws_ok($$update public.feature_flags set metadata = '{"festive": "tak"}'::jsonb
    where key = 'event.theme.winter'$$, '22023', 'bad_theme_metadata', 'przełącznik nie boolean');
select throws_ok($$update public.feature_flags set metadata = jsonb_build_object('banner_en', 'a' || chr(10) || 'b')
    where key = 'event.theme.winter'$$, '22023', 'bad_theme_metadata', 'znak sterujący w banerze');
select throws_ok($$update public.feature_flags set metadata = '{"url": "https://example.com/x.png"}'::jsonb
    where key = 'event.theme.winter'$$, '22023', 'bad_theme_metadata', 'obcy klucz');
select throws_ok($$update public.feature_flags set metadata = '[]'::jsonb
    where key = 'event.theme.winter'$$, '22023', 'bad_theme_metadata', 'metadata nie obiekt');
select throws_ok($$insert into public.feature_flags (key, kind, label, enabled)
    values ('event.theme.autumn', 'offer', 'Jesień', false)$$, '22023', 'bad_theme_metadata', 'motyw tylko jako event');
select lives_ok($$update public.feature_flags set metadata = '{"repeat": "week"}'::jsonb where key = 'event.weekly'$$,
  'inne flagi bez walidacji motywu');
reset role;
select is((select metadata from public.feature_flags where key = 'event.theme.winter'),
  '{"banner_pl": "123456789012345678901234567890123456"}'::jsonb, 'zostały ostatnie dobre ustawienia');

-- ---- gracz nie zmienia motywu ----
select pg_temp.as_player();
set local role authenticated;
update public.feature_flags set metadata = '{"festive": false}'::jsonb where key = 'event.theme.winter';
reset role;
select is((select metadata from public.feature_flags where key = 'event.theme.winter'),
  '{"banner_pl": "123456789012345678901234567890123456"}'::jsonb, 'gracz nie zmienił motywu');

-- gracz nie doda własnego motywu nawet z dobrymi ustawieniami: RLS (42501), nie tylko wyzwalacz
select pg_temp.as_player();
set local role authenticated;
select throws_ok($$insert into public.feature_flags (key, kind, label, description, enabled, metadata)
  values ('event.theme.halloween', 'event', 'x', 'x', true, '{"festive": true}')$$,
  '42501', null, 'gracz nie dodaje motywu');
reset role;

select * from finish();
rollback;
