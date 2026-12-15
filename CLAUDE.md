# Reguły pracy z AI: Castle Defender

Ten plik czyta agent AI (Claude Code i inne) na początku każdej sesji. Opis gry i instrukcja
uruchomienia są w `README.md`. Tu są zasady, których agent ma się trzymać.

## Projekt w skrócie

- Mobilna gra 2D pixelart na Androida z asynchronicznym PvP. Zamki rozwijają się przez epoki,
  od grodu do twierdzy z czasów napoleońskich.
- **Godot 4.7 (testowane na 4.7.2), GDScript, renderer GL Compatibility.** Wersja jest w `config/features`
  w `project.godot`. Nie podnoś jej i nie używaj API z nowszych wersji bez zgody właściciela.
- Logiczna rozdzielczość to 320×180 ze skalowaniem całkowitym i filtrem `Nearest`.
- Backend PvP (Supabase) pojawi się dopiero w etapie 8.

## Zasady nadrzędne

1. **Cała grafika powstaje w kodzie.** Nie dodawaj PNG, spritesheetów, fontów ani assetów
   z generatorów AI. Wyjątek to `icon.svg`. Dźwięk to krótkie pliki audio w `assets/sfx/`
   (ADR 0031), każdy ze źródłem i licencją w `assets/sfx/LICENSE.md`, bez próbek z generatorów AI.
2. **Kolory biorą się wyłącznie z palet** w `scripts/gfx/palette.gd`. Nowy kolor dodajesz
   do palety epoki, a nie jako `Color(...)` wpisany w kod rysujący. Wyjątek: przezroczystość
   koloru z palety, np. `Color(Palette.SHADOW, 0.8)`.
3. **Grafika i świat są deterministyczne.** Losowość idzie przez `PixelCanvas.hash2()` albo
   `RandomNumberGenerator` z jawnym seedem, nigdy przez `randi()` lub `randf()` bez seeda.
   Asynchroniczne PvP opiera się na tym, że ten sam seed i te same dane dają zawsze ten sam
   zamek i ten sam przebieg bitwy.
4. **Piksele muszą być ostre.** Pozycje, rozmiary i ruch kamery są w całych pikselach logicznych.
   Nie używaj ułamkowego skalowania, rotacji sprite'ów ani filtrowania tekstur. Zoom tylko 1×/2×,
   plus 0,5× mapy jako świadomy wyjątek właściciela (oddalenie, środek kamery w parzystych pikselach).
5. **Pracuj etapami.** Jeden etap planu MVP to jedna spójna zmiana. Po etapie zaktualizuj
   sekcje „Stan” i „Następny etap” w `README.md`. Nie zaczynaj kolejnego etapu bez zgody.

## Styl kodu (GDScript)

- Typuj wszystko: pola, parametry i wartości zwracane. `:=` stosuj tylko wtedy, gdy prawa
  strona ma znany typ statyczny. Dla Variantów (`Dictionary.get`, `get_node`) podaj typ jawnie
  albo rzutuj przez `as`.
- W kodzie typowanym używaj `mini/maxi/clampi/absf` itd. zamiast `min/max/clamp/abs`.
- Nazwy klas, funkcji i zmiennych są po angielsku. Komentarze `##` i teksty w UI są po polsku,
  jak w istniejącym kodzie.
- Funkcje rysujące to `static func` w `PixelCanvas` (lub w pokrewnych klasach w `scripts/gfx/`).
  Przyjmują `Image` i punkt zaczepienia, nie trzymają stanu.
- Wcięcia tabulatorami (`.editorconfig`). Pliki `.tscn` i `project.godot` edytuj ręcznie tylko
  minimalnie i zachowuj ich format.
- **Martwy kod usuwasz zawsze, w tej samej zmianie.** Gdy zmiana sprawia, że funkcja, gałąź `if`,
  stała, sygnał, pole, parametr albo test nie mają już wywołań ani sensu, kasujesz je razem z wywołaniami,
  komentarzami i testami, które ich dotyczą. Nie zostawiasz kodu „na później”, zakomentowanego ani za
  flagą `false`. Martwy kod spoza zakresu zmiany wymieniasz w opisie PR i usuwasz osobnym PR-em.

## Wydajność na telefonie

- `Image.set_pixel()` jest wolne. Generuj tekstury raz (przy starcie, przy zmianie budynku)
  i trzymaj je w cache jako `ImageTexture`. Nie generuj ich co klatkę.
