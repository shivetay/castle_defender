# ADR 0116: Płatności Google Play: złoto za PLN, trwałe odblokowania, weryfikacja na serwerze

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]] (pkt 2: Jarl i Konung bez czekania na dane z Sezonu 1)
- **Data:** 2026-12-07
- **Issue:** #174

## Kontekst

Sklep w Targu ma dziś darmowe oferty z odnowieniem ([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]],
[[ADR/0053-sklep-pakiety-i-skrocenie-budowy|ADR 0053]]) i oferty za reklamę z weryfikacją SSV oraz flagą `ads`
([[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]]). [[Ekonomia i złoto]] i [[Model wydania]] przewidują
dobrowolne zakupy przez Google Play Billing, ale bez ustaleń: co się sprzedaje, jak to się ma do resetu sezonu
([[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]]), do PvP i do zwrotów. Generał ze sklepu kosztuje
dotąd tylko złoto z gry ([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]], pkt 4). Klient nie jest
zaufany ([[Serwer]]). Właścicielka prowadzi JDG, profil płatności w Play Console jeszcze nie istnieje.

## Decyzja

1. **Co się sprzedaje.** Za prawdziwe pieniądze (PLN, Google Play Billing) docelowo: złoto, nowi generałowie dostępni
   tylko za pieniądze, władcy z osobnej puli „kupieckiej” i kosmetyka. **v1 to tylko złoto** i cała infrastruktura
   zakupów. Generałowie, władcy i kosmetyka mają osobne tickety.
2. **Bez przewagi za pieniądze.** Za pieniądze nie ma nic, co daje przewagę nad graczem niepłacącym. Rzeczy unikalne
   za pieniądze są dozwolone, ale równe: płatny generał ma perk w budżecie generałów swojej epoki (inny bok, nie plus
   bez minusa), zajmuje miejsce w limicie 3 i awansuje na zwykłych zasadach. Władcy z nagród lig
   ([[ADR/0112-wladcy-odblokowania-draft-wybor-na-sezon|ADR 0112]]) nie są na sprzedaż; władcy kupieccy to osobna pula
   z perkiem w tym samym budżecie (plus i wyraźny minus), po danych z Sezonu 1.
3. **Paczki złota v1:** 3 produkty jednorazowe (consumable) po 50, 150 i 400 zł. Ceny w Play Console, TYMCZASOWE:
   4,99, 12,99 i 29,99 PLN. Każda paczka ma limit 3 zakupów w tygodniu, ustawiany per oferta w panelu admina.
4. **Limit sezonu:** najwyżej 500 kupionego złota na gracza w sezonie (TYMCZASOWE), w tabeli konfiguracji zmienianej
   w panelu admina. Pilnuje go serwer przed zakupem i przy weryfikacji.
5. **Reset sezonu.** Złoto kupione za PLN przepada z resetem jak każde inne. 48 h przed końcem sezonu serwer nie
   sprzedaje płatnych ofert, a karta oferty pokazuje „Do końca sezonu: X dni”. Opis produktu i regulamin mówią wprost,
   że zasoby trwają do końca sezonu.
6. **Trwałe odblokowania.** Rzeczy trwałe (płatny generał, później władca kupiecki i kosmetyka) zapisuje serwer
   w tabeli odblokowań (`entitlements`) i przechodzą przez sezony jak dziedzictwo. Płatny generał w nowym sezonie jest
   dostępny od startu, od poziomu 1. Schemat v1 od razu przewiduje tę tabelę.
7. **Oferty.** Płatna oferta to wiersz `shop_offers` z `play_product_id`, w osobnej grupie, z panelu admina. Oferty
   płatne i oferty za reklamę są osobne (bez wspólnej karty z dwoma przyciskami).
8. **Konto.** Kupować może tylko gracz zalogowany kontem Google
   ([[ADR/0032-logowanie-google-przez-credential-manager|ADR 0032]]); bez logowania „Kup” otwiera logowanie.
   Do Google trafia `obfuscatedAccountId` = SHA-256 z `user_id`, bez e-maila.
9. **Weryfikacja na serwerze.** Klient tylko uruchamia zakup i wysyła `purchaseToken`. Edge Function sprawdza token
   w Google Play Developer API (produkt, stan, konto), przyznaje nagrodę raz na token (unikalny `purchase_token`),
   złoto przez `castle_loot_pending` i wlicza je do `private.ruler_gold_left`, potem potwierdza (consume) zakup po
   stronie serwera. Klucz konta serwisowego jest tylko w sekrecie Edge Function (`GOOGLE_PLAY_SA`). Projekt Google
   Cloud ten sam co przy logowaniu Google.
