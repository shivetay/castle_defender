# Słownik

Kanoniczne nazwy gry po polsku i szkice angielskie są w [`docs/slownik/slownik.csv`](../slownik/slownik.csv) (#400).
Ten plik jest wejściem do lokalizacji (#64). Nazwy ustala [[ADR/0117-staropolskie-nazwy-i-marka-dunholm|ADR 0117]].

## Marka

- **Dunholm** to nazwa gry dla gracza: splash, ikona na telefonie, sklep („Dunholm: Castle Siege Builder”, limit Play to 30 znaków), Discord, a docelowo `config/name` w osobnym PR.
- **Castle Defender** to nazwa repozytorium i README.
- **Dunhold** to tylko nazwa techniczna w id paczki (`com.shivetay.dunhold`) i wtyczek Androida. Nie pojawia się w UI.

## Niespójności PL i decyzje (#400)

| Niespójność | Decyzja |
| --- | --- |
| Wieża grodowa ↔ skrót i zadania „Donżon” | ujednolicone: **Donżon** (pełna i skrót) |
| Wojownik z toporem ↔ Topornik | ujednolicone: **Topornik** |
| Rycerz konny ↔ Rycerz | ujednolicone: **Rycerz** |
| Drużynnik w przeszywanicy ↔ Drużynnik | ujednolicone: **Drużynnik** |
| „Kasztelania” jako skrót Domu kasztelana i nowa nazwa Komendy umocnień | Kasztelania to budynek, Dom kasztelana ma skrót **Dwór** |
| „Stołp” dla Stołpu drewnianego i Donżonu | Stołp to tylko Stołp drewniany |
| „Zwiad” dla Stanicy zwiadu i Zwiadowcy | budynek ma skrót **Zwiad**, jednostka **Zwiadowca** |
| „Łowczy” dla Chaty łowczego i generała | zostaje, bo są na innych ekranach |
| Generał „Kasztelan” i władca „Kasztelan” | zostaje (bez zmian w #400) |
| „Start” jako miejsce wejścia armii i jako czas rozkazu | miejsce to **Obóz**, czas rozkazu zostaje „Start” |
| Kufer Skarbca ↔ skrzynia Poborcy i skrzynia sezonu | „Skarbiec” to miejsce, „skrzynia” to nagroda |

## Angielski

Wszystkie pozycje mają status `EN draft`, póki właścicielka ich nie zatwierdzi. Kolumna `ryzyko` oznacza napisy EN szersze
niż najszerszy napis PL w tej samej sekcji. Takie napisy trzeba sprawdzić w 320 px przy wdrażaniu #64. Szkice trzymają się
klimatu nazw PL: *Stockade* (Ostrokół), *Keep* (Donżon), *Castellany* (Kasztelania), *Hoarding* (Hurdycja),
*Round bastion* (Basteja), *Abatis* (Zasieki), *Yeoman* (Kmieć), *Firebrand* (Żagwiarz), *Camp* (Obóz).

Boty PvE (`BotRoster.NAMES`, 120 nazw) mają w EN własne nazwy (klucze `bot.0`–`bot.119`, decyzja właścicielki, #400):
znaczenie zamiast transkrypcji, np. Lisi Jar → *Fox Hollow*, Orle Gniazdo → *Eagle's Nest*, Gród Pięciu Wież → *Fort of Five Towers*.
Nazwy rzek i miast zostają (Gród nad Wisłą → *Fort on the Vistula*, Bielsko Stare → *Old Bielsko*).
