# ADR 0044: Inżynieria i artyleria epok I–III: zachowanie w bitwie i utrzymanie obsługi

- **Status:** przyjęty
- **Data:** 2026-12-01
- **Issue:** #105

## Kontekst

[[Jednostki]] opisuje 9 jednostek oblężniczych do epoki III: Cieślę (I), Drabiniarza i Kota (II), Wieżę oblężniczą
i Górnika (III) oraz Balistę (I), Perrierę (II), Mangonelę i Trebusza (III). W kodzie była tylko inżynieria
Taran, Kopacz i Wóz (`UnitTypes`). Notatka daje statystyki i jednozdaniowe role, ale nie mówi, jak działają
w symulacji. Manewry Wieża oblężnicza, Wybicie wyłomu i Podkop to osobne issues (#458, #459, #460) po #105.
Utrzymanie w żywności miał dotąd tylko człowiek: Taran miał 0 („nie je, kosztuje drewno”).

## Decyzja

- **Trzy PR-y pod #105:** (a) Cieśla, Drabiniarz i Kot z naprawami Cieśli; (b) Balista, Perriera, Mangonela, Trebusz;
  (c) Wieża oblężnicza i Górnik. Dopiero (c) zamyka #105. Utrzymanie w złocie to #535
  ([[ADR/0045-utrzymanie-machin-w-zlocie|ADR 0045]]).
- **Cieśla w ataku:** na kratce fosy stawia w 10 s kładkę. Kratka z kładką nie spowalnia atakujących, a kolce O3
  na niej nie ranią, w suchej i wodnej fosie. Taran dalej nie przejedzie fosy wodnej
  ([[ADR/0037-fosa-wodna-zatrzymuje-taran|ADR 0037]]), nawet po kładce.
- **Cieśla w obronie:** bez zadania w planie obrony sam naprawia najbliższą uszkodzoną palisadę albo bramę
  w promieniu 6 kratek, 2 HP/s, najwyżej do pełnej wytrzymałości. Zniszczonego budynku nie podnosi. Ruin po ataku
  nie odbudowuje szybciej.
- **Drabiniarz:** żywy Drabiniarz atakującego do 2 kratek od wspinającej się jednostki skraca wspinanie po drabinie
  z 3 s do 2 s. Bez niego zostają 3 s, jak dotąd. Notatka mówiła o karze 50% bez Drabiniarza; wybrano premię,
  żeby nie osłabić istniejącego manewru.
- **Kot:** nie atakuje. Taran, Kopacz, Cieśla i Górnik do 1 kratki od Kota dostają −60% obrażeń od strzał i smoły.
  Wymaga A6 i jedzie przy taranie manewrem Osłona, który odtąd mogą wykonać także Kot i Taran
  (wcześniej tylko piechota, [[ADR/0030-manewry-i-zadania-epok-ii-iii|ADR 0030]]).
- **Wieża oblężnicza i Górnik w #105:** tylko rekrutacja i zwykła walka. Wieża bez ataku jedzie na mur i przyjmuje
  ostrzał, Górnik bije wręcz. Wprowadzanie piechoty na mur to #458, podkop to #460.
- **Artyleria:** Balista bije jednostki i ignoruje ścianę tarcz, przeładowanie 2 s. Perriera bije najpierw palisady
  i drewno, obszar 3×3, a jednostki w obszarze dostają 50% obrażeń, przeładowanie 3 s. Mangonela bije budynki
  wewnątrz murów, obszar 3×3, przeładowanie 4 s. Trebusz bije tylko mury, palisady i bramy (80), przeładowanie 6 s.
- **W obronie:** Kot, Wieża i artyleria w garnizonie nie walczą i mają siłę obrony 0. Cieśla, Drabiniarz i Górnik
  bronią się jak lekka piechota.
- **Koszty (TYMCZASOWE, bez nowych towarów):** Cieśla 10 żywności; Drabiniarz 10 żywności i 15 drewna; Kot 50 drewna
  i 2 mokre skóry; Balista 40 drewna i 1 cięciwa; Perriera 60 drewna (Koszary); Mangonela 80 drewna i 10 żelaza;
  Trebusz 120 drewna i 20 żelaza; Wieża oblężnicza 150 drewna i 2 mokre skóry; Górnik 15 żywności (Kuźnia).
- **Utrzymanie w żywności na godzinę (TYMCZASOWE):** obsługa machin to dużo piechoty. Cieśla, Drabiniarz i Górnik 1;
  Balista 3; Kot 4; Taran 5 (było 0); Perriera 5; Mangonela 6; Trebusz 8; Wieża oblężnicza 10.
  Udźwig łupu: ludzie 5, machiny 0.
- **Technologie:** A35 Balista (I, A2), A36 Machina naciągowa (II, A35), A9 Machiny przeciwwagowe (III, A6, Mangonela
  i Trebusz), A10 Wieże oblężnicze (III, A5), A30 Sztuka minierska (III, A6), jak w [[Drzewko technologiczne]].
  Cieśla bez technologii, Drabiniarz A5, Kot A6.
- Bez flagi z panelu admina. Wszystko w deterministycznej symulacji, więc weryfikator serwera liczy to samo.

## Rozważane opcje

- **Jeden PR na całe #105:** odrzucony, bo 9 jednostek z migracją, grafiką i zachowaniem to kilka spójnych zmian.
- **Drabiniarz jako kara (bez niego 4,5 s):** odrzucony, osłabiłby dzisiejsze drabiny.
- **Naprawy Cieśli jako szybsza odbudowa ruin:** odrzucone. „Wyszkoleni cieśle naprawiają automatycznie” znaczy,
  że w bitwie nie trzeba im dawać zadania.
- **Kładka przepuszcza Taran przez fosę wodną:** odrzucone, to rola Pontoniera (epoka VI).
- **Taran z utrzymaniem 0:** odrzucone przez właścicielkę, machiny potrzebują obsługi.

## Konsekwencje

- Gracze z wieloma taranami mogą przekroczyć limit utrzymania. Wyszkolone tarany zostają w armii, tylko nowych
  nie da się szkolić ponad limit.
- Każdy PR dopisuje jednostki do tabel serwera (`unit_count`, `unit_carry`, `unit_upkeep`, `unit_rules`, koszty,
  siła obrony, drzewko) migracją z testami pgTAP. Migracja musi wejść na projekt przed klientem.
- Serwer sprawdza dozwolone jednostki manewru Osłona tak samo jak klient.
- Boty i fale PvE nie dostają nowych jednostek w #105.

## Dotknięte notatki

- [[Jednostki]]: role Cieśli, Drabiniarza i Kota oraz artylerii doprecyzowane, link do ADR.
- [[Manewry i zadania]]: Osłona także dla Kota i Tarana; naprawy Cieśli w obronie.
- [[Drzewko technologiczne]]: A9 odblokowuje także Mangonelę.
- [[Otwarte pytania]]: ustalenie z #105 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0044.
