class_name ShopNet
extends RefCounted
## Sklep w Targu (#408, ADR 0014): kontrakt katalogu (`public.shop_catalog`, REST RPC) i odbioru (Edge Function
## `shop_claim`). Oferty układa właścicielka w panelu admina, więc treść z serwera jest niezaufana: nazwy przechodzą
## przez znaki fontu, liczby muszą spełniać dolne granice z migracji, a grupa ma najwyżej MAX_OFFERS ofert.
## Górnych granic ilości nie ma (#33, ADR 0074): sklep może dać nawet „kosmiczną” ofertę, a klient jej nie przycina.
## Oferty za reklamę (#33) mają te same pola i dwa rodzaje więcej (AdNet, `public.ad_catalog`).
## Oferta ma typ (#577, ADR 0053): jeden surowiec, pakiet („wóz”: kilka surowców naraz) albo skrócenie budowy
## zlecenia w toku. Wiersz nieznanego typu jest pomijany, więc nowy typ z serwera nie psuje starszego klienta.
## Generał ze sklepu (#599, ADR 0055) to oferta z rodzajem generała ze sklepu i ceną w złocie z gry: kupuje się go
## raz, a generała dopisuje gra po odpowiedzi serwera (złoto i generał wchodzą do zapisu zamku).
## Kosmetyka (#1069, ADR 0159) to oferta z elementem z katalogu `cosmetic_items` (zestaw portretu albo ozdoba pod
## portretem) i ceną w złocie z gry: kupuje się ją raz na zawsze, a katalog mówi, czy gracz już ją ma (`owned`).
## Odblokowanie zapisuje serwer w `entitlements`; klient tylko odświeża kolekcję (Skarbiec) i nic nie zakłada sam.
## Element, którego klient nie umie narysować, pomija.
## Czas odnowienia liczy serwer: odliczanie bierze różnicę `next_available_at - server_now` z tej samej odpowiedzi,
## więc zegar telefonu nic nie zmienia. Nagrodę dopisuje serwer do zamku (`castle_loot_pending` → `loot_applied`).
## Wóz kupca (#268, ADR 0120) ma osobny katalog (`public.merchant_catalog`, tylko w czasie wizyty) i ten sam odbiór:
## każda oferta raz na wizytę (`bought`), z opcjonalną ceną w złocie z gry przy każdym rodzaju.

const CATALOG_PATH := "/rest/v1/rpc/shop_catalog"
const MERCHANT_PATH := "/rest/v1/rpc/merchant_catalog"
## Flaga wizyty wozu kupca (ADR 0021, 0120): włączona i z oboma końcami okna.
const MERCHANT_FLAG := "offer.merchant_wagon"
## Wizyta najdłużej 30 dni (jak odnowienie): dalszy koniec z serwera jest przycinany.
const MAX_VISIT_MS := 43200 * 60 * 1000
const CLAIM_PATH := "/functions/v1/shop_claim"
## Granice z migracji `*_shop.sql`: MAX_OFFERS = 3 na grupę, nazwa do 24 znaków. Ilość do AMOUNT_MAX, bo tyle
## mieści kolumna `integer` w bazie (bez górnej granicy w CHECK od #33).
const MAX_OFFERS := 3
const NAME_MAX := 24
const AMOUNT_MAX := 2147483647
## Najwięcej grup w panelu (zapas na wypadek błędu panelu admina, a nie reguła sklepu).
const MAX_GROUPS := 20
## Pakiet (#577, `*_shop_bundles_speedup.sql`): BUNDLE_MIN_PARTS = 2 surowce większe od 0. Skrócenie budowy:
## od BUILD_MIN = 5 minut. Reklamy (#33, `*_ad_rewards.sql`): skrócenie procentowe PERCENT 1..100 z minimum
## BUILD_MIN minut, ×2 produkcji od BOOST_MIN = 5 minut na drewno, kamień albo żywność (BOOST_RESOURCES).
const BUNDLE_MIN_PARTS := 2
const BUILD_MIN := 5
const BOOST_MIN := 5
const BOOST_RESOURCES := 3
const BUNDLE_NAME := "Wóz z zapasami"
const BUILD_NAME := "Skrócenie budowy"
const BUILD_PERCENT_NAME := "Przyspieszenie budowy"
const BOOST_NAME := "Podwójne zbiory"
const SCOUT_VOUCHER_NAME := "Talon na zwiad"
const WAREHOUSE_GUARD_NAME := "Ochrona magazynu"
const MERCHANT_NAME := "Wóz kupca"
const NO_BUILD_TEXT := "Nic się nie buduje"
## Kosmetyka (#1069): rodzaje elementu z `cosmetic_items.kind` i najwyższe id (smallint w katalogu, jak Showcase).
const COSMETIC_SET := "portrait_set"
const COSMETIC_ORNAMENT := "portrait_ornament"
## Flaga zamku (#1069, ADR 0241): tylko za pieniądze (BillingNet), nie w ofertach za złoto.
const COSMETIC_FLAG := "castle_flag"
const COSMETIC_ITEM_MAX := 255
const COSMETIC_BOUGHT := "Kupiono wygląd władcy"
## `already_owned` przy kosmetyce (ERROR_TEXT mówi o generale).
const COSMETIC_OWNED := "Już masz ten wygląd"
## Odnowienie najdłużej 30 dni (COOLDOWN_MAX = 43200 minut).
const MAX_WAIT_MS := 43200 * 60 * 1000

