# ADR 0076: Tabela obrażeń kul według materiału celu

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #612

## Kontekst

Epoka IV wprowadza działa (Taraśnica, Kolubryna, Bombarda, #626) i działa obrońcy w basztach (#629). Kryterium #110
„artyleria IV kruszy mury zgodnie z tabelą” wymaga jawnej tabeli. Do tej pory artyleria I–III (Balista, Perriera,
Mangonela, Trebusz) biła budynki płasko według `UnitTypes.attack`, a materiał zmieniał tylko premię topora przeciw
drewnu (`BuildingTypes.is_wooden_at`). O13 Mury obniżone i pogrubione (#611) obiecuje „+40% odporności na kule”, a A14
Kule żeliwne „+30% przeciw kamieniowi” ([[Drzewko technologiczne]], ustalenia w #43). Bitwa jest deterministyczna
i weryfikuje ją serwer, więc zmiana obrażeń machin I–III zmieniłaby przebieg starych bitew.

## Decyzja

- Tabela dotyczy tylko **kul z prochu**: jednostek z `BattleConfig.BALL_UNITS`. #626 dopisze do niej trzy działa,
  a #629 działa w basztach. Machin I–III tabela nie dotyczy, więc balans epok I–III i stare powtórki się nie zmieniają.
- Materiał celu (`BattleConfig.material_of`):
  - **drewno**: według `BuildingTypes.is_wooden_at` (także brama, bo ma drewniane wrota);
  - **ziemia**: Kopiec, Pole lnu, każda fosa (sucha i wodna, w każdej epoce) oraz wał przed epoką III;
  - **mur obniżony**: Mur od poziomu 16, gdy obrońca ma O13 (nazwę i rysunek daje #613);
  - **kamień**: reszta.
- Procent obrażeń kuli (TYMCZASOWE):

  | Materiał | Kula | Kula z A14 |
  |---|---|---|
  | Drewno | 100% | 100% |
  | Ziemia | 60% | 60% |
  | Kamień | 100% | 130% |
  | Mur obniżony (O13) | 60% | 78% |

  Kurtyna ziemna z O15 (45%, A14 bez premii) doszła w [[ADR/0127-kurtyna-ziemna-w-tabeli-kul|ADR 0127]].

  A14 mnoży procent przez 130/100 (dzielenie całkowite) przeciw kamieniowi i murowi obniżonemu.
- Bitwa czyta A14 (strona strzelająca) i O13 (obrońca) z `Battle.battle_tech_codes`. Wpis A14 w drzewku
  i w katalogu serwera dodaje #626 razem z A13. Bez migracji w #612: serwer weryfikuje tą samą symulacją.
- Efekty (tylko widok, `BattleEffects`): kula `Missile.BALL` leci łukiem z cieniem, przy wystrzale bucha kłąb dymu
  (`Kind.SMOKE`), a po czasie lotu w miejscu trafienia wzbija się pył. Symulacja o nich nie wie.
- Bez flagi w panelu admina.

## Rozważane opcje

- **Tabela według rodzaju pocisku, tylko kule** (wybrana): działa dopisuje się jedną listą, machiny I–III bez zmian.
- **Tabela według jednostki dla całej artylerii I–IV**: odrzucone, bo zmienia balans i przebieg bitew epok I–III.
- **Ziemia jak kamień**: odrzucone, bo wały i kopce ziemne historycznie pochłaniały kule. To daje sens umocnieniom
  ziemnym przed epoką V (Kurtyna ziemna).
- **A14 tylko przeciw zwykłemu kamieniowi**: odrzucone, bo mur obniżony też jest kamienny. O13 i tak trzyma lepiej
  (78% < 100%).

## Konsekwencje

- Pre-mortem z #612: bombardy unieważniają obronę. Mitygacja: O13 (−40%) i działa obrońcy wchodzą w tej samej wersji
  co działa atakującego (#613, #629 przed wydaniem epoki IV).
- Liczby są TYMCZASOWE, a strojenie zmienia tylko `BattleConfig.BALL_MATERIAL_PERCENT` i `A14_STONE_PERCENT`.
  Po pierwszych powtórkach z działami zmiana liczb zmienia przebieg bitew, więc wymaga podbicia wersji symulacji.
- Testy: `tests/test_ball_damage.gd` (każda para materiał × A14, przypisanie materiału, O13 i A14 w bitwie,
  determinizm, efekty).
