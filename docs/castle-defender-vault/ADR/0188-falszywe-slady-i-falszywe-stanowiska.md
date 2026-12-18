# ADR 0188: Fałszywe ślady (S4) i Fałszywe stanowiska (S6): zwiad wroga widzi nieprawdę

- **Status:** przyjęty
- **Data:** 2026-12-18
- **Issue:** #448 (#103)

## Kontekst

Plan drzewka ma S4 „zwiad wroga widzi 1 Twój oddział w złym miejscu” i S6 „budynek Fałszywe stanowiska (atrapy)”,
ale gra ich nie znała. Raport zwiadu składa serwer (`private.scout_intel`) z zapisu zamku, więc tylko on może
pokazać wrogowi nieprawdę i tylko on może jej nie zdradzić. Ustalenia z właścicielką: 18.12.2026 w
[#448](https://github.com/shivetay/castle_defender/issues/448#issuecomment-7838080998).

## Decyzja

1. **Technologie:** S4 w epoce II (po S2), S6 w epoce III (po S4). Zwykłe, bez ★ i bez poziomów; koszt i czas z miejsca
   w drzewku ([[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]]).
2. **Fałszywy ślad (S4):** gracz na ekranie Obrona wybiera oddział i przyciskiem Ślad wskazuje kratkę. Raport pokazuje
   ten oddział tylko tam (gdy kratka jest w obszarze), a prawdziwe miejsce i trasę patrolu ukrywa. W bitwie oddział stoi
   tam, gdzie go postawiono. Jeden ślad na zamek, za darmo, zmienialny; zasady miejsca jak dla posterunku tej klasy.
3. **Fałszywe stanowisko (S6):** budynek 2×2 od epoki III (poziom 11), najwyżej 2 na zamek, bez ulepszeń, za pół kosztu
   Baszty III.1 i bez złota. Raport i atakujący widzą Basztę na poziomie najwyższej gotowej baszty zamku (bez baszty:
   III.1). Właściciel widzi drewnianą makietę.
4. **Fałszywe pułapki:** każda gotowa makieta daje 2 darmowe ponad limit pułapek, tylko odblokowane rodzaje i te same
   zasady miejsca. Zwiad widzi je jak prawdziwe, w bitwie nie działają.
5. **Bitwa:** makieta jest celem jak baszta, nie strzela, nie ma załogi i ma 20% wytrzymałości baszty. Liczby z punktów
   3–5 są tymczasowe.
6. **Raport nie zdradza fałszu:** nie ma w nim żadnego znacznika. Pułapki idą po kratkach, a oddział ze śladem na swoim
   miejscu w kolejności id, żeby kolejność też nic nie mówiła. Pilnuje tego test pgTAP, który porównuje raport z raportem
   zamku z prawdziwą basztą i pułapką.
7. **Prawdziwy poziom budynku w raporcie:** serwer przycinał go do 5; teraz raport ma poziom 0–25.

## Rozważane opcje

- **Ślad i atrapy w danych zamku, składane przez serwer** (wybrana): obca osoba nie czyta cudzego zamku ani obrony, więc
  fałsz widać dopiero po zatwierdzeniu planu ataku.
- **Losowe przesunięcie oddziału przez serwer**: odrzucone, bo gracz nie ma wtedy żadnej decyzji.
- **Makieta jako zwykła baszta ze znacznikiem**: odrzucona, bo każde miejsce w kodzie liczące baszty (strzelanie, załoga,
  siła obrony) musiałoby o znaczniku pamiętać.
- **Fałszywe pułapki w zwykłym limicie**: odrzucone, bo zabierałyby miejsce prawdziwym i nikt by ich nie stawiał.

## Konsekwencje

- **Gra:** raport zwiadu przestaje być pewny od epoki II. Obrońca może ściągnąć atak na słaby cel.
- **Kod:** `Kind.DECOY_TOWER` (56), `DefensePlan.trace_*` i `decoy_traps`, `BuildGrid.decoy_level` (widok atakującego).
- **Serwer:** migracja `20270308100000_false_positions.sql`; sprawdza technologie, epokę, limity, koszt i miejsca. Musi
  wejść przed wydaniem gry, bo bez niej serwer odrzuca S4, S6 i makietę.
- **Znane ograniczenie:** po zatwierdzeniu planu klient atakującego dostaje pełny zamek do symulacji, więc przerobiony
  klient rozpozna makietę w trakcie bitwy. Planu nie da się już wtedy zmienić.
- **Dane graczy:** dwa nowe pola w obronie zamku (`trace`, `decoy_traps`), bez danych osobowych; kasują się z zamkiem.
- **Bitwa:** nowy `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]); pack weryfikacji przed APK.

## Dotknięte notatki

- [[Budynki/Zwiad i kontrwywiad]], [[Budynki/Obrona]], [[Drzewko technologiczne]]: działanie S4 i S6.
- [[Otwarte pytania]]: wpis w „Ustalone”.
