# ADR 0098: Drabinka nagród lig

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0113-kwatera-w-donzonie-harcownik-trzech-lig|ADR 0113]] (Harcownik dla Stalowej, Złotej i Cesarskiej, trzy proporce)
- **Data:** 2026-12-05
- **Issue:** #641, #815, #817 (epik #45)

## Kontekst

Po [[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]],
[[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]] i [[ADR/0097-harcownik-i-kwatera-weteranow|ADR 0097]] ligi
spoza top 4 miały skrzynię na nowy sezon (×1,0–×2,0), odznakę ligi, proporzec na Dworze, a od Żelaznej
Harcownika. Drewniana i Kamienna nie miały nic trwałego poza odznaką, a między Żelazną a Cesarską różnicę
robił tylko kolor proporca i mnożnik skrzyni. Właścicielka chce nagród zróżnicowanych i wartych gry, ale bez
przewagi siły dla weteranów.

Fakty z kodu i vaultu:

- `PixelUi` rysuje już tarczę herbową (panel władcy).
- Miejsca w kolejce budowy kupuje się za złoto (100–195 zł, [[ADR/0042-miejsca-kolejki-budowy-za-zloto|ADR 0042]])
  i są w zapisie zamku, więc zerują się z sezonem.
- Generałowie ze sklepu (🛒) kosztują złoto ([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]]).
- Dobór blokuje ponowny atak na tego samego gracza przez 24 h.

## Decyzja

**Drabinka** (nagrody się sumują, liczby TYMCZASOWE, wszystko za minimum udziału z ADR 0095)

| Liga | Dokłada |
|---|---|
| Drewniana | odznaka ligi, herb gładki, trofeum sezonu, skrzynia ×1,0 |
| Kamienna | herb z pasem, skrzynia ×1,2 |
| Żelazna | herb w krzyż, darmowy generał ze sklepu epoki I na nowy sezon, skrzynia ×1,4 |
| Stalowa | herb w szachownicę, +1 miejsce w kolejce budowy na 14 dni nowego sezonu, skrzynia ×1,6 |
| Złota | herb z koroną, Harcownik (złoty proporzec), tytuł „Złoty”, skrzynia ×1,8 |
| Cesarska | herb z orłem, Harcownik (purpurowy proporzec), tytuł „Cesarski”, skrzynia ×2,0 |
| Top 4 | wszystko z Cesarskiej i władca w drafcie (ADR 0096) |

Proporzec ligi na Dworze, odznaka „Pionier” i odznaka top 10 PvE z ADR 0095 zostają.

**Herb gracza**

- Tarcza herbowa obok nicku: ranking, raport, karta celu, panel władcy.
- Liga wyznacza wzór (gładki, pas, krzyż, szachownica, korona, orzeł), a sezon kolor. Gracz zbiera herby
  na stałe i wybiera, który pokazuje. Rysunek w kodzie, kolory z palety.

**Trofeum sezonu**

- Dekoracja 1×1 na siatce zamku. Każdy sezon ma inny kształt (Sezon 1: kamień z wyrytym „I”), a wariant
  zależy od ligi. Bez HP, nie jest celem ataku, nie daje premii. Widzi je atakujący.
- Zostaje na stałe w kolekcji i można je postawić także na zamku w kolejnych sezonach.

**Tempo na nowy sezon**

- Darmowy generał (Żelazna i wyżej): jedna rekrutacja generała ze sklepu epoki I bez opłaty, od poziomu 1.
- Miejsce w kolejce (Stalowa i wyżej): +1 miejsce czekające przez pierwsze 14 dni sezonu. To nagroda zapisana
  na serwerze, nie zakup, więc nie liczy się do złota w bilansie (`extra_slots` ADR 0042 osobno).

**Tytuł**

- „Złoty” i „Cesarski” przy nicku przez cały następny sezon.

**Jednostka dziedzictwa**

- Harcownika dostają tylko **Złota i Cesarska**, nie „każdy od Żelaznej” (zmienia ADR 0095 i ADR 0097).
  Proporzec ma dwa warianty: złoty i purpurowy.
- Próg ligi dla jednostki dziedzictwa ustala się osobno dla każdego sezonu.

**Kolejne sezony**

- Struktura drabinki zostaje. Co sezon zmieniają się kolor herbu, kształt trofeum i jednostka dziedzictwa.
  Admin może przed startem sezonu podmienić pojedynczy szczebel.

**Pompowanie Elo**

- Elo za ataki na tę samą parę kont liczy się najwyżej 3 razy w sezonie. Serwer oznacza pary z nienaturalną
  liczbą wygranych do wglądu admina, bez automatycznej kary.

## Rozważane opcje

- **Drabinka z sumowaniem** (wybrana): każdy awans coś dokłada.
- **Osobne nagrody bez sumowania**: odrzucone, bo awans mógłby oznaczać utratę nagrody z niższej ligi.
- **Harcownik od Żelaznej** (ADR 0097): odrzucony przez właścicielkę, jednostka ma być rzadsza.
- **Generał od Złotej**: przesunięty na Żelazną, żeby Żelazna miała namacalną nagrodę po utracie Harcownika.
- **Tytuł na stałe**: odrzucony, bo ma oznaczać świeży wynik.
- **Cała drabinka nowa co sezon**: odrzucone, gracz ma wiedzieć, o co gra.

## Konsekwencje

- Zmienia próg i warianty Harcownika z ADR 0095 i ADR 0097.
- Nowe dane gracza: kolekcja herbów i trofeów, wybrany herb, tytuł z sezonu. Kasują się z kontem.
- Nowe kolory herbów i proporców w palecie. Trofeum to nowy obiekt na siatce zamku (bez wpływu na symulację,
  ale musi być pomijany przez cele ataku).
- Serwer liczy limit Elo dla pary kont i oznaczanie par (#639).
- Nowy ticket na trofeum sezonu. Herby i tytuły w #641, generał i miejsce w kolejce w #815.

## Dotknięte notatki

- [[Roadmapa do 1.0]]: drabinka nagród lig.
- [[Jednostki]]: Harcownik od Złotej, dwa warianty proporca.
- [[Władca i generałowie]]: darmowy generał ze sklepu od Żelaznej.
- [[Ekonomia i złoto]]: miejsce w kolejce na 14 dni jako nagroda.
- [[Otwarte pytania]]: nagrody dla lig ustalone.
