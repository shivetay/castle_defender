class_name SupabaseClient
extends Node
## Połączenie z Supabase (#22): anonimowe konto gracza, odświeżanie tokenu i tryb offline.
## Gra działa bez sieci tak samo jak dotąd (zapis na telefonie); klient tylko próbuje się połączyć
## i ponawia próby z rosnącą przerwą. Bez `config/supabase.json` (albo z kluczem, którego nie wolno
## mieć w kliencie) stoi w stanie DISABLED i nie wysyła niczego.
## Klient nie jest zaufany (skill `pvp-anti-cheat`): to konto służy tylko do zapisu własnych danych
## przez RLS, a wynik ataku, łup i ranking liczy serwer. Tokenów i odpowiedzi API nie logujemy.
## W ONLINE synchronizuje zamek (razem z obroną) z serwerem (#23, logika w `CastleSync`): przy połączeniu czyta
## własny zamek, potem zapisuje zmiany najwyżej co `PUSH_INTERVAL_S` z kontrolą rewizji, a po reinstalacji
## przywraca zamek z serwera (`castle_restored`).

signal state_changed(state: int)
## Serwer ma zamek, który trzeba przywrócić na telefon (#23): zapis w kształcie `SaveGame.to_dict`
## i tożsamość z onboardingu (`Identity.to_dict`, pusty słownik, gdy jej nie ma).
signal castle_restored(save: Dictionary, profile: Dictionary)
## Odczyt zamku z serwera skończył się i nic nie wraca na telefon (zamek zostaje, idzie na serwer
## albo odczyt się nie udał). Po nim zasłona ładowania na starcie może zejść (#316).
signal castle_checked
## Odpowiedź doboru przeciwnika (#24): cele-gracze z serwera (0–3). `ok` false: błąd sieci albo
## serwera; gra zostaje wtedy przy samych zamkach-botach.
## `limited`: serwer odrzucił szukanie z limitu (20 na 10 minut).
signal targets_found(targets: Array[TargetSearch.Target], ok: bool, limited: bool)
## Karta Odwetu (#41): cel albo null z kodem błędu (AttackStart.REVENGE_*, NETWORK_ERROR, REJECTED_ERROR).
signal revenge_found(target: TargetSearch.Target, error: String)
## Odpowiedź `start_attack` (#240): `start` z AttackStart.parse_response albo pusty słownik, gdy
## serwer odmówił; `error` to wtedy kod błędu (`edge_error`), przy sukcesie pusty tekst.
signal attack_started(start: Dictionary, error: String)
## Odpowiedź `finish_attack` (#240): `finish` z AttackFinish.parse_response (status `finished`, `verifying`
## albo `failed`, #417) albo pusty słownik i kod błędu. Błąd `NETWORK_ERROR` można ponowić tym samym
## żądaniem (serwer jest idempotentny).
signal attack_finished(finish: Dictionary, error: String)
## Odpowiedź `launch_attack` (#28): pełne kopie zamku i obrony celu (AttackLaunch.parse_response)
## albo pusty słownik z kodem błędu.
signal attack_launched(launch: Dictionary, error: String)
## Odpowiedź `scout` (#28): ScoutNet.parse_send albo pusty słownik z kodem błędu.
signal scout_sent(send: Dictionary, error: String)
## Raporty zwiadu (#28, ScoutNet.parse_reports); `ok` = serwer odpowiedział.
signal scout_reports_loaded(rows: Array[Dictionary], ok: bool)
## Odpowiedź `ranking` (#27): wiersze tabeli rodzaju `kind` (RankingBoard.Kind) epoki `age`. `ok` false: błąd sieci
## albo serwera.
signal ranking_loaded(kind: int, age: int, rows: Array[RankingBoard.Row], ok: bool)
## Odpowiedź `ranking` z Salą chwały (#877, RankingBoard.Kind.HALL). `ok` false: błąd sieci albo serwera.
signal hall_loaded(board: HallOfFame.Board, ok: bool)
## Odpowiedź `season` (#640, SeasonState.parse_response); `state` null, gdy `ok` false (błąd sieci albo serwera)
## albo odpowiedź się nie nadaje.
signal season_loaded(state: SeasonState, ok: bool)
## Ostatnie obrony gracza (#99, DefenseLog.parse_response): zniszczone budynki i koniec ataku.
## `ok` false: błąd sieci albo serwera.
signal defenses_loaded(rows: Array[Dictionary], ok: bool)
## PD komendanta za obrony przed graczami (ADR 0163); `ok` = serwer odpowiedział.
signal defense_xp_loaded(rows: Array[Generals.DefenseXp], ok: bool)
## Historia obron (#29, #328, DefenseLog.parse_history). `ok` false: błąd sieci albo serwera.
signal defense_reports_loaded(reports: Array[DefenseLog.Report], ok: bool)
## Odpowiedź `attack_replay` (#29): AttackReplay.parse_response albo pusty słownik z kodem błędu.
signal replay_loaded(replay: Dictionary, error: String)
## Serwer scalił łup PvP z zapasami przy zapisie zamku (#274, CastleSync.loot_from_rows): zmiana do
## doliczenia na telefonie, dodatnia u atakującego, ujemna u obrońcy. Nie przychodzi dla samych zer.
signal loot_applied(delta: Array[int])
## Serwer obciął nadmiar surowców przy założeniu zamku (#1336, ADR 0228); zaraz potem idzie `loot_applied` z tą stratą.
signal first_save_trimmed
## Serwer dopisał towary z nagrody fali przy zapisie zamku (#843, CastleSync.goods_from_rows): {towar: liczba}.
signal goods_applied(delta: Dictionary)
## Udany zapis zamku z rozliczeniem poległych (#427, CastleSync.army_from_rows) dla Recruitment.settle_losses.
## Przychodzi po każdym udanym zapisie, także z pustą listą: gra zapomina wtedy stare `held` (ADR 0161).
signal army_applied(applied: Array)
## Stan zmian doktryny zamku po zapisie (#107, CastleSync.doctrine_from_rows): płatne zmiany i chwila
## ostatniej zmiany według zegara serwera (unix s, 0 bez niej), do blokady zmiany (CastleDoctrine.apply_server).
signal doctrine_synced(paid: int, at_s: int)
## Utrzymanie machin (#535, ADR 0146): nieopłacone machiny z wiersza zamku ({rodzaj: sztuki}) i złoto odjęte w tym
## zapisie. Odjęte złoto jest już poza `loot_applied`, więc telefon odejmuje je tylko stąd.
signal siege_synced(unpaid: Dictionary, charged: int)
## Zaopatrzenie armii (#1376) po każdym udanym zapisie zamku: towary zużyte w tym zapisie i ile ms premii zostało.
signal supply_synced(taken: Dictionary, left_ms: int)
## Koniec prośby o opłatę machin (#1327, `pay_siege`): `sent` true po odpowiedzi serwera na zapis z prośbą (wynik
## przyszedł chwilę wcześniej w `siege_synced`), false, gdy zapis nie doszedł.
signal siege_pay_done(sent: bool)
## Odpowiedź na start fali PvE (#288, WaveReport.parse_start; pusty słownik przy błędzie).
signal wave_started(start: Dictionary, error: String)
## Odpowiedź na koniec fali PvE (#288): nagroda, którą serwer dopisał do zamku (zera przy przegranej), i fala
## po samouczku, z której ją policzył (-1 bez niej, ADR 0104).
signal wave_finished(reward: Array[int], reward_wave: int, error: String)
## Serwer odrzucił zapis zamku spoza limitów surowców (#274, HTTP 422). Po tym sygnale zamek wraca
## z serwera (`castle_restored`), a gdy na serwerze go nie ma, synchronizacja stoi do końca sesji.
## `viking_wall`: powodem jest ostrokół u wikinga (#1213, CastleSync.VIKING_PALISADE).
signal castle_rejected(viking_wall: bool)
## Serwer odrzucił zapis zamku z władcą spoza wyboru na sezon (#871, `ruler_locked`, ADR 0112). Zamek nie wraca
## z serwera: main poprawia władcę w profilu i zapisuje zamek od nowa.
signal ruler_locked
## Stan władców gracza (#871, RulerNet.parse_state); `state` null, gdy `ok` false (błąd sieci albo serwera).
signal rulers_loaded(state: RulerNet.State, ok: bool)
## Odpowiedź na wybór władcy na sezon (#871): wybrany władca albo kod błędu (`error`, pusty przy sukcesie).
signal ruler_chosen(ruler: String, error: String)
## Odpowiedź na kolejność w drafcie (#871): zapisana kolejność albo kod błędu.
signal ruler_prefs_saved(prefs: Array[String], error: String)
## Polityka wersji z serwera (#336): `policy` null, gdy nie przyszła (brak sieci, zła odpowiedź).
signal version_policy_loaded(policy: ClientVersion.Policy, ok: bool)
## Serwer odrzucił wersję gry (`update_required`, HTTP 426): gra ma się zablokować do aktualizacji.
signal update_required
## Serwer zapisał token push urządzenia (#30) albo odrzucił go (`ok` false).
signal push_token_saved(ok: bool)
## Katalog sklepu w Targu (#408): grupy ofert albo `ok` = false (brak sieci, błąd).
signal shop_loaded(groups: Array[ShopNet.Group], ok: bool)
## Katalog wozu kupca (#268): wizyta albo null, gdy wozu nie ma; `ok` = false: brak połączenia.
signal merchant_loaded(visit: ShopNet.Visit, ok: bool)
## Odbiór oferty (#408): ShopNet.parse_claim albo kod błędu (`error`, pusty przy sukcesie).
signal shop_claimed(claim: Dictionary, error: String)
## Reklamy z nagrodą (#33): katalog (`ok` = false: brak połączenia), nonce przed reklamą (`error` pusty: przyjęty),
## wynik z wiersza `ad_rewards` (AdNet.parse_poll; `ok` = false: brak odpowiedzi) i okna ×2 z `castle_boosts`.
signal ads_loaded(catalog: AdNet.Catalog, ok: bool)
signal ad_started(start: Dictionary, error: String)
signal ad_polled(result: Dictionary, ok: bool)
signal boosts_loaded(boosts: Array[PackedInt64Array], ok: bool)
## Zakupy w Google Play (#894): katalog paczek (`ok` = false: brak połączenia), zgoda przed zapłatą i wynik
## potwierdzenia (BillingNet.parse_start, parse_confirm) albo kod błędu (`error`, pusty przy sukcesie).
signal purchases_loaded(catalog: BillingNet.Catalog, ok: bool)
signal purchase_started(start: Dictionary, error: String)
signal purchase_confirmed(result: Dictionary, error: String)
## Flagi z panelu admina (#280) przyszły z serwera (`ok`) albo pobranie się nie udało (zostają stare).
signal flags_loaded(ok: bool)
## Wieści na Tablicy z serwera (#761): ok false przy błędzie; lista w `news` zostaje wtedy bez zmian.
signal news_loaded(ok: bool)
## Kolekcja trofeów sezonu z serwera (#822): ok false przy błędzie; lista w `trophies` zostaje wtedy bez zmian.
signal trophies_loaded(ok: bool)
## Odblokowane jednostki dziedzictwa z serwera (#817): ok false przy błędzie; `legacy` zostaje wtedy bez zmian.
signal legacy_loaded(ok: bool)
## Skarbiec (#832): stan po pobraniu albo po zmianie wyboru, albo kod błędu (`error`, pusty przy sukcesie; stan
## null). `treasury` zostaje przy błędzie bez zmian.
signal treasury_loaded(state: TreasuryNet.State, error: String)
## Logowanie kontem Google (#292) skończyło się wynikiem `result` (GoogleAuth.Result): LINKED, gdy gość
## jest już powiązany z Google (to samo konto), albo błąd. Konto i połączenie z serwerem się nie zmieniają.
signal google_done(result: int)
## Konto Google ma już innego gracza (inny zamek): klient ma jego sesję, ale czeka na decyzję gracza
## (`accept_google_account` albo `reject_google_account`).
signal google_conflict
## Gracz przyjął konto Google z innym zamkiem: sesja i stan synchronizacji są już zapisane, a gra ma
## się wczytać od nowa, żeby zamek wrócił z serwera.
signal google_switched
## Poczta władcy (#411): wiadomości ze skrzynki albo `ok` = false (brak sieci, błąd).
signal mail_loaded(messages: Array[MailNet.Message], ok: bool)
## Odbiór nagrody z poczty (#411): MailNet.parse_claim albo kod błędu (`error`, pusty przy sukcesie).
signal mail_claimed(claim: Dictionary, error: String)
## Skrzynia Poborcy podatkowego (#372): stan z serwera (null: zamek bez Poborcy) albo `ok` = false (brak sieci, błąd).
signal tax_loaded(status: TaxNet.Status, ok: bool)
## Odbiór skrzyni Poborcy (#372): TaxNet.parse_claim albo kod błędu (`error`, pusty przy sukcesie).
signal tax_claimed(claim: Dictionary, error: String)
## Zmiana podatku Poborcy (#1037): nowa stawka (TaxNet.parse_set) albo kod błędu (`error`, pusty przy sukcesie).
signal tax_percent_set(percent: int, error: String)
## Ochrona nowego gracza (#1124): sekundy do jej końca według serwera (0: nie ma jej albo właśnie się skończyła).
signal newcomer_loaded(left_s: int)
## Tarcza po obronie (#1234): sekundy do jej końca według serwera (0: nie ma jej).
signal shield_loaded(left_s: int)
## Licznik nagród za fale Oblężenia (#1156) dotarł z serwera: `wave_rewards()`.
signal wave_rewards_loaded
## Dar władcy (#49, ADR 0119): stan z serwera albo `ok` = false (brak sieci, błąd, dar niedostępny).
signal login_reward_loaded(status: LoginRewardNet.Status, ok: bool)
## Odbiór Daru władcy: wynik albo kod błędu (`error`, pusty przy sukcesie).
signal login_reward_claimed(result: LoginRewardNet.Result, error: String)
## Czekające przyspieszenie Daru zastosowane do budowy w toku: minuty albo kod błędu.
signal login_reward_built(minutes: int, error: String)
## Jeńcy (#1424, ADR 0256): stan z serwera po udanym pobraniu albo null, gdy poprzedni przestał obowiązywać (inne
## konto, nowy zamek).
signal captives_loaded(status: CaptivesNet.Status)
## Wysłani jeńcy: minuty skrócenia budowy w toku albo kod błędu (`error`, pusty przy sukcesie).
signal captives_sent(minutes: int, error: String)
## Konta nie ma już na serwerze (#501, ADR 0034): sesja i stan synchronizacji są skasowane, a stary zamek
## nie idzie już na serwer. Gra kasuje zapis i profil i zaczyna od zera na nowym koncie gościa.
signal account_lost
## Odpowiedź serwera na reset zamku (#560, Edge Function `castle_reset`): pusty `error` to sukces.
signal castle_reset_done(error: String)
## Start sezonu wyzerował zamek na serwerze (#813, ADR 0107): synchronizacja stoi, dopóki gracz nie przyjmie nowego
## sezonu (`accept_season`). Nowy zamek dostaje seed z `WorldSeed.first_playable(first_seed)`.
signal season_reset(season: int, first_seed: int)
## Odpowiedź na zgłoszenie błędu (#452): wynik BugReport.Result.
signal bug_report_sent(result: int)

enum State { DISABLED, CONNECTING, ONLINE, OFFLINE }
## Jak skończyło się żądanie do Auth.
enum Outcome { OK, REJECTED, NETWORK }
enum Call { NONE, SIGNUP, REFRESH }
## Kroki synchronizacji zamku (#23): odczyt, założenie, zapis z rewizją, obrona i nick.
enum CastleCall { NONE, GET, INSERT, PUSH, NICKNAME, SEASON }
## Żądanie ataku na gracza w toku (#240).
enum AttackCall { NONE, START, FINISH, LAUNCH, REPLAY, WAVE_START, WAVE_FINISH }
## Żądanie zwiadu w toku (#28).
enum ScoutCall { NONE, SEND, REPORTS }
## Żądanie sklepu w toku (#408).
enum ShopCall { NONE, CATALOG, CLAIM, MERCHANT }

enum AdCall { NONE, CATALOG, START, POLL, BOOSTS }
enum PurchaseCall { NONE, CATALOG, START, CONFIRM }
## Żądanie poczty w toku (#411).
enum MailCall { NONE, INBOX, CLAIM, READ }
enum RulerCall { NONE, STATE, CHOOSE, PREFS }
## Żądanie skrzyni Poborcy w toku (#372).
enum TaxCall { NONE, STATUS, CLAIM, SET }
## Żądanie ochrony nowego gracza w toku (#1124).
enum NewcomerCall { NONE, LEFT, END }
## Żądanie logowania Google w toku (#292): powiązanie, logowanie innym kontem, wylogowanie odrzuconego.
enum GoogleCall { NONE, LINK, SIGN_IN, LOGOUT }

## Kod błędu bez odpowiedzi serwera (brak sieci, przekroczony czas, 408, 5xx): żądanie można ponowić.
const NETWORK_ERROR := "network"
## Serwer odrzucił żądanie, ale nie podał znanego kodu.
const REJECTED_ERROR := "rejected"
## Start ataku: serwer odpowiedział błędem 5xx (#561). Sieć działa, więc gracz nie dostaje „brak połączenia”.
const SERVER_ERROR := "server_error"

## Przerwy między kolejnymi próbami połączenia (s); ostatnia się powtarza.
const RETRY_S: Array[int] = [5, 15, 30, 60, 120, 300]
const TIMEOUT_S := 15.0
const SIGNUP_PATH := "/auth/v1/signup"
const REFRESH_PATH := "/auth/v1/token?grant_type=refresh_token"
## Zamek idzie na serwer najwyżej raz na tyle sekund (zapis lokalny jest dużo częstszy);
## przy wyjściu z gry i przed akcją, która liczy się z kopii na serwerze, `flush()` wysyła od razu (ADR 0173).
const PUSH_INTERVAL_S := 45.0
## Ile razy z rzędu zapis może trafić na konflikt rewizji, zanim klient poczeka na nowy zapis.
const MAX_CONFLICTS := 3
## Kod Postgresa w odpowiedzi PostgREST (409) przy naruszeniu klucza obcego: wiersza gracza już nie ma.
const MISSING_PLAYER_CODE := "23503"
## Najmniejsza przerwa (ms) między odświeżeniami sesji wymuszonymi przez odpowiedź 401.
const FORCED_REFRESH_GAP_MS := 60000