## Komunikaty błędów odbioru (kod z `shop_claim` → tekst w sklepie).
const NO_CONNECTION := "Gońcy nie docierają"
const STORAGE_FULL := "Magazyn pełny"
const ERROR_TEXT := {
	"storage_full": STORAGE_FULL,
	"cooldown": "Oferta się odnawia",
	"offer_unavailable": "Oferta już niedostępna",
	"no_castle": "Kancelaria nie zna jeszcze zamku",
	"no_build": NO_BUILD_TEXT,
	"age_locked": "Generał z późniejszej epoki",
	"already_owned": "Ten generał już służy",
	"roster_full": "Masz już 3 generałów",
	"no_gold": "Brakuje złota",
	"bought": "Już kupione u tego kupca",
	"season_reset_pending": "Zaczyna się nowy sezon",
	"update_required": "Zaktualizuj grę",
	"network": NO_CONNECTION,
}


## Typ oferty jak `shop_offers.kind` w bazie. BUILD_PERCENT i BOOST są tylko za reklamę (#33), GENERAL to generał
## ze sklepu za złoto (#599). SCOUT_VOUCHER (talon na zwiad) i WAREHOUSE_GUARD (ochrona magazynu) to nagrody za reklamę
## w PvP (#636, #638, ADR 0144) bez pól nagrody: nie idą do Targu, tylko do Wyprawy i karty Magazynu (AdNet.Catalog).
## COSMETIC to element wyglądu władcy za złoto (#1069).
enum Kind { RESOURCE, BUNDLE, BUILD, BUILD_PERCENT, BOOST, GENERAL, SCOUT_VOUCHER, WAREHOUSE_GUARD, COSMETIC }


