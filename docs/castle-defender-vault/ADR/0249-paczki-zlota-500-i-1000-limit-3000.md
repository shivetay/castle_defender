# ADR 0249: Paczki złota 50, 500 i 1000 oraz limit 3000 złota na sezon

- **Status:** przyjęty
- **Data:** 2026-12-28
- **Issue:** #1204

Zmienia [[ADR/0167-platnosci-serwer-zgoda-limity-retencja|ADR 0167]]: pkt 2 (tylko limit sezonu) i pkt 8 (produkty).
Reszta ADR 0167 obowiązuje.

## Kontekst

Paczki 50, 150 i 400 złota miały tymczasowe ceny 4,99, 12,99 i 29,99 zł
([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]). W Google Play istniał tylko produkt `gold_50`,
a w Polsce kosztował 6,09 zł, bo Play Console dolicza VAT do wpisanej kwoty. Przy limicie 1000 złota na sezon paczki 1000
nie dałoby się kupić po żadnym innym zakupie złota.

## Decyzja

1. **Paczki złota:**

   | Paczka | Złoto | Produkt Google Play | Cena w Polsce |
   |---|---|---|---|
   | Garść złota | 50 | `gold_50` | 4,99 zł |
   | Sakwa złota | 500 | `gold_500` | 12,99 zł |
   | Kufer złota | 1000 | `gold_1000` | 29,99 zł |

   Produktów `gold_150` i `gold_400` nie zakładamy.
2. **Limit sezonu: 3000 kupionego złota** (było 1000). Limit tygodnia zostaje: 6 razy na paczkę.
3. **Dekoracje** są w Google Play w cenach z [[ADR/0241-dekoracje-za-pieniadze-i-flagi-zamku|ADR 0241]].
4. **Władców za pieniądze** na razie nie sprzedajemy.

## Rozważane opcje

- **500 i 1000 złota w dotychczasowych cenach** (wybrana): decyzja właścicielki, więcej złota za te same pieniądze.
- **150 i 400 złota**: dotychczasowe paczki, zastąpione.
- **Limit sezonu 1000**: odrzucony; każdy wcześniejszy zakup złota blokowałby paczkę 1000.

## Konsekwencje

- Oferty i limit zmieniono 28.12.2026 w danych na produkcji, a produkty założono w Play Console. Kod i migracje się nie
  zmieniają: baza zbudowana z migracji (testy pgTAP, projekt testowy) startuje ze starymi paczkami i limitem 1000.
- Dwie paczki po 500 złota kosztują 25,98 zł, czyli mniej niż jedna 1000. Cenę można zmienić w Play Console bez wydania gry.
- Cały limit sezonu da się kupić w jednym tygodniu (6 × 500 złota).
- W Play Console wpisuje się kwotę bez VAT, a potem sprawdza cenę dla Polski.
- Flaga `purchases` zostaje wyłączona do domknięcia #1204, najwcześniej do startu Sezonu 1
  ([[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]]).

## Dotknięte notatki

- [[Ekonomia i złoto]]: paczki, ceny i limit sezonu.
- [[Otwarte pytania]]: wpis w „Ustalone”.
