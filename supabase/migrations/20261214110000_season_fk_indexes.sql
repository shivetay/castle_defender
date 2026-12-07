-- Indeksy kluczy obcych tabel sezonu (#639, doradca Supabase `unindexed_foreign_keys` po wgraniu `seasons`).
--
-- - `season_audit.season`: log jednego sezonu w panelu admina i sprawdzanie klucza przy zmianach `seasons`.
-- - `season_pairs.low`: usunięcie konta kasuje pary kaskadą po `low` i `high`; klucz główny (season, low, high)
--   nie obejmuje samego `low`, a `high` ma już `season_pairs_high_idx`.
-- Bez zmian w danych i uprawnieniach. pgTAP: `supabase/tests/database/seasons_test.sql`.

create index season_audit_season_idx on public.season_audit (season);
create index season_pairs_low_idx on public.season_pairs (low);
