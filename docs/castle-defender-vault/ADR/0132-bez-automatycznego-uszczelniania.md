# ADR 0132: Bez automatycznego uszczelniania umocnień

- **Status:** przyjęty
- **Data:** 2026-12-10
- **Issue:** #985

## Kontekst

Od #209 gra sama domykała krótkie luki w umocnieniach. Po ukończeniu wieży, bramy, Hurdycji albo odcinka wału lub
palisady klient stawiał do 2 kratek (`BuildGrid.SEAL_MAX`) tego samego umocnienia na prostej między odcinkiem a bramą
albo wieżą (`BuildGrid.seal_after_place`). Kratki dostawały poziom odcinka i były darmowe.

Serwer o tym nie wiedział. Bilans zapisu zamku (`private.build_flow`) liczył je jak zwykłą budowę, a tolerancja to
5 minut produkcji plus kredyt. Przy niskiej produkcji 3–4 kratki ją przekraczały. 10.12.2026 zamek „Wadowice” po
ukończeniu 2 wież dostał 4 darmowe kratki palisady, za które serwer policzył 80 drewna i 20 kamienia. Zapis odpadł
z `economy_too_fast`, telefon pobrał zamek sprzed ukończenia wież, wieże skończyły się znowu i pętla 422 trwała bez
końca (#985, por. #499).

## Decyzja

Gra nie domyka luk sama. Ukończenie wieży, bramy, Hurdycji ani odcinka nie dostawia żadnej kratki. Gracz stawia każdą
kratkę umocnienia sam (pojedyncza kratka, odcinek, strzałki) i płaci za nią jak za budowę. Luki wskazuje Kasztelania
(Sprawdź szczelność, Domknij wskazaną lukę, #199).

Zostają: wykrywanie luk (`is_fort_gap`, `SEAL_MAX` jako najdłuższa wykrywana luka do bramy albo wieży) i przyklejanie
stawianej kratki do pobliskiej luki (`placement_for`). Serwer bez zmian.

## Rozważane opcje

- **Usunąć automatyczne uszczelnianie** (wybrana): klient i serwer liczą tak samo bez nowej reguły na serwerze.
  Gracz ma już Kasztelanię, pojedynczą kratkę i strzałki.
- **Darmowe kratki, rozpoznawane przez serwer**: serwer odtwarza geometrię uszczelnienia (proste do 2 kratek między
  odcinkiem a wieżą lub bramą ukończonymi w tym zapisie). Odrzucone: druga kopia reguły w SQL, która musi zgadzać się
  z GDScript, a każdy rozjazd znowu blokuje zapisy.
- **Limit darmowych kratek na ukończony budynek, bez geometrii**: odrzucone, bo zmodowany klient stawiałby darmowe
  mury w dowolnym miejscu.
- **Płatne uszczelnianie**: klient pobiera koszt kratek przy ukończeniu. Odrzucone przez właścicielkę: pobieranie
  zasobów bez decyzji gracza.

## Konsekwencje

- Gra: po ukończeniu wieży albo bramy obok krótkiej luki luka zostaje. Gracz domyka ją sam albo przez Kasztelanię.
- Kod: znikają `seal_after_place`, `seal_toward_anchors`, `seal_walls_to_anchor`, `_seal_hits_parallel_tower`
  i ich wywołania w `place_kind` i `BuildQueue.update`. Zamki-boty i symulacja bitwy bez zmian (generator botów nie
  korzystał z uszczelniania).
- Dane i bezpieczeństwo: bez zmian w zapisie i w Supabase. Kratki postawione dawniej za darmo zostają w zamkach.
- Stare APK (do 0.14.1) dalej uszczelniają. Po wydaniu z poprawką podnosimy `client_versions.recommended_code`, a do
  tego czasu zablokowanych graczy odblokowuje się kredytem w `castles.economy_credit`, każdego za zgodą właścicielki.
- Wyjście z pętli 422 i „Zacznij od nowa” przy odrzucanych zapisach zostają w #499.

## Dotknięte notatki

- [[Budynki/Obrona]]: zdanie, że gra nie domyka luk sama, a luki wskazuje Kasztelania.