var state: int = State.DISABLED
var config: SupabaseConfig
var session: SupabaseSession
var session_path := SupabaseSession.PATH
## Nazwa karty graficznej z `_ready`; na SwiftShader klient nie zakłada konta gościa.
var video_adapter := ""
var sync_path := CastleSync.SyncState.PATH
## Rewizja zamku na serwerze, od której zaczyna się stan na telefonie (#23).
var sync_state := CastleSync.SyncState.new()
## Gra wystartowała bez zapisu na telefonie (ustawia main przed dodaniem do drzewa).
var local_fresh := false

var _failures := 0
var _retry_left := 0.0
var _pending: int = Call.NONE
var _http: HTTPRequest
var _rest: HTTPRequest
## Dobór przeciwnika (#24) idzie osobnym połączeniem, żeby nie czekać na synchronizację zamku.
var _rpc: HTTPRequest
var _targets_pending := false
## Id ataku, za który idzie prośba o kartę Odwetu (#41) przez `_rpc`; pusty przy zwykłym szukaniu.
var _revenge_of := ""
## Start i koniec ataku na gracza (#240) idą osobnym połączeniem, po jednym naraz.
var _attack: HTTPRequest
var _attack_call: int = AttackCall.NONE
## Tabela rankingu (#27) idzie osobnym połączeniem; naraz jedno żądanie, a prośba o inną tabelę
## (rodzaj albo epokę) w trakcie czeka w `_ranking_next` i `_ranking_next_age`.
var _ranking: HTTPRequest
var _ranking_kind := -1
var _ranking_age := 0
var _ranking_next := -1
var _ranking_next_age := 0
## Stan sezonu (#640) idzie osobnym połączeniem, naraz jedno żądanie; odświeżany co SeasonState.REFRESH_S.
var _season: HTTPRequest
var _season_busy := false
var _season_next_ticks := 0
## Ostatni stan sezonu z serwera (tylko w pamięci); null przed pierwszą odpowiedzią i po zmianie konta.
var season: SeasonState = null
## Władcy gracza (#871) idą osobnym połączeniem, naraz jedno żądanie.
var _rulers: HTTPRequest
var _rulers_call: int = RulerCall.NONE
## Wybór albo kolejność, które czekają, aż skończy się pobieranie stanu ({"call", "body"}; pusty: nic).
var _rulers_next: Dictionary = {}
## Ostatni stan władców z serwera (tylko w pamięci); null przed pierwszą odpowiedzią i po zmianie konta.
var rulers: RulerNet.State = null
## Skarbiec (#832) idzie osobnym połączeniem, naraz jedno żądanie (pobranie albo wybór).
var _treasury: HTTPRequest
var _treasury_busy := false
var _treasury_next_ticks := 0
## Ostatni stan Skarbca z serwera; null przed pierwszą odpowiedzią i po zmianie konta.
var treasury: TreasuryNet.State = null
## Ostatnie obrony (#99) idą osobnym połączeniem, naraz jedno żądanie.
var _defenses: HTTPRequest
var _defenses_pending := false
var _defense_xp: HTTPRequest
var _defense_xp_pending := false
## Raporty obron (#29) idą osobnym połączeniem, naraz jedno żądanie.
var _reports: HTTPRequest
var _reports_pending := false
## Zwiad (#28) idzie osobnym połączeniem, naraz jedno żądanie.
var _scout: HTTPRequest
var _scout_call: int = ScoutCall.NONE
## Sklep w Targu (#408) idzie osobnym połączeniem, naraz jedno żądanie.
var _shop: HTTPRequest
var _shop_call: int = ShopCall.NONE
var _ads: HTTPRequest
var _ads_call: int = AdCall.NONE
var _purchase: HTTPRequest
var _purchase_call: int = PurchaseCall.NONE
## Poczta władcy (#411) idzie osobnym połączeniem, naraz jedno żądanie; odczyty czekają w kolejce.
var _mail: HTTPRequest
var _mail_call: int = MailCall.NONE
var _mail_read_queue: Array[int] = []
## Najwcześniejsze następne pobranie skrzynki (Time.get_ticks_msec): po połączeniu od razu, potem co REFRESH_S.
var _mail_next_ticks := 0
## Po błędzie sieci odczyt idzie ponownie najwcześniej o tej chwili (bez ponawiania co klatkę).
var _mail_read_after := 0
## Skrzynia Poborcy podatkowego (#372) idzie osobnym połączeniem, naraz jedno żądanie.
var _tax: HTTPRequest
var _tax_call: int = TaxCall.NONE
## Najwcześniejsze następne pobranie stanu skrzyni (Time.get_ticks_msec): po połączeniu od razu, potem co REFRESH_S.
var _tax_next_ticks := 0
## Ochrona nowego gracza (#1124) idzie osobnym połączeniem, naraz jedno żądanie.
var _newcomer: HTTPRequest
var _newcomer_call: int = NewcomerCall.NONE
## Konto, w którego imieniu idzie żądanie; odpowiedź po zmianie konta się nie liczy.
var _newcomer_user := ""
## Najwcześniejsze następne pobranie stanu ochrony (Time.get_ticks_msec): po połączeniu od razu, potem co REFRESH_S.
var _newcomer_next_ticks := 0
## Konto, którego ochrona już się skończyła: jej stan się nie zmieni, więc gra go nie pobiera.
var _newcomer_ended_user := ""
## Tarcza po obronie (#1234) idzie osobnym połączeniem, naraz jedno żądanie.
var _shield: HTTPRequest
var _shield_busy := false
## Konto, w którego imieniu poszło ostatnie żądanie; nowe konto pyta od razu.
var _shield_user := ""
## Najwcześniejsze następne pobranie (Time.get_ticks_msec): po połączeniu od razu, potem co AttackShield.REFRESH_S.
var _shield_next_ticks := 0
## Licznik nagród za fale (#1156) idzie osobnym połączeniem, naraz jedno żądanie.
var _wave_rewards_http: HTTPRequest
var _wave_rewards_busy := false
## Ostatni licznik z serwera (null: nieznany) i konto, którego dotyczy żądanie i licznik.
var _wave_rewards: WaveRewards = null
var _wave_rewards_user := ""
## Najwcześniejsze następne pobranie licznika (Time.get_ticks_msec): po połączeniu i po fali od razu, potem co REFRESH_S.
var _wave_rewards_next_ticks := 0
## Licznik zmienił się, gdy żądanie było w drodze: odpowiedź może być stara, więc po niej idzie następne.
var _wave_rewards_again := false
## Dar władcy (#49) idzie osobnym połączeniem, naraz jedno żądanie (LoginRewardNet.Action).
var _gift: HTTPRequest
var _gift_call: int = LoginRewardNet.Action.NONE
## Najwcześniejsze następne pobranie stanu daru: po połączeniu od razu, potem co LoginRewardNet.REFRESH_S.
var _gift_next_ticks := 0
## Jeńcy (#1424) idą osobnym połączeniem, naraz jedno żądanie (CaptivesNet.Action).
var _captives: HTTPRequest
var _captives_call: int = CaptivesNet.Action.NONE
## Najwcześniejsze następne pobranie stanu jeńców i konto, którego dotyczy stan i wysłanie.
var _captives_next_ticks := 0
var _captives_user := ""
## Wysłanie bez odpowiedzi (brak sieci): gra sama powtarza tę samą treść z tym samym kluczem, więc serwer, który je już
## przyjął, oddaje poprzednią odpowiedź zamiast zużyć jeńców i złoto drugi raz.
var _captives_body := ""
## Reset zamku (#560) idzie osobnym połączeniem, naraz jedno żądanie. Na jego czas synchronizacja zamku stoi.
var _reset: HTTPRequest
var _reset_pending := false
var _hold_before_reset := false
## Testy: żądania resetu zamku poza `sent_requests`.
var reset_requests: Array[Dictionary] = []
## Polityka wersji (#336) idzie osobnym połączeniem, naraz jedno żądanie.
var _version: HTTPRequest
var _version_pending := false
## Token push (#30) idzie osobnym połączeniem, naraz jedno żądanie.
var _push: HTTPRequest
## Flagi z panelu admina (#280, ADR 0021): cache z pliku, potem serwer po połączeniu i co REFRESH_S online.
var flags := FeatureFlags.new()
var flags_path := FeatureFlags.PATH
var _flags_http: HTTPRequest
var _flags_pending := false
## Najwcześniejsza następna próba pobrania flag (Time.get_ticks_msec), żeby błąd nie ponawiał co klatkę.
var _flags_next_ticks := 0
## Wieści na Tablicy (#761, ADR 0086): kopia z pliku (albo wpis z kodu), potem serwer po połączeniu i co REFRESH_S.
var news: Array[NewsBoard.Entry] = []
var news_path := NewsBoard.CACHE_PATH
var _news_http: HTTPRequest
var _news_pending := false
## Najwcześniejsze następne pobranie wieści (Time.get_ticks_msec): po sukcesie REFRESH_S, po błędzie RETRY_S[3].
var _news_next_ticks := 0
## Kolekcja trofeów sezonu (#822, ADR 0109): (sezon, liga), tylko w pamięci; serwer po połączeniu i co REFRESH_S.
var trophies: Array[Vector3i] = []
var _trophies_http: HTTPRequest
var _trophies_pending := false
## Najwcześniejsze następne pobranie trofeów (Time.get_ticks_msec): po sukcesie REFRESH_S, po błędzie RETRY_S[3].
var _trophies_next_ticks := 0
## Odblokowane jednostki dziedzictwa (#817, ADR 0113), tylko w pamięci; serwer po połączeniu i co REFRESH_S. Jedna
## instancja na całą grę: main daje ją rekrutacji, karcie Donżonu i proporcowi.
var legacy := LegacyUnits.new()
var _legacy_http: HTTPRequest
var _legacy_pending := false
## Najwcześniejsze następne pobranie odblokowań (Time.get_ticks_msec): po sukcesie REFRESH_S, po błędzie RETRY_S[3].
var _legacy_next_ticks := 0
var _push_pending := false
## Treść trwającego zapisu tokenu push (do ponowienia bez przełącznika wozu, #1013).
var _push_body := {}
## Raporty błędów z gry (#500, ADR 0048): kolejka w loggerze (ustawia go main.gd), paczka idzie osobnym połączeniem
## najwyżej co ErrorReports.SEND_INTERVAL_S i od razu przy `flush()`. Naraz jedna paczka.
var error_logger: ErrorLogger
var _errors_http: HTTPRequest
var _errors_batch: Array[ErrorReports.Entry] = []
var _errors_pending := false
## Najwcześniejsza następna paczka (Time.get_ticks_msec): pierwsza po SEND_INTERVAL_S od startu.
var _errors_next_ticks := ErrorReports.SEND_INTERVAL_S * 1000
## Testy: paczki raportów błędów poza `sent_requests`.
var error_requests: Array[Dictionary] = []
## Zgłoszenie błędu od gracza (#452, ADR 0056) idzie osobnym połączeniem, naraz jedno.
var _bug_http: HTTPRequest
var _bug_pending := false
## Testy: zgłoszenia błędów poza `sent_requests`.
var bug_requests: Array[Dictionary] = []
## Logowanie Google (#292) idzie osobnym połączeniem, żeby nie mieszać się z odświeżaniem sesji gościa.
var _google: HTTPRequest
var _google_call: int = GoogleCall.NONE
var _google_token := ""
var _google_nonce := ""
## Sesja konta Google z innym zamkiem, czekająca na decyzję gracza (tylko w pamięci).
var _google_pending: SupabaseSession
## Serwer odrzucił wersję gry: zamek nie idzie na serwer, dopóki nowe sprawdzenie tego nie zdejmie.
var update_blocked := false
var _castle_call: int = CastleCall.NONE
var _castle_map_seed := 0
var _castle_save_version := 0
var _castle_data: Dictionary = {}
## Numer stanu zamku z `sync_castle`, numer wysłanego i ostatniego zapisanego na serwerze (CastleWait).
var castle_stamp := 0
var _sent_stamp := 0
var _saved_stamp := 0
var _nickname := ""
## Czy gracz ma tożsamość z onboardingu (bez niej zamek nie idzie na serwer, ale może z niego wrócić).
var _can_push := false
## Najnowszy stan nie jest jeszcze na serwerze. Gdy żądanie trwa, nowy zapis tylko podmienia dane.
var _castle_dirty := false
## Zamek jest na serwerze, ale nick nie doszedł (błąd po udanym zapisie zamku): ponowić go.
var _nickname_dirty := false
## Trwa obsługa odpowiedzi na zapis zamku (#801): zapis z niej czeka na jej koniec.
var _castle_settling := false
## Gracz prosi o opłatę machin (#1327): idzie z najbliższym zapisem zamku. `_sent`: jest w zapisie, który trwa.
var _siege_pay := false
var _siege_pay_sent := false
## Rewizja zamku, który właśnie wraca na telefon; trafia do `sync.json` dopiero po `confirm_restore`.
var _pull_revision := -1
## Konto, dla którego w tej sesji odczytano zamek z serwera (pusty: trzeba odczytać).
var _checked_user := ""
## Konto, dla którego w tej sesji serwer potwierdził, że brak zamku nie jest zerowaniem przez sezon (#813).
var _season_user := ""
## Rewizja na serwerze, od której idzie następny zapis.
var _base_revision := -1
## Odliczanie do następnego zapisu (s).
var _push_wait := 0.0
var _conflicts := 0
## Na serwerze jest zamek z nowszej wersji gry albo zamek właśnie wraca na telefon: nic nie wysyłamy.
var _castle_hold := false
## Konto, któremu serwer odrzucił założenie zamku (422): na serwerze nie ma wtedy żadnego zamku.
var _refused_user := ""
## Serwer odrzucił zapis zamku (#274): po odczycie zamek wraca z serwera zamiast ponawiać ten sam zapis.
var _force_pull := false
var _failures_castle := 0
## Chwila (Time.get_ticks_msec) ostatniego odświeżenia sesji po 401; -1: jeszcze nie było.
var _forced_refresh_ms := -1
## Testy: żądania synchronizacji trafiają tu zamiast do sieci (call, method, path, body).
var fake_transport := false
var sent_requests: Array[Dictionary] = []
## Testy: żądania poczty (#411) poza `sent_requests`, bo skrzynka pobiera się sama po połączeniu.
var mail_requests: Array[Dictionary] = []
## Testy: żądania skrzyni Poborcy (#372) poza `sent_requests`, bo stan pobiera się sam po połączeniu.
var tax_requests: Array[Dictionary] = []
## Testy: ścieżki żądań ochrony nowego gracza (#1124) poza `sent_requests`, bo stan pobiera się sam po połączeniu.
var newcomer_requests: Array[String] = []
## Testy: ile razy gra pytała o tarczę po obronie (#1234), poza `sent_requests`, bo pobiera się sama.
var shield_requests := 0
## Testy: ile razy gra pytała o licznik nagród za fale (#1156), poza `sent_requests`, bo pobiera się sam.
var wave_rewards_requests := 0
## Testy: żądania Daru władcy (#49) poza `sent_requests` (action, body).
var gift_requests: Array[Dictionary] = []
var captives_requests: Array[Dictionary] = []
## Testy: pobrania flag (#280) poza `sent_requests`, żeby nie mieszały się z kolejnością synchronizacji.
var flag_requests := 0
## Testy: pobrania wieści (#761) poza `sent_requests`.
var news_requests := 0
## Testy: pobrania kolekcji trofeów (#822) poza `sent_requests`.
var trophy_requests := 0
## Testy: pobrania odblokowań dziedzictwa (#817) poza `sent_requests`.
var legacy_requests := 0
## Testy: pobrania stanu sezonu (#640) poza `sent_requests`, bo odświeżanie idzie samo co kilka minut.
var season_requests := 0
## Żądania władców bez sieci (testy): {"call", "body"}.
var ruler_requests: Array[Dictionary] = []
## Żądania Skarbca bez sieci (testy): treść żądania.
var treasury_requests: Array[Dictionary] = []
var _sent_save_version := 0
var _sent_data: Dictionary = {}
var _sent_nickname := ""


## Konfiguracja przed dodaniem do drzewa (w testach inna ścieżka sesji); bez niej `_ready` czyta plik.
func setup(c: SupabaseConfig, path: String = SupabaseSession.PATH,
		sync_file: String = CastleSync.SyncState.PATH) -> void:
	config = c
	session_path = path
	sync_path = sync_file


