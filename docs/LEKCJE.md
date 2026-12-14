# Lekcje z błędów

Pętla uczenia się na błędach: każdy błąd, który przeszedł przez testy i review, zostawia tu strażnika i regułę.
Czytają ją agenci przed zmianą w obszarze z tabeli.

## Proces (przy każdym błędzie z produkcji, logów albo regresji)

W tym samym PR co poprawka:

1. **Początek.** Znajdź zmianę, która wprowadziła błąd (`git log -S`, `git tag --contains`), i zmiany, które go nasiliły.
   Gotowe, gdy podajesz commit i pierwsze wydanie z błędem.
2. **Dlaczego przeszło.** Nazwij brakujący test albo niesprawdzone założenie, nie osobę ani „przeoczenie”.
3. **Strażnik.** Test, który bez poprawki pada. Gdy nie da się go tak uruchomić, napisz to we wpisie i podaj,
   czym potwierdzono błąd.
4. **Reguła.** Jedno sprawdzalne zdanie w tabeli niżej. Gdy istnieje podobne, popraw je zamiast dodawać drugie.
5. **Wpis** na końcu pliku: objaw, początek, dlaczego przeszło, strażnik.

## Zanim zmienisz

| Obszar | Reguła | Wpis |
|---|---|---|
| Limit serwera liczony z zapisów (towary, surowce, czas, kredyt) | Test robi ciąg zapisów: co najmniej dwa, z krótką przerwą i kredytem po poprzednim, nie tylko jeden od zera | L1 |
| Produkcja w grze (nowy przepis, drugie wejście, skupienie, kolejność w `RECIPES`) | Przejdź przez `goods_plan`, `goods_balance`, `consumption_max` i `focus_need`: co serwer zakłada o tym, czego użył telefon? Sprawdź skrajne wybory gracza (waga 0 i 4, brak jednego wejścia). Potem przegeneruj `goods_replay_test.sql` (`tools/make_goods_replay.gd`); nie obejmuje `consumption_max`, bo bilans surowców ma osobne testy | L1 |
| Tolerancja i kredyt | Tolerancja jest na opóźnienia gracza. Własne przypuszczenie serwera (np. z czego powstał towar) nie może jej zużywać | L1 |

## Wpisy

### L1: uczciwy zapis odrzucany jako `goods_too_fast` (14.12.2026, #1061)

- **Objaw:** zamek z Cięciwiarzem i lnem dostawał 422 co kilka sekund przez kilka minut.
- **Początek:** kontrola zużycia z #506 (30.11.2026, od 0.12.0): cięciwy szły najpierw na ścięgna, razem z tolerancją.
  Tak samo strzały od Strzałmistrza 11. Skupienie produkcji (#981, od 0.15.0) błędu nie wprowadziło, ale pozwala
  skierować całego Cięciwiarza na len (2× tempo z lnu, zero ścięgien), więc ułatwia w niego trafić. Zgłoszony zamek
  miał równe wagi.
- **Dlaczego przeszło:** testy pgTAP sprawdzały pojedynczy zapis z zerowym kredytem. Żaden nie robił drugiego zapisu
  po tym, jak serwer przypisał cykle ścięgnom. #981 nie dodał testu z dwoma wejściami jednego towaru.
- **Strażnik:** `supabase/tests/database/goods_recipe_share_test.sql`. Przed poprawką testów nie puszczono; błąd
  potwierdzono wywołaniem starej funkcji na danych z logów (tylko odczyt). ADR 0156.
  Drugi strażnik (#1065): `supabase/tests/database/goods_replay_test.sql`, ciągi zapisów z produkcji gry
  (`tests/goods_replay.gd`). Bez migracji `20270208100000_goods_recipe_share.sql` pada w 6 zamkach.