class Offer:
	extends RefCounted
	var id := 0
	var slot := 1
	var name := ""
	var kind: int = Kind.RESOURCE
	## EconomyConfig.Res (tylko Kind.RESOURCE)
	var resource := 0
	var amount := 0
	## Ilości w kolejności EconomyConfig.Res (tylko Kind.BUNDLE)
	var bundle: Array[int] = []
	## Minuty skrócenia budowy (Kind.BUILD) albo najmniejsze skrócenie (Kind.BUILD_PERCENT)
	var build_minutes := 0
	## Procent pozostałego czasu zlecenia w toku (tylko Kind.BUILD_PERCENT)
	var build_percent := 0
	## Długość okna ×2 w minutach (tylko Kind.BOOST); `resource` -1: surowiec wybiera gracz.
	var boost_minutes := 0
	## Generał ze sklepu (tylko Kind.GENERAL): rodzaj (Generals.Kind, SHOP) i cena w złocie z gry.
	var general := -1
	## Cena w złocie z gry: generał ze sklepu i kosmetyka zawsze, oferta wozu kupca (#268) opcjonalnie; 0: bez ceny.
	var price_gold := 0
	## Kosmetyka (tylko Kind.COSMETIC): rodzaj elementu (COSMETIC_*), jego id i czy gracz
	## już go ma (z katalogu, a po zakupie z odpowiedzi serwera).
	var cosmetic_kind := ""
	var cosmetic_item := -1
	var owned := false
	## Oferta wozu kupca (#268) kupiona już w tej wizycie.
	var bought := false
	## Oferta za reklamę (#33): limit doby i licznik dzisiejszych odbiorów, a w Targu opcjonalnie odnowienie
	## (`cooldown_minutes`, ADR 0202). `daily_limit` 0: oferta
	## wozu kupca (ADR 0174), bez limitu doby, raz na wizytę (`bought`).
	var ad := false
	var daily_limit := 0
	var used_today := 0
	## Odnowienie oferty za reklamę w minutach (ADR 0202, np. raz na 7 dni); po nagrodzie `ready_at_ms` mówi, kiedy wróci.
	## 0: bez odnowienia, tylko limit doby.
	var cooldown_minutes := 0
	## Paczka złota za pieniądze (#894): produkt Google Play, cena z Google („12,99 PLN”) i limit na tydzień.
	var product := ""
	var price_text := ""
	var weekly_limit := 0
	var weekly_used := 0
	## Władca za pieniądze (#1217, #1357): id z Rulers.CASTLE_RULERS; `owned` mówi, że gracz już go ma, a `payment_pending`, że
	## serwer czeka na zapłatę z poprzedniego razu. Pusty: paczka złota.
	var ruler := ""
	## Sprzedawany portret Mieszka albo Jana (wariant z PortraitArt.variants); wtedy `owned` dotyczy tego portretu, a
	## `ruler_owned` mówi, że gracz ma już władcę i kupuje sam portret, taniej. Wiking ma zawsze 0 i false.
	var portrait := 0
	var ruler_owned := false
	var payment_pending := false
	## Chwila (ms na zegarze `now_ms` z parse_catalog), od której oferta znowu jest do odbioru; 0: teraz.
	var ready_at_ms := 0
	## Ikona z panelu admina (indeks PixelIcons.SHOP_ICONS, #673); -1: ikona domyślna typu.
	var icon := -1

	## Czy to dekoracja za pieniądze (#1069, ADR 0241): jeden produkt Play na rodzaj, więc rozróżnia je element.
	func is_decoration() -> bool:
		return not product.is_empty() and not cosmetic_kind.is_empty()

	## Klucz zakupu za pieniądze: produkt Play, a przy dekoracji z elementem („deco_flag:7”, BillingNet.decoration_of).
	func pay_key() -> String:
		return "%s:%d" % [product, cosmetic_item] if is_decoration() else product


class Group:
	extends RefCounted
	var id := 0
	var name := ""
	## Ikona grupy z panelu admina (indeks PixelIcons.SHOP_ICONS, #673); -1: bez ikony.
	var icon := -1
	var offers: Array[Offer] = []


## Wizyta wozu kupca (#268): oferty grupy wozu i chwila odjazdu (ms na zegarze `now_ms` z parse_merchant).
class Visit:
	extends RefCounted
	var group: Group
	var leaves_at_ms := 0


## Katalog wozu razem z ofertami za reklamę; bez `p_ads` serwer ich nie podaje (starsza gra, ADR 0174).
static func merchant_request() -> Dictionary:
	return {"p_ads": true}


static func claim_request(offer_id: int) -> Dictionary:
	return {"offer_id": offer_id}


## Grupy z odpowiedzi `shop_catalog` w kolejności serwera (sort_order, id grupy, slot). `now_ms` to bieżący czas
## telefonu: odliczanie dostaje go jako punkt startu. Zły wiersz jest pomijany.
static func parse_catalog(rows: Variant, now_ms: int) -> Array[Group]:
	var out: Array[Group] = []
	if not rows is Array:
		return out
	var by_id: Dictionary[int, Group] = {}
	for raw: Variant in rows as Array:
		if not raw is Dictionary:
			continue
		var r := raw as Dictionary
		var gid := _int(r.get("group_id"), -1)
		var offer := offer_from(r, now_ms)
		if gid <= 0 or offer == null:
			continue
		if not by_id.has(gid):
			if out.size() >= MAX_GROUPS:
				continue
			var g := Group.new()
			g.id = gid
			g.name = local_name(r, "group_name")
			if g.name.is_empty():
				g.name = Lang.t("Oferty")
			g.icon = icon_from(r.get("group_icon"))
			by_id[gid] = g
			out.append(g)
		var group := by_id[gid]
		if group.offers.size() < MAX_OFFERS:
			group.offers.append(offer)
	return out


