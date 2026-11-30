# ADR 0040: Budowa przez podgląd i potwierdzenie

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #509

## Kontekst

W trybie budowy dotknięcie mapy od razu zlecało budowę (`main.gd` `_on_tapped` → `BuildQueue.order_build`):
pobierało koszt i stawiało plac budowy. Palec na telefonie często trafia o kratkę obok, a jedyną poprawką
było anulowanie zlecenia i ponowne dotknięcie. Issue #509 prosi o strzałki, które przesuwają zaznaczony
budynek przed potwierdzeniem. Wywiad z właścicielką: 30.11.2026 w #509.

## Decyzja

1. **Dotknięcie mapy w trybie budowy pokazuje tylko podgląd** (ramkę) i niczego nie pobiera. Budowę zleca
   przycisk „Buduj” (✓). „Anuluj” (✕) zamyka podgląd. Oba stoją w dolnym pasku HUD.
2. **Dotknięcie mapy przy otwartym podglądzie przenosi go** w nowe miejsce i niczego nie stawia.
3. **Cztery strzałki 12×12 px logicznych** wokół ramki przesuwają podgląd o 1 kratkę. Przy krawędzi
   ekranu strzałka przesuwa się do środka, żeby się zmieściła.
4. **Podgląd może stanąć na zajętym polu.** Ramka jest wtedy czerwona, a komunikat podaje powód jak dotąd
   (zajęte, brak wody, pułapka, technologia, brak surowców). „Buduj” na czerwonej ramce nic nie pobiera
   i pokazuje ten sam komunikat. Strzałka nie wyprowadzi podglądu poza mapę.
5. **Ramka liczy się na każdej pozycji tymi samymi regułami co zlecenie**: przyklejanie do linii umocnień,
   orientacja bramy, odcinek wału albo palisady z 2–3 kratek. Strzałka przesuwa punkt zaczepienia
   (dotkniętą kratkę), a ramka przelicza się od nowa. Tolerancja luki w linii umocnień działa tylko
   przy dotknięciu.
6. **Po „Buduj”** tryb budowy zostaje z tym samym budynkiem, a podgląd znika. Zmiana budynku, długości
   lub orientacji odcinka albo wyjście z trybu budowy zamyka podgląd.
7. Bez flagi z panelu admina. Reguły terenu, koszt i czas budowy się nie zmieniają.

## Rozważane opcje

- **Podgląd, strzałki, potwierdzenie** (wybrana): błędne dotknięcie nic nie kosztuje, a strzałki
  pozwalają trafić w kratkę dokładnie.
- **Zlecenie od razu, strzałki przenoszą świeży plac budowy**: odrzucona, bo koszt przepada przy złym
  dotknięciu do czasu anulowania, a przenoszenie zlecenia wymaga nowej operacji w kolejce i na serwerze.

## Konsekwencje

- **Gra:** postawienie budynku to dwa dotknięcia (miejsce, „Buduj”) zamiast jednego.
- **Kod:** nowa klasa `BuildPreview` (`scripts/world/build_preview.gd`) trzyma punkt zaczepienia, ruch
  w granicach mapy, ramkę i powód blokady bez pobierania kosztu. `main.gd` zleca budowę dopiero po „Buduj”.
- **Serwer i dane graczy:** bez zmian. Zapis zamku i zlecenia wyglądają jak dotąd.
- **Dalej:** przeciąganie podglądu palcem i przenoszenie już zleconych budynków są poza zakresem.

## Dotknięte notatki

- [[Interfejs]]: gesty trybu budowy (podgląd, strzałki, „Buduj”).
