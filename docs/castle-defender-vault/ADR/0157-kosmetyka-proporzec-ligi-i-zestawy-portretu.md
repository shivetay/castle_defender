# ADR 0157: Kosmetyka v1: proporzec ligi i zestawy portretu

- **Status:** przyjęty
- **Data:** 2026-12-14
- **Issue:** #60

## Kontekst

#60 prosi o nagrody kosmetyczne: sztandary, kolory dachów i murów, wzory tarcz, ze źródeł liga, osiągnięcia
i wydarzenia, widoczne u przeciwnika. [[Roadmapa do 1.0]] i
[[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]] dopuszczają też zakup.

Fakty z kodu:

- Działają herb, odznaka ligi i tytuł przy nicku ([[ADR/0108-nagrody-lig-na-serwerze-i-przy-nicku|ADR 0108]]),
  proporzec jednostki dziedzictwa na Donżonie ([[ADR/0113-kwatera-w-donzonie-harcownik-trzech-lig|ADR 0113]])
  i trofea sezonu.
- Proporzec ligi na Dworze z ADR 0108 nie jest rysowany: serwer wysyła `pennant_league`, a klient go pomija.
- Systemu osiągnięć i wydarzeń nie ma. Z trzech źródeł z #60 istnieje tylko liga.
- Tarcza za portretem władcy ma dziś kolory epoki i jeden kształt. Portret na HUD to koło z ramką, bez tarczy.
- Tabeli trwałych odblokowań (`entitlements`) z ADR 0116 jeszcze nie ma.

## Decyzja

**Zakres v1:** proporzec ligi na Dworze i zestawy portretu władcy. Jedyne źródło to liga.

**Proporzec ligi**

- Większy proporzec z jaskółczym ogonem w kolorze ligi, na Dworze w każdej epoce, miga jak inne flagi.
- Pokazuje ligę z ostatniego rozliczonego sezonu z minimum udziału. Każda liga, od Drewnianej. Bez wyboru,
  nie jest elementem kolekcji.
- Widzi go atakujący po odkryciu Dworu zwiadem albo po rozpoczęciu ataku. Mgła wojny się nie zmienia.
- Zmiana tylko w kliencie, bez migracji, flagi i nowej `sim_version`.

**Zestawy portretu**

- Zestaw to gotowa całość: kolor pola tarczy, kształt tarczy i ramka portretu. Elementów się nie miesza.
- 6 zestawów ligowych, po jednym na ligę. Zgodnie z drabinką
  ([[ADR/0098-drabinka-nagrod-lig|ADR 0098]]) nagrody się sumują: liga daje swój zestaw i zestawy niższych lig.
- Bez zestawu zostaje dzisiejszy wygląd.
- Kolor i kształt dotyczą tarczy za portretem tam, gdzie tarcza jest dziś. Listwa tarczy zostaje w materiale
  epoki. HUD nie dostaje tarczy. Herb przy nicku się nie zmienia.
- Ramka jest przy każdym portrecie władcy (HUD, okienko władcy, ranking, karta celu). Portrety generałów bez zmian.
- Wybór w nowej zakładce „Portret” w Skarbcu, z podglądem. Zapisuje i sprawdza serwer.

**Trwałe odblokowania**

- Nowa tabela `entitlements`: gracz, zestaw, źródło (liga, później admin, złoto, gotówka). Pisze tylko serwer,
  gracz czyta swoje wiersze, wiersze kasują się z kontem.
- Raz odblokowany zestaw zostaje na zawsze, sezon go nie czyści.
- Odebrać go może tylko zwrot pieniędzy za zakup (ADR 0116) i poprawka pomyłki przez admina.
- Zestawów ligowych nie sprzedaje się w sklepie. Admin może je przyznać. Sklep za złoto i gotówkę sprzedaje
  inne zestawy (osobny ticket).

**Kolejność**

1. Proporzec ligi (klient, Wiki).
2. Serwer: `entitlements`, przyznanie przy rozliczeniu sezonu, wybór, pole w `showcase`, pgTAP.
3. Klient: rysunki zestawów, zakładka „Portret”, Wiki.

Przed kodem rysującym są makiety do akceptacji. Całość musi być gotowa przed końcem Sezonu 1, bo wtedy
rozdawane są pierwsze nagrody.

## Rozważane opcje

- **Liga daje gotowy zestaw** (wybrana). **Osobne elementy do łączenia**: odrzucone przez właścicielkę.
- **Zestawy ligowe także w sklepie**: odrzucone, kupiony Cesarski wyglądałby jak wywalczony.
- **Kolory dachów i murów w v1**: odłożone. Dachy wojskowe epoki I dzielą kolory z drewnem, a kolor dachu
  w epoce I mówi, co to za budynek.
- **Progi z danych serwera albo najpierw system osiągnięć**: odrzucone na teraz, liga wystarcza.
- **Proporzec na zaślepce Dworu przed zwiadem**: odrzucony, zdradzałby położenie Dworu. **Na Donżonie**:
  odrzucony, stoi tam proporzec weterana.
- **Tarcza na HUD**: odrzucona, obok portretu są już skrzynia i dar.

## Konsekwencje

- Nowe dane gracza: odblokowane zestawy ze źródłem i wybrany zestaw. Kasują się z kontem.
- Nowe pole w `showcase` trzeba dodać w SQL, `_shared/showcase.ts` i `Showcase.parse`.
- Zakup zestawu za złoto będzie trzeba odjąć od pokrycia złota na serwerze, jak inne wydatki.
- Poza v1: dachy, mury, osobne wzory tarcz, osiągnięcia i wydarzenia, sztandar atakującego w powtórce obrońcy.
- #60 zostaje otwarte. Osobne tickety: przyznawanie przez admina oraz sklep zestawów.

## Dotknięte notatki

- [[Roadmapa do 1.0]]: zakres kosmetyki v1.
- [[Ekonomia i złoto]]: zestawy portretu w sklepie i trwałość odblokowań.
- [[Otwarte pytania]]: ustalenia kosmetyki v1.
