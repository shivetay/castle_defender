# ADR 0163: Komendant dostaje PD za obronę przed atakiem gracza

- **Status:** przyjęty
- **Data:** 2026-12-15
- **Issue:** brak (prośba z rozmowy)

## Kontekst

Generał dostawał PD tylko z bitew liczonych na telefonie gracza: z fal PvE i z własnych ataków. Atak innego gracza
toczy się na telefonie napastnika, więc komendant obrony nie dostawał nic, a serwer liczył górną granicę PD tylko
z ataków, w których gracz był napastnikiem (`private.checked_generals`).

## Decyzja

1. Komendant dostaje 20 PD za każdą obronę przed graczem i 20 więcej za odpartą, jak za inne bitwy.
2. To PD z PvP, więc liczą się też po poziomie 2 i na poziom 3. Złoto na poziom 3 dalej daje tylko łup z PvP.
3. Przyznaje je serwer, gdy wchodzą skutki ataku, generałowi z kopii obrony z chwili startu ataku, raz na atak.
   Porzucony atak bez wyniku nic nie daje.
4. Najwyżej 20 obron na dobę (24 h wstecz, TYMCZASOWE), żeby dwa konta nie nabijały sobie PD.
5. Telefon dopisuje przyznane PD raz, po numerze wiersza, i podaje je w okienku „Atak na zamek”. PD generała,
   którego gracz już nie ma, przepadają.

## Rozważane opcje

- **Tabela przyznanych PD, telefon je dopisuje, serwer tnie do sumy** (wybrana): ten sam model co PD z ataków,
  a starsza wersja gry działa bez zmian.
- **Serwer dopisuje PD wprost do zapisu zamku**: odrzucone. Starsza gra odesłałaby generała z mniejszą liczbą PD,
  a serwer uznałby go za zwolnionego i zwerbowanego od nowa ([[ADR/0093-generalowie-epoki-iii-i-zwalnianie-generala|ADR 0093]]).
- **Telefon liczy PD z historii obron**: odrzucone. Historia ma 10 wpisów, więc część PD by przepadała, a limitu
  na dobę nie pilnowałby serwer.
- **PD tylko za odpartą obronę**: odrzucone. Atak i fale dają PD także za przegraną.

## Konsekwencje

- Kod: migracja `20270216100000_defense_xp.sql` (tabela `defense_xp`, wyzwalacz `attacks_defense_xp`,
  `checked_generals`), `Generals.add_defense_xp`, `DefenseLog.parse_xp`, pole `defense_xp` w zapisie zamku.
- Bezpieczeństwo: gracz tylko czyta swoje wiersze. Cofnięcie numeru w zapisie nic nie daje, bo PD tnie serwer.
- Dane gracza: rodzaj generała, PD i chwila przyznania; znikają z kontem gracza i przy resecie zamku.
  Zostają, gdy napastnik usunie konto, bo generał mógł już za nie awansować.
- Obrony sprzed wgrania migracji nie dają PD.

## Dotknięte notatki

- [[Władca i generałowie]]: skąd generał ma PD.
- [[Otwarte pytania]]: wpis w „Ustalone”.
