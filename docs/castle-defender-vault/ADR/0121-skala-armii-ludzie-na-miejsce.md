# ADR 0121: Skala armii: jedno miejsce w oddziale to kilku ludzi według klasy

- **Status:** przyjęty
- **Data:** 2026-12-08
- **Issue:** #862 (i duplikat #792)

## Kontekst

Oddział ma do 10 jednostek jednego rodzaju (`RecruitmentConfig.SQUAD_SIZE`), a gra pokazywała wszędzie liczbę
jednostek: „Wojsko 12/12”, „Armia: 30/40”, „polegli: 3”, „Wyszkol 6 żołnierzy”. Właścicielka chce, żeby armia
wyglądała na większą: kwadrat oddziału ma oznaczać grupę ludzi, ale bez dorysowywania nowych sylwetek na mapie
i odznak w bitwie (liczbę przy odznace właścicielka kazała potem usunąć). Liczby jednostek trafiają też do serwera (armia w `public.castles`, polegli, weryfikacja
bitew), więc zmiana samej liczby jednostek w symulacji wymagałaby migracji zapisów, nowego balansu i nowego
`sim_version`. Prototyp z makietą ekranów i tabelą kosztów ustalono w grillu 08.12.2026.

## Decyzja

- Mnożnik działa na jedno miejsce w oddziale (`RecruitmentConfig.men_per_unit`). Ludzie na miejsce według klasy:
  strzelecka 20, lekka 15, ciężka 10, szybka 5, specjalna 2. Inżynierowie (Kopacz, Cieśla, Drabiniarz, Górnik) 2.
  Machiny i wozy (Taran, Kot, artyleria, działa, Wieża oblężnicza, Wóz taborowy, Wóz wojenny) liczą się
  w sztukach: 1 na miejsce. Pełny oddział Łuczników 10/10 to 200 ludzi, 5/10 to 100.
- To tylko prezentacja. Symulacja bitwy, miejsca, limit armii i garnizonu, zapis, sieć i weryfikacja liczą miejsca
  jak dotąd. HP i atak jednostki to siła całej grupy ludzi. Zapisy i powtórki PvP się nie zmieniają.
- Kwadrat oddziału (`7/10`) na liście wojska się nie zmienia, przy oddziale nie ma licznika ludzi. Odznaka oddziału
  w bitwie (atak i Oblężenie) traci liczbę żywych jednostek („10”, „7”), bo myliła z ludźmi; zostają ikona i paski
  morale i zdrowia (decyzja właścicielki po review, 08.12.2026).
- Przy szkoleniu jednostki opis pokazuje, ilu ludzi daje jedno szkolenie: „1 → 15 ludzi”, machiny „1 → 1 szt.”.
  Zamiast tego znika „w armii …” przy wybranej jednostce.
- Sumy „ile mam wojska” są w ludziach: tytuł Wojska („Wojsko 180 (12/12)”), stopka kolejki, okienko limitu
  („W armii … ludzi”, a pod spodem miejsca), Statystyki, licznik wyboru wyprawy, polegli i ranni po fali i ataku,
  dezerterzy z głodu, liczba wrogów fali Oblężenia i skład fali. Polegli liczą się według rodzaju oddziału.
  Liczniki oddziałów i fal („Fala 1 2/3”, limit oddziałów epoki) zostają w oddziałach.
- Cele samouczka liczą ludzi: „Wyszkol 90 żołnierzy” i „Wyszkol 150 żołnierzy”, a cele jednostek tak samo
  (60 i 150 Toporników, 80 i 120 Łuczników, 90 Oszczepników), czyli te same miejsca co wcześniej.
- Lekki rebalans kosztów z tej skali: koszt × (1 + (ludzi / 10 − 1) / 2), najmniej ×1 (tylko podwyżki). Dotyczy
  żywności za rekrutację, towarów i utrzymania. Strzelcy ×1,5, lekka piechota ×1,25, reszta bez zmian. Żywność
  zaokrąglona do całości, towary i utrzymanie w połowie w dół, ale nie do zera. Czas szkolenia bez zmian.
  Wynik: Topornik, Oszczepnik, Włócznik i Drab 13 Ży, Kmieć 6, Puklerznik 19; Łucznik i Strzelec z łukiem
  refleksyjnym 15 Ży i 30 strzał; Kusznik 23 Ży, 15 bełtów, 3 Ży/h; Hakownik 23 Ży, 15 kul, 3 prochu, 3 Ży/h.
- Serwer dostaje te same koszty i utrzymanie w migracji `20261229100000_army_scale.sql`.

## Rozważane opcje

- **Prezentacja z mnożnikiem według klasy** (wybrana): jedna tabela w kliencie, bez zmian symulacji i zapisów,
  a różne klasy dostają różną „gęstość” ludzi, jak chciała właścicielka.
- **Jeden mnożnik ×10 dla wszystkich**: prostszy, ale łucznicy, konnica i machiny liczyłyby się tak samo.
  Właścicielka odrzuciła go w drugiej rundzie grillu.
- **Prawdziwe ×N w symulacji**: 10× więcej obiektów w bitwie, migracja zapisów, nowy balans i nowy `sim_version`.
  Odrzucone, bo cel to wrażenie skali, nie inna bitwa.
- **Mnożnik na cały kwadrat zamiast na miejsce**: niezgodny z ticketem (5/10 → 50 ludzi), odrzucony.
- **Rebalans w obie strony** (konnica i specjalni tanieją): odrzucony, bo ich siła w bitwie się nie zmienia,
  więc tańsze stałyby się silniejsze.

## Konsekwencje

- Gra: większe liczby w UI, droższe strzelce i lekka piechota (żywność, strzały, bełty, kule, proch, utrzymanie
  Kusznika i Hakownika). Ciężka piechota, konnica, specjalni i machiny bez zmian.
- Kod: `RecruitmentConfig.men_per_unit`, `men`, `men_in`, `men_text`, `count_text`; `Recruitment.army_men`,
  `men_of`, `training_men`, `men_lost`, `men_returned`. Wartości poległych w `PendingFinish` i `VerifyWait` są
  od teraz w ludziach (tylko do okna wyniku). Kod logiki nigdy nie używa ludzi.
- Serwer: nowe wersje `private.unit_upkeep`, `private.unit_res_cost`, `private.unit_goods_cost`. Bez nowych danych
  o graczu i bez nowych uprawnień. Klient i serwer muszą znać te same koszty, więc migrację na projekt w chmurze
  wgrywa się razem z wydaniem klienta, za zgodą właścicielki, jak przy wcześniejszych zmianach kosztów jednostek.
- Raport zwiadu („wrócili 2/3”) liczy dalej wysłanych zwiadowców w miejscach, bo gracz wybiera ich w miejscach.
- Wiki: hasło „Oddział i ludzie” w dziale Klasy.

## Dotknięte notatki

- [[Balans]]: koszty jednostek po rebalansie i skala ludzi na miejsce.
- [[Jednostki]]: skala oddziału.
- [[Interfejs]]: licznik ludzi w składzie wyprawy.
- [[Otwarte pytania]]: decyzja w „Ustalone”.
