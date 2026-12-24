class_name BillingNet
extends RefCounted
## Zakupy złota i władców (#1217, #1357) w Google Play (#894, ADR 0116, ADR 0167): kontrakt Edge Function `purchase` (katalog, zgoda przed zapłatą,
## potwierdzenie) i odpowiedzi wtyczki GodotGooglePlayBilling (ceny, zakupy). Złoto i władcę przyznaje wyłącznie serwer po
## odczycie zakupu w Google: telefon podaje tylko ofertę i token. Treść z serwera i z wtyczki jest niezaufana.
## Tokenu zakupu nie logujemy.

const PATH := "/functions/v1/purchase"
const PRODUCT_MAX := 64
## Produkt władcy: przedrostek i id z Rulers.VIKINGS, a przy Mieszku i Janie (#1357) jeszcze litera portretu
## (`ruler_mieszko_a`). Tańszy produkt samego portretu dla posiadacza władcy ma przedrostek PORTRAIT_PRODUCT. Produkt
## wybiera serwer (`private.offer_product`).
const RULER_PRODUCT := "ruler_"
const PORTRAIT_PRODUCT := "portrait_"
const PORTRAIT_LETTERS: Array[String] = ["a", "b"]
const TOKEN_MAX := 1000
const ACCOUNT_LENGTH := 64
const MICROS := 1_000_000
## Kody wtyczki (BillingClient.BillingResponseCode), które gra rozróżnia.
const GOOGLE_OK := 0
const GOOGLE_CANCELED := 1
const GOOGLE_OWNED := 7
## Stan zakupu we wtyczce (BillingClient.PurchaseState).
const STATE_PURCHASED := 1
const STATE_PENDING := 2
## Wynik potwierdzenia z serwera (`settlePurchase`).
const STATUSES: Array[String] = ["granted", "already", "pending", "canceled", "refunded", "no_consent"]

const REFUND_TEXT := "Zakup nieprzyjęty, Google odda pieniądze"
## Komunikaty wyniku zakupu i odmów serwera.
const TEXT := {
	"canceled": "Zakup anulowany",
	"pending": "Płatność w toku, złoto dotrze po niej",
	"later": "Zakup przyjęty, złoto dotrze wkrótce",
	"refunded": "Zakup zwrócony",
	"no_consent": REFUND_TEXT,
	"bad_purchase": REFUND_TEXT,
	"wrong_account": "Ten zakup należy do innego zamku. Zaloguj się na tamto konto Google.",
	"owned": "Kończę poprzedni zakup, spróbuj za chwilę",
	"google": "Google Play nie odpowiada",
	"purchases_disabled": "Zakupy wyłączone",
	"google_required": "Zaloguj się kontem Google",
	"purchases_blocked": "Zakupy zablokowane po zwrotach",
	"weekly_limit": "Limit tej paczki w tym tygodniu",
	"season_limit": "Limit kupionego złota w sezonie",
	"already_owned": "Posiadasz już tego władcę",
	"purchase_pending": "Płatność za władcę jest w toku",
	"offer_unavailable": "Oferta już niedostępna",
	"player_not_found": "Kancelaria nie zna jeszcze konta",
	"rate_limited": "Za dużo prób, poczekaj",
	"update_required": "Zaktualizuj grę",
	"network": ShopNet.NO_CONNECTION,
}
## Komunikaty inne niż w TEXT, gdy kupowany jest władca.
const RULER_TEXT := {
	"pending": "Płatność w toku, władca dotrze po niej",
	"later": "Zakup przyjęty, władca dotrze wkrótce",
}
## Komunikaty inne niż w TEXT, gdy kupowany jest sam portret (gracz ma już władcę).
const PORTRAIT_TEXT := {
	"pending": "Płatność w toku, portret dotrze po niej",
	"later": "Zakup przyjęty, portret dotrze wkrótce",
	"already_owned": "Posiadasz już ten portret",
	"purchase_pending": "Płatność za portret jest w toku",
}


class Catalog:
	extends RefCounted
	var groups: Array[ShopNet.Group] = []
	var blocked := false
	var season_used := 0
	var season_limit := 0

	func product_ids() -> PackedStringArray:
		var out: PackedStringArray = []
		for g in groups:
			for o in g.offers:
				out.append(o.product)
		return out

	## Ceny z Google; paczki bez ceny gra nie pokazuje.
	func set_prices(prices: Dictionary[String, String]) -> void:
		for g in groups:
			for o in g.offers:
				o.price_text = str(prices.get(o.product, ""))

	## Grupy z samymi paczkami, które mają cenę z Google.
	func priced_groups() -> Array[ShopNet.Group]:
		var out: Array[ShopNet.Group] = []
		for g in groups:
			var part := ShopNet.Group.new()
			part.id = g.id
			part.name = g.name
			part.icon = g.icon
			part.offers = g.offers.filter(func(o: ShopNet.Offer) -> bool: return not o.price_text.is_empty())
			if not part.offers.is_empty():
				out.append(part)
		return out

	## Władcy na sprzedaż (z ceną z Google) w kolejności Rulers.CASTLE_RULERS.
	func rulers() -> Array[String]:
		var sold: Array[String] = []
		for g in priced_groups():
			for o in g.offers:
				sold.append(o.ruler)
		return Rulers.CASTLE_RULERS.filter(func(id: String) -> bool: return sold.has(id))

	func find(product: String) -> ShopNet.Offer:
		for g in groups:
			for o in g.offers:
				if o.product == product:
					return o
		return null


