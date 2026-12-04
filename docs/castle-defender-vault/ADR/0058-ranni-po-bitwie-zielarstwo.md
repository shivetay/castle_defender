# ADR 0058: Ranni po bitwie (U2 Zielarstwo)

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #108 (część: tylko U2; U7, U11 i G17 osobno)

## Kontekst

[[Drzewko technologiczne]] daje U2 Zielarstwo (epoka I) efekt „10% rannych wraca do służby po bitwie”, a U7 Szpital
(IV) 30%. W grze U2 był w drzewku od #461 bez efektu. Straty armii po ataku odejmuje albo telefon
(`Recruitment.apply_losses`), albo serwer: przy `server_losses` polegli czekają w `held` i w
`private.castle_army_pending`, a zapis zamku rozlicza ich w `army_applied`
([[ADR/0019-straty-armii-liczy-serwer|ADR 0019]], #427). Jeśli tylko telefon leczyłby rannych, serwer odjąłby
więcej poległych, niż telefon trzyma w `held`, i różnica zniknęłaby z oddziału przy rozliczeniu.

## Decyzja

- Na razie działa tylko U2: **10% poległych wraca do swojego oddziału** po bitwie, bez budynku i bez nowej flagi
  z panelu admina. Tabela „technologia → procent” jest w grze (`TechTree.WOUNDED_PERCENT = {"U2": 10}`) i na
  serwerze (`private.wounded_percent`); U7 i U11 dopisze się do niej. Gdy gracz ma kilka takich technologii,
  liczy się **najwyższy** procent, bez sumowania.
- **Zaokrąglenie w dół, osobno w każdym oddziale:** `wracają = polegli_oddziału * procent / 100` (dzielenie
  całkowite). 4 polegli → 0, 10 → 1, 25 → 2; dwa oddziały po 9 poległych → 0 (razem 18 dałoby 1, ale nie liczymy
  razem).
- Leczenie działa po ataku na bota, po ataku PvP i po obronie przed falą PvE. **Nie** działa w zwiadzie.
- Gdy straty odejmuje telefon, leczy sam (`Recruitment.with_wounded` przed `apply_losses`). Przy `server_losses`
  **serwer liczy leczenie**: `attacks_army_losses` zapisuje w `castle_army_pending` poległych już po leczeniu,
  a telefon trzyma w `held` tę samą liczbę.
- Procent ataku serwer bierze z **kopii zamku atakującego na serwerze w chwili startu ataku** i zapisuje
  w `attacks.attacker_wounded_pct` (wyzwalacz przed wstawieniem, jak `attacker_squads`). Telefon go nie podaje.
  Zbadane technologie w zamku sprawdza każdy zapis z telefonu (koszt, czas, wymagania, epoka).
- Leczenie dzieje się po bitwie, więc symulacja, `attacker_techs` (badania bitwy dla workera) i `sim_version`
  się nie zmieniają. Ocalali wysyłani do serwera w wyniku ataku to nadal ocalali z bitwy; łup unoszą tylko oni.
- Okno wyniku ataku ma linię „Ranni wrócili: N”, gdy N > 0. „Polegli” to straty po leczeniu.

## Rozważane opcje

- **Leczenie liczone przez serwer przy `server_losses`, procent z zamku przy starcie** (wybrana): telefon nie
  może podać procentu, a `held` zgadza się z serwerem bez zmian w kontrakcie rozliczenia.
- **Procent w `attacks.attacker_techs`** (odrzucona): ta kolumna niesie tylko badania bitwy (A1, A2, A7 i poziomy,
  z ograniczeniem `attacks_attacker_techs_check`) i trafia do workera weryfikacji oraz do symulacji; U2 nie zmienia
  bitwy, a rozszerzenie listy wymagałoby zmiany `launch_attack` i kontraktu workera.
- **Procent czytany z zamku dopiero przy wejściu skutków** (odrzucona): wynik zależałby od badań skończonych już po
  bitwie (np. w czasie weryfikacji w enforce).
- **Zaokrąglenie od sumy całej armii** (odrzucona): rozliczenie strat i `held` idą per oddział (#427), więc liczenie
  per oddział jest prostsze i zgodne z serwerem; reguła per oddział ustalona na grillowaniu #108.

## Konsekwencje

- Gra: `TechTree.WOUNDED_PERCENT`, `Research.wounded_percent`, `Recruitment.with_wounded` / `wounded_back` /
  `returned`; `main.gd` leczy przed stratami po ataku i fali; okno wyniku pokazuje rannych.
- Serwer: migracja `20261202170000_wounded_return.sql` (kolumna `attacks.attacker_wounded_pct` bez grantu dla
  klienta, `private.wounded_percent`, nowe ciało `private.attacks_army_losses`). Brak nowych danych osobowych:
  jedna liczba z badań gracza, kasowana z atakiem.
- Gdy badanie U2 skończy się w trakcie bitwy, telefon (badania z końca bitwy) i serwer (badania ze startu) mogą
  się różnić o rannych z jednej bitwy; rozliczenie `army_applied` wyrównuje to do wersji serwera albo zostawia
  graczowi mniej wojska, nigdy więcej.
- Obrona przed falą nie ma okna wyniku, a pełne „ranni: N” nie mieści się w pasku obok nagrody, więc ranni po fali
  stoją przy poległych jako dopisek „(+N)” (`Hud.fallen_text`, grillowanie #108, runda 2). Wynik ataku wznowiony
  z pliku (`PendingFinish`) i okno poprawionego wyniku po weryfikacji (`VerifyWait`) pamiętają liczbę rannych
  w lokalnym polu `healed` (stary plik bez pola: 0), więc też pokazują linię „Ranni wrócili: N”.
- Dalej: U7 Szpital (30%), U11 i G17 z #108 w osobnych ticketach, z wpisem w obu tabelach.

## Dotknięte notatki

- [[Drzewko technologiczne]]: U2 ma efekt w grze (#108).
- [[Stan prac]]: U2 działa (ranni po bitwie).
