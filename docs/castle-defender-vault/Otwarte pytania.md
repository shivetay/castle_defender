# Otwarte pytania

Pytania projektowe do decyzji właściciela oraz braki względem planu / kodu na `main` (stan na 27.11.2026). Chronologia: [[Stan prac]]. Liczby: [[Balans]]. Serwer: [[Serwer]].

## Ustalone

- Reklamy z nagrodą (04.12.2026, #33): AdMob rewarded z UMP, nonce przed reklamą i SSV z podpisem Google na `ad_reward`, nagroda tylko z serwera; oferty za reklamę z panelu admina (surowiec, w tym złoto, pakiet, skrócenie budowy o minuty albo procent, ×2 surowca), limit doby oferty i łącznie 15 w dobie Europe/Warsaw, flaga `ads`; bez górnych granic wartości w sklepie; skrócenie badań osobno. [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]].
- Prochownia i Ogniomistrz (04.12.2026, #616, #625): G10 Saletra; proch z 2 węgla drzewnego i 1 kamienia; zburzona Prochownia wybucha raz (60 obrażeń o kratkę wokół, obie strony); Hakownik +2 prochu; Ogniomistrz 15 Ży + 2 prochu + 2 smoły, garnek 3×3, ×2 przeciw drewnu, podpala drewno, tylko w ataku. [[ADR/0077-prochownia-i-ogniomistrz|ADR 0077]].
- Drab (04.12.2026, #623): ewolucja Wojownika z toporem (A52), Topornik do szkolenia; wspina się w 70% czasu, także obok Drabiniarza (2,1 s i 1,4 s); topór ×1,5 przeciw drewnu i A1; 10 Ży + topór żelazny. [[ADR/0075-drab-ewolucja-topornika|ADR 0075]].
- Pikinier i Hakownik (04.12.2026, #622): ewolucje Halabardnika (A24) i Kusznika (A55), starsi do szkolenia; Pikinier ×2 przeciw konnicy i łamie szarżę, Hakownik wolno przeładowuje; proch w koszcie Hakownika dopisze #616. [[ADR/0072-pikinier-i-hakownik-ewolucje-epoki-iv|ADR 0072]].
- Nowy budynek od wybranej epoki (03.12.2026, #664): przełącznik epoki na karcie budowy i w trybie budowy (od epoki rodzaju do epoki Dworu, domyślnie epoka zamku), start na pierwszym poziomie epoki (1/6/11/16), koszt i czas to suma poziomów od startu rodzaju jednym zleceniem, wcześniejszej epoki nie blokujemy, technologie poziomów po drodze (Kaplica: U3) wymagane; serwer liczy to samo dla zlecenia na placu budowy. [[ADR/0064-nowy-budynek-od-wybranej-epoki-zamku|ADR 0064]].
- Skład wyprawy (03.12.2026, #653, #659): limity oddziałów epoki, miejsc i utrzymania zostają, a gracz po „Planuj” wybiera, które oddziały idą (ekran Skład wyprawy, wybór w zapisie); serwer przypisuje wpis armii najpierw oddziałowi tego rodzaju i liczby. [[ADR/0063-gracz-wybiera-sklad-wyprawy|ADR 0063]].
- Fale ataku i rezerwy (03.12.2026, #691): obrońca wystawia całą armię, atak do 2 fal po limit epoki oddziałów (razem w limicie miejsc i żywności); rezerwa wchodzi, gdy zwolni się miejsce w polu, i dziedziczy rozkazy 1. fali; cel: pełna armia z dobrym planem wygrywa ~40–50%. [[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]].
- Jednostki specjalne w kontekście (02.12.2026, #648): zwiad (Tropiciel, Zwiadowca) nie atakuje i nie broni, a serwer odrzuca go w armii ataku (`bad_army`); Wóz, Kopacz, Podpalacz, Taran, Kot, artyleria i Wieża tylko w ataku; Cieśla, Drabiniarz i Górnik także w obronie; Wojsko pokazuje wszystkich. [[ADR/0061-jednostki-specjalne-tylko-we-wlasciwym-kontekscie|ADR 0061]].
- Starsze jednostki nadal do szkolenia (02.12.2026, #663): po odblokowaniu następcy (A47, A8, A23) Łucznika, Tarczownika i Drużynnika da się dalej szkolić; `EVOLUTIONS` ustala tylko kolejność; Chłop zostaje tylko na epokę I. [[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]].
- Szkielet epoki IV (02.12.2026, #607): poziomy 16–20 (IV.1–IV.5, lata 1430–1550), przejście III → IV przy Dworze 15 i A12 Proch strzelniczy, krzywa i premie 16–20 (tymczasowe), Dwór po 84 h, badania IV 6400/4800/3200 i 4 h, armia 5 za poziom Dworu IV, doktryny do 5, paleta `AGE_IV`, bez flagi; boty IV (#608) przed wydaniem 0.3. [[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]
- Generałowie (02.12.2026, #589): 3 na epokę + 1 w sklepie na epokę za złoto z gry (nowy typ oferty, cena z panelu admina, bez flagi), sklepowy działa jak zwykły i zajmuje miejsce w limicie 3; imię neutralne, specjalizacja, bonus i portret, portret w bitwie cały czas pod przyciskiem tempa. [[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]].
- Sklep: pakiet „wóz” i skrócenie budowy (02.12.2026, #577): pakiet z ilościami surowców i złota, skrócenie tylko zlecenia w toku (pierwszego w kolejce), 5–240 min i nie więcej niż odnowienie, nadmiar przepada; badania i rekrutacja poza zakresem, bez flagi. [[ADR/0053-sklep-pakiety-i-skrocenie-budowy|ADR 0053]].
- Widoczność treści do epoki gracza (02.12.2026, #562): technologie, budynki w panelu budowy, podzakładki epok i boty tylko do epoki gracza; zbadane i postawione zostają; kampania botów czeka na przejście; tylko klient. [[ADR/0052-widocznosc-tresci-do-epoki-gracza|ADR 0052]].
- „Zacznij od nowa” na koncie z zamkiem na serwerze (01.12.2026, #560): serwer usuwa zamek (Edge Function `castle_reset`), gra zakłada nowy przez INSERT z tym samym seedem; złoto i budżet generałów liczą się od resetu, epoka i kampania botów od zera, ranking zostaje; raz na 10 minut, nie w trakcie ataku ani jego weryfikacji; bez sieci nie ruszy. [[ADR/0050-reset-zamku-na-serwerze|ADR 0050]].
- Obrona do ataku z zapisu zamku (01.12.2026, błąd `defense_invalid`): po każdym zapisie `castles.data` wyzwalacz ustawia `defense_layouts` na obronę z zamku w tej samej transakcji; drugie żądanie klienta zostaje dla starych APK. [[ADR/0051-obrona-do-ataku-zapisuje-serwer-z-zamkiem|ADR 0051]].
- Puklerznik (1.12.2026, #468): lekka epoki III w Koszarach po A50, miecz z Kuźni + drewniana Tarcza od Wytwórcy zbroi skórzanych + 15 żywności, HP 60, atak 13, szybkość 4, bez własnej mechaniki i bez ewolucji. Metalowy puklerz z Kuźni później (#534). [[ADR/0044-puklerznik-lekka-epoki-iii|ADR 0044]].
- Inżynieria i artyleria epok I–III (01.12.2026, #105): 3 PR-y (inżynieria I–II, artyleria, Wieża i Górnik); kładka Cieśli 10 s, naprawy Cieśli w bitwie 2 HP/s do 6 kratek, Drabiniarz skraca drabiny do 2 s, Kot −60% strzał dla machin i kopaczy, Osłona także dla Kota i Tarana; utrzymanie machin 3–10 żywności/h, Taran 5. [[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]].
- Manewry oblężenia epoki III (01.12.2026, #106, #458, #459, #460): 3 PR-y, numery 9 Wybicie wyłomu, 10 Wieża oblężnicza, 11 Podkop; Wybicie wyłomu tylko Perriera, Mangonela i Trebusz na wskazany odcinek; Wieża wiezie do 6 piechurów z parametrem `escort`; Podkop tylko Górnik, 60 górniko-sekund (TYMCZASOWE); niepasujący manewr walczy jak Szturm frontalny, serwer sprawdza zakres, epokę i technologię. [[ADR/0049-manewry-oblezenia-epoki-iii|ADR 0049]].
- Utrzymanie machin w złocie (01.12.2026, #535): małe 1 zł na dobę, duże 3 zł, liczy serwer przy zapisie zamku, bez długu (nieopłacona machina nie idzie do ataku). [[ADR/0045-utrzymanie-machin-w-zlocie|ADR 0045]].
- Miejsca kolejki budowy za złoto (30.11.2026, #447): Pałac kasztelana nie jest budynkiem, Dwór od poziomu 11 to Dom kasztelana; miejsca czekające od epoki I za 100 zł, każde kolejne +25%, najwyżej 4, na stałe; serwer sprawdza `queue.extra_slots` i odejmuje ceny od pokrycia złota; kolejka badań w #527. [[ADR/0042-miejsca-kolejki-budowy-za-zloto|ADR 0042]].
- Kusznik i ewolucja Łucznika (30.11.2026, #467): Kusznik (kusza + 10 bełtów + 15 żywności, A8, utrzymanie 2/h) strzela co 2 s, a bełt bije ciężkich ×1,5; ściana tarcz i mury działają normalnie. Łucznik → Strzelec z łukiem refleksyjnym po A47, Kusznik to osobny kafelek. [[ADR/0041-kusznik-i-ewolucja-lucznika|ADR 0041]].
- Retencja danych ataków (30.11.2026, #484): kopie zamku, obrony i plan znikają 30 dni po ataku (`mismatch`/`failed` po 90), wiersze ataków po roku, zwiad po 7 dniach, fale PvE po 30; powtórka bez kopii to „Powtórka tej obrony wygasła”. [[ADR/0039-retencja-danych-atakow|ADR 0039]].
- Ciężkie epoki III i ewolucja jednostek (30.11.2026, #466): Pawężnik (tarcza + kolczuga, A8) i Halabardnik (halabarda + kolczuga, A23 wymaga A8) zastępują w rekrutacji Tarczownika i Drużynnika, gdy da się je szkolić; wyszkoleni starzy zostają w armii, serwer zastąpienia nie egzekwuje. Wytyczne kolejnych ścieżek: #519. [[ADR/0038-ewolucja-jednostek-zastepuje-starsza-w-rekrutacji|ADR 0038]].
- Szybszy zapis zamku (30.11.2026, #483): przy UPDATE od gracza serwer pomija sprawdzenia części zapisu, które się nie zmieniły (bilans surowców, towary, rate limit i łup liczą się zawsze); część przyjęta wcześniej zostaje do zmiany, reguła wsteczna wymaga migracji. [[ADR/0036-zapis-zamku-pomija-niezmienione-czesci|ADR 0036]].
- Zużycie towarów na serwerze (30.11.2026, #493): serwer liczy dolną granicę zużycia każdego towaru (przyrost, rekrutacja, pułapki, wejścia dalszych wytwórców; cięciwy najpierw ze ścięgien), z dotychczasową tolerancją i kredytem, bez poprawki starych zamków; kody `unit_no_goods`, `trap_no_goods`, `goods_no_inputs`. [[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow|ADR 0035]].
- Wytwórcy bez złota (30.11.2026, #464): Płatnerz robi kolczugi (2 żelaza + 1 skóra) i zbroje płytowe (3 żelaza + 1 skóra) zamiast „żelazo + złoto”; Pawężnik i Halabardnik biorą kolczugę, Rycerz konny zbroję płytową. [[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]].
- Bitwą nikt nie steruje (działa plan); klany i sojusze w późniejszych wersjach; gra darmowa z dobrowolnymi reklamami.
- **Czy każdy budynek ma 2×2?** Nie: Koszary 3×3, budynki wojska, Magazyn i pola 3×2, stare budynki w starym rozmiarze (#340, 26.11.2026, [[ADR/0005-rozmiary-budynkow|ADR 0005]]).
- **Ile oddziałów w planie ataku?** 3 w epoce I, potem 4 / 5 / 6 / 7 / 8 do epoki VI (`AttackPlan`, 16.11.2026).
- Celem ataku jest donżon (Wieża grodowa od epoki I), nie Dwór (#120).
- Gaszenie pożarów + Studnia weszły z #35 / #20.
- Generał nie stoi na siatce; PvE max poziom 2; awans w Dworze za PD i złoto (#31 / #273).
- Przejście I → II: Dwór 5 + O1 + G1 + A7; przebudowa L6; budynki max→lvl1 z bonusami (#34 / #261). Liczby epoki II: [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]] (#262).
- Historia obron (26.11.2026, #328): okno po połączeniu z liczbą ataków, lista z nickiem i siłą armii atakującego z serwera; siła obrony atakującego odłożona do #293. [[ADR/0003-historia-obron-z-nickiem-i-sila-napastnika|ADR 0003]].
- Siła celu PvP (26.11.2026, #293): serwer liczy siłę obrony z własnej kopii zamku, karta celu, karta bota i historia obron pokazują tylko przedział o stałych granicach, także po zwiadzie. [[ADR/0004-sila-celu-pvp-przedzial-z-serwera|ADR 0004]].
- Wymuszenie aktualizacji (26.11.2026, #336): komunikat o nowej wersji ze sklepem i blokada gry poniżej minimum z serwera, także offline; serwer odrzuca starsze klienty. [[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]].
- Wersja symulacji ataku (27.11.2026, #354): klient podaje ją przy zatwierdzeniu ataku, a wersja bez packa na serwerze blokuje atak z komunikatem o aktualizacji. [[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]].
- Pierwsza passa balansu i premie poziomów 6–10 (27.11.2026, #262): ciągła krzywa kosztu i czasu przez 10 poziomów, premie epoki II rosną dalej (tablice do poziomu 10), Dwór II.1–II.5 z własnej tabeli; z Opcji C z [[Balans]] została zasada reklam i sklepu, reszta odrzucona. Liczby tymczasowe. [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]].
- Premie szkolenia, kolców w fosie i Kopca na poziomach 6–10 (27.11.2026, #387): kolejka 7–11, tempo 230–400%, kolce 7–11 HP/s, Kopiec +2/+2/+2/+3/+3, zwiad z poziomem do 10. Liczby tymczasowe. [[ADR/0013-premie-szkolenia-fosy-i-kopca-w-epoce-ii|ADR 0013]].
- Dobór PvP (27.11.2026, #383): dobór, zwiad i start ataku tylko w tej samej epoce; bez graczy w epoce karty uzupełniają boty z Wyprawy jak dotąd. [[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]].
- Powiadomienia push (27.11.2026, #30): o ataku przez FCM z `finish_attack` (raz na atak, bez nicku), tokeny w `push_tokens` tylko dla serwera, zgoda po okienku w grze, własna wtyczka Android, koniec budowy lokalnie. [[ADR/0012-powiadomienia-push-fcm|ADR 0012]].
- Budynki epoki II od poziomu 6 i Młyn (27.11.2026, #102): budynek nowej epoki stawia się na poziomie narastającym 6 i ulepsza do 10; Młyn to G5 z premią +4–20% żywności (#388). Liczby tymczasowe. [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]].
- Sklep w Targu bez reklam (27.11.2026, #408): Targ stoi od startu i otwiera sklep z darmowymi ofertami z odnowieniem (min. 1 h, złoto do 100, inne do 2000), grupy po 3 z panelu admina, odbiór i złoto przez serwer. Zakupy i reklamy dalej w #174. [[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]].
- Postęp kampanii botów (27.11.2026, #386): licznik zdobytych zamków-botów trzyma serwer (`players.bots_beaten`, tylko wyzwalacz), `begin_attack` odrzuca zablokowanego bota, import z `attacks`, karty Wyprawy tylko z odblokowanymi botami; weryfikacja wyniku z botem przez worker w #413. [[ADR/0015-postep-kampanii-botow-na-serwerze|ADR 0015]].
- Weryfikacja ataków na zamki-boty (27.11.2026, #413): worker liczy ataki na boty z `BotRoster` i seedem z serwera, klucz `bot_verification_mode` (domyślnie `shadow`), atak online przez `launch_attack`, kolejka PvP przed botami; UX w #417. [[ADR/0016-weryfikacja-atakow-na-zamki-boty|ADR 0016]].
- Porzucanie ataku po poznaniu seeda (28.11.2026, #425): porzucony atak z zatwierdzonym planem (PvP i bot) rozstrzyga worker i daje skutki z jego wyniku, w `shadow` i `enforce`; bez limitu porzuceń; wynik wyprawy w `PendingFinish`; straty armii na serwerze w osobnym tickecie. [[ADR/0018-porzucony-atak-rozstrzyga-serwer|ADR 0018]].
- Flagi z panelu admina (28.11.2026, #280): `feature_flags` w repo gry, rodzaje offer/event/feature, gracz tylko czyta (bez uuid admina), okno na czasie serwera, bez wiersza `feature.*` włączone, reszta wyłączona; flaga tylko pokazuje i ukrywa, nagród nie daje; na razie żadna funkcja nie ma flagi. [[ADR/0021-flagi-z-panelu-admina|ADR 0021]].
- Donżon rośnie z epoką (29.11.2026, #103): pierwszy poziom epoki (1 / 6 / 11, na karcie „poziom 1 / 2 / 3”), skok za darmo przy przebudowie Dworu na nową epokę, wytrzymałość z poziomu, nazwy Wieża grodowa / Wieża na kopcu / Donżon; serwer przyjmuje donżon nie wyższy niż epoka zamku. [[ADR/0027-donzon-rosnie-z-epoka|ADR 0027]].
- Budynki epoki III (29.11.2026, #103): 9 PR-ów (kamienny wygląd, O5–O10 i O6, Brona, Baszta okrągła, Machikuły, Fosa wodna, Pałac kasztelana, Fałszywe stanowiska, G7); nazwy od poziomu bez O6; od poziomu 11 mur, baszta, donżon, wał i fosa z kamienia (bez premii topora i ognia), Brama z broną drewniana. [[ADR/0026-budynki-epoki-iii-kamien-od-poziomu-11|ADR 0026]].
- O7 Brona (2.12.2026, #443): Brama z broną (od poziomu 11) z O7 po pierwszym wyłamaniu nie pada, tylko opada brona i wraca z 50% HP; ogień gaśnie, konnica dalej wyjeżdża, naprawa do pełna. [[ADR/0057-brona-opada-po-wylamaniu-bramy|ADR 0057]].
- Epoka III, szkielet i przejście II → III (28.11.2026, #38 / #104): przejście przy Dworze 10 i G6 ★, poziomy 11–15 z krzywej (tymczasowe), paleta `AGE_III`, nazwy od poziomu 11 bez przebudowy, Targ nie jest budynkiem; bez flagi, z nowym `sim_version` i `min_code` od dnia migracji. Budynki z #103 i boty (#433) osobno. [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]].
- Straty armii atakującego (28.11.2026, #427): odejmuje serwer przy zapisie zamku (`castle_army_pending` → `army_applied`), telefon trzyma poległych do rozliczenia, próg `army_losses_min_sim` dla nowych klientów. [[ADR/0019-straty-armii-liczy-serwer|ADR 0019]].
- Klient czeka na wynik weryfikacji w `enforce` (28.11.2026, #417): `finish_attack` zwraca `verifying` i `failed`, klient odpytuje ponownie, łup z telefonu pokazuje się jako oczekujący, a bot odblokowuje się po potwierdzeniu serwera; wydanie z #417 i `min_code` przed `enforce`. [[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]].
- Sanity układu obrony (28.11.2026, #421): `defense_layouts` tylko równe `castles.data.defense`, kształt obrony (zadania oddziałów z armii, kratki na mapie, pułapki z technologią i epoką w limicie Dworu) sprawdza zapis zamku, `begin_attack` odrzuca rozjechany układ (`defense_invalid`); geometria zostaje w symulacji. [[ADR/0020-uklad-obrony-tylko-z-zamku|ADR 0020]].
- Wynik fal PvE z telefonu (28.11.2026, #420): serwer nie weryfikuje `won`, zostaje limit ekonomiczny z #288 (nagroda raz na falę i konto, wygrana najwcześniej 5 s po starcie); wariant twardy z workerem, gdy fale staną się powtarzalne, nagroda przestanie być jednorazowa albo suma nagród przekroczy 2× obecną. [[ADR/0024-fale-pve-limit-ekonomiczny|ADR 0024]].
- Model F2P i złoto (29.11.2026): gra darmowa z reklamami z nagrodą i dobrowolnymi zakupami; złoto także z łupu PvP, za złoto skracanie czasu, ukryte technologie (alternatywa, nie pay-to-win), jednostki, perki i szkolenie generałów. Szczegóły i pytania: [[Ekonomia i złoto]].
- Raport o ataku rozstrzygniętym przez serwer (29.11.2026, #431): porzucony atak z planem pokazuje wynik workera po odpytaniu `finish_attack` (bez pusha, push do obrońcy w #457); obrońca nie widzi ataku bez wyniku serwera w `enforce`; bez flagi, serwer przed klientem. [[ADR/0028-raport-ataku-rozstrzygnietego-przez-serwer|ADR 0028]].
- Poczta władcy (28.11.2026, #411 / #422): wiadomości i nagrody tylko z panelu admina (jeden gracz, wybrani do 50 albo wszyscy), wiersz na odbiorcę, nagroda do 5000 na surowiec i 500 złota, 20 z nagrodą na dobę, odbiór przez serwer w całości albo wcale, wygasanie po 30 dniach. [[ADR/0025-poczta-wladcy|ADR 0025]].
- Push o ataku rozstrzygniętym przez serwer (29.11.2026, #457): sweep `pg_cron` + `pg_net` → Edge Function `attack_push` z sekretem z Vault, okno 6 h, 100 ataków na minutę, także porzucone ataki, bez pusha do atakującego i bez flagi. [[ADR/0029-push-po-wyniku-workera|ADR 0029]].
- Raporty błędów z gry (01.12.2026, #500): logger Godota (błędy skryptów, silnika i shaderów, bez ostrzeżeń), domyślnie włączone z przełącznikiem w Ustawieniach, `player_id` z kaskadą, 100 wierszy na gracza na godzinę, retencja 30 dni, odczyt tylko admin, bez flagi. [[ADR/0048-raporty-bledow-z-gry|ADR 0048]].
- Zgłoszenia błędów od graczy (02.12.2026, #452): formularz w Ustawieniach (ekran Konto), opis 10–500 znaków z kategorią i kontekstem bez danych osobowych, RPC z graczem z tokenu, 3 na godzinę i 10 na dobę, statusy w panelu admina, zamknięte usuwane po 90 dniach, bez flagi. [[ADR/0056-zgloszenia-bledow-od-graczy|ADR 0056]].

## Pytania otwarte

- [ ] Zakupy w grze są ustalone (29.11.2026); pakiet „wóz” i skrócenie budowy ustalone w [[ADR/0053-sklep-pakiety-i-skrocenie-budowy|ADR 0053]] (02.12.2026); otwarte zostają pakiet startowy / „wesprzyj twórcę”, karta miesięczna, łup złota z PvP i limity: [[Ekonomia i złoto]]. Ticket sklepu: #174.
- [ ] Czy ranking PvP ma sezony z resetem co kilka tygodni? (Roadmapa od 0.3 / #45.)
- [ ] Samouczek: czy #185 wystarczy, a mini-highlight UI (#251) idzie osobno?
- [ ] Efekt G7 Prawo targowe: Targ nie jest budynkiem ([[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]), do ustalenia w #103.

## Braki (kod / tickety vs vault)

### Domknięcie bieżących

| Brak | Ticket | Uwagi |
| --- | --- | --- |
| Pełne efekty 34 technologii | #12 | drzewko i część premii są; reszta efektów otwarta |
| Dwór przez epoki + garnizon UI | #81 | w PR: 4 miejsca za poziom Dworu, +20% HP przy donżonie, bez ataku (decyzja 23.11.2026); liczby do testu na telefonie |
| Wynik bitwy: % / gwiazdki / łup UI | #99 | odbudowa / ruiny są (#255); reszta UI otwarta |
| Perki władcy | #32 | generałowie #31 gotowe |
| Powiadomienia push | #30 | ustalone w [[ADR/0012-powiadomienia-push-fcm\|ADR 0012]]; serwer (#402) i klient z wtyczką Android (#407) na `main`, koniec budowy w #410; do działania brakuje projektu Firebase, sekretów i testu na telefonie |
| Ranking PvE (ticket zbiorczy) | #242 | kod rankingu #264–#265; checklist issue |
| Mini-samouczek UI do 6 żołnierzy | #251 | — |
| Życie w zamku | #36 | — |
| Reklamy z nagrodą | #33 | [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]], kod w toku |
| Wygląd zamku / teren | #150 | — |
| Obrót kamery | #151 | — |

### Zamknięte niedawno (nie trzymać jako braków)

#19, #20, #28, #29 (rdzeń), #31, #35, #89, #101, #164, #166, #185, #199, #214, #225, #226,
#262 (balans epoki II / #384), #383 (same-age PvP / #395), #388 (Młyn / #396), #354 (`sim_version` / #382)
— szczegóły w [[Stan prac]] / [[Bugs]].

### Świadomie później (po MVP / 1.0)

Epoka III w 0.2 (#104, #103; [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]), epoki IV–VI (#93–#96), sezony i ligi, kampania PvE, osiągnięcia, i18n, zgodność ze sklepem — [[Roadmapa do 1.0]]. Pozostałe budynki epoki II z #102 (Pomost, Częstokół, Kaplica, zasięg Domu zwiadowców); Młyn (#388) już na `main`.

Powiązane: [[Koncept gry]], [[Plan MVP]], [[Stan prac]], [[Bugs]], [[Balans]], [[Model wydania]], [[Ekonomia i złoto]]
