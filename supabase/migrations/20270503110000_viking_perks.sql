-- Perki wikingów w ataku i zamek wikinga bez ostrokołu (#1213, ADR 0192).
--
-- - Perki Jarla i Konunga liczy bitwa (`Rulers`, scripts/world/rulers.gd), a serwer tylko zapisuje władców obu stron przy
--   starcie ataku. `private.season_ruler_of` oddaje teraz także wikinga z `castle_rulers`, i to bez sezonu zamku, bo
--   wikinga wybiera się też poza sezonem. Edge Functions i worker czytają kolumny ataku bez zmian.
-- - `private.check_castle_ruler`: zapis zamku wikinga z ostrokołem (PALISADE = 1) na poziomie 1–10 albo ze zleceniem na
--   taki poziom to `viking_palisade`. Mur od poziomu 11 (epoka III) i plac budowy (poziom 0) przechodzą. Władcę bierze
--   z `castle_rulers`, nie z zapisu, więc gracz go nie ominie. Po cofnięciu władcy (Kasztelan) zakazu nie ma.
--   Odczyt zabudowy i kolejki raz na zapis, tylko u wikinga (docs/LEKCJE.md, L13).
--
-- Starszy klient nie zna wikinga w ataku i liczy bitwę bez perka, tak samo jak pack weryfikacji jego wersji (ADR 0008).
-- Bez nowych tabel i danych gracza. pgTAP: `supabase/tests/database/viking_perks_test.sql`, `viking_rulers_test.sql`.

alter table public.attacks
  drop constraint attacks_attacker_ruler_check,
  drop constraint attacks_defender_ruler_check,
  add constraint attacks_attacker_ruler_check
    check (attacker_ruler in ('wojewoda', 'starosta', 'komes', 'wodz', 'jarl', 'konung')),
  add constraint attacks_defender_ruler_check
    check (defender_ruler in ('wojewoda', 'starosta', 'komes', 'wodz', 'jarl', 'konung'));
comment on column public.attacks.attacker_ruler is
  'Władca atakującego z perkiem z chwili startu (#872, wikingowie #1213); null: Kasztelan albo atak sprzed #872.';
comment on column public.attacks.defender_ruler is
  'Władca obrońcy-gracza z perkiem z chwili startu (#872, wikingowie #1213); null: Kasztelan, zamek-bot albo atak sprzed #872.';

-- Jak w `20270311100000_viking_rulers.sql`, plus wikingowie.
create or replace function private.season_ruler_of(p_player uuid)
returns text
language sql
stable
set search_path = ''
as $$
  select x.ruler
  from (select private.player_ruler(p.id, p.castle_season) as ruler
    from public.players p where p.id = p_player) x
  where x.ruler = any (private.season_ruler_ids() || private.viking_ruler_ids())
$$;
comment on function private.season_ruler_of(uuid) is
  'Władca gracza z perkiem, który zna bitwa (#872, #1213): z draftu na sezon zamku albo wiking obecnego zamku; inaczej null.';

-- Czy zamek ma ostrokół na poziomie 1–10 albo zlecenie na taki poziom (Rulers.forbids, BuildingTypes.Kind.PALISADE = 1).
create function private.has_palisade(p_castle jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  with p as materialized (
    select b.id, b.level from private.castle_levels(p_castle) b where b.kind = 1 and b.level <= 10
  )
  select exists (select 1 from p where p.level between 1 and 10)
    or exists (
      select 1
      from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
      join p on p.id = private.json_int(o -> 'building_id', 1, 2147483647)
      where private.json_int(o -> 'level', 1, 30) between 1 and 10)
$$;
revoke all on function private.has_palisade(jsonb) from public, anon, authenticated;
grant execute on function private.has_palisade(jsonb) to service_role;

-- Jak w `20270311100000_viking_rulers.sql`, plus zakaz ostrokołu w zamku wikinga.
create or replace function private.check_castle_ruler()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_ruler text;
  v_castle text;
  v_season integer;
begin
  -- serwer (service_role, migracje) pisze stan zaufany
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  v_ruler := case when jsonb_typeof(new.data -> 'profile') = 'object' then new.data -> 'profile' ->> 'ruler' end;
  select r.ruler into v_castle from public.castle_rulers r where r.player_id = new.player_id;
  if v_castle = any (private.viking_ruler_ids()) then
    -- zamek wikinga: dokładnie ten władca, brak władcy albo Kasztelan też odpada
    if v_ruler is distinct from v_castle then
      raise exception 'ruler_locked' using errcode = 'PT422';
    end if;
    if private.has_palisade(new.data) then
      raise exception 'viking_palisade' using errcode = 'PT422';
    end if;
    return new;
  end if;
  if v_ruler = any (private.viking_ruler_ids()) then
    raise exception 'ruler_locked' using errcode = 'PT422';
  end if;
  if v_ruler is null or not (v_ruler = any (private.season_ruler_ids())) then
    return new;
  end if;
  select p.castle_season into v_season from public.players p where p.id = new.player_id;
  if v_season is null or private.player_ruler(new.player_id, v_season) <> v_ruler then
    raise exception 'ruler_locked' using errcode = 'PT422';
  end if;
  return new;
end;
$$;
comment on function private.check_castle_ruler() is
  'Władcy (#816, ADR 0112; #1211, #1213, ADR 0192): zapis gracza z władcą sezonowym albo wikingiem innym niż jego wybór to ruler_locked; zamek wikinga przyjmuje tylko tego wikinga i nie ma ostrokołu na poziomie 1–10 (viking_palisade).';
