# Model wydania

Gra jest darmowa, a jedyne reklamy to reklamy z nagrodą, które gracz włącza sam przyciskiem. Nie ma bannerów ani reklam pełnoekranowych pokazywanych automatycznie.

Od 29.11.2026 obok reklam są też dobrowolne zakupy w grze. Kupuje się złoto, które daje czas, wygodę i alternatywne ścieżki, ale nie siłę ponad graczy niepłacących: [[Ekonomia i złoto]]. Później także rzeczy unikalne, ale równe: generałowie tylko za pieniądze, władcy kupieccy i kosmetyka ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).

| Nagroda za obejrzenie | Efekt | Limit dziennie |
| --- | --- | --- |
| Przyspieszenie budowy | −25% pozostałego czasu (min. −15 min) jednej budowy lub badania | 6 |
| Szybsze zbieranie surowców | ×2 produkcji wybranego surowca przez 1 h | 3 |
| Skrócenie czasu do ataku | natychmiastowe uzupełnienie oddziałów po poprzedniej bitwie | 3 |
| Wywiad o przeciwniku | talon: następny zwiad na gracza bez kosztu i z pewnym sukcesem (najwyżej jeden czeka) | 3 |
| Sabotaż | jedna wroga wieża zaczyna bitwę z −30% wytrzymałości albo pułapki uruchamiają się 10 s później | 2 |
| Ochrona magazynu | 60% zamiast 50% surowców chronionych przed łupem na 8 h; atakujący jej nie widzi | 1 |

## Zasady uczciwości
- Reklamy przyspieszają, ale nie omijają wymagań: nie da się przeskoczyć poziomu, wymaganych technologii przejścia ani przejścia epoki (#34).
- Sabotaż nie działa na donżon (także w VI). Kontrwywiad obrońcy zmniejsza jego efekt o połowę, a raport pokazuje obrońcy, że sabotaż był użyty.
- Nagroda jest przyznawana dopiero po potwierdzeniu obejrzenia przez serwer ([[Backend PvP]]).
- W MVP tylko przyspieszenie budowy i surowców; nagrody PvP dochodzą razem z PvP. Wywiad (talon) i ochrona magazynu działają od #636 i #638, poza łącznym limitem reklam na dobę z panelu, na start 30 ([[ADR/0151-laczny-limit-reklam-z-panelu|ADR 0151]]) ([[ADR/0144-nagrody-pvp-za-reklame-talon-i-ochrona-magazynu|ADR 0144]]). Zamek z G11 albo Magazynem kazamatowym reklamy ochrony już nie dostaje, bo sam chroni więcej ([[ADR/0233-ochrona-zapasow-spichlerz-i-magazyn-kazamatowy|ADR 0233]]).
- Nagrody za reklamy ustawia panel admina jako oferty sklepu z limitem doby: sztywna ilość złota albo surowca, pakiet, skrócenie budowy o minuty albo o procent z minimum i ×2 produkcji wybranego surowca. Łącznie najwyżej 30 reklam na dobę (Europe/Warsaw, [[ADR/0149-lacznie-30-reklam-na-dobe|ADR 0149]]). Na start w panelu są dwie oferty z tabeli wyżej: przyspieszenie (tylko budowa, bez badań) i ×2 surowca. Kolejna reklama na ten sam surowiec przedłuża okno ×2, a mnożnik się nie kumuluje [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]].

## Wydania, sezony i 1.0
- Do startu Sezonu 1 epoki wychodzą, gdy są gotowe. Od Sezonu 1 nowa epoka i zmiana symulacji wchodzą tylko na start sezonu, bez flagi; wydanie w przerwie (co najmniej 10 dni): zamknięte testy, rollout etapowy, `min_code` przed startem. [[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]]
- Sezon 1 startuje we wczesnym dostępie po progu aktywności PvP (TYMCZASOWE: 30 graczy × 3 ataki tygodniowo przez 2 tygodnie), prawdopodobnie w maju 2027 (wcześniej plan na styczeń; termin może się przesunąć). Zeruje zamki; gracze wiedzą o tym z Google Play, Poczty i Wiki, a aktywni testerzy dostają odznakę „Założyciel”.
- Premiera 1.0 to start Sezonu 2, bez dodatkowego resetu. Kryteria: zamknięte #137, jeden pełny sezon bez anulowania, zdrowe Android Vitals. Kolejne epoki to wersje 1.x.
- Płatności (flaga `purchases`) najwcześniej ze startem Sezonu 1 i tylko na start sezonu.

Powiązane: [[Progresja budowy]], [[Zwiad i kontrwywiad]], [[Ekonomia i złoto]]