10. **Zwroty.** Serwer odbiera Real-time Developer Notifications (Pub/Sub) i oznacza zakup jako `refunded`. Zwrot za
    złoto niczego nie zabiera z zamku. Zwrot za trwałe odblokowanie zabiera to odblokowanie. Po 3 zwrotach w sezonie
    serwer blokuje graczowi zakupy; odblokowuje admin. Panel admina pokazuje zakupy i zwroty.
11. **Flaga `purchases`** z panelu admina (rodzaj feature), domyślnie wyłączona. Bez niej gra nie pokazuje płatnych
    ofert, a serwer nie przyjmuje nowych zakupów. Zakup już opłacony przechodzi zawsze.
12. **Wtyczka Androida:** oficjalny `GodotGooglePlayBilling` (MIT), wydanie w `addons/` z licencją, wersją
    i commitem upstreamu w opisie commita. Najpierw osobny mały PR sprawdza eksport APK na Godot 4.7; gdy nie działa,
    wracamy do własnego addonu `dunhold_billing` (osobna decyzja).
13. **Kolejność PR-ów** (stos jak w ADR 0074): wtyczka (próba eksportu), serwer (migracja, Edge Function, RTDN,
    pgTAP), klient (Targ i karta oferty), panel admina (`castle_defender_admin`: produkt, limity, zakupy i zwroty).
    Prawdziwe testy w zamkniętych testach (#37) z testerami licencji.
14. **Poza v1:** subskrypcje, karta miesięczna, przepustka sezonowa, „bez reklam” (reklamy i tak są dobrowolne),
    bonus za pierwszy zakup, losowe paczki (nigdy).

## Rozważane opcje

- **Złoto w v1, trwałe rzeczy osobno** (wybrana): najmniej projektu gry naraz, a cała infrastruktura (weryfikacja,
  zwroty, flaga, odblokowania) powstaje raz.
- **Złoto i paczki surowców / skrócenie budowy za PLN**: odrzucone; złoto i tak kupuje czas i wygodę.
- **Ci sami generałowie sklepowi za złoto albo za PLN**: odrzucone; właścicielka chce nowych generałów tylko za
  pieniądze, ograniczonych zasadą „unikalne, ale równe”.
- **Sprzedaż władców z nagród lig**: odrzucone; odbiera wartość nagrodom za ligę i pozwala kupić najlepszy start.
- **Sprzedaż do końca sezonu bez ostrzeżenia**: odrzucone; kupione złoto przepada z resetem i rodzi zwroty.
- **Zakupy bez logowania Google**: odrzucone; konto anonimowe ginie z reinstalacją razem z zakupami.
- **Zwrot zabiera złoto (saldo na minus)**: odrzucone; złoto zwykle jest wydane, a blokada po 3 zwrotach wystarcza.
- **Własny addon `dunhold_billing`**: odrzucony na start na rzecz oficjalnej wtyczki; zostaje jako zapas.
- **Bez flagi**: odrzucone; produkty w Play Console i profil płatności powstaną później niż kod.

## Konsekwencje

- Nowe usługi Google (Play Billing, Play Developer API, Pub/Sub) i nowa zależność (Play Billing Library we wtyczce).
  Do Google trafia skrót id gracza i dane zakupu; opis idzie do PR i polityki prywatności (#65).
- Nowe dane gracza: zakupy, zwroty i odblokowania. RLS: gracz czyta tylko swoje, zapis wyłącznie z `service_role`;
  testy pgTAP. Zakupy (dowody księgowe) i usuwanie konta trzeba pogodzić: do ustalenia w tickecie serwera.
- ADR 0055, pkt 4 zostaje dla generałów ze sklepu za złoto; generałowie tylko za PLN dochodzą według pkt 2 i 6 tutaj.
- [[Roadmapa do 1.0]]: kosmetykę będzie też można kupić, obok tej zdobywanej w lidze i wydarzeniach.
- Dalej: specyfikacja v1 i sub-issues, lista kroków w Play Console i Google Cloud dla właścicielki, osobne tickety:
  płatni generałowie (plan postaci), władcy kupieccy, kosmetyka. Rozliczenie podatkowe (VAT przy sprzedaży przez
  Google Ireland, stawka ryczałtu) właścicielka potwierdza z księgową.

## Dotknięte notatki

- [[Ekonomia i złoto]]: sekcja „Reklamy i zakupy”, wymagania backendu i otwarte pytania o ceny, zwroty, UI i termin.
- [[Model wydania]]: co się kupuje za pieniądze.
- [[Roadmapa do 1.0]]: kosmetyka także do kupienia.
- [[Władca i generałowie]]: generałowie tylko za PLN i władcy kupieccy.
- [[Otwarte pytania]]: zakupy w grze przeniesione do „Ustalone”.
