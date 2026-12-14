# ADR 0159: Sklep z kosmetyką za złoto: zestawy z postrzępionym dołem i ozdoby

- **Status:** przyjęty
- **Data:** 2026-12-14
- **Issue:** #1069

## Kontekst

Kosmetyka v1 ma dziś dwa źródła zestawów i ozdób. Zestawy portretu zdobywa się w lidze
([[ADR/0157-kosmetyka-proporzec-ligi-i-zestawy-portretu|ADR 0157]], zestawy 0–5, PR #1071), a ozdoby pod portretem
nie daje liga, tylko nadanie przez admina (#1068) i sklep ([[ADR/0158-wyglad-wladcy-ozdoby-i-katalog-kosmetyki|ADR 0158]]).
Sklep w Targu ma już oferty za złoto z gry: generał kupowany jako nowy typ oferty, kupno przez `claim_offer` na serwerze,
cena z panelu admina, a złoto liczy `ruler_gold_left` ([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]]).
Zakupy za prawdziwe pieniądze wymagają Google Play Billing (#888, [[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]])
i nie są jeszcze zbudowane. Na `main` nie ma sklepu z kosmetyką ani katalogu `cosmetic_items` (ADR 0158, pkt 7).

Druga runda ustaleń #1069 (14.12.2026) zamknęła, co trafia do sklepu, skąd biorą się kształty i jak działa zakup.

## Decyzja

1. **Zakres.** Teraz sprzedaje się tylko za złoto z gry. Sprzedaż za gotówkę to osobny ticket po #888 (Google Play Billing).
2. **Co w sklepie.** 10 zestawów portretu z postrzępionym dołem tarczy (5 kształtów w 2 wariantach barw, id 6–15) i 3 ozdoby pod portretem (rogi, flagi, trąby).
   W katalogu `cosmetic_items` mają sposób zdobycia `shop` i `admin` (admin może je też nadać, #1068). Zestawy idą do podkategorii „Sklepowe”, ozdoby do kategorii
   „Ozdoby pod portretem”. Zestawy ligowe (id 0–5) zostają bez zmian i nie są na sprzedaż.
   Wycięcie liczone od dołu tarczy, jako ułamek jej wysokości:
   - **Jaskółczy ogon:** jedno wcięcie na środku, 0,24.
   - **Trzy szpice:** trzy równe zęby, 0,20.
   - **Drobne zęby:** sześć zębów, 0,09.
   - **Rozdarta płachta:** 13 nierównych strzępów: 0,04; 0,14; 0,08; 0,22; 0,12; 0,02; 0,18; 0,10; 0,26; 0,06; 0,16; 0,05; 0,20.
   - **Trzy języki:** dwa wąskie wcięcia w 1/3 i 2/3 szerokości, 0,28.
3. **Kolory, ramki i ceny.** Pole i ramka każdego zestawu są inne niż ligowe, żeby nie wyglądały na wywalczone. Najpierw
   powstają makiety, po 2 warianty na kształt. Po makiecie (14.12.2026) do sklepu idą oba warianty: A (id 6–10) ma
   pole w jednej barwie i ramkę w tej barwie, B (id 11–15) pole dzielone w słup z bielą i ramkę z odcinków bieli
   i barwy. Barwy kształtów po kolei: czerwień, błękit, zieleń, czerń, piaskowa (z palet epok, żadna ligowa). Kod rysujący powstaje dopiero po akceptacji, a kolory idą do palety
   (zasada 2 z `CLAUDE.md`). Cena zestawu to 250 zł, ozdoby 150 zł, obie TYMCZASOWE. Cena jest polem oferty w panelu admina.
4. **Miejsce w grze.** Grupa „Kosmetyka” w sklepie w Targu. Karta pokazuje element na portrecie gracza. Po zakupie karta
   pokazuje „Kupione”.
5. **Po zakupie.** Przycisk „Załóż” otwiera ekran „Wygląd władcy” ([[ADR/0158-wyglad-wladcy-ozdoby-i-katalog-kosmetyki|ADR 0158]]).
   Nic nie zakłada się samo.
6. **Dostępność.** Każdy element jest dostępny od epoki I i kupuje się go raz, na stałe (`entitlements`, źródło `gold`).
   Zostaje po zmianie sezonu i po wyzerowaniu zamku. Złoto przepada jak zwykle ([[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]]).
7. **Ochrona zakupu.** Zakup rozstrzyga serwer. Złoto liczy `ruler_gold_left` (wzór z generała ze sklepu, ADR 0055), drugi
   zakup tego samego elementu zwraca `already_owned`, a odblokowanie zapisuje się w `entitlements` ze źródłem `gold`.
   Klient sam niczego nie dopisuje.
8. **Bez flagi.** Oferty pojawią się, gdy admin utworzy je w panelu (Sklep, nowy rodzaj oferty: element z katalogu i cena).

Kolejność, każda w osobnym PR-ze: makiety, serwer (katalog, rodzaj oferty, zakup, testy pgTAP), klient (rysunki kształtów,
karta w sklepie), panel admina (formularz oferty).

## Rozważane opcje

- **Sprzedaż za złoto teraz** (wybrana): korzysta z tej samej drogi co generał ze sklepu (ADR 0055), bez nowej infrastruktury płatności.
- **Sprzedaż za gotówkę od razu**: odrzucona na ten krok. Czeka na Google Play Billing (#888, [[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).
- **Flaga z panelu admina, żeby włączyć sklep**: odrzucona, niepotrzebna. Oferta ma już własny przełącznik aktywności
  (tak samo jak w ADR 0055), więc tworzenie oferty w panelu jest przełącznikiem.
- **Automatyczne założenie po zakupie**: odrzucone. Gracz sam wybiera wygląd na ekranie „Wygląd władcy”.
- **Osobny ekran sklepu z kosmetyką**: odrzucony. Jedna grupa „Kosmetyka” w Targu, bez drugiego miejsca na zakupy.
- **Kolory i ramki ligowe dla zestawów sklepowych**: odrzucone. Zestaw ze sklepu nie może wyglądać jak zdobyty w lidze.

## Konsekwencje

- Zakup idzie przez `claim_offer`, tak jak generał (ADR 0055). Tabela `cosmetic_items` ma RLS, a admin tylko ją czyta
  (ADR 0158). Każda zmiana schematu wymaga zielonych testów pgTAP (skill `supabase-security`).
- Czyszczenie nieaktywnych kont (`private.purge_inactive_guests`) pomija konta z wierszem w `entitlements` (PR #1071, test pgTAP).
  Kupiony zestaw nie znika więc razem z kontem gościa.
- Dane gracza nie rosną poza `entitlements` i wyborem wyglądu w `showcase` (ADR 0158). Kasują się z kontem.
- Kosmetyka nie zmienia statystyk. Ceny są TYMCZASOWE i liczy je balans.
- Przy kodzie wiki w Ustawieniach dostaje opis sklepu z kosmetyką ręcznie, a `tests/test_wiki.gd` poprawia się razem z nią.
- Dalej: makiety kształtów i kolorów do akceptacji przed kodem, potem tickety serwera, klienta i panelu admina z #1069.

## Dotknięte notatki

- [[Ekonomia i złoto]]: wiersz Kosmetyka, zestawy i ozdoby za złoto, ceny TYMCZASOWE 250 i 150 zł.
- [[Roadmapa do 1.0]]: wiersz Kosmetyka, sklep za złoto.
- [[Otwarte pytania]]: ustalenia #1069 w „Ustalone”.
