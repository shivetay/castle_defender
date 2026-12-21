# ADR 0207: Tytuły gracza pod imieniem władcy

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #1292

## Kontekst

Okienko władcy (`RulerPanel`) pokazuje imię władcy, gracza, zamek, ligę i perki. Właścicielka chce, by gracz zdobywał
**tytuły** i wybierał jeden, który widać pod imieniem władcy. Wybór ma być na ekranie „Wygląd władcy”
([[ADR/0158-wyglad-wladcy-ozdoby-i-katalog-kosmetyki|ADR 0158]]) w nowej zakładce „Tytuły”.

Fakty z kodu:

- Kosmetyka ma już wspólny model: katalog `cosmetic_items`, trwałe odblokowania `entitlements` (ze źródłem `league`,
  `admin`, `gold`, `cash`), wybór w `player_showcase_picks` przez `showcase_pick` i pokaz w `private.player_showcase`.
- Gra ma już **tytuł ligi** ([[ADR/0108-nagrody-lig-na-serwerze-i-przy-nicku|ADR 0108]], #641): słowo „Złoty” albo „Cesarski” przed nickiem
  w Rankingu, raporcie obrony, na karcie celu i w Skarbcu, ważne do końca następnego sezonu (`player_rewards.kind =
  'title'`, klucz `title_league` w pokazie).
- Nazwy „Pogromca murów” i „Niezłomny” mają już perki władcy z epoki IV.

## Decyzja

1. **Tytuł gracza to nowy rodzaj kosmetyki** `player_title` w `cosmetic_items` i `entitlements`. Nie zmienia statystyk.
   Zostaje na stałe: sezon i zerowanie zamku go nie ruszają, a odebrać go może tylko poprawka admina.
2. **Stary tytuł ligi zostaje bez zmian.** Tytuł gracza to osobna rzecz, z osobnym kluczem `player_title` w pokazie.
   W UI stary to „Tytuł ligi”, a nowa lista to „Tytuły”.
3. **Gdzie widać tytuł gracza:** okienko władcy (osobna złota linia pod tarczą, nad linią gracza i zamku, tylko gdy
   tytuł jest wybrany) i karta celu. Bez Rankingu i HUD-u.
4. **Wybór:** ekran „Wygląd władcy” dostaje zakładki „Portret” (zestaw i ozdoba, jak dotąd) i „Tytuły”. Ekran otwiera
   się na „Portret”. Lista tytułów: „Bez tytułu”, posiadane i szare niezdobyte ligowe z warunkiem. Tytuły od admina
   są ukryte, dopóki gracz ich nie ma. Onboarding i ekran „Nowy sezon” w v1 nie mają tytułów.
5. **Brak domyślnego tytułu.** Bez wyboru gracz nie ma tytułu w pokazie (jak ozdoba).
6. **Skąd tytuły w v1:** liga i admin, bez sklepu. Przy rozliczeniu sezonu gracz z minimum udziału dostaje tytuł ligi
   po spadku i wszystkich niższych lig (jak zestawy portretu). Uczestnicy Sezonu 1 z minimum udziału dostają też
   tytuł „Pionier”. Backfill z przyznanych już herbów i odznak Pioniera.
7. **Katalog v1** (`item`: 0..5 ligowe, id = liga; 100+ od admina):

   | item | PL | EN | Skąd |
   |---|---|---|---|
   | 0 | Pan Palisady | Lord of the Palisade | liga Drewniana, admin |
   | 1 | Kamieniarz Grodu | Stonewright | liga Kamienna, admin |
   | 2 | Żelazna Brama | The Iron Gate | liga Żelazna, admin |
   | 3 | Postrach Oblężeń | Terror of Sieges | liga Stalowa, admin |
   | 4 | Złoty Kasztelan | Golden Castellan | liga Złota, admin |
   | 5 | Władca Twierdz | Master of Fortresses | liga Cesarska, admin |
   | 100 | Wielki Tester | Grand Tester | admin |
   | 101 | Pionier | Pioneer | Sezon 1 (liga), admin |
   | 102 | Kronikarz | Chronicler | admin |

8. **Bezpieczeństwo:** wybór idzie przez Edge Function `showcase` (miejsce `player_title`). Serwer sprawdza
   `entitlements` i odrzuca tytuł spoza kolekcji (`reward_not_owned`). Pisze tylko serwer.
9. **Tytuły za osiągnięcia** (liczniki na serwerze) to osobny ticket (#1296), z osobnym grillowaniem progów.

## Rozważane opcje

- **Nowe tytuły zastępują tytuł ligi** (Złoty/Cesarski): odrzucone, decyzja właścicielki. Stary tytuł zostaje obok.
- **Tytuł na wstędze razem z imieniem**: odrzucone. Długie imię i tytuł nie zmieszczą się w foncie 8 px.
- **Tytuł w Rankingu i na HUD-zie**: odrzucone, jak ozdoby w ADR 0158. W Rankingu jest już tytuł ligi.
- **Tytuły ze sklepu**: odrzucone. Tytuł ma mówić, co gracz osiągnął.
- **Ukryte niezdobyte tytuły**: odrzucone dla ligowych. Szare z warunkiem pokazują cel. Tytuły od admina są ukryte.
- **Tylko tytuł ligi, w której skończył sezon**: odrzucone. Gracz dostaje też tytuły niższych lig, jak zestawy.
- **Rodzaj `title` w `entitlements`**: odrzucone. Ta sama nazwa w `player_rewards` oznacza stary tytuł ligi.

## Konsekwencje

- Migracja `*_player_titles.sql`: rodzaj w katalogu i odblokowaniach, kolumna wyboru, przyznawanie przy rozliczeniu,
  backfill, nowe miejsce w `showcase_pick` i klucze w `showcase_state` i pokazie. Testy pgTAP.
- Dane gracza: odblokowane tytuły ze źródłem i wybrany tytuł, bez danych osobowych, kasują się z kontem.
- Panel admina może nadawać i odbierać tytuły (`admin_cosmetics`).
- Klient (#1294): zakładki w „Wygląd władcy”, linia w okienku władcy i na karcie celu, makieta w Godocie przed kodem.
- Wiki (#1295): hasło o tytułach i różnica wobec tytułu ligi; poprawka `tests/test_wiki.gd`.

## Dotknięte notatki

- [[Ekonomia i złoto]]: tytuły nie są w sklepie.
