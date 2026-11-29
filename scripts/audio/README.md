# scripts/audio/

Dźwięk gry (#475, ADR 0031). Próbki są plikami WAV w `assets/sfx/` (źródło i licencja w `assets/sfx/LICENSE.md`).

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `sound_fx.gd` | `SoundFx`: klik przycisku (`SoundFx.click()` w `_input` paneli) i powiadomienie (`SoundFx.notify()` w `main.gd`), przełącznik z Ustawień, szyna `SFX` |

Testy: `tests/test_sound_fx.gd`. Próbki: `python3 tools/make_sfx.py`.
