-- #653, #659 (ADR 0063): gracz wybiera skład wyprawy, więc armia ataku nie musi być początkiem listy oddziałów.
--
-- Dotąd do ataku szły pierwsze oddziały zamku (bez garnizonu i zwiadu), a `private.attacks_attacker_squads`
-- przypisywał każdemu wpisowi armii [rodzaj, liczba] pierwszy wolny oddział tego rodzaju. Teraz gracz może
-- zostawić w domu np. 10 toporników i wysłać 5 toporników z innego oddziału, a wtedy pierwszy oddział rodzaju
-- byłby zły: polegli trafiliby do oddziału, który nie walczył.
--
-- Wpis armii dostaje teraz najpierw pierwszy wolny oddział tego rodzaju i tej samej liczby jednostek, a dopiero
-- gdy takiego nie ma (np. kopia zamku na serwerze sprzed zapisu), pierwszy wolny oddział tego rodzaju jak dotąd.
-- Gra (AttackPick.canonical) z oddziałów tego samego rodzaju i liczby wysyła zawsze najwcześniejsze w kolejności
-- zamku, więc przypisanie serwera i gry jest to samo.
--
-- Limity startu (`public.begin_attack`: oddziały epoki, miejsca, utrzymanie, zwiad) się nie zmieniają.

create or replace function private.attacks_attacker_squads()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_own jsonb;
  v_squads jsonb;
  v_garrison bigint[];
  v_used integer[] := '{}';
  v_ids integer[] := '{}';
  v_found integer;
  v_kind bigint;
  v_count bigint;
  v_exact boolean;
  e jsonb;
  s jsonb;
begin
  select c.data into v_own from public.castles c where c.player_id = new.attacker_id;
  v_squads := case when jsonb_typeof(v_own -> 'recruitment' -> 'squads') = 'array'
    then v_own -> 'recruitment' -> 'squads' else '[]'::jsonb end;
  -- garnizon Dworu (zadanie GARRISON = 6) nie idzie do ataku, jak w begin_attack
  select coalesce(array_agg(private.json_int(o.value -> 0, 1, 2147483647)), '{}'::bigint[]) into v_garrison
  from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'defense' -> 'orders') = 'array'
        then v_own -> 'defense' -> 'orders' else '[]'::jsonb end) as o
  where case when jsonb_typeof(o.value) <> 'array' then false
      when jsonb_array_length(o.value) < 4 then false
      else private.json_int(o.value -> 1, 0, 100) = 6
        and private.json_int(o.value -> 0, 1, 2147483647) is not null end;
  -- wpis armii i to pierwszy wolny oddział tego rodzaju w kolejności zamku: najpierw o tej samej liczbie
  -- jednostek (wybór składu, #653), potem dowolny (Recruitment.attack_ids, AttackPick.canonical)
  for e in select x.value from jsonb_array_elements(
      case when jsonb_typeof(new.attacker_army) = 'array' then new.attacker_army else '[]'::jsonb end) as x loop
    v_found := null;
    v_kind := case when jsonb_typeof(e) = 'array' then private.json_int(e -> 0, 0, 1000) end;
    v_count := case when jsonb_typeof(e) = 'array' then private.json_int(e -> 1, 0, 10) end;
    foreach v_exact in array array[true, false] loop
      for s in select y.value from jsonb_array_elements(v_squads) as y loop
        if jsonb_typeof(s) = 'array' and jsonb_array_length(s) >= 3
            and private.json_int(s -> 0, 1, 2147483647) is not null
            and private.json_int(s -> 1, 0, 1000) is not distinct from v_kind
            and coalesce(private.json_int(s -> 2, 0, 10), 0) > 0
            and (not v_exact or private.json_int(s -> 2, 0, 10) is not distinct from v_count)
            and private.json_int(s -> 0, 1, 2147483647) <> all (v_garrison)
            and private.json_int(s -> 0, 1, 2147483647)::integer <> all (v_used) then
          v_found := private.json_int(s -> 0, 1, 2147483647)::integer;
          exit;
        end if;
      end loop;
      exit when v_found is not null;
    end loop;
    v_ids := v_ids || v_found;
    if v_found is not null then
      v_used := v_used || v_found;
    end if;
  end loop;
  new.attacker_squads := v_ids;
  new.server_losses := false;
  return new;
end;
$$;
comment on function private.attacks_attacker_squads() is
  'Przy starcie ataku zapisuje id oddziałów zamku atakującego dla wpisów armii: najpierw ten sam rodzaj i liczba (#427, #653, ADR 0019, ADR 0063).';
revoke all on function private.attacks_attacker_squads() from public, anon, authenticated, service_role;
