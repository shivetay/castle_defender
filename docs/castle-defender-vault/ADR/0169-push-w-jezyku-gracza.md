# ADR 0169: Push w języku gracza

- **Status:** przyjęty
- **Data:** 2026-12-16
- **Issue:** brak (prośba właścicielki)

## Kontekst

Gra ma dwa języki (polski i angielski), ale push o ataku ([[ADR/0012-powiadomienia-push-fcm|ADR 0012]]) i o wozie kupca
([[ADR/0140-woz-kupca-powtarzanie-wizyty-i-push|ADR 0140]]) pisze serwer, zawsze po polsku. Serwer nie wiedział, w jakim
języku gracz gra. Powiadomienie o końcu budowy robi sama gra, więc ma już dobry język.

## Decyzja

1. Język jest zapisany przy urządzeniu: kolumna `push_tokens.lang`, tylko `pl` albo `en`. Dwa telefony jednego konta mogą
   mieć różne języki.
2. Gra wysyła język razem z tokenem i przełącznikami do `push_token`, a po zmianie języka w Ustawieniach od razu, bez
   czekania na restart gry.
3. Dotychczasowe urządzenia i zapis starszej wersji gry bez języka: polski, dopóki gracz nie otworzy nowej wersji.
   Starsza wersja gry nie zmienia zapisanego języka.
4. Teksty są w `_shared/fcm.ts`. Angielskie: „Your castle was attacked!” z „Attack repelled (35%)” albo „Keep taken (80%)”,
   „The merchant's cart has arrived!” i „The merchant's cart leaves in an hour”. Polskie „Obrona odparta” to teraz
   „Atak odparty”, bo odparty jest atak. Zmienia to treść z punktu 3 w ADR 0012, reszta ADR 0012 obowiązuje.
5. Serwer wdraża się przed wydaniem nowej wersji gry. Stary `push_token` odrzuca nieznane pole, więc gra ponawia wtedy
   zapis raz, bez języka: token i przełączniki się zapisują, a push zostaje po polsku do następnego uruchomienia gry.

## Rozważane opcje

- **Język przy koncie** (`players`): jedno pole na gracza, ale drugi telefon w innym języku dostawałby zły tekst.
- **Teksty w aplikacji** (FCM `title_loc_key`): bez danych na serwerze, ale działa według języka telefonu, nie gry,
  i wymaga tekstów w zasobach Androida.
- **Język telefonu zamiast gry:** gracz może mieć telefon po polsku, a grę po angielsku.

## Konsekwencje

- Nowa dana o graczu: język gry na urządzeniu. Widzi ją tylko serwer, znika z tokenem i kontem.
- Nowy język gry wymaga migracji (warunek na `lang`), `push_token` i tekstów w `_shared/fcm.ts`.
  `tests/test_push_notifications.gd` pada, gdy gra ma język, którego serwer nie przyjmuje.
- Przy okazji wyszło, że push o wozie kupca nie mógł działać: w `_shared/fcm.ts` brakowało `notifyMerchant` ([LEKCJE](../../LEKCJE.md), L15).

## Dotknięte notatki

- [[Backend PvP]], [[Otwarte pytania]]
