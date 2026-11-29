# ADR 0024: Poczta władcy: wiadomości i nagrody z panelu admina

- **Status:** przyjęty
- **Data:** 2026-11-28
- **Issue:** #411, #422 (część serwerowa; ustalenia w komentarzu „Ustalenia” w #411)

## Kontekst

Właścicielka chce mieć jednokierunkowy kanał do graczy: ogłoszenia i nagrody (np. rekompensaty) wysyłane
z panelu admina (`castle_defender_admin`, ten sam projekt Supabase). Gracz je czyta i odbiera, ale nie
odpisuje. Sklep w Targu ([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]]) ma już wzorzec:
schemat i pgTAP w repo gry, admin to `app_metadata.role = 'admin'` (`public.is_admin()`), odbiór przez Edge
Function z `service_role`, nagroda do `castle_loot_pending`, złoto w `private.ruler_gold_left`. Klient nie jest
zaufany ([[Serwer]]). Nicki graczy nie są unikalne.

## Decyzja

1. **Jedna tabela `public.mail_messages`, wiersz na odbiorcę.** Wysyłka do kilku graczy albo do wszystkich
   rozpisuje się na serwerze na osobne wiersze (fan-out). Kolumny: odbiorca, tytuł, treść, nagroda
   `reward` (4 liczby w kolejności `EconomyConfig.Res`: drewno, kamień, żywność, złoto, albo brak), `created_at`,
   `expires_at`, `read_at`, `claimed_at`, `archived_at`, `sent_by` i `batch_id` (jedna wysyłka).
2. **Treść:** tytuł 1–24 znaki, treść 1–240 znaków, sam tekst bez znaczników. Znaki spoza fontu klient
   rysuje jako „?”.
3. **Nagroda** to pakiet z panelu: każdy surowiec 0..5000 (`MAIL_RES_MAX`), złoto 0..500 (`MAIL_GOLD_MAX`), co
   najmniej jeden większy od 0. Granice sprawdza CHECK w bazie.
4. **Wygasanie:** `expires_at` domyślnie po 30 dniach, najpóźniej po 365. Wiadomość wygasła albo wycofana
   (`archived_at`) znika z poczty i jej nagrody nie da się odebrać. Gracz nie usuwa wiadomości. Admin
   wycofuje wiadomość przez archiwum, nie usuwa jej. Gra pokazuje najwyżej 30 najnowszych.
5. **Wysyłka:** panel woła Edge Function `admin_mail`. Funkcja sprawdza `app_metadata.role = 'admin'`
   użytkownika z tokenu (Supabase Auth) i dopiero wtedy jako service_role woła `public.mail_send` (wysyłka),
   `public.mail_find_players` (gracze po fragmencie nicku albo uuid: nick, epoka, ranking, data założenia,
   czy ma zamek), `public.mail_batches` (ostatnie wysyłki z licznikami) i `public.mail_archive` (wycofanie).
   Te funkcje nie są dostępne dla `authenticated`. Odbiorcy: jeden gracz, lista do 50 graczy albo wszyscy
   (każde konto z zamkiem, także gość, istniejące w chwili wysyłki). Wysyłka zwraca liczbę dostarczonych
   i pominiętych. Gracz nie ma żadnego prawa zapisu do tabeli poza `read_at`.
6. **Limit:** najwyżej 20 wiadomości z nagrodą na odbiorcę na dobę (`MAIL_REWARD_DAILY`). Wysyłka zbiorcza
   pomija graczy z wyczerpanym limitem i podaje ich liczbę.
7. **Odbiór:** Edge Function `mail_claim` woła `public.claim_mail` (tylko `service_role`, id gracza
   wyłącznie z tokenu). Wiadomość musi być własna, z nagrodą, nieodebrana, niewygasła i niewycofana. Blokada
   wiersza gracza szereguje odbiory, a drugi odbiór kończy się `already_claimed`. Jeśli którykolwiek surowiec
   nie zmieści się w magazynie razem z łupem czekającym, serwer odrzuca cały odbiór (`storage_full`). Nagroda idzie
   do `castle_loot_pending`, a złoto z poczty wlicza się do `private.ruler_gold_left`.
8. **Przeczytane** trzyma serwer: gracz zmienia tylko `read_at` własnych wiadomości (grant kolumnowy, RLS),
   wyzwalacz ustawia czas serwera i nie pozwala cofnąć odczytu.
9. **Gracz nie widzi `sent_by`** (uuid admina), tak jak w sklepie.
10. **UI w grze:** przycisk „Poczta” w panelu władcy, mały zwój przy portrecie w HUD-zie, gdy są
    nieprzeczytane wiadomości albo nagrody do odebrania. Skrzynka: lista, po dotknięciu wiadomość z przyciskiem
    „Odbierz”. Poczta działa tylko online.
11. **Odświeżanie:** licznik po połączeniu sesji i co 15 minut online, pełna lista przy otwarciu skrzynki.
    Bez Realtime i pusha.
12. **Bez flagi** z panelu admina ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]).

## Rozważane opcje

- **Wiersz na odbiorcę, fan-out na serwerze** (wybrana): proste RLS „tylko własne”, jeden stan na gracza,
  broadcast to ta sama ścieżka.
- **Szablon broadcastu i osobny stan per gracz**: mniej wierszy, ale złożone RLS i dwa rodzaje wiadomości.
- **Jeden surowiec w nagrodzie (jak sklep)**: odrzucona, rekompensata zwykle obejmuje kilka surowców.
- **Nagroda bez twardego limitu**: odrzucona, literówka albo przejęte konto admina zepsułyby ekonomię.
- **Przeczytane tylko w telefonie**: odrzucona, zwój nie zgadzałby się między urządzeniami.
- **Wysyłka zwykłym INSERT-em admina (REST)**: odrzucona, bulk i limit dobowy potrzebują jednej funkcji.
- **RPC dla admina z `is_admin()` (security invoker)**: odrzucona w implementacji; wysyłka do wszystkich
  z zamkiem i wyszukiwarka wymagałyby odczytu cudzych zamków i kont przez REST dla roli `authenticated`.
  Edge Function z rolą z tokenu daje adminowi tylko te cztery operacje.
- **Częściowy odbiór przy pełnym magazynie**: odrzucona, gracz traciłby resztę nagrody.

## Konsekwencje

- Panel (`castle_defender_admin`) dostaje formularz wysyłki: wyszukiwarka graczy, tryb jeden / wybrani /
  wszyscy z potwierdzeniem, wynik wysyłki i lista wysłanych z wycofaniem. Osobny PR, zależny od migracji gry.
- Dane gracza: wiadomości do gracza (tytuł, treść, nagroda, czasy) kasują się z kontem (cascade przez
  `public.players`). Nowych danych o graczu nie zbieramy.
- Admin dostaje odczyt nicku, epoki, rankingu i daty założenia graczy tylko przez `admin_mail` (`find`).
- Złoto z poczty to nowe źródło złota w `ruler_gold_left` (jak sklep).
- Migrację i `mail_claim` wgrywa się na projekt tylko za zgodą właścicielki.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Poczta władcy”.
- [[Serwer]]: `mail_claim` w liście Edge Functions.
- [[Otwarte pytania]]: wpis w „Ustalone”.
