# ADR 0038: Ewolucja jednostek zastępuje starszą w rekrutacji

- **Status:** zastąpiony przez [[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]] (stara jednostka zostaje do szkolenia)
- **Data:** 2026-11-30
- **Issue:** #466

## Kontekst

Epoka III dodaje dwie ciężkie jednostki na żelazie: Pawężnika (A8) i Halabardnika (A23) ([[Jednostki]],
[[Klasy jednostek i produkcja]]). Dom drużyny szkolił już Tarczownika (I) i Drużynnika w przeszywanicy (II).
Gdyby wszystkie zostały, w epoce III Dom drużyny miałby 4 kafelki ciężkiej piechoty o podobnych rolach, a w kolejnych
epokach notatki dokładają kolejne jednostki do tych samych budynków (Pikinier, Gwardzista). Gracz dostawałby coraz
dłuższą listę słabszych odmian tej samej roli.

W grze nie było mechaniki ewolucji. Najbliżej był Chłop, który znika z rekrutacji od epoki II (`UnitTypes.ERA_I_ONLY`).

## Decyzja

- **Ewolucja to zastąpienie w rekrutacji.** `UnitTypes.EVOLUTIONS` mapuje starą jednostkę na następcę. Gdy następcę
  da się szkolić (jego epoka jest osiągnięta i jego technologia zbadana), stara jednostka dostaje wynik
  `Recruitment.Result.EVOLVED` („Zastąpiony nowszą jednostką”) i nie da się jej szkolić. Następca stoi na liście
  budynku zaraz za nią, więc zajmuje jej kafelek.
- Wyszkolone stare jednostki zostają w armii i walczą jak dotąd. Ich kafelek widać dalej, dopóki gracz je ma
  (stan „→ Pawężnik”). Nikt nie zamienia ich automatycznie ani za towary.
- Pierwsze pary: **Tarczownik → Pawężnik** (A8 Kusza z korbą) i **Drużynnik w przeszywanicy → Halabardnik**
  (A23 Halabarda, nowa technologia: atak, epoka III, wymaga A8). Dom drużyny w epoce III ma dalej 2 kafelki.
- Zastąpienie działa **tylko w kliencie**. Serwer sprawdza jak dotąd technologię, epokę, budynek i towary jednostki,
  ale nie odrzuca starszej jednostki po zbadaniu technologii następcy.
- Pawężnik i Halabardnik (liczby TYMCZASOWE, ustalenia w #466):
  - statystyki z notatki Jednostki: Pawężnik HP 110 / atak 4 / zasięg 1 / szybkość 2, Halabardnik 85 / 15 / 2 / 3;
    obaj w klasie ciężkiej;
  - koszt: Pawężnik 1 tarcza (pawęż od Wytwórcy zbroi skórzanych) + 1 kolczuga + 20 żywności, Halabardnik
    1 halabarda + 1 kolczuga + 20 żywności, czyli 2 i 3 żelaza pośrednio ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]);
  - utrzymanie 1/h, udźwig łupu 5, czas szkolenia 50 s i 60 s na poziomie 1;
  - Pawężnik ma ścianę tarcz Tarczownika (−40% obrażeń od strzał dla siebie i sąsiadów do 1 kratki),
    Halabardnik drzewce Włócznika (×2 przeciw konnicy).

## Rozważane opcje

- **Zastąpienie w rekrutacji** (wybrana): od razu ogranicza wybór, nie rusza zapisanej armii ani weryfikacji bitew
  na serwerze i jest proste w kodzie.
- **Przezbrojenie wyszkolonych za towary różnicy**: odłożone do wytycznych ścieżek ewolucji (#519). Wymaga nowego
  przepływu w UI i bilansu towarów na serwerze.
- **Automatyczna zamiana całej armii**: odrzucona. Zmienia siłę zamku bez kosztu i bez decyzji gracza oraz rozjeżdża
  zapisy z serwerem.
- **Pawężnik jako osobna jednostka obok Tarczownika**: odrzucona przez właścicielkę, bo zalewa gracza wyborem.
- **Zastąpienie od wejścia w epokę III**: odrzucone. Gracz bez A8 zostałby bez ciężkiej piechoty.
- **Serwer egzekwuje zastąpienie**: odrzucone. Starsza jednostka jest słabsza, więc nie daje przewagi, a odmowa
  zapisu starszego klienta tylko utrudniałaby wdrożenie.

## Konsekwencje

- Nowa jednostka z poprzednikiem dopisuje się do `UnitTypes.EVOLUTIONS`. Kolejne ścieżki (np. Włócznik → Pikinier,
  Łucznik → Kusznik, Jeździec → Rycerz konny) i zasady ich doboru ustala #519.
- Serwer zna 18 rodzajów jednostek i A23 (migracja `*_halberdier_pavisier.sql`). Bez niej zapis zamku z nową
  jednostką albo A23 odpada, więc migracja musi wejść na projekt przed klientem z #466. Starszy klient działa dalej.
- Boty i fale PvE nie dostają nowych jednostek w tym tickecie. Osobna osłona kuszników przez Pawężnika czeka
  na Kusznika (#467).
- Gałąź Atak ma 28 technologii, więc ekran Badań ma 10 kolumn zamiast 9. Pasek zapasu w Wojsku mieści 18 towarów
  jednostek (komórka 18 px).

## Dotknięte notatki

- [[Jednostki]]: Pawężnik i Halabardnik jako następcy Tarczownika i Drużynnika.
- [[Klasy jednostek i produkcja]]: zasada ewolucji w rekrutacji i koszty ciężkich III.
- [[Drzewko technologiczne]]: A23 w grze, A8 i A23 odblokowują następców.
- [[Otwarte pytania]]: ustalenie z #466 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0036.
