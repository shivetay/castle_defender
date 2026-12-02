# ADR 0061: Jednostki specjalne tylko we właściwym kontekście

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #648 (powiązane: #653)

## Kontekst

`Recruitment.battle_squads()` dawało do ataku i obrony wszystkie oddziały z ludźmi, także Tropicieli
i Zwiadowców (zwiad), Wóz, Kopacza, Podpalacza i machiny. Ekrany Ataku i Obrony nie filtrowały ich
według roli. Na zamku z repro #653 dwóch Tropicieli zajmowało jedno z 3 miejsc w ataku epoki I
(`AttackPlan.MAX_SQUADS_BY_AGE`), więc oddział 5 toporników nie trafiał do planu. Serwer (`begin_attack`)
sprawdzał tylko, czy gracz ma te jednostki.

[[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]] mówi już, że Kot, Wieża i artyleria w obronie
nie walczą, a Cieśla, Drabiniarz i Górnik bronią się jak lekka piechota.

## Decyzja

- **Atak:** idą wszystkie oddziały poza garnizonem Dworu oprócz zwiadu: Tropiciela i Zwiadowcy
  (`UnitTypes.SCOUT_ONLY`, to samo co `ScoutConfig.SCOUT_UNITS`). Kopacz zostaje w ataku (zasypuje fosę).
- **Obrona** (ekran Obrona, fale PvE, obrona w ataku PvP i jej weryfikacja): nie bronią Tropiciel, Zwiadowca,
  Wóz, Kopacz, Podpalacz, Taran, Kot, Balista, Perriera, Mangonela, Trebusz i Wieża oblężnicza
  (`UnitTypes.NOT_IN_DEFENSE`). Nie stają na mapie, nie walczą i nie giną. Cieśla, Drabiniarz i Górnik bronią.
- Zadania obrony z zapisu dla oddziałów, które nie bronią (np. dawny Garnizon Dworu Tarana), znikają
  (`DefensePlan.prune`), żeby nie zatrzymywały oddziału w domu przy ataku.
- **Wojsko i rekrutacja** pokazują wszystkie jednostki jak dotąd.
- **Serwer:** start ataku z Tropicielem albo Zwiadowcą w armii to `bad_army`
  (wyzwalacz `attacks_reject_scouts`, migracja `20261202200000_scouts_not_in_attack.sql`).

## Rozważane opcje

- **Jedna lista reguł w `UnitTypes` (`in_attack`, `in_defense`) i filtry w `Recruitment`** (wybrana): jedno
  źródło dla UI, bitwy i weryfikatora, bez zmian w zapisie gry.
- **Filtry tylko na ekranach**: odrzucona, bo bitwa i weryfikator dalej liczyłyby ukryte oddziały.
- **Bez kontroli na serwerze**: odrzucona, bo zmieniony klient mógłby dalej wysyłać zwiad do ataku (klient nie jest zaufany).
- **Osobne pole wersji reguł w `attacks`**: niepotrzebne, bo bitwę PvP liczy pack `sim_version` ataku
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).

## Konsekwencje

- Skład obrony w bitwie zmienia przebieg bitew PvP, więc wchodzi z nową wersją gry i nowym packiem weryfikacji.
  Powtórki ataków sprzed tej wersji mogą się u obrońcy rozjechać, tak jak przy każdej zmianie symulacji.
- Migracja musi trafić na projekt przed klientem z tą wersją. Starszy klient, który wyśle zwiad do ataku,
  dostanie komunikat „Serwer nie przyjął tej armii”.
- Siła obrony do doboru PvP (`Strength`, `private.defense_strength`) się nie zmienia. Jeśli ma pomijać ukryte
  jednostki, to osobny ticket.
- #653 (wybór oddziałów do ataku ponad limit epoki) zostaje otwarte.

## Dotknięte notatki

- [[Jednostki]]: zasada widoczności jednostek specjalnych w ataku i obronie.
- [[Manewry i zadania]]: kto nie dostaje zadania obrony.
- [[Otwarte pytania]]: wpis w „Ustalone”.
