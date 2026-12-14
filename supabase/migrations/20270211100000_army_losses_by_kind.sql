-- ADR 0161: polegli ataku nie znikają, gdy oddziału o ich id nie ma albo ma za mało jednostek.
--
-- `private.castle_army_losses` (#427, ADR 0019) odejmował poległych z `private.castle_army_pending` tylko z oddziału
-- o tym samym id, do zera, bez przenoszenia. Spreparowany klient mógł więc przed zapisem zamku przenumerować oddział
-- albo przenieść jego jednostki do nowego oddziału tego samego rodzaju i polegli wracali do armii.
--
-- Teraz reszta poległych (ponad to, co odjął oddział o ich id) schodzi z oddziałów tego samego rodzaju (także z drugiego
-- wpisu o tym samym id):
-- najpierw spoza garnizonu Dworu (zadanie GARRISON = 6), potem z garnizonu, w obu grupach w kolejności zamku.
-- Rodzaj bierze się z wpisu armii ataku (`attacks.attacker_army`) na miejscu oddziału w `attacks.attacker_squads`;
-- bez niego (atak sprzed tych kolumn) reszta przepada jak dotąd. Uczciwy telefon odsyła poległych w ich oddziale
-- (Recruitment.server_data), więc reszty nie ma i nic się dla niego nie zmienia.
--
-- `castles.army_applied` dostaje wpis także dla każdego oddziału, z którego zeszła reszta: [[atak, oddział, odjęci],
-- ...], jeden wpis na parę (atak, oddział), w kolejności pierwszego odjęcia. Telefon (Recruitment.settle_losses)
-- odejmuje je u siebie jak każde rozliczenie bez `held`. Wpis oddziału o id z kolejki jest zawsze, także z zerem.
-- Nowych danych o graczu nie ma.

create or replace function private.castle_army_losses()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_squads jsonb;
  v_garrison bigint[];
  v_attack text[] := '{}';
  v_squad integer[] := '{}';
  v_taken integer[] := '{}';
  r record;
  v_kind bigint;
  v_rest integer;
  v_count integer;
  v_take integer;
  v_at integer;
  v_id integer;
  v_k integer;
  v_pass boolean;
  v_applied jsonb := '[]'::jsonb;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
begin
  -- tylko zapis z telefonu (token gracza, jak bilans surowców #282): rozliczenie wraca w odpowiedzi na ten zapis
  if v_role in ('authenticated', 'anon')
      and jsonb_typeof(new.data -> 'recruitment' -> 'squads') = 'array'
      and exists (select 1 from private.castle_army_pending p where p.player_id = new.player_id) then
    v_squads := new.data -> 'recruitment' -> 'squads';
    -- garnizon Dworu jak w private.attacks_attacker_squads: reszta poległych schodzi z niego na końcu
    select coalesce(array_agg(private.json_int(o.value -> 0, 1, 2147483647)), '{}'::bigint[]) into v_garrison
    from jsonb_array_elements(
        case when jsonb_typeof(new.data -> 'defense' -> 'orders') = 'array'
          then new.data -> 'defense' -> 'orders' else '[]'::jsonb end) as o
    where case when jsonb_typeof(o.value) <> 'array' then false
        when jsonb_array_length(o.value) < 4 then false
        else private.json_int(o.value -> 1, 0, 100) = 6
          and private.json_int(o.value -> 0, 1, 2147483647) is not null end;
    for r in
      with gone as (
        delete from private.castle_army_pending p where p.player_id = new.player_id
        returning p.attack_id, p.squad_id, p.fallen, p.created_at
      )
      select g.*, a.attacker_army, array_position(a.attacker_squads, g.squad_id) as pos
      from gone g left join public.attacks a on a.id = g.attack_id
      order by g.created_at, g.attack_id, g.squad_id
    loop
      v_kind := case when r.pos is not null and jsonb_typeof(r.attacker_army -> (r.pos - 1)) = 'array'
        then private.json_int(r.attacker_army -> (r.pos - 1) -> 0, 0, private.unit_count() - 1) end;
      v_rest := r.fallen;
      -- najpierw oddział o id z kolejki (wpis zawsze, także z zerem), potem ten sam rodzaj: spoza garnizonu i garnizon
      foreach v_pass in array array[null, false, true]::boolean[] loop
        for j in 0 .. jsonb_array_length(v_squads) - 1 loop
          exit when v_rest <= 0 and v_pass is not null;
          if jsonb_typeof(v_squads -> j) <> 'array' or jsonb_array_length(v_squads -> j) < 3 then
            continue;
          end if;
          v_id := private.json_int(v_squads -> j -> 0, 1, 2147483647)::integer;
          if v_id is null then
            continue;
          end if;
          if v_pass is null then
            if v_id <> r.squad_id then
              continue;
            end if;
          -- bez wykluczenia po id: oddział z kolejki ma już tylko to, co zostało, a powtórzone id (spreparowany
          -- zapis, serwer ich nie odrzuca) nie chowa jednostek przed resztą poległych
          elsif v_kind is null
              or private.json_int(v_squads -> j -> 1, 0, 1000) is distinct from v_kind
              or (v_id = any (v_garrison)) <> v_pass then
            continue;
          end if;
          v_count := coalesce(private.json_int(v_squads -> j -> 2, 0, 10), 0)::integer;
          v_take := least(v_count, greatest(v_rest, 0));
          if v_take > 0 then
            v_squads := jsonb_set(v_squads, array[j::text, '2'], to_jsonb(v_count - v_take));
            v_rest := v_rest - v_take;
          end if;
          if v_take > 0 or v_pass is null then
            v_at := null;
            for v_k in 1 .. coalesce(array_length(v_squad, 1), 0) loop
              if v_attack[v_k] = r.attack_id::text and v_squad[v_k] = v_id then
                v_at := v_k;
                exit;
              end if;
            end loop;
            if v_at is null then
              v_attack := v_attack || r.attack_id::text;
              v_squad := v_squad || v_id;
              v_taken := v_taken || v_take;
            else
              v_taken[v_at] := v_taken[v_at] + v_take;
            end if;
          end if;
          exit when v_pass is null;
        end loop;
        -- oddziału o id nie ma: wpis z zerem, żeby telefon wyczyścił swoich czekających poległych
        if v_pass is null and not exists (select 1 from unnest(v_attack, v_squad) x(a, s)
            where x.a = r.attack_id::text and x.s = r.squad_id) then
          v_attack := v_attack || r.attack_id::text;
          v_squad := v_squad || r.squad_id;
          v_taken := v_taken || 0;
        end if;
      end loop;
    end loop;
    for v_k in 1 .. coalesce(array_length(v_squad, 1), 0) loop
      v_applied := v_applied || jsonb_build_array(jsonb_build_array(v_attack[v_k], v_squad[v_k], v_taken[v_k]));
    end loop;
    new.data := jsonb_set(new.data, '{recruitment,squads}', v_squads);
  end if;
  new.army_applied := v_applied;
  return new;
end;
$$;
comment on function private.castle_army_losses() is
  'Przy zapisie zamku odejmuje poległych z castle_army_pending, resztę z oddziałów tego samego rodzaju, i zwraca rozliczenie w army_applied (#427, ADR 0019, ADR 0161).';
revoke all on function private.castle_army_losses() from public, anon, authenticated, service_role;
