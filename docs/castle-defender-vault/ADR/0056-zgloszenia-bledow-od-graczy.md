# ADR 0056: Zgłoszenia błędów od graczy

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #452 (panel: strona `/admin/zgloszenia` w `castle_defender_admin`)

## Kontekst

Raporty błędów z gry ([[ADR/0048-raporty-bledow-z-gry|ADR 0048]]) zbierają sam log Godota, bez słowa od gracza. Gracze, którzy
nie chodzą na Discord, nie mają jak opisać złego stanu zamku albo dziwnej bitwy. Zgłoszenie zawiera tekst wpisany przez gracza,
więc liczą się prywatność (skill `user-data-privacy`) i to, że klient nie jest zaufany (limity jak w `client_errors`).

## Decyzja

- W Ustawieniach, na ekranie Konto obok „Raporty błędów”, jest przycisk „Zgłoś błąd” (na głównym ekranie dziewiąty przycisk nie
  mieści się nad podpowiedzią i stopką). Formularz ma przełączany rodzaj (`other` „Inne” domyślnie, `crash`, `ui`, `battle`,
  `save`), pole opisu z klawiaturą systemową, licznik znaków, Wyślij i Wróć oraz podpowiedź „Nie wpisuj danych osobowych”.
- Opis ma 10–500 znaków. Kontekst dokleja gra: wersja gry, platforma, język UI (`pl`, `en`) i tryb (`menu`, `build`, `battle`).
  Epokę bierze serwer z `players.age`. Seeda nie ma, bo serwer ma zamek gracza po `player_id`.
- Klient woła RPC `public.submit_bug_report` (REST, rola authenticated, także konto gościa), bez Edge Function. Wyzwalacz
  `private.bug_report_fill` (security definer) ustawia gracza z `auth.uid()`, nick i epokę z `players`, status `new` i czas
  serwera, a z opisu wycina JWT i e-maile (`private.scrub_client_text`).
- Limit: 3 zgłoszenia na konto na godzinę i 10 na dobę. Ponad limit serwer odmawia (`rate_limited`), a gra pokazuje
  „Limit zgłoszeń, spróbuj później”. Bez sieci gra pokazuje komunikat i nic nie kolejkuje.
- Statusy: `new` → `accepted` / `duplicate` / `resolved`. Zmienia je tylko admin (`app_metadata.role = 'admin'`) przez RLS i RPC
  `admin_set_bug_report_status`, a kto i kiedy zapisuje wyzwalacz. Bez notatek admina. Gracz nie czyta nawet własnych zgłoszeń.
- Panel czyta listę przez `admin_bug_reports` (do 200 najnowszych, filtr po statusie i kategorii) z id i nickiem gracza z chwili
  zgłoszenia, bez `service_role`.
- Retencja: zgłoszenia znikają razem z kontem (cascade), a zamknięte (`duplicate`, `resolved`) usuwa
  `private.purge_closed_bug_reports` w pg_cron (codziennie 04:29) 90 dni po zmianie statusu. Otwarte i przyjęte zostają.
- Funkcja nie ma flagi w `feature_flags`.

## Rozważane opcje

- **RPC wołane przez klienta** (wybrana): klient nie wybiera gracza ani statusu, wszystko pilnuje baza, a nie trzeba wdrażać
  kolejnej Edge Function.
- **Edge Function i RPC tylko dla service_role** (jak `client_errors`): odrzucona, bo daje to samo bezpieczeństwo przy większej
  liczbie elementów do wdrożenia.
- **Seed zamku w kontekście**: odrzucona, bo serwer ma go po `player_id`.
- **Notatki admina przy zgłoszeniu**: odrzucona na start; wystarczy status.
- **Retencja wszystkich zgłoszeń**: odrzucona; otwarte zostają do decyzji admina, zamknięte znikają po 90 dniach.
- **Dziewiąty przycisk na głównym ekranie Ustawień**: odrzucona, bo nie mieści się bez zmniejszania przycisków.
- **Flaga w `feature_flags`**: odrzucona, bo flag nie dodajemy z własnej inicjatywy.

## Konsekwencje

- Migrację `20261202160000_bug_reports.sql` wgrywa właścicielka. Do tego czasu RPC zwraca 404 i gra pokazuje „Serwer odrzucił
  zgłoszenie”.
- Panel dostaje stronę `/admin/zgloszenia` z listą i zmianą statusu; odpowiedź graczowi idzie istniejącą pocztą władcy po id gracza.
- Polityka prywatności na stronie panelu opisuje zgłoszenia, a formularz „Bezpieczeństwo danych” w Google Play wymienia
  wiadomości od gracza (zgłoszenia błędów).

## Dotknięte notatki

- [[Serwer]]: zgłoszenia błędów w sekcji klienta.
- [[Otwarte pytania]]: ustalenie w „Ustalone”.