- `_process()` służy do wizualiów, `_physics_process()` do symulacji. Docelowo 60 FPS
  ze stałym zapasem na throttling.
- Logika bitwy powinna działać bez renderowania, w stałym kroku czasu. Dzięki temu da się ją
  odtworzyć i zweryfikować przy PvP.

## Dotyk i UI

- Główne wejście to dotyk (`InputEventScreenTouch`/`ScreenDrag`). Mysz działa tylko przez
  emulację.
- Cele dotyku mają co najmniej 12×12 px logicznych. Ważne przyciski nie stoją przy krawędziach,
  bo przeszkadzają wcięcia ekranu i gesty systemowe.
- Tekst używa fontu 8 px. Sprawdzaj, czy mieści się w 320 px szerokości.
- **Wiki aktualizujesz razem z treścią gry.** Wiki w Ustawieniach (`scripts/ui/wiki_text.gd`, `WikiPanel`, #803)
  to miejsce, gdzie gracz szuka informacji. Hasła liczą się z danych (`UnitTypes`, `BuildingTypes`, `GoodsConfig`,
  `Generals`, `UnitTypes.ADVANTAGE`), więc nowa jednostka, budynek, towar albo generał pojawi się sam. Ręcznie
  dopisujesz to, czego dane nie mówią: nową regułę walki (jak drzewce, bełty), nową klasę, nowy dział, opis budynku
  w `BuildPanel.DESCRIPTIONS`, a przy zmianie mechaniki poprawiasz zdania w `WikiText`. Hasła jednostek mają liczby
  tylko w liniach oddziału (ludzie) i kosztu miejsca (#919), reszta jest bez liczb (decyzja właścicielki).
  Każda taka zmiana poprawia też `tests/test_wiki.gd`.

## Weryfikacja przed zgłoszeniem „gotowe”

Całość uruchamia `bash .github/scripts/run_checks.sh` (to samo robi CI). Godota w kontenerze
instaluje `bash .github/scripts/install_godot.sh`.

### Zakres: tylko to, czego dotyka zmiana

Lokalnie nie puszczasz całości z nawyku. Uruchamiasz tylko kroki i testy, na które diff
(`git diff --name-only origin/main...`) może wpłynąć. Pełny zestaw i tak przechodzi w CI przy każdym
PR-ze i pushu na `main`, który zmienia coś poza `*.md`, `docs/`, `.claude/` i `.cursor/` (`paths-ignore`
w `ci.yml`), więc CI jest siatką bezpieczeństwa, a nie powodem, by lokalnie liczyć wszystko. Push na gałąź
bez otwartego PR-a CI nie uruchamia; gdy potrzebujesz wyniku przed PR-em, puść CI ręcznie (`workflow_dispatch`).

| Diff dotyka | Co uruchomić |
|---|---|
| Tylko `*.md`, `docs/` (vault, ADR-y), `.claude/skills/`, `.cursor/`, komentarze w `.github/` | Nic. Testy nie są potrzebne |
| `CHANGELOG.md`, wersji w `project.godot` lub presecie | Krok 1 (`tools/version.py check`) |
| `tools/*.py` | Testy narzędzi: `python3 -m unittest discover -s tools -p "test_*.py"` (bez Godota) |
| `scripts/`, `scenes/` (GDScript, sceny) | Kroki 2–4, a z kroku 5 tylko testy dotkniętych klas: `run_tests.gd -- test_<a> test_<b>`. Przy zmianie kosztów także `python3 -m unittest discover -s tools -p "test_server_spend.py"` |
| Tylko wygląd: rysowanie i układ ekranu w `scripts/ui/`, ikony i glify w `scripts/gfx/` (bez zmian logiki gry) | Kroki 2–4 i zrzut ekranu z Godota. Testów logiki (krok 5) nie puszczasz, także przy zmianie w `PixelUi`, `PixelIcons` czy `PixelFont`; całość sprawdza CI |
| `tests/test_<nazwa>.gd` | Kroki 2–3 i ten jeden plik testów |
| `scripts/battle/`, `server/verifier/` (symulacja, weryfikacja) | Jak wyżej plus pack weryfikacji: `build_verify_pack.sh --check build/verifier` |
| `supabase/` | `bash .github/scripts/run_pgtap.sh`, testy Godota tylko przy zmianie w `scripts/net/` |
| `project.godot`, `export_presets.cfg`, `.github/scripts/`, `.github/workflows/`, `tests/run_tests.gd`, `tests/test_case.gd`, `tests/check_compile.gd`, klasy bazowe (`PixelCanvas`, `Palette`, `Economy`, `SaveGame`) | Całość: `run_checks.sh` |

Testy dotkniętych klas znajdujesz po nazwie: `grep -rlE "NazwaKlasy|nazwa_pliku" tests/` dla każdej
zmienionej klasy (`class_name`) albo pliku. Gdy wyników jest bardzo dużo albo nie masz pewności, co
zależy od zmiany, puść całość. W podsumowaniu i w PR piszesz, co uruchomiłeś, a co pominąłeś i dlaczego
(np. „tylko dokumentacja, bez testów”).

Zmiana wizualna nie uruchamia całego zestawu testów logiki, bo przebudowa ekranów (#673) idzie wieloma małymi
PR-ami i pełny zestaw przy każdym kosztuje kilka minut. Testy w `tests/`, które sprawdzają układ ekranu
(prostokąty, mieszczenie się tekstu), poprawiasz razem ze zmianą, ale ich nie puszczasz; czerwone wyjdą w CI
i poprawiasz je kolejnym commitem. Gdy zmiana dotyka też danych, stanu albo sygnałów (np. nowe pole w zapisie,
inna kolejność zleceń), to nie jest już zmiana wizualna i obowiązuje wiersz `scripts/`.

### Kroki pełnej weryfikacji

1. `python3 tools/version.py check`: wersja zgodna w projekcie, presecie i changelogu.
2. `godot --headless --path . --import` (rejestruje `class_name`).
3. `godot --headless --path . --script res://tests/check_compile.gd`: kompilacja wszystkich skryptów.
4. Test dymny: 300 klatek bez `SCRIPT ERROR` i `ERROR:` w logu. Godot kończy się kodem 0 nawet
   po błędach, więc nie ufaj samemu kodowi wyjścia.
5. `bash .github/scripts/run_tests_parallel.sh`: testy logiki równolegle, po procesie Godota na rdzeń
   (`run_tests.gd` bez argumentów robi to samo w jednym procesie, ok. 3× wolniej). Nowa logika
   (generator, ekonomia, symulacja bitwy) dostaje test w `tests/test_<nazwa>.gd` (`extends TestCase`,
   każda metoda kończy się `return true`). Determinizm testujesz wprost: ten sam seed daje identyczny wynik.

Jeśli Godota nie ma, napisz to wprost w podsumowaniu i nie twierdź, że kod działa.
Czego nie da się sprawdzić bez telefonu (dotyk, FPS, APK), zostaje do ręcznego testu właściciela.

## Git, wersje i współpraca

- **Changelog generuje się ze scalonych PR-ów** (`tools/changelog.py`). Nie dopisuj zmian ręcznie
  do `CHANGELOG.md`. Tytuł PR jest wpisem w changelogu, więc pisz go po polsku, krótko,
  z perspektywy gracza albo procesu, bez prefiksu typu („Kamera: przesuwanie po szczypaniu”,
  a nie „fix/kamera”). PR do ticketu z GitHuba ma na końcu tytułu numer issue w nawiasie
  („Konnica: manewr Na machiny (#692)”); changelog dopisze za nim numer PR-a. Podsekcję wybiera prefiks gałęzi (`feat` → Dodane, `fix` → Naprawione,
  reszta → Zmienione) albo etykieta PR (`dodane`, `zmienione`, `naprawione`, `usuniete`).
  Etykieta `bez-changelogu` pomija PR. Ręczny wpis w „Nieopublikowane” to wyjątek dla zmian
  spoza PR-ów.
- Wersji nie zmieniasz ręcznie. Wydanie przygotowuje workflow „Przygotuj wydanie” albo
  `python3 tools/version.py bump`. Tag `v*` po merge'u PR-a „Wydanie X.Y.Z” tworzy sam
  workflow „Tag wydania”. Ręcznie tagi `v*` i wydania tworzysz wyłącznie na prośbę właściciela,
  bo tag od razu tworzy GitHub Release.
- Commity po polsku, w trybie rozkazującym lub z prefiksem etapu, np. `Etap 2: generator terenu 64×64`.
- Małe, logiczne commity.
- **PR-y agent tworzy sam:** po wypchnięciu skończonej, zweryfikowanej zmiany otwiera PR do `main`
  (albo do gałęzi bazowej, gdy odbił od niescalonej gałęzi, patrz niżej)
  z opisem (co, dlaczego, jak sprawdzone, czego nie dało się sprawdzić) i linkiem do issue
  (`Closes #N` tylko wtedy, gdy merge faktycznie domyka issue). Gdy gałąź zależy od innej
  niescalonej gałęzi, pisze to w opisie.
- **Agent zawsze obserwuje swoje PR-y** (komentarze, review, wyniki CI) aż do merge'a albo zamknięcia.
  Poprawia uwagi z review i błędy CI kolejnymi commitami na tej samej gałęzi i odpowiada
  w wątku, co zmienił. Testów nie wyłącza, a historii gałęzi nie przepisuje.
- **Gałęzie mają tylko opisowe nazwy** w formacie `<typ>/<krótki-opis>`, małymi literami
  w kebab-case, bez polskich znaków. Typ to `feat`, `fix`, `ci`, `docs`, `chore`, `refactor`
  albo `test`. Przykłady: `feat/etap-3-budynki-epoki-i`, `fix/android-etc2-astc`,
  `ci/apk-przy-pushu-na-main`. Losowe nazwy, takie jak `claude/serene-edison-5gql30`, są zakazane.
  Jeśli sesja dostała taką gałąź, utwórz od aktualnego `main` gałąź opisową, pracuj na niej
  i tam pushuj. Jedna gałąź to jedna spójna zmiana (etap, poprawka, zmiana CI).
- **Powiązane funkcje odbijasz od istniejącej gałęzi.** Gdy nowa zmiana korzysta z kodu
  niescalonej gałęzi (swojej albo cudzej) albo dotyka tych samych plików, tworzysz nową gałąź
  od tej gałęzi, a nie od `main`. Nie kopiujesz jej kodu do osobnej gałęzi, bo dubluje to kod
  i rodzi konflikty. W opisie PR podajesz gałąź (i PR), od której zależy. Od `main` odbijasz
  tylko zmiany niezależne.
- **PR odbitej gałęzi idzie do gałęzi, od której ją odbiłeś.** Base takiego PR to gałąź bazowa,
  a nie `main`, więc diff pokazuje tylko nową zmianę, a merge trafia najpierw do gałęzi bazowej.
  Zmiany z gałęzi bazowej (także z `main`) wciągasz do odbitej merge'em, nie rebase'em. Gdy gałąź
  bazowa trafi na `main`, przestawiasz base PR na `main` (GitHub robi to sam, gdy gałąź bazowa
  zostanie usunięta po merge'u).
- **Stos gałęzi scala się od góry.** Najpierw PR odbitej gałęzi idzie do bazowej, dopiero potem
  bazowa do `main`. Odwrotnie squash bazowej do `main` gubi to, co później trafi do bazowej
  (tak zgubił się Podkop, #559). W opisie PR bazowej agent pisze, które odbite PR-y czekają na nią
  i że trzeba je scalić wcześniej. Gdy bazowa trafiła na `main` przed odbitą, agent przestawia
  base odbitego PR na `main` i wciąga `main` merge'em, a gdy odbity PR już się scalił do bazowej,
  zakłada od niej gałąź z merge'em `main` i nowy PR do `main`.
- **Merge do `main` robi wyłącznie właściciel.** Agent nie merguje, nie pushuje na `main`
  i nie zamyka issues, których kod nie trafił jeszcze na `main`.
- **Najpierw zapytaj**, gdy chodzi o: decyzje projektowe gry (balans, mechaniki, kolejność etapów),
  zmianę wersji Godota, nowe addony lub zależności, zmiany w `export_presets.cfg` i ustawieniach
  wyświetlania w `project.godot`.
- **Flagi z panelu admina** (`public.feature_flags`, ADR 0021): nowej treści ani funkcji nie chowasz za flagą
  z własnej inicjatywy. Flagę dodajesz tylko wtedy, gdy wprost każe to zadanie albo właścicielka. Gdy nie masz
  pewności, czy zmiana ma iść za flagą (oferta, event, funkcja do wyłączania bez APK), zapytaj przed kodem.
- **Nowy wydatek w grze wymaga serwera.** Każdy koszt w surowcach (`economy.spend`) musi znać bilans zapisu zamku
  w `supabase/`, inaczej serwer odrzuca uczciwy zapis (`economy_hidden`) i cofa graczowi zamek. Migracja i test pgTAP idą
  w tym samym PR; pilnuje tego `tools/test_server_spend.py` (LEKCJE, L5).
- **Błąd zostawia lekcję.** Przed zmianą limitów serwera, kosztów, produkcji towarów, tolerancji albo kredytu przeczytaj
  `docs/LEKCJE.md`. Poprawka błędu z produkcji, logów albo regresji dopisuje do niego strażnika i regułę według
  procesu z tego pliku, w tym samym PR.
- **Niejasne się grilluje.** Po przeczytaniu ticketu, przy niejasnej prośbie i przed każdą decyzją
  projektową agent uruchamia skill `grilling`: sam ustala fakty (issue, kod, vault, ADR-y), pyta
  w rundach z rekomendacją przy każdym pytaniu i nie pisze kodu przed potwierdzeniem. Przy tickecie
  zawsze co najmniej jedna runda. Ustalenia idą do komentarza w issue, a decyzje trudne do odwrócenia
  do ADR-a (skill `adr`, `docs/castle-defender-vault/ADR/`), na podstawie którego aktualizuje się
  vault. Mapa przepływu: `docs/PRACA-Z-AI.md`.

## Bezpieczeństwo

Od etapu 9 gra trzyma dane graczy w Supabase, więc bezpieczeństwo ma pierwszeństwo przed
wygodą i tempem. Szczegóły są w skillach `supabase-security`, `pvp-anti-cheat`,
`user-data-privacy` i `security-review`; wczytaj je przy każdej pracy, której dotyczą.

- Nigdy nie commituj keystore'ów, haseł, kluczy Supabase ani `.env` (są w `.gitignore`;
  nie obchodź tego). Sekretów nie wklejaj też do PR, issue ani komentarzy.
- Klient nie jest zaufany. Wynik ataku, łup, ranking, tarcze i nagrody liczy albo weryfikuje serwer
  (deterministyczna powtórka symulacji). W kliencie jest tylko klucz publishable/`anon`, nigdy
  `service_role`.
- Każda tabela w Supabase ma RLS, jawne i minimalne uprawnienia (także na kolumnach) oraz testy
  pgTAP w `supabase/tests/database`: właściciel tak, obcy gracz nie. Zmiana schematu bez zielonych
  testów RLS nie jest gotowa.
- Migracje i funkcje Edge wgrywa CI: workflow „Wdrożenie Supabase” (`deploy-supabase.yml`, ADR 0124) sam po
  merge'u na `main` na projekt testowy, a na produkcję po ręcznym uruchomieniu z `target: production`
  i zatwierdzeniu właścicielki. Agent migracji nie wgrywa: kończy na PR-ze z migracją i zielonymi testami pgTAP,
  a w opisie PR pisze, że migrację wgra CI po merge'u. Ręczne zmiany na projekcie w chmurze (MCP, Dashboard)
  to wyjątek na awarię CI, wyłącznie za zgodą właścicielki, za każdym razem, z nazwą projektu; wtedy po
  `apply_migration` od razu poprawiasz wersję w historii (skill `supabase-security`, punkt 11). Po wdrożeniu
  uruchom doradców (`get_advisors`).
- Dane graczy: zbieraj tylko to, czego gra potrzebuje, każde nowe pole opisz w PR i kasuj je razem
  z kontem. Bez danych osobowych, tokenów i całych odpowiedzi API w logach (`print`, `push_warning`).
- Nowe usługi zewnętrzne (reklamy, push, logowanie Google) i zmiany uprawnień Androida
  w `export_presets.cfg` wymagają zgody właścicielki i opisu, jakie dane wysyłają.

## Review

Każde review (Twojego PR przed zgłoszeniem i cudzego) zaczyna się od bezpieczeństwa, według
skilla `security-review`, a dopiero potem sprawdza poprawność, testy i styl. Review robi Claude
Code albo Cursor: Cursor dostaje te same zasady przez `.cursor/rules/castle-defender.mdc`
(agent) i `.cursor/BUGBOT.md` (Bugbot), które odsyłają do tego pliku i do skilli
w `.claude/skills/`. Zmieniając zasady review, zmieniasz je tutaj i w skillach; pliki w `.cursor/`
tylko do nich odsyłają, więc aktualizujesz je, gdy zmienia się lista skilli albo wagi uwag.

- Uwagi oznaczaj wagą: 🔴 krytyczne (blokuje merge), 🟠 ważne (poprawić przed merge),
  🟡 drobne. Wyciek sekretu, tabela bez RLS lub z polityką bez warunku na właściciela, zmiana
  cudzych danych i wynik/łup ustawiany przez klienta to zawsze 🔴.
- Każdą uwagę 🔴/🟠 opisz konkretnie: plik i linia, scenariusz nadużycia i propozycja poprawki.
- PR, który dotyka `supabase/`, kodu sieciowego, zapisu gry, logowania, CI albo
  `export_presets.cfg`, ma w opisie sekcję „Bezpieczeństwo” (szablon PR): co klient może, a czego
  nie, i jak to sprawdzono. Przy takim diffie uruchom też `/security-review`.
- Uwagi z review bezpieczeństwa poprawiasz zawsze, także oznaczone jako drobne; nie odkładasz
  ich bez zgody właścicielki.

## Skille AI

W `.claude/skills/` jest 15 własnych skilli (4 bezpieczeństwa, 9 pracy z AI, 1 projektowania UI i 1 postów w mediach społecznościowych; trzy ostatnie grupy po angielsku)
i 15 skilli skopiowanych z
[gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills)
(Apache-2.0, commit `c6ca6c4`, licencja i NOTICE obok). Claude Code wczytuje je sam, gdy pasują
do zadania. Są pisane pod Godot 4.7, czyli pod naszą wersję.

| Skill | Do czego tutaj |
|---|---|
| `godot-gdscript` | typowanie, gotchas, skrypt sprawdzający kompilację |
| `godot-gdscript-headless-testing` | runner testów z poprawnym kodem wyjścia, CI |
| `godot-nodes-scenes`, `godot-signals-groups`, `godot-resources` | sceny, sygnały, dane jako `Resource` |
| `godot-tilemap` | siatka budowy (etap 2), jeśli przejdziemy na `TileMapLayer` |
| `godot-ui-control` | HUD i menu |
| `godot-export` | eksport APK z linii poleceń / CI |
| `procedural-gen` | seedowany generator terenu |
| `camera-systems`, `input-systems` | kamera z przeciąganiem i zoomem, gesty dotykowe |
| `tower-defense` | fale, wieże, krzywe HP i ekonomii (obrona zamku) |
| `save-systems`, `performance-optimization`, `game-ui-ux` | zapis stanu, FPS na telefonie, UX mobilny |
| `supabase-security` (własny) | RLS, uprawnienia, klucze, migracje i testy pgTAP w Supabase |
| `pvp-anti-cheat` (własny) | klient niezaufany: wynik, łup, ranking i tarcze z serwera, limity |
| `user-data-privacy` (własny) | dane graczy, RODO, usuwanie konta, logi bez danych osobowych, sekrety |
| `pixel-ui-design` (własny) | HUD, karty, panele, przyciski i ikony UI w pixel arcie, ramki epok, makieta przed kodem |
| `social-media-posts` (własny) | posty na Facebooka: komiksy w pixel arcie z kodu, teksty, linki z UTM, planowanie w Upload-Post |
| `security-review` (własny) | lista kontrolna review z wagą uwag (🔴/🟠/🟡) |
| `grilling`, `/grill-me` (własne) | wywiad w rundach przed pracą: ticket, niejasna prośba, decyzja projektowa |
| `adr` (własny) | zapis decyzji w `docs/castle-defender-vault/ADR/` i aktualizacja vaultu |
| `implement` (własny) | ticket → grillowanie → gałąź → TDD → checks → review → PR |
| `tdd` (własny) | pętla red → green na testach headless, testy determinizmu |
| `/to-spec`, `/to-tickets` (własne) | rozmowa → specyfikacja w issue → sub-issues z „Blokowane przez” |
| `/handoff`, `writing-for-agents` (własne) | przekazanie sesji; pisanie skilli i `CLAUDE.md` |

Zasady:

- Gdy skill jest sprzeczny z tym plikiem, wygrywa `CLAUDE.md` (np. grafika tylko w kodzie).
- Własne skille (bez upstreamu) zmieniasz jak zwykły kod: osobny PR i opis zmiany.
- Nie dodajemy `create-game-assets`, bo grafika powstaje w kodzie (zasada 1).
- Skrypty pomocnicze skilli (`*.py`, `*.gd`) to kod z zewnątrz. Uruchamiaj je dopiero, gdy
  właściciel na to pozwoli. Do tego czasu sprawdzaj kompilację własnym, krótkim runnerem.
- Aktualizacja skilli: skopiuj nowe wersje z upstreamu, w commicie podaj nowy hash i przejrzyj diff.
