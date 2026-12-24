# ADR 0239: Generałowie epoki VI: Stanimir, Bogusz, Arnulf i Gerard, oraz perk Sztab

- **Status:** przyjęty
- **Data:** 2026-12-24
- **Issue:** #117

## Kontekst

Plan epoki VI z #589 miał 3 zwykłych generałów i 1 ze sklepu, imiona neutralne (Ulven, Varo, Wend, Yorr) i Marszałka
z premią „+1 oddział w planie”. [[ADR/0201-generalowie-epoki-iv-dwoch-zwyklych-dwoch-ze-sklepu|ADR 0201]] ustalił później 2 zwykłych i 2
ze sklepu oraz imiona słowiańskie albo frankijskie. Limit oddziałów serwer ustala przy starcie ataku, a generała poznaje dopiero przy
wysłaniu planu, a +1 oddział daje już Ordre de bataille ([[ADR/0237-chirurgia-ordre-de-bataille-i-intendentura|ADR 0237]]).
Perk Sztab miał być aurą na całą siatkę, ale generał nie stoi na siatce.

## Decyzja

Liczby są TYMCZASOWE.

1. **Zwykli** (rekrutacja w Dworze): **Marszałek** Stanimir (atak) i **Komendant twierdzy** Bogusz (obrona).
2. **Ze sklepu** za złoto z gry: **Generał artylerii** Arnulf (atak) i **Pułkownik gwardii** Gerard (atak). Oferty i cenę dodaje
   właścicielka w panelu admina, migracja ich nie tworzy.
3. **Bonusy:**
   - Marszałek: marsz i praca oddziałów ataku 10% szybciej, tam gdzie działa Musztra
     ([[ADR/0219-musztra-marsz-i-praca-w-manewrach|ADR 0219]]), i mnoży się z nią (razem 126%). Do tego +10 morale ataku.
   - Komendant twierdzy: tylko jako komendant obrony, strzały i działa Bastionu, Kazamaty, Reduty i Fortu zewnętrznego
     +15% obrażeń. Mnoży się z Czujnymi wieżami.
   - Generał artylerii: Taraśnica, Działo 12-funtowe, Artyleria konna i Haubica w ataku +15% obrażeń, także w obszarze.
   - Pułkownik gwardii: Muszkieter, Fizylier i Grenadier w ataku +10% obrażeń, a morale ich oddziałów nie spada poniżej 40.
4. **Perk Sztab** (od epoki zamku VI, we wszystkich 6 tematach): jednostki strony +5% obrażeń, w ataku i w obronie. Strzał
   i dział z budynków nie wzmacnia.
5. **Tematy perków** ([[ADR/0178-perki-generalow-wedlug-tematu|ADR 0178]]): Marszałek i Pułkownik gwardii piechota, Komendant
   twierdzy obrona, Generał artylerii oblężenie.
6. Rodzaje 24–27 i perk 17 są dopisane na końcu numeracji, a serwer dostaje je w migracji `*_generals_age_vi.sql`.

## Rozważane opcje

- **Marszałek z +1 oddziałem:** odrzucona. Wymagałaby wyboru generała już na Składzie wyprawy, zmiany `start_attack` i limitów
  w bazie, a pasek planu mieści 9 kafelków.
- **Generał artylerii także w obronie:** odrzucona, bo dublowałby Komendanta twierdzy.
- **Pułkownik gwardii +15%:** odrzucona. Ma dwie premie i jest ze sklepu, więc groziło to pay-to-win.
- **Sztab jako aura albo osobny ticket:** odrzucone. Aura nie ma środka, a jeden wspólny perk zamyka pulę epoki VI.

## Konsekwencje

- Pułkownik gwardii trzyma morale powyżej progu odwrotu (30), więc jego gwardia nie ucieka z powodu strat. Próg strat z planu
  ataku dalej ją wycofuje.
- Podgląd zamku i siła zamku nie pokazują premii Komendanta twierdzy.
- Bitwy bez tych generałów i bez perka Sztab liczą się jak dotąd. Wydanie dostaje nowy `sim_version`.
- Serwer: zamek epoki V nie zachowa tych generałów ani perka, a sklepowych bez zakupu nie zachowa żaden zamek.
- Epoka VI jest zamknięta, więc gracz zobaczy ich po jej otwarciu (#1093).

## Dotknięte notatki

- [[Władca i generałowie]]: wiersze epoki VI i perk Sztab.
- [[Otwarte pytania]]: wpis w „Ustalone”.
