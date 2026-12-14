-- ADR 0155: zimowa ikona gry na telefonie jako część motywu `icon` (obok title, terrain, buildings, snowfall,
-- festive z ADR 0143).
--
-- Nowy przełącznik `icon` w `metadata` motywu `event.theme.*`: boolean, w grze domyślnie włączony. Gra pokazuje
-- zimową ikonę na ekranie telefonu, gdy aktywny jest motyw zimy z `icon` (GameTheme.winter_icon), i przełącza ją
-- przy wyjściu do tła. Ta migracja tylko dopuszcza nowy klucz w walidacji (private.theme_flags_check z migracji
-- `20270120100000_theme_flags.sql`); reszta reguł bez zmian. Wyzwalacza, grantów, RLS ani polityk nie zmienia:
-- zapis nadal tylko admin.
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
    if k in ('title', 'terrain', 'buildings', 'snowfall', 'festive', 'icon') then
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
  'Walidacja metadata motywów event.theme.* (#729, ADR 0143, ADR 0155): przełączniki boolean (z icon), banery char_length <= 36.';

revoke all on function private.theme_flags_check() from public, anon, authenticated;
