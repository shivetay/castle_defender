# ADR 0178: Perki dodatkowe generałów według tematu, po jednym na epokę

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** #1184

## Kontekst

Na poziomie 3 każdy generał wybierał perk z jednej wspólnej listy czterech (Szybki marsz, Ostrożny, Natchniony, Mistrz
pułapek). Perki nie pasowały do charakteru generała: Budowniczy kopców mógł mieć Szybki marsz, a Łowczy Mistrza pułapek,
który w ataku nic nie robi. Wybór był też na zawsze, więc perk z nowej epoki nic nie dawał generałowi, który już wybrał.

## Decyzja

Każdy rodzaj generała należy do jednego z sześciu tematów. Temat ma cztery perki, po jednym na epokę I–IV.

| Temat | Generałowie | I | II | III | IV |
| --- | --- | --- | --- | --- | --- |
| Piechota | Aren, Hale, Lorn, Piran | Zaprawieni | Ostrożny | Natchniony | Zimna krew |
| Rajd | Borr, Evar | Szybki marsz | Pościg | Natchniony | Zimna krew |
| Oblężenie | Fenn, Iven, Nolt | Solidne machiny | Wyłom | Natchniony | Artylerzysta |
| Strzelcy | Kael, Maren | Celne oko | Ostrożny | Zapas strzał | Zimna krew |
| Obrona | Cael, Garr, Joren, Osric | Mocne domy | Czujne wieże | Mistrz pułapek | Artylerzysta |
| Morale | Dain | Pieśń | Ostrożny | Natchniony | Zimna krew |

Nowe efekty (liczby TYMCZASOWE): Zaprawieni: piechota +8% życia; Pościg: +15% obrażeń w strzelców; Solidne machiny:
inżynieria i artyleria +10% życia; Wyłom: +10% obrażeń w umocnienia; Celne oko: strzelcy +5% obrażeń; Zapas strzał:
strzelcy strzelają 10% szybciej; Mocne domy: budynki poza umocnieniami i Kopcem +10% wytrzymałości (obrona); Czujne
wieże: baszty +10% obrażeń, strzały i kule (obrona); Pieśń: +5 morale na start; Zimna krew: 30 s bez utraty morale; Artylerzysta:
artyleria, w obronie także działa w basztach, przeładowuje 20% szybciej.

- Generał ma dalej jeden perk dodatkowy naraz. Nowa epoka dokłada opcję do wyboru, a nie drugi perk.
- O dostępności decyduje epoka zamku, a nie epoka, z której pochodzi generał.
- Pierwszy wybór jest darmowy, zmiana kosztuje 50 złota. Gra pyta o zgodę i pokazuje tracony i nowy perk.
- Generał z perkiem spoza swojego tematu traci go i wybiera nowy za darmo.

## Rozważane opcje

- **Sześć tematów** (wybrana): perki pasują do roli, a nowych efektów do zbalansowania jest 11.
- **Osobne perki dla każdego z 16 generałów**: 64 efekty, za dużo do wyważenia i do opisania na telefonie.
- **Nowy perk w każdej epoce, wszystkie naraz**: generał epoki I rósłby z epoką cztery razy, a różnica między graczami
  z poziomem 3 i bez byłaby za duża.
- **Zmiana za darmo**: gracz przełączałby perk przed każdą bitwą. **Bez zmiany**: wybór z epoki I blokowałby późniejsze.

## Konsekwencje

- Serwer zna listę perków rodzaju (`private.general_kind_perks()`, kontrakt z `Generals.KIND_THEME` i `THEME_PERKS`)
  i zdejmuje perk spoza niej przy zapisie zamku i w generale ataku.
- Zmiany perka liczy licznik `castles.generals_restored` razem z przywróceniami, bo obie opłaty to 50 złota. Zmiana jednej
  ceny bez drugiej wymaga rozdzielenia liczników. Nowe pole zapisu `generals.perk_changes` mówi, ile było zmian między
  zapisami.
- Gra sprzed tej zmiany liczy bitwę ze wspólną listą, więc dopóki `min_code` jest poniżej 2500, serwer przyjmuje u każdego
  generała perki 0–3. Po podniesieniu `min_code` do 2500 (wersja 0.25.0) wyjątek gaśnie sam. Nowa gra zdejmuje taki perk
  u siebie, więc nic na wyjątku nie zyskuje.
- Migracja musi być na projekcie przed wydaniem gry, inaczej serwer odrzuci nowe perki i opłatę.
- Poza zakresem: generałowie epoki IV (#111), poziomy 4–5 (#114) i perki epok V–VI.

## Dotknięte notatki

- [[Władca i generałowie]]: pula perków dodatkowych według tematów i opłata za zmianę.
- [[Otwarte pytania]]: wpis w „Ustalone”.
