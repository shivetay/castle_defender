# ADR 0230: Dobosz idzie przy wskazanym oddziale, a jego bęben przyspiesza ciosy i podnosi morale

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** #1091

## Kontekst

[[Klasy jednostek i produkcja]] daje epoce VI jednostkę specjalną Dobosz: „bęben: +20% szybkości ataku i morale oddziałów
w promieniu 3”, szkoloną w Sztabie po A59 Bębny wojskowe. Sztabu (#1086) nie ma jeszcze w grze. Bęben robi Rymarz ze skóry
i drewna. Ticket dodaje, że Dobosza przydziela się do oddziału przy układaniu fal, najwyżej dwóch na falę.

Wojsko w bitwie dzieli się na oddziały w kolejności armii, a fale to kolejne odcinki tej listy
([[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]], [[ADR/0172-cztery-fale-ataku|ADR 0172]]). Limit epoki (do 8 oddziałów
na falę) sprawdzają gra i `begin_attack`. Morale oddziału startuje z 70, a poniżej 30 oddział ucieka.

## Decyzja

- **Jednostka** (`UnitTypes.Unit.DRUMMER`, 62): 40 HP, bez ataku, szybkość 3, utrzymanie 2/h, udźwig 5, szkolenie 100 s
  w Kwaterach w epoce VI po A59. Koszt 15 żywności i bęben. Tylko atak, zamku nie broni.
- **Towar bęben** (48): Rymarz od poziomu 26 (VI.1), 2 skóry i 2 drewna na sztukę, 2 na godzinę przed poziomem budynku.
- **A59 Bębny wojskowe:** epoka VI, wymaga U8, bez złota, koszt i czas ze wzoru
  [[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]].
- **Przydział:** na Składzie wyprawy bęben na kafelku oddziału z aktywnej fali dodaje mu albo zabiera Dobosza. Najwyżej 1
  na oddział i 2 na falę. Dobosz nie zajmuje miejsca w limicie oddziałów fali, ale liczy się do miejsc i żywności armii.
- **Zapis przydziału:** Dobosz stoi w armii zaraz za swoim oddziałem, więc osobnego pola nie ma. Oddział Dobosza ma
  zawsze 1 sztukę (`RecruitmentConfig.squad_size`). Serwer w `begin_attack` odrzuca (`bad_army`) Dobosza na początku fali,
  dwóch pod rząd, trzeciego w fali i wpis z liczbą inną niż 1.
- **Aura:** żywy Dobosz działa na swoich ludzi do 3 kratek, bez machin, dział i wozów. Gdy ktokolwiek z oddziału stoi
  w aurze, cały oddział ma +20% szybkości ataku i +20% bieżącego morale (70 → 84, najwyżej 100). Dwie aury się nie sumują.
  Znika od razu po śmierci Dobosza. Oddział, który już ucieka, przez bęben nie wraca.
- **Zachowanie:** idzie kratkę za swoim oddziałem i nie walczy. Gdy oddział padł albo ucieka, dołącza do najbliższego
  walczącego. Sam nie przedłuża bitwy, jak Cyrulik ([[ADR/0190-cyrulik-i-zielarnia-leczenie-w-bitwie|ADR 0190]]). Wchodzi na pole razem ze
  swoim oddziałem i nie ma rozkazu w planie.
- **Wersja symulacji:** pierwsza z Doboszem to 0.30.0 (`DRUMMER_SIM_VERSION = 3000`); starszy atak z jednostką 62 serwer
  odrzuca (`unsupported_version`).

Wszystkie liczby są TYMCZASOWE.

## Rozważane opcje

- **Przydział jako miejsce w armii** (wybrana): bitwa, powtórka, worker i serwer czytają go z tej samej listy, a „1 na
  oddział” wynika z kształtu danych.
- **Przydział w rozkazie planu (`escort`):** odrzucona. Plan powstaje po starcie ataku, więc limit trzeba by pilnować
  w dwóch miejscach, a oddział bez rozkazu nie miałby Dobosza.
- **Czekać na Sztab (#1086):** odrzucona. Dobosz jest w Kwaterach; Sztab może go przejąć w swoim tickecie.
- **Morale dodawane na stałe przy wejściu w aurę:** odrzucona. Wchodzenie i wychodzenie dokładałoby morale bez końca.
- **Dobosz w obronie:** odrzucona. Zadania obrony nie mają dla niego miejsca, a załoga ma inne premie morale.

## Konsekwencje

- Gra: każda epoka ma jednostkę w każdej z 5 klas. Bęben na kafelku widać, gdy w zamku stoi Dobosz.
- Balans: morale 84 przekracza próg wysokiego morale (80, #98), więc pełny oddział w aurze ma też +10% obrażeń.
- Kod: rosną tablice jednostek i towarów w kliencie i na serwerze (migracja `*_drummer.sql`, test `drummer_test.sql`).
  Fala na serwerze może mieć do 10 wpisów (8 oddziałów i 2 Doboszów), więc rosną też limity w Edge Functions `start_attack`
  i `finish_attack`, a łup liczy się do 2 Doboszów ponad limit oddziałów (`private.attack_field_capacity`).
- Bezpieczeństwo: limity Doboszów, koszt, A59 i epokę sprawdza serwer, a aurę liczy powtórka na workerze. Nowych danych
  gracza nie ma.
- Dalej: Sztab (#1086), boty i fale z Doboszem (#1092), otwarcie epoki VI (#1093).

## Dotknięte notatki

- [[Jednostki]], [[Klasy jednostek i produkcja]], [[Drzewko technologiczne]], [[Otwarte pytania]].
