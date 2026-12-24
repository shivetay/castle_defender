class_name PlayPurchases
extends Node
## Zakup złota, władcy (#1217) albo dekoracji (#1069) w Google Play od dotknięcia do odpowiedzi serwera (#894, ADR 0167), nad wtyczką GodotGooglePlayBilling
## (BillingClient) i SupabaseClient. Kolejność: zgoda serwera (`start`) → okno Google z id konta i zgody → token do serwera
## (`confirm`) ponawiany przez SETTLE_MS. Telefon niczego nie dolicza: złoto przychodzi z serwera z zapisem zamku, władca
## ze stanem władców, a dekoracja ze stanem Skarbca.
## Niedokończone zakupy (gra zamknięta po zapłacie, płatność w toku) wtyczka oddaje po połączeniu i po powrocie do gry.
## Po `connect_error` gra nie pyta Google od razu ponownie (pętla połączeń, #1127), tylko przy następnym otwarciu Targu
## albo powrocie. Bez wtyczki `available()` daje false i płatnych paczek nie widać.

## Katalog albo ceny się zmieniły; `catalog` null: paczek nie ma.
signal catalog_changed(catalog: BillingNet.Catalog)
## Wynik dla gracza: status z serwera albo kod z BillingNet.TEXT. `own`: zakup z tego dotknięcia (Targ się odblokowuje),
## a nie dokończony z poprzedniego razu. `product`: klucz zakupu (Offer.pay_key), a przy
## dokończonym sam produkt Play.
signal settled(code: String, gold: int, own: bool, product: String)

## RECOVERING: Google nie sprzeda paczki, póki nie skończy się jej poprzedni zakup; gra pyta o niego Google.
enum Step { IDLE, STARTING, PAYING, RECOVERING, SETTLING }

const SINGLETON := "GodotGooglePlayBilling"
const INAPP := 0
## Czekanie na wolny kanał i sieć przed prośbą o zgodę.
const START_MS := 10000
const SETTLE_MS := 30000
const RETRY_MS := 4000
## Po powrocie do gry okno Google jest już zamknięte: tyle czekamy na jego wynik (i na listę zakupów w RECOVERING),
## potem Targ się odblokowuje.
const PAY_RETURN_MS := 10000
## Odmowy, po których ten sam token nie przejdzie nigdy na tym koncie.
const FINAL_ERRORS: Array[String] = ["wrong_account", "bad_purchase"]
const STOP_ERRORS: Array[String] = ["rate_limited", "update_required"]


class Item:
	extends RefCounted
	var product := ""
	var token := ""
	var own := false
	## Koniec ponawiania (zegar monotoniczny); -1: liczy się od pierwszej próby online, a zakup z Targu od zapłaty.
	var until := -1


var client: SupabaseClient
## BillingClient albo atrapa w testach (te same metody i sygnały).
var billing: Object
var catalog: BillingNet.Catalog
var step: int = Step.IDLE
var offer: ShopNet.Offer
var _start_sent := false
var _start_until := 0
var _pay_until := -1
## Zakup z Targu to w rzeczywistości dokończenie poprzedniego (RECOVERING).
var _recovered := false
var _queue: Array[Item] = []
var _confirm_sent := false
var _next_try := 0
## Tokeny rozliczone w tej sesji: Google może je jeszcze chwilę oddawać.
var _done: PackedStringArray = []
var _wrong_told := false
var _catalog_due := false
## Ostatnie ceny z Google: świeży katalog ma je od razu, bez mrugania kart.
var _prices: Dictionary[String, String] = {}


func setup(supabase: SupabaseClient, billing_client: Object = null) -> void:
	client = supabase
	billing = billing_client
	if billing == null and Engine.has_singleton(SINGLETON):
		var plugin := BillingClient.new()
		add_child(plugin)
		billing = plugin
	if billing != null:
		billing.connect("connected", _on_connected)
		billing.connect("connect_error", _on_connect_error)
		billing.connect("query_product_details_response", _on_prices)
		billing.connect("query_purchases_response", _on_purchases)
		billing.connect("on_purchase_updated", _on_purchase_updated)
		billing.call("start_connection")
	client.purchases_loaded.connect(_on_catalog)
	client.purchase_started.connect(_on_started)
	client.purchase_confirmed.connect(_on_confirmed)


func available() -> bool:
	return billing != null


## Klucz (Offer.pay_key) tego, co gracz kupuje teraz w Targu (karta czeka), albo pusty tekst.
func busy_product() -> String:
	return offer.pay_key() if step != Step.IDLE else ""


## Czy okno płatności Google zasłania grę (wtedy gra nie zmienia ikony, ADR 0155).
func covers_game() -> bool:
	return step == Step.PAYING


