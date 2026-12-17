# ADR 0180: Obrona epoki VI: Stok, Kazamata, Reduta i Fort zewnętrzny

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** #1085

## Kontekst

[[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]] dał epoce VI cztery budynki obrony, a [[ADR/0178-epoka-vi-szkielet-cytadela-i-krzywa|ADR 0178]]
samą epokę. Notatka [[Budynki/Obrona]] mówiła, że Kazamata to ulepszenie Bastionu, a Fort zewnętrzny Rawelinu, ale Rawelin
nie jest jeszcze zrobiony (#112), a Bastion rośnie dalej do VI.5. Otwarte były liczby, rykoszet i to, czym cztery budynki
różnią się od siebie. Epoka VI jest jeszcze zamknięta.

## Decyzja

Wszystkie liczby są TYMCZASOWE.

1. **Cztery nowe budynki od VI.1**, a nie ulepszenia Bastionu i Rawelinu. Stare budynki zostają na pasku.
2. **Technologie epoki VI:** O20 Glacis (po O19) stawia Stok, O21 Kazamaty sklepione (po O17) Kazamatę, a O22 Reduty (po O19)
   Redutę i Fort zewnętrzny.
3. **Stok:** kratka 1×1 stawiana odcinkami 1–3 jak fosa, przechodnia, nie spowalnia, nie da się jej zburzyć.
   - Kula, która w ostatnich 3 kratkach przed celem leci nad Stokiem, zadaje budynkowi **75%**. Mnoży się z materiałem,
     a kilka Stoków nie działa mocniej. Bez losowości.
   - Atakujący na Stoku dostaje od strzał i kul obrońcy **+15%**, z każdym poziomem o 5 punktów więcej (35% na VI.5).
4. **Kazamata:** 2×2 w linii muru, kurtyna łączy się z każdej strony, bez grotu. ×400% wytrzymałości, strzały jak baszta
   i 3 działa z O11. O17 jej nie wzmacnia. Ogień stromy (Mangonela, Trebusz, Bombarda) zadaje jej **40%**.
5. **Reduta:** 2×2 poza linią muru, ×300%, ziemna (kule 60%), 1 działo bez strzał. Działa bez Prochowni, ale wymaga O11.
6. **Fort zewnętrzny:** 2×2 poza linią muru, ×350%, ziemny, strzały i 1 działo o zasięgu 12 zamiast 10, z Prochownią. Grot sam
   patrzy od Dworu, bez przycisku i bez pola w zapisie.
7. **Granaty** Grenadiera biją Kazamatę i Redutę za **150%**. Bastion i Fort jak dotąd.
8. **Limity z poziomu Dworu:** Kazamata 2 na VI.1 i o jedną więcej na każdy poziom (6 na VI.5), Reduta i Fort po 1 na VI.1, 2 od VI.3,
   3 na VI.5. Stok bez limitu. Dwór przeskakuje od razu na ostatni poziom epoki ([[ADR/0123-dwor-jeden-poziom-na-epoke|ADR 0123]]),
   więc w praktyce po przejściu obowiązuje 6, 3 i 3.
9. **Koszt bazowy** (Dr/Ka/Ży/Zł, czas): Stok 10/20/5/0, 10 s; Kazamata 150/150/100/12, 70 s; Reduta 130/90/60/6, 50 s; Fort
   140/110/70/8, 60 s. Każdy poziom mieści się w zamku z jednym Magazynem.
10. **Serwer:** migracja `20270305100000_age_six_defense.sql` liczy koszt, czas, technologię, poziom od 26, kształt, nakładanie
    i limity. Wynik bitwy liczy weryfikator tym samym kodem.

## Rozważane opcje

- **Kazamata jako ulepszenie Bastionu:** odrzucona. Bastion po przebudowie straciłby grot i szyję, a plan zamku przestałby pasować.
- **Losowy rykoszet:** odrzucony. Stały procent łatwiej przeczytać z pola bitwy i sprawdzić w powtórce.
- **Stok, który spowalnia albo rani:** odrzucony, to robią już fosy, kolce i Zasieki.
- **Grot Fortu ustawiany przyciskiem:** odrzucony. Fort stoi przed murami, więc kierunek od Dworu jest prawie zawsze dobry.
- **Jeden limit na wszystkie dzieła:** odrzucony, gracz stawiałby tylko najmocniejsze.

## Konsekwencje

- Trebusz i Bombarda celują dziś tylko w mury i bramy, więc na sklepienie Kazamaty działa na razie sama Mangonela.
  Haubicę dopisuje #1089.
- Siła zamku i celu PvP (`Strength.FORTS`, serwerowe `defense_strength`) liczy Kazamatę, Redutę i Fort, a przy okazji także
  Bastion, tym samym wzorem co baszty. Stok się nie liczy, jak fosy.
- Plan ataku po zwiadzie, który nie odsłonił Dworu, rysuje grot Fortu od donżonu. Serwer kierunku nie podaje, bo zdradzałby
  położenie ukrytego Dworu.
- Siłę obrony epoki VI stroi się po #1089, przed otwarciem epoki (#1093). Boty z nowymi budynkami to #1092.
- Nowe reguły zmieniają tylko bitwy z nowymi budynkami, ale wydanie i tak dostaje nowy `sim_version`.
- Zakładka Umocnienia ma 16 budynków, więc w epoce VI jej kafelki stoją w czterech niższych rzędach.
- Liczby pilnują `tests/test_age_six_defense.gd` i `supabase/tests/database/age_six_defense_test.sql`.
- Jeśli cofniemy: usuwamy rodzaje 56–59 z końca list, bo zapis indeksuje je pozycją, i trzy technologie z drzewka.
