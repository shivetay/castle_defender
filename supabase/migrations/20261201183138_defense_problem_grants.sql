-- #561: atak na gracza kończył się błędem serwera (`start_attack` → HTTP 500).
--
-- `public.begin_attack` (security invoker, woła go Edge Function `start_attack` jako `service_role`) sprawdza
-- obronę obrońcy przez `private.defense_problem` (migracja `*_defense_sanity.sql`, #421). Ta migracja dała
-- `service_role` tylko `defense_problem`, a funkcje wołane w środku (też security invoker) zostały bez uprawnień
-- dla nikogo poza właścicielem. Postgres odmawiał więc `service_role` z kodem 42501
-- (`permission denied for function squad_ids`). Ataki na zamki-boty nie sprawdzają obrony, dlatego działały.
--
-- Testy pgTAP tego nie złapały: w tej samej transakcji `defense_problem` wołał już właściciel (wyzwalacz zamku
-- security definer), a PL/pgSQL trzyma stan prostych wyrażeń, z już sprawdzonymi uprawnieniami do funkcji, aż do
-- końca transakcji. Test `defense_service_role_test.sql` woła te funkcje jako `service_role` jako pierwszy.
--
-- Tylko `grant execute ... to service_role`. `anon` i `authenticated` dalej nie wywołają żadnej z tych funkcji
-- (revoke z `*_defense_sanity.sql` i `*_manoeuvres_age_three.sql` zostaje; powtarzamy go jawnie).

revoke all on function private.squad_ids(jsonb) from public, anon, authenticated;
revoke all on function private.defense_cell_ok(jsonb, boolean) from public, anon, authenticated;
revoke all on function private.defense_order_ok(jsonb, bigint[]) from public, anon, authenticated;
revoke all on function private.defense_trap_ok(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.trap_limit(jsonb) from public, anon, authenticated;

grant execute on function private.squad_ids(jsonb) to service_role;
grant execute on function private.defense_cell_ok(jsonb, boolean) to service_role;
grant execute on function private.defense_order_ok(jsonb, bigint[]) to service_role;
grant execute on function private.defense_trap_ok(jsonb, jsonb) to service_role;
grant execute on function private.trap_limit(jsonb) to service_role;