## Otwarcie Targu: świeży katalog, limity i ceny.
func refresh() -> void:
	if available():
		_catalog_due = true


## Powrót do gry: wynik okna Google i zakupy, których serwer jeszcze nie rozliczył.
func wake(now_ms: int) -> void:
	if not available():
		return
	if step == Step.PAYING:
		_pay_until = now_ms + PAY_RETURN_MS
	_query_purchases()


## Zaczyna zakup paczki po zgodzie gracza w okienku. False: inny zakup trwa albo nie ma wtyczki.
func buy(o: ShopNet.Offer, now_ms: int) -> bool:
	if not available() or step != Step.IDLE:
		return false
	offer = o
	step = Step.STARTING
	_recovered = false
	_start_sent = false
	_start_until = now_ms + START_MS
	tick(now_ms)
	return true


## Jedno żądanie naraz: najpierw zgoda, potem rozliczenie zapłaconych, na końcu katalog.
func tick(now_ms: int) -> void:
	if step == Step.STARTING and not _start_sent:
		if client.start_purchase(offer):
			_start_sent = true
		elif now_ms >= _start_until:
			_end(SupabaseClient.NETWORK_ERROR)
	if step == Step.PAYING and _pay_until >= 0 and now_ms >= _pay_until:
		_end("google")
	if step == Step.RECOVERING:
		if _pay_until < 0:
			_pay_until = now_ms + PAY_RETURN_MS
		elif now_ms >= _pay_until:
			_end("owned")
	_settle(now_ms)
	if _catalog_due and client.load_purchases():
		_catalog_due = false


func _process(_delta: float) -> void:
	if available():
		tick(Time.get_ticks_msec())


func _settle(now_ms: int) -> void:
	for item: Item in _queue.duplicate():
		if item.own and item.until < 0:
			item.until = now_ms + SETTLE_MS  # limit także bez sieci i za innym tokenem, bo karta w Targu czeka
		var in_flight := _confirm_sent and item == _queue[0]
		if not in_flight and item.until >= 0 and now_ms >= item.until:
			_drop(item, "later")  # token zostaje w Google: następna próba po powrocie do gry albo przy starcie
	if _queue.is_empty() or _confirm_sent:
		return
	var item := _queue[0]
	if now_ms < _next_try or not client.confirm_purchase(item.product, item.token):
		return
	_confirm_sent = true
	_next_try = now_ms + RETRY_MS
	if item.until < 0:
		item.until = now_ms + SETTLE_MS


# --- Serwer --------------------------------------------------------------------------------------

func _on_catalog(loaded: BillingNet.Catalog, ok: bool) -> void:
	if ok:  # bez odpowiedzi serwera zostaje ostatni katalog
		catalog = loaded if not loaded.is_empty() else null
	if catalog != null:
		catalog.set_prices(_prices)
	catalog_changed.emit(catalog)
	_query_prices()


func _on_started(start: Dictionary, error: String) -> void:
	if step != Step.STARTING:
		return
	if not error.is_empty():
		_end(error)
		return
	if start["product_id"] != offer.product or int(start["gold"]) != offer.amount:
		_end("offer_unavailable")  # oferta zmieniła się po okienku: gracz zgodził się na inną
		return
	billing.call("set_obfuscated_account_id", start["account_id"])
	billing.call("set_obfuscated_profile_id", start["intent_id"])
	step = Step.PAYING
	_pay_until = -1
	var result := billing.call("purchase", offer.product) as Dictionary
	if step == Step.PAYING and BillingNet.response_code(result) != BillingNet.GOOGLE_OK:
		_google_failed(BillingNet.response_code(result))


func _on_confirmed(result: Dictionary, error: String) -> void:
	_confirm_sent = false
	if _queue.is_empty():
		return
	var item := _queue[0]
	if error.is_empty():
		var status := str(result["status"])
		if status != "pending":
			_done.append(item.token)
		_drop(item, status, int(result["gold"]))
	elif error in FINAL_ERRORS:
		_done.append(item.token)
		var told := error == "wrong_account" and _wrong_told
		_wrong_told = _wrong_told or error == "wrong_account"
		_drop(item, error, 0, told)
	elif error in STOP_ERRORS:
		_drop(item, "later")
	elif not item.own and _queue.size() > 1 and _queue[1].own:
		# zaległy token ustępuje zakupowi, na który gracz czeka
		_queue.remove_at(0)
		_queue.append(item)
		_next_try = 0


