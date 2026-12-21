# ADR 0206: Dragon dojeżdża konno i zsiada przy pierwszym strzale

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #1255 (po Rajtarze #965)

## Kontekst

[[Jednostki]] podają Dragona z epoki V: konnica, HP 110, atak 22, zasięg 5, szybkość 5, „dojeżdża konno, strzela
pieszo”, A27, Masztalnia. A27 Pistolet kołowy dała już Rajtara z karakolem
([[ADR/0205-rajtar-karakol-ewolucja-strzelca-konnego|ADR 0205]]). Strzelec konny
([[ADR/0198-strzelec-konny-strzal-w-ruchu|ADR 0198]]) strzela w biegu i staje na odległość strzału. Klasę jednostki
symulacja czyta z danych (`UnitTypes.unit_class`) w około 30 miejscach.

## Decyzja

- **Jednostka:** Dragon (`UnitTypes.Unit.DRAGOON`, jednostka 55), klasa szybka, epoka V, po A27, szkolony w Stajni
  (Masztalni). HP 110, atak 22, zasięg 5, szybkość 5. Nie jest ewolucją, stoi na końcu listy Stajni.
- **Zsiadanie:** przy pierwszym strzale (w jednostkę albo budynek) Dragon zsiada na stałe (`Fighter.dismounted`,
  `BattleConfig.DISMOUNT_UNITS`). Pieszo idzie z szybkością `DISMOUNTED_SPEED` (2, jak Muszkieter) i bez premii A7
  dla konnicy, drzewce nie biją go ×2, a Częstokół, kolczatka, doktryna Rycerska i wieża z priorytetem konnicy nie traktują go jak konnicy (review #1298). Odznaka oddziału
  pokazuje wtedy pieszą ikonę (muszkiet nad butami).
- **Klasa zostaje szybka w danych:** przewagi klas, Stajnia, siła i reguły serwera bez zmian.
- **Broń:** muszkiet (towar istniejący, Puszkarz). Koszt: 22 żywności, koń, siodło, muszkiet, 10 kul i 2 prochu.
  Utrzymanie 4/h, udźwig 10, szkolenie 100 s. Liczby TYMCZASOWE.
- **Proch:** Dragon jest w `WET_POWDER_UNITS`. Strzał rysuje się jak kula z broni palnej.
- **A27:** opis „jednostki Rajtar (strzał i odjazd) i Dragon (dojeżdża konno, strzela pieszo)”.
- **Wersja symulacji:** wspólna z Rajtarem, 2900 (`DRAGOON_SIM_VERSION`). Serwer odrzuca atak z jednostką 55
  z wcześniejszej wersji (`unsupported_version`).
- ADR 0205 zakładał, że Dragon użyje pistoletu. Ta decyzja to zmienia: pistolet zostaje towarem Rajtara.

## Rozważane opcje

- **Zsiada przy pierwszym strzale, klasa w danych bez zmian** (wybrana): widać różnicę od Strzelca konnego i Rajtara,
  a zmiana symulacji jest mała.
- **Zsiada i staje się strzelecki:** odrzucona. Wymaga klasy na jednostce w bitwie zamiast w danych (duża przebudowa).
- **Bez zsiadania:** odrzucona. Konny strzelec, który staje w zasięgu, to prawie Strzelec konny.
- **Pistolet albo nowy towar (karabinek):** odrzucone. Muszkiet już jest w epoce V.

## Skutki

- Dragon po zsiądnięciu jest wolny i nie ucieknie konnicy, ale nie boi się drzewców.
- Nowej jednostki uczy serwer migracja `*_dragoon.sql`, a testy pgTAP sprawdzają tabele, epokę, A27 i wersję.
