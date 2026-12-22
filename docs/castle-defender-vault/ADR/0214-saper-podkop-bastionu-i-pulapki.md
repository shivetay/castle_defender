# ADR 0214: Saper: szybszy Podkop, podkop pod Bastionem i rozbrajanie pułapek

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1261 (rodzic #113)

## Kontekst

A16 Szkoła saperów jest w drzewku od #1089 jako „efekt wkrótce” ([[ADR/0184-artyleria-epoki-vi-i-bombardowanie|ADR 0184]]).
[[Jednostki]] opisują Sapera jako „szybki podkop pod bastion, rozbraja pułapki”. Podkop robi dziś tylko Górnik: 60
górniko-sekund pod odcinkiem muru ([[ADR/0049-manewry-oblezenia-epoki-iii|ADR 0049]]), a Bastion
([[ADR/0139-bastion-grot-i-szyja|ADR 0139]]) jest dla niego nie do ruszenia. Każda pułapka działa raz i nic jej nie
rozbraja. Szkolenie w Kuźni ustalił już [[ADR/0213-rezygnacja-z-arsenalu|ADR 0213]].

## Decyzja

Liczby są TYMCZASOWE.

- **Jednostka** (`SAPPER`, 58): inżynier epoki V po A16, HP 70, atak 10, zasięg 1, szybkość 2. Szkoli go Kuźnia jak Górnika:
  20 żywności, 5 żelaza, 45 s, utrzymanie 2 żywności na godzinę, udźwig 5, bez złota na dobę. Kot go osłania, w obronie
  walczy wręcz. Nie jest ewolucją Górnika.
- **Tempo Podkopu:** 2× szybciej niż Górnik, czyli 30 sapero-sekund na odcinek muru (`BattleConfig.SAPPER_MINE_RATE`). Praca
  Górników i Saperów przy tym samym odcinku się sumuje.
- **Bastion:** podkopie go tylko Saper, 60 sapero-sekund (`BASTION_MINE_S`), i wali się cały. Innych baszt, bram i dzieł
  zewnętrznych podkopać się nie da.
- **Technologia manewru:** Podkop dalej wymaga A30. Bez niej Saper walczy i rozbraja pułapki.
- **Pułapki:** żywy Saper atakującego od razu rozbraja każdą pułapkę do 2 kratek od siebie (`TRAP_DISARM_RADIUS`), bez limitu
  i bez rozkazu, zanim w tym samym kroku ktoś ją wyzwoli. Działająca Kolczatka i rozpalony kosz Płonących strzał przestają
  działać. Rozbrojona pułapka po bitwie odnawia się jak zużyta.
- **Wersja symulacji:** 2900 (`SAPPER_SIM_VERSION`). Serwer odrzuca atak z jednostką 58 z wcześniejszej wersji
  (`unsupported_version`).

## Rozważane opcje

- **A16 odblokowuje też Podkop:** odrzucone. Zmieniłoby regułę planu na serwerze, a A30 jest już z epoki III.
- **Rozbrajanie po kilku sekundach stania:** odrzucone. Wymaga osobnego rozkazu, a atakujący nie widzi pułapek.
- **Saper tylko nie wyzwala pułapek sam:** odrzucone. Reszta wojska nic by z niego nie miała.
- **Saper jako ewolucja Górnika:** odrzucone. Górnik zostaje tani i bez żelaza.

## Konsekwencje

- Liczy się kolejność oddziałów: kto idzie przed Saperem, dalej wpada w pułapki. Płonące strzały ruszają z 4 kratek, więc
  Saper gasi kosz dopiero po dojściu.
- Obrońca ma odpowiedź w Kontrminach (O18, #1263). Do tego czasu Saperów zatrzymują strzelcy, działa Bastionu i wypady.
- Bitwy bez Sapera liczą się jak dotąd, więc sumy kontrolne się nie zmieniają. Boty Saperów nie dostają.
- Jednostki uczy serwer migracja `*_sapper.sql`, a testy pgTAP sprawdzają tabele, epokę, A16, żelazo i wersję.

## Dotknięte notatki

- [[Jednostki]], [[Drzewko technologiczne]], [[Manewry i zadania]], [[Balans]].
- [[Otwarte pytania]]: wpis w „Ustalone”.
