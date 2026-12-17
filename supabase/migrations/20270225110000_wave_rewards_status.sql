-- Licznik nagród za fale Oblężenia po samouczku dla gracza (#1156, ADR 0104).
--
-- Okno Oblężenia pokazuje „Nagrody fal: X/5” i czas do następnej nagrody. Limit dalej egzekwują tylko `begin_wave`
-- i `end_wave` (`20261212110000_pve_endless_rewards.sql`), a ta funkcja liczy to samo okno kroczących 24 h i niczego
-- nie zmienia. Liczby pilnuje `tests/test_wave_rewards.gd` po znaczniku:
-- - ENDLESS_DAILY_REWARDS = 5 nagrodzonych fal po samouczku w ostatnich 24 h (zegar serwera).
--
-- Uprawnienia: gracz czyta z `pve_wave_runs` tylko własne wiersze (RLS) i tylko trzy kolumny potrzebne do licznika.
-- Zapisu przebiegów dalej nie ma. Funkcja działa z prawami gracza (security invoker), jak `tax_status`.
-- pgTAP: `supabase/tests/database/wave_rewards_status_test.sql`.

grant select (player_id, reward_wave, finished_at) on public.pve_wave_runs to authenticated;
create policy "pve_wave_runs: odczyt własnych" on public.pve_wave_runs
  for select to authenticated using (player_id = (select auth.uid()));

-- `daily_limit` null oznacza brak limitu (gra chowa wtedy licznik); `next_in_s` null, gdy nagroda jest dostępna od razu.
create function public.wave_rewards_status()
returns table (
  used integer,
  daily_limit integer,
  next_in_s integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  -- nagrody wracają pojedynczo: następna 24 h po piątej od końca nagrodzonej fali
  select count(*)::integer, 5,
    ceil(extract(epoch from (max(r.finished_at) filter (where r.n = 5) + interval '24 hours' - now())))::integer
  from (select w.finished_at, row_number() over (order by w.finished_at desc) as n
    from public.pve_wave_runs w
    where w.player_id = (select auth.uid()) and w.reward_wave is not null
      and w.finished_at > now() - interval '24 hours') r
$$;
comment on function public.wave_rewards_status() is
  'Licznik nagrodzonych fal Oblężenia po samouczku wołającego gracza z ostatnich 24 h, limit i sekundy do następnej nagrody (#1156). Tylko odczyt; limit egzekwują begin_wave i end_wave.';
revoke all on function public.wave_rewards_status() from public, anon, authenticated, service_role;
grant execute on function public.wave_rewards_status() to authenticated;
