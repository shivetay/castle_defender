# ADR 0185: Atakujący burzy Gospodarkę i Wytwórców w polu widzenia

- **Status:** przyjęty
- **Data:** 2026-12-18
- **Issue:** #1195

## Kontekst

Po [[ADR/0094-priorytety-celow-atakujacego|ADR 0094]] atakujący bez rozkazu bije wroga w zasięgu, basztę, która go
ostrzeliwuje, goni wroga w polu widzenia, a potem idzie na donżon (`Battle._default_act`). Pozostałe budynki bije tylko
wtedy, gdy stoją mu na ścieżce A* (`Battle._walk` z `breach`). Armia mijała więc chaty i warsztaty obrońcy obok swojej
drogi, a właścicielka chce, żeby wojsko, które nie ma z kim walczyć, burzyło zabudowę gospodarczą zamku.

## Decyzja

- Kolejność celów atakującego: wróg w zasięgu ciosu albo strzału → baszta, w której zasięgu stoi → wróg w polu
  widzenia → **budynek z zakładki Gospodarka albo Wytwórcy w polu widzenia** → marsz na donżon.
- Budynki: cała zakładka Gospodarka i cała zakładka Wytwórcy panelu budowy (`BuildingTypes.CATEGORIES`), także
  Studnia, Magazyn, Kantor i Prochownia. Dwór (poza zakładkami), umocnienia, baszty i budynki wojska nie są celem
  z tej zasady.
- Pole widzenia jak dla wroga: zasięg jednostki + `BattleConfig.AGGRO_EXTRA` (3 kratki), mierzone do najbliższej kratki
  budynku. Z kilku budynków najbliższy, przy remisie niższe id.
- Budynek raz wybrany zostaje celem jednostki (`Fighter.economy`), aż padnie albo jednostka się wycofa. Wróg w polu
  widzenia zawsze ma pierwszeństwo: jednostka goni go i wraca do budynku, gdy wroga już nie widzi.
- Strzelec bije budynek z miejsca, gdy ma go w zasięgu; piechota podchodzi i burzy, rozbijając umocnienie na drodze.
- Robią to te same jednostki co przy basztach: piechota lekka, ciężka i strzelcy z atakiem. Bez konnicy, jednostek
  specjalnych, machin i jednostek, które nie biją budynków (Harcownik).
- Zasada działa bez rozkazu oraz w Szturmie frontalnym i Oskrzydleniu (po obejściu), gdy celem jest donżon z automatu.
  Budynek wskazany w planie i pozostałe manewry bez zmian.
- Zburzone budynki liczą się do procentu zniszczenia, gwiazdek i łupu jak dotąd; zburzona Prochownia wybucha jak dotąd.
- Ta sama zasada obowiązuje wszystkich atakujących (gracz, boty, fale PvE). Nie ma flagi.

## Rozważane opcje

- **Gospodarka i Wytwórcy** (wybrana): prosta zasada, którą gracz zna z zakładek panelu budowy.
- **Tylko Wytwórcy**: odrzucona przez właścicielkę, bo chaty, pola i kopalnie też mają padać.
- **Tylko budynki, które coś wytwarzają (bez Studni, Magazynu, Kantora)**: odrzucona, bo wyjątki trzeba by pamiętać
  i opisywać w Wiki.
- **Każdy budynek, bez ograniczenia odległości**: odrzucona, bo armia rozbiegałaby się po zamku zamiast iść na donżon.
- **Także konnica**: odrzucona jak w ADR 0094, konnica nie służy do burzenia.
- **Pominięcie Prochowni albo nieliczenie tych budynków do łupu**: odrzucone; wybuch to ryzyko, które obrońca może
  wykorzystać, a zasięg widzenia ogranicza, ile armia zburzy po drodze.

## Konsekwencje

- Armia częściej burzy zabudowę przy swojej drodze, więc łatwiej o drugą gwiazdkę (50% zniszczenia) i wyższy procent
  łupu po wygranej. Bitwa może trwać dłużej, zanim armia dojdzie do donżonu.
- Wynik bitwy zmienia się dla tych samych danych, więc nowa wersja symulacji idzie z nową wersją gry
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]); weryfikacja na serwerze liczy ją nowym packiem.
- Wybór celu jest deterministyczny (stała kolejność id, odległość w całych podjednostkach).
- Bez nowych danych gracza i bez zmian w Supabase.
- Testy: `tests/test_attack_targets.gd`.

## Dotknięte notatki

- [[Manewry i zadania]]: kolejność celów atakującego z nowym krokiem.
