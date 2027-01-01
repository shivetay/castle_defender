# Lekcje z błędów

Pętla uczenia się na błędach: każdy błąd, który przeszedł przez testy i review, zostawia tu strażnika i regułę.
Czytają ją agenci przed zmianą w obszarze z tabeli.

## Proces (przy każdym błędzie z produkcji, logów albo regresji)

Uruchamiasz go sam, bez prośby: gdy poprawiasz błąd, gdy w logach widzisz odrzucony uczciwy zapis (PT422) albo gdy
review znajduje lukę, którą powinien był złapać test. W tym samym PR co poprawka:

1. **Początek.** Znajdź zmianę, która wprowadziła błąd (`git log -S`, `git tag --contains`), i zmiany, które go nasiliły.
   Gotowe, gdy podajesz commit i pierwsze wydanie z błędem.
2. **Dlaczego przeszło.** Nazwij brakujący test albo niesprawdzone założenie, nie osobę ani „przeoczenie”.
3. **Rodzeństwo.** Przeszukaj całą klasę błędu, nie tylko zgłoszone miejsce (wszystkie wydatki, wszystkie limity, wszystkie
   funkcje o tym kształcie). Każde znalezione miejsce poprawiasz, zgłaszasz osobno albo wpisujesz jako znany wyjątek.
4. **Strażnik.** Test, który bez poprawki pada. Najlepiej taki, który sam znajdzie następny błąd tej klasy (przegląda kod
   albo dane), a nie tylko ten jeden przypadek. Sprawdź go: cofnij poprawkę albo usuń wpis i zobacz, że pada.
   Gdy nie da się go tak uruchomić, napisz to we wpisie i podaj, czym potwierdzono błąd.
5. **Reguła.** Jedno sprawdzalne zdanie w tabeli niżej. Gdy istnieje podobne, popraw je zamiast dodawać drugie.
6. **Wpis** na końcu pliku: objaw, początek, dlaczego przeszło, rodzeństwo, strażnik.
7. **Powtórka.** Gdy błąd pasuje do reguły, która już tu jest, reguła nie zadziałała: zamień ją w automatyczny test
   w CI albo przenieś tam, gdzie agent ją przeczyta przed zmianą (`CLAUDE.md`, skill), zamiast dopisywać drugą.

## Zanim zmienisz

| Obszar | Reguła | Wpis |
|---|---|---|
| Limit serwera liczony z zapisów (towary, surowce, czas, kredyt) | Test robi ciąg zapisów: co najmniej dwa, z krótką przerwą i kredytem po poprzednim, nie tylko jeden od zera | L1 |
| Produkcja w grze (nowy przepis, drugie wejście, skupienie, kolejność w `RECIPES`) | Przejdź przez `goods_plan`, `goods_balance`, `consumption_max` i `focus_need`: co serwer zakłada o tym, czego użył telefon? Sprawdź skrajne wybory gracza (waga 0 i 4, brak jednego wejścia). Potem przegeneruj `goods_replay_test.sql` (`tools/make_goods_replay.gd`); nie obejmuje `consumption_max`, bo bilans surowców ma osobne testy | L1 |
| Tolerancja i kredyt | Tolerancja jest na opóźnienia gracza. Własne przypuszczenie serwera (np. z czego powstał towar) nie może jej zużywać | L1 |
| Nowy koszt albo wydatek w grze (`economy.spend`), także w PR „bez zmian w `supabase/`” | Najpierw migracja: bilans serwera (`build_flow`, `research_spend`, `other_spend` albo osobna funkcja jak `merge_food_max`) zna ten wydatek, a test pgTAP robi zapis zamku z tym spadkiem zapasu i bez niego. Potem wpis w `tools/test_server_spend.py`. Migracja jest na produkcji przed wydaniem gry | L5 |
| Nowa migracja w `supabase/migrations/` | Numer z nazwy pliku jest większy od numerów na `main` w chwili merge'u; pilnuje tego CI w PR-ze (`tools/check_migration_order.py`). Gdy po ostatnim CI na `main` weszła inna migracja, puść CI ponownie przed merge'em, także gdy dwa PR-y z migracjami scalasz jeden po drugim | L3, L18, L28, L31 |
| Merge i wydanie | PR idzie do merge'a tylko z zielonym CI (także `Testy bazy (pgTAP)`); „Przygotuj wydanie” dopiero, gdy ostatni przebieg CI na `main` jest zielony | L4 |
| Żądanie, które serwer sprawdza w zapisie zamku (atak, zwiad, zakup) | `flush()` tylko wysyła zapis, nie czeka na niego: żądanie idzie dopiero po zapisie (`CastleWait`). Stan, który idzie do bitwy, zapamiętaj przy starcie i z nim licz straty, bo szkolenie kończy się także w trakcie planu i bitwy | L6 |
| Rozliczenie po id z zapisu klienta (oddziały, budynki) | Serwer nie ufa, że id z kolejki jest w zapisie: brak id albo za mało pod nim ma swoją regułę i test pgTAP. Stan, który telefon trzyma do odpowiedzi serwera, wolno zapomnieć tylko w tej odpowiedzi, nie przy starcie gry | L2 |
| Czas z serwera (`expires_at`, `ends_at`) porównywany na telefonie | Nigdy wprost z zegarem telefonu: licz z czasu trwania (`expires_in`) albo z różnicy do `server_now`. Test przestawia zegar o kilka godzin w obie strony | L7 |
| Czas z serwera porównywany z zegarem telefonu (okna premii, terminy) | Przelicz go różnicą zegarów z tej samej odpowiedzi (nagłówek `Date` albo `server_now`). Test przestawia zegar o kilka godzin w obie strony | L9 |
| Odmowa serwera, po której gra przestaje próbować | Gracz dostaje wyjaśnienie i wyjście, a przyciski, które bez tego stanu zawsze się nie udają, są wyłączone. Test sprawdza stan po odmowie, nie tylko brak pętli żądań | L8 |
| Limit przy założeniu zamku (INSERT) | Uczciwy gracz mógł grać długo bez sieci. Nadmiar, który da się obciąć, serwer obcina i oddaje w `loot_applied`; odmowa zostawia gracza bez zamku. Test zakłada zamek z pełnym magazynem | L32 |
| Błąd z wtyczki Androida albo usługi zewnętrznej | Kod błędu dochodzi do gracza i do raportów błędów, a awaria ma inny tekst niż wybór gracza; `Log.w` na telefonie nie wystarcza | L10 |
| Rysowanie co klatkę (`_process`, `queue_redraw`) | To, co się rusza, ma własną warstwę; zamek (`CastleLayer`) przerysowuje się tylko po zmianie. Koszt mierz na zamku z kilkuset budynkami, nie na startowym | L11 |
| Symulacja bitwy (`Battle.step`) | Pętla po wszystkich jednostkach albo budynkach nie idzie co krok dla każdej jednostki: wynik zapamiętaj albo zawęź siatką (`_near_ring`, `TargetList`, `PathAreas`). Czas kroku mierz na bitwie z ponad 500 jednostkami i zamku z kilkuset budynkami, a sumę kontrolną porównaj z poprzednią wersją | L37 |
| Widok trwającej bitwy (`BattleView`) | Kroków bitwy nie licz w wątku, który rysuje, bo jeden wolny krok zatrzymuje ekran niezależnie od budżetu. Liczy je wątek w tle, a rysowanie i HUD czytają `BattleView.shown`, nigdy bitwę, którą ten wątek właśnie liczy | L38 |
| Warstwa z wieloma obrazkami (zamek, mapa) | Karta graficzna powtarza każde wywołanie rysowania w każdej klatce, także gdy `_draw` się nie uruchamia, a obrazek jest zakryty albo poza ekranem. Sklej obrazki w jeden i schowaj to, co zakryte. Liczbę wywołań mierz w oknie, nie w trybie headless (`RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME`) | L39 |
| Nakładka na obraz kratki (śnieg, obrys, światło) | Kratki, które łączą się w jeden obiekt (mur, fosa), biorą krawędź z maski sąsiadów, nie z brzegu obrazu. Sprawdź na zrzucie ciąg pionowy i poziomy | L12 |
| Sprawdzenie w wyzwalaczu zapisu zamku (nowy budynek, limit, reguła epoki) | Siatkę, epokę i opłacone poziomy licz raz (zmienna albo `with ... as materialized`), nigdy w warunku na każdy budynek lub technologię, i bez `private.json_int` na każdy budynek. Liczby wywołań pilnuje `faster_castle_checks_test.sql` na zamku z 500 budynkami | L13 |
| Limit wpisów na liście z zamku (budynki, zarys, raport), na serwerze i w grze | Limit wynika z reguły gry (np. liczba kratek mapy 64×64), nie z „zamek ma ich mniej”. Po podniesieniu sprawdź limit rozmiaru kolumny, do której lista trafia. Test na zamku z ponad 500 budynkami sprawdza ostatni wpis | L14 |
| Edge Function, która importuje z `_shared/` | Importowana nazwa istnieje w pliku źródłowym (`tools/test_edge_imports.py`); CI nie ma Deno, więc nie sprawdzi tego nic innego. Funkcję wołaną tylko z crona uruchom raz na projekcie testowym | L15 |
| Wysyłka, którą serwer oznacza jako zrobioną (push), albo stan „wysłano” w grze | Najpierw sprawdź, że da się wysłać (token OAuth), potem oznaczaj. Chwilową awarię ponów na miejscu, a błąd jednego odbiorcy nie przerywa reszty. Zmiana w trakcie zapisu idzie po nim, także po nieudanym | L16 |
| Stan zgłoszenia do serwera (fala, atak), gdy gracz może zacząć następną bitwę przed odpowiedzią | Pytaj o zgłoszenie tej bitwy, a nie o „jakieś w toku”: nagroda, opłata i wysłany wynik zależą od tego, czyje ono jest. Wynik, który czeka, jest nienadpisywalny. Test zaczyna drugą bitwę przed odpowiedzią o pierwszej | L17 |
| Zwrot surowców w bilansie zapisu (anulowanie) | Gra ucina zwrot do pojemności magazynu (`Economy.add`), więc serwer nie może oczekiwać całego. Test anuluje przy prawie pełnym magazynie | L19 |
| Zmiana ceny, którą zna serwer | Serwer przyjmuje starą cenę, dopóki `min_code` wpuszcza starą grę, i jeszcze jakiś czas po jego podniesieniu. Tańszą część starej ceny uznaje tylko za zapłaconą droższą; test dodaje i anuluje w pętli | L19 |
| Nowy rodzaj z odcinkami albo budynek od wyższej epoki | Test pgTAP liczy `build_flow` całego zlecenia (wszystkie kratki, wszystkie surowce) od poziomu startu rodzaju i robi uczciwy zapis zamku z nim; liczba kratek i dopłata w złocie nie wystarczą | L22 |
| Stan, który przechodzi na następny cel, bitwę albo ekran (plan ataku, wybór gracza) | Czyści go jedna funkcja dla całego stanu, a test porównuje wynik ze świeżym obiektem, nie pole po polu | L20 |
| Wydatek zapisany przez serwer z datą i liczony od początku zamku (`castle_epoch`: cena w Targu, opłata) | Nie przechodzi, gdy zamek czeka na zerowanie na start sezonu (`private.season_reset_waiting`), bo obciążyłby nowy zamek. Test pgTAP próbuje wydać złoto między startem sezonu a zerowaniem | L21 |
| Nowe źródło dokładane do wspólnej puli (skrzynia złota, magazyn) | Przejrzyj wszystkie napisy o tej puli: „w skrzyni” znaczy całość. Test ma przypadek, w którym starsze źródło daje 0, a nowe nie | L23 |
| Nowa jednostka, budynek albo pułapka, albo kopia funkcji SQL, która czyta ich numer z zapisu | Zakres numeru w `json_int` jest szeroki (0..255) albo równy liczbie rodzajów i pilnuje go test: nie kopiujesz zakresu z dnia, gdy rodzajów było mniej. Test przechodzi przez wszystkie rodzaje, nie tylko najstarsze | L24 |
| Odmowa serwera w kliencie (kod błędu startu, zapisu, zakupu) | Po odmowie gra nie liczy dalej tego samego lokalnie, jeśli wynik zmienia postęp, który zna serwer. Test podaje kod odmowy i sprawdza, że stan gry jest zgodny z serwerem | L25 |
| Kontrola zapisu zamku, która porównuje armię, towary albo surowce z poprzednim zapisem | Wyzwalacze działają po kolei według nazwy: sprawdź, czy wcześniejszy (np. `castles_army_losses`) nie zmienił już `new.data`. Wydatki licz z tego, co wysłał telefon. Test pgTAP łączy zmianę serwera (straty, łup) z wydatkiem gracza w jednym zapisie | L26 |
| Edycja albo podgląd na zamku pod mgłą (plan ataku) | Budynek z siatki celu czytaj przez `AttackPlanner.seen_id` ze zwiadem, nie przez `target_id` ani `building_at`. Odpowiedź (stan, napis, ramka, podgląd) jest taka sama dla ukrytego budynku i pustej kratki; test przechodzi cały obszar mgły | L29 |
| Kody z zapisu klienta (technologie, budynki, jednostki), także po usunięciu któregoś z drzewka | Każde miejsce zapisu, które trzyma kod, odrzuca nieznany: `done`, `active`, `active2`, kolejka. Test pgTAP wstawia zmyślony kod w każde z nich | L30 |
| Efekt w czasie w bitwie (ogień, trucizna), który kolejne trafienie odnawia | Odnowienie nie przesuwa rytmu obrażeń: licznik z `% TICK_HZ` zachowuje resztę albo efekt nie zaczyna się od nowa, póki trwa. Test odnawia efekt częściej niż co sekundę i porównuje sumę obrażeń | L33 |
| Miejsce albo zapas, który gra zwalnia przed rozliczeniem przez serwer (polegli w `held`) | Do rozliczenia liczy się jako zajęte w każdym limicie, który serwer sprawdza w zapisie: porównuj z tym, co wysyła `server_data`, nie ze stanem na ekranie. Test wypełnia limit w trakcie weryfikacji i sumuje wysłany zapis | L34 |
| Link zewnętrzny wpisany w grę (`CommunityLink`) | Zaproszenie Discord nie ma terminu: `https://discord.com/api/v10/invites/<kod>?with_expiration=true` zwraca `"expires_at":null`. Zmiana linku w grze wymaga wydania, więc razem z nią popraw kartę w Google Play | L36 |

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

