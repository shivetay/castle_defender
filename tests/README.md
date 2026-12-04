# tests/

Testy headless Godota (logika, determinizm). CI uruchamia je przez `.github/scripts/run_checks.sh`.

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `run_tests.gd` | Runner: zbiera `test_*.gd`, raportuje wynik, exit code |
| `check_compile.gd` | Kompilacja wszystkich skryptów projektu |
| `test_case.gd` | Baza `TestCase` — metody `test_*` → `return true` |
| `test_*.gd` | Przypadki (bitwa, ekonomia, UI, sieć, …) |

## Uruchomienie

```bash
bash .github/scripts/run_tests_parallel.sh   # wszystkie testy, po procesie Godota na rdzeń
godot --headless --path . --script res://tests/run_tests.gd   # wszystkie w jednym procesie, ok. 3× wolniej
# albo pełne CI lokalnie:
bash .github/scripts/run_checks.sh
```

Lokalnie uruchamiaj tylko pliki testów dotknięte zmianą, np.
`godot --headless --path . --script res://tests/run_tests.gd -- test_battle test_economy`.
Które kroki i kiedy całość: tabela „Zakres” w `CLAUDE.md`. Zmiana samej dokumentacji nie wymaga testów.

`run_tests_parallel.sh` dzieli pliki na paczki i puszcza je w osobnych procesach, każdą z własnym
katalogiem `user://` (na Linuksie). Test nie może więc zależeć od innego pliku testów ani od kolejności
plików. Pliki w `user://` nazywaj od pliku testu (`user://test_<nazwa>_...`). Bardzo wolny plik dopisz
do listy `heavy` w skrypcie, żeby dostał własny proces na początku kolejki.

CI dzieli weryfikację na 3 maszyny (`TEST_SHARD=1/3` … `3/3` w `run_checks.sh`). Każda importuje projekt
i liczy trzecią część paczek, a kroki poza testami są rozdzielone między maszyny 1 i 2. Lokalnie
`TEST_SHARD` nie jest potrzebny: bez niego `run_checks.sh` robi wszystko na jednej maszynie.

Wzór nowego testu: skopiuj `test_pixel_canvas.gd`. Godot kończy się kodem 0 nawet po `SCRIPT ERROR` —
sprawdzaj log (robi to `run_checks.sh`).
