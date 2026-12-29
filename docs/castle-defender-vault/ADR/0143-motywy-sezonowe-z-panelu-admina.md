# ADR 0143: Motywy sezonowe z panelu admina (zima i święta)

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur|ADR 0250]] (zamek na pustyni bez śniegu i lodu)
- **Data:** 2026-12-11
- **Issue:** #729

## Kontekst

Ticket #729 prosi o wymianę grafiki powitalnej i ogólnego motywu gry pod porę roku albo event (zima, Halloween),
sterowaną z panelu admina bez nowego APK. Ticket proponuje wgrywanie grafik (URL, upload), a zasada 1 z `CLAUDE.md`
mówi, że cała grafika powstaje w kodzie. Ekran startowy (`TitleArt`) to proceduralna nocna scena oblężenia z deszczem
i piorunami. Mapę rysuje `TerrainRenderer`, budynki trzyma w cache `BuildingTextures` (klucz bez motywu), kolory to
stałe w `Palette`. Śniegu ani pogody w kodzie nie ma ([[Widok zamku]] punkt 7 je planuje). Panel admina już steruje
grą przez `feature_flags` ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]) z oknem dat liczonym czasem serwera.

## Decyzja

1. **Motywy są w kodzie gry.** Na start są dwa: `normal` (obecny wygląd) i `winter`. Panel tylko wybiera motyw
   i planuje okno, niczego nie wgrywa. Nowy motyw to nowy kod i nowe APK.
2. **Zapis w `feature_flags`, bez nowej tabeli.** Motyw `X` to wiersz `event.theme.X` (rodzaj `event`):
   `enabled`, `starts_at`, `ends_at` i ustawienia w `metadata`. Motyw jest aktywny jak każda flaga (włączony i w oknie
   czasu serwera). `normal` nie ma wiersza: działa, gdy żaden motyw nie jest aktywny. Gdy aktywne są dwa, wygrywa ten,
   który zaczął się później (bez `starts_at` = najwcześniej), a przy remisie pierwszy po kluczu. Klucz, którego gra
   nie zna, jest pomijany.
3. **`metadata` motywu** (wszystko opcjonalne):
   - przełączniki części, domyślnie `true`: `title` (ekran startowy), `terrain` (mapa), `buildings` (budynki),
     `snowfall` (padający śnieg), `festive` (dodatki świąteczne);
   - `banner_pl`, `banner_en`: baner pod logo na ekranie startowym, do 36 znaków. Pusty albo brak oznacza tekst
     domyślny „Wesołych Świąt!” / „Merry Christmas!”. Font gry rysuje samodzielne skróty surowców (Dr, Ka, Ży, Zł)
     jako ikony, więc „100 Zł” w banerze pokaże monetę.

   Baza sprawdza typy i długość wyzwalaczem dla kluczy `event.theme.*` (błąd `bad_theme_metadata`). Klient sprawdza
   to samo jeszcze raz (treść z panelu jest niezaufana) i zły wpis zastępuje wartością domyślną.
4. **Zima na ekranie startowym.** Z dodatkami świątecznymi (`festive`) to spokojny gród nocą bez oblężenia: pada
   śnieg, na murach leży śnieg, na blankach wiszą lampki, na dziedzińcu stoi choinka, a sanie Mikołaja z 4 reniferami
   przelatują po niebie na tle księżyca co ok. 8 s. Wszystko jest deterministyczne i liczone z czasu, tak jak pioruny.
   Pod logo jest baner z panelu. Bez `festive` scena oblężenia zostaje jak dziś, ale w śniegu, z padającym śniegiem
   zamiast deszczu i bez piorunów.
5. **Zima na mapie, wyłącznie wizualnie.** Trawa zamienia się w śnieg, woda w lód bez błysków, ścieżki w ubity
   śnieg. Odcień pory dnia jest chłodniejszy, a nad widokiem zamku pada deterministyczny śnieg. Przejścia, walka
   i symulacja się nie zmieniają.
6. **Śnieg na budynkach to jedna ogólna nakładka.** Po narysowaniu tekstury śnieg z palety kładzie się na górnych
   krawędziach (dachy, blanki) wszystkich budynków wszystkich epok, po wykryciu drzwi i flag. Motyw wchodzi do klucza
   cache tekstur.
   Przy `buildings` razem z `festive` (decyzja właścicielki z 2026-12-11) mury, brama, wieże, baszty, Strażnica
   i Dwór mają girlandę lampek: żarówka co 2 px na górnej krawędzi, na Dworze pod okapem. Miejsca wykrywa się raz na
   teksturę (przed śniegiem), kolory `Palette.FAIRY_LIGHTS` biegną po girlandzie co ok. 0,4 s, a nocą wokół żarówek
   świeci słaba łuna. Lampki widać na własnym zamku i na zamku celu ataku; uszkodzone budynki ich nie mają.
