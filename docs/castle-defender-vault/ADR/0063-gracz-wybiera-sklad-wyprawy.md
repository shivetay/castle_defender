# ADR 0063: Gracz wybiera skład wyprawy przed bitwą

- **Status:** przyjęty
- **Data:** 2026-12-03
- **Issue:** #653, #659

## Kontekst

Do ataku szły pierwsze oddziały zamku w kolejności tworzenia (`Recruitment.attack_squads` bez garnizonu
i zwiadu), obcięte do limitu oddziałów epoki (`AttackPlan.MAX_SQUADS_BY_AGE` = 3, 4, 5, 6, 7, 8), a potem do
limitu miejsc i utrzymania (`Recruitment.fit_attack`, #249). Oddziały ponad limit znikały po cichu, z krótkim
komunikatem „W ataku X z Y oddziałów”. Gracz nie mógł wybrać, kogo wysyła: drugi oddział toporników (#653)
i świeżo wyszkolona balista (#659) były na końcu listy, więc wypadały. [[ADR/0061-jednostki-specjalne-tylko-we-wlasciwym-kontekscie|ADR 0061]]
zwolnił miejsce zajmowane przez zwiad, ale wybór ponad limit epoki zostawił otwarty.

Serwer (`private.attacks_attacker_squads`, [[ADR/0019-straty-armii-liczy-serwer|ADR 0019]]) przypisywał każdemu
wpisowi armii [rodzaj, liczba] pierwszy wolny oddział tego rodzaju, co przy dowolnym wyborze dawałoby straty
w oddziale, który nie walczył.

## Decyzja

- **Limity bez zmian:** oddziały epoki (3–8), miejsca w armii i utrzymanie, w grze i na serwerze (`begin_attack`).
- **Skład wybiera gracz:** po „Planuj” na ekranie celów (3 cele albo lista botów) otwiera się ekran Skład
  wyprawy (`ArmyPicker`). Lista ma wszystkie oddziały poza garnizonem Dworu i zwiadem (rodzaj i liczba), po
  6 na stronie. Dotknięcie zaznacza albo odznacza oddział. Zaznaczenie ponad limit nie przechodzi i daje
  komunikat „Limit epoki / Limit armii / Brak żywności: odznacz inny oddział”. Licznik pokazuje oddziały,
  jednostki i żywność względem limitów. „Dalej” bez zaznaczonego oddziału nic nie robi. Po „Dalej” otwiera się
  plan (bot), a w PvP dopiero wtedy rusza start ataku na serwerze (`start_attack`) z wybraną armią.
- **Domyślny skład i pamięć:** wybór zostaje w zapisie gry (`attack.squads`: `chosen`, `offered`). Za pierwszym
  razem (i gdy z wyboru nic nie zostało) zaznaczone są kolejne oddziały, póki mieszczą się w limitach. Oddział
  z wyboru, którego nie ma albo stoi w garnizonie, wypada; oddział, którego gracz jeszcze nie widział na ekranie,
  dochodzi sam, jeśli się mieści (`AttackPick.resolve`).
- **Te same oddziały w grze i na serwerze:** skład jest w kolejności zamku, a z oddziałów tego samego rodzaju
  i tej samej liczby idą najwcześniejsze (`AttackPick.canonical`). Serwer przypisuje wpis armii najpierw
  pierwszemu wolnemu oddziałowi tego rodzaju i tej samej liczby, a bez takiego pierwszemu wolnemu oddziałowi
  rodzaju (migracja `20261203120000_attack_squad_choice.sql`).
- Bez flagi w panelu admina i bez zmiany symulacji (`sim_version` bez zmian).

## Rozważane opcje

- **Gracz wybiera skład w limitach** (wybrana): naprawia oba zgłoszenia bez zmiany balansu.
- **Automat wybiera lepiej** (np. machiny najpierw): odrzucona, gracz dalej nie decyduje.
- **Cała armia bez limitu epoki, tylko limit miejsc i utrzymania:** omawiana w grillowaniu i odrzucona przez
  właścicielkę; limity zostają, gracz wybiera, kogo wysyła.
- **Wybór na ekranie planu:** odrzucona, bo w PvP armia jest ustalona już przy starcie ataku na serwerze
  (`start_attack`), więc wybór musi być przed nim.
- **Id oddziałów w armii wysyłanej na serwer:** odrzucona, zmienia format armii w `begin_attack`, weryfikatorze
  i powtórkach; kanoniczny wybór z dopasowaniem po liczbie daje to samo bez zmiany formatu.

## Konsekwencje

- Migracja musi trafić na projekt przed klientem z tą wersją. Bez niej serwer przypisuje wpis pierwszemu
  oddziałowi rodzaju i przy pominiętym oddziale tego rodzaju straty mogą trafić do złego oddziału.
- Ekran planu dalej mieści najwyżej 8 kafelków oddziałów (limit epoki VI), bez zmian.
- Zapis gry ma nowy klucz `attack.squads`; stary zapis bez niego daje skład domyślny.

## Dotknięte notatki

- [[Manewry i zadania]]: kto idzie do ataku i skąd ten wybór.
- [[Interfejs]]: ekran Skład wyprawy przed planowaniem ataku.
- [[Otwarte pytania]]: wpis w „Ustalone”.
