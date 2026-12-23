class_name AdNet
extends RefCounted
## Reklamy z nagrodą (#33, ADR 0074): kontrakt katalogu (`public.ad_catalog`, REST RPC), nonce (Edge Function
## `ad_reward`, POST), odczytu wyniku (własny wiersz `ad_rewards` po nonce, RLS) i okien ×2 (`castle_boosts`).
## Nagrodę przyznaje wyłącznie serwer po SSV z AdMob: telefon prosi o nonce, pokazuje reklamę z `user_id` i nonce,
## a potem czyta swój wiersz przez POLL_TIMEOUT_MS i niczego nie dolicza sam. Treść z serwera jest niezaufana:
## oferty przechodzą przez ShopNet (nazwy, dolne granice), nonce i czasy są sprawdzane przed użyciem w adresie.

const CATALOG_PATH := "/rest/v1/rpc/ad_catalog"
const START_PATH := "/functions/v1/ad_reward"
## Wynik po nonce z kopią nagrody z `shop_claims` (osadzenie po kluczu `claim_id`).
const POLL_SELECT := "status,reason,reward,resource,shop_claims(kind,resource,amount,bundle,build_minutes,boost_minutes)"
const BOOSTS_PATH := "/rest/v1/castle_boosts?select=resource,starts_at,ends_at&order=ends_at.desc&limit=30"
## Flaga z panelu admina (`public.feature_flags`, klucz bez przedrostka: domyślnie wyłączona).
const FLAG := "ads"
## Odpytywanie wyniku: co POLL_EVERY_MS przez POLL_TIMEOUT_MS (SSV przychodzi zwykle w kilka sekund).
const POLL_EVERY_MS := 2000
const POLL_TIMEOUT_MS := 30000
## Łączny limit doby ustawia panel admina (`ad_settings`, ADR 0151); to zapas, gdy katalog go nie poda.
const TOTAL_LIMIT := 30
## Najwięcej ofert pieczęci z katalogu (zapas na wypadek błędu panelu admina, a nie reguła).
const SEAL_MAX := 10
## Ochrona magazynu za reklamę (#638, ADR 0144): przez GUARD_HOURS od nagrody magazyn chroni GUARD_PROTECTED_PERCENT
## zapasów zamiast BattleResult.PROTECTED_PERCENT. Łup liczy serwer (`end_attack`, `attack_loot`, znaczniki
## w `*_ad_scout_and_guard.sql`); gra pokazuje tylko czas ochrony.
const GUARD_PROTECTED_PERCENT := 60
const GUARD_HOURS := 8
const GUARD_MS := GUARD_HOURS * 3600 * 1000

const WATCH_LABEL := "Obejrzyj"
const NO_CONNECTION := ShopNet.NO_CONNECTION
## Kody błędów: z Edge Function (`ad_start`), z wiersza `ad_rewards.reason` i z telefonu (wtyczka, czas).
const ERROR_TEXT := {
	"ads_disabled": "Reklamy wyłączone",
	"daily_limit": "Limit na dziś",
	"total_limit": "Dzienny limit reklam",
	"no_build": ShopNet.NO_BUILD_TEXT,
	"storage_full": ShopNet.STORAGE_FULL,
	"too_many_pending": "Za dużo prób, poczekaj",
	"offer_unavailable": "Oferta już niedostępna",
	"bought": "Już odebrane w tej wizycie",
	"cooldown": "Oferta jeszcze się nie odnowiła",
	"no_castle": "Kancelaria nie zna jeszcze zamku",
	"player_not_found": "Kancelaria nie zna jeszcze konta",
	"bad_resource": "Wybierz surowiec",
	"voucher_waiting": "Talon już czeka na zwiad",
	"protection_active": "Ochrona magazynu już trwa",
	"protection_better": "Zamek chroni już więcej zapasów",
	"update_required": "Zaktualizuj grę",
	"expired": "Reklama obejrzana za późno",
	"network": NO_CONNECTION,
	"no_plugin": "Reklamy tylko na telefonie",
	"no_consent": "Brak zgody na reklamy",
	"consent_unavailable": "Nie wczytano zgody: sieć lub bloker",
	"no_ad": "Brak reklamy, spróbuj później",
	"not_watched": "Reklama przerwana, bez nagrody",
	"timeout": "Kancelaria nie potwierdziła nagrody",
	"privacy_not_required": "Zgody nie są tu wymagane",
	"privacy_unavailable": "Formularz zgód niedostępny",
}