### L4: tag wydania bez buildu, bo `main` miał czerwony pgTAP (14.12.2026, wydanie 0.18.0)

- **Objaw:** „Wydanie” z tagu `v0.18.0` padło na `army_losses_test.sql` (`bad_army`), więc nie powstał APK, pack ani AAB.
- **Początek:** `abda6ec4` (#1095): test „powtórzone id oddziału” zapisywał zamek z dwoma oddziałami o jednym id, a taki
  zapis serwer odrzuca od `20261124150000` (`castle_army_problem`). PR scalono z czerwonym pgTAP, potem na czerwonym CI
  scalono też #1097 i #1098.
- **Dlaczego przeszło:** merge nie wymaga zielonych sprawdzeń, a „Przygotuj wydanie” nie patrzy na CI `main`.
  Testy nowego przypadku nie sprawdziły, czy taki stan zamku w ogóle da się zapisać.
- **Strażnik:** test zamienia się w `throws_ok ... bad_army`: powtórzone id nie przechodzi zapisu. Reguła w tabeli wyżej.
  Wymaganie zielonego CI przy merge'u (ochrona gałęzi `main`) to decyzja właścicielki.

### L6: „Kancelaria nie zna jeszcze Twojej armii” przy trwającym szkoleniu (15.12.2026, zgłoszenie)

- **Objaw:** atak w chwili, gdy kończy się szkolenie, dostawał odmowę `army_not_owned`. Wyszkolenie jednostki podczas
  planu ataku na gracza blokowało atak („Armia się zmieniła”), a jednostka wyszkolona w trakcie bitwy ginęła po niej,
  choć nie walczyła.
- **Początek:** `65bbbaaa` (#241, od 0.7.0): `start_attack` szedł zaraz po `flush()`, bez czekania na zapis, a plan
  porównywał armię z bieżącą. Straty liczone od bieżącej liczby jednostek są od `dd94a65e` (#173).
- **Dlaczego przeszło:** testy ataku miały stałą armię. Żaden nie kończył szkolenia między startem, planem i końcem bitwy
  ani nie miał starszego zapisu w drodze. Odmowę odtworzono z kodu i w teście klienta, nie na produkcji.
- **Rodzeństwo:** atak na zamek-bota i fala Oblężenia poprawione razem. Zwiad na gracza i odbiór w sklepie też wysyłały
  żądanie zaraz po `flush()` (a skrócenie budowy ze sklepu bez zapisu); poprawione następnym PR-em, też przez `CastleWait`.
  Tam też plan ataku na zamek-bota dostał armię z chwili otwarcia planu, a nie z dotknięcia „Atakuj”.
- **Strażnik:** `tests/test_training_attack.gd` (bez czekania i bez `Recruitment.with_trained` pada) i
  `tests/test_player_castle.gd` (`test_launch_rules`).

### L5: zamek cofa się po Połącz, bo serwer nie znał kosztu łączenia (15.12.2026, logi produkcji)

- **Objaw:** po dotknięciu Połącz gra przywracała zamek z serwera. W logach zapis zamku dostał dwa razy 422
  `economy_hidden`, po każdym telefon pobrał zamek.
- **Początek:** `53c8127b` (#1080, od 0.18.0): `Recruitment.merge` bierze 250 żywności za wchłonięty oddział, a bilans
  zapisu tego wydatku nie znał. Tolerancja żywności zgłoszonego zamku to ok. 117.
- **Dlaczego przeszło:** opis PR-a sprawdzał tylko, czy serwer nie zobaczy przyrostu armii, i uznał spadek żywności za
  bezpieczny. Spadek bez znanego wydatku serwer też odrzuca. Testy łączenia były tylko po stronie gry.
- **Rodzeństwo:** przejrzano wszystkie wydatki w grze. Serwer nie liczył też szybkiej bitwy (5 złota) i odświeżania
  celów (5, 5, 7, 9... złota): mieściły się tylko w zapasie 20 złota na godzinę, więc cztery odświeżenia pod rząd dawały
  to samo. Poprawione razem. Pułapki i zwiad serwer liczył, ale bez testu; testy dopisano.
- **Strażnik:** `tools/test_server_spend.py` szuka w kodzie gry każdego wydatku i pada, gdy któryś nie ma funkcji
  serwera i testu pgTAP (bez wpisu `merge` pada). Zapis zamku z łączeniem sprawdza
  `supabase/tests/database/squad_merge_test.sql`, a złoto `unseen_gold_test.sql`. Poprawka:
  `20270214100000_unseen_spend.sql`.

### L7: odświeżanie sesji w kółko przy złym zegarze telefonu (14.12.2026, logi produkcji)

- **Objaw:** nowy gracz wysłał ok. 80 odświeżeń tokenu w półtorej minuty, po czym Auth odpowiadał 429. Złego zegara nie
  widać w logach wprost; to jedyna znaleziona droga w kodzie do tego objawu i test ją odtwarza.
- **Początek:** `e8191305` (#201, od 0.7.0): `SupabaseSession` brał `expires_at` z serwera i porównywał go z zegarem
  telefonu. Gdy zegar spieszy o godzinę (tyle żyje token), każdy świeży token jest od razu wygasły.
- **Dlaczego przeszło:** odpowiedź w testach miała tylko `expires_in`, a prawdziwa ma też `expires_at`, więc testy szły
  inną gałęzią niż produkcja.
- **Rodzeństwo:** poczta, sklep, wóz kupca, flagi i sezon liczą od czasu serwera. Wyjątek: okna ×2 z reklam
  (`AdNet.parse_boosts`) są w czasie serwera, a gra porównuje je z zegarem telefonu. Poprawione w L9.
- **Strażnik:** `tests/test_supabase_client.gd` (`test_wrong_phone_clock_does_not_refresh_in_a_loop`), bez poprawki pada.

### L9: premia ×2 z reklamy przepada przy złym zegarze telefonu (15.12.2026, przegląd po L7)

- **Objaw:** z przeglądu kodu, bez zgłoszenia gracza. Gdy zegar spieszy o więcej niż długość okna, gra usuwa premię od
  razu po obejrzeniu reklamy. Gdy się późni, premia działa dopiero po czasie, a serwer wtedy jej już nie uznaje.
- **Początek:** `d1634142` (#732, od 0.12.0): okna `castle_boosts` są w czasie serwera, a `Economy` porównuje je
  z `last_update_ms`, czyli z zegarem telefonu.
- **Dlaczego przeszło:** testy ekonomii podawały okna i naliczanie w tym samym czasie, a test odczytu okien sprawdzał
  tylko ich długość.
- **Rodzeństwo:** katalog reklam, sklep i poczta liczą od `server_now`, a flagi od nagłówka `Date`.
- **Znany wyjątek:** po zmianie zegara w trakcie gry okna poprawiają się przy następnym pobraniu. Odpowiedź bez nagłówka
  `Date` zostawia okna bez przeliczenia.
- **Strażnik:** `tests/test_rewarded_ads.gd` (`test_boost_window_on_wrong_phone_clock`), bez poprawki pada.

### L8: gra bez zamku na serwerze i bez słowa wyjaśnienia (15.12.2026, logi produkcji)

- **Objaw:** serwer odrzucił pierwszy zamek nowego konta (`economy_too_fast`, 422), a gracz w 33 sekundy dostał 32 razy
  `no_castle` przy Darze władcy. Zamku na serwerze nie miał, a gra nie mówiła, co zrobić.
- **Początek:** `76377e32` (#278): po odrzuconym założeniu zamku synchronizacja staje do końca sesji, a gracz widzi tylko
  krótkie „Kancelaria odrzuciła wieści o zamku”. Dar władcy (#49) doszedł później i tego stanu nie znał.
- **Skąd zamek na nowym koncie:** najpewniej bardzo stara wersja gry. Po martwym tokenie zakładała nowe konto ze starym
  zamkiem; od #505 telefon go kasuje (ADR 0034). Ten sam stan może dać długa gra bez sieci przed pierwszym połączeniem.
- **Dlaczego przeszło:** `test_rejected_insert_stops_sync` pilnował tylko braku pętli zapisów.
- **Rodzeństwo:** atak, zwiad, sklep i poczta też wymagają zamku na serwerze i dalej odpowiadają błędem po dotknięciu;
  okienko po odmowie mówi o tym raz na uruchomienie. Limity serwera bez zmian.
  Odmowa `ruler_locked` przy zakładaniu zamku też zatrzymywała synchronizację, choć wystarczy poprawić władcę; teraz
  działa jak przy kolejnych zapisach.
- **Strażnik:** `tests/test_castle_sync.gd` (`test_rejected_insert_stops_sync`, `test_rejected_push_restores_from_server`,
  `test_ruler_locked_insert_waits_for_fix`)
  i `tests/test_login_reward.gd` (`test_refused_castle_disables_claim`).

### L10: „Brak zgody na reklamy” u gracza, któremu pytanie o zgodę mogło się nie wczytać (15.12.2026, zgłoszenie)

- **Objaw:** gracz w Polsce po dotknięciu pieczęci widział „Brak zgody na reklamy”, choć komunikat zgód w AdMob jest
  opublikowany, a inni oglądali reklamy. Przyczyny na jego telefonie nie potwierdzono, bo numer błędu nie wychodził poza telefon.
- **Początek:** `d1634142` (#732, od 0.12.0): wtyczka oddawała tylko „można prosić o reklamy” albo nie, a numery błędów UMP
  i AdMob pisała do logu telefonu. Gra pomijała numer z `ad_failed_to_load` i `ad_failed_to_show`.
- **Dlaczego przeszło:** atrapa wtyczki w testach znała tylko zgodę i jej brak, bez błędu sieci ani formularza.
- **Rodzeństwo:** formularz z Ustawień (`privacy_options_closed`) też gubił numer, poprawiony tutaj. Znany wyjątek:
  odświeżenie zgód przy starcie (`refresh_consent_info`) dalej pisze tylko do logu telefonu, bo przy pierwszej reklamie
  gra pyta ponownie i wtedy błąd zgłasza.
- **Strażnik:** `tests/test_rewarded_ads.gd` (`test_google_errors`), bez poprawki pada. Samej wtyczki na telefonie nie
  sprawdza.

### L11: spadki FPS w dużym zamku podczas budowy (15.12.2026, zgłoszenie)

- **Objaw:** gracz z 516 budynkami (głównie palisada i fosa po jednej kratce) zgłosił spadki FPS. Jedno przerysowanie
  jego zamku trwa ok. 43 ms na komputerze, a klatka przy 60 FPS ma 16,7 ms. Na jego telefonie przyczyny nie potwierdzono.
- **Początek:** `db8c8005` (#80): `main._process` przerysowywał cały zamek co klatkę, póki trwała budowa, dla paska
  postępu. Nasiliły to odcinki wału i palisady (#371) oraz Fosa sucha (#35), bo zamki urosły do setek kratek.
- **Dlaczego przeszło:** nikt nie mierzył rysowania na dużym zamku, a na startowym koszt jest mały.
- **Rodzeństwo:** ta sama pętla działała przy animacji nowej epoki i ramce samouczka; obie przeniesione na
  `CastleAnimations`. `BuildGrid.draw_order` sortował wszystko przy każdym wywołaniu (także dym 8 razy na sekundę),
  teraz raz po zmianie. Dotknięcie mapy i przeciąganie strzałek w planie ataku też przerysowywały cały zamek; teren
  i budynki leżą teraz na `CastleLayer`, która rysuje się tylko po zmianie obrazu. Zniszczenia
  w bitwie przeliczają od #1157 tylko zmienione budynki i ich sąsiadów. Znany wyjątek: jedno przerysowanie po zmianie
  zabudowy dużego zamku (postawienie, koniec budowy) dalej trwa dłużej niż klatka.
- **Strażnik:** `tests/test_castle_animations.gd`, `tests/test_castle_layer.gd` i `test_draw_order_is_cached_until_layout_changes` w `tests/test_buildings.gd`.
  FPS na telefonie nie sprawdzają.

### L12: Przekop zimą wyglądał jak drabina (15.12.2026, zgłoszenie)

- **Objaw:** w motywie zimy każda kratka Przekopu miała pas śniegu od północy, więc pionowy rów był pocięty w paski.
- **Początek:** `501dc763` (#1018, od 0.15.0): `SnowCover` traktuje górny brzeg obrazu jak niebo, chyba że maska mówi
  o sąsiedzie od północy. Przekop wypełnia całą kratkę, a maski nie miał.
- **Dlaczego przeszło:** test styku kratek (`test_closed_top_has_no_seam_stripe`) sprawdzał tylko palisadę.
- **Rodzeństwo:** Fosa wodna miała maskę, ale śnieg tylko na brzegu północnym; poprawiona tutaj. Częstokół ma
  przezroczyste tło, więc śnieg leży na samych palach. Wał, palisada i Pomost mają maskę. Maska fos zdradzała też
  w planie ataku fosę ukrytą pod mgłą (wodna już wcześniej, kamienną skarpą); `BuildGrid.wall_mask` pomija ukryte kratki.
- **Strażnik:** `tests/test_snow_cover.gd` (`test_moat_snow_follows_open_sides`): obie fosy, 16 masek, cztery boki;
  `tests/test_water_moat.gd` (`test_mask_does_not_reveal_hidden_moat`).

### L13: zapis zamku przekracza limit czasu, gdy gra kilkanaście osób (15.12.2026, logi produkcji)

- **Objaw:** 24 zapisy (22 zamku, 2 układu obrony) przerwane po 8 sekundach (`57014`), prawie wszystkie między 19:04
  a 19:53 UTC. Ośmiu graczy dostało błąd 500. Między 19:00 a 19:20 zapis trwał średnio 2,9 s i spowalniał całą bazę
  (14 graczy w tej godzinie).
- **Początek:** `76a783bf` (#279, od 0.7.0): `castle_levels` woła `private.json_int` trzy razy na budynek. `75450c39`
  (#285, od 0.7.0) liczył epokę zamku przy każdej technologii. Po #483 (0.8.0, ADR 0036) zwykły zapis był szybki na
  zamku ze ~100 budynkami. Nasiliły to: trofea sprawdzane przy każdym zapisie (`9ac14786`, #858, od 0.12.0), kolejka
  badań (`7924c2e8`, #839, od 0.12.0) i progi Dworu, które liczyły `build_paid` od nowa w każdym warunku (`df479a53`,
  #1042, od 0.15.0). Zamki urosły przez odcinki murów i fos; największy ma ~520 budynków.
- **Dlaczego przeszło:** benchmark `tools/bench_castle_push.sh` uruchamia się ręcznie i ma ~100 budynków. Żaden test nie
  pilnował kosztu zapisu ani nie robił zapisu dużego zamku.
- **Rodzeństwo:** przejrzano wszystkie funkcje bazy, które czytają `grid.buildings` przez `json_int`. Poprawiono te od
  zapisu zamku, także `castle_trophies` i `fixed_rect`. Znane wyjątki: `castle_buildings_problem` czyta siatkę ponad
  20 razy przy budowie (teraz ok. 4 razy taniej), bo przepisanie go na jedno czytanie to większe ryzyko zmiany reguł;
  `queue_head_ms` woła `json_int` raz na budynek; `castle_rects` i `scout_intel` działają tylko przy zwiadzie
  i podglądzie ataku, nie przy zapisie. Mały zamek nie przyspieszył: jego czas to stały koszt wszystkich wyzwalaczy.
- **Strażnik:** `supabase/tests/database/faster_castle_checks_test.sql` liczy wywołania funkcji przy zapisie, więc nie
  zależy od szybkości maszyny. Na starym schemacie pada. Porównuje też czytanie siatki ze wzorem na zepsutych
  zapisach i sprawdza reguły funkcji, które liczą wspólną wartość raz.

### L14: zwiad i zarys celu pomijały budynki powyżej czterechsetnego (15.12.2026, review PR #1130)

- **Objaw:** w zamku z ponad 400 budynkami najnowszych nie było w zarysie na karcie celu, w planie ataku ani w raporcie
  zwiadu, a obszar zwiadu i strony zabudowy liczyły się z niepełnego prostokąta. Największy zamek ma ~520 budynków.
  Wynik bitwy był poprawny, bo bitwa liczy się z pełnej kopii zamku.
- **Początek:** `4916e0a2` (#236, od 0.7.0) dla karty celu i `df9e90ae` (#259, od 0.7.0) dla zwiadu i planu: limit 400 na
  serwerze i w grze, z założeniem „zamek ma ich mniej”. Przestało być prawdą, gdy zamki urosły przez mury i fosy.
- **Dlaczego przeszło:** limit ucina listę bez błędu i bez logu, a testy miały po kilka budynków.
- **Rodzeństwo:** limit był w trzech funkcjach bazy (`castle_rects`, `scout_intel`, `target_card`) i dwóch stałych w grze
  (`ScoutIntel.MAX_ENTRIES`, `TargetSearch.MAX_FOOTPRINT`); wszystkie poprawione. Samo podniesienie zepsułoby zwiad na zamek
  z ponad ~800 budynkami, bo raport nie mieściłby się w limicie 64 KB, więc limit raportu jest teraz taki jak zamku.
- **Strażnik:** `supabase/tests/database/scout_large_castle_test.sql` i `tests/test_scout_server.gd`
  (`test_large_castle_is_not_cut`); oba bez poprawki padają.

### L15: push o wozie kupca nie mógł się wysłać (16.12.2026, praca nad ADR 0169)

- **Objaw:** `merchant_push/index.ts` importuje `notifyMerchant` z `_shared/fcm.ts`, a takiej funkcji tam nie ma. Moduł z takim
  importem nie startuje, więc push o wozie kupca nie wychodzi. Znalezione w kodzie; logów produkcji nie sprawdzano.
- **Początek:** `bc749056` (#1014, od 0.15.0) dodał funkcję Edge i treści pushy, ale bez `notifyMerchant`.
- **Dlaczego przeszło:** CI nie ma Deno i nie sprawdza importów w `supabase/functions/`, a pgTAP testuje tylko bazę. Cron woła
  funkcję w tle, więc jej błędu nie widać w grze.
- **Rodzeństwo:** strażnik przejrzał wszystkie lokalne importy w `supabase/functions/`: brakowało tylko tego jednego.
- **Strażnik:** `tools/test_edge_imports.py`, puszczany w CI. Pada na kodzie sprzed poprawki.

### L16: push przepadał po awarii logowania do Google albo przy zmianie w trakcie zapisu (16.12.2026, review PR #1138)

- **Objaw:** gdy logowanie do Google (OAuth) nie odpowiadało, atak albo wizyta wozu były już oznaczone jako powiadomione, więc
  push nie wychodził nigdy. Błąd sieci przy jednym telefonie przerywał całą partię,
  a chwilowej awarii FCM (5xx) nikt nie ponawiał. W grze nowy token albo język zmieniony
  w trakcie zapisu mógł nie trafić na serwer do następnego uruchomienia. Znalezione w kodzie, bez zgłoszeń od graczy.
- **Początek:** wysyłka i token: `2cf0cfc9` (#402, od 0.7.0); wóz: PR #1138, przed wydaniem.
- **Dlaczego przeszło:** testy sprawdzały tylko udaną wysyłkę i jeden zapis naraz, a kod Edge Functions nie ma testów w CI.
- **Rodzeństwo:** poprawione wszystkie trzy wysyłki w `_shared/fcm.ts` (`notifyDefender`, `notifyDue`, `notifyMerchant`).
- **Strażnik:** `tests/test_push_notifications.gd` (`test_changes_during_save_are_sent`) dla gry. Dla `_shared/fcm.ts` nie ma testu
  w CI (brak Deno): awarię OAuth, zerwane połączenie i ponowienia sprawdzono ręcznie w Node z podstawionym FCM.

### L17: wynik następnej fali mieszał się z czekającym wynikiem poprzedniej (16.12.2026, review PR #1164)

- **Objaw:** gdy gracz zaczął kolejną falę Oblężenia, zanim serwer odpowiedział o poprzedniej, gra brała jej zgłoszenie za
  swoje. Komunikat obiecywał nagrodę, której nie było, a Pomiń brał złoto za falę nieznaną serwerowi. Przy bardzo wolnej
  odpowiedzi na start wynik drugiej fali nadpisywał czekający wynik pierwszej, więc wygrana mogła pójść jako przegrana.
  Znalezione w kodzie, bez zgłoszeń od graczy.
- **Początek:** `9b250e4d` (#290, od 0.7.0). Nasiliły go fale po samouczku (#843): ich wygrana czeka z wysłaniem do 30 s
  od startu, więc przy tempie ×4 i po Pomiń łatwo zacząć następną falę przed końcem zgłoszenia.
- **Dlaczego przeszło:** testy sprawdzały jedną falę naraz, a review #290 zadbało tylko o to, żeby nowa fala nie kasowała
  poprzedniego zgłoszenia.
- **Rodzeństwo:** wszystkie miejsca, które pytały `_wave.online()` (nagroda w komunikacie, Pomiń) i wysyłały wynik, pytają teraz
  o trwającą falę (`_wave_online`). Wyprawa na zamek bota miała to samo tylko bez sieci, gdy wynik poprzedniej był ponawiany:
  okno wyniku pokazywało łup, którego nie będzie; pyta teraz o `_battle_online`. Przy okazji: wynik fali z dopiskiem o PD
  generała wychodził poza pasek, bo testy mierzyły sam komunikat; dopisek pojawia się tylko, gdy się mieści.
- **Strażnik:** `tests/test_pve_wave.gd` (`test_queued_result_is_kept`, `test_next_wave_does_not_use_previous_report`,
  `test_next_raid_does_not_use_previous_report`, `test_result_with_xp_fits`). Pierwszy padł na kodzie sprzed poprawki.

### L18: migracja nie wgrywa się, bo na `main` jest już wyższy numer (16.12.2026, wdrożenie na test)

- **Objaw:** „Wdrożenie Supabase” na test padło po #1160: `supabase db push` żądał `--include-all` dla
  `20270225100000_cheaper_castle_save.sql`, bo na projekcie była już `20270225110000`. Edge Functions też się nie wgrały.
- **Początek:** `fbd1c028` (#1160), scalony po `ccd673cd` (#1164) z wyższym numerem. Tag `v0.24.0` ma stary numer; gry to nie
  dotyczy, bo migracje wgrywa się z `main`.
- **Dlaczego przeszło:** reguła z L3 była tylko w tabeli, a test z L3 szuka powtórzonych numerów, nie kolejności. CI w #1160
  skończyło się przed merge'em #1164, a pgTAP wgrywa pliki po kolei z czystej bazy.
- **Rodzeństwo:** pozostałe migracje na `main` są na projekcie testowym; `db push` wskazał tylko tę jedną.
- **Strażnik:** `tools/check_migration_order.py` w CI każdego PR-a porównuje nowe migracje z aktualnym `main`
  (`tools/test_check_migration_order.py`). Na stanie z #1160 pada. Nie złapie migracji scalonej po ostatnim CI; to zamknęłoby
  dopiero wymaganie aktualnej gałęzi przy merge'u (ochrona `main`), czyli decyzja właścicielki.
  Poprawka: migracja dostała numer `20270225120000`.

### L19: zwrot za anulowane badanie przy pełnym magazynie daje `economy_hidden` (17.12.2026, review PR #1171)

- **Objaw:** gracz anuluje czekające badanie przy prawie pełnym magazynie, gra ucina zwrot do pojemności, a serwer oczekuje
  całego i cofa zamek. Znalezione w review, bez zgłoszenia od gracza.
- **Początek:** `7924c2e8` (#839, od 0.12.0): `private.research_spend` odejmuje zwrot, a kontrola spadku nie znała pojemności.
  ADR 0175 przenosi złoto (bez limitu) na żywność (z limitem), więc błąd trafiałby się częściej.
- **Dlaczego przeszło:** testy anulowania sprawdzały samą kwotę zwrotu, nie zapis zamku po nim.
- **Rodzeństwo:** zwrot budowy (`build_flow`) nie wchodzi do kontroli spadku, więc go to nie dotyczy. W tym samym review: ulga
  na stare ceny badań kończyła się razem z `min_code`, czyli dokładnie wtedy, gdy gracz po aktualizacji wysyła stary postęp.
- **Strażnik:** `supabase/tests/database/research_without_gold_test.sql` (zwrot przy pełnym magazynie, ciąg zapisów, 2 dni
  ulgi). Na kodzie sprzed poprawki go nie puszczono (brak Postgresa lokalnie); błąd potwierdza odczyt kodu.

### L20: start „po 10 s” z poprzedniego planu zatrzymywał oddział w następnym ataku (16.12.2026, atak na produkcji)

- **Objaw:** 5 Toporników z obozu 1 stało 10 s i nie zdążyło do walki, choć gracz planował nowy zamek. Start „po 10 s” mieli
  też w dwóch poprzednich atakach.
- **Początek:** `2a92d8c6` (#176, 17.11.2026), pierwszy ekran planu: zmiana celu czyściła cel i trasę, ale nie start i odwrót.
- **Dlaczego przeszło:** test sprawdzał tylko cel i trasę po „Wyczyść”. Nikt nie sprawdzał, co zostaje po zmianie celu.
- **Rodzeństwo:** cztery miejsca w `main.gd` czyściły plan osobno, dwa z nich bez stron startu. Wszystkie wołają teraz
  `AttackPlanner.new_target`. Przycisk „Wyczyść” dalej czyści tylko cel i trasę, jak mówi jego komunikat.
  Review #1168 znalazło jeszcze jedno: plan ataku na gracza przechodził na zamek-bota po Wróć, po bitwie i po
  restarcie, bo numer bota się nie zmieniał. Koniec ataku na gracza też woła `new_target` (`_leave_player`), a zapis
  gry nie trzyma planu na gracza (`plan_to_save`).
- **Strażnik:** `tests/test_attack_screen.gd` (`test_new_target_resets_the_plan`) porównuje plan ze świeżym.

### L21: wydatek w Targu na początku sezonu blokował zapis nowego zamku (15.12.2026, review PR #1128)

- **Objaw:** gracz z atakiem w toku na starcie sezonu, który przed zerowaniem zamku wydał w Targu ponad 125 złota, nie
  zapisałby nowego zamku (`gold_unbacked` przy każdym zapisie). Znaleziony w review, bez zgłoszenia od graczy.
- **Początek:** budżet złota odejmuje ceny z Targu od `castle_reset_at`, a zerowanie odłożone z powodu ataku (#813)
  ustawia tę datę wstecz, na start sezonu. Ataki dostały wtedy odmowę `season_reset_pending`, Targ nie.
- **Dlaczego przeszło:** testy sezonu zerowały zamek od razu po starcie albo bez wydatków w Targu pomiędzy.
- **Rodzeństwo:** ataki już były zablokowane. Znany wyjątek: szybkie fale PvE (5 złota za falę) mieszczą się w 125 złota
  zapasu budżetu, jeśli gracz nie rozegra w tym czasie ponad 25 fal.
- **Strażnik:** `supabase/tests/database/purchases_test.sql` (odmowa przed zerowaniem, potem zapis nowego zamku). Przed
  poprawką testu nie puszczono; błąd potwierdza analiza kodu.

### L22: odcinek Fosy wodnej liczony na serwerze od poziomu 1 (17.12.2026, review PR #1188)

- **Objaw:** gracz od epoki III zleca odcinek 2 albo 3 kratek Fosy wodnej, a serwer za każdą dodatkową kratkę zakłada
  o 945 drewna, 1890 kamienia i 1417 żywności za dużo. Gdy produkcja i kredyt tego nie pokryją, zapis dostaje
  `economy_too_fast`, a zamek się cofa. Znalezione w review, bez sprawdzania logów produkcji.
- **Początek:** `9767330a` (#757, od 0.12.0): fosy dostały odcinki, a `private.build_paid` dalej brał start 1, dobry dla wału
  i palisady. Fosa wodna stoi od poziomu 11.
- **Dlaczego przeszło:** test odcinków sprawdzał koszt i zapis tylko dla Fosy suchej (start 1). Dla wodnej liczył same kratki
  i złoto.
- **Rodzeństwo:** pierwsza kratka odcinka, czas budowy (`build_need_ms`) i zlecenie w toku (`queue_head_ms`) biorą start rodzaju.
  Wał, palisada i Fosa sucha zaczynają od 1. Następny taki rodzaj, Stok (#1085, od 26), ma już start w swojej migracji.
- **Strażnik:** `tests/test_moat_segments.gd` (`test_server_pays_extra_cells_from_start_level`) przegląda wszystkie rodzaje
  z odcinkami i pada na migracji sprzed poprawki. Koszt i uczciwy zapis sprawdza `supabase/tests/database/moat_segments_test.sql`.

### L23: karta Poborcy pokazuje „W skrzyni 0 Zł”, choć w skrzyni leży złoto (17.12.2026, zgłoszenie właścicielki)

- **Objaw:** skrzynia stoi przy portrecie, a karta Poborcy podaje 0 zł. Złoto Kopalni wpada częściej niż Poborcy (od 8 h),
  więc przy częstym odbiorze zero widać prawie zawsze. Odbiór i rachunek serwera były dobre.
- **Początek:** `df479a53` (#1036, od 0.15.0): skrzynia stała się wspólna i portret liczy `Status.total()`, a karta Poborcy
  dalej brała `Status.gold`.
- **Dlaczego przeszło:** test karty Poborcy nie miał złota z Kopalni, a test Kopalni sprawdzał tylko jej własną kartę.
- **Rodzeństwo:** pełna skrzynia na tej samej karcie (poprawiona). Karta Kopalni pisze wprost „z kopalni”, więc zostaje.
- **Strażnik:** `tests/test_gold_mine.gd` (`test_collector_card_counts_mine_gold`), pada bez poprawki.

### L24: raport zwiadu gubił oddziały nowszych jednostek (18.12.2026, scalanie `main` do PR #1179)

- **Objaw:** oddział jednostki o numerze 16 i wyższym (od Pawężnika i Halabardnika po Strzelca wyborowego) nie pojawiał się
  w raporcie zwiadu ani w planie ataku, choć stał w odsłoniętym obszarze. Trasa jego patrolu była widoczna. Znalezione
  przy czytaniu SQL, bez zgłoszenia od gracza. Wynik bitwy był poprawny, bo bitwa liczy się z pełnej kopii zamku.
- **Początek:** `df9e90ae` (#259, od 0.7.0): zakres 0..15, wtedy dobry, bo jednostek było 16. Błędem stał się
  w `fb059531` (#522, od 0.8.0), gdy doszły numery 16 i 17. Nowe jednostki poprawiały tylko tabelę `private.unit_class`,
  a #959, #1130 i #448 skopiowały funkcję razem ze starym zakresem.
- **Dlaczego przeszło:** `json_int` spoza zakresu daje null, a złączenie odrzuca go bez błędu i bez logu. Testy zwiadu miały
  tylko najstarsze jednostki, a test zgodności z grą sprawdzał tabelę klas, nie zakres przed nią.
- **Rodzeństwo:** w najnowszych wersjach funkcji bazy nie ma drugiego takiego zakresu rodzaju jednostki; budynki mają
  0..255, pułapki 0..31, a liczba jednostek w oddziale 10 to reguła gry. Gra (`ScoutIntel.from_server`) sprawdza klasę,
  nie numer. Kopia funkcji w PR #1179 ma stary zakres i trzeba ją poprawić przy merge'u `main`.
- **Strażnik:** `supabase/tests/database/scout_units_test.sql` (rodzaje 0..63) i `tests/test_scout_server.gd`
  (`test_server_report_knows_every_unit`), który czyta najnowszą migrację z tą funkcją, więc złapie też następną kopię.
  Oba bez poprawki padają.

### L25: wygrane z zamkiem-botem bez postępu i `bot_locked` w kółko (19.12.2026, logi produkcji, #1226)

- **Objaw:** po dwóch odmowach `rate_limited` przy starcie wyprawy przyszły cztery `bot_locked` z rzędu w 3 minuty. Gracz
  widzi wygrane bez łupu, punktów PvE i postępu. Przebieg odtworzono z kodu, nie na telefonie.
- **Początek:** `e8741e23` (#413, od 0.7.0): bitwa zaczęła czekać na odpowiedź startu, a po każdej odmowie ruszała lokalnie.
  Wyrównanie licznika (#386) zakładało, że bitwa już trwa, więc teraz cofało cel przed bitwą z zablokowanym zamkiem.
  Wygrana z nim liczyła się jako pierwsza wygrana z cofniętym celem i znów odblokowywała zamek na telefonie.
- **Dlaczego przeszło:** testy sprawdzały osobno kod odmowy, licznik i cel, a nie to, co gra robi po odmowie.
- **Rodzeństwo:** atak na gracza po odmowie nie rusza (dobrze). Pozostałe odmowy wyprawy na bota (np. `castle_invalid`,
  `army_not_owned`) i brak odpowiedzi dalej dają bitwę lokalną (ADR 0016). Wygrana może wtedy odblokować zamek na telefonie,
  ale pierwsze `bot_locked` wyrównuje postęp i pętli nie ma. Znany wyjątek.
- **Strażnik:** `tests/test_bot_refused.gd`, pada bez poprawki.

### L26: szkolenie zaraz po bitwie ze stratami daje `economy_hidden` (19.12.2026, logi produkcji, #1228)

- **Objaw:** trzy zapisy jednego gracza odrzucone jako `economy_hidden`, każdy to pierwszy zapis po wygranej wyprawie ze
  stratami. Gra cofnęła zamek o 37–44 s. Błąd w liczeniu potwierdzony funkcją z produkcji; że te trzy odmowy są właśnie
  stąd, jest bardzo prawdopodobne, ale log nie podawał surowca.
- **Początek:** `33276048` (#428, od 0.7.0): `castles_army_losses` odejmuje poległych przed `castles_resources`, a
  `private.other_spend` (#287) liczy koszt szkolenia ze wzrostu armii. Polegli znosili nowe jednostki tego samego rodzaju.
- **Dlaczego przeszło:** testy strat zapisywały zamek bez wydatków, a testy bilansu bez strat. Nikt nie łączył obu w jednym
  zapisie. Tolerancja żywności ukrywała pojedyncze przypadki.
- **Rodzeństwo:** łączenie oddziałów (`merge_food_max`) też liczy teraz z armii wysłanej przez telefon. Czas szkolenia
  (`train_plan`), towary (`goods_balance`) i zakaz jednostek epoki I (`era_i_units`) miały tę samą lukę: zmieniony klient
  odtwarzał poległych bez czasu i towarów (#1231, `20270503120000_train_after_losses.sql`). Limit armii celowo liczy się
  bez poległych. Id oddziału porównuj jako liczbę (`json_int`), bo `1.0` przechodzi walidację, a tekstem nie równa się `1`.
- **Strażnik:** `supabase/tests/database/recruit_after_losses_test.sql` i `train_after_losses_test.sql`, padają bez
  poprawek (sprawdzone w CI).
  `economy_hidden` zapisuje teraz w logu serwera surowiec i liczby. Poprawka: `20270503100000_recruit_after_losses.sql`.

### L27: nowy wygląd ofert w Targu nie trafił do wydania (19.12.2026, zgłoszenie)

- **Objaw:** w 0.26.0 szerokie oferty mają wielki przycisk i pusty bok, choć PR ze straganami (#1180) jest scalony.
- **Początek:** #1180 scalił się do `feat/platnosci-klient` 17.12 o 11:32, a ta gałąź poszła dalej (#1178) już o 10:21.
  Zmiana została na gałęzi, z której nic już nie szło do `main`.
- **Dlaczego przeszło:** GitHub pokazuje taki PR jako scalony, a nic nie sprawdza, czy commit doszedł do `main`. Zasada
  „stos scala się od góry” jest w `CLAUDE.md` od #559, ale pilnuje jej tylko człowiek.
- **Rodzeństwo:** przejrzano 682 scalone PR-y od 12.11.2026. Tak samo przepadł #703 (Kolejka, wybór armii i poczta
  w ramkach epoki), do osobnego przeniesienia. #550, #744, #970 i #1115 trafiły na `main` kolejnymi PR-ami.
- **Strażnik:** układu straganu pilnują `test_stall_layout` i `test_pile_icons`. Automatu, który wykryje scalony PR poza
  `main`, jeszcze nie ma; błąd potwierdzono przez `git merge-base --is-ancestor` i zrzuty przed i po.

### L28: migracja z niższym numerem scalona 19 sekund po wyższej (20.12.2026, wdrożenie na test)

- **Objaw:** „Wdrożenie Supabase” na test padało od 19.12 w sześciu przebiegach po merge'u: `supabase db push` żądał
  `--include-all` dla `20270503110000_viking_perks.sql`, bo na projekcie była już `20270503120000`. Nie wgrało się też
  pięć późniejszych migracji ani Edge Functions.
- **Początek:** `ef87ed11` (#1230), scalony 19 sekund po `17151ecf` (#1227) z wyższym numerem. Tag `v0.27.0` ma stary numer;
  gry to nie dotyczy, bo migracje wgrywa się z `main`. Produkcja nie miała jeszcze żadnej z tych migracji.
- **Dlaczego przeszło:** powtórka L18. `check_migration_order.py` porównuje z `main` z chwili CI, a CI w #1230 skończyło się
  przed merge'em #1227. O czerwonym wdrożeniu na test nic nie przypomina, więc trwało dobę.
- **Rodzeństwo:** pozostałe brakujące migracje (`20270503130000`–`20270506100000`) mają numery wyższe niż ostatnia na
  projekcie testowym. Żadna nie używa funkcji ani ograniczeń z `viking_perks`, więc może wejść ostatnia.
- **Strażnik:** nowego automatu nie ma. `check_migration_order.py` pada na stanie po obu merge'ach, ale tego okna między CI
  a merge'em nie zamknie; zrobi to dopiero wymaganie aktualnej gałęzi przy merge'u (ochrona `main`), czyli decyzja
  właścicielki. Poprawka: migracja dostała numer `20270506110000`.

### L29: plan ataku zdradza budynki ukryte pod mgłą (23.12.2026, zgłoszenie, #1323)

- **Objaw:** bez zwiadu dotknięcie ukrytego budynku dawało „Cel: nieznany budynek” zamiast punktu trasy, a postój Ostrzału
  i Wozu był tam odrzucany. Podgląd postoju omijał ukryte budynki.
- **Początek:** `ba01ba5c` (#258, od 0.7.0): mgła ukryła rodzaj celu, ale nie to, że budynek tam jest. `2474d004` (#733, od
  0.12.0) dodał ręczny postój, który o zwiadzie w ogóle nie wie.
- **Dlaczego przeszło:** `test_plan_hides_buildings_outside_the_region` utrwalał sam przeciek („cel się ustawia”). Żaden test
  nie porównywał odpowiedzi dla ukrytego budynku i pustej kratki.
- **Rodzeństwo:** poprawione razem: dotknięcie, koniec strzałki (na pustej kratce mówił „wskaż budynek”), postój Wozu, postój
  Ostrzału z podglądem i zasięgiem, ramka celu. Znany wyjątek: miejsce Donżonu, bo prowadzi do niego domyślna strzałka.
- **Strażnik:** `test_fog_cells_do_not_betray_buildings` w `tests/test_scouting.gd` przechodzi cały obszar mgły bota,
  a postoju pilnuje `test_fog_hold_ignores_hidden_buildings` w `tests/test_fire_hold.gd`. Oba padają bez poprawki.

### L30: kod spoza drzewka przechodził w pierwszym slocie badania (23.12.2026, review #1330)

- **Objaw:** zmodyfikowany klient mógł zapisać usuniętą S8 (albo dowolny napis) jako trwające badanie, bez kosztu.
  Żadnego efektu to nie dawało. Znalezione w review, nie w logach.
- **Początek:** `5f990459` (#339, od 0.7.0): pierwsza kontrola `research.active` sprawdzała tylko poziom doktryny.
- **Dlaczego przeszło:** testy pgTAP usunięcia S8 sprawdzały tylko `done`. Założenie „serwer nie zna kodu, więc go
  odrzuci” nie było sprawdzone dla każdego miejsca w zapisie.
- **Rodzeństwo:** `done` (`research_codes`), kolejka (`research_queue`) i `active2` już odrzucały. Poprawiony `active`.
- **Strażnik:** `supabase/tests/database/research_active_in_tree_test.sql`. Lokalnie nie puszczony (brak Postgresa),
  brak warunku potwierdzono w kodzie funkcji; liczy go CI.

### L31: migracja z niższym numerem scalona 42 sekundy po wyższej (23.12.2026, wdrożenie na test)

- **Objaw:** „Wdrożenie Supabase” na test padło w trzech przebiegach: `supabase db push` żądał `--include-all` dla
  `20270604100000_remove_spy_network.sql`, bo na projekcie była już `20270605100000_siege_pay.sql`. Nie wgrały się też
  `20270606100000_research_active_in_tree.sql` ani Edge Functions.
- **Początek:** `0640593d` (#1330), scalony 42 sekundy po `dbb48e9f` (#1329) z wyższym numerem.
- **Dlaczego przeszło:** powtórka L18 i L28. Ostatnie CI w #1330 skończyło się godzinę przed merge'em #1329, więc
  `check_migration_order.py` nie widział wyższego numeru. Reguły „puść CI ponownie przed merge'em” pilnuje tylko człowiek.
- **Rodzeństwo:** `db push` wskazał tylko tę jedną migrację. `siege_pay` nie rusza funkcji z `remove_spy_network`,
  a `research_active_in_tree` tylko podmienia funkcję, która czyta drzewko przy wywołaniu. Zwrot S8 wyłącza wyzwalacze
  gracza, więc może wejść ostatni.
- **Strażnik:** nowego automatu nie ma. Okno między CI a merge'em zamknie dopiero wymaganie aktualnej gałęzi przy merge'u
  (ochrona `main`), czyli decyzja właścicielki. Poprawka: migracja dostała numer `20270607100000`.

### L32: nowy gracz bez zamku przez pełny magazyn (23.12.2026, logi produkcji, #1336)

- **Objaw:** cztery odmowy pierwszego zapisu (`economy_too_fast`, INSERT) w dwa dni. Dwa konta z 22.12 wysłały 1000 drewna
  pół minuty po założeniu, przy limicie ok. 620, i zostały bez zamku.
- **Początek:** `8853f8a8` (#287, od 0.7.0): bilans pierwszego zapisu zna tylko zapas startowy i 6 godzin produkcji.
  Najpewniej to gra bez sieci przed pierwszym połączeniem; na telefonach graczy tego nie potwierdzono.
- **Dlaczego przeszło:** test pgTAP wprost oczekiwał odmowy przy 1000 drewna. Powtórka L8: tamta poprawka tłumaczyła
  odmowę graczowi, ale jej nie usuwała.
- **Rodzeństwo:** `castle_reset_test` miał tę samą odmowę po „Zacznij od nowa”, teraz też obcina. Znany wyjątek: pierwszy
  zapis dalej odrzucają `build_too_fast`, `train_too_fast`, `research_too_fast`, `goods_too_fast` i `army_over_limit`, bo
  budynków ani wojska nie da się obciąć bez psucia zamku. W przejrzanych logach nie było ich przy zakładaniu zamku.
- **Strażnik:** `supabase/tests/database/first_save_trim_test.sql` i `test_first_save_trimmed` w `tests/test_castle_sync.gd`.
  pgTAP nie był puszczony lokalnie (brak Postgresa), liczy go CI. Że bez poprawki zapis pada, potwierdzał usunięty test
  z `economy_growth_test.sql`.

### L33: im więcej łuczników, tym mniej ognia (26.12.2026, review PR #1382)

- **Objaw:** Taran pod ostrzałem sześciu łuczników płonął 9 s i tracił od ognia 4 HP zamiast 36, a pod ostrzałem jednego tyle,
  ile trzeba.
- **Początek:** `4e99c1b2` (#186, od 0.7.0), kosz Płonących strzał. O34 (ADR 0246) użył tego samego kodu i zrobił z ognia
  główny efekt technologii.
- **Dlaczego przeszło:** testy podpalały jednym strzałem. `_ignite` ustawiał licznik od nowa, a obrażenia padają tylko przy
  pełnej sekundzie, więc trafienia częstsze niż co sekundę odsuwały je bez końca.
- **Rodzeństwo:** ten sam wzór mieli Żagwiarze podpalający budynek: jeden zabierał ogniem 40 HP w 10 s, dwóch albo trzech
  0, a ogień nie przechodził na sąsiadów, dopóki ktoś bił. Poprawione: wszystkie podpalenia budynku idą przez
  `Battle._set_alight`, które nie rusza płonącego. Kolczatka liczy sekundy z zegara bitwy.
- **Strażnik:** `test_many_archers_do_not_stop_the_fire` i `test_two_archers_alternating` w `tests/test_fire_arrow_tech.gd`
  oraz `test_many_fire_raisers_burn_and_spread` w `tests/test_unit_traits.gd`, padają po cofnięciu poprawki.

### L34: szkolenie w miejsce poległych przed weryfikacją ataku daje `army_over_limit` (27.12.2026, logi produkcji)

- **Objaw:** zapis zamku odrzucony 46 s po szybkim ataku (147 jednostek, 36 ocalałych), 14 s przed końcem weryfikacji. Gra
  wczytała zamek z serwera i cofnęła postęp od poprzedniego zapisu. Odrzuconego zapisu nie ma w logach, więc przyczynę
  ustalono z kodu i czasów, nie z jego treści.
- **Początek:** `33276048` (#428, od 0.7.0): polegli znikają z armii od razu, ale do serwera idą jeszcze w oddziałach.
  `free_in_squad` liczył ich miejsca jako zajęte, a `free_army` nie, więc szkolenie do nowego oddziału przechodziło.
- **Dlaczego przeszło:** testy strat sprawdzały wolne miejsca w oddziale, nie w całej armii, a `train_after_losses_test.sql`
  zakłada, że straty już czekają w `castle_army_pending`. Przed końcem weryfikacji ich tam nie ma.
- **Rodzeństwo:** `free_in_squad` i `tents_total` liczą `held` dobrze, a łączenie i dzielenie oddziałów czeka na rozliczenie.
  Utrzymania w żywności zapis zamku nie sprawdza (tylko start ataku). Limit na serwerze zostaje bez zmian.
- **Strażnik:** `test_unsettled_losses_keep_army_places` w `tests/test_recruitment.gd`, pada bez poprawki.

### L35: prezent na Sezon 1 nie trafiłby do nikogo, bo numer 1 zużył anulowany sezon (28.12.2026, review PR #1391)

- **Objaw:** wykryte przed wgraniem. Na produkcji sezon 1 jest anulowany (próba z 8.12), więc prawdziwy Sezon 1 dostanie numer 2,
  a władcy testerów byli dawani tylko przy `p_season = 1`.
- **Początek:** ten sam PR; warunek przepisany z odznaki Pionier.
- **Dlaczego przeszło:** testy zaczynają od pustej tabeli `seasons`, gdzie pierwszy sezon zawsze ma numer 1.
- **Rodzeństwo:** ten sam błąd miały Pionier (odznaka i tytuł 101) i Harcownik (`private.season_legacy_unit`) w
  `private.grant_season_rewards`. Poprawione migracją `20270704100000_first_real_season.sql`. Teksty gry
  i listy pokazywały `seasons.number` („Sezon 2” na pierwszy); teraz liczą go `SeasonNumbers.shown` i `private.season_ordinal`.
- **Reguła:** „pierwszy sezon” to pierwszy nieanulowany (`private.season_ordinal`), nigdy numer 1. `seasons.number` to klucz; do napisu idzie numer bez anulowanych
  (klient: `SeasonNumbers.shown`).
- **Strażnik:** `supabase/tests/database/season_ordinal_test.sql` i `tests/test_season_numbers.gd`. Prezent testerów nie zależy już
  od sezonu, przyznaje go admin (ADR 0247).

### L36: link do Discorda w grze wygasł (30.12.2026, zgłoszenie właścicielki)

- **Objaw:** przycisk „Discord” na ekranie tytułowym i w Ustawieniach otwiera nieważne zaproszenie (API: `Invite is expired`).
- **Początek:** `7e7b7a2b` (#397, od 0.7.0): w grę trafiło zaproszenie, które miało termin ważności.
- **Dlaczego przeszło:** test sprawdza tylko, że adres zaczyna się od `https://discord.gg/`, a link w dniu dodania działał.
- **Rodzeństwo:** w kodzie gry to jedyne zaproszenie Discord (`git grep discord.gg`).
- **Strażnik:** brak automatycznego, bo testy gry działają bez sieci. Nowe zaproszenie sprawdzone w API: ważne, `"expires_at":null`.

### L37: duży atak na dużym zamku szedł w 7–8 klatkach na sekundę (30.12.2026, zgłoszenie właścicielki)

- **Objaw:** atak 29 oddziałów na zamek z 831 budynkami (544 jednostki w bitwie) klatkował, a Pomiń wyglądało na zawieszenie. Krok
  symulacji trwał ok. 29 ms na komputerze, a gra potrzebuje 30 kroków na sekundę.
- **Początek:** narastało z jednostkami i budynkami: `artillery_target` (`7509adcd`, #539, od 0.8.0) przeglądał wszystkie budynki
  dla każdego działa co krok, `_hunt_target` (`4da32ae5`, #766, od 0.12.0) bez osiągalnego celu szukał dróg od nowa co krok, a strzelcy na murach szukali wroga także w trakcie
  przeładowania.
- **Dlaczego przeszło:** testy sprawdzają wynik bitwy, nie czas kroku, a L11 mówiła tylko o rysowaniu.
- **Rodzeństwo:** profil całego kroku na dwóch prawdziwych atakach; poprawione też baszty, pułapki, Gospodarka i konnica w polu. Po
  poprawce 2,9× szybciej (17 oddziałów: 2×), wynik bitwy ten sam.
- **Strażnik:** `tests/test_battle_speed.gd` pilnuje, że skróty dają to samo co pełne przeszukanie. Czasu CI nie mierzy, bo
  maszyny są różne; mierzy się go ręcznie według reguły.

### L38: po poprawce L37 atak przy x4 dalej szedł w ok. 10 klatkach na sekundę (1.01.2027, zgłoszenie właścicielki)

- **Objaw:** w 0.33.0 atak na zamek z 392 budynkami (436 jednostek) przy x4 pokazywał ok. 10 klatek na sekundę. Na komputerze krok
  trwał średnio 11 ms (najwolniejszy 56 ms), a samo zebranie odznak do rysowania 6,6 ms w każdej klatce.
- **Początek:** kroki liczył ten sam wątek, który rysuje. Budżet z #1157 zawsze przepuszczał jeden cały krok na klatkę, więc gdy krok na
  telefonie trwa dłużej niż klatka, ekran czeka na niego. L37 przyspieszyła krok, ale nie usunęła tego ograniczenia.
- **Dlaczego przeszło:** po L37 mierzony był czas kroku na komputerze, a nie czas klatki ani koszt rysowania (`squads_view`). Czas klatki
  w oknie z prawdziwym widokiem przy x4 pokazuje to od razu: 38 ms przed poprawką, równe 60 klatek na sekundę po niej.
- **Rodzeństwo:** najbliższy mur i brama były liczone co krok dla każdej jednostki i wyrzucane, a `squads_view` przeglądał całą armię dla
  każdego żołnierza. Pominięta bitwa dalej liczy się w wątku rysującym z budżetem, bo widać wtedy tylko zasłonę.
- **Strażnik:** `test_steps_do_not_block_the_frame` w `tests/test_battle_view.gd` oraz `test_building_lists_match_full_search`
  i `test_resting_guards_change_nothing` w `tests/test_battle_speed.gd`. Klatek na telefonie CI nie mierzy.

### L39: zamek rysował się setkami wywołań w każdej klatce (1.01.2027, podejrzenie właścicielki po L38)

- **Objaw:** ten sam atak co w L38. Zamek celu z 831 budynkami (437 odcinków fosy, 191 palisady) to 649 wywołań rysowania w każdej
  klatce, a z drugim takim zamkiem pod spodem 1298 i 4,7 ms na komputerze. Telefon ma na to dużo mniej mocy.
- **Początek:** każdy budynek rysował osobno podwórze, cień, siebie, wpusty i okapy, każde z własnej tekstury. Do tego mapa celu
  zakrywała własny zamek gracza, ale nikt go nie chował, więc rysowały się oba.
- **Dlaczego przeszło:** L11 pilnowała, jak często uruchamia się `_draw`, a nie ile pracy zostawia karcie graficznej. Pomiar klatek
  z L38 był w trybie headless i bez zamku, więc nie mógł tego pokazać.
- **Rodzeństwo:** własny zamek poza bitwą i plan ataku używają tej samej warstwy, więc też rysują się jednym obrazem. Zostały odznaki
  oddziałów, ok. 100 wywołań w dużej bitwie.
- **Strażnik:** `test_patched_picture_matches_whole` i `test_castle_is_one_picture_and_covered_one_hides` w
  `tests/test_castle_layer.gd`.
