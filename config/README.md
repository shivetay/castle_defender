# config/

Konfiguracja klienta spoza gita (sekrety / lokalne endpointy).

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `supabase.example.json` | Wzór: URL projektu + klucz **publishable** |
| `supabase.json` | Lokalna kopia (w `.gitignore`) — skopiuj ze wzoru |
| `admob.example.cfg` | Wzór identyfikatorów AdMob: App ID i jednostka rewarded (#33, ADR 0074) |
| `admob.cfg` | Lokalna kopia (w `.gitignore`); bez niej eksport bierze testowe id Google, a w CI powstaje ze zmiennych `ADMOB_APP_ID` i `ADMOB_REWARDED_UNIT` |

Nigdy nie commituj `service_role` / `sb_secret_…`. Odczyt w grze: `scripts/net/supabase_config.gd`.
