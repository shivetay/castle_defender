# scripts/

Logika gry w GDScript. Wejście aplikacji: `main.gd` (scena `scenes/main.tscn`).

## Podfoldery

| Folder | Rola |
|---|---|
| `world/` | Świat gracza: teren, budowa, ekonomia, badania, rekrutacja, zapis |
| `battle/` | Deterministyczna bitwa (bez renderu) + boty, plany, pułapki |
| `ui/` | HUD i panele (budowa, atak, obrona, badania, wojsko) |
| `gfx/` | Proceduralne rysowanie i cache tekstur |
| `camera/` | Pan/zoom kamery (gesty) |
| `audio/` | Dźwięki: klik i powiadomienie (#475), gwar zamku (#476) |
| `net/` | Klient Supabase i synchronizacja PvP |
| `server/` | Weryfikacja PvP headless (`VerifyJob`, bez sieci) |

Szczegóły w `README.md` każdego podfolderu. Zasady kodu: `CLAUDE.md` (typowanie, determinizm, grafika).
