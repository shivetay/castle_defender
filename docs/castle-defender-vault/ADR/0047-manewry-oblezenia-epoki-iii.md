# ADR 0047: Manewry oblężenia epoki III: Wybicie wyłomu, Wieża oblężnicza i Podkop

- **Status:** przyjęty
- **Data:** 2026-12-01
- **Issue:** #106, #458, #459, #460

## Kontekst

[[Manewry i zadania]] wymienia trzy manewry epoki III, które czekały na jednostki z #105: Wybicie wyłomu (#459),
Wieżę oblężniczą (#458) i Podkop (#460). Od #105 ([[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]) w kodzie są
Perriera, Mangonela, Trebusz, Wieża oblężnicza i Górnik, ale bez tych manewrów: Wieża tylko jedzie pod mur i przyjmuje
ostrzał, Górnik bije wręcz, a machiny same wybierają cele (Mangonela budynki wewnątrz murów). Technologie A9, A10 i A30
są w drzewku z dopiskiem „wkrótce”. Plan ataku (`AttackPlan`) trzyma manewr jako numer (0..8, nowe na końcu listy),
a serwer sprawdza zakres numerów (`private.check_plan`) oraz epokę i technologię manewru
(`private.plan_techs_problem`, [[ADR/0030-manewry-i-zadania-epok-ii-iii|ADR 0030]]). Klient nie jest zaufany, a bitwę
powtarza worker weryfikacji packiem `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).

## Decyzja

- **Podział i numery:** trzy PR-y, gałąź za gałęzią: Wybicie wyłomu (#459) → Wieża oblężnicza (#458) → Podkop (#460).
  Każdy zamyka swoje issue, ostatni zamyka też #106. Numery manewrów: 9 Wybicie wyłomu, 10 Wieża oblężnicza,
  11 Podkop, wszystkie od epoki III.
- **Wybicie wyłomu (A9):** wykonują Perriera, Mangonela i Trebusz, Balista nie. Cel jest obowiązkowy: odcinek wału,
  palisady, Pomostu strzeleckiego albo brama. Machiny podchodzą na swój pełny zasięg od odcinka (od strony wejścia,
  jak postój Ostrzału) i biją tylko ten odcinek, także Mangonela. Obrażenia liczą się jak dotąd, obszar 3×3 Perriery
  i Mangoneli zostaje. Gdy odcinek padnie, zadanie jest wykonane (działa „start po oddziale X”), a machiny wracają do
  zwykłego wyboru celu.
- **Wieża oblężnicza (A10), kto:** manewr dostaje piechota lekka i ciężka z parametrem `escort`, czyli numerem
  oddziału z Wieżą (ten sam klucz co w Osłonie). Sama Wieża jedzie jak dotąd: Szturm frontalny albo Oskrzydlenie.
- **Wieża oblężnicza, zasady (TYMCZASOWE):** w środku jedzie do 6 piechurów na Wieżę i nie można ich trafić, reszta
  idzie obok jak Osłona. Gdy Wieża dotknie muru, wysiada 1 piechur na sekundę za mur, jak po drabinie, i zadanie jest
  wykonane; idący obok wchodzą przez Wieżę po jadących, tym samym tempem (#458). Gdy Wieża padnie po drodze,
  piechurzy wysiadają na jej kratce i działają jak Szturm z drabinami na najbliższy mur (tak samo oddział bez żywej
  Wieży). Fosa wodna (O10) zatrzymuje Wieżę tak jak Taran ([[ADR/0037-fosa-wodna-zatrzymuje-taran|ADR 0037]]).
- **Podkop (A30):** tylko Górnik. Cel jest obowiązkowy: odcinek wału, palisady albo Pomostu, bez bramy. Odcinek wali
  się w wyłom po 60 górniko-sekundach kopania przy nim (TYMCZASOWE). Górnicy są odsłonięci, chroni ich tylko Kot:
  przy kopaniu nie walczą, a w drodze biją wroga w zasięgu bez pościgu. Kopią od zewnątrz murów (kratka przy odcinku
  poza wnętrzem zamku), a po upadku odcinka walczą jak bez rozkazu (#460).
  Cieśla obrońcy nie cofa podkopu. Fosa wodna nie blokuje. Wyłom uruchamia Rezerwę i Odwrót do donżonu.
- **Niepasujący manewr:** oddział, którego jednostka nie umie manewru (np. plan ze zmienionego klienta), albo rozkaz
  bez właściwego celu na mapie walczy w symulacji jak w Szturmie frontalnym. Ekran planu wymaga wskazania celu, ale nie
  sprawdza jego rodzaju, bo poza zwiadem gracz rodzaju budynku nie zna (#28, [[Backend PvP]]).
- **Serwer:** każdy PR ma migrację w repo (`check_plan` przyjmuje manewry do 9, 10, 11, `plan_techs_problem` dostaje
  epokę III z A9, A10, A30, Osłona machin po A6 zostaje) z testami pgTAP. Serwer nie sprawdza jednostki manewru, bo
  symulacja zamienia niepasujący manewr na Szturm frontalny. Zmianę bitwy przenosi `sim_version` wydania z tymi PR-ami.
  Na chmurę migracje wgrywa właścicielka za osobną zgodą, przed wydaniem klienta. Bez botów i bez flagi.

## Rozważane opcje

- **Wybicie wyłomu tylko Trebuszem**: odrzucone, bo Perriera i Mangonela też są machinami oblężniczymi epoki II–III,
  a bez manewru Mangonela nie bije murów wcale. Balista strzela jak zwykły strzelec, więc jej nie dano.
- **Cel Wybicia wyłomu opcjonalny (najbliższy mur)**: odrzucone, bo manewr ma sens tylko jako „ten jeden odcinek”;
  bez celu to zwykłe zachowanie Trebusza.
- **Sprawdzanie rodzaju celu i jednostki na serwerze**: odrzucone. Plan z niepasującą jednostką albo celem nic nie
  daje, bo symulacja (także u workera) prowadzi oddział jak Szturm frontalny, a sprawdzanie celu ujawniałoby ukryte
  budynki.
- **Wieża oblężnicza jako manewr samej Wieży**: odrzucone, bo to piechota ma wejść na mur; Wieża jedzie jak dziś,
  a piechota wskazuje ją parametrem `escort`, jak w Osłonie.
- **Podkop także pod bramę**: odrzucone, bramę bije Taran.

## Konsekwencje

- **Gra:** trzy nowe manewry epoki III na liście wyboru jednostek, które je umieją; A9, A10 i A30 tracą „wkrótce”
  w opisie, gdy ich manewr wejdzie.
- **Kod:** `AttackPlan.Manoeuvre` dostaje BREACH (9), potem 10 i 11 na końcu listy (zapis trzyma numer); `Battle`
  dostaje osobne zachowanie każdego manewru w stałym kroku, bez losowania spoza `BattleRng`.
- **Serwer i bezpieczeństwo:** nowe wersje `private.check_plan` i `private.plan_techs_problem` (tylko `service_role`).
  Klient dalej nie ustawia wyniku: bitwę liczy worker. Nowych danych o graczu nie ma.
- **Wydanie:** migracja musi być na projekcie przed klientem z nowym manewrem, inaczej jego plan dostanie `bad_plan`.
- **Dalej:** #458 (Wieża oblężnicza), #460 (Podkop); liczby TYMCZASOWE do testu na telefonie.

## Dotknięte notatki

- [[Manewry i zadania]]: wiersze Wybicia wyłomu, Wieży oblężniczej i Podkopu z ostatecznymi zasadami.
- [[Drzewko technologiczne]]: A9, A10 i A30 z manewrami i linkiem do tego ADR-a.
- [[Otwarte pytania]]: ustalenie w „Ustalone”.
