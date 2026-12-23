-- Pierwszy slot badania też musi być w drzewku (review #1330). `active2`, `done` i kolejka już to sprawdzały,
-- a `research.active.code` spoza `private.tech_tree()` przechodził i kosztował zero: `research_spend` i
-- `research_paid_level` pomijają nieznany kod. Po usunięciu S8 zmodyfikowany klient mógł więc zapisać ją w toku.
-- Teraz taki zapis dostaje `bad_research_active`, a telefon wczytuje zamek z serwera. S8 ze starych zamków
-- usunęła już migracja `*_remove_spy_network.sql`; innych usuniętych technologii nie ma.
-- Funkcja to kopia z `*_ruler_perks_age_five.sql` z jednym nowym warunkiem. Nowych danych o graczu nie ma.

create or replace function private.castle_research_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := private.research_codes(p_castle);
  v_levels jsonb := p_castle -> 'research' -> 'levels';
  -- epoka i drzewko raz na sprawdzenie, a nie przy każdej technologii
  v_age smallint := private.castle_age(p_castle);
  v_tree jsonb := private.tech_tree();
  v_max integer := private.doctrine_max_level(v_age);
  v_active text;
  v_active2 text;
  v_queue text[] := private.research_queue(p_castle);
begin
  if v_done is null then
    return 'bad_research';
  end if;
  if exists (select 1 from unnest(v_done) c
      cross join lateral jsonb_array_elements_text(v_tree -> c -> 1) r
      where r <> all (v_done)) then
    return 'research_locked';
  end if;
  if exists (select 1 from unnest(v_done) c
      where (v_tree -> c ->> 0)::integer > v_age) then
    return 'research_age';
  end if;
  if v_levels is not null then
    if jsonb_typeof(v_levels) <> 'object' then
      return 'bad_research_level';
    end if;
    if exists (select 1 from jsonb_each(v_levels) l
        where l.key <> all (private.research_leveled()) or l.key <> all (v_done)
          or jsonb_typeof(l.value) <> 'number' or (l.value #>> '{}') !~ '^[0-9]+(\.0+)?$'
          or (l.value #>> '{}')::numeric < 2 or (l.value #>> '{}')::numeric > v_max) then
      return 'bad_research_level';
    end if;
  end if;
  if jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') = 'string' then
    v_active := p_castle -> 'research' -> 'active' ->> 'code';
    if not v_tree ? v_active then
      return 'bad_research_active';
    end if;
    if v_active = any (private.research_leveled()) and private.tech_level(p_castle, v_active) >= v_max then
      return 'bad_research_level';
    end if;
  end if;
  -- drugie badanie naraz (#1253, ADR 0218): tylko z U10 i obok pierwszego, inna technologia, najwyżej jeden perk władcy
  if p_castle -> 'research' ? 'active2' then
    v_active2 := case when jsonb_typeof(p_castle -> 'research' -> 'active2' -> 'code') = 'string'
      then p_castle -> 'research' -> 'active2' ->> 'code' end;
    if v_active2 is null or v_active is null or v_active2 = v_active or not v_tree ? v_active2
        or private.researchers(p_castle) < 2 or v_active2 = any (v_queue)
        or (v_active2 = any (v_done) and v_active2 <> all (private.research_leveled()))
        or (v_active = any (array['A60', 'A61', 'A62', 'A65', 'A66', 'O23', 'O24', 'O28', 'O31', 'O32', 'G25', 'G26', 'G27', 'G34', 'G35', 'U14', 'U15', 'U16', 'U17', 'U18', 'A63', 'O29']) and v_active2 = any (array['A60', 'A61', 'A62', 'A65', 'A66', 'O23', 'O24', 'O28', 'O31', 'O32', 'G25', 'G26', 'G27', 'G34', 'G35', 'U14', 'U15', 'U16', 'U17', 'U18', 'A63', 'O29'])) then
      return 'bad_research_active';
    end if;
    if exists (select 1 from jsonb_array_elements_text(v_tree -> v_active2 -> 1) r where r <> all (v_done)) then
      return 'research_locked';
    end if;
    if (v_tree -> v_active2 ->> 0)::integer > v_age then
      return 'research_age';
    end if;
    if v_active2 = any (private.research_leveled()) and private.tech_level(p_castle, v_active2) >= v_max then
      return 'bad_research_level';
    end if;
  end if;
  -- kolejka badań (#527, ADR 0102): MAX_EXTRA_SLOTS = 4, FREE_WAITING = 1
  if p_castle -> 'research' ? 'extra_slots'
      and private.json_int(p_castle -> 'research' -> 'extra_slots', 0, 4) is null then
    return 'bad_research_queue';
  end if;
  if v_queue is null or (cardinality(v_queue) > 0 and v_active is null) or v_active = any (v_queue) then
    return 'bad_research_queue';
  end if;
  if cardinality(v_queue) > 1 + private.research_extra_slots(p_castle) then
    return 'research_queue_full';
  end if;
  -- perki władcy tylko od razu (RulerPerks.tech_codes: LINES i SWAP_CODES)
  if v_queue && array['A60', 'A61', 'A62', 'A65', 'A66', 'O23', 'O24', 'O28', 'O31', 'O32', 'G25', 'G26', 'G27', 'G34', 'G35', 'U14', 'U15', 'U16', 'U17', 'U18', 'A63', 'O29'] then
    return 'bad_research_queue';
  end if;
  if exists (select 1 from unnest(v_queue) c where c = any (v_done) and c <> all (private.research_leveled())) then
    return 'bad_research_queue';
  end if;
  -- wymagania już zbadane, nie w toku ani w kolejce
  if exists (select 1 from unnest(v_queue) c
      cross join lateral jsonb_array_elements_text(v_tree -> c -> 1) r
      where r <> all (v_done)) then
    return 'research_locked';
  end if;
  if exists (select 1 from unnest(v_queue) c
      where (v_tree -> c ->> 0)::integer > v_age) then
    return 'research_age';
  end if;
  if exists (select 1 from unnest(v_queue) c
      where c = any (private.research_leveled()) and private.tech_level(p_castle, c) >= v_max) then
    return 'bad_research_level';
  end if;
  return null;
end;
$$;
revoke all on function private.castle_research_problem(jsonb) from public, anon, authenticated;
grant execute on function private.castle_research_problem(jsonb) to service_role;
