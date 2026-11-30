# ADR 0032: Wytwórcy nie zużywają złota; Płatnerz robi pancerze z żelaza i skóry

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #464

## Kontekst

Notatka [[Klasy jednostek i produkcja]] wpisywała Płatnerzowi (epoka III, A49) wejście „żelazo + złoto”.
Inne zasady gry są z tym sprzeczne:

- złoto to waluta premium i czwarty surowiec, którego nie produkuje żaden budynek ([[Ekonomia i złoto]]);
- żołnierze nie kosztują złota ([[Balans]]);
- serwer pilnuje pokrycia złota (`private.ruler_gold_left`, odmowa `gold_unbacked`), a łańcuch towarów
  liczy się też offline (nadrabianie do 30 dni), więc złoto znikałoby bez śladu na serwerze;
- gracz bez złota nie zrobiłby pancerzy ciężkich jednostek, czyli złoto kupowałoby siłę w bitwie.

## Decyzja

- Budynki produkcyjne (wytwórcy, `GoodsConfig.RECIPES`) nie mają złota ani na wejściu, ani na wyjściu.
- Płatnerz robi dwa towary w zbrojowni: `CHAIN_MAIL` „Kolczuga” (**2 żelaza + 1 skóra → 1**) i `PLATE_ARMOR`
  „Zbroja płytowa” (**3 żelaza + 1 skóra → 1**), każdy 1 cykl/h na poziomie bazowym (8–12/h na III.1–III.5),
  oba od III.1. Liczby są tymczasowe.
- Nie ma osobnego towaru „podbicie z żelaza”. Pawężnik i Halabardnik biorą kolczugę, a Rycerz konny zbroję
  płytową (koszty jednostek ustalą #466 i #469). Kirys zostaje na epokę V.

## Rozważane opcje

- **Żelazo + skóra, bez złota** (wybrana): skóra to naturalne podszycie pancerza, łańcuch już ją ma, a złoto
  zostaje walutą czasu i wygody.
- **Żelazo + złoto, jak w notatce**: odrzucone. Złoto kupowałoby siłę, zużycie offline trudno pogodzić
  z pokryciem złota na serwerze, a gracz bez łupu stałby z produkcją.
- **Osobny towar „podbicie z żelaza” dla Pawężnika**: odrzucone; trzeci towar bez wyraźnej różnicy, kolczuga
  wystarcza.

## Konsekwencje

- Ciężkie jednostki III kosztują żelazo i skórę pośrednio, ale nigdy złoto.
- Kolejne budynki też nie biorą złota; wyjątek wymaga nowego ADR. Prochownia (IV) i Odlewnia dział (V) mają w notatce
  złoto na wejściu: ich tickety muszą je zastąpić.
- Pełny Płatnerz zjada 40–60 żelaza na godzinę, czyli więcej, niż daje jedna Kopalnia rudy. To świadome:
  żelazo jest wąskim gardłem epoki III.

## Dotknięte notatki

- [[Klasy jednostek i produkcja]]: wejście Płatnerza „żelazo + skóra”, zasada bez złota, dopisek przy Prochowni i Odlewni.
- [[Budynki/Gospodarka]]: wiersz Płatnerza z przepisami.
- [[Ekonomia i złoto]]: wytwórcy nie zużywają złota.
- [[Otwarte pytania]]: wpis w „Ustalone”.
