# scripts/net/

Klient sieciowy PvP (Supabase). W kliencie **tylko** klucz publishable/`anon` — nigdy `service_role`.

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `supabase_config.gd` | Odczyt `config/supabase.json` (wzór: `config/supabase.example.json`) |
| `supabase_client.gd` | HTTP / REST do API |
| `supabase_session.gd` | Sesja anonimowa, tryb offline |
| `castle_sync.gd` | Synchronizacja zamku i obrony (#23): treści żądań, rewizje, decyzja INSERT/PUSH/PULL; ścieżka resetu zamku `castle_reset` przy „Zacznij od nowa” (#560, ADR 0050, `SupabaseClient.reset_castle`) |
| `attack_start.gd` | Start ataku: seedy terenu i bitwy, kopie zamku i obrony celu-gracza (#166, #25) |
| `attack_finish.gd` | Koniec ataku (#25): treść żądania `finish_attack`, łup przyjęty przez serwer i statusy `verifying` / `failed` (#417); pytanie o sam status (`status_request`, samo `attack_id`) ze statusem `abandoned` (#431) |
| `pending_finish.gd` | Wynik ataku na gracza czekający na serwer w `user://attack_result.json` (#99): przetrwa zamknięcie gry, wraca po połączeniu |
| `verify_wait.gd` | Ataki w weryfikacji na serwerze (#417, ADR 0023) w `user://attack_verify.json`: najwyżej 8, 24 h, odpytywanie ponownym `finish_attack` po 5, 10, 20, 30 s, potem co 60 s; porównanie wyniku serwera z telefonem; nie blokuje nowych ataków. Od #431 także wpis przerwany: atak z planem zatwierdzonym na serwerze trafia tu przed bitwą z samym id, zwykły koniec bitwy go usuwa, a po zgaszonej w trakcie bitwie grze odpytanie o sam status pokazuje wynik rozstrzygnięty przez serwer |
| `push_notifications.gd` | Push (#30, ADR 0012): wtyczka Androida DunholdPush, kiedy pytać o zgodę, format tokenu i treść zapisu do `push_token` (z językiem gry, ADR 0169); plan lokalnych powiadomień o końcu budowy z kolejki (`build_plan`) |
| `google_auth.gd` | Logowanie kontem Google (#292, ADR 0032): nonce, treści żądań `grant_type=id_token` (powiązanie i logowanie), konflikt `identity_already_exists`, komunikaty |
| `google_sign_in.gd` | Wtyczka Androida DunholdGoogle (Credential Manager): token ID Google dla `SupabaseClient.link_google` |
| `launcher_icon.gd` | Zimowa ikona gry na telefonie (ADR 0155): ikona z flag motywu w chwili wyjścia do tła (`GameTheme.winter_icon`) i wywołanie wtyczki Androida DunholdIcon |
| `defense_log.gd` | Ostatnie obrony gracza (#99): zniszczone budynki z `attacks.destroyed` do odbudowy (`Ruins`); historia obron z Edge Function `defense_history` (#29, #328); PD komendanta za obrony z tabeli `defense_xp` (ADR 0163) |
| `attack_replay.gd` | Powtórka obrony (#29): kontrakt `attack_replay`, sprawdzenie armii, seedów i wyniku z serwera |
| `ranking_board.gd` | Rankingi PvP (#27) i PvE (#242): odpowiedź `ranking`, wiersze tabeli, liga wiersza w sezonie (#640) |
| `season_numbers.gd` | Numer sezonu dla gracza bez anulowanych sezonów (LEKCJE L35): lista z `season`, plik `user://season_numbers.json` |
| `season_state.gd` | Liga i sezon w grze (#640): odpowiedź `season` (stan sezonu, własna liga i liczniki, wynik poprzedniego sezonu, uprawnienia), fazy sezonu i odliczanie od zegara serwera |
| `ruler_net.gd` | Władcy gracza (#871, ADR 0112): odpowiedź `rulers` (odblokowani, wybór na sezon, draft top 4), kto wybiera i z kogo, kolejność w drafcie, linia draftu na ekranie „Nowy sezon” |
| `pve_report.gd` | Wyprawa na zamek-bota w rankingu PvE (#242): start i wynik na serwerze, kolejność odpowiedzi, ponowienia |
| `wave_report.gd` | Fala PvE na serwerze (#288, `pve_wave`): start i wynik, kolejność odpowiedzi, ponowienia; nagrodę daje tylko serwer, po samouczku z licznikiem serwera (`reward_wave`), a towary przychodzą z zapisem zamku (`goods_applied`, #843) |
| `target_search.gd` | Dobór przeciwnika (#24): odpowiedź `find_targets`, czyszczenie danych, uzupełnianie botami do 3 celów |
| `error_reports.gd`, `error_logger.gd` | Raporty błędów z gry (#500, ADR 0048): `ErrorLogger` (podpięty przez `OS.add_logger`, Mutex) zbiera błędy skryptów, silnika i shaderów do kolejki `ErrorReports` (deduplikacja z licznikiem, 50 wpisów, paczki po 20, czyszczenie JWT/e-maili/ścieżek); paczki do Edge Function `client_errors` wysyła `SupabaseClient` co 60 s i przy `flush()` |
| `bug_report.gd` | Zgłoszenia błędów od graczy (#452, ADR 0056): kontrakt RPC `submit_bug_report` (opis 10–500 znaków, kategoria, wersja, platforma, język, tryb), wynik odpowiedzi (limit `rate_limited`, brak sieci, odmowa) i komunikaty formularza w Ustawieniach; wysyłkę robi `SupabaseClient.send_bug_report`, bez kolejki |
| `feature_flags.gd` | Flagi z panelu admina (#280, ADR 0021): `public.feature_flags` tylko do odczytu, okno na czasie serwera (nagłówek `Date`), cache `user://feature_flags.json`, domyślnie `feature.*` włączone, reszta wyłączona; `SupabaseClient.is_feature_active(key)` |
| `client_version.gd` | Wymuszenie aktualizacji (#336): kod wersji, polityka `client_version_policy` z serwera i z `user://version_policy.json`, komunikat raz na 24 h, blokada; nagłówek `X-Client-Version` w każdym zapytaniu |

Backend: `supabase/` (migracje, RLS, Edge Functions). Skille: `supabase-security`, `pvp-anti-cheat`, `user-data-privacy`.
Atak na gracza (#240): `SupabaseClient.start_attack` / `finish_attack`, cel z kopii w `scripts/battle/player_castle.gd`.
Sklep w Targu (#408, #577): `scripts/net/shop_net.gd` (katalog `shop_catalog`, odbiór `shop_claim`; typy ofert: surowiec, pakiet, skrócenie budowy; ikony grup i ofert `group_icon`, `icon`, ADR 0066), `SupabaseClient.load_shop` / `claim_offer`.

Zakupy w Google Play (#894, ADR 0167): `scripts/net/billing_net.gd` (kontrakt Edge Function `purchase` i odpowiedzi wtyczki: ceny, zakupy) i `scripts/net/play_purchases.gd` (zgoda serwera, okno Google, potwierdzenie ponawiane 30 s, dokończenie zakupów przy starcie i powrocie), `SupabaseClient.load_purchases` / `start_purchase` / `confirm_purchase`. Złoto i władcę (#1217, produkt `ruler_<id>`) przyznaje tylko serwer.

Reklamy z nagrodą (#33, ADR 0074): `scripts/net/ad_net.gd` (katalog `ad_catalog`, nonce z Edge Function `ad_reward`, odczyt własnego wiersza `ad_rewards` po nonce, okna ×2 z `castle_boosts`) i `scripts/net/rewarded_ads.gd` (przebieg zgoda UMP → wczytanie → nonce → reklama → odczyt wyniku, nad wtyczką `DunholdAds`; co uruchomienie `refresh_privacy` odświeża sam stan zgód UMP bez formularza, a przycisk Prywatność reklam w Ustawieniach jest tylko przy `privacy_required`, ADR 0153; numery błędów UMP i AdMob w komunikacie i w raportach błędów, ADR 0164); `SupabaseClient.load_ads` / `start_ad` / `poll_ad` / `load_boosts`. Bez górnych granic ofert: `ShopNet` niczego nie przycina.

Wieści na Tablicy (#707, ADR 0085; #761, ADR 0086): `scripts/net/news_board.gd` (parser z granicami poczty, kopia listy
w `user://news_cache.json`, pierwsze ogłoszenie w kodzie jako zapas, obejrzane id w `user://news.json`);
`SupabaseClient.load_news` pobiera `public.news` (wpisy z panelu admina) po połączeniu i co 15 minut, sygnał `news_loaded`.

Poczta władcy (#411): `scripts/net/mail_net.gd` (skrzynka `mail_inbox`, odczyt `mail_mark_read`, odbiór `mail_claim`), `SupabaseClient.load_mail` / `claim_mail` / `mark_mail_read`; skrzynka odświeża się po połączeniu i co 15 minut.
Skrzynia Poborcy podatkowego (#372, ADR 0090): `scripts/net/tax_net.gd` (stan `tax_status`, odbiór Edge Function `tax_claim`, granice liczb z migracji), `SupabaseClient.load_tax` / `refresh_tax` / `claim_tax`; stan odświeża się po połączeniu, co 5 minut, po odbiorze i po powrocie do gry, a złoto przychodzi z zapisem zamku (`loot_applied`). Podatek Poborcy (#1037): `SupabaseClient.set_tax_percent` (Edge Function `tax_set`, odpowiedź w `tax_percent_set`), stawka i blokada 24 h w `tax_status` (`TaxNet.Status.percent`, `change_in_s`).

Ochrona nowego gracza (#1124, ADR 0166, ADR 0181): `scripts/net/newcomer_net.gd` (stan `newcomer_protection_left`, rezygnacja `end_newcomer_protection`), `SupabaseClient.end_newcomer_protection`, sygnał `newcomer_loaded`; stan pobiera się po połączeniu i co 5 minut, dopóki ochrona trwa.

Tarcza po obronie (#1234): `scripts/net/attack_shield.gd` (stan `shield_left`, łączy obie ochrony przed atakiem dla tarczy przy portrecie), sygnał `shield_loaded`; stan pobiera się po połączeniu, co 5 minut i po powrocie do gry (`SupabaseClient.refresh_protection`).

Licznik nagród za fale Oblężenia (#1156, ADR 0104): `scripts/net/wave_rewards.gd` (stan `wave_rewards_status`), `SupabaseClient.wave_rewards` / `refresh_wave_rewards`, sygnał `wave_rewards_loaded`; stan pobiera się po połączeniu, co 15 minut, przy otwarciu okna Oblężenia, po fali i po powrocie do gry.

Dar władcy (#49, ADR 0119): `scripts/net/login_reward_net.gd` (Edge Function `login_reward` z akcjami `status`, `claim`, `build`; pola koła bez wag, granice liczb z migracji), `SupabaseClient.load_login_reward` / `refresh_login_reward` / `claim_login_reward` / `apply_login_reward_build`; stan odświeża się po połączeniu, co 10 minut, po odbiorze i po powrocie do gry. Surowce, złoto i towary przychodzą z zapisem zamku (`loot_applied`, `goods_applied`), minuty przyspieszenia od razu z odpowiedzi.

Jeńcy (#1424, ADR 0256): `scripts/net/captives_net.gd` (Edge Function `captives` z akcjami `status` i `send`, liczby jak w migracji), `SupabaseClient.load_captives` / `refresh_captives` / `send_captives`; stan odświeża się po połączeniu, co 10 minut, po rozstrzygniętym ataku, wysłaniu i powrocie do gry. Po braku sieci gra sama powtarza to samo żądanie z tym samym kluczem. Cena 15 zł przychodzi z zapisem zamku (`loot_applied`).
Testy: `tests/test_feature_flags.gd`, `tests/test_error_reports.gd`, `tests/test_shop.gd`, `tests/test_shop_bundles.gd`, `tests/test_supabase_client.gd`, `test_player_castle.gd`, `test_castle_sync.gd`, `test_castle_reset.gd`, `test_attack_start.gd`, `test_attack_finish.gd`, `test_pending_finish.gd`, `test_verify_wait.gd`, `test_verify_interrupted.gd`, `test_target_search.gd`, `test_ranking_board.gd`, `test_pve_ranking.gd`, `test_season_state.gd`, `test_rulers.gd`, `test_replay.gd`, `test_client_version.gd`, `test_mail.gd`, `test_tax_collector.gd`, `test_wave_rewards.gd`.
