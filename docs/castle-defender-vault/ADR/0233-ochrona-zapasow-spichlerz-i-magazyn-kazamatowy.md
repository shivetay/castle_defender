# ADR 0233: Ochrona zapasów: Spichlerz chroniony i Magazyn kazamatowy

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** #1086, #609

## Kontekst

Łup z PvP omija 50% zapasów obrońcy, a z ochroną za reklamę 60% na 8 h
([[ADR/0144-nagrody-pvp-za-reklame-talon-i-ochrona-magazynu|ADR 0144]]). [[Drzewko technologiczne]] przewiduje G11 Spichlerz
chroniony (65%) i G16 Magazyny kazamatowe z budynkiem epoki VI, ale nie mówi, ile chroni budynek. ADR 0144 zostawił otwarte,
jak G11 łączy się z ochroną za reklamę.

## Decyzja

- **G11 Spichlerz chroniony** (epoka IV, po G8): zamek chroni 65% zapasów.
- **G16 Magazyny kazamatowe** (epoka VI, po G11) odblokowują **Magazyn kazamatowy** (`BuildingTypes.Kind.CASEMATE_STORE`, 69):
  2×2, kamienny, jeden na zamek, poziomy 26–30, zwykłe stany zniszczeń. Nie zwiększa pojemności.
- **Magazyn kazamatowy chroni 70%** zapasów na VI.1 i 2 punkty więcej na każdym poziomie, 78% na VI.5. Plac budowy nie chroni.
- **Liczy się najwyższa ochrona**: zwykła, z G11, z budynku albo za reklamę. Nic się nie sumuje.
- **Stan bierze serwer** z kopii zamku obrońcy z chwili startu ataku.
- **Reklama ochrony** (60%) znika z karty Magazynu, gdy zamek sam chroni co najmniej tyle, a serwer odmawia jej kodem
  `protection_better`.
- **Koszt bazowy** 120 drewna, 150 kamienia, 40 żywności i 6 złota, czas bazowy 60 s. Koszt i czas G11 i G16 idą ze wzoru
  ([[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]]). Liczby TYMCZASOWE.

## Rozważane opcje

- **Najwyższa ochrona wygrywa** (wybrana): gracz łatwo ją sprawdzi, a atak na rozwinięty zamek dalej coś daje.
- **Sumowanie premii:** odrzucona. G11, budynek i reklama razem chroniłyby 100% zapasów i ataki nie miałyby sensu.
- **Dodatkowa pojemność w Magazynie kazamatowym:** odrzucona. Zmieniałaby limity kosztów całej epoki VI.
- **Reklama zostaje przy każdej ochronie:** odrzucona. Gracz z G11 oglądałby ją za nic.
- **Odrzucanie łupu starszego klienta:** odrzucona. Uczciwy wynik byłby błędem, więc serwer go przycina.

## Konsekwencje

- Gra: G11 działa od wydania, bo epoka IV jest otwarta. Zamek z G11 traci o 30% mniej zapasów niż dotąd. Budynek czeka na
  otwarcie epoki VI.
- Szacunek łupu przy wyborze celu się nie zmienia, więc atakujący nie dowiaduje się z niego o ochronie.
- Kod: `BattleResult.protected_percent` i migracja `*_casemate_store.sql` (`private.protected_percent`,
  `private.attack_protected_percent`) liczą to samo. Migrację wgrywa CI przed wydaniem klienta.
- Bezpieczeństwo: `end_attack` sprawdza łup z telefonu ze zwykłej ochrony i przycina go do ochrony obrońcy, a łup z wyniku
  workera liczy się od razu z ochroną. Budynek bez G16, za wczesny, drugi albo nieopłacony odrzuca serwer. Nowych danych
  gracza nie ma.
- Dalej: Kontrwywiad sztabu i S13 (#1086), S12 (#1340), boty (#1092).

## Dotknięte notatki

- [[Drzewko technologiczne]]: G11 i G16.
- [[Gospodarka]]: opis Magazynu kazamatowego.
- [[Model wydania]]: kiedy reklama ochrony znika.
- [[Otwarte pytania]]: wpis w „Ustalone”.
