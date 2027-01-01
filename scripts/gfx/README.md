# scripts/gfx/

Proceduralne rysowanie pixelart (bez zewnętrznych PNG). Kolory **tylko** z `palette.gd`.
Tekstury generuj raz i cache’uj (`ImageTexture`); nie rysuj przez `set_pixel` co klatkę.

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `palette.gd` | Palety epok + kolory UI; rampy budynków `BUILDING` (ADR 0067), budynków epok II–VI `BUILDING_AGES` z proporcami `BUILDING_FLAGS` (ADR 0071) i podłoża `TERRAIN` (ADR 0068) |
| `pixel_canvas.gd` | Prymitywy (`hash2`, dachy, dithering, …) |
| `building_art.gd` | Wygląd budynków (poziomy, zniszczenia, autotiling); materiały epok `age_stone`/`age_roof`/`age_flag` i Dwory II–VI (ADR 0071, ADR 0126, ADR 0182) |
| `house_kit.gd` | Prymitywy domów epoki I z góry (#667, ADR 0067): dach z fakturą, fasada, szczyt, komin, palenisko, podwórze, rekwizyty z map znaków; faktury dachówki i łupku oraz ciosy kamienia epok II–IV (ADR 0071) |
| `mvp_building_art.gd` / `age_ii_building_art.gd` | Budynki MVP z #35 (od #667 w stylu ADR 0067: rampy `BUILDING`, trawa z `TERRAIN_GRASS`, podwórze przy studni i kamieniołomie) i budynki epoki II z #102 (Młyn, #388, Kaplica, #391); od ADR 0071 Targ, Młyn i Kaplica w rampach epok |
| `age_iii_building_art.gd` | Kamienne budowle epoki III (#103) oraz Węglarz, Kopalnia rudy (#462), Kuźnia (#463), Płatnerz (#464), Warsztat kuszniczy (#465), Fosa wodna (#446) i Baszta okrągła (#444); od ADR 0071 w kamieniu i dachu epoki, z rekwizytami wytwórców |
| `viking_building_art.gd` | Budynki zamku wikinga (ADR 0192): w epokach I–III długie domy i dachy (#1215), w IV–VI akcenty na zwykłych budynkach (#1216), tarcze na murach; ten sam układ ma Mieszko I (#1355); styl bierze `BuildingTextures.styled(ruler)` |
| `desert_building_art.gd` | Budynki Saladyna i Al-Mansura (#1410, ADR 0250): płaskie dachy domów, zamiana kolorów gotowego obrazu na pustynne (`paint`), Kasba, Donżon i brama w epokach władcy (I–III, IV–VI) oraz Dom mądrości w każdej |
| `crusader_building_art.gd` | Budynki de Molaya i von Jungingena (#1432, ADR 0252): Komandoria, Donżon, brama i Kaplica w epokach władcy (I–III, IV–VI); kolory pustyni daje `DesertBuildingArt.paint` |
| `japan_building_art.gd` | Budynki Nobunagi i Ieyasu (#1456, ADR 0254): Goten, Donżon, brama i Kaplica w epokach władcy (I–III, IV–VI), kolory dachów reszty domów w tych epokach i proporce |
| `japan_looks.gd` | Portrety, tarcze i ozdoby Nobunagi i Ieyasu (#1452, ADR 0254) |
| `polish_building_art.gd` | Własne rysunki Dworu i Kapliczki polskich władców (ADR 0238): Mieszka I w epokach I–III (#1355, Palatium) i Jana III w IV–VI (#1356, Pałac) |
| `age_iv_building_art.gd` | Budowle epoki IV z własnym rysunkiem na każdym poziomie 16–20: Rusznikarnia (#620, od ADR 0071 z hakownicami pod łupkiem), Prochownia (#616, kamienna komora z beczkami i znakiem ostrzegawczym), Saletrzarnia (#643, warzelnia z pryzmami ziemi i kotłem) |
| `age_v_building_art.gd` | Budowle epoki V z własnym rysunkiem na każdym poziomie 21–25: Kurtyna ziemna z okładziną (#958, mur od poziomu 21, wał 6 px z darnią i ceglaną okładziną, ADR 0129) |
| `building_textures.gd` | Cache tekstur budynków, `warm_up()` |
| `terrain_renderer.gd` | Tekstura terenu z mapy w rampach `Palette.TERRAIN` (#667, ADR 0068): kafelki bazowe przez `blit_rect`, piksele liczone tylko na zboczach, brzegach, mostach i ozdobach; nawierzchnia dróg i most według epoki zamku (`render(map, age)`, ADR 0069: ziemia, żwir, bruk, płyty); `build_grid` to osobna warstwa krzyżyków siatki budowy (tylko w trybie budowy) |
| `desert_terrain.gd` | Pustynia w zamku władców pustyni (#1407, ADR 0250) i krzyżowców (#1429, ADR 0252): zamienia gotowy zielony teren na piasek z oazą, palmami i krzewami z ramp `Palette.DESERT_*`; tylko czyta mapę |
| `cherry_terrain.gd` | Kwitnące wiśnie w zamku władców Japonii (#1453, ADR 0254): zamiast części krzaków i kęp trawy; tylko czyta mapę, zimą ich nie ma |
| `portrait_art.gd` | Portret władcy w okręgu do HUD-u (#228) |
| `castle_view.gd` | Widok zamku na mapie; okap przybudówki dochodzi do lica muru (`_add_eaves`, #830) |
| `ambient_view.gd` | Dym, błyski wody w kolorach `TERRAIN_WATER` (niska częstotliwość) |
| `kind_highlight.gd` | Podświetlenie wszystkich budynków jednego rodzaju na przyciemnionej mapie (#1224) |
| `pixel_font.gd` / `pixel_icons.gd` | Font 8 px i ikony UI (skróty surowców w tekście rysują się ikonami; ikony sklepu 12×12 `SHOP_ICONS` z eksportem dla panelu admina do `tools/shop_icons.json`, ADR 0066) |
| `smith_icon.gd` | Animowany kowal przy kowadle 22×16 (3 klatki) na zasłonie ładowania (#316) |
| `duel_icon.gd` | Pojedynek dwóch konnych rycerzy, każdy 30×27 (3 układy nóg × 3 ręki), na zasłonie po Pomiń |
| `brand_icons.gd` | Ikony 9×9 Google i Discord (kolory z `Palette.BRAND`) pod „Graj” na ekranie tytułowym (#657) |

Determinizm faktury: `PixelCanvas.hash2()`, nie `randf()` bez seeda.