enum Status { PENDING, GRANTED, REJECTED, UNKNOWN }
## Reklama nagrody PvP (#636, #638): HIDDEN bez oferty, READY do obejrzenia, SPENT po limicie doby, ACTIVE gdy nagroda
## już działa (talon czeka na zwiad, ochrona trwa) i serwer odmówiłby kolejnej.
enum PvpAd { HIDDEN, READY, SPENT, ACTIVE }


class Catalog:
	extends RefCounted
	## Oferty Targu w grupach; oferty pieczęci (`seal`, ADR 0128) są osobno i Targ ich nie pokazuje.
	var groups: Array[ShopNet.Group] = []
	## Oferty pieczęci pod portretem w kolejności serwera: własny limit doby, poza łącznym limitem.
	var seal_offers: Array[ShopNet.Offer] = []
	var total_today := 0
	var total_limit := TOTAL_LIMIT
	## Koniec doby Europe/Warsaw na zegarze telefonu (ms); 0: nieznany.
	var day_ends_ms := 0
	## Nagrody PvP (ADR 0144), też poza Targiem i poza łącznym limitem: talon na zwiad i ochrona magazynu (pierwsza
	## oferta każdego rodzaju); null: brak.
	var scout_offer: ShopNet.Offer
	var guard_offer: ShopNet.Offer
	## Niezużyty talon na zwiad według serwera (zużywa go następny zwiad na gracza).
	var voucher_ready := false
	## Koniec ochrony magazynu na zegarze telefonu (ms); 0: brak.
	var guard_ends_ms := 0

	## Czy łączny limit doby jest wyczerpany.
	func total_used_up() -> bool:
		return total_today >= total_limit

	## Serwer przyznał nagrodę za ofertę `offer_id`: liczniki doby rosną (bez czekania na nowy katalog). Reklama
	## z pieczęci, nagrody PvP i wóz kupca (nie ma go w katalogu) nie liczą się do łącznego limitu; talon czeka, a ochrona trwa od `now_ms`.
	func note_granted(offer_id: int, now_ms: int) -> void:
		if scout_offer != null and scout_offer.id == offer_id:
			scout_offer.used_today = mini(scout_offer.used_today + 1, scout_offer.daily_limit)
			voucher_ready = true
			return
		if guard_offer != null and guard_offer.id == offer_id:
			guard_offer.used_today = mini(guard_offer.used_today + 1, guard_offer.daily_limit)
			guard_ends_ms = now_ms + GUARD_MS
			return
		for o in seal_offers:
			if o.id == offer_id:
				o.used_today = mini(o.used_today + 1, o.daily_limit)
				return
		for g in groups:
			for o in g.offers:
				if o.id == offer_id:
					o.used_today = mini(o.used_today + 1, o.daily_limit)
					if o.cooldown_minutes > 0:
						o.ready_at_ms = now_ms + o.cooldown_minutes * 60 * 1000
					total_today += 1

	## Rodzaj nagrody PvP (ShopNet.Kind.SCOUT_VOUCHER albo WAREHOUSE_GUARD) za ofertę `offer_id`; -1: inna oferta.
	func kind_of(offer_id: int) -> int:
		for o: ShopNet.Offer in [scout_offer, guard_offer]:
			if o != null and o.id == offer_id:
				return o.kind
		return -1

	## Zwiad na gracza zużył talon (odpowiedź `scout`).
	func use_voucher() -> void:
		voucher_ready = false

	## Reklama talonu w Wyprawie (PvpAd).
	func scout_ad() -> PvpAd:
		if scout_offer == null:
			return PvpAd.HIDDEN
		if voucher_ready:
			return PvpAd.ACTIVE
		return PvpAd.SPENT if scout_offer.used_today >= scout_offer.daily_limit else PvpAd.READY

	## Ile jeszcze trwa ochrona magazynu na zegarze `now_ms` (ms); 0: nie trwa.
	func guard_left_ms(now_ms: int) -> int:
		return maxi(0, guard_ends_ms - now_ms) if guard_ends_ms > 0 else 0

	## Reklama ochrony na karcie Magazynu (PvpAd) na zegarze `now_ms`.
	func guard_ad(now_ms: int) -> PvpAd:
		if guard_offer == null:
			return PvpAd.HIDDEN
		if guard_left_ms(now_ms) > 0:
			return PvpAd.ACTIVE
		return PvpAd.SPENT if guard_offer.used_today >= guard_offer.daily_limit else PvpAd.READY

	## Pierwsza oferta skrócenia budowy (minuty albo procent) z wolnym limitem; null: brak. Oferta z odnowieniem
	## (ADR 0202) zostaje w Targu, gdzie gracz widzi ostrzeżenie o przepadającym czasie.
	func speedup_offer() -> ShopNet.Offer:
		if total_used_up():
			return null
		for g in groups:
			for o in g.offers:
				if (o.kind == ShopNet.Kind.BUILD or o.kind == ShopNet.Kind.BUILD_PERCENT) and o.used_today < o.daily_limit \
						and o.cooldown_minutes == 0:
					return o
		return null