## Oferta z wiersza katalogu albo null (złe id, typ albo pola typu).
static func offer_from(r: Dictionary, now_ms: int) -> Offer:
	var id := _int(r.get("offer_id"), -1)
	if id <= 0:
		return null
	var o := Offer.new()
	o.id = id
	if not _reward_into(o, r) or (o.kind == Kind.COSMETIC and not cosmetic_into(o, r)):
		return null
	o.slot = clampi(_int(r.get("slot"), 1), 1, MAX_OFFERS)
	o.name = local_name(r, "name")
	if o.name.is_empty():
		o.name = default_name(o)
	var wait := wait_ms(r.get("next_available_at"), r.get("server_now"))
	o.ready_at_ms = now_ms + wait if wait > 0 else 0
	o.icon = icon_from(r.get("icon"))
	if o.kind != Kind.GENERAL:
		o.price_gold = maxi(0, _int(r.get("price_gold"), 0))
	o.bought = r.get("bought") == true
	return o


## Wizyta z odpowiedzi `merchant_catalog` albo null, gdy wozu nie ma (pusta odpowiedź, zły koniec wizyty, brak ofert).
## Jedna grupa wozu, najwyżej MAX_OFFERS ofert w kolejności serwera; odjazd z różnicy `visit_ends_at - server_now`.
static func parse_merchant(rows: Variant, now_ms: int) -> Visit:
	if not rows is Array:
		return null
	var v := Visit.new()
	for raw: Variant in rows as Array:
		if not raw is Dictionary:
			continue
		var r := raw as Dictionary
		var offer := offer_from(r, now_ms)
		if offer == null or _int(r.get("group_id"), -1) <= 0:
			continue
		offer.ad = r.get("ad") == true
		if v.group == null:
			var left := visit_left_ms(r.get("visit_ends_at"), r.get("server_now"))
			if left <= 0:
				return null
			v.leaves_at_ms = now_ms + left
			v.group = Group.new()
			v.group.id = _int(r.get("group_id"), -1)
			v.group.name = local_name(r, "group_name")
			if v.group.name.is_empty():
				v.group.name = Lang.t(MERCHANT_NAME)
			v.group.icon = icon_from(r.get("group_icon"))
		if v.group.offers.size() < MAX_OFFERS:
			v.group.offers.append(offer)
	return v if v.group != null else null


## Czas do odjazdu wozu (ms) z dwóch czasów serwera, najwyżej MAX_VISIT_MS; 0, gdy wizyta minęła albo czasy są złe.
static func visit_left_ms(ends_at: Variant, server_now: Variant) -> int:
	if not ends_at is String or not server_now is String:
		return 0
	var a := iso_ms(ends_at as String)
	var b := iso_ms(server_now as String)
	if a < 0 or b < 0:
		return 0
	return clampi(a - b, 0, MAX_VISIT_MS)


## Indeks ikony sklepu z klucza w katalogu (`icon`, `group_icon`); -1, gdy pole jest puste, nie jest tekstem
## albo klucz jest nieznany (nowszy serwer), więc karta rysuje ikonę domyślną.
static func icon_from(v: Variant) -> int:
	return PixelIcons.shop_icon_index(v as String) if v is String else -1


## Pola nagrody z wiersza katalogu albo odpowiedzi odbioru (typ, surowiec i ilość, pakiet, minuty, procent, okno ×2)
## z dolnymi granicami z migracji. Rodzaje BUILD_PERCENT i BOOST przechodzą tylko z `ad` (oferta za reklamę).
## False: zły typ albo pola.
static func _reward_into(o: Offer, r: Dictionary, ad: bool = false) -> bool:
	o.kind = _int(r.get("kind"), Kind.RESOURCE)
	match o.kind:
		Kind.RESOURCE:
			var res := _int(r.get("resource"), -1)
			var amount := _int(r.get("amount"), 0)
			if res < 0 or res >= EconomyConfig.count() or amount <= 0:
				return false
			o.resource = res
			o.amount = mini(amount, AMOUNT_MAX)
			return true
		Kind.BUNDLE:
			o.bundle = bundle_from(r.get("bundle"))
			return not o.bundle.is_empty()
		Kind.BUILD:
			o.build_minutes = _int(r.get("build_minutes"), 0)
			return o.build_minutes >= BUILD_MIN
		Kind.BUILD_PERCENT:
			o.build_minutes = _int(r.get("build_minutes"), 0)
			o.build_percent = _int(r.get("build_percent"), 0)
			return ad and o.build_minutes >= BUILD_MIN and o.build_percent >= 1 and o.build_percent <= 100
		Kind.BOOST:
			o.boost_minutes = _int(r.get("boost_minutes"), 0)
			o.resource = _int(r.get("resource"), -1)
			return ad and o.boost_minutes >= BOOST_MIN and o.resource >= -1 and o.resource < BOOST_RESOURCES
		Kind.GENERAL:
			o.general = _int(r.get("general"), -1)
			o.price_gold = _int(r.get("price_gold"), 0)
			return not ad and Generals.is_shop(o.general) and o.price_gold >= 1
		Kind.SCOUT_VOUCHER, Kind.WAREHOUSE_GUARD:
			return ad
		Kind.COSMETIC:
			o.price_gold = _int(r.get("price_gold"), 0)
			return not ad and o.price_gold >= 1
	return false


