# ADR 0158: Wygląd władcy, ozdoby pod portretem i katalog kosmetyki

- **Status:** przyjęty
- **Data:** 2026-12-14
- **Issue:** #60

## Kontekst

[[ADR/0157-kosmetyka-proporzec-ligi-i-zestawy-portretu|ADR 0157]] ustalił kosmetykę v1: proporzec ligi na Dworze
i zestawy portretu za ligę. Wybór zestawu miał być w Skarbcu, w nowej zakładce „Portret”, a ozdób pod portretem
w v1 nie było. Druga runda ustaleń z #60 (14.12.2026) określa, gdzie gracz wybiera wygląd, skąd biorą się ozdoby
i jak admin widzi katalog.

Fakty z kodu i stanu PR-ów:

- Zakładka „Portret” w Skarbcu jest w PR #1072 (klient), który nie jest jeszcze scalony.
- Proporzec ligi jest w PR #1070, a serwer zestawów (`entitlements`, wybór, pole w `showcase`) w PR #1071. Oba są
  niescalone, na `main` tego nie ma.
- Portret władcy na HUD otwiera dziś okienko władcy ([[ADR/0111-liga-i-sezon-w-grze|ADR 0111]]).
- Katalogu kosmetyki nie ma ani w sklepie (#1069), ani w panelu admina (#1068).

## Decyzja

Zmienia części [[ADR/0157-kosmetyka-proporzec-ligi-i-zestawy-portretu|ADR 0157]]: miejsce wyboru (zakładka „Portret”
w Skarbcu) i listę poza v1 (ozdoby pod portretem wchodzą do v1). Reszta ADR 0157 zostaje bez zmian.

1. **Wybór przy tworzeniu zamku.** Po wyborze władcy w onboardingu pojawia się krok „Wygląd”, ale tylko wtedy,
   gdy gracz ma jakiś element (zestaw albo ozdobę). Ten sam krok pojawia się na ekranie „Nowy sezon” po zerowaniu zamku.
2. **Ekran „Wygląd władcy”.** Portret na HUD otwiera okienko władcy jak dziś. Dotknięcie dużego portretu w okienku
   otwiera ekran „Wygląd władcy” z zestawem, ozdobą i podglądem.
3. **Jedno miejsce wyboru.** Zakładka „Portret” wychodzi ze Skarbca. Jej wybór przechodzi na ekran „Wygląd władcy”
   w PR odbitym od #1072, zanim #1072 trafi do `main`.
4. **Ozdoba pod portretem.** Osobne miejsce na skrzyżowane rogi, flagi albo trąby. Łączy się z dowolnym zestawem
   i można wybrać „bez ozdoby”. Ozdoby nie są częścią zestawu. Kształt z makiety: wariant B, dwa przedmioty
   skrzyżowane pod ostrzem tarczy (górne końce wystają po bokach dolnej części tarczy).
5. **Skąd ozdoby.** Tylko ze sklepu (#1069, za złoto albo gotówkę) i od admina (#1068). Liga ozdób nie daje,
   więc przy rozliczeniu sezonu nic się z nimi nie dzieje. Do czasu sklepu ozdobę ma tylko gracz, któremu nada ją admin.
6. **Gdzie widać ozdobę.** W okienku władcy, na karcie celu, na ekranie „Wygląd władcy” i w onboardingu.
   W rankingu i na HUD ozdoby nie ma.
7. **Katalog dla panelu admina.** Tabela `cosmetic_items` na serwerze: rodzaj, id, kategoria, podkategoria,
   nazwa PL/EN, sposób zdobycia. Kategorie: „Zestawy portretu” (podkategorie Ligowe, Sklepowe) i „Ozdoby pod portretem”
   (Rogi, Flagi, Trąby). Admin tylko czyta. Nowy element dodaje migracja razem z rysunkiem w kodzie.
   Widok listy w `castle_defender_admin` w ramach #1068.
8. **Kolejność.** ADR → makiety ozdób (zaakceptowany wariant B) → serwer (katalog, ozdoby, wybór) → ekran
   „Wygląd władcy” i krok w onboardingu. PR #1071 i #1072 bez rozszerzania zakresu.

## Rozważane opcje

- **Ekran „Wygląd władcy” z dużego portretu w okienku** (wybrana): poczta władcy i Skarbiec zostają na swoim
  miejscu, a ekran wyglądu jest o dwa dotknięcia od HUD-u.
- **Dotknięcie portretu na HUD od razu otwiera ekran wyglądu**: odrzucone. Poczta władcy i Skarbiec byłyby
  o jedno dotknięcie dalej.
- **Ozdoba tylko ze sklepu albo od admina** (wybrana po makiecie): ozdoby to oferta sklepu i nagroda do nadania,
  a liga daje już zestawy portretu. Koszt: przed sklepem ozdobę zobaczy tylko gracz, któremu nada ją admin.
- **Ozdoba za ligę** (rogi od Kamiennej, flagi od Stalowej, trąby od Cesarskiej): odrzucone po makiecie, decyzja
  właścicielki.
- **Wariant A, przedmioty skrzyżowane za tarczą**: odrzucone po makiecie na rzecz wariantu B pod tarczą.
- **Ozdoba jako część zestawu**: odrzucone. Właścicielka chce swobodnego łączenia.
- **Zostawić też zakładkę „Portret” w Skarbcu**: odrzucone. Byłyby dwa miejsca wyboru.
- **Admin edytuje katalog**: odrzucone. Każdy element wymaga kodu rysującego, więc nowe elementy przychodzą migracją.
- **Ozdoba w rankingu i na HUD**: odrzucone. Wiersz rankingu ma 26 px, bez miejsca na ozdobę.

## Konsekwencje

- Nowa tabela `cosmetic_items` z RLS i testami pgTAP (skill `supabase-security`). Zapis tylko migracją, admin ma
  odczyt. Tabela katalogu nie zawiera danych osobowych.
- Ozdoby kupione w sklepie albo nadane przez admina zapisuje się w `entitlements` (ADR 0157). Odebrać je może tylko
  zwrot pieniędzy albo poprawka admina, tak jak zestawy.
- Ozdoby i zestawy nie zmieniają statystyk.
- Dane gracza: dochodzą odblokowane ozdoby i wybór wyglądu w `showcase`. Kasują się z kontem.
- Wiki w Ustawieniach dostaje opis ekranu „Wygląd władcy” i ozdób. Przy zmianie wiki poprawia się `tests/test_wiki.gd`.
- Dalej: makiety ozdób do akceptacji przed kodem rysującym, tickety #1068 (admin, katalog i ozdoby z admina)
  i #1069 (sklep).

## Dotknięte notatki

- [[Roadmapa do 1.0]]: ozdoby pod portretem w v1, wybór na ekranie „Wygląd władcy”.
- [[Ekonomia i złoto]]: ozdoby tylko w sklepie i od admina.
- [[Otwarte pytania]]: ustalenia drugiej rundy i decyzja po makiecie (wariant B, bez ozdób za ligę).
