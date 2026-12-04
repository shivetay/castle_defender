# ADR 0082: Serwer odrzuca zamek-bota z epoki wyższej niż gracza

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #608

## Kontekst

Boty epoki IV (#608) dają 20 nowych zamków (`idx` 60–79) z wyższym łupem, bo łup i punkty PvE rosną
z `bot_idx`. Widoczność botów do epoki gracza pilnował tylko klient
([[ADR/0052-widocznosc-tresci-do-epoki-gracza|ADR 0052]], pkt 7). Serwer sprawdzał jedynie postęp
kampanii (`bot_idx <= players.bots_beaten`, [[ADR/0015-postep-kampanii-botow-na-serwerze|ADR 0015]]).
Gracz epoki III, który zdobył wszystkie 60 botów, mógł więc przez API zaatakować bota 60 z epoki IV
i zgarnąć łup z wyższej epoki. Ticket wymaga, żeby serwer odrzucał treść z epoki wyższej niż epoka gracza.

## Decyzja

1. `public.begin_attack` odrzuca zamek-bota, gdy `bot_castles.age > players.age` atakującego. Odmowa ma
   ten sam kod co zablokowany bot (`bot_locked`, HTTP 409), więc klient nie potrzebuje nowej obsługi.
2. Reszta warunków startu ataku się nie zmienia. Migracja `20261205120000_bot_castles_age_four.sql`
   odtwarza funkcję z `*_attack_waves.sql` i zmienia w niej tylko gałąź zamku-bota.
3. Test pgTAP (`bot_campaign_test.sql`) sprawdza, że gracz epoki III nie zaatakuje bota epoki IV,
   a gracz epoki IV tak.

## Rozważane opcje

- **Bramka epoki w `begin_attack`** (wybrana): jedna linia w funkcji, która już czyta epokę gracza
  i wiersz bota. Zamyka obejście klienta.
- **Tylko klient** (stan z ADR 0052): odrzucone, bo ticket wymaga kontroli po stronie serwera, a łup
  z wyższej epoki da się wziąć przez API.
- **Osobny kod błędu (`bot_age`)**: odrzucone, bo wymagałby nowej obsługi w kliencie i Edge Function,
  a dla gracza skutek jest ten sam co przy zablokowanym bocie.

## Konsekwencje

- Pkt 7 ADR 0052 („tylko klient”) nie dotyczy już botów: granicę epoki pilnuje też serwer.
- Migrację i Edge Function `start_attack` (`bot_idx` 0–79) wgrywa właścicielka.
- Gracz, który zdobył boty wyższej epoki przed resetem albo cofnięciem epoki, nie zaatakuje ich,
  dopóki znów nie dojdzie do tej epoki.

## Dotknięte notatki

- [[Backend PvP]]: kampania botów, odmowa bota z wyższej epoki.
- [[Otwarte pytania]]: wpis w „Ustalone”.
