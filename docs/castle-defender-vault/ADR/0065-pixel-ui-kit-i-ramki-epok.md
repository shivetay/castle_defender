# ADR 0065: Wspólny zestaw UI w pixel arcie i ramki zależne od epoki

- **Status:** przyjęty
- **Data:** 2026-12-03
- **Issue:** #673

## Kontekst

HUD (`scripts/ui/hud.gd`, 1031 linii) i 22 panele rysują przyciski i tła sami albo przez
`Hud.paint_button` i `Hud.backdrop_rect`. Przyciski to płaskie deski bez ramek, ikony menu mają
7×7 px bez cieniowania, karta budynku to ciemny prostokąt, a przyciemnienia tła mają pięć różnych
przezroczystości (0.7–0.95). Właścicielka ocenia HUD jako mało atrakcyjny i bez klimatu i jako wzór
stylu wskazała ikony pixel art z obrysem, 3–4 tonami cieniowania i ciepłym tłem.

## Decyzja

- Ramki, przyciski i karty rysuje jeden zestaw funkcji UI (`PixelUi`, statyczne funkcje rysujące
  w duchu `PixelCanvas`) ze stałymi tokenami: przezroczystości tła, odstępy, kolory ramek.
  Panel nie rysuje własnej ramki ani przycisku obok zestawu.
- Materiał ramek, przycisków i karty zależy od epoki gracza: I drewno i strzecha, II drewno i gont,
  III wapień i dachówka, IV szary kamień i łupek. Rampę wybiera jedna funkcja epoki.
- Kolor tekstu (`INK`) i kolory statusów (`VALID`, `ACCENT`) są wspólne dla wszystkich epok.
- Kolory UI biorą się z istniejących palet. Najwyżej 2 nowe kolory w `Palette.UI` i tylko wtedy,
  gdy zaakceptowana makieta pokaże, że bez nich się nie da.
- Ikony UI mają obrys z najciemniejszego tonu materiału, 3–4 tony i światło z lewej góry
  (skill `pixel-ui-design`). Rozmiar ikon menu ustala PR z nowym wyglądem po akceptacji makiety.
- Każda widoczna zmiana UI ma najpierw makietę 320×180 generowaną z kolorów `Palette`. Makiety nie
  trafiają do repozytorium.
- Kolejność: najpierw zestaw i podział `hud.gd` bez zmian wizualnych, potem nowy wygląd, potem
  panele w osobnych ticketach.

## Rozważane opcje

- **Zestaw UI z tokenami i ramkami epok** (wybrana): jeden wygląd w całej grze, epoka widoczna
  także w interfejsie, zmiana stylu w jednym miejscu.
- **Ramka wspólna dla wszystkich epok**: prostsza, ale HUD nie rośnie razem z zamkiem.
- **Poprawki wyglądu bez refactoru**: szybciej, ale każdy z 22 paneli trzeba by poprawiać osobno,
  a niespójność wróciłaby z następnym panelem.
- **Grafika z plików (spritesheet UI)**: odrzucona przez zasadę 1 w `CLAUDE.md`.

## Konsekwencje

- `hud.gd` dzieli się na układ, rysowanie i wejście; dotychczasowe testy układu zostają.
- Panele przechodzą na `PixelUi` w osobnych ticketach; do tego czasu `Hud.paint_button` jest
  nakładką na zestaw, więc nic się nie psuje.
- Każda nowa epoka (V, VI) potrzebuje rampy ramki w zestawie.
- Review UI korzysta z listy kontrolnej skilla `pixel-ui-design`.

## Dotknięte notatki

- [[Interfejs]]: zasady ramek z epoki i wspólnego zestawu UI.
