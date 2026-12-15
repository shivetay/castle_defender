class_name RewardedAds
extends Node
## Reklama z nagrodą od dotknięcia do wyniku z serwera (#33, ADR 0074), nad wtyczką Androida `DunholdAds`
## (`tools/android/ads_plugin/`) i SupabaseClient.
## Kolejność: zgody UMP (`request_consent`) → wczytanie reklamy → zapis zamku na serwerze (#929: serwer sprawdza
## budowę i magazyn w kopii zamku, a zamek idzie najwyżej co SupabaseClient.PUSH_INTERVAL_S, więc próba wysyła go od
## razu i czeka na niego najwyżej SYNC_TIMEOUT_MS) → nonce z serwera (`ad_reward`, sprawdza flagę,
## limity, zamek i warunek oferty) → reklama z `user_id` i nonce dla SSV → po zamknięciu odczyt własnego wiersza
## `ad_rewards` co AdNet.POLL_EVERY_MS przez AdNet.POLL_TIMEOUT_MS. Telefon nie dolicza niczego sam: wynik
## (`finished`) niesie kopię nagrody z serwera albo kod błędu (AdNet.ERROR_TEXT). Sygnał wtyczki `reward_earned`
## mówi tylko, że reklama została obejrzana. Reklama przerwana nie zużywa limitu (nonce zostaje bez nagrody).
## Bez wtyczki (komputer, eksport bez reklam) `available()` daje false i nic się nie pokazuje.

## Koniec próby: `claim` jak AdNet.claim_from (pusty przy błędzie), `error` pusty przy nagrodzie.
signal finished(offer_id: int, claim: Dictionary, error: String)
## Formularz zgód z Ustawień zamknięty (#945): `error` pusty, gdy był pokazany, inaczej kod z AdNet.ERROR_TEXT.
signal privacy_finished(error: String)
## Stan zgód UMP się odświeżył (start aplikacji, formularz przy pierwszej reklamie): `privacy_required` mógł się
## zmienić (ADR 0153).
signal privacy_updated

enum Step { IDLE, CONSENT, LOADING, SYNCING, STARTING, SHOWING, POLLING }

const SINGLETON := "DunholdAds"
## Najdłuższe czekanie na zapis zamku przed prośbą o nonce; potem prośba idzie mimo to i decyduje serwer.
const SYNC_TIMEOUT_MS := 8000

var client: SupabaseClient
## Wtyczka Androida albo atrapa w testach (te same metody i sygnały); null: reklamy niedostępne.
var plugin: Object
var step: int = Step.IDLE
## Formularz zgód z Ustawień jest otwarty (zasłania grę, jak reklama).
var privacy_open := false
var offer_id := 0
var resource := -1
var nonce := ""
var _poll_until := 0
var _poll_next := 0
var _poll_sent := false
## Koniec czekania na zapis zamku (zegar monotoniczny); -1: ustala go pierwszy `tick` w kroku SYNCING.
var _sync_until := -1


## Podłącza klienta Supabase i wtyczkę (domyślnie singleton `DunholdAds`, jeśli eksport go zawiera).
func setup(supabase: SupabaseClient, ads_plugin: Object = null) -> void:
	client = supabase
	plugin = ads_plugin
	if plugin == null and Engine.has_singleton(SINGLETON):
		plugin = Engine.get_singleton(SINGLETON)
	if plugin != null:
		_connect_plugin("consent_finished", _on_consent_finished)
		_connect_plugin("ad_loaded", _on_ad_loaded)
		_connect_plugin("ad_failed_to_load", _on_ad_failed_to_load)
		_connect_plugin("ad_failed_to_show", _on_ad_failed_to_show)
		_connect_plugin("ad_closed", _on_ad_closed)
		_connect_plugin("privacy_options_closed", _on_privacy_options_closed)
		_connect_plugin("consent_info_updated", _on_consent_info_updated)
	if client != null:
		client.ad_started.connect(_on_ad_started)
		client.ad_polled.connect(_on_ad_polled)


## Czy telefon może pokazać reklamę z nagrodą (wtyczka z App ID i jednostką z eksportu).
func available() -> bool:
	return plugin != null and bool(plugin.call("is_configured"))


## Czy próba trwa (od dotknięcia do wyniku).
func busy() -> bool:
	return step != Step.IDLE


## Czy reklama albo formularz zgód zasłania teraz grę (wtedy gra nie zmienia ikony, ADR 0155).
func covers_game() -> bool:
	return busy() or privacy_open


## Zaczyna próbę dla oferty `id` (`res`: surowiec ×2 wybrany przez gracza albo -1). False: inna próba trwa.
## Brak wtyczki kończy próbę od razu błędem `no_plugin`.
func watch(id: int, res: int = -1) -> bool:
	if busy():
		return false
	offer_id = id
	resource = res
	nonce = ""
	if not available():
		_finish({}, "no_plugin")
		return true
	if client != null:
		client.flush()  # zamek ze świeżym zleceniem idzie na serwer, zanim ten sprawdzi budowę (#929)
	if bool(plugin.call("can_request_ads")):
		_load()
	else:
		step = Step.CONSENT
		plugin.call("request_consent")
	return true


## Formularz zmiany zgód Google UMP (#33, polityka prywatności: „zgodę zmienisz w Ustawieniach gry”). False: bez
## wtyczki albo w trakcie reklamy (formularz zasłoniłby reklamę).
func show_privacy_options() -> bool:
	if not available() or busy():
		return false
	privacy_open = true
	plugin.call("show_privacy_options")
	return true


