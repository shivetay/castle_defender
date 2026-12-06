# .github/

CI/CD i szablony PR.

## Kluczowe pliki

| Ścieżka | Rola |
|---|---|
| `workflows/ci.yml` | Push/PR: wersja, import, kompilacja, smoke, testy logiki; osobny job z testami pgTAP bazy. Pomija push/PR zmieniające tylko `*.md` |
| `workflows/release.yml` | APK / GitHub Release przy `main` i tagach `v*` |
| `workflows/prepare-release.yml` | Ręczne przygotowanie PR-a wydania |
| `workflows/verifier-image.yml` | Obraz workera weryfikacji: w PR budowa + smoke, na `main` push do GHCR (`ghcr.io/shivetay/castle-defender-verifier`) |
| `scripts/run_checks.sh` | Lokalny odpowiednik CI |
| `scripts/run_pgtap.sh` | Testy pgTAP: świeży klaster Postgres 16, zaślepka Supabase, migracje, `pg_prove` |
| `scripts/pgtap_supabase_stub.sql` | Zaślepka platformy Supabase (role API, `auth.users`, `auth.uid()`, granty) |
| `scripts/build_verifier_image.sh` | Budowa obrazu weryfikatora i smoke jak w compose (read-only + tmpfs) |
| `scripts/install_godot.sh` | Pobranie Godota 4.7.2 + weryfikacja SHA-512 |
| `pull_request_template.md` | Szablon opisu PR (w tym sekcja Bezpieczeństwo) |

Przed zgłoszeniem „gotowe” lokalnie uruchamiasz tylko to, czego dotyka zmiana (tabela „Zakres”
w `CLAUDE.md`): sama dokumentacja nie wymaga testów, przy zmianie w `supabase/` wystarcza
`bash .github/scripts/run_pgtap.sh`, a `bash .github/scripts/run_checks.sh` puszczasz przy zmianie
wspólnego kodu albo tych skryptów. CI liczy całość przy każdej zmianie poza `*.md`.
