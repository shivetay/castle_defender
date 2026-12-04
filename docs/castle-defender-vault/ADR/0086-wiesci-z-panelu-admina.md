# ADR 0086: Wieści na Tablicy z panelu admina

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #761 (ustalenia w komentarzu „Ustalenia” w #761), uzupełnia [[ADR/0085-tablica-i-wiesci|ADR 0085]] (#707)

## Kontekst

[[ADR/0085-tablica-i-wiesci|ADR 0085]] postawił Tablicę z Wieściami, ale wpisy leżały w kodzie gry
(`NewsBoard.ENTRIES`), więc nowa wieść wymagała wydania APK. Właścicielka chce pisać ogłoszenia w panelu admina
(`castle_defender_admin`). Panel ma dwa wzorce zapisu: prosto do tabeli tokenem admina pod RLS (flagi,
[[ADR/0021-flagi-z-panelu-admina|ADR 0021]], sklep, [[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]]) i przez
Edge Function z `service_role` (poczta, [[ADR/0025-poczta-wladcy|ADR 0025]]). Wieści są wspólne dla wszystkich
graczy i nie dotykają cudzych danych.

## Decyzja

1. **Tabela `public.news`** (migracja `20261206110000_news.sql`): `id` (identity), `published_on` (dzień w
   Europe/Warsaw, domyślnie dziś), `title` 1–24 znaki, `body` 1–240 znaków, bez znaków sterujących (granice jak
   w poczcie), `archived_at`, `created_at`, `updated_at`, `updated_by` (ustawia wyzwalacz).
2. **Zapis jak flagi:** panel pisze prosto do tabeli tokenem admina, RLS wpuszcza tylko `public.is_admin()`. Admin
   dodaje (`published_on`, `title`, `body`) i zmienia (te trzy oraz `archived_at`). `id` nadaje baza i nikt go nie
   zmienia. DELETE nie ma nikt: wpis się archiwizuje (i może wrócić).
3. **Gracz czyta** tylko wpisy niezarchiwizowane z `published_on` ≤ dziś (Europe/Warsaw), bez `updated_by`. Wpis
   z przyszłą datą czeka na swój dzień (planowanie ogłoszeń). Admin widzi wszystkie. `anon` nic.
4. **Poprawka zostawia id**, więc herold nie wraca; nowe ogłoszenie to nowy wiersz.
5. **W kodzie gry zostaje tylko pierwsze ogłoszenie** (id 1, „Tablica przy Dworze”) jako zapas bez sieci; szkic
   „Co nowego” znika. Gra bierze wieści z serwera, potem z kopii `user://news_cache.json`, a bez kopii z kodu.
   Zapisana pusta lista (wszystko wycofane) zostaje pusta.
6. **Pierwsze ogłoszenie wstawia migracja**, z tym samym id i tekstem co w kodzie, więc gracz nie widzi go dwa razy.
7. **Odświeżanie:** po połączeniu i co 15 minut (`NewsBoard.REFRESH_S`), po błędzie ponowna próba po minucie.
   Herold staje od razu po pobraniu wieści o id wyższym niż obejrzane; otwarta lista się odświeża.
8. **Panel:** zakładka „Wieści” (`/admin/wiesci`): lista aktywnych, zaplanowanych i archiwalnych, formularz z
   licznikami 24/240 i datą domyślnie dziś, poprawka w miejscu, „Archiwizuj” i „Przywróć”. Bez podglądu w stylu gry.

## Rozważane opcje

- **Tabela pod RLS z zapisem tokenem admina** (wybrana): najprostszy wzorzec, który panel już zna z flag; brak
  cudzych danych, więc Edge Function niczego nie dodaje.
- **Edge Function jak poczta**: odrzucona; potrzebna tylko przy zapisie poza RLS albo do cudzych wierszy.
- **RPC z listą dla gracza**: odrzucona; filtr widoczności robi polityka RLS, a REST z jawnymi kolumnami wystarcza.
- **Wpisy dalej w kodzie jako pełna lista**: odrzucona; dublowałyby się z bazą. Zostaje jeden wpis jako zapas.
- **Usuwanie wpisów**: odrzucone; archiwizacja zostawia ślad i da się ją cofnąć.

## Konsekwencje

- Nowa wieść nie wymaga wydania. Wieści widzą wszyscy gracze, także starsi klienci po aktualizacji do wersji z #761.
- Dane gracza: żadne nowe. Obejrzane id zostaje na telefonie (`user://news.json`), kopia listy też.
- Bezpieczeństwo: gracz nie dodaje ani nie zmienia wieści, nie pozna uuid admina; `user_metadata` nie daje roli
  admina (testy `supabase/tests/database/news_test.sql`).
- Kolejność wdrożenia: migracja `news` (za zgodą właścicielki), potem panel i klient.

## Dotknięte notatki

- [[Serwer]]: punkt o Wieściach w `public.news`.
- [[Budynki/Gospodarka|Gospodarka]]: wiersz Tablica, źródło Wieści z panelu admina.