func _on_privacy_options_closed(error: String) -> void:
	privacy_open = false
	if error.begins_with("privacy_unavailable"):
		_report(error)
	privacy_finished.emit(error)


## Odświeża stan zgód UMP bez formularza i bez startu Mobile Ads (ADR 0153: co uruchomienie, według zaleceń Google).
## Wynik sygnałem `privacy_updated`; offline zostaje stan zapisany przez UMP na telefonie.
func refresh_privacy() -> void:
	if available():
		plugin.call("refresh_consent_info")


## Czy prawo w kraju gracza wymaga przycisku Prywatność reklam (UMP: privacy options REQUIRED).
func privacy_required() -> bool:
	return available() and bool(plugin.call("privacy_options_required"))


func _on_consent_info_updated() -> void:
	privacy_updated.emit()


## Odpytywanie wyniku; `now_ms` z zegara monotonicznego (Time.get_ticks_msec).
func tick(now_ms: int) -> void:
	if step == Step.SYNCING:
		if _sync_until < 0:
			_sync_until = now_ms + SYNC_TIMEOUT_MS
		if now_ms >= _sync_until or client == null or not client.is_castle_unsent():
			_start()
		return
	if step != Step.POLLING or _poll_sent:
		return
	if now_ms >= _poll_until:
		_finish({}, "timeout")
		return
	if now_ms >= _poll_next and client != null and client.poll_ad(nonce):
		_poll_sent = true
		_poll_next = now_ms + AdNet.POLL_EVERY_MS


func _process(_delta: float) -> void:
	tick(Time.get_ticks_msec())


func _load() -> void:
	step = Step.LOADING
	if bool(plugin.call("is_loaded")):
		_on_ad_loaded()
	else:
		plugin.call("load_rewarded")


## Wynik zgód UMP. `error` to etap i numer błędu (`consent_update:2`, `consent_form:4`), pusty bez błędu: wtedy brak
## pozwolenia znaczy, że formularz nie dał wyboru.
func _on_consent_finished(can_request: bool, error: String) -> void:
	privacy_updated.emit()  # po formularzu zgód przy pierwszej reklamie przycisk w Ustawieniach może być wymagany
	if step != Step.CONSENT:
		return
	if can_request:
		_load()
	elif error.is_empty():
		_report("no_consent")
		_finish({}, "no_consent")
	else:
		_report(error)
		_finish({}, AdNet.with_number("consent_unavailable", error.get_slice(":", 1).to_int()))


func _on_ad_loaded() -> void:
	if step != Step.LOADING:
		return
	if client != null and client.is_castle_unsent():
		step = Step.SYNCING
		_sync_until = -1
		return
	_start()


## Prośba o nonce: serwer sprawdza flagę, limity, zamek i warunek oferty.
func _start() -> void:
	step = Step.STARTING
	if client == null or not client.start_ad(offer_id, resource):
		_finish({}, SupabaseClient.NETWORK_ERROR)


func _on_ad_failed_to_load(code: int) -> void:
	if step == Step.LOADING:
		_report(AdNet.with_number("load", code))
		_finish({}, AdNet.with_number("no_ad", code))


func _on_ad_started(start: Dictionary, error: String) -> void:
	if step != Step.STARTING:
		return
	if not error.is_empty():
		_finish({}, error)
		return
	nonce = str(start.get("nonce", ""))
	step = Step.SHOWING
	plugin.call("show_rewarded", str(start.get("user_id", "")), nonce)


func _on_ad_failed_to_show(code: int) -> void:
	if step == Step.SHOWING:
		_report(AdNet.with_number("show", code))
		_finish({}, AdNet.with_number("no_ad", code))


func _on_ad_closed(earned: bool) -> void:
	if step != Step.SHOWING:
		return
	# następna reklama wczytuje się od razu, żeby kolejna próba nie czekała
	plugin.call("load_rewarded")
	if not earned:
		_finish({}, "not_watched")
		return
	start_polling(Time.get_ticks_msec())


## Odczyt wyniku od `now_ms` (zegar monotoniczny): pierwsze zapytanie od razu, koniec po AdNet.POLL_TIMEOUT_MS.
func start_polling(now_ms: int) -> void:
	step = Step.POLLING
	_poll_sent = false
	_poll_next = now_ms
	_poll_until = now_ms + AdNet.POLL_TIMEOUT_MS


func _on_ad_polled(result: Dictionary, ok: bool) -> void:
	if step != Step.POLLING:
		return
	_poll_sent = false
	if not ok:
		return  # sieć: następna próba w kolejnym odstępie, do końca czasu
	match int(result.get("status", AdNet.Status.UNKNOWN)):
		AdNet.Status.GRANTED:
			_finish(result.get("claim", {}) as Dictionary, "")
		AdNet.Status.REJECTED:
			var reason := str(result.get("reason", ""))
			_finish({}, reason if not reason.is_empty() else "rejected")


## Etap i numer błędu Google do raportów błędów (ADR 0164), bez nonce i id gracza. Wyłącznik „Raporty błędów” działa.
func _report(error: String) -> void:
	if client != null and client.error_logger != null:
		client.error_logger.record(Logger.ERROR_TYPE_ERROR, "DunholdAds " + error)


func _finish(claim: Dictionary, error: String) -> void:
	step = Step.IDLE
	var id := offer_id
	finished.emit(id, claim, error)


func _connect_plugin(signal_name: String, target: Callable) -> void:
	if plugin.has_signal(signal_name) and not plugin.is_connected(signal_name, target):
		plugin.connect(signal_name, target)
