# ADR 0193: Zasieki stawiane odcinkami 1–3 kratek

- **Status:** przyjęty
- **Data:** 2026-12-19
- **Issue:** brak (zgłoszenie właścicielki; zmienia punkt 1 [[ADR/0092-czestokol-rani-konnice|ADR 0092]], #390)

## Kontekst

[[ADR/0092-czestokol-rani-konnice|ADR 0092]] zostawił Zasieki (dawniej Częstokół) jako pojedynczą kratkę, bo tak mówił ticket #390.
Sąsiednie Zasieki tworzą jeden pas, więc gracz stawiał je po kolei, a każda kratka zajmowała miejsce w kolejce budowy. Wał, palisada
i fosy mają odcinki 2–3 kratek, a potem dostał je też Stok ([[ADR/0180-obrona-epoki-vi-stok-kazamata-reduta-fort|ADR 0180]]).
Zasieki były jedynym przechodnim umocnieniem bez odcinków.

## Decyzja

1. Zasieki stawia się odcinkami **1, 2 albo 3 kratek** jednym zleceniem, poziomo albo pionowo, na zasadach fos.
2. Materiały i czas ×długość, dopłata **0/1/3 złota** (`BuildConfig.SEGMENT_GOLD`). Odcinek 3 kratek na II.1 to 510 Dr, 255 Ży i 3 Zł.
3. Odcinek ulepsza się i rozbiera w całości, najwyżej do II.5, i ma jeden rodzaj.
4. W bitwie nic się nie zmienia: każda kratka jest osobnymi Zasiekami 1×1 z tymi samymi obrażeniami i spowolnieniem.
5. Serwer (migracja `20270504100000_stakes_segments.sql`) zna odcinki rodzaju 48 i liczy każdą nową kratkę od poziomu 6.

## Rozważane opcje

- **Odcinki jak fosa** (wybrana): te same przyciski i ceny co przy innych umocnieniach, mniej zleceń w kolejce.
- **Pojedyncze kratki** (dotąd): odrzucona, pas Zasieków wymagał wielu zleceń.

## Konsekwencje

- Migrację wgrywa się przed wydaniem klienta. Starszy klient stawia pojedyncze kratki i liczy się jak dotąd.
- Już stojące pojedyncze Zasieki nie łączą się w odcinki.
- Bez nowych danych o graczu i bez zmiany formatu zapisu.
- Liczby pilnują `tests/test_stakes.gd`, `tests/test_moat_segments.gd` i `supabase/tests/database/stakes_segments_test.sql`.

## Dotknięte notatki

- [[Budynki/Obrona]]: wiersz Zasieki i akapit o odcinkach.
