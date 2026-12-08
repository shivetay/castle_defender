# ADR 0122: Lista podejrzanych kont z niezgodności weryfikacji

- **Status:** przyjęty
- **Data:** 2026-12-08
- **Issue:** #432 (ustalenia w komentarzu „Ustalenia” w #432; zakładka w panelu admina)

## Kontekst

Worker weryfikacji ([[ADR/0016-weryfikacja-atakow-na-zamki-boty|ADR 0016]], #284) oznacza pojedynczy atak jako `mismatch`,
gdy wynik z telefonu różni się od przeliczonego przez serwer. `private.verification_health` pokazuje tylko łączne
`mismatch_24h`, więc nie widać, które konto regularnie zgłasza inne wyniki niż serwer. To ostatni brakujący punkt
„zgłaszania podejrzanych wyników” z #52 ([[Roadmapa do 1.0]]). Porzucony atak rozstrzygnięty przez serwer
([[ADR/0018-porzucony-atak-rozstrzyga-serwer|ADR 0018]]) już dziś dostaje `verified`, a nie `mismatch`. Wiersze ataków żyją
365 dni ([[ADR/0039-retencja-danych-atakow|ADR 0039]]). Panel admina czyta dane tylko przez RPC sprawdzające `public.is_admin()`.

## Decyzja

1. **Lista liczy się na żywo z `public.attacks`**, bez nowej tabeli: `private.suspicious_players_in(p_days)` i widok
   `private.suspicious_players` (okno 7 dni) do SQL Editora. Okno liczy się od `verified_at`, a gracz jest liczony
   tylko jako atakujący (`attacker_id`).
2. **Próg:** konto trafia na listę przy co najmniej 3 `mismatch` albo co najmniej 20 % `mismatch` przy co najmniej
   5 zweryfikowanych atakach (`verified` + `mismatch`) w oknie. PvP i boty liczą się razem, w osobnych kolumnach.
3. **Wiersz listy:** id konta, aktualny nick (czytany z `players` przy odczycie), `mismatch` PvP i boty, zweryfikowane
   ataki, odsetek, czas ostatniego `mismatch`, jego `sim_version` i id 5 ostatnich ataków z `mismatch`. Sortowanie od
   największej liczby `mismatch`.
4. **Wyniki według `sim_version`** (`verified`, `mismatch`, `failed`, konta z `mismatch`) stoją nad listą. Gdy jedna
   wersja ma dużo `mismatch` u wielu graczy, to błąd wydania, a nie oszust.
5. **Panel admina:** zakładka „Podejrzane konta” (`/admin/podejrzani`) tylko do odczytu, z oknem 7 albo 30 dni. Czyta
   przez `public.admin_suspicious_players(p_days)` i `public.admin_verification_by_version(p_days)`. Są to funkcje
   SECURITY DEFINER, które przed odczytem sprawdzają `public.is_admin()` i rzucają `forbidden` (42501). EXECUTE ma tylko
   `authenticated`. Widok i funkcje w `private` nie mają grantów.
6. **Bez kar:** lista nie banuje, nie blokuje i nie zmienia rankingu. Decyzja o koncie jest ręczna.

## Rozważane opcje

- **Widok liczony na żywo** (wybrana): bez sprzątania, bez nowych danych, kasuje się razem z kontem przez kaskadę ataków.
- **Tabela zapełniana przez `submit_verification`**: odrzucona. Dubluje dane z `attacks` i trzeba by ją czyścić przy
  usunięciu konta i po retencji.
- **Tylko SQL Editor**, bez panelu: odrzucona. Właścicielka chce listy w osobnej zakładce.
- **RPC SECURITY INVOKER z polityką RLS admina na `attacks`**: odrzucona. Wymaga nadania `authenticated` kolumn
  weryfikacji, a wtedy oszust zobaczyłby, który jego atak serwer wykrył, i mógłby sprawdzać, które oszustwa przechodzą.
  Ceną wybranej opcji jest ostrzeżenie doradcy `authenticated_security_definer_function_executable` dla obu RPC.
- **Edge Function z `service_role`** (jak ranking sezonu): odrzucona na teraz. Dochodzi wdrożenie funkcji, a dane są małe.
- **Sam próg liczby `mismatch`** albo **sam odsetek**: odrzucone. Sama liczba nie widzi rzadko grającego oszusta, a sam
  odsetek bez minimum ataków łapie gracza z jednym atakiem.

## Konsekwencje

- Migracja `20261230100000_suspicious_players.sql`: indeks `attacks_verified_at_idx`, `private.suspicious_players_in`,
  widok `private.suspicious_players`, `private.verification_by_version_in` oraz RPC `admin_suspicious_players`
  i `admin_verification_by_version`. Testy: `supabase/tests/database/suspicious_players_test.sql`.
- `docs/PO-WYDANIU.md` (krok 5) mówi, jak przejrzeć listę w SQL Editorze.
- Panel admina (`castle_defender_admin`) dostaje zakładkę „Podejrzane konta”. Wymaga tej migracji, a bez niej pokazuje
  komunikat o brakującej migracji.
- Doradca Supabase pokaże WARN `authenticated_security_definer_function_executable` dla obu RPC (przyjęty, patrz wyżej).

## Dotknięte notatki

- [[Serwer]]: wiersz „Podejrzane konta” w tabeli workera weryfikacji.
- [[Otwarte pytania]]: wpis w „Ustalone”.
- [[Roadmapa do 1.0]]: zgłaszanie podejrzanych wyników.
