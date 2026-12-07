// Zakres rodzaju generała w żądaniach ataku (#596): Generals.count() - 1 w grze i private.general_max() w bazie.
// Tu tylko pierwsza kontrola zakresu; czy generał jest w katalogu i z epoki zamku, sprawdza baza
// (`public.launch_attack`, `private.castle_general`). Nowy rodzaj: podnieś razem z katalogiem w migracji
// (test Godota `test_generals_catalog_matches_server` pilnuje zgodności).
export const MAX_GENERAL = 15;
