# ADR 0048: Raporty błędów z gry w panelu admina

- **Status:** przyjęty
- **Data:** 2026-12-01
- **Issue:** #500 (panel: shivetay/castle_defender_admin#9)

## Kontekst

Dziś w panelu widać tylko logi Supabase po stronie serwera, a błędy skryptów na telefonach graczy giną. Godot 4.7
ma klasę `Logger` (`OS.add_logger()`), która dostaje każdy błąd skryptu i silnika ze stosem. Zebrane dane trafiają
na serwer, więc liczą się w nich prywatność ([[Serwer]], skill `user-data-privacy`) i to, że klient nie jest zaufany
(limity jak w `push_token`, [[ADR/0012-powiadomienia-push-fcm|ADR 0012]]). Retencja działa przez pg_cron jak
w [[ADR/0039-retencja-danych-atakow|ADR 0039]].

## Decyzja

- Gra zbiera błędy z loggera Godota: rodzaje `error`, `script` i `shader`, bez ostrzeżeń (`push_warning`). Crashlytics
  ani osobnych zdarzeń z kodu sieciowego nie ma.
- Zbieranie jest **domyślnie włączone** (art. 6 ust. 1 lit. f RODO, dane techniczne). W Ustawieniach na ekranie
  „Konto Google” jest przełącznik „Raporty błędów”, a wyłączenie od razu czyści kolejkę. Polityka prywatności na
  stronie panelu opisuje te raporty.
- Kolejka jest tylko w pamięci. Ten sam błąd w sesji (rodzaj, komunikat, stos) zwiększa licznik. Kolejka ma do 50 wpisów
  (najstarsze odpadają), a paczka do 20 wpisów. Komunikat ma do 300 znaków, stos do 1500, a licznik do 10 000.
- Wysyłka idzie co 60 s i przy wyjściu z gry, tylko przy sesji Supabase (także sesji gościa). Bez sieci paczka wraca
  do kolejki, a odrzucona przepada. Błąd z samej wysyłki nie wraca do kolejki.
- Klient wycina JWT, e-maile, ciągi hex/base64 od 32 znaków i ścieżki absolutne (`res://` i `user://` zostają),
  a stos to same `plik:linia @ funkcja` bez zmiennych. Serwer przycina pola i wycina JWT i e-maile jeszcze raz.
- Zapis idzie przez Edge Function `client_errors` (id gracza z tokenu) i `public.report_client_errors` (tylko
  service_role): do 100 wierszy na gracza na godzinę, a nadmiar odpada po cichu. Epokę bierze serwer z
  `players.age`. Wersji klienta funkcja nie sprawdza (426), bo błędy starych wersji są potrzebne.
- Wiersz `public.client_errors` ma `player_id` z `on delete cascade` (bez osobnego ID sesji). Gracz niczego nie czyta.
  Admin (`app_metadata.role = 'admin'`) czyta wiersze przez RLS i grupy przez `admin_client_error_groups`.
- Retencja wynosi 30 dni: `private.purge_old_client_errors` w pg_cron co godzinę.
- Funkcja nie ma flagi w `feature_flags`.

## Rozważane opcje

- **Domyślnie włączone z przełącznikiem** (wybrana): dane techniczne bez danych osobowych dają pełny obraz błędów.
- **Zgoda przed zbieraniem**: odrzucona, bo prawie nikt jej nie daje, a dane są techniczne.
- **`player_id`** (wybrana): daje liczbę dotkniętych graczy i wiadomość do gracza z panelu, a kasuje się z kontem.
- **Losowe ID sesji**: odrzucona, bo nie da się policzyć graczy ani do nich napisać, a prywatność zyskuje niewiele.
- **Także ostrzeżenia**: odrzucona, bo to głównie szum.
- **Retencja 7 albo 90 dni**: wybrano 30, bo tyle starcza na porównanie wersji, a nie trzyma danych dłużej, niż trzeba.
- **Flaga w `feature_flags`**: odrzucona, bo flag nie dodajemy z własnej inicjatywy, a gracz ma własny przełącznik.

## Konsekwencje

- Panel dostaje stronę `/admin/bledy` (castle_defender_admin#9) na RLS i RPC z tego repo, bez `service_role`.
- Edge Function `client_errors` i migrację wgrywa właścicielka. Do tego czasu klient dostaje 404 i odrzuca paczkę
  jak każde inne odrzucenie 4xx (bez ponawiania), więc raporty z tego okresu przepadają.
- Bez `debug/settings/gdscript/always_track_call_stacks` stosy w wydaniu mają tylko miejsce błędu. Włączenie tej
  opcji to zmiana `project.godot` za zgodą właścicielki.
- Formularz „Bezpieczeństwo danych” w Google Play musi wymienić dane diagnostyczne (raporty błędów).

## Dotknięte notatki

- [[Serwer]]: raporty błędów w sekcji klienta.
- [[Otwarte pytania]]: ustalenie w „Ustalone”.