func _ready() -> void:
	if config == null:
		config = SupabaseConfig.load_from()
	sync_state = CastleSync.SyncState.load_from(sync_path)
	flags = FeatureFlags.load_from(flags_path)
	news = NewsBoard.cached_or_default(news_path)
	if not config.is_ready():
		_set_state(State.DISABLED)
		return
	video_adapter = RenderingServer.get_video_adapter_name()
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_S
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	_rest = HTTPRequest.new()
	_rest.timeout = TIMEOUT_S
	add_child(_rest)
	_rest.request_completed.connect(_on_rest_completed)
	_rpc = HTTPRequest.new()
	_rpc.timeout = TIMEOUT_S
	add_child(_rpc)
	_rpc.request_completed.connect(_on_rpc_completed)
	_attack = HTTPRequest.new()
	_attack.timeout = TIMEOUT_S
	add_child(_attack)
	_attack.request_completed.connect(_on_attack_completed)
	_ranking = HTTPRequest.new()
	_ranking.timeout = TIMEOUT_S
	add_child(_ranking)
	_ranking.request_completed.connect(_on_ranking_completed)
	_season = HTTPRequest.new()
	_season.timeout = TIMEOUT_S
	add_child(_season)
	_season.request_completed.connect(_on_season_completed)
	_rulers = HTTPRequest.new()
	_rulers.timeout = TIMEOUT_S
	add_child(_rulers)
	_rulers.request_completed.connect(_on_rulers_completed)
	_treasury = HTTPRequest.new()
	_treasury.timeout = TIMEOUT_S
	add_child(_treasury)
	_treasury.request_completed.connect(_on_treasury_completed)
	_defenses = HTTPRequest.new()
	_defenses.timeout = TIMEOUT_S
	add_child(_defenses)
	_defenses.request_completed.connect(_on_defenses_completed)
	_defense_xp = HTTPRequest.new()
	_defense_xp.timeout = TIMEOUT_S
	add_child(_defense_xp)
	_defense_xp.request_completed.connect(_on_defense_xp_completed)
	_reports = HTTPRequest.new()
	_reports.timeout = TIMEOUT_S
	add_child(_reports)
	_reports.request_completed.connect(_on_reports_completed)
	_scout = HTTPRequest.new()
	_scout.timeout = TIMEOUT_S
	add_child(_scout)
	_scout.request_completed.connect(_on_scout_completed)
	_shop = HTTPRequest.new()
	_shop.timeout = TIMEOUT_S
	add_child(_shop)
	_shop.request_completed.connect(_on_shop_completed)
	_ads = HTTPRequest.new()
	_ads.timeout = TIMEOUT_S
	add_child(_ads)
	_ads.request_completed.connect(_on_ads_completed)
	_purchase = HTTPRequest.new()
	_purchase.timeout = TIMEOUT_S
	add_child(_purchase)
	_purchase.request_completed.connect(_on_purchase_completed)
	_mail = HTTPRequest.new()
	_mail.timeout = TIMEOUT_S
	add_child(_mail)
	_mail.request_completed.connect(_on_mail_completed)
	_tax = HTTPRequest.new()
	_tax.timeout = TIMEOUT_S
	add_child(_tax)
	_tax.request_completed.connect(_on_tax_completed)
	_newcomer = HTTPRequest.new()
	_newcomer.timeout = TIMEOUT_S
	add_child(_newcomer)
	_newcomer.request_completed.connect(_on_newcomer_completed)
	_shield = HTTPRequest.new()
	_shield.timeout = TIMEOUT_S
	add_child(_shield)
	_shield.request_completed.connect(_on_shield_completed)
	_wave_rewards_http = HTTPRequest.new()
	_wave_rewards_http.timeout = TIMEOUT_S
	add_child(_wave_rewards_http)
	_wave_rewards_http.request_completed.connect(_on_wave_rewards_completed)
	_gift = HTTPRequest.new()
	_gift.timeout = TIMEOUT_S
	add_child(_gift)
	_gift.request_completed.connect(_on_gift_completed)
	_captives = HTTPRequest.new()
	_captives.timeout = TIMEOUT_S
	add_child(_captives)
	_captives.request_completed.connect(_on_captives_completed)
	_reset = HTTPRequest.new()
	_reset.timeout = TIMEOUT_S
	add_child(_reset)
	_reset.request_completed.connect(_on_reset_completed)
	_version = HTTPRequest.new()
	_version.timeout = TIMEOUT_S
	add_child(_version)
	_version.request_completed.connect(_on_version_completed)
	_push = HTTPRequest.new()
	_push.timeout = TIMEOUT_S
	add_child(_push)
	_push.request_completed.connect(_on_push_completed)
	_google = HTTPRequest.new()
	_google.timeout = TIMEOUT_S
	add_child(_google)
	_google.request_completed.connect(_on_google_completed)
	_flags_http = HTTPRequest.new()
	_flags_http.timeout = TIMEOUT_S
	add_child(_flags_http)
	_flags_http.request_completed.connect(_on_flags_completed)
	_news_http = HTTPRequest.new()
	_news_http.timeout = TIMEOUT_S
	add_child(_news_http)
	_news_http.request_completed.connect(_on_news_completed)
	_trophies_http = HTTPRequest.new()
	_trophies_http.timeout = TIMEOUT_S
	add_child(_trophies_http)
	_trophies_http.request_completed.connect(_on_trophies_completed)
	_legacy_http = HTTPRequest.new()
	_legacy_http.timeout = TIMEOUT_S
	add_child(_legacy_http)
	_legacy_http.request_completed.connect(_on_legacy_completed)
	_errors_http = HTTPRequest.new()
	_errors_http.timeout = TIMEOUT_S
	add_child(_errors_http)
	_errors_http.request_completed.connect(_on_errors_completed)
	_bug_http = HTTPRequest.new()
	_bug_http.timeout = TIMEOUT_S
	add_child(_bug_http)
	_bug_http.request_completed.connect(_on_bug_report_completed)
	session = SupabaseSession.load_from(session_path)
	connect_now()


func _process(delta: float) -> void:
	var ticks := Time.get_ticks_msec()
	if state == State.ONLINE and not _flags_pending and ticks >= _flags_next_ticks and flags.refresh_due(ticks):
		load_flags()
	if state == State.ONLINE and not _news_pending and ticks >= _news_next_ticks:
		load_news()
	if state == State.ONLINE and not _trophies_pending and ticks >= _trophies_next_ticks:
		load_trophies()
	if state == State.ONLINE and not _legacy_pending and ticks >= _legacy_next_ticks:
		load_legacy()
	if state == State.ONLINE and not _season_busy and ticks >= _season_next_ticks:
		load_season()
	if state == State.ONLINE and not _treasury_busy and ticks >= _treasury_next_ticks:
		load_treasury()  # liga proporca na Dworze (ADR 0157) bez otwierania Skarbca
	if ticks >= _errors_next_ticks:
		send_errors()
	if state == State.ONLINE and _mail_call == MailCall.NONE:
		if not _mail_read_queue.is_empty() and ticks >= _mail_read_after:
			_mail_send(MailCall.READ, MailNet.READ_PATH, MailNet.read_request(_mail_read_queue[0]))
		elif ticks >= _mail_next_ticks:
			load_mail()
	if state == State.ONLINE and _tax_call == TaxCall.NONE and ticks >= _tax_next_ticks:
		load_tax()
	if state == State.ONLINE and _newcomer_call == NewcomerCall.NONE and ticks >= _newcomer_next_ticks \
			and _newcomer_ended_user != user_id():
		_newcomer_send(NewcomerCall.LEFT, NewcomerNet.LEFT_PATH)
	if state == State.ONLINE and not _shield_busy and not user_id().is_empty() \
			and (ticks >= _shield_next_ticks or _shield_user != user_id()):
		_shield_send()
	if state == State.ONLINE and not _wave_rewards_busy and ticks >= _wave_rewards_next_ticks:
		_wave_rewards_send()
	if state == State.ONLINE and _gift_call == LoginRewardNet.Action.NONE and ticks >= _gift_next_ticks:
		load_login_reward()
	if state == State.ONLINE and _captives_call == CaptivesNet.Action.NONE \
			and (ticks >= _captives_next_ticks or _captives_user != user_id()):
		if _captives_body.is_empty() or _captives_user != user_id():
			load_captives()
		elif _captives_send(CaptivesNet.Action.SEND, _captives_body):
			_captives_next_ticks = ticks + RETRY_S[3] * 1000
	if _push_wait > 0.0:
		_push_wait -= delta
		if _push_wait <= 0.0:
			_castle_pump()
	if _pending != Call.NONE:
		return
	if state == State.OFFLINE:
		_retry_left -= delta
		if _retry_left <= 0.0:
			connect_now()
	elif state == State.ONLINE and session != null and session.needs_refresh(_now()):
		connect_now()


func is_online() -> bool:
	return state == State.ONLINE


## Id konta gracza (uuid z Supabase Auth) albo pusty tekst, gdy nie ma sesji.
func user_id() -> String:
	return session.user_id if session != null else ""


## Ważna sesja: gotowe. Sesja do odświeżenia: token odświeżania. Brak sesji: nowe konto anonimowe.
func connect_now() -> void:
	if state == State.DISABLED and (config == null or not config.is_ready()):
		return
	if _pending != Call.NONE or _http == null:
		return
	if session != null and not session.needs_refresh(_now()):
		_failures = 0
		_set_state(State.ONLINE)
		return
	if session == null and is_test_renderer(video_adapter):
		# automat testowy Google Play: gra działa offline i nie zostawia pustego konta gościa
		_set_state(State.DISABLED)
		return
	_set_state(State.CONNECTING)
	if session != null:
		_send(Call.REFRESH, REFRESH_PATH, {"refresh_token": session.refresh_token})
	else:
		_send(Call.SIGNUP, SIGNUP_PATH, {})


## SwiftShader (programowy OpenGL ES) mają tylko emulatory i urządzenia testowe Google Play, które
## sprawdzają każdy wgrany build; prawdziwy telefon go nie używa (godotengine/godot#109550).
static func is_test_renderer(adapter: String) -> bool:
	return adapter.to_lower().contains("swiftshader")


# --- Konto Google (#292, ADR 0032) -------------------------------------------------------------

## Czy konto gracza jest powiązane z logowaniem (Google), czyli nie jest już kontem gościa.
func is_google_linked() -> bool:
	return session != null and not session.is_anonymous


## Czy logowanie Google czeka na odpowiedź serwera.
func google_busy() -> bool:
	return _google_call != GoogleCall.NONE


## Wiąże konto z Google tokenem ID z wtyczki (`nonce` to surowy nonce, którego skrót dostał Google).
## False, gdy nie ma połączenia z serwerem albo poprzednie logowanie jeszcze trwa.
func link_google(id_token: String, nonce: String) -> bool:
	if _google_call != GoogleCall.NONE or _google_pending != null or not is_online() or session == null:
		return false
	if id_token.is_empty() or nonce.is_empty():
		return false
	_google_token = id_token
	_google_nonce = nonce
	return _google_send(GoogleCall.LINK, GoogleAuth.TOKEN_PATH, GoogleAuth.link_body(id_token, nonce),
			session.access_token)


## Gracz przyjął konto Google z innym zamkiem: jego sesja zostaje na telefonie, a zamek tego konta
## wróci z serwera jak po reinstalacji (CastleSync: restore_pending dla nowego konta).
func accept_google_account() -> bool:
	if _google_pending == null:
		return false
	if _pending != Call.NONE and _http != null:
		# odświeżenie sesji gościa w toku nie może nadpisać nowej sesji
		_http.cancel_request()
	_pending = Call.NONE
	session = _google_pending
	_google_pending = null
	if session.save(session_path) != OK:
		push_warning("Nie udało się zapisać sesji konta na telefonie")
	sync_state.player_id = session.user_id
	sync_state.revision = -1
	sync_state.force_push = false
	sync_state.restore_pending = true
	sync_state.restart_pending = false
	sync_state.season = -1
	sync_state.save(sync_path)
	_checked_user = ""
	_base_revision = -1
	_castle_hold = true  # do przeładowania nic nie idzie na serwer nowego konta
	trophies.clear()  # kolekcja innego konta (#822)
	_trophies_next_ticks = 0
	legacy.unlocked.clear()  # odblokowania innego konta (#817)
	_legacy_next_ticks = 0
	season = null  # stan sezonu innego konta (#640)
	rulers = null  # i władcy (#871)
	treasury = null  # i Skarbiec (#832)
	_treasury_next_ticks = 0
	_rulers_next = {}
	_season_next_ticks = 0
	google_switched.emit()
	return true


## Gracz odrzucił konto Google z innym zamkiem: jego sesja odchodzi (wylogowanie), gość zostaje.
func reject_google_account() -> void:
	if _google_pending == null:
		return
	var token := _google_pending.access_token
	_google_pending = null
	_google_send(GoogleCall.LOGOUT, GoogleAuth.LOGOUT_PATH, {}, token)


