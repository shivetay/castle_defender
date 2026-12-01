-- #433: 20 zamków-botów epoki III (idx 40–59), razem 60 (BotRoster.COUNT = 60).
--
-- Numeracja jak `BotRoster` w grze: age = idx / 20, więc idx 40–59 to epoka III. Wiersze 0–39 się nie zmieniają.
-- Nowe wiersze mają seed `BotRoster.seed_of(i)` i nazwę z `BotRoster.NAMES`; zgodność z grą pilnuje
-- `tests/test_attack_start.gd` po wierszach tego pliku.
-- Kampania zostaje liniowa (ADR 0015): zamek 41 otwiera się po 40 zdobytych, więc licznik `players.bots_beaten`
-- rośnie do 60. `begin_attack` czyta seed z `bot_castles`, więc bez zmian przyjmuje nowe idx.
-- Łup (`end_attack`) i punkty PvE dalej rosną z `bot_idx`, wzory bez zmian (balans łupu epoki III osobno).
-- Tabela zostaje tylko do odczytu dla klientów (RLS i uprawnienia z `*_init_pvp_schema.sql`).

alter table public.bot_castles drop constraint bot_castles_idx_check;
alter table public.bot_castles add constraint bot_castles_idx_check check (idx between 0 and 59);

insert into public.bot_castles (idx, name, map_seed, age) values
  (40, 'Kamienny Gród', 1733753974, 2),
  (41, 'Biała Baszta', 1873132005, 2),
  (42, 'Zamek nad Przełomem', 1992837721, 2),
  (43, 'Orla Warownia', 112667728, 2),
  (44, 'Wapienna Skała', 523161893, 2),
  (45, 'Rycerski Zamek', 484355060, 2),
  (46, 'Smolna Brama', 2072611120, 2),
  (47, 'Szara Warownia', 221705491, 2),
  (48, 'Zamek Kasztelański', 987661558, 2),
  (49, 'Wysoka Baszta', 877388255, 2),
  (50, 'Kruczy Zamek', 1284578100, 2),
  (51, 'Mur Graniczny', 1635623476, 2),
  (52, 'Żelazna Brama', 778784898, 2),
  (53, 'Zamek na Skale', 106852253, 2),
  (54, 'Królewska Baszta', 459324321, 2),
  (55, 'Stara Warownia', 1141208455, 2),
  (56, 'Gniazdo Rycerzy', 425886959, 2),
  (57, 'Zamek Trzech Wież', 1956166877, 2),
  (58, 'Kamienna Korona', 1559504680, 2),
  (59, 'Twierdza Królewska', 1098462353, 2)
on conflict (idx) do nothing;

-- ---------------------------------------------------------------------------------------------
-- Postęp kampanii do 60 zamków (ADR 0015)
-- ---------------------------------------------------------------------------------------------

alter table public.players drop constraint players_bots_beaten_check;
alter table public.players add constraint players_bots_beaten_check check (bots_beaten between 0 and 60);

comment on column public.players.bots_beaten is
  'Zdobyte po kolei zamki-boty (#386, ADR 0015; 0–60 od #433): zamek bot_idx jest odblokowany, gdy bot_idx <= bots_beaten. Zmienia tylko wyzwalacz attacks_bots_beaten.';

-- ciało jak w `20261127180000_bot_campaign.sql`; zmienia się tylko górna granica 40 → 60
create or replace function private.advance_bots_beaten()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  -- tylko pierwsze zdobycie kolejnego zamku; wygrana ze zdobytym już botem nic nie zmienia
  update public.players p set bots_beaten = p.bots_beaten + 1
  where p.id = new.attacker_id and p.bots_beaten = new.bot_idx and p.bots_beaten < 60;
  return null;
end;
$$;

comment on function private.advance_bots_beaten() is
  'Kampania botów (#386, #433): po wygranej z zamkiem bot_idx = players.bots_beaten podbija licznik o 1 (najwyżej 60).';

comment on table public.bot_castles is 'Zamki-boty: 20 na epokę I–III (idx / 20 = epoka); seed musi zgadzać się z BotRoster.seed_of w grze.';
