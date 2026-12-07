# supabase/migrations/

Migracje SQL schematu PvP. Każda tabela z danymi gracza: RLS + minimalne granty + testy pgTAP.

Nazwy plików: timestamp + opis (konwencja Supabase CLI). Po zmianie schematu: zielone
`supabase test db` zanim uznasz PR za gotowy. Wgranie na chmurę — wyłącznie za zgodą właścicielki.
Wersja w historii projektu (`supabase_migrations.schema_migrations`) musi być równa numerowi
z nazwy pliku. `apply_migration` z MCP nadaje własny numer, więc po nim popraw wersję w historii
(skill `supabase-security`, punkt 11); inaczej workflow wdrożenia funkcji Edge się zatrzyma.