static func start_request(offer_id: int, resource: int) -> Dictionary:
	var body := {"offer_id": offer_id}
	if resource >= 0:
		body["resource"] = resource
	return body


## Katalog z odpowiedzi `ad_catalog` w kolejności serwera. Oferta bez limitu doby albo zła jest pomijana, grupy
## i liczby ofert w grupie jak w ShopNet. Oferty z `seal = true` idą do `seal_offers` (do SEAL_MAX), a talon i ochrona
## (ADR 0144) do `scout_offer` i `guard_offer`, nie do grup Targu. `now_ms` to bieżący czas telefonu.
static func parse_catalog(rows: Variant, now_ms: int) -> Catalog:
	var out := Catalog.new()
	if not rows is Array:
		return out
	var by_id: Dictionary[int, ShopNet.Group] = {}
	var first := true
	for raw: Variant in rows as Array:
		if not raw is Dictionary:
			continue
		var r := raw as Dictionary
		if first:
			first = false
			out.total_today = maxi(0, _int(r.get("total_today"), 0))
			out.total_limit = maxi(1, _int(r.get("total_limit"), TOTAL_LIMIT))
			var left := ShopNet.wait_ms(r.get("day_ends_at"), r.get("server_now"))
			out.day_ends_ms = now_ms + left if left > 0 else 0
			out.voucher_ready = r.get("voucher_ready") is bool and r.get("voucher_ready") as bool
			var guard := mini(ShopNet.wait_ms(r.get("guard_ends_at"), r.get("server_now")), GUARD_MS)
			out.guard_ends_ms = now_ms + guard if guard > 0 else 0
		var gid := _int(r.get("group_id"), -1)
		var offer := offer_from(r, now_ms)
		if gid <= 0 or offer == null:
			continue
		if offer.kind == ShopNet.Kind.SCOUT_VOUCHER:
			if out.scout_offer == null:
				out.scout_offer = offer
			continue
		if offer.kind == ShopNet.Kind.WAREHOUSE_GUARD:
			if out.guard_offer == null:
				out.guard_offer = offer
			continue
		if r.get("seal") is bool and r.get("seal") as bool:
			if out.seal_offers.size() < SEAL_MAX:
				out.seal_offers.append(offer)
			continue
		if not by_id.has(gid):
			if out.groups.size() >= ShopNet.MAX_GROUPS:
				continue
			var g := ShopNet.Group.new()
			g.id = gid
			g.name = ShopNet.local_name(r, "group_name")
			if g.name.is_empty():
				g.name = Lang.t("Reklamy")
			g.icon = ShopNet.icon_from(r.get("group_icon"))
			by_id[gid] = g
			out.groups.append(g)
		var group := by_id[gid]
		if group.offers.size() < ShopNet.MAX_OFFERS:
			group.offers.append(offer)
	return out


