# ADR 0029: Push o ataku po wyniku workera przez pg_cron i Edge Function

- **Status:** przyjęty
- **Data:** 2026-11-29
- **Issue:** #457

## Kontekst

Push o ataku wysyła dziś tylko Edge Function `finish_attack` ([[ADR/0012-powiadomienia-push-fcm|ADR 0012]]).
`attack_push_claim` wymaga, żeby wołał atakujący, więc w trybie `enforce` push idzie dopiero przy jego odpytaniu
po wyniku workera ([[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]]). Porzucony atak z zatwierdzonym planem
rozstrzyga worker ([[ADR/0018-porzucony-atak-rozstrzyga-serwer|ADR 0018]]), ale nikt nie woła `finish_attack`,
więc obrońca nigdy nie dostaje pusha.

Fakty z kodu przed tą decyzją:

- Worker (`server/verifier/worker.py`) łączy się z Postgresem jako rola `verifier` i woła tylko
  `private.claim_verification` i `private.submit_verification`. Nie robi żądań HTTP.
- Skutki ataku zapisuje `private.apply_attack_outcome` i ustawia `attacks.outcome_applied_at`.
  Porzucony atak zamyka się tam jako `finished`.
- `pg_cron` jest na projekcie (`purge_inactive_guests`), `pg_net` nie był włączony.
- Konto serwisowe FCM leży tylko w sekrecie Edge Functions `FCM_SERVICE_ACCOUNT`.

## Decyzja

1. **`pg_cron` co minutę woła przez `pg_net` nową Edge Function `attack_push`.** Ta zbiera ataki na gracza
   z wynikiem i bez pusha i wysyła je wspólnym kodem z `_shared/fcm.ts`. Worker się nie zmienia.
2. **Uwierzytelnienie wspólnym sekretem.** `attack_push` działa bez weryfikacji JWT (`verify_jwt = false`)
   i przyjmuje tylko żądanie z nagłówkiem `X-Push-Secret` równym sekretowi `PUSH_CRON_SECRET` (co najmniej 32 znaki), porównanym
   w stałym czasie. Ten sam sekret leży w Supabase Vault (`push_cron_secret`), obok URL projektu (`project_url`).
   Gdy w Vault czegoś brakuje, zadanie crona nic nie wysyła. Klient nie ma jak wyzwolić wysyłki.
3. **Okno i limit.** `private.attack_push_due(p_limit)` (tylko `service_role`) bierze ataki na gracza
   (`defender_id is not null`) o statusie `finished` z `outcome_applied_at` z ostatnich **6 h** i `push_sent_at is null`,
   najstarsze pierwsze, najwyżej **100** ataków na wywołanie. Oznacza je jako powiadomione i oddaje tokeny obrońców
   z włączonymi „Atakami” oraz wynik i procent. Starsze zaległe ataki pusha już nie dostają.
4. **Jeden push na atak.** `push_sent_at` łączy obie ścieżki: kto pierwszy oznaczy atak (`finish_attack` albo sweep),
   ten wysyła. `finish_attack` zostaje bez zmian.
5. **Treść jak dotąd**, także dla porzuconego ataku: „Twój zamek został zaatakowany!” i „Obrona odparta (35%)”
   albo „Donżon zdobyty (80%)”, tag `attack`, bez nicku i łupu.
6. **Job `failed` nie daje pusha** (brak `outcome_applied_at`). Obrońca zobaczy raport w grze (#431,
   ADR 0028). Po `requeue_verification` push idzie po nowym wyniku, jeśli zmieści się w oknie 6 h.
7. **Bez pusha do atakującego.** Potwierdzenie albo poprawkę wyniku atakujący dostaje z odpytywania `finish_attack`
   (ADR 0023).
8. **Bez flagi z panelu admina** ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]). Wysyłkę wyłącza brak sekretu
   w Vault albo brak `FCM_SERVICE_ACCOUNT`.
9. Migrację i sekrety (`PUSH_CRON_SECRET` w Edge Functions, `push_cron_secret` i `project_url` w Vault)
   wgrywa właścicielka, na projekt, który wskaże za każdym razem.

## Rozważane opcje

- **pg_cron + pg_net → Edge Function** (wybrana): bez nowego sekretu na VPS, FCM zostaje w Supabase, a push
  zależy tylko od zapisanego wyniku, więc padnięcie workera po `submit_verification` niczego nie gubi.
  Kosztuje opóźnienie do około minuty i włączenie `pg_net`.
- **Worker woła Edge Function z sekretem**: odrzucone. Na VPS trafia nowy sekret, worker dostaje HTTP,
  a push ginie, gdy worker padnie między zapisem wyniku a wywołaniem.
- **FCM bezpośrednio z workera**: odrzucone. Konto serwisowe Firebase poza Supabase i nowe zaufanie do hosta workera.
- **Push do atakującego o potwierdzeniu lub poprawce**: odrzucone na teraz. Odpytywanie z ADR 0023 wystarcza,
  a do Google idzie mniej danych.

## Konsekwencje

- Obrońca dostaje push także o porzuconym ataku i o ataku w `enforce`, gdy atakujący nie odpyta wyniku.
- Nowe rozszerzenie `pg_net`, nowe zadanie `pg_cron` `attack_push` co minutę i nowa Edge Function `attack_push`
  wgrywana z `--no-verify-jwt`.
- Nowe sekrety: `PUSH_CRON_SECRET` (Edge Functions) i dwa wpisy w Vault. Nowych danych o graczu nie ma.
- Przy awarii FCM push przepada, jak w ADR 0012: atak jest oznaczany przed wysyłką.
- Zadanie crona wywołuje Edge Function co minutę także wtedy, gdy nie ma czego wysłać.

## Dotknięte notatki

- [[Backend PvP]]: wiersz „Powiadomienia” mówi o sweepie po wyniku workera.
- [[Serwer]]: sekrety push i wgranie `attack_push`.
- [[Otwarte pytania]]: wpis w „Ustalone”.
