# ADR 0129: Kurtyna ziemna z okładziną w tabeli kul

- **Status:** przyjęty
- **Data:** 2026-12-10
- **Issue:** #46 (epoka V), #958 (Kurtyna ziemna z okładziną)

## Kontekst

Tabela obrażeń kul ([[ADR/0076-tabela-obrazen-kul|ADR 0076]]) zna drewno, ziemię, kamień i mur obniżony z O13 (60%).
Epoka V ([[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]) to twierdza bastionowa, a jej mur to niski i szeroki wał
ziemny obłożony cegłą. #957 dodało O15 Okładziny ziemne do drzewka bez efektu. Trzeba było ustalić, ile kule zadają
kurtynie, jak działa na nią A14 Kule żeliwne i kiedy mur staje się kurtyną.

## Decyzja

- Mur od poziomu 21 (`BattleConfig.EARTH_CURTAIN_MIN_LEVEL`) zawsze nazywa się „Kurtyna ziemna z okładziną” (krótko
  „Kurtyna”) i ma rysunek epoki V. Odporność na kule daje mu dopiero O15 obrońcy, tak jak O13 murowi obniżonemu.
- Nowy materiał `HitMaterial.EARTH_CURTAIN`: kula zadaje **45%** (TYMCZASOWE). A14 nie daje przeciw niemu premii,
  bo to ziemia, a żeliwo jej nie kruszy.
- Bez O15 mur epoki V liczy się jak mur epoki IV: z O13 mur obniżony (60%, z A14 78%), bez O13 kamień (100%).
- O15 jest w `Battle.battle_tech_codes`. Bez migracji: O15 jest już w katalogu serwera (#957), a serwer weryfikuje
  tą samą symulacją. Bez nowego `sim_version`, bo stare powtórki nie mają murów 21+ z O15, a #956 podbiło wersję
  w tym samym wydaniu.
- Rysunek (`AgeVBuildingArt`): odcinek 6 px na ziemi (mur IV ma 4 px), bez lica, tylko półprzezroczysty cień od
  południa. Darń na koronie, ceglana okładzina od strony cienia. V.2 piaskowcowy gzyms, V.3 przedpiersie z otworami
  strzelniczymi, V.4 ławka z desek, V.5 kołki fraise. Przy sąsiednim murze IV widać schodek 4/6 px i to akceptujemy.
- Bez flagi w panelu admina.

## Rozważane opcje

- **45% bez premii A14** (wybrana): kurtyna trzyma lepiej niż mur obniżony nawet przeciw żeliwu.
- **45% z premią A14 (58%)**: odrzucone, bo wał ziemny nie kruszy się jak kamień.
- **Zwykła ziemia (60%)**: odrzucone, bo kurtyna byłaby tylko równa murowi obniżonemu i O15 nic by nie dawało.
- **Zwężanie odcinka do 4 px przy murze IV**: odrzucone, bo komplikuje autotiling, a schodek nie psuje logiki.

## Konsekwencje

- Liczba jest TYMCZASOWA. Strojenie zmienia tylko `BattleConfig.BALL_MATERIAL_PERCENT`; po pierwszych powtórkach
  z kurtyną zmiana wymaga podbicia wersji symulacji.
- Testy: `tests/test_earth_curtain.gd` (nazwy, rysunek na każdym poziomie V, paleta, stany, materiał w bitwie,
  determinizm) i `tests/test_ball_damage.gd` (para materiał × A14).
