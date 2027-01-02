# ADR: decyzje projektowe

Każda decyzja trudna do odwrócenia albo zmieniająca projekt gry ma tu swój plik
`NNNN-krotki-opis.md`. Zapisuje go i aktualizuje dotknięte notatki skill `adr`
(`.claude/skills/adr/SKILL.md`). Przyjętego ADR-a się nie przepisuje: nowa decyzja dostaje nowy
numer, a stary zmienia tylko status na „zastąpiony przez”.

| Nr | Decyzja | Status | Issue |
|---|---|---|---|
| [[ADR/0001-grillowanie-i-adr-w-pracy-z-ai\|0001]] | Grillowanie i ADR w pracy z AI | przyjęty | brak |
| [[ADR/0002-perki-wladcy-z-technologii\|0002]] | Perki władcy z technologii zamiast wyboru z listy | przyjęty | #308 |
| [[ADR/0003-historia-obron-z-nickiem-i-sila-napastnika\|0003]] | Historia obron z nickiem atakującego i siłą jego armii | przyjęty | #328 |
| [[ADR/0004-sila-celu-pvp-przedzial-z-serwera\|0004]] | Siła celu PvP jako przedział liczony przez serwer | przyjęty | #293 |
| [[ADR/0005-rozmiary-budynkow\|0005]] | Różne rozmiary budynków, stare budynki w zapisanym obrysie | przyjęty | #340 |
| [[ADR/0006-wymuszenie-aktualizacji-wersji-klienta\|0006]] | Wymuszenie aktualizacji wersji klienta | przyjęty | #336 |
| [[ADR/0007-strefa-obrony-z-dworu-i-technologii\|0007]] | Strefa obrony rośnie z Dworem i technologią O25 | przyjęty | #342 |
| [[ADR/0008-wersja-symulacji-ataku-z-klienta\|0008]] | Atak PvP tylko z wersją symulacji wspieraną na serwerze | przyjęty | #354 |
| [[ADR/0009-model-balansu-epok-ciagla-krzywa\|0009]] | Model balansu epok: ciągła krzywa kosztu i czasu, premie do poziomu 10 | przyjęty | #262 |
| [[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce\|0010]] | Dobór PvP, zwiad i atak tylko w tej samej epoce | przyjęty | #383 |
| [[ADR/0011-budynki-epoki-ii-od-poziomu-6\|0011]] | Budynki epoki II startują od poziomu 6, pierwszy Młyn | przyjęty | #102 |
| [[ADR/0012-powiadomienia-push-fcm\|0012]] | Powiadomienia push o ataku przez FCM, koniec budowy lokalnie | przyjęty | #30 |
| [[ADR/0013-premie-szkolenia-fosy-i-kopca-w-epoce-ii\|0013]] | Premie szkolenia, kolców w fosie i Kopca w epoce II | przyjęty | #387 |
| [[ADR/0014-sklep-darmowe-oferty-z-odnowieniem\|0014]] | Sklep w Targu: darmowe oferty z odnowieniem, przyznawane przez serwer | przyjęty | #408 |
| [[ADR/0015-postep-kampanii-botow-na-serwerze\|0015]] | Postęp kampanii zamków-botów na serwerze | przyjęty | #386 |
| [[ADR/0016-weryfikacja-atakow-na-zamki-boty\|0016]] | Weryfikacja ataków na zamki-boty na serwerze | przyjęty | #413 |
| [[ADR/0017-obrona-murow-strzelcy-i-piechota\|0017]] | Obrona murów: jawne zadanie dla strzelców i piechoty | przyjęty | #399 |
| [[ADR/0018-porzucony-atak-rozstrzyga-serwer\|0018]] | Porzucony atak z zatwierdzonym planem rozstrzyga serwer | przyjęty | #425 |
| [[ADR/0019-straty-armii-liczy-serwer\|0019]] | Straty armii atakującego odejmuje serwer | przyjęty | #427 |
| [[ADR/0020-uklad-obrony-tylko-z-zamku\|0020]] | Układ obrony do ataku tylko taki, jaki ma zamek na serwerze | przyjęty | #421 |
| [[ADR/0021-flagi-z-panelu-admina\|0021]] | Flagi ofert, eventów i funkcji z panelu admina | przyjęty | #280 |
| [[ADR/0022-epoka-iii-szkielet-i-przejscie\|0022]] | Epoka III: szkielet, przejście II → III i krzywa poziomów 11–15 | przyjęty | #38, #104 |
| [[ADR/0023-klient-czeka-na-wynik-weryfikacji\|0023]] | Klient czeka na wynik weryfikacji (enforce) | przyjęty | #417 |
| [[ADR/0024-fale-pve-limit-ekonomiczny\|0024]] | Fale PvE bez weryfikacji wyniku, z limitem ekonomicznym | przyjęty | #420 |
| [[ADR/0025-poczta-wladcy\|0025]] | Poczta władcy: wiadomości i nagrody z panelu admina | przyjęty | #411, #422 |
| [[ADR/0026-budynki-epoki-iii-kamien-od-poziomu-11\|0026]] | Budynki epoki III w 9 PR-ach, kamień od poziomu 11 | przyjęty | #103 |
| [[ADR/0027-donzon-rosnie-z-epoka\|0027]] | Donżon rośnie z epoką | przyjęty | #103 |
| [[ADR/0028-raport-ataku-rozstrzygnietego-przez-serwer\|0028]] | Raport o ataku rozstrzygniętym przez serwer | przyjęty | #431 |
| [[ADR/0029-push-po-wyniku-workera\|0029]] | Push o ataku po wyniku workera przez pg_cron i Edge Function | przyjęty | #457 |
| [[ADR/0030-manewry-i-zadania-epok-ii-iii\|0030]] | Manewry i zadania obrony epok II–III | przyjęty | #106 |
| [[ADR/0031-dzwiek-z-plikow-wav\|0031]] | Dźwięk z plików WAV, grafika dalej tylko w kodzie | przyjęty | #475 |
| [[ADR/0032-logowanie-google-przez-credential-manager\|0032]] | Logowanie kontem Google przez Credential Manager i powiązanie z kontem gościa | przyjęty | #292 |
| [[ADR/0033-wytworcy-nie-zuzywaja-zlota\|0033]] | Wytwórcy nie zużywają złota; Płatnerz z żelaza i skóry | przyjęty | #464 |
| [[ADR/0034-usuniete-konto-od-zera\|0034]] | Usunięte konto na serwerze: telefon zaczyna od zera na nowym koncie gościa | przyjęty | #501 |
| [[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow\|0035]] | Serwer liczy dolną granicę zużycia towarów (rekrutacja, pułapki, wejścia wytwórców) | przyjęty, zmieniony przez 0156 | #493 |
| [[ADR/0036-zapis-zamku-pomija-niezmienione-czesci\|0036]] | Zapis zamku pomija sprawdzenia niezmienionych części | przyjęty | #483 |
| [[ADR/0037-fosa-wodna-zatrzymuje-taran\|0037]] | Fosa wodna zatrzymuje Taran, piechota idzie wpław | przyjęty | #446 |
| [[ADR/0038-ewolucja-jednostek-zastepuje-starsza-w-rekrutacji\|0038]] | Ewolucja jednostek zastępuje starszą w rekrutacji (Pawężnik, Halabardnik) | zastąpiony przez 0062 | #466 |
| [[ADR/0039-retencja-danych-atakow\|0039]] | Retencja danych ataków: kopie zamków po 30 dniach, wiersze po roku | przyjęty | #484 |
| [[ADR/0040-budowa-przez-podglad-i-potwierdzenie\|0040]] | Budowa przez podgląd i potwierdzenie, strzałki przesuwają podgląd | przyjęty | #509 |
| [[ADR/0041-kusznik-i-ewolucja-lucznika\|0041]] | Kusznik przebija pancerz, Łucznik ewoluuje w Strzelca z łukiem refleksyjnym | przyjęty | #467 |
| [[ADR/0042-miejsca-kolejki-budowy-za-zloto\|0042]] | Dodatkowe miejsca kolejki budowy za złoto, Dwór epoki III to Dom kasztelana | przyjęty | #447 |
| [[ADR/0043-pomost-strzelecki-kratka-walu\|0043]] | Pomost strzelecki: kratka wału z dwoma stanowiskami, bez przebudowy w Wieżę | przyjęty | #389 |
| [[ADR/0044-puklerznik-lekka-epoki-iii\|0044]] | Puklerznik: lekka epoki III z mieczem i na razie drewnianą tarczą | przyjęty | #468 |
| [[ADR/0045-utrzymanie-machin-w-zlocie\|0045]] | Utrzymanie machin oblężniczych w złocie | zastąpiony przez 0146 | #535 |
| [[ADR/0046-inzynieria-i-artyleria-epok-i-iii\|0046]] | Inżynieria i artyleria epok I–III: zachowanie w bitwie i utrzymanie obsługi | przyjęty | #105 |
| [[ADR/0047-doktryny-zamku-s5\|0047]] | Doktryny zamku z S5: Rycerska, Murów, Kupiecka, zmiana za 100 zł z blokadą 8 h | przyjęty | #107 |
| [[ADR/0048-raporty-bledow-z-gry\|0048]] | Raporty błędów z gry: logger Godota, 30 dni, odczyt tylko admin | przyjęty | #500 |
| [[ADR/0049-manewry-oblezenia-epoki-iii\|0049]] | Manewry oblężenia epoki III: Wybicie wyłomu, Wieża oblężnicza i Podkop | przyjęty | #106, #458, #459, #460 |
| [[ADR/0050-reset-zamku-na-serwerze\|0050]] | „Zacznij od nowa” resetuje zamek na serwerze | przyjęty | #560 |
| [[ADR/0051-obrona-do-ataku-zapisuje-serwer-z-zamkiem\|0051]] | Obronę do ataku zapisuje serwer razem z zamkiem | przyjęty | — |
| [[ADR/0150-limit-wytworcow\|0150]] | Limit wytwórców: 4 na rodzaj w każdej epoce i te same miejsca za złoto co w gospodarce (rozszerza ADR 0145); Odlewnia dział dalej jedna na zamek | przyjęty | — |
| [[ADR/0151-laczny-limit-reklam-z-panelu\|0151]] | Łączny limit reklam z nagrodą na dobę ustawiany w panelu admina (1–100, na start 30); zastępuje ADR 0149 | przyjęty | — |
| [[ADR/0153-prywatnosc-reklam-tylko-gdy-wymagana\|0153]] | Prywatność reklam: stan zgód UMP przy każdym uruchomieniu bez formularza, przycisk w Ustawieniach tylko przy REQUIRED (zmienia ADR 0074) | przyjęty | — |
| [[ADR/0052-widocznosc-tresci-do-epoki-gracza\|0052]] | Widoczność treści do epoki gracza | przyjęty | #562 |
| [[ADR/0053-sklep-pakiety-i-skrocenie-budowy\|0053]] | Sklep: pakiet „wóz” i skrócenie budowy, rozszerzenie ADR 0014 | przyjęty | #577 |
| [[ADR/0054-perki-wladcy-epoki-iii-i-zamiana\|0054]] | Perki władcy epoki III i zamiana perka zamiast kolejnych miejsc | przyjęty | #39 |
| [[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu\|0055]] | Generałowie: 3 na epokę, generał ze sklepu za złoto, imię i portret | przyjęty | #589 |
| [[ADR/0056-zgloszenia-bledow-od-graczy\|0056]] | Zgłoszenia błędów od graczy: formularz w Ustawieniach, limit i statusy w panelu | przyjęty | #452 |
| [[ADR/0057-brona-opada-po-wylamaniu-bramy\|0057]] | O7 Brona: po wyłamaniu Bramy z broną opada brona | przyjęty | #443 |
| [[ADR/0058-ranni-po-bitwie-zielarstwo\|0058]] | Ranni po bitwie: U2 Zielarstwo, w dół per oddział, serwer liczy przy stratach od serwera | przyjęty | #108 |
| [[ADR/0059-kapliczka-i-kaplica-morale-zalogi\|0059]] | Kapliczka w epoce I, Kaplica od poziomu 6, morale załogi z U3 i budynku | przyjęty | #391 |
| [[ADR/0060-epoka-iv-szkielet-i-przejscie\|0060]] | Epoka IV: szkielet, przejście III → IV i krzywa poziomów 16–20 | przyjęty | #607 |
| [[ADR/0061-jednostki-specjalne-tylko-we-wlasciwym-kontekscie\|0061]] | Jednostki specjalne tylko we właściwym kontekście (atak, obrona, zwiad) | przyjęty | #648 |
| [[ADR/0062-starsze-jednostki-nadal-do-szkolenia\|0062]] | Starsze jednostki nadal do szkolenia po odblokowaniu następcy | przyjęty | #663 |
| [[ADR/0063-gracz-wybiera-sklad-wyprawy\|0063]] | Gracz wybiera skład wyprawy przed bitwą | przyjęty | #653, #659 |
| [[ADR/0064-nowy-budynek-od-wybranej-epoki-zamku\|0064]] | Nowy budynek od wybranej epoki zamku, koszt sumy poziomów jednym zleceniem | przyjęty | #664 |
| [[ADR/0065-pixel-ui-kit-i-ramki-epok\|0065]] | Wspólny zestaw UI w pixel arcie i ramki zależne od epoki | przyjęty | #673 |
| [[ADR/0066-ikony-sklepu-z-panelu-admina\|0066]] | Ikony sklepu z zestawu w grze, wybierane w panelu admina | przyjęty | #673 |
| [[ADR/0067-czytelne-budynki-z-gory-i-mroczna-paleta\|0067]] | Czytelne budynki z góry (fasada, szczyt, dach według rodzaju) i mroczniejsza paleta budynków | przyjęty | #667 |
| [[ADR/0068-mroczniejsze-podloze-i-siatka-w-trybie-budowy\|0068]] | Mroczniejsze podłoże (trawa, ścieżki, rzeka) i siatka budowy tylko w trybie budowy | przyjęty | #667 |
| [[ADR/0069-droga-i-most-z-epoka-zamku\|0069]] | Droga i most zmieniają się z epoką zamku (ziemia, żwir, bruk, płyty; most kamienny od epoki III) | przyjęty | #667 |
| [[ADR/0070-fale-ataku-i-rezerwy\|0070]] | Fale ataku i rezerwy ponad limit epoki (obrońca bez zmian) | przyjęty | #691 |
| [[ADR/0071-mroczniejsze-budynki-epok-ii-iv\|0071]] | Mroczniejsze budynki epok II–IV: kamień, dachówka i łupek epok, przygaszone proporce i markizy | przyjęty | #667 |
| [[ADR/0072-pikinier-i-hakownik-ewolucje-epoki-iv\|0072]] | Pikinier i Hakownik: ewolucje Halabardnika i Kusznika, szarża łamie się na Pikinierze | przyjęty | #622 |
| [[ADR/0073-reczny-postoj-ostrzalu\|0073]] | Ręczny postój Ostrzału z dystansu w planie ataku (pole `hold`) | przyjęty | #730 |
| [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina\|0074]] | Reklamy z nagrodą: AdMob, SSV i oferty z panelu admina | przyjęty | #33 |
| [[ADR/0075-drab-ewolucja-topornika\|0075]] | Drab: ewolucja Wojownika z toporem, wspina się w 70% czasu | przyjęty | #623 |
| [[ADR/0076-tabela-obrazen-kul\|0076]] | Tabela obrażeń kul według materiału celu (drewno, ziemia, kamień, mur obniżony; A14, O13) | przyjęty | #612 |
| [[ADR/0077-prochownia-i-ogniomistrz\|0077]] | Prochownia (proch, wybuch po zburzeniu) i Ogniomistrz (garnki, tylko w ataku) | przyjęty | #616, #625 |
| [[ADR/0078-dziala-epoki-iv\|0078]] | Działa epoki IV: Taraśnica, Kolubryna i Bombarda (cele, przeładowanie, koszty, A13 i A14) | przyjęty | #626 |
| [[ADR/0079-sprzet-jednostki-wedlug-epoki-zamku\|0079]] | Sprzęt jednostki według epoki zamku: puklerz żelazny Puklerznika od epoki IV (koszt, bilans serwera) | przyjęty | #534 |
| [[ADR/0080-woz-bojowy\|0080]] | Wóz bojowy: ruchoma osłona dla 4 strzelców (aura −50%, Osłona po A25) | przyjęty | #627 |
| [[ADR/0081-dziala-obroncy-w-basztach\|0081]] | Działa obrońcy w Basztach artyleryjskich (machiny najpierw, 40/10/5 s, obszar 3×3, tylko z Prochownią) | przyjęty | #629 |
| [[ADR/0082-szybka-bitwa-za-zloto\|0082]] | Szybka bitwa za złoto (5 zł, flaga `quick`, reguła tempa ×4 na serwerze) | przyjęty | #260 |
| [[ADR/0083-bot-nie-z-wyzszej-epoki-na-serwerze\|0083]] | Serwer odrzuca zamek-bota z epoki wyższej niż gracza (`bot_locked`) | przyjęty | #608 |
| [[ADR/0084-wybor-strony-startu-ataku-po-zwiadzie\|0084]] | Wybór strony startu ataku po zwiadzie (pole `side` w planie, strony z 4 trójkątów zamku) | zastąpiony przez [[ADR/0110-pierwszy-start-bez-zwiadu-drugi-po-zwiadzie\|0110]] | #601 |
| [[ADR/0085-tablica-i-wiesci\|0085]] | Tablica przy Dworze (przeszkoda, bez poziomów) i Wieści z heroldem | przyjęty | #707 |
| [[ADR/0086-wiesci-z-panelu-admina\|0086]] | Wieści na Tablicy z panelu admina (`public.news`, zapis tokenem admina pod RLS) | przyjęty | #761 |
| [[ADR/0087-konnica-na-machiny\|0087]] | Konnica na machiny po obu stronach (manewr i zadanie, A64 i O30) | przyjęty | #692 |
| [[ADR/0088-minimalny-zasieg-artylerii\|0088]] | Minimalny zasięg artylerii: pierścień min–max dla machin i działa w baszcie | przyjęty | #751 |
| [[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|0089]] | Warsztat oblężniczy szkoli machiny bez prochu | przyjęty | #662 |
| [[ADR/0090-poborca-podatkowy-zloto-ze-skrzyni\|0090]] | Poborca podatkowy: złoto ze skrzyni wypłaca serwer | przyjęty | #372 |
| [[ADR/0091-rycerz-konny-ewolucja-kopijnika\|0091]] | Rycerz konny: ewolucja Kopijnika z szarżą i pięcioma towarami | przyjęty | #469 |
| [[ADR/0092-czestokol-rani-konnice\|0092]] | Częstokół rani i spowalnia konnicę atakującego | przyjęty | #390 |
| [[ADR/0093-generalowie-epoki-iii-i-zwalnianie-generala\|0093]] | Generałowie epoki III, zwalnianie generała i rezerwa kupionych | przyjęty | #40, #788 |
| [[ADR/0094-priorytety-celow-atakujacego\|0094]] | Priorytety celów atakującego: baszta po samoobronie | przyjęty | #756 |
| [[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa\|0095]] | Sezon zeruje zamki, nagrody dziedzictwa | przyjęty, zmieniony przez 0096, 0098 i 0154 | #45, #319 |
| [[ADR/0096-wladcy-sezonu-1-draft-top-4\|0096]] | Władcy Sezonu 1: draft top 4, unikalna nagroda top 4 co sezon | przyjęty, zmieniony przez 0099 i 0100 | #816 |
| [[ADR/0097-harcownik-i-kwatera-weteranow\|0097]] | Harcownik, jednostka dziedzictwa Sezonu 1, i Kwatera weteranów | przyjęty, zmieniony przez 0098 i 0113 | #817 |
| [[ADR/0098-drabinka-nagrod-lig\|0098]] | Drabinka nagród lig | przyjęty, zmieniony przez 0113 | #641, #815, #817 |
| [[ADR/0099-progi-sezonu\|0099]] | Progi sezonu | przyjęty | #639, #814, #440 |
| [[ADR/0100-nagroda-top-4-sala-chwaly\|0100]] | Nagroda top 4: Sala chwały, trofeum zwycięzcy i rotacja nagrody głównej | przyjęty | #816, #822, #440 |
| [[ADR/0101-powroznik-i-lina\|0101]] | Powroźnik i lina, pierwszy towar epoki II | przyjęty | #819 |
| [[ADR/0102-kolejka-badan-z-miejscami-za-zloto\|0102]] | Kolejka badań z miejscami dokupowanymi za złoto | przyjęty | #527 |
| [[ADR/0103-nieskonczone-fale-oblezenia\|0103]] | Nieskończone fale Oblężenia po samouczku | przyjęty | #753, #491 |
| [[ADR/0104-nagrody-fal-po-samouczku\|0104]] | Nagrody za fale Oblężenia po samouczku | przyjęty | #843 |
| [[ADR/0105-odwet\|0105]] | Odwet: atak na napastnika mimo tarczy raz na 24 h | przyjęty | #41 |
| [[ADR/0106-sezony-na-serwerze\|0106]] | Sezony na serwerze: Elo poza sezonem, limit pary, rozliczenie, akcje admina | przyjęty | #639 |
| [[ADR/0107-zerowanie-zamkow-na-start-sezonu\|0107]] | Zerowanie zamków na start sezonu: `castle_season`, seed z łańcucha, komunikat w kliencie | przyjęty | #813 |
| [[ADR/0108-nagrody-lig-na-serwerze-i-przy-nicku\|0108]] | Nagrody lig na serwerze i przy nicku: `player_rewards`, `showcase` | przyjęty | #641 |
| [[ADR/0109-trofeum-sezonu-na-zamku\|0109]] | Trofeum sezonu na zamku: rodzaj 50 z sezonem i ligą, przechodnie, tylko z kolekcji | przyjęty | #822 |
| [[ADR/0110-pierwszy-start-bez-zwiadu-drugi-po-zwiadzie\|0110]] | Pierwszy start ataku bez zwiadu, drugi start po zwiadzie | częściowo zastąpiony przez [[ADR/0127-pierwszy-start-zawsze-z-dolu\|0127]] i [[ADR/0171-oboz-ataku-wedlug-fali\|0171]] | #834 |
| [[ADR/0111-liga-i-sezon-w-grze\|0111]] | Liga i sezon w grze: `season_me` przez Edge Function, liga w rankingu, zakładka „Sezon”, ekran „Nowy sezon” | przyjęty | #640 |
| [[ADR/0112-wladcy-odblokowania-draft-wybor-na-sezon\|0112]] | Władcy na serwerze: odblokowania, draft na preferencjach, wybór na sezon, `ruler_locked` | przyjęty | #816, #870 |
| [[ADR/0113-kwatera-w-donzonie-harcownik-trzech-lig\|0113]] | Kwatera weteranów w Donżonie, Harcownik dla Stalowej, Złotej i Cesarskiej, odblokowanie w `player_rewards` | przyjęty | #817 |
| [[ADR/0114-sala-chwaly-wykluczenie-trofeum-zwyciezcy\|0114]] | Sala chwały na serwerze: wpis po 48 h, wykluczenie z top 4, trofeum zwycięzcy, `top_reward` | przyjęty | #825, #876 |
| [[ADR/0115-unikalni-generalowie-sezonu-2\|0115]] | Unikalni generałowie Sezonu 2: Mistrz łuku, Mistrz ognia, Strażnik bramy, Mistrz tarcz; `player_generals`, draft `general` | przyjęty | #826 |
| [[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania\|0116]] | Płatności Google Play: złoto za PLN, trwałe odblokowania, weryfikacja na serwerze | przyjęty | #174 |
| [[ADR/0117-staropolskie-nazwy-i-marka-dunholm\|0117]] | Staropolskie nazwy budynków i jednostek, obóz ataku, marka Dunholm | przyjęty | #400 |
| [[ADR/0118-nazwy-ofert-targu-po-angielsku\|0118]] | Nazwy grup i ofert Targu po polsku i angielsku | przyjęty | #451 |
| [[ADR/0119-dar-wladcy-nagroda-za-logowanie\|0119]] | Dar władcy: nagroda za logowanie przez 7 dni z kołem jarmarcznym | przyjęty | #49 |
| [[ADR/0120-woz-kupca-wizyta-z-panelu-admina\|0120]] | Wóz kupca: wizyta z panelu admina i sprzedaż przez serwer | przyjęty | #268 |
| [[ADR/0121-skala-armii-ludzie-na-miejsce\|0121]] | Skala armii: jedno miejsce w oddziale to kilku ludzi według klasy | przyjęty | #862 |
| [[ADR/0122-lista-podejrzanych-kont-z-niezgodnosci-weryfikacji\|0122]] | Lista podejrzanych kont z niezgodności weryfikacji | przyjęty | #432 |
| [[ADR/0123-dwor-jeden-poziom-na-epoke\|0123]] | Dwór ma jeden poziom na epokę | przyjęty | — |
| [[ADR/0124-srodowisko-testowe-i-droga-wydania\|0124]] | Środowisko testowe i droga wydania do produkcji | przyjęty | — |
| [[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku\|0125]] | Koszt i czas badań z miejsca w drzewku | przyjęty | #954 |
| [[ADR/0126-epoka-v-szkielet-i-przejscie\|0126]] | Epoka V: szkielet, przejście IV → V i krzywa poziomów 21–25 | przyjęty | #956 |
| [[ADR/0127-pierwszy-start-zawsze-z-dolu\|0127]] | Pierwszy start ataku zawsze z dołu mapy, wybór strony tylko po zwiadzie | częściowo zastąpiony przez [[ADR/0232-strona-startu-dla-obu-grup-fal\|0232]] | — |
| [[ADR/0128-wlasna-oferta-pieczeci-reklamy\|0128]] | Własna oferta pieczęci reklamy, poza Targiem i łącznym limitem doby | przyjęty | #33 |
| [[ADR/0129-kurtyna-ziemna-w-tabeli-kul\|0129]] | Kurtyna ziemna z okładziną w tabeli kul | przyjęty | #958 |
| [[ADR/0130-odlewnia-podwaja-zelazo\|0130]] | Odlewnia dział podwaja wyjście Kopalni rudy | przyjęty | #960 |
| [[ADR/0131-hajduk-salwa-potem-szabla\|0131]] | Hajduk: salwa z rusznicy, potem szabla; następca Puklerznika | przyjęty | #961 |
| [[ADR/0132-bez-automatycznego-uszczelniania\|0132]] | Bez automatycznego uszczelniania umocnień | przyjęty | #985 |
| [[ADR/0133-wieza-dosuwa-sie-do-bramy\|0133]] | Wieża i brama dosuwają się do siebie bez luki | przyjęty | — |
| [[ADR/0134-gwardzista-z-partyzana-nastepca-pikiniera\|0134]] | Gwardzista z partyzaną: drzewce, następca Pikiniera; kirys i partyzana od V.1 | przyjęty | #962 |
| [[ADR/0135-muszkieter-nastepca-hakownika\|0135]] | Muszkieter: następca Hakownika na Placu łuczniczym, bez salw; muszkiet od V.1 | przyjęty | #963 |
| [[ADR/0136-strzelec-wyborowy-celuje-w-machiny-i-strzelcow\|0136]] | Strzelec wyborowy z Puszkarza: w zasięgu najpierw machiny, potem strzelcy; gwintówka od V.1 | przyjęty | #964 |
| [[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow\|0137]] | Wydania epok i premiera 1.0 w cyklu sezonów: epoki na start sezonu, Sezon 1 we wczesnym dostępie, 1.0 = Sezon 2 | przyjęty | #66, #137 |
| [[ADR/0138-automatyczne-wgrywanie-aab-na-test-wewnetrzny\|0138]] | Automatyczne wgrywanie AAB na test wewnętrzny Google Play: job `play-internal` z tagu po zatwierdzeniu właścicielki, własny skrypt, osobne konto usługi | przyjęty | brak |
| [[ADR/0139-bastion-grot-i-szyja\|0139]] | Bastion: pięciokąt 2×2 z grotem w 8 stron, kurtyna tylko od szyi, limit z Dworu, O17 Krzyżowy ogień | przyjęty | #959 |
| [[ADR/0140-woz-kupca-powtarzanie-wizyty-i-push\|0140]] | Wóz kupca: zapis wizyty przez RPC tylko dla admina, powtarzanie co tydzień/co miesiąc (okno przesuwa cron) i push przy przyjeździe i godzinę przed odjazdem | przyjęty | #1013 |
| [[ADR/0141-boty-epoki-v-z-bastionami-i-fale-z-prochem\|0141]] | Boty epoki V (80–99) z Bastionami jak limit gracza (narożniki, potem boki bez bramy); fala epoki V z jednostkami V (Rycerz do Rajtara) i prochem w nagrodzie | przyjęty | #966 |
| [[ADR/0142-samouczek-pierwszych-10-minut-i-pierwsza-wyprawa\|0142]] | Samouczek pierwszych 10 minut: Kwatery, wojsko, Drzewcarz i Toporniki, zadanie obrony i fala 1, potem pierwsza Wyprawa z ramką; bez podpowiedzi epok | przyjęty | #57 |
| [[ADR/0143-motywy-sezonowe-z-panelu-admina\|0143]] | Motywy sezonowe z panelu admina: `normal` i `winter` w kodzie, wybór w `feature_flags` (`event.theme.*`), zima na ekranie startowym ze świętami, na mapie i budynkach, zmiana przy starcie | przyjęty | #729 |
| [[ADR/0144-nagrody-pvp-za-reklame-talon-i-ochrona-magazynu\|0144]] | Nagrody PvP za reklamę: talon na zwiad (pewny, koszt wraca) i ochrona magazynu (60% na 8 h), poza Targiem i łącznym limitem | przyjęty | #636, #638 |
| [[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki\|0145]] | Limit budynków produkcji na epokę (4–12, Magazyn 5–9), +4 miejsca za 300/800/1500/2500 zł, Dwór 10/26/50/86 h, produkcja −10%, utrzymanie ×2 | przyjęty | #1025 |
| [[ADR/0146-utrzymanie-machin-odejmuje-serwer\|0146]] | Utrzymanie machin odejmuje serwer przy zapisie zamku (`loot_applied`), Wóz bojowy i działa epoki IV, limit 7 dób, nieopłacone nie atakują | przyjęty | #535 |
| [[ADR/0147-skupienie-produkcji-przelewa-moc-budynku\|0147]] | Skupienie produkcji: wagi 0–4 przelewają moc budynku między wyrobami (równe = dawne tempo), zakładka Produkcja w Statystykach, serwer pilnuje mocy budynku (`focus_too_fast`) | przyjęty | #981 |
| [[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek\|0148]] | Złoto z budynków: łańcuch ★ G30–G33 i G15, budynki złota po 3 poziomy na epokę z kosztem w złocie, dopłata złota do technologii, wspólna skrzynia z Poborcą liczona przez serwer, podatek Poborcy z morale, G7 Prawo targowe +2% | przyjęty | #1035, #1036, #449 |
| [[ADR/0149-lacznie-30-reklam-na-dobe\|0149]] | Łącznie 30 reklam z nagrodą na dobę zamiast 15 (zmienia punkt 7 ADR 0074); limity ofert, pieczęć, talon i ochrona bez zmian | zastąpiony przez 0151 | — |
| [[ADR/0152-reset-zamku-zeruje-fale\|0152]] | „Zacznij od nowa” zeruje fale Oblężenia (rozszerza ADR 0050), limity startów i nagród na dobę bez zmian | przyjęty | — |
| [[ADR/0154-dobor-najblizsze-elo\|0154]] | Dobór przeciwnika: przy mniej niż 3 celach w Elo ±100 dokłada najbliższe Elo z epoki, start ataku przyjmuje tylko te cele (zmienia punkt 9 ADR 0095) | przyjęty | — |
| [[ADR/0155-zimowa-ikona-gry-z-motywu\|0155]] | Zimowa ikona gry na telefonie z motywu zimy (część `icon`, alias aktywności we wtyczce DunholdIcon, zmiana przy wyjściu do tła, alias na stałe) | przyjęty | — |
| [[ADR/0156-towar-z-dwoch-przepisow-nie-zjada-tolerancji\|0156]] | Towar z dwóch przepisów (cięciwy, strzały) nie zjada tolerancji wejść pierwszego przepisu: cykle przechodzą na drugi, gdy ma zapas (zmienia punkt „Cięciwa” ADR 0035) | przyjęty | — |
| [[ADR/0157-kosmetyka-proporzec-ligi-i-zestawy-portretu\|0157]] | Kosmetyka v1: proporzec ligi na Dworze i zestawy portretu za ligę, trwałe w `entitlements`; wybór zmieniony przez [[ADR/0158-wyglad-wladcy-ozdoby-i-katalog-kosmetyki\|ADR 0158]] | przyjęty | #60 |
| [[ADR/0158-wyglad-wladcy-ozdoby-i-katalog-kosmetyki\|0158]] | Wygląd władcy: wybór na ekranie „Wygląd władcy”, ozdoby pod portretem i katalog `cosmetic_items`; zmienia część ADR 0157 | przyjęty | #60 |
| [[ADR/0159-sklep-kosmetyki-za-zloto\|0159]] | Sklep z kosmetyką za złoto: 10 zestawów portretu z postrzępionym dołem tarczy (id 6–15, 250 zł) i 3 ozdoby pod portretem (150 zł), ceny TYMCZASOWE; zakup na serwerze przez `claim_offer`; gotówka po #888 | przyjęty | #1069 |
| [[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres\|0160]] | Epoka VI: szkielet, przejście V → VI (Dwór 25, O19 ★ i G15 ★), krzywa 26–30 tymczasowa i zakres #51 | przyjęty | #51 |
| [[ADR/0161-straty-ataku-z-oddzialow-tego-rodzaju\|0161]] | Straty ataku: reszta poległych z oddziałów tego rodzaju (najpierw spoza garnizonu), gdy oddziału o ich id brakuje; telefon zapomina czekających poległych dopiero po udanym zapisie; zmienia część ADR 0019 | przyjęty | brak (PR #1080) |
| [[ADR/0162-zwiad-tylko-na-dostepny-cel\|0162]] | Zwiadowany gracz zostaje na pierwszej karcie Wyprawy, a zwiad idzie tylko na gracza, którego można zaatakować; zmienia część ADR 0154 | przyjęty | brak |
| [[ADR/0163-pd-komendanta-za-obrone-przed-graczem\|0163]] | Komendant dostaje PD za obronę przed atakiem gracza (20, za odpartą 40), przyznaje je serwer, najwyżej 20 obron na dobę | przyjęty | brak |
| [[ADR/0164-kody-bledow-reklam-w-raportach\|0164]] | Błędy zgód Google i AdMob: osobny komunikat, numer dla gracza i sam numer w raportach błędów; zmienia część ADR 0048 i 0074 | przyjęty | brak |
| [[ADR/0165-limit-pulapek-z-warsztatu-oblezniczego\|0165]] | Limit pułapek: Warsztat oblężniczy dokłada 1 za poziom, najwyżej 5; po rozbiórce pułapki ponad limit znikają | przyjęty | #1120 |
| [[ADR/0166-ochrona-nowego-gracza-24-h\|0166]] | Nowy gracz ma 24 h bez ataków graczy, raz na konto; kończy je ukończenie albo wyłączenie samouczka (z ostrzeżeniem) i atak na gracza | przyjęty | #1124, #329 |
| [[ADR/0167-platnosci-serwer-zgoda-limity-retencja\|0167]] | Płatności na serwerze: zgoda przed zapłatą, 1000 złota na sezon i 6 razy w tygodniu na paczkę, zakup w każdej chwili, konta testowe, retencja zakupów; zmienia część ADR 0116 | przyjęty | #893 |
| [[ADR/0168-limit-armii-z-budynkow-klas\|0168]] | Limit armii: Kwatery 4 miejsca za poziom, Dwór drużyny, Plac łuczniczy i Masztalnia po 2, liczy się każdy budynek; fala ataku o 2 oddziały większa (najwyżej 8) | przyjęty | — |
| [[ADR/0169-push-w-jezyku-gracza\|0169]] | Push o ataku i wozie kupca w języku gry, zapisanym przy urządzeniu (`pl`/`en`); bez języka polski | przyjęty | brak |
| [[ADR/0170-debug-apk-na-dysku-google\|0170]] | Debug APK na Dysku Google: job `drive-debug-apk` po zatwierdzeniu właścicielki, OAuth z zakresem `drive.file` | przyjęty | brak |
| [[ADR/0171-oboz-ataku-wedlug-fali\|0171]] | Obóz ataku według fali: nieparzyste z obozu 1, parzyste z obozu 2 wybranego po zwiadzie; bez niego wszystkie z pierwszego; zmienia część ADR 0110 | przyjęty | #1145 |
| [[ADR/0172-cztery-fale-ataku\|0172]] | Atak do 4 fal po limit epoki oddziałów, wielkości fal zapisuje serwer; naraz walczy dalej limit epoki; zmienia pułap z ADR 0070 | przyjęty | #1147 |
| [[ADR/0173-zapis-zamku-co-45-s-bez-osobnej-obrony\|0173]] | Zapis zamku z telefonu najwyżej co 45 s zamiast 15 s i bez osobnego zapisu obrony; zmienia część ADR 0036 | przyjęty | brak |
| [[ADR/0174-oferty-wozu-kupca-za-reklame\|0174]] | Oferty wozu kupca za reklamę: raz na wizytę, poza limitem doby; zmienia część ADR 0120 | przyjęty | brak |
| [[ADR/0175-badania-bez-zlota-poza-przejsciem-epoki\|0175]] | Badania bez złota poza technologiami przejścia epoki (5/10/15 zł); zmienia skład kosztu z ADR 0125 i dopłatę z ADR 0148 | przyjęty | brak |
| [[ADR/0176-rozkazy-kazdej-fali\|0176]] | Rozkazy dla oddziałów każdej fali ataku i zakładki fal w planie; zmienia część ADR 0070 | przyjęty | brak |
| [[ADR/0177-ranking-kazdej-epoki\|0177]] | Ranking każdej epoki: kolumna I–IV w Ataku, Obronie i PvE; zmienia ranking z pkt 6 ADR 0052 | przyjęty | brak |
| [[ADR/0178-perki-generalow-wedlug-tematu\|0178]] | Perki dodatkowe generałów według tematu, po jednym na epokę; zmiana za 50 złota | przyjęty | #1184 |
| [[ADR/0179-piechota-epoki-vi-bagnet-szyk-granaty\|0179]] | Piechota epoki VI: Fizylier z bagnetem (A17), Woltyżer w szyku rozproszonym (A29) i Grenadier z granatami (A19) | przyjęty | brak |
| [[ADR/0180-obrona-epoki-vi-stok-kazamata-reduta-fort\|0180]] | Obrona epoki VI: Stok (O20), Kazamata (O21), Reduta i Fort zewnętrzny (O22) jako nowe budynki | przyjęty | brak |
| [[ADR/0181-slabe-zamki-i-ochrona-do-gotowosci\|0181]] | Słabe zamki poza zasięgiem mocnych graczy (10% siły) i ochrona nowego gracza do gotowości zamku; zmienia ADR 0154 i 0166 | przyjęty | #1185 |
| [[ADR/0182-epoka-vi-szkielet-cytadela-i-krzywa\|0182]] | Epoka VI: szkielet, Cytadela, krzywa 26–30 i epoki otwarte także na serwerze (`private.open_ages`); zmienia pkt 1 i część pkt 4 ADR 0160 | przyjęty | brak |
| [[ADR/0183-saletra-i-saletrzarnia-w-dwoch-krokach\|0183]] | Saletra jako towar i Saletrzarnia (epoka IV, G10); proch z węgla drzewnego i saletry | przyjęty | #643 |
| [[ADR/0184-artyleria-epoki-vi-i-bombardowanie\|0184]] | Artyleria epoki VI: rozstawianie dział, kartacze, Bombardowanie bez donżonu i rozrzut Rakiet z seeda | przyjęty | #1089 |
| [[ADR/0185-atakujacy-burzy-gospodarke-i-wytworcow\|0185]] | Atakujący burzy Gospodarkę i Wytwórców w polu widzenia; rozszerza ADR 0094 | przyjęty | #1195 |
| [[ADR/0186-zasieg-zwiadu-z-poziomem-i-jeden-budynek-zwiadu\|0186]] | Zasięg zwiadu +1% na poziom budynku i po jednym budynku zwiadu na zamek, ze zwrotem za nadmiarowe | przyjęty | #392 |
| [[ADR/0187-machikuly-kamienie-pod-murem\|0187]] | O9 Machikuły: kamienie ranią każdego pod Murem, basztą i Bramą od poziomu 11 | przyjęty | #445 |
| [[ADR/0188-falszywe-slady-i-falszywe-stanowiska\|0188]] | S4 Fałszywe ślady i S6 Fałszywe stanowiska: zwiad wroga widzi oddział, basztę i pułapki, których tam nie ma | przyjęty | #448 |
| [[ADR/0189-kodeks-rycerski-prog-morale-z-momentem-odwrotu\|0189]] | U5 Kodeks rycerski: próg morale załogi 40 do straty 75% oddziału, potem odwrót; G8 Trójpolówka +25% żywności | przyjęty | #606 |
| [[ADR/0190-cyrulik-i-zielarnia-leczenie-w-bitwie\|0190]] | Cyrulik leczy w bitwie 3 na sekundę jedną ranną jednostkę, szkoli go Kaplica, zioła i opatrunki z Zielarni | przyjęty | #470 |
| [[ADR/0192-wladcy-wikingowie-jarl-i-konung\|0192]] | Władcy wikingowie Jarl i Konung: płatny styl z perkiem, wyglądem i wałem zamiast ostrokołu; wybór przy nowym zamku | przyjęty | #270 |
| [[ADR/0193-odcinki-zasiekow\|0193]] | Zasieki stawiane odcinkami 1–3 kratek jak fosy, dopłata 0/1/3 złota | przyjęty | — |
| [[ADR/0194-szpital-i-namiot-medyka\|0194]] | Szpital w epoce III szkoli namiot medyka: jeden na atak, po wygranej +15 punktów rannych, po przegranej przepada | przyjęty | #642 |
| [[ADR/0195-premia-fosy-zalewowej-za-poziom\|0195]] | Fosa zalewowa: atakujący w wodzie dostaje od strzał i kul 10–29% więcej, zależnie od poziomu | przyjęty | #1271 |
| [[ADR/0196-sluza-i-mokry-proch\|0196]] | Śluza: budynek epoki IV przy Fosie zalewowej, atakujący w wodzie moczy proch i nie strzela | przyjęty | #1273 |
| [[ADR/0197-donzon-przed-gospodarka-i-polowa-bitwy\|0197]] | Donżon w polu widzenia przed Gospodarką i Wytwórcami, od 90. sekundy bitwy marsz na donżon | przyjęty | — |
| [[ADR/0198-strzelec-konny-strzal-w-ruchu\|0198]] | Strzelec konny strzela w ruchu i nęka strzelców | przyjęty | #624 |
| [[ADR/0199-szpital-poziom-16-ranni-i-badania\|0199]] | Szpital od poziomu 16 zwraca 30% rannych i od epoki IV bada gałąź Użyteczne | przyjęty | #617 |
| [[ADR/0200-barbakan-szyja-przed-brama\|0200]] | Barbakan i szyja przed bramą | przyjęty | #615 |
| [[ADR/0201-generalowie-epoki-iv-dwoch-zwyklych-dwoch-ze-sklepu\|0201]] | Generałowie epoki IV, od epoki IV dwóch zwykłych i dwóch ze sklepu | przyjęty | #111 |
| [[ADR/0202-reklama-skrocenie-budowy-raz-na-7-dni\|0202]] | Skrócenie budowy o 4 h za reklamę raz na 7 dni | przyjęty | — |
| [[ADR/0203-perki-wladcy-epoki-iv-poziom-4-linii\|0203]] | Perki władcy epoki IV: poziom 4 linii | przyjęty | #644 |
| [[ADR/0204-husarz-szarza-lamie-szyk-pik\|0204]] | Husarz: ewolucja Rycerza, szarży nie łamie Pikinier | przyjęty | #1254 |
| [[ADR/0205-rajtar-karakol-ewolucja-strzelca-konnego\|0205]] | Rajtar: ewolucja Strzelca konnego, karakol | przyjęty | #965 |
| [[ADR/0206-dragon-zsiada-przy-pierwszym-strzale\|0206]] | Dragon: dojeżdża konno, zsiada przy pierwszym strzale | przyjęty | #1255 |
| [[ADR/0207-rawelin-oslona-kurtyny\|0207]] | Rawelin: dzieło 2×2 przed kurtyną, które osłania mur przed kulami | przyjęty | #1256 |
| [[ADR/0208-tytuly-gracza\|0208]] | Tytuły gracza pod imieniem władcy | przyjęty | #1292 |
| [[ADR/0209-krotsza-budowa-z-technologii\|0209]] | Krótsza budowa z technologii: Cechy −10%, Manufaktury −3% | przyjęty | #1249, #1251 |
| [[ADR/0210-droga-kryta-strzelcy-przed-fosa\|0210]] | Droga kryta: strzelcy przed fosą | przyjęty | #1257 |
| [[ADR/0211-boty-epoki-v-droga-kryta-i-rawelin\|0211]] | Boty epoki V z Drogą krytą (zamki 85–100) i Rawelinem (89–100) | przyjęty | #1306 |
| [[ADR/0212-mozdzierz-i-kartauna-artyleria-epoki-v\|0212]] | Moździerz i Kartauna: artyleria epoki V | przyjęty | #1260 |
| [[ADR/0213-rezygnacja-z-arsenalu\|0213]] | Arsenał nie powstaje, Saper i Petardier w Kuźni | przyjęty | #1258 |
| [[ADR/0214-saper-podkop-bastionu-i-pulapki\|0214]] | Saper: szybszy Podkop, podkop pod Bastionem i rozbrajanie pułapek | przyjęty | #1261 |
| [[ADR/0215-rogi-bojowe-szybsza-zaloga\|0215]] | Rogi bojowe: załoga 20% szybsza przy zadaniach obrony | przyjęty | #1250 |
| [[ADR/0216-drugi-plac-budowy\|0216]] | Drugi plac budowy (U6): dwie budowy naraz od epoki III | przyjęty | #1250 |
| [[ADR/0217-petardier-petarda-na-brame\|0217]] | Petardier: petarda wysadza bramę, a Petardier ginie | przyjęty | #1262 |
| [[ADR/0218-kwatermistrzostwo-w-epoce-iii\|0218]] | Kwatermistrzostwo (U10) w epoce III: dwa badania naraz | przyjęty | #1253 |
| [[ADR/0219-musztra-marsz-i-praca-w-manewrach\|0219]] | Musztra: marsz i praca oddziałów ataku 15% szybsze | przyjęty | #1252 |
| [[ADR/0220-kontrminy-zadanie-obrony\|0220]] | Kontrminy (O18): Górnik i Saper niszczą podkop z posterunku | przyjęty | #1263 |
| [[ADR/0221-generalowie-epoki-v\|0221]] | Generałowie epoki V: Dobromir, Jarosz, Lotar i Wacław | przyjęty | #114 |
| [[ADR/0222-poziomy-4-5-i-drugi-perk-generala\|0222]] | Poziomy generała 4 i 5 od epok IV i V, drugi perk na poziomie 5 | przyjęty | #1264 |
| [[ADR/0223-perki-epoki-v-saper-i-taktyk\|0223]] | Perki epoki V: Saper i Taktyk | przyjęty | #1265 |
| [[ADR/0224-perki-wladcy-epoki-v-poziom-5-linii\|0224]] | Perki władcy epoki V: poziom 5 linii | przyjęty | #47 |
| [[ADR/0225-salwa-oddzialu\|0225]] | Salwa oddziału: Muszkieterzy i Fizylierzy strzelają razem | przyjęty | #1001 |
| [[ADR/0226-kasztelania-zniszczenia-i-podkop\|0226]] | Kasztelania pokazuje zniszczenia i odcinki bez Kontrmin | przyjęty | #711 |
| [[ADR/0227-oplata-machin-na-zadanie\|0227]] | Nieopłacone machiny można opłacić od razu przyciskiem na Składzie wyprawy | przyjęty | #1327 |
| [[ADR/0228-pierwszy-zapis-obcina-nadmiar\|0228]] | Pierwszy zapis zamku obcina nadmiar surowców zamiast odrzucać zamek | przyjęty | #1336 |
| [[ADR/0229-jazda-epoki-vi-ulan-i-kirasjer\|0229]] | Jazda epoki VI: Kirasjer po Husarzu, Ułan ściga strzelców | przyjęty | #1088 |
| [[ADR/0230-dobosz-aura-bebna-i-przydzial-do-oddzialu\|0230]] | Dobosz idzie przy wskazanym oddziale, bęben daje szybkość ataku i morale | przyjęty | #1091 |
| [[ADR/0231-sztab-szkoli-dobosza-i-bada-specjalne\|0231]] | Sztab szkoli Dobosza i bada Specjalne epoki VI, bez aktywnych rozkazów w oblężeniu | przyjęty | #1086 |
| [[ADR/0232-strona-startu-dla-obu-grup-fal\|0232]] | Po zwiadzie stronę startu wybierają obie grupy fal: 1 i 3 oraz 2 i 4; zmienia część ADR 0127 | przyjęty | — |
| [[ADR/0233-ochrona-zapasow-spichlerz-i-magazyn-kazamatowy\|0233]] | Ochrona zapasów przed łupem: G11 65%, Magazyn kazamatowy 70–78%, liczy się najwyższa, także z reklamą | przyjęty | #1086, #609 |
| [[ADR/0234-pomocnicy-oddzialow\|0234]] | Drabiniarz, Cyrulik, Cieśla, Kopacz i Kot idą w ataku jako pomocnicy przy oddziale, jak Dobosz | przyjęty | #1343 |
| [[ADR/0235-minier-i-pontonier-mina-i-most\|0235]] | Minier wysadza Kazamatę, Bastion albo mur (2000) i ginie, a Pontonier stawia na Fosie zalewowej most, także dla machin | przyjęty | #1090 |
| [[ADR/0236-boty-epoki-vi-i-fale-z-artyleria\|0236]] | Boty epoki VI z Fortami, Redutami, Kazamatami i Stokiem, O11 dla ich załogi, fale z artylerią | przyjęty | #1092 |
| [[ADR/0237-chirurgia-ordre-de-bataille-i-intendentura\|0237]] | Chirurgia polowa 50% rannych, Ordre de bataille +1 oddział w fali, Intendentura szkolenie −30% | przyjęty | #794 |
| [[ADR/0238-wladcy-mieszko-i-jan-iii\|0238]] | Władcy Mieszko I i Jan III: polski styl, perki „Cedynia” i „Odsiecz”, imiona | przyjęty | #270 |
| [[ADR/0239-generalowie-epoki-vi-i-perk-sztab\|0239]] | Generałowie epoki VI: Stanimir, Bogusz, Arnulf i Gerard, oraz perk Sztab | przyjęty | #117 |
| [[ADR/0240-pas-bez-zabudowy-wokol-mapy\|0240]] | Mapa 72×72: pas 4 kratek bez zabudowy między zamkiem a obozem | przyjęty | #1364 |
| [[ADR/0241-dekoracje-za-pieniadze-i-flagi-zamku\|0241]] | Dekoracje za pieniądze: chorągwie, ozdoby i flagi zamku, jeden produkt na rodzaj | przyjęty | #1069 |
| [[ADR/0242-karczma-odwaga-zalogi\|0242]] | Karczma: odwaga załogi po załamaniu morale | przyjęty | #525 |
| [[ADR/0243-zaopatrzenie-armii-z-nadwyzek\|0243]] | Zaopatrzenie armii: wojsko zużywa nadwyżki towarów, a w zamian szybciej się szkoli | przyjęty | #1376 |
| [[ADR/0244-technologie-z-poziomem-na-epoke\|0244]] | Technologie z poziomem na epokę: limit pułapek, krótszy czas budowy i badań, obrażenia i HP żołnierzy | przyjęty | |
| [[ADR/0245-wozy-dolaczane-do-wyprawy\|0245]] | Wozy taborowe dołączane do wyprawy: 5–10 według epoki, po wygranej wracają, po przegranej przepadają | przyjęty | #1377 |
| [[ADR/0246-strzaly-zapalajace-lucznikow\|0246]] | Strzały zapalające: łucznicy na murze, wieży i donżonie podpalają machiny | przyjęty | |
| [[ADR/0247-wladcy-testerow\|0247]] | Władcy testerów: Żelazny Strażnik, Zegarmistrz i Alchemik od admina za testy, z małym perkiem tylko w zamku | przyjęty | #1390 |
| [[ADR/0248-szturm-epok-v-i-vi\|0248]] | Szturm epok V i VI: ×3 w budynki, artyleria ×5, działa w zamku epoki V 30, a VI 15 zamiast 40 | przyjęty | |
| [[ADR/0249-paczki-zlota-500-i-1000-limit-3000\|0249]] | Paczki złota 50, 500 i 1000 oraz limit 3000 złota na sezon; zmienia część ADR 0167 | przyjęty | #1204 |
| [[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur\|0250]] | Władcy pustyni Saladyn i Al-Mansur: pustynny teren, perki „Hattin” i „Tondibi” | przyjęty | #270 |
| [[ADR/0251-pomin-z-wynikiem-z-serwera\|0251]] | Pomiń z wynikiem z serwera: atak i wyprawę kończy worker, telefon tylko bez sieci; zmienia część ADR 0082 i 0018 | przyjęty | — |
| [[ADR/0252-wladcy-krzyzowcy-de-molay-i-von-jungingen\|0252]] | Władcy krzyżowcy de Molay i von Jungingen: krzyże zakonów, pustynia, perki „Montgisard” i „Montfort” | przyjęty | #270 |
| [[ADR/0253-rozwiazywanie-oddzialow\|0253]] | Rozwiązywanie oddziałów: cały wybrany oddział, bez zwrotu, po potwierdzeniu; licznik w zapisie dla serwera | przyjęty | — |
| [[ADR/0254-wladcy-japonii-nobunaga-i-ieyasu\|0254]] | Władcy Japonii Nobunaga i Ieyasu: wiśnie, perki „Nagashino” i „Sekigahara” | przyjęty | #270 |
| [[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty\|0255]] | Balans złota: reklamy 125 zamiast 240 zł na dobę, złoto za przejście Dworu i odbudowę ruin, droższe technologie przejścia; zmienia część ADR 0175 | przyjęty | #1424 |
| [[ADR/0256-jency-z-atakow-na-graczy\|0256]] | Jeńcy: wygrany atak na gracza daje 2 jeńców za gwiazdkę, wysłani za 15 zł skracają budowę w toku o 5 minut × epoka | przyjęty | #1424 |

Numeracja: przy merge #395 i #396 oba PR-y chciały **0010**. Na `main` zostało: **0010** = same-age PvP (#395), **0011** = Młyn / budynki od poz. 6 (#396). Pierwszy start ataku z dołu mapy (PR #974) chciał **0126** i migracji `20270107100000` (zajęte przez epokę V, #956, PR #972): to **0127** i `20270109100000_first_start_default.sql`. Kurtyna ziemna (#958, PR #975) chciała **0127** (zajęte przez pierwszy start z dołu, PR #974), a potem **0128** (zajęte przez pieczęć reklamy, #33, PR #976): to **0129**. Powtarzanie wizyty wozu kupca i push (#1013, PR #1014) chciały **0139** i migracji `20270116100000` (zajęte przez Bastion, #959, PR #1011): to **0140** i `20270117100000_merchant_visit_repeat_push.sql`. Barbakan (#615, PR #1286) chciał **0199** (zajęte przez Szpital od poziomu 16, #617, PR #1282) i migracji `20270507100000` (zajęte przez Strzelca konnego, #1284): to **0200** i `20270510100000_barbican.sql`.
Przy #402 i #409 oba PR-y chciały **0012**: **0012** zostaje dla powiadomień push (#402), premie szkolenia, fosy i Kopca epoki II to **0013** (#409). Sklep w Targu (#408) to **0014**, a postęp kampanii botów (#386, #415) to **0015**. Weryfikacja botów (#423) i Obrona murów (#424) chciały **0016**: Obrona murów to **0017**. Flagi z panelu admina (#430) i czekanie klienta na wynik weryfikacji (#434) chciały **0021**, a potem z Epoką III (#435) **0022**: czekanie na wynik to **0023**. Poczta władcy (#438) chciała **0023**, a potem z falami PvE (#437) **0024**: poczta to **0025**. Budynki epoki III (#439) chciały **0025**: to **0026**, a donżon z epoką (#441) to **0027**. Wgrana migracja `20261128210000_mail.sql` w komentarzach nadal mówi „ADR 0024”. Wgrana migracja `20261128180000_finish_failed_status.sql` w komentarzach nadal mówi „ADR 0022”. Manewry i zadania epok II–III (#106) chciały **0028** (zajęte przez raport ataku, #431), a potem **0029** (push po wyniku workera, #457): to **0030**. Płatnerz (#464) chciał **0032** (zajęte przez logowanie Google, #292): wytwórcy bez złota to **0033**. Wgrana migracja `20261130180000_armorer.sql` w komentarzach nadal mówi „ADR 0032”. Zużycie towarów (#493) chciało **0034** (zajęte przez usunięte konto, #501): to **0035**. Wgrana migracja `20261130200000_goods_consumption.sql` w komentarzach nadal mówi „ADR 0034”. Fosa wodna (#446) chciała **0036** (zajęte przez zapis zamku, #483): to **0037**. Ewolucja jednostek (#466) chciała **0036**, a potem **0037** (zajęte przez zapis zamku, #483, i Fosę wodną, #446): to **0038**. Kusznik (#467) chciał **0039** (zajęte przez retencję ataków, #484) i **0040** (budowa przez podgląd, #509): to **0041**. Budowa przez podgląd (#509) chciała **0039** (zajęte przez retencję danych ataków, #484): to **0040**. Inżynieria (#105) chciała **0044** (zajęte przez Puklerznika, #536): to **0046**. Doktryny zamku (#107) chciały **0045** (zajęte przez utrzymanie machin, #535): to **0047**. Manewry oblężenia epoki III (#459) chciały **0047** (zajęte przez doktryny zamku, #107), a potem **0048** (zajęte przez raporty błędów z gry, #500): to **0049**. Obrona zapisywana z zamkiem (błąd `defense_invalid`) chciała **0050** (zajęte przez reset zamku, #560): to **0051**. Pakiety i skrócenie budowy w sklepie (#577) chciały **0052** (zajęte przez widoczność treści do epoki gracza, #562): to **0053**. Perki władcy epoki III (#39) chciały **0053** (zajęte przez sklep z pakietem i skracaniem budowy, #577): to **0054**. Plan generałów (#589) chciał **0054** (zajęte przez perki władcy epoki III, #39): to **0055**. O7 Brona (#443) chciała **0056** (zajęte przez zgłoszenia błędów od graczy, #605): to **0057**. Ranni po bitwie (#108) chcieli **0056** (zajęte przez zgłoszenia błędów od graczy, #452), a potem **0057** (zajęte przez Bronę, #443): to **0058**, a migracja `20261202160000` (ten sam znacznik co `bug_reports`) to `20261202170000_wounded_return.sql`. Zestaw UI z ramkami epok (#673) chciał **0063** (zajęte przez skład wyprawy, #653), a potem **0064** (zajęte przez budynek od wybranej epoki, #664): to **0065**. Ręczny postój Ostrzału (#730) chciał **0072** (zajęte przez Pikiniera i Hakownika, #622): to **0073**, a migracja `20261204150000` (ten sam znacznik co `pikeman_arquebusier`) to `20261204160000_fire_hold.sql`. Reklamy z nagrodą (#33) chciały **0073** (zajęte przez ręczny postój Ostrzału, #730): to **0074**, a migracja `20261204160000` (ten sam znacznik co `fire_hold`) to `20261204170000_ad_rewards.sql`. Tabela obrażeń kul (#612) chciała **0075** (zajęte przez Draba, #623): to **0076**. Prochownia i Ogniomistrz (#616, #625) też chciały **0076** (zajęte przez tabelę kul, #612): to **0077**. Wgrane migracje `20261204190000_powder_house.sql` i `20261204200000_fire_master.sql` w komentarzach nadal mówią „ADR 0076”. Boty epoki IV z bramką epoki na serwerze (#608) chciały **0082** (zajęte przez szybką bitwę, #260): to **0083**. Wgrana migracja `20261205120000_bot_castles_age_four.sql` w komentarzach (także w komentarzu funkcji `begin_attack`) nadal mówi „ADR 0082”. Tablica i Wieści (#707) chciały **0084**, które równolegle zajął wybór strony startu ataku po zwiadzie (#762): Tablica to **0085**, niezależnie od kolejności merge’a. Warsztat oblężniczy (#662) chciał **0088** (zajęte przez minimalny zasięg artylerii, #751): to **0089**. Wgrana migracja `20261206130000_siege_workshop.sql` w komentarzach nadal mówi „ADR 0088”. Rycerz konny (#469) chciał **0090** (zajęte przez Poborcę podatkowego, #372), a potem **0093** (zajęte przez generałów epoki III, #791): to **0091**, a jego migracja `20261208100000` (ten sam znacznik co `stakes`, #798) to `20261208120000_knight.sql`. Częstokół (#390) chciał **0090**, które równolegle chciały Poborca podatkowy (#372, PR #796) i generałowie epoki III (#788, PR #797): Częstokół to **0092**, niezależnie od kolejności merge’a. Odwet (#41) chciał **0103** (zajęte przez nieskończone fale Oblężenia, #753) i **0104** (nagrody fal, #843): to **0105**, a jego migracja `20261213100000` (ten sam znacznik co `progress_marks`, #812) to `20261213110000_revenge.sql`. Sala chwały na serwerze (#825, #876) chciała **0113** i migrację `20261221100000` (zajęte przez jednostki dziedzictwa, #817, PR #879): to **0114** i `20261221110000_hall_of_fame.sql`. Płatności Google Play (#174) wzięły **0116**, bo **0115** zajmują unikalni generałowie Sezonu 2 w otwartym PR #887. Unikalni generałowie (#826) chcieli migracji `20261223100000` (zajęte przez wybór nagród na pokaz, #832, PR #886): to `20261224100000_unique_generals.sql`, a katalog `20261224110000_unique_generals_catalog.sql`. Bastion (#959, PR #1011) chciał **0137**, a potem **0138** (zajęte przez wydania epok, #66, i wgrywanie AAB, PR #1012): to **0139**. Straty ataku z oddziałów tego rodzaju (PR #1095) chciały **0160** (zajęte przez szkielet epoki VI): to **0161**. Samouczek pierwszych 10 minut (#57, PR #1017) i motywy sezonowe (#729, PR #1018) chciały **0142**: samouczek trafił na `main` pierwszy, motywy to **0143**. Nagrody PvP za reklamę (#636, #638, PR #1016) chciały **0142** i migracji `20270121100000` (zajęte przez samouczek, #57, i motywy, #729, z migracją `20270120100000`): to **0144** i `20270121100000_ad_scout_and_guard.sql`. Wóz kupca (#268) wziął **0120** i migrację `20261228100000`, bo **0119** i znaczniki `20261226100000`, `20261227100000` zajmuje Dar władcy w otwartych PR-ach #913 i #914. Utrzymanie machin (#535, PR #1031) chciało **0145** i migracji `20270122100000` (zajęte przez limit budynków produkcji, #1025, PR #1026): to **0146** i `20270124100000_siege_upkeep.sql`. Łączny limit 30 reklam (PR #1044) chciał migracji `20270128100000`, ale przed nim weszły na `main` migracje złota do `20270201100000` (PR #1042): to **0149** (**0148** wzięło złoto z budynków) i `20270202100000_ad_daily_total_30.sql`. Cyrulik i Zielarnia (#470) chciały **0189** i migracji `20270309100000` (zajęte przez Kodeks rycerski i Trójpolówkę, #606, PR #1207): to **0190** i `20270310100000_barber_surgeon.sql`. Epoka VI (#51, PR #1079) chciała **0159** (zajęte przez sklep z kosmetyką za złoto, #1069, PR #1077): to **0160**. Tytuły gracza (#1292, PR #1301) chciały **0207** i migracji `20270517100000` (zajęte przez Rawelin, #1256, PR #1303): to **0208** i `20270518100000_player_titles.sql`. Droga kryta (#1257, PR #1305) chciała **0209** i migracji `20270519100000` (przed nią wszedł PR #1304 z `20270520100000`): to **0210** i `20270521100000_covered_way.sql`. Wozy w wyprawie (#1377, PR #1380) chciały **0243** (zajęte przez zaopatrzenie armii, PR #1378) i migracji `20270630100000` (zajęte przez technologie z poziomem na epokę, PR #1381): to **0245** i `20270701100000_expedition_wagons.sql`. Technologie z poziomem na epokę i Strzały zapalające (PR #1381) chciały migracji `20270630100000`, `20270630110000` i `20270630120000` (przed nimi wszedł PR #1380 z `20270701100000`): to `20270702100000_age_leveled_techs.sql`, `20270702110000_soldier_techs.sql` i `20270702120000_fire_arrow_tech.sql`.
| [[ADR/0257-donzon-pierwszy-od-98-sekundy\|0257]] | Donżon pierwszy od 98. sekundy: bez baszt i pościgu, Ostrzał przebija się na postój; zmienia część ADR 0094 i ADR 0197 | przyjęty | — |
