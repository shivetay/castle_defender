# ADR 0225: Salwa oddziału: Muszkieterzy i Fizylierzy strzelają razem

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1001

## Kontekst

Notatka [[Jednostki]] daje Muszkieterowi „salwy”, a [[ADR/0135-muszkieter-nastepca-hakownika|ADR 0135]]
i [[ADR/0179-piechota-epoki-vi-bagnet-szyk-granaty|ADR 0179]] odłożyły je do #1001. Każdy strzelec ma własny zegar
przeładowania z losowym startem, więc oddział strzelał w rozsypce. Samo zgranie strzałów nic nie daje, bo czekanie trochę
obniża obrażenia. „Salwa” Hajduka ([[ADR/0131-hajduk-salwa-potem-szabla|ADR 0131]]) to co innego: jeden strzał, potem szabla.

## Decyzja

Liczby są TYMCZASOWE.

1. **Kto:** Muszkieter i Fizylier, w ataku i w obronie, także na murze i Drodze krytej. Bez nowej technologii.
2. **Kiedy:** strzelcy jednego oddziału, którzy mają wroga w zasięgu, strzelają w tym samym kroku symulacji. Nabity czeka
   najwyżej **1 s** i tylko na tych, którzy zdążą w tym czasie nabić. Kto nabije później, nie wstrzymuje reszty.
3. **Premia:** od **4** luf naraz strzał zadaje **+15%** obrażeń. Grupa, która nie uzbiera czterech, strzela od razu i bez premii.
4. **Cel:** każdy bije swój cel. Gdy padnie od wcześniejszych kul tej samej salwy, strzelec bierze najbliższego wroga w zasięgu,
   a bez niego nie strzela i zostaje nabity.
5. **Bez salwy:** strzały w budynki, bagnet (A17) i mokry proch.
6. **Nazwa** w Wiki: „Salwa oddziału”, obok „Salwy” Hajduka.
7. **Starsi strzelcy** mogą przez to wypaść z użycia: właścicielka chce, żeby zwykli łucznicy z czasem się zestarzeli.
   Dalej są do szkolenia ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]).

## Rozważane opcje

- **Salwa z premią przez całą bitwę** (wybrana): widać ją i daje coś graczowi.
- **Mocniejszy tylko pierwszy strzał:** odrzucona, to prawie salwa Hajduka.
- **Zgranie strzałów bez premii:** odrzucona, osłabiałoby jednostkę.
- **Premia +20%:** odrzucona przez właścicielkę na rzecz +15%.
- **Dodatkowa premia na Drodze krytej:** odrzucona, ma już własną osłonę.

## Konsekwencje

- Bitwy z tymi jednostkami mają inny przebieg, więc wydanie dostaje nowy `sim_version` i pack weryfikacji przed APK.
- Bez migracji i bez nowych danych z telefonu: serwer liczy salwę tym samym kodem.
- Rozbicie strzelców na oddziały mniejsze niż 4 osoby odbiera premię.
- Liczb i zasad pilnuje `tests/test_squad_volley.gd`.

## Dotknięte notatki

- [[Jednostki]]: Muszkieter i Fizylier z salwą oddziału.
- [[Otwarte pytania]]: salwa w „Ustalone”.
