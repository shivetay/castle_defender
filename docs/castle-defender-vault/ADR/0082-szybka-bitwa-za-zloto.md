# ADR 0082: Szybka bitwa za złoto

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #260 (ustalenia w komentarzu „Ustalenia” w #260)

## Kontekst

Właścicielka chce, żeby gracz mógł pominąć oglądanie bitwy za złoto i od razu dostać wynik, w PvP, w wyprawie na
zamki-boty i w falach PvE. Bitwa jest deterministyczna (`Battle.step`, [[Serwer]]), więc pominięta bitwa ma ten sam
wynik co obejrzana. Zmienia się tylko czas, po którym gracz go widzi. Klient nie jest zaufany: zmieniony klient zawsze
może policzyć bitwę bez oglądania, a serwer dotąd nie sprawdzał, jak długo trwał atak (fale mają tylko regułę
`wave_too_fast`: wygrana najwcześniej 5 s po starcie, [[ADR/0024-fale-pve-limit-ekonomiczny|ADR 0024]]). Wydatki złota
serwer pilnuje górną granicą `private.ruler_gold_left` ([[Ekonomia i złoto]]).

## Decyzja

1. **Koszt:** stała 5 zł za bitwę (`BattleConfig.QUICK_BATTLE_GOLD`), taka sama w ataku na gracza, wyprawie i fali PvE.
   Liczba jest TYMCZASOWA, do korekty przy balansie.
2. **UI:** przycisk „Pomiń” na pasku bitwy pod „Tempo ×N”, czynny przez całą bitwę. Pierwsze dotknięcie zmienia napis na
   „5 zł?” i pyta na pasku. Dopiero drugie dotknięcie pobiera złoto i kończy bitwę. Przy braku złota przycisk jest
   wyszarzony, a dotknięcie pokazuje tylko komunikat. Przewijanie ×2/×4 działa jak dotąd.
3. **Natychmiast:** po potwierdzeniu klient liczy resztę bitwy (`BattleView.start_skip`, te same kroki
   symulacji) w kolejnych klatkach pod zasłoną z pojedynkiem konnych rycerzy (zmiana z 27.12.2026: liczenie w jednej
   klatce wyglądało na zawieszenie gry). Zasłona stoi co najmniej 1,6 s, a w PvP do odpowiedzi serwera,
   najwyżej 10 s. Wynik, raport i łup idą zwykłą drogą, a dźwięk wyniku gra, gdy zasłona zejdzie.
   Złoto ubywa przy potwierdzeniu i nie wraca.
4. **Gdzie nie ma:** w powtórce obrony, w samouczku (do końca prowadzenia) i w bitwie bez serwera (offline bitwa nic
   nie daje, a serwer nie zobaczyłby opłaty).
5. **Flaga `quick`:** wynik szybkiej bitwy idzie z `"quick": true` (`finish_attack` i koniec fali w `pve_wave`). Serwer
   zapisuje ją w `attacks.quick` i `pve_wave_runs.quick` przed przyjęciem wyniku i odejmuje 5 zł za każdą taką bitwę
   od górnej granicy złota (`private.ruler_gold_left`). Zapis zamku ze złotem ponad granicę dostaje `gold_unbacked`,
   więc klient nie dostanie szybkiej bitwy bez zapłaty.
6. **Reguła tempa ×4 (PvP i wyprawy):** wynik bez `quick`, który przyszedł szybciej niż oglądanie w tempie ×4 od
   zatwierdzenia planu (`finished_at < launched_at + ticks / 120 s − 3 s`, ticki z wyniku workera), worker weryfikacji
   odrzuca (`failed`, bez łupu i skutków). Uczciwy klient tej reguły nie przekroczy. Oszust może tylko poczekać, więc
   nie zyskuje czasu.
7. **Fale PvE:** tylko flaga `quick` jako wydatek złota. Reguła `wave_too_fast` zostaje: raport szybkiej fali pokazuje
   się od razu, a klient wysyła wygraną najwcześniej 5,5 s po przyjęciu startu. Reguły tempa ×4 dla fal nie ma: fala
   nie wysyła ticków, a nagrody z fal są jednorazowe (razem 125 zł).
8. **Bez flagi** z panelu admina ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]).

## Rozważane opcje

- **Stała opłata i reguła tempa ×4 na serwerze** (wybrana): opłata jest egzekwowana granicą złota, a pominięcie bez
  zapłaty nic nie daje.
- **Sama opłata bez reguły czasu:** odrzucona. Zmieniony klient pomijałby bitwy za darmo, a płaciliby tylko uczciwi.
- **Cena zależna od pozostałego czasu bitwy:** odrzucona. Gracz musiałby liczyć, ile zostało, a stała cena jest prostsza
  i od razu widoczna.
- **Wejście na ekranie planu przed startem:** odrzucone. Jedno miejsce (pasek bitwy) wystarczy i nie dubluje UI.
- **Osobna, uproszczona symulacja:** odrzucona w tickecie. Wynik musi być ten sam co po obejrzeniu.

## Konsekwencje

- Gra: nowy, mały wydatek złota. Wynik, łup, gwiazdki i ranking się nie zmieniają.
- Kod: przycisk `Hud.Target.SKIP`, `BattleView.start_skip`, pole `quick` w `AttackFinish.request` i
  `WaveReport.finish_request`, opóźnione wysłanie szybkiej fali (`quick_wave_wait_ms`).
- Serwer: migracja `*_quick_battle.sql` (kolumny `quick`, funkcje `mark_quick_attack` i `mark_quick_wave` tylko dla
  service_role, nowa `ruler_gold_left`, reguła czasu w `submit_verification`) i testy pgTAP. Edge Functions
  `finish_attack` i `pve_wave` przyjmują `quick`.
- Dane graczy: jedna flaga przy ataku i przebiegu fali, kasowana z nimi (retencja ataków, usunięcie konta).
- Na telefonie zostaje do sprawdzenia, jak długo liczy się reszta bitwy pod zasłoną (najwyżej 5400 kroków).

## Dotknięte notatki

- [[Ekonomia i złoto]]: wydatek „Szybka bitwa”.
- [[Interfejs]]: Pomiń na ekranie bitwy.
- [[Otwarte pytania]]: ustalenie z #260.
