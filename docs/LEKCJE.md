# Lekcje z błędów

Pętla uczenia się na błędach: każdy błąd, który przeszedł przez testy i review, zostawia tu strażnika i regułę.
Czytają ją agenci przed zmianą w obszarze z tabeli.

## Proces (przy każdym błędzie z produkcji, logów albo regresji)

W tym samym PR co poprawka:

1. **Początek.** Znajdź zmianę, która wprowadziła błąd (`git log -S`, `git tag --contains`), i zmiany, które go nasiliły.
   Gotowe, gdy podajesz commit i pierwsze wydanie z błędem.
2. **Dlaczego przeszło.** Nazwij brakujący test albo niesprawdzone założenie, nie osobę ani „przeoczenie”.
3. **Strażnik.** Test, który bez poprawki pada. Gdy nie da się go tak uruchomić, napisz to we wpisie i podaj,
   czym potwierdzono błąd.
4. **Reguła.** Jedno sprawdzalne zdanie w tabeli niżej. Gdy istnieje podobne, popraw je zamiast dodawać drugie.
5. **Wpis** na końcu pliku: objaw, początek, dlaczego przeszło, strażnik.

## Zanim zmienisz

| Obszar | Reguła | Wpis |
|---|---|---|
| Limit serwera liczony z zapisów (towary, surowce, czas, kredyt) | Test robi ciąg zapisów: co najmniej dwa, z krótką przerwą i kredytem po poprzednim, nie tylko jeden od zera | L1 |
| Produkcja w grze (nowy przepis, drugie wejście, skupienie, kolejność w `RECIPES`) | Przejdź przez `goods_plan`, `goods_balance`, `consumption_max` i `focus_need`: co serwer zakłada o tym, czego użył telefon? Sprawdź skrajne wybory gracza (waga 0 i 4, brak jednego wejścia). Potem przegeneruj `goods_replay_test.sql` (`tools/make_goods_replay.gd`); nie obejmuje `consumption_max`, bo bilans surowców ma osobne testy | L1 |
| Tolerancja i kredyt | Tolerancja jest na opóźnienia gracza. Własne przypuszczenie serwera (np. z czego powstał towar) nie może jej zużywać | L1 |
| Nowa migracja w `supabase/migrations/` | Numer z nazwy pliku jest większy od numerów na `main` w chwili merge'u; po wciągnięciu `main` sprawdź, czy nikt nie zajął go wcześniej | L3 |
| Rozliczenie po id z zapisu klienta (oddziały, budynki) | Serwer nie ufa, że id z kolejki jest w zapisie: brak id albo za mało pod nim ma swoją regułę i test pgTAP. Stan, który telefon trzyma do odpowiedzi serwera, wolno zapomnieć tylko w tej odpowiedzi, nie przy starcie gry | L2 |

## Wpisy

### L1: uczciwy zapis odrzucany jako `goods_too_fast` (14.12.2026, #1061)

- **Objaw:** zamek z Cięciwiarzem i lnem dostawał 422 co kilka sekund przez kilka minut.
- **Początek:** kontrola zużycia z #506 (30.11.2026, od 0.12.0): cięciwy szły najpierw na ścięgna, razem z tolerancją.
  Tak samo strzały od Strzałmistrza 11. Skupienie produkcji (#981, od 0.15.0) błędu nie wprowadziło, ale pozwala
  skierować całego Cięciwiarza na len (2× tempo z lnu, zero ścięgien), więc ułatwia w niego trafić. Zgłoszony zamek
  miał równe wagi.
- **Dlaczego przeszło:** testy pgTAP sprawdzały pojedynczy zapis z zerowym kredytem. Żaden nie robił drugiego zapisu
  po tym, jak serwer przypisał cykle ścięgnom. #981 nie dodał testu z dwoma wejściami jednego towaru.
- **Strażnik:** `supabase/tests/database/goods_recipe_share_test.sql`. Przed poprawką testów nie puszczono; błąd
  potwierdzono wywołaniem starej funkcji na danych z logów (tylko odczyt). ADR 0156.
  Drugi strażnik (#1065): `supabase/tests/database/goods_replay_test.sql`, ciągi zapisów z produkcji gry
  (`tests/goods_replay.gd`). Bez migracji `20270208100000_goods_recipe_share.sql` pada w 6 zamkach.

### L2: polegli ataku wracają do armii po przenumerowaniu oddziału (14.12.2026, review PR #1080)

- **Objaw:** spreparowany klient, który przed zapisem zamku zmienił id oddziału z poległymi albo przeniósł jego
  jednostki do nowego oddziału, nie tracił poległych. Uczciwy gracz, który nie włączył gry przez dobę po ataku,
  tracił poległych drugi raz.
- **Początek:** `33276048` (#428, od 0.7.0): `castle_army_losses` odejmował tylko z oddziału o id z kolejki,
  a `Recruitment.load_data` zapominał `held` po dobie, przed pierwszym zapisem.
- **Dlaczego przeszło:** test pgTAP „oddział, którego nie ma” utrwalał zero jako zamierzone zachowanie, bez
  scenariusza oszusta. Test telefonu sprawdzał zapominanie po dobie bez zapisu do serwera, który po nim następuje.
- **Strażnik:** `supabase/tests/database/army_losses_test.sql` (przenumerowany oddział, brak oddziału) i
  `tests/test_army_losses.gd` (`test_held_round_trip_and_expiry`: po dobie wczytanie nie zapomina). ADR 0161.

### L3: migracja nie wgrywa się, bo inna ma ten sam numer (14.12.2026, wdrożenie na test)

- **Objaw:** „Wdrożenie Supabase” na test padło po #1095: `supabase db push` żądał `--include-all` dla
  `20270211100000_cosmetics_admin.sql`. Na projekcie testowym była wersja `20270211100000` tylko jako `cosmetics_admin`,
  a ciało `private.castle_army_losses` z #1095 nie trafiło na bazę.
- **Początek:** `abda6ec4` (#1095) dodał `20270211100000_army_losses_by_kind.sql`, gdy na `main` był już
  `20270211100000_cosmetics_admin.sql` z `f9014ea8` (#1076). Obie gałęzie wzięły numer niezależnie. Nie ma go w żadnym wydaniu.
- **Dlaczego przeszło:** pgTAP wgrywa pliki po kolei z czystej bazy, więc duplikat działa. `schema_migrations` przyjmuje
  każdą wersję raz, a `deploy_functions.py` sprawdzał tylko, czy wersja jest na projekcie, nie czy jest jedna.
- **Strażnik:** `tools/test_deploy_functions.py` (`test_repo_migration_versions_unique`), puszczany w CI
  (`run_checks.sh`) i na początku „Wdrożenia Supabase”. Pada na `main` sprzed poprawki. Poprawka: migracja
  #1095 dostała numer `20270213100000`.
