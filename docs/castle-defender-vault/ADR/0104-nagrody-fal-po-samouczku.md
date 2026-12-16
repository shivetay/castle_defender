# ADR 0104: Nagrody za fale Oblężenia po samouczku

- **Status:** przyjęty
- **Data:** 2026-12-06
- **Issue:** #843

## Kontekst

Po samouczku fale Oblężenia idą bez końca ([[ADR/0103-nieskonczone-fale-oblezenia|ADR 0103]]), ale nie dają
nagrody, a polegli obrońcy znikają. Właścicielka chce nagrody: zasoby i surowce do produkcji.

Fakty z kodu:

- Serwer odrzuca zapis zamku, w którym zapasy albo towary rosną szybciej niż produkcja (`economy_too_fast`,
  `goods_too_fast`), więc nagroda musi przyjść z serwera, jak w falach samouczka (`castle_loot_pending`).
- Dziś kolejka nagród zna tylko 4 surowce. Towary nie miały drogi z serwera do zamku.
- [[ADR/0024-fale-pve-limit-ekonomiczny|ADR 0024]] przyjął fale bez weryfikacji wyniku, bo nagrody są jednorazowe
  i mają górną granicę. W punkcie 5 każe przejść na workera, gdy suma nagród przekroczy 2× obecną. Przy falach bez
  końca suma nie ma granicy.
- Numer fali przysyła telefon, a `begin_wave` przyjmuje każdą falę od postępu serwera w górę. Przebiegi fal znikają
  po 30 dniach ([[ADR/0039-retencja-danych-atakow|ADR 0039]]).

## Decyzja

- Fala po samouczku daje Drewno, Kamień i Żywność: za każdego wroga 10 / 6 / 10, razy numer epoki wroga (I = 1).
  Bez złota, więc doktryna i perk władcy jej nie zmieniają.
- Daje też towary do produkcji: po 1 sztuce na każdych 5 wrogów z każdego towaru epoki wroga. Epoki I i II:
  Surowe skóry, Kość, Ścięgna, Pióra, Len. Epoki III i IV: Len, Surowe skóry, Węgiel drzewny, Żelazo.
- Nadmiar ponad magazyn i ponad zbrojownię (1000) przepada, jak przy łupie.
- Nagrodę liczy serwer ze swojego licznika: kolejna nagradzana fala to 5 + liczba nagrodzonych fal po samouczku,
  nie wyżej niż numer fali z telefonu. Licznik leży w `private.pve_endless_progress` (nie znika z retencją).
- Najwyżej 5 nagrodzonych fal po samouczku w ostatnich 24 h (zegar serwera). Szósta nie startuje na serwerze
  (`wave_daily_limit`) i idzie bez nagrody.
- Wygrana fala po samouczku najwcześniej 30 s po starcie. Telefon czeka z wysłaniem wyniku, gdy bitwa była krótsza.
- Bez sieci fala nie daje nagrody, jak w samouczku.
- Towary czekają w `castle_loot_pending.goods`, wchodzą do zbrojowni przy zapisie zamku (po kontroli
  `goods_too_fast`), a telefon dolicza je z `castles.goods_applied`.
- Wszystkie liczby są TYMCZASOWE, do balansu.

## Rozważane opcje

- **Limit dzienny i licznik serwera** (wybrana): oszust bez bitwy dostaje tyle, co uczciwy gracz grający
  codziennie. Bez workera, bez snapshotu armii i bez czekania na weryfikację.
- **Weryfikacja przez workera** (wariant twardy z ADR 0024): pewna, ale to osobny duży etap. Zostaje na później.
- **Nagroda z numeru fali z telefonu**: odrzucona. Oszust wysyła falę 9999 i od razu bierze najwyższą nagrodę.
- **Numer z telefonu z zapasem 10 fal**: odrzucona. Oszust i tak szybciej dochodzi do pułapu, a uczciwy gracz
  po dłuższej grze bez sieci by się blokował.

## Konsekwencje

- Ten ADR zastępuje punkt 5 ADR 0024 dla fal po samouczku: zamiast workera jest limit dzienny i licznik serwera.
  Fale samouczka działają jak dotąd.
- Zysk z oszustwa: najwyżej 5 nagród na dobę, z fal w kolejności licznika. Największa nagroda (80 wrogów epoki IV)
  to 3200 / 1920 / 3200 i po 16 towarów.
- Gracz, który grał bez sieci albo ponad limit, ma licznik niżej niż numer fali i dostaje nagrody z niższych fal.
- Migracja `20261212110000_pve_endless_rewards.sql`: nowe kolumny, tabela licznika, nowy typ wyniku `end_wave`.
  Na projekt w chmurze trzeba ją wgrać razem z Edge Function `pve_wave`; starszy klient dalej działa (pola są opcjonalne).
- Dalej: ticket na weryfikację fal przez workera, gdy limit dzienny przestanie wystarczać.

## Uzupełnienie (2026-12-16, #1156)

- Limit to kroczące 24 h, a nie doba kalendarzowa: każda nagroda wraca 24 h po swojej wygranej.
- Gracz widzi limit w oknie Oblężenia („Nagrody fal: 3/5”, po wyczerpaniu czas do następnej nagrody). Stan, limit i czas
  daje serwer (`public.wave_rewards_status`, migracja `20270225110000_wave_rewards_status.sql`), a egzekwują go dalej tylko
  `begin_wave` i `end_wave`. `daily_limit` null znaczy „bez limitu” i chowa licznik, więc zmiana limitu nie wymaga nowego APK.
  Liczba stoi w trzech funkcjach (`begin_wave`, `end_wave`, `wave_rewards_status`) i zmienia się we wszystkich naraz.
- Gracz dostał odczyt własnych wierszy `pve_wave_runs` (RLS), tylko kolumn `player_id`, `reward_wave` i `finished_at`.
- Zamki-boty pozostają źródłem do farmienia bez limitu dobowego (decyzja właścicielki). Limit dotyczy tylko fal Oblężenia;
  jego zniesienie wymaga najpierw weryfikacji fal przez workera.

## Dotknięte notatki

- [[Serwer]]: fale PvE po samouczku z limitem dziennym i licznikiem serwera.
- [[Otwarte pytania]]: wpis w „Ustalone”.
