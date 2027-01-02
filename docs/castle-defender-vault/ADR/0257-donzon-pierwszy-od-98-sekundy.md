# ADR 0257: Donżon pierwszy od 98. sekundy bitwy

- **Status:** przyjęty
- **Data:** 2027-01-02
- **Issue:** brak (zgłoszenie właścicielki po obronie z 1.01.2027)

## Kontekst

Od 98. sekundy atakujący nie bierze Gospodarki ani Wytwórców ([[ADR/0197-donzon-przed-gospodarka-i-polowa-bitwy|ADR 0197]],
[[ADR/0240-pas-bez-zabudowy-wokol-mapy|ADR 0240]]), ale baszty ([[ADR/0094-priorytety-celow-atakujacego|ADR 0094]]) i pościg
za wrogiem nie miały limitu. W powtórce ataku z 1.01.2027 (wersja 0.33.0, suma kontrolna zgodna z serwerem) wojownicy
z toporem wyszli z wieży oblężniczej w 2:37 i do końca bitwy (3:08) burzyli basztę i palisady zamiast iść na donżon.

W tej samej bitwie łucznicy z rozkazem Ostrzał stali przed zamkniętą bramą bez strzału, aż uciekli. Droga na postój
prowadziła przez umocnienie, a marsz na postój umocnień nie burzył.

## Decyzja

- **Od 98. sekundy** (`BattleConfig.KEEP_FIRST_S`, dawniej `ECONOMY_LIMIT_S`) piechota lekka, ciężka i strzelcy biją tylko
  wroga w zasięgu ciosu albo strzału, a poza tym idą na donżon. Nie biorą baszt (trzymana przepada), Gospodarki
  ani Wytwórców i nie gonią wroga, którego tylko widzą.
- Umocnienie albo budynek na ścieżce do donżonu burzą jak dotąd.
- **Rozkaz gracza zostaje.** Oddział ze wskazanym budynkiem albo innym manewrem najpierw go kończy, a potem idzie na donżon.
  Dotyczy to też Ostrzału: po upadku celu oddział bez linii marszu stał do końca bitwy, a teraz od 98. sekundy rusza.
- **Ostrzał burzy umocnienie na drodze na postój** przez całą bitwę, także na postój ręczny.
- Bez zmian: konnica, jednostki specjalne i machiny (mają własne cele) oraz Harcownik (nie bije budynków, więc goni dalej).

## Rozważane opcje

- **Bez baszt i bez pościgu** (wybrana): najmocniejsza gwarancja, że armia dojdzie do donżonu.
- **Tylko bez baszt**: odrzucona, obrońcy dalej odciągaliby armię od donżonu.
- **Od 128. sekundy**: odrzucona, na donżon zostaje tylko 60 s.
- **Także od zobaczenia donżonu**: odrzucona, baszty przy donżonie prawie zawsze by stały i strzelały.
- **Donżon ważniejszy od rozkazów**: odrzucona, plan gracza ma pierwszeństwo.

## Konsekwencje

- Po 98. sekundzie baszty i dalecy strzelcy rażą idącą armię bez odpowiedzi.
- Wynik bitwy zmienia się dla tych samych danych, więc zmiana idzie z nową wersją gry i nowym packiem weryfikacji
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).
- Dotyczy ataków graczy, botów i fal PvE. Bez nowych danych gracza i bez zmian w Supabase.
- Testy: `tests/test_attack_targets.gd`, `tests/test_attack_plan.gd`.

## Dotknięte notatki

- [[Manewry i zadania]]: kolejność celów i Ostrzał.
- [[Otwarte pytania]]: wpis w „Ustalone”.
