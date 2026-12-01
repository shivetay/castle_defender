-- Układ obrony do ataku zapisuje serwer razem z zamkiem (ADR 0051, ADR 0020, poprawka po `defense_invalid` z 1.12.2026).
--
-- Klient wysyła zamek i obronę dwoma żądaniami po kolei (SupabaseClient: PATCH `castles`, po odpowiedzi PATCH
-- `defense_layouts`). Przy zejściu gry do tła (`main.gd`, NOTIFICATION_APPLICATION_PAUSED → `net.flush()`) zamek
-- zdąży dojść, a Android usypia albo zabija aplikację przed drugim żądaniem. Wtedy `defense_layouts.data` różni
-- się od `castles.data.defense` i `begin_attack` odrzuca każdy atak na tego gracza (`defense_invalid`), aż gracz
-- znowu otworzy grę. Trafia to właśnie w chwili, gdy gracz jest celem: po wyjściu z gry.
--
-- Poprawka: po każdym zapisie `castles.data` wyzwalacz `castles_sync_defense_layout` ustawia w tej samej transakcji
-- `defense_layouts.data` na `castles.data -> 'defense'` (brak obrony to `{}`, jak w `begin_attack`), a brakujący
-- wiersz zakłada. Obrona w zamku przeszła już sprawdzenie kształtu (`castles_check_defense`, BEFORE), więc
-- do ataku nadal idzie tylko obrona z zamku i w regułach; nic nie jest podmieniane po cichu.
-- Drugie żądanie klienta zostaje (stare APK): wysyła tę samą obronę, więc `defense_layouts_check_castle` je
-- przepuszcza, a odrzuca nadal obronę inną niż w zamku. `begin_attack` się nie zmienia.
-- Nowych danych o graczu nie ma: wiersz `defense_layouts` istniał już dla każdego gracza z obroną.

-- security definer jak `sync_player_age`: zapis idzie z wyzwalacza zamku, niezależnie od polityk i GRANT-ów
-- `defense_layouts`. Zmienia tylko wiersz właściciela zapisanego zamku (new.player_id, którego RLS
-- i bump_revision nie pozwalają zmienić).
create function private.sync_defense_layout()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_defense jsonb := case when jsonb_typeof(new.data -> 'defense') = 'object' then new.data -> 'defense'
    else '{}'::jsonb end;
begin
  insert into public.defense_layouts as d (player_id, save_version, data)
  values (new.player_id, new.save_version, v_defense)
  on conflict (player_id) do update
    set save_version = excluded.save_version, data = excluded.data
    -- bez zmiany obrony wiersz zostaje (bez nowej rewizji przy każdym zapisie zamku)
    where d.data is distinct from excluded.data;
  return null;
end;
$$;
revoke all on function private.sync_defense_layout() from public, anon, authenticated;

create trigger castles_sync_defense_layout
  after insert or update of data on public.castles
  for each row execute function private.sync_defense_layout();

-- Jednorazowo: wiersze rozjechane przed migracją (zapis obrony, który nie doszedł) i brakujące wiersze.
insert into public.defense_layouts as d (player_id, save_version, data)
select c.player_id, c.save_version,
  case when jsonb_typeof(c.data -> 'defense') = 'object' then c.data -> 'defense' else '{}'::jsonb end
from public.castles c
on conflict (player_id) do update
  set save_version = excluded.save_version, data = excluded.data
  where d.data is distinct from excluded.data;
