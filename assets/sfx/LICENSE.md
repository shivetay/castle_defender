# Próbki dźwięku

Każdy plik audio w tym katalogu ma tu źródło i licencję (ADR 0031). Bez próbek z generatorów AI.

| Plik | Źródło | Licencja |
|---|---|---|
| `click.wav` | `tools/make_sfx.py` (synteza w projekcie) | CC0 1.0 |
| `notify.wav` | `tools/make_sfx.py` (synteza w projekcie) | CC0 1.0 |

Podmieniając próbkę na nagranie, zachowaj nazwę pliku (gra wczytuje `res://assets/sfx/<nazwa>.wav`)
i zaktualizuj wiersz w tabeli. Klik powinien trwać krócej niż 0,1 s, a powiadomienie krócej niż 0,5 s
(`tests/test_sound_fx.gd`).
