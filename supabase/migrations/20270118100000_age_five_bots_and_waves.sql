-- #966: 20 zamków-botów epoki V (idx 80–99), razem 100 (BotRoster.COUNT = 100), i towary fal PvE epoki V z prochem.
--
-- Numeracja jak `BotRoster` w grze: age = idx / 20, więc idx 80–99 to epoka V. Wiersze 0–79 się nie zmieniają.
-- Nowe wiersze mają seed `BotRoster.seed_of(i)` i nazwę z `BotRoster.NAMES`; zgodność z grą pilnuje
-- `tests/test_attack_start.gd` po wierszach tego pliku.
-- Kampania zostaje liniowa (ADR 0015): zamek 81 otwiera się po 80 zdobytych, więc licznik `players.bots_beaten`
-- rośnie do 100. Łup (`end_attack`) i punkty PvE dalej rosną z `bot_idx`, wzory bez zmian.
-- `begin_attack` bez zmian: seed czyta z `bot_castles`, a bota z epoki wyższej niż atakujący (`bot_castles.age >
-- players.age`) odrzuca kodem `bot_locked` (ADR 0082), więc boty epoki V atakuje tylko gracz w epoce V.
-- Tabela zostaje tylko do odczytu dla klientów (RLS i uprawnienia z `*_init_pvp_schema.sql`).
--
-- Fale PvE po samouczku (PveWaves, ADR 0103): epoka V ma od #966 własne jednostki (Hajduk, Muszkieter, Gwardzista,
-- Rycerz do czasu Rajtara #965) w tych samych liczbach (AGE_BASES bez zmian, `private.pve_endless_wave` zostaje),
-- a jej towary to surowce epok III–IV i proch (decyzja właścicielki, #966):
--   ENDLESS_GOODS = [[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23], [5, 0, 22, 23, 35]]
-- (35 = GoodsConfig.Good.POWDER), każdy po rozmiar fali / 5.
--
-- Zgodność ze starszym klientem: starszy klient nie widzi botów 80–99 (jego BotRoster.COUNT = 80) i nie wyśle
-- `bot_idx` ponad 79; proch z fali epoki V przyjdzie mu jak każdy towar (`goods_applied`). Nowych danych o graczu nie ma.

alter table public.bot_castles drop constraint bot_castles_idx_check;
alter table public.bot_castles add constraint bot_castles_idx_check check (idx between 0 and 99);

insert into public.bot_castles (idx, name, map_seed, age) values
  (80, 'Ziemny Szaniec', 1233090683, 4),
  (81, 'Reduta Graniczna', 1572914717, 4),
  (82, 'Fort na Mokradłach', 746772908, 4),
  (83, 'Szaniec Hajducki', 1136176794, 4),
  (84, 'Gwiaździsty Fort', 515686304, 4),
  (85, 'Twierdza Bastionowa', 1252436658, 4),
  (86, 'Fort Muszkieterów', 716236244, 4),
  (87, 'Reduta Wschodnia', 55943345, 4),
  (88, 'Cytadela nad Rzeką', 1275370270, 4),
  (89, 'Fort Saperów', 875765903, 4),
  (90, 'Twierdza Gwardii', 602149885, 4),
  (91, 'Kurtynowa Warownia', 1116124523, 4),
  (92, 'Fort Strzelców', 110873541, 4),
  (93, 'Cytadela Hetmańska', 1149819132, 4),
  (94, 'Reduta Królewska', 1354799556, 4),
  (95, 'Twierdza Prochowa', 611828222, 4),
  (96, 'Fort Pięciu Bastionów', 193577795, 4),
  (97, 'Cytadela Graniczna', 728731513, 4),
  (98, 'Twierdza Marszałkowska', 910636187, 4),
  (99, 'Cytadela Koronna', 565954304, 4)
on conflict (idx) do nothing;

comment on table public.bot_castles is 'Zamki-boty: 20 na epokę I–V (idx / 20 = epoka); seed musi zgadzać się z BotRoster.seed_of w grze.';

-- ---------------------------------------------------------------------------------------------
-- Postęp kampanii do 100 zamków (ADR 0015)
-- ---------------------------------------------------------------------------------------------

alter table public.players drop constraint players_bots_beaten_check;
alter table public.players add constraint players_bots_beaten_check check (bots_beaten between 0 and 100);

comment on column public.players.bots_beaten is
  'Zdobyte po kolei zamki-boty (#386, ADR 0015; 0–100 od #966): zamek bot_idx jest odblokowany, gdy bot_idx <= bots_beaten. Zmienia tylko wyzwalacz attacks_bots_beaten.';

-- ciało jak w `20261205120000_bot_castles_age_four.sql`; zmienia się tylko górna granica 80 → 100
create or replace function private.advance_bots_beaten()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  -- tylko pierwsze zdobycie kolejnego zamku; wygrana ze zdobytym już botem nic nie zmienia
  update public.players p set bots_beaten = p.bots_beaten + 1
  where p.id = new.attacker_id and p.bots_beaten = new.bot_idx and p.bots_beaten < 100;
  return null;
end;
$$;

comment on function private.advance_bots_beaten() is
  'Kampania botów (#386, #433, #608, #966): po wygranej z zamkiem bot_idx = players.bots_beaten podbija licznik o 1 (najwyżej 100).';

-- ---------------------------------------------------------------------------------------------
-- Towary fal PvE epoki V z prochem
-- ---------------------------------------------------------------------------------------------

-- ciało jak w `20270107100000_age_five_balance.sql`; zmienia się tylko lista towarów epoki V
create or replace function private.pve_wave_goods(p_wave integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when p_wave < 5 then '{}'::jsonb
    else (select coalesce(jsonb_object_agg(g.value::text, w[2] / 5), '{}'::jsonb)
      from (select private.pve_endless_wave(p_wave) as w) x,
        jsonb_array_elements('[[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23], [5, 0, 22, 23, 35]]'::jsonb -> w[1]) g) end
$$;
revoke all on function private.pve_wave_goods(integer) from public, anon, authenticated;
grant execute on function private.pve_wave_goods(integer) to service_role;
