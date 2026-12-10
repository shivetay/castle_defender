# ADR 0133: Wieża i brama dosuwają się do siebie bez luki

- **Status:** przyjęty
- **Data:** 2026-12-10
- **Issue:** #996
- **Powiązane:** [[ADR/0132-bez-automatycznego-uszczelniania|ADR 0132]]

## Kontekst

Wieża postawiona kratkę od bramy zostawia jedną pustą kratkę w linii umocnień. W bitwie pusta kratka kosztuje
w szukaniu drogi 1, a budynek 12 (`BattleConfig.BUILDING_PATH_WEIGHT`), więc atakujący wchodzą tą luką bez
burzenia czegokolwiek, a konnica i taran mają w niej często jedyne przejście. Właścicielka chciała, żeby taka
luka się nie zdarzała.

Darmowej kratki muru w tej luce gra stawiać nie może: serwer liczy każdą nową kratkę jak płatną budowę
(`private.build_flow`), a to wpędzało zapisy w pętlę `economy_too_fast` (ADR 0132).

## Decyzja

Wieża (także okrągła) stawiana przez gracza, którą od bramy dzieli dokładnie jedna pusta kratka w linii bramy,
przesuwa się o tę kratkę i staje tuż przy bramie. Tak samo brama stawiana kratkę od wieży. Przesunięcie robi
`BuildGrid.placement_candidates` ze `stick` (`_gate_tower_slide`), więc podgląd, koszt zlecenia i plac budowy
pokazują to samo miejsce. Gdy przesunięty budynek się nie mieści (woda, inny budynek, pułapka), zostaje tam, gdzie
gracz dotknął.

Nie przesuwa się: przy dwóch i więcej pustych kratkach, z boku bramy (poza jej linią), przy generatorze zamków
(bez `stick`), więc zamki-boty i ich bitwy się nie zmieniają.

## Rozważane opcje

- **Dosunięcie budynku** (wybrana): bez darmowej kratki, bez zmian w zapisie, na serwerze i w symulacji bitwy.
- **Darmowa kratka z regułą na serwerze**: odrzucone z tych samych powodów co w ADR 0132 (druga kopia reguły w SQL).
- **Luka zablokowana tylko w bitwie**: odrzucone, bo gracz widziałby lukę, przez którą nikt nie przechodzi,
  a zmiana symulacji wymaga nowego pakietu weryfikatora.

## Konsekwencje

- Gra: wieża dotknięta kratkę od bramy staje przy niej. Luka powstała inaczej (rozbiórka, stary zamek) dalej
  zostaje i domyka się ją płatną kratką albo przez Kasztelanię.
- Kod: `_gate_tower_slide` i `_slides_to` w `BuildGrid`, testy w `tests/test_tower_gate_snap.gd`.
- Dane i bezpieczeństwo: bez zmian. Serwer widzi zwykłą, płatną wieżę albo bramę.

## Dotknięte notatki

- [[Budynki/Obrona]]: zdanie o dosuwaniu wieży i bramy.