## Element kosmetyki z wiersza katalogu (#1069): znany rodzaj, id 0..COSMETIC_ITEM_MAX, który klient umie narysować,
## i `owned`. Dekoracje władców na jeden zamek przychodzą tylko z nimi (#1212, #1352), więc jako towar odpadają. False: zły albo nieznany
## element (wiersz jest pomijany).
static func cosmetic_into(o: Offer, r: Dictionary) -> bool:
	var kind: Variant = r.get("cosmetic_kind")
	var item := _int(r.get("cosmetic_item"), -1)
	if not kind is String or item < 0 or item > COSMETIC_ITEM_MAX:
		return false
	match kind as String:
		COSMETIC_SET:
			if not PortraitSets.valid(item) or PortraitSets.comes_with_ruler(item):
				return false
		COSMETIC_ORNAMENT:
			if not PortraitOrnaments.valid(item) or PortraitOrnaments.RULER.has(item):
				return false
		_:
			return false
	o.cosmetic_kind = kind as String
	o.cosmetic_item = item
	o.owned = r.get("owned") == true
	return true


## Nazwa elementu kosmetyki jak na ekranie „Wygląd władcy”.
static func cosmetic_name(o: Offer) -> String:
	if o.cosmetic_kind == COSMETIC_FLAG:
		return Lang.t(CastleFlags.name_of(o.cosmetic_item))
	if o.cosmetic_kind == COSMETIC_ORNAMENT:
		return RulerLook.ornament_title(o.cosmetic_item)
	return RulerLook.set_title(o.cosmetic_item)


## Ilości pakietu (4, każda 0..AMOUNT_MAX) albo pusta tablica, gdy pakiet jest zły albo ma mniej niż
## BUNDLE_MIN_PARTS surowców.
static func bundle_from(v: Variant) -> Array[int]:
	var out: Array[int] = []
	if not v is Array or (v as Array).size() != EconomyConfig.count():
		return out
	var parts := 0
	for i in EconomyConfig.count():
		var n := clampi(_int((v as Array)[i], -1), -1, AMOUNT_MAX)
		if n < 0:
			out.clear()
			return out
		if n > 0:
			parts += 1
		out.append(n)
	if parts < BUNDLE_MIN_PARTS:
		out.clear()
	return out


## Nazwa oferty, gdy panel admina jej nie podał (albo została pusta po czyszczeniu).
static func default_name(o: Offer) -> String:
	match o.kind:
		Kind.BUNDLE:
			return Lang.t(BUNDLE_NAME)
		Kind.BUILD:
			return Lang.t(BUILD_NAME)
		Kind.BUILD_PERCENT:
			return Lang.t(BUILD_PERCENT_NAME)
		Kind.BOOST:
			return Lang.t(BOOST_NAME)
		Kind.GENERAL:
			return Generals.full_name(o.general)
		Kind.SCOUT_VOUCHER:
			return Lang.t(SCOUT_VOUCHER_NAME)
		Kind.WAREHOUSE_GUARD:
			return Lang.t(WAREHOUSE_GUARD_NAME)
		Kind.COSMETIC:
			return cosmetic_name(o)
	return Lang.t(EconomyConfig.NAMES[o.resource])


