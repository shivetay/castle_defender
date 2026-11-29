# ADR 0031: Dźwięk z plików WAV, grafika dalej tylko w kodzie

- **Status:** przyjęty
- **Data:** 2026-11-29
- **Issue:** #475 (część #61)

## Kontekst

Gra była dotąd bez dźwięku, a w Ustawieniach był przycisk „Dźwięk: wkrótce”. Zasada 1 z `CLAUDE.md`
zakazywała wszystkich assetów, nie tylko grafiki. [[Stack technologiczny]] przewidywał dźwięk z syntezatora
`AudioStreamGenerator` albo ciszę w MVP. Właścicielka chce najpierw prosty klik przy przyciskach i dźwięk
powiadomienia. Gwar zamku (głosy, targ) przyjdzie później, w #476.

## Decyzja

- **Dźwięk pochodzi z plików audio** (`.wav`, ewentualnie `.ogg`) w `assets/sfx/`. Grafika dalej powstaje
  wyłącznie w kodzie (zasada 1 bez zmian dla grafiki i fontów).
- **Pierwsze próbki generuje skrypt** `tools/make_sfx.py`: deterministyczna synteza, biblioteka standardowa
  Pythona, licencja CC0 (`assets/sfx/LICENSE.md`). Właścicielka może je podmienić na własne nagrania albo
  próbki CC0 pod tymi samymi nazwami plików. Każdy plik audio w repo ma źródło i licencję w `LICENSE.md`.
  Bez próbek z generatorów AI.
- **Klik** gra przy każdym zadziałaniu przycisku (palec puszczony na tym samym przycisku). Przeciąganie
  mapy i dotyk poza przyciskami nie klikają.
- **Powiadomienie** gra przy zdarzeniach z czasu gry, a nie w odpowiedzi na dotknięcie: koniec budowy
  albo ulepszenia, koniec badania, wyszkolenie, głód w armii, raport zwiadu, wynik sprawdzenia szczelności,
  wynik ataku (okno wyniku) i okienko o nowych atakach na zamek. Komunikaty, które są echem dotknięcia
  (np. „Ustawienia”), dają tylko klik. Seria w odstępie krótszym niż 600 ms daje jeden dźwięk.
- **Przełącznik Dźwięk: wł./wył.** w Ustawieniach, domyślnie włączony, w profilu gracza (`sound`,
  tylko na telefonie). Głośność dojdzie razem z muzyką.
- Dźwięk idzie przez szynę `SFX` tworzoną w kodzie i nie wpływa na logikę gry ani symulację bitwy.

## Rozważane opcje

- **Pliki audio** (wybrana): właścicielka woli brzmienie z prawdziwych próbek i łatwą podmianę
  na nagrania; pliki są małe (kilkanaście KB).
- **Synteza w kodzie** (`AudioStreamWAV` z bufora albo `AudioStreamGenerator`): zgodna ze starą zasadą 1,
  odrzucona, bo trudniej o naturalne odgłosy (głosy, targ) w #476.

## Konsekwencje

- `CLAUDE.md` (zasada 1) dopuszcza pliki audio w `assets/sfx/` ze źródłem i licencją.
- APK rośnie o rozmiar próbek. Przy gwarze zamku (#476) trzeba pilnować długości pętli.
- Profil gracza ma nowe pole `sound` (bool). Nie jest daną osobową i nie trafia na serwer.

## Dotknięte notatki

- [[Stack technologiczny]]: wiersz Dźwięk opisuje pliki WAV zamiast syntezatora.
