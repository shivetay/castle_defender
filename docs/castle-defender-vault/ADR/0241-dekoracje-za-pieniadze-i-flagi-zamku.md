# ADR 0241: Dekoracje za pieniądze: chorągwie, ozdoby i flagi zamku, jeden produkt na rodzaj

- **Status:** przyjęty
- **Data:** 2026-12-24
- **Issue:** #1069

## Kontekst

Targ sprzedaje za złoto 10 zestawów portretu i 3 ozdoby ([[ADR/0159-sklep-kosmetyki-za-zloto|ADR 0159]]), a za pieniądze paczki
złota i władców ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]], [[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]]).
Właścicielka chce płatnych dekoracji w trzech rodzajach. Grupa w sklepie mieści 3 żywe oferty, więc kilkadziesiąt
elementów wymagałoby kilkudziesięciu grup zakładanych ręcznie.

## Decyzja

**1. Rodzaje.** Chorągwie (za portretem, `portrait_set` 20–45), ozdoby pod portretem (`portrait_ornament` 7–32) i nowy rodzaj:
flagi zamku (`castle_flag` 0–220), czyli 20 wzorów, 195 państw i 6 flag wikingów. Lista państw to członkowie ONZ oraz obserwatorzy: Watykan
i Palestyna.

W każdym rodzaju 6 elementów to zestaw wikingów. Jego chorągwie są okrągłymi tarczami z malowanym polem i godłem; tarcze
Jarla i Konunga dalej są tylko z władcami.

**2. Flaga zamku** stoi na Dworze obok proporca ligi, który się nie zmienia. Nie ma domyślnej: bez wyboru zamek jej nie ma.

**3. Sprzedaż za prawdziwe pieniądze**, raz na konto i na stałe. Dotychczasowe 13 elementów zostaje za złoto. Zestawów
ligowych i tytułów dalej się nie sprzedaje.

**4. Ceny:** chorągiew 9,99 zł, flaga zamku 7,99 zł, ozdoba 4,99 zł. Każdy rodzaj to jeden produkt Google Play (`deco_banner`,
`deco_flag`, `deco_ornament`), zużywany po przyznaniu. Który element gracz kupił, pamięta zgoda serwera sprzed zapłaty.

**5. Targ** pokazuje wszystkie elementy na sprzedaż sam, bez ofert i grup. Zakładka „Dekoracje” ma podzakładki „Chorągwie”,
„Ozdoby” i „Flagi zamku”: duży podgląd z ceną po lewej, siatka po prawej.

**6. Panel admina** ma przełącznik sprzedaży na każdy element. Wyłączenie nic nie odbiera posiadaczom ani temu, kto ma już
zgodę na zakup.

**7. Zwrot** w Google zabiera kupiony element, a ten od admina zostaje. Zwroty liczą się do blokady z ADR 0167.

## Rozważane opcje

- **Jeden produkt na rodzaj** (wybrana): 3 produkty w Play Console i nowy element bez zmian w Play. Cena jest wspólna dla
  rodzaju, a przy płatności w toku kolejny element tego rodzaju czeka.
- **Produkt na element**: osobne ceny, ale 273 produkty do założenia i utrzymania.
- **Oferty w grupach sklepu**: działa dziś, ale wymaga kilkudziesięciu grup.
- **Dachy albo mury jako trzeci rodzaj**: więcej pracy w rysunkach każdego budynku i epoki; zostaje na później.

## Konsekwencje

- Serwer: `on_sale` w `cosmetic_items`, `purchase_start_decoration`, klucz `decorations` w katalogu zakupów, miejsce
  `castle_flag` w pokazie. Starsza gra pomija nieznane klucze i id.
- Panel admina i eksport obrazków dostają nowe elementy.
- Dane gracza: kupiony element przy zakupie i wybrana flaga, bez danych osobowych.
- Bez wpływu na symulację bitwy i statystyki.
- Przed włączeniem właścicielka zakłada trzy produkty w Play Console. Gra pokazuje rodzaj dopiero, gdy Google zna jego cenę.
- Zmiana nazwy albo flagi państwa to zmiana w kodzie i migracja z nazwą.

## Dotknięte notatki

- [[Ekonomia i złoto]]: ceny dekoracji za pieniądze.
- [[Roadmapa do 1.0]]: nowe dekoracje w wierszu Kosmetyka.
- [[Otwarte pytania]]: wpis w „Ustalone”.