## Zawartość pakietu na karcie („300 Dr 200 Ka 200 Ży”; skróty surowców rysują się jako ikony): jeden wiersz
## najwyżej `max_width` px, najpierw z dokładnymi liczbami, potem z tysiącami jako „2k”, „1,5k”. Gdy i to się nie
## mieści, dwa wiersze ze skrótami (pierwszy najwyżej `first_width` px, rysowany zamiast nazwy oferty).
static func bundle_lines(bundle: Array[int], max_width: int, first_width: int) -> PackedStringArray:
	for compact_numbers: bool in [false, true]:
		var text := " ".join(_bundle_parts(bundle, compact_numbers))
		if PixelFont.text_width(text) <= max_width:
			return PackedStringArray([text])
	var parts := _bundle_parts(bundle, true)
	@warning_ignore("integer_division")
	var half := (parts.size() + 1) / 2
	return PackedStringArray([" ".join(parts.slice(0, half)), " ".join(parts.slice(half))]) \
			if PixelFont.text_width(" ".join(parts.slice(0, half))) <= first_width \
			else PackedStringArray([" ".join(parts.slice(0, half - 1)), " ".join(parts.slice(half - 1))])


static func _bundle_parts(bundle: Array[int], compact_numbers: bool) -> PackedStringArray:
	var parts: PackedStringArray = []
	for i in bundle.size():
		if bundle[i] > 0:
			parts.append("%s %s" % [compact(bundle[i]) if compact_numbers else str(bundle[i]), EconomyConfig.SHORT_NAMES[i]])
	return parts


## Liczba w skrócie: do 999 bez zmian, tysiące jako „2k” albo „1,5k” (setki w dół).
static func compact(n: int) -> String:
	if n < 1000:
		return str(n)
	@warning_ignore("integer_division")
	var thousands := n / 1000
	@warning_ignore("integer_division")
	var hundreds := (n % 1000) / 100
	return "%dk" % thousands if hundreds == 0 else "%d,%dk" % [thousands, hundreds]


## Skrócenie budowy na karcie: „-30 min”, „-1 h 30 min”.
static func build_text(minutes: int) -> String:
	return "-" + countdown(minutes * 60000)


## Skrócenie procentowe na karcie: „-25% min 15 min”.
static func build_percent_text(percent: int, minutes: int) -> String:
	return Lang.t("-%d%% min %s") % [percent, countdown(minutes * 60000)]


## Okno ×2 na karcie: „×2 Dr 1 h”, a bez surowca (wybór gracza) „×2 na 1 h”.
static func boost_text(resource: int, minutes: int) -> String:
	var what := EconomyConfig.SHORT_NAMES[resource] if resource >= 0 and resource < BOOST_RESOURCES else "na"
	return "×2 %s %s" % [what, countdown(minutes * 60000)]


## Nagroda odbioru dla gracza: „+300 Dr +200 Ka”, „-30 min budowy”.
static func reward_text(claim: Dictionary) -> String:
	match int(claim.get("kind", Kind.RESOURCE)):
		Kind.BUNDLE:
			var parts: PackedStringArray = []
			var bundle: Array[int] = claim.get("bundle", [] as Array[int])
			for i in bundle.size():
				if bundle[i] > 0:
					parts.append("+%d %s" % [bundle[i], EconomyConfig.SHORT_NAMES[i]])
			return " ".join(parts)
		Kind.BUILD, Kind.BUILD_PERCENT:
			return build_text(int(claim.get("build_minutes", 0))) + " " + Lang.t("budowy")
		Kind.BOOST:
			return boost_text(clampi(int(claim.get("resource", 0)), 0, BOOST_RESOURCES - 1), int(claim.get("boost_minutes", 0)))
		Kind.GENERAL:
			var kind := int(claim.get("general", -1))
			return Lang.t("Do służby: %s") % Generals.full_name(kind) if Generals.is_shop(kind) else Lang.t("Generał")
		Kind.COSMETIC:
			return Lang.t(COSMETIC_BOUGHT)

	return "+%d %s" % [int(claim.get("amount", 0)), EconomyConfig.SHORT_NAMES[clampi(int(claim.get("resource", 0)), 0, 3)]]


## Czas do końca odnowienia (ms) z dwóch czasów serwera; 0, gdy oferta jest do odbioru albo czasy są złe.
static func wait_ms(next_at: Variant, server_now: Variant) -> int:
	if not next_at is String or not server_now is String:
		return 0
	var a := iso_ms(next_at as String)
	var b := iso_ms(server_now as String)
	if a < 0 or b < 0:
		return 0
	return clampi(a - b, 0, MAX_WAIT_MS)


