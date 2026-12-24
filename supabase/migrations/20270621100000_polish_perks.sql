-- Perki Mieszka I i Jana III w ataku (#1353, ADR 0238).
--
-- Perki liczy bitwa (`Rulers`, scripts/world/rulers.gd), a serwer tylko zapisuje władców obu stron przy starcie ataku.
-- `private.season_ruler_of` oddaje teraz każdego władcę na jeden zamek (`private.castle_ruler_ids`), a nie tylko wikinga.
-- Władcę bierze jak dotąd z `castle_rulers`, nie z zapisu gracza. Edge Functions i worker czytają kolumny ataku bez zmian.
--
-- Starszy klient nie zna tych władców w ataku i liczy bitwę bez perka, tak samo jak pack weryfikacji jego wersji (ADR 0008).
-- Bez nowych tabel, uprawnień i danych gracza. pgTAP: `supabase/tests/database/polish_perks_test.sql`.

alter table public.attacks
  drop constraint attacks_attacker_ruler_check,
  drop constraint attacks_defender_ruler_check,
  add constraint attacks_attacker_ruler_check
    check (attacker_ruler in ('wojewoda', 'starosta', 'komes', 'wodz', 'jarl', 'konung', 'mieszko', 'jan')),
  add constraint attacks_defender_ruler_check
    check (defender_ruler in ('wojewoda', 'starosta', 'komes', 'wodz', 'jarl', 'konung', 'mieszko', 'jan'));
comment on column public.attacks.attacker_ruler is
  'Władca atakującego z perkiem z chwili startu (#872, #1213, #1353); null: Kasztelan albo atak sprzed #872.';
comment on column public.attacks.defender_ruler is
  'Władca obrońcy-gracza z perkiem z chwili startu (#872, #1213, #1353); null: Kasztelan, zamek-bot albo atak sprzed #872.';

-- Jak w `20270506110000_viking_perks.sql`, plus Mieszko I i Jan III.
create or replace function private.season_ruler_of(p_player uuid)
returns text
language sql
stable
set search_path = ''
as $$
  select x.ruler
  from (select private.player_ruler(p.id, p.castle_season) as ruler
    from public.players p where p.id = p_player) x
  where x.ruler = any (private.season_ruler_ids() || private.castle_ruler_ids())
$$;
comment on function private.season_ruler_of(uuid) is
  'Władca gracza z perkiem, który zna bitwa (#872, #1213, #1353): z draftu na sezon zamku albo na obecny zamek; inaczej null.';
