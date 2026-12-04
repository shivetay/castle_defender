# ADR 0088: Warsztat oblężniczy szkoli machiny

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #662

## Kontekst

Machiny szkoliły się w trzech budynkach. W Koszarach: Taran, Kot, Balista i Perriera. W Kuźni: Mangonela, Trebusz,
Wieża oblężnicza i Wóz bojowy. W Prochowni: Taraśnica, Kolubryna i Bombarda ([[Jednostki]],
[[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]], [[ADR/0078-dziala-epoki-iv|ADR 0078]],
[[ADR/0080-woz-bojowy|ADR 0080]]). Inne klasy mają po jednym budynku rekrutacji (`RecruitmentConfig`). Ticket #662 chce
dla machin osobnego budynku, w którym będzie się też odkrywać nowe pułapki. Pojedyncze technologie machin mają zostać.
Serwer pilnuje budynku szkolenia w trzecim polu `private.unit_rules`.

## Decyzja

- Dochodzi budynek **Warsztat oblężniczy**: 2×2, jeden na zamek, dostępny od epoki I bez własnej technologii.
  Koszt i czas budowy jak Koszary: 100 drewna, 20 kamienia, 40 żywności, 60 s (TYMCZASOWE). Ma poziomy 1–20 z tą samą
  kolejką i tempem szkolenia co inne budynki rekrutacji (`TRAINING_SLOTS`, `TRAINING_SPEED_PERCENT`). Nie daje
  miejsc w limicie armii.
- Warsztat szkoli machiny bez prochu: Taran, Kot, Balistę, Perrierę, Mangonelę, Trebusza, Wieżę oblężniczą i Wóz bojowy.
  Każda machina zachowuje swoją technologię (A6, A35, A36, A9, A10, A25), koszt i czas szkolenia.
- Działa (Taraśnica, Kolubryna, Bombarda) zostają w Prochowni. Ludzie-inżynierowie zostają w swoich budynkach:
  Kopacz, Cieśla i Drabiniarz w Koszarach, Górnik w Kuźni.
- Warsztat nie bada technologii. Technologie machin dalej bada się w Koszarach (gałąź Atak).
- Machiny, które już się szkolą w Koszarach albo w Kuźni, kończą szkolenie, a wyszkolone zostają w armii. Nowe
  zlecenia na machiny przyjmuje tylko Warsztat. Serwer dostaje nowy budynek w `unit_rules` migracją z testami pgTAP.
- Nowe pułapki mechaniczne, dla których Warsztat będzie wymaganym budynkiem, to osobny ticket #779 z własnym
  grillowaniem.
- Boty, fale PvE i samouczek bez zmian. Bez flagi z panelu admina. Rysunek w kodzie: ciemne deski jak budynki wojska,
  rekwizyt w postaci ramy machiny z kołem.

## Rozważane opcje

- **Warsztat bez technologii od epoki I** (wybrana): Balista jest z epoki I, a każda machina ma już swoją technologię.
- **Warsztat odblokowany przez A35 Balista**: odrzucone, bo gracz, który zbadał tylko A6, nie mógłby szkolić Tarana.
- **Warsztat bada technologie machin**: odrzucone. `ResearchConfig` przypisuje budynek badań do całej gałęzi, a wyjątek
  dla pojedynczych technologii nic graczowi nie daje.
- **Działa i ludzie-inżynierowie też w Warsztacie**: odrzucone. Działa potrzebują prochu z Prochowni, a inżynierowie to
  piechota.
- **Pułapki w tym samym PR**: odrzucone. Lista i liczby pułapek to osobna decyzja balansowa (#779).
- **Darmowy Warsztat dla graczy z machinami**: odrzucone. Budynek jest tani, a wyszkolone machiny zostają w armii.

## Konsekwencje

- Gracz z technologiami machin musi postawić Warsztat, zanim wyszkoli następną machinę.
- Koszary i Kuźnia nie pokazują już machin na liście szkolenia.
- Starszy klient, który wyśle nowe zlecenie na machinę w Koszarach albo Kuźni, dostanie odmowę serwera.
- Nowe pole w zapisie gracza nie dochodzi: Warsztat to zwykły wpis budynku na siatce.

## Dotknięte notatki

- [[Jednostki]]: kolumna budynku dla machin z Warsztatu.
- [[Budynki/Załoga i administracja]]: wiersz Warsztat oblężniczy.
- [[Otwarte pytania]]: ustalenie z #662 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0088.
