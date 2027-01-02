# scripts/ui/

**UI / HUD** — panele i nakładki w rozdzielczości logicznej 320×180, font 8 px.
Wejście: dotyk (`InputEventScreenTouch` / `ScreenDrag`); mysz tylko przez emulację.

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `hud.gd` | Główny HUD: układ (prostokąty), stan, dotyk, tryby (oglądanie / budowa / …), skróty do paneli |
| `hud_painter.gd` | Wygląd HUD-u: rysuje stan `Hud` zestawem `PixelUi` (ADR 0065) |
| `battle_shout.gd` | Okrzyki generała w ataku: kiedy i co woła w dymku pod medalionem |
| `build_panel.gd` | Pasek wyboru budynków |
| `queue_panel.gd` | Kolejka: budowa, szkolenie i badania (#1243); przy budowie w toku przycisk Reklama (skrócenie za reklamę z nagrodą, #33) i pas jeńców (#1424) |
| `research_panel.gd` | Drzewko badań |
| `recruit_panel.gd` | Ekran Wojsko / rekrutacja |
| `attack_panel.gd` / `attack_planner.gd` | Atak i plan manewrów; przyciski stron „Fale 1 i 3: <strona> ▸” (ADR 0232) i „Fale 2 i 4: <strona> ▸” (#834) i znacznik startu na mapie (#601) |
| `defense_panel.gd` | Ustawienia obrony |
| `target_picker.gd` | Wyprawa: 3 karty celów w ramkach epoki z portretem na tarczy herbowej, gracze z serwera i boty (#24, #673) |
| `bot_picker.gd` | Pełna lista 20 zamków-botów w panelu epoki z zakładkami epok (#26, #673); Planuj otwiera Skład wyprawy, potem plan (#312, #653) |
| `army_picker.gd` | Skład wyprawy: gracz zaznacza oddziały do ataku w limitach (#653, #659, ADR 0063) |
| `result_panel.gd` | Podsumowanie bitwy w ramce epoki (pasek zniszczeń, kafelki celów, #673); po powtórce raport obrony (#29) |
| `replay_panel.gd` | Historia obron: 10 ostatnich obron z serwera z nickiem i siłą napastnika, strony i tarcze (#29, #328) |
| `push_prompt.gd` | Okienko zgody na powiadomienia przy Wyprawie: Tak / Nie teraz (#30) |
| `siege_prompt.gd` | Okno przed falą Oblężenia: skład fali i nagroda, Zacznij / Wróć (#753) |
| `attack_warning.gd` | Ostrzeżenie chronionego nowego gracza przed atakiem na gracza: Atakuj / Wróć (#1124) |
| `defense_notice.gd` | Okienko o nowych atakach po połączeniu: Historia / OK (#328) |
| `info_popup.gd` / `info_text.gd` | Karty info i teksty; „?” z karty budynku z zakładkami Poziomy i Jednostki albo Odbiorcy |
| `level_info.gd` | Tabela poziomów budynku (#1247): co daje każdy poziom epoki, liczone z danych gry |
| `settings_panel.gd` | Ustawienia w okienku epoki z ikonami: język (flagi), dźwięk, samouczek, powiadomienia, konto Google, Discord, Zacznij od nowa; potwierdzenia jako okienka (#177, #673) |
| `game_language.gd` | Język gry (#64): telefon po polsku → PL, każdy inny → EN; wybór z Ustawień w profilu gracza (`language`) ma pierwszeństwo; ustawia `TranslationServer` |
| `lang.gd` | Tłumaczenie napisów (#64): `Lang.t(pl)` i `Lang.short(pl)` (skróty, klucz `skrót:`); klucz to polski tekst, EN z `localization/strings.csv`; brak EN → polski |
| `onboarding_panel.gd` | Pierwsze uruchomienie: imię gracza, nazwa zamku, domyślny władca (#228) (okienko w ramce epoki, #673) |
| `tutorial_hints.gd` / `tutorial_prompt.gd` | Mini-samouczek: podświetlenie kolejnego dotknięcia i pytanie o wyłączenie (#251) |
| `sync_curtain.gd` / `sync_loader_panel.gd` | Zasłona ładowania przy synchronizacji z serwerem: każdy start z serwerem i przywracanie zamku, bez migania (#316, #502); po Pomiń w bitwie pojedynek konnych rycerzy, aż wynik będzie gotowy |
| `shop_panel.gd` | Sklep w Targu (#408, #577, #673): „Targ” na wstędze, grupy jako rzędy kart w ramce epoki z nazwą na wstędze (jedna oferta na cały rząd, dwie po połowie, obie jako stragany ze stosem towaru na półce); darmowe oferty (surowiec, pakiet „wóz”, skrócenie budowy) z opcjonalną ikoną z panelu admina (ADR 0066), Odbierz, odliczanie, Magazyn pełny, Brak budowy, Brak połączenia; nad nimi oferty za reklamę (#33) z ikoną odtwarzania i „Obejrzyj 2/6” (wyczerpane przy otwarciu schodzą pod darmowe), „Limit na dziś” i wyborem surowca ×2; na końcu zakładki Złoto paczki za pieniądze (#894) z ceną z Google i okienkiem zgody; skrócenia budowy w zakładce Czas; w czasie sprzedaży zakładka Władcy (#1217) |
| `ruler_offer_card.gd` | Sprzedaż Jarla i Konunga (#1217) oraz portretów Mieszka i Jana (#1357) w Targu: kafelki, po 4 na stronie, i okno z osadą (`scripts/gfx/ruler_scene.gd`), perkiem, informacjami przed zapłatą i ceną |
| `mail_panel.gd` | Poczta władcy (#411): lista wiadomości, wiadomość z nagrodą i Odbierz, Poczta wymaga połączenia |
| `news_panel.gd` | Tablica (#707, ADR 0085): modal z zakładką Wieści, lista z datą, treść wieści, Wróć; otwarcie oznacza wieści jako obejrzane |
| `scout_panel.gd` | Zwiady z karty Stanicy zwiadu: zwiad w drodze z czasem powrotu i paskiem, pod nim raporty od najnowszego |
| `damage_panel.gd` | Zniszczenia z karty Kasztelanii (#711): ruiny po ataku PvP z procentem i czasem odbudowy, dotyk pokazuje budynek, „Odbuduj od razu” za złoto (ADR 0255) |
| `scout_notice.gd` | Okno nowego raportu zwiadu z oka przy portrecie: cel, wynik, Atakuj i Odrzuć |
| `stats_panel.gd` | Statystyki z karty Dworu (#564): zakładki Gospodarka, Zbrojownia i Wojsko, wiersze liczone z danych zamku, odświeżane co sekundę |
| `ruler_panel.gd` | Widok władcy z portretu: okienko w ramce epoki ze wstęgą z imieniem, portret na tarczy herbowej, perk z badań pod listwą, Poczta i Zamknij w górnych rogach okienka, na dole „Wybierz władcę” albo „Draft władców” (#32, #658, #673, #871) |
| `season_ruler_panel.gd` | Władcy sezonowi (#871): wybór władcy na sezon i okno kolejności w drafcie top 4 z ▲ i Zapisz |
| `update_panel.gd` | Okno aktualizacji (#336): komunikat o nowej wersji (Aktualizuj / Później) albo ekran blokady (Aktualizuj / Sprawdź ponownie) |

Orkiestracja trybów: `scripts/main.gd`. Ikony/rysunki UI: `scripts/gfx/pixel_icons.gd`, `pixel_font.gd`.
Wspólny zestaw rysowania UI (przyciski, plakietki, dymki, przyciemnienia jako tokeny): `scripts/gfx/pixel_ui.gd`;
panele i okienka rysują przez niego (`PixelUi.popup`, `screen_backdrop`, `divider`, przyciski przez `Hud.paint_button`)
w ramkach epoki `PixelUi.theme_age` (skill `pixel-ui-design`).
