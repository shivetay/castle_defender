# ADR 0030: Manewry i zadania obrony epok II–III

- **Status:** przyjęty
- **Data:** 2026-11-29
- **Issue:** #106

## Kontekst

Notatka [[Manewry i zadania]] przewiduje do epoki III pięć nowych manewrów ataku (Osłona, Fałszywy atak,
Wieża oblężnicza, Wybicie wyłomu, Podkop) i dwa zadania obrony (Rezerwa, Odwrót do donżonu). W kodzie
(`AttackPlan`, `DefensePlan`, `Battle`) jest 7 manewrów i 8 zadań. Jednostki potrzebne do Wieży oblężniczej,
Wybicia wyłomu i Podkopu (Wieża oblężnicza, Trebusz, Mangonela, Górnik) dopiero powstaną w #105.
Notatka [[Drzewko technologiczne]] ma tylko A11 Pozorowany odwrót (Fałszywy atak). Nie mówi, czym
odblokowuje się Osłonę, Rezerwę i Odwrót. Dziś obrońcy z Obrony odcinka nie gonią wroga, więc samo
podejście pod mur nie „ściąga” obrony.

## Decyzja

- **Zakres #106:** Osłona, Fałszywy atak, Rezerwa i Odwrót do donżonu. Wieża oblężnicza (#458),
  Wybicie wyłomu (#459) i Podkop górników (#460) to osobne tickety blokowane przez #105.
- **Technologie:** Osłona = epoka II + A21 Ściana tarcz; Fałszywy atak = A11 Pozorowany odwrót (III,
  wymaga A7); Rezerwa = nowa O26 Odwody (III, wymaga O6); Odwrót do donżonu = nowa O27 Ostatnia linia
  (III, wymaga O26).
- **Osłona:** rozkaz ma pole `escort` (numer osłanianego oddziału). Osłona idzie obok osłanianego
  oddziału, tempem wolniejszego z nich. Wieża albo strzelec obrońcy, który celuje w atakującego stojącego
  do 2 kratek od żywej osłony, bierze za cel osłonę. Gdy osłaniany oddział padnie albo się wycofa,
  osłona działa jak Szturm frontalny. Manewr wykonuje tylko piechota lekka i ciężka. Promień jest
  TYMCZASOWY.
- **Fałszywy atak:** oddział idzie na wskazany odcinek i walczy przy nim 15 s (TYMCZASOWE), potem wraca
  na miejsce startu. Ten powrót nie jest ucieczką (#98). Liczy się jako wykonanie zadania, więc start
  „po oddziale X” działa także z Fałszywym atakiem. Manewr wykonują wszystkie jednostki poza Taranem
  i Wozem.
- **Zagrożenie:** wyłom (zniszczony odcinek muru, palisady albo brama), atakujący wspięty po drabinie
  albo atakujący stojący przy murze lub bramie. Na zagrożenie reaguje tylko Rezerwa.
- **Rezerwa:** zadanie nie ma parametru miejsca. Oddział stoi przy donżonie, idzie do najbliższego
  zagrożenia (wyłom ma pierwszeństwo przed resztą) i broni go jak Obrona odcinka. Gdy zagrożenie minie,
  wraca do donżonu. Zadanie dostają wszystkie jednostki bojowe.
- **Odwrót do donżonu:** oddział ma posterunek jak Obrona odcinka albo Obrona murów. Po pierwszym wyłomie
  albo gdy pierwszy atakujący znajdzie się wewnątrz murów, strzelcy wchodzą na donżon, a piechota staje
  przy nim i blokuje zdobycie ([[ADR/0027-donzon-rosnie-z-epoka|ADR 0027]], #120). Zadanie nie daje premii.
- **Serwer:** `private.check_plan` przyjmuje manewry 0..8 i klucz `escort`, a sprawdzenie układu obrony
  zadania 0..9 (nowa migracja z testami pgTAP). Boty nie dostają nowych zadań. Nowa treść nie stoi za
  flagą z panelu admina: odblokowuje ją technologia.
- **Manewr tylko z badaniem, także na serwerze** (review bezpieczeństwa, decyzja właścicielki 29.11.2026): wyzwalacz
  `attacks_check_plan_techs` odrzuca zapis planu ataku (`launch_attack`, `begin_bot_attack`) z manewrem, na który
  atakujący nie ma epoki albo technologii w swoim zamku na serwerze (`bad_plan`). Obejmuje to też manewry A3–A6,
  które dotąd sprawdzał tylko klient.
- **Lista manewrów na ekranie planu** (decyzja właścicielki 29.11.2026): pokazuje tylko manewry, które jednostka umie
  wykonać. Gdy jest ich więcej niż 6 (dziś tylko Oszczepnik: 7), ostatni wiersz „Więcej” przełącza stronę. Osłona
  bierze pierwszy inny oddział, a jej ponowny wybór przełącza osłaniany oddział.

## Rozważane opcje

- **Cztery mechaniki teraz, trzy po #105** (wybrana): da się je zrobić na istniejących jednostkach,
  a #106 zostaje otwarty jako częściowo zrobiony.
- **Cały #106 po #105**: odrzucona, bo blokuje cztery gotowe do zrobienia mechaniki.
- **Zastępcze jednostki (Podkop Kopaczem, Wyłom Taranem)**: odrzucona, bo zmieniłaby balans przed
  przyjściem właściwych jednostek.
- **Fałszywy atak ściąga wszystkie zadania obrony**: odrzucona. Zmieniłoby to istniejące zadania i zamki
  graczy bez ich wiedzy. Ściąga tylko Rezerwę.

## Konsekwencje

- Plan ataku ma 9 manewrów i nowe pole `escort`. Układ obrony ma 10 zadań. Starsze zapisy wczytują
  się bez zmian (nowe numery są na końcu list).
- Symulacja się zmienia, więc wydanie potrzebuje nowego packa weryfikacji (`sim_version`,
  [[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Migrację na chmurę wgrywa się za osobną
  zgodą właścicielki.
- Dalej: #458, #459, #460 po #105. Wybicie wyłomu i Podkop tworzą wyłomy, na które Rezerwa i Odwrót
  już reagują.

## Dotknięte notatki

- [[Manewry i zadania]]: opisy Osłony, Fałszywego ataku, Rezerwy i Odwrotu do donżonu.
- [[Drzewko technologiczne]]: Osłona przy A21, nowe O26 Odwody i O27 Ostatnia linia.