## Zdejmuje zakup z kolejki. Dokończony z poprzedniego razu milczy, gdy nic się dla gracza nie zmienia.
func _drop(item: Item, code: String, gold: int = 0, silent: bool = false) -> void:
	_queue.erase(item)
	_next_try = 0
	if item.own and step == Step.SETTLING:
		# złoto dokończonego zakupu dotarło wcześniej, a teraz zwolniła się paczka: można kupić ją jeszcze raz
		_end("owned" if _recovered and code == "already" else code, gold)
	elif not silent and not code in ["pending", "later", "canceled", "refunded"]:
		settled.emit(code, gold, false, item.product)


func _end(code: String, gold: int = 0) -> void:
	var product := offer.pay_key()
	step = Step.IDLE
	offer = null
	_catalog_due = true  # limity po zakupie albo odmowie z serwera
	settled.emit(code, gold, true, product)


# --- Google --------------------------------------------------------------------------------------

func _on_connected() -> void:
	_query_prices()
	_query_purchases()


func _on_connect_error(code: int, _message: String) -> void:
	_report("connect", code)


## Druga próba w trakcie łączenia wraca jako błąd, choć pierwsza się udaje.
func _connect() -> void:
	if int(billing.call("get_connection_state")) == BillingClient.ConnectionState.DISCONNECTED:
		billing.call("start_connection")


func _query_prices() -> void:
	if catalog == null or billing == null:
		return
	if bool(billing.call("is_ready")):
		billing.call("query_product_details", catalog.product_ids(), INAPP)
	else:
		_connect()


func _query_purchases() -> void:
	if bool(billing.call("is_ready")):
		billing.call("query_purchases", INAPP)
	else:
		_connect()


func _on_prices(response: Dictionary) -> void:
	if catalog == null:
		return
	if BillingNet.response_code(response) != BillingNet.GOOGLE_OK:
		_report("prices", BillingNet.response_code(response))
		return
	_prices = BillingNet.parse_prices(response)
	catalog.set_prices(_prices)
	catalog_changed.emit(catalog)


## Zakupy na koncie Google, których serwer jeszcze nie rozliczył.
func _on_purchases(response: Dictionary) -> void:
	if BillingNet.response_code(response) != BillingNet.GOOGLE_OK:
		return
	var waiting := false
	for p in BillingNet.parse_purchases(response):
		# po powrocie z okna Google ta lista bywa szybsza niż `on_purchase_updated`
		var own: bool = step in [Step.PAYING, Step.RECOVERING] and p["product"] == offer.product
		if p["state"] == BillingNet.STATE_PURCHASED:
			if _enqueue(p, own) and own:
				step = Step.SETTLING
		elif p["state"] == BillingNet.STATE_PENDING:
			waiting = waiting or own
	if step == Step.RECOVERING:
		_end("pending" if waiting else "owned")


func _on_purchase_updated(response: Dictionary) -> void:
	var code := BillingNet.response_code(response)
	if code != BillingNet.GOOGLE_OK:
		if step == Step.PAYING:
			_google_failed(code)
		return
	var waiting := false
	var paid := false
	for p in BillingNet.parse_purchases(response):
		# płatność w toku z poprzedniego razu też może wrócić tym sygnałem
		var own: bool = step == Step.PAYING and p["product"] == offer.product
		if p["state"] == BillingNet.STATE_PURCHASED:
			paid = (_enqueue(p, own) and own) or paid
		elif p["state"] == BillingNet.STATE_PENDING:
			waiting = waiting or own
	if step != Step.PAYING:
		return
	if paid:
		step = Step.SETTLING
	elif waiting:
		_end("pending")


func _google_failed(code: int) -> void:
	if code == BillingNet.GOOGLE_CANCELED:
		_end("canceled")
	elif code == BillingNet.GOOGLE_OWNED:
		_done.clear()  # zakup bez consume blokuje następny: serwer ma go dokończyć, a gracz zobaczyć wynik
		step = Step.RECOVERING
		_recovered = true
		_pay_until = -1
		_query_purchases()
	else:
		_report("purchase", code)
		_end(AdNet.with_number("google", code))


## False: token jest już rozliczony i nie ma na co czekać.
func _enqueue(p: Dictionary, own: bool) -> bool:
	var token := str(p["token"])
	if _done.has(token):
		return false
	for item in _queue:
		if item.token == token:
			item.own = item.own or own
			return true
	var item := Item.new()
	item.product = str(p["product"])
	item.token = token
	item.own = own
	if own:
		# zakup z Targu przed zaległymi, ale za tym, którego odpowiedź jest w drodze
		_queue.insert(1 if _confirm_sent else 0, item)
		_next_try = 0
	else:
		_queue.append(item)
	return true


## Etap i numer błędu Google do raportów błędów (LEKCJE, L10), bez tokenu i id gracza.
func _report(stage: String, code: int) -> void:
	if client.error_logger != null:
		client.error_logger.record(Logger.ERROR_TYPE_ERROR, "GooglePlayBilling %s:%d" % [stage, code])
