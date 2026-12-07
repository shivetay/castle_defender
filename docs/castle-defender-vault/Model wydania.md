# Model wydania

Gra jest darmowa, a jedyne reklamy to reklamy z nagrodą, które gracz włącza sam przyciskiem. Nie ma bannerów ani reklam pełnoekranowych pokazywanych automatycznie.

Od 29.11.2026 obok reklam są też dobrowolne zakupy w grze. Kupuje się złoto, które daje czas, wygodę i alternatywne ścieżki, ale nie siłę ponad graczy niepłacących: [[Ekonomia i złoto]]. Później także rzeczy unikalne, ale równe: generałowie tylko za pieniądze, władcy kupieccy i kosmetyka ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]).

| Nagroda za obejrzenie | Efekt | Limit dziennie |
| --- | --- | --- |
| Przyspieszenie budowy | −25% pozostałego czasu (min. −15 min) jednej budowy lub badania | 6 |
| Szybsze zbieranie surowców | ×2 produkcji wybranego surowca przez 1 h | 3 |
| Skrócenie czasu do ataku | natychmiastowe uzupełnienie oddziałów po poprzedniej bitwie | 3 |
| Wywiad o przeciwniku | pełny zwiad bez kosztu albo odsłonięcie wszystkich pułapek | 3 |
| Sabotaż | jedna wroga wieża zaczyna bitwę z −30% wytrzymałości albo pułapki uruchamiają się 10 s później | 2 |
| Ochrona magazynu | +10% surowców chronionych przed łupem na 8 h | 1 |

## Zasady uczciwości
- Reklamy przyspieszają, ale nie omijają wymagań: nie da się przeskoczyć poziomu, wymaganych technologii przejścia ani przejścia epoki (#34).
- Sabotaż nie działa na donżon (w VI cytadelę). Kontrwywiad obrońcy zmniejsza jego efekt o połowę, a raport pokazuje obrońcy, że sabotaż był użyty.
- Nagroda jest przyznawana dopiero po potwierdzeniu obejrzenia przez serwer ([[Backend PvP]]).
- W MVP tylko przyspieszenie budowy i surowców; nagrody PvP dochodzą razem z PvP.
- Nagrody za reklamy ustawia panel admina jako oferty sklepu z limitem doby: sztywna ilość złota albo surowca, pakiet, skrócenie budowy o minuty albo o procent z minimum i ×2 produkcji wybranego surowca. Łącznie najwyżej 15 reklam na dobę (Europe/Warsaw). Na start w panelu są dwie oferty z tabeli wyżej: przyspieszenie (tylko budowa, bez badań) i ×2 surowca. Kolejna reklama na ten sam surowiec przedłuża okno ×2, a mnożnik się nie kumuluje [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]].

Powiązane: [[Progresja budowy]], [[Zwiad i kontrwywiad]], [[Ekonomia i złoto]]
