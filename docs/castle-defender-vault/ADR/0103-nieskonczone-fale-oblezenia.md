# ADR 0103: Nieskończone fale Oblężenia po samouczku

- **Status:** przyjęty; brak nagrody za fale po samouczku zastąpiony przez [[ADR/0104-nagrody-fal-po-samouczku|ADR 0104]]
- **Data:** 2026-12-06
- **Issue:** #753, #491

## Kontekst

Oblężenie ma 5 fal samouczka (`PveWaves`, #16). Po piątej przycisk mówi tylko „Wszystkie fale samouczka
obronione”, a zapis obcina postęp do 5. Okno przed startem fali (#753, PR #781) jest już w grze.
Właścicielka chce, żeby po samouczku fale szły dalej bez końca i były coraz mocniejsze (#491).
Fale samouczka nagradza serwer (`begin_wave`/`end_wave`, fale 0..4, limit ekonomiczny
[[ADR/0024-fale-pve-limit-ekonomiczny|ADR 0024]]).

## Decyzja

- Od fali 6 fale idą bez końca. Fala ma skład bazowy epoki (15 jednostek: 8 lekkiej piechoty,
  3 strzelców, 3 ciężkiej piechoty, 1 konny), a liczba każdej jednostki to `ceil(n × (1 + 0,2·k))`,
  gdzie `k` to numer fali w danej epoce. W epoce I `k` zaczyna od 1 (fala 6 to fala 5 +20%), w kolejnych
  epokach od 0 (pełny skład bazowy). Epoka I ma fale 6–26, epoka II kolejne 22 fale itd.
- Fala ma najwyżej 80 wrogów. Fala, która przekroczyłaby ten limit, zaczyna od nowa
  od składu bazowego kolejnej epoki (`k` = 0).
- Składy bazowe:
  - I: 8 Topornik, 3 Oszczepnik, 3 Łucznik, 1 Jeździec (jak fala 5 samouczka),
  - II: 8 Włócznik, 3 Strzelec z łukiem refleksyjnym, 3 Drużynnik w przeszywanicy, 1 Kopijnik,
  - III: 8 Puklerznik, 3 Kusznik, 3 Halabardnik, 1 Rycerz konny,
  - IV: 8 Drab, 3 Hakownik, 3 Pikinier, 1 Rycerz konny.
- Epoka wroga zależy tylko od numeru fali, a nie od epoki gracza.
- Po pułapie ostatniej epoki z listy (dziś IV) fale zostają na najwyższym składzie, który mieści się
  w 80 wrogach. Nowa epoka (V) to tylko nowy wiersz w liście składów.
- Fale po samouczku nie dają nagrody i nie idą przez serwer. Okno Oblężenia pokazuje „Nagroda: brak”.
- Zapis trzyma numer fali bez limitu 5 (obcinany do 0..9999). Przegraną falę się powtarza.
  Samouczek kończy się po fali 5 jak dotąd.
- W samouczku wstęga mówi „fala N/5”, a po nim „fala N” i epokę wroga.
- Wszystkie liczby są TYMCZASOWE, do balansu.

## Rozważane opcje

- **Wzrost o 20% z resetem do kolejnej epoki po 80 wrogach** (wybrana): nieskończony wzrost bez
  coraz większej liczby jednostek na ekranie (FPS na telefonie), a nowa epoka daje mocniejsze jednostki.
- **Wzrost bez limitu**: liczba jednostek rośnie bez końca, co dławi telefon.
- **Skład zależny od epoki gracza** (fala nie przekracza epoki gracza): odrzucone, bo epoka wroga
  zależy wtedy od stanu gracza, a z samego numeru fali wychodzi prościej i deterministycznie.
- **Po epoce IV powrót do epoki I z premią HP albo dalszy wzrost ponad 80**: odrzucone. Wzrost zatrzymuje
  się na pułapie epoki IV do czasu, aż dojdzie epoka V.
- **Nagroda za fale po samouczku**: poza zakresem #753. Bez nagrody nie trzeba zmieniać serwera
  i nie ma czego oszukać. Nagrody to osobna decyzja.

## Konsekwencje

- `PveWaves` liczy skład fali z numeru (deterministycznie), a seed bitwy jak dotąd z seeda zamku i numeru.
- Serwer się nie zmienia: fale 6+ nie wołają `pve_wave`. Gdy fale dostaną nagrodę, potrzebna jest
  weryfikacja z [[ADR/0024-fale-pve-limit-ekonomiczny|ADR 0024]] (fale staną się powtarzalne).
- Polegli obrońcy znikają jak w samouczku, więc fale bez nagrody kosztują gracza wojsko.
- Dalej: ticket na nagrody za fale po samouczku.

## Dotknięte notatki

- [[Plan MVP]]: PvE ma 5 fal samouczka i potem fale bez końca.
- [[Otwarte pytania]]: wpis w „Ustalone”.