## Oferta za reklamę z wiersza katalogu albo null (złe id, typ, pola albo limit doby). `now_ms` to bieżący czas
## telefonu: od niego liczy się powrót oferty z odnowieniem (`ready_at`, ADR 0202).
static func offer_from(r: Dictionary, now_ms: int = 0) -> ShopNet.Offer:
	var id := _int(r.get("offer_id"), -1)
	var limit := _int(r.get("daily_limit"), 0)
	if id <= 0 or limit < 1:
		return null
	var o := ShopNet.Offer.new()
	o.id = id
	if not ShopNet._reward_into(o, r, true):
		return null
	o.ad = true
	o.daily_limit = limit
	o.used_today = clampi(_int(r.get("used_today"), 0), 0, limit)
	o.cooldown_minutes = maxi(0, _int(r.get("cooldown_minutes"), 0))
	var wait := ShopNet.wait_ms(r.get("ready_at"), r.get("server_now")) if o.cooldown_minutes > 0 else 0
	o.ready_at_ms = now_ms + wait if wait > 0 else 0
	o.slot = clampi(_int(r.get("slot"), 1), 1, ShopNet.MAX_OFFERS)
	o.name = ShopNet.local_name(r, "name")
	if o.name.is_empty():
		o.name = ShopNet.default_name(o)
	o.icon = ShopNet.icon_from(r.get("icon"))
	return o


