# ADR 0170: Debug APK na Dysku Google po zatwierdzeniu

- **Status:** przyjęty
- **Data:** 2026-12-16
- **Issue:** brak

## Kontekst

Debug APK leży w GitHub Release i w artefaktach przebiegu `Wydanie`. Właścicielka chce mieć go też w swoim
folderze na Dysku Google, ale tylko gdy to zatwierdzi, jak przy teście wewnętrznym w Google Play
([[ADR/0138-automatyczne-wgrywanie-aab-na-test-wewnetrzny|ADR 0138]]).

Folder jest w „Moim dysku”. Konto usługi nie może tam trzymać plików (Google: brak limitu miejsca, tylko dyski
współdzielone albo OAuth w imieniu człowieka).

## Decyzja

1. Job `drive-debug-apk` w `release.yml` rusza po udanych jobach `apk` i `verify-pack`: z tagu i z ręcznego
   uruchomienia na `main`. Wysyła ten sam APK, który jest w artefakcie.
2. Środowisko GitHub **`google-drive`** wymaga zatwierdzenia właścicielki (Required reviewers) i dopuszcza tylko
   `main` i tagi `v*`.
3. Dostęp to OAuth właścicielki z zakresem **`drive.file`**: token widzi tylko folder wybrany przy logowaniu
   i pliki, które sam wgrał. Klucz z id folderu jest w sekrecie środowiska `DRIVE_OAUTH_JSON`; id nie ma w repo,
   bo repo jest publiczne, a folder może kiedyś być udostępniony linkiem.
4. Wysyła własny skrypt `tools/drive_upload.py`. Plik o tej samej nazwie dostaje nową wersję (link zostaje).
   Build ręczny ma w nazwie skrót commita, więc nie podmienia pliku z wydania.
5. Brak sekretu kończy zatwierdzony job błędem, bo zielony wynik bez pliku by mylił.

## Rozważane opcje

- **Konto usługi**, jak `play-publisher`: odrzucone, nie może mieć plików w „Moim dysku”.
- **Pełny zakres `drive`**: odrzucony, wyciek sekretu otwierałby cały Dysk.
- **Akcja z Marketplace**: odrzucona jak w ADR 0138.

## Konsekwencje

- Jednorazowa konfiguracja właścicielki: `docs/PO-WYDANIU.md`, „Debug APK na Dysku Google”.
- Aplikacja OAuth musi mieć status „In production”; w „Testing” token wygasa po 7 dniach. Wygasa też po
  6 miesiącach bez użycia: wtedy powtarza się logowanie.
- Do Google idzie tylko APK i jego nazwa, bez danych graczy.

## Dotknięte notatki

- [[Serwer]]: krok „Staging” wskazuje APK na Dysku.
