# ADR 0138: Automatyczne wgrywanie AAB na test wewnętrzny Google Play

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** brak

## Kontekst

Job `aab` w `release.yml` buduje podpisany AAB (`com.shivetay.dunhold`) z tagu albo ręcznie i zostawia go jako
artefakt. Właścicielka wgrywała go ręcznie w Play Console. Droga wydania z
[[ADR/0124-srodowisko-testowe-i-droga-wydania|ADR 0124]] ma krok 5 „Play, test wewnętrzny” z tym samym AAB,
który pójdzie na produkcję, i zasadę „najpierw serwer, potem telefony” ([[Serwer]] §6).

W Google Cloud (projekt `dunhold-game`) jest włączone Google Play Android Developer API i konto usługi
`play-publisher`, zaproszone w Play Console tylko do Dunholm, bez uprawnień do produkcji i finansów.

## Decyzja

1. Nowy job `play-internal` w `release.yml` wgrywa AAB z artefaktu joba `aab` na ścieżkę **internal**:
   z tagu `v*` zawsze, z ręcznego uruchomienia tylko z zaznaczonym `play_internal` (domyślnie wyłączony).
2. Wydanie ma status **completed** (testerzy dostają je od razu), nazwę równą wersji i opis „Co nowego”
   z `CHANGELOG.md` (`version.py notes`): język pl-PL, bez adresów, numerów PR-ów i znaczników nagłówków,
   najwyżej 500 znaków.
   **Zmiana 2026-12-15 (decyzja właścicielki):** opis pochodzi z `docs/opisy-play/X.Y.Z.md`, pisanego dla graczy
   po polsku i angielsku w PR-ze wydania, i idzie jako pl-PL, en-US i en-GB. Changelog (tylko pl-PL) zostaje, gdy
   pliku nie ma.
3. Wgrywa własny skrypt `tools/play_upload.py` z bibliotekami `google-auth` i `google-api-python-client`
   w przypiętych wersjach (`tools/requirements-play.txt`), a nie akcja z Marketplace. Skrypt nie przyjmuje
   ścieżki `production`; przy błędzie usuwa edycję, więc w Play Console nic nie zostaje w połowie.
4. Klucz JSON konta usługi jest sekretem `PLAY_SERVICE_ACCOUNT_JSON` w środowisku GitHub **`google-play`**,
   które dopuszcza tylko tagi `v*` i wymaga zatwierdzenia przez właścicielkę (Required reviewers). Job po
   tagu czeka na zatwierdzenie, które właścicielka daje po wdrożeniu serwera na produkcję (krok 4 z ADR 0124).
5. Konto `play-publisher` służy tylko do wydań. Weryfikacja płatności (#889) dostaje osobne konto usługi
   z uprawnieniami finansowymi i kluczem tylko w Supabase.
6. Produkcję w Play (etapy 20% → 100%) właścicielka nadal promuje ręcznie w Play Console.

## Rozważane opcje

- **Własny skrypt w `tools/`** (wybrana): kod pod kontrolą repo, testy jednostkowe bez sieci jak przy
  `discord_release.py`, działa też lokalnie z kluczem w `~/.secrets/`.
- **Akcja z Marketplace (np. `r0adkll/upload-google-play`)**: odrzucona, bo kod spoza repo dostawałby klucz
  z dostępem do wydań w Play.
- **Sekret repozytorium**: odrzucony, bo każdy workflow z dowolnej gałęzi mógłby go odczytać.
- **Wgrywanie od razu po tagu, bez zatwierdzenia**: odrzucone, bo AAB z bazą produkcyjną trafiałby do
  testerów przed serwerem na produkcji, wbrew kolejności z ADR 0124.
- **Status `draft`**: odrzucony, bo test wewnętrzny ma być szybki; zatwierdzenie i tak jest w GitHubie.
- **Jedno konto usługi do wydań i płatności**: odrzucone; wyciek klucza z CI nie może dać dostępu do zamówień,
  a wyciek z Supabase do wgrywania wersji.

## Konsekwencje

- Po tagu przebieg `Wydanie` czeka na zatwierdzenie joba `play-internal`; bez niego po 30 dniach wygasa
  i AAB zostaje tylko artefaktem.
- `versionCode` musi rosnąć: Play odrzuca pakiet z kodem nie wyższym niż już wgrany, job kończy się wtedy
  błędem (wersję podbija `version.py bump`).
- Nowa zależność tylko w CI (`requirements-play.txt`), nie w grze. Wersje podbija się ręcznie.
- Właścicielka w ustawieniach repo: środowisko `google-play` (Deployment branches and tags: tylko `v*`,
  Required reviewers: ona) i sekret `PLAY_SERVICE_ACCOUNT_JSON` z zawartością klucza. Bez sekretu job kończy
  się ostrzeżeniem.
- Klucz konta usługi trzyma się tylko w sekrecie GitHuba i lokalnie poza repo; Google sam wyłącza klucze
  znalezione w publicznych repozytoriach.

## Dotknięte notatki

- [[Serwer]]: kroki drogi wydania i kolejności wdrożenia wskazują wgranie AAB przez job `play-internal`
  po zatwierdzeniu.
