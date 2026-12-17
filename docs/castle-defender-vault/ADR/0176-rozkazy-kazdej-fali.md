# ADR 0176: Rozkazy dla oddziałów każdej fali ataku

- **Status:** przyjęty
- **Data:** 2026-12-16
- **Issue:** brak (ustalenia z rozmowy z właścicielką)
- **Zastępuje częściowo:** [[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]] (rezerwy tylko dziedziczą rozkaz)

## Kontekst

Plan ataku dotyczył tylko fali 1, a rezerwy dziedziczyły jej rozkazy ([[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]]).
Odkąd fale 2 i 4 wchodzą z obozu 2 ([[ADR/0171-oboz-ataku-wedlug-fali|ADR 0171]]), gracz widział dwa obozy, a sterował
tylko oddziałami z pierwszego. Wyglądało to jak błąd.

## Decyzja

1. Każdy oddział fal 1–4 może mieć własny rozkaz: manewr, cel, trasę, start i odwrót.
2. Ekran planu ma zakładki „Fala 1”–„Fala 4”, gdy atak ma więcej niż jedną falę. Kafelki, numery, siła i łup na karcie
   dotyczą wybranej fali, strzałka zaczyna się w obozie tej fali, a strzałki innych fal są przygaszone.
3. Oddział rezerwy bez własnego rozkazu walczy jak dotąd: jak podobny oddział fali 1, a bez wzoru szturmuje Donżon (Wóz
   stoi w obozie). Ekran to pisze, np. „Jak oddział 1 z fali 1”. „Wyczyść” w dalszej fali wraca do tego stanu.
4. „Start po X s” rezerwy liczy się od jej wejścia na pole, nie od początku bitwy.
5. Osłona, Wieża oblężnicza i start po oddziale działają tylko w tej samej fali. Oddział nie czeka na partnera, którego
   jeszcze nie ma na polu (np. przez limit oddziałów naraz): szturmuje, a gdy partner wejdzie, Osłona wraca do niego.
6. Plan pamięta wielkości fal, dla których powstał. Gdy fala się skurczy albo urośnie, rozkazy zostają przy swojej fali
   i numerze w fali, a rozkazy bez oddziału znikają. Stary zapis bez wielkości fal dotyczył samej fali 1.
7. Serwer sprawdza to samo w `private.attacks_check_plan_front` i przyjmuje plan do 32 rozkazów i 16 384 B. Rozkaz spoza
   fali 1 wymaga `sim_version` ≥ 2402, inaczej `unsupported_version`.
8. Plany tylko z rozkazami fali 1 dają tę samą bitwę co przedtem.

## Rozważane opcje

- **Własne rozkazy z dziedziczeniem jako domyślnym** (wybrana): kto nic nie ustawi, ma to samo co dziś.
- **Rozkazy tylko dla fali 2**: prostsze, ale fala 4 wchodzi z tego samego obozu i miałaby ten sam kłopot.
- **Samo wyjaśnienie na ekranie**: nie daje sterowania obozem 2, o które chodziło.

## Konsekwencje

- Migracja `20270301100000_attack_wave_orders.sql` i Edge Functions muszą być na produkcji przed wydaniem gry.
- Rozkazy rezerw działają online dopiero od pierwszego wydania po 0.24.1 z packiem weryfikacji. Wersja 0.24.1 bez
  nowego wydania (np. testowa z `main`) dostanie przy nich `unsupported_version`. Gdyby wcześniej wyszło wydanie bez tej zmiany,
  trzeba podnieść próg w migracji.
- Wpływ na wygrane z botami: zmierzone 17.12.2026 na mocnych botach (19. zamek epok I–III, 17. epoki III; 3 fale, bez badań i generała, armia na granicy wygranej). Epoki I–II: bez wyraźnej różnicy. Epoka III, zamek 19: strzelcy dalszych fal ze startem 10 s po wejściu podnoszą wygrane z 2/10 do 9/10 (oddziały po 11), a przy oddziałach po 10 z 0/4 do 4/4; bez rozkazów rezerw pewna wygrana wymagała oddziałów po 12. Zamek 17 epoki III: 0 wygranych z rozkazami i bez (oddziały po 10–12). Decyzja właścicielki (17.12.2026): balans bez zmian, bo przewagę daje dobry plan.

## Dotknięte notatki

- [[Interfejs]]
- [[Manewry i zadania]]
- [[Balans]]
- [[Backend PvP]]
- [[Koncept gry]]
- [[Otwarte pytania]]
