-- #648: jednostki tylko do zwiadu nie idą do ataku.
--
-- Gra nie wysyła już Tropicieli i Zwiadowców w armii ataku (`Recruitment.attack_squads`, UnitTypes.in_attack):
-- zwiadowcy chodzą tylko na zwiad (Chata tropicieli). Serwer pilnuje tego samego, żeby zmieniony klient nie
-- dołożył ich do armii: start ataku (`public.begin_attack`, wpis w `public.attacks`) z takim wpisem armii jest
-- odrzucany kodem `bad_army`, jak każda zła armia, i niczego nie zapisuje.
--
-- Stałe gry (UnitTypes): SCOUT_ONLY = [5, 14] (Tropiciel, Zwiadowca).
--
-- Obrona też zmienia skład (zwiad, Wóz, Kopacz, Podpalacz, Taran, Kot, artyleria i Wieża oblężnicza nie bronią
-- zamku), ale bitwę liczy tylko gra i worker weryfikacji packiem `sim_version` ataku (ADR 0008), więc tu nie ma
-- nic z obrony.

create function private.attacks_reject_scouts()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if jsonb_typeof(new.attacker_army) = 'array' and exists (
      select 1 from jsonb_array_elements(new.attacker_army) as x
      where jsonb_typeof(x.value) = 'array' and jsonb_array_length(x.value) >= 1
        and private.json_int(x.value -> 0, 0, 1000) = any (array[5, 14])) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_reject_scouts() is
  'Start ataku z Tropicielem albo Zwiadowcą w armii to bad_army: zwiad nie atakuje (#648).';
revoke all on function private.attacks_reject_scouts() from public, anon, authenticated, service_role;

create trigger attacks_reject_scouts
  before insert on public.attacks
  for each row execute function private.attacks_reject_scouts();
