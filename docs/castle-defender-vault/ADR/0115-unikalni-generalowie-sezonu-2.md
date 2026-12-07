# ADR 0115: Unikalni generałowie Sezonu 2: czwórka, własność na serwerze i draft `general`

- **Status:** przyjęty
- **Data:** 2026-12-07
- **Issue:** #826 (epik #45)

## Kontekst

[[ADR/0100-nagroda-top-4-sala-chwaly|ADR 0100]] dał top 4 Sezonu 2 unikalnych generałów w drafcie: zasady generała ze sklepu
([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]]), epoka I, budżet zwykłego generała, własne imię, portret
i perk, limit 3, od poziomu 1 w każdym sezonie, tylko dla zwycięzcy. Lista i perki czekały na osobną rundę.
[[ADR/0112-wladcy-odblokowania-draft-wybor-na-sezon|ADR 0112]] i [[ADR/0114-sala-chwaly-wykluczenie-trofeum-zwyciezcy|ADR 0114]]
zbudowały ogólny draft i klucz `top_reward`, na razie tylko z `ruler`.

Fakty z kodu: generał to rodzaj (`Generals.Kind`), a jego perk główny symulacja sprawdza po rodzaju. Generałowie
epoki I pokrywają piechotę (Wódz), oskrzydlenie (Łowczy), umocnienia ziemne (Budowniczy kopców) i morale (Wieszcz).
Serwer ma katalog `private.generals_catalog()`, a generała ze sklepu bez odbioru oferty po cichu wycina z zapisu
zamku.

## Decyzja

**Czwórka** (epoka I, budżet zwykłego generała, bez minusa; każdy perk działa na parametr, którego nie ruszają obecni
generałowie epoki I; imiona M, N, O, P spoza planu generałów epok IV–VI, bo Orin i Pell są tam zajęte; nazwa
„Ogniomistrz” jest zajęta przez jednostkę z Prochowni, więc generał 13 to Mistrz ognia; wież bramnych w grze nie ma,
więc Strażnik bramy wzmacnia samą bramę, za to o 25%):

| Rodzaj | Nazwa | Imię | Specjalizacja | Perk główny |
|---|---|---|---|---|
| 12 | Mistrz łuku | Maren | atak | Łucznik i oszczepnik +15% obrażeń |
| 13 | Mistrz ognia | Nolt | atak | Ogień podpalacza +25% obrażeń w budynki |
| 14 | Strażnik bramy | Osric | obrona | Brama +25% wytrzymałości |
| 15 | Mistrz tarcz | Piran | atak, obrona | Tarczownik −20% obrażeń od strzał |

**Portrety:** 4 wzory 22×22 w stylu portretów generałów, tło według specjalizacji, złota obwódka jak u władców
sezonowych. Makieta idzie do akceptacji przed kodem.

**Własność:** `public.player_generals (player_id, kind, season, place)`, z RLS (gracz czyta swoje, admin wszystkie,
pisze tylko serwer), kasowana z kontem. Generał zostaje na stałe, a dołącza od razu po rozliczeniu draftu. W każdym
sezonie startuje od poziomu 1, bo sezon zeruje zamek.

**Zachowanie jak generał ze sklepu:** nie werbuje się go w Dworze i nie płaci 50 zł rekrutacji. Zwolniony idzie do
rezerwy i da się go przywrócić. Nie da się go kupić w Targu (ograniczenie na `shop_offers`). Na serwerze
`private.general_is_shop` znaczy odtąd „nie werbuje się w Dworze”: generał ze sklepu albo unikalny.

**Odmowy:**

- Zapis zamku z unikalnym generałem bez wiersza w `player_generals`: generał odpada po cichu, jak generał ze sklepu bez
  zakupu.
- Atak z takim generałem: `general_not_owned`.
- Atak z unikalnym generałem i wersją symulacji poniżej `UNIQUE_GENERALS_SIM_VERSION = 1200` (0.12.0, jak Harcownik):
  `unsupported_version`.

**Draft:** `general` dochodzi do `top_reward_kinds()`. Mechanizm jest ten sam co u władców (4/3/2/1, próg Złotej,
gracz z kompletem odpada). Warianty to rodzaje zapisane tekstem (`'12'`–`'15'`). Listy w poczcie to „Draft generałów”
i „Nowy generał”. Edge Function `rulers` i panel draftu obsługują oba rodzaje.

**Wdrożenie:** 2 PR-y. Najpierw serwer: tabela, draft, odmowy i Edge Functions. Potem klient: katalog 12–15
w migracji razem z danymi gry, perki w symulacji, portrety, draft w poczcie i wiki. Bez flagi z `feature_flags`.
Ustawienie `top_reward = general` w panelu admina to osobny ticket.

## Rozważane opcje

- **Generał jak ze sklepu, bez minusa** (wybrana): zgodnie z ADR 0100 budżet zwykłego generała. Unikalność daje sam
  perk na nowym parametrze, a nie przewaga liczbowa.
- **Perk z plusem i minusem jak u władców:** odrzucone, ADR 0100 mówi o budżecie zwykłego generała.
- **Unikalny generał jako `shop = true` w katalogu:** odrzucone, bo panel admina pozwoliłby wystawić go w Targu, a gra
  pokazałaby go jako generała do kupienia.
- **Odblokowanie od kolejnego sezonu (jak władca):** odrzucone. Władca czeka na start sezonu, bo wybiera się go raz
  na sezon. Generał nie ma takiego wyboru.

## Konsekwencje

- Katalog generałów rośnie do 16 rodzajów dopiero razem z danymi gry, bo test `test_generals_catalog_matches_server`
  pilnuje zgodności katalogu z grą.
- Starszy klient nie zna rodzajów 12–15. Pomija takiego generała przy wczytaniu, więc w jego bitwie komendant obrony
  z unikalnym perkiem nie staje. Wynik liczy worker nowym packiem.
- Nowe dane gracza: zdobyci unikalni generałowie, bez danych osobowych.

## Dotknięte notatki

- [[Władca i generałowie]]: unikalni generałowie.
- [[Otwarte pytania]]: unikalni generałowie Sezonu 2 ustaleni.
