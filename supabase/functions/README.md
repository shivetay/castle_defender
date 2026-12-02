# supabase/functions/

Edge Functions (Deno / TypeScript) wywoływane z klienta lub crona.

| Funkcja | Rola |
|---|---|
| `start_attack/` | Start ataku (#25): woła `begin_attack`, a przy zamku-bocie z planem `begin_bot_attack` (#413, ADR 0016: plan, generał i `sim_version` zatwierdzone w tej samej transakcji, w odpowiedzi plan, badania, generał i perk do bitwy i weryfikacji) (blokada celu, tarcza, limit startów, zamek-bot tylko odblokowany w kampanii: `409 bot_locked` z `bots_beaten`, #386, armia z zamku w limicie miejsc i utrzymania żywności, #249); zwraca seedy, a przy graczu tylko zarys, donżon i zwiad (`attack_preview`, #28) |
| `finish_attack/` | Koniec ataku (#25): woła `end_attack` (wynik i łup w limitach zapasów i capacity ocalałych, tarcza 8 h od 30%); ponowienie zwraca zapisany wynik; w trybie enforce `200 {"status":"verifying","result":…,"loot":null}` do wyniku workera (klient odpytuje), po nieudanej weryfikacji `200 {"status":"failed"}` (#417, ADR 0023), porzucony albo wygasły atak `410 attack_expired`; treść z samym `attack_id` (bez `result`) to pytanie o sam status własnego ataku bez zapisu w ataku (#431, `attack_status`): `verifying`, `finished` z wynikiem i łupem z serwera (wtedy też push do obrońcy, raz na atak), `failed` albo `abandoned`, cudzy atak `404 attack_not_found`; potem `record_destroyed` zapisuje zniszczone budynki obrońcy (#99), a w tle push do obrońcy (#30, `_shared/fcm.ts`, raz na atak przez `attack_push_claim`) |
| `find_targets/` | Dobór przeciwnika (#24): woła `match_targets` z id gracza z tokenu, zwraca do 3 celów z przedziałem siły obrony (#293, tylko dolna granica) |
| `scout/` | Zwiad na gracza (#28): woła `begin_scout` (Chata tropicieli, S1 i zwiadowcy z zamku na serwerze, naraz jedna misja, 30 na dobę); wynik z seeda serwera, w odpowiedzi tylko czas misji |
| `scout_reports/` | Raporty zwiadu (#28): `scout_reports`, wynik i odsłonięte dane dopiero po końcu misji |
| `launch_attack/` | Zatwierdzenie planu ataku na gracza (#28): pełne kopie zamku i obrony dopiero teraz; `finish_attack` przyjmuje wynik tylko po nim. Zapisuje plan ataku (sprawdzony w `check_plan`) i badania atakującego z jego zamku na serwerze do powtórki (#29) oraz generała ataku (#31: rodzaj z żądania, poziom i perk z zamku na serwerze) i oddaje je klientowi. Przyjmuje wersję symulacji `sim_version` (#354): wersja bez packa na workerze to 409 `unsupported_version` |
| `attack_replay/` | Powtórka obrony (#29): woła `attack_replay` z id gracza z tokenu; tylko obrońca zakończonego ataku dostaje seedy, kopie z chwili startu, armię, plan i badania atakującego |
| `defense_history/` | Historia obron (#328): woła `defense_history` z id gracza z tokenu; 10 ostatnich zakończonych ataków na jego zamek, których skutki już weszły (#431: bez ataku w weryfikacji w enforce), z wynikiem, armią i nickiem napastnika (bez id i nazwy zamku napastnika) oraz znacznikiem powtórki i przedziałem siły obrony zamku napastnika (#293) |
| `ranking/` | Ranking PvP (#27) i PvE (#242): woła `pvp_ranking` (atak albo obrona) albo `pve_ranking` (`pve`) z id gracza z tokenu, zwraca 20 najlepszych z jego epoki i jego wiersz |
| `attack_push/` | Push po wyniku workera (#457, ADR 0029): woła go tylko `pg_cron` co minutę (`private.attack_push_tick` przez `pg_net`) z nagłówkiem `X-Push-Secret` = sekret `PUSH_CRON_SECRET` (bez JWT, `verify_jwt = false`, wgranie z `--no-verify-jwt`); `attack_push_due` oddaje do 100 ataków na gracza ze skutkami z ostatnich 6 h bez pusha, także porzucone ataki (ADR 0018), i wysyła przez `_shared/fcm.ts` |
| `push_token/` | Token push urządzenia (#30, ADR 0012): zapis (`push_token_register`, z przełącznikiem Ataki) albo usunięcie własnego tokenu FCM z id gracza z tokenu JWT, najwyżej 20 zapisów na godzinę (429 `rate_limited`); klient nie ma uprawnień do `push_tokens` |
| `client_errors/` | Raporty błędów z gry (#500, ADR 0048): paczka 1..20 wpisów z loggera Godota, woła `report_client_errors` z id gracza z tokenu (100 wierszy na gracza na godzinę, nadmiar odpada po cichu); bez sprawdzenia wersji klienta, bo błędy starych wersji są potrzebne; treści nie loguje |
| `shop_claim/` | Sklep w Targu (#408): woła `claim_offer` z id gracza z tokenu (oferta widoczna, odnowienie od ostatniego odbioru na zegarze serwera, miejsce w magazynie, przy skróceniu budowy zlecenie w kolejce: `cooldown`, `storage_full`, `no_build`, `offer_unavailable`); surowce i pakiety dopisuje do `castle_loot_pending`, minuty skrócenia do `private.castle_build_bonus` (#577), ponowienie przed odnowieniem nic nie daje |
| `castle_reset/` | „Zacznij od nowa” (#560, ADR 0050): woła `reset_castle` z id gracza z tokenu (usuwa zamek, obronę, łup czekający i zwiad gracza, zeruje epokę i kampanię botów; najwyżej raz na 10 minut: `429 reset_rate_limited`; przy ataku w toku albo w weryfikacji `409 attack_in_progress`); telefon dopiero po odpowiedzi kasuje zapis i zakłada zamek od nowa przez INSERT |
| `pve_wave/` | Fala PvE (#288): start (`begin_wave`, fala od postępu serwera, jedna naraz, 10 startów na 10 minut) i koniec (`end_wave`, wygrana najwcześniej po 5 s, wynik do 10 minut); nagrodę za wygraną dopisuje serwer do `castle_loot_pending`, ponowienie zwraca zapisany wynik |

`_shared/client_version.ts` (#336, ADR 0006): każda funkcja po sprawdzeniu tokenu odpowiada 426
`{"error": "update_required"}`, gdy nagłówek `X-Client-Version` jest niższy niż `min_code` z
`client_version_policy()` albo go brak. Zmiana w `_shared/` oznacza wgranie wszystkich funkcji.

`_shared/fcm.ts` (#30, ADR 0012): wysyłka przez FCM HTTP v1 z kontem serwisowym z sekretu
`FCM_SERVICE_ACCOUNT` (JSON konta serwisowego Firebase, ustawia właścicielka: `supabase secrets set`).
Bez sekretu push się nie wysyła. Do logów tylko kody błędów, bez tokenów urządzeń.

Nowe funkcje: bez sekretów w repo; wynik/łup/ranking nie ufaj payloadom z klienta
(skill `pvp-anti-cheat`).
