# ADR 0246: Strzały zapalające łuczników

- **Status:** przyjęty
- **Data:** 2026-12-26

## Kontekst

Właścicielka chce technologii, po której łucznicy na murze i wieży strzelają płonącymi strzałami. Pułapka Płonące strzały
(kosz z żarem, A42) już daje strzelcom i wieżom obok kosza +30% obrażeń przez 15 s i podpala Taran oraz Żagwiarza.

## Decyzja

1. **O34 Strzały zapalające** (Obrona, epoka II, wymaga A42), jeden poziom, koszt i czas ze wzoru z
   [[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]].
2. **Kto:** Łucznik i Łucznik z łukiem refleksyjnym obrońcy, gdy stoi na murze (także na Pomoście strzeleckim), wieży
   albo donżonie. Nie kusznicy, nie broń palna, nie wieże same z siebie, nie Kopiec ani Droga kryta.
3. **Co:** +15% obrażeń w jednostki. Trafione drewniane machiny (Taran, Kot, Balista, Perriera, Mangonela, Trebusz, Wieża
   oblężnicza) i Żagwiarz płoną jak od pułapki: 4 HP na sekundę przez 6 s. Kolejne trafienie odnawia ogień, nie sumuje go.
   Zwykli żołnierze nie płoną.
4. **Z koszem się nie sumuje:** przy działającej pułapce Płonące strzały liczy się tylko jej +30%.
5. Bez kosztu za strzał. Strzała ma w bitwie płomyk z kolorów palety.
6. Serwer zna tylko drzewko, koszt i czas. W bitwie technologia pochodzi z kopii zamku obrońcy, więc atakujący nie może jej
   zmienić.

Liczby są TYMCZASOWE.

## Skutki

- Ogień na jednostkach liczy się teraz także w zamku bez pułapek (`Battle._burn_units`).
- Kolejne trafienie odnawia ogień bez gubienia rytmu sekundy (`Battle._ignite`). Poprawia to też kosz Płonących strzał: do
  tej pory przy kilku strzelcach jego ogień prawie nie zabierał HP, więc pułapka działa teraz mocniej niż dotąd.
- Machiny pod murem pełnym łuczników płoną niemal bez przerwy, więc obrona w epokach II–IV jest mocniejsza. Wygrane trzeba
  zmierzyć przed wydaniem.
