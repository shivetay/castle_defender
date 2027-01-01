# scripts/world/

Dane i logika świata zamku (poza bitwą i UI). Tu żyje **ekonomia**, budowa i progresja.

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `terrain_map.gd` | Mapa 72×72 z seeda (trawa, woda, drogi, wysokości): teren zamku 64×64 i pas 4 kratek bez zabudowy (ADR 0240). W pamięci kratki mapy 0..71, w zapisie i na serwerze kratki terenu zamku 0..63 (`from_save`, `to_save`) |
| `world_seed.gd` / `player_profile.gd` | Seed zamku i tożsamość gracza (`user://player.json`) |
| `rulers.gd` | Władcy zamku: Kasztelan bez premii (#228) i władcy sezonowi (#871) z perkami wrodzonymi w bitwie, łupie, armii, produkcji i budowie (#872) |
| `ruler_perks.gd` | Perki władcy z technologii (#308, #39, #644, #47; ADR 0002, 0054, 0203, 0224): 1 miejsce, 4 linie po 5 poziomów, zamiana na perk z S14 za 500 zł |
| `castle_doctrine.gd` | Doktryna zamku z S5 (#107, ADR 0047): Rycerska, Murów, Kupiecka; pierwszy wybór darmowy, zmiana 100 zł i blokada 8 h |
| `building_types.gd` | Rodzaje budynków, rozmiary, stany HP → zniszczenia |
| `build_grid.gd` | Siatka budowy, sąsiedztwo, kolejność rysowania |
| `build_config.gd` / `build_queue.gd` | Koszty/czasy i kolejka budowy |
| `build_preview.gd` | Podgląd budowy przed „Buduj”: ramka, strzałki o kratkę, sprawdzenie bez kosztu (#509) |
| `economy.gd` / `economy_config.gd` | Zasoby, produkcja, magazyn; okna ×2 produkcji za reklamę (#33) w zapisie |
| `ruins.gd` | Ruiny po ataku PvP (#99): odbudowa w czasie z epoki, mniejsza produkcja w ruinie |
| `goods.gd` / `goods_config.gd` | Towary i łańcuchy produkcji |
| `research.gd` / `research_config.gd` | Badania w toku |
| `tech_tree.gd` / `tech_links.gd` | Drzewko i zależności technologii |
| `ages.gd` | Epoki |
| `recruitment.gd` / `recruitment_config.gd` | Kolejki szkolenia, limity armii |
| `attack_pick.gd` | Skład wyprawy wybrany przez gracza: limity, kolejność zamku, zapis (#653, #659, ADR 0063) |
| `unit_types.gd` | Klasy jednostek, statystyki, koszty |
| `unit_look.gd` | Nazwy jednostek według władcy: siedem wikińskich (#1214) i po cztery Mieszka I i Jana III (#1354) oraz Saladyna i Al-Mansura (#1409), ikony w `PixelIcons.RULER_UNITS` |
| `building_look.gd` | Nazwy budynków według władcy gracza: „Długi dom” i „Kamień runiczny” wikingów (#1215), „Palatium” Mieszka I (#1355), „Pałac” Jana III (#1356) oraz „Kasba” i „Dom mądrości” Saladyna i Al-Mansura (#1410), „Komandoria” de Molaya i von Jungingena (#1432), a także „Goten” Nobunagi i Ieyasu (#1456), rysunki w `VikingBuildingArt`, `PolishBuildingArt`, `DesertBuildingArt`, `CrusaderBuildingArt` i `JapanBuildingArt` |
| `scouting.gd` / `scout_config.gd` | Zwiad (#28): misja z Chaty tropicieli, wynik z seeda, raporty |
| `target_refresh.gd` | Płatne odświeżenie celów Wyprawy (#313): cena 5, 5, 7, 9…, licznik dzienny do północy |
| `save_game.gd` | Zapis/odczyt stanu zamku |
| `tutorial_goals.gd` | Cele samouczka |

Testy: `tests/test_economy.gd`, `test_buildings.gd`, `test_goods.gd`, `test_research.gd`, `test_recruitment.gd`, …
