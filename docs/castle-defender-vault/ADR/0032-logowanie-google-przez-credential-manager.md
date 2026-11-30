# ADR 0032: Logowanie kontem Google przez Credential Manager i powiązanie z kontem gościa

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #292 (zakres przeniesiony z #63)

## Kontekst

Od #22 każdy gracz ma anonimowe konto Supabase (gość). Sesja leży tylko na telefonie
(`user://session.json`), więc nowy telefon albo utracona sesja oznacza nowe konto i utratę zamku
(zamek wraca z serwera tylko przy tej samej sesji, `CastleSync`). [[Serwer]] przewidywał
„Google później”. Supabase Auth nie ma dostawcy Play Games Services: PGS daje tylko kod serwerowy,
który trzeba by wymieniać we własnej Edge Function i samemu wystawiać sesję.

## Decyzja

- **Mechanizm:** „Sign in with Google” przez Credential Manager na Androidzie, nie Play Games Services.
  Własna wtyczka Androida `DunholdGoogle` (`tools/android/google_plugin`, eksport `addons/dunhold_google`,
  jak `dunhold_push`) oddaje grze token ID Google. Zależności: `androidx.credentials` 1.3.0 (z
  `credentials-play-services-auth`) i `googleid` 1.1.1.
- **Powiązanie:** gra wysyła token do `POST /auth/v1/token?grant_type=id_token` z `link_identity: true`
  w imieniu gościa. Konto zostaje to samo (ten sam `user_id`, zamek i postęp), tylko przestaje być
  anonimowe. Wymaga `enable_manual_linking` i dostawcy `google` w Supabase.
- **Nonce:** każde logowanie ma losowy nonce (32 bajty z generatora kryptograficznego). Google
  dostaje jego SHA-256, a Supabase surowy nonce i sprawdza skrót z tokenem (`skip_nonce_check = false`).
- **Konto Google ma już inny zamek** (Auth: `identity_already_exists`): gra loguje się tym kontem bez
  powiązania i trzyma jego sesję tylko w pamięci. Gracz widzi pytanie „Na koncie Google jest inny zamek.
  Wczytać?” z ostrzeżeniem „Zamek z tego telefonu przepadnie”. Tak: sesja konta Google trafia na telefon,
  a zamek wraca z serwera tą samą drogą co po reinstalacji (`restore_pending` w `sync.json`). Nie (albo
  zamknięcie panelu): ta sesja jest wylogowana (`/auth/v1/logout?scope=local`), gość zostaje. Wygrywa
  konto Google, gry nie scalamy.
- **To samo konto Google drugi raz** (logowanie zwraca ten sam `user_id`): bez pytania, „połączono”.
- **UI:** w Ustawieniach przycisk „Konto Google” prowadzi do ekranu ze stanem (gość albo połączono)
  i przyciskiem „Zaloguj Google” („Zmień konto” po połączeniu). Nie ma wylogowania, bo połączenie
  jest trwałe. Stopka Ustawień ma jedną linię: stan sieci i wersja.
- **Konfiguracja:** identyfikator klienta OAuth typu Web (publiczny) w `config/supabase.json` jako
  `google_web_client_id`, w CI ze zmiennej repozytorium `GOOGLE_WEB_CLIENT_ID`. Sekret klienta nie
  trafia do gry ani do repo.

## Rozważane opcje

- **Credential Manager + token ID** (wybrana): Supabase sam weryfikuje token i robi powiązanie, więc
  nie piszemy własnego kodu wystawiania sesji. To aktualne API Google na Androidzie.
- **Play Games Services v2:** wymiana kodu serwerowego we własnej Edge Function i własne sesje, czyli
  więcej kodu bezpieczeństwa po naszej stronie. Dałoby osiągnięcia PGS, ale tego nie potrzebujemy.
- **Konflikt: gracz wybiera jeden z dwóch zamków:** więcej UI i zapytań o cudzy zamek, odrzucone.
- **Wylogowanie w Ustawieniach:** zakładałoby nowe konto gościa z pustym zamkiem, odrzucone na teraz.

## Konsekwencje

- Supabase trzyma w `auth.identities` e-mail, imię i identyfikator Google gracza. Gra tych danych nie
  czyta, nie zapisuje we własnych tabelach i nie loguje. Znikają razem z kontem. Polityka prywatności
  musi o tym mówić przed wydaniem.
- Konto powiązane z Google przestaje być anonimowe, więc `purge_inactive_guests` go nie usuwa. Pusty gość
  z nowego telefonu (bez zamku) znika po 7 dniach jak dotąd.
- Po przyjęciu innego konta stare konto gościa z zamkiem zostaje na serwerze (nie jest kasowane), a jego
  token push też.
- Właścicielka konfiguruje poza repo: klientów OAuth w Google Cloud (Web oraz Android z SHA-1 klucza
  podpisu), dostawcę Google i ręczne powiązania w projekcie Supabase oraz zmienną `GOOGLE_WEB_CLIENT_ID`.

## Dotknięte notatki

- [[Serwer]]: Auth z Google przez token ID i powiązanie z gościem.