func _google_send(call: int, path: String, body: Dictionary, token: String) -> bool:
	_google_call = call
	if fake_transport:
		sent_requests.append({"call": call, "path": path, "body": body, "token": token})
		return true
	if _google == null:
		_google_call = GoogleCall.NONE
		return false
	var err := _google.request(config.url + path, headers_for(config.key, token), HTTPClient.METHOD_POST,
			JSON.stringify(body))
	if err != OK:
		handle_google(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_google_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	handle_google(_google_call, result, code, body.get_string_from_utf8())


## Obsługa odpowiedzi logowania Google (bez sieci, wołana też z testów). Błędy nie zmieniają stanu
## połączenia ani sesji gościa; odpowiedzi i tokenów nie logujemy.
func handle_google(call: int, result: int, code: int, body: String) -> void:
	_google_call = GoogleCall.NONE
	if call == GoogleCall.LOGOUT or call == GoogleCall.NONE:
		return
	var outcome := outcome_of(result, code)
	if outcome == Outcome.NETWORK:
		_google_finish(GoogleAuth.Result.NETWORK)
		return
	if outcome == Outcome.REJECTED:
		if call == GoogleCall.LINK and GoogleAuth.identity_taken(code, body):
			# konto Google ma już gracza: logujemy się nim, a decyzja należy do gracza
			_google_send(GoogleCall.SIGN_IN, GoogleAuth.TOKEN_PATH,
					GoogleAuth.sign_in_body(_google_token, _google_nonce), "")
			return
		_google_finish(GoogleAuth.Result.FAILED)
		return
	var data: Variant = SupabaseConfig.parse_json(body)
	var s: SupabaseSession = SupabaseSession.from_auth_response(data as Dictionary, _now()) \
			if data is Dictionary else null
	if s == null:
		_google_finish(GoogleAuth.Result.FAILED)
		return
	if call == GoogleCall.SIGN_IN and session != null and s.user_id != session.user_id:
		_google_token = ""
		_google_nonce = ""
		_google_pending = s
		google_conflict.emit()
		return
	session = s
	if session.save(session_path) != OK:
		push_warning("Nie udało się zapisać sesji konta na telefonie")
	_google_finish(GoogleAuth.Result.LINKED)


func _google_finish(result: int) -> void:
	_google_token = ""
	_google_nonce = ""
	google_done.emit(result)


## Nagłówki zapytań do REST API w imieniu gracza (#23): klucz publishable i token konta.
func rest_headers() -> PackedStringArray:
	return headers_for(config.key, session.access_token if session != null else "")


## Pobiera politykę wersji (#336); wynik w `version_policy_loaded`. Działa też bez konta i przy
## kłopotach z logowaniem (tylko klucz publishable), bo stary klient ma się dowiedzieć o blokadzie.
## False, gdy serwer nie jest skonfigurowany; gdy sprawdzenie już trwa, sygnał przyjdzie z tamtego.
func check_version() -> bool:
	if config == null or not config.is_ready():
		return false
	if _version_pending:
		return true
	_version_pending = true
	if fake_transport:
		sent_requests.append({"path": ClientVersion.POLICY_PATH, "body": {}})
		return true
	if _version == null:
		_version_pending = false
		return false
	var err := _version.request(config.url + ClientVersion.POLICY_PATH, headers_for(config.key, ""),
			HTTPClient.METHOD_POST, "{}")
	if err != OK:
		handle_version(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func handle_version(result: int, code: int, body: String) -> void:
	_version_pending = false
	var policy: ClientVersion.Policy = null
	if outcome_of(result, code) == Outcome.OK:
		policy = ClientVersion.Policy.parse(body)
	version_policy_loaded.emit(policy, policy != null)


## Każda odpowiedź serwera przechodzi tędy: 426 to `update_required` (#336). Sygnał idzie raz,
## do `clear_update_block` po nowym sprawdzeniu wersji.
func note_status(code: int) -> void:
	if code == 401:
		_refresh_after_unauthorized()
	if code != ClientVersion.HTTP_UPDATE_REQUIRED or update_blocked:
		return
	update_blocked = true
	update_required.emit()


## 401 z Edge Function albo REST (#501): token wygasł albo konta już nie ma. Odświeżenie sesji to
## rozstrzyga, bo usunięte konto nie ma już tokenu odświeżania (wtedy `_account_lost`). Najwyżej raz
## na FORCED_REFRESH_GAP_MS, żeby trwała odmowa nie odświeżała w kółko.
func _refresh_after_unauthorized() -> void:
	if session == null or _pending != Call.NONE:
		return
	var now := Time.get_ticks_msec()
	if _forced_refresh_ms >= 0 and now - _forced_refresh_ms < FORCED_REFRESH_GAP_MS:
		return
	_forced_refresh_ms = now
	session.expires_at = 0
	connect_now()


func clear_update_block() -> void:
	update_blocked = false


## Nowy stan zamku do wysłania (#23). Bez sieci zostaje w pamięci i pójdzie po połączeniu (main
## woła to też po wejściu w ONLINE). Zapis idzie najwyżej co `PUSH_INTERVAL_S`; w trakcie żądania
## nowy stan tylko podmienia poprzedni, więc częsty zapis lokalny niczego nie gubi.
## `nickname` pusty i `can_push` false: gracz bez tożsamości, zamek może tylko wrócić z serwera.
func sync_castle(map_seed: int, save_version: int, data: Dictionary,
		nickname: String = "", can_push: bool = true) -> void:
	if not CastleSync.is_valid_map_seed(map_seed):
		return
	_castle_map_seed = map_seed
	_castle_save_version = save_version
	_castle_data = data
	castle_stamp += 1
	_nickname = nickname
	_can_push = can_push
	_castle_dirty = true
	_conflicts = 0
	_castle_pump()


## Czy zmiany zamku z telefonu jeszcze nie doszły na serwer (#929): stan czeka na wysłanie albo zapis jest w drodze.
## False, gdy zapisu i tak nie będzie (bez sieci, bez tożsamości, zamek wstrzymany), więc nie warto na niego czekać.
func is_castle_unsent() -> bool:
	if update_blocked or _castle_hold or not _can_push or not is_online():
		return false
	return _castle_dirty or _castle_call in [CastleCall.GET, CastleCall.INSERT, CastleCall.PUSH]


## Prosi serwer o opłatę nieopłaconych machin (#1327) razem z najbliższym zapisem zamku; wynik w `siege_synced`
## i `siege_pay_done`. False, gdy zapis i tak nie pójdzie (jak `is_castle_unsent`), zamek z serwera nie jest jeszcze
## odczytany albo poprzednia prośba trwa. Wywołujący zapisuje potem zamek i woła `flush`.
func pay_siege() -> bool:
	if _siege_pay or update_blocked or _castle_hold or not _can_push or not is_online() \
			or _checked_user != user_id():
		return false
	_siege_pay = true
	_castle_dirty = true
	return true


## Kończy prośbę o opłatę machin; po nieudanym zapisie przepada, żeby złoto nie zeszło później bez wiedzy gracza.
func _end_siege_pay(sent: bool) -> void:
	if not _siege_pay:
		return
	_siege_pay = false
	_siege_pay_sent = false
	siege_pay_done.emit(sent)


## Czy stan zamku o numerze `stamp` (castle_stamp) albo nowszy jest już na serwerze.
func is_castle_saved(stamp: int) -> bool:
	return _saved_stamp >= stamp


## Czy serwer nie przyjął pierwszego zamku tego konta (LEKCJE, L8). Dar władcy wymaga zamku na serwerze, więc
## do „Zacznij od nowa” każdy odbiór dostałby `no_castle`.
func is_castle_refused() -> bool:
	return not _refused_user.is_empty() and _refused_user == user_id()


## Szuka 3 przeciwników (#24, Edge Function `find_targets`); wynik przychodzi w `targets_found`.
## False, gdy nie ma sieci albo trwa prośba o kartę Odwetu (#41); gdy poprzednie szukanie jeszcze trwa,
## sygnał przyjdzie z tamtego.
func find_targets() -> bool:
	if _targets_pending:
		return _revenge_of.is_empty()
	if not is_online() or user_id().is_empty():
		return false
	if fake_transport:
		# testy: odpowiedź podaje handle_targets
		_targets_pending = true
		return true
	if _rpc == null:
		return false
	_targets_pending = true
	var err := _rpc.request(config.url + TargetSearch.PATH, rest_headers(), HTTPClient.METHOD_POST, "{}")
	if err != OK:
		handle_targets(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Karta Odwetu (#41, `find_targets` z `revenge_of`) za atak `attack_id` z historii obron; wynik w `revenge_found`.
## False: brak sieci albo trwa inne szukanie celów (wtedy nic nie idzie).
func find_revenge(attack_id: String) -> bool:
	if _targets_pending or not is_online() or user_id().is_empty():
		return false
	_targets_pending = true
	_revenge_of = attack_id
	var body := TargetSearch.revenge_request(attack_id)
	if fake_transport:
		sent_requests.append({"path": TargetSearch.PATH, "body": body})
		return true
	if _rpc == null:
		_targets_pending = false
		_revenge_of = ""
		return false
	var err := _rpc.request(config.url + TargetSearch.PATH, rest_headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		handle_targets(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Obsługa odpowiedzi `find_targets` (bez sieci, wołana też z testów); po `find_revenge` idzie do `revenge_found`.
func handle_targets(result: int, code: int, body: String) -> void:
	_targets_pending = false
	if not _revenge_of.is_empty():
		var attack := _revenge_of
		_revenge_of = ""
		var error := edge_error(result, code, body)
		var t := TargetSearch.parse_revenge(SupabaseConfig.parse_json(body), attack) if error.is_empty() else null
		if error.is_empty() and t == null:
			error = REJECTED_ERROR
		revenge_found.emit(t, error)
		return
	if outcome_of(result, code) != Outcome.OK:
		targets_found.emit([] as Array[TargetSearch.Target], false,
				result == HTTPRequest.RESULT_SUCCESS and code == 429)
		return
	targets_found.emit(TargetSearch.parse_response(SupabaseConfig.parse_json(body)), true, false)


## Tabela rankingu `kind` (RankingBoard.Kind, #27) epoki `age`; wynik przychodzi w `ranking_loaded`, a Sala chwały (#877)
## w `hall_loaded`. False, gdy nie ma sieci. Gdy trwa żądanie innej tabeli, ta idzie zaraz po nim.
func load_ranking(kind: int, age: int) -> bool:
	if not is_online() or user_id().is_empty():
		return false
	if _ranking_kind >= 0:
		# ta sama tabela już idzie; inna czeka (prośba o bieżącą nie kasuje czekającej)
		if kind != _ranking_kind or age != _ranking_age:
			_ranking_next = kind
			_ranking_next_age = age
		return true
	_ranking_kind = kind
	_ranking_age = age
	if fake_transport:
		sent_requests.append({"path": RankingBoard.PATH, "body": RankingBoard.request(kind, age)})
		return true
	if _ranking == null:
		_ranking_kind = -1
		return false
	var err := _ranking.request(config.url + RankingBoard.PATH, rest_headers(), HTTPClient.METHOD_POST,
			JSON.stringify(RankingBoard.request(kind, age)))
	if err != OK:
		handle_ranking(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Obsługa odpowiedzi `ranking` (bez sieci, wołana też z testów).
func handle_ranking(result: int, code: int, body: String) -> void:
	var kind := _ranking_kind
	var age := _ranking_age
	_ranking_kind = -1
	if kind < 0:
		return
	var ok := outcome_of(result, code) == Outcome.OK
	if kind == RankingBoard.Kind.HALL:
		hall_loaded.emit(HallOfFame.parse_response(SupabaseConfig.parse_json(body)) if ok else HallOfFame.Board.new(), ok)
	elif not ok:
		ranking_loaded.emit(kind, age, [] as Array[RankingBoard.Row], false)
	else:
		ranking_loaded.emit(kind, age, RankingBoard.parse_response(SupabaseConfig.parse_json(body), kind, age), true)
	var next := _ranking_next
	_ranking_next = -1
	if next >= 0:
		load_ranking(next, _ranking_next_age)


## Stan sezonu gracza (#640); wynik przychodzi w `season_loaded`. False, gdy nie ma sieci. Prośba w trakcie
## żądania nic nie wysyła (odpowiedź i tak przyjdzie).
func load_season() -> bool:
	if not is_online() or user_id().is_empty():
		return false
	if _season_busy:
		return true
	_season_busy = true
	_season_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	if fake_transport:
		season_requests += 1
		return true
	if _season == null:
		_season_busy = false
		return false
	var err := _season.request(config.url + SeasonState.PATH, rest_headers(), HTTPClient.METHOD_POST,
			JSON.stringify(SeasonState.request()))
	if err != OK:
		handle_season(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Obsługa odpowiedzi `season` (bez sieci, wołana też z testów): stan do `season`, następne pobranie za
## SeasonState.REFRESH_S. Przy błędzie stan zostaje, a ponowna próba idzie po RETRY_S[3].
func handle_season(result: int, code: int, body: String) -> void:
	if not _season_busy:
		return
	_season_busy = false
	var state: SeasonState = null
	if outcome_of(result, code) == Outcome.OK:
		state = SeasonState.parse_response(SupabaseConfig.parse_json(body), Time.get_ticks_msec())
	if state != null:
		season = state
		_season_next_ticks = Time.get_ticks_msec() + SeasonState.REFRESH_S * 1000
	season_loaded.emit(state, state != null)


## Stan władców gracza (#871, Edge Function `rulers`); wynik w `rulers_loaded`. False: brak sieci albo inne żądanie
## władców jeszcze trwa. Wybór i kolejność wysłane w trakcie pobierania stanu idą zaraz po nim.
func load_rulers() -> bool:
	return _rulers_send(RulerCall.STATE, RulerNet.state_request())


## Wybór władcy na trwający sezon (#871) albo władcy ze stylem do nowego zamku (#1212, #1351); odpowiedź w `ruler_chosen`. False: brak
## sieci albo inne żądanie trwa.
func choose_ruler(ruler: String) -> bool:
	return _rulers_send(RulerCall.CHOOSE, RulerNet.choose_request(ruler))


## Kolejność władców w drafcie (#871); odpowiedź w `ruler_prefs_saved`. False: brak sieci albo inne żądanie trwa.
func save_ruler_prefs(order: Array[String]) -> bool:
	return _rulers_send(RulerCall.PREFS, RulerNet.prefs_request(order))


## Czy żądanie władców jest w drodze.
func is_rulers_pending() -> bool:
	return _rulers_call != RulerCall.NONE


## Czy stan władców właśnie się pobiera (`rulers_loaded` jeszcze przyjdzie).
func is_rulers_loading() -> bool:
	return _rulers_call == RulerCall.STATE


## Obsługa odpowiedzi `rulers` (bez sieci, wołana też z testów). Udany wybór i kolejność trafiają też do `rulers`,
## a błąd nie kasuje ostatniego stanu.
func handle_rulers(call: int, result: int, code: int, body: String) -> void:
	_rulers_call = RulerCall.NONE
	match call:
		RulerCall.STATE:
			var state: RulerNet.State = null
			if outcome_of(result, code) == Outcome.OK:
				state = RulerNet.parse_state(SupabaseConfig.parse_json(body), Time.get_ticks_msec())
			if state != null:
				rulers = state
			rulers_loaded.emit(state, state != null)
		RulerCall.CHOOSE:
			var error := edge_error(result, code, body)
			var ruler := RulerNet.parse_choose(SupabaseConfig.parse_json(body)) if error.is_empty() else ""
			if error.is_empty() and ruler.is_empty():
				error = REJECTED_ERROR
			if error.is_empty() and rulers != null:
				rulers.castle = ruler if Rulers.is_castle_ruler(ruler) else ""
				if not Rulers.is_castle_ruler(ruler) and rulers.season > 0:
					rulers.chosen = ruler
			ruler_chosen.emit(ruler, error)
		RulerCall.PREFS:
			var error := edge_error(result, code, body)
			var kind := rulers.draft_kind if rulers != null else RulerNet.KIND_RULER
			var prefs := RulerNet.parse_prefs(SupabaseConfig.parse_json(body), kind) if error.is_empty() else [] as Array[String]
			if error.is_empty() and prefs.is_empty():
				error = REJECTED_ERROR
			if error.is_empty() and rulers != null:
				rulers.draft_prefs = prefs
			ruler_prefs_saved.emit(prefs, error)
	if not _rulers_next.is_empty():
		var next := _rulers_next
		_rulers_next = {}
		if not _rulers_send(int(next["call"]), next["body"] as Dictionary):
			_rulers_failed(int(next["call"]))


## Żądanie, które nie wyszło po pobraniu stanu: odpowiedź jak przy braku sieci.
func _rulers_failed(call: int) -> void:
	if call == RulerCall.CHOOSE:
		ruler_chosen.emit("", NETWORK_ERROR)
	elif call == RulerCall.PREFS:
		ruler_prefs_saved.emit([] as Array[String], NETWORK_ERROR)


func _rulers_send(call: int, body: Dictionary) -> bool:
	if not is_online() or user_id().is_empty():
		return false
	if _rulers_call != RulerCall.NONE:
		# zapis czeka na koniec pobierania stanu; drugi zapis naraz nie idzie
		if _rulers_call != RulerCall.STATE or call == RulerCall.STATE or not _rulers_next.is_empty():
			return false
		_rulers_next = {"call": call, "body": body}
		return true
	_rulers_call = call
	if fake_transport:
		ruler_requests.append({"call": call, "body": body})
		return true
	if _rulers == null:
		_rulers_call = RulerCall.NONE
		return false
	var err := _rulers.request(config.url + RulerNet.PATH, rest_headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		handle_rulers(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_rulers_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_rulers(_rulers_call, result, code, body.get_string_from_utf8())


## Stan Skarbca (#832, Edge Function `showcase`); wynik w `treasury_loaded`. False: brak sieci albo żądanie Skarbca
## jeszcze trwa.
func load_treasury() -> bool:
	_treasury_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	return _treasury_send(TreasuryNet.state_request())


## Zmiana wyboru w Skarbcu (#832, treść z TreasuryNet.*_request); nowy stan w `treasury_loaded`. False: brak sieci
## albo żądanie Skarbca jeszcze trwa.
func pick_showcase(body: Dictionary) -> bool:
	return _treasury_send(body)


## Czy żądanie Skarbca jest w drodze.
func is_treasury_busy() -> bool:
	return _treasury_busy


## Obsługa odpowiedzi `showcase` (bez sieci, wołana też z testów): udany stan trafia do `treasury`.
func handle_treasury(result: int, code: int, body: String) -> void:
	_treasury_busy = false
	var error := edge_error(result, code, body)
	var state: TreasuryNet.State = null
	if error.is_empty():
		state = TreasuryNet.parse_state(SupabaseConfig.parse_json(body))
		if state == null:
			error = REJECTED_ERROR
		else:
			treasury = state
			_treasury_next_ticks = Time.get_ticks_msec() + TreasuryNet.REFRESH_S * 1000
	treasury_loaded.emit(state, error)


func _treasury_send(body: Dictionary) -> bool:
	if _treasury_busy or not is_online() or user_id().is_empty():
		return false
	_treasury_busy = true
	if fake_transport:
		treasury_requests.append(body)
		return true
	if _treasury == null:
		_treasury_busy = false
		return false
	var err := _treasury.request(config.url + TreasuryNet.PATH, rest_headers(), HTTPClient.METHOD_POST,
			JSON.stringify(body))
	if err != OK:
		handle_treasury(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_treasury_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_treasury(result, code, body.get_string_from_utf8())


## Obrony gracza zakończone po `since_s` (unix s); wynik przychodzi w `defenses_loaded`. False, gdy
## nie ma sieci albo poprzednie żądanie jeszcze trwa.
func load_defenses(since_s: int) -> bool:
	if _defenses_pending or not is_online():
		return false
	var p := DefenseLog.path(user_id(), since_s)
	if p.is_empty():
		return false
	_defenses_pending = true
	if fake_transport:
		sent_requests.append({"path": p})
		return true
	if _defenses == null:
		_defenses_pending = false
		return false
	var err := _defenses.request(config.url + p, rest_headers(), HTTPClient.METHOD_GET)
	if err != OK:
		handle_defenses(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Obsługa odpowiedzi z obronami (bez sieci, wołana też z testów).
func handle_defenses(result: int, code: int, body: String) -> void:
	_defenses_pending = false
	if outcome_of(result, code) != Outcome.OK:
		defenses_loaded.emit([] as Array[Dictionary], false)
		return
	defenses_loaded.emit(DefenseLog.parse_response(SupabaseConfig.parse_json(body)), true)


## PD komendanta za obrony przed graczami po numerze `after_id` (ADR 0163); wynik w `defense_xp_loaded`. False, gdy
## nie ma sieci albo poprzednie żądanie jeszcze trwa.
func load_defense_xp(after_id: int) -> bool:
	if _defense_xp_pending or not is_online():
		return false
	var p := DefenseLog.xp_path(user_id(), after_id)
	if p.is_empty():
		return false
	_defense_xp_pending = true
	if fake_transport:
		sent_requests.append({"path": p})
		return true
	if _defense_xp == null:
		_defense_xp_pending = false
		return false
	var err := _defense_xp.request(config.url + p, rest_headers(), HTTPClient.METHOD_GET)
	if err != OK:
		handle_defense_xp(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Obsługa odpowiedzi z PD za obrony (bez sieci, wołana też z testów).
func handle_defense_xp(result: int, code: int, body: String) -> void:
	_defense_xp_pending = false
	if outcome_of(result, code) != Outcome.OK:
		defense_xp_loaded.emit([] as Array[Generals.DefenseXp], false)
		return
	defense_xp_loaded.emit(DefenseLog.parse_xp(SupabaseConfig.parse_json(body)), true)


## Historia obron gracza (#328, Edge Function `defense_history`); odpowiedź w `defense_reports_loaded`.
## Id gracza serwer bierze z tokenu, więc treść jest pusta. False: brak sieci albo poprzednie żądanie
## jeszcze trwa (wtedy jego odpowiedź też przyjdzie w `defense_reports_loaded`).
func load_defense_reports() -> bool:
	if _reports_pending or not is_online() or user_id().is_empty():
		return false
	_reports_pending = true
	if fake_transport:
		sent_requests.append({"path": DefenseLog.HISTORY_PATH, "body": {}})
		return true
	if _reports == null:
		_reports_pending = false
		return false
	var err := _reports.request(config.url + DefenseLog.HISTORY_PATH, rest_headers(), HTTPClient.METHOD_POST, "{}")
	if err != OK:
		handle_reports(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Czy historia obron jest w drodze.
func is_reports_pending() -> bool:
	return _reports_pending


## Obsługa odpowiedzi z raportami obron (bez sieci, wołana też z testów).
func handle_reports(result: int, code: int, body: String) -> void:
	_reports_pending = false
	if outcome_of(result, code) != Outcome.OK:
		defense_reports_loaded.emit([] as Array[DefenseLog.Report], false)
		return
	defense_reports_loaded.emit(DefenseLog.parse_history(SupabaseConfig.parse_json(body)), true)


## Zapis tokenu push urządzenia z przełącznikami „Ataki” i „Wóz kupca” i językiem (#30, #1013, ADR 0169, Edge Function `push_token`); odpowiedź
## w `push_token_saved`. Id gracza serwer bierze z tokenu konta. False: brak sieci, zły token albo
## poprzedni zapis jeszcze trwa.
func save_push_token(token: String, attacks: bool, merchant: bool, lang: String) -> bool:
	if _push_pending or not is_online() or user_id().is_empty() or not PushNotifications.is_valid_token(token):
		return false
	if not fake_transport and _push == null:
		return false
	_push_pending = true
	_send_push(PushNotifications.save_request(token, attacks, merchant, lang))
	return true


func _send_push(body: Dictionary) -> void:
	_push_body = body
	if fake_transport:
		sent_requests.append({"path": PushNotifications.PATH, "body": body})
		return
	var err := _push.request(config.url + PushNotifications.PATH, rest_headers(), HTTPClient.METHOD_POST,
			JSON.stringify(body))
	if err != OK:
		handle_push(HTTPRequest.RESULT_CANT_CONNECT, 0, "")


## Obsługa odpowiedzi zapisu tokenu (bez sieci, wołana też z testów). Treści nie logujemy.
## Serwer sprzed ADR 0169 nie zna pola `lang` (400 `invalid_body`): wtedy raz ponawiamy zapis bez niego, żeby
## token i przełączniki zapisały się mimo to (pushe są tam tylko po polsku).
func handle_push(result: int, code: int, body: String) -> void:
	if code == 400 and _push_body.has("lang") and edge_error(result, code, body) == "invalid_body":
		var legacy := _push_body.duplicate()
		legacy.erase("lang")
		_send_push(legacy)
		return
	_push_pending = false
	_push_body = {}
	push_token_saved.emit(outcome_of(result, code) == Outcome.OK)


## Dane powtórki obrony `attack_id` (#29); odpowiedź w `replay_loaded`. False: brak sieci albo inne
## żądanie ataku jeszcze trwa.
func load_replay(attack_id: String) -> bool:
	return _attack_send(AttackCall.REPLAY, AttackReplay.PATH, AttackReplay.request(attack_id))


## Start ataku na gracza `defender_id` armią `army` (oddziały [rodzaj, liczba]); odpowiedź przychodzi
## w `attack_started`. Armia z rezerwami (#691) idzie w kolejności wejścia z `front` (oddziały 1. fali),
## a od 3 fal z ich wielkościami `sizes` (ADR 0172);
## `revenge_of` to id ataku przy Odwecie (#41). False: brak sieci albo inne żądanie ataku jeszcze trwa (wtedy nic nie idzie).
func start_attack(defender_id: String, army: Array, front: int = 0, revenge_of: String = "",
		sizes: Array[int] = [], tent: bool = false, wagons: int = 0) -> bool:
	return _attack_send(AttackCall.START, AttackStart.PATH,
			AttackStart.request_player(defender_id, army, front, revenge_of, sizes, tent, wagons))


## Start ataku na zamek-bota `bot_idx` (#242, ranking PvE) armią `army`, z planem `plan` i rodzajem generała
## `general` (#413: serwer od razu zatwierdza plan); odpowiedź w `attack_started` (z `bot_idx`, seedem bitwy
## i danymi bitwy z serwera). False: brak sieci albo inne żądanie ataku jeszcze trwa.
func start_bot_attack(bot_idx: int, army: Array, plan: AttackPlan = null, general: int = -1, front: int = 0,
		sizes: Array[int] = [], tent: bool = false, wagons: int = 0) -> bool:
	return _attack_send(AttackCall.START, AttackStart.PATH,
			AttackStart.request_bot(bot_idx, army, plan, general, front, sizes, tent, wagons))


## Wynik ataku (`AttackFinish.request` / `PlayerCastle.finish_request`); odpowiedź w `attack_finished`.
## Ponowienie tej samej treści po błędzie sieci jest bezpieczne: serwer zwraca zapisany wynik.
func finish_attack(body: Dictionary) -> bool:
	return _attack_send(AttackCall.FINISH, AttackFinish.PATH, body)


## Start fali PvE `wave` na serwerze (#288); odpowiedź w `wave_started`. False: brak sieci albo inne
## żądanie ataku jeszcze trwa (wtedy fala idzie bez serwera i bez nagrody).
func start_wave(wave: int) -> bool:
	return _attack_send(AttackCall.WAVE_START, WaveReport.PATH, WaveReport.start_request(wave))


## Wynik fali PvE (WaveReport.finish); odpowiedź w `wave_finished`. Ponowienie tej samej treści po błędzie
## sieci jest bezpieczne: serwer zwraca zapisany wynik bez drugiej nagrody.
func finish_wave(body: Dictionary) -> bool:
	return _attack_send(AttackCall.WAVE_FINISH, WaveReport.PATH, body)


## Zatwierdzenie planu ataku na gracza (#28) z planem `plan` (#29); pełne kopie, zapisany plan i badania
## przychodzą w `attack_launched`. Ponowienie po błędzie sieci jest bezpieczne: serwer zwraca te same
## kopie i plan z pierwszego zatwierdzenia.
func launch_attack(attack_id: String, plan: AttackPlan, general: int = -1) -> bool:
	return _attack_send(AttackCall.LAUNCH, AttackLaunch.PATH, AttackLaunch.request(attack_id, plan, general))


## Zwiad na gracza `defender_id` (#28); odpowiedź w `scout_sent`. False: brak sieci albo inne
## żądanie zwiadu w toku.
func send_scout(defender_id: String, duration: int) -> bool:
	return _scout_send(ScoutCall.SEND, ScoutNet.SEND_PATH, ScoutNet.request(defender_id, duration))


## Raporty zwiadu (#28); odpowiedź w `scout_reports_loaded`.
func load_scout_reports() -> bool:
	return _scout_send(ScoutCall.REPORTS, ScoutNet.REPORTS_PATH, {})


func is_scout_pending() -> bool:
	return _scout_call != ScoutCall.NONE


## Obsługa odpowiedzi `scout` / `scout_reports` (bez sieci, wołana też z testów).
func handle_scout(call: int, result: int, code: int, body: String) -> void:
	_scout_call = ScoutCall.NONE
	var error := edge_error(result, code, body)
	match call:
		ScoutCall.SEND:
			var send := ScoutNet.parse_send(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and send.is_empty():
				error = REJECTED_ERROR
			scout_sent.emit(send, error)
		ScoutCall.REPORTS:
			if not error.is_empty():
				scout_reports_loaded.emit([] as Array[Dictionary], false)
			else:
				scout_reports_loaded.emit(ScoutNet.parse_reports(SupabaseConfig.parse_json(body)), true)


func _scout_send(call: int, path: String, body: Dictionary) -> bool:
	if _scout_call != ScoutCall.NONE or not is_online() or user_id().is_empty():
		return false
	_scout_call = call
	if fake_transport:
		sent_requests.append({"call": call, "path": path, "body": body})
		return true
	if _scout == null:
		_scout_call = ScoutCall.NONE
		return false
	var err := _scout.request(config.url + path, rest_headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		handle_scout(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_scout_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_scout(_scout_call, result, code, body.get_string_from_utf8())


## Katalog sklepu (#408, `public.shop_catalog`); odpowiedź w `shop_loaded`. False: brak sieci albo inne żądanie
## sklepu jeszcze trwa.
func load_shop() -> bool:
	return _shop_send(ShopCall.CATALOG, ShopNet.CATALOG_PATH, {})


## Katalog wozu kupca (#268, `public.merchant_catalog`); odpowiedź w `merchant_loaded`. False: brak sieci albo inne
## żądanie sklepu jeszcze trwa.
func load_merchant() -> bool:
	return _shop_send(ShopCall.MERCHANT, ShopNet.MERCHANT_PATH, ShopNet.merchant_request())


## Czy wóz kupca stoi teraz przy zamku (#268, ADR 0120): flaga wizyty aktywna i z oboma końcami okna. Tylko
## widoczność; ofertę sprzedaje serwer, tylko w czasie wizyty.
func is_merchant_here() -> bool:
	return flags.is_active(ShopNet.MERCHANT_FLAG) and flags.has_window(ShopNet.MERCHANT_FLAG)


## Odbiór oferty `offer_id` (#408, Edge Function `shop_claim`); odpowiedź w `shop_claimed`. False: brak sieci albo
## inne żądanie sklepu jeszcze trwa.
func claim_offer(offer_id: int) -> bool:
	return _shop_send(ShopCall.CLAIM, ShopNet.CLAIM_PATH, ShopNet.claim_request(offer_id))


## Czy żądanie sklepu jest w drodze.
func is_shop_pending() -> bool:
	return _shop_call != ShopCall.NONE


## Obsługa odpowiedzi sklepu (bez sieci, wołana też z testów).
func handle_shop(call: int, result: int, code: int, body: String) -> void:
	_shop_call = ShopCall.NONE
	if call == ShopCall.CATALOG:
		if outcome_of(result, code) != Outcome.OK:
			shop_loaded.emit([] as Array[ShopNet.Group], false)
			return
		shop_loaded.emit(ShopNet.parse_catalog(SupabaseConfig.parse_json(body), _now_ms()), true)
	elif call == ShopCall.MERCHANT:
		var ok := outcome_of(result, code) == Outcome.OK
		merchant_loaded.emit(ShopNet.parse_merchant(SupabaseConfig.parse_json(body), _now_ms()) if ok else null, ok)
	elif call == ShopCall.CLAIM:
		var error := edge_error(result, code, body)
		var claim := ShopNet.parse_claim(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
		if error.is_empty() and claim.is_empty():
			error = REJECTED_ERROR
		shop_claimed.emit(claim, error)


func _shop_send(call: int, path: String, body: Dictionary) -> bool:
	if _shop_call != ShopCall.NONE or not is_online() or user_id().is_empty():
		return false
	_shop_call = call
	if fake_transport:
		sent_requests.append({"call": call, "path": path, "body": body})
		return true
	if _shop == null:
		_shop_call = ShopCall.NONE
		return false
	var err := _shop.request(config.url + path, rest_headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		handle_shop(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_shop_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_shop(_shop_call, result, code, body.get_string_from_utf8())


## Katalog ofert za reklamę (#33, `public.ad_catalog`); odpowiedź w `ads_loaded`. False: brak sieci albo inne
## żądanie reklam jeszcze trwa.
func load_ads() -> bool:
	return _ads_send(AdCall.CATALOG, AdNet.CATALOG_PATH, HTTPClient.METHOD_POST, {})


## Nonce przed reklamą dla oferty `offer_id` (#33, Edge Function `ad_reward`); `resource` -1: bez wyboru surowca.
## Odpowiedź w `ad_started`. False: brak sieci albo inne żądanie reklam jeszcze trwa.
func start_ad(offer_id: int, resource: int = -1) -> bool:
	return _ads_send(AdCall.START, AdNet.START_PATH, HTTPClient.METHOD_POST, AdNet.start_request(offer_id, resource))


## Odczyt własnego wiersza `ad_rewards` po nonce (#33); odpowiedź w `ad_polled`. False: zły nonce, brak sieci albo
## inne żądanie reklam jeszcze trwa.
func poll_ad(nonce: String) -> bool:
	var path := AdNet.poll_path(nonce)
	return not path.is_empty() and _ads_send(AdCall.POLL, path, HTTPClient.METHOD_GET, {})


## Okna ×2 produkcji (#33, `public.castle_boosts`); odpowiedź w `boosts_loaded`. False: brak sieci albo inne żądanie
## reklam jeszcze trwa.
func load_boosts() -> bool:
	return _ads_send(AdCall.BOOSTS, AdNet.BOOSTS_PATH, HTTPClient.METHOD_GET, {})


## Czy żądanie reklam jest w drodze.
func is_ads_pending() -> bool:
	return _ads_call != AdCall.NONE


## Obsługa odpowiedzi reklam (bez sieci, wołana też z testów). `server_ms`: czas serwera z nagłówka Date.
func handle_ads(call: int, result: int, code: int, body: String, server_ms: int = -1) -> void:
	_ads_call = AdCall.NONE
	var ok := outcome_of(result, code) == Outcome.OK
	match call:
		AdCall.CATALOG:
			ads_loaded.emit(AdNet.parse_catalog(SupabaseConfig.parse_json(body), _now_ms()) if ok else AdNet.Catalog.new(), ok)
		AdCall.START:
			var error := edge_error(result, code, body)
			var start := AdNet.parse_start(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and start.is_empty():
				error = REJECTED_ERROR
			ad_started.emit(start, error)
		AdCall.POLL:
			ad_polled.emit(AdNet.parse_poll(SupabaseConfig.parse_json(body)) if ok else {}, ok)
		AdCall.BOOSTS:
			var windows := AdNet.parse_boosts(SupabaseConfig.parse_json(body)) if ok else [] as Array[PackedInt64Array]
			boosts_loaded.emit(AdNet.to_phone_clock(windows, server_ms, _now_ms()), ok)


func _ads_send(call: int, path: String, method: int, body: Dictionary) -> bool:
	if _ads_call != AdCall.NONE or not is_online() or user_id().is_empty():
		return false
	_ads_call = call
	if fake_transport:
		sent_requests.append({"call": call, "path": path, "body": body})
		return true
	if _ads == null:
		_ads_call = AdCall.NONE
		return false
	var data := JSON.stringify(body) if method == HTTPClient.METHOD_POST else ""
	var err := _ads.request(config.url + path, rest_headers(), method, data)
	if err != OK:
		handle_ads(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_ads_completed(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_ads(_ads_call, result, code, body.get_string_from_utf8(), FeatureFlags.date_from_headers(headers))


## Płatne paczki złota (#894, Edge Function `purchase`); odpowiedź w `purchases_loaded`. False: brak sieci albo inne
## żądanie zakupów jeszcze trwa (tak samo niżej).
func load_purchases() -> bool:
	return _purchase_send(PurchaseCall.CATALOG, BillingNet.catalog_request())


## Zgoda serwera na zakup oferty `offer_id` przed zapłatą; odpowiedź w `purchase_started`.
func start_purchase(o: ShopNet.Offer) -> bool:
	return _purchase_send(PurchaseCall.START, BillingNet.start_request(o))


## Token opłaconego zakupu do sprawdzenia w Google; odpowiedź w `purchase_confirmed`.
func confirm_purchase(product: String, token: String) -> bool:
	return _purchase_send(PurchaseCall.CONFIRM, BillingNet.confirm_request(product, token))


## Obsługa odpowiedzi zakupów (bez sieci, wołana też z testów). Treści odpowiedzi nie logujemy.
func handle_purchase(call: int, result: int, code: int, body: String) -> void:
	_purchase_call = PurchaseCall.NONE
	var data: Variant = SupabaseConfig.parse_json(body)
	var error := edge_error(result, code, body)
	match call:
		PurchaseCall.CATALOG:
			purchases_loaded.emit(BillingNet.parse_catalog(data if error.is_empty() else null), error.is_empty())
		PurchaseCall.START:
			var start := BillingNet.parse_start(data) if error.is_empty() else {}
			purchase_started.emit(start, REJECTED_ERROR if error.is_empty() and start.is_empty() else error)
		PurchaseCall.CONFIRM:
			var done := BillingNet.parse_confirm(data) if error.is_empty() else {}
			purchase_confirmed.emit(done, REJECTED_ERROR if error.is_empty() and done.is_empty() else error)


func _purchase_send(call: int, body: Dictionary) -> bool:
	if _purchase_call != PurchaseCall.NONE or not is_online() or user_id().is_empty():
		return false
	_purchase_call = call
	if fake_transport:
		sent_requests.append({"call": call, "path": BillingNet.PATH, "body": body})
		return true
	if _purchase == null:
		_purchase_call = PurchaseCall.NONE
		return false
	var err := _purchase.request(config.url + BillingNet.PATH, rest_headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		handle_purchase(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_purchase_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_purchase(_purchase_call, result, code, body.get_string_from_utf8())


## Skrzynka poczty władcy (#411, `public.mail_inbox`); odpowiedź w `mail_loaded`. False: brak sieci albo inne
## żądanie poczty jeszcze trwa.
func load_mail() -> bool:
	var ok := _mail_send(MailCall.INBOX, MailNet.INBOX_PATH, {})
	if ok:
		_mail_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	return ok


## Odbiór nagrody z wiadomości `message_id` (#411, Edge Function `mail_claim`); odpowiedź w `mail_claimed`.
## False: brak sieci albo inne żądanie poczty jeszcze trwa.
func claim_mail(message_id: int) -> bool:
	return _mail_send(MailCall.CLAIM, MailNet.CLAIM_PATH, MailNet.claim_request(message_id))


## Oznacza wiadomość jako przeczytaną na serwerze (#411); idzie w kolejce, gdy poczta jest zajęta albo offline.
func mark_mail_read(message_id: int) -> void:
	if message_id > 0 and not _mail_read_queue.has(message_id):
		_mail_read_queue.append(message_id)
	if _mail_call == MailCall.NONE:
		_mail_send(MailCall.READ, MailNet.READ_PATH, MailNet.read_request(_mail_read_queue[0]))


## Czy żądanie poczty jest w drodze.
func is_mail_pending() -> bool:
	return _mail_call != MailCall.NONE


## Odczyty czekające na wysłanie (testy).
func mail_reads_waiting() -> Array[int]:
	return _mail_read_queue.duplicate()


## Obsługa odpowiedzi poczty (bez sieci, wołana też z testów). Odczyt zdejmuje z kolejki dopiero odpowiedź
## serwera, a brak sieci zostawia go na później.
func handle_mail(call: int, result: int, code: int, body: String) -> void:
	_mail_call = MailCall.NONE
	match call:
		MailCall.INBOX:
			if outcome_of(result, code) != Outcome.OK:
				mail_loaded.emit([] as Array[MailNet.Message], false)
				return
			_mail_next_ticks = Time.get_ticks_msec() + MailNet.REFRESH_S * 1000
			mail_loaded.emit(MailNet.parse_inbox(SupabaseConfig.parse_json(body)), true)
		MailCall.CLAIM:
			var error := edge_error(result, code, body)
			var claim := MailNet.parse_claim(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and claim.is_empty():
				error = REJECTED_ERROR
			mail_claimed.emit(claim, error)
		MailCall.READ:
			if outcome_of(result, code) == Outcome.NETWORK:
				_mail_read_after = Time.get_ticks_msec() + RETRY_S[3] * 1000
			elif not _mail_read_queue.is_empty():
				_mail_read_queue.remove_at(0)


func _mail_send(call: int, path: String, body: Dictionary) -> bool:
	if _mail_call != MailCall.NONE or not is_online() or user_id().is_empty():
		return false
	_mail_call = call
	if fake_transport:
		mail_requests.append({"call": call, "path": path, "body": body})
		return true
	if _mail == null:
		_mail_call = MailCall.NONE
		return false
	var err := _mail.request(config.url + path, rest_headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		handle_mail(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_mail_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_mail(_mail_call, result, code, body.get_string_from_utf8())


## Stan skrzyni Poborcy (#372, `public.tax_status`); odpowiedź w `tax_loaded`. False: brak sieci albo inne
## żądanie skrzyni jeszcze trwa.
func load_tax() -> bool:
	var ok := _tax_send(TaxCall.STATUS, TaxNet.STATUS_PATH)
	if ok:
		_tax_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	return ok


## Stan skrzyni przy następnej klatce (powrót do aplikacji, ukończony Poborca).
func refresh_tax() -> void:
	_tax_next_ticks = 0


## Odbiór skrzyni Poborcy (#372, Edge Function `tax_claim`); odpowiedź w `tax_claimed`. False: brak sieci albo
## inne żądanie skrzyni jeszcze trwa.
func claim_tax() -> bool:
	return _tax_send(TaxCall.CLAIM, TaxNet.CLAIM_PATH)


## Zmiana podatku Poborcy (#1037, Edge Function `tax_set`); odpowiedź w `tax_percent_set`. False: brak sieci, zła
## stawka albo inne żądanie skrzyni jeszcze trwa. Stawkę i blokadę 24 h sprawdza serwer.
func set_tax_percent(percent: int) -> bool:
	if not TaxCollector.PERCENTS.has(percent):
		return false
	return _tax_send(TaxCall.SET, TaxNet.SET_PATH, JSON.stringify({"percent": percent}))


## Obsługa odpowiedzi skrzyni (bez sieci, wołana też z testów). Po odbiorze stan pobiera się od nowa.
func handle_tax(call: int, result: int, code: int, body: String) -> void:
	_tax_call = TaxCall.NONE
	match call:
		TaxCall.STATUS:
			if outcome_of(result, code) != Outcome.OK:
				tax_loaded.emit(null, false)
				return
			_tax_next_ticks = Time.get_ticks_msec() + TaxNet.REFRESH_S * 1000
			tax_loaded.emit(TaxNet.parse_status(SupabaseConfig.parse_json(body), Time.get_ticks_msec()), true)
		TaxCall.CLAIM:
			var error := edge_error(result, code, body)
			var claim := TaxNet.parse_claim(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and claim.is_empty():
				error = REJECTED_ERROR
			_tax_next_ticks = 0
			tax_claimed.emit(claim, error)
		TaxCall.SET:
			var set_error := edge_error(result, code, body)
			var percent := TaxNet.parse_set(SupabaseConfig.parse_json(body)) if set_error.is_empty() else -1
			if set_error.is_empty() and percent < 0:
				set_error = REJECTED_ERROR
			_tax_next_ticks = 0
			tax_percent_set.emit(percent, set_error)


func _tax_send(call: int, path: String, body: String = "{}") -> bool:
	if _tax_call != TaxCall.NONE or not is_online() or user_id().is_empty():
		return false
	_tax_call = call
	if fake_transport:
		tax_requests.append({"call": call, "path": path, "body": body})
		return true
	if _tax == null:
		_tax_call = TaxCall.NONE
		return false
	var err := _tax.request(config.url + path, rest_headers(), HTTPClient.METHOD_POST, body)
	if err != OK:
		handle_tax(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_tax_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_tax(_tax_call, result, code, body.get_string_from_utf8())


## Koniec ochrony nowego gracza (#1124) po wyłączeniu samouczka; po sukcesie `newcomer_loaded(0)`. False: brak
## sieci albo stan ochrony jest w drodze. Wtedy gra ponawia rezygnację po następnym `newcomer_loaded`.
func end_newcomer_protection() -> bool:
	return _newcomer_send(NewcomerCall.END, NewcomerNet.END_PATH)


## Obsługa odpowiedzi ochrony (bez sieci, wołana też z testów).
func handle_newcomer(call: int, result: int, code: int, body: String) -> void:
	_newcomer_call = NewcomerCall.NONE
	if _newcomer_user != user_id():
		_newcomer_next_ticks = 0
		return
	_newcomer_next_ticks = Time.get_ticks_msec() + NewcomerNet.REFRESH_S * 1000
	if outcome_of(result, code) != Outcome.OK:
		return
	var left := 0 if call == NewcomerCall.END else NewcomerNet.parse_left(SupabaseConfig.parse_json(body))
	if left == NewcomerNet.UNKNOWN:
		return
	if left == 0:
		_newcomer_ended_user = user_id()
	newcomer_loaded.emit(left)


func _newcomer_send(call: int, path: String) -> bool:
	if _newcomer_call != NewcomerCall.NONE or not is_online() or user_id().is_empty():
		return false
	_newcomer_call = call
	_newcomer_user = user_id()
	if fake_transport:
		newcomer_requests.append(path)
		return true
	if _newcomer == null:
		_newcomer_call = NewcomerCall.NONE
		return false
	var err := _newcomer.request(config.url + path, rest_headers(), HTTPClient.METHOD_POST, "{}")
	if err != OK:
		handle_newcomer(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_newcomer_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_newcomer(_newcomer_call, result, code, body.get_string_from_utf8())


## Stan obu ochron przed atakiem od razu, np. po powrocie do gry: zegar telefonu w uśpieniu stoi.
func refresh_protection() -> void:
	_newcomer_next_ticks = 0
	_shield_next_ticks = 0


## Obsługa odpowiedzi o tarczy po obronie (#1234; bez sieci, wołana też z testów).
func handle_shield(result: int, code: int, body: String) -> void:
	_shield_busy = false
	_shield_next_ticks = Time.get_ticks_msec() + AttackShield.REFRESH_S * 1000
	if _shield_user != user_id() or outcome_of(result, code) != Outcome.OK:
		return
	var left := AttackShield.parse_left(SupabaseConfig.parse_json(body))
	if left != NewcomerNet.UNKNOWN:
		shield_loaded.emit(left)


func _shield_send() -> void:
	_shield_busy = true
	_shield_user = user_id()
	if fake_transport:
		shield_requests += 1
		return
	var err := _shield.request(config.url + AttackShield.LEFT_PATH, rest_headers(), HTTPClient.METHOD_POST, "{}")
	if err != OK:
		handle_shield(HTTPRequest.RESULT_CANT_CONNECT, 0, "")


func _on_shield_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_shield(result, code, body.get_string_from_utf8())


## Ostatni licznik nagród za fale (#1156) obecnego konta albo null, gdy gra go jeszcze nie zna.
func wave_rewards() -> WaveRewards:
	return _wave_rewards if _wave_rewards_user == user_id() else null


## Świeży licznik nagród za fale przy następnej klatce (otwarcie okna Oblężenia, koniec fali, powrót do gry).
func refresh_wave_rewards() -> void:
	_wave_rewards_next_ticks = 0
	_wave_rewards_again = _wave_rewards_busy


## Obsługa odpowiedzi licznika (bez sieci, wołana też z testów). Przy błędzie zostaje poprzedni licznik.
func handle_wave_rewards(result: int, code: int, body: String) -> void:
	_wave_rewards_busy = false
	var again := _wave_rewards_again or _wave_rewards_user != user_id()
	_wave_rewards_again = false
	_wave_rewards_next_ticks = 0 if again else Time.get_ticks_msec() + WaveRewards.REFRESH_S * 1000
	if again or outcome_of(result, code) != Outcome.OK:
		return
	var loaded := WaveRewards.parse(SupabaseConfig.parse_json(body), Time.get_ticks_msec())
	if loaded == null:
		return
	_wave_rewards = loaded
	wave_rewards_loaded.emit()


func _wave_rewards_send() -> void:
	if not is_online() or user_id().is_empty() or (_wave_rewards_http == null and not fake_transport):
		return
	_wave_rewards_busy = true
	if _wave_rewards_user != user_id():
		_wave_rewards = null
		_wave_rewards_user = user_id()
	if fake_transport:
		wave_rewards_requests += 1
		return
	var err := _wave_rewards_http.request(config.url + WaveRewards.STATUS_PATH, rest_headers(), HTTPClient.METHOD_POST, "{}")
	if err != OK:
		handle_wave_rewards(HTTPRequest.RESULT_CANT_CONNECT, 0, "")


func _on_wave_rewards_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_wave_rewards(result, code, body.get_string_from_utf8())


## Stan Daru władcy (#49, akcja `status`); odpowiedź w `login_reward_loaded`. False: brak sieci albo inne żądanie
## daru jeszcze trwa.
func load_login_reward() -> bool:
	var ok := _gift_send(LoginRewardNet.Action.STATUS)
	if ok:
		_gift_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	return ok


## Stan daru przy następnej klatce (powrót do aplikacji, nowa doba, zlecona budowa).
func refresh_login_reward() -> void:
	_gift_next_ticks = 0


## Odbiór Daru władcy (losowanie na serwerze); odpowiedź w `login_reward_claimed`. False: brak sieci albo inne
## żądanie daru jeszcze trwa.
func claim_login_reward() -> bool:
	return _gift_send(LoginRewardNet.Action.CLAIM)


## Czekające przyspieszenie daru do budowy w toku; odpowiedź w `login_reward_built`.
func apply_login_reward_build() -> bool:
	return _gift_send(LoginRewardNet.Action.BUILD)


## Obsługa odpowiedzi daru (bez sieci, wołana też z testów). Po odbiorze i przyspieszeniu stan pobiera się od nowa.
func handle_login_reward(call: int, result: int, code: int, body: String) -> void:
	_gift_call = LoginRewardNet.Action.NONE
	match call:
		LoginRewardNet.Action.STATUS:
			var status: LoginRewardNet.Status = null
			if outcome_of(result, code) == Outcome.OK:
				status = LoginRewardNet.parse_status(SupabaseConfig.parse_json(body), Time.get_ticks_msec())
			if status == null:
				login_reward_loaded.emit(null, false)
				return
			_gift_next_ticks = Time.get_ticks_msec() + LoginRewardNet.REFRESH_S * 1000
			login_reward_loaded.emit(status, true)
		LoginRewardNet.Action.CLAIM:
			var error := edge_error(result, code, body)
			var won := LoginRewardNet.parse_claim(SupabaseConfig.parse_json(body)) if error.is_empty() else null
			if error.is_empty() and won == null:
				error = REJECTED_ERROR
			_gift_next_ticks = 0
			login_reward_claimed.emit(won, error)
		LoginRewardNet.Action.BUILD:
			var error := edge_error(result, code, body)
			var minutes := LoginRewardNet.parse_build(SupabaseConfig.parse_json(body)) if error.is_empty() else -1
			if error.is_empty() and minutes < 0:
				error = REJECTED_ERROR
			_gift_next_ticks = 0
			login_reward_built.emit(maxi(minutes, 0), error)


func _gift_send(action: int) -> bool:
	if _gift_call != LoginRewardNet.Action.NONE or not is_online() or user_id().is_empty():
		return false
	_gift_call = action
	var body := LoginRewardNet.request_body(action)
	if fake_transport:
		gift_requests.append({"action": action, "body": body})
		return true
	if _gift == null:
		_gift_call = LoginRewardNet.Action.NONE
		return false
	var err := _gift.request(config.url + LoginRewardNet.PATH, rest_headers(), HTTPClient.METHOD_POST, body)
	if err != OK:
		handle_login_reward(action, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_gift_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_login_reward(_gift_call, result, code, body.get_string_from_utf8())


## Stan jeńców (#1424, akcja `status`); odpowiedź w `captives_loaded`. False: brak sieci albo inne żądanie jeszcze trwa.
func load_captives() -> bool:
	var ok := _captives_send(CaptivesNet.Action.STATUS, CaptivesNet.status_body())
	if ok:
		_captives_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	return ok


## Stan jeńców przy następnej klatce (powrót do aplikacji, rozstrzygnięty atak).
func refresh_captives() -> void:
	_captives_next_ticks = 0


## Jeńcy poprzedniego konta albo zamku znikają z ekranów, a stan pobiera się od nowa.
func _forget_captives() -> void:
	_captives_next_ticks = 0
	_captives_body = ""
	captives_loaded.emit(null)


## Wysyła `count` jeńców do budowy w toku; odpowiedź w `captives_sent`. False: brak sieci albo inne żądanie jeszcze trwa.
func send_captives(count: int) -> bool:
	if _captives_user != user_id():
		return false  # stan jeńców tego konta jeszcze nie przyszedł
	var body := _captives_body if not _captives_body.is_empty() else CaptivesNet.send_body(count, CaptivesNet.new_key())
	if not _captives_send(CaptivesNet.Action.SEND, body):
		return false
	_captives_body = body
	return true


## Czy poprzednie wysłanie jeńców czeka na powtórkę po utracie sieci (serwer mógł już zdjąć za nie złoto).
func has_captives_retry() -> bool:
	return not _captives_body.is_empty()


## Obsługa odpowiedzi o jeńcach (bez sieci, wołana też z testów). Po wysłaniu stan pobiera się od nowa.
func handle_captives(call: int, result: int, code: int, body: String) -> void:
	_captives_call = CaptivesNet.Action.NONE
	if _captives_user != user_id():
		return  # odpowiedź dla poprzedniego konta
	if call == CaptivesNet.Action.STATUS:
		var status: CaptivesNet.Status = null
		if outcome_of(result, code) == Outcome.OK:
			status = CaptivesNet.parse_status(SupabaseConfig.parse_json(body))
		if status != null:
			if _captives_next_ticks > 0:  # 0: refresh_captives w trakcie pobierania, więc następne idzie od razu
				_captives_next_ticks = Time.get_ticks_msec() + CaptivesNet.REFRESH_S * 1000
			captives_loaded.emit(status)
	elif call == CaptivesNet.Action.SEND:
		var error := edge_error(result, code, body)
		var sent := CaptivesNet.parse_send(SupabaseConfig.parse_json(body)) if error.is_empty() else Vector2i(-1, 0)
		if error.is_empty() and sent.x < 0:
			error = REJECTED_ERROR
		if error == NETWORK_ERROR:
			_captives_next_ticks = Time.get_ticks_msec() + RETRY_S[1] * 1000
		else:
			_captives_body = ""
			_captives_next_ticks = 0
		captives_sent.emit(sent.y, error)


func _captives_send(action: int, body: String) -> bool:
	if _captives_call != CaptivesNet.Action.NONE or not is_online() or user_id().is_empty():
		return false
	if _captives_user != user_id():
		_captives_user = user_id()
		_forget_captives()
	_captives_call = action
	if fake_transport:
		captives_requests.append({"action": action, "body": body})
		return true
	if _captives == null:
		_captives_call = CaptivesNet.Action.NONE
		return false
	var err := _captives.request(config.url + CaptivesNet.PATH, rest_headers(), HTTPClient.METHOD_POST, body)
	if err != OK:
		handle_captives(action, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_captives_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_captives(_captives_call, result, code, body.get_string_from_utf8())


## Czy treść albo funkcja `key` ma być teraz widoczna (#280): flaga z serwera lub cache, inaczej stan domyślny
## (`feature.*` włączone, reszta wyłączona). Steruje tylko widocznością; nagrody i dostęp sprawdza serwer.
func is_feature_active(key: String) -> bool:
	return flags.is_active(key)


## Pobiera flagi z `public.feature_flags` (#280); wynik w `flags_loaded`. False: brak sieci albo pobranie już trwa.
func load_flags() -> bool:
	if _flags_pending or not is_online() or user_id().is_empty():
		return false
	_flags_pending = true
	_flags_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	if fake_transport:
		flag_requests += 1
		return true
	if _flags_http == null:
		_flags_pending = false
		return false
	var err := _flags_http.request(config.url + FeatureFlags.LIST_PATH, rest_headers(), HTTPClient.METHOD_GET)
	if err != OK:
		handle_flags(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), "")
	return true


## Obsługa odpowiedzi z flagami (bez sieci, wołana też z testów). Czas serwera z nagłówka `Date`; bez niego
## odpowiedź jest odrzucana, bo okna czasu nie dałoby się sprawdzić. Treści odpowiedzi nie logujemy.
func handle_flags(result: int, code: int, headers: PackedStringArray, body: String) -> void:
	_flags_pending = false
	var ok := false
	if outcome_of(result, code) == Outcome.OK:
		ok = flags.apply(SupabaseConfig.parse_json(body), FeatureFlags.date_from_headers(headers),
				Time.get_ticks_msec(), _now_ms())
	if ok:
		flags.save(flags_path)
	flags_loaded.emit(ok)


func _on_flags_completed(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_flags(result, code, headers, body.get_string_from_utf8())


## Pobiera wieści z `public.news` (#761); wynik w `news_loaded`. False: brak sieci albo pobranie już trwa.
func load_news() -> bool:
	if _news_pending or not is_online() or user_id().is_empty():
		return false
	_news_pending = true
	_news_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	if fake_transport:
		news_requests += 1
		return true
	if _news_http == null:
		_news_pending = false
		return false
	var err := _news_http.request(config.url + NewsBoard.LIST_PATH, rest_headers(), HTTPClient.METHOD_GET)
	if err != OK:
		handle_news(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Obsługa odpowiedzi z wieściami (bez sieci, wołana też z testów): lista do `news` i do kopii w pliku, następne
## pobranie za REFRESH_S. Przy błędzie lista zostaje, a ponowna próba idzie po RETRY_S[3]. Treści nie logujemy.
func handle_news(result: int, code: int, body: String) -> void:
	_news_pending = false
	var rows: Variant = SupabaseConfig.parse_json(body) if outcome_of(result, code) == Outcome.OK else null
	if not rows is Array:
		news_loaded.emit(false)
		return
	news = NewsBoard.parse(rows)
	_news_next_ticks = Time.get_ticks_msec() + NewsBoard.REFRESH_S * 1000
	var err := NewsBoard.save_cache(news_path, news)
	if err != OK:
		push_warning("Nie udało się zapisać kopii wieści: %s" % error_string(err))
	news_loaded.emit(true)


func _on_news_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_news(result, code, body.get_string_from_utf8())


## Pobiera kolekcję trofeów sezonu z `public.player_rewards` (#822); wynik w `trophies_loaded`. False: brak sieci
## albo pobranie już trwa.
func load_trophies() -> bool:
	if _trophies_pending or not is_online() or user_id().is_empty():
		return false
	_trophies_pending = true
	_trophies_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	if fake_transport:
		trophy_requests += 1
		return true
	if _trophies_http == null:
		_trophies_pending = false
		return false
	var err := _trophies_http.request(config.url + TrophyNet.LIST_PATH, rest_headers(), HTTPClient.METHOD_GET)
	if err != OK:
		handle_trophies(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Obsługa odpowiedzi z kolekcją trofeów (bez sieci, wołana też z testów): lista do `trophies`, następne pobranie
## za REFRESH_S. Przy błędzie lista zostaje, a ponowna próba idzie po RETRY_S[3].
func handle_trophies(result: int, code: int, body: String) -> void:
	_trophies_pending = false
	var rows: Variant = SupabaseConfig.parse_json(body) if outcome_of(result, code) == Outcome.OK else null
	if not rows is Array:
		trophies_loaded.emit(false)
		return
	trophies = TrophyNet.parse(rows)
	_trophies_next_ticks = Time.get_ticks_msec() + TrophyNet.REFRESH_S * 1000
	trophies_loaded.emit(true)


func _on_trophies_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_trophies(result, code, body.get_string_from_utf8())


## Pobiera odblokowane jednostki dziedzictwa z `public.player_rewards` (#817); wynik w `legacy_loaded`. False: brak
## sieci albo pobranie już trwa.
func load_legacy() -> bool:
	if _legacy_pending or not is_online() or user_id().is_empty():
		return false
	_legacy_pending = true
	_legacy_next_ticks = Time.get_ticks_msec() + RETRY_S[3] * 1000
	if fake_transport:
		legacy_requests += 1
		return true
	if _legacy_http == null:
		_legacy_pending = false
		return false
	var err := _legacy_http.request(config.url + LegacyNet.LIST_PATH, rest_headers(), HTTPClient.METHOD_GET)
	if err != OK:
		handle_legacy(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Obsługa odpowiedzi z odblokowaniami (bez sieci, wołana też z testów): wiersze do `legacy`, następne pobranie
## za REFRESH_S. Przy błędzie odblokowania zostają, a ponowna próba idzie po RETRY_S[3].
func handle_legacy(result: int, code: int, body: String) -> void:
	_legacy_pending = false
	var rows: Variant = SupabaseConfig.parse_json(body) if outcome_of(result, code) == Outcome.OK else null
	if not rows is Array:
		legacy_loaded.emit(false)
		return
	LegacyNet.fill(legacy, rows)
	_legacy_next_ticks = Time.get_ticks_msec() + LegacyNet.REFRESH_S * 1000
	legacy_loaded.emit(true)


func _on_legacy_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_legacy(result, code, body.get_string_from_utf8())


## Wysyła paczkę raportów błędów (#500, Edge Function `client_errors`); odpowiedź w `handle_errors`. False: brak
## loggera, sieci albo sesji, pusta kolejka albo poprzednia paczka jeszcze idzie. Paczka bez sieci czeka w kolejce.
func send_errors() -> bool:
	_errors_next_ticks = Time.get_ticks_msec() + ErrorReports.SEND_INTERVAL_S * 1000
	if error_logger == null or _errors_pending or not is_online() or user_id().is_empty() \
			or error_logger.pending() == 0:
		return false
	_errors_batch = error_logger.take_batch()
	var body := ErrorReports.request(_errors_batch, ErrorReports.game_version(), ErrorReports.platform())
	if (body["errors"] as Array).is_empty():
		_errors_batch.clear()  # wszystko wycięte przy czyszczeniu
		return false
	_errors_pending = true
	if fake_transport:
		error_requests.append({"path": ErrorReports.PATH, "body": body})
		return true
	if _errors_http == null:
		handle_errors(HTTPRequest.RESULT_CANT_CONNECT, 0)
		return false
	# błąd z samego wysłania nie może wrócić do kolejki jako kolejny raport
	error_logger.muted = true
	var err := _errors_http.request(config.url + ErrorReports.PATH, rest_headers(), HTTPClient.METHOD_POST,
			JSON.stringify(body))
	error_logger.muted = false
	if err != OK:
		handle_errors(HTTPRequest.RESULT_CANT_CONNECT, 0)
	return true


## Odpowiedź na paczkę raportów (bez sieci, wołana też z testów). Brak sieci, 401 albo błąd serwera: paczka wraca do
## kolejki. Odrzucenie (4xx): paczka przepada, żeby zła treść nie wracała w kółko. Treści nie logujemy.
func handle_errors(result: int, code: int) -> void:
	_errors_pending = false
	var batch := _errors_batch
	_errors_batch = []
	if error_logger != null and (outcome_of(result, code) == Outcome.NETWORK or code == 401):
		error_logger.restore(batch)


func _on_errors_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	note_status(code)
	if error_logger != null:
		error_logger.muted = true
		handle_errors(result, code)
		error_logger.muted = false
	else:
		handle_errors(result, code)


## Wysyła zgłoszenie błędu (#452, ciało z BugReport.request); wynik w `bug_report_sent`. False: brak sieci albo
## sesji, albo poprzednie zgłoszenie jeszcze idzie. Bez sieci nic nie czeka w kolejce.
func send_bug_report(body: Dictionary) -> bool:
	if _bug_pending or not is_online() or user_id().is_empty():
		return false
	_bug_pending = true
	if fake_transport:
		bug_requests.append({"path": BugReport.PATH, "body": body})
		return true
	if _bug_http == null:
		handle_bug_report(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
		return true
	var err := _bug_http.request(config.url + BugReport.PATH, rest_headers(), HTTPClient.METHOD_POST,
			JSON.stringify(body))
	if err != OK:
		handle_bug_report(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func is_bug_report_pending() -> bool:
	return _bug_pending


## Odpowiedź na zgłoszenie (bez sieci, wołana też z testów). Treści nie logujemy.
func handle_bug_report(result: int, code: int, body: String) -> void:
	_bug_pending = false
	bug_report_sent.emit(BugReport.result_of(result, code, body))


func _on_bug_report_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_bug_report(result, code, body.get_string_from_utf8())


func is_attack_pending() -> bool:
	return _attack_call != AttackCall.NONE


## Obsługa odpowiedzi `start_attack` / `finish_attack` / `pve_wave` (bez sieci, wołana też z testów).
func handle_attack(call: int, result: int, code: int, body: String) -> void:
	_attack_call = AttackCall.NONE
	var error := edge_error(result, code, body)
	match call:
		AttackCall.START:
			if error == NETWORK_ERROR and result == HTTPRequest.RESULT_SUCCESS and code >= 500:
				error = SERVER_ERROR  # #561: odpowiedź przyszła, ale serwer nie zaczął ataku
			var start := AttackStart.parse_response(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and start.is_empty():
				error = REJECTED_ERROR  # niepełna odpowiedź: nie ma czego atakować
			if error == AttackStart.BOT_LOCKED:
				# #386: zablokowany zamek-bot; serwer podaje swój postęp kampanii, żeby gra go wyrównała
				var beaten := AttackStart.locked_progress(SupabaseConfig.parse_json(body))
				if beaten >= 0:
					start = {"bots_beaten": beaten}
			if error.is_empty():
				_newcomer_next_ticks = 0  # atak na gracza kończy ochronę nowego gracza (#1124)
			attack_started.emit(start, error)
		AttackCall.FINISH:
			var answer: Variant = SupabaseConfig.parse_json(body)
			var finish := AttackFinish.parse_response(answer) if error.is_empty() else {}
			if error.is_empty() and finish.is_empty():
				# niepełna odpowiedź: ponowienie zwróci zapisany wynik
				var local: bool = answer is Dictionary and (answer as Dictionary).get("status") == AttackFinish.LOCAL
				error = AttackFinish.LOCAL if local else NETWORK_ERROR
			attack_finished.emit(finish if error.is_empty() else {}, error)
		AttackCall.LAUNCH:
			var launch := AttackLaunch.parse_response(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and launch.is_empty():
				error = NETWORK_ERROR  # niepełna odpowiedź: ponowienie zwróci te same kopie
			attack_launched.emit(launch, error)
		AttackCall.REPLAY:
			var replay := AttackReplay.parse_response(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and replay.is_empty():
				error = REJECTED_ERROR  # nieczytelna powtórka: ponowienie da to samo
			replay_loaded.emit(replay, error)
		AttackCall.WAVE_START:
			var wave := WaveReport.parse_start(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and wave.is_empty():
				error = REJECTED_ERROR  # niepełna odpowiedź: fala idzie bez serwera
			wave_started.emit(wave, error)
		AttackCall.WAVE_FINISH:
			var done := WaveReport.parse_finish(SupabaseConfig.parse_json(body)) if error.is_empty() else {}
			if error.is_empty() and done.is_empty():
				error = NETWORK_ERROR  # niepełna odpowiedź: ponowienie zwróci zapisany wynik
			var reward: Array[int] = []
			var reward_wave := -1
			if error.is_empty():
				reward = done["reward"] as Array[int]
				reward_wave = int(done["reward_wave"])
			wave_finished.emit(reward, reward_wave, error)


## Wysyła zaległy zapis od razu (przy wyjściu z gry), bez czekania na `PUSH_INTERVAL_S`.
func flush() -> void:
	_push_wait = 0.0
	_castle_pump()
	send_errors()


## Zamek z `castle_restored` leży już w zapisie na telefonie: od teraz telefon zna rewizję serwera.
func confirm_restore() -> void:
	if _pull_revision < 0:
		return
	sync_state.restore_pending = false
	_castle_saved(_pull_revision)
	_pull_revision = -1


## Zapis zamku z serwera na telefonie się nie udał. Do końca sesji nic nie wysyłamy, a `restore_pending`
## zostaje, więc przy następnym starcie zamek znowu spróbuje wrócić zamiast nadpisać serwer.
func restore_failed() -> void:
	_pull_revision = -1
	_castle_hold = true


## Czy „Zacznij od nowa” musi najpierw usunąć zamek na serwerze (#560, ADR 0050): telefon ma konto, więc
## zamek mógł już trafić na serwer. Bez konta (serwer wyłączony albo konto jeszcze nie powstało) reset jest lokalny.
func needs_server_reset() -> bool:
	return state != State.DISABLED and not user_id().is_empty()


## Usuwa zamek gracza na serwerze (#560); odpowiedź w `castle_reset_done`. False: brak sieci, reset już trwa
## albo właśnie idzie zapis zamku (stary zamek mógłby wrócić na serwer po resecie). Do odpowiedzi zamek
## nie idzie na serwer.
func reset_castle() -> bool:
	if _reset_pending or not is_online() or user_id().is_empty() or _castle_call != CastleCall.NONE:
		return false
	_reset_pending = true
	_hold_before_reset = _castle_hold
	_castle_hold = true
	if fake_transport:
		reset_requests.append({"path": CastleSync.RESET_PATH, "body": {}})
		return true
	if _reset == null:
		handle_reset(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
		return true
	var err := _reset.request(config.url + CastleSync.RESET_PATH, rest_headers(), HTTPClient.METHOD_POST, "{}")
	if err != OK:
		handle_reset(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


## Czy reset zamku jest w drodze.
func is_reset_pending() -> bool:
	return _reset_pending


## Odpowiedź na reset (bez sieci, wołana też z testów). Po sukcesie na serwerze nie ma zamku tego konta, więc
## stan synchronizacji zaczyna od zera: po przeładowaniu sceny świeży zamek idzie przez INSERT, bez `force_push`.
## Po odmowie synchronizacja wraca do stanu sprzed resetu.
func handle_reset(result: int, code: int, body: String) -> void:
	_reset_pending = false
	var error := edge_error(result, code, body)
	if error.is_empty():
		_forget_castle()
	else:
		_castle_hold = _hold_before_reset
		_castle_pump()
	castle_reset_done.emit(error)


## Zamek tego konta zniknął z serwera po resecie: stan synchronizacji zaczyna od zera (bez sezonu, który zostaje)
## i pamięta, że gra ma zacząć od nowa, aż do `restart_done`.
func _forget_castle() -> void:
	_forget_captives()
	var season := sync_state.season_for(user_id())
	sync_state = CastleSync.SyncState.new()
	sync_state.player_id = user_id()
	sync_state.season = season
	sync_state.restart_pending = true
	sync_state.save(sync_path)
	_castle_dirty = false
	_nickname_dirty = false
	_force_pull = false
	_base_revision = -1


## Stary zamek zniknął już z telefonu (#1212): następny zapis to nowy zamek i może iść na serwer.
func restart_done() -> void:
	if sync_state.restart_pending:
		sync_state.restart_pending = false
		sync_state.save(sync_path)


func _on_reset_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_reset(result, code, body.get_string_from_utf8())


## „Zacznij od nowa” (#23): następny zapis nadpisuje zamek na serwerze, a nie przywraca starego.
func mark_new_game() -> void:
	if sync_state == null:
		sync_state = CastleSync.SyncState.load_from(sync_path)
	sync_state.force_push = true
	sync_state.save(sync_path)


# --- Logika bez sieci (testy) ------------------------------------------------------------------

static func headers_for(key: String, access_token: String) -> PackedStringArray:
	var h := PackedStringArray(["apikey: " + key, "Content-Type: application/json",
			"%s: %d" % [ClientVersion.HEADER, ClientVersion.current_code()]])
	h.append("Authorization: Bearer " + (access_token if not access_token.is_empty() else key))
	return h


## Przerwa przed kolejną próbą po `failures` nieudanych z rzędu (od 1).
static func retry_delay(failures: int) -> int:
	return RETRY_S[clampi(failures - 1, 0, RETRY_S.size() - 1)]


## OK: 2xx. REJECTED: serwer odrzucił dane (zły albo zużyty token odświeżania). NETWORK: brak
## sieci, przekroczony czas, 408/429 albo błąd serwera; wtedy spróbujemy później z tym samym tokenem.
static func outcome_of(result: int, code: int) -> int:
	if result != HTTPRequest.RESULT_SUCCESS:
		return Outcome.NETWORK
	if code >= 200 and code < 300:
		return Outcome.OK
	if code >= 400 and code < 500 and code != 408 and code != 429:
		return Outcome.REJECTED
	return Outcome.NETWORK


## Kod błędu odpowiedzi Edge Function: pusty tekst dla 2xx, NETWORK_ERROR, gdy odpowiedzi nie ma albo
## można ją ponowić (outcome_of), a przy odrzuceniu kod z `{"error": "<kod>"}` (tylko litery i `_`)
## albo REJECTED_ERROR. Treści odpowiedzi nie logujemy.
static func edge_error(result: int, code: int, body: String) -> String:
	var outcome := outcome_of(result, code)
	if outcome == Outcome.OK:
		return ""
	var data: Variant = SupabaseConfig.parse_json(body)
	var raw: Variant = (data as Dictionary).get("error") if data is Dictionary else null
	var text := raw as String if raw is String else ""
	var safe := not text.is_empty() and text.length() <= 32
	for ch in text:
		if not (ch == "_" or (ch >= "a" and ch <= "z")):
			safe = false
	if outcome == Outcome.NETWORK:
		# 429 (limit startów) też jest „spróbuj później”, ale gracz ma dostać o nim komunikat
		return text if safe and code == 429 else NETWORK_ERROR
	return text if safe else REJECTED_ERROR


## Kody Auth, po których token odświeżania na pewno nie wróci: unieważniony, zużyty, sesja albo
## konto usunięte (także przez czyszczenie nieaktywnych kont gości, migracja `purge_inactive_guests`).
const DEAD_REFRESH_CODES: Array[String] = [
	"refresh_token_not_found", "refresh_token_already_used", "session_not_found", "session_expired",
	"user_not_found", "user_banned", "bad_jwt",
]


## Serwer Auth odrzucił token odświeżania na stałe (400/401/403 z kodem GoTrue `error_code` albo
## starszym `"error": "invalid_grant"`). Inne odmowy nie kasują sesji. Treści odpowiedzi nie logujemy.
static func refresh_token_dead(code: int, body: String) -> bool:
	if code != 400 and code != 401 and code != 403:
		return false
	var data: Variant = SupabaseConfig.parse_json(body)
	if not data is Dictionary:
		return false
	var d := data as Dictionary
	var error_code: Variant = d.get("error_code")
	if error_code is String and DEAD_REFRESH_CODES.has(error_code as String):
		return true
	var error: Variant = d.get("error")
	return error is String and (error as String) == "invalid_grant"


## Zakładanie zamku albo obrony odrzucone, bo nie ma wiersza gracza (#501): PostgREST zwraca 409 i przy
## braku klucza obcego (`23503`), i przy duplikacie (`23505`); tylko pierwszy znaczy usunięte konto.
static func player_missing(code: int, body: String) -> bool:
	if code != 409:
		return false
	var data: Variant = SupabaseConfig.parse_json(body)
	if not data is Dictionary:
		return false
	var pg_code: Variant = (data as Dictionary).get("code")
	return pg_code is String and (pg_code as String) == MISSING_PLAYER_CODE


## Obsługa odpowiedzi Auth (bez sieci, wołana też z testów).
func handle_auth(call: int, result: int, code: int, body: String) -> void:
	_pending = Call.NONE
	var outcome := outcome_of(result, code)
	if outcome == Outcome.OK:
		var data: Variant = SupabaseConfig.parse_json(body)
		var s: SupabaseSession = SupabaseSession.from_auth_response(data as Dictionary, _now()) \
				if data is Dictionary else null
		if s != null:
			session = s
			if session.save(session_path) != OK:
				# bez treści i tokenów (skill `user-data-privacy`): sesja zostaje w pamięci, a następny
				# zapis (odświeżenie) spróbuje znowu
				push_warning("Nie udało się zapisać sesji konta na telefonie")
			_failures = 0
			_set_state(State.ONLINE)
			return
		outcome = Outcome.NETWORK  # niepełna odpowiedź: spróbujemy jeszcze raz
	if outcome == Outcome.REJECTED and call == Call.REFRESH and not refresh_token_dead(code, body):
		# Odmowa bez znanego kodu Auth (np. pośrednik w sieci): sesji nie wyrzucamy, bo nowe konto
		# oznacza utratę zamku na serwerze. Ponawiamy jak przy braku sieci.
		outcome = Outcome.NETWORK
	if outcome == Outcome.REJECTED and call == Call.REFRESH:
		# Konta anonimowego nie da się odzyskać bez tokenu odświeżania (usunięte konto też go nie ma):
		# zaczynamy od zera na nowym koncie (ADR 0034).
		_account_lost()
		return
	_failures += 1
	_retry_left = retry_delay(_failures)
	_set_state(State.OFFLINE)


# --- Sieć ---------------------------------------------------------------------------------------

func _send(call: int, path: String, body: Dictionary) -> void:
	_pending = call
	var err := _http.request(config.url + path, headers_for(config.key, ""), HTTPClient.METHOD_POST,
			JSON.stringify(body))
	if err != OK:
		handle_auth(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	handle_auth(_pending, result, code, body.get_string_from_utf8())


func _on_version_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	handle_version(result, code, body.get_string_from_utf8())


func _on_rpc_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_targets(result, code, body.get_string_from_utf8())


func _on_attack_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_attack(_attack_call, result, code, body.get_string_from_utf8())


func _on_ranking_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_ranking(result, code, body.get_string_from_utf8())


func _on_season_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_season(result, code, body.get_string_from_utf8())


func _on_defenses_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_defenses(result, code, body.get_string_from_utf8())


func _on_defense_xp_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_defense_xp(result, code, body.get_string_from_utf8())


func _on_reports_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_reports(result, code, body.get_string_from_utf8())


func _on_push_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_push(result, code, body.get_string_from_utf8())


func _attack_send(call: int, path: String, body: Dictionary) -> bool:
	if _attack_call != AttackCall.NONE or not is_online() or user_id().is_empty():
		return false
	_attack_call = call
	if fake_transport:
		sent_requests.append({"call": call, "path": path, "body": body})
		return true
	if _attack == null:
		_attack_call = AttackCall.NONE
		return false
	var err := _attack.request(config.url + path, rest_headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		handle_attack(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	return true


func _on_rest_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	note_status(code)
	handle_castle_rest(_castle_call, result, code, body.get_string_from_utf8())


## Obsługa odpowiedzi REST synchronizacji zamku (bez sieci, wołana też z testów).
func handle_castle_rest(call: int, result: int, code: int, body: String) -> void:
	_castle_call = CastleCall.NONE
	if call == CastleCall.NONE:
		return
	var outcome := outcome_of(result, code)
	if outcome != Outcome.OK:
		_end_siege_pay(false)
		if call == CastleCall.INSERT and player_missing(code, body):
			# wiersza gracza nie ma, więc żaden zapis już nie przejdzie (#501): bez pętli konfliktów
			_account_lost()
			return
		if code == CastleSync.REJECTED_HTTP and (call == CastleCall.PUSH or call == CastleCall.INSERT) \
				and body.contains(CastleSync.RULER_LOCKED):
			if call == CastleCall.INSERT:
				_checked_user = ""  # zamku na serwerze nie ma: po poprawce władcy znowu odczyt i założenie
			_castle_ruler_locked()
			return
		if code == CastleSync.REJECTED_HTTP and (call == CastleCall.PUSH or call == CastleCall.INSERT):
			_castle_rejected(call, body.contains(CastleSync.VIKING_PALISADE))
			return
		_castle_failed(call, code)
		if call == CastleCall.GET:
			castle_checked.emit()
		return
	var rows: Variant = SupabaseConfig.parse_json(body)
	match call:
		CastleCall.GET:
			if not _castle_on_get(CastleSync.first_row(rows)):
				castle_checked.emit()
		CastleCall.INSERT, CastleCall.PUSH:
			var revision := CastleSync.revision_from_rows(rows)
			if revision < 0:
				# zapis nie trafił w wiersz: ktoś zapisał zamek w międzyczasie, czytamy od nowa
				_end_siege_pay(false)
				_castle_conflict()
				return
			_failures_castle = 0
			_conflicts = 0
			_castle_saved(revision)
			_saved_stamp = _sent_stamp
			# zapis zamku z obsługi sygnałów czeka na jej koniec (#801), zamiast iść w trakcie tej odpowiedzi; układ
			# obrony zapisuje serwer razem z zamkiem (ADR 0051)
			_castle_settling = true
			var delta := CastleSync.loot_from_rows(rows)
			# utrzymanie machin (#535) idzie osobnym sygnałem z własnym komunikatem, a nie jako strata w łupie
			var charged := CastleSync.siege_charged_from_rows(rows)
			delta[EconomyConfig.Res.GOLD] += charged
			var unpaid: Variant = CastleSync.first_row(rows).get("siege_unpaid")
			if unpaid != null:
				siege_synced.emit(SiegeUpkeep.parse_unpaid(unpaid), charged)
			if _siege_pay_sent:
				_end_siege_pay(true)
			if call == CastleCall.INSERT and delta.any(func(v: int) -> bool: return v < 0):
				first_save_trimmed.emit()
			if delta.any(func(v: int) -> bool: return v != 0):
				loot_applied.emit(delta)
			var goods_delta := CastleSync.goods_from_rows(rows)
			if not goods_delta.is_empty():
				goods_applied.emit(goods_delta)
			supply_synced.emit(CastleSync.supply_from_rows(rows), CastleSync.supply_left_from_rows(rows))
			army_applied.emit(CastleSync.army_from_rows(rows))
			var doctrine := CastleSync.doctrine_from_rows(rows)
			if not doctrine.is_empty():
				doctrine_synced.emit(doctrine[0], doctrine[1])
			_castle_settling = false
			_castle_send_nickname()
		CastleCall.SEASON:
			_castle_on_season(CastleSync.first_row(rows))
		CastleCall.NICKNAME:
			sync_state.nickname = _sent_nickname
			sync_state.save(sync_path)
			_castle_pump()


## Kolejny krok synchronizacji, gdy nic nie trwa: odczyt zamku (raz na sesję konta i po konflikcie)
## albo zapis, gdy minęła przerwa.
func _castle_pump() -> void:
	if update_blocked:
		return
	if _castle_call != CastleCall.NONE or _castle_settling or _castle_hold \
			or not (_castle_dirty or _nickname_dirty):
		return
	if not is_online() or (_rest == null and not fake_transport) or user_id().is_empty():
		return
	if sync_state.restart_pending_for(user_id()):
		# gra zamknięta między usunięciem zamku na serwerze a nowym zamkiem (#1212): kończymy „Zacznij od nowa”
		_castle_hold = true
		castle_reset_done.emit("")
		return
	if _checked_user != user_id():
		_castle_send(CastleCall.GET, HTTPClient.METHOD_GET, CastleSync.read_path(user_id()), {}, false)
		return
	if _push_wait > 0.0 or not _can_push:
		return
	if _castle_dirty:
		_castle_push()
	else:
		_nickname_dirty = false
		_sent_nickname = _nickname
		_castle_send_nickname()


## Decyzja po odczycie zamku; true, gdy zamek wraca z serwera (`castle_restored`).
func _castle_on_get(row: Dictionary) -> bool:
	var uid := user_id()
	_checked_user = uid
	if not row.is_empty() and int(row.get("save_version", 0)) > SaveGame.FORMAT_VERSION:
		# zamek zapisała nowsza wersja gry: nie nadpisujemy go do końca sesji
		_castle_hold = true
		return false
	# nieudane przywrócenie z poprzedniej sesji liczy się jak start bez zapisu
	var fresh := local_fresh or sync_state.restore_pending_for(uid)
	var action := CastleSync.decide(_castle_map_seed, sync_state.revision_for(uid), fresh,
			sync_state.force_push, _can_push, row)
	if _force_pull:
		# serwer odrzucił stan z telefonu (#274): wygrywa zamek z serwera, a bez niego nic nie wysyłamy
		_force_pull = false
		if CastleSync.save_from_row(row).is_empty():
			_castle_hold = true
			_castle_dirty = false
			return false
		action = CastleSync.Action.PULL
	match action:
		CastleSync.Action.INSERT:
			if _season_user != uid or sync_state.revision_for(uid) >= 0:
				# brak zamku na serwerze może być zerowaniem przez sezon (#813) albo resetem bez odpowiedzi (#987):
				# najpierw wiersz gracza
				_castle_send(CastleCall.SEASON, HTTPClient.METHOD_GET, CastleSync.season_path(uid), {}, false)
				return false
			_castle_insert()
		CastleSync.Action.PUSH:
			_base_revision = int(row.get("revision", 0))
			_push_wait = 0.0
			_castle_push()
		CastleSync.Action.PULL:
			# rewizja serwera trafi na telefon dopiero razem z zamkiem (confirm_restore); do tego czasu
			# znacznik restore_pending nie pozwala nadpisać serwera starym zamkiem z telefonu
			_castle_hold = true
			_castle_dirty = false
			_nickname_dirty = false
			_pull_revision = int(row.get("revision", 0))
			if sync_state.player_id != uid:
				sync_state.player_id = uid
				sync_state.revision = -1
				sync_state.season = -1
				sync_state.restart_pending = false
			sync_state.restore_pending = true
			sync_state.save(sync_path)
			var id := CastleSync.identity_from_row(row)
			castle_restored.emit(CastleSync.save_from_row(row), id.to_dict() if id != null else {})
			return true
		_:
			# bez tożsamości: zamek zostaje na telefonie; odczytamy go znowu przy następnym zapisie
			_checked_user = ""
			_castle_dirty = false
	return false


func _castle_insert() -> void:
	_castle_dirty = false
	_capture_sent()
	_castle_send(CastleCall.INSERT, HTTPClient.METHOD_POST, CastleSync.insert_path(),
			CastleSync.insert_body(user_id(), _castle_map_seed, _sent_save_version, _sent_data), true)


## Sezon zamku z serwera (#813), gdy serwer nie ma zamku: po zerowaniu przez nowy sezon synchronizacja stoi
## do `accept_season`, a inaczej telefon zapamiętuje sezon i zakłada zamek.
func _castle_on_season(row: Dictionary) -> void:
	var uid := user_id()
	var reset := CastleSync.season_reset(row, sync_state.season_for(uid))
	if not reset.is_empty():
		_castle_hold = true
		_castle_dirty = false
		_nickname_dirty = false
		_forget_captives()
		season_reset.emit(int(reset[0]), int(reset[1]))
		return
	if CastleSync.reset_unseen(row, sync_state.revision_for(uid), sync_state.force_push):
		# reset przeszedł, a odpowiedź się zgubiła (#987): gra kończy go jak po zgodzie serwera
		_castle_hold = true
		_forget_castle()
		castle_reset_done.emit("")
		return
	_season_user = uid
	var season := CastleSync.castle_season(row)
	if season > 0 and season != sync_state.season_for(uid):
		_note_season(season)
	_castle_insert()


## Gracz przyjął nowy sezon (#813): zamek na telefonie jest już z sezonu `season`, więc po przeładowaniu sceny
## świeży zamek idzie przez INSERT zamiast znowu zgłaszać zerowanie.
func accept_season(season: int) -> void:
	_note_season(season)


func _note_season(season: int) -> void:
	var uid := user_id()
	if sync_state.player_id != uid:
		sync_state.player_id = uid
		sync_state.revision = -1
		sync_state.restore_pending = false
		sync_state.restart_pending = false
	sync_state.season = season
	sync_state.save(sync_path)


func _castle_push() -> void:
	if _base_revision < 0:
		_base_revision = sync_state.revision_for(user_id())
	_castle_dirty = false
	_nickname_dirty = false
	_capture_sent()
	_push_wait = PUSH_INTERVAL_S
	_siege_pay_sent = _siege_pay
	_castle_send(CastleCall.PUSH, HTTPClient.METHOD_PATCH, CastleSync.push_path(user_id(), _base_revision),
			CastleSync.update_body(_sent_save_version, _sent_data, _siege_pay), true)


## Zamek na serwerze ma rewizję `revision` i jest zgodny z telefonem.
func _castle_saved(revision: int) -> void:
	_base_revision = revision
	if sync_state.player_id != user_id():
		sync_state.season = -1
	sync_state.player_id = user_id()
	sync_state.restart_pending = false
	sync_state.revision = revision
	sync_state.force_push = false
	sync_state.save(sync_path)


func _castle_conflict() -> void:
	_castle_dirty = true
	_checked_user = ""
	_base_revision = -1
	_conflicts += 1
	if _conflicts > MAX_CONFLICTS:
		# ktoś stale zapisuje ten zamek: czekamy na kolejny zapis z gry
		_castle_dirty = false
		return
	_push_wait = 0.0
	_castle_pump()


## Serwer odrzucił zamek spoza limitów surowców (#274). Ten sam zapis nie przejdzie, więc czytamy zamek
## z serwera i przywracamy go na telefon (`_force_pull`). Odrzucone założenie zamku (na serwerze nic
## nie ma) zatrzymuje synchronizację do końca sesji.
func _castle_rejected(call: int, viking_wall: bool) -> void:
	_failures_castle = 0
	_conflicts = 0
	_base_revision = -1
	if call == CastleCall.INSERT:
		_refused_user = user_id()
	castle_rejected.emit(viking_wall)
	if call == CastleCall.INSERT:
		_castle_hold = true
		_castle_dirty = false
		return
	_force_pull = true
	_castle_dirty = true
	_checked_user = ""
	_push_wait = 0.0
	_castle_pump()


## Serwer odrzucił władcę w zamku (#871, `ruler_locked`): ten sam zapis nie przejdzie, a zamek na telefonie jest
## dobry poza władcą. Nic nie idzie, dopóki main nie poprawi władcy i nie zapisze zamku od nowa (`sync_castle`).
func _castle_ruler_locked() -> void:
	_failures_castle = 0
	_castle_dirty = false
	ruler_locked.emit()


## Konta nie ma już na serwerze albo nie da się go odzyskać (#501, ADR 0034). Sesja i stan synchronizacji
## znikają z telefonu, a stary zamek nie idzie już na serwer (do końca sesji). Nowe konto gościa powstaje
## po przerwie; gra zwykle wcześniej przeładowuje scenę (`account_lost`) i nowy klient zakłada je od razu.
func _account_lost() -> void:
	_end_siege_pay(false)
	session = null
	SupabaseSession.clear(session_path)
	sync_state = CastleSync.SyncState.new()
	SaveGame.delete(sync_path)
	_checked_user = ""
	_castle_hold = true
	_castle_dirty = false
	_nickname_dirty = false
	_force_pull = false
	_push_wait = 0.0
	_base_revision = -1
	_pull_revision = -1
	_conflicts = 0
	trophies.clear()
	_trophies_next_ticks = 0
	legacy.unlocked.clear()
	_legacy_next_ticks = 0
	season = null
	rulers = null
	treasury = null
	_treasury_next_ticks = 0
	_rulers_next = {}
	_season_next_ticks = 0
	_failures += 1
	_retry_left = float(retry_delay(_failures))
	_set_state(State.OFFLINE)
	account_lost.emit()


## Błąd sieci albo odrzucone żądanie: zaległy zamek pójdzie po przerwie (jak próby połączenia).
func _castle_failed(call: int, code: int) -> void:
	if call == CastleCall.INSERT and code == 409:
		# zamek już jest (`23505`, np. założony z innego telefonu): czytamy go i decydujemy od nowa
		_castle_conflict()
		return
	if call == CastleCall.GET or call == CastleCall.SEASON or call == CastleCall.INSERT or call == CastleCall.PUSH:
		_castle_dirty = true
	if call == CastleCall.GET or call == CastleCall.SEASON or call == CastleCall.INSERT:
		_checked_user = ""
	_failures_castle += 1
	var wait := float(retry_delay(_failures_castle))
	if call == CastleCall.NICKNAME:
		# zamek już doszedł: odrzucany nick nie może skracać przerwy do następnego zapisu zamku
		_nickname_dirty = true
		wait = maxf(wait, _push_wait)
	_push_wait = wait


func _castle_send_nickname() -> void:
	if _sent_nickname.is_empty() or _sent_nickname == sync_state.nickname:
		_castle_pump()
		return
	_castle_send(CastleCall.NICKNAME, HTTPClient.METHOD_PATCH, CastleSync.nickname_path(user_id()),
			{"nickname": _sent_nickname}, false)


## Zapamiętuje, co dokładnie idzie na serwer (gra może w tym czasie podmienić najnowszy stan).
func _capture_sent() -> void:
	_sent_save_version = _castle_save_version
	_sent_data = _castle_data
	_sent_stamp = castle_stamp
	_sent_nickname = _nickname


func _castle_send(call: int, method: int, path: String, body: Dictionary, representation: bool) -> void:
	if fake_transport:
		_castle_call = call
		sent_requests.append({"call": call, "method": method, "path": path, "body": body})
		return
	if _rest == null:
		return
	_castle_call = call
	var headers := rest_headers()
	if method != HTTPClient.METHOD_GET:
		headers.append("Prefer: return=representation" if representation else "Prefer: return=minimal")
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := _rest.request(config.url + path, headers, method, payload)
	if err != OK:
		handle_castle_rest(call, HTTPRequest.RESULT_CANT_CONNECT, 0, "")


func _set_state(s: int) -> void:
	if s == state:
		return
	state = s
	state_changed.emit(s)


static func _now() -> int:
	return int(Time.get_unix_time_from_system())


static func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)
