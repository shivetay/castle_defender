# ADR 0209: Krótsza budowa z technologii (Cechy rzemieślnicze i Manufaktury)

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #1249, #1251

## Kontekst

Drzewko miało G9 Cechy rzemieślnicze (epoka III, budowa −10%) i G14 Manufaktury (epoka V, budowa −15%) bez zasady, czy
się sumują i jak łączą się z perkiem Budowniczy (−10%, [[ADR/0002-perki-wladcy-z-technologii|ADR 0002]]). Serwer
odrzucał każdy zapis zamku szybszy niż 90% czasu budowy, więc G9 z Budowniczym (81%) odpadałoby jako `build_too_fast`.

## Decyzja

1. **G9 daje −10%, a G14 dokłada 3 punkty** (razem −13%). Decyzja właściciela zamiast −15% z notatki.
2. **Technologie sumują się ze sobą, a wynik mnoży się** z Budowniczym i z Komesem: z Budowniczym 0,90 × 0,87 = 78,3%.
3. Skrócenie obejmuje nowe budynki i ulepszenia, także Dwór. Liczy się w chwili zlecenia: kolejka się nie przelicza.
4. Koszt i czas badań ze wzoru ([[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]]), bez złota i bez ★.
5. **Serwer liczy limit z technologii zapisanych w zamku** (`private.build_time_cut`), a nie jednym luźniejszym limitem.
   Perku Budowniczy dalej nie sprawdza: każdy zamek ma limit 90%, jak dotąd.

## Odrzucone

- Sumowanie wszystkiego z perkiem (−23%): inaczej niż Budowniczy z Komesem.
- Stały limit 78,3% dla wszystkich: dawałby zapas oszustowi bez technologii.

## Konsekwencje

- Migracja `*_guilds_manufactories.sql` musi być na produkcji przed wydaniem gry.
- Zapis, w którym G9 albo G14 właśnie się skończyła, liczy cały odstęp od poprzedniego zapisu z krótszym czasem.

## Dotknięte notatki

- [[Drzewko technologiczne]]: G9 i G14.
- [[Progresja budowy]]: skrócenie czasu z technologii.
