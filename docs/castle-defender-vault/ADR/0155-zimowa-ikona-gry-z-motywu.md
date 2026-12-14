# ADR 0155: Zimowa ikona gry na telefonie z motywu sezonowego

- **Status:** przyjęty
- **Data:** 2026-12-14
- **Issue:** brak (PR #1058)

## Kontekst

PR #1058 podmieniał `icon.svg` na zimową ikonę, czyli zimową ikonę na stałe w każdym APK. Motyw zimy włącza
i wyłącza panel admina ([[ADR/0143-motywy-sezonowe-z-panelu-admina|ADR 0143]]), więc ikona też powinna iść za
motywem. Android nie pozwala aplikacji podmienić własnej ikony; da się tylko włączać i wyłączać komponenty
z manifestu. Eksport Godota 4.7 daje jeden alias `.GodotAppLauncher` (`com.godot.game.GodotAppLauncher`) z
kategorią `LAUNCHER`, wskazujący aktywność `com.godot.game.GodotApp` (`gradle_export_util.cpp`). Ikonę bierze
z `icon.svg`: cały rysunek jako `mipmap/icon` i jako warstwa przednia ikony adaptacyjnej, bez marginesu
(`export_plugin.cpp`, `load_icon_refs`). Własne wpisy wtyczek w elemencie `application` Godot wstawia przed
aktywnością gry, a alias musi stać w manifeście za aktywnością docelową.

## Decyzja

1. **Zwykła ikona to `icon.svg` z `main`.** Zimowa ikona jest tylko wtedy, gdy aktywny jest motyw zimy.
2. **Nowa część motywu `icon`** w `metadata` flagi `event.theme.winter`: boolean, domyślnie włączona, obok
   `title`, `terrain`, `buildings`, `snowfall` i `festive`. Zimowa ikona = motyw `winter` aktywny i `icon`
   włączone (`GameTheme.winter_icon`). Baza dopuszcza klucz nową migracją `20270207100000_theme_icon.sql`.
3. **Ikona zmienia się przy wyjściu gracza z gry** (`NOTIFICATION_APPLICATION_PAUSED`), nie przy starcie, bo
   Android potrafi zamknąć aplikację przy zmianie komponentu. Decyzja idzie z flag w tej chwili (sesja mogła je
   odświeżyć z serwera, bez sieci cache), a nie z `GameTheme.current` wybranego przy starcie. Pauza od okienka
   samej gry to nie wyjście: gdy trwa reklama z nagrodą (od dotknięcia do wyniku), jest otwarty formularz zgód
   reklam, czeka logowanie Google albo systemowe pytanie o powiadomienia, ikona się nie zmienia
   (`LauncherIcon.may_switch`), bo wyłączenie aliasu potrafi wtedy zamknąć aplikację i zgubić nagrodę albo wynik.
   Linki zewnętrzne (sklep, Discord) zmianę dopuszczają: gracz wychodzi z gry, a zapis idzie przy każdej pauzie.
4. **Wtyczka Androida `DunholdIcon`** (`addons/dunhold_icon`, źródło `tools/android/icon_plugin`, AAR przez
   `.github/scripts/build_icon_plugin.sh`) jak `dunhold_push`, `dunhold_ads` i `dunhold_google`. Jej manifest
   dokłada alias `com.shivetay.dunhold.icon.WinterLauncher` (domyślnie wyłączony) na `com.godot.game.GodotApp`.
   Manifest biblioteki trafia w scalonym manifeście za manifestem aplikacji, więc aktywność jest przed aliasem.
   Bez nowych uprawnień i bez danych gracza; `export_presets.cfg` bez zmian.
5. **Przełączanie:** najpierw włącza ikonę, która ma być widoczna, potem wyłącza drugą, zawsze z `DONT_KILL_APP`
   i tylko gdy stan komponentu jest inny. Zima to jawne `ENABLED` aliasu zimy i `DISABLED` aliasu Godota, zwykła
   ikona to stan domyślny z manifestu obu (bez trwałych zmian w telefonie). Komponenty są w pakiecie aplikacji
   (`packageName`, w debug APK `com.shivetay.dunhold.debug`), nazwy klas aliasów od pakietu nie zależą. Gdy
   któregoś aliasu brak, wtyczka nic nie zmienia.
6. **Nazwy aliasów są na stałe, a wydanie bez aliasu zimy jest błędem.** Telefon z zimową ikoną ma wyłączony
   alias Godota; APK bez aliasu zimy zostawiłby go bez ikony gry. Eksport bez AAR daje błąd w logu, a w CI
   `.github/scripts/check_launcher_icons.sh` po eksporcie APK i AAB sprawdza scalony manifest (oba aliasy, cel
   aliasu zimy i kolejność) i przerywa job.
7. **Grafika bez PNG.** Zimowa ikona to VectorDrawable (XML) z rysunku 32×32 z PR #1058: tło w kolorze nocnego
   nieba, a cały rysunek jako warstwa przednia na 108 dp, tak jak Godot eksportuje zwykłą ikonę. Maska launchera
   pokazuje tylko środkowe 72 dp (ok. 21×21 px, w najgorszym razie koło), więc rysunek zimy jest ułożony pod
   maskę: scena jest skupiona w środku, a brzegi wypełnia tło. Zwykła ikona zostaje bez zmian. Na Androidzie 7
   cały rysunek. Bez ikony monochromatycznej, jak zwykła.
8. **Przyjęte ograniczenia:** ikona zmienia się dopiero po uruchomieniu gry w czasie zimy (i z powrotem po
   zimie); część launcherów usuwa skrót z ekranu głównego przy zmianie; ikony w Google Play to nie zmienia.
9. **Panel**: przełącznik „Ikona” w zakładce „Motywy” to osobny PR w `castle_defender_admin`.

## Rozważane opcje

- **Dwa aliasy, przełączanie przy wyjściu do tła** (wybrana): jedyna droga w Androidzie bez nowego APK.
- **Zimowa ikona na stałe w `icon.svg`** (pierwsza wersja PR #1058): odrzucona, zima trwałaby w każdym APK.
- **Przełączanie przy starcie gry**: odrzucone, zmiana komponentu potrafi zamknąć aplikację na oczach gracza.
- **Ikona z `GameTheme.current`**: odrzucone, motyw wybrany przy starcie nie widzi odświeżenia flag w sesji.
- **Alias wpisany przez `_get_android_manifest_application_element_contents`**: odrzucone, Godot wstawia go
  przed aktywnością gry, a Android pomija alias zadeklarowany przed celem.
- **Ostrzeżenie zamiast błędu przy braku AAR** (jak przy innych wtyczkach): odrzucone, zostawiłoby telefony bez ikony.
- **Pierwszy rysunek zimy z PR #1058 bez zmian**: odrzucony w review, maska ucinała większość sceny.
- **Margines dookoła rysunku (zmniejszony zamek na tle)**: odrzucony, rysunek ułożony pod maskę wykorzystuje
  koło lepiej; margines dla zwykłej ikony to zmiana presetu eksportu (zgoda właścicielki).
- **Zmiana ikony przy każdej pauzie**: odrzucona w review, reklama na pełnym ekranie i logowanie Google też
  pauzują grę.

## Konsekwencje

- Gra: `LauncherIcon` (wybór ikony z flag, `may_switch` i wywołanie wtyczki), część `Part.ICON` w `GameTheme`,
  wywołanie w `main.gd` przy wyjściu do tła; stan okienek w `RewardedAds.covers_game`, `GoogleSignIn.pending`
  i `PushNotifications.asking`. Testy też w `tests/test_rewarded_ads.gd`. Testy: `tests/test_launcher_icon.gd`, `tests/test_game_theme.gd`.
- Baza: migracja `20270207100000_theme_icon.sql` (walidacja dopuszcza `icon`), testy pgTAP w
  `supabase/tests/database/theme_flags_test.sql`. Grantów, RLS i polityk nie zmienia.
- CI: AAR ikony w `release.yml` (APK i AAB) i `push-plugin.yml`, sprawdzenie scalonego manifestu po eksporcie.
- Każde przyszłe APK i AAB musi mieć wtyczkę `DunholdIcon` z aliasem `com.shivetay.dunhold.icon.WinterLauncher`.
  Usunięcie zimowej ikony wymaga najpierw wydania, które przywraca stan domyślny u wszystkich, a i tak alias
  zostaje w manifeście.
- Kolejny motyw z ikoną to kolejny alias we wtyczce (też na stałe).
- Dane graczy: żadne. Bezpieczeństwo: klient zmienia tylko własne komponenty, bez uprawnień i bez sieci.
- Do sprawdzenia na telefonie: zmiana ikony po wyjściu z gry, brak drugiej ikony, powrót po zimie, debug APK.

## Dotknięte notatki

- [[Otwarte pytania]]: wpis w „Ustalone”.
