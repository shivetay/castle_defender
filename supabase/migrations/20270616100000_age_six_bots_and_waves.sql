-- #1092: 20 zamków-botów epoki VI (idx 100–119), razem 120 (BotRoster.COUNT = 120), i fale PvE epoki VI z artylerią (ADR 0236).
--
-- Numeracja jak `BotRoster` w grze: age = idx / 20, więc idx 100–119 to epoka VI (age 5). Wiersze 0–99 się nie zmieniają.
-- Seedy i nazwy to `BotRoster.seed_of(i)` i `BotRoster.NAMES`; zgodność z grą pilnuje `tests/test_attack_start.gd`.
-- Kampania zostaje liniowa (ADR 0015), licznik `players.bots_beaten` rośnie do 120. Łup (`end_attack`) i punkty PvE dalej
-- rosną z `bot_idx`, wzory bez zmian. `begin_attack` bez zmian: bota z epoki wyższej niż atakujący odrzuca kodem
-- `bot_locked` (ADR 0083), więc boty epoki VI atakuje tylko gracz w epoce VI, a ta jest zamknięta do #1093.
--
-- Fale po samouczku (PveWaves): epoka VI ma własny skład z Działem 12-funtowym i Haubicą, a do towarów dochodzi saletra
-- (46 = GoodsConfig.Good.SALTPETRE):
--   AGE_BASES = [[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1, 1], [8, 3, 3, 1, 1, 1, 1]]
--   ENDLESS_GOODS = [[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23], [5, 0, 22, 23, 35], [5, 0, 22, 23, 35, 46]]
-- Fale idą tylko przez epoki otwarte (`private.open_ages`), więc do otwarcia epoki VI nikt tego nie dostanie.
--
-- Antycheat: klient nie zmienia `bot_castles` ani `bots_beaten`, a skład, nagrodę i towary fali liczy serwer z numeru fali.
-- Starszy klient nie zna botów 100–119 i nie wyśle ich numeru. Nowych danych o graczu nie ma.
-- Migrację wgrywa CI po merge'u, przed wydaniem klienta z #1092. Pilnuje jej pgTAP: `bot_campaign_test.sql`,
-- `rls_test.sql` i `pve_endless_rewards_test.sql`.

alter table public.bot_castles drop constraint bot_castles_idx_check;
alter table public.bot_castles add constraint bot_castles_idx_check check (idx between 0 and 119);

insert into public.bot_castles (idx, name, map_seed, age) values
  (100, 'Zielony Stok', 1968929075, 5),
  (101, 'Luneta Północna', 1858304182, 5),
  (102, 'Bateria nad Groblą', 1589715661, 5),
  (103, 'Fort Woltyżerów', 1112210565, 5),
  (104, 'Kamienna Kazamata', 765021931, 5),
  (105, 'Luneta Leśna', 1698004025, 5),
  (106, 'Fort Fizylierów', 1032246438, 5),
  (107, 'Bateria Haubic', 1338486955, 5),
  (108, 'Cztery Reduty', 556072772, 5),
  (109, 'Fort Grenadierów', 1854288511, 5),
  (110, 'Wapienna Twierdza', 1805265242, 5),
  (111, 'Luneta Ułańska', 2096579177, 5),
  (112, 'Bateria Wschodnia', 103678903, 5),
  (113, 'Fort Kirasjerów', 317311491, 5),
  (114, 'Twierdza Dwunastu Dział', 149861497, 5),
  (115, 'Granatowy Sztandar', 1360959292, 5),
  (116, 'Pierścień Fortów', 1144894280, 5),
  (117, 'Cytadela Sztabowa', 1532022688, 5),
  (118, 'Twierdza Cesarska', 718910646, 5),
  (119, 'Wielka Cytadela', 1145333533, 5)
on conflict (idx) do nothing;

comment on table public.bot_castles is 'Zamki-boty: 20 na epokę I–VI (idx / 20 = epoka); seed musi zgadzać się z BotRoster.seed_of w grze.';

-- ---- postęp kampanii do 120 zamków (ADR 0015) ----

alter table public.players drop constraint players_bots_beaten_check;
alter table public.players add constraint players_bots_beaten_check check (bots_beaten between 0 and 120);

comment on column public.players.bots_beaten is
  'Zdobyte po kolei zamki-boty (#386, ADR 0015; 0–120 od #1092): zamek bot_idx jest odblokowany, gdy bot_idx <= bots_beaten. Zmienia tylko wyzwalacz attacks_bots_beaten.';

-- ciało jak w `20270118100000_age_five_bots_and_waves.sql`; zmienia się tylko górna granica 100 → 120
create or replace function private.advance_bots_beaten()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  -- tylko pierwsze zdobycie kolejnego zamku; wygrana ze zdobytym już botem nic nie zmienia
  update public.players p set bots_beaten = p.bots_beaten + 1
  where p.id = new.attacker_id and p.bots_beaten = new.bot_idx and p.bots_beaten < 120;
  return null;
end;
$$;

comment on function private.advance_bots_beaten() is
  'Kampania botów (#386, #433, #608, #966, #1092): po wygranej z zamkiem bot_idx = players.bots_beaten podbija licznik o 1 (najwyżej 120).';

-- ---- fale po samouczku ----

-- ciało jak w `20270516100000_dragoon.sql`; zmieniają się tylko liczby epoki VI
create or replace function private.pve_endless_wave(p_wave integer)
returns integer[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_bases jsonb := '[[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1, 1], [8, 3, 3, 1, 1, 1, 1]]';
  v_ages integer := least(jsonb_array_length(v_bases), private.open_ages());
  v_left integer := p_wave - 5;
  v_first integer;
  v_last integer;
  v_steps integer;
begin
  for a in 0 .. v_ages - 1 loop
    v_first := case when a = 0 then 1 else 0 end;
    v_last := v_first;
    while private.pve_endless_total(v_bases -> a, v_last + 1) <= 80 loop
      v_last := v_last + 1;
    end loop;
    v_steps := v_last - v_first + 1;
    if v_left < v_steps or a = v_ages - 1 then
      return array[a, private.pve_endless_total(v_bases -> a, v_first + least(v_left, v_steps - 1))];
    end if;
    v_left := v_left - v_steps;
  end loop;
  return null;
end;
$$;
revoke all on function private.pve_endless_wave(integer) from public, anon, authenticated;
grant execute on function private.pve_endless_wave(integer) to service_role;

-- ciało jak w `20270501100000_age_six_balance.sql`; zmienia się tylko lista towarów epoki VI
create or replace function private.pve_wave_goods(p_wave integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when p_wave < 5 then '{}'::jsonb
    else (select coalesce(jsonb_object_agg(g.value::text, w[2] / 5), '{}'::jsonb)
      from (select private.pve_endless_wave(p_wave) as w) x,
        jsonb_array_elements('[[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23], [5, 0, 22, 23, 35], [5, 0, 22, 23, 35, 46]]'::jsonb -> w[1]) g) end
$$;
revoke all on function private.pve_wave_goods(integer) from public, anon, authenticated;
grant execute on function private.pve_wave_goods(integer) to service_role;
