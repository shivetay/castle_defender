# ADR 0134: Gwardzista z partyzaną to ciężka piechota z drzewcem i następca Pikiniera, a kirys i partyzana są nowymi towarami

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #962

## Kontekst

Epoka V dostaje ciężką jednostkę z notatki [[Jednostki]]: Gwardzistę z partyzaną z Dworu drużyny (A57 Gwardia,
wymaga A49 i A24), HP 150, atak 24, zasięg 2, szybkość 2, „kirys, osłania muszkieterów przed konnicą”. Kirys ma robić
Płatnerz z żelaza, a partyzanę Kuźnia. Dwór drużyny ma już Pikiniera (ciężka epoki IV z piką, ×2 przeciw konnicy,
łamie szarżę). Muszkietera jeszcze nie ma w grze.

## Decyzja

- **Partyzana to drzewce:** Gwardzista jest w `UnitTypes.ANTI_CAVALRY` (×2 przeciw konnicy, z przewagą ciężkiej
  piechoty). Bez nowej mechaniki osłaniania strzelców; „osłania przed konnicą” znaczy tu tyle, że stoi z przodu i bije
  konnicę. Szarży nie łamie (`BattleConfig.CHARGE_STOPPERS` zostaje z samym Pikinierem).
- **Statystyki z notatki** (TYMCZASOWE): klasa ciężka, HP 150, atak 24, zasięg 2, szybkość 2.
- **Ewolucja:** Pikinier → Gwardzista od A57 (`UnitTypes.EVOLUTIONS`). Pikinier zostaje do szkolenia
  ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]), Gwardzista stoi zaraz za nim w Dworze drużyny.
- **Dwa nowe towary od poziomu 21 (V.1):** kirys (`CUIRASS` = 38) z Płatnerza z 3 żelaza i 1 skóry, partyzana
  (`PARTISAN` = 39) z Kuźni z 2 żelaza i 4 drewna; po 18–22 na godzinę na V.1–V.5. Razem 5 żelaza na Gwardzistę.
  Bez złota ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]). Towary i przepisy stoją na końcu list, bo zapis
  indeksuje je pozycją. TYMCZASOWE.
- **Koszt** (TYMCZASOWE): 20 żywności, kirys i partyzana. Utrzymanie 1 Ży/h, udźwig 5, szkolenie 80 s (najdłużej
  wśród piechoty, liczba dobrana w implementacji), ludzie na miejsce jak ciężka piechota.
- **Rysunek:** ikona jednostki z partyzaną i kirysem z fioletem epoki V (`Palette.AGE_V_ACCENT`), ikony kirysu
  i partyzany w zbrojowni.
- **Serwer:** migracja `20270113100000_guardsman.sql` zna 41 rodzajów jednostek (epoka V, A57, Dwór drużyny, towary,
  udźwig, utrzymanie, czas, siła obrony 27, w garnizonie 30) i 40 towarów (przepisy, wejścia, zapas, plan, bilans,
  drewno partyzany w zużyciu surowców). Zapis starszego klienta z 38 towarami dalej przechodzi. Drzewce liczy ten sam
  kod GDScript, więc wydanie dostaje nowy `sim_version`.

## Rozważane opcje

- **Drzewce bez nowej mechaniki** (wybrana): opis jednostki zgadza się z grą, zero nowej logiki bitwy.
- **Aura osłony strzelców przed szarżą:** odrzucona na teraz. Nowa mechanika bez Muszkietera, którego miałaby osłaniać.
- **Łamie szarżę jak Pikinier:** odrzucona na teraz. Pikinier traciłby swoją rolę; do decyzji w balansie epoki V.
- **Kirys i partyzana z istniejących towarów** (napierśnik, pika): odrzucona. Notatka wprost podaje kirys z Płatnerza,
  a epoka V potrzebuje własnego popytu na żelazo (Odlewnia, #960).
- **Bez ewolucji:** odrzucona. Kolejny kafelek ciężkiej piechoty bez związku na liście Dworu drużyny.

## Konsekwencje

- Serwer potrzebuje migracji przed klientem z #962: nowy klient zapisuje 40 towarów, a serwer bez migracji odrzuci
  zapis (`bad_goods`). Starszy klient nie zna jednostki 40 ani towarów 38–39, więc jego zapisy przechodzą.
- Gwardzista to najdroższa w żelazo jednostka gry; tempo kirysów i partyzan do sprawdzenia w balansie epoki V.
- Gdy przyjdzie Muszkieter, osłonę strzelców można wrócić jako osobną decyzję.

## Dotknięte notatki

- [[Jednostki]]: Gwardzista w grze, następca Pikiniera.
- [[Klasy jednostek i produkcja]]: kirys z Płatnerza i partyzana z Kuźni od V.1.
- [[Drzewko technologiczne]]: A57 odblokowuje Gwardzistę.
- [[ADR/README|ADR]]: wiersz 0134.