7. **Motyw zmienia się przy starcie.** Gra czyta motyw z cache flag przy starcie, a odświeżenie z serwera działa od
   następnego uruchomienia, bez przebudowy tekstur w trakcie gry. Wyjątek: ekran startowy przełącza się od razu, gdy
   odpowiedź przyjdzie, zanim gracz go zamknie.
8. **Motyw jest globalny**: obejmuje własny zamek, widok ataku i powtórki. Bez sieci działa motyw z cache, a bez
   cache `normal`. Gracz nie ma przełącznika w Ustawieniach.
9. **Kolory zimy i świąt** idą do nowych ramp w `Palette` (śnieg, lód, czerwień, złoto, zieleń choinki), a nie
   w kodzie rysującym.
10. **Panel**: zakładka „Motywy” w `castle_defender_admin` pokazuje `normal` (aktywny, gdy żaden inny) i `winter`,
    ustawia okno albo ręczne włączenie, przełączniki części i baner PL/EN. Zapisuje bezpośrednio do `feature_flags`
    z tokenem admina (granty i RLS z ADR 0021) bez `RETURNING *`, bo gracz ani admin nie czyta `id` i `updated_by`
    (błąd z [[ADR/0140-woz-kupca-powtarzanie-wizyty-i-push|ADR 0140]]).

## Rozważane opcje

- **Motywy w kodzie, wybór z panelu** (wybrana): zgodne z zasadą 1, deterministyczne, bez storage i limitów plików.
- **Upload grafik z panelu (Storage, URL)**: odrzucone. Łamie zasadę 1, wymaga pobierania i walidacji plików,
  a grafika rastrowa nie pasuje do palety i skalowania pikseli.
- **Nowa tabela `themes`**: odrzucona. `feature_flags` ma już okno czasu serwera, RLS, testy, cache i odczyt
  w kliencie. Zostaje tylko walidacja `metadata`.
- **Ręcznie przerysowane zimowe budynki**: odrzucone. Około 40 rysunków razy epoki, a jedna nakładka daje spójny
  efekt na każdym budynku, także przyszłym.
- **Przełączanie motywu w trakcie gry**: odrzucone. Przebudowa wszystkich tekstur w trakcie daje przycięcia na
  telefonie, a motyw zmienia się rzadko.
- **Przełącznik motywu dla gracza**: na później.
- **Święta także na mapie**: lampki na murach, wieżach i Dworze przyjęte (punkt 6), choinka na mapie na później.
  Lampki zależą od `festive`, więc motyw zimy może trwać po świętach bez nich (admin wyłącza `festive`).

## Konsekwencje

- Gra: nowe klasy motywu (wybór aktywnego motywu z flag i jego ustawienia), zimowe warianty `TitleArt`,
  `TerrainRenderer` i `BuildingTextures`, warstwa padającego śniegu i chłodny odcień w `AmbientView`. Testy:
  wybór motywu i walidacja `metadata`, determinizm i kolory tylko z palety w każdym wariancie.
- Baza: migracja z wyzwalaczem walidującym `metadata` kluczy `event.theme.*` i wierszem startowym `event.theme.winter`
  (wyłączonym). Testy pgTAP: admin zapisuje dobre ustawienia, zły `metadata` i gracz są odrzucani.
- Dane graczy: żadne. Motyw nie przyznaje nagród i nie zmienia symulacji, więc nie ma czego oszukiwać.
- Praca idzie trzema PR-ami w stosie: (1) system motywów i zimowy ekran startowy, (2) zimowa mapa i padający śnieg,
  (3) śnieg na budynkach. Zakładka „Motywy” to osobny PR w `castle_defender_admin`, wydawany przed grą albo razem
  z nią.
- Halloween i kolejne motywy to dalsze tickety: każdy wymaga kodu i APK.
- **Jak dodać motyw** (np. Halloween): (1) id w `GameTheme.KNOWN` i jego warianty rysunku (ekran startowy,
  `TerrainRenderer`, nakładka budynków) z kolorami w nowej rampie `Palette`; (2) migracja z wierszem
  `event.theme.<id>` (rodzaj `event`, wyłączony); walidację `metadata` daje już wyzwalacz; (3) testy: palety,
  determinizm, wybór z flag; (4) panel pokaże motyw w zakładce „Motywy” po kluczu `event.theme.*`. Motyw działa
  u graczy dopiero w APK, które go zna; starsze APK pomijają nieznany klucz i zostają przy `normal`.

## Dotknięte notatki

- [[Widok zamku]]: punkt 7 (atmosfera) dostał śnieg z motywu zimy.
- [[Otwarte pytania]]: wpis w „Ustalone”.
