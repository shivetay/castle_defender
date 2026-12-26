# ADR 0244: Technologie z poziomem na epokę

- **Status:** przyjęty
- **Data:** 2026-12-26

## Kontekst

Gracz ma mało technologii, które rosną razem z zamkiem. Poziomy mają tylko doktryny (A1, A2, G1, G2, O25), a każdy ich
poziom podnosi o 60% koszt wszystkich następnych w tej samej epoce ([[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]]),
więc nowe technologie w tej puli byłyby bardzo drogie. Limit pułapek rośnie tylko z Dworem i Warsztatem oblężniczym
([[ADR/0165-limit-pulapek-z-warsztatu-oblezniczego|ADR 0165]]).

## Decyzja

1. **Nowy rodzaj technologii: jeden poziom na epokę**, najwyżej 6. Poziom N da się zbadać od epoki N.
2. **Koszt i czas poziomu N** to suma i czas epoki N ze wzoru z ADR 0125 bez dopłat za wymagania, w składzie gałęzi, bez
   złota. Poziomy nie wchodzą do wspólnej puli doktryn.
3. **O33 Sztuka pułapek** (Obrona): limit pułapek +4 na poziom. Z Warsztatem na poziomie 5 limit w epokach I–VI to
   19 / 33 / 47 / 61 / 75 / 89.
4. **G36 Organizacja pracy** (Gospodarka): budowa i badania −1% czasu na poziom. W budowie sumuje się z Cechami
   i Manufakturami (najwyżej −19%), a w badaniach mnoży się z Uczonym. Szkolenia nie skraca, bo robi to Intendentura.
   Trwające zlecenia i badania zostają przy swoim czasie.
5. **Serwer liczy to samo** z zapisu zamku: najwyższy poziom, koszt, czas, limit pułapek i skrócenie.
6. **A67 Ostrzenie broni** (Atak): żołnierze +2% obrażeń w jednostki na poziom. Budynki dostają tyle samo co dotąd. Reszta
   z zaokrąglenia przechodzi na następne trafienie, bo inaczej słabe jednostki nie miałyby z premii nic.
7. **A68 Wzmocnione pancerze** (Atak): żołnierze +2% HP na poziom, zaokrąglone do najbliższej liczby, więc już poziom 1 daje coś
   każdemu. Zbroja z wyposażenia (#311) zostaje na później.
8. A67 i A68 działają w ataku i w obronie. Nie wzmacniają machin, inżynierii ani pomocników oddziałów. Poziomy atakującego
   serwer bierze z jego zamku.

Liczby są TYMCZASOWE.

## Rozważane opcje

- **Poziom na epokę z własnym kosztem** (wybrana): gracz nie wyprzedzi swojej epoki, a koszt jest przewidywalny.
- **Kolejne doktryny**: odrzucone, bo wspólna pula podniosłaby koszt wszystkich doktryn.
- **+2 pułapki na poziom**: propozycja agenta, właścicielka wybrała +4.

## Konsekwencje

- Migracja `*_age_leveled_techs.sql` musi być na produkcji przed wydaniem gry: bez niej serwer odrzuci zapis z O33 albo G36.
- To samo dotyczy `*_soldier_techs.sql` oraz A67 i A68.
- Wpływ A67 i A68 na wygrane zmierzono tylko częściowo, przed zaokrąglaniem HP: 277 par bitew w epokach I–V, obie strony
  z technologiami, średnio −0,3 ± 1,9 pkt. Przed wydaniem trzeba zmierzyć epokę VI, więcej bitew epoki V i przewagę jednej
  strony.
- Pułapki odnawiają się za darmo, więc wyższy limit wzmacnia obronę w późnych epokach. Do sprawdzenia w balansie.

## Dotknięte notatki

- [[Drzewko technologiczne]], [[Balans]], [[Progresja budowy]].
