# ADR 0052: Widoczność treści do epoki gracza

- **Status:** przyjęty; pkt 7 dla botów zmieniony przez [[ADR/0083-bot-nie-z-wyzszej-epoki-na-serwerze|ADR 0083]], ranking w pkt 6 przez [[ADR/0177-ranking-kazdej-epoki|ADR 0177]]
- **Data:** 2026-12-02
- **Issue:** #562

## Kontekst

Gracz w epoce I widział treści epok II i III. Młyn wodny (G5, budynek Młyn, epoka II) pojawiał się
w drzewku technologii po zbadaniu G2, bo `Research.is_visible` pokazywał technologię z wyższej epoki,
gdy zbadano jej wymagania (decyzja z #12). Panel budowy pokazywał Młyn, Fosę wodną i Basztę okrągłą
niezależnie od epoki (`BuildConfig.FIRST_AGE` nie filtrował kafelków), a „Wytwórcy” mieli zawsze
podzakładki I/II/III. Wybór zamku-bota miał zawsze zakładki I/II/III, a lista celów wyprawy brała boty
tylko po postępie kampanii.

Rekrutacja (zakładki osiągniętych epok), manewry, zadania obrony i opisy jednostek (#503) już
filtrowały po epoce. [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]] („bez ukrywania”) mówił
o braku flagi dla epoki III, nie o widoczności treści.

## Decyzja

1. **Reguła:** treść z epoki `N` widać tylko wtedy, gdy epoka gracza jest `>= N`. Gracz w epoce I widzi
   I, w II widzi I–II, w III widzi I–III. Reguła skaluje się na dalsze epoki.
2. **Technologie:** technologia z wyższej epoki jest ukryta zawsze, także po zbadaniu jej wymagań
   (zmiana reguły z #12). Zbadana technologia zostaje widoczna. To samo dotyczy list „odblokowuje”
   i „powiązane” w szczegółach technologii.
3. **Panel budowy:** budynek z `FIRST_AGE` wyższym niż epoka gracza nie ma kafelka. Postawiony
   budynek zostaje na mapie i w kolejce.
4. **Podzakładki epok we „Wytwórcach”:** tylko osiągnięte epoki. W epoce I kolumny podzakładek nie ma
   i kafelki zajmują całą szerokość.
5. **Boty:** wybór zamku i lista celów wyprawy pokazują boty tylko do epoki gracza. Gdy następny cel
   kampanii jest z wyższej epoki, kampania czeka na przejście, a gracz widzi „Kolejne zamki od epoki N”.
6. **Bez zmian:** informacja „Epoka II wymaga…” przy ulepszeniu (droga do następnej epoki), ranking,
   rekrutacja, manewry i zadania obrony.
7. **Tylko klient.** Serwer, migracje i weryfikator się nie zmieniają. Blokada nieodblokowanych botów
   zostaje po stronie serwera ([[ADR/0015-postep-kampanii-botow-na-serwerze|ADR 0015]]), a PvP dobiera
   przeciwników z tej samej epoki ([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]]).

## Rozważane opcje

- **Filtr widoczności w kliencie** (wybrana): jedna reguła we wszystkich listach. Przejście do epoki
  nie jest zagrożone, bo technologie przejścia (O1, G1, A7 i G6) są z epoki, w której gracz już jest.
- **Pokazywanie wyższych epok jako zablokowanych** (dotychczasowy stan): odrzucone przez właścicielkę,
  bo zaśmieca listy treścią nieosiągalną dla gracza.
- **Ukrywanie flagą z panelu admina:** odrzucone, bo [[ADR/0021-flagi-z-panelu-admina|ADR 0021]]
  zostaje dla ofert i eventów, a to stała reguła gry.

## Konsekwencje

- Nowa treść epoki (budynek, technologia, bot) musi mieć epokę, żeby filtr ją ukrył.
- Gracz, który pokona wszystkie boty swojej epoki przed przejściem, nie ma nowego celu kampanii,
  dopóki nie przejdzie do następnej epoki.
- Bez zmian w danych graczy i na serwerze.

## Dotknięte notatki

- [[Drzewko technologiczne]]: technologie z wyższej epoki są ukryte do przejścia.
- [[Interfejs]]: Buduj i wybór zamku tylko do epoki gracza.
- [[Otwarte pytania]]: wpis w „Ustalone”.
