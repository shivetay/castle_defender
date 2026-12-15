# Opisy wersji w Google Play

Jeden plik na wydanie, `X.Y.Z.md`, z tekstem „Co nowego” dla graczy. Job `play-internal` w `release.yml`
wysyła go razem z AAB (`tools/play_upload.py`, ADR 0138). Sekcja `## en` idzie też jako ogłoszenie na Discordzie
(`tools/discord_release.py`).

- Plik ma dwie sekcje: `## pl` i `## en`. Angielski tekst idzie jako `en-US` i `en-GB`.
- Każda sekcja ma najwyżej 500 znaków (limit Google). Zwykły tekst, bez linków i numerów PR-ów.
- Pisz o tym, co widzi gracz. Zmiany w CI, testach i dokumentacji pomiń.
- Nazwy z gry po angielsku bierz z `localization/strings.csv`.
- Plik dodaj w PR-ze „Wydanie X.Y.Z”, przed merge'em, bo tag powstaje z tego commita.

Bez pliku do Play idzie polski changelog (tylko `pl-PL`), a job pokazuje ostrzeżenie. Układ i długość plików
sprawdza `tools/test_play_upload.py`.
