# Słownik gry PL → EN

`slownik.csv` to kanoniczne nazwy widoczne dla gracza i szkice angielskie (#400). Jest wejściem do lokalizacji (#64):
nazwy z niego trafiają do [`localization/strings.csv`](../../localization/strings.csv), którego używa gra. Decyzje i niespójności opisuje notka
[Słownik](../castle-defender-vault/Słownik.md) w vaultcie.

## Kolumny

| Kolumna | Znaczenie |
| --- | --- |
| `klucz` | stabilny klucz tłumaczenia: `building.<rodzaj>`, `unit.<rodzaj>`, `good.<towar>`, `tech.<kod>` itd., z nazw enumów w kodzie |
| `sekcja` | grupa jak w #400 (surowce, epoki, budynki, towary, jednostki, manewry, zadania, pułapki, badania, władcy, generałowie, doktryny, wynik, ui, atak, obrona, ligi, skarbiec, wiki, branding, boty) |
| `pl`, `pl_skrot` | nazwa pełna i skrót na kafelku, tak jak w kodzie |
| `en`, `en_skrot` | szkic angielski (skrót tylko tam, gdzie gra ma skrót PL) |
| `status_pl` | `OK` albo `poprawione (PL)`, czyli nazwa zmieniona w #400 ([ADR 0117](../castle-defender-vault/ADR/0117-staropolskie-nazwy-i-marka-dunholm.md)) |
| `status_en` | `EN draft`, póki tłumaczenia nie zatwierdzi właścicielka |
| `szer_pl`, `szer_en` | szerokość w pikselach logicznych fontu 8 px (`PixelFont.text_width`) dla tego, co widać: skrótu, a bez skrótu pełnej nazwy |
| `ryzyko` | `ryzyko ucięcia`, gdy EN jest szerszy niż najszerszy napis PL w tej sekcji, czyli niż miejsce, które na pewno się mieści |
| `uwagi` | uwagi do pozycji |

## Jak aktualizować

Pozycje z danych gry (`EconomyConfig`, `Ages`, `BuildingTypes`, `GoodsConfig`, `UnitTypes`, `RecruitmentConfig`, `AttackPlan`,
`DefensePlan`, `TrapConfig`, `TechTree`, `Rulers`, `RulerPerks`, `Generals`, `CastleDoctrine`, `BattleResult`) mają klucze
z enumów, więc nowa jednostka czy budynek to nowy wiersz z kluczem z enumu. Pozostałe wiersze (UI, wyniki, ligi, Skarbiec, boty `bot.<indeks w BotRoster.NAMES>`)
dopisuje się ręcznie. Przy zmianie nazwy w kodzie zmieniasz `pl` i `status_pl` w tym pliku, a tłumaczenie także w `localization/strings.csv`.
