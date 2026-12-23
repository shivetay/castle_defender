# ADR 0231: Sztab szkoli Dobosza i bada Specjalne epoki VI

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** #1086

## Kontekst

[[Załoga i administracja]] opisuje Sztab epoki VI jako „aktywne rozkazy w czasie oblężenia”, ale takiej mechaniki w grze
nie ma i żaden ticket jej nie opisuje. [[Drzewko technologiczne]] każe badać Specjalne od epoki VI w Sztabie,
a [[Klasy jednostek i produkcja]] szkolić w nim Dobosza. Dobosz trafił na razie do Kwater
([[ADR/0230-dobosz-aura-bebna-i-przydzial-do-oddzialu|ADR 0230]]).

Ticket #1086 łączy trzy budynki i trzy badania. Zależą od nich brakujące G11 (#609) i S10 (#1083), a S12 od S9 (#1259)
i S7 (#618).

## Decyzja

- **Sztab** (`BuildingTypes.Kind.HEADQUARTERS`, 68): 2×2, kamienny, jeden na zamek, od poziomu 26 (VI.1) do 30, bez
  wymaganej technologii, jak Kwatery. Zwykłe stany zniszczeń.
- **Szkoli Dobosza** zamiast Kwater. Minier i Pontonier (#1090) dojdą do niego później. Poziom przyspiesza szkolenie i wydłuża
  kolejkę jak w innych budynkach rekrutacji. Miejsc w armii nie daje.
- **Bada gałąź Specjalne od epoki VI.** Wcześniejsze badania zostają w Wieży ogniowej i Domu zwiadowców.
- **Koszt bazowy** 150 drewna, 140 kamienia, 100 żywności i 12 złota, czas bazowy 70 s. VI.1 to 88950/83020/59300/7116
  i 175 h przed skrótami. Każdy poziom mieści się w zamku z jednym Magazynem. Liczby TYMCZASOWE.
- **Aktywnych rozkazów w czasie oblężenia nie będzie.**
- **Podział #1086:** osobne PR-y na Sztab, Magazyn kazamatowy (z G11), Kontrwywiad sztabu (z S10) i S13. S12 ma własny
  ticket #1340.

## Rozważane opcje

- **Sztab bez technologii** (wybrana): Dobosz ma już A59, a badania Specjalne epoki VI potrzebują budynku, zanim
  cokolwiek zbadasz.
- **Sztab po S13:** odrzucona. S13 bada się właśnie w Sztabie, więc odblokowanie zamknęłoby się w kółko.
- **Dobosz zostaje w Kwaterach:** odrzucona. Sztab na starcie nie miałby nic do roboty.
- **Aktywne rozkazy w obronie:** odrzucona. Obrona liczy się bez udziału gracza, a powtórka PvP musi dać ten sam wynik.

## Konsekwencje

- Gra: żeby szkolić Dobosza, trzeba postawić Sztab. Epoka VI jest zamknięta, a Dobosza nie ma w żadnym wydaniu, więc
  żaden gracz niczego nie traci.
- Do S11 i S13 nie ma badania Specjalnego epoki VI, więc badania w Sztabie widać dopiero z nimi.
- Kod: migracja `*_headquarters.sql` uczy serwer rodzaju 68 (koszt, czas, poziom startowy, kształt, jeden na zamek) i nowego
  budynku Dobosza. Wgrywa ją CI przed wydaniem klienta.
- Bezpieczeństwo: Sztab za wcześnie, drugi albo nieopłacony odrzuca serwer. Budynku badań serwer nie sprawdza, jak
  dotąd przy każdej gałęzi. Nowych danych gracza nie ma.
- Dalej: Magazyn kazamatowy, Kontrwywiad sztabu i S13 (#1086), S12 (#1340), Minier i Pontonier (#1090), boty (#1092).

## Dotknięte notatki

- [[Załoga i administracja]]: opis Sztabu bez aktywnych rozkazów.
- [[Drzewko technologiczne]], [[Jednostki]], [[Klasy jednostek i produkcja]]: Sztab jako budynek badań i Dobosza.
- [[Otwarte pytania]]: wpis w „Ustalone”.
