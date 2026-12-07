-- Nagrody za ligę (#641, ADR 0108): `public.my_showcase()` jako SECURITY INVOKER.
--
-- Doradca Supabase (`authenticated_security_definer_function_executable`) zgłaszał funkcję SECURITY DEFINER wołaną
-- przez zalogowanych. Własny pokaz nie potrzebuje praw właściciela: gracz czyta swoje `player_rewards` (RLS)
-- i `seasons`, więc funkcja liczy to samo co `private.player_showcase` dla `auth.uid()` z jego uprawnieniami.
-- Reguły muszą zostać zgodne z `private.player_showcase` (test w `league_rewards_test.sql` porównuje oba).

create or replace function public.my_showcase()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'crest_season', c.season,
    'crest_league', c.league,
    'badge_league', c.league,
    'pennant_league', c.league,
    'title_league', t.league))
  from (select 1) as one
  left join lateral (
    select r.season, r.league from public.player_rewards r
    where r.player_id = (select auth.uid()) and r.kind = 'crest'
    order by r.season desc
    limit 1
  ) c on true
  left join lateral (
    select r.league from public.player_rewards r
    where r.player_id = (select auth.uid()) and r.kind = 'title'
      and r.season = (select max(s.number) from public.seasons s where s.status = 'settled')
  ) t on true
$$;
comment on function public.my_showcase() is
  'Nagrody za ligę (#641): to, co gracz z tokenu pokazuje innym; te same reguły co private.player_showcase, z RLS gracza.';
revoke all on function public.my_showcase() from public, anon, authenticated;
grant execute on function public.my_showcase() to authenticated, service_role;