## Odpowiedź `ad_reward` (POST): {nonce, user_id} albo pusty słownik, gdy nonce albo id gracza nie jest UUID.
static func parse_start(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var nonce := str(d.get("nonce", ""))
	var user := str(d.get("user_id", ""))
	if not is_uuid(nonce) or not is_uuid(user):
		return {}
	return {"nonce": nonce, "user_id": user}


## Adres odczytu własnego wiersza `ad_rewards` po nonce; pusty, gdy nonce nie jest UUID (nic nie trafia do adresu).
static func poll_path(nonce: String) -> String:
	if not is_uuid(nonce):
		return ""
	return "/rest/v1/ad_rewards?nonce=eq.%s&select=%s" % [nonce.to_lower(), POLL_SELECT]


## Wynik z wiersza `ad_rewards`: {status: Status, reason, claim} albo status UNKNOWN, gdy wiersza nie ma albo jest
## zły. `claim` (tylko GRANTED) ma pola jak ShopNet.parse_claim: kind, resource, amount, bundle, build_minutes,
## boost_minutes; pusty, gdy serwer nie dał kopii nagrody.
static func parse_poll(rows: Variant) -> Dictionary:
	var out := {"status": Status.UNKNOWN, "reason": "", "claim": {}}
	if not rows is Array or (rows as Array).is_empty() or not (rows as Array)[0] is Dictionary:
		return out
	var r := (rows as Array)[0] as Dictionary
	match str(r.get("status", "")):
		"pending":
			out["status"] = Status.PENDING
		"rejected":
			out["status"] = Status.REJECTED
			out["reason"] = safe_code(r.get("reason"))
		"granted":
			out["status"] = Status.GRANTED
			out["claim"] = claim_from(r.get("shop_claims"))
	return out


## Kopia nagrody z osadzonego `shop_claims` (obiekt albo tablica z jednym obiektem).
static func claim_from(v: Variant) -> Dictionary:
	if v is Array and (v as Array).size() == 1:
		v = (v as Array)[0]
	if not v is Dictionary:
		return {}
	var d := v as Dictionary
	var o := ShopNet.Offer.new()
	var kind := _int(d.get("kind"), -1)
	if kind == ShopNet.Kind.BUILD or kind == ShopNet.Kind.BUILD_PERCENT:
		# skrócenie w odbiorze to już policzone minuty (procent nie trafia do `shop_claims`)
		o.kind = kind
		o.build_minutes = _int(d.get("build_minutes"), 0)
		if o.build_minutes < 1:
			return {}
	elif not ShopNet._reward_into(o, d, true) or (o.kind == ShopNet.Kind.BOOST and o.resource < 0):
		return {}
	return {"kind": o.kind, "resource": o.resource, "amount": o.amount, "bundle": o.bundle,
			"build_minutes": o.build_minutes, "boost_minutes": o.boost_minutes}


## Okna ×2 z `castle_boosts`: [surowiec, od ms, do ms] (czasy serwera). Złe wiersze są pomijane.
static func parse_boosts(rows: Variant) -> Array[PackedInt64Array]:
	var out: Array[PackedInt64Array] = []
	if not rows is Array:
		return out
	for raw: Variant in rows as Array:
		if not raw is Dictionary or out.size() >= Economy.MAX_BOOSTS:
			continue
		var r := raw as Dictionary
		var res := _int(r.get("resource"), -1)
		var from := ShopNet.iso_ms(str(r.get("starts_at", ""))) if r.get("starts_at") is String else -1
		var to := ShopNet.iso_ms(str(r.get("ends_at", ""))) if r.get("ends_at") is String else -1
		if res < 0 or res >= Economy.BOOST_RESOURCES or from < 0 or to <= from:
			continue
		out.append(PackedInt64Array([res, from, to]))
	return out


## Okna z czasu serwera na zegar telefonu: ekonomia nalicza po zegarze telefonu, więc przy złym zegarze okno
## minęłoby od razu albo czekało (LEKCJE, L9). `server_ms`: nagłówek Date tej samej odpowiedzi, -1: bez zmian.
static func to_phone_clock(windows: Array[PackedInt64Array], server_ms: int, phone_ms: int) -> Array[PackedInt64Array]:
	if server_ms < 0:
		return windows
	var shift := phone_ms - server_ms
	var out: Array[PackedInt64Array] = []
	for w in windows:
		out.append(PackedInt64Array([w[0], w[1] + shift, w[2] + shift]))
	return out


## Kod błędu telefonu z numerem z wtyczki (Google UMP albo AdMob, ADR 0164), np. `no_ad:3`.
static func with_number(code: String, number: int) -> String:
	return "%s:%d" % [code, number]


## Tekst błędu dla gracza; numer z `with_number` w nawiasie na końcu, żeby gracz mógł go podać w zgłoszeniu.
static func error_text(code: String) -> String:
	var text := str(Lang.t(str(ERROR_TEXT.get(code.get_slice(":", 0), Lang.t("Nagroda nieprzyznana")))))
	return "%s (%s)" % [text, code.get_slice(":", 1)] if code.contains(":") else text


## Kod z serwera tylko z małych liter i podkreślników, do 32 znaków; inaczej pusty.
static func safe_code(v: Variant) -> String:
	if not v is String:
		return ""
	var text := v as String
	if text.is_empty() or text.length() > 32:
		return ""
	for ch in text:
		if not (ch == "_" or (ch >= "a" and ch <= "z")):
			return ""
	return text


static func is_uuid(text: String) -> bool:
	if text.length() != 36:
		return false
	for i in text.length():
		var ch := text[i]
		if i in [8, 13, 18, 23]:
			if ch != "-":
				return false
		elif not ((ch >= "0" and ch <= "9") or (ch >= "a" and ch <= "f") or (ch >= "A" and ch <= "F")):
			return false
	return true


static func _int(v: Variant, fallback: int) -> int:
	if v is int:
		return v as int
	if v is float and is_finite(v as float):
		return int(v as float)
	return fallback