static func catalog_request() -> Dictionary:
	return {"action": "catalog"}


static func start_request(offer_id: int) -> Dictionary:
	return {"action": "start", "offer_id": offer_id}


static func confirm_request(product: String, token: String) -> Dictionary:
	return {"action": "confirm", "product_id": product, "purchase_token": token}


## Katalog płatnych paczek; pusty (bez grup), gdy serwer nie sprzedaje (`open` inne niż true) albo odpowiedź jest zła.
static func parse_catalog(data: Variant) -> Catalog:
	var out := Catalog.new()
	if not data is Dictionary:
		return out
	var d := data as Dictionary
	if not (d.get("open") is bool and d["open"] as bool):
		return out
	out.blocked = not (d.get("blocked") is bool and not (d["blocked"] as bool))
	out.season_used = maxi(0, ShopNet._int(d.get("season_used"), 0))
	out.season_limit = maxi(0, ShopNet._int(d.get("season_limit"), 0))
	if not d.get("offers") is Array:
		return out
	var by_id: Dictionary[int, ShopNet.Group] = {}
	var seen: PackedStringArray = []
	for raw: Variant in d["offers"] as Array:
		if not raw is Dictionary:
			continue
		var r := raw as Dictionary
		var gid := ShopNet._int(r.get("group_id"), -1)
		var o := offer_from(r)
		if gid <= 0 or o == null or seen.has(o.product):
			continue
		if not by_id.has(gid):
			if out.groups.size() >= ShopNet.MAX_GROUPS:
				continue
			var g := ShopNet.Group.new()
			g.id = gid
			g.name = ShopNet.local_name(r, "group_name")
			if g.name.is_empty():
				g.name = Lang.t("Oferty")
			g.icon = ShopNet.icon_from(r.get("group_icon"))
			by_id[gid] = g
			out.groups.append(g)
		if by_id[gid].offers.size() < ShopNet.MAX_OFFERS:
			by_id[gid].offers.append(o)
			seen.append(o.product)
	return out


## Płatna paczka złota albo władca z wiersza katalogu; null przy złym id, produkcie, ilości złota albo limicie.
static func offer_from(r: Dictionary) -> ShopNet.Offer:
	var o := ShopNet.Offer.new()
	o.id = ShopNet._int(r.get("offer_id"), -1)
	o.product = product_from(r.get("product_id"))
	if r.get("ruler") is String:
		return _ruler_offer(o, r)
	o.resource = EconomyConfig.Res.GOLD
	o.amount = ShopNet._int(r.get("gold"), 0)
	o.weekly_limit = ShopNet._int(r.get("weekly_limit"), 0)
	o.weekly_used = maxi(0, ShopNet._int(r.get("weekly_used"), 0))
	if o.id <= 0 or o.product.is_empty() or o.amount <= 0 or o.weekly_limit < 1:
		return null
	o.name = ShopNet.local_name(r, "name")
	if o.name.is_empty():
		o.name = ShopNet.default_name(o)
	o.icon = ShopNet.icon_from(r.get("icon"))
	return o


## Oferta władcy (#1217) albo jego portretu (#1357): bez złota i limitu; produkt musi należeć do tego władcy i portretu.
static func _ruler_offer(o: ShopNet.Offer, r: Dictionary) -> ShopNet.Offer:
	o.ruler = ruler_of(o.product)
	if o.id <= 0 or o.ruler.is_empty() or o.ruler != r["ruler"]:
		return null
	o.portrait = portrait_of(o.product)
	o.ruler_owned = o.product.begins_with(PORTRAIT_PRODUCT)
	if not Rulers.is_viking(o.ruler) and ShopNet._int(r.get("portrait"), -1) != o.portrait:
		return null
	o.kind = ShopNet.Kind.COSMETIC
	o.name = Rulers.ruler_name(o.ruler)
	o.owned = r.get("owned") == true
	o.payment_pending = r.get("pending") == true
	return o


## Władca sprzedawany jako `product` (sam, z portretem albo tylko jego portret) albo pusty tekst (złoto, nieznany produkt).
static func ruler_of(product: String) -> String:
	return product.get_slice("_", 1) if portrait_of(product) >= 0 else ""


## Portret (wariant) z produktu Mieszka albo Jana: 0 przy produkcie wikinga, -1 przy innym.
static func portrait_of(product: String) -> int:
	var parts := product.split("_")
	if parts.size() == 2 and parts[0] + "_" == RULER_PRODUCT and Rulers.is_viking(parts[1]):
		return 0
	if parts.size() != 3 or not parts[0] + "_" in [RULER_PRODUCT, PORTRAIT_PRODUCT] or not Rulers.is_castle_ruler(parts[1]) \
			or Rulers.is_viking(parts[1]):
		return -1
	return PORTRAIT_LETTERS.find(parts[2])


