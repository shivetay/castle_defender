# ADR 0084: Wybór strony startu ataku po zwiadzie

- **Status:** zastąpiony przez [[ADR/0110-pierwszy-start-bez-zwiadu-drugi-po-zwiadzie|ADR 0110]]
- **Data:** 2026-12-04
- **Issue:** #601

## Kontekst

Atak startuje dziś z jednej, stałej krawędzi zamku: z tej mapy, na której leży droga
(`BotCastle.edge_road`). Gracz nie wybiera, z której strony wchodzi. Zwiad (#28, [[Zwiad i kontrwywiad]])
odsłania typy i poziomy budynków, pozycje załogi i część pułapek, ale nie daje wyboru kierunku.
Cel właściciela: zwiad ma pozwolić atakującemu wybrać stronę, z której łatwiej obejść obronę wroga.
Plan ataku jest po stronie serwera tylko liczbami całkowitymi i z tego planu worker weryfikacji
odtwarza bitwę ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), więc wybór strony musi
być częścią planu, a nie tylko widokiem w kliencie.

## Decyzja

**Strony odsłonięte zwiadem**

1. Obszar zamku celu (bounding box zabudowy, `ScoutIntel.castle_rect`) dzieli się dwiema
   przekątnymi na 4 trójkąty: N, E, S, W. Strona jest odsłonięta, gdy obszar zwiadu przecina
   jej trójkąt.
2. Stronę liczy się tylko z zwiadu z danymi (wynik `success` albo `partial`) z ostatnich 24 h.
   To ten sam raport, z którego korzysta podgląd ataku (`attack_preview`).

**Strona domyślna**

3. Strona domyślna, czyli krawędź z `BotCastle.edge_road`, jest zawsze dostępna, także bez zwiadu.
   Bez wyboru atak przebiega jak dotąd. Stare ataki i powtórki się nie zmieniają.

**Punkt startu na krawędzi**

4. Punkt startu na wybranej stronie to pierwsza kratka drogi (PATH) na tej krawędzi.
   Gdy na krawędzi nie ma drogi, to przechodnia (nie woda) kratka krawędzi najbliższa jej środka,
   szukana naprzemiennie w obie strony od środka.
5. Gdy cała krawędź to woda, strona jest niedostępna.

**Plan i serwer**

6. Plan ataku dostaje pole `side` (0–3: N, E, S, W). Klient wysyła je tylko wtedy, gdy wybrana
   strona nie jest domyślna. Brak pola znaczy stronę domyślną.
7. `private.check_plan` sprawdza zakres 0–3. `launch_attack` sprawdza, że strona jest domyślna
   albo odsłonięta zwiadem zapisanym na serwerze. Inaczej atak jest odrzucony.
8. Testy pgTAP: strona odsłonięta przechodzi, nieodsłonięta jest odrzucona, a brak pola to strona
   domyślna.

**Boty i PvE**

9. Na botach (Wyprawa) wszystkie 4 strony są wolne bez zwiadu.
10. Fale PvE na własnym zamku bez zmian.

**Wersja i wdrożenie**

11. Zmiana bitwy wymaga nowego `sim_version` i nowego packa weryfikacji
    ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Migrację i testy pgTAP
    przechodzi lokalnie. Wgranie na projekt w chmurze wymaga osobnej zgody właścicielki po merge.

**Interfejs**

12. Przycisk „Start: <strona> ▸” w panelu planu przełącza dostępne strony. Na mapie widać
    znacznik startu. Gdy zwiad nie odsłonił żadnej innej strony, przycisk jest wyszarzony z notką.

**Zakres**

13. Bez nowych mechanik. Strojenie balansu idzie osobnym ticketem po testach.
14. Bez flagi w panelu admina.

## Rozważane opcje

- **Pole `side` opcjonalne w planie** (wybrana): stare plany i powtórki dają ten sam przebieg,
  a serwer sprawdza wybór. Wymaga nowego `sim_version`.
- **Zawsze wysyłać stronę w planie**: odrzucone, bo zmieniałoby plany bez wyboru i wymagałoby
  migracji starych danych bez powodu.
- **Strona liczona przez klienta bez sprawdzenia na serwerze**: odrzucone, bo klient nie jest
  zaufany ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), a wybór strony wpływa na wynik.
- **Odsłanianie stron bez limitu 24 h**: odrzucone, bo dane zwiadu są ważne krótko, tak jak
  podgląd ataku.
- **Strona startu na krawędzi zamiast punktu wyznaczanego przez drogę** (zawsze środek krawędzi):
  odrzucone, bo droga na krawędzi jest już naturalnym wejściem do zamku.

Lista opcji powstała z ustalonych decyzji. Osobnego zapisu przebiegu grillowania nie ma.

## Konsekwencje

- Atak może zacząć z innej strony niż dotąd, ale tylko po zwiadzie, który odsłonił tę stronę.
- Stare APK nie wysyła pola `side`, więc atakuje ze strony domyślnej jak dotąd.
- Nowy `sim_version` i pack na VPS muszą być gotowe przed APK (ops, [[Serwer]]).
- Odpowiedź serwera przy odrzuceniu niedostępnej strony (nowy kod czy istniejący) ustali ticket
  implementacji. Nie ma jej w tym ADR.
- Odsłonięte strony to dane zwiadu, który już jest na serwerze, więc bez nowych danych o graczu.
- Skutki ustawień balansu (ile strony warte) trzeba zmierzyć po wdrożeniu, osobnym ticketem.

## Dotknięte notatki

- [[Backend PvP]]: pole `side` w planie, sprawdzenie w `launch_attack`, nowy `sim_version`.
- [[Interfejs]]: przycisk „Start: <strona> ▸” i znacznik startu na mapie.
- [[Koncept gry]]: zwiad odsłania strony, z których można zacząć atak.
- [[Zwiad i kontrwywiad]]: zwiad odsłania strony zamku (ADR 0084).
- [[Otwarte pytania]]: wpis w „Ustalone”.
