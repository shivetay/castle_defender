extends Node2D
## Widok zamku z budynkami epoki I, ekonomią i kolejką budowy. Teren 64×64 kratki z seeda i pas 4 kratek dookoła,
## siatka budowy, kamera z gestami. Na środku od startu stoi Dwór (poziom zamku).
## Tryb oglądania: dotknięcie budynku otwiera kartę z przyciskami Ulepsz, Rozbierz (albo Anuluj
## dla zlecenia w kolejce) i Zamknij, z kosztem ulepszenia. Przycisk Buduj otwiera panel budowy
## (BuildPanel), a Postaw włącza tryb budowy wybranego budynku: dotknięcie wolnej trawy zleca budowę (koszt schodzi od razu, na kratkach staje plac budowy,
## budynek powstaje po czasie z BuildConfig); Zmień wraca do panelu, Gotowe i Anuluj do oglądania. Surowce i budowa
## idą dalej, gdy gra jest w tle albo zamknięta; po powrocie komunikat podaje, ile przybyło.
## Przycisk Wojsko otwiera ekran rekrutacji wszystkich jednostek (RecruitPanel); karta budynku wojskowego
## nie ma już Szkol (#770).
## Przycisk Obrona otwiera ustawienia obrony (DefensePanel, #19, #20): oddziałom załogi daje się
## zadania (Obrona odcinka, Patrol) w strefie wokół donżonu i ustawia priorytet celów wież.
## Przycisk Kolejka (albo czas budowy na górnym pasku) otwiera ekran Kolejka (QueuePanel, #163) z zakładkami
## Budynki, Jednostki i Badania: co się buduje, szkoli i bada, z anulowaniem budowy.
## Przycisk Badania otwiera drzewko technologii (ResearchPanel); badanie trwa w czasie zegarowym
## jak budowa, jedno naraz.
## Gra zapisuje się (SaveGame) po każdej akcji, po ukończeniu budowy i przy zejściu do tła,
## a przy starcie wczytuje zapis i nadrabia czas nieobecności.

## Ile pikseli od krawędzi wolnej luki w linii umocnień dotknięcie sąsiedniego odcinka
## w trybie budowy nadal stawia odcinek w luce (z 8 px kratki).
const GAP_TAP_TOLERANCE := 3
## Warstwa zasłony ładowania (#316): nad całym UI i widokami bitwy.
const LOADER_LAYER := 100
## Warstwa okna aktualizacji (#336): nad zasłoną ładowania.
const UPDATE_LAYER := 110
## Ekran tytułowy (#360): nad zasłoną ładowania, pod oknem aktualizacji.
const TITLE_LAYER := 105
const UPDATE_OFFLINE_NOTE := "Goniec nie dotarł do kancelarii"
const UPDATE_STILL_NOTE := "Nadal potrzebna aktualizacja"
const UPDATE_STORE_NOTE := "Nie udało się otworzyć sklepu"


## Komunikat, gdy Rybak nie styka się z wodą (#122).
const WATER_HINT := "%s musi stać tuż przy rzece"
## Pomost strzelecki (#389) staje tylko na gotowym odcinku Wału ziemnego.
const PLATFORM_HINT := "Hurdycję stawiasz na gotowym wale grodowym"
const SLUICE_HINT := "Śluzę stawiasz bokiem przy Fosie zalewowej"
const COVERED_WAY_HINT := "Drogę krytą stawiasz bokiem przy fosie"
const BARBICAN_HINT := "Barbakan stawiasz przed Bramą, od zewnątrz"
## Strzałka podglądu budowy na krawędzi mapy (#509).
const PREVIEW_EDGE_MESSAGE := "Dalej jest już koniec mapy"
## Krycie Bastionu i Fortu zewnętrznego w ramce podglądu (#959, _draw_facing_ghost): grot widać, a teren pod spodem też.
const PREVIEW_GHOST_ALPHA := 0.6
## Obrót grotu Bastionu przed wskazaniem miejsca (#959): grot od Dworu zależy od miejsca, więc najpierw miejsce.
const FACING_NEEDS_SPOT := "Najpierw dotknij miejsca na Bastion"
const KEEP_NO_ROOM := "Brak miejsca na donżon: rozbierz coś obok Dworu"
## #648: zwiad nie idzie do ataku, a zwiad, Wóz, Kopacz, Podpalacz i machiny nie bronią zamku.
const NO_ATTACKERS := "Zwiad i wozy nie atakują: wyszkol wojsko"
const NO_DEFENDERS := "Zwiad i machiny nie bronią: wyszkol wojsko"
## Stary zapis bez wolnego 4×4 na Targ (#408): Targ stanie sam, gdy miejsce się zwolni (_ensure_market).
const MARKET_NO_ROOM := "Zrób miejsce 4×4 na Targ"
## Tak samo Tablica (#707): staje sama, gdy zwolni się 2×2 przy Dworze (_ensure_notice_board).
const NOTICE_BOARD_NO_ROOM := "Zrób miejsce 2×2 na Tablicę"

## Komunikat w trybie oglądania.
const DEFAULT_MESSAGE := Hud.VIEW_MESSAGE
## Podświetlenie rodzaju (#1224): nazwa i liczba budynków, i miejsce na paski, kolumnę przycisków i portret przy krawędziach.
const HIGHLIGHT_MESSAGE := "%s: %d na zamku"
const HIGHLIGHT_INSET := Vector2(36, 18)
## Linia karty Strażnicy (#177): jeden poziom, więc zamiast kosztu ulepszenia krótki opis.
const WATCHTOWER_INFO := "Fale, wyprawy i rankingi"
## Komunikaty trofeum sezonu (#822): tryb budowy, zła kratka i rozbiórka.
const TROPHY_BUILD_MESSAGE := "Trofeum Sezonu %d: bez kosztu, staje od razu"
const TROPHY_NO_PLACE := "Tu nie postawisz trofeum"
const TROPHY_PLACED_MESSAGE := "Trofeum Sezonu %d stoi na zamku"
const TROPHY_REMOVED_MESSAGE := "Trofeum wróciło do kolekcji"
const TROPHY_NOT_OWNED := "Tego trofeum nie ma w kolekcji"
## Linia karty donżonu (#232): bez ulepszeń i rozbiórki, strzela jak wieża.
const KEEP_INFO := "Cel ataku, strzela ze strzelcem"
## Opis karty Targu (#408).
const MARKET_INFO := "Darmowe oferty w Sklepie, z odnowieniem"
## Opis karty Komendy umocnień (#199), gdy nie trwa Sprawdź i nie ma wyniku.
const SEAL_HOUSE_INFO := "Sprawdź szczelność umocnień"
const MINE_RISK_INFO := "Złote odcinki bez Kontrmin: %d"
const MINE_SAFE_INFO := "Kontrminy pilnują całego muru"
const DAMAGE_MESSAGE := "Ruiny odbudowują się same"
## Opis karty Chaty tropicieli (#28), gdy nie ma misji ani raportu.
const SCOUT_HOUSE_INFO := "Zwiad wysyłasz z ekranu Wyprawy"
## Karta Komendy, gdy gracz wskazał lukę (#199).
const SEAL_SELECTED_INFO := "Wybrana luka: Domknij ją"
## Zapas w px przy dotknięciu czerwonej luki (kratka ma 8 px, cel dotyku co najmniej 12 px).
const SEAL_TAP_TOLERANCE := 3.0
## Podgląd bitwy w wersji debug (#15): godot --path . -- --battle-preview. Bitwę z gry uruchomi #16.
const BATTLE_PREVIEW_ARG := "--battle-preview"

## Seed terenu: nowa gra losuje go (WorldSeed), wczytana bierze z zapisu.
var world_seed := 0

var terrain: TerrainMap
var grid: BuildGrid
var camera: PanZoomCamera
var hud: Hud
var textures := BuildingTextures.new()
var economy: Economy
var queue := BuildQueue.new()
var research := Research.new()
var goods: Goods
var recruitment := Recruitment.new()
var recruit_panel: RecruitPanel
var research_panel: ResearchPanel
## Ustawienia (#177) pod zębatką w kolumnie HUD-u.
var settings_panel: SettingsPanel
var sound: SoundFx
## Raporty błędów z gry (#500, ADR 0048): logger Godota z kolejką; paczki wysyła `net`.
var error_logger: ErrorLogger
## Warstwa ekranu tytułowego, póki jest na ekranie (gwar zamku czeka na „Graj”, #476).
var _title_layer: CanvasLayer
## Aplikacja w tle albo bez fokusu: gwar milknie.
var _in_background := false
## Konto gracza w Supabase (#22); bez konfiguracji albo sieci gra działa offline.
var net: SupabaseClient
## Zamek właśnie wrócił z serwera (#23); zmienna statyczna przetrwa przeładowanie sceny.
static var _restored_from_server := false
## Konto zniknęło z serwera i gra zaczęła od zera (#501): po przeładowaniu sceny raz pokazujemy okienko.
static var _account_lost_notice := false
## Zamek z serwera leży już w zapisie i scena czeka na przeładowanie: lokalny zapis by go nadpisał.
var _restoring := false
## Tożsamość gracza z onboardingu (#228): imię, nazwa zamku i władca. Null, dopóki gracz jej nie poda;
## wtedy panel onboardingu przykrywa zamek, a zamek nie idzie na serwer.
var identity: PlayerProfile.Identity
var onboarding: OnboardingPanel
## Zasłona ładowania przy synchronizacji z serwerem (#316), na własnej warstwie nad całym UI.
var sync_loader: SyncLoaderPanel
## Okno aktualizacji (#336, ADR 0006): komunikat o nowej wersji albo blokada gry.
var update_panel: UpdatePanel
var _update_layer: CanvasLayer
## Ostatnia polityka wersji z serwera (z `user://version_policy.json` do pierwszej odpowiedzi); null: nigdy.
var version_policy: ClientVersion.Policy
## Kiedy ostatnio pytaliśmy serwer o politykę (unix s), także bez odpowiedzi.
var _version_asked_s := 0
## Mini-samouczek UI (#251): stan z profilu (TutorialHints.State) i okno z pytaniem, póki otwarte.
var tutorial_state: int = TutorialHints.State.ASK
var tutorial_prompt: TutorialPrompt
## Ochrona nowego gracza (#1124): sekundy do końca z ostatniej odpowiedzi serwera albo NewcomerNet.UNKNOWN.
var _newcomer_left := NewcomerNet.UNKNOWN
## Obie ochrony przed atakiem dla tarczy przy portrecie (#1234).
var _attack_shield := AttackShield.new()
var build_panel: BuildPanel
var queue_panel: QueuePanel
## Ile fal samouczka PvE (#16) gracz obronił; trwająca bitwa (null poza bitwą).
var pve_cleared := 0
## Kolejna fala po samouczku, którą nagrodzi serwer (jego licznik, ADR 0104); nagrodę w oknie liczy się z niej.
var pve_reward_wave := PveWaves.COUNT
var battle_view: BattleView
## Stan zniszczeń budynków własnego zamku w trwającej bitwie (BattleView.states_of).
var battle_states: Dictionary = {}
## Ruiny po atakach PvP na zamek gracza (#99): odbudowują się same, w ruinie Chata drwala i Rybak
## produkują mniej. Przychodzą z serwera (DefenseLog) po połączeniu, nie trafiają do zapisu.
var ruins := Ruins.new()
## Stany ruin narysowane ostatnio (id → BuildingTypes.State), żeby przerysować mapę tylko przy zmianie.
var _ruin_states: Dictionary = {}
## Sekunda odliczania odbudowy na otwartej karcie ruiny (#989), -1 gdy karta nie pokazuje ruiny.
var _card_ruin_s := -1
var _battle_wave := -1
## Oddziały armii w kolejności oddziałów bitwy, do rozliczenia strat po fali (#164).
var _battle_ids: Array[int] = []
## Ranni, którzy wrócili po ostatnim _apply_losses (#108), w ludziach (#862).
var _healed := 0
## Z tą wyprawą jedzie namiot medyka (#642): wybór ze Składu wyprawy, ważny do końca bitwy.
var _tent := false
## Ile wozów taborowych jedzie z wyprawą (#1377): wybór ze Składu wyprawy, jak `_tent`.
var _wagons := 0
## Skład oddziałów `_battle_ids` ([rodzaj, liczba]) z chwili startu bitwy: do strat i capacity łupu (#25). Kto wyszkoli
## się później, w bitwie nie walczy.
var _battle_army: Array = []
## Armia ataku na zamek-bota z chwili otwarcia planu: skład, id oddziałów w tej samej kolejności i ile z nich idzie
## w 1. fali (#691). Kto wyszkoli się podczas planowania, zostaje w domu.
var _bot_army: Array = []
var _bot_ids: Array[int] = []
var _bot_front := 0
## Wielkości fal ataku na bota przy 3 i 4 falach (ADR 0172, AttackPick.sizes).
var _bot_sizes: Array[int] = []
## Atak na zamek-cel (#17): zapisany plan, ile zamków gracz już zdobył, ekran planu i zamek-cel.
var attack_plan := AttackPlan.new()
var bots_beaten := 0
## Cel Wyprawy: numer zamku-bota na liście BotRoster (#26) i ekran wyboru zamku.
var attack_target := 0
var bot_picker: BotPicker
## Skład wyprawy (#653, #659, ADR 0063): wybór gracza z zapisu i ekran wyboru po „Planuj”.
var attack_pick := AttackPick.new()
var army_picker: ArmyPicker
## Cel czekający na wybór składu: zamek-bot (numer) albo gracz; `_pick_from_list`: Planuj z listy botów.
var _pick_bot := -1
var _pick_player: TargetSearch.Target = null
var _pick_from_list := false
## Wybór 3 celów Wyprawy (#24): gracze z serwera i zamki-boty.
var target_picker: TargetPicker
## Rankingi z karty Strażnicy: PvP ataku i obrony (#27) oraz PvE (#242), tabele z serwera.
var ranking_panel: RankingPanel
## Okno wyniku ataku (#99), a po powtórce raport obrony (#29).
var result_panel: ResultPanel
## Powtórki (#29): lista ostatnich obron, wczytywanie powtórki z serwera i trwająca powtórka.
var replay_panel: ReplayPanel
var _replay: BattleReplay
var _replaying := false
## Szybka bitwa (#260, ADR 0082): trwająca bitwa została opłacona i pominięta, więc jej wynik idzie z flagą `quick`.
var _quick := false
## Chwila (Time.get_ticks_msec) przyjęcia startu fali przez serwer: wynik szybkiej fali czeka do
## WAVE_MIN_MS po niej, bo serwer odrzuca wygraną szybszą niż 5 s (`wave_too_fast`, #288).
var _wave_started_ms := -1
var _replay_loading := false
## Historia obron (#328): ostatnia lista z serwera, okienko o nowych atakach, koniec najnowszej obrony,
## o której okienko już mówiło w tej sesji (żeby nie wracało przy każdym powrocie do gry), i czy
## Historię otworzyło okienko (Wróć zamyka ją wtedy bez ustawień obrony).
var _defense_history: Array[DefenseLog.Report] = []
## PD komendanta z obron (ADR 0163) od ostatniego okienka o ataku, do dopisania w jego tekście.
var _defense_xp_gain := 0
var defense_notice: DefenseNotice
var _noticed_s := 0
var _history_from_notice := false
## Powiadomienia push (#30, ADR 0012): wtyczka Androida, okienko zgody przy Wyprawie, token urządzenia
## z tej sesji (tylko w pamięci) i ustawienia, które serwer już potwierdził (-1: jeszcze nic).
var push: PushNotifications
## Logowanie kontem Google (#292): wtyczka Androida i nonce trwającego logowania.
var google: GoogleSignIn
var _google_nonce := ""
var push_prompt: PushPrompt
## Okno przed falą Oblężenia (#753): skład fali i nagroda, fala rusza po „Zacznij”.
var siege_prompt: SiegePrompt
## Ostrzeżenie przed atakiem na gracza, dopóki trwa ochrona nowego gracza (#1124).
var attack_warning: AttackWarning
var _push_token := ""
## Ustawienia pushy znane serwerowi (push_state: Ataki, Wóz kupca i język), -1: jeszcze nic nie wysłano.
var _push_sent := -1
var _push_sending := -1
var planner: AttackPlanner
var attack_panel: AttackPanel
## Okienko z informacją (produkcja surowca, limit armii).
var info_popup: InfoPopup
## Ustawienia obrony (#19): posterunki załogi i panel edycji (widoczny w trybie edycji obrony).
var defense := DefensePlan.new()
var defense_panel: DefensePanel
## Sprawdzanie szczelności z Komendy umocnień (#199).
var seal_check := SealCheck.new()
## Odcinki bez Kontrmin na otwartej karcie Kasztelanii (#711); liczone z kartą, a rysowane co klatkę bez liczenia.
var _mine_risk: Array[int] = []
## Zwiad (#28) z Chaty tropicieli: misja w drodze i raporty o zamkach-celach.
var scouting := Scouting.new()
## Generałowie (#31): rekrutacja w Dworze, generał ataku i komendant obrony (DefensePlan.commander).
var generals := Generals.new()
## Płatne odświeżenia celów Wyprawy (#313): dzienny licznik ceny.
var target_refresh := TargetRefresh.new()
## Doktryna zamku z S5 (#107, ADR 0047); jej numer ma też siatka (grid.doctrine) dla bitwy w obronie.
var doctrine := CastleDoctrine.new()
var generals_panel: GeneralsPanel
## Statystyki zamku z karty Dworu (#564).
var stats_panel: StatsPanel
## Zwiady z karty Stanicy zwiadu: zwiad w drodze i raporty.
var scout_panel: ScoutPanel
var damage_panel: DamagePanel
## Okno nowego raportu zwiadu z oka przy portrecie (Atakuj, Odrzuć).
var scout_notice: ScoutNotice
var ruler_panel: RulerPanel
## Sklep w Targu (#408).
var shop_panel: ShopPanel
## Poczta władcy (#411) z panelu władcy; ostatnia skrzynka z serwera (do zwoju przy portrecie).
var mail_panel: MailPanel
## Skarbiec (#832) z okienka władcy.
var treasury_panel: TreasuryPanel
## Ekran „Wygląd władcy” (#60, ADR 0158) z dużego portretu w okienku władcy.
var ruler_look_panel: RulerLookPanel
## Wybór wyglądu złożony, gdy żądanie Skarbca było w drodze (np. okresowe odświeżenie); idzie po jego odpowiedzi.
var _pending_look_pick: Dictionary = {}
## Stan Skarbca z pliku (offline) i konto, dla którego go wczytano.
var _treasury_file: TreasuryNet.State = null
var _treasury_file_user := "-"
## Liga proporca na Dworze (#60) i stan Skarbca, z którego ją wzięto: pokaz parsuje się raz na nowy stan, nie co klatkę.
var _pennant_state: TreasuryNet.State = null
var _pennant_cached := -1
## Tablica (#707, ADR 0085): Wieści; najwyższe obejrzane id z NewsBoard.PATH (herold, gdy jest nowsza).
var news_panel: NewsPanel
## Ekran „Nowy sezon” (#640) po zerowaniu zamku na start sezonu.
var new_season_panel: NewSeasonPanel
## Serwer usunął zamek, a gra czeka na stan władców, zanim zacznie od nowa (#1212).
var _new_castle_wait := false
## Władcy sezonowi (#871): wybór na sezon z panelu władcy i kolejność w drafcie.
var season_ruler_panel: SeasonRulerPanel
## Wiki (#803) z Ustawień: hasła o jednostkach, budynkach, klasach, towarach i generałach.
var wiki_panel: WikiPanel
var _news_seen := 0
var _mail: Array[MailNet.Message] = []
var _mail_loaded := false
var _mail_reward_due := false
const MAIL_REWARD_PREFIX := "Z poczty: "
## Skrzynia Poborcy podatkowego (#372, ADR 0090): ostatni stan z serwera (null: zamek bez skrzyni albo jeszcze nie
## pobrany), czy serwer już odpowiedział i czy złoto z odbioru czeka na zapis zamku (`loot_applied`).
var _tax: TaxNet.Status = null
var _tax_known := false
var _tax_reward_due := false
## Dar władcy (#49, ADR 0119): okno, ostatni stan z serwera i nagroda w drodze do zapisu zamku.
var login_reward_panel: LoginRewardPanel
var _gift: LoginRewardNet.Status = null
## Serwer odrzucił założenie zamku, a okienko o tym jeszcze się nie pokazało.
var _refused_notice_due := false
## Ochrona nowego gracza się skończyła, a okienko o tym jeszcze się nie pokazało (#1185).
var _protection_notice_due := false
var _gift_reward_due := false
## Chwila (Time.get_ticks_msec) próby przyłożenia czekającego przyspieszenia daru do budowy w toku; -1: brak.
## Przy nowym zleceniu próba czeka na zapis zamku z nim (`_gift_build_save`).
var _gift_build_at := -1
## Serwer nie widział budowy w toku (`no_build`): kolejna próba dopiero przy nowym zleceniu, nie z każdego stanu daru.
var _gift_build_wait := false
const GIFT_REWARD_PREFIX := "Dar władcy: "
## Serwer przyjął odbiór oferty: najbliższy łup z zapisu zamku to nagroda ze sklepu (komunikat).
var _shop_reward_due := false
const SHOP_REWARD_PREFIX := "Ze sklepu: "
## Kupiony generał ze sklepu (#599): najbliższa strata z zapisu zamku to jego cena zdjęta przez serwer (komunikat).
var _general_paid_due := false
const GENERAL_PAID_PREFIX := "Za generała: "
## Kupiona kosmetyka (#1069): najbliższa strata z zapisu zamku to jej cena zdjęta przez serwer (komunikat).
var _cosmetic_paid_due := false
const COSMETIC_PAID_PREFIX := "Za wygląd: "
## Założenie zamku z nadmiarem surowców (#1336): najbliższa strata z zapisu zamku to nadmiar obcięty przez serwer.
var _first_trim_due := false
const FIRST_TRIM_PREFIX := "Nadmiar przepadł: "
## Zakup u kupca (#268): najbliższa zmiana zapasów z zapisu zamku to towar i cena z wozu (komunikat).
var _merchant_due := false
const MERCHANT_PREFIX := "Od kupca: "
## Wóz kupca przy Targu (#268): sprawdzany co WAGON_CHECK_S s z flag (wizyta kończy się bez nowych flag).
const WAGON_CHECK_S := 1.0
var _wagon_check_left := 0.0
## Reklamy z nagrodą (#33, ADR 0074): przebieg reklamy, ostatni katalog ofert za reklamę (null: jeszcze nieznany),
## zaległe pobrania (katalog, okna ×2) do najbliższej wolnej chwili kanału reklam i komunikat łupu za reklamę.
var rewarded: RewardedAds
var _ad_catalog: AdNet.Catalog
var _ads_catalog_due := false
var _boosts_due := false
var _ad_reward_due := false
var purchases: PlayPurchases
## Kupione złoto, które ma przyjść z najbliższym zapisem zamku (tylko do komunikatu).
var _purchase_gold := 0
## Paczka, dla której gracz loguje się z Targu kontem Google (#894); pusty: logowanie z Ustawień.
var _pay_after_login := ""
## Okienko o zakupie innego zamku czeka na wolny ekran.
var _other_castle_due := false
const AD_REWARD_PREFIX := "Za reklamę: "
## Złoto kupione w Google Play (#894), które serwer dopisał przy zapisie zamku.
const PURCHASE_PREFIX := "Zakup dotarł: "
## Pieczęć reklamy pod portretem (#33) bez oferty do obejrzenia (magazyn pełny, brak budowy, limity ofert).
const AD_SEAL_EMPTY := "Teraz nic do odebrania za reklamę"
## Nagrody PvP za reklamę (#636, #638, ADR 0144): komunikaty po nagrodzie i przy wyczerpanym limicie doby.
const AD_VOUCHER_GRANTED := "Talon na zwiad: następny zwiad pewny, koszt wróci"
const AD_GUARD_GRANTED := "Ochrona magazynu: %d%% zapasów przez %d godz."
const AD_PVP_SPENT := "Na dziś koniec tej nagrody za reklamę"
## Czas ochrony magazynu w rogu karty Magazynu, np. „Ochrona 7:59:59”.
## Linia karty obu magazynów (ADR 0233): BattleResult.protected_percent.
const PROTECTION_INFO := "Chroni %d%% zapasów przed łupem PvP"
const AD_GUARD_LEFT := "Ochrona %s"
## Porzucony atak na gracza (#240): start na serwerze liczy się jak atak na ten zamek przez dobę.
const ABANDONED_MESSAGE := "Atak porzucony: ten zamek znowu po dobie"
## Początek komunikatu o łupie z serwera i jego wersja dla nagrody za falę PvE (#288).
const LOOT_PREFIX := "Łup z ataku: "
const LOSS_PREFIX := "Straty z najazdu: "
## Komunikat po opłacie utrzymania machin przy zapisie zamku (#535).
const SIEGE_UPKEEP_TEXT := "Utrzymanie machin: -%d złota"
## Zaopatrzenie armii (#1376): ile sztuk nadwyżek zeszło i czy armia ma premię do szkolenia.
const SUPPLY_TEXT := "Zaopatrzenie armii: -%d towarów"
const SUPPLY_BONUS_TEXT := "Zaopatrzenie armii: -%d towarów, szkolenie szybsze"
## Różnica końca premii (ms), której nie zapisujemy: odpowiedzi różnią się o czas drogi do serwera.
const SUPPLY_JITTER_MS := 60 * 1000
## Opłata machin na żądanie (#1327): po opłacie, bez sieci, po nieudanym zapisie i gdy serwer nie miał z czego pobrać.
const SIEGE_PAID_TEXT := "Machiny opłacone, mogą iść do ataku"
const SIEGE_PAY_OFFLINE := "Bez połączenia nie opłacisz machin"
const SIEGE_PAY_FAILED := "Nie udało się opłacić machin, spróbuj znowu"
const SIEGE_PAY_REFUSED := "Za mało złota na opłatę machin"
const WAVE_REWARD_PREFIX := "Nagroda za falę: "
const GOODS_REWARD_NOTE := "+towary"
## Serwer nie przyjął fali po samouczku, bo w ostatnich 24 h nagrodził już tyle, ile pozwala limit (#843).
const WAVE_DAILY_LIMIT_ERROR := "wave_daily_limit"
## Dopisek do wyniku fali bez nagrody przez limit (#1156), po wygranej i po przegranej.
const WAVE_LIMIT_NOTE := "Limit nagród: %d/24 h"
## Serwer nie przyjął fali albo jej wyniku (#288): nagrody nie ma.
const WAVE_FAILED_MESSAGE := "Fala bez gońca: bez nagrody"
## Czy trwająca bitwa to atak (inaczej fala PvE).
var _attacking := false
## Okrzyki generała w trwającym ataku.
var _shout := BattleShout.new()
## Atak na gracza (#240): cel z kopii z serwera (null przy zamku-bocie), czekanie na `start_attack`
## i wynik czekający na przyjęcie przez `finish_attack` (treść żądania, wynik, polegli, próby).
var _player: PlayerCastle
## Linia okna wyniku o zwiadzie (#576, Scouting.result_note), ustalona przy otwarciu planu.
var _attack_scout_note := ""
var _starting := false
## Zatwierdzenie planu na gracza czeka na `launch_attack` (#28).
var _launching := false
## Bitwa z botem czeka na odpowiedź startu na serwerze (#413); numer startu odróżnia jego limit czasu,
## a `_bot_late` każe pominąć odpowiedź, która przyszła po tym limicie.
var _bot_waiting := false
var _bot_start_serial := 0
var _bot_late := false
## Namiot medyka (#642) wyprawy z tą spóźnioną odpowiedzią.
var _late_tent := false
## Wozy (#1377) tej samej wyprawy.
var _late_wagons := 0
## Zwiad na gracza czeka na odpowiedź `scout` (#28): cel i długość z ekranu celów.
var _scout_target: TargetSearch.Target
## Gracz, do którego poszedł start ataku (karta celu): odpowiedź serwera nie podaje władcy, a plan rysuje jego styl;
## przy odmowie „cel niedostępny” jego karta szarzeje.
var _start_target: TargetSearch.Target = null
var _scout_duration := 0
## Do kolejnego pytania serwera o raport zwiadu na gracza (s).
var _scout_poll_s := 0.0
## Co ile sekund pytać serwer o raport skończonej misji na gracza.
const SCOUT_POLL_S := 20.0
## Armia wysłana w ostatnim `start_attack` (do kopii celu, gdy serwer odpowie).
var _player_army: Array = []
## Id oddziałów `_player_army`, w tej samej kolejności (straty po bitwie).
var _player_ids: Array[int] = []
## Start ataku czeka, aż serwer dostanie zamek z tą armią.
var _castle_wait := CastleWait.new()
## Tak samo zwiad na gracza i odbiór oferty w sklepie; każde czeka osobno, bo mogą iść naraz.
var _scout_wait := CastleWait.new()
var _shop_wait := CastleWait.new()
var _mail_wait := CastleWait.new()
var _gift_claim_wait := CastleWait.new()
var _gift_build_save := CastleWait.new()
var _captives_wait := CastleWait.new()
var _finish_body: Dictionary = {}
var _finish_result: BattleResult
var _finish_fallen := 0
## Ranni (ludzie, #862), którzy wrócili po ataku na gracza (#108); po wznowieniu wyniku z pliku 0 (bez linii w oknie).
var _finish_healed := 0
var _finish_tent := false
var _finish_wagons := 0
## Generał ataku z bitwy (#597) do portretu w oknie wyniku po odpowiedzi serwera; -1 po wznowieniu z pliku.
var _finish_general := -1
var _finish_tries := 0
## Wynik ataku na gracza czekający na serwer, także po zamknięciu gry (#99, `PendingFinish`).
var _pending := PendingFinish.new()
## Wysyłany wynik to zaległy wynik (z poprzedniej gry albo po wcześniejszym braku sieci).
var _finish_resumed := false
## Do kolejnej próby wysłania zaległego wyniku (s).
var _resume_poll_s := 0.0
## Co ile sekund ponawiać zaległy wynik, gdy gra jest połączona.
const RESUME_POLL_S := 30.0
## Tyle sekund gra czeka na zgodę serwera po Pomiń (ADR 0251), zanim zacznie liczyć bitwę sama.
const SKIP_WAIT_S := 5.0
## Ataki, których wynik czeka na weryfikację na serwerze (#417, ADR 0023): nie blokują nowych ataków.
var _verify := VerifyWait.new()
## Id ataku z wysłanym Pomiń, na które serwer jeszcze nie odpowiedział (ADR 0251); pusty: nic nie czeka.
var _skip_id := ""
## Id ataku, o którego wynik weryfikacji pyta wysłane `finish_attack`; pusty, gdy żadne nie leci.
var _verify_id := ""
## Zamek-bot, którego pierwsza wygrana czeka na odpowiedź serwera, zanim się odblokuje (#417); -1: nic.
var _pve_unlock := -1
## Ranking PvE (#242): wyprawa na zamek-bota zgłoszona serwerowi (start i wynik), gdy gra jest połączona.
var _pve := PveReport.new()
## Wysyłany wynik wyprawy pochodzi z pliku zaległego wyniku (#425).
var _pve_resumed := false
## Wynik wyprawy do rankingu PvE czeka na odpowiedź `finish_attack`.
var _pve_sending := false
## Fala PvE zgłoszona serwerowi (#288): start i wynik, gdy gra jest połączona; nagrodę daje tylko serwer.
var _wave := WaveReport.new()
## Czy zgłoszenie `_wave` dotyczy trwającej fali. False, gdy wynik poprzedniej jeszcze czeka na serwer: trwająca idzie
## wtedy bez serwera, więc nie daje nagrody, nie da się jej pominąć za złoto i nie rusza tamtego wyniku.
var _wave_is_current := false
## Wynik fali czeka na odpowiedź `pve_wave`.
var _wave_sending := false
## Serwer przyjął wygraną falę: najbliższy łup z zapisu zamku to nagroda za nią (komunikat).
var _wave_reward_due := false
## Serwer odmówił startu fali po samouczku z powodu limitu dziennego nagród (#843).
var _wave_limited := false
## Wynik ostatniej fali zgłoszonej serwerowi z dopiskiem o limicie (#1156): odmowa serwera może przyjść dopiero po bitwie.
var _wave_limited_message := ""

var _terrain_tex: ImageTexture
## Epoka zamku, w której narysowano _terrain_tex (#667); -1 = jeszcze nie narysowano.
var _terrain_age := -1
## Czy _terrain_tex to pustynia (#1407).
var _terrain_desert := false
var _terrain_cherries := false
## Siatka budowy (#667): krzyżyki na rogach kratek trawy, raz z terenu; widoczna tylko w trybie budowy.
var _grid_tex: ImageTexture
var _grid_shown := false
## Dym z kominów i błyski na wodzie (#150), mieszkańcy, straż, proporce i pora dnia (#36), nad budynkami.
var ambient: AmbientView
## Teren i budynki pod ramkami z _draw: rysują się od nowa tylko po zmianie zamku, a nie po każdym dotknięciu.
var castle_layer: CastleLayer
## Pasek budowy, przebudowa Dworu i ramka samouczka: rysują się co klatkę bez przerysowania zamku.
var animations: CastleAnimations
## Wszystkie budynki jednego rodzaju (#1224) na przyciemnionej mapie, nad budynkami i mieszkańcami.
var highlight: KindHighlight
var _selected_id := 0
var _cursor := Rect2i()
var _cursor_ok := true
## Podgląd budowy w trybie budowy (#509, ADR 0040): ramka bez kosztu do Buduj; null, gdy go nie ma.
var _preview: BuildPreview
## Trofeum sezonu (sezon, liga) wybrane w zakładce Trofea (#822) do postawienia w trybie budowy; (0, 0): brak.
var _trophy := Vector3i.ZERO


func _ready() -> void:
	# najpierw logger (#500), żeby złapał też błędy ze startu gry
	error_logger = ErrorLogger.new()
	error_logger.set_enabled(PlayerProfile.read_error_reports(PlayerProfile.PATH))
	OS.add_logger(error_logger)
	# motyw sezonowy z cache flag (#729, ADR 0143): raz przy starcie, zanim powstaną tekstury
	GameTheme.current = GameTheme.load_current()
	textures.winter = GameTheme.current.has(GameTheme.Part.BUILDINGS)
	textures.festive = textures.winter and GameTheme.current.has(GameTheme.Part.FESTIVE)
	var saved := SaveGame.load_state(SaveGame.PATH, _now_ms())
	_pending = PendingFinish.read()
	_verify = VerifyWait.read()
	# #431: gra zgasła po zapisie wyniku, ale przed usunięciem wpisu przerwanego; wynik pójdzie z PendingFinish
	if not _pending.is_empty() and _verify.settle(str(_pending.body.get("attack_id", ""))):
		_keep_verify()
	_verify.wake(_now_unix())  # przy starcie gry próba od razu (ADR 0023)
	if saved != null:
		world_seed = saved.world_seed
		# zapis sprzed profilu: seed zamku zostaje seedem gracza (first_playable go nie zmieni)
		PlayerProfile.ensure_seed(PlayerProfile.PATH, world_seed)
		grid = saved.grid
		economy = saved.economy
		queue = saved.queue
		research = saved.research
		goods = saved.goods
		recruitment = saved.recruitment
		pve_cleared = saved.pve_cleared
		pve_reward_wave = saved.pve_reward_wave
		attack_plan = saved.attack_plan
		bots_beaten = saved.bots_beaten
		attack_target = saved.attack_target
		attack_pick = saved.attack_pick
		defense = saved.defense
		seal_check = saved.seal
		scouting = saved.scouting
		generals = saved.generals
		target_refresh = saved.target_refresh
		ruins = saved.ruins
		doctrine = saved.doctrine
		terrain = grid.terrain
	else:
		world_seed = WorldSeed.for_new_game()
		terrain = TerrainMap.generate(world_seed)
		grid = BuildGrid.new(terrain)
		economy = Economy.new(_now_ms())
		goods = Goods.new(_now_ms())
	if grid.manor_id() == 0:
		_place_manor()
	if grid.keep_id() == 0:
		_place_keep()
	if grid.watchtower_id() == 0:
		_place_watchtower()
	# Targ (#408): w nowej grze po Strażnicy, w starym zapisie przy wczytaniu; nie na pułapce (#341),
	# więc kratki pułapek trafiają do siatki przed szukaniem miejsca
	defense.mark_traps(grid)
	var market_missing := not grid.place_market()
	# Tablica (#707): po Targu, tak samo w nowej grze i w starym zapisie
	var board_missing := not grid.place_notice_board()
	var keep_missing := grid.keep_id() == 0
	identity = PlayerProfile.read_identity(PlayerProfile.PATH)
	# władca przed terenem i teksturami: od niego zależy styl budynków i pustynia (reszta w _sync_ruler)
	grid.ruler = Rulers.innate_id(identity.ruler) if identity != null else ""
	_refresh_terrain()
	textures.styled(grid.ruler).warm_up()
	castle_layer = CastleLayer.new()
	add_child(castle_layer)
	animations = CastleAnimations.new()
	animations.grid = grid
	animations.queue = queue
	add_child(animations)
	ambient = AmbientView.new()
	ambient.setup(grid, textures)
	ambient.winter = GameTheme.current.has(GameTheme.Part.TERRAIN)
	add_child(ambient)
	highlight = KindHighlight.new()
	highlight.grid = grid
	highlight.textures = textures
	add_child(highlight)

	camera = PanZoomCamera.new()
	camera.world_size = Vector2i(terrain.size, terrain.size) * TerrainMap.CELL
	add_child(camera)
	camera.make_current()
	var manor_id := grid.manor_id()
	var focus := Vector2(terrain.center())
	if manor_id != 0:
		focus = grid.buildings[manor_id].get_center()
	camera.look_at_world(focus * TerrainMap.CELL)
	camera.tapped.connect(_on_tapped)

	planner = AttackPlanner.new()
	planner.textures = textures
	planner.research = research
	planner.visible = false
	planner.visibility_changed.connect(_hide_covered_castle)
	add_child(planner)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.economy = economy
	hud.attack_shield = _attack_shield
	layer.add_child(hud)
	hud.message = Lang.t(KEEP_NO_ROOM if keep_missing else (MARKET_NO_ROOM if market_missing \
			else (NOTICE_BOARD_NO_ROOM if board_missing else DEFAULT_MESSAGE)))
	hud.build_pressed.connect(_on_build_panel_opened)
	hud.change_pressed.connect(_on_build_panel_opened)
	hud.build_mode_changed.connect(_on_build_mode_changed)
	hud.segment_changed.connect(_on_segment_changed)
	hud.facing_turned.connect(_on_facing_turned)
	hud.preview_moved.connect(_on_preview_moved)
	hud.preview_confirmed.connect(_on_preview_confirmed)
	hud.preview_discarded.connect(_on_preview_discarded)
	hud.build_age_changed.connect(_on_build_age_changed)
	hud.siege_pressed.connect(_on_siege_pressed)
	hud.speed_pressed.connect(_on_speed_pressed)
	hud.skip_armed.connect(_on_skip_armed)
	hud.skip_pressed.connect(_on_skip_pressed)
	hud.skip_denied.connect(_on_skip_denied)
	hud.upgrade_pressed.connect(_on_upgrade)
	hud.demolish_pressed.connect(_on_middle_button)
	hud.demolish_armed.connect(_on_demolish_armed)
	hud.card_closed.connect(_deselect)
	hud.show_all_pressed.connect(func() -> void: _show_kind(int(grid.kinds.get(_selected_id, KindHighlight.NONE))))
	hud.research_pressed.connect(_on_research_opened)
	hud.attack_pressed.connect(_on_attack_pressed)
	hud.defence_pressed.connect(_on_defence_pressed)
	hud.queue_pressed.connect(_on_queue_opened)
	hud.check_pressed.connect(_on_check_pressed)
	hud.seal_pressed.connect(_on_seal_pressed)

	attack_panel = AttackPanel.new()
	attack_panel.planner = planner
	attack_panel.visible = false
	layer.add_child(attack_panel)
	attack_panel.changed.connect(_on_plan_changed)
	attack_panel.hint.connect(func(message: String) -> void: hud.message = message)
	attack_panel.back_requested.connect(_on_attack_back)
	attack_panel.attack_requested.connect(_on_attack_launched)
	bot_picker = BotPicker.new()
	bot_picker.visible = false
	layer.add_child(bot_picker)
	bot_picker.target_chosen.connect(func(index: int) -> void: _pick_army(index, null, true))
	bot_picker.closed.connect(_on_bot_list_closed)
	target_picker = TargetPicker.new()
	target_picker.visible = false
	layer.add_child(target_picker)
	target_picker.bot_chosen.connect(func(index: int) -> void: _pick_army(index, null, false))
	target_picker.player_chosen.connect(func(target: TargetSearch.Target) -> void: _pick_army(-1, target, false))
	target_picker.bots_pressed.connect(_open_bot_list)
	target_picker.closed.connect(_on_overlay_closed)
	target_picker.scout_requested.connect(_on_scout_requested)
	target_picker.scout_changed.connect(_refresh_scout_lines)
	target_picker.scout_blocked.connect(_on_scout_blocked)
	target_picker.refresh_requested.connect(_on_targets_refresh)
	target_picker.scout_ad_requested.connect(_on_scout_ad_pressed)
	army_picker = ArmyPicker.new()
	army_picker.visible = false
	layer.add_child(army_picker)
	army_picker.confirmed.connect(_on_army_picked)
	army_picker.closed.connect(_on_army_pick_closed)
	army_picker.hint.connect(func(message: String) -> void: hud.message = message)
	army_picker.pay_requested.connect(_on_siege_pay)
	ranking_panel = RankingPanel.new()
	ranking_panel.visible = false
	layer.add_child(ranking_panel)
	ranking_panel.closed.connect(_on_overlay_closed)
	ranking_panel.table_changed.connect(_on_ranking_table)
	ranking_panel.message_changed.connect(_on_ranking_message)
	hud.ranking_pressed.connect(_on_ranking_pressed)
	result_panel = ResultPanel.new()
	result_panel.visible = false
	layer.add_child(result_panel)
	result_panel.closed.connect(_on_result_closed)
	replay_panel = ReplayPanel.new()
	replay_panel.visible = false
	layer.add_child(replay_panel)
	replay_panel.closed.connect(_on_replays_closed)
	replay_panel.replay_requested.connect(_on_replay_requested)
	replay_panel.revenge_requested.connect(_on_revenge_requested)
	defense_notice = DefenseNotice.new()
	layer.add_child(defense_notice)
	defense_notice.history_requested.connect(_on_notice_history)
	defense_notice.closed.connect(_on_overlay_closed)
	push_prompt = PushPrompt.new()
	layer.add_child(push_prompt)
	push_prompt.answered.connect(_on_push_answer)
	siege_prompt = SiegePrompt.new()
	layer.add_child(siege_prompt)
	siege_prompt.confirmed.connect(_on_siege_confirmed)
	attack_warning = AttackWarning.new()
	layer.add_child(attack_warning)
	attack_warning.confirmed.connect(func() -> void: _on_player_target(_pick_player, true))

	defense_panel = DefensePanel.new()
	defense_panel.research = research
	defense_panel.economy = economy
	defense_panel.goods = goods
	defense_panel.visible = false
	layer.add_child(defense_panel)
	defense_panel.changed.connect(_on_defence_changed)
	defense_panel.hint.connect(func(message: String) -> void: hud.message = message)
	defense_panel.back_requested.connect(_close_defence)
	defense_panel.replays_requested.connect(_on_replays_pressed)

	build_panel = BuildPanel.new()
	build_panel.research = research
	build_panel.economy = economy
	build_panel.age = grid.age()
	build_panel.visible = false
	layer.add_child(build_panel)
	build_panel.place_requested.connect(_on_place_requested)
	build_panel.trophy_requested.connect(_on_trophy_requested)
	build_panel.closed.connect(_on_build_panel_closed)
	build_panel.slot_requested.connect(_on_build_slot_requested)
	build_panel.show_requested.connect(_on_show_requested)

	queue_panel = QueuePanel.new()
	queue_panel.queue = queue
	queue_panel.recruitment = recruitment
	queue_panel.research = research
	queue_panel.grid = grid
	queue_panel.economy = economy
	queue_panel.visible = false
	layer.add_child(queue_panel)
	queue_panel.closed.connect(_on_overlay_closed)
	queue_panel.cancel_requested.connect(_on_queue_cancel)
	queue_panel.focus_requested.connect(_on_queue_focus)
	queue_panel.build_requested.connect(_on_build_panel_opened)
	queue_panel.army_requested.connect(_on_army_opened)
	queue_panel.research_requested.connect(_on_queue_research)
	queue_panel.buy_slot_requested.connect(_on_queue_buy_slot)
	queue_panel.ad_requested.connect(_on_ad_requested.bind(-1))
	queue_panel.captives_requested.connect(_on_captives_requested)

	research_panel = ResearchPanel.new()
	research_panel.research = research
	research_panel.economy = economy
	research_panel.age = grid.age()
	research_panel.grid = grid
	research_panel.visible = false
	layer.add_child(research_panel)
	research_panel.research_requested.connect(_on_research_requested)
	research_panel.doctrine = doctrine
	research_panel.doctrine_requested.connect(_on_doctrine_requested)
	research_panel.cancel_requested.connect(_on_research_cancel)
	research_panel.buy_slot_requested.connect(_on_research_buy_slot)
	research_panel.closed.connect(_on_overlay_closed)
	hud.army_pressed.connect(_on_army_opened)
	hud.generals_pressed.connect(_on_generals_opened)

	recruit_panel = RecruitPanel.new()
	recruit_panel.recruitment = recruitment
	recruit_panel.grid = grid
	recruit_panel.economy = economy
	recruit_panel.goods = goods
	recruit_panel.research = research
	recruit_panel.age = grid.age()
	recruit_panel.visible = false
	layer.add_child(recruit_panel)
	recruit_panel.train_requested.connect(_on_train_requested)
	recruit_panel.merge_requested.connect(_on_merge_requested)
	recruit_panel.split_requested.connect(_on_split_requested)
	recruit_panel.disband_requested.connect(_on_disband_requested)
	recruit_panel.garrison_ids = func() -> Array[int]: return defense.garrison_ids()
	recruit_panel.supplied = func() -> bool: return ArmySupply.active(goods, recruitment, _now_ms())
	recruit_panel.closed.connect(_on_overlay_closed)
	generals_panel = GeneralsPanel.new()
	generals_panel.visible = false
	layer.add_child(generals_panel)
	generals_panel.closed.connect(_on_overlay_closed)
	generals_panel.recruit_requested.connect(_on_general_recruit)
	generals_panel.promote_requested.connect(_on_general_promote)
	generals_panel.perk_requested.connect(_on_general_perk)
	generals_panel.dismiss_requested.connect(_on_general_dismiss)
	generals_panel.restore_requested.connect(_on_general_restore)
	generals_panel.shop_requested.connect(_on_shop_pressed)
	stats_panel = StatsPanel.new()
	stats_panel.visible = false
	layer.add_child(stats_panel)
	stats_panel.closed.connect(_on_overlay_closed)
	stats_panel.refresh_requested.connect(_refresh_stats)
	stats_panel.focus_changed.connect(_on_focus_changed)
	stats_panel.focus_reset.connect(_on_focus_reset)
	stats_panel.supply_toggled.connect(_on_supply_toggled)
	hud.stats_pressed.connect(_on_stats_opened)
	scout_panel = ScoutPanel.new()
	scout_panel.visible = false
	layer.add_child(scout_panel)
	scout_panel.closed.connect(_on_overlay_closed)
	hud.scouts_pressed.connect(_on_scouts_opened)
	damage_panel = DamagePanel.new()
	damage_panel.visible = false
	layer.add_child(damage_panel)
	damage_panel.closed.connect(_on_overlay_closed)
	damage_panel.focus_requested.connect(_on_queue_focus)
	damage_panel.rebuild_requested.connect(_on_rebuild_requested)
	hud.damage_pressed.connect(_on_damage_opened)
	scout_notice = ScoutNotice.new()
	layer.add_child(scout_notice)
	scout_notice.attack_requested.connect(_on_scout_attack)
	scout_notice.dismissed.connect(_on_scout_dismissed)
	scout_notice.closed.connect(_on_overlay_closed)
	hud.scout_news_pressed.connect(_on_scout_news_opened)
	hud.help_pressed.connect(_on_card_help)
	hud.veterans_pressed.connect(_on_veterans_opened)
	settings_panel = SettingsPanel.new()
	settings_panel.visible = false
	layer.add_child(settings_panel)
	settings_panel.closed.connect(_on_overlay_closed)
	settings_panel.new_game_requested.connect(_on_new_game)
	hud.settings_pressed.connect(_on_settings_opened)
	ruler_panel = RulerPanel.new()
	ruler_panel.visible = false
	layer.add_child(ruler_panel)
	ruler_panel.closed.connect(_on_overlay_closed)
	ruler_panel.mail_pressed.connect(_on_mail_pressed)
	ruler_panel.season_pressed.connect(_open_season)
	ruler_panel.action_pressed.connect(_on_ruler_action)
	mail_panel = MailPanel.new()
	mail_panel.visible = false
	layer.add_child(mail_panel)
	mail_panel.closed.connect(_on_overlay_closed)
	mail_panel.claim_requested.connect(_on_mail_claim)
	mail_panel.read_requested.connect(_on_mail_read)
	mail_panel.draft_requested.connect(_open_ruler_draft)
	treasury_panel = TreasuryPanel.new()
	treasury_panel.visible = false
	layer.add_child(treasury_panel)
	treasury_panel.closed.connect(_on_overlay_closed)
	treasury_panel.pick_requested.connect(_on_treasury_pick)
	treasury_panel.trophy_requested.connect(_on_treasury_trophy)
	ruler_panel.treasury_pressed.connect(_open_treasury)
	ruler_look_panel = RulerLookPanel.new()
	ruler_look_panel.visible = false
	layer.add_child(ruler_look_panel)
	ruler_look_panel.closed.connect(_on_overlay_closed)
	ruler_look_panel.pick_requested.connect(_on_look_pick)
	ruler_panel.look_pressed.connect(_open_ruler_look)
	news_panel = NewsPanel.new()
	news_panel.visible = false
	layer.add_child(news_panel)
	news_panel.closed.connect(_on_overlay_closed)
	news_panel.seen.connect(_on_news_seen)
	news_panel.season_requested.connect(_on_season_requested)
	login_reward_panel = LoginRewardPanel.new()
	login_reward_panel.visible = false
	layer.add_child(login_reward_panel)
	login_reward_panel.closed.connect(_on_overlay_closed)
	login_reward_panel.claim_requested.connect(_on_gift_claim)
	wiki_panel = WikiPanel.new()
	wiki_panel.visible = false
	layer.add_child(wiki_panel)
	wiki_panel.closed.connect(_on_overlay_closed)
	settings_panel.wiki_requested.connect(_on_wiki_opened)
	_news_seen = NewsBoard.read_seen(NewsBoard.PATH)
	_update_herald()
	shop_panel = ShopPanel.new()
	shop_panel.visible = false
	layer.add_child(shop_panel)
	shop_panel.closed.connect(_on_overlay_closed)
	shop_panel.claim_requested.connect(_on_shop_claim)
	shop_panel.ad_requested.connect(_on_ad_requested)
	shop_panel.pins = PlayerProfile.read_shop_pins(PlayerProfile.PATH)
	shop_panel.pins_changed.connect(_on_shop_pins_changed)
	shop_panel.look_requested.connect(_on_shop_look)
	shop_panel.pay_requested.connect(_on_pay_requested)
	shop_panel.login_requested.connect(_on_pay_login)
	shop_panel.long_text.connect(_on_shop_long_text)
	season_ruler_panel = SeasonRulerPanel.new()
	season_ruler_panel.visible = false
	layer.add_child(season_ruler_panel)
	season_ruler_panel.closed.connect(_on_overlay_closed)
	season_ruler_panel.choose_requested.connect(_on_season_ruler_choose)
	season_ruler_panel.prefs_requested.connect(_on_ruler_prefs)
	new_season_panel = NewSeasonPanel.new()
	new_season_panel.visible = false
	layer.add_child(new_season_panel)
	new_season_panel.ruler_picked.connect(_on_new_season_ruler)
	new_season_panel.look_pick_requested.connect(_on_look_pick)
	info_popup = InfoPopup.new()
	layer.add_child(info_popup)  # dostaje dotyk przed panelami
	hud.portrait_pressed.connect(_on_portrait_pressed)
	hud.tax_pressed.connect(_on_tax_pressed)
	hud.tax_percent_pressed.connect(_on_tax_percent_pressed)
	hud.gift_pressed.connect(_open_gift)
	hud.ad_pressed.connect(_on_ad_seal_pressed)
	hud.guard_pressed.connect(_on_guard_ad_pressed)
	tutorial_state = PlayerProfile.read_tutorial(PlayerProfile.PATH)
	if pve_cleared >= PveWaves.COUNT and tutorial_state != TutorialHints.State.DONE:
		_set_tutorial(TutorialHints.State.DONE)  # 5 fal już obronionych: samouczek się więcej nie pokaże
	settings_panel.tutorial_on = TutorialHints.settings_on(tutorial_state)
	settings_panel.tutorial_changed.connect(_on_tutorial_changed)
	settings_panel.push_attacks = PlayerProfile.read_push_attacks(PlayerProfile.PATH)
	settings_panel.push_merchant = PlayerProfile.read_push_merchant(PlayerProfile.PATH)
	settings_panel.push_build = PlayerProfile.read_push_build(PlayerProfile.PATH)
	settings_panel.push_changed.connect(_on_push_switches)
	# dźwięki interfejsu (#475): klik i powiadomienie, przełącznik w Ustawieniach
	sound = SoundFx.new()
	sound.enabled = PlayerProfile.read_sound(PlayerProfile.PATH)
	add_child(sound)
	settings_panel.sound_on = sound.enabled
	settings_panel.sound_changed.connect(_on_sound_changed)
	# dymki z nazwą przycisków z ikoną (#758), przełącznik Podpowiedzi w Ustawieniach
	PixelUi.tooltips = PlayerProfile.read_tooltips(PlayerProfile.PATH)
	settings_panel.tooltips_on = PixelUi.tooltips
	settings_panel.tooltips_changed.connect(_on_tooltips_changed)
	# język (#64): wybór z Ustawień, a bez niego z telefonu (polski → PL, każdy inny → EN)
	settings_panel.language = GameLanguage.load_index(OS.get_locale_language())
	GameLanguage.apply(settings_panel.language)
	settings_panel.language_changed.connect(_on_language_changed)
	settings_panel.error_reports = error_logger.is_enabled()
	settings_panel.error_reports_changed.connect(_on_error_reports_changed)
	settings_panel.bug_report_submitted.connect(_on_bug_report_submitted)
	if identity != null:
		hud.ruler_id = identity.ruler
		_sync_ruler()
	else:
		# pierwsze uruchomienie: najpierw wybór władcy, potem imię i nazwa zamku, nad wszystkim innym
		# (ostatnie dziecko)
		onboarding = OnboardingPanel.new()
		layer.add_child(onboarding)
		onboarding.finished.connect(_on_onboarding_finished)
		onboarding.look_pick_requested.connect(_on_look_pick)
		onboarding.open()
		hud.overlay = true
		hud.message = Lang.t("Wybierz władcę i nazwij zamek")
	if identity != null:
		_ask_tutorial()
	if _account_lost_notice:
		_account_lost_notice = false
		layer.move_child(info_popup, -1)  # nad onboardingiem
		info_popup.open(Lang.t(ACCOUNT_LOST_TITLE), PackedStringArray(ACCOUNT_LOST_LINES.map(Lang.t)))
	hud.resource_pressed.connect(_on_resource_info)
	recruit_panel.limit_pressed.connect(_on_army_limit_info)
	net = SupabaseClient.new()
	net.error_logger = error_logger
	recruitment.legacy = net.legacy  # odblokowania dziedzictwa z serwera (#817), jedna instancja
	# start bez zapisu (reinstalacja): zamek z serwera ma pierwszeństwo przed nowym (#23)
	net.local_fresh = saved == null
	net.state_changed.connect(_on_net_state)
	net.castle_restored.connect(_on_castle_restored)
	net.targets_found.connect(_on_targets_found)
	net.revenge_found.connect(_on_revenge_found)
	net.ranking_loaded.connect(ranking_panel.set_rows)
	net.hall_loaded.connect(ranking_panel.set_hall)
	net.attack_started.connect(_on_player_attack_started)
	net.attack_finished.connect(_on_attack_finished)
	net.attack_launched.connect(_on_player_launched)
	net.scout_sent.connect(_on_scout_sent)
	net.scout_reports_loaded.connect(_on_scout_reports)
	net.defenses_loaded.connect(_on_defenses_loaded)
	net.defense_xp_loaded.connect(_on_defense_xp_loaded)
	net.defense_reports_loaded.connect(_on_defense_reports)
	net.replay_loaded.connect(_on_replay_loaded)
	net.first_save_trimmed.connect(func() -> void: _first_trim_due = true)
	net.loot_applied.connect(_on_loot_applied)
	net.goods_applied.connect(_on_goods_applied)
	net.army_applied.connect(_on_army_applied)
	net.doctrine_synced.connect(doctrine.apply_server)
	net.siege_synced.connect(_on_siege_synced)
	net.supply_synced.connect(_on_supply_synced)
	net.siege_pay_done.connect(_on_siege_pay_done)
	net.wave_started.connect(_on_wave_started)
	net.wave_finished.connect(_on_wave_finished)
	net.wave_rewards_loaded.connect(_on_wave_rewards_loaded)
	net.castle_rejected.connect(_on_castle_rejected)
	net.push_token_saved.connect(_on_push_token_saved)
	net.shop_loaded.connect(shop_panel.set_groups)
	net.merchant_loaded.connect(shop_panel.set_merchant)
	net.shop_claimed.connect(_on_shop_claimed)
	net.mail_loaded.connect(_on_mail_loaded)
	net.news_loaded.connect(_on_news_loaded)
	net.trophies_loaded.connect(_on_trophies_loaded)
	net.treasury_loaded.connect(_on_treasury_loaded)
	if onboarding != null:
		onboarding.look.open(_treasury_state(), net.is_online())  # krok „Wygląd” z kolekcji z pliku (#60)
	net.legacy_loaded.connect(_on_legacy_loaded)
	net.mail_claimed.connect(_on_mail_claimed)
	net.tax_loaded.connect(_on_tax_loaded)
	net.newcomer_loaded.connect(_on_newcomer_loaded)
	net.shield_loaded.connect(_on_shield_loaded)
	net.tax_claimed.connect(_on_tax_claimed)
	net.tax_percent_set.connect(_on_tax_percent_set)
	net.login_reward_loaded.connect(_on_gift_loaded)
	net.login_reward_claimed.connect(_on_gift_claimed)
	net.login_reward_built.connect(_on_gift_built)
	net.captives_loaded.connect(_on_captives_loaded)
	net.captives_sent.connect(_on_captives_sent)
	net.google_done.connect(_on_google_done)
	net.google_conflict.connect(_on_google_conflict)
	net.google_switched.connect(_on_google_switched)
	net.account_lost.connect(_on_account_lost)
	net.castle_reset_done.connect(_on_castle_reset_done)
	net.season_reset.connect(_on_season_reset)
	SeasonNumbers.load_cache()
	net.season_loaded.connect(_on_season_loaded)
	net.rulers_loaded.connect(_on_rulers_loaded)
	net.ruler_chosen.connect(_on_ruler_chosen)
	net.ruler_prefs_saved.connect(season_ruler_panel.prefs_done)
	net.ruler_locked.connect(_on_ruler_locked)
	net.bug_report_sent.connect(settings_panel.show_bug_result)
	add_child(net)
	_add_rewarded()
	_add_push()
	_add_google()
	_add_purchases()
	_add_sync_loader()
	_add_title_screen()
	_add_update_panel()
	if saved != null:
		_catch_up(Lang.t("Witaj z powrotem:") + " ")
	if _restored_from_server:
		_restored_from_server = false
		hud.message = Lang.t("Zamek wrócił z ksiąg kancelarii")
	_save()
	if OS.is_debug_build() and OS.get_cmdline_user_args().has(BATTLE_PREVIEW_ARG):
		_start_battle_preview()


## Podgląd bitwy na własnym zamku: obrońcy to wyszkolone oddziały (albo przykładowe),
## atakujący przykładowa armia z drogi przy krawędzi mapy. Seed bitwy stały, więc podgląd
## przebiega zawsze tak samo.
func _start_battle_preview() -> void:
	var defenders := recruitment.defense_squads()
	if defenders.is_empty():
		defenders = [[UnitTypes.Unit.SHIELDBEARER, 6], [UnitTypes.Unit.ARCHER, 8]]
	var attackers := [[UnitTypes.Unit.AXE_WARRIOR, 10], [UnitTypes.Unit.JAVELINEER, 8],
			[UnitTypes.Unit.RIDER, 4], [UnitTypes.Unit.FIRE_RAISER, 3]]
	var view := BattleView.new()
	view.battle = Battle.create_squads(grid, grid.keep_id(), attackers, defenders, _edge_road(), world_seed,
			defense.battle_orders(recruitment.defense_ids(), recruitment.defense_squads(), grid, grid.age(), research))
	view.battle.tower_priority = defense.tower_priority
	view.battle.arm_traps(defense.battle_traps(grid, research, grid.age()))
	view.battle.add_side_morale(Battle.Side.DEFENDER, BattleConfig.defender_morale_bonus(research, grid))
	view.battle.apply_research(Battle.Side.DEFENDER, research)
	view.battle.set_general(Battle.Side.DEFENDER, defense.commander_general(generals))
	view.battle.set_ammo(goods)  # jak w fali PvE: zbrojownia gracza (#504)
	add_child(view)
	hud.message = Lang.t("Podgląd bitwy")


## Wejście na mapę: pierwsza kratka drogi na krawędzi (BotCastle.edge_road).
func _edge_road() -> Vector2i:
	return BotCastle.edge_road(terrain)


## Dwór staje na pierwszym wolnym miejscu najbliżej środka mapy (kolejność stała dla seeda), od razu na ostatnim
## poziomie epoki I (ADR 0123).
func _place_manor() -> void:
	var spot := grid.manor_spot(terrain.size)
	if spot.has_area():
		grid.place(spot, BuildingTypes.Kind.MANOR, Ages.LEVELS_PER_AGE)


## Donżon (Wieża grodowa, #120) staje obok Dworu: cel każdego ataku. Starsze zapisy dostają go
## przy wczytaniu.
func _place_keep() -> void:
	var spot := grid.keep_spot(terrain.size)
	if spot.has_area():
		grid.place(spot, BuildingTypes.Kind.KEEP)
	else:
		# stary zapis bez miejsca na donżon: bitwa nie ma celu, więc HUD to pokaże (KEEP_NO_ROOM)
		push_warning("Brak miejsca na donżon obok Dworu")


## Strażnica (#177) staje obok Dworu po donżonie: z niej wyrusza się na fale i wyprawy PvE.
## Starsze zapisy dostają ją przy wczytaniu, w najbliższym wolnym miejscu.
func _place_watchtower() -> void:
	var spot := grid.watchtower_spot(terrain.size)
	if spot.has_area():
		grid.place(spot, BuildingTypes.Kind.WATCHTOWER)
	else:
		push_warning("Brak miejsca na Stróżę")


## Po zwolnieniu miejsca (rozbiórka, anulowana budowa) brakujący Targ staje sam (#408).
func _ensure_market() -> void:
	if grid.market_id() != 0:
		return
	if grid.place_market():
		hud.message = Lang.t("Targ stanął przy Dworze")
		queue_redraw()
	else:
		hud.message = Lang.t(MARKET_NO_ROOM)


## Po zwolnieniu miejsca brakująca Tablica staje sama (#707), jak Targ.
func _ensure_notice_board() -> void:
	if grid.notice_board_id() != 0:
		return
	if grid.place_notice_board():
		hud.message = Lang.t("Tablica stanęła przy Dworze")
		queue_redraw()
	else:
		hud.message = Lang.t(NOTICE_BOARD_NO_ROOM)


## Wieści do Tablicy (#761): z serwera, kopii albo kodu (SupabaseClient.news); bez klienta sieci wpis z kodu.
func _news_list() -> Array[NewsBoard.Entry]:
	return net.news if net != null and net.is_inside_tree() else NewsBoard.cached_or_default(NewsBoard.CACHE_PATH)


## Herold przy Tablicy (#707): czyta, gdy jest wieść nowsza od obejrzanej.
func _update_herald() -> void:
	ambient.herald = NewsBoard.has_news(_news_list(), _news_seen)


## Nowa lista wieści z serwera (#761): herold staje od razu, gdy przyszła nowsza wieść; otwarty panel się odświeża.
func _on_news_loaded(ok: bool) -> void:
	if not ok:
		return
	_update_herald()
	if news_panel.visible and news_panel.open_id == 0:
		news_panel.open(_news_list())


## Dotknięcie Tablicy (#707): od razu Wieści, bez karty budynku.
func _open_news() -> void:
	_deselect()
	hud.overlay = true
	news_panel.open(_news_list())
	hud.message = Lang.t("Wieści z Tablicy")


## Dotknięcie odznaki ligi w panelu władcy (#640): Tablica na zakładce Sezon.
func _open_season() -> void:
	_deselect()
	hud.overlay = true
	news_panel.open(_news_list(), NewsPanel.Tab.SEASON)
	hud.message = Lang.t("Sezon i ligi")


## Zakładka Sezon (#640): ostatni znany stan od razu, świeży z serwera, gdy przyjdzie.
func _on_season_requested() -> void:
	var asked := net != null and net.load_season()
	var state: SeasonState = net.season if net != null else null
	var note := ""
	if state == null:
		note = Lang.t(SeasonText.LOADING) if asked else Lang.t(SeasonText.OFFLINE)
	news_panel.set_season(state, note)


## Stan sezonu z serwera (#640): zakładka Sezon i ekran „Nowy sezon”.
func _on_season_loaded(state: SeasonState, ok: bool) -> void:
	if ok:
		SeasonNumbers.remember(state.cancelled)
		news_panel.set_season(state)
		new_season_panel.set_state(state)
		net.load_rulers()  # władcy odświeżają się razem z sezonem (#871)
	elif net.season == null:
		news_panel.set_season(null, Lang.t(SeasonText.FAILED))


# --- Władcy sezonowi (#871, ADR 0112) ----------------------------------------------------------------

## Stan władców z serwera: ekran „Nowy sezon”, przycisk w poczcie i w panelu władcy. Władca w profilu idzie za
## wyborem na serwerze (np. po reinstalacji), żeby zapis zamku nie trafiał na `ruler_locked`. Unikalni generałowie
## zdobyci w drafcie (#826) dochodzą do składu albo rezerwy, także po reinstalacji.
func _on_rulers_loaded(state: RulerNet.State, ok: bool) -> void:
	if _new_castle_wait:
		_choose_new_castle()
		return
	new_season_panel.rulers_answered()
	if not ok:
		return
	if new_season_panel.visible:
		state.castle_gone()
	var added := false
	for kind: int in state.generals:
		added = generals.add_unique(kind) == Generals.Result.OK or added
	if added:
		_save()
	new_season_panel.set_rulers(state)
	mail_panel.draft_open = state.draft_open(state.server_now(Time.get_ticks_msec()))
	mail_panel.queue_redraw()
	if ruler_panel.visible:
		ruler_panel.action_label = _ruler_action(state)
		ruler_panel.queue_redraw()
	if identity == null or new_season_panel.visible:
		return
	var want := identity.ruler
	if not state.castle.is_empty():
		want = state.castle
	elif not state.chosen.is_empty():
		want = state.chosen
	elif (state.season > 0 and Rulers.is_seasonal(identity.ruler)) or Rulers.is_castle_ruler(identity.ruler):
		want = Rulers.DEFAULT
	if want != identity.ruler:
		_set_ruler(want, true)


## Napis przycisku władców w panelu władcy: draft ma pierwszeństwo przed wyborem; pusty bez żadnego.
func _ruler_action(state: RulerNet.State) -> String:
	if state == null:
		return ""
	if state.draft_open(state.server_now(Time.get_ticks_msec())):
		return RulerNet.draft_title(state.draft_kind)
	return Lang.t(RulerPanel.CHOOSE_ACTION) if state.can_choose() else ""


func _on_ruler_action() -> void:
	if ruler_panel.action_label != Lang.t(RulerPanel.CHOOSE_ACTION):
		_open_ruler_draft()
		return
	hud.overlay = true
	season_ruler_panel.get_parent().move_child(season_ruler_panel, -1)
	season_ruler_panel.open_choose(net.rulers)


func _open_ruler_draft() -> void:
	hud.overlay = true
	season_ruler_panel.get_parent().move_child(season_ruler_panel, -1)
	season_ruler_panel.open_draft(net.rulers, Time.get_ticks_msec())


func _on_season_ruler_choose(ruler: String) -> void:
	if not net.choose_ruler(ruler):
		season_ruler_panel.choose_done(SupabaseClient.NETWORK_ERROR)


func _on_ruler_prefs(order: Array[String]) -> void:
	if not net.save_ruler_prefs(order):
		season_ruler_panel.prefs_done(SupabaseClient.NETWORK_ERROR)


## Wybór na ekranie „Nowy sezon” albo po „Zacznij od nowa”. Bez sieci sezon zaczyna się bez wyboru, a władcę gracz
## wybierze potem w panelu władcy; władcy ze stylem potem wybrać się nie da, więc ekran zostaje z komunikatem (#1212).
func _on_new_season_ruler(ruler: String) -> void:
	if net.choose_ruler(ruler):
		return
	if new_season_panel.needs_server():
		new_season_panel.choose_done(SupabaseClient.NETWORK_ERROR)
	else:
		new_season_panel.finish()


## Odpowiedź na wybór władcy. Na ekranie „Nowy sezon” władcę wpisuje do profilu dopiero start sezonu (stary zamek
## nie idzie już na serwer); z panelu władcy władca trafia od razu do profilu i zamku.
func _on_ruler_chosen(ruler: String, error: String) -> void:
	if new_season_panel.visible:
		new_season_panel.choose_done(error)
		return
	if error.is_empty():
		_set_ruler(ruler, true)
	elif error == "ruler_chosen":
		net.load_rulers()
	season_ruler_panel.choose_done(error)


## Serwer odrzucił władcę w zamku: władca z wyboru na serwerze, a gdy to ten sam, Kasztelan (zawsze przechodzi).
func _on_ruler_locked() -> void:
	var fix := net.rulers.locked_fix() if net.rulers != null else Rulers.DEFAULT
	if identity == null:
		return
	_set_ruler(fix if fix != identity.ruler else Rulers.DEFAULT, true)
	net.load_rulers()


## Perk wrodzony władcy z profilu (#872) w zamku i w armii: produkcja, czas budowy, obrona, szkolenie, utrzymanie i badania.
func _sync_ruler() -> void:
	var id := Rulers.innate_id(identity.ruler) if identity != null else ""
	grid.ruler = id
	recruitment.ruler = id
	research.ruler = id
	UnitLook.own_ruler = id


## Władca w profilu i w HUD-zie; z `save` zamek idzie od razu na serwer z nowym władcą.
func _set_ruler(id: String, save: bool) -> void:
	if identity == null:
		return
	identity.ruler = id
	var err := PlayerProfile.write_identity(PlayerProfile.PATH, identity)
	if err != OK:
		push_warning("Nie udało się zapisać władcy w profilu: %s" % error_string(err))
	hud.ruler_id = id
	_sync_ruler()
	hud.queue_redraw()
	if save:
		_save()


## Gracz otworzył Wieści: obejrzane do `latest_id`, herold znika. Zapis to jedna liczba w NewsBoard.PATH.
func _on_news_seen(latest_id: int) -> void:
	if latest_id <= _news_seen:
		return
	_news_seen = latest_id
	var err := NewsBoard.write_seen(NewsBoard.PATH, latest_id)
	if err != OK:
		push_warning("Nie udało się zapisać obejrzanych wieści: %s" % error_string(err))
	_update_herald()


func _process(delta: float) -> void:
	_tick()
	if net != null:
		for wait: CastleWait in [_castle_wait, _scout_wait, _shop_wait, _mail_wait, _gift_claim_wait,
				_gift_build_save, _captives_wait]:
			wait.tick(net, Time.get_ticks_msec())
	_pump_ads()
	_wagon_check_left -= delta
	if _wagon_check_left <= 0.0:
		_wagon_check_left = WAGON_CHECK_S
		ambient.wagon = net != null and net.is_merchant_here()
	_pump_gift()
	_pump_refused_notice()
	_pump_other_castle_notice()
	_pump_protection_notice()
	# mieszkańcy i straż schodzą z widoku na czas bitwy na własnym zamku; flagi znikają ze zburzonych budynków
	var own_battle := battle_view != null and not _on_target_map()
	ambient.life = battle_view == null
	ambient.states = battle_states if own_battle else _ruin_states
	# pochodnie (#850) tylko na własnym zamku: plan ataku i powtórka rysują zamek celu
	ambient.torches_shown = not planner.visible
	# na pustyni nie pada (#1407): liczy się zamek na ekranie, własny albo celu
	var shown := planner.bot.grid if planner.visible and planner.bot != null else grid
	ambient.snowfall = GameTheme.current.has(GameTheme.Part.SNOWFALL) and not Rulers.has_desert(shown.ruler)
	# gwar zamku (#476) tylko na własnym zamku, bez bitwy, nakładek, ekranu tytułowego i tła
	sound.in_castle = battle_view == null and not hud.overlay and not _in_background \
		and not is_instance_valid(_title_layer)
	if battle_view != null:
		_update_battle()
	animations.tick(_now_ms())
	_tick_highlight()
	if not queue.orders.is_empty() and _selected_id != 0:
		_refresh_card()
	_place_preview_controls()
	_fit_camera()
	if _shows_build_grid() != _grid_shown:
		_grid_shown = not _grid_shown
		queue_redraw()


## Dolny panel Ataku i Obrony zasłania dół mapy (obóz ataku, wielki zamek), więc kamera może tam zjechać niżej.
func _fit_camera() -> void:
	var view := get_viewport_rect().size
	if attack_panel.visible:
		camera.bottom_inset = AttackPanel.covered_height(view, planner.wave_count())
	elif defense_panel.visible:
		camera.bottom_inset = AttackPanel.covered_height(view)
	else:
		camera.bottom_inset = 0.0


## Siatka budowy nad terenem, pod budynkami: tryb budowy bez bitwy, nakładki i mapy celu.
func _shows_build_grid() -> bool:
	return hud.shows_build_grid() and not planner.visible


## Ramka podglądu budowy na ekranie dla strzałek HUD (#509): z kamery, w całych pikselach.
## Podgląd znika, gdy gra wyszła z trybu budowy inną drogą niż jego przyciski.
func _place_preview_controls() -> void:
	if _preview != null and not hud.building:
		_preview = null
	if _preview == null or battle_view != null:
		hud.preview_frame = Rect2()
		return
	var cells := _cursor  # ramka z _refresh_preview, bez liczenia położenia co klatkę
	var to_screen := get_viewport().get_canvas_transform()
	var a := (to_screen * Vector2(cells.position * TerrainMap.CELL)).round()
	var b := (to_screen * Vector2(cells.end * TerrainMap.CELL)).round()
	hud.preview_frame = Rect2(a, b - a)


func _notification(what: int) -> void:
	if economy == null or hud == null:
		return
	match what:
		NOTIFICATION_APPLICATION_RESUMED:
			_in_background = false
			_cancel_build_notices()
			_catch_up(Lang.t("Podczas nieobecności:") + " ")
			_load_defenses()
			_maybe_check_version()
			if net != null:
				net.refresh_tax()
				net.refresh_protection()
				net.refresh_login_reward()
				net.refresh_captives()
				net.refresh_wave_rewards()
			if purchases != null:
				purchases.wake(Time.get_ticks_msec())
			_verify.wake(_now_unix())  # po powrocie z tła próba od razu (ADR 0023)
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			# Android potrafi zabić aplikację w tle bez ostrzeżenia, więc zapis idzie przy wyjściu
			_in_background = what != NOTIFICATION_WM_CLOSE_REQUEST
			_tick()
			_save()
			if net != null:
				net.flush()
			_schedule_build_notices()
			if what == NOTIFICATION_APPLICATION_PAUSED:
				_apply_launcher_icon()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_in_background = false
			_cancel_build_notices()


## Ikona gry z motywu przy wyjściu do tła (ADR 0155): flagi z sesji (mogły się odświeżyć), bez klienta sieci z cache.
## Nie przy pauzie od okienka samej gry (reklama, zgody, Google, pytanie o powiadomienia): LauncherIcon.may_switch.
func _apply_launcher_icon() -> void:
	var plugin := LauncherIcon.plugin()
	if plugin == null:
		return
	if not LauncherIcon.may_switch((rewarded != null and rewarded.covers_game()) \
			or (purchases != null and purchases.covers_game()), google != null and google.pending(),
			push != null and push.asking()):
		return
	var flags: FeatureFlags = net.flags if net != null else FeatureFlags.load_from()
	var server_ms := flags.server_now_ms(int(Time.get_unix_time_from_system() * 1000.0), Time.get_ticks_msec())
	LauncherIcon.apply(plugin, flags, server_ms)


## Nadrabia czas nieobecności i podaje w komunikacie, ile surowców przybyło.
func _catch_up(prefix: String) -> void:
	var before: Array[int] = []
	before.assign(economy.amounts)
	_tick()
	var parts: PackedStringArray = []
	for res in before.size():
		if economy.amounts[res] > before[res]:
			parts.append("+%d %s" % [economy.amounts[res] - before[res], EconomyConfig.SHORT_NAMES[res]])
	if not parts.is_empty():
		hud.message = prefix + " ".join(parts)
	_save()


## Plan ataku do zapisu gry. Atak na gracza (`on_player`) nie wraca po restarcie, więc jego plan się nie zapisuje:
## inaczej cele i starty z zamku gracza trafiłyby na mapę zamku-bota (L20).
static func plan_to_save(plan: AttackPlan, on_player: bool) -> AttackPlan:
	if not on_player:
		return plan
	var clean := AttackPlan.from_dict(plan.to_dict())
	AttackPlanner.new_target(clean)
	return clean


## Zapisuje grę. Błąd zapisu nie przerywa gry, tylko trafia do logu.
func _save() -> void:
	if _restoring:
		return
	# posterunki rozwiązanych oddziałów (np. po stratach) nie trafiają do zapisu
	defense.prune(recruitment)
	var save := SaveGame.to_dict(world_seed, grid, economy, queue, research, goods, recruitment,
			pve_cleared, plan_to_save(attack_plan, _player != null), bots_beaten, defense, attack_target, seal_check, scouting, generals,
			target_refresh, doctrine, attack_pick, pve_reward_wave, ruins)
	var err := SaveGame.write(SaveGame.PATH, save)
	if err != OK:
		push_warning("Nie udało się zapisać gry: %s" % error_string(err))
	_sync_castle(save)


## Zasłona ładowania (#316): po przywróceniu zamku z serwera przykrywa pierwszą chwilę nowej sceny,
## a na każdym starcie z serwerem czeka na odpowiedź o zamku (#502). Ostatni węzeł
## sceny, więc dotyk trafia do niej przed wszystkim innym.
func _add_sync_loader() -> void:
	var loader_layer := CanvasLayer.new()
	loader_layer.layer = LOADER_LAYER
	add_child(loader_layer)
	sync_loader = SyncLoaderPanel.new()
	loader_layer.add_child(sync_loader)
	net.castle_checked.connect(sync_loader.on_castle_checked)
	if _restored_from_server:
		sync_loader.start_restore()
		sync_loader.finish()
	elif SyncCurtain.waits_at_start(net.state != SupabaseClient.State.DISABLED):
		sync_loader.start_waiting()
		sync_loader.on_net_state(net.state)  # brak sieci mógł się okazać już przy dodaniu klienta


## Ekran tytułowy Dunholm (#360) tylko przy pierwszym wczytaniu sceny w tym uruchomieniu gry;
## zamek pod nim wczytuje się i łączy z serwerem. Przeładowanie sceny go nie pokazuje.
func _add_title_screen() -> void:
	if TitleScreen.shown_this_run or (OS.is_debug_build() and OS.get_cmdline_user_args().has(BATTLE_PREVIEW_ARG)):
		return
	var title_layer := CanvasLayer.new()
	title_layer.layer = TITLE_LAYER
	add_child(title_layer)
	_title_layer = title_layer
	var title := TitleScreen.new()
	title_layer.add_child(title)
	title.account_linked = net != null and net.is_google_linked()
	if net != null:
		# metoda ekranu: Godot sam rozłączy sygnał, gdy ekran zniknie (flagi odświeżają się co 15 min)
		net.flags_loaded.connect(title.apply_flags.bind(net))
	title.play_pressed.connect(title_layer.queue_free)
	title.account_pressed.connect(_on_title_account)
	title.open()


## Ikona Google na ekranie tytułowym (#657): ekran znika, a Ustawienia otwierają się na Koncie Google,
## gdzie działa logowanie i pytanie o inny zamek na koncie.
func _on_title_account() -> void:
	if is_instance_valid(_title_layer):
		_title_layer.queue_free()
	_on_settings_opened()
	settings_panel.open_account()


## Stan sieci w Ustawieniach; po ONLINE zaległy zamek idzie na serwer od razu (#23).
## Okno aktualizacji (#336) na własnej warstwie nad zasłoną. Zapamiętana polityka działa od razu,
## także bez sieci, a serwer jest pytany przy każdym starcie.
func _add_update_panel() -> void:
	_update_layer = CanvasLayer.new()
	_update_layer.layer = UPDATE_LAYER
	add_child(_update_layer)
	update_panel = UpdatePanel.new()
	_update_layer.add_child(update_panel)
	update_panel.update_pressed.connect(_on_update_store)
	update_panel.retry_pressed.connect(_check_version)
	version_policy = ClientVersion.Policy.load_from()
	net.version_policy_loaded.connect(_on_version_policy)
	net.update_required.connect(_on_update_required)
	_apply_version_gate()
	_check_version()


func _check_version() -> void:
	_version_asked_s = int(Time.get_unix_time_from_system())
	if not net.check_version() and update_panel.mode == UpdatePanel.Mode.HARD:
		update_panel.set_note(Lang.t(UPDATE_OFFLINE_NOTE))


## Po powrocie z tła: przy blokadzie zawsze (gracz mógł wrócić ze sklepu), inaczej co godzinę.
func _maybe_check_version() -> void:
	if update_panel == null:
		return
	var now := int(Time.get_unix_time_from_system())
	if update_panel.mode == UpdatePanel.Mode.HARD or now - _version_asked_s >= ClientVersion.CHECK_INTERVAL_S:
		_check_version()


func _on_version_policy(policy: ClientVersion.Policy, ok: bool) -> void:
	if not ok:
		# bez odpowiedzi zostaje zapamiętana polityka (fail-open, gdy nigdy nie przyszła)
		if update_panel.mode == UpdatePanel.Mode.HARD:
			update_panel.set_note(Lang.t(UPDATE_OFFLINE_NOTE))
		return
	var was_hard := update_panel.mode == UpdatePanel.Mode.HARD
	policy.keep_soft_state(version_policy)
	policy.fetched_s = int(Time.get_unix_time_from_system())
	version_policy = policy
	net.clear_update_block()
	_save_version_policy()
	_apply_version_gate()
	if was_hard and update_panel.mode == UpdatePanel.Mode.HARD:
		update_panel.set_note(Lang.t(UPDATE_STILL_NOTE))


## Serwer odrzucił wersję gry (426), choć polityka jeszcze o tym nie wiedziała: blokada od razu.
func _on_update_required() -> void:
	if version_policy == null:
		version_policy = ClientVersion.Policy.new()
	version_policy.force_hard(ClientVersion.current_code())
	_save_version_policy()
	_apply_version_gate()


func _save_version_policy() -> void:
	if version_policy.save() != OK:
		push_warning("Nie udało się zapisać polityki wersji na telefonie")


## Blokada, komunikat (raz na 24 h dla danej wersji) albo nic, według polityki i wersji gry.
func _apply_version_gate() -> void:
	var code := ClientVersion.current_code()
	var now := int(Time.get_unix_time_from_system())
	var gate: int = version_policy.gate(code) if version_policy != null else ClientVersion.Gate.OK
	if gate == ClientVersion.Gate.HARD:
		if update_panel.mode != UpdatePanel.Mode.HARD:
			update_panel.open(UpdatePanel.Mode.HARD)
	elif update_panel.mode == UpdatePanel.Mode.HARD:
		update_panel.open(UpdatePanel.Mode.HIDDEN)  # minimum obniżone: gra wraca
	if gate == ClientVersion.Gate.SOFT and update_panel.mode == UpdatePanel.Mode.HIDDEN \
			and version_policy.soft_due(code, now):
		update_panel.open(UpdatePanel.Mode.SOFT)
		version_policy.mark_soft_shown(now)
		_save_version_policy()
	if update_panel.visible:
		# dotyk dostaje najpierw ostatni węzeł drzewa: okno ma być przed widokami dodanymi później (bitwa)
		move_child(_update_layer, -1)


func _on_update_store() -> void:
	for url in ClientVersion.store_urls(version_policy):
		if OS.shell_open(url) == OK:
			return
	update_panel.set_note(Lang.t(UPDATE_STORE_NOTE))


func _on_net_state(st: int) -> void:
	settings_panel.net_state = st
	if sync_loader != null:
		sync_loader.on_net_state(st)
	if st == SupabaseClient.State.ONLINE:
		net.flush()
		_load_defenses()
		_resume_finish()
		_push_sync()
		# okna ×2 (#33) mogły przyjść z reklamy, której wyniku telefon nie doczekał
		_boosts_due = _ads_visible() or not economy.boosts.is_empty()
		_ads_catalog_due = _ads_visible()


## Pyta serwer o obrony z czasu, w którym ruiny mogą jeszcze stać (#99), i o historię obron (#328),
## z której wychodzi okienko o nowych atakach i kropka nad Obroną. Historia idzie po PD komendanta, bo okienko je podaje.
func _load_defenses() -> void:
	if net != null and net.is_online():
		net.load_defense_xp(generals.defense_xp_id)
		@warning_ignore("integer_division")
		net.load_defenses(_now_s() - Ruins.rebuild_ms(grid.age()) / 1000)


## PD komendanta za obrony przed graczami (ADR 0163): przyznaje je serwer, telefon dopisuje każdą obronę raz i zapisuje
## zamek. Błąd (także serwer bez tej tabeli) nic nie zmienia, następne pytanie zacznie od tego samego numeru.
func _on_defense_xp_loaded(rows: Array[Generals.DefenseXp], ok: bool) -> void:
	if ok and not rows.is_empty():
		var xp := generals.add_defense_xp(rows)
		if xp > 0:
			_defense_xp_gain += xp
			hud.message = Lang.t(DefenseNotice.XP_MESSAGE) + xp_note(xp)
		_save()
	net.load_defense_reports()


## Obrony z serwera (#99): zniszczone budynki stają się ruinami w odbudowie. Komunikat tylko wtedy,
## gdy przybyły nowe ruiny (ponowny odczyt tych samych obron niczego nie zmienia).
func _on_defenses_loaded(rows: Array[Dictionary], ok: bool) -> void:
	if not ok:
		return
	var now := _now_ms()
	_tick()  # produkcja do teraz po starych stawkach, kara liczy się od chwili, gdy klient wie o ruinach
	var added := false
	for row in rows:
		added = ruins.add(row["ids"] as Array[int], int(row["at_ms"]), grid.age()) or added
	ruins.prune(now, grid)
	if added and not ruins.is_empty():
		hud.message = Lang.t("Zamek zaatakowany: w odbudowie %d bud.") % ruins.ends.size()
	_refresh_ruins(now)


## Synchronizacja zamku i obrony z serwerem (#23): klient trzyma najnowszy stan i wysyła go, gdy
## jest sieć. Bez tożsamości z onboardingu (#228) zamek nie idzie na serwer (żeby serwer nie dostał
## anonimowego zamku), ale może z niego wrócić po reinstalacji.
func _sync_castle(save: Dictionary) -> void:
	if net == null or net.state == SupabaseClient.State.DISABLED:
		return
	net.sync_castle(world_seed, SaveGame.FORMAT_VERSION, CastleSync.castle_data(save, identity),
			identity.player_name if identity != null else "", identity != null)


## Serwer ma nowszy zamek niż telefon albo telefon nie ma zapisu (reinstalacja, #23): zamek, seed
## terenu i tożsamość wracają na telefon, a scena wczytuje się od nowa z tego zapisu.
func _on_castle_restored(save: Dictionary, profile: Dictionary) -> void:
	if SaveGame.from_dict(save, _now_ms()) == null:
		push_warning("Zamek z serwera jest nieczytelny, zostaje zamek z telefonu")
		_restore_failed()
		return
	# najpierw profil, na końcu zamek: plik zamku zmienia się tylko, gdy wszystko inne już się udało
	# (seed zamku jest grywalny, więc jako seed gracza daje ten sam teren, first_playable)
	var err := PlayerProfile.write_seed(PlayerProfile.PATH, int(save["world_seed"]))
	if err == OK and not profile.is_empty():
		err = PlayerProfile.write_identity(PlayerProfile.PATH, PlayerProfile.Identity.from_dict(profile))
	if err == OK:
		err = SaveGame.write(SaveGame.PATH, save)
	if err != OK:
		push_warning("Nie udało się zapisać zamku z serwera: %s" % error_string(err))
		_restore_failed()
		return
	net.confirm_restore()
	_restored_from_server = true
	_restoring = true
	if sync_loader != null:
		sync_loader.start_restore()
	get_tree().reload_current_scene()



## Zamek z serwera nie wrócił na telefon: gra zostaje przy zamku z telefonu, więc zasłona na starcie
## (#316) nie ma już na co czekać.
func _restore_failed() -> void:
	net.restore_failed()
	if sync_loader != null:
		sync_loader.finish()


static func _now_s() -> int:
	return int(Time.get_unix_time_from_system())


static func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


static func _now_unix() -> int:
	return int(Time.get_unix_time_from_system())


## Dzień lokalny telefonu dla licznika odświeżeń celów (#313): zeruje się o północy.
static func _today() -> int:
	return TargetRefresh.local_day(_now_s(), int(Time.get_time_zone_from_system().get("bias", 0)))


## Kończy budowy, których czas minął, i nalicza produkcję do teraz. Wołane co klatkę i przed
## każdą zmianą budynków, żeby czas sprzed zmiany liczył się po starych stawkach.
func _tick() -> void:
	var now := _now_ms()
	defense.mark_traps(grid)  # budynek nie stanie na pułapce (#341), także przy uszczelnianiu po budowie
	var researching := research.jobs.map(func(job: Research.Job) -> String: return job.code)
	# towary po surowcach w każdym punkcie czasu: wytwórcy zużywają drewno i żywność naliczone do tej chwili
	var done := queue.update(now, grid, economy, research, goods, recruitment.army_upkeep(), ruins)
	_refresh_ruins(now)
	var deserted := recruitment.starve(economy, grid, research)
	if not deserted.is_empty():
		_save()
	for o in done:
		hud.message = Lang.t("Ukończono: %s, poziom %s") % [BuildingLook.own_name(o.kind, research, o.level),
				BuildConfig.short_level(o.kind, o.level)]
		# Dwór rośnie tylko przebudową na nową epokę (ADR 0123)
		if o.kind == BuildingTypes.Kind.MANOR:
			_on_new_age(now)
	# koniec badania: kod przestał trwać (poziom doktryny był zbadany już wcześniej)
	var research_done := false
	for code: String in researching:
		if research.job_of(code) == null and research.is_done(code):
			research_done = true
			hud.message = Lang.t("Zbadano: %s") % ResearchPanel.title_of(research, code)
	if research_done:
		_save()
	if research_panel != null:
		research_panel.now_ms = now
	if queue_panel != null:
		queue_panel.now_ms = now
	if scout_panel != null:
		scout_panel.now_ms = now
	if damage_panel != null:
		damage_panel.now_ms = now
	var trained := recruitment.update(now)
	for unit in trained:
		hud.message = Lang.t("Wyszkolono: %s") % UnitLook.own_name(unit)
	# głód na końcu, żeby „Ukończono” ani „Wyszkolono” z tej samej klatki go nie przykryły
	if not deserted.is_empty():
		hud.message = Lang.t("Głód: z armii odeszło %s (brak żywności)") % RecruitmentConfig.men_text(RecruitmentConfig.men_of_units(deserted))
	# jedno powiadomienie na klatkę z budową, badaniem, szkoleniem albo głodem (#475)
	if not done.is_empty() or research_done or not trained.is_empty() or not deserted.is_empty():
		SoundFx.notify()
	if not trained.is_empty():
		_save()
	var scouted := scouting.update(now, recruitment)
	_poll_scout_reports(now)
	hud.scout_news = scouting.unseen_report() != null
	_poll_resume_finish()
	_poll_verify()
	if scouted != null:
		hud.message = Scouting.report_text(scouted)
		SoundFx.notify()
		_save()
	if target_picker != null and target_picker.visible:
		_refresh_scout_lines()
		_refresh_targets_button()
	var checked := false
	if _has_ready_seal_house():
		checked = seal_check.update(now, grid)
		if checked:
			SoundFx.notify()
			seal_check.prune(grid)
			if seal_check.gaps.is_empty():
				hud.message = Lang.t("Obrona szczelna")
			else:
				hud.message = Lang.t("Wykryte luki: %d, dotknij luki") % seal_check.gaps.size()
			_save()
		elif seal_check.revealed:
			seal_check.prune(grid)
	elif seal_check.revealed or seal_check.is_busy():
		seal_check.clear()
	hud.queue_text = ""
	hud.queue_count = queue.orders.size() + recruitment.orders.size() + research.planned_count()
	_refresh_ad_seal()
	_refresh_card_guard()
	_refresh_tutorial()
	hud.research_text = "" if not research.is_busy() else Lang.t("Bad. %s") % Hud.format_time(research.next_done().remaining_ms(now))
	hud.age_text = Ages.label_for_manor(grid.manor_level())
	hud.age = Ages.of_level(grid.manor_level())
	PixelUi.theme_age = hud.age
	if hud.age != _terrain_age or Rulers.has_desert(grid.ruler) != _terrain_desert \
			or Rulers.has_cherries(grid.ruler) != _terrain_cherries:
		_refresh_terrain()
		queue_redraw()
	if not queue.orders.is_empty():
		hud.queue_text = Hud.format_time(queue.remaining_ms(queue.next_done().building_id, now))
		if queue.orders.size() > 1:
			hud.queue_text += " +%d" % (queue.orders.size() - 1)
	if not done.is_empty() or checked or scouted != null:
		if not done.is_empty():
			_save()
		if _selected_id != 0:
			_refresh_card()
		queue_redraw()
	elif seal_check.is_busy() and _selected_id != 0 \
			and int(grid.kinds.get(_selected_id, -1)) == BuildingTypes.Kind.SEAL_HOUSE:
		# odliczanie Sprawdź na karcie Komendy; mapa się nie zmienia
		_refresh_card()
	elif scouting.is_busy() and _selected_id != 0 \
			and int(grid.kinds.get(_selected_id, -1)) == BuildingTypes.Kind.SCOUT_HOUSE:
		# odliczanie zwiadu na karcie Chaty tropicieli (#28)
		_refresh_card()
	elif _card_ruin_s >= 0 and _selected_id != 0 \
			and ruin_second(ruins.remaining_ms(_selected_id, now)) != _card_ruin_s:
		# odliczanie odbudowy i stopień zniszczenia na karcie ruiny (#989), raz na sekundę
		_refresh_card()


## Teren w epoce zamku (drogi i most, #667) i na pustyni albo z wiśniami władcy (#1407, #1453), z siatką budowy: rysuje się na nowo tylko przy
## zmianie epoki Dworu albo władcy.
func _refresh_terrain() -> void:
	_terrain_age = grid.age()
	_terrain_desert = Rulers.has_desert(grid.ruler)
	_terrain_cherries = Rulers.has_cherries(grid.ruler)
	_terrain_tex = ImageTexture.create_from_image(TerrainRenderer.render(terrain, _terrain_age,
			GameTheme.current.has(GameTheme.Part.TERRAIN), _terrain_desert, _terrain_cherries))
	_grid_tex = ImageTexture.create_from_image(TerrainRenderer.build_grid(terrain, _terrain_desert))


## Przebudowa Dworu skończona, czyli zamek wszedł w nową epokę (#34). Zamek, budynki i premie
## zostają; panele badań i wojska dostają nową epokę, a nad Dworem gra animacja przebudowy.
func _on_new_age(now_ms: int) -> void:
	var age := grid.age()
	research_panel.age = age
	recruit_panel.age = age
	build_panel.age = age
	animations.age_start_ms = now_ms
	hud.message = Lang.t("%s! Budynki z poz. 5 wejdą w nową epokę") % Ages.age_name(age)


## Dotknięcie mapy. W trybie oglądania zaznacza budynek (albo zamyka kartę), w trybie budowy
## pokazuje albo przenosi podgląd wybranego budynku (#509, ADR 0040) i niczego nie zaznacza;
## zlecenie idzie dopiero po Buduj.
func _on_tapped(world_pos: Vector2) -> void:
	if battle_view != null:
		return  # w trakcie fali tylko tempo (#16)
	if planner.visible:
		_on_plan_changed(AttackPlanner.tap(planner.edit(), planner.bot.grid, Vector2i((world_pos / TerrainMap.CELL).floor()),
				planner.intel))
		return
	if defense_panel.visible:
		_on_defence_changed(defense_panel.tap(grid, Vector2i((world_pos / TerrainMap.CELL).floor())))
		return
	_tick()
	# dotknięcie mapy odwołuje czekającą rozbiórkę (#573)
	hud.cancel_demolish()
	var cell := Vector2i((world_pos / TerrainMap.CELL).floor())
	var id := grid.building_at(cell)
	if not hud.building:
		if ambient.wagon and AmbientView.wagon_rect(grid).has_point(world_pos):
			_on_merchant_pressed()  # wóz kupca (#268) stoi na Targu: dotknięcie wozu otwiera jego oferty
			return
		if _try_select_gap(world_pos):
			return
		if id != 0 and grid.kinds[id] == BuildingTypes.Kind.NOTICE_BOARD and not queue.has_order(id):
			_open_news()  # Tablica tylko otwiera Wieści (#707): bez karty pośrodku
			return
		if id != 0 and grid.kinds[id] == BuildingTypes.Kind.MARKET:
			_on_shop_pressed()  # Targ tylko otwiera sklep (#174): bez karty pośrodku
		elif id != 0:
			_select(id)
		elif _selected_id != 0 or highlight.is_active():
			_deselect()
		queue_redraw()
		return
	if id != 0 and BuildGrid.replaces_walls(hud.selected_kind) and BuildingTypes.is_wall(grid.kinds[id]):
		id = 0  # brama albo wieża na wale lub palisadzie: zastępuje odcinki w linii (po teście na telefonie)
	var length := hud.build_length()
	if id != 0 and BuildingTypes.is_wall(hud.selected_kind) and length == 1:
		# palec w wąskiej luce linii umocnień trafił w sąsiedni odcinek: budujemy w luce
		var gap := grid.gap_near(world_pos, hud.selected_kind, GAP_TAP_TOLERANCE)
		if gap.x >= 0:
			cell = gap
	# dotknięcie tylko pokazuje albo przenosi podgląd; zlecenie idzie po Buduj (#509, ADR 0040)
	_preview = BuildPreview.new(cell, hud.selected_kind, length, hud.segment_vertical, hud.build_age, hud.build_facing)
	_refresh_preview()


## Ramka i komunikat podglądu budowy w jego obecnym miejscu: koszt i czas, gdy budynek tu stanie,
## albo powód, dla którego nie stanie (jak przy dawnej nieudanej próbie).
func _refresh_preview() -> void:
	if _preview.kind == BuildingTypes.Kind.TROPHY:
		_cursor = Rect2i(_preview.anchor, Vector2i.ONE)
		_cursor_ok = trophy_fits(grid, _preview.anchor, _trophy)
		if _cursor_ok:
			hud.message = trophy_build_message(_trophy.x)
		else:
			hud.message = Lang.t(BuildGrid.STRIP_HINT if not grid.terrain.in_core(_preview.anchor) else TROPHY_NO_PLACE)
		queue_redraw()
		return
	_cursor = _preview.frame(grid)
	var result := _preview.check(grid, economy, queue, research)
	_cursor_ok = result == BuildQueue.Result.OK
	if _cursor_ok:
		hud.message = build_message(_preview.kind, grid.ruler_perk, _preview.length,
				BuildQueue.new_level(_preview.kind, _preview.age), grid.ruler, grid.build_time_cut)
	else:
		hud.message = _build_problem(result, _preview)
	queue_redraw()


## Komunikat, dlaczego budynek z podglądu `p` nie stanie z wynikiem `result`.
func _build_problem(result: BuildQueue.Result, p: BuildPreview) -> String:
	var blocker := p.blocker(grid)
	if blocker != 0:
		return Lang.t("Tu stoi %s") % BuildingLook.own_name(grid.kinds[blocker])
	if p.on_strip(grid):
		return Lang.t(BuildGrid.STRIP_HINT)
	if result == BuildQueue.Result.NEEDS_TECH and BuildConfig.is_unlocked(p.kind, research):
		# technologia poziomu po drodze do epoki budowy (#664), np. U3 dla Kaplicy
		var level := BuildQueue.new_level(p.kind, p.age)
		var techs: PackedStringArray = []
		for lv in range(BuildConfig.start_level(p.kind), level + 1):
			for code in BuildQueue.missing_techs(p.kind, lv, research):
				techs.append(code)
		return Lang.t("%s wymaga technologii %s") % [BuildingLook.own_name(p.kind, research, level), ", ".join(techs)]
	if result == BuildQueue.Result.NEEDS_TECH:
		return _tech_hint(p.kind)
	if result == BuildQueue.Result.NO_PLACE and _lacks_water(p.anchor, p.kind):
		return Lang.t(WATER_HINT) % BuildingLook.own_name(p.kind)
	if result == BuildQueue.Result.NO_PLACE and p.kind == BuildingTypes.Kind.PLATFORM:
		return Lang.t(PLATFORM_HINT)
	if result == BuildQueue.Result.NO_PLACE and p.kind == BuildingTypes.Kind.SLUICE:
		return Lang.t(SLUICE_HINT)
	if result == BuildQueue.Result.NO_PLACE and p.kind == BuildingTypes.Kind.COVERED_WAY \
			and not grid.touches_moat(Rect2i(p.anchor, Vector2i(1, p.length) if p.vertical else Vector2i(p.length, 1))):
		return Lang.t(COVERED_WAY_HINT)
	if result == BuildQueue.Result.NO_PLACE and p.kind == BuildingTypes.Kind.BARBICAN:
		return Lang.t(BARBICAN_HINT)
	return queue.message(result)


## Strzałka podglądu (#509): o kratkę w kierunku `dir`, w granicach mapy.
func _on_preview_moved(dir: Vector2i) -> void:
	if _preview == null:
		return
	_tick()
	if _preview.move(dir, grid):
		_refresh_preview()
	else:
		hud.message = Lang.t(PREVIEW_EDGE_MESSAGE)


## Buduj w podglądzie (#509): zlecenie w miejscu podglądu z dotychczasowymi regułami i kosztem.
## Po udanym zleceniu podgląd znika, a ramka zostaje na placu budowy; po nieudanym zostaje podgląd.
func _on_preview_confirmed() -> void:
	if _preview == null:
		return
	_tick()
	var p := _preview
	if p.kind == BuildingTypes.Kind.TROPHY:
		_place_trophy(p.anchor)
		return
	var result := queue.order_build(grid, economy, p.anchor, p.kind, _now_ms(), research, p.length, p.vertical, p.age,
			p.facing_on(grid))
	if result != BuildQueue.Result.OK:
		_refresh_preview()
		hud.message = _build_problem(result, p)
		return
	_preview = null
	_cursor_ok = true
	_cursor = grid.segment_rect(queue.placed_id)
	hud.message = Lang.t("Budowa: %s, %s") % [BuildingLook.own_name(p.kind, research, queue.orders.back().level),
			Hud.format_time(queue.orders.back().duration_ms)]
	_save()
	_schedule_gift_build()
	queue_redraw()


## Czy trofeum `trophy` (sezon, liga, miejsce) stanie na kratce `cell`: wolna kratka poza luką umocnień, a trofeum tego
## sezonu jeszcze nie stoi (#822).
static func trophy_fits(g: BuildGrid, cell: Vector2i, trophy: Vector3i) -> bool:
	return trophy.x > 0 and not g.has_trophy(trophy.x) and g.can_place_trophy(cell)


## Buduj w podglądzie trofeum (#822): staje od razu, bez kosztu i kolejki; tryb budowy się kończy (jedno na sezon).
## Trofeum spoza aktualnej kolekcji z serwera (np. kolekcja innego konta po zmianie) nie staje (review #865).
func _place_trophy(cell: Vector2i) -> void:
	if not net.trophies.has(_trophy):
		_trophy = Vector3i.ZERO
		hud.set_building(false)
		hud.message = Lang.t(TROPHY_NOT_OWNED)
		queue_redraw()
		return
	var id := grid.place_trophy(cell, _trophy.x, _trophy.y, _trophy.z) if trophy_fits(grid, cell, _trophy) else 0
	if id == 0:
		_refresh_preview()
		return
	var season := _trophy.x
	_trophy = Vector3i.ZERO
	hud.set_building(false)
	hud.message = Lang.t(TROPHY_PLACED_MESSAGE) % SeasonNumbers.shown(season)
	_save()
	queue_redraw()


## Anuluj w podglądzie (#509): zamyka podgląd, tryb budowy zostaje.
func _on_preview_discarded() -> void:
	_close_preview()
	hud.message = build_message(hud.selected_kind, grid.ruler_perk, hud.build_length(), _build_level(), grid.ruler,
			grid.build_time_cut)


func _close_preview() -> void:
	_preview = null
	_cursor = Rect2i()
	queue_redraw()


## Czas budowy poziomu `level` z perkiem władcy `perk` (Budowniczy -10%, #32) i władcą `ruler` (Komes, #872),
## i skróceniem z technologii `cut` (#1249, #1251), jak w kolejce.
static func _build_time(kind: int, level: int, perk: int = RulerPerks.Perk.NONE, ruler: String = "", cut: int = 0) -> int:
	return BuildQueue.time_ms(BuildConfig.time_ms(kind, level), kind, perk, ruler, cut)


## Panel budowy (Buduj w trybie oglądania albo Zmień w trybie budowy).
func _on_build_panel_opened() -> void:
	_tick()
	_selected_id = 0
	_close_preview()
	build_panel.ruler_perk = grid.ruler_perk
	build_panel.ruler = grid.ruler
	build_panel.manor_level = grid.manor_level()
	build_panel.built_kinds = grid.kinds
	build_panel.building_slots = queue.building_slots
	build_panel.trophies = net.trophies
	build_panel.placed_seasons = placed_seasons(grid)
	net.load_trophies()
	hud.hide_card()
	hud.overlay = true
	build_panel.select(hud.selected_kind)
	build_panel.open()
	hud.message = Lang.t("Wybierz budynek")
	queue_redraw()


## Sezony trofeów, które stoją na zamku (#822).
static func placed_seasons(g: BuildGrid) -> Array[int]:
	var out: Array[int] = []
	for t: Vector3i in g.trophies.values():
		out.append(t.x)
	return out


## Nowa kolekcja trofeów z serwera (#822): otwarty panel budowy od razu ją pokazuje.
func _on_trophies_loaded(ok: bool) -> void:
	if ok and build_panel.visible:
		build_panel.trophies = net.trophies
		build_panel.trophy_pick = clampi(build_panel.trophy_pick, 0, maxi(0, net.trophies.size() - 1))


## Komunikat trybu budowy trofeum: ten sam po wyborze w panelu i przy podglądzie na mapie.
static func trophy_build_message(season: int) -> String:
	return Lang.t(TROPHY_BUILD_MESSAGE) % SeasonNumbers.shown(season)


## Postaw w zakładce Trofea (#822): tryb budowy trofeum Sezonu `season` w wariancie ligi `league` (`place` > 0:
## trofeum zwycięzcy z miejscem, #877); dotknięcie mapy pokazuje podgląd, Buduj stawia je od razu.
func _on_trophy_requested(season: int, league: int, place: int) -> void:
	_on_place_requested(BuildingTypes.Kind.TROPHY)
	_trophy = Vector3i(season, league, place)
	hud.message = trophy_build_message(season)


## Postaw z panelu budowy: tryb budowy z wybranym budynkiem od epoki `age` (#664), kolejne dotknięcia mapy
## go stawiają. Gdy budynek staje od kilku epok, kolumna ma przycisk epoki (Hud.build_ages).
func _on_place_requested(kind: int, age: int = -1) -> void:
	_close_preview()
	_trophy = Vector3i.ZERO
	hud.overlay = false
	hud.select_build_kind(kind)
	hud.build_ages = BuildConfig.build_ages(kind, grid.manor_level(), research, grid.ruler)
	hud.build_age = age
	hud.set_building(true)
	hud.message = build_message(kind, grid.ruler_perk, hud.build_length(), _build_level(), grid.ruler,
			grid.build_time_cut)
	queue_redraw()


## Poziom startowy budynku wybranego w trybie budowy z epoki z przełącznika (#664).
func _build_level() -> int:
	return BuildQueue.new_level(hud.selected_kind, hud.build_age)


## Przycisk epoki w trybie budowy (#664): otwarty podgląd od razu sprawdza nową epokę w tym samym miejscu;
## bez podglądu sam koszt i czas w komunikacie.
func _on_build_age_changed() -> void:
	if _preview != null and _preview.kind == hud.selected_kind:
		_preview.age = hud.build_age
		_refresh_preview()
		return
	hud.message = build_message(hud.selected_kind, grid.ruler_perk, hud.build_length(), _build_level(), grid.ruler,
			grid.build_time_cut)
	queue_redraw()


## Zamknij w panelu budowy. Otwarty przez Zmień (w trybie budowy) wraca do stawiania dotychczasowego
## budynku z jego kosztem w komunikacie; otwarty przez Buduj wraca do oglądania (review #160).
func _on_build_panel_closed() -> void:
	hud.overlay = false
	hud.message = closed_message(hud.building, hud.selected_kind, grid.ruler_perk, hud.build_length(), _build_level(), grid.ruler,
			grid.build_time_cut)
	queue_redraw()


## Komunikat trybu budowy: nazwa, koszt i czas wybranego budynku (z perkiem władcy `perk`). Odcinek
## wału, palisady albo fosy z `length` kratek (#371, #665) ma koszt z dopłatą w złocie i czas ×długość. `level`: poziom
## startowy z wybranej epoki (#664, ADR 0064), z nazwą tej epoki i sumą kosztów i czasów; 0 to start rodzaju.
static func build_message(kind: int, perk: int = RulerPerks.Perk.NONE, length: int = 1, level: int = 0,
		ruler: String = "", cut: int = 0) -> String:
	if kind == BuildingTypes.Kind.TROPHY:
		return Lang.t("%s: bez kosztu, staje od razu") % BuildingLook.own_name(kind)
	var lv := level if level > 0 else BuildConfig.start_level(kind)
	var n := length if BuildingTypes.has_segments(kind) else 1
	return "%s: %s, %s" % [BuildingLook.own_name(kind, null, lv), Hud.cost_text(BuildConfig.new_cost(kind, lv, n)),
			Hud.format_time(BuildQueue.time_ms(BuildConfig.new_time_ms(kind, lv), kind, perk, ruler, cut) * n)]


## Komunikat po zamknięciu panelu budowy bez Postaw.
static func closed_message(building: bool, kind: int, perk: int = RulerPerks.Perk.NONE, length: int = 1,
		level: int = 0, ruler: String = "", cut: int = 0) -> String:
	return build_message(kind, perk, length, level, ruler, cut) if building else Lang.t(DEFAULT_MESSAGE)


## Czy Rybak albo Młyn nie staje tylko przez brak wody: ten sam prostokąt bez warunku wody byłby wolny
## (review PR 143). Przy innych przeszkodach zostaje zwykły komunikat „Tu nie można budować”.
func _lacks_water(cell: Vector2i, kind: int) -> bool:
	if not BuildingTypes.needs_water(kind):
		return false
	var rect := Rect2i(cell, BuildingTypes.size_of(kind))
	return grid.can_place(rect) and not grid.touches_water(rect)


## Komunikat o brakującej technologii, np. „Chata myśliwego: zbadaj G18 Łowiectwo”.
func _tech_hint(kind: int) -> String:
	var tech := BuildConfig.required_tech(kind)
	return Lang.t("%s: zbadaj %s %s") % [BuildingLook.own_name(kind), tech, TechTree.tech_name(tech)]


func _select(id: int) -> void:
	hud.cancel_demolish()
	_selected_id = id
	_cursor = Rect2i()
	_refresh_card()
	hud.message = queue.upgrade_hint(grid, id, research)


func _deselect() -> void:
	_selected_id = 0
	highlight.clear()
	hud.hide_card()
	hud.message = Lang.t(DEFAULT_MESSAGE)
	queue_redraw()


## Podświetla wszystkie budynki rodzaju `kind` (#1224) i pokazuje je kamerą; pasek podaje, ile ich stoi.
func _show_kind(kind: int) -> void:
	var ids := KindHighlight.ids_of(grid, kind)
	if ids.is_empty():
		return
	_deselect()
	highlight.show_kind(kind)
	camera.show_rect(KindHighlight.bounds_of(grid, ids), HIGHLIGHT_INSET)
	hud.message = Lang.t(HIGHLIGHT_MESSAGE) % [BuildingLook.own_name(kind, research, grid.top_level(kind)), ids.size()]


## Pokaż w panelu budowy (#1224): panel już się schował, a tryb budowy (panel otwarty przez Zmień) się kończy.
func _on_show_requested(kind: int) -> void:
	hud.overlay = false
	hud.set_building(false)
	_show_kind(kind)


## Podświetlenie rodzaju (#1224) żyje tylko przy oglądaniu zamku: karta, budowa, nakładka i bitwa je gaszą.
func _tick_highlight() -> void:
	if not highlight.is_active():
		return
	if _selected_id != 0 or hud.building or hud.overlay or battle_view != null or planner.visible \
			or defense_panel.visible:
		highlight.clear()
		return
	highlight.states = _ruin_states
	highlight.refresh(camera.zoom_level)


## Zmiana długości albo orientacji odcinka (#371): otwarty podgląd od razu przyjmuje nowy kształt
## w tym samym miejscu (#575); bez podglądu sam koszt i czas w komunikacie.
func _on_segment_changed() -> void:
	if _preview != null and _preview.kind == hud.selected_kind:
		_preview.reshape(hud.build_length(), hud.segment_vertical)
		_refresh_preview()
		return
	_close_preview()
	hud.message = build_message(hud.selected_kind, grid.ruler_perk, hud.build_length(), _build_level(), grid.ruler,
			grid.build_time_cut)
	queue_redraw()


## Przycisk orientacji przy Bastionie (#959): grot o 45° dalej od tego, który widać w podglądzie (na początku od Dworu).
## Bez podglądu nie ma miejsca, od którego liczy się grot od Dworu, więc gra prosi najpierw o miejsce (FACING_NEEDS_SPOT).
func _on_facing_turned() -> void:
	if _preview == null or _preview.kind != hud.selected_kind:
		hud.message = Lang.t(FACING_NEEDS_SPOT)
		return
	hud.build_facing = BuildingTypes.next_facing(_preview.facing_on(grid))
	_preview.facing = hud.build_facing
	_refresh_preview()
	queue_redraw()


## Wejście w tryb budowy zamyka kartę; wyjście czyści ramkę ostatniej próby.
func _on_build_mode_changed(building: bool) -> void:
	_selected_id = 0
	hud.hide_card()
	_close_preview()
	if not building:
		_trophy = Vector3i.ZERO
		hud.build_ages.clear()
		hud.build_age = -1
		hud.message = Lang.t(DEFAULT_MESSAGE)
	queue_redraw()


## Oblężenie (#16): okno z kolejną falą i nagrodą (#753); fala rusza dopiero po „Zacznij”. Po samouczku fale
## idą bez końca (ADR 0103), a nagrodę liczy serwer ze swojego licznika (`pve_reward_wave`, ADR 0104).
func _on_siege_pressed() -> void:
	_tick()
	var problem := siege_problem(recruitment.defense_squads().size(), grid.keep_id())
	if not problem.is_empty():
		hud.message = problem
		return
	siege_prompt.hint = TutorialHints.active(tutorial_state, pve_cleared)
	siege_prompt.open(pve_cleared, _siege_reward(), _siege_goods(), _known_wave_rewards())
	if net != null:
		net.refresh_wave_rewards()


## Nagroda w oknie Oblężenia: tylko za falę, którą przyjmie serwer (#288); bez niego pusta, a okno mówi, że nagroda
## jest tylko z siecią.
func _siege_reward() -> Array[int]:
	if not _wave_can_go_online():
		return []
	return PveWaves.reward(reward_wave_of(pve_cleared, pve_reward_wave), grid.doctrine, grid.ruler_perk)


func _siege_goods() -> Dictionary:
	return PveWaves.goods_reward(reward_wave_of(pve_cleared, pve_reward_wave)) if _wave_can_go_online() else {}


## Licznik nagród za fale z serwera (#1156) albo null, gdy gra go nie zna.
func _known_wave_rewards() -> WaveRewards:
	return net.wave_rewards() if net != null else null


## Nowy licznik z serwera: otwarte okno Oblężenia od razu go pokazuje.
func _on_wave_rewards_loaded() -> void:
	if siege_prompt.visible:
		siege_prompt.show_wave(pve_cleared, _siege_reward(), _siege_goods(), _known_wave_rewards())


## Fala, z której serwer policzy nagrodę za falę `wave`: w samouczku ta sama, po nim kolejna z licznika serwera
## (`next_reward`, ADR 0104), nie wyżej niż sama fala.
static func reward_wave_of(wave: int, next_reward: int) -> int:
	return wave if PveWaves.is_tutorial(wave) else mini(wave, next_reward)


## „Zacznij” w oknie Oblężenia: startuje kolejną falę na zamku gracza.
func _on_siege_confirmed() -> void:
	_tick()
	var problem := siege_problem(recruitment.defense_squads().size(), grid.keep_id())
	if not problem.is_empty():
		hud.message = problem
		return
	_selected_id = 0
	hud.hide_card()
	hud.set_building(false)
	_cursor = Rect2i()
	_battle_wave = pve_cleared
	_battle_ids = recruitment.defense_ids()
	_battle_army = recruitment.defense_squads()
	_wave_begin(_battle_wave)
	var b := Battle.for_castle_squads(grid, PveWaves.squads(_battle_wave), recruitment.defense_squads(), _edge_road(),
			PveWaves.battle_seed(world_seed, _battle_wave), research,
			defense.battle_orders(_battle_ids, recruitment.defense_squads(), grid, grid.age(), research),
			defense.tower_priority)
	b.arm_traps(defense.battle_traps(grid, research, grid.age()))  # pułapki działają raz na bitwę, a w układzie zostają (odnawiają się, #100)
	b.apply_research(Battle.Side.DEFENDER, research)  # A2 łuki i O2 palisady obrońcy (#12)
	b.set_general(Battle.Side.DEFENDER, defense.commander_general(generals))  # komendant obrony (#31)
	b.set_ammo(goods)  # bez strzał i bełtów w zbrojowni ostrzał wolniejszy (#504)
	_quick = false
	battle_view = BattleView.new()
	battle_view.battle = b
	battle_view.states_changed.connect(_on_battle_states)
	add_child(battle_view)
	hud.battle = true
	hud.battle_general = Hud.general_kind_of(b, Battle.Side.DEFENDER)  # komendant gracza (#597)
	hud.speed_label = speed_label(battle_view.speed)
	camera.look_at_world(Vector2(grid.buildings[grid.keep_id()].get_center() * TerrainMap.CELL))
	hud.message = wave_start_message(_battle_wave)
	queue_redraw()


## „Fala 3/5: 75 wrogów idzie na donżon”, po samouczku „Fala 27: 225 wrogów idzie na donżon” (ludzie, #862).
static func wave_start_message(wave: int) -> String:
	return Lang.t("Fala %s: %d wrogów idzie na donżon") % [PveWaves.label(wave),
			RecruitmentConfig.men_in(PveWaves.squads(wave))]


## Dlaczego nie da się zacząć fali, albo pusty tekst. Samouczek uczy rekrutacji: bez wojska fala
## nie rusza (#16). Fale nie mają końca (ADR 0103).
static func siege_problem(squads: int, keep_id: int) -> String:
	if keep_id == 0:
		return Lang.t(KEEP_NO_ROOM)
	if squads == 0:
		return Lang.t("Najpierw wyszkol wojsko: Kwatery i Wojsko")
	return ""


func _on_speed_pressed() -> void:
	if battle_view == null:
		return
	battle_view.speed = next_speed(battle_view.speed)
	hud.speed_label = speed_label(battle_view.speed)


## Czy trwającą bitwę można pominąć za złoto (#260, ADR 0082): tylko bitwa, którą zna serwer (atak na gracza,
## wyprawa przyjęta przez serwer, fala ze startem na serwerze), bez powtórki i poza samouczkiem.
static func can_quick(online: bool, replaying: bool, tutorial: bool, running: bool) -> bool:
	return online and not replaying and not tutorial and running


## Czy trwająca bitwa idzie przez serwer, więc opłata za szybką bitwę ma gdzie trafić.
func _battle_online() -> bool:
	if _attacking:
		return _player != null or _pve.state == PveReport.State.STARTED
	return _wave_online()


## Stan przycisku Pomiń w trwającej bitwie (#260).
func _update_skip() -> void:
	var running := battle_view != null and battle_view.shown.winner == Battle.Winner.NONE
	hud.skip_shown = can_quick(_battle_online(), _replaying, TutorialHints.active(tutorial_state, pve_cleared), running) \
			and not _quick
	hud.skip_enabled = economy.amounts[EconomyConfig.Res.GOLD] >= BattleConfig.QUICK_BATTLE_GOLD
	if not hud.skip_shown:
		hud.skip_confirm = false


func _on_skip_armed() -> void:
	hud.message = Hud.skip_confirm_text()


func _on_skip_denied() -> void:
	hud.message = Hud.skip_denied_text()


## Szybka bitwa (#260): złoto ubywa od razu (bez zwrotu, wynik jest ten sam co po obejrzeniu) i wchodzi zasłona
## z pojedynkiem rycerzy. Atak na gracza i wyprawę kończy serwer (ADR 0251). Falę PvE, a bez odpowiedzi serwera każdą
## bitwę, liczy telefon w kolejnych klatkach pod zasłoną, a wynik idzie zwykłą drogą z flagą `quick`.
func _on_skip_pressed() -> void:
	_update_skip()
	if not hud.skip_shown:
		return
	var cost: Array[int] = [0, 0, 0, BattleConfig.QUICK_BATTLE_GOLD]
	if not economy.spend(cost):
		hud.message = Hud.skip_denied_text()
		return
	_quick = true
	hud.skip_shown = false
	_save()
	sync_loader.start_battle()
	var id := _battle_attack_id()
	if id.is_empty() or net == null:
		battle_view.start_skip()
		return
	battle_view.pause()
	_skip_id = id
	if not net.finish_attack(AttackFinish.skip_request(id)):
		_skip_id = ""
		battle_view.start_skip()
		return
	get_tree().create_timer(SKIP_WAIT_S).timeout.connect(_on_skip_timeout.bind(id))


## Id trwającego ataku na serwerze (gracz albo zamek-bot); pusty w fali i w bitwie bez serwera.
func _battle_attack_id() -> String:
	if battle_view == null or not _attacking or not _battle_online():
		return ""
	return _player.attack_id if _player != null else _pve.attack_id


## Serwer nie odpowiedział na Pomiń w SKIP_WAIT_S: liczy telefon. Spóźniona zgoda serwera jeszcze to przerwie.
func _on_skip_timeout(id: String) -> void:
	if _skip_id == id and _battle_attack_id() == id:
		battle_view.start_skip()


## Odpowiedź na Pomiń (ADR 0251). Zgoda: bitwa znika z telefonu, a na wynik czeka wpis VerifyWait. Odmowa albo brak
## sieci: liczy telefon. Gdy telefon zdążył policzyć bitwę sam, jego wynik i tak idzie zwykłą drogą.
func _on_skip_answer(finish: Dictionary, error: String) -> void:
	var id := _skip_id
	_skip_id = ""
	if _battle_attack_id() != id:
		return
	if not error.is_empty():
		battle_view.start_skip()
		return
	if _verify.find(id) == null:
		_keep_interrupted(id, _player == null, _pve.bot_idx)
	var e := _verify.skip(id, Hud.general_kind_of(battle_view.battle, Battle.Side.ATTACKER), _battle_ids, _battle_army,
			_now_unix())
	_keep_verify()
	battle_view.queue_free()
	battle_view = null
	_on_battle_states({})
	hud.battle = false
	hud.battle_general = -1
	_attacking = false
	_close_attack()
	if _player != null:
		_leave_player()
	else:
		_pve.reset()
		_fit_attack_target()  # licznik z serwera mógł zejść w trakcie bitwy (#386)
	_tent = false
	_wagons = 0
	hud.message = Lang.t(VerifyWait.SKIP_PENDING_MESSAGE)
	sync_loader.await_server()
	_save()
	if str(finish.get("status", "")) != AttackFinish.VERIFYING:
		_settle_verify(e, finish, "")


## Tempo bitwy: 1 → 2 → 4 → 1.
static func next_speed(speed: int) -> int:
	return 1 if speed >= 4 else speed * 2


static func speed_label(speed: int) -> String:
	return Lang.t("Tempo x%d") % speed


## Pasek i koniec fali: czas do limitu w prawym górnym rogu, po końcu wynik, nagroda i zapis.
## Komunikat po fali: wynik, polegli (gdy są, z rannymi, którzy wrócili, #108) i nagroda za wygraną. Pusta
## nagroda przy wygranej to fala poza serwerem (#288: bez sieci albo odmowa), która nagrody nie daje.
static func wave_end_message(wave: int, won: bool, reward: Array[int], fallen: int, healed: int = 0) -> String:
	var losses := Hud.fallen_text(fallen, healed)
	if won and reward.is_empty():
		if fallen > 0:
			return Lang.t("Fala %d obroniona, %s. Bez nagrody") % [wave + 1, losses]
		return Lang.t("Fala %d obroniona bez gońca: bez nagrody") % (wave + 1)
	if won:
		if fallen > 0:
			return Lang.t("Fala %d obroniona, %s. +%s") % [wave + 1, losses, Hud.cost_text(reward)]
		return Lang.t("Fala %d obroniona! +%s") % [wave + 1, Hud.cost_text(reward)]
	if fallen > 0:
		return Lang.t("Fala %d przegrana, %s. Wzmocnij obronę") % [wave + 1, losses]
	return Lang.t("Fala %d przegrana: wzmocnij obronę") % (wave + 1)


## Wynik fali po wyczerpaniu limitu nagród `limit` na 24 h (#1156): ten sam po wygranej i po przegranej, z poległymi.
static func wave_limited_message(wave: int, won: bool, limit: int, fallen: int, healed: int = 0) -> String:
	var result := (Lang.t("Fala %d obroniona") if won else Lang.t("Fala %d przegrana")) % (wave + 1)
	if fallen > 0:
		result += ", " + Hud.fallen_text(fallen, healed)
	return result + ". " + Lang.t(WAVE_LIMIT_NOTE) % limit


## Komunikat z dopiskiem o PD generała, gdy razem mieszczą się w pasku. Ważniejszy jest wynik
## z poległymi i nagrodą, a doświadczenie widać też na karcie generała.
static func with_xp_if_fits(message: String, xp: int) -> String:
	var full := message + xp_note(xp)
	return full if PixelFont.text_width(full) <= Hud.MESSAGE_MAX_WIDTH else message


## Limit nagród za fale z serwera, a gdy gra go jeszcze nie zna, ten z danych gry.
func _wave_reward_limit() -> int:
	var rewards := _known_wave_rewards()
	return rewards.limit if rewards != null and rewards.limit > 0 else PveWaves.ENDLESS_DAILY_REWARDS


func _update_battle() -> void:
	var shown := battle_view.shown  # trwającą bitwę liczy wątek w tle (BattleView)
	_update_skip()
	# rząd oddziałów obok generała: w ataku strona atakującego, w obronie i powtórce obrońcy
	hud.battle_side = Battle.Side.ATTACKER if _attacking else Battle.Side.DEFENDER
	hud.battle_squads.assign(shown.tallies[hud.battle_side])
	hud.battle_ruler = shown.rulers[hud.battle_side]
	# okrzyki tylko w ataku: w obronie i powtórce dowodzi komendant obrony
	hud.battle_shout = BattleShout.text(_shout.update(shown, Time.get_ticks_msec()), hud.battle_general) if _attacking else ""
	var left_ms := (BattleConfig.time_limit_ticks() - shown.tick) * 1000 / BattleConfig.TICK_HZ
	var label := Lang.t("Atak") if _attacking else Lang.t("Fala %d") % (_battle_wave + 1)
	if _replaying:
		label = Lang.t("Powtórka")
	hud.queue_text = "%s %s" % [label, Hud.format_time(left_ms)]
	if shown.winner == Battle.Winner.NONE:
		return
	var b := battle_view.battle
	if _replaying:
		_finish_replay(b)
		return
	if _attacking:
		_finish_attack(b)
		return
	sync_loader.finish_battle()
	# polegli znikają z armii, ocalali (także wycofani) wracają do swoich oddziałów (#164), a z nimi ranni (#108)
	var survivors := recruitment.with_trained(_battle_ids, _battle_army, b.survivors(Battle.Side.DEFENDER))
	var alive := recruitment.with_wounded(_battle_ids, survivors, research.wounded_percent(grid))
	var healed := recruitment.men_returned(_battle_ids, survivors, alive)
	var fallen := recruitment.men_lost(_battle_ids, alive)
	recruitment.apply_losses(_battle_ids, alive)
	var won := b.winner == Battle.Winner.DEFENDER
	# Nagrodę dopisuje tylko serwer (#288): komunikat pokazuje tę, która czeka na przyjęcie wyniku, a do
	# magazynu wchodzi z odpowiedzi na najbliższy zapis (`loot_applied`). Fala bez sieci odblokowuje
	# następną, ale nic nie daje.
	# literał `[]` w trójargumentowym `if` jest nietypowany i nie da się go przypisać do Array[int]
	var reward: Array[int] = []
	if won and _wave_online():
		reward = PveWaves.reward(reward_wave_of(_battle_wave, pve_reward_wave), grid.doctrine, grid.ruler_perk)
	if _wave_is_current:
		_wave_send(_wave.finish(won, _quick))
	if won:
		pve_cleared = maxi(pve_cleared, _battle_wave + 1)
	hud.message = wave_end_message(_battle_wave, won, reward, fallen, healed)
	var limited_message := wave_limited_message(_battle_wave, won, _wave_reward_limit(), fallen, healed)
	if won and _battle_wave == PveWaves.COUNT - 1:
		hud.message = TutorialGoals.done_message(reward, fallen, healed)  # koniec prowadzenia (#185), dalej zwykła gra
		_set_tutorial(TutorialHints.State.DONE)
	var xp := generals.add_battle_xp(defense.commander, won) if b.generals.has(Battle.Side.DEFENDER) else 0
	if xp > 0:
		hud.message = with_xp_if_fits(hud.message, xp)
		limited_message = with_xp_if_fits(limited_message, xp)
	if _wave_is_current:
		_wave_limited_message = limited_message
	if _wave_limited:
		hud.message = limited_message
	battle_view.queue_free()
	battle_view = null
	_on_battle_states({})  # po bitwie zamek znów jest cały
	hud.battle = false
	hud.battle_general = -1
	_battle_wave = -1
	_save()
	queue_redraw()


# --- Atak na zamek-cel (#17) -----------------------------------------------------------------------

## Armia ataku: skład wybrany przez gracza w limicie epoki, miejsc i utrzymania zamku (#249, ADR 0063;
## te same limity sprawdza serwer przy starcie ataku na gracza).
## Komunikat, gdy do ataku nie ma kogo wysłać: bez wojska albo cała armia w garnizonie Dworu (#81).
func _no_army_message() -> String:
	if not recruitment.attack_squads().is_empty():
		return Lang.t("Całe wojsko w garnizonie Dworu: zmień w Obronie")
	if not recruitment.battle_squads().is_empty():
		return Lang.t(NO_ATTACKERS)  # sam zwiad (#648) albo wozy (#1377)
	return Lang.t("Najpierw wyszkol wojsko: Kwatery i Wojsko")


## Garnizon Dworu (#81) zostaje w zamku, a skład wybiera gracz (#653, #659, ADR 0063).
func _attack_army() -> Array:
	return AttackPick.squads_of(recruitment, _attack_ids())


## Ile oddziałów armii ataku (_attack_army) idzie w 1. fali (#691, ADR 0070); reszta to rezerwy.
func _attack_front() -> int:
	return attack_pick.front(recruitment, defense.garrison_ids(), AttackPick.caps(grid, research))


## Wielkości fal ataku przy 3 i 4 falach (ADR 0172), inaczej pusta lista.
func _attack_sizes() -> Array[int]:
	return attack_pick.sizes(recruitment, defense.garrison_ids(), AttackPick.caps(grid, research))


## Fale ataku do bitwy bez serwera (#691): Vector2i(1. fala, limit epoki) albo ZERO bez rezerw.
func _attack_waves(army: Array) -> Vector2i:
	if _bot_front <= 0 or _bot_front >= army.size():
		return Vector2i.ZERO
	return Vector2i(_bot_front, AttackPlan.max_squads(grid.age(), research))


## Id oddziałów ataku w kolejności wejścia do bitwy (1. fala, potem rezerwy, #691): wybór gracza w limitach epoki,
## miejsc i utrzymania.
func _attack_ids() -> Array[int]:
	return attack_pick.resolve(recruitment, defense.garrison_ids(), AttackPick.caps(grid, research))


## Planuj na ekranie celów: najpierw Skład wyprawy, potem plan (bot `index`) albo start ataku na gracza `player`.
func _pick_army(index: int, player: TargetSearch.Target, from_list: bool) -> void:
	if _starting:
		return
	if _bot_waiting:
		# start porzuconej wyprawy jest jeszcze w drodze: jego odpowiedź nie może trafić na nowy plan
		hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")
		return
	_tick()
	var available := recruitment.attack_ids(defense.garrison_ids())
	if available.is_empty():
		hud.message = _no_army_message()
		return
	_pick_bot = index
	_pick_player = player
	_pick_from_list = from_list
	target_picker.visible = false
	bot_picker.visible = false
	var caps := AttackPick.caps(grid, research)
	# wiersz namiotu medyka (#642) dopiero w zamku epoki, w której da się go zrobić
	var with_tents := grid.age() >= UnitTypes.age(UnitTypes.Unit.MEDIC_TENT)
	army_picker.economy = economy
	army_picker.open(recruitment, available, attack_pick.resolve_waves(recruitment, defense.garrison_ids(), caps), caps,
			recruitment.army_of(UnitTypes.Unit.MEDIC_TENT) if with_tents else -1, research.attack_wounded_percent(true, true, grid),
			recruitment.army_of(UnitTypes.Unit.WAGON), RecruitmentConfig.wagon_limit(grid.age()))


## Dalej na Składzie wyprawy: fale (#691) idą do zapisu, a potem plan albo start ataku na gracza. `tent`: z wyprawą
## jedzie namiot medyka (#642). `wagons`: ile jedzie wozów (#1377).
func _on_army_picked(w: Array, tent: bool, wagons: int) -> void:
	_tent = tent
	_wagons = wagons
	attack_pick.choose(w, army_picker.ids)
	_save()
	if _pick_player != null:
		target_picker.visible = true  # odpowiedź startu sprawdza, czy gracz nie wyszedł z Wyprawy
		_on_player_target(_pick_player)
	else:
		_open_attack(_pick_bot)


## Wróć ze Składu wyprawy: z powrotem do ekranu, z którego gracz wybrał cel.
func _on_army_pick_closed() -> void:
	if _pick_from_list:
		bot_picker.visible = true
	else:
		target_picker.visible = true
	hud.message = Lang.t("Wybierz cel ataku")
	queue_redraw()


## Zamek-bot wybrany jako cel Wyprawy (z pamięci, gdy plan pokazuje już ten zamek).
func _bot() -> BotCastle:
	if planner.bot != null and planner.bot.index == attack_target \
			and planner.bot.seed_value == BotRoster.seed_of(attack_target):
		return planner.bot
	return BotRoster.generate(attack_target)


## Wyprawa (karta Strażnicy): najpierw 3 cele (#24), gracze z serwera i zamki-boty. Bez wojska
## ekran się nie otwiera.
func _on_attack_pressed() -> void:
	_open_expedition(null)


## Ekran celów Wyprawy: z `revenge` (Odwet z Historii obron, #41) jego karta zamiast szukania graczy.
func _open_expedition(revenge: TargetSearch.Target) -> void:
	_tick()
	if _starting and _castle_wait.is_waiting():
		# gracz wyszedł z Wyprawy, zanim atak poszedł na serwer: nowe wejście nie zaczyna ataku na stary cel
		_castle_wait.cancel()
		_starting = false
	if _verify.blocks_attack(_now_unix()):
		hud.message = Lang.t(VerifyWait.SKIP_BLOCK_MESSAGE)
		return
	if _attack_army().is_empty():
		hud.message = _no_army_message()
		return
	_selected_id = 0
	hud.hide_card()
	hud.set_building(false)
	_cursor = Rect2i()
	# bez tożsamości zamek nie jest na serwerze (#23), więc gracz i tak nie szuka przeciwników
	var online := net != null and identity != null and net.is_online()
	target_picker.open(bots_beaten, online, grid.age())
	# talon na zwiad (#636) z katalogu reklam, świeży przy każdym wejściu do Wyprawy
	_ads_catalog_due = _ads_visible()
	_maybe_ask_push()
	if revenge != null:
		target_picker.set_players([revenge] as Array[TargetSearch.Target], true)
	elif online and not net.find_targets():
		target_picker.set_players([] as Array[TargetSearch.Target], false)
	_refresh_scout_lines()
	_refresh_targets_button()
	hud.overlay = true
	hud.message = Lang.t("Wybierz cel ataku")
	queue_redraw()


## Ranking (karta Strażnicy, #27): tabela PvP, na start z epoki gracza. Bez tożsamości zamek nie jest na
## serwerze (#23), więc gracza i tak nie ma w rankingu; tabela wymaga sieci.
func _on_ranking_pressed() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	hud.set_building(false)
	_cursor = Rect2i()
	hud.overlay = true
	ranking_panel.open(grid.age(), net != null and identity != null and net.is_online())
	queue_redraw()


## Widok rankingu (rodzaj i epoka) bez tabeli w pamięci: prośba do serwera (wynik w `ranking_loaded`, Sala chwały w `hall_loaded`).
func _on_ranking_table(kind: int, age: int) -> void:
	if net != null and net.load_ranking(kind, age):
		return
	if kind == RankingBoard.Kind.HALL:
		ranking_panel.set_hall(HallOfFame.Board.new(), false)
	else:
		ranking_panel.set_rows(kind, age, [] as Array[RankingBoard.Row], false)


func _on_ranking_message(text: String) -> void:
	if ranking_panel.visible:
		hud.message = text


## Stan zwiadu (#28) pod kartami celów i czy przycisk Zwiad jest czynny, dla wybranego celu.
## Nowe (#313): cena i dostępność przycisku z licznika dnia, złota i stanu sieci.
func _refresh_targets_button() -> void:
	var today := _today()
	var cost := target_refresh.cost(today)
	var online := net != null and identity != null and net.is_online()
	var affordable := target_refresh.can_afford(economy, today)
	if cost != target_picker.refresh_cost or online != target_picker.refresh_online \
			or affordable != target_picker.refresh_affordable:
		target_picker.refresh_cost = cost
		target_picker.refresh_online = online
		target_picker.refresh_affordable = affordable
		target_picker.queue_redraw()


## Nowe (#313): szuka innych celów. Złoto schodzi dopiero po udanym szukaniu (_on_targets_found).
func _on_targets_refresh() -> void:
	_tick()
	_refresh_targets_button()
	if not target_refresh.can_afford(economy, _today()):
		hud.message = Lang.t("Za mało złota na nowe cele")
		return
	if not target_picker.refresh_enabled():
		return
	target_picker.begin_refresh()
	if not net.find_targets():
		target_picker.set_players([] as Array[TargetSearch.Target], false)
		hud.message = Lang.t("Brak gońca: złoto zostaje")
	_refresh_targets_button()


## Wynik szukania celów. Przy płatnym odświeżeniu (#313) udane szukanie pobiera złoto, a nieudane
## (albo złoto, które w międzyczasie zniknęło) zostawia starą listę bez opłaty.
func _on_targets_found(players: Array[TargetSearch.Target], ok: bool, limited: bool) -> void:
	# panel ukryty w trakcie odświeżenia (Kampania, Planuj): odpowiedź przepada bez opłaty
	if target_picker.is_refreshing() and not target_picker.visible:
		target_picker.cancel_refresh()
		return
	if target_picker.is_refreshing():
		_tick()
		var cost := target_refresh.cost(_today())
		if not ok:
			hud.message = Lang.t("Za często: złoto zostaje") if limited else Lang.t("Goniec nie wrócił: złoto zostaje")
		elif target_refresh.pay(economy, _today()):
			hud.message = Lang.t("Nowe cele: -%d złota") % cost
			_save()
		else:
			ok = false
			hud.message = Lang.t("Za mało złota na nowe cele")
	target_picker.set_players(players, ok, limited)
	_refresh_targets_button()


func _refresh_scout_lines() -> void:
	var marks := scout_marks(target_picker.targets, scouting, _now_ms())
	if marks != target_picker.scout_marks:
		target_picker.scout_marks = marks
		target_picker.queue_redraw()
	var t := target_picker.selected_target()
	if t == null:
		target_picker.scout_lines = []
		target_picker.scout_enabled = false
		target_picker.scout_shown = true
		target_picker.queue_redraw()
		return
	var check := scouting.check(grid, research, recruitment, economy)
	var online := net != null and identity != null and net.is_online()
	# talon na zwiad (#636) działa tylko na gracza
	var ad := _ad_catalog.scout_ad() if _ad_catalog != null and _ads_visible() and online and not t.is_bot \
			else AdNet.PvpAd.HIDDEN
	var lines := scout_lines(t, scouting, check, Scouting.available(recruitment), target_picker.scout_duration,
			research.is_done(Scouting.BETTER_TECH), Scouting.building_level(grid), _now_ms(), online, ad == AdNet.PvpAd.ACTIVE)
	var enabled := (t.is_bot or online) and check == Scouting.Result.OK
	var shown := check != Scouting.Result.NO_RESOURCES
	var missing := PackedStringArray() if shown \
			else Hud.missing_tokens(ScoutConfig.cost(Scouting.count_of(Scouting.available(recruitment))), economy.amounts)
	if lines != target_picker.scout_lines or enabled != target_picker.scout_enabled or ad != target_picker.scout_ad \
			or missing != target_picker.scout_missing or shown != target_picker.scout_shown:
		target_picker.scout_shown = shown
		target_picker.scout_lines = lines
		target_picker.scout_enabled = enabled
		target_picker.scout_ad = ad
		target_picker.scout_missing = missing
		target_picker.queue_redraw()


## Dotknięcie wyszarzonego Zwiadu: pasek mówi, czemu zwiad nie rusza.
func _on_scout_blocked() -> void:
	var t := target_picker.selected_target()
	if t == null:
		return
	var online := net != null and identity != null and net.is_online()
	hud.message = scout_blocked_text(t, scouting, scouting.check(grid, research, recruitment, economy), online)


## Komunikat po dotknięciu wyszarzonego Zwiadu na cel `t` (przy braku surowców Zwiadu nie ma).
static func scout_blocked_text(t: TargetSearch.Target, s: Scouting, check: Scouting.Result, online: bool) -> String:
	if not t.is_bot and not online:
		return Lang.t("Zwiad na gracza: wymaga gońca")
	if check == Scouting.Result.BUSY and s.is_busy() and s.mission.target_key != t.key():
		return Lang.t("Zwiadowcy w drodze: %s") % s.mission.target_name
	return Lang.t(Scouting.MESSAGES[check])


## Stan zwiadu na kartach celów (#576): klucz celu → (Scouting.Mark, procent zamku z raportu).
static func scout_marks(targets: Array[TargetSearch.Target], s: Scouting, now_ms: int) -> Dictionary[String, Vector2i]:
	var out: Dictionary[String, Vector2i] = {}
	for t in targets:
		var rep := s.current_report(t.key(), now_ms)
		out[t.key()] = Vector2i(s.mark_for(t.key(), now_ms), rep.percent if rep != null else 0)
	return out


## Dwie linie stanu zwiadu (#28) dla celu `t`: co wiadomo (misja w drodze, raport albo nic) i co
## da zwiad teraz (zwiadowcy, procent zamku i koszt) albo czemu się nie da.
static func scout_lines(t: TargetSearch.Target, s: Scouting, check: Scouting.Result, units: Dictionary[int, int],
		duration: int, s3: bool, level: int, now_ms: int, online: bool = false, voucher: bool = false) -> Array[String]:
	var out: Array[String] = []
	var rep := s.current_report(t.key(), now_ms)
	if s.is_busy() and s.mission.target_key == t.key():
		var left := s.remaining_ms(now_ms)
		out.append(Lang.t("Zwiad w drodze: %s") % Hud.format_time(left) if left > 0 else Lang.t("Zwiad wrócił: czekam na raport"))
	elif rep != null:
		out.append(Scouting.report_text(rep))
	else:
		out.append(Lang.t("Bez zwiadu: zamek zakryje mgła"))
	if not t.is_bot and not online:
		# zwiad na gracza liczy serwer (#28)
		out.append(Lang.t("Zwiad na gracza: wymaga gońca"))
	elif check != Scouting.Result.OK and check != Scouting.Result.NO_RESOURCES:
		# brak surowców pokazuje dalej koszt, a brakujące części picker rysuje na czerwono (scout_missing)
		if s.is_busy() and s.mission.target_key != t.key():
			out.append(Lang.t("Zwiadowcy w drodze: %s") % s.mission.target_name)
		else:
			out.append(Lang.t(Scouting.MESSAGES[check]))
	elif voucher and not t.is_bot:
		# talon z reklamy (#636): koszt schodzi przy wysyłce, a serwer go zwraca (castle_loot_pending)
		var n := Scouting.count_of(units)
		out.append(Lang.t("%d zwiad., %d%%, koszt %s, talon: wróci do skarbca") % [n,
				ScoutConfig.reveal_percent(duration, n, s3, level), Hud.cost_text(ScoutConfig.cost(n))])
	else:
		var n := Scouting.count_of(units)
		out.append(Lang.t("%d zwiad., %d%% zamku, koszt %s") % [n, ScoutConfig.reveal_percent(duration, n, s3, level),
				Hud.cost_text(ScoutConfig.cost(n))])
	return out


## Zwiad (#28) z ekranu celów: zwiadowcy wychodzą z armii, raport czeka w Chacie tropicieli.
func _on_scout_requested(t: TargetSearch.Target, duration: int) -> void:
	_tick()
	if _scout_target != null:
		# zwiad na gracza jest w drodze na serwer: druga misja nadpisałaby pierwszą i zgubiła jej zwiadowców
		hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")
		return
	if not t.is_bot:
		_send_player_scout(t, duration)
		return
	var r := scouting.send(t.key(), t.castle_name, duration, world_seed, _now_ms(), grid, research, recruitment,
			economy)
	if r == Scouting.Result.OK:
		hud.message = Lang.t("Zwiad wyruszył: %s, %s") % [t.castle_name, Hud.format_time(ScoutConfig.duration_ms(duration))]
		_save()
	else:
		hud.message = Lang.t(Scouting.MESSAGES[r])
	_refresh_scout_lines()


## Zwiad na gracza (#28): te same warunki co lokalnie, a wynik losuje i trzyma serwer. Serwer
## sprawdza Chatę, S1 i zwiadowców z zamku na serwerze, więc zwiad czeka na jego zapis (CastleWait).
func _send_player_scout(t: TargetSearch.Target, duration: int) -> void:
	var check := scouting.check(grid, research, recruitment, economy)
	if check != Scouting.Result.OK:
		hud.message = Lang.t(Scouting.MESSAGES[check])
		return
	if net == null or identity == null or not net.is_online():
		hud.message = ScoutNet.error_message(SupabaseClient.NETWORK_ERROR)
		return
	if net.is_scout_pending():
		hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")
		return
	_scout_target = t
	_scout_duration = duration
	hud.message = Lang.t("Wysyłam zwiad: %s") % t.castle_name
	_save()
	_scout_wait.start(net, Time.get_ticks_msec(), _request_player_scout)


func _request_player_scout() -> void:
	if not net.send_scout(_scout_target.player_id, _scout_duration):
		_scout_target = null
		hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")


func _on_scout_sent(send: Dictionary, error: String) -> void:
	var t := _scout_target
	_scout_target = null
	if t == null:
		return
	if not error.is_empty():
		hud.message = ScoutNet.error_message(error)
		return
	_tick()
	scouting.start_remote(str(send["id"]), t.key(), t.castle_name, _scout_duration,
			send["units"] as Dictionary[int, int], int(send["remaining_s"]) * 1000, _now_ms(), recruitment, economy)
	scouting.mission.revenge_of = t.revenge_of
	scouting.mission.ruler = t.ruler
	hud.message = Lang.t("Zwiad wyruszył: %s, %s") % [t.castle_name, Hud.format_time(int(send["remaining_s"]) * 1000)]
	if bool(send.get("voucher", false)):
		# talon zużyty (#636): koszt wraca z najbliższym zapisem zamku (castle_loot_pending)
		hud.message = Lang.t("Zwiad z talonem: koszt wróci do skarbca")
		_ad_reward_due = true
		if _ad_catalog != null:
			_ad_catalog.use_voucher()
	_save()
	_refresh_scout_lines()


## Zaległy wynik ataku na gracza (#99) idzie na serwer, gdy nic innego nie trwa: bez bitwy, planu
## ataku na gracza, wysyłanego wyniku i wyprawy w drodze. Okno wyniku pokaże odpowiedź serwera.
func _resume_finish() -> void:
	if _pending.is_empty() or _finish_result != null or _player != null or _attacking or _pve_sending \
			or not _pve.is_idle() or net == null or not net.is_online() or net.is_attack_pending():
		return
	if _pending.bot:
		# #425: zaległy wynik wyprawy na zamek-bota idzie drogą rankingu PvE, bez okna wyniku
		_pve_resumed = true
		_pve_send(_pve.resume(_pending.body))
		return
	var r := _pending.result()
	if r == null:
		_pending = PendingFinish.new()
		PendingFinish.clear()
		return
	_finish_result = r
	_finish_body = _pending.body
	_finish_fallen = _pending.fallen
	_finish_healed = _pending.healed
	_finish_tent = _pending.tent
	_finish_wagons = _pending.wagons
	_finish_general = -1
	_finish_tries = 0
	_finish_resumed = true
	_send_finish()


func _poll_resume_finish() -> void:
	if _pending.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0
	if t < _resume_poll_s:
		return
	_resume_poll_s = t + RESUME_POLL_S
	_resume_finish()


## Misja na gracza skończona: co SCOUT_POLL_S pytamy serwer o raport.
func _poll_scout_reports(now_ms: int) -> void:
	if not scouting.remote_due(now_ms) or net == null or not net.is_online() or net.is_scout_pending():
		return
	var t := Time.get_ticks_msec() / 1000.0
	if t < _scout_poll_s:
		return
	_scout_poll_s = t + SCOUT_POLL_S
	net.load_scout_reports()


func _on_scout_reports(rows: Array[Dictionary], ok: bool) -> void:
	if not ok:
		return
	var rep := scouting.apply_reports(rows, recruitment, _now_ms())
	if rep != null:
		hud.message = Scouting.report_text(rep)
		_save()
		if _selected_id != 0:
			_refresh_card()
		if target_picker.visible:
			_refresh_scout_lines()


## Kampania (ekran 3 celów): pełna lista zamków-botów, 20 na epokę (#26, #230).
func _open_bot_list() -> void:
	target_picker.visible = false
	bot_picker.open(bots_beaten, attack_target, grid.age())
	var wait := BotRoster.wait_text(bots_beaten, grid.age())
	hud.message = wait if not wait.is_empty() \
			else Lang.t("Zdobyte: %d z %d zamków") % [mini(bots_beaten, BotRoster.COUNT), BotRoster.COUNT]
	queue_redraw()


## Wróć z listy botów: z powrotem do 3 celów.
func _on_bot_list_closed() -> void:
	target_picker.visible = true
	hud.message = Lang.t("Wybierz cel ataku")
	queue_redraw()


## Karta gracza (#240): serwer zaczyna atak (`start_attack`) i oddaje kopię zamku i obrony gracza,
## a plan otwiera się dopiero z tą kopią. Do odpowiedzi ekran celów zostaje, a armia jest nietknięta.
## Start kończy ochronę nowego gracza (#1124), więc chroniony gracz najpierw to potwierdza (`accepted`).
func _on_player_target(target: TargetSearch.Target, accepted: bool = false) -> void:
	if _starting:
		return
	var army := _attack_army()
	if army.is_empty():
		hud.message = _no_army_message()
		return
	if net == null or not net.is_online():
		hud.message = AttackStart.error_message(SupabaseClient.NETWORK_ERROR)
		return
	if _pending.blocks_start(true):
		# nowy start porzuciłby atak z zaległym wynikiem (review #283)
		_resume_finish()
		hud.message = Lang.t(PendingFinish.WAIT_MESSAGE)
		return
	if net.is_attack_pending():
		hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")
		return
	if not accepted and NewcomerNet.warns(_newcomer_left):
		attack_warning.open(_newcomer_left)
		return
	_starting = true
	_player_army = army
	_player_ids = _attack_ids()
	hud.message = Lang.t("Łączę z zamkiem: %s") % target.castle_name
	# serwer sprawdza armię z kopii zamku na serwerze: najpierw zapis z tą armią (#23)
	_save()
	_castle_wait.start(net, Time.get_ticks_msec(), _send_player_start.bind(target, _attack_front(), _attack_sizes()))


## Zamek z armią ataku jest na serwerze: start ataku na gracza. Gracz, który w tym czasie wyszedł z Wyprawy,
## nie zaczyna ataku.
func _send_player_start(target: TargetSearch.Target, front: int, sizes: Array[int]) -> void:
	if not target_picker.visible:
		_starting = false
	elif not net.start_attack(target.player_id, _player_army, front, target.revenge_of, sizes, _tent, _wagons):
		_starting = false
		hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")
	else:
		_start_target = target


func _on_player_attack_started(start: Dictionary, error: String) -> void:
	if _bot_late:
		_bot_late = false  # spóźniona odpowiedź startu wyprawy: bitwa poszła już bez serwera (#413)
		# serwer i tak rozstrzygnie atak z zatwierdzonym planem (ADR 0018), więc czekamy na jego wynik (#457)
		if _verify.add_late_bot(start, error, _now_unix(), _late_tent, _late_wagons):
			_keep_verify()
		return
	if _pve.state == PveReport.State.STARTING:
		if error == AttackStart.BOT_LOCKED:
			_apply_server_bots(int(start.get("bots_beaten", -1)))
		_pve_send(_pve.on_started(start, error))
		if _pve.failed():
			_release_pve_unlock(true)  # start odrzucony już po bitwie: kampania jak bez serwera
		if _bot_waiting and AttackStart.stops_bot_battle(error):
			_on_bot_refused(error)
		elif _bot_waiting:
			_on_bot_started(start)
		return
	_starting = false
	if error.is_empty():
		_write_protection_seen("")  # atak na gracza kończy ochronę, a gracz wie to z ostrzeżenia
	if not target_picker.visible:
		# gracz wyszedł z Wyprawy przed odpowiedzią: atak na serwerze wygaśnie sam, ale cel i tak
		# wróci dopiero po dobie, więc gracz ma o tym wiedzieć
		if error.is_empty() and not _attacking and battle_view == null:
			hud.message = Lang.t(ABANDONED_MESSAGE)
		return
	if not error.is_empty():
		hud.message = AttackStart.error_message(error)
		if AttackStart.target_gone(error):
			target_picker.mark_gone(_start_target)
		return
	var pc := PlayerCastle.from_start(start, _player_army, _now_s(), grid.age())
	if pc == null:
		hud.message = Lang.t("Zamek gracza jest nieczytelny. Wybierz inny cel")
		return
	pc.target.grid.ruler = Rulers.innate_id(_start_target.ruler if _start_target != null else "")  # styl budynków odkrytych zwiadem (#1215)
	_open_target(pc.target, pc)
	hud.message = Lang.t("Zamek gracza: zaplanuj atak w %d min") % PlayerCastle.PLAN_LIMIT_MIN


## Planuj: ekran planu na wybranym zamku-bocie.
func _open_attack(index: int) -> void:
	var changed := index != attack_target or _player != null
	attack_target = index
	if changed:
		AttackPlanner.new_target(attack_plan)
	_open_target(_bot(), null)


## Ekran planu na zamku `bot` (zamek-bot albo kopia zamku gracza `player`). Zmiana celu czyści plan
## (AttackPlanner.new_target). Przy graczu plan dotyczy armii wysłanej w `start_attack`, przy bocie armii z tej chwili.
func _open_target(bot: BotCastle, player: PlayerCastle) -> void:
	if player != null:
		AttackPlanner.new_target(attack_plan)
	_player = player
	_open_sides(bot, player)
	if player == null:
		_bot_army = _attack_army()
		_bot_ids = _attack_ids()
		_bot_front = _attack_front()
		_bot_sizes = _attack_sizes()
	var army := player.army if player != null else _bot_army
	bot_picker.visible = false
	target_picker.visible = false
	var intel := _scout_intel(bot, player, army)
	# przy graczu fale z serwera, a bez nich (starszy serwer) cała armia walczy od razu
	var waves := player.wave_list() if player != null else AttackPlan.wave_list(army.size(), _bot_front, _bot_sizes)
	var shown := _target_showcase(player)
	planner.open(bot, attack_plan, army, waves, grid.age(), intel, shown.banner_league(), shown.pennant_league,
			shown.castle_flag)
	# #576: plan i okno wyniku mówią wprost, czy na ten cel był zwiad
	var rep := scouting.report_for(_target_key(bot, player))
	if rep != null and rep.unseen:
		rep.unseen = false  # atak na ten cel to decyzja: oko przy portrecie gaśnie
		_save()
	if rep != null and rep.is_stale(_now_ms()):
		rep = null  # dane starsze niż doba: plan jest we mgle, więc napis mówi „Bez zwiadu”
	attack_panel.scout_note = Scouting.plan_short(intel, rep)
	_attack_scout_note = Scouting.result_note(intel, rep)
	attack_panel.wagons = _wagons
	attack_panel.generals = generals
	attack_panel.commander = defense.commander
	generals.set_attack(generals.attack_kind, defense.commander)
	attack_panel.visible = true
	hud.overlay = true
	_fit_camera()
	camera.look_at_world(Vector2(bot.grid.buildings[bot.objective].get_center() * TerrainMap.CELL))
	# skład wybrał gracz na ekranie Skład wyprawy (#653, ADR 0063); pasek mówi, ilu zostaje w domu
	var all := recruitment.attack_squads(defense.garrison_ids()).size()
	if all <= army.size():
		hud.message = Lang.t(AttackPlanner.HINT)
	else:
		hud.message = Lang.t("W ataku %d z %d oddziałów") % [army.size(), all]
	queue_redraw()


## Klucz celu ataku w raportach zwiadu (jak TargetSearch.Target.key).
static func _target_key(bot: BotCastle, player: PlayerCastle) -> String:
	return "gracz:" + player.defender_id if player != null else "bot:%d" % bot.index


## Strony startu ataku na nowym celu: fale 1 i 3 zaczynają z drogi u dołu mapy, a wybór obu stron (ADR 0232, #834) jest
## tylko na zamku gracza, na stronach odsłoniętych udanym zwiadem. Drugi start spoza listy znika.
func _open_sides(bot: BotCastle, player: PlayerCastle) -> void:
	attack_plan.side = -1
	bot.spawn = AttackSide.start_cell(bot.grid.terrain, -1)
	attack_panel.scouted = player.scouted_sides() if player != null else ([] as Array[int])
	attack_panel.on_bot = player == null
	attack_panel.fit_sides()


## Bitwa na zamku-bocie `bot` z armią `army`, przed planem i badaniami.
func _bot_battle(bot: BotCastle, army: Array) -> Battle:
	return Battle.create_squads(bot.grid, bot.objective, army, bot.defenders, bot.spawn,
			BotBattle.local_seed(bot, attack_target), bot.orders)


## Co plan ataku widzi z zamku-celu (#28): fragment z raportu zwiadu na ten cel, z miejscami załogi
## z początku bitwy (te same, z których ruszy bitwa), patrolami i pułapkami obrońcy. Bez raportu
## z danymi: cały zamek we mgle (#355).
func _scout_intel(bot: BotCastle, player: PlayerCastle, army: Array) -> ScoutIntel:
	if player != null:
		# zamek gracza (#28): odsłonięte przez zwiad podaje serwer w `start_attack`
		return player.intel
	var rep := scouting.report_for("bot:%d" % bot.index)
	if rep == null or not rep.has_intel():
		return ScoutIntel.new()
	var area := ScoutIntel.region_of(ScoutIntel.castle_rect(bot.grid), rep.percent, rep.region_seed)
	return ScoutIntel.build(area, ScoutIntel.defender_posts(_bot_battle(bot, army)), null)


func _on_plan_changed(message: String) -> void:
	planner.settle()
	hud.message = message
	planner.queue_redraw()
	_save()


## Koniec ataku na gracza (Wróć albo po bitwie): plan na jego zamek nie przechodzi na następny cel (L20).
func _leave_player() -> void:
	_player = null
	AttackPlanner.new_target(attack_plan)


## Wróć z ekranu planu. Przy graczu (#240) atak na serwerze jest już zaczęty: klient go porzuca
## (nowy start albo 10 minut zwalnia cel), a gracz dowiaduje się, że ten cel wróci dopiero po dobie
## (serwer liczy start jako atak na ten zamek, `target_recent`).
func _on_attack_back() -> void:
	var abandoned := _player != null
	if abandoned:
		_leave_player()
	_close_attack()
	if abandoned:
		hud.message = Lang.t(ABANDONED_MESSAGE)


## Wróć: koniec planowania, widok własnego zamku. Plan zostaje zapisany.
func _close_attack() -> void:
	if _bot_waiting and _castle_wait.is_waiting():
		# wyprawa na bota nie poszła jeszcze na serwer: wyjście z planu ją porzuca
		_castle_wait.cancel()
		_bot_waiting = false
	planner.visible = false
	attack_panel.visible = false
	hud.overlay = false
	hud.message = Lang.t(DEFAULT_MESSAGE)
	camera.look_at_world(Vector2(grid.buildings[grid.manor_id()].get_center() * TerrainMap.CELL))
	_save()
	queue_redraw()


## Czy trwająca bitwa toczy się na mapie celu (AttackPlanner): atak albo powtórka obrony (#29) na kopii
## zamku z chwili ataku. Fala PvE idzie na własnym zamku.
func _on_target_map() -> bool:
	return _attacking or _replaying


## Stan zniszczeń z bitwy: przy Wyprawie i powtórce rysuje go mapa celu (AttackPlanner), w obronie własny zamek.
func _on_battle_states(states: Dictionary) -> void:
	if _on_target_map():
		planner.states = states
		planner.queue_redraw()
	else:
		planner.states = {}
		battle_states = states
		queue_redraw()


## Atakuj: bitwa na zamku-celu według planu. Ekran planu chowa się, a mapa celu zostaje.
func _on_attack_launched() -> void:
	# idzie armia, dla której powstał plan: kto wyszkolił się podczas planowania, zostaje w domu
	var army := _player.army if _player != null else _bot_army
	var problem := attack_plan.problem(army.size(), grid.age(), research, AttackPlan.units_of(army), planner.waves)
	if army.is_empty():
		problem = _no_army_message()
	if problem.is_empty():
		problem = player_attack_problem(_player, recruitment, _player_ids, _now_s()) if _player != null \
				else army_problem(recruitment, _bot_ids, army)
	if not problem.is_empty():
		hud.message = problem
		return
	if _player != null and not _player.is_launched():
		# pełne ukrycie obrony (#28): kopie zamku i obrony dopiero po zatwierdzeniu planu
		if _launching:
			return
		# plan idzie na serwer (#29): bitwa i powtórka u obrońcy liczą się z planu, który serwer zapisze
		if net == null or not net.launch_attack(_player.attack_id, attack_plan, generals.attack_kind):
			hud.message = AttackStart.error_message(SupabaseClient.NETWORK_ERROR)
			return
		_launching = true
		hud.message = Lang.t("Goniec wiezie plan do kancelarii")
		return
	if _player == null and _pending.blocks_start(net != null and net.is_online()):
		# start wyprawy na serwerze porzuciłby atak z zaległym wynikiem (review #283)
		_resume_finish()
		hud.message = Lang.t(PendingFinish.WAIT_MESSAGE)
		return
	if _player == null and _bot_waiting:
		return  # bitwa z botem czeka już na start na serwerze (#413)
	_battle_ids = _player_ids if _player != null else _bot_ids
	_battle_army = army
	if _player != null:
		# seed bitwy, obrona, plan i badania z serwera (#240, #29): ta sama bitwa co powtórka u obrońcy
		_keep_interrupted(_player.attack_id, false, -1)
		_begin_battle(_player.create_battle())
		return
	if _pve_ready():
		_bot_waiting = true
		hud.message = Lang.t(PveReport.CONNECTING_MESSAGE)
		_save()  # serwer sprawdza armię z kopii zamku (#23)
		_castle_wait.start(net, Time.get_ticks_msec(), _send_bot_start.bind(planner.bot))
		return
	_begin_battle(_local_bot_battle(planner.bot, army))


## Zamek z armią ataku jest na serwerze: start wyprawy na zamek-bota `bot`. Gracz, który w tym czasie wyszedł
## z planu, bitwy nie dostaje.
func _send_bot_start(bot: BotCastle) -> void:
	if not attack_panel.visible or battle_view != null or planner.bot != bot:
		_bot_waiting = false
		return
	if _pve_begin(_battle_army):
		# #413: seed bitwy, plan, badania, generał i perk z serwera; worker policzy tę samą bitwę
		_bot_start_serial += 1
		get_tree().create_timer(PveReport.START_WAIT_S).timeout.connect(
				_on_bot_start_timeout.bind(_bot_start_serial))
		return
	_bot_waiting = false
	_begin_battle(_local_bot_battle(bot, _battle_army))


## Bitwa z botem bez serwera (brak sieci, odmowa albo brak odpowiedzi): plan i badania z telefonu, lokalny seed.
func _local_bot_battle(bot: BotCastle, army: Array) -> Battle:
	return BotBattle.create(bot, army, BotBattle.local_seed(bot, attack_target),
			AttackPlan.from_dict(attack_plan.to_dict()), research, generals.attack_general(), grid.ruler_perk,
			grid.doctrine, _attack_waves(army), grid.ruler, _bot_sizes)


## Odpowiedź startu wyprawy (#413): bitwa z danych serwera, a gdy start nie przeszedł, bez serwera. Gracz,
## który w tym czasie wyszedł z planu, bitwy nie dostaje (atak na serwerze wygaśnie sam).
func _on_bot_started(start: Dictionary) -> void:
	_bot_waiting = false
	if not attack_panel.visible or battle_view != null:
		_pve.reset()
		return
	var b: Battle = null
	if not _pve.is_idle():
		b = BotBattle.from_start(planner.bot, _battle_army, start)
		if b == null:
			_pve.give_up()  # odpowiedź bez danych bitwy: wynik i tak nie przejdzie weryfikacji
		else:
			_keep_interrupted(_pve.attack_id, true, _pve.bot_idx)
	if b == null:
		b = _local_bot_battle(planner.bot, _battle_army)
	_begin_battle(b)


## Serwer odmówił startu wyprawy (AttackStart.stops_bot_battle): bitwy nie ma, a pasek podaje powód. Gdy postęp
## z serwera cofnął cel, otwiera się plan na właściwym zamku; inaczej plan zostaje i można spróbować później.
func _on_bot_refused(error: String) -> void:
	_bot_waiting = false
	if attack_panel.visible and battle_view == null and planner.bot.index != attack_target:
		_open_attack(attack_target)
	if error == AttackStart.TENT_NOT_OWNED:
		_tent = false  # namiot zajęty przez poprzedni atak: następne Atakuj idzie bez niego
	elif error == AttackStart.WAGONS_NOT_OWNED:
		_wagons = 0  # tak samo wozy (#1377)
		attack_panel.wagons = 0
		attack_panel.queue_redraw()
	hud.message = AttackStart.error_message(error)


## Start na serwerze nie odpowiedział w PveReport.START_WAIT_S (#413): bitwa rusza bez serwera, a spóźnioną
## odpowiedź pomijamy (`_bot_late`).
func _on_bot_start_timeout(serial: int) -> void:
	if not _bot_waiting or serial != _bot_start_serial:
		return
	_bot_late = true
	_late_tent = _tent
	_late_wagons = _wagons
	_pve.give_up()
	_on_bot_started({})


## Bitwa na mapie celu: ekran planu się chowa, a mapa celu zostaje. Raport zwiadu na ten cel jest zużyty.
func _begin_battle(b: Battle) -> void:
	var army := _battle_army
	scouting.use_report(_target_key(planner.bot, _player))
	_attacking = true
	_shout = BattleShout.new()
	attack_panel.visible = false
	planner.show_plan = false
	planner.queue_redraw()
	hud.overlay = false
	_quick = false
	battle_view = BattleView.new()
	battle_view.battle = b
	if _tent:
		battle_view.show_tent(planner.bot.spawn, planner.bot.grid.terrain.size)
	battle_view.states_changed.connect(_on_battle_states)
	add_child(battle_view)
	hud.battle = true
	hud.battle_general = Hud.general_kind_of(b, Battle.Side.ATTACKER)  # generał ataku gracza (#597)
	hud.speed_label = speed_label(battle_view.speed)
	hud.message = Lang.t("Atak: %d oddziały ruszają") % army.size() if army.size() > 1 else Lang.t("Atak: oddział rusza")
	_save()


## Odpowiedź `launch_attack` (#28): pełna kopia zamku i obrony celu, potem bitwa z planu.
func _on_player_launched(launch: Dictionary, error: String) -> void:
	_launching = false
	if _player == null or not planner.visible:
		return
	if not error.is_empty():
		hud.message = AttackStart.error_message(error)
		return
	if not _player.apply_launch(launch):
		hud.message = Lang.t("Zamek gracza jest nieczytelny. Wybierz inny cel")
		return
	planner.reveal(_player.target)
	_on_attack_launched()


## Czemu atak z planu nie może ruszyć, albo pusty tekst: oddziały `ids` muszą dalej mieć skład `army` z planu
## (wyszkoleni później nie przeszkadzają).
static func army_problem(recruitment: Recruitment, ids: Array[int], army: Array) -> String:
	return "" if recruitment.still_has(ids, army) else Lang.t("Armia się zmieniła: wybierz cel jeszcze raz")


## To samo dla ataku na gracza: armia ze `start_attack` (serwer liczy ocalałych względem niej), a plan nie może trwać
## dłużej niż PlayerCastle.PLAN_LIMIT_S.
static func player_attack_problem(player: PlayerCastle, recruitment: Recruitment, ids: Array[int], now_s: int) -> String:
	var problem := army_problem(recruitment, ids, player.army)
	if not problem.is_empty():
		return problem
	if not player.can_launch(now_s):
		return Lang.t("Plan trwał za długo: wybierz cel jeszcze raz")
	return ""


## Doświadczenie generała ataku po bitwie `b` (#31): tylko gdy w niej był (ten z serwera przy graczu).
## Bot daje PD tylko do pierwszego awansu, PvP zawsze (`pvp`).
func _general_xp(b: Battle, pvp: bool) -> void:
	var g: Generals.General = b.generals.get(Battle.Side.ATTACKER, null)
	if g != null:
		generals.add_battle_xp(g.kind, b.winner == Battle.Winner.ATTACKER, pvp)


## Dopisek do komunikatu po bitwie: doświadczenie generała (#31).
static func xp_note(xp: int) -> String:
	return " " + Lang.t("· Generał +%d PD") % xp


## Koniec ataku: polegli znikają z armii, a pierwsze zdobycie zamku odblokowuje kolejny, mocniejszy
## (#26). Zamek wraca do pełnego stanu, więc można go atakować znowu.
## Wynik (#99): gwiazdki, procent zniszczeń i łup trafiają do okna wyniku. Łupu jest najwyżej tyle,
## ile uniosą ocaleli (capacity, #25). Do magazynu łup wchodzi tylko z serwera (#282): po przyjęciu wyniku
## czeka w zamku na serwerze i przychodzi w odpowiedzi na najbliższy zapis (`loot_applied`), więc wyprawa
## bez sieci nic nie daje.
func _finish_attack(b: Battle) -> void:
	if _player != null:
		_finish_player_attack(b)
		return
	sync_loader.finish_battle()
	var army := _battle_army  # skład z chwili startu bitwy, przed stratami
	var alive := b.survivors(Battle.Side.ATTACKER)
	var won := b.winner == Battle.Winner.ATTACKER
	var fallen := _apply_losses(_pve.state == PveReport.State.STARTED and _pve.server_losses, _pve.attack_id, alive, won)
	var result := BattleResult.of(b)
	result.compute_loot(attack_target, BotRoster.is_beaten(attack_target, bots_beaten), grid.doctrine, grid.ruler_perk)
	# łup unoszą ocaleli (#25), bez rezerw, które nie weszły (#691), i wozy wyprawy (#1377)
	result.limit_to_capacity(BattleResult.carry_capacity(army, b.carriers(Battle.Side.ATTACKER))
			+ BattleResult.wagon_capacity(_wagons))
	# łup dolicza dopiero serwer (#282): okno pokazuje łup, który czeka na przyjęcie wyniku
	var online := _battle_online()  # nie `_pve` w toku: to może być ponawiany wynik poprzedniej wyprawy (L17)
	var got := PveReport.shown_loot(result.loot, online)
	var pve_id := _pve.attack_id
	_pve_send(_pve.finish(result, alive, _quick))  # ranking PvE (#242): punkty doda serwer
	if _verify.settle(pve_id):
		_keep_verify()  # #431: wynik czeka w PendingFinish, wpis przerwany już niepotrzebny
	_general_xp(b, false)
	var first := won and attack_target == bots_beaten and bots_beaten < BotRoster.COUNT
	# #417 (ADR 0023): wyprawa przez serwer odblokowuje zamek dopiero po jego odpowiedzi (w enforce po weryfikacji)
	var hold := first and online
	var unlock := ""
	if hold:
		unlock = Lang.t(VerifyWait.BOT_PENDING_NOTE)
		_pve_unlock = attack_target
	elif first:
		unlock = _unlock_line(bots_beaten + 1)
	elif _pve.failed():
		unlock = Lang.t(PveReport.FAILED_MESSAGE)  # serwer odrzucił start wyprawy
	elif not online:
		unlock = Lang.t(PveReport.OFFLINE_MESSAGE)
	if first and not hold:
		_unlock_bot(bots_beaten)
	_fit_attack_target()  # licznik z serwera mógł zejść w trakcie bitwy (#386)
	battle_view.queue_free()
	battle_view = null
	_on_battle_states({})  # po bitwie zamek znów jest cały
	hud.battle = false
	hud.battle_general = -1
	_attacking = false
	_close_attack()
	# wynik jest w oknie, więc pasek komunikatu go nie powtarza (review #194)
	hud.message = ""
	hud.overlay = true
	SoundFx.notify()
	result_panel.show_result(result, got, fallen, unlock, _attack_scout_note, _healed,
			Hud.general_kind_of(b, Battle.Side.ATTACKER), _tent, _wagons)
	_tent = false
	_wagons = 0
	_save()


## Linia odblokowania w oknie wyniku, gdy zdobytych jest już `beaten` zamków.
static func _unlock_line(beaten: int) -> String:
	return Lang.t("Wszystkie zamki zdobyte!") if beaten >= BotRoster.COUNT else BotPicker.unlock_text(beaten)


## Pierwsza wygrana z zamkiem `bot` (#26): odblokowuje kolejny, a następna Wyprawa idzie od razu na nowy zamek.
## Nic nie robi, gdy postęp kampanii jest już inny (np. wyrównany z serwera, #386).
func _unlock_bot(bot: int) -> void:
	if bot != bots_beaten or bots_beaten >= BotRoster.COUNT:
		return
	bots_beaten += 1
	if bots_beaten < BotRoster.COUNT:
		attack_target = bots_beaten
		AttackPlanner.new_target(attack_plan)


## Odblokowanie wstrzymane do odpowiedzi serwera (#417) wchodzi teraz (`apply`) albo przepada; linia w oknie
## wyniku pokazuje, co z niego wyszło (`line`, gdy okno jeszcze jest otwarte).
func _release_pve_unlock(apply: bool, line: String = "") -> void:
	if _pve_unlock < 0:
		return
	var bot := _pve_unlock
	_pve_unlock = -1
	if apply:
		_unlock_bot(bot)
		if line.is_empty():
			line = _unlock_line(bots_beaten)
	if result_panel.visible and result_panel.unlock_text == Lang.t(VerifyWait.BOT_PENDING_NOTE):
		result_panel.unlock_text = line
		result_panel.queue_redraw()
	_save()


## Straty po bitwie (#164): przy `server_losses` (#427, ADR 0019) polegli czekają na rozliczenie z serwera.
## Ranni wracają do oddziałów przed stratami (#108, ADR 0058), więc w `held` czekają polegli po leczeniu, tak jak
## policzy serwer; ilu ludzi wróciło, zostaje w `_healed`. `alive` (ocalali z bitwy) idzie do serwera bez zmian.
## Namiot medyka (#642) po wygranej (`won`) leczy więcej rannych i wraca, a po przegranej przepada.
## Wozy (#1377) po przegranej przepadają wszystkie.
## Zwraca, ilu ludzi poległo (#862), do komunikatów i okna wyniku.
func _apply_losses(server: bool, attack_id: String, alive: Array[int], won: bool) -> int:
	var ids := Recruitment.distinct(_battle_ids)
	var left := recruitment.left_by_squad(_battle_ids, _battle_army, alive)
	var back := recruitment.with_wounded(ids, left, research.attack_wounded_percent(_tent, won, grid))
	_healed = recruitment.men_returned(ids, left, back)
	var fallen := recruitment.men_lost(ids, back)
	if server and not attack_id.is_empty():
		recruitment.apply_losses_held(attack_id, ids, back, _now_ms())
	else:
		recruitment.apply_losses(ids, back)
	if _tent and not won:
		recruitment.lose_tent(server, attack_id, _now_ms())
	if _wagons > 0 and not won:
		recruitment.lose_wagons(_wagons, server, attack_id, _now_ms())
	return fallen


## Udany zapis zamku (#427, CastleSync.army_from_rows): rozliczenie poległych, a potem zapomnienie tych, którzy czekają
## dłużej niż doba (serwer już ich nie odejmie, ADR 0161). Zapis gry tylko po zmianie, bo pusty zapis puszcza kolejny.
func _on_army_applied(applied: Array) -> void:
	if not applied.is_empty():
		recruitment.settle_losses(applied)
	if recruitment.expire_held(_now_ms()) or not applied.is_empty():
		_save()


## Koniec ataku na gracza (#240): straty jak zwykle, a łup trafia do magazynu dopiero z odpowiedzi
## `finish_attack` (serwer sprawdza limity). Do tego czasu okno wyniku czeka na serwer.
func _finish_player_attack(b: Battle) -> void:
	var alive := b.survivors(Battle.Side.ATTACKER)
	_finish_result = _player.result_of(b, _wagons)
	_finish_body = _player.finish_request(b, _finish_result, _quick)
	_finish_fallen = _apply_losses(_player.server_losses, _player.attack_id, alive, _finish_result.won)
	_finish_healed = _healed
	_finish_tent = _tent
	_finish_wagons = _wagons
	_finish_general = Hud.general_kind_of(b, Battle.Side.ATTACKER)
	_finish_tries = 0
	_finish_resumed = false
	# wynik czeka w pliku, dopóki serwer nie odpowie: zamknięcie gry go nie gubi (#99)
	_pending.body = _finish_body
	_pending.fallen = _finish_fallen
	_pending.healed = _finish_healed
	_pending.tent = _finish_tent
	_pending.wagons = _finish_wagons
	var err := _pending.write()
	if err != OK:
		push_warning("Nie udało się zapisać wyniku ataku: %s" % error_string(err))
	_tent = false
	_wagons = 0
	if _verify.settle(_player.attack_id):
		_keep_verify()  # #431: po zapisie wyniku, więc zgaszona tu gra go nie zgubi (_ready)
	_general_xp(b, true)
	battle_view.queue_free()
	battle_view = null
	_on_battle_states({})
	hud.battle = false
	hud.battle_general = -1
	_attacking = false
	_close_attack()
	_leave_player()
	hud.overlay = true
	_save()
	sync_loader.await_reply()  # pominięta bitwa: pojedynek stoi do odpowiedzi serwera
	_send_finish()


func _send_finish() -> void:
	_finish_tries += 1
	if net != null and net.finish_attack(_finish_body):
		hud.message = Lang.t("Wysyłam wynik ataku...")
		return
	_on_player_attack_finished({}, SupabaseClient.NETWORK_ERROR)


## Odpowiedź `finish_attack`: łup z serwera do magazynu i okno wyniku. Błąd sieci ponawia to samo
## żądanie (serwer zwraca zapisany wynik). Po RETRIES próbach bez sieci wynik zostaje w pliku
## i wraca na serwer później (#99, `_resume_finish`); odrzucony wynik jest bez łupu i znika.
func _on_player_attack_finished(finish: Dictionary, error: String) -> void:
	if _pve_sending:
		_on_pve_finished(error, finish)
		return
	if _finish_result == null:
		return
	if error == SupabaseClient.NETWORK_ERROR and _finish_tries < AttackFinish.RETRIES:
		hud.message = Lang.t("Goniec zawrócił, ślę wynik ponownie...")
		get_tree().create_timer(AttackFinish.RETRY_S).timeout.connect(_send_finish)
		return
	if battle_view == null:  # spóźniona odpowiedź o starym ataku nie odsłania liczonej właśnie bitwy
		sync_loader.finish_battle()
	var r := _finish_result
	var body := _finish_body
	var resumed := _finish_resumed
	_finish_result = null
	_finish_body = {}
	_finish_resumed = false
	# update_required (#336): wynik czeka w pliku jak przy braku sieci i wróci na serwer po aktualizacji
	if error == SupabaseClient.NETWORK_ERROR or error == ClientVersion.UPDATE_REQUIRED_ERROR:
		_resume_poll_s = Time.get_ticks_msec() / 1000.0 + RESUME_POLL_S
		if resumed:
			hud.message = ""  # zaległy wynik nadal czeka; okno pokazało się już po bitwie
			return
	else:
		_pending = PendingFinish.new()
		PendingFinish.clear()
	var got: Array[int] = []
	var note := Lang.t("Goniec dowiózł wynik ataku") if resumed else ""
	var status := str(finish.get("status", ""))
	if error.is_empty() and status == AttackFinish.VERIFYING:
		# #417 (ADR 0023): wynik czeka na weryfikację; okno pokazuje łup z telefonu jako oczekujący, a złoto
		# generałów i potwierdzenie przyjdą z wyniku serwera (_on_verify_finished)
		_verify.add(body, false, -1, _finish_fallen, _now_unix(), _finish_healed, _finish_tent, _finish_wagons)
		_keep_verify()
		got = PveReport.shown_loot(r.loot, true)
		note = Lang.t(VerifyWait.PENDING_NOTE)
	elif error.is_empty() and status == AttackFinish.FAILED:
		r.loot.fill(0)
		got = PveReport.shown_loot(r.loot, false)
		note = Lang.t(VerifyWait.LOST_MESSAGE)
	elif error.is_empty():
		var loot := finish["loot"] as Array[int]
		r.loot = loot
		# łup jest już w zamku na serwerze (#274): telefon dolicza go z odpowiedzi na najbliższy zapis
		# (`loot_applied`), więc tu go nie dodaje; okno pokazuje łup przyjęty przez serwer
		got = loot.duplicate()
		generals.add_pvp_gold(loot[EconomyConfig.Res.GOLD])  # złoto z PvP na wyższe poziomy generałów (#31)
	else:
		r.loot.fill(0)
		got.resize(EconomyConfig.count())
		got.fill(0)
		note = AttackFinish.error_note(error)
	hud.message = ""
	hud.overlay = true
	SoundFx.notify()
	result_panel.show_result(r, got, _finish_fallen, note, _attack_scout_note, _finish_healed, _finish_general,
			_finish_tent, _finish_wagons)
	result_panel.attack_id = str(body.get("attack_id", ""))
	_save()
	if error.is_empty() and status == AttackFinish.FINISHED:
		net.refresh_captives()
		net.flush()  # zapis od razu: odpowiedź serwera przynosi łup (#274)


# --- Wynik w weryfikacji (#417, ADR 0023) -----------------------------------------------------------

## Atak z planem zatwierdzonym na serwerze tuż przed bitwą (#431, ADR 0018): gdy gra zgaśnie w trakcie bitwy,
## odpytanie o sam status powie, jak atak rozstrzygnął serwer.
func _keep_interrupted(attack_id: String, bot: bool, bot_idx: int) -> void:
	_verify.add_interrupted(attack_id, bot, bot_idx, _now_unix(), _tent, _wagons)
	_keep_verify()


## Lista ataków w weryfikacji do pliku (pusta lista kasuje plik); błąd zapisu tylko ostrzega.
func _keep_verify() -> void:
	if _verify.entries.is_empty():
		VerifyWait.clear()
		return
	var err := _verify.write()
	if err != OK:
		push_warning("Nie udało się zapisać ataków w weryfikacji: %s" % error_string(err))


## Czy kanał ataków i ekran są wolne na odpytanie o wynik: bez bitwy, planu ataku, startu, wysyłanego
## wyniku, zaległego wyniku i fali w drodze, przy zamkniętej Wyprawie (start wyprawy nie trafi na zajęty kanał).
func _attack_quiet() -> bool:
	if battle_view != null or _attacking or _player != null or _starting or _launching or _bot_waiting:
		return false
	if _finish_result != null or not _pending.is_empty() or _pve_sending or not _pve.is_idle():
		return false
	if _wave_sending or not _wave.is_idle():
		return false
	if attack_panel != null and attack_panel.visible:
		return false
	return not (target_picker != null and target_picker.visible) and not (bot_picker != null and bot_picker.visible) \
			and not (army_picker != null and army_picker.visible)


## Odpytanie o wynik weryfikacji (#417): najstarszy atak, którego próba wypada, idzie tym samym
## `finish_attack` (serwer jest idempotentny), po jednym naraz i tylko przy wolnym kanale ataków.
func _poll_verify() -> void:
	if _verify.entries.is_empty() or not _verify_id.is_empty():
		return
	var now := _now_unix()
	if _verify.prune(now):
		_keep_verify()  # po dobie wpis znika bez komunikatu
	if net == null or not net.is_online() or net.is_attack_pending() or not _attack_quiet():
		return
	var e := _verify.due(now)
	if e == null or (e.skipped_unix > 0 and hud.overlay):
		return  # okno wyniku pominiętej bitwy czeka, aż gracz zamknie to, co ma otwarte
	if net.finish_attack(e.body):
		_verify_id = e.attack_id()


## Odpowiedź `finish_attack`: odpytanie o wynik weryfikacji idzie osobno, reszta jak dotąd.
func _on_attack_finished(finish: Dictionary, error: String) -> void:
	if not _verify_id.is_empty():
		_on_verify_finished(finish, error)
		return
	if not _skip_id.is_empty():
		_on_skip_answer(finish, error)
		return
	if str(finish.get("status", "")) == AttackFinish.ABANDONED:
		# #431: abandoned zwraca tylko pytanie o sam status; wysłany wynik dostałby 410 attack_expired
		finish = {}
		error = "attack_expired"
	_on_player_attack_finished(finish, error)


## Odpowiedź na odpytanie: wynik serwera (zgodny albo poprawiony), weryfikacja bez wyniku, odmowa albo
## dalsze czekanie (verifying, brak sieci: kolejna próba według VerifyWait.next_delay).
func _on_verify_finished(finish: Dictionary, error: String) -> void:
	var e := _verify.find(_verify_id)
	_verify_id = ""
	if e != null:
		_settle_verify(e, finish, error)


func _settle_verify(e: VerifyWait.Entry, finish: Dictionary, error: String) -> void:
	var outcome := VerifyWait.outcome(e, finish, error)
	if e.skipped_unix > 0 and outcome != VerifyWait.Outcome.WAIT:
		sync_loader.finish_battle()
		hud.message = ""
	match outcome:
		VerifyWait.Outcome.WAIT:
			_verify.retry_later(e, _now_unix())
		VerifyWait.Outcome.LOST:
			_verify.remove(e.attack_id())
			hud.message = Lang.t(VerifyWait.SKIP_LOST_MESSAGE if e.skipped_unix > 0 else VerifyWait.LOST_MESSAGE)
		VerifyWait.Outcome.DROPPED:
			_verify.remove(e.attack_id())
			if not e.interrupted:
				hud.message = AttackFinish.error_note(error)  # przerwana bitwa nie wysłała wyniku do odrzucenia
		VerifyWait.Outcome.ABANDONED:
			_verify.remove(e.attack_id())
			hud.message = Lang.t(VerifyWait.ABANDONED_MESSAGE)
		VerifyWait.Outcome.RESOLVED:
			_verify.remove(e.attack_id())
			_verify_resolved(e, finish)
		VerifyWait.Outcome.CONFIRMED:
			_verify.remove(e.attack_id())
			_verify_confirmed(e, finish, false)
		VerifyWait.Outcome.CORRECTED:
			_verify.remove(e.attack_id())
			_verify_confirmed(e, finish, true)
	_keep_verify()


## Przerwaną bitwę rozstrzygnął serwer (#431): okno wyniku z wynikiem i łupem z serwera, gdy nic innego nie jest
## otwarte (inaczej sam komunikat); odblokowanie bota i złoto PvP jak po weryfikacji. Pominięta bitwa (ADR 0251) ma
## w oknie też poległych, rannych i generała, a on dostaje PD.
func _verify_resolved(e: VerifyWait.Entry, finish: Dictionary) -> void:
	var server := finish.get("result") as BattleResult
	if server == null:
		return  # starsza Edge Function bez wyniku: nie ma czego pokazać, łup i tak przyjdzie z zapisu zamku
	var loot := finish["loot"] as Array[int]
	var message := VerifyWait.confirmed_message(e, server.won, bots_beaten)
	var known := not e.army.is_empty()
	var note := "" if known else Lang.t(VerifyWait.RESOLVED_NOTE)
	if VerifyWait.unlocks(e, server.won, bots_beaten):
		_unlock_bot(e.bot_idx)
		if known:
			note = _unlock_line(bots_beaten)
	if not e.bot:
		generals.add_pvp_gold(loot[EconomyConfig.Res.GOLD])  # złoto z PvP na wyższe poziomy generałów (#31)
	if e.general >= 0:
		generals.add_battle_xp(e.general, server.won, not e.bot)
	if not hud.overlay and not result_panel.visible:
		server.loot = loot.duplicate()
		hud.message = ""
		hud.overlay = true
		SoundFx.notify()
		var lost := Recruitment.losses_of(e.ids, e.army, finish.get("survivors", [] as Array[int]) as Array[int],
				research.attack_wounded_percent(e.tent, server.won, grid))
		result_panel.show_result(server, loot.duplicate(), lost.x, note, _attack_scout_note if known else "", lost.y,
				e.general, e.tent, e.wagons)
		if not e.bot:
			result_panel.attack_id = e.attack_id()
	else:
		hud.message = message
	if not e.bot:
		net.refresh_captives()
	_save()
	net.flush()  # zapis od razu: odpowiedź na niego przynosi łup (#274)


## Wynik serwera po weryfikacji: złoto PvP dla generałów, odblokowanie bota według wyniku serwera i komunikat.
## Inny wynik niż na telefonie otwiera okno wyniku jeszcze raz z wynikiem i łupem z serwera (gdy nic innego
## nie jest otwarte; inaczej sam komunikat). Łup do magazynu i tak przychodzi z zapisu zamku (`loot_applied`).
func _verify_confirmed(e: VerifyWait.Entry, finish: Dictionary, corrected: bool) -> void:
	var loot := finish["loot"] as Array[int]
	var server := finish.get("result") as BattleResult
	if server == null:
		server = e.claimed()
	var message := VerifyWait.confirmed_message(e, server.won, bots_beaten)
	if VerifyWait.unlocks(e, server.won, bots_beaten):
		_unlock_bot(e.bot_idx)
	if not e.bot:
		generals.add_pvp_gold(loot[EconomyConfig.Res.GOLD])  # złoto z PvP na wyższe poziomy generałów (#31)
	if corrected and not hud.overlay and not result_panel.visible:
		server.loot = loot.duplicate()
		hud.message = ""
		hud.overlay = true
		SoundFx.notify()
		result_panel.show_result(server, loot.duplicate(), e.fallen, Lang.t(VerifyWait.CORRECTED_NOTE), "", e.healed, -1,
				e.tent, e.wagons)
		if not e.bot:
			result_panel.attack_id = e.attack_id()
	else:
		hud.message = Lang.t(VerifyWait.CORRECTED_NOTE) if corrected else message
	if not e.bot:
		net.refresh_captives()
	_save()
	net.flush()  # zapis od razu: odpowiedź na niego przynosi łup (#274)


# --- Ranking PvE (#242) -----------------------------------------------------------------------------

## Czy wyprawa na zamek-bota może teraz zacząć się na serwerze.
func _pve_ready() -> bool:
	if not _pve.is_idle() or _pve_sending or _finish_result != null or not _pending.is_empty():
		return false
	_pve.clear()  # nowa wyprawa: bez znacznika porażki poprzedniej
	return net != null and identity != null and net.is_online()


## Start bitwy z zamkiem-botem: gdy gra jest połączona, ten sam atak zaczyna się na serwerze
## (`start_attack` z `bot_idx`), żeby wynik mógł dać punkty PvE. Bez sieci bitwa idzie jak dotąd.
## Wynik ataku na gracza czekający na serwer albo poprzednia wyprawa w drodze mają pierwszeństwo.
## True: start poszedł i bitwa czeka na odpowiedź (#413).
func _pve_begin(army: Array) -> bool:
	if _pve_ready() and net.start_bot_attack(attack_target, army, attack_plan, generals.attack_kind, _bot_front,
			_bot_sizes, _tent, _wagons):
		_pve.begin(attack_target, army)
		return true
	return false


## Postęp kampanii z serwera (#386, ADR 0015): serwer odrzucił zamek-bota, bo zna mniej zdobytych zamków
## (np. wygranych bez sieci). Gra przyjmuje jego licznik. Cel zmienia się dopiero po bitwie, bo w trakcie
## wynik liczy się jeszcze dla zamku, z którym gracz walczy. `beaten` < 0: odpowiedź bez postępu.
func _apply_server_bots(beaten: int) -> void:
	if beaten < 0:
		return
	bots_beaten = mini(beaten, BotRoster.COUNT)
	if battle_view == null:
		_fit_attack_target()
	_save()


## Cel Wyprawy poza postępem kampanii wraca na najwyższy odblokowany zamek (z czystym planem).
func _fit_attack_target() -> void:
	var target := BotRoster.unlocked_target(attack_target, bots_beaten)
	if target == attack_target:
		return
	attack_target = target
	AttackPlanner.new_target(attack_plan)


## Wysyła wynik wyprawy (pusta treść: nie ma czego wysyłać albo czekamy na start). Treść czeka w pliku
## do odpowiedzi serwera (#425, PendingFinish), więc zamknięcie gry albo brak sieci jej nie gubi.
func _pve_send(body: Dictionary) -> void:
	if body.is_empty():
		return
	_keep_pve_result(body)
	if net != null and net.finish_attack(body):
		_pve_sending = true
		return
	_on_pve_finished(SupabaseClient.NETWORK_ERROR)


## Wynik wyprawy w pliku zaległego wyniku (#425): po zamknięciu gry albo bez sieci wróci na serwer.
func _keep_pve_result(body: Dictionary) -> void:
	# numer zamku z bieżącej wyprawy albo z pliku (ponowienie zaległego wyniku), #417
	var idx := _pve.bot_idx if _pve.bot_idx >= 0 else (_pending.bot_idx if _pending.bot else -1)
	# ponowienie tego samego wyniku trzyma swój namiot medyka (#642) i wozy (#1377); `_tent` i `_wagons` mogą już
	# dotyczyć następnej wyprawy
	var again: bool = _pending.bot and _pending.body.get("attack_id") == body.get("attack_id")
	var with_tent := _pending.tent if again else _tent
	var with_wagons := _pending.wagons if again else _wagons
	_pending = PendingFinish.new()
	_pending.body = body.duplicate(true)
	_pending.tent = with_tent
	_pending.wagons = with_wagons
	_pending.bot = true
	_pending.bot_idx = idx
	var err := _pending.write()
	if err != OK:
		push_warning("Nie udało się zapisać wyniku wyprawy: %s" % error_string(err))


## Odpowiedź `finish_attack` na wynik wyprawy: przyjęty łup czeka w zamku na serwerze (#282), więc zapis
## idzie od razu, a łup przychodzi w odpowiedzi na niego (`loot_applied`, _on_loot_applied). Błąd sieci
## ponawia tę samą treść, a odrzucony wynik pokazuje komunikat (bez łupu).
func _on_pve_finished(error: String, finish: Dictionary = {}) -> void:
	_pve_sending = false
	var bot := _pve.bot_idx if _pve.bot_idx >= 0 else (_pending.bot_idx if _pending.bot else -1)
	if _pve.on_finished(error):
		get_tree().create_timer(AttackFinish.RETRY_S).timeout.connect(
				func() -> void: _pve_send(_pve.retry_body()))
		return
	var resumed := _pve_resumed
	_pve_resumed = false
	# #425: bez sieci (albo przed aktualizacją gry) wynik zostaje w pliku i wróci na serwer później
	if error == SupabaseClient.NETWORK_ERROR or error == ClientVersion.UPDATE_REQUIRED_ERROR:
		_resume_poll_s = Time.get_ticks_msec() / 1000.0 + RESUME_POLL_S
		hud.message = Lang.t(PveReport.QUEUED_MESSAGE)
		_release_pve_unlock(true)  # wynik poza serwerem na razie: kampania jak bez sieci (#386 wyrówna)
		return
	var body := _pending.body if _pending.bot else {}
	var with_tent := _pending.bot and _pending.tent
	var with_wagons := _pending.wagons if _pending.bot else 0
	if _pending.bot:
		_pending = PendingFinish.new()
		PendingFinish.clear()
	var status := str(finish.get("status", ""))
	if error.is_empty() and status == AttackFinish.VERIFYING:
		# #417 (ADR 0023): bot odblokuje się dopiero po potwierdzeniu serwera (_on_verify_finished)
		if not body.is_empty():
			_verify.add(body, true, bot if bot >= 0 else _pve_unlock, 0, _now_unix(), 0, with_tent, with_wagons)
			_keep_verify()
		_pve_unlock = -1
		return
	if error.is_empty() and status == AttackFinish.FAILED:
		_release_pve_unlock(false, Lang.t(VerifyWait.LOST_MESSAGE))
		hud.message = Lang.t(VerifyWait.LOST_MESSAGE)
		return
	var won := true
	if error.is_empty() and finish.get("result") is BattleResult:
		won = (finish["result"] as BattleResult).won
	elif not error.is_empty() and resumed:
		var claimed := DefenseLog.parse_result(body.get("result"))
		won = claimed != null and claimed.won  # odrzucony: kampania jak bez serwera, z wyniku telefonu
	var held := _pve_unlock >= 0
	_release_pve_unlock(won)
	if resumed and not held:
		# #417: wygrana wstrzymana przed zamknięciem gry (numer zamku z pliku); ta sama reguła co VerifyWait,
		# więc zamek już odblokowany drugi raz nic nie daje
		var message := VerifyWait.bot_message(bot, won, bots_beaten)
		if VerifyWait.unlocks_bot(bot, won, bots_beaten):
			_unlock_bot(bot)
			_save()
			if error.is_empty():
				hud.message = message
				resumed = false  # komunikat kapitulacji zamiast „Wynik wyprawy dotarł na serwer”
	if resumed and error.is_empty():
		hud.message = Lang.t(PveReport.RESUMED_MESSAGE)
	if _pve.failed():
		hud.message = Lang.t(PveReport.FAILED_MESSAGE)
		return
	if error.is_empty() and net != null:
		_save()
		net.flush()


## Utrzymanie machin (#535, ADR 0146): serwer odjął `charged` złota przy zapisie zamku i podał nieopłacone machiny,
## które do opłacenia następnej doby nie idą do ataku.
## Zapis tylko po zmianie, bo każdy zapis wraca z tą odpowiedzią.
func _on_siege_synced(unpaid: Dictionary, charged: int) -> void:
	if charged <= 0 and unpaid == recruitment.siege_unpaid:
		return
	recruitment.siege_unpaid = unpaid
	if charged > 0:
		_tick()
		var delta: Array[int] = [0, 0, 0, 0]
		delta[EconomyConfig.Res.GOLD] = -charged
		economy.apply_delta(delta)
		hud.message = Lang.t(SIEGE_UPKEEP_TEXT) % charged
	_save()


## Zaopatrzenie armii (#1376, ADR 0243): serwer odjął nadwyżki `taken` w tym zapisie i podał, ile premii zostało.
## Zapis tylko po zmianie, bo każdy zapis wraca z tą odpowiedzią.
func _on_supply_synced(taken: Dictionary, left_ms: int) -> void:
	var until := _now_ms() + left_ms if left_ms > 0 else 0
	if taken.is_empty() and absi(until - recruitment.supplied_until_ms) < SUPPLY_JITTER_MS:
		return
	if not taken.is_empty():
		_tick()
		goods.consume(taken)
		var sum := 0
		for n: int in taken.values():
			sum += n
		hud.message = Lang.t(SUPPLY_BONUS_TEXT if left_ms > 0 else SUPPLY_TEXT) % sum
	recruitment.supplied_until_ms = until
	_save()


## Opłać na Składzie wyprawy (#1327, ADR 0227): prośba idzie z zapisem zamku, a kwotę liczy i odejmuje serwer.
func _on_siege_pay() -> void:
	if net == null or not net.pay_siege():
		hud.message = Lang.t(SIEGE_PAY_OFFLINE)
		return
	army_picker.paying = true
	hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")
	_tick()
	_save()
	net.flush()
	army_picker.queue_redraw()


## Odpowiedź na opłatę machin: stan i złoto zmienił już `_on_siege_synced`.
func _on_siege_pay_done(sent: bool) -> void:
	army_picker.paying = false
	if not sent:
		hud.message = Lang.t(SIEGE_PAY_FAILED)
	elif recruitment.siege_unpaid.is_empty():
		hud.message = Lang.t(SIEGE_PAID_TEXT)
	else:
		hud.message = Lang.t(SIEGE_PAY_REFUSED)
	army_picker.queue_redraw()


## Serwer scalił łup z zapasami (#274, #282): łup z własnego ataku (na gracza albo zamek-bota), nagroda
## za falę PvE (#288) albo strata po najeździe na zamek.
func _on_loot_applied(delta: Array[int]) -> void:
	_tick()
	var got := economy.apply_delta(delta)
	var text := loot_message(got)
	if is_purchase_gold(got, _purchase_gold) and text.begins_with(Lang.t(LOOT_PREFIX)):
		text = Lang.t(PURCHASE_PREFIX) + text.substr(Lang.t(LOOT_PREFIX).length())
	elif _wave_reward_due and text.begins_with(Lang.t(LOOT_PREFIX)):
		text = Lang.t(WAVE_REWARD_PREFIX) + text.substr(Lang.t(LOOT_PREFIX).length())
	elif _shop_reward_due and text.begins_with(Lang.t(LOOT_PREFIX)):
		text = Lang.t(SHOP_REWARD_PREFIX) + text.substr(Lang.t(LOOT_PREFIX).length())
	elif _mail_reward_due and text.begins_with(Lang.t(LOOT_PREFIX)):
		text = Lang.t(MAIL_REWARD_PREFIX) + text.substr(Lang.t(LOOT_PREFIX).length())
	elif _tax_reward_due and text.begins_with(Lang.t(LOOT_PREFIX)):
		text = Lang.t(TaxNet.CLAIMED_PREFIX) + text.substr(Lang.t(LOOT_PREFIX).length())
	elif _gift_reward_due and text.begins_with(Lang.t(LOOT_PREFIX)):
		text = Lang.t(GIFT_REWARD_PREFIX) + text.substr(Lang.t(LOOT_PREFIX).length())
	elif _ad_reward_due and text.begins_with(Lang.t(LOOT_PREFIX)):
		text = Lang.t(AD_REWARD_PREFIX) + text.substr(Lang.t(LOOT_PREFIX).length())
	elif _general_paid_due and text.begins_with(Lang.t(LOSS_PREFIX)):
		text = Lang.t(GENERAL_PAID_PREFIX) + text.substr(Lang.t(LOSS_PREFIX).length())
	elif _cosmetic_paid_due and text.begins_with(Lang.t(LOSS_PREFIX)):
		text = Lang.t(COSMETIC_PAID_PREFIX) + text.substr(Lang.t(LOSS_PREFIX).length())
	elif _first_trim_due and text.begins_with(Lang.t(LOSS_PREFIX)):
		text = Lang.t(FIRST_TRIM_PREFIX) + text.substr(Lang.t(LOSS_PREFIX).length())
	elif _merchant_due and not text.is_empty():
		text = Lang.t(MERCHANT_PREFIX) + text.substr(text.find(": ") + 2)
	_merchant_due = false
	_purchase_gold = 0
	_wave_reward_due = false
	_shop_reward_due = false
	_ad_reward_due = false
	_mail_reward_due = false
	_general_paid_due = false
	_cosmetic_paid_due = false
	_first_trim_due = false
	_tax_reward_due = false
	_gift_reward_due = false
	if not text.is_empty():
		hud.message = text
	_save()


## Towary z nagrody fali po samouczku (#843, ADR 0104), które serwer dopisał przy zapisie zamku: do zbrojowni
## (nadmiar ponad pojemność przepada) i dopisek do komunikatu.
func _on_goods_applied(delta: Dictionary) -> void:
	_tick()
	var got := 0
	for good: int in delta:
		got += goods.add(good, int(delta[good]))
	if got > 0:
		hud.message = goods_note(hud.message)
	_save()


## Dopisek o towarach do komunikatu o nagrodzie, np. „Nagroda za falę: +800 Dr, +towary”.
static func goods_note(message: String) -> String:
	if message.is_empty():
		return Lang.t(GOODS_REWARD_NOTE)
	return message + ", " + Lang.t(GOODS_REWARD_NOTE)


## Komunikat o łupie z serwera („Łup z ataku: +50 Dr +20 Ka”, „Straty z najazdu: -50 Dr”) albo pusty.
## Łup i strata scalone w jednym zapisie (gracz złupił i został złupiony przed synchronizacją) dają
## neutralne „Zmiana zapasów: +50 Dr -40 Ka” (review #278).
static func loot_message(got: Array[int]) -> String:
	var parts: Array[String] = []
	var lost := false
	var gained := false
	for res in got.size():
		if got[res] != 0:
			parts.append("%+d %s" % [got[res], EconomyConfig.SHORT_NAMES[res]])
			lost = lost or got[res] < 0
			gained = gained or got[res] > 0
	if parts.is_empty():
		return ""
	var prefix := Lang.t("Zmiana zapasów:") + " " if lost and gained else (Lang.t(LOSS_PREFIX) if lost else Lang.t(LOOT_PREFIX))
	return prefix + " ".join(parts)


# --- Fale PvE na serwerze (#288) ---------------------------------------------------------------------

## Start fali: gdy gra jest połączona, ta sama fala zaczyna się na serwerze (`pve_wave`), żeby wygrana
## mogła dać nagrodę. Bez sieci (albo gdy kanał ataków jest zajęty) fala idzie bez serwera i bez nagrody.
## Wynik poprzedniej fali w drodze albo czekający na ponowienie ma pierwszeństwo (review #290): wtedy nowa
## fala idzie bez serwera, a zgłoszenia poprzedniej nie kasujemy.
func _wave_begin(wave: int) -> void:
	_wave_is_current = false
	if _wave_sending or not _wave.is_idle():
		return
	_wave.clear()
	_wave_started_ms = -1
	_wave_limited = false
	if not _wave_can_go_online():
		return
	if net.start_wave(wave):
		_wave.begin(wave)
		_wave_is_current = true


## Czy trwająca fala idzie przez serwer, więc może dać nagrodę.
func _wave_online() -> bool:
	return _wave_is_current and _wave.online()


## Czy fala może teraz zacząć się na serwerze (i dać nagrodę): gra połączona, a kanał fal wolny.
func _wave_can_go_online() -> bool:
	return not _wave_sending and _wave.is_idle() and net != null and identity != null and net.is_online()


## Najkrócej tyle po przyjęciu startu fali serwer przyjmuje wygraną: WAVE_MIN_S = 5 s (`wave_too_fast`, #288)
## z zapasem na drogę żądania; fala po samouczku PveWaves.ENDLESS_MIN_S (ADR 0104).
const WAVE_MIN_MS := 5500
const ENDLESS_WAVE_MIN_MS := PveWaves.ENDLESS_MIN_S * 1000 + 500


## Ile jeszcze ms wygrana fali `wave` czeka na wysłanie, żeby serwer jej nie odrzucił (`wave_too_fast`): szybka
## fala (#260) najwcześniej WAVE_MIN_MS po przyjęciu startu (`started_ms`; -1, gdy nieznany), fala po samouczku
## ENDLESS_WAVE_MIN_MS (także zwykła, przy tempie ×4). Zwykła fala samouczka i przegrana idą od razu.
static func wave_wait_ms(body: Dictionary, wave: int, started_ms: int, now_ms: int) -> int:
	if started_ms < 0 or not bool(body.get("won", false)):
		return 0
	if not PveWaves.is_tutorial(wave):
		return maxi(0, started_ms + ENDLESS_WAVE_MIN_MS - now_ms)
	if not bool(body.get("quick", false)):
		return 0
	return maxi(0, started_ms + WAVE_MIN_MS - now_ms)


## Odpowiedź na start fali; wynik, który już czekał, idzie od razu.
func _on_wave_started(start: Dictionary, error: String) -> void:
	_wave_started_ms = Time.get_ticks_msec() if error.is_empty() else -1
	_wave_limited = error == WAVE_DAILY_LIMIT_ERROR
	if _wave_limited and net != null:
		net.refresh_wave_rewards()
	_wave_send(_wave.on_started(start, error))
	if _wave.failed() and _battle_wave < 0:
		hud.message = Lang.t(WAVE_FAILED_MESSAGE)  # fala już się skończyła z obiecaną nagrodą
		if _wave_limited:
			hud.message = _wave_limited_message


## Wysyła wynik fali (pusta treść: nie ma czego wysyłać albo czekamy na start).
func _wave_send(body: Dictionary) -> void:
	if body.is_empty():
		return
	var wait_ms := wave_wait_ms(body, _wave.wave, _wave_started_ms, Time.get_ticks_msec())
	if wait_ms > 0:
		# szybka fala (#260) albo fala po samouczku: wynik czeka, aż serwer przyjmie wygraną (wave_too_fast)
		get_tree().create_timer(wait_ms / 1000.0).timeout.connect(func() -> void: _wave_send(body))
		return
	if net != null and net.finish_wave(body):
		_wave_sending = true
		return
	_on_wave_finished([] as Array[int], -1, SupabaseClient.NETWORK_ERROR)


## Odpowiedź na wynik fali: przyjęta nagroda czeka w zamku na serwerze, więc zapis idzie od razu, a nagroda
## przychodzi w odpowiedzi na niego (`loot_applied`). Błąd sieci ponawia tę samą treść, a odrzucony wynik
## pokazuje komunikat (bez nagrody). Towary z nagrody fali po samouczku przychodzą tak samo (`goods_applied`), a licznik
## serwera (`reward_wave`) przesuwa kolejną nagradzaną falę (ADR 0104).
func _on_wave_finished(reward: Array[int], reward_wave: int, error: String) -> void:
	_wave_sending = false
	if _wave.on_finished(error):
		get_tree().create_timer(AttackFinish.RETRY_S).timeout.connect(
				func() -> void: _wave_send(_wave.retry_body()))
		return
	if _wave.failed():
		hud.message = Lang.t(WAVE_FAILED_MESSAGE)
		return
	if error.is_empty() and reward_wave >= 0:
		pve_reward_wave = clampi(reward_wave + 1, PveWaves.COUNT, PveWaves.MAX_WAVE)
	if error.is_empty() and net != null:
		net.refresh_wave_rewards()
		_wave_reward_due = reward.any(func(v: int) -> bool: return v > 0)
		_save()
		net.flush()


## Serwer odrzucił stan zamku spoza limitów surowców (#274) albo z ostrokołem u wikinga (#1213, `viking_wall`): zamek
## wraca z serwera.
func _on_castle_rejected(viking_wall: bool) -> void:
	hud.message = Lang.t("Wiking nie ma ostrokołu: zamek wraca") if viking_wall \
			else Lang.t("Kancelaria odrzuciła wieści o zamku")
	if not net.is_castle_refused():
		return
	# na serwerze nie ma żadnego zamku do przywrócenia (LEKCJE, L8): gracz dowiaduje się, czemu dary i ataki stoją
	login_reward_panel.set_refused(true)
	_refused_notice_due = true


## Okienko o odrzuconym zamku czeka, aż gracz zobaczy mapę: bez bitwy, panelu, ekranu tytułowego i innego okienka.
func _pump_refused_notice() -> void:
	if not _refused_notice_due or not _can_show_notice() or info_popup.visible or is_instance_valid(_title_layer):
		return
	_refused_notice_due = false
	info_popup.open(Lang.t(CASTLE_REFUSED_TITLE), PackedStringArray(CASTLE_REFUSED_LINES.map(Lang.t)))


## Okienko o końcu ochrony nowego gracza (#1185) czeka jak okienko o odrzuconym zamku. Profil zapomina o ochronie dopiero
## po jego pokazaniu, więc gra zamknięta wcześniej powie o tym przy następnym starcie.
func _pump_protection_notice() -> void:
	if not _protection_notice_due or not _can_show_notice() or info_popup.visible or is_instance_valid(_title_layer):
		return
	_protection_notice_due = false
	_write_protection_seen("")
	info_popup.open(Lang.t(NewcomerNet.ENDED_TITLE), PackedStringArray(NewcomerNet.ENDED_LINES.map(Lang.t)))


# --- Ustawienia obrony (#19) -------------------------------------------------------------------------

## Obrona: własny zamek w trybie edycji, z posterunkami załogi. Bez wojska tryb się nie otwiera.
func _on_defence_pressed() -> void:
	_tick()
	var army := recruitment.defense_squads()
	if army.is_empty():
		hud.message = Lang.t(NO_DEFENDERS) if not recruitment.battle_squads().is_empty() else _no_army_message()
		return
	if grid.keep_id() == 0:
		hud.message = Lang.t(KEEP_NO_ROOM)
		return
	_selected_id = 0
	hud.hide_card()
	hud.set_building(false)
	_cursor = Rect2i()
	defense.prune(recruitment)
	defense_panel.generals = generals
	defense_panel.recruitment = recruitment
	defense_panel.open(defense, army, recruitment.defense_ids(), grid, grid.age())
	hud.overlay = true
	_fit_camera()
	camera.look_at_world(Vector2(DefensePlan.keep_center(grid) * TerrainMap.CELL))
	hud.message = Lang.t(DefensePanel.HINT)
	queue_redraw()


func _on_defence_changed(message: String) -> void:
	hud.message = message
	queue_redraw()
	_save()


## Historia (#29, #328) z ustawień obrony: lista ostatnich obron z serwera. Bez sieci lista pokazuje błąd.
func _on_replays_pressed() -> void:
	_history_from_notice = false
	_open_history()


## Historia z okienka o nowych atakach: bez ustawień obrony (gracz nie musi mieć armii).
func _on_notice_history() -> void:
	_history_from_notice = true
	_open_history()


func _open_history() -> void:
	defense_panel.visible = false
	_selected_id = 0
	hud.hide_card()
	_save()
	replay_panel.open()
	hud.overlay = true
	hud.message = Lang.t("Wybierz obronę do obejrzenia")
	if net == null or not net.is_online():
		replay_panel.show_reports([] as Array[DefenseLog.Report], false)
		return
	if not _defense_history.is_empty():
		replay_panel.show_reports(_defense_history, true)
		_mark_defenses_seen()
	# trwające żądanie (np. ze startu gry) też odpowie w _on_defense_reports
	if not net.load_defense_reports() and not net.is_reports_pending():
		replay_panel.show_reports(_defense_history, not _defense_history.is_empty())


## Historia z serwera: przy otwartej liście ją odświeża i oznacza jako obejrzaną, a w innym razie
## sprawdza nowe ataki od ostatniego obejrzenia (kropka nad Obroną i okienko, raz na nową obronę).
func _on_defense_reports(reports: Array[DefenseLog.Report], ok: bool) -> void:
	if not ok:
		if replay_panel.visible and _defense_history.is_empty():
			replay_panel.show_reports(reports, false)
		return
	_defense_history = reports
	if replay_panel.visible:
		replay_panel.show_reports(reports, true)
		_mark_defenses_seen()
		return
	var fresh := DefenseLog.new_since(reports, PlayerProfile.read_seen_defense(PlayerProfile.PATH))
	hud.defence_alert = not fresh.is_empty()
	var newest := DefenseLog.newest_s(fresh)
	if newest > _noticed_s and _can_show_notice():
		_noticed_s = newest
		defense_notice.open(DefenseNotice.text(fresh) + (xp_note(_defense_xp_gain) if _defense_xp_gain > 0 else ""))
		_defense_xp_gain = 0
		SoundFx.notify()
		hud.overlay = true
	hud.queue_redraw()


## Okienko nie przykrywa bitwy, onboardingu ani innego otwartego ekranu; wtedy zostaje sama kropka.
func _can_show_notice() -> bool:
	return not hud.overlay and not hud.battle and battle_view == null \
			and (onboarding == null or not onboarding.visible)


## Gracz zobaczył historię: znacznik w profilu przesuwa się na najnowszą obronę, kropka gaśnie.
func _mark_defenses_seen() -> void:
	var newest := DefenseLog.newest_s(_defense_history)
	if newest > PlayerProfile.read_seen_defense(PlayerProfile.PATH):
		var err := PlayerProfile.write_seen_defense(PlayerProfile.PATH, newest)
		if err != OK:
			push_warning("Nie udało się zapisać obejrzanych obron: %s" % error_string(err))
	_noticed_s = maxi(_noticed_s, newest)
	hud.defence_alert = false
	hud.queue_redraw()


## Wróć z historii: do ustawień obrony, a gdy otworzyło ją okienko, z powrotem do zamku.
func _on_replays_closed() -> void:
	_replay_loading = false
	_on_overlay_closed()
	if not _history_from_notice:
		_on_defence_pressed()
	_history_from_notice = false


## Odwet (#41) z Historii obron: najpierw karta napastnika z serwera (warunki Odwetu sprawdza serwer).
func _on_revenge_requested(attack_id: String) -> void:
	if _replay_loading or battle_view != null:
		return
	if _attack_army().is_empty():
		hud.message = _no_army_message()
		return
	if net == null or identity == null or not net.is_online():
		hud.message = AttackStart.error_message(SupabaseClient.NETWORK_ERROR)
		return
	if not net.find_revenge(attack_id):
		hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")
		return
	hud.message = Lang.t("Szukam napastnika...")


## Karta Odwetu z serwera: Historia obron ustępuje ekranowi celów z kartą napastnika.
func _on_revenge_found(target: TargetSearch.Target, error: String) -> void:
	if not replay_panel.visible or battle_view != null:
		return  # gracz zamknął historię przed odpowiedzią
	if target == null:
		hud.message = AttackStart.error_message(error)
		return
	if _attack_army().is_empty():
		hud.message = _no_army_message()  # bez wojska Wyprawa się nie otworzy, więc historia zostaje
		return
	replay_panel.visible = false
	_replay_loading = false
	_history_from_notice = false
	_open_expedition(target)
	if target_picker.visible:
		hud.message = Lang.t("Odwet: zaplanuj atak na %s") % target.castle_name


func _on_replay_requested(attack_id: String) -> void:
	if _replay_loading or battle_view != null:
		return
	if net == null or not net.load_replay(attack_id):
		hud.message = Lang.t("Goniec w drodze, poczekaj chwilę")
		return
	_replay_loading = true
	hud.message = Lang.t("Wczytuję powtórkę...")


## Dane powtórki z serwera: bitwa liczy się od nowa na kopii zamku z chwili ataku, na mapie celu
## (jak przy Wyprawie), bez sterowania; gracz zmienia tylko tempo (x1, x2, x4).
func _on_replay_loaded(data: Dictionary, error: String) -> void:
	if not _replay_loading:
		return
	_replay_loading = false
	if not replay_panel.visible or battle_view != null:
		return
	if not error.is_empty():
		hud.message = AttackReplay.error_message(error)
		return
	var r := BattleReplay.from_response(data)
	if r == null:
		hud.message = Lang.t("Powtórka jest nieczytelna")
		return
	_replay = r
	_replaying = true
	replay_panel.visible = false
	planner.open(r.target(), AttackPlan.new(), r.castle.army, [], grid.age(), ScoutIntel.new(), _banner_league(),
			_pennant_league(), _castle_flag())
	planner.show_plan = false
	camera.look_at_world(Vector2(r.target().grid.buildings[r.target().objective].get_center() * TerrainMap.CELL))
	_quick = false
	battle_view = BattleView.new()
	battle_view.battle = r.create_battle()
	if r.tent:
		battle_view.show_tent(r.target().spawn, r.target().grid.terrain.size)
	battle_view.states_changed.connect(_on_battle_states)
	add_child(battle_view)
	hud.overlay = false
	hud.battle = true
	# komendant gracza z kopii zamku w chwili ataku (#597)
	hud.battle_general = Hud.general_kind_of(battle_view.battle, Battle.Side.DEFENDER)
	hud.speed_label = speed_label(battle_view.speed)
	hud.message = Lang.t("Powtórka: atak na twój zamek")
	queue_redraw()


## Koniec powtórki: raport obrony z wynikiem i łupem z serwera, a z niego od razu ustawienia obrony.
## Gdy powtórka dała inny wynik niż serwer (np. inna wersja gry u atakującego), raport to mówi.
func _finish_replay(b: Battle) -> void:
	var r := _replay
	_replay = null
	_replaying = false
	battle_view.queue_free()
	battle_view = null
	_on_battle_states({})
	planner.visible = false
	hud.battle = false
	hud.battle_general = -1
	camera.look_at_world(Vector2(DefensePlan.keep_center(grid) * TerrainMap.CELL))
	var local := BattleResult.of(b)
	var note := "" if replay_matches(local, r.result) else Lang.t(REPLAY_MISMATCH)
	hud.message = ""
	hud.overlay = true
	result_panel.show_defense(r.result, r.loot, note, Hud.general_kind_of(b, Battle.Side.DEFENDER), local)
	queue_redraw()


## Dopisek w raporcie, gdy powtórka skończyła się inaczej, niż zapisał serwer.
const REPLAY_MISMATCH := "Powtórka różni się od wyniku"


## Czy wynik powtórki zgadza się z wynikiem zapisanym na serwerze (wygrana, procent i gwiazdki).
static func replay_matches(local: BattleResult, server: BattleResult) -> bool:
	return local.won == server.won and local.percent == server.percent and local.stars == server.stars


## Okno wyniku zamknięte: po raporcie obrony (#29) od razu ustawienia obrony, inaczej widok zamku.
func _on_result_closed() -> void:
	_on_overlay_closed()
	if result_panel.defender:
		_on_defence_pressed()


## Gotowe: koniec edycji obrony, układ zostaje zapisany.
func _close_defence() -> void:
	defense_panel.visible = false
	hud.overlay = false
	hud.message = Lang.t(DEFAULT_MESSAGE)
	_save()
	queue_redraw()


# --- Kolejka (#163) --------------------------------------------------------------------------------

## Kolejka: co się buduje, szkoli i bada. Karta budynku się zamyka, a HUD chowa swoje przyciski.
func _on_queue_opened() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	hud.set_building(false)
	_cursor = Rect2i()
	hud.overlay = true
	queue_panel.now_ms = _now_ms()
	_refresh_queue_ad()
	_ads_catalog_due = _ads_visible()
	queue_panel.open()
	hud.message = Lang.t("Budowa, szkolenie i badania")
	queue_redraw()


## Anulowanie z listy (po potwierdzeniu): jak Anuluj na karcie budynku.
func _on_queue_cancel(id: int) -> void:
	_tick()
	var o := queue.order_for(id)
	if o == null:
		return
	var title := BuildingLook.own_name(o.kind)
	queue.cancel(grid, economy, id, _now_ms())
	hud.message = Lang.t("Anulowano: %s, surowce wróciły") % title
	if grid.market_id() == 0:
		_ensure_market()
	if grid.notice_board_id() == 0:
		_ensure_notice_board()
	_save()
	queue_redraw()


## Zakup miejsca kolejki za złoto (#447, ADR 0042): od razu, cena stoi na przycisku.
func _on_queue_buy_slot() -> void:
	_tick()
	var price := queue.next_slot_price()
	var result := queue.buy_slot(economy)
	if result != BuildQueue.Result.OK:
		hud.message = queue.message(result)
		return
	hud.message = Lang.t("Nowe miejsce w kolejce za %d Zł, kolejka %d") % [price, queue.capacity()]
	_save()
	queue_redraw()


## Zakup miejsca ponad limit rodzaju `kind` za złoto (#1025, ADR 0145), potwierdzony w panelu budowy. Zapis zamku
## niesie zakup na serwer, który pobiera cenę z bilansu złota i zapisuje miejsce przy zamku.
func _on_build_slot_requested(kind: int) -> void:
	_tick()
	var price := queue.next_building_slot_price(kind)
	var result := queue.buy_building_slot(kind, economy)
	if result != BuildQueue.Result.OK:
		hud.message = queue.message(result)
		return
	build_panel.building_slots = queue.building_slots
	hud.message = Lang.t("Nowe miejsce za %d Zł: %s, limit %d") % [price, BuildingLook.own_name(kind),
			queue.count_limit(grid, kind)]
	_save()
	queue_redraw()


## Dotknięcie wiersza budowy: kamera na budynek (ekran już się zamyka).
func _on_queue_focus(id: int) -> void:
	if grid.buildings.has(id):
		camera.look_at_world(Vector2(grid.buildings[id].get_center() * TerrainMap.CELL))
		_select(id)


## Badania z ekranu Kolejka (#1243): na technologii z wiersza, a z pustej zakładki (pusty kod) jak przycisk Badania.
func _on_queue_research(code: String) -> void:
	if not code.is_empty():
		research_panel.select(code)
	_on_research_opened()


## Drzewko badań przykrywa mapę: karta budynku się zamyka, a HUD chowa swoje przyciski.
func _on_research_opened() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	research_panel.open()
	hud.message = Lang.t("Wybierz technologię")
	queue_redraw()


## Ekran Wojsko: wszystkie jednostki, szkolenie w budynku z najkrótszą kolejką.
func _on_army_opened() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	recruit_panel.open()
	hud.message = Lang.t("Wybierz jednostkę")
	queue_redraw()


## Kwatera weteranów z karty Donżonu (#817): ekran Wojsko na zakładce epoki pierwszej odblokowanej jednostki
## dziedzictwa, z nią zaznaczoną. Szkolenie idzie jak z Wojska (Recruitment pilnuje odblokowania i epoki).
func _on_veterans_opened() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	recruit_panel.open_unit(net.legacy.first_unit())
	hud.message = Lang.t(Hud.VETERANS_LABEL)
	queue_redraw()


## Odblokowania dziedzictwa z serwera (#817): proporzec na Donżonie i Kwatera weteranów na otwartej karcie.
func _on_legacy_loaded(ok: bool) -> void:
	if not ok:
		return
	if _selected_id != 0:
		_refresh_card()
	queue_redraw()


## „?” na karcie: tabela poziomów (#1247), a w drugiej zakładce jednostki budynku wojskowego do epoki gracza (#770) albo
## odbiorcy towarów wytwórcy (#803).
## Karta zostaje.
func _on_card_help() -> void:
	if not grid.buildings.has(_selected_id):
		return
	info_popup.open_help(grid.kinds[_selected_id], grid.levels[_selected_id], grid, research, goods.focus)


# --- Generałowie (#31) -------------------------------------------------------------------------------

## Generałowie z karty Dworu: rekrutacja, awans i perk.
func _on_generals_opened() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	generals_panel.open(generals, grid.age())
	hud.message = Lang.t("Złoto: %d") % economy.amounts[EconomyConfig.Res.GOLD]
	queue_redraw()


## Statystyki z karty Dworu (#564): stan naliczony do teraz (_tick), potem co sekundę (refresh_requested).
func _on_stats_opened() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	stats_panel.open()
	_refresh_stats()
	hud.message = Lang.t(StatsPanel.MESSAGE)
	queue_redraw()


## Zwiady z karty Stanicy zwiadu: zwiad w drodze z odliczaniem i raporty.
func _on_scouts_opened() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	scout_panel.open(scouting, _now_ms())
	hud.message = Lang.t(SCOUT_HOUSE_INFO)
	queue_redraw()


## Zniszczenia z karty Kasztelanii (#711): ruiny po ataku PvP z czasem odbudowy.
func _on_damage_opened() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	damage_panel.open(ruins, grid, research, economy, _now_ms())
	hud.message = Lang.t(DAMAGE_MESSAGE)
	queue_redraw()


## „Odbuduj od razu” (#1424, ADR 0255): wszystkie ruiny za złoto, cena stoi na przycisku. Zapis idzie od razu i niesie
## chwilę odbudowy, z której serwer zna wydatek.
func _on_rebuild_requested() -> void:
	_tick()
	var price := Ruins.rebuild_gold(grid.age())
	if ruins.rebuild_now(economy, grid.age(), _now_ms()):
		hud.message = Lang.t("Ruiny odbudowane za %d Zł") % price
		_tick()
		_save()
	elif not ruins.is_empty():
		hud.message = Lang.t("Za mało złota na odbudowę")


## Oko przy portrecie: okno najnowszego raportu zwiadu bez decyzji gracza.
func _on_scout_news_opened() -> void:
	_tick()
	var rep := scouting.unseen_report()
	if rep == null:
		return
	_selected_id = 0
	hud.hide_card()
	hud.set_building(false)
	_cursor = Rect2i()
	hud.overlay = true
	scout_notice.open(rep, _now_ms())
	queue_redraw()


## Odrzuć: oko gaśnie, a raport zostaje w Zwiadach i dalej odsłania zamek w planie ataku (gracza przez Scouting.INTEL_MS).
func _on_scout_dismissed(rep: Scouting.Report) -> void:
	rep.unseen = false
	_save()
	_on_overlay_closed()


## Atakuj z okna raportu: od razu Skład wyprawy na zwiadowany zamek (Wróć prowadzi do celów Wyprawy). Oko gaśnie
## dopiero, gdy otworzy się plan (_open_target), więc nieudany start ataku nie gubi raportu.
func _on_scout_attack(rep: Scouting.Report) -> void:
	hud.overlay = false  # bez _on_overlay_closed, bo Dar władcy otworzyłby się nad Wyprawą
	_open_expedition(null)
	if not target_picker.visible:
		return  # bez wojska Wyprawa się nie otwiera, komunikat mówi czemu
	var t := rep.target()
	if not t.is_bot:
		_pick_army(-1, t, false)
	elif BotRoster.is_unlocked(t.bot_idx, bots_beaten):
		_pick_army(t.bot_idx, null, false)


func _refresh_stats() -> void:
	stats_panel.supply_open = grid.age() >= ArmySupply.FIRST_AGE
	stats_panel.supply_on = goods.supply
	stats_panel.supply_note = StatsPanel.supply_text(goods, recruitment, _now_ms())
	stats_panel.set_rows(StatsPanel.build(grid, research, economy, goods, recruitment, defense, generals, queue,
			_now_ms()))


## Skupienie produkcji (#981): produkcja do teraz liczy się według starych wag (_tick), potem nowa waga, zapis
## i nowe wiersze.
func _on_focus_changed(recipe: int, value: int) -> void:
	_tick()
	goods.set_focus(recipe, value)
	_save()
	_refresh_stats()


## Zaopatrzenie armii (#1376): serwer czyta przełącznik z zapisu zamku.
func _on_supply_toggled() -> void:
	_tick()
	goods.supply = not goods.supply
	_save()
	_refresh_stats()


func _on_focus_reset(producer: String) -> void:
	_tick()
	goods.reset_focus(producer)
	_save()
	_refresh_stats()


func _on_general_recruit(kind: int) -> void:
	_tick()
	var r := generals.recruit(kind, grid.age(), economy, grid.manor_level() >= 1)
	_general_done(r, Lang.t("Do służby: %s") % Generals.full_name(kind))


func _on_general_promote(kind: int) -> void:
	_tick()
	var r := generals.promote(kind, grid.age(), economy)
	var g := generals.get_general(kind)
	_general_done(r, Lang.t("%s wyszkolony: poziom %d") % [Generals.full_name(kind), g.level if g != null else 1],
			GeneralsPanel.promote_message(generals, kind, r) if r != Generals.Result.OK else "")  # licznik złota z PvP (#1158)


func _on_general_perk(kind: int, perk: int, slot: int) -> void:
	_tick()
	var r := generals.choose_perk(kind, perk, grid.age(), economy, slot)
	_general_done(r, "%s: %s" % [Generals.full_name(kind) if kind >= 0 else "", Lang.t(Generals.PERK_NAMES[perk])])


## Zwolnienie z miejsca (#788): zwykły znika, kupiony idzie do rezerwy; schodzi też z dowództwa obrony.
func _on_general_dismiss(kind: int) -> void:
	var r := generals.dismiss(kind)
	if r == Generals.Result.OK and defense.commander == kind:
		defense.commander = -1
	_general_done(r, (Lang.t("%s w rezerwie") if Generals.is_kept(kind) else Lang.t("%s zwolniony")) % Generals.full_name(kind))


## Przywrócenie z rezerwy na wolne miejsce za Generals.RESTORE_GOLD (#788).
func _on_general_restore(kind: int) -> void:
	_tick()
	var r := generals.restore(kind, economy)
	_general_done(r, Lang.t("Wraca do służby: %s") % Generals.full_name(kind))


## Komunikat po akcji w panelu Generałowie: `ok_message` po sukcesie, a po błędzie `fail_message` albo tekst z Generals.MESSAGES.
func _general_done(result: int, ok_message: String, fail_message: String = "") -> void:
	if result == Generals.Result.OK:
		hud.message = ok_message
	else:
		hud.message = fail_message if not fail_message.is_empty() else Lang.t(Generals.MESSAGES[result])
	if result == Generals.Result.OK:
		_save()
	generals_panel.queue_redraw()


func _on_train_requested(unit: int, squad_id: int) -> void:
	_tick()
	var now := _now_ms()
	var result := recruitment.start_any(unit, squad_id, grid, economy, goods, research, grid.age(), now)
	if result == Recruitment.Result.OK:
		hud.message = Lang.t("Szkolenie: %s, oddział %s (%s)") % [UnitLook.own_short(unit),
				RecruitPanel.squad_label(recruitment, unit, recruitment.last_squad),
				BuildingLook.own_name(grid.kinds[recruitment.last_building])]
		# kolejne jednostki domyślnie do tego samego oddziału, póki ma miejsce
		var keep := recruitment.free_in_squad(recruitment.last_squad) > 0
		recruit_panel.target_squad = recruitment.last_squad if keep else recruitment.default_squad(unit)
		_save()
	elif result == Recruitment.Result.NO_GOODS:
		hud.message = RecruitPanel.missing_text(unit, goods, grid.age())
	else:
		hud.message = Lang.t(Recruitment.MESSAGES[result])


## Połącz na ekranie Wojsko: oddziały rodzaju `unit`, które razem mieszczą się w oddziale, schodzą się w jeden
## (Recruitment.merge); garnizon Dworu łączy się tylko z garnizonem. Póki wynik ataku czeka na serwer, nic się nie
## łączy, bo serwer odejmie poległych po id oddziału: wynik w PendingFinish, atak w weryfikacji albo przerwana bitwa
## (VerifyWait, #431) i straty w `held` (Recruitment.merge). Każdy wchłonięty oddział kosztuje RecruitmentConfig.MERGE_FOOD Ży.
func _on_merge_requested(unit: int) -> void:
	_tick()
	if not _pending.body.is_empty() or not _verify.entries.is_empty():
		hud.message = Lang.t(Recruitment.MESSAGES[Recruitment.Result.LOSSES_PENDING])
		return
	var before := recruitment.squads_of(unit).size()
	var cost := recruitment.merge_cost(unit, defense.garrison_ids())[EconomyConfig.Res.FOOD]
	var result := recruitment.merge(unit, economy, defense.garrison_ids())
	if result == Recruitment.Result.NO_RESOURCES:
		hud.message = Lang.t("Łączenie kosztuje %d %s") % [cost, EconomyConfig.SHORT_NAMES[EconomyConfig.Res.FOOD]]
		return
	if result != Recruitment.Result.OK:
		hud.message = Lang.t(Recruitment.MESSAGES[result])
		return
	hud.message = Lang.t("Połączono: %s, oddziały %d → %d (−%d %s)") % [UnitLook.own_short(unit), before,
			recruitment.squads_of(unit).size(), cost, EconomyConfig.SHORT_NAMES[EconomyConfig.Res.FOOD]]
	recruit_panel.select(unit)
	_save()


## Podziel na ekranie Wojsko (#1299): oddział rodzaju `unit` (najpierw `squad_id`, inaczej największy) dzieli się na
## pół, za darmo (Recruitment.split); nowy oddział zaczyna bez rozkazów obrony. Jak przy Połącz: póki wynik ataku czeka
## na serwer (PendingFinish, VerifyWait, `held`), nic się nie dzieli, bo serwer odejmie poległych po id oddziału.
func _on_split_requested(unit: int, squad_id: int) -> void:
	_tick()
	if not _pending.body.is_empty() or not _verify.entries.is_empty():
		hud.message = Lang.t(Recruitment.MESSAGES[Recruitment.Result.LOSSES_PENDING])
		return
	var from := recruitment.split_target(unit, squad_id)
	var before := from.count if from != null else 0
	var result := recruitment.split(unit, squad_id)
	if result != Recruitment.Result.OK:
		hud.message = Lang.t(Recruitment.MESSAGES[result])
		return
	hud.message = Lang.t("Podzielono: %s, %d → %d + %d") % [UnitLook.own_short(unit), before, from.count,
			before - from.count]
	recruit_panel.select(unit)
	_save()


## Rozwiąż na ekranie Wojsko, po potwierdzeniu w panelu (ADR 0253): jednostki oddziału `squad_id` odchodzą bez zwrotu
## kosztu (Recruitment.disband). Jak przy Połącz: póki wynik ataku czeka na serwer (PendingFinish, VerifyWait, `held`) albo
## atak właśnie się zaczyna, nic się nie rozwiązuje, bo te jednostki mogą być w bitwie.
func _on_disband_requested(unit: int, squad_id: int) -> void:
	_tick()
	if not _pending.body.is_empty() or not _verify.entries.is_empty() or _starting or _launching or _bot_waiting:
		hud.message = Lang.t(Recruitment.MESSAGES[Recruitment.Result.LOSSES_PENDING])
		return
	var s := recruitment.squad(squad_id)
	var gone := s.count if s != null else 0
	var result := recruitment.disband(squad_id)
	if result != Recruitment.Result.OK:
		hud.message = Lang.t(Recruitment.MESSAGES[result])
		return
	hud.message = Lang.t("Rozwiązano: %s (−%d)") % [UnitLook.own_short(unit), gone]
	recruit_panel.select(unit)
	_save()


## Okienko surowca z górnego paska: zapas, produkcja z rozbiciem i jak zdobyć więcej.
func _on_resource_info(res: int) -> void:
	_tick()
	var lines := InfoText.resource(res, grid, research, economy.amounts, recruitment.army_upkeep(),
			SiegeUpkeep.daily_gold(recruitment))
	var boost_left := economy.boost_end_ms(res, economy.last_update_ms) - economy.last_update_ms
	if boost_left > 0:
		lines.append(Lang.t("Podwójne zbiory: jeszcze %s") % ShopNet.countdown(boost_left))
	info_popup.open(Lang.t(EconomyConfig.NAMES[res]), lines)


## Okienko limitu armii z ekranu Wojsko: skąd bierze się limit i jak go podnieść.
func _on_army_limit_info() -> void:
	info_popup.open(Lang.t("Limit armii"), InfoText.army(grid, recruitment, research))


## Wiki z Ustawień (#803): Ustawienia znikają bez sygnału `closed` (mapa zostaje przykryta), a Wróć z listy Wiki
## zamyka ekran jak każdy inny.
func _on_wiki_opened() -> void:
	settings_panel.visible = false
	var owned: Array[String] = []
	if net != null and net.rulers != null:
		owned = net.rulers.vikings
	var sold: Array[String] = []
	if purchases != null and purchases.catalog != null:
		sold = purchases.catalog.rulers()
	wiki_panel.open(grid.age(), owned, sold)
	hud.message = WikiPanel.TITLE
	queue_redraw()


## Ustawienia (#177): zapis, karta i kursor się zamykają, a panel przykrywa mapę.
func _on_settings_opened() -> void:
	_tick()
	_save()
	_deselect()
	_cursor = Rect2i()
	hud.overlay = true
	settings_panel.open()
	hud.message = Lang.t("Ustawienia")
	queue_redraw()


## Zacznij od nowa (potwierdzone w ustawieniach). Gdy telefon ma konto, najpierw serwer usuwa zamek
## (#560, ADR 0050), a zapis znika dopiero po jego zgodzie; bez sieci albo po odmowie zapis zostaje. Mapa zostaje
## ta sama, bo seed należy do gracza (PlayerProfile), a serwer pilnuje go przy zakładaniu nowego zamku.
func _on_new_game() -> void:
	if net != null and net.needs_server_reset():
		if not net.is_online():
			settings_panel.show_reset_error(Lang.t(SettingsPanel.RESET_OFFLINE))
		elif net.reset_castle():
			settings_panel.show_reset_wait()
		else:
			settings_panel.show_reset_error(Lang.t(SettingsPanel.RESET_BUSY))
		return
	# bez konta: nowa gra nadpisze zamek na serwerze, jeśli konto powstanie później (#23)
	if net != null:
		net.mark_new_game()
	_start_over()


## Odpowiedź serwera na reset zamku (#560): zgoda zaczyna grę od nowa, odmowa zostawia zapis z komunikatem.
## Przed nowym zamkiem gra sprawdza, czy gracz ma władcę ze stylem do wyboru (#1212, #1351).
func _on_castle_reset_done(error: String) -> void:
	if not error.is_empty():
		settings_panel.show_reset_error(SettingsPanel.reset_message(error))
		return
	_new_castle_wait = net.load_rulers() or net.is_rulers_loading()
	if not _new_castle_wait:
		_choose_new_castle()


## Nowy zamek po „Zacznij od nowa”: gracz z władcą ze stylem najpierw wybiera, inni zaczynają od razu. Nieudane
## pobranie zostawia ostatni znany stan władców.
func _choose_new_castle() -> void:
	_new_castle_wait = false
	var state := net.rulers
	if state == null or state.vikings.is_empty():
		_start_over()
		return
	state.castle_gone()
	new_season_panel.get_parent().move_child(new_season_panel, -1)  # nad panelami
	new_season_panel.open_new_castle(state)
	new_season_panel.look.open(_treasury_state(), net.is_online())
	new_season_panel.accepted.connect(_on_new_castle_accepted, CONNECT_ONE_SHOT)


func _on_new_castle_accepted() -> void:
	_restoring = true  # stary zamek nie zapisuje się już ani nie idzie na serwer
	_set_ruler(net.rulers.locked_fix(), false)
	_start_over()


## Start sezonu wyzerował zamek na serwerze (#813, ADR 0107). Ekran „Nowy sezon” (#640, ADR 0111) pokazuje wynik
## i nagrody poprzedniego sezonu; zapis na telefonie znika dopiero po „Zaczynam”. Nowy zamek dostaje seed z łańcucha
## sezonu (seed gracza w profilu), którego pilnuje serwer.
func _on_season_reset(season: int, first_seed: int) -> void:
	new_season_panel.get_parent().move_child(new_season_panel, -1)  # nad panelami
	new_season_panel.open(season, net.season)
	if net.rulers != null:
		net.rulers.castle_gone()
	new_season_panel.set_rulers(net.rulers)
	new_season_panel.look.open(_treasury_state(), net.is_online())  # strona „Wygląd” (#60)
	new_season_panel.accepted.connect(_on_season_accepted.bind(season, first_seed), CONNECT_ONE_SHOT)
	net.load_season()  # wynik poprzedniego sezonu i uprawnienia nowego
	if net.load_rulers() or net.is_rulers_loading():  # odblokowani władcy, wynik draftu (#871) i władcy testerów (#1390)
		new_season_panel.wait_for_rulers()


func _on_season_accepted(season: int, first_seed: int) -> void:
	_restoring = true  # stary zamek nie zapisuje się już ani nie idzie na serwer
	# nowy zamek idzie z władcą wybranym na serwerze, a bez wyboru z Kasztelanem (#871, `ruler_locked`)
	_set_ruler(net.rulers.locked_fix() if net.rulers != null else Rulers.DEFAULT, false)
	var err := PlayerProfile.write_seed(PlayerProfile.PATH, first_seed)
	if err != OK:
		push_warning("Nie udało się zapisać seeda sezonu: %s" % error_string(err))
	net.accept_season(season)
	_start_over()


## Usuwa zapis gry i przeładowuje scenę; świeży zamek pójdzie na serwer przez INSERT.
func _start_over() -> void:
	SaveGame.delete(SaveGame.PATH)
	PendingFinish.clear()  # wynik ataku starego zamku nie idzie już na serwer (#99)
	VerifyWait.clear()  # ani odpytanie o jego weryfikację (#417)
	if net != null:
		net.restart_done()
	get_tree().reload_current_scene()


## Onboarding (#228) skończony: tożsamość trafia do profilu, a zamek może iść na serwer. Gdy zapis
## profilu się nie uda, gracz zostaje na panelu z komunikatem, a tożsamość nie istnieje w pamięci,
## więc zamek nie idzie na serwer bez trwałego profilu.
func _on_onboarding_finished(id: PlayerProfile.Identity) -> void:
	var err := PlayerProfile.write_identity(PlayerProfile.PATH, id)
	if err != OK:
		push_warning("Nie udało się zapisać profilu gracza: %s" % error_string(err))
		onboarding.show_error(Lang.t(OnboardingPanel.SAVE_ERROR))
		return
	identity = id
	hud.ruler_id = id.ruler
	_sync_ruler()
	onboarding.queue_free()
	onboarding = null
	hud.overlay = false
	hud.message = Lang.t("Witaj, %s!") % id.player_name
	_save()
	_ask_tutorial()


# --- Mini-samouczek UI (#251) ------------------------------------------------------------------------

## Okno z pytaniem o samouczek, gdy gracz jeszcze nie odpowiedział i nie przeszedł 5 fal.
func _ask_tutorial() -> void:
	if not TutorialHints.should_ask(tutorial_state, pve_cleared) or tutorial_prompt != null:
		return
	tutorial_prompt = TutorialPrompt.new()
	tutorial_prompt.warn_protection = NewcomerNet.warns(_newcomer_left)
	# ostatnie dziecko warstwy UI: Godot wywołuje _input od ostatniego węzła w drzewie, więc dotyk trafia
	# najpierw tutaj (jak onboarding i info_popup)
	hud.get_parent().add_child(tutorial_prompt)
	tutorial_prompt.answered.connect(_on_tutorial_answered)
	tutorial_prompt.open()
	hud.overlay = true


func _on_tutorial_answered(keep: bool) -> void:
	tutorial_prompt.queue_free()
	tutorial_prompt = null
	hud.overlay = false
	_on_tutorial_changed(keep)


# --- Powiadomienia push (#30, ADR 0012) ----------------------------------------------------------

## Konto Google (#292, ADR 0032): przycisk w Ustawieniach, token z wtyczki idzie do Supabase Auth.
func _add_google() -> void:
	google = GoogleSignIn.new()
	google.client_id = net.config.google_web_client_id if net.config != null else ""
	add_child(google)
	google.succeeded.connect(_on_google_token)
	google.failed.connect(_on_google_failed)
	settings_panel.google_available = google.is_available()
	settings_panel.account_linked = net.is_google_linked()
	settings_panel.google_requested.connect(_on_google_requested)
	settings_panel.account_switch_answered.connect(_on_account_switch_answered)


func _on_google_requested() -> void:
	if google.pending() or net.google_busy():
		return  # logowanie już trwa (Ustawienia albo Targ): drugie podmieniłoby nonce pierwszego, a wynik i tak przyjdzie
	if not net.is_online():
		_show_google_result(GoogleAuth.Result.NETWORK)
		return
	_google_nonce = GoogleAuth.new_nonce()
	google.sign_in(GoogleAuth.hashed_nonce(_google_nonce))


func _on_google_token(id_token: String) -> void:
	var nonce := _google_nonce
	_google_nonce = ""
	if not net.link_google(id_token, nonce):
		_show_google_result(GoogleAuth.Result.NETWORK)


## Błąd z wtyczki: kod na ekranie i szczegół w raporcie błędów (#500), bo „anulowanie” zgłaszają też błędy
## konfiguracji klienta OAuth. Szczegół to tylko typ wyjątku i numer statusu, bez danych konta.
func _on_google_failed(result: int, detail: String) -> void:
	_google_nonce = ""
	if not detail.is_empty():
		push_error("Logowanie Google nieudane: %s" % detail)
	_show_google_result(result, detail)


func _on_google_done(result: int) -> void:
	_show_google_result(result)


## Wynik logowania w Ustawieniach, a po logowaniu z paczki w Targu (#894) także tam: po sukcesie wraca okienko zakupu,
## nic nie kupuje się samo.
func _show_google_result(result: int, detail: String = "") -> void:
	var linked := net.is_google_linked()
	settings_panel.show_google_result(result, linked, detail)
	var key := _pay_after_login
	_pay_after_login = ""
	if key.is_empty() or not shop_panel.visible or shop_panel.merchant:
		return
	shop_panel.google_linked = linked
	shop_panel.pay_done("" if linked else GoogleAuth.message_with_detail(result, detail))
	if linked:
		shop_panel.ask_pay(key)


func _on_google_conflict() -> void:
	if not _pay_after_login.is_empty() and shop_panel.visible and not shop_panel.merchant:
		# logowanie z Targu (#894): to samo pytanie o inny zamek co w Ustawieniach
		shop_panel.visible = false
		settings_panel.open_account()
	_pay_after_login = ""
	if settings_panel.visible:
		settings_panel.ask_account_switch()
	else:
		net.reject_google_account()  # panel zamknięty w trakcie: bez zgody gracza nic się nie zmienia


func _on_account_switch_answered(yes: bool) -> void:
	if yes:
		net.accept_google_account()
	else:
		net.reject_google_account()


const CASTLE_REFUSED_TITLE := "Zamek tylko na telefonie"
const CASTLE_REFUSED_LINES: Array[String] = ["Kancelaria nie przyjęła tego zamku.",
		"Dary i ataki na graczy nie działają.", "Nowy zamek: Ustawienia, Zacznij od nowa."]
const ACCOUNT_LOST_TITLE := "Konto usunięte"
const ACCOUNT_LOST_LINES: Array[String] = ["Kancelaria nie zna już Twojego konta.", "Zaczynasz od nowa."]


## Konta nie ma już na serwerze (#501, ADR 0034): gra zaczyna od zera, jak po świeżej instalacji.
## Klient już skasował sesję; nowy klient po przeładowaniu założy nowe konto gościa.
func _on_account_lost() -> void:
	_restoring = true  # stary zamek nie zapisuje się już ani nie idzie na serwer
	SaveGame.delete(SaveGame.PATH)
	PendingFinish.clear()
	VerifyWait.clear()
	var err := PlayerProfile.reset_account(PlayerProfile.PATH)
	if err != OK:
		push_warning("Nie udało się wyczyścić profilu gracza: %s" % error_string(err))
	_account_lost_notice = true
	get_tree().reload_current_scene()


## Gracz przyjął konto Google z innym zamkiem: gra wczytuje się od nowa, a zamek wraca z serwera
## (zasłona ładowania czeka na niego, jak po reinstalacji).
func _on_google_switched() -> void:
	_restoring = true  # stary zamek nie zapisuje się już ani nie idzie na serwer
	if sync_loader != null:
		sync_loader.start_restore()
	get_tree().reload_current_scene()


const PUSH_LATER_MESSAGE := "Powiadomienia włączysz w Ustawieniach"
const PUSH_ON_MESSAGE := "Powiadomię Cię o atakach na zamek"


## Wtyczka Androida. Po zgodzie z poprzednich sesji od razu prosi o token (serwer odświeża jego datę).
func _add_push() -> void:
	push = PushNotifications.new()
	add_child(push)
	push.token_ready.connect(_on_push_token)
	push.permission_answered.connect(_on_push_permission)
	settings_panel.push_available = push.is_available()
	if PlayerProfile.read_push_consent(PlayerProfile.PATH) == PushNotifications.Consent.ACCEPTED \
			and push.has_permission():
		push.request_token()


## Okienko zgody przy wejściu na Wyprawę: tylko z działającą wtyczką, raz albo 7 dni po odmowie.
func _maybe_ask_push() -> void:
	if push == null or push_prompt.visible or not push.is_available():
		return
	var consent := PlayerProfile.read_push_consent(PlayerProfile.PATH)
	if PushNotifications.should_ask(consent, PlayerProfile.read_push_declined(PlayerProfile.PATH), _now_s()):
		push_prompt.open()


## „Tak” w okienku otwiera systemowe pytanie, „Nie teraz” odkłada pytanie o 7 dni.
func _on_push_answer(yes: bool) -> void:
	if yes:
		_write_push_consent(PushNotifications.Consent.ACCEPTED)
		push.request_permission()
	else:
		_write_push_consent(PushNotifications.Consent.DECLINED)
		hud.message = Lang.t(PUSH_LATER_MESSAGE)


## Odmowa w systemie liczy się jak „Nie teraz” (gra zapyta znowu po 7 dniach).
func _on_push_permission(granted: bool) -> void:
	if granted:
		_write_push_consent(PushNotifications.Consent.ACCEPTED)
		push.request_token()
		hud.message = Lang.t(PUSH_ON_MESSAGE)
	else:
		_write_push_consent(PushNotifications.Consent.DECLINED)
		hud.message = Lang.t(PUSH_LATER_MESSAGE)


func _on_push_token(token: String) -> void:
	_push_token = token
	_push_sent = -1
	_push_sending = -1  # trwający zapis dotyczy starego tokenu, więc nowy pójdzie po nim
	_push_sync()


## Ustawienia pushy na serwerze jako liczba (bit 1: Ataki, bit 2: Wóz kupca, wyżej język), do porównania z wysłanym.
static func push_state(attacks: bool, merchant: bool, language: int) -> int:
	return int(attacks) | (int(merchant) << 1) | (language << 2)


## Token, przełączniki Ataki i Wóz kupca i język idą na serwer, gdy serwer jeszcze nie zna bieżących wartości.
func _push_sync() -> void:
	if _push_token.is_empty() or net == null:
		return
	var state := push_state(settings_panel.push_attacks, settings_panel.push_merchant, settings_panel.language)
	if state == _push_sent:
		return
	if net.save_push_token(_push_token, settings_panel.push_attacks, settings_panel.push_merchant,
			GameLanguage.CODES[settings_panel.language]):
		_push_sending = state


func _on_push_token_saved(ok: bool) -> void:
	if ok:
		_push_sent = _push_sending
		_push_sync()  # token, przełącznik albo język zmieniony w trakcie zapisu
	elif _push_sending != push_state(settings_panel.push_attacks, settings_panel.push_merchant, settings_panel.language):
		_push_sync()  # nieudany zapis dotyczył starych ustawień; tych samych nie ponawiamy w kółko


## Przełączniki z Ustawień. Włączenie Ataków albo Wozu kupca bez zgody systemu prosi o nią od razu.
func _on_push_switches(attacks: bool, merchant: bool, build: bool) -> void:
	var err := PlayerProfile.write_push_switches(PlayerProfile.PATH, attacks, merchant, build)
	if err != OK:
		push_warning("Nie udało się zapisać ustawień powiadomień: %s" % error_string(err))
	if (attacks or merchant) and push != null and push.is_available() and _push_token.is_empty():
		if push.has_permission():
			_write_push_consent(PushNotifications.Consent.ACCEPTED)
			push.request_token()
		else:
			push.request_permission()
	_push_sync()


## Lokalne powiadomienia o końcu budowy przy wyjściu do tła (#30): tylko po zgodzie gracza
## i z włączonym przełącznikiem Koniec budowy. Wcześniejszy plan zawsze znika.
func _schedule_build_notices() -> void:
	if push == null or not push.has_plugin():
		return
	if not settings_panel.push_build \
			or PlayerProfile.read_push_consent(PlayerProfile.PATH) != PushNotifications.Consent.ACCEPTED:
		push.cancel_builds()
		return
	push.schedule_builds(PushNotifications.build_plan(queue, _now_ms(), research))


## Gracz jest w grze: powiadomienia o budowie nie są potrzebne (komunikaty pokazuje HUD).
func _cancel_build_notices() -> void:
	if push != null:
		push.cancel_builds()


func _write_push_consent(consent: int) -> void:
	var err := PlayerProfile.write_push_consent(PlayerProfile.PATH, consent, _now_s())
	if err != OK:
		push_warning("Nie udało się zapisać zgody na powiadomienia: %s" % error_string(err))


## Przełącznik Dźwięk w Ustawieniach (#475): zapisany w profilu, działa od razu.
## Wybór języka zapisuje się od razu, a działa po restarcie gry (#64): panele i tekstury nie przerysowują się w locie.
## Push z serwera przychodzi w nowym języku od razu (ADR 0169), bo gracz może zamknąć grę bez restartu.
func _on_language_changed(index: int) -> void:
	GameLanguage.save_index(index)
	_push_sync()


func _on_tooltips_changed(on: bool) -> void:
	PixelUi.tooltips = on
	var err := PlayerProfile.write_tooltips(PlayerProfile.PATH, on)
	if err != OK:
		push_warning("Nie udało się zapisać ustawienia podpowiedzi: %s" % error_string(err))
	hud.message = Lang.t("Podpowiedzi włączone") if on else Lang.t("Podpowiedzi wyłączone")


func _on_sound_changed(on: bool) -> void:
	sound.enabled = on
	var err := PlayerProfile.write_sound(PlayerProfile.PATH, on)
	if err != OK:
		push_warning("Nie udało się zapisać ustawienia dźwięku: %s" % error_string(err))
	hud.message = Lang.t("Dźwięk włączony") if on else Lang.t("Dźwięk wyłączony")


## Przełącznik Raporty błędów w Ustawieniach (#500): zapisany w profilu; wyłączenie od razu czyści kolejkę.
func _on_error_reports_changed(on: bool) -> void:
	error_logger.set_enabled(on)
	var err := PlayerProfile.write_error_reports(PlayerProfile.PATH, on)
	if err != OK:
		push_warning("Nie udało się zapisać ustawienia raportów błędów: %s" % error_string(err))
	hud.message = Lang.t("Raporty błędów włączone") if on else Lang.t("Raporty błędów wyłączone")


## Zgłoszenie błędu z Ustawień (#452, ADR 0056): opis i kategoria z formularza, kontekst (wersja, platforma, język,
## tryb) z gry. Bez sieci nic nie czeka w kolejce, a gracz dostaje komunikat. Treści nie logujemy.
func _on_bug_report_submitted(description: String, category: String) -> void:
	var mode := BugReport.MODE_BATTLE if battle_view != null else BugReport.MODE_BUILD
	var body := BugReport.request(description, category, BugReport.language_code(settings_panel.language), mode)
	if net == null or not net.send_bug_report(body):
		settings_panel.show_bug_result(BugReport.Result.OFFLINE)


func _exit_tree() -> void:
	if error_logger != null:
		OS.remove_logger(error_logger)


## Włączenie albo wyłączenie samouczka (okno z pytaniem albo Ustawienia).
func _on_tutorial_changed(on: bool) -> void:
	_set_tutorial(TutorialHints.State.ON if on else TutorialHints.State.OFF)
	settings_panel.tutorial_on = on
	hud.message = Lang.t("Samouczek włączony") if on else Lang.t("Samouczek wyłączony")
	_refresh_tutorial()
	if not on:
		_give_up_protection()


## Koniec ochrony nowego gracza (#1124) po wyłączeniu samouczka. Czeka w profilu, aż serwer go
## potwierdzi, także po ponownym włączeniu samouczka, i dotyczy tylko konta, które było wtedy na telefonie.
func _give_up_protection() -> void:
	if not NewcomerNet.warns(_newcomer_left) or net == null:
		return
	_write_given_up(NewcomerNet.given_up_by(net.user_id()))
	net.end_newcomer_protection()


## Stan ochrony nowego gracza z serwera: od niego zależą ostrzeżenia, a niepotwierdzony koniec idzie ponownie.
func _on_newcomer_loaded(left_s: int) -> void:
	_newcomer_left = left_s
	_attack_shield.set_newcomer(net.user_id(), left_s, Time.get_ticks_msec())
	settings_panel.protection_left = left_s
	if tutorial_prompt != null:
		tutorial_prompt.warn_protection = NewcomerNet.warns(left_s)
	if not NewcomerNet.is_given_up(PlayerProfile.read_protection_given_up(PlayerProfile.PATH), net.user_id()):
		if left_s > 0:
			_write_protection_seen(net.user_id())
		_protection_notice_due = NewcomerNet.ended_unseen(
				PlayerProfile.read_protection_seen(PlayerProfile.PATH), net.user_id(), left_s)
		return
	if left_s > 0:
		net.end_newcomer_protection()
	else:
		_write_given_up("")
		_write_protection_seen("")  # gracz sam zrezygnował


## Tarcza po obronie z serwera (#1234).
func _on_shield_loaded(left_s: int) -> void:
	_attack_shield.set_shield(net.user_id(), left_s, Time.get_ticks_msec())


## Zapis tylko przy zmianie, bo stan ochrony przychodzi co kilka minut.
func _write_protection_seen(user: String) -> void:
	if PlayerProfile.read_protection_seen(PlayerProfile.PATH) == user:
		return
	var err := PlayerProfile.write_protection_seen(PlayerProfile.PATH, user)
	if err != OK:
		push_warning("Nie udało się zapisać stanu ochrony: %s" % error_string(err))


func _write_given_up(given_up: String) -> void:
	var err := PlayerProfile.write_protection_given_up(PlayerProfile.PATH, given_up)
	if err != OK:
		push_warning("Nie udało się zapisać rezygnacji z ochrony: %s" % error_string(err))


func _set_tutorial(state: int) -> void:
	tutorial_state = state
	var err := PlayerProfile.write_tutorial(PlayerProfile.PATH, state)
	if err != OK:
		push_warning("Nie udało się zapisać stanu samouczka: %s" % error_string(err))


## Tekst celu (#185) i podświetlenie kolejnego dotknięcia (#251) według bieżącego celu i stanu interfejsu.
func _refresh_tutorial() -> void:
	hud.hint_target = Hud.Target.NONE
	if build_panel != null:
		build_panel.hint_target = BuildPanel.Target.NONE
	if recruit_panel != null:
		recruit_panel.hint_target = RecruitPanel.Target.NONE
	if target_picker != null:
		target_picker.hint_target = TargetPicker.Target.NONE
		bot_picker.hint_target = BotPicker.Target.NONE
		army_picker.hint_target = ArmyPicker.Target.NONE
		attack_panel.hint_target = AttackPanel.Target.NONE
	if not TutorialHints.active(tutorial_state, pve_cleared):
		hud.goal_text = ""
		animations.watch_hint = false
		return
	hud.goal_text = TutorialGoals.text(pve_cleared, grid, research, recruitment, defense, bots_beaten)
	if build_panel == null or recruit_panel == null or target_picker == null:
		animations.watch_hint = false
		return
	var ui := _tutorial_ui()
	var s := TutorialHints.step(TutorialGoals.current(pve_cleared, grid, research, recruitment, defense, bots_beaten), ui)
	var tip := TutorialHints.tip(s)
	if not tip.is_empty():
		hud.goal_text = tip
	hud.hint_target = TutorialHints.hud_target(s)
	build_panel.hint_target = TutorialHints.build_target(s)
	recruit_panel.hint_target = TutorialHints.recruit_target(s, ui)
	target_picker.hint_target = TutorialHints.target_picker_target(s, ui)
	bot_picker.hint_target = TutorialHints.bot_picker_target(s)
	army_picker.hint_target = TutorialHints.army_picker_target(s)
	attack_panel.hint_target = TutorialHints.attack_panel_target(s)
	animations.watch_hint = s == TutorialHints.Step.MAP_WATCH


func _tutorial_ui() -> TutorialHints.Ui:
	var ui := TutorialHints.Ui.new()
	ui.build_open = build_panel.visible
	ui.recruit_open = recruit_panel.visible
	# ekrany Wyprawy (#57) mają własne wskazania, więc nie liczą się jako „inne”
	ui.targets_open = target_picker.visible
	ui.bots_open = bot_picker.visible
	ui.army_open = army_picker.visible
	ui.army_tab = army_picker.active
	ui.army_ready = army_picker.can_confirm()
	ui.plan_open = planner.visible and attack_panel.visible
	ui.other_open = battle_view != null or ((hud.overlay or defense_panel.visible or planner.visible
			or tutorial_prompt != null or siege_prompt.visible) and not ui.build_open and not ui.recruit_open
			and not ui.expedition_open())
	ui.target_bots.clear()
	for t: TargetSearch.Target in target_picker.targets:
		ui.target_bots.append(t.bot_idx if t.is_bot else -1)
	ui.target_selected = target_picker.selected
	ui.bots_selected = bot_picker.selected
	ui.bots_tab = bot_picker.age_tab
	ui.watch_card_open = hud.is_card_open() and hud.card_pve
	ui.build_category = build_panel.category
	ui.build_selected = build_panel.selected
	ui.building = hud.building
	ui.selected_kind = hud.selected_kind
	ui.preview_open = _preview != null
	ui.card_open = hud.is_card_open()
	ui.recruit_units = recruit_panel.units()
	ui.recruit_selected = recruit_panel.selected
	ui.barracks_placed = grid.kinds.values().has(BuildingTypes.Kind.BARRACKS)
	ui.army = recruitment.army_men()
	ui.training = recruitment.training_men()
	return ui


## Portret władcy w HUD-zie (#228): panel z władcą, graczem, zamkiem i perkami władcy (#32, #308).
func _on_portrait_pressed() -> void:
	if identity == null:
		return
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	ruler_panel.mail_news = hud.mail_news
	ruler_panel.treasury_news = _treasury_news()
	var season: SeasonState = net.season if net != null else null
	var league := season.badge_league(season.server_now(Time.get_ticks_msec())) if season != null else -1
	ruler_panel.action_label = _ruler_action(net.rulers if net != null else null)
	ruler_panel.portrait_set = _portrait_set()
	ruler_panel.portrait_ornament = _portrait_ornament()
	ruler_panel.portrait_variant = _portrait_variant()
	ruler_panel.player_title = _player_title()
	ruler_panel.open(identity.ruler, Lang.t("Gracz: %s · Zamek: %s") % [identity.player_name, identity.castle_name],
			research, grid.age(), league, SeasonText.league_line(season) if league >= 0 else "")
	if net != null:
		net.load_rulers()
		net.load_treasury()  # kropka nowej nagrody na kufrze Skarbca (#832)
	hud.message = Lang.t("Złoto: %d") % economy.amounts[EconomyConfig.Res.GOLD]


# --- Skarbiec (#832) ---------------------------------------------------------------------------

## Stan Skarbca: z serwera, a bez niego z pliku tego konta (kolekcja widoczna offline). Plik czyta się raz na konto,
## bo proporzec na Donżonie pyta o stan w każdej klatce.
func _treasury_state() -> TreasuryNet.State:
	if net == null:
		return null
	if net.treasury != null:
		return net.treasury
	var user := net.user_id()
	if user != _treasury_file_user:
		_treasury_file_user = user
		_treasury_file = TreasuryNet.cached_state(TreasuryNet.CACHE_PATH, user)
	return _treasury_file


## Najnowszy sezon w Skarbcu (kolekcja i trofea).
func _treasury_newest() -> int:
	var state := _treasury_state()
	var newest := state.newest_season() if state != null else 0
	if net != null:
		for t in net.trophies:
			newest = maxi(newest, t.x)
	return newest


## Kropka na kufrze: w Skarbcu jest nagroda z sezonu, którego gracz jeszcze nie oglądał.
func _treasury_news() -> bool:
	if net == null:
		return false
	return _treasury_newest() > TreasuryNet.seen_season(TreasuryNet.CACHE_PATH, net.user_id())


## Kufer w okienku władcy: Skarbiec z ostatnim stanem, odświeżany z serwera; kropka znika.
func _open_treasury() -> void:
	_tick()
	hud.overlay = true
	treasury_panel.trophies = net.trophies if net != null else [] as Array[Vector3i]
	treasury_panel.placed_seasons = placed_seasons(grid)
	treasury_panel.rulers = _treasury_rulers()
	var owned: Array[int] = []
	for k in Generals.NAMES.size():
		if generals.has_general(k):
			owned.append(k)
	treasury_panel.generals = owned
	treasury_panel.nickname = identity.player_name if identity != null else ""
	var online := net != null and net.is_online()
	treasury_panel.open(_treasury_state(), online)
	if online and (net.load_treasury() or net.is_treasury_busy()):
		treasury_panel.busy = true
	_mark_treasury_seen()
	hud.message = Lang.t(TreasuryPanel.TITLE)


## Władcy w Skarbcu: Kasztelan, odblokowani w drafcie (w kolejności Rulers.SEASONAL) i posiadani władcy ze stylem.
func _treasury_rulers() -> Array[String]:
	var out: Array[String] = [Rulers.DEFAULT]
	var state: RulerNet.State = net.rulers if net != null else null
	if state != null:
		for id in Rulers.SEASONAL:
			if state.unlocked.has(id):
				out.append(id)
		out.append_array(state.vikings)
	return out


func _mark_treasury_seen() -> void:
	if net == null or net.user_id().is_empty():
		return
	var newest := _treasury_newest()
	if newest > TreasuryNet.seen_season(TreasuryNet.CACHE_PATH, net.user_id()):
		if TreasuryNet.write_cache(TreasuryNet.CACHE_PATH, net.user_id(), null, newest) != OK:
			push_warning("Nie udało się zapisać Skarbca na telefonie")


func _on_treasury_pick(body: Dictionary) -> void:
	if net == null or not net.pick_showcase(body):
		treasury_panel.set_state(null, SupabaseClient.NETWORK_ERROR)


## Postaw w zakładce Trofea Skarbca: zwykły tryb budowy trofeum (ADR 0109).
func _on_treasury_trophy(season: int, league: int, place: int) -> void:
	_on_overlay_closed()
	_on_trophy_requested(season, league, place)


## Stan Skarbca z serwera: do pliku (offline), do otwartego panelu, kropka na kufrze i proporzec na Donżonie.
func _on_treasury_loaded(state: TreasuryNet.State, error: String) -> void:
	if not _pending_look_pick.is_empty():
		var body := _pending_look_pick
		_pending_look_pick = {}
		if net != null and net.pick_showcase(body):
			return  # nowy stan przyjdzie z odpowiedzią wyboru
		state = null
		error = SupabaseClient.NETWORK_ERROR
	if state != null and net != null:
		var seen := TreasuryNet.seen_season(TreasuryNet.CACHE_PATH, net.user_id())
		if treasury_panel.visible:
			seen = maxi(seen, state.newest_season())
		if TreasuryNet.write_cache(TreasuryNet.CACHE_PATH, net.user_id(), state, seen) != OK:
			push_warning("Nie udało się zapisać Skarbca na telefonie")
	if treasury_panel.visible:
		treasury_panel.set_state(state, error)
	if ruler_panel.visible:
		ruler_panel.treasury_news = _treasury_news()
		ruler_panel.portrait_set = _portrait_set()
		ruler_panel.portrait_ornament = _portrait_ornament()
		ruler_panel.portrait_variant = _portrait_variant()
		ruler_panel.player_title = _player_title()
		ruler_panel.queue_redraw()
	ruler_look_panel.set_state(state, error)
	if onboarding != null:
		onboarding.look.set_state(state, error)
		onboarding.queue_redraw()
	new_season_panel.look.set_state(state, error)
	new_season_panel.queue_redraw()
	if state != null:
		queue_redraw()


## Liga proporca Kwatery weteranów na Donżonie (#817): wariant wybrany w Skarbcu (#832), inaczej najlepsza liga.
func _banner_league() -> int:
	if net == null:
		return -1
	var unit := net.legacy.first_unit()
	var state := _treasury_state()
	if unit >= 0 and state != null:
		var i := state.shown_legacy(unit)
		if i >= 0:
			return state.legacy[i].z
	return net.legacy.best_league()


## Liga proporca na własnym Dworze (#60, ADR 0157), z pokazu w stanie Skarbca; -1 bez proporca.
func _pennant_league() -> int:
	var state := _treasury_state()
	if state != _pennant_state:
		_pennant_state = state
		_pennant_cached = Showcase.parse(state.showcase).pennant_league if state != null else -1
	return _pennant_cached


## Flaga na własnym Dworze (#1069, ADR 0241) ze stanu Skarbca, także z pliku offline; -1 bez flagi.
func _castle_flag() -> int:
	var state := _treasury_state()
	return state.shown_castle_flag() if state != null else CastleFlags.NONE


## Własny zestaw portretu (#60, ADR 0157) ze stanu Skarbca, także z pliku offline; -1 bez zestawu.
func _portrait_set() -> int:
	var state := _treasury_state()
	return state.shown_portrait() if state != null else -1


## Własna ozdoba pod portretem (#60, ADR 0158) ze stanu Skarbca, także z pliku offline; -1 bez ozdoby.
func _portrait_ornament() -> int:
	var state := _treasury_state()
	return state.shown_ornament() if state != null else -1


## Własny wygląd władcy (#1352, ADR 0238) ze stanu Skarbca, także z pliku offline; 0: pierwszy.
func _portrait_variant() -> int:
	var state := _treasury_state()
	return state.variant(identity.ruler) if state != null and identity != null else 0


## Własny tytuł gracza (#1292, ADR 0208) ze stanu Skarbca, także z pliku offline; -1 bez tytułu.
func _player_title() -> int:
	var state := _treasury_state()
	return state.shown_player_title() if state != null else -1


## Duży portret w okienku władcy: ekran „Wygląd władcy” z ostatnim stanem Skarbca, odświeżanym z serwera.
func _open_ruler_look(tab: int = RulerLookPanel.Tab.LOOK) -> void:
	_tick()
	hud.overlay = true
	var online := net != null and net.is_online()
	ruler_look_panel.open(_treasury_state(), online, identity.ruler if identity != null else Rulers.DEFAULT, tab)
	if online and (net.load_treasury() or net.is_treasury_busy()):
		ruler_look_panel.set_busy()
	hud.message = Lang.t(RulerLookPanel.TITLE)


## Wybór wyglądu (ekran „Wygląd władcy”, onboarding, „Nowy sezon”): jedno żądanie `showcase`, odpowiedź
## w `_on_treasury_loaded`. Bez sieci (albo gdy żądanie Skarbca jeszcze trwa) wybór wraca z błędem gońca.
func _on_look_pick(body: Dictionary) -> void:
	if net != null and net.is_treasury_busy():
		_pending_look_pick = body
		return
	if net == null or not net.pick_showcase(body):
		_on_treasury_loaded(null, SupabaseClient.NETWORK_ERROR)


## Pokaz gracza atakowanego zamku (#832) z jego karty celu (proporce na Donżonie i Dworze); bot i cel spoza kart
## dostają pusty pokaz.
func _target_showcase(player: PlayerCastle) -> Showcase:
	if player != null:
		for t in target_picker.targets:
			if t.player_id == player.defender_id:
				return t.showcase
	return Showcase.new()


## Poczta z panelu władcy (#411): tylko online, skrzynka z serwera. Gdy pobranie już trwa, panel dostanie je
## z `mail_loaded`; gdy poczta jest zajęta innym żądaniem, pokazuje ostatnią skrzynkę.
func _on_mail_pressed() -> void:
	_tick()
	hud.overlay = true
	mail_panel.open(economy)
	var rulers: RulerNet.State = net.rulers if net != null else null
	mail_panel.draft_open = rulers != null and rulers.draft_open(rulers.server_now(Time.get_ticks_msec()))
	hud.message = Lang.t("Poczta od twórców")
	if net == null or not net.is_online():
		mail_panel.show_offline()
	elif net.load_mail():
		pass
	elif _mail_loaded:
		mail_panel.set_messages(_mail, true)
	elif not net.is_mail_pending():
		mail_panel.show_offline()


## Skrzynka z serwera: zwój przy portrecie i lista w otwartym panelu.
func _on_mail_loaded(messages: Array[MailNet.Message], ok: bool) -> void:
	if ok:
		_mail = messages
		_mail_loaded = true
		_update_mail_news()
	if mail_panel.visible:
		mail_panel.set_messages(messages, ok)


func _update_mail_news() -> void:
	hud.mail_news = MailNet.has_news(_mail)
	ruler_panel.mail_news = hud.mail_news
	hud.queue_redraw()


## Otwarta wiadomość: odczyt idzie na serwer w tle.
func _on_mail_read(message_id: int) -> void:
	if net != null:
		net.mark_mail_read(message_id)
	_update_mail_news()


## Odbierz w poczcie: nagrodę daje dopiero serwer (`mail_claim`). Wolne miejsce w magazynie liczy
## z ostatniego zapisu zamku, więc odbiór czeka na ten zapis (CastleWait).
func _on_mail_claim(message_id: int) -> void:
	if net == null or _mail_wait.is_waiting():
		mail_panel.claim_failed(SupabaseClient.NETWORK_ERROR)
		return
	_tick()
	_save()
	_mail_wait.start(net, Time.get_ticks_msec(), _request_mail_claim.bind(message_id))


func _request_mail_claim(message_id: int) -> void:
	if not net.claim_mail(message_id):
		mail_panel.claim_failed(SupabaseClient.NETWORK_ERROR)


## Stan skrzyni złota z serwera (#372, Kopalnia złota #1036): skrzynia obok portretu od 1 zł; bez sieci zostaje ostatni
## znany stan.
func _on_tax_loaded(status: TaxNet.Status, ok: bool) -> void:
	if not ok:
		return
	_tax = status
	_tax_known = true
	hud.tax_gold = status.total() if status != null else 0
	# podatek Poborcy (#1037): kara morale załogi w obronie własnego zamku według stawki z serwera
	grid.tax_percent = status.percent if status != null else 0
	if _selected_id != 0:
		_refresh_card()


## Skrzynia przy portrecie (#372): złoto daje dopiero serwer (`tax_claim`).
func _on_tax_pressed() -> void:
	if net == null or not net.claim_tax():
		hud.message = TaxNet.error_text("network")


## Stawka podatku na karcie Poborcy (#1037): pierwsze dotknięcie uzbraja (zmiana blokuje następną na 24 h), drugie
## wysyła do serwera (`tax_set`). Stawkę, blokadę i zamknięcie okresu sprawdza serwer.
func _on_tax_percent_pressed(percent: int, confirmed: bool) -> void:
	if _tax == null:
		hud.message = TaxNet.error_text("network")
		return
	if percent == _tax.percent:
		hud.message = TaxNet.error_text("tax_unchanged")
		return
	var wait := _tax.change_ms(Time.get_ticks_msec())
	if wait > 0:
		hud.message = Lang.t("Podatek zmienisz za %s") % Hud.format_time(wait)
		return
	if not confirmed:
		hud.card_tax_armed = percent
		hud.message = Lang.t("Podatek %s: morale %+d. Dotknij jeszcze raz") % [Hud.tax_label(percent),
				-percent * BattleConfig.TAX_MORALE_PER_PERCENT]
		return
	if net == null or not net.set_tax_percent(percent):
		hud.message = TaxNet.error_text("network")


## Odpowiedź `tax_set` (#1037): stan skrzyni z nową stawką i blokadą przychodzi z następnym `tax_status`.
func _on_tax_percent_set(percent: int, error: String) -> void:
	if not error.is_empty():
		hud.message = TaxNet.error_text(error)
		return
	hud.message = Lang.t("Podatek %s, następna zmiana za %d h") % [Hud.tax_label(percent), TaxCollector.cooldown_hours()]
	if net != null:
		net.refresh_tax()


## Odpowiedź `tax_claim`: złoto przychodzi z najbliższym zapisem zamku (loot_applied), więc zapis idzie od razu.
func _on_tax_claimed(claim: Dictionary, error: String) -> void:
	if not error.is_empty():
		hud.message = TaxNet.error_text(error)
		return
	_tick()
	hud.tax_gold = 0
	_tax_reward_due = true
	_save()
	if net != null:
		net.flush()


## Odpowiedź `mail_claim`: nagroda przychodzi z najbliższym zapisem zamku (loot_applied), więc zapis idzie od razu.
func _on_mail_claimed(claim: Dictionary, error: String) -> void:
	if not error.is_empty():
		mail_panel.claim_failed(error)
		_update_mail_news()
		return
	_tick()
	mail_panel.claim_done(claim)
	_update_mail_news()
	_mail_reward_due = true
	_save()
	if net != null:
		net.flush()


## Sklep z karty Targu (#408): tylko online, katalog z serwera.
func _on_shop_pressed() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	shop_panel.generals = generals
	shop_panel.castle_age = grid.age()
	_shop_look()
	shop_panel.open(economy, queue)
	if net == null or not net.load_shop():
		shop_panel.show_offline()
	elif _ads_visible():
		shop_panel.set_ads(_ad_catalog, _ad_catalog != null)
		_ads_catalog_due = true
	if purchases != null and purchases.available():
		shop_panel.google_linked = net.is_google_linked()
		shop_panel.season = net.season
		shop_panel.paying = purchases.busy_product() if _pay_after_login.is_empty() else _pay_after_login
		purchases.refresh()
	hud.message = Lang.t("Targ: darmowe oferty")


## Wóz kupca (#268, ADR 0120): ten sam panel co Targ w trybie wozu, tylko online, oferty z serwera w czasie wizyty.
func _on_merchant_pressed() -> void:
	_tick()
	_selected_id = 0
	hud.hide_card()
	_cursor = Rect2i()
	hud.overlay = true
	shop_panel.generals = generals
	shop_panel.castle_age = grid.age()
	shop_panel.ads_on = _ads_visible()
	shop_panel.open_merchant(economy, queue)
	if net == null or not net.load_merchant():
		shop_panel.show_offline()
	hud.message = Lang.t("Wóz kupca: oferty specjalne")


## Wygląd gracza do podglądu kosmetyki w Targu (#1069): władca i zestaw z ostatniego stanu Skarbca.
func _shop_look() -> void:
	shop_panel.ruler = identity.ruler if identity != null else Rulers.DEFAULT
	shop_panel.look_set = _portrait_set()
	shop_panel.look_variant = _portrait_variant()


## „Załóż” na kupionej kosmetyce (#1069): Targ chowa się bez komunikatu zamknięcia, a ekran „Wygląd władcy” przejmuje
## nakładkę (jego Wróć wraca na mapę).
func _on_shop_look(kind: String) -> void:
	shop_panel.visible = false
	_open_ruler_look(RulerLookPanel.Tab.FLAG if kind == ShopNet.COSMETIC_FLAG else RulerLookPanel.Tab.LOOK)


## Pinezka w Targu (#860): przypięte oferty tylko w profilu telefonu.
func _on_shop_pins_changed(pins: Array[int]) -> void:
	var err := PlayerProfile.write_shop_pins(PlayerProfile.PATH, pins)
	if err != OK:
		push_warning("Nie udało się zapisać przypiętych ofert: %s" % error_string(err))


## Odbierz w sklepie: nagrodę daje dopiero serwer (`shop_claim`).
## Generał ze sklepu (#599): miejsce i złoto według telefonu przed zakupem. Serwer sprawdza złoto i trwającą budowę
## w ostatnim zapisie zamku, więc odbiór czeka na ten zapis (CastleWait).
func _on_shop_claim(offer_id: int) -> void:
	var o := ShopPanel.find_offer(shop_panel.groups, offer_id)
	if o != null and o.kind == ShopNet.Kind.GENERAL:
		_tick()
		var problem := generals.buy_problem(o.general, o.price_gold, economy)
		if problem != Generals.Result.OK:
			shop_panel.claim_failed(str({Generals.Result.TAKEN: "already_owned", Generals.Result.FULL: "roster_full"}.get(
					problem, "no_gold")))
			return
	elif o != null and o.price_gold > 0:
		# oferta wozu kupca z ceną (#268) i kosmetyka (#1069): złoto według telefonu, a serwer sprawdza je w zapisie
		# sprzed zakupu
		_tick()
		if economy.amounts[EconomyConfig.Res.GOLD] < o.price_gold:
			shop_panel.claim_failed("no_gold")
			return
	if net == null or _shop_wait.is_waiting():
		shop_panel.claim_failed(SupabaseClient.NETWORK_ERROR)
		return
	_save()
	_shop_wait.start(net, Time.get_ticks_msec(), _request_shop_claim.bind(offer_id))


func _request_shop_claim(offer_id: int) -> void:
	if not net.claim_offer(offer_id):
		shop_panel.claim_failed(SupabaseClient.NETWORK_ERROR)


## Odpowiedź `shop_claim`: odliczanie na karcie, a surowce przychodzą z najbliższym zapisem zamku (loot_applied),
## więc zapis idzie od razu. Skrócenie budowy (#577) gra stosuje od razu do zlecenia w toku; serwer dolicza te
## minuty do czasu budowy przy tym samym zapisie (`private.castle_build_bonus`).
func _on_shop_claimed(claim: Dictionary, error: String) -> void:
	if not error.is_empty():
		var cosmetic := ShopPanel.find_offer(shop_panel.groups, shop_panel.pending_offer)
		shop_panel.claim_failed(error)
		if error == "cooldown" and net != null:
			net.load_shop()  # odliczanie z serwera
		elif cosmetic != null and cosmetic.kind == ShopNet.Kind.COSMETIC and net != null:
			if error == "already_owned":
				net.load_treasury()  # element już w kolekcji (np. od admina): „Wygląd władcy” go pokaże
			elif error == "offer_unavailable":
				net.load_shop()  # oferta zniknęła z Targu
		elif error in ["bought", "offer_unavailable"] and shop_panel.merchant and net != null:
			net.load_merchant()  # stan wozu z serwera (kupione, odjazd)
		return
	_tick()
	var from_merchant := shop_panel.merchant
	shop_panel.claim_done(claim, _now_ms())
	if from_merchant and int(claim.get("price_gold", 0)) > 0 and int(claim.get("kind", -1)) != ShopNet.Kind.GENERAL:
		_merchant_due = true  # towar i cena przychodzą razem w zmianie zapasów
	if int(claim.get("kind", ShopNet.Kind.RESOURCE)) == ShopNet.Kind.COSMETIC:
		# kosmetyka (#1069): odblokowanie zapisał serwer, więc kolekcja przychodzi ze Skarbca; cenę zdejmuje serwer
		# przy zapisie poniżej (loot_applied), a nic nie zakłada się samo
		_cosmetic_paid_due = true
		hud.message = ShopNet.reward_text(claim)
		if net != null:
			net.load_treasury()
			net.load_shop()  # „owned” z serwera

	elif int(claim.get("kind", ShopNet.Kind.RESOURCE)) == ShopNet.Kind.GENERAL:

		# generał ze sklepu (#599): gra dopisuje go, a cenę zdejmuje serwer przy zapisie poniżej (loot_applied)
		generals.add_bought(int(claim.get("general", -1)))
		_general_paid_due = true
		hud.message = ShopNet.reward_text(claim)
	elif int(claim.get("kind", ShopNet.Kind.RESOURCE)) == ShopNet.Kind.BUILD:
		queue.speed_up(int(claim.get("build_minutes", 0)) * 60000, _now_ms())
		hud.message = Lang.t("Sklep:") + " " + ShopNet.reward_text(claim)
		_tick()  # ukończenie budowy nadpisuje komunikat
	else:
		_shop_reward_due = true
	_save()
	if net != null:
		net.flush()


# --- Zakupy w Google Play (#894, ADR 0167) ----------------------------------------------------------

func _add_purchases() -> void:
	purchases = PlayPurchases.new()
	add_child(purchases)
	purchases.setup(net)
	purchases.catalog_changed.connect(_on_paid_catalog)
	purchases.settled.connect(_on_purchase_settled)


func _on_paid_catalog(catalog: BillingNet.Catalog) -> void:
	if shop_panel.visible and not shop_panel.merchant:
		shop_panel.season = net.season
		shop_panel.set_paid(catalog)


func _on_pay_requested(o: ShopNet.Offer) -> void:
	if not purchases.buy(o, Time.get_ticks_msec()):
		shop_panel.pay_done(BillingNet.text("google"))


## „Kup” bez konta Google: wybór konta, a potem okienko zakupu (_show_google_result).
func _on_pay_login(o: ShopNet.Offer) -> void:
	_pay_after_login = o.pay_key()
	_on_google_requested()


## Wynik zakupu. Złota telefon nie dolicza: przychodzi z najbliższym zapisem zamku (`loot_applied`), więc zapis idzie od razu.
## Kupiony władca (#1217) przychodzi ze stanem władców, a portret (#1357) i dekoracje (#1069) ze Skarbca.
func _on_purchase_settled(code: String, gold: int, own: bool, product: String) -> void:
	var paid := code == "granted" or (code == "already" and own)
	var ruler := BillingNet.ruler_of(product)
	var item := BillingNet.bought_name(product)
	var bought := "+%d %s" % [gold, EconomyConfig.SHORT_NAMES[EconomyConfig.Res.GOLD]] if item.is_empty() else item
	var text := "%s %s" % [Lang.t(ShopPanel.BOUGHT_STATUS), bought] if paid else BillingNet.text(code, product)
	if own:
		shop_panel.pay_done(text)
	if code == "wrong_account":
		# za długie na pasek komunikatów; w otwartym Targu pokazał je już pay_done
		_other_castle_due = not (own and shop_panel.visible and not shop_panel.merchant)
		return
	if paid or code != "already":
		hud.message = text
	if not ruler.is_empty():
		if paid or code == "already":
			net.load_rulers()
			net.load_treasury()
		return
	if BillingNet.is_decoration(product):
		if paid or code == "already":
			net.load_treasury()
		return
	if paid or code == "already":
		if code == "granted":
			_purchase_gold += gold
		elif _purchase_gold == 0:
			_purchase_gold = gold  # złoto z powiadomienia Google mogło już dotrzeć: wtedy kwota nie pasuje do łupu
		_save()
		net.flush()


## Czy zmiana zapasów `got` to dokładnie kupione złoto `expected`, a nie łup, który przyszedł po nim.
static func is_purchase_gold(got: Array[int], expected: int) -> bool:
	return expected > 0 and got == ([0, 0, 0, expected] as Array[int])


func _on_shop_long_text(text: String) -> void:
	if shop_panel.visible:
		info_popup.open(Lang.t("Targ"), PackedStringArray([text]))


func _pump_other_castle_notice() -> void:
	if not _other_castle_due or not _can_show_notice() or info_popup.visible or is_instance_valid(_title_layer):
		return
	_other_castle_due = false
	info_popup.open("Google Play", PackedStringArray([BillingNet.text("wrong_account")]))


# --- Reklamy z nagrodą (#33, ADR 0074) --------------------------------------------------------------

func _add_rewarded() -> void:
	rewarded = RewardedAds.new()
	add_child(rewarded)
	rewarded.setup(net)
	rewarded.finished.connect(_on_ad_finished)
	rewarded.privacy_finished.connect(_on_ad_privacy_finished)
	rewarded.privacy_updated.connect(_refresh_ad_privacy)
	settings_panel.ad_privacy_requested.connect(_on_ad_privacy_requested)
	_refresh_ad_privacy()  # stan zapisany przez UMP na telefonie (offline zostaje)
	rewarded.refresh_privacy()  # ADR 0153: co uruchomienie, bez formularza i bez Mobile Ads
	net.ads_loaded.connect(_on_ads_loaded)
	net.boosts_loaded.connect(_on_boosts_loaded)
	net.flags_loaded.connect(_on_flags_for_ads)


## Przycisk Prywatność reklam w Ustawieniach tylko tam, gdzie UMP go wymaga (ADR 0153).
func _refresh_ad_privacy() -> void:
	settings_panel.ad_privacy_shown = rewarded.privacy_required()


## Prywatność reklam z Ustawień: formularz Google UMP (wtyczka); w trakcie reklamy tylko komunikat. Komunikaty idą
## do podpowiedzi Ustawień, bo `hud.message` jest pod okienkiem.
func _on_ad_privacy_requested() -> void:
	if not rewarded.show_privacy_options():
		settings_panel.show_ad_privacy_result(Lang.t(SettingsPanel.AD_PRIVACY_AD_RUNNING))


## Formularz zgód zamknięty (#945): po pokazanym „Wybór zapisany”, bez formularza (nie wymagany, błąd UMP) kod
## z AdNet.ERROR_TEXT. Stan zgód mógł się zmienić, więc przycisk ocenia się od nowa.
func _on_ad_privacy_finished(error: String) -> void:
	settings_panel.show_ad_privacy_result(Lang.t(SettingsPanel.AD_PRIVACY_SAVED) if error.is_empty() else AdNet.error_text(error))
	_refresh_ad_privacy()


## Czy gra pokazuje reklamy: flaga `ads` z panelu admina i wtyczka z eksportu (telefon z Androidem).
func _ads_visible() -> bool:
	return net != null and rewarded != null and net.is_feature_active(AdNet.FLAG) and rewarded.available()


## Zaległe pobrania reklam (okna ×2, katalog) po jednym, gdy kanał reklam jest wolny i reklama nie trwa.
func _pump_ads() -> void:
	if net == null or rewarded == null or rewarded.busy() or net.is_ads_pending() or not net.is_online():
		return
	if _boosts_due:
		_boosts_due = not net.load_boosts()
	elif _ads_catalog_due:
		_ads_catalog_due = not net.load_ads()


func _on_ads_loaded(catalog: AdNet.Catalog, ok: bool) -> void:
	if ok:
		_ad_catalog = catalog
	if shop_panel.visible and _ads_visible():
		shop_panel.set_ads(_ad_catalog, _ad_catalog != null)
	_refresh_queue_ad()
	_refresh_ad_seal()
	_refresh_card_guard()
	if target_picker.visible:
		_refresh_scout_lines()


## Flagi z serwera po wejściu online (#33): włączona flaga `ads` bez katalogu ofert pobiera go dla pieczęci.
func _on_flags_for_ads(ok: bool) -> void:
	if ok and _ad_catalog == null and _ads_visible():
		_ads_catalog_due = true


## Pieczęć reklamy pod portretem (#33): ukryta bez reklam, katalogu albo ofert pieczęci (ADR 0128), błyszczy
## z ofertą do obejrzenia, przygaszona bez niej (ShopPanel.quick_ad_offer według stanu telefonu; rozstrzyga serwer).
func _refresh_ad_seal() -> void:
	if _ad_catalog == null or _ad_catalog.seal_offers.is_empty() or not _ads_visible():
		hud.ad_seal = Hud.AdSeal.HIDDEN
		return
	var o := ShopPanel.quick_ad_offer(_ad_catalog, economy.amounts, economy.capacities, not queue.orders.is_empty())
	hud.ad_seal = Hud.AdSeal.READY if o != null else Hud.AdSeal.SPENT


## Dotknięcie pieczęci (#33): od razu reklama za pierwszą wolną ofertę pieczęci, bez wyboru nagrody i bez
## zużywania ofert Targu (ADR 0128).
func _on_ad_seal_pressed() -> void:
	if rewarded != null and rewarded.busy():
		hud.message = Lang.t("Poczekaj na koniec reklamy")
		return
	_tick()
	var o := ShopPanel.quick_ad_offer(_ad_catalog, economy.amounts, economy.capacities, not queue.orders.is_empty())
	if o == null:
		hud.message = Lang.t(AD_SEAL_EMPTY)
		return
	_on_ad_requested(o.id, -1)


## Pieczęć talonu w Wyprawie (#636): reklama za ofertę talonu; wynik w _on_ad_finished.
func _on_scout_ad_pressed() -> void:
	_watch_pvp_ad(_ad_catalog.scout_ad() if _ad_catalog != null else AdNet.PvpAd.HIDDEN,
			_ad_catalog.scout_offer if _ad_catalog != null else null)


## Pieczęć ochrony w rogu karty Magazynu (#638): reklama za ofertę ochrony; wynik w _on_ad_finished.
func _on_guard_ad_pressed() -> void:
	_watch_pvp_ad(_ad_catalog.guard_ad(_now_ms()) if _ad_catalog != null else AdNet.PvpAd.HIDDEN,
			_ad_catalog.guard_offer if _ad_catalog != null else null)


## Reklama za nagrodę PvP `offer` w stanie `state` (AdNet.PvpAd); limit i warunki rozstrzyga serwer.
func _watch_pvp_ad(state: int, offer: ShopNet.Offer) -> void:
	if rewarded != null and rewarded.busy():
		hud.message = Lang.t("Poczekaj na koniec reklamy")
		return
	if offer == null or state != AdNet.PvpAd.READY:
		hud.message = Lang.t(AD_PVP_SPENT)
		return
	_on_ad_requested(offer.id, -1)


## Pieczęć ochrony w rogu karty Magazynu (#638, ADR 0144): od poziomu 1, z reklamami; w trakcie ochrony jej czas.
## Zamek, który sam chroni co najmniej tyle samo (G11, Magazyn kazamatowy, ADR 0233), pieczęci nie widzi.
func _refresh_card_guard() -> void:
	var guard: int = AdNet.PvpAd.HIDDEN
	if _selected_id != 0 and _ad_catalog != null and _ads_visible() \
			and int(grid.kinds.get(_selected_id, -1)) == BuildingTypes.Kind.WAREHOUSE \
			and int(grid.levels.get(_selected_id, 0)) >= 1 \
			and BattleResult.protected_percent(grid, research) < AdNet.GUARD_PROTECTED_PERCENT:
		guard = _ad_catalog.guard_ad(_now_ms())
	var text := Lang.t(AD_GUARD_LEFT) % Hud.format_time(_ad_catalog.guard_left_ms(_now_ms())) \
			if guard == AdNet.PvpAd.ACTIVE else ""
	if guard != hud.card_guard or text != hud.card_guard_text:
		hud.card_guard = guard
		hud.card_guard_text = text
		hud.queue_redraw()


## Okna ×2 z serwera: produkcja do teraz po starych oknach, dalej po nowych.
func _on_boosts_loaded(boosts: Array[PackedInt64Array], ok: bool) -> void:
	if not ok:
		return
	_tick()
	economy.set_boosts(boosts)
	_save()


## Przycisk Reklama w Kolejce: oferta skrócenia z wolnym limitem, gdy reklamy są widoczne.
func _refresh_queue_ad() -> void:
	queue_panel.ad_offer = _ad_catalog.speedup_offer() if _ad_catalog != null and _ads_visible() else null
	queue_panel.ad_busy = rewarded != null and rewarded.busy()


## Gracz chce obejrzeć reklamę za ofertę `offer_id` (`resource`: surowiec ×2 albo -1).
func _on_ad_requested(offer_id: int, resource: int) -> void:
	if rewarded == null or not rewarded.watch(offer_id, resource):
		_on_ad_finished(offer_id, {}, "too_many_pending")
		return
	if rewarded.busy():
		hud.message = Lang.t("Reklama...")


## Wynik reklamy z serwera: nagrodę gra pokazuje i stosuje dopiero po potwierdzeniu SSV. Surowce przychodzą
## z najbliższym zapisem zamku (`loot_applied`), skrócenie budowy gra stosuje od razu do zlecenia w toku (serwer
## dolicza te minuty do czasu budowy przez `castle_build_bonus`), a okno ×2 przychodzi z `castle_boosts`.
func _on_ad_finished(offer_id: int, claim: Dictionary, error: String) -> void:
	queue_panel.ad_busy = false
	if not error.is_empty():
		if shop_panel.visible:
			shop_panel.ad_failed(error)
			if shop_panel.merchant and error in ["bought", "offer_unavailable"] and net != null:
				net.load_merchant()  # stan wozu z serwera (odebrane, odjazd)
		hud.message = AdNet.error_text(error)
		_ads_catalog_due = _ads_visible()
		return
	_tick()
	var pvp := _ad_catalog.kind_of(offer_id) if _ad_catalog != null else -1
	if _ad_catalog != null:
		_ad_catalog.note_granted(offer_id, _now_ms())
	if pvp == ShopNet.Kind.SCOUT_VOUCHER or pvp == ShopNet.Kind.WAREHOUSE_GUARD:
		# nagrody PvP (ADR 0144) żyją na serwerze: talon zużywa zwiad, ochronę liczy łup z ataku
		hud.message = Lang.t(AD_VOUCHER_GRANTED) if pvp == ShopNet.Kind.SCOUT_VOUCHER \
				else Lang.t(AD_GUARD_GRANTED) % [AdNet.GUARD_PROTECTED_PERCENT, AdNet.GUARD_HOURS]
		_refresh_card_guard()
		if target_picker.visible:
			_refresh_scout_lines()
		return
	if shop_panel.visible:
		shop_panel.ad_done(offer_id, claim)
	_refresh_queue_ad()
	match int(claim.get("kind", -1)):
		ShopNet.Kind.BUILD, ShopNet.Kind.BUILD_PERCENT:
			queue.speed_up(int(claim.get("build_minutes", 0)) * 60000, _now_ms())
			hud.message = Lang.t(AD_REWARD_PREFIX) + ShopNet.reward_text(claim)
			_tick()  # ukończenie budowy nadpisuje komunikat
		ShopNet.Kind.BOOST:
			_boosts_due = true
			hud.message = Lang.t(AD_REWARD_PREFIX) + ShopNet.reward_text(claim)
		ShopNet.Kind.RESOURCE, ShopNet.Kind.BUNDLE:
			_ad_reward_due = true
			hud.message = Lang.t("Nagroda za reklamę przyznana")
		_:
			# serwer przyznał nagrodę, ale bez czytelnej kopii: stan i tak przyjdzie z serwera
			_boosts_due = true
			hud.message = Lang.t("Nagroda za reklamę przyznana")
	_save()
	if net != null:
		net.flush()


## Linie okienka władcy: kto rządzi którym zamkiem i jakie ma premie postaci (domyślny żadnych).
static func ruler_info(id: PlayerProfile.Identity) -> PackedStringArray:
	var innate := Rulers.innate_perk(id.ruler)
	return PackedStringArray([
		Lang.t("Gracz: %s") % id.player_name,
		Lang.t("Zamek: %s") % id.castle_name,
		Lang.t("Premie: brak") if innate.is_empty() else Lang.t("Premie: %s") % innate,
	])


func _on_overlay_closed() -> void:
	hud.overlay = false
	hud.message = Lang.t(DEFAULT_MESSAGE)
	_maybe_open_gift()


# --- Dar władcy (#49, ADR 0119) ----------------------------------------------------------------

## Stan daru z serwera: ikona przy portrecie (kropka, gdy dar czeka), okno samo raz na dobę serwera, a czekające
## przyspieszenie idzie do budowy w toku. Bez sieci zostaje ostatni znany stan.
func _on_gift_loaded(status: LoginRewardNet.Status, ok: bool) -> void:
	if not ok:
		if _gift == null:
			hud.gift = 0
		return
	_gift = status
	hud.gift = 2 if status.can_claim() else 1
	if login_reward_panel.visible:
		login_reward_panel.set_status(status)
	if status.build_pending > 0 and not queue.orders.is_empty() and _gift_build_at < 0 and not _gift_build_wait:
		_gift_build_at = Time.get_ticks_msec()
	_maybe_open_gift()


## Okno otwiera się samo przy pierwszym wejściu online w danej dobie serwera, gdy dar czeka (dzień zapisany
## w profilu, więc drugi raz tej doby już nie), i nie przykrywa bitwy, onboardingu ani innego ekranu.
func _maybe_open_gift() -> void:
	if _gift == null or not _gift.can_claim() or _gift.day_key.is_empty() or identity == null:
		return
	if net != null and net.is_castle_refused():
		return
	if not _can_show_notice() or PlayerProfile.read_gift_day(PlayerProfile.PATH) == _gift.day_key:
		return
	var err := PlayerProfile.write_gift_day(PlayerProfile.PATH, _gift.day_key)
	if err != OK:
		push_warning("Nie udało się zapisać dnia Daru władcy: %s" % error_string(err))
	_open_gift()


## Ikona przy portrecie albo samo okno po wejściu: stan z ostatniej odpowiedzi, odświeżany przy otwarciu.
func _open_gift() -> void:
	_tick()
	_deselect()
	hud.overlay = true
	var online := net != null and net.is_online()
	login_reward_panel.set_refused(net != null and net.is_castle_refused())
	login_reward_panel.open(_gift, online, _gift_overflow())
	hud.message = Lang.t(LoginRewardPanel.TITLE)
	if online:
		net.refresh_login_reward()


## Czy któreś pole może przepełnić magazyn albo zbrojownię (okno uprzedza przed odbiorem).
func _gift_overflow() -> bool:
	if _gift == null:
		return false
	return LoginRewardNet.overflow_warning(_gift.fields, economy.amounts, economy.capacities, goods.amounts)


## Zakręć / Odbierz: zamek idzie najpierw na serwer (dar wymaga zapisanego zamku), losuje tylko serwer.
func _on_gift_claim() -> void:
	_tick()
	_save()
	if net == null or _gift_claim_wait.is_waiting():
		login_reward_panel.claim_done(null, "network")
		return
	_gift_claim_wait.start(net, Time.get_ticks_msec(), _request_gift_claim)


func _request_gift_claim() -> void:
	if not net.claim_login_reward():
		login_reward_panel.claim_done(null, "network")


## Wynik odbioru: koło kręci się do pola z serwera. Surowce, złoto i towary przychodzą z najbliższym zapisem
## zamku (`loot_applied`, `goods_applied`), minuty przyspieszenia gra stosuje od razu do zlecenia w toku.
func _on_gift_claimed(won: LoginRewardNet.Result, error: String) -> void:
	login_reward_panel.claim_done(won, error)
	if not error.is_empty():
		if login_reward_panel.visible:
			return
		hud.message = LoginRewardNet.error_text(error)
		return
	_tick()
	hud.gift = 1
	_gift_reward_due = won.amounts.any(func(n: int) -> bool: return n > 0)
	if won.build_minutes > 0:
		queue.speed_up(won.build_minutes * 60000, _now_ms())
		_tick()
	_save()
	if net != null:
		net.flush()


## Zlecona budowa: czekające przyspieszenie daru idzie do niej, gdy zapis zamku dojdzie na serwer.
func _schedule_gift_build() -> void:
	_gift_build_wait = false
	if net != null and _gift != null and _gift.build_pending > 0 and _gift_build_at < 0:
		_gift_build_save.start(net, Time.get_ticks_msec(), func() -> void: _gift_build_at = Time.get_ticks_msec())


## Co klatkę: próba przyłożenia czekającego przyspieszenia, gdy zamek ze zleceniem jest na serwerze.
func _pump_gift() -> void:
	if _gift_build_at < 0 or Time.get_ticks_msec() < _gift_build_at or net == null or not net.is_online():
		return
	if _gift == null or _gift.build_pending <= 0 or queue.orders.is_empty():
		_gift_build_at = -1
		return
	if net.apply_login_reward_build():
		_gift_build_at = -1


## Czekające przyspieszenie zastosowane przez serwer: te same minuty skracają zlecenie w toku na telefonie.
## Bez budowy na serwerze (zapis jeszcze nie doszedł) próba wraca przy następnym zleceniu albo stanie daru.
func _on_gift_built(minutes: int, error: String) -> void:
	if error == "no_build":
		_gift_build_wait = true
	if not error.is_empty() or minutes <= 0:
		return
	_tick()
	queue.speed_up(minutes * 60000, _now_ms())
	hud.message = Lang.t(GIFT_REWARD_PREFIX) + Lang.t("Budowa %s") % ShopNet.build_text(minutes)
	if _gift != null:
		_gift.build_pending = 0
	_tick()
	_save()


# --- Jeńcy (#1424, ADR 0256) --------------------------------------------------------------------------

## Stan jeńców z serwera: pas w Kolejce, zapowiedź na Wyprawie i jeńcy z ostatniego ataku w otwartym oknie wyniku,
## a po weryfikacji, gdy okno już zamknięte, na pasku.
func _on_captives_loaded(status: CaptivesNet.Status) -> void:
	var before := queue_panel.captives
	queue_panel.captives = status
	target_picker.captives = status
	target_picker.queue_redraw()
	if status == null:
		_captives_wait.cancel()
		queue_panel.captives_busy = false
		return
	if result_panel.show_captives(status.last_attack, status.last_gain):
		return
	if before != null and before.last_attack != status.last_attack and status.last_gain > 0 and not hud.overlay:
		hud.message = CaptivesNet.gain_text(status.last_gain)


## Jeńcy do budowy: serwer musi najpierw znać zlecenie i złoto, więc żądanie czeka na zapis zamku.
func _on_captives_requested(count: int) -> void:
	if net == null or not net.is_online():
		_on_captives_sent(0, SupabaseClient.NETWORK_ERROR)
		return
	_tick()
	if economy.amounts[EconomyConfig.Res.GOLD] < CaptivesNet.SEND_GOLD and not net.has_captives_retry():
		_on_captives_sent(0, "no_gold")
		return
	_captives_wait.start(net, Time.get_ticks_msec(), _send_captives.bind(count))


func _send_captives(count: int) -> void:
	if not net.send_captives(count):
		_on_captives_sent(0, SupabaseClient.NETWORK_ERROR)


## Praca jeńców policzona przez serwer: te same minuty skracają budowę w toku na telefonie. Cenę zdejmuje serwer przy
## zapisie, który idzie od razu (`loot_applied`).
func _on_captives_sent(minutes: int, error: String) -> void:
	queue_panel.captives_busy = false
	if not error.is_empty():
		hud.message = CaptivesNet.error_text(error)
		return
	_tick()
	queue.speed_up(minutes * 60000, _now_ms())
	hud.message = Lang.t(CaptivesNet.SENT_TEXT) % ShopNet.build_text(minutes)
	_tick()
	_save()
	net.flush()


func _on_research_requested(code: String) -> void:
	_tick()
	var result := research.start(code, grid.age(), economy, _now_ms(), grid)
	if result == Research.Result.NO_BUILDING:
		hud.message = Research.building_hint(code)
	elif result == Research.Result.OK and research.queue.has(code):
		hud.message = Lang.t("Do kolejki: %s") % ResearchPanel.title_of(research, code, true)
		_save()
	elif result == Research.Result.OK:
		hud.message = Lang.t("Badanie: %s, %s") % [ResearchPanel.title_of(research, code, true), Hud.format_time(research.job_of(code).duration_ms)]
		_save()
	else:
		hud.message = Lang.t(Research.MESSAGES[result])


## Anulowanie czekającego badania (#527, ADR 0102): koszt wraca od razu.
func _on_research_cancel(code: String) -> void:
	_tick()
	var result := research.cancel(code, economy)
	hud.message = Lang.t("Anulowano: %s") % ResearchPanel.title_of(research, code, true) \
			if result == Research.Result.OK else Lang.t(Research.MESSAGES[result])
	if result == Research.Result.OK:
		_save()


## Zakup miejsca kolejki badań za złoto (#527, ADR 0102): od razu, cena stoi na przycisku.
func _on_research_buy_slot() -> void:
	_tick()
	var price := research.next_slot_price()
	var result := research.buy_slot(economy)
	if result != Research.Result.OK:
		hud.message = Lang.t(Research.MESSAGES[result])
		return
	hud.message = Lang.t("Nowe miejsce w kolejce badań za %d Zł, czeka %d") % [price, research.waiting_capacity()]
	_save()


## Wybór doktryny zamku w panelu badań (#107, ADR 0047): pierwszy darmowy, potem 100 zł i blokada 8 h.
## Telefon odejmuje opłatę od razu, a serwer przyjmuje zmianę tylko z pokryciem i poza blokadą.
func _on_doctrine_requested(target: int) -> void:
	_tick()
	var now := _now_s()
	var price := doctrine.price()
	var result := doctrine.choose(target, research, economy, now)
	hud.message = CastleDoctrine.message(result, target, doctrine.cooldown_left_s(now))
	if result != CastleDoctrine.Result.OK:
		return
	grid.doctrine = doctrine.active
	if price > 0:
		hud.message += " " + Lang.t("za %d Zł") % price
	_save()
	queue_redraw()


func _refresh_card() -> void:
	if not grid.buildings.has(_selected_id):
		_deselect()
		return
	var kind := grid.kinds[_selected_id]
	var level := grid.levels[_selected_id]
	var pending := queue.has_order(_selected_id)
	var status := BuildConfig.level_status(kind, level) if BuildingTypes.has_levels(kind) else ""
	if kind == BuildingTypes.Kind.KEEP:
		status = keep_status(level)
	elif kind == BuildingTypes.Kind.MANOR:
		# Dwór ma jeden poziom na epokę (ADR 0123): karta pokazuje samą epokę
		status = Ages.age_name(Ages.of_level(level))
	if pending:
		status = Lang.t("budowa %s") % Hud.format_time(queue.remaining_ms(_selected_id, _now_ms()))
	elif ruins.is_ruined(_selected_id, _now_ms()):
		# w rogu sam czas do końca odbudowy (#989), co odbudowa znaczy, mówi pierwsza linia treści
		status = Hud.format_time(ruins.remaining_ms(_selected_id, _now_ms()))
	var can_upgrade := not pending and level < BuildConfig.max_level(kind, grid.manor_level()) \
			and BuildQueue.missing_techs(kind, BuildConfig.next_level(kind, level), research).is_empty()
	var middle_enabled := pending or not BuildingTypes.is_unique(kind)
	hud.card_generals = level >= 1 and kind == BuildingTypes.Kind.MANOR
	hud.card_no_demolish = not pending and BuildingTypes.is_unique(kind)
	hud.card_help = level >= 1 and not InfoPopup.help_tabs(kind, grid.age()).is_empty()
	hud.card_pve = level >= 1 and kind == BuildingTypes.Kind.WATCHTOWER
	hud.card_seal = level >= 1 and kind == BuildingTypes.Kind.SEAL_HOUSE
	hud.card_scouts = level >= 1 and kind == BuildingTypes.Kind.SCOUT_HOUSE
	hud.card_plain = plain_card(kind, pending)
	hud.card_show_all = KindHighlight.can_show(kind) and KindHighlight.ids_of(grid, kind).size() > 1
	hud.card_veterans = veteran_quarters_visible(kind, pending, net.legacy if net != null else null)
	# podatek Poborcy (#1037): stawki w rogu karty gotowego Poborcy, gdy telefon zna stan z serwera
	var tax_card := kind == BuildingTypes.Kind.TAX_COLLECTOR and level >= 1 and not pending and _tax != null
	hud.card_tax = _tax.percent if tax_card else -1
	hud.card_tax_locked = tax_card and _tax.change_ms(Time.get_ticks_msec()) > 0
	hud.card_check_disabled = seal_check.is_busy()
	hud.card_seal_disabled = not seal_check.has_selection()
	# odcinek wału albo palisady (#371): karta całego odcinka, koszt ulepszenia to suma kratek
	var length := grid.segment_ids(_selected_id).size()
	hud.card_info = upgrade_info(kind, level, grid.manor_level(), pending, grid.ruler_perk, length, grid.ruler,
			grid.build_time_cut)
	hud.card_output = card_output(kind, level, research, grid.age(), GoldMine.bonus_of(grid), GoldMine.level_of(grid))
	hud.card_info_missing = PackedStringArray() if pending or level >= BuildConfig.max_level(kind, Ages.MAX_TOTAL_LEVEL) \
			else Hud.missing_tokens(BuildConfig.segment_cost(kind, BuildConfig.next_level(kind, level), length), economy.amounts)
	_mine_risk.clear()
	if hud.card_seal and not pending:
		var state := seal_card_info(seal_check, _now_ms())
		var unguarded := _unguarded_walls()
		var mines := mine_card_info(seal_check, research, unguarded.size())
		if not mines.is_empty():
			_mine_risk = unguarded
			state += "\n" + mines
		hud.card_info = state_card_info(state, kind, level, hud.card_info)
	elif kind == BuildingTypes.Kind.TAX_COLLECTOR and level >= 1 and not pending:
		# skrzynia Poborcy (#372): stan z serwera, odbiór przy portrecie władcy
		hud.card_info = TaxNet.card_info(_tax, TaxCollector.rate(grid.age()), Time.get_ticks_msec(), _tax_known)
		var tax_line := TaxNet.tax_card_info(_tax, Time.get_ticks_msec())
		if not tax_line.is_empty():
			hud.card_info += "\n" + tax_line
		hud.card_info_missing = PackedStringArray()
	elif kind == BuildingTypes.Kind.GOLD_MINE and level >= 1 and not pending:
		# Kopalnia złota (#1036): złoto w skrzyni z serwera, pod nim koszt ulepszenia
		hud.card_info = state_card_info(TaxNet.mine_card_info(_tax, level, Time.get_ticks_msec(), _tax_known,
				GoldMine.bonus_of(grid)), kind, level, hud.card_info)
	elif (kind == BuildingTypes.Kind.WAREHOUSE or kind == BuildingTypes.Kind.CASEMATE_STORE) and level >= 1 and not pending:
		# ochrona zapasów przed łupem PvP (ADR 0233), pod nią koszt ulepszenia
		hud.card_info = state_card_info(Lang.t(PROTECTION_INFO) % BattleResult.protected_percent(grid, research),
				kind, level, hud.card_info)
	elif kind == BuildingTypes.Kind.TROPHY:
		hud.card_info = trophy_card_info(grid.trophies.get(_selected_id, Vector3i.ZERO) as Vector3i)
		hud.card_info_missing = PackedStringArray()
	elif kind == BuildingTypes.Kind.SCOUT_HOUSE and level >= 1 and not pending:
		# raport zwiadu jest w budynku (#28): misja w drodze albo ostatni raport, pod nim koszt ulepszenia (#1029)
		hud.card_info = state_card_info(scout_card_info(scouting, _now_ms()), kind, level, hud.card_info)
	var now := _now_ms()
	_card_ruin_s = -1
	if ruins.is_ruined(_selected_id, now):
		hud.card_info = ruin_card_info(kind, ruins.percent_destroyed(_selected_id, now)) + "\n" + hud.card_info
		_card_ruin_s = ruin_second(ruins.remaining_ms(_selected_id, now))
	hud.card_needs = upgrade_needs(kind, level, grid.manor_level(), pending, research)
	hud.card_needs_ok = upgrade_needs_ok(kind, level, grid.manor_level(), pending, research)
	var title := segment_title(BuildingLook.own_full_name(kind, research, level), length)
	if kind == BuildingTypes.Kind.TROPHY:
		var t := grid.trophies.get(_selected_id, Vector3i.ZERO) as Vector3i
		title = TrophyNet.title(t.x, t.z)
	hud.show_card(title, status, can_upgrade, pending, middle_enabled)
	queue_redraw()


## Pierwsze zdanie karty ruiny po ataku PvP (#989): stopień zniszczenia `percent`, a przy budynku z produkcją
## surowców także jej kara (Ruins.PRODUCTION_PERCENT) do końca odbudowy.
static func ruin_card_info(kind: int, percent: int) -> String:
	var out := Lang.t("W odbudowie po ataku: zniszczony w %d%%.") % percent
	if EconomyConfig.BUILDING_PRODUCTION.has(kind):
		out += " " + Lang.t("Produkcja %d%% do końca odbudowy.") % Ruins.PRODUCTION_PERCENT
	return out


## Sekunda odliczania odbudowy na karcie (#989): karta przerysowuje się tylko, gdy ta liczba się zmieni.
static func ruin_second(remaining_ms: int) -> int:
	@warning_ignore("integer_division")
	return (maxi(0, remaining_ms) + 999) / 1000


## Co budynek daje na swoim poziomie `level` (#673), do rzędu „Daje:” karty: surowiec na godzinę (z bonusem
## badań) z ikoną surowca albo towary wytwórcy z ikonami, a Poborca podatkowy (#372) złoto na dobę w epoce zamku
## `age`, Kopalnia złota (#1036) złoto na dobę swojego poziomu z premią Odlewni złota `mine_bonus` (GoldMine.bonus_of),
## a Odlewnia złota (#1038, od poziomu 7 Mennica, #1039) swoją premię na cykl Kopalni, gdy zamek ma gotową Kopalnię złota (`mine_level` ≥ 1),
## a bez niej krótką podpowiedź, że premia potrzebuje Kopalni, a Kantor (#1040) pojemność skrzyni złota w dobach, a jako Bank (#1041) też premię złota. Przed
## ukończeniem (poziom 0) nic.
static func card_output(kind: int, level: int, research: Research = null, age: int = 0, mine_bonus: int = 0,
		mine_level: int = 0) -> Array:
	var out: Array = []
	if level < 1:
		return out
	if kind == BuildingTypes.Kind.TAX_COLLECTOR:
		out.append([Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+%d/24 h" % TaxCollector.rate(age)])
		return out
	if kind == BuildingTypes.Kind.GOLD_MINE:
		out.append([Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+%d/24 h" % GoldMine.gold_per_day(level, mine_bonus)])
		return out
	if kind == BuildingTypes.Kind.GOLD_FOUNDRY:
		if mine_level >= 1:
			out.append([Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, Lang.t("+%d/cykl kopalni") % GoldMine.foundry_bonus(level)])
		else:
			out.append([Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, Lang.t("bez Kopalni złota")])
		return out
	if kind == BuildingTypes.Kind.EXCHANGE:
		out.append([Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, Lang.t("skrzynia %d dób") % TaxCollector.EXCHANGE_CAP_DAYS])
		if level >= BuildingTypes.BANK_LEVEL:
			out.append([Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, Lang.t("+%d%% złota") % TaxCollector.BANK_PERCENT])
		return out
	if EconomyConfig.BUILDING_PRODUCTION.has(kind):
		out.append([Hud.OUTPUT_RES, int((EconomyConfig.BUILDING_PRODUCTION[kind] as Array)[0]),
				"+%d/h" % LevelInfo.production(kind, level, research)])
	var producer: String = GoodsConfig.PRODUCER_KINDS.get(kind, "")
	if producer.is_empty():
		return out
	var seen: Array[int] = []
	for row: Array in GoodsConfig.RECIPES:
		if row[0] != producer or int(row[1]) > level:
			continue
		for good: int in row[5] as Dictionary:
			if not seen.has(good):
				seen.append(good)
				out.append([Hud.OUTPUT_GOOD, good, Lang.t(GoodsConfig.NAMES[good])])
	return out


## Poziom donżonu na karcie (#103, ADR 0027): numer epoki, „poziom 1 / 2 / 3”.
static func keep_status(level: int) -> String:
	return Lang.t("poziom %d") % (Ages.of_level(level) + 1)


## Tytuł karty odcinka wału albo palisady (#371), np. „Palisada (3 kratki)”; pojedyncza kratka bez dopisku.
static func segment_title(name: String, length: int) -> String:
	return name if length < 2 else "%s (%s)" % [name, Hud.segment_label(Hud.Target.LENGTH, length, false)]


## Karta z samym Zamknij (#232): donżon, chyba że ma zlecenie ulepszenia ze starego zapisu, wtedy zwykła karta
## z Anuluj (review #244). Targ i Tablica kart nie mają: dotknięcie otwiera Sklep albo Wieści (#759, #707), a karta
## Tablicy w budowie to zwykła karta z Anuluj.
## Linia karty trofeum (#822): liga i że to ozdoba; trofeum zwycięzcy (#877) zamiast tego miejsce i liga.
static func trophy_card_info(trophy: Vector3i) -> String:
	if trophy.z > 0:
		return Lang.t("%s, liga %s") % [TrophyNet.place_name(trophy.z), TrophyNet.league_name(trophy.y)]
	return Lang.t("Liga %s, ozdoba bez premii") % TrophyNet.league_name(trophy.y)


static func plain_card(kind: int, pending: bool) -> bool:
	return kind == BuildingTypes.Kind.KEEP and not pending


## Czy karta budynku `kind` ma przycisk Kwatery weteranów (#817, ADR 0113): karta Donżonu (plain_card) u gracza
## z co najmniej jedną odblokowaną jednostką dziedzictwa. Bez odblokowania karta zostaje bez zmian.
static func veteran_quarters_visible(kind: int, pending: bool, legacy: LegacyUnits) -> bool:
	return plain_card(kind, pending) and legacy != null and not legacy.unlocked.is_empty()


## Linia karty Komendy umocnień (#199): odliczanie Sprawdź, wynik albo zachęta do sprawdzenia.
static func seal_card_info(check: SealCheck, now_ms: int) -> String:
	if check.is_busy():
		return Lang.t("Sprawdzanie: %s") % Hud.format_time(check.remaining_ms(now_ms))
	if check.revealed:
		if check.gaps.is_empty():
			return Lang.t("Obrona szczelna")
		if check.has_selection():
			return Lang.t(SEAL_SELECTED_INFO)
		return Lang.t("Luki: %d, dotknij luki na mapie") % check.gaps.size()
	return Lang.t(SEAL_HOUSE_INFO)


## Linia karty Kasztelanii o podkopie (#711): po Sprawdź i po O18 liczba odcinków `unguarded`, których nie pilnują
## Kontrminy. Bez O18 pusta, bo gracz nie ma jeszcze czym się bronić.
static func mine_card_info(check: SealCheck, r: Research, unguarded: int) -> String:
	if not check.revealed or not r.is_done(DefensePlan.TASK_TECH[DefensePlan.Task.COUNTERMINE]):
		return ""
	return Lang.t(MINE_RISK_INFO) % unguarded if unguarded > 0 else Lang.t(MINE_SAFE_INFO)


## Linia karty Chaty tropicieli (#28): zwiad w drodze, ostatni raport albo podpowiedź.
static func scout_card_info(s: Scouting, now_ms: int) -> String:
	if s.is_busy():
		return Lang.t("Zwiad: %s, %s") % [s.mission.target_name, Hud.format_time(s.remaining_ms(now_ms))]
	if not s.reports.is_empty():
		return Scouting.report_text(s.reports[-1])
	return Lang.t(SCOUT_HOUSE_INFO)


## Opis karty budynku z własnym stanem (raport Stanicy zwiadu, sprawdzanie Komendy umocnień): `state`, a pod nim
## linia `upgrade` z upgrade_info, żeby gracz widział, ile surowców kosztuje ulepszenie (#1029). Na najwyższym
## poziomie sam stan.
static func state_card_info(state: String, kind: int, level: int, upgrade: String) -> String:
	if level >= BuildConfig.max_level(kind, Ages.MAX_TOTAL_LEVEL):
		return state
	return state + "\n" + upgrade


## Opis karty z kosztem ulepszenia, np. „Ulepsz: 180 Dr 60 Ka 60 Ży, 3:00”. Wymagania są osobno
## (upgrade_needs).
## `length`: liczba kratek odcinka wału albo palisady (#371); koszt i czas to suma kratek.
static func upgrade_info(kind: int, level: int, _manor_level: int, pending: bool,
		perk: int = RulerPerks.Perk.NONE, length: int = 1, ruler: String = "", cut: int = 0) -> String:
	if pending:
		return Lang.t("Trwa budowa")
	if kind == BuildingTypes.Kind.KEEP:
		return Lang.t(KEEP_INFO)
	if kind == BuildingTypes.Kind.MARKET:
		return Lang.t(MARKET_INFO)
	if not BuildingTypes.has_levels(kind):
		return Lang.t(WATCHTOWER_INFO)
	if level >= BuildConfig.max_level(kind, Ages.MAX_TOTAL_LEVEL):
		# Dwór na końcu ostatniej otwartej epoki: następna jeszcze zamknięta (Ages.OPEN_COUNT)
		if kind == BuildingTypes.Kind.MANOR and level < Ages.MAX_TOTAL_LEVEL:
			return Ages.locked_text(Ages.of_level(level) + 1)
		return Lang.t("Najwyższy poziom")
	# poziom 5 → 1 następnej epoki (#34): Dwór się przebudowuje (to jego jedyne ulepszenie, ADR 0123), inne budynki
	# wchodzą w epokę
	var next := BuildConfig.next_level(kind, level)
	var verb := Lang.t("Ulepsz")
	if kind == BuildingTypes.Kind.MANOR:
		verb = Lang.t("Przebuduj")
	elif BuildConfig.is_age_step(kind, next):
		verb = Ages.age_name(BuildConfig.level_age(kind, next))
	return "%s: %s, %s%s" % [verb, Hud.cost_text(BuildConfig.segment_cost(kind, next, length)),
			Hud.time_text(_build_time(kind, next, perk, ruler, cut) * length), BuildQueue.capacity_gain_text(kind, next)]


## Linia karty z wymaganiami następnego poziomu (po teście na telefonie), np. „Wymaga: Dwór w epoce II”;
## pusta, gdy budynek nie ma następnego poziomu albo jest w budowie. Przebudowa Dworu na nową epokę (#34,
## ADR 0123) wymaga technologii kluczowych. Inne budynki wymagają Dworu w epoce poziomu, do którego rosną
## (w swojej epoce rosną do 5 bez Dworu), a Kapliczka na Kaplicę także U3 Wiara (#391).
static func upgrade_needs(kind: int, level: int, manor_level: int, pending: bool,
		research: Research = null) -> String:
	if pending or not BuildingTypes.has_levels(kind) or level >= BuildConfig.max_level(kind, Ages.MAX_TOTAL_LEVEL):
		return ""
	if kind == BuildingTypes.Kind.MANOR:
		var techs := BuildConfig.level_techs(kind, BuildConfig.next_level(kind, level))
		# przebudowa na nową epokę: brakujące technologie z nazwą, a gdy wszystkie są, same kody
		var missing := BuildQueue.missing_techs(kind, BuildConfig.next_level(kind, level), research)
		if missing.is_empty():
			return Lang.t("Wymaga: %s (zbadane)") % ", ".join(techs)
		var names: PackedStringArray = []
		for code in missing:
			names.append("%s %s" % [code, TechTree.tech_name(code)])
		return Lang.t("Wymaga: %s") % ", ".join(names)
	# przebudowa Kapliczki na Kaplicę (#391): najpierw brakująca technologia (U3 Wiara)
	var lacking := BuildQueue.missing_techs(kind, level + 1, research)
	if not lacking.is_empty():
		return Lang.t("Wymaga: %s %s") % [lacking[0], TechTree.tech_name(lacking[0])]
	if level + 1 <= BuildConfig.max_level(kind, manor_level):
		return Lang.t("Wymaga: tylko surowców")
	if BuildConfig.level_age(kind, level + 1) >= Ages.OPEN_COUNT:
		return Ages.locked_text(BuildConfig.level_age(kind, level + 1))
	return Lang.t("Wymaga: Dwór w epoce %s") % TechTree.AGE_NUMERALS[BuildConfig.level_age(kind, level + 1)]


## Czy wymagania następnego poziomu są spełnione (kolor linii „Wymaga:”: zielony albo czerwony).
static func upgrade_needs_ok(kind: int, level: int, manor_level: int, pending: bool,
		research: Research = null) -> bool:
	return pending or (level < BuildConfig.max_level(kind, manor_level)
			and BuildQueue.missing_techs(kind, BuildConfig.next_level(kind, level), research).is_empty())


func _on_upgrade() -> void:
	_tick()
	var result := queue.order_upgrade(grid, economy, _selected_id, _now_ms(), research)
	if result == BuildQueue.Result.OK:
		var o := queue.order_for(_selected_id)
		hud.message = Lang.t("Ulepszanie do poziomu %s, %s") % [BuildConfig.short_level(o.kind, o.level),
				Hud.format_time(o.duration_ms)]
		_save()
	elif result == BuildQueue.Result.NEEDS_MANOR or result == BuildQueue.Result.NEEDS_TECH:
		hud.message = queue.upgrade_hint(grid, _selected_id, research)
	elif result == BuildQueue.Result.NO_RESOURCES:
		# nie samo „za mało surowców”: ile czego brakuje do ulepszenia (całego odcinka muru, #371)
		var kind := grid.kinds[_selected_id]
		var cost := BuildConfig.segment_cost(kind, BuildConfig.next_level(kind, grid.levels[_selected_id]),
				grid.segment_ids(_selected_id).size())
		hud.message = Lang.t("Brakuje na ulepszenie: %s") % Hud.cost_text(Hud.shortfall(cost, economy.amounts))
	else:
		hud.message = Lang.t(BuildQueue.MESSAGES[result])
	_refresh_card()


## Sprawdź szczelność z Komendy umocnień (#199): ~1 min odliczania, potem czerwone luki.
func _on_check_pressed() -> void:
	_tick()
	if not grid.buildings.has(_selected_id) or grid.kinds[_selected_id] != BuildingTypes.Kind.SEAL_HOUSE \
			or grid.levels[_selected_id] < 1:
		hud.message = Lang.t("Najpierw zbuduj Kasztelanię")
		return
	if not seal_check.start(_now_ms()):
		hud.message = Lang.t("Trwa sprawdzanie szczelności")
		_refresh_card()
		return
	hud.message = Lang.t("Sprawdzanie szczelności, %s") % Hud.format_time(SealCheck.DURATION_MS)
	_save()
	_refresh_card()
	queue_redraw()


## Domknij lukę wskazaną przez gracza: zleca odcinek wału/palisady jak zwykła budowa (#199).
func _on_seal_pressed() -> void:
	_tick()
	if not grid.buildings.has(_selected_id) or grid.kinds[_selected_id] != BuildingTypes.Kind.SEAL_HOUSE \
			or grid.levels[_selected_id] < 1:
		hud.message = Lang.t("Najpierw zbuduj Kasztelanię")
		return
	seal_check.prune(grid)
	if not seal_check.revealed:
		hud.message = Lang.t("Najpierw Sprawdź szczelność")
		_refresh_card()
		return
	if seal_check.gaps.is_empty():
		hud.message = Lang.t("Obrona szczelna")
		_refresh_card()
		return
	if not seal_check.has_selection():
		hud.message = Lang.t("Dotknij czerwonej luki na mapie")
		_refresh_card()
		return
	var cell := seal_check.selected
	var kind := grid.wall_kind_for_gap(cell)
	var result := queue.order_build(grid, economy, cell, kind, _now_ms(), research)
	if result == BuildQueue.Result.OK:
		seal_check.prune(grid)
		hud.message = Lang.t("Uszczelnianie: %s, %s") % [BuildingLook.own_name(kind),
				Hud.format_time(_build_time(kind, BuildConfig.start_level(kind), grid.ruler_perk, grid.ruler,
				grid.build_time_cut))]
		_save()
	elif result == BuildQueue.Result.NEEDS_TECH:
		hud.message = _tech_hint(kind)
	else:
		hud.message = queue.message(result)
	_refresh_card()
	queue_redraw()


## Pierwsze dotknięcie Rozbierz (#573): pytanie na pasku, budynek zostaje do drugiego dotknięcia.
func _on_demolish_armed() -> void:
	if not grid.buildings.has(_selected_id):
		hud.cancel_demolish()
		return
	hud.message = Hud.demolish_confirm_text(grid.kinds[_selected_id], grid.levels[_selected_id],
			grid.segment_ids(_selected_id).size(), defense.traps_lost_with(grid, grid.kinds[_selected_id]))
	queue_redraw()


## Środkowy przycisk karty: Anuluj dla budynku w kolejce, inaczej Rozbierz (Dworu i donżonu nie można).
func _on_middle_button() -> void:
	_tick()
	var title := BuildingLook.own_name(grid.kinds[_selected_id])
	var trophy := grid.kinds[_selected_id] == BuildingTypes.Kind.TROPHY
	if queue.has_order(_selected_id):
		queue.cancel(grid, economy, _selected_id, _now_ms())
		_refresh_card()
		hud.message = Lang.t("Anulowano: %s, surowce wróciły") % title
		if grid.market_id() == 0:
			_ensure_market()
		if grid.notice_board_id() == 0:
			_ensure_notice_board()
		_save()
		return
	if BuildingTypes.is_unique(grid.kinds[_selected_id]):
		hud.message = Lang.t("Tego budynku nie można rozebrać")
		return
	_cursor = grid.segment_rect(_selected_id)
	_cursor_ok = true
	# odcinek wału albo palisady (#371) rozbiera się w całości
	for id in grid.segment_ids(_selected_id):
		recruitment.drop_building(id)
		grid.remove(id)
	# rozebrany Magazyn od razu zmniejsza pojemność (nadmiar przepada)
	economy.refresh_capacity(grid)
	# bez Warsztatu oblężniczego limit pułapek jest niższy (#1120)
	var lost_traps := defense.trim_traps(grid)
	_deselect()
	hud.message = Lang.t(TROPHY_REMOVED_MESSAGE) if trophy else Lang.t("Rozebrano: %s") % title
	if lost_traps > 0:
		hud.message = Lang.t("Rozebrano, pułapek mniej: %d (limit)") % lost_traps
	if grid.market_id() == 0:
		_ensure_market()
	if grid.notice_board_id() == 0:
		_ensure_notice_board()
	_save()


## Odbudowa ruin (#99): usuwa odbudowane, a mapę i kartę odświeża tylko przy zmianie wyglądu.
func _refresh_ruins(now: int) -> void:
	if ruins.is_empty() and _ruin_states.is_empty():
		return
	ruins.prune(now, grid)
	var st := ruins.states(now)
	if st == _ruin_states:
		return
	_ruin_states = st
	queue_redraw()
	if _selected_id != 0:
		_refresh_card()


## Mapa celu ataku zakrywa cały własny zamek, a karta graficzna i tak rysowałaby oba (L39).
func _hide_covered_castle() -> void:
	castle_layer.visible = not planner.visible
	animations.visible = not planner.visible


func _draw() -> void:
	var under: Dictionary[Texture2D, Vector2i] = {_terrain_tex: Vector2i.ZERO}
	if _grid_shown:
		under[_grid_tex] = Vector2i.ZERO
	# w bitwie stany z bitwy; poza nią ruiny po ataku PvP (#99)
	castle_layer.show_castle(grid, textures, under, battle_states if battle_view != null and not _on_target_map() else _ruin_states,
			{}, _banner_league())
	ambient.pennant_league = _pennant_league()
	ambient.castle_flag = _castle_flag()
	hud.portrait_set = _portrait_set()
	hud.portrait_variant = _portrait_variant()
	_draw_mine_risk()
	_draw_seal_gaps()
	var frame := grid.segment_rect(_selected_id) if _selected_id != 0 else _cursor
	_draw_facing_ghost(frame)
	if frame.has_area():
		var ok := _selected_id != 0 or _cursor_ok
		CastleView.draw_frame(self, Rect2i(frame.position * TerrainMap.CELL, frame.size * TerrainMap.CELL),
				Palette.VALID if ok else Palette.ACCENT)
	if defense_panel != null and defense_panel.visible:
		_draw_defence()


## Półprzezroczysty Bastion albo Fort zewnętrzny w ramce podglądu (#959, #1085): widać, gdzie patrzy grot, zanim gracz dotknie Buduj.
func _draw_facing_ghost(frame: Rect2i) -> void:
	if _preview == null or _selected_id != 0 or not frame.has_area() or not BuildingTypes.points_out(_preview.kind):
		return
	var level := BuildQueue.new_level(_preview.kind, _preview.age)
	var tex := textures.styled(grid.ruler).draw_building(_preview.kind, level, BuildingTypes.State.INTACT, _preview.facing_on(grid))
	draw_texture(tex, Vector2(frame.position * TerrainMap.CELL), Color(1, 1, 1, PREVIEW_GHOST_ALPHA))


## Czerwone podświetlenie luk po Sprawdź z Komendy umocnień (#199); wybrana luka w ramce tuszu.
func _draw_seal_gaps() -> void:
	if not seal_check.revealed or not _has_ready_seal_house():
		return
	for c in seal_check.gaps:
		var at := c * TerrainMap.CELL
		draw_rect(Rect2(at.x, at.y, TerrainMap.CELL, TerrainMap.CELL), Color(Palette.ACCENT, 0.45))
		var frame := Palette.INK if c == seal_check.selected else Palette.ACCENT
		CastleView.draw_frame(self, Rect2i(at, Vector2i.ONE * TerrainMap.CELL), frame)


## Odcinki, pod którymi nikt nie usłyszy podkopu (#711): złote, tylko przy otwartej karcie Kasztelanii, żeby mur nie
## świecił na stałe.
func _draw_mine_risk() -> void:
	if not hud.card_seal or not hud.is_card_open():
		return
	for id in _mine_risk:
		if not grid.buildings.has(id):
			continue
		var r := grid.buildings[id]
		var px := Rect2i(r.position * TerrainMap.CELL, r.size * TerrainMap.CELL)
		draw_rect(Rect2(px), Color(Palette.THATCH[2], 0.45))
		CastleView.draw_frame(self, px, Palette.THATCH[2])


## Odcinki bez Kontrmin przy rozkazach, z którymi załoga poszłaby teraz do bitwy (MineRisk).
func _unguarded_walls() -> Array[int]:
	return MineRisk.unguarded(grid, defense.battle_orders(recruitment.defense_ids(), recruitment.defense_squads(), grid,
			grid.age(), research))


## Przy otwartej karcie Komendy umocnień dotknięcie czerwonej luki ją wskazuje (#199): Domknij
## uszczelni właśnie tę lukę. `true`, gdy dotknięcie trafiło w lukę.
func _try_select_gap(world_pos: Vector2) -> bool:
	if _selected_id == 0 or int(grid.kinds.get(_selected_id, -1)) != BuildingTypes.Kind.SEAL_HOUSE:
		return false
	var gap := seal_check.gap_near(world_pos, SEAL_TAP_TOLERANCE)
	if gap == SealCheck.NO_GAP or not seal_check.select(gap):
		return false
	hud.message = Lang.t("Wybrano lukę: Domknij")
	_save()
	_refresh_card()
	queue_redraw()
	return true


## Czy stoi gotowa Komenda umocnień (poziom ≥ 1) — bez niej nie ma flow Sprawdź / luk (#199).
func _has_ready_seal_house() -> bool:
	for id: int in grid.kinds:
		if grid.kinds[id] == BuildingTypes.Kind.SEAL_HOUSE and grid.levels[id] >= 1:
			return true
	return false


## Tryb edycji obrony (#673): strefa, patrole, miejsca oddziałów i pułapki rysuje PlanMarks.defence.
func _draw_defence() -> void:
	PlanMarks.defence(self, grid, defense, defense_panel.squads, defense_panel.ids, defense_panel.selected,
			defense_panel.research, defense_panel.show_tower_reach)
