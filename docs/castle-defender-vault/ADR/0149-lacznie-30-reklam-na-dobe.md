# ADR 0149: Łącznie 30 reklam z nagrodą na dobę

- **Status:** zastąpiony przez [[ADR/0151-laczny-limit-reklam-z-panelu|ADR 0151]]
- **Data:** 2026-12-12
- **Zmienia:** [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]] (punkt 7: łączny limit 15 reklam na dobę)

## Kontekst

[[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]] ustalił dwa poziomy limitów reklam z nagrodą: `daily_limit`
na ofertę (panel admina) i łącznie 15 reklam na gracza w dobie Europe/Warsaw (AD_DAILY_TOTAL, na stałe w funkcjach
`ad_start`, `ad_grant` i `ad_catalog`). Pieczęć ([[ADR/0128-wlasna-oferta-pieczeci-reklamy|ADR 0128]]), talon na zwiad
i ochrona magazynu ([[ADR/0144-nagrody-pvp-za-reklame-talon-i-ochrona-magazynu|ADR 0144]]) są poza łącznym limitem.

Właścicielka uznała 15 za za mało. Rozważała usunięcie łącznego limitu.

## Decyzja

- **Łączny limit to 30 reklam na gracza w dobie** (AD_DAILY_TOTAL = 30). Doba, wyjątki (pieczęć, talon, ochrona)
  i limit `daily_limit` każdej oferty bez zmian.
- Nowa migracja `20270202100000_ad_daily_total_30.sql` przepisuje trzy funkcje z tą samą sygnaturą; zmienia się tylko
  liczba. Klient ma tę samą liczbę w `AdNet.TOTAL_LIMIT` (zapas, gdy katalog jej nie poda).

## Konsekwencje

- Gracz może dziennie obejrzeć do 30 reklam z Targu, o ile pozwalają limity ofert. Faktyczną liczbę i tak ustawia
  panel admina przez `daily_limit` ofert (start: 6 + 3 = 9), bez wydawania gry.
- Odrzucone: brak łącznego limitu. Każda reklama daje nagrodę, więc bez górnej granicy najwytrwalsi zbierają bez
  końca, a dziesiątki reklam dziennie od jednego gracza AdMob może uznać za nieprawidłowy ruch i ograniczyć
  wyświetlanie reklam całemu kontu.
- Starszy klient ze stałą 15 dostaje liczbę z `ad_catalog`, więc pokazuje 30; stała to tylko zapas.