## Czas ISO 8601 z PostgREST (np. „2026-11-27T13:53:34.123456+00:00” albo z „Z”) w ms od epoki; -1, gdy zły.
static func iso_ms(text: String) -> int:
	if text.length() < 19 or text[10] != "T":
		return -1
	var base := text.substr(0, 19)
	for i in base.length():
		if i in [4, 7]:
			if base[i] != "-":
				return -1
		elif i == 10 or i in [13, 16]:
			continue
		elif not base[i].is_valid_int():
			return -1
	var s := Time.get_unix_time_from_datetime_string(base)
	var ms := s * 1000
	var rest := text.substr(19)
	if rest.begins_with("."):
		var digits := ""
		var i := 1
		while i < rest.length() and rest[i].is_valid_int():
			digits += rest[i]
			i += 1
		ms += int((digits + "000").substr(0, 3))
		rest = rest.substr(i)
	if rest.length() >= 6 and (rest[0] == "+" or rest[0] == "-"):
		var off := (rest.substr(1, 2).to_int() * 60 + rest.substr(4, 2).to_int()) * 60 * 1000
		ms -= off if rest[0] == "+" else -off
	return ms


## Odpowiedź `shop_claim`: {offer_id, kind, resource, amount, bundle, build_minutes, general, price_gold, wait_ms}
## albo pusty słownik, gdy zła. `price_gold` 0: bez ceny (cena oferty wozu kupca #268 jest opcjonalna).
static func parse_claim(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var id := _int(d.get("offer_id"), -1)
	var o := Offer.new()
	if id <= 0 or not _reward_into(o, d):
		return {}
	if o.kind != Kind.GENERAL:
		o.price_gold = maxi(0, _int(d.get("price_gold"), 0))
	return {"offer_id": id, "kind": o.kind, "resource": o.resource, "amount": o.amount, "bundle": o.bundle,
			"build_minutes": o.build_minutes, "general": o.general, "price_gold": o.price_gold,
			"wait_ms": wait_ms(d.get("next_available_at"), d.get("claimed_at"))}


## Tekst błędu odbioru dla gracza.
static func error_text(code: String) -> String:
	return str(Lang.t(str(ERROR_TEXT.get(code, Lang.t("Odbiór nieudany")))))


## Odliczanie odnowienia: „2 h 15 min”, „2 h”, „15 min”, „3 d 4 h”; pełne minuty w górę (59 s to „1 min”).
static func countdown(ms: int) -> String:
	if ms <= 0:
		return ""
	@warning_ignore("integer_division")
	var minutes := (ms + 59999) / 60000
	@warning_ignore("integer_division")
	var hours := minutes / 60
	minutes %= 60
	if hours >= 24:
		@warning_ignore("integer_division")
		var days := hours / 24
		hours %= 24
		return "%d d" % days if hours == 0 else "%d d %d h" % [days, hours]
	if hours == 0:
		return Lang.t("%d min") % minutes
	return "%d h" % hours if minutes == 0 else Lang.t("%d h %d min") % [hours, minutes]


## Nazwa z wiersza katalogu w języku gracza (#451, ADR 0118): po angielsku `<pole>_en`, a gdy jest puste
## (brak tłumaczenia albo starszy serwer), polska. Obie po safe_text; pusty wynik: nazwa domyślna u wołającego.
static func local_name(r: Dictionary, field: String) -> String:
	if Lang.locale == "en":
		var raw: Variant = r.get(field + "_en")
		var en := safe_text(raw as String) if raw is String else ""
		if not en.is_empty():
			return en
	return safe_text(str(r.get(field, "")))


## Nazwa z panelu admina tylko ze znaków fontu (bez znaku ikony), najwyżej NAME_MAX znaków.
static func safe_text(text: String) -> String:
	var out := ""
	for ch in PlayerProfile.clean_name(text):
		var up := ch.to_upper()
		if ch == PixelFont.ICON_MARK or not (ch == " " or PixelFont.GLYPHS.has(up) or PixelFont.ACCENTED.has(up)):
			continue
		out += ch
	return out.substr(0, NAME_MAX).strip_edges()


static func _int(v: Variant, fallback: int) -> int:
	if v is int:
		return v as int
	if v is float and is_finite(v as float):
		return int(v as float)
	return fallback
