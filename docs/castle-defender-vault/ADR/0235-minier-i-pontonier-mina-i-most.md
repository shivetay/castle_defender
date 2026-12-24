# ADR 0235: Minier wysadza Kazamatę, Bastion albo mur, a Pontonier stawia most także dla machin

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** #1090

## Kontekst

Epoka VI ma w planie dwie jednostki inżynierii ze Sztabu: Miniera (A33) i Pontoniera (A34). Notatki opisywały je jednym
zdaniem: „250 (mury, jednorazowo)” i „most przez fosę zalewową w 20 s”. Kazamata VI.1 ma 19 440 HP, a Bastion 17 010, więc przy
250 obrażeniach na jeden budynek szłoby około 70 Minierów. Machiny nie miały żadnej drogi przez Fosę zalewową: Taran i Wieża
oblężnicza stawały na brzegu, a działa płynęły ćwierć tempa.

## Decyzja

**Minier** (inżynieria, HP 70, szybkość 2, bez ataku):

- Mina zadaje 2000 obrażeń, raz. Minier zakłada ją 5 s przy budynku i ginie w wybuchu, a morale oddziału nie spada. Zabity
  wcześniej nie wysadzi niczego.
- Bez rozkazu idzie pod najbliższą Kazamatę albo Bastion, a bez nich pod najbliższy mur. Liczy się tylko budynek, do którego da się
  dojść bez burzenia: Kazamata za zamkniętym murem nie jest celem, dopóki nie ma wyłomu.
- Manewr Podkop (A30) wskazuje mu konkretny z tych budynków. Bramy, Reduta, Fort zewnętrzny i Rawelin są wyłączone.
- Mokry proch (Śluza): czeka na suchej kratce, aż wyschnie.
- Kontrminy słyszą zakładanie miny jak podkop (20 górniko-sekund, więc 4 Górników albo 2 Saperów zdąży w 5 s). Zniszczona mina
  rani Miniera za 40, a budynku nie da się już podkopać ani zaminować.

**Pontonier** (inżynieria, HP 70, szybkość 2, bez ataku):

- Pomocnik jak Cieśla ([[ADR/0234-pomocnicy-oddzialow|ADR 0234]]): jeden przy oddziale, w limicie 4 na falę. Pasuje do ludzi
  i do machin, poza Wozem.
- Stawia most tylko na Fosie zalewowej, 20 s na kratkę. Most jest dla ludzi i machin, nie spowalnia, chroni proch, znosi premię
  przeciw celom w wodzie, stoi do końca bitwy i nie da się go zburzyć.
- Przy machinie wybiera drogę, licząc fosę bez mostu jak 6 kratek (jazda Tarana przez 20 s), więc suchy objazd wygrywa, gdy jest
  szybszy. Machina czeka na brzegu. Przy ludziach działa jak Cieśla: oddział nie czeka.

**Wspólne:** szkoli Sztab, 100 s, utrzymanie 2 żywności na godzinę, bez złota. Minier: 20 żywności, 5 żelaza, 10 prochu, udźwig 0.
Pontonier: 20 żywności, 40 drewna, 2 liny, udźwig 5. W obronie nie walczą. W ataku osłania ich Kot. Atak z nimi wymaga
symulacji 0.30.0 (`AGE_SIX_ENGINEERS_SIM_VERSION = 3000`).

Liczby są TYMCZASOWE.

## Rozważane opcje

- **2000 obrażeń** (wybrana): mur VI.1 pada po 3–4 minach, Kazamata i Bastion po około 9–10, czyli po jednym pełnym oddziale.
- **250 obrażeń z notatki:** odrzucona. Mina byłaby słabsza od petardy, która zadaje 600 bramie.
- **Zawalenie budynku od razu, jak Podkop:** odrzucona. Jeden Minier za 10 prochu usuwałby najdroższy budynek obrony.
- **Kontrminy głuche na miny:** odrzucona. Obrońca nie miałby na Miniera odpowiedzi poza ostrzałem.
- **Pontonier jako osobny oddział z rozkazem:** odrzucona. Zajmowałby miejsce w fali, a tę rolę mają już pomocnicy.
- **Machina jedzie wpław, gdy Pontonier zginie:** odrzucona dla Tarana i Wieży, które do wody nie wjeżdżają nigdy. Działa płyną jak
  dotąd.

## Konsekwencje

- Balans: Fosa zalewowa słabnie w epoce VI, bo z mostem nie zatrzymuje Tarana ani Wieży i nie moczy prochu. Obrona ma na to 20 s
  ostrzału Pontoniera na brzegu (70 HP).
- Pontonier wychodzi przed oddział i nie ma osłony, więc bez Kota w pobliżu często zginie przed końcem budowy.
- Karta Zagrożenie podkopem w Kasztelanii pokazuje teraz także Kazamaty.
- Serwer: migracja `*_powder_miner_pontoneer.sql` i test `powder_miner_pontoneer_test.sql`. Wynik, straty i łup liczy powtórka.
- Boty nie używają jeszcze tych jednostek (#1092).

## Dotknięte notatki

- [[Jednostki]], [[Drzewko technologiczne]], [[Manewry i zadania]], [[Klasy jednostek i produkcja]], [[Balans]],
  [[Budynki/Załoga i administracja]], [[Otwarte pytania]].
