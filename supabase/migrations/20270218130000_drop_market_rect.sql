-- Usunięcie nieużywanej funkcji `private.market_rect`. Od Tablicy (#707, `20261205140000_notice_board.sql`) miejsce Targu
-- i Tablicy sprawdza `private.fixed_rect` w `private.check_castle_market`, a tej funkcji nic nie woła.
-- Bez `cascade`: gdyby coś jednak od niej zależało, migracja się zatrzyma.

drop function private.market_rect(jsonb);
