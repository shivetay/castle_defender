# ADR 0226: Kasztelania pokazuje zniszczenia i odcinki bez Kontrmin

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #711

## Kontekst

Ticket chciał nowego budynku do kontroli murów i piwnic oraz do informacji o zniszczeniach. Szczelność murów sprawdza już
Kasztelania (#199). Ruiny po ataku PvP (#99) widać na mapie i na karcie każdego budynku (#989), ale nie ma ich listy.
Piwnic w grze nie ma, a pod murami kopie tylko Podkop, na który obrońca odpowiada Kontrminami
([[ADR/0220-kontrminy-zadanie-obrony|ADR 0220]]).

## Decyzja

- **Bez nowego budynku:** obie informacje dostaje Kasztelania.
- **Zniszczenia:** przycisk na karcie otwiera listę ruin: nazwa, procent zniszczenia, czas do końca odbudowy, a u góry liczba
  ruin i czas do odbudowy całego zamku. Mury stoją na końcu listy. Dotknięcie wiersza pokazuje budynek na mapie.
- **„Piwnice” to zagrożenie podkopem:** po Sprawdź i po O18 karta podaje liczbę odcinków muru i Bastionów, pod którymi żaden
  oddział z Kontrminami nie usłyszy kopania, a mapa zaznacza je na złoto. Świecą tylko przy otwartej karcie Kasztelanii.
- **Zasięg słuchu** liczy ta sama funkcja co bitwa (`Battle.mine_distance`), z rozkazów, z którymi załoga poszłaby do bitwy.
- **Sam podgląd:** bez przyspieszania odbudowy, kosztów, nowych pól w zapisie i zmian na serwerze.
- **Bez Kasztelanii nic nie znika:** ruiny na mapie, ich karty i komunikat po ataku ma każdy.

## Rozważane opcje

- **Nowy budynek:** odrzucony. Dublowałby Kasztelanię i zajmował miejsce w zamku.
- **Piwnica jako schowek chroniący surowce przed łupem:** poza zakresem. To nowa mechanika łupu liczona na serwerze.
- **Płatna naprawa:** odrzucona. Nowy wydatek i zmiana balansu, a ruiny odbudowują się same.
- **Podkop widoczny przed O18:** odrzucony. Gracz nie miałby jak zareagować.

## Konsekwencje

- Kto ma O18, ale nie ustawił Kontrmin, zobaczy na złoto cały mur.
- Karta mówi tylko o słuchu, nie o sile: mały oddział może nie zdążyć zniszczyć podkopu.

## Dotknięte notatki

- [[Budynki/Obrona]], [[Manewry i zadania]].
- [[Otwarte pytania]]: wpis w „Ustalone”.
