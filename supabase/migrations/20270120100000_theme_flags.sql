-- #729: motywy sezonowe z panelu admina (ADR 0143).
--
-- Motyw `X` to wiersz `event.theme.X` w `public.feature_flags` (ADR 0021): okno czasu serwera i włączenie jak każda
-- flaga, a ustawienia w `metadata`. Motywy są w kodzie gry (`scripts/gfx/game_theme.gd`); panel tylko wybiera
-- i planuje, niczego nie wgrywa. Grantów, RLS ani polityk ta migracja nie zmienia: zapis nadal tylko admin.
--
-- `metadata` motywu (wszystko opcjonalne, inne klucze odrzucane):
-- - `title`, `terrain`, `buildings`, `snowfall`, `festive`: boolean (przełączniki części, w grze domyślnie włączone);
-- - `banner_pl`, `banner_en`: tekst banera na ekranie startowym, do 36 znaków (GameTheme.BANNER_MAX), bez znaków
--   sterujących. Pusty = tekst domyślny gry. Znaki spoza fontu gry odrzuca klient (wtedy też tekst domyślny).
-- Zły `metadata` albo inny rodzaj niż `event` daje błąd `bad_theme_metadata` (22023), wiersz się nie zapisuje.
--
-- Dane gracza: żadne. Testy: `supabase/tests/database/theme_flags_test.sql`, klient `tests/test_game_theme.gd`.

create or replace function private.theme_flags_check()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  k text;
  v jsonb;
begin
  if new.key not like 'event.theme.%' then
    return new;
  end if;
  if new.kind <> 'event' or jsonb_typeof(new.metadata) <> 'object' then
    raise exception 'bad_theme_metadata' using errcode = '22023';
  end if;
  for k, v in select * from jsonb_each(new.metadata) loop
    if k in ('title', 'terrain', 'buildings', 'snowfall', 'festive') then
      if jsonb_typeof(v) <> 'boolean' then
        raise exception 'bad_theme_metadata' using errcode = '22023';
      end if;
    elsif k in ('banner_pl', 'banner_en') then
      if jsonb_typeof(v) <> 'string' or char_length(v #>> '{}') > 36
          or (v #>> '{}') ~ '[[:cntrl:]]' then
        raise exception 'bad_theme_metadata' using errcode = '22023';
      end if;
    else
      raise exception 'bad_theme_metadata' using errcode = '22023';
    end if;
  end loop;
  return new;
end;
$$;

-- limit banera jak w kliencie: char_length(...) <= 36 (test_game_theme.gd sprawdza tekst tej migracji)
comment on function private.theme_flags_check() is
  'Walidacja metadata motywów event.theme.* (#729, ADR 0143): przełączniki boolean, banery char_length <= 36.';

revoke all on function private.theme_flags_check() from public, anon, authenticated;

drop trigger if exists feature_flags_theme_check on public.feature_flags;
create trigger feature_flags_theme_check before insert or update on public.feature_flags
  for each row execute function private.theme_flags_check();

insert into public.feature_flags (key, kind, label, description, enabled, metadata)
values
  ('event.theme.winter', 'event', 'Motyw: zima',
    'Zima na ekranie startowym (święta: Mikołaj, choinka, baner), mapie i budynkach (#729).', false, '{}'::jsonb)
on conflict (key) do nothing;
