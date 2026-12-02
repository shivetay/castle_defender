-- #108 (ADR 0057): ranni po bitwie. U2 Zielarstwo zwraca do oddziału 10% poległych atakującego, zaokrąglone w dół
-- osobno w każdym oddziale. Telefon, który sam odejmuje straty, leczy sam (Recruitment.with_wounded); przy stratach
-- od serwera (#427, ADR 0019) serwer musi zapisać w `castle_army_pending` poległych już po leczeniu, inaczej
-- odjąłby więcej niż telefon trzyma w `held`.
--
-- - `private.wounded_percent(zamek)`: tabela technologia → procent (jak TechTree.WOUNDED_PERCENT w grze), najwyższy
--   ze zbadanych, bez sumowania; zbadane kody z `private.research_codes` (zapis zamku sprawdza je przy każdym
--   zapisie z telefonu: koszt, czas, wymagania i epoka, castle_research_problem).
-- - `attacks.attacker_wounded_pct`: procent z kopii zamku atakującego na serwerze w chwili startu ataku (wyzwalacz
--   przed wstawieniem, jak `attacker_squads`), więc telefon go nie poda. Nie trafia do `attacker_techs`: te niosą
--   tylko badania bitwy (A1, A2, A7 i poziomy) do workera weryfikacji, a leczenie dzieje się po bitwie, więc
--   symulacja i `sim_version` się nie zmieniają. Klient kolumny nie czyta (granty na kolumny w `attacks`).
-- - `private.attacks_army_losses()`: ciało z `20261128140000_army_losses.sql` (później nienadpisane), zmiana tylko
--   przy liczbie poległych oddziału: polegli - (polegli * procent) / 100.
-- Nowych danych o graczu nie ma: jedna liczba z jego badań, kasowana z atakiem i kontem.

-- ---- tabela leczenia ----

create function private.wounded_percent(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce(max(w.pct), 0)::integer
  from (values ('U2', 10)) as w(code, pct)
  where w.code = any (coalesce(private.research_codes(p_castle), '{}'::text[]));
$$;
comment on function private.wounded_percent(jsonb) is
  'Procent poległych, którzy po bitwie wracają do oddziału (#108, ADR 0057): najwyższy ze zbadanych technologii.';
revoke all on function private.wounded_percent(jsonb) from public, anon, authenticated;
grant execute on function private.wounded_percent(jsonb) to service_role;

-- ---- procent przy starcie ataku ----

alter table public.attacks
  add column attacker_wounded_pct smallint not null default 0 check (attacker_wounded_pct between 0 and 100);
comment on column public.attacks.attacker_wounded_pct is
  'Procent poległych atakującego, którzy wracają do oddziału (#108, ADR 0057); z kopii zamku na serwerze przy starcie.';

create function private.attacks_attacker_wounded()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.attacker_wounded_pct := least(greatest(coalesce(private.wounded_percent(
    (select c.data from public.castles c where c.player_id = new.attacker_id)), 0), 0), 100);
  return new;
end;
$$;
comment on function private.attacks_attacker_wounded() is
  'Przy starcie ataku zapisuje procent rannych atakującego z jego zamku na serwerze (#108, ADR 0057).';
revoke all on function private.attacks_attacker_wounded() from public, anon, authenticated, service_role;

create trigger attacks_attacker_wounded
  before insert on public.attacks
  for each row execute function private.attacks_attacker_wounded();

-- ---- polegli po leczeniu ----

create or replace function private.attacks_army_losses()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_alive jsonb;
  v_count integer;
  v_left integer;
  v_fallen integer;
begin
  if new.outcome_applied_at is not null and new.verified_result is not null
      and new.verification in ('verified', 'mismatch') then
    v_alive := new.verified_result -> 'survivors';
  else
    -- shadow (skutki z wyniku telefonu) albo failed w enforce; porzucony atak bez wyniku telefonu: wszyscy polegli
    v_alive := new.claimed_result -> 'survivors';
  end if;
  for i in 0 .. coalesce(jsonb_array_length(new.attacker_army), 0) - 1 loop
    if new.attacker_squads is null or i + 1 > cardinality(new.attacker_squads)
        or new.attacker_squads[i + 1] is null then
      continue;
    end if;
    v_count := coalesce(private.json_int(new.attacker_army -> i -> 1, 0, 10), 0)::integer;
    v_left := case when jsonb_typeof(v_alive) = 'array'
      then least(greatest(coalesce(private.json_int(v_alive -> i, 0, 10), 0), 0), v_count)::integer else 0 end;
    v_fallen := v_count - v_left;
    -- #108: ranni wracają, w dół, osobno w każdym oddziale (jak Recruitment.wounded_back)
    v_fallen := v_fallen - (v_fallen * new.attacker_wounded_pct) / 100;
    insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
    values (new.id, new.attacker_id, new.attacker_squads[i + 1], v_fallen)
    on conflict (attack_id, squad_id) do nothing;
  end loop;
  return null;
end;
$$;
comment on function private.attacks_army_losses() is
  'Polegli ataku (po powrocie rannych, #108) do castle_army_pending przy wejściu skutków albo po failed w enforce (#427, ADR 0019).';
revoke all on function private.attacks_army_losses() from public, anon, authenticated, service_role;