## Co gracz kupił jako `product`: nazwa władcy, a przy samym portrecie z dopiskiem.
static func ruler_title(product: String) -> String:
	var title := Rulers.ruler_name(ruler_of(product))
	return Lang.t("%s, portret") % title if product.begins_with(PORTRAIT_PRODUCT) else title


## Zgoda serwera: {intent_id, product_id, account_id, gold} (`gold` 0 przy władcy) albo pusty słownik, gdy odpowiedź jest zła.
static func parse_start(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var intent := str(d.get("intent_id", ""))
	var account := str(d.get("account_id", ""))
	var product := product_from(d.get("product_id"))
	var gold := ShopNet._int(d.get("gold"), -1)
	if not AdNet.is_uuid(intent) or account.length() != ACCOUNT_LENGTH or not account.is_valid_hex_number() \
			or product.is_empty() or gold < 0:
		return {}
	return {"intent_id": intent, "product_id": product, "account_id": account, "gold": gold}


## Wynik potwierdzenia: {status, gold} albo pusty słownik, gdy odpowiedź jest zła.
static func parse_confirm(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var status: Variant = (data as Dictionary).get("status")
	if not status is String or not STATUSES.has(status as String):
		return {}
	return {"status": status, "gold": maxi(0, ShopNet._int((data as Dictionary).get("gold"), 0))}


## Ceny z `query_product_details_response`: {produkt: „12,99 PLN”}. Z kilku ofert Google bierze się podstawowa (bez
## `offer_id`), bo tę otwiera zakup bez wybranej oferty.
static func parse_prices(response: Dictionary) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var rows: Variant = response.get("product_details")
	if not rows is Array:
		return out
	for raw: Variant in rows as Array:
		if not raw is Dictionary:
			continue
		var product := product_from((raw as Dictionary).get("product_id"))
		var list: Variant = (raw as Dictionary).get("one_time_purchase_offer_details_list")
		if product.is_empty() or not list is Array:
			continue
		for item: Variant in list as Array:
			if not item is Dictionary or not str((item as Dictionary).get("offer_id", "")) in ["", "<null>"]:
				continue
			var text := price_text((item as Dictionary).get("price_amount_micros"), (item as Dictionary).get("price_currency_code"))
			if not text.is_empty():
				out[product] = text
				break
	return out


## Cena jako kwota i kod waluty („12,99 PLN”), bo „Zł” w grze to złoto. Grosze znikają przy pełnej kwocie.
static func price_text(micros: Variant, currency: Variant) -> String:
	var n := ShopNet._int(micros, 0)
	if n <= 0 or not currency is String or (currency as String).length() != 3:
		return ""
	for ch in currency as String:
		if ch < "A" or ch > "Z":
			return ""
	@warning_ignore("integer_division")
	var whole := str(n / MICROS)
	var cents := n % MICROS
	if cents == 0:
		return "%s %s" % [whole, currency]
	# waluty z trzema miejscami (np. KWD) zachowują trzecie
	@warning_ignore("integer_division")
	var part := "%02d" % (cents / 10_000) if cents % 10_000 == 0 else "%03d" % (cents / 1000)
	return "%s%s%s %s" % [whole, "." if Lang.locale == "en" else ",", part, currency]


## Zakupy z odpowiedzi wtyczki: [{product, token, state}]; zły wpis jest pomijany.
static func parse_purchases(response: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rows: Variant = response.get("purchases")
	if not rows is Array:
		return out
	for raw: Variant in rows as Array:
		if not raw is Dictionary:
			continue
		var r := raw as Dictionary
		var ids: Variant = r.get("product_ids")
		var token := str(r.get("purchase_token", ""))
		if not (ids is Array or ids is PackedStringArray) or len(ids) != 1 or token.is_empty() or token.length() > TOKEN_MAX:
			continue
		var product := product_from(ids[0])
		if not product.is_empty():
			out.append({"product": product, "token": token, "state": ShopNet._int(r.get("purchase_state"), 0)})
	return out


static func response_code(response: Dictionary) -> int:
	return ShopNet._int(response.get("response_code"), -1)


## Id produktu Play (jak CHECK `shop_offers_play_product`) albo pusty tekst.
static func product_from(v: Variant) -> String:
	if not v is String:
		return ""
	var text := v as String
	if text.is_empty() or text.length() > PRODUCT_MAX or text[0] in ["_", "."]:
		return ""
	for ch in text:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "."):
			return ""
	return text


## Tekst wyniku zakupu `product`; numer błędu Google w nawiasie („google:3”), żeby gracz mógł go podać w zgłoszeniu (LEKCJE, L10).
static func text(code: String, product: String = "") -> String:
	var key := code.get_slice(":", 0)
	var known := str(TEXT.get(key, "Zakup nieudany"))
	if not ruler_of(product).is_empty():
		known = str((PORTRAIT_TEXT if product.begins_with(PORTRAIT_PRODUCT) else RULER_TEXT).get(key, known))
	var out := Lang.t(known)
	return "%s (%s)" % [out, code.get_slice(":", 1)] if code.contains(":") else out
