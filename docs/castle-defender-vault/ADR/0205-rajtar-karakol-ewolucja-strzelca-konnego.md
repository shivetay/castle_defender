# ADR 0205: Rajtar to ewolucja Strzelca konnego i jeździ karakolem

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #965 (Dragon #1255 idzie osobno)

## Kontekst

[[Jednostki]] podają Rajtara z epoki V: konnica, HP 130, atak 20, zasięg 2, szybkość 5, „strzela z pistoletów
i odjeżdża”, A27, Masztalnia. [[Drzewko technologiczne]] ma A27 Pistolet kołowy (epoka V, wymaga A15), który daje
Rajtara i Dragona. W grze nie było towaru „pistolet”. Harcownik ([[ADR/0113-kwatera-w-donzonie-harcownik-trzech-lig|ADR 0113]]) odskakuje
dopiero przed wrogiem do zwarcia, a Strzelec konny ([[ADR/0198-strzelec-konny-strzal-w-ruchu|ADR 0198]]) strzela
w biegu. Zasięg 2 to w symulacji walka wręcz (`RANGED_MIN_RANGE` = 3).

## Decyzja

- **Jednostka:** Rajtar (`UnitTypes.Unit.REITER`, jednostka 54), klasa szybka, epoka V, po A27, szkolony w Stajni
  (Masztalni). HP 130, atak 20, zasięg 2, szybkość 5.
- **Karakol:** po każdym strzale w jednostkę Rajtar odjeżdża o `SKIRMISH_JUMP_CELLS` (2) kratki od celu, tą samą
  drogą odskoku co Harcownik, i nie walczy, aż dojedzie albo minie `CARACOLE_RIDE_TICKS` (2 s). Potem wraca jak
  zwykła konnica. W ataku i w obronie, ale nie ze stanowiska na murze. Strzał rysuje się jak kula z broni palnej.
  Zasięg 2, więc drzewce dalej biją go ×2.
- **Proch:** Rajtar jest w `WET_POWDER_UNITS`: w zalanej fosie z mokrym prochem bije kolbą (50%).
- **Ewolucja:** Strzelec konny → Rajtar (`UnitTypes.EVOLUTIONS`, decyzja właścicielki). Strzelca konnego da się dalej
  szkolić ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]).
- **Nowy towar Pistolet** (`GoodsConfig.Good.PISTOL`, towar 47): Puszkarz od poziomu 21 robi go z 2 żelaza i drewna.
  Dragon użyje go później.
- **Koszt:** 22 żywności, koń, siodło, 2 pistolety, 10 kul i 2 prochu. Utrzymanie 4/h i udźwig 10 jak konnica.
  Szkolenie 100 s. Liczby TYMCZASOWE.
- **A27 Pistolet kołowy:** epoka V, wymaga A15, opis „jednostka Rajtar: strzał i odjazd (Dragon wkrótce)”.
- **Wersja symulacji:** pierwsza z Rajtarem to 0.29.0 (`REITER_SIM_VERSION = 2900`, jak Husarz). Serwer odrzuca atak
  z jednostką 54 z wcześniejszej wersji (`unsupported_version`).

## Rozważane opcje

- **Karakol po każdym strzale** (wybrana): oddaje „strzela i odjeżdża” i odróżnia Rajtara od Harcownika.
- **Odskok jak Harcownik:** odrzucona. Mało nowego kodu, ale w bitwie Rajtar byłby drugim Harcownikiem.
- **Zwykła konnica z zasięgiem 2:** odrzucona. Notatka mówi o odjeździe.
- **Muszkiet zamiast pistoletu:** odrzucona. Nazwa w kosztach nie pasowałaby, a Dragon i tak potrzebuje pistoletu.
- **Osobny kafelek zamiast ewolucji:** odrzucona przez właścicielkę.

## Konsekwencje

- Gra: nowa jednostka w Stajni od epoki V po A27, w miejscu Strzelca konnego. Wiki dostaje hasło „Karakol”.
- Kod: jednostka 54 i towar 47 na końcu tablic, więc rosną tablice jednostek i towarów w kliencie i na serwerze
  (`GOODS_COUNT` = 48, zapis z 47 towarami dalej przechodzi). Migracja `*_reiter.sql`, test pgTAP `reiter_test.sql`.
  Symulacja się zmienia, więc trzeba nowego packa weryfikacji.
- Bezpieczeństwo: serwer sprawdza epokę zamku i A15 przy badaniu A27, epokę, A27, Stajnię i towary przy szkoleniu,
  wersję symulacji przy ataku i tempo Puszkarza przy pistoletach. Nowych danych gracza nie ma.
- Dalej: Dragon (#1255) na tej samej A27 i pistolecie.

## Dotknięte notatki

- [[Jednostki]]: wiersz Rajtara opisuje karakol, ewolucję i koszt.
- [[Klasy jednostek i produkcja]]: zasada dla Rajtara i pistolet u Puszkarza.
- [[Drzewko technologiczne]]: A27 linkuje do ADR.
