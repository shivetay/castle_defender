# ADR 0216: Petardier: petarda wysadza bramę, a Petardier ginie

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1262 (rodzic #113)

## Kontekst

[[Drzewko technologiczne]] ma A32 Petarda (epoka V, wymaga A16), a [[Jednostki]] Petardiera: HP 55, szybkość 3, 150 obrażeń
„tylko bramy, jednorazowo”. Brama V.1 ma 6820 HP, a V.5 9100, więc 150 obrażeń dałoby ponad 45 petard na bramę. Taran bije
Barbakan przed bramą ([[ADR/0200-barbakan-szyja-przed-brama|ADR 0200]]), a Brona O7
([[ADR/0057-brona-opada-po-wylamaniu-bramy|ADR 0057]]) raz ratuje bramę. Budynek szkolenia ustalił
[[ADR/0213-rezygnacja-z-arsenalu|ADR 0213]]: Kuźnia.

## Decyzja

Liczby są TYMCZASOWE.

- **Technologia:** A32 Petarda w gałęzi Atak, epoka V, wymaga A16. Koszt i czas ze wzoru drzewka, bez złota.
- **Jednostka** (`PETARDIER`, 59): inżynier, HP 55, szybkość 3, zasięg 1. Kuźnia, 15 żywności, 5 żelaza, 4 prochu, 60 s,
  utrzymanie 2 żywności na godzinę, udźwig 0, bez złota na dobę. Kot go osłania, w obronie nie walczy.
- **Petarda:** raz 600 obrażeń (`BattleConfig.PETARD_DAMAGE`) w bramę albo Barbakan, z rozrzutem i premiami jak zwykły cios
  w budynek, ale bez Mistrza taranów. Innym budynkom i jednostkom nie robi nic.
- **Śmierć:** Petardier ginie w wybuchu. Liczy się jak zwykła strata (ranni, odwrót z planu), ale morale oddziału nie spada.
- **Barbakan i Brona:** najpierw Barbakan, potem brama, jak Taran. Brony petarda nie omija, a nadwyżka obrażeń przepada.
- **Zachowanie:** idzie do najbliższej bramy, a w Taranowaniu bramy do wskazanej. Mury omija, fosę wodną przechodzi. Bez żywej
  bramy stoi. Umie tylko Szturm frontalny i Taranowanie bramy.
- **Mokry proch:** po fosie zamku ze Śluzą ([[ADR/0196-sluza-i-mokry-proch|ADR 0196]]) wychodzi na suchą kratkę przy bramie
  i czeka, aż proch wyschnie.
- **Siła:** atak w tabeli jednostek to 0, więc wskaźnik siły liczy Petardiera za 0, jak inne jednostki, które nie walczą
  z ludźmi.
- **Wersja symulacji:** 2900 (`PETARDIER_SIM_VERSION`). Atak z jednostką 59 z wcześniejszej wersji serwer odrzuca
  (`unsupported_version`).

## Rozważane opcje

- **150 obrażeń z notatki:** odrzucone. Petarda kosztowałaby proch i życie, a nie robiłaby prawie nic.
- **Petardier walczy dalej po wybuchu:** odrzucone. Byłby tanim Taranem bez ryzyka.
- **Petarda omija Bronę:** odrzucone. O7 straciłaby sens w epoce V.
- **Strata morale za wybuch:** odrzucone. Karałaby za jedyne, co Petardier umie.

## Konsekwencje

- Brama V.1 pada po około 12 petardach, z Broną po około 18, a V.5 po około 16.
- Bitwy bez Petardiera liczą się jak dotąd, więc sumy kontrolne się nie zmieniają. Boty Petardierów nie dostają.
- Oddział z ustawionym odwrotem po stratach może się wycofać po własnych wybuchach.
- A32 otworzy później A33 Miny prochowe (epoka VI).

## Dotknięte notatki

- [[Jednostki]], [[Drzewko technologiczne]], [[Manewry i zadania]], [[Balans]].
- [[Otwarte pytania]]: wpis w „Ustalone”.
