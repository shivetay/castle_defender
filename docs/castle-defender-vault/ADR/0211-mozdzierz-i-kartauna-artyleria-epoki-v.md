# ADR 0211: Moździerz i Kartauna, artyleria epoki V

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1260 (część #956)

## Kontekst

[[Jednostki]] mają dwa działa epoki V bez kodu: Moździerz (HP 140, atak 60 w obszar, zasięg 11) i Kartaunę (HP 220, atak
140 w mury, zasięg 11), oba po A14 z Odlewni dział. Odlewnia w grze podwaja żelazo i nikogo nie szkoli, a działa epok IV
i VI szkoli Prochownia ([[ADR/0078-dziala-epoki-iv|ADR 0078]], [[ADR/0184-artyleria-epoki-vi-i-bombardowanie|ADR 0184]]).
Epoka V dała obrońcy Kurtynę ziemną, Bastion i Rawelin, a Bombarda bije tylko mur i bramy.

## Decyzja

- **Szkolenie:** oba działa szkoli Prochownia, od epoki V po A14, bez nowej technologii. Starsze działa zostają.
- **Moździerz** (`MORTAR`, jednostka 56): cele jak Haubica, czyli budynki za murami, obszar 3×3, zasięg 4–11, co 6 s.
  W donżon nigdy nie celuje. Ogień jest stromy: tabela kul, A14, Stok i Rawelin go nie dotyczą, a Kazamata przyjmuje 40%.
  Bombardowania i Wybicia wyłomu nie ma. Bez celu w zasięgu idzie na zamek i, jak Haubica, bije to, co zagradza mu drogę.
- **Kartauna** (`CANNON_ROYAL`, jednostka 57): bije mury, bramy, baszty z Bastionem i Kazamatą oraz dzieła zewnętrzne
  (Reduta, Fort, Rawelin), zasięg 4–11, co 8 s (`BattleConfig.TOWER_BREAKERS`). Jednostek i innych budynków nie bije.
  Ma Wybicie wyłomu, ale wyłomem dalej jest tylko mur albo brama.
- **Kurtyna ziemna** trzyma Kartaunę jak każdą kulę: 45% bez premii A14 (63 obrażenia). Bastion jest z kamienia (182 z A14).
- **Bez rozstawiania:** to cecha dział epoki VI.
- **Koszty (TYMCZASOWE):** Moździerz 100 drewna, 30 żelaza, 5 prochu, 12 żywności na godzinę; Kartauna 180 drewna,
  50 żelaza, 7 prochu, 20 żywności na godzinę. Po 3 złota na dobę, szkolenie 120 s, udźwig 0, w obronie nie walczą.
- **Wersja symulacji:** 2900 (`AGE_FIVE_ARTILLERY_SIM_VERSION`). Serwer odrzuca atak z jednostką 56 albo 57 z wcześniejszej
  wersji (`unsupported_version`).

## Rozważane opcje

- **Szkolenie w Odlewni dział:** odrzucone. Jedno miejsce dla wszystkich dział jest prostsze, a Odlewnia ma już swoją rolę.
- **Kartauna tylko w mur i bramy:** odrzucona. Byłaby mocniejszą Bombardą i nie ruszyłaby Bastionu, dla którego jest.
- **Premia Kartauny przeciw Kurtynie ziemnej:** odrzucona. Zabrałaby sens badaniu O15.
- **Bombardowanie dla Moździerza:** odrzucone. Manewr zostaje powodem do badania A18 w epoce VI.

## Skutki

- Oba działa strzelają o kratkę dalej niż działo w baszcie (10). Odpowiedzią obrońcy są wypady, konnica i Strzelec wyborowy.
- Boty nie dostają nowych dział w tej zmianie.
- Nowych jednostek uczy serwer migracja `*_age_five_artillery.sql`, a testy pgTAP sprawdzają tabele, epokę, A14 i wersję.
