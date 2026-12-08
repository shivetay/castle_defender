# ADR 0117: Staropolskie nazwy budynków i jednostek, obóz ataku i marka Dunholm

- **Status:** przyjęty
- **Data:** 2026-12-08
- **Issue:** #400

## Kontekst

Przegląd słownictwa (#400) przed lokalizacją (#64) pokazał nazwy zbyt nowożytne („Koszary”, „Komenda umocnień”)
albo opisowe („Wojownik z toporem”, „Wytwórca zbroi skórzanych”), skróty niespójne z pełną nazwą („Wieża grodowa” ↔ „Donżon”,
„Rycerz konny” ↔ „Rycerz”) i dwie nazwy gry (splash „Dunholm”, `config/name` „Castle Defender”, paczka „Dunhold”).
Właścicielka podała nowe nazwy w komentarzach do #400. Nazwy stoją tylko w tabelach (`BuildingTypes.NAMES`/`SHORT_NAMES`,
`UnitTypes`, `TechTree`), a zapis, serwer i symulacja używają enumów, więc zmiana nie dotyka zapisu ani PvP.

## Decyzja

Budynki (pełna / skrót): Wał grodowy / Wał, Ostrokół, Wrota grodowe / Wrota, Stołp drewniany / Stołp, Chata rębacza / Rębacz,
Chata łowczego / Łowczy, Skórnik, Grotnik, Masztalnia, Kwatery żołdaków / Kwatery, Dwór drużyny / Drużyna,
Plac łuczniczy / Strzelnica, Donżon (dawniej Wieża grodowa) / Donżon, Stanica zwiadu / Zwiad, Stróża, Kasztelania
(dawniej Komenda umocnień), Suchy rów / Przekop, Gródek stożkowaty / Kopiec, Wieża ogniowa / Ogniowa, Mielerz,
Warsztat samostrzałów / Kusze, Fosa zalewowa / Fosa, Hurdycja, Basteja, Puszkarz, Warsztat machin / Machiny, Zasieki.
Bez zmian: Garbarnia, Drzewcarz, Cięciwiarz, Łukmistrz, Rymarz, Smolarnia, Kuźnia, Płatnerz, Prochownia, Powroźnik.

Nazwy z epok zostają (Wieża na kopcu, Donżon, Mur kurtynowy, Baszta czworoboczna, Brama z broną, Baszta artyleryjska / Rondel,
Kaplica, Dom zwiadowców po S3). Dom kasztelana (Dwór od poziomu 11) ma skrót „Dwór”, bo „Kasztelania” to teraz osobny budynek.

Jednostki: Topornik (dawniej Wojownik z toporem), Żagwiarz (Podpalacz), Drużynnik (Drużynnik w przeszywanicy), Rycerz
(Rycerz konny), Kmieć (Chłop), Wóz taborowy / Wóz, Wóz wojenny / Wóz woj. (Wóz bojowy). Zwiadowca, Górnik, Cieśla,
Drabiniarz i Ogniomistrz bez zmian.

Technologie, które nazywają budynek, idą za nim: O4 Zasieki, O8 Basteja, O10 Fosa zalewowa, A55 Puszkarstwo. O5 Hurdycje,
A42 Strzałmistrzostwo i reszta nazw rzemiosł zostają.

Miejsce, z którego rusza atak, to **obóz** (znacznik „Obóz” / „Obóz 2”, przycisk „Obóz: Północ”, hasło wiki „Obóz ataku”).
„Start” zostaje tam, gdzie znaczy czas rozkazu (przycisk Start w kolumnie planu) i morale na starcie bitwy.

Marka dla gracza to **Dunholm** (splash, sklep, Discord, docelowo `config/name` w osobnym PR). Repozytorium i README zostają
przy „Castle Defender”, a „Dunhold” to tylko nazwa techniczna paczki i wtyczek Androida.

## Rozważane opcje

- **Nazwy staropolskie z komentarzy właścicielki** (wybrana): klimat epoki, nazwy krótsze, skróty spójne z pełną nazwą.
- **Zostawić obecne nazwy i tylko spisać słownik**: odrzucone, bo niespójności (Donżon, Rycerz, Topornik) zostałyby w EN.
- **„Stołp” jako skrót Donżonu**: odrzucone, bo „Stołp” to już skrót Stołpu drewnianego, a „Donżon” stoi w zadaniach i gwiazdce.

## Konsekwencje

Zmieniają się tylko napisy (tabele nazw, wiki, samouczek, komunikaty) i testy, które je sprawdzają. Zapis, serwer i powtórki bitew
są bez zmian. Gdy pełna nazwa nie mieści się w opisie wymagań badania, panel pokazuje skrót budynku. Słownik PL→EN dla #64
powstaje w osobnym PR (#400). Starsze ADR-y zostają ze starymi nazwami jako historia.

## Dotknięte notatki

- [[Budynki/Obrona]], [[Budynki/Gospodarka]], [[Budynki/Załoga i administracja]], [[Budynki/Zwiad i kontrwywiad]]: nowe nazwy.
- [[Jednostki]], [[Klasy jednostek i produkcja]], [[Drzewko technologiczne]], [[Manewry i zadania]], [[Progresja budowy]]: nowe nazwy.
