# ADR 0207: Rawelin: dzieło 2×2 przed kurtyną, które osłania mur przed kulami

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #1256 (rodzic #112, technologia O16 z [[ADR/0182-epoka-vi-szkielet-cytadela-i-krzywa|ADR 0182]])

## Kontekst

O16 Rawelin jest w drzewku od #1084 z opisem „budynek Rawelin (wkrótce)” i prowadzi do ★ O19, przejścia V → VI.
[[Budynki/Obrona]] opisywała Rawelin jako „trójkątne dzieło przed kurtyną” z poprzednią nazwą „barbakan”, a
[[ADR/0200-barbakan-szyja-przed-brama|ADR 0200]] nazwała go następcą Barbakanu. Obok stoją już Bastion (V, w linii muru,
[[ADR/0139-bastion-grot-i-szyja|ADR 0139]]) oraz Reduta i Fort zewnętrzny (VI, dzieła poza murem,
[[ADR/0180-obrona-epoki-vi-stok-kazamata-reduta-fort|ADR 0180]]). Rawelin musiał się od nich różnić.

## Decyzja

Liczby są TYMCZASOWE.

1. **Nowy budynek**, rodzaj 66 (`BuildingTypes.Kind.RAVELIN`), a nie przebudowa Barbakanu. Barbakan zostaje na pasku.
2. **Osłona kurtyny.** Póki Rawelin stoi, kula, która trafia Mur, Bramę albo basztę, której kratka leży najwyżej 3 kratki
   od kratki Rawelinu (kwadrat 8×8 wokół niego), zadaje **75%**. Drugi rawelin nie wzmacnia efektu, procent mnoży się z materiałem
   i ze Stokiem. Bez losowości.
3. **Kształt.** 2×2 poza linią muru (`is_outwork`): kurtyna się z nim nie łączy, nie ma stanowisk strzelców. Grot sam
   patrzy od Dworu, jak w Forcie zewnętrznym, bez przycisku i bez pola w zapisie. Bez dodatkowego warunku miejsca.
4. **Bitwa.** ×300% wytrzymałości, ziemny (kule 60%). Strzela jak baszta, z O11 jedno działo przy żywej Prochowni, zasięg 10.
5. **Limit** z poziomu Dworu: `[1, 1, 2, 2, 3]` w epoce V, w epoce VI dalej 3.
6. **Poziomy i koszt.** Od poziomu 21 (V.1) po O16, ulepszenia do VI.5 jak Bastion. Koszt bazowy Dr/Ka/Ży/Zł
   `[120, 100, 60, 6]`, czas 50 s.
7. **Serwer** zna koszt, czas, O16, poziom od 21, kształt 2×2 i limit; wynik bitwy liczy weryfikator tym samym kodem.
   Nowe reguły bitwy dostają nowy `sim_version`.
8. **Wygląd** z kodu: trójkątny wał z darnią i ceglaną okładziną czół, paleta AGE_V, 5 poziomów epoki V i 4 stany zniszczeń;
   w epoce VI rysunek V.5.

## Rozważane opcje

- **Nowy budynek z osłoną kurtyny** (wybrana): oddaje historyczną rolę rawelinu (zasłania kurtynę przed baterią
  oblężniczą) i nie dubluje Fortu (zasięg) ani Bastionu (działa w linii muru).
- **Barbakan od poziomu 21 przemianowany na Rawelin**: odrzucona, bo zmieniłby kształt 3×2 przy Bramie i plan zamku.
- **Rawelin jako zwykłe dzieło ze strzałami**: odrzucona, byłby słabszym Fortem zewnętrznym.

## Konsekwencje

- Nowy rodzaj budynku w zapisie (indeks 66), na pasku budowy, w Wiki i w opisie panelu budowy.
- Siła obrony (`Strength.FORTS`, serwerowe `defense_strength`) liczy Rawelin jak Redutę i Fort.
- Generał „Obrońca bastionu” (bastiony i raweliny +15% wytrzymałości) i boty z Rawelinem to osobne tickety.
- Migrację wgrywa CI po merge'u; testy pgTAP pilnują kosztu, O16, poziomu i limitu.

## Dotknięte notatki

- [[Budynki/Obrona]]: wiersz Rawelin z mechaniką i poprzednią nazwą „—”.
- [[Drzewko technologiczne]]: O16 daje budynek Rawelin.
- [[Otwarte pytania]]: Rawelin w „Ustalone”.
