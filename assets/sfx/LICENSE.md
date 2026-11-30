# Próbki dźwięku

Każdy plik audio w tym katalogu ma tu źródło i licencję (ADR 0031). Bez próbek z generatorów AI.

| Plik | Źródło | Licencja |
|---|---|---|
| `click.wav` | `tools/make_sfx.py` (synteza w projekcie) | CC0 1.0 |
| `notify.wav` | `tools/make_sfx.py` (synteza w projekcie) | CC0 1.0 |
| `ambient.wav` | `tools/make_sfx.py` (synteza w projekcie): gwar zamku, pętla 8 s | CC0 1.0 |

Podmieniając próbkę na nagranie, zachowaj nazwę pliku (gra wczytuje `res://assets/sfx/<nazwa>.wav`)
i zaktualizuj wiersz w tabeli. Klik powinien trwać krócej niż 0,1 s, a powiadomienie krócej niż 0,5 s
(`tests/test_sound_fx.gd`). Gwar zamku to pętla 4–12 s (import z `edit/loop_mode=2`, czyli zapętlenie
do przodu), plik poniżej 512 KB, z końcem płynnie przechodzącym w początek.
