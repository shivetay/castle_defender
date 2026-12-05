# ADR 0100: Nagroda top 4: Sala chwały, trofeum zwycięzcy i rotacja nagrody głównej

- **Status:** przyjęty
- **Data:** 2026-12-05
- **Issue:** #816, #822, #440 (epik #45)

## Kontekst

[[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]] dał top 4 Sezonu 1 władców w drafcie i ustalił, że władca nie
jest nagrodą co sezon: top 4 zawsze dostaje coś unikalnego, ale rodzaj nagrody się zmienia.
[[ADR/0099-progi-sezonu|ADR 0099]] dodał próg: tylko gracz co najmniej w Złotej. Nagroda top 4 od Sezonu 2 była
otwarta.

Fakty z vaultu:

- Generałowie mają stałe imiona, portrety i perki, a w każdej epoce jest generał ze sklepu
  ([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]]).
- Systemu kosmetyki zamku nie ma (planowany na 1.0).
- Nazwa „Kronika” jest zajęta przez planowany tryb graficzny ([[Widok zamku]]).
- Limit 3 Elo dla pary kont i oznaczanie podejrzanych par: [[ADR/0098-drabinka-nagrod-lig|ADR 0098]].

## Decyzja

**Część stała (co sezon, każdy z top 4)**

- **Sala chwały:** zakładka w ekranie rankingu z sezonem, miejscem, nickiem i herbem top 4 każdego sezonu,
  widoczna dla wszystkich na zawsze. Miejsce bez gracza spełniającego próg Złotej zostaje puste.
- **Trofeum zwycięzcy:** wariant trofeum sezonu (#822) z numerem miejsca 1–4, na zamek, bez premii.

**Część zmienna (nagroda główna)**

- Rodzaj nagrody głównej zmienia się według planu na 3 sezony naprzód. Admin może zmienić typ przed startem
  sezonu. Plan:
  - Sezon 2: **unikalni generałowie** (4 nowych, draft),
  - Sezon 3: **nowi władcy** (draft z nowej puli),
  - Sezon 4: **skórka Dworu** (gdy będzie system kosmetyki),
  - dalej: rotacja i nowe pomysły.
- **Draft** jak w ADR 0096, gdy nagroda ma 4 warianty. Gdy ma jeden, każdy z top 4 dostaje to samo,
  a 1. miejsce dodatkowo złoty wariant.
- Gracz, który ma już wszystkie warianty nagrody głównej, w drafcie odpada, a jego wariant przechodzi na kolejne
  miejsce (5., 6.…), nadal z progiem Złotej.

**Unikalny generał (Sezon 2)**

- Zasady generała ze sklepu (ADR 0055): epoka I, budżet zwykłego generała, własne imię, portret i perk.
- Liczy się do limitu 3 generałów i w każdym sezonie startuje od poziomu 1.
- Tylko dla zwycięzcy, nie do kupienia. Lista i perki: osobna runda przed Sezonem 2.

**Ogłoszenie i próg**

- Nagroda top 4 jest zamrożona w ustawieniach sezonu przed jego startem (ADR 0099). Gra pokazuje ją w ekranie
  rankingu jako „O co gramy”.
- Próg Złotej (ADR 0099) dotyczy wszystkich nagród top 4, także Sali chwały i trofeum zwycięzcy.

**Przegląd 48 h**

- Serwer wydaje nagrody top 4 dopiero 48 h po zamknięciu sezonu. W tym czasie admin przegląda oznaczone pary
  kont i może wykluczyć gracza z top 4 (wpis w logu audytu). Na jego miejsce wchodzi kolejny gracz spełniający
  próg. Pozostałe nagrody lig wychodzą normalnie.

**Usunięte konto**

- Wpis w Sali chwały zostaje jako „Gracz usunięty”, bez nicku i herbu. Dane osobowe znikają z kontem.

## Rozważane opcje

- **Stała część prestiżu i zmienna nagroda główna** (wybrana): Sala chwały i trofeum nie wyczerpują się,
  a nagroda główna daje różnorodność.
- **Władcy co sezon**: odrzucone w ADR 0096, pula się wyczerpie.
- **Rodzaj nagrody ustalany na bieżąco**: odrzucone, gracze mają wiedzieć z wyprzedzeniem, o co walczą.
- **Bez przeglądu przed wydaniem**: odrzucone, bo nabite top 4 dostałoby unikalną nagrodę na stałe.
- **Usunięcie wpisu z Sali chwały z kontem**: odrzucone, bo historia sezonu przestałaby się zgadzać.
  Anonimizacja spełnia RODO.

## Konsekwencje

- Zmienia ADR 0096: draft dotyczy każdej nagrody głównej z 4 wariantami, gracz z kompletem odpada, a nagrody
  top 4 wychodzą po 48 h.
- Nowa tabela Sali chwały (sezon, miejsce, gracz) z anonimizacją po usunięciu konta, RLS i pgTAP.
- Panel admina: plan nagród top 4, przegląd i wykluczenie z top 4 w ciągu 48 h (#440).
- Nowe tickety: Sala chwały i nagroda top 4; unikalni generałowie Sezonu 2.

## Dotknięte notatki

- [[Władca i generałowie]]: nagroda top 4, unikalni generałowie.
- [[Roadmapa do 1.0]]: Sala chwały.
- [[Otwarte pytania]]: nagroda top 4 ustalona; nowe otwarte: generałowie Sezonu 2.
