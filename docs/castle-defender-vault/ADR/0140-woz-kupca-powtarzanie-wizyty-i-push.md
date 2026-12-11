# ADR 0140: Wóz kupca: zapis wizyty przez RPC, powtarzanie i push o przyjeździe

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #1013 (rozszerza [[ADR/0120-woz-kupca-wizyta-z-panelu-admina|ADR 0120]])

## Kontekst

Zakładka „Wóz” panelu admina nie zapisywała wizyty: `update(...).select("key")` w PostgREST robi `RETURNING
feature_flags.*`, a kolumn `id` i `updated_by` nikt poza serwerem nie czyta, więc zapis padał na grancie (42501).
Do tego każdą wizytę trzeba było ustawiać ręcznie, a gracz nie wiedział, że wóz przyjechał.

## Decyzja

1. **Wizytę zapisuje RPC** `public.set_merchant_visit(przyjazd, odjazd, włączona, powtarzanie)`, tylko dla admina
   (`public.is_admin()`, inaczej `forbidden`), z regułami w bazie (`bad_window`, `bad_repeat`, `visit_too_long`).
   RPC jest `security invoker` (zapis grantami i RLS admina), więc grantów `feature_flags` nie poszerzamy. Serię
   z przeszłym oknem przesuwa najbliższy tick crona (do minuty).
2. **Powtarzanie: brak, co tydzień, co miesiąc**, w `metadata` flagi (`repeat`, `anchor` = pierwszy przyjazd).
   Wizyta trwa tyle, ile pierwsze okno, i jest krótsza niż okres (tydzień < 7 dni, miesiąc < 28 dni). Kolejne wizyty
   liczą się od `anchor` w czasie polskim: miesiąc to ten sam dzień miesiąca (31. → ostatni dzień krótszego miesiąca,
   bez przesuwania serii), godzina zostaje polska także po zmianie czasu.
3. **Okno flagi przesuwa serwer**: `pg_cron` co minutę (`private.merchant_tick`) po odjeździe ustawia
   `starts_at`/`ends_at` na następną wizytę. Gra, `merchant_catalog`, `claim_offer` i „raz na wizytę” (od `starts_at`)
   działają bez zmian, także w starszym kliencie.
4. **Dwa pushe na wizytę**, każdy raz na wizytę (także powtórzoną): przy przyjeździe (do 1 h spóźnienia) i godzinę przed
   odjazdem (tylko gdy wizyta trwa dłużej niż godzinę). Odbiorcy: urządzenia z włączonym przełącznikiem **„Wóz kupca”**
   w Ustawieniach → Powiadomienia (`push_tokens.merchant`, domyślnie włączony, niezależny od „Ataki”; decyzja
   właścicielki). Dotychczasowe urządzenia biorą wartość z Ataków, a zapis tokenu starszego klienta (bez pola
   `merchant`) przełącznika wozu nie zmienia. Wysyłka jak push o atakach
   ([[ADR/0029-push-po-wyniku-workera|ADR 0029]]): tick → `pg_net` → Edge Function `merchant_push` (sekret
   `PUSH_CRON_SECRET`) → `public.merchant_push_due` (tylko service_role) partiami po 500 tokenów z kursorem.

## Rozważane opcje

- **RPC tylko dla admina** (wybrana) zamiast poprawki samego panelu (update bez `select`): reguły powtarzania są w bazie.
- **Przesuwanie okna przez cron** (wybrana) zamiast liczenia wizyty w kliencie: starszy klient działa bez zmian.
- **Osobny przełącznik „Wóz kupca”** w Ustawieniach (wybrana): gracz wyłącza oferty, a ataki zostawia.
- **Ten sam przełącznik co Ataki**: odrzucony; gracz nie wyłączyłby samych ofert.
- **Push do wszystkich tokenów**: odrzucony; gracz musi móc go wyłączyć w grze.
- **Codziennie / co N dni**: odrzucone na teraz.

## Konsekwencje

- Migracja `20270117100000_merchant_visit_repeat_push.sql`, Edge Function `merchant_push`, wspólne `_shared/fcm.ts`.
- Panel admina (`castle_defender_admin`): zakładka „Wóz” woła RPC i ma wybór powtarzania; migrację wgrywa się przed panelem.
- Push o wozie idzie istniejącym kanałem Androida „attacks” (kanały tworzy wtyczka DunholdPush; osobny kanał to zmiana
  wtyczki).
- Dane gracza: jedno pole urządzenia `push_tokens.merchant` (kasuje się z tokenem i kontem) i `push_merchant` w profilu
  na telefonie; `private.merchant_pushes` trzyma tylko początek wizyty, rodzaj i kursor partii (30 dni).

## Dotknięte notatki

- [[Otwarte pytania]]: wpis w „Ustalone” z datą 11.12.2026 i #1013.
