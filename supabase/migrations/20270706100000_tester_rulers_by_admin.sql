-- Władców testerów daje tylko admin (#1390, ADR 0247, decyzja właścicielki z 28.12.2026).
--
-- `20270703100000_tester_rulers.sql` dawał ich z tytułem Wielki Tester każdemu kontu z zamkiem na start Sezonu 1. Do startu
-- dojdą gracze, którzy nie testowali, więc prezent przyznaje admin w panelu (`cosmetics_grant`), pojedynczym graczom.
-- `private.season_reset_castles` wraca do treści z `20261214120000_season_castle_reset.sql`: zeruje zamki i nic nie daje.
-- Katalog, wybór, perki i cofnięcie bez zmian; `create or replace` zostawia uprawnienia. Bez zmian danych.
-- pgTAP: `supabase/tests/database/tester_rulers_test.sql`.

create or replace function private.season_reset_castles(p_season integer)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_begun timestamptz;
  v_ids uuid[];
begin
  select s.begun_at into v_begun from public.seasons s
  where s.number = p_season and s.status = 'open' and s.begun_at is not null;
  if not found then
    return 0;
  end if;
  -- blokada wierszy graczy w tej samej kolejności co reset zamku; gracz z atakiem w toku czeka na kolejny tick
  select coalesce(array_agg(x.id), '{}') into v_ids from (
    select p.id from public.players p
    where p.castle_season is distinct from p_season
      and not exists (select 1 from public.attacks a
        where (a.attacker_id = p.id or a.defender_id = p.id)
          and (a.status = 'started' or (a.verification = 'pending' and a.outcome_applied_at is null)))
    order by p.id
    for update of p
  ) x;
  if cardinality(v_ids) = 0 then
    return 0;
  end if;
  delete from public.castles c where c.player_id = any (v_ids);
  delete from public.defense_layouts d where d.player_id = any (v_ids);
  delete from public.castle_loot_pending l where l.player_id = any (v_ids);
  delete from private.castle_army_pending a where a.player_id = any (v_ids);
  delete from private.scout_missions s where s.attacker_id = any (v_ids);
  delete from private.pve_awards w where w.player_id = any (v_ids);
  delete from private.pve_endless_progress e where e.player_id = any (v_ids);
  delete from public.castle_boosts b where b.player_id = any (v_ids);
  delete from private.castle_build_bonus b where b.player_id = any (v_ids);
  delete from public.shields s where s.player_id = any (v_ids);
  -- paczki sprzed sezonu nie przechodzą na nowy zamek
  update public.mail_messages m set expires_at = v_begun
  where m.recipient_id = any (v_ids) and m.reward is not null and m.claimed_at is null
    and m.created_at < v_begun and m.expires_at > v_begun;
  update public.players p
  set castle_season = p_season, season_seed = private.season_seed(p_season, p.id), castle_reset_at = v_begun,
    age = 0, bots_beaten = 0, pve_points = 0, pve_wins = 0
  where p.id = any (v_ids);
  return cardinality(v_ids);
end;
$$;
