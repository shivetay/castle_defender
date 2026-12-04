# ADR 0090: Generałowie epoki III, zwalnianie generała i rezerwa kupionych

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #40 (zwalnianie: #788, generałowie: #789, perki: #790)

## Kontekst

Gracz ma najwyżej 3 generałów (`Generals.MAX`), a po [[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]]
każda epoka ma 3 zwykłych i 1 ze sklepu. Do epoki III gracz zbiera więc więcej generałów, niż ma miejsc, a gra
nie pozwalała żadnego zwolnić. Serwer liczy górną granicę złota i PD generałów z tego, co jest w zapisie zamku
(`private.ruler_gold_left`, `private.checked_generals`, migracja `general_budget`). Gdyby generał po prostu znikał
z zapisu, jego wydatek wracałby do tej granicy, a zmodyfikowany klient mógłby go wydać drugi raz. Generał ze sklepu
jest kupowany raz na zamek ([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]], #599), więc zwolnienie
go na dobre zabierałoby graczowi zakup. Ustalenia z właścicielką są w #40 (dwie rundy grillowania).

## Decyzja

**Zwalnianie (#788):**

1. W panelu Generałowie służący generał ma drugi przycisk pod głównym, z ekranem potwierdzenia. Zwolnienie zdejmuje
   go z dowództwa ataku i obrony.
2. **Zwykły generał** („Zwolnij”) znika na dobre: złoto i PD nie wracają, ponowna rekrutacja kosztuje 50 zł
   i zaczyna od poziomu 1.
3. **Generał ze sklepu** („Zdejmij”) trafia do **rezerwy** z poziomem, PD i perkiem. Rezerwa nie ma limitu
   (najwyżej 6 kupionych), nie dowodzi atakiem ani obroną. Zdjęcie jest darmowe, **przywrócenie** na wolne miejsce
   kosztuje **50 zł** (TYMCZASOWE). Kupionego nie da się kupić drugi raz.
4. **Serwer** liczy zwolnienia i przywrócenia z różnicy generałów między poprzednim a nowym zapisem zamku, nie z pola
   od klienta. Rezerwa jest w zapisie zamku (`generals.reserve`), tylko z generałami kupionymi na tym zamku.
   Wydatki zwolnionych (złoto, złoto z PvP, PD, PD z PvP) idą do `castles.generals_dropped`, przywrócenia do
   `castles.generals_restored`. Oba liczniki ustawia wyzwalacz zapisu, a górna granica złota i PD je odejmuje.
   Opłata za przywrócenie wchodzi do bilansu zapisu jak płatna zmiana doktryny. Generał tego samego rodzaju
   z niższym poziomem albo mniejszą liczbą PD niż w poprzednim zapisie to zwolniony i zwerbowany od nowa.

**Generałowie epoki III (#789) i perki (#790):**

5. **Mistrz oblężniczy** (Iven, atak): artyleria (Balista, Perriera, Mangonela, Trebusz i działa epoki IV) +20%
   obrażeń przeciw umocnieniom: wał, palisada, brama, baszty.
6. **Kasztelan** (Joren, obrona): wał, palisada, brama i baszty +10% wytrzymałości; morale oddziałów obrońcy nie spada
   poniżej 50. Działa tylko jako komendant obrony.
7. **Mistrz kuszników** (Kael, atak i obrona): Kusznik +15% obrażeń po stronie, którą dowodzi, także na murach
   i w basztach.
8. **Komtur** (Lorn, sklep): ciężka piechota +10% życia i +10 morale. Ofertę dodaje właścicielka w panelu admina.
9. Perk **Natchniony** (epoka III, poziom 3): +10 morale strony za zniszczony budynek (atak) albo zniszczoną machinę
   wroga (obrona).
10. Perk **Mistrz pułapek** (epoka III, poziom 3): wszystkie pułapki obrońcy +30% obrażeń, tylko u komendanta obrony.
11. Wszystkie liczby są TYMCZASOWE. Perk władcy Mecenas i poziomy 4–5 (#114) są poza zakresem.

## Rozważane opcje

- **Zwolnienie na dobre dla wszystkich**: odrzucone po pierwszej rundzie, bo gracz traciłby zapłacony zakup ze sklepu.
- **Rezerwa dla kupionych, darmowe zdjęcie i płatny powrót** (wybrana): zakup zostaje przy zamku, a koszt powrotu
  nie pozwala zmieniać generała przed każdą bitwą za darmo.
- **Limit rezerwy**: odrzucony; kupionych jest najwyżej 6, po jednym na epokę.
- **Licznik wydatków od klienta** albo osobne wywołanie serwera „zwolnij”: odrzucone. Klient nie jest zaufany,
  a różnica zapisów działa też przy zapisie po kilku zmianach naraz.
- **Zwolniony generał oddaje złoto**: odrzucone, bo zwalnianie i ponowna rekrutacja stałyby się darmowym przenoszeniem
  złota i PD.

## Konsekwencje

- Gra: przyciski „Zwolnij”, „Zdejmij” i „Przywróć 50 Zł” w panelu Generałowie (`GeneralsPanel`), `Generals.reserve`,
  `dismiss`, `restore`, rezerwa w zapisie gry.
- Serwer (migracja `generals_reserve`): kolumny `castles.generals_dropped` i `castles.generals_restored` (gracz nie ma
  do nich uprawnień), funkcje `private.generals_change`, `private.general_entries` i `private.general_spend`. Zmiany
  w `checked_generals`, `ruler_gold_left` i `other_spend`. `private.generals_gold` usunięta.
  Reset zamku zeruje liczniki razem z wierszem zamku.
- Zapis z wyższym poziomem, który serwer przyciął, i ponowny zapis z niższym liczą się jak zwolnienie. To bezpieczniejsza
  strona: granica złota tylko maleje.
- Dalej: #789 (rodzaje 8–11, katalog na serwerze, portrety do akceptacji) i #790 (perki 2–3).

## Dotknięte notatki

- [[Władca i generałowie]]: zwalnianie, rezerwa i generałowie epoki III.
- [[Otwarte pytania]]: ustalenia z #40.
