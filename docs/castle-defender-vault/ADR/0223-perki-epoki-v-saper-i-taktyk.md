# ADR 0223: Perki epoki V: Saper i Taktyk

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1265

## Kontekst

[[ADR/0178-perki-generalow-wedlug-tematu|ADR 0178]] daje każdemu tematowi jeden perk na epokę I–IV. Plan epoki V miał dwa: Saper
(podkopy i miny 25% szybciej) i Taktyk (manewr z warunkiem startu rusza 5 s wcześniej). Ten drugi nic by nie dawał, bo gracz sam
ustawia w planie, po ilu sekundach oddział rusza.

## Decyzja

Liczby są TYMCZASOWE. Oba perki są od epoki zamku V.

1. **Saper** (tematy oblężenie i obrona): Podkop atakującego i Kontrminy obrońcy 25% szybciej.
2. **Taktyk** (tematy piechota, rajd, strzelcy i morale), tylko atak: oddział, który w planie rusza po sekundach albo po innym
   oddziale, zadaje +10% obrażeń przez 15 s.
3. Te 15 s liczy się **od pierwszego trafienia oddziału**, a nie od ruszenia. Piechota idzie ok. 1 kratkę na sekundę, więc liczone
   od ruszenia minęłyby w marszu.
4. Start „po 0 s” to start od razu, bez premii.

## Rozważane opcje

- **Taktyk: oddziały z warunkiem +1 szybkości przez całą bitwę:** odrzucone na rzecz krótkiej premii do uderzenia.
- **Bez Taktyka:** cztery tematy nie dostałyby w epoce V żadnego perka.

## Konsekwencje

- Saper mnoży się z Musztrą i z premią Inżyniera fortyfikacji w jednym procencie, więc zaokrąglenie nie gubi części premii.
- Taktyk mnoży się z Pościgiem i Celnym okiem, gdy generał poziomu 5 ma oba ([[ADR/0222-poziomy-4-5-i-drugi-perk-generala|ADR 0222]]).
- Suma kontrolna bitwy zmienia się tylko w bitwach z Taktykiem.

## Dotknięte notatki

- [[Władca i generałowie]]: tabela tematów i pula perków.
- [[Otwarte pytania]]: wpis w „Ustalone”.
