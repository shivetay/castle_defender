# ADR 0181: Słabe zamki poza zasięgiem mocnych graczy, ochrona nowego gracza do gotowości zamku

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** #1185

## Kontekst

Dobór ([[ADR/0154-dobor-najblizsze-elo|ADR 0154]]) patrzył tylko na Elo. Na produkcji najmocniejszy gracz epoki I (siła
obrony 3808, Elo ataku 1366) nie miał nikogo w ±100, więc dostawał najbliższe Elo. Pierwsi byli gracze z Elo obrony
1000, czyli ci, których nikt jeszcze nie atakował: cele o sile 0, 12 i 3. Zamek o sile 566 (Elo 990) był za daleko.
Z 52 ataków na graczy w ciągu doby 35 zrobił on.

Ochrona nowego gracza ([[ADR/0166-ochrona-nowego-gracza-24-h|ADR 0166]]) mijała po 24 h także wtedy, gdy gracza nie było
w grze: 78 ze 134 zamków epoki I ma siłę obrony 0.

## Decyzja

1. Cel gracza ma co najmniej 10% siły obrony atakującego. Warunek jest wspólny dla doboru, zwiadu i startu ataku.
2. Najpierw losowo cele z Elo ±100, jak dotąd. Gdy jest ich mniej niż 3, brakujące miejsca zajmują zamki o najbliższej
   sile, a nie o najbliższym Elo. Start ataku przyjmuje dokładnie to, co dobór może pokazać. Resztę kart zajmują boty.
   Rozbudowany zamek (15 budynków z placami budowy albo epoka II) liczy się do progu jak siła co najmniej 50, więc brak
   obrony nie chroni przed atakami: sięgają go gracze o sile do 500.
3. Odwet bez zmian: omija próg siły tak jak tarczę i Elo.
4. Ochrona nowego gracza trwa co najmniej 24 h od pierwszego zapisu zamku, a potem do gotowości zamku: siła obrony 50
   albo 15 budynków (z placami budowy) albo epoka II. Gotowość liczy się raz i rozbiórka jej nie cofa.
5. Wygrana 5. fala samouczka nie kończy już ochrony. Kończą ją dalej atak na innego gracza i wyłączenie samouczka.
6. Trwające ochrony przechodzą na nową regułę. Skończonych nie przywracamy.
7. Gra mówi graczowi raz, w okienku na mapie, że ochrona się skończyła, także gdy skończyła się przy zamkniętej grze.

Zmienia punkty 2 i 3 ADR 0154 (kolejność dobierania) oraz punkty 1 i 2 ADR 0166. Liczby 10%, 50 i 15 są startowe.

## Rozważane opcje

- **Próg siły i ochrona do gotowości** (wybrana): próg chroni także po końcu ochrony, a ochrona nie mija podczas
  nieobecności.
- **Szerszy przedział Elo**: odrzucone. Prawie wszyscy w epoce mają Elo ok. 1000, więc Elo nie odróżnia siły.
- **Próg 25%**: odrzucone. Najmocniejszy gracz nie miałby żadnego celu poza botami.
- **Próg 10% bez wyjątku dla rozbudowanych zamków**: odrzucone w review. Zamek bez murów i wojska byłby poza zasięgiem
  każdego, kto ma obronę; na produkcji był już aktywny zamek z 39 budynkami i siłą 0.
- **Ochrona tylko do siły 50, bez limitu budynków i epoki**: odrzucone. Gracz mógłby nie budować obrony i rozwijać się
  bezpiecznie bez końca. Bez limitu czasu ADR 0166 odrzucił ochronę z tego samego powodu; tu limitem jest rozwój zamku.
- **Koniec ochrony z 5. falą samouczka** (jak w ADR 0166): odrzucone, bo karał za szybkie przejście samouczka.
- **Siła liczona przy doborze**: odrzucone. Liczenie trwa ok. 1 ms na zamek, a dobór porównuje całą epokę.

## Konsekwencje

- Gra: mocni gracze częściej widzą boty. Porzucone zamki w trakcie ochrony nie są celami.
- Siłę atakującego można obniżyć tylko rozbiórką umocnień albo utratą wojska. Armia ataku musi być w zamku na serwerze
  przy starcie, więc jej siła zawsze się liczy. Artyleria i Wóz bojowy w obronie mają siłę 0.
- Kod: migracja `20270304100000_weak_castle_protection.sql` (`private.castle_strength` z wyzwalaczem na `castles`,
  `private.match_fair`, `match_gap`, `match_open`, kolumna `newcomer_protection.min_until`), `NewcomerNet`, `WikiText`.
- Siła liczy się tylko przy zapisie, który zmienia budynki, wojsko, obronę albo badania (największy zamek: ok. 24 ms).
  Migracja, która zmienia wagi siły albo próg rozbudowy, musi przeliczyć `castle_strength`.
- Siła 50 dla rozbudowanych zamków wystarcza w epoce I. Gdy w epoce II i dalej przybędzie mocnych graczy, trzeba ją podnieść.
- Starsze wersje gry po 5. fali same rezygnują z ochrony, aż gracz zaktualizuje grę.
- Dane gracza: siła obrony zamku, czy jest rozbudowany i najwcześniejszy koniec ochrony; znikają z kontem. Telefon pamięta
  w profilu id konta, na którym widział ochronę.

## Dotknięte notatki

- [[Backend PvP]]: warunki doboru.
- [[Otwarte pytania]]: wpis w „Ustalone”.
- [[ADR/0154-dobor-najblizsze-elo|ADR 0154]] i [[ADR/0166-ochrona-nowego-gracza-24-h|ADR 0166]]: linia „Zmieniony przez”.
