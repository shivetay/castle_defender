# ADR 0195: Premia Fosy zalewowej za poziom

- **Status:** przyjęty
- **Data:** 2026-12-20
- **Issue:** #1271 (uzupełnia [[ADR/0037-fosa-wodna-zatrzymuje-taran|ADR 0037]], punkt 5)

## Kontekst

Fosa zalewowa ulepsza się od III.1 do VI.5 i kosztuje surowce, ale poziom zmieniał tylko rysunek i koszt. Przez to jako
jedyny budynek z poziomami nie miała „?” z tabelą poziomów (#1247). Wariant i liczby zatwierdziła właścicielka 20.12.2026.

## Decyzja

1. **Atakujący w wodzie jest odsłonięty:** strzały i kule obrońcy zadają mu o 10% więcej na III.1 i o 1 punkt procentowy
   więcej z każdym poziomem, do 29% na VI.5 (`BattleConfig.water_moat_exposed_percent`). Liczby są tymczasowe.
2. **Reguły jak na Stoku** ([[ADR/0180-obrona-epoki-vi-stok-kazamata-reduta-fort|ADR 0180]]): liczą się strzelcy, baszty i działa
   obrońcy. Granaty, ciosy wręcz i jadący w machinie bez zmian.
3. **Kładka Cieśli znosi premię** na swojej kratce, tak samo jak spowolnienie.
4. Spowolnienie (25%) i zatrzymywanie Taranu są takie same na każdym poziomie.
5. Fosy już zbudowane i fosy bot-zamków mają premię od razu, bez dopłaty.

## Rozważane opcje

- **Odsłonięty w wodzie** (wybrana): prosta zasada, którą bitwa już zna ze Stoku.
- **Wolniejszy marsz z poziomem**: odrzucona. Krok jest liczbą całkowitą, a większość piechoty idzie w wodzie najmniejszym
  możliwym krokiem, więc poziom nic by nie zmienił.
- **Cieśla dłużej stawia kładkę**: odrzucona, bo nie działa bez Cieśli w ataku.
- **Mokry proch**: nie jako premia fosy. Właścicielka chce ten efekt w osobnym budynku.

## Konsekwencje

- **Gra:** fosa opłaca się w zasięgu baszt i strzelców. Obrażenia są całkowite, więc słabe strzały nie rosną na każdym poziomie.
- **Symulacja:** zmiana bitwy wchodzi z nowym `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).
  Bitwy bez fosy zalewowej są bez zmian.
- **Serwer:** bez migracji, koszty i poziomy się nie zmieniły.

## Dotknięte notatki

- [[Budynki/Obrona]]: premia w tabeli.
- [[Przebudowa UI]]: „?” na karcie Fosy zalewowej.
