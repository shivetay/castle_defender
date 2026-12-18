class_name LoginRewardNet
extends RefCounted
## Dar władcy (#49, ADR 0119): nagroda za codzienne logowanie przez 7 dni z kołem jarmarcznym. Kontrakt Edge Function
## `login_reward` (`{"action": "status" | "claim" | "build"}`): dobę, serię i losowanie liczy tylko serwer, telefon
## pokazuje stan z ostatniej odpowiedzi i animuje koło do pola z serwera. Pola koła przychodzą bez wag (gracz nie
## widzi szans). Surowce, złoto i towary dopisuje serwer do zamku (`castle_loot_pending` → `loot_applied`,
## `goods_applied`), a minuty przyspieszenia telefon stosuje od razu z odpowiedzi. Liczby z odpowiedzi są przycinane
## do granic z migracji `*_login_reward.sql`, a nazwy pól z panelu admina przechodzą przez znaki fontu.

const PATH := "/functions/v1/login_reward"
enum Action { NONE, STATUS, CLAIM, BUILD }
const ACTION_NAMES: Array[String] = ["", "status", "claim", "build"]
## Dni serii; po dniu 7 seria zaczyna się od nowa.
const DAYS := 7
## Najwięcej pól koła (granica z migracji).
const MAX_FIELDS := 8
## Odświeżanie stanu przy otwartej grze (nowa doba, przyspieszenie czekające na budowę).
const REFRESH_S := 600
const DAY_S := 24 * 3600
## Granice z migracji: złoto 0..100, surowiec 0..5000 razy numer epoki zamku (do VI), towar 0..100 (amunicja ×5), procent 5..50
## (czekające sumują się do 100).
const GOLD_MAX := 100
const RES_MAX := 5000 * Ages.COUNT
const GOODS_MAX := 100
const AMMO_MAX := GOODS_MAX * 5
const BUILD_MIN := 5
const BUILD_MAX := 50
const PENDING_MAX := 100
## Najdłuższa nazwa pola (paczki) z panelu admina.
const NAME_MAX := 24
## Przyspieszenie skraca najwyżej o tyle minut (ADR 0053: premia budowy do 30 dni).
const BUILD_MINUTES_MAX := 43200

const ERROR_TEXT := {
	"already_claimed": "Dar już odebrany, wróć jutro",
	"no_castle": "Dar czeka na zapis zamku",
	"reward_unavailable": "Dar władcy jest teraz niedostępny",
	"update_required": "Zaktualizuj grę",
	"network": "Dar władcy czeka na gońca",
}


## Pole koła (albo paczka dnia z jednym polem): co daje, bez wagi.
class Field:
	extends RefCounted
	var name := ""
	## Drewno, kamień, żywność (już z mnożnikiem epoki) i złoto (EconomyConfig.Res).
	var amounts: Array[int] = [0, 0, 0, 0]
	## Stałe towary {GoodsConfig.Good: sztuki}.
	var goods := {}
	## Losowy towar do produkcji albo broń: [od, do] sztuk; (0, 0): brak.
	var production := Vector2i.ZERO
	var weapons := Vector2i.ZERO
	## Przyspieszenie budowy w procentach (0: brak).
	var build := 0


## Stan daru z akcji `status`.
class Status:
	extends RefCounted
	## Dzień serii do odbioru albo odebrany dziś (1..7).
	var day := 1
	var claimed := false
	## Seria przerwana: ostatni odbiór przed wczoraj (okno pokazuje to raz).
	var broken := false
	var fields: Array[Field] = []
	## Dzisiejszy wynik, gdy `claimed`.
	var result: Result = null
	## Przyspieszenie czekające na budowę (procent, 0: brak).
	var build_pending := 0
	## Doba serwera (Europe/Warsaw), np. „2026-12-08”: okno otwiera się samo raz na dobę.
	var day_key := ""
	## Sekundy do następnej doby według serwera; -1: brak.
	var next_in_s := -1
	## Chwila odpowiedzi (Time.get_ticks_msec), od której odlicza się `next_in_s`.
	var at_ticks := 0

	func can_claim() -> bool:
		return not claimed

	## Koło (2..8 pól) zamiast paczki dnia.
	func is_wheel() -> bool:
		return fields.size() > 1

	## Ile ms do następnej doby w chwili `ticks` (-1: nie wiadomo).
	func next_ms(ticks: int) -> int:
		if next_in_s < 0:
			return -1
		return maxi(next_in_s * 1000 - maxi(ticks - at_ticks, 0), 0)


## Wynik odbioru: pole, na którym staje koło, i przyznana nagroda.
class Result:
	extends RefCounted
	var day := 1
	var slot := 0
	var amounts: Array[int] = [0, 0, 0, 0]
	var goods := {}
	## Procent przyspieszenia z pola (0: brak) i minuty, o które skróciło budowę w toku od razu.
	var build_percent := 0
	var build_minutes := 0
	## Przyspieszenie czeka na budowę (do 7 dni).
	var build_pending := false


static func request_body(action: int) -> String:
	return JSON.stringify({"action": ACTION_NAMES[clampi(action, Action.STATUS, Action.BUILD)]})


## Stan z odpowiedzi `status` albo null, gdy odpowiedź jest zła. `ticks`: chwila odpowiedzi.
static func parse_status(data: Variant, ticks: int) -> Status:
	if not data is Dictionary:
		return null
	var d := data as Dictionary
	var s := Status.new()
	s.day = _int(d.get("day"), 0)
	if s.day < 1 or s.day > DAYS or not d.get("claimed") is bool or not d.get("broken") is bool:
		return null
	s.claimed = d.get("claimed") as bool
	s.broken = (d.get("broken") as bool) and not s.claimed
	var raw: Variant = d.get("fields")
	if not raw is Array or (raw as Array).is_empty() or (raw as Array).size() > MAX_FIELDS:
		return null
	for v: Variant in raw as Array:
		var f := parse_field(v)
		if f == null:
			return null
		s.fields.append(f)
	if s.claimed:
		s.result = _result_from(d, s.day, s.fields.size())
		if s.result == null:
			return null
		# `build_percent` stanu to przyspieszenie czekające, a procent wyniku jest w polu koła
		s.result.build_percent = s.fields[s.result.slot].build
		s.result.build_pending = s.result.build_percent > 0 and s.result.build_minutes == 0
	s.build_pending = clampi(_int(d.get("build_percent"), 0), 0, PENDING_MAX)
	var key: Variant = d.get("day_key")
	s.day_key = key as String if key is String and (key as String).length() == 10 else ""
	var next: Variant = d.get("next_in_s")
	s.next_in_s = clampi(_int(next, -1), 0, DAY_S) if next != null else -1
	s.at_ticks = ticks
	return s


## Wynik z odpowiedzi `claim` albo null, gdy zła.
static func parse_claim(data: Variant) -> Result:
	if not data is Dictionary:
		return null
	var d := data as Dictionary
	var day := _int(d.get("day"), 0)
	var count := _int(d.get("fields"), 0)
	if day < 1 or day > DAYS or count < 1 or count > MAX_FIELDS:
		return null
	var r := _result_from(d, day, count)
	if r != null:
		r.build_pending = d.get("build_pending") == true
	return r


## Minuty z odpowiedzi `build` (-1: zła).
static func parse_build(data: Variant) -> int:
	if not data is Dictionary:
		return -1
	var minutes := _int((data as Dictionary).get("build_minutes"), -1)
	return minutes if minutes >= 1 and minutes <= BUILD_MINUTES_MAX else -1


static func _result_from(d: Dictionary, day: int, count: int) -> Result:
	var r := Result.new()
	r.day = day
	r.slot = _int(d.get("slot"), -1)
	if r.slot < 0 or r.slot >= count:
		return null
	var reward: Variant = d.get("reward")
	if not reward is Array or (reward as Array).size() != 4:
		return null
	for i in 4:
		var n := _int((reward as Array)[i], -1)
		if n < 0 or n > (GOLD_MAX if i == EconomyConfig.Res.GOLD else RES_MAX):
			return null
		r.amounts[i] = n
	var goods: Variant = d.get("goods")
	if goods != null:
		r.goods = _goods(goods, AMMO_MAX)
		if r.goods.is_empty() and goods is Dictionary and not (goods as Dictionary).is_empty():
			return null
	var pct := _int(d.get("build_percent"), 0)
	r.build_percent = pct if pct >= BUILD_MIN and pct <= BUILD_MAX else 0
	r.build_minutes = clampi(_int(d.get("build_minutes"), 0), 0, BUILD_MINUTES_MAX)
	return r


## Pole z odpowiedzi albo null, gdy złe (klucze spoza migracji pomija, liczby poza granicami odrzuca).
static func parse_field(v: Variant) -> Field:
	if not v is Dictionary:
		return null
	var d := v as Dictionary
	var f := Field.new()
	var key := "name_en" if Lang.locale != "pl" and d.get("name_en") is String else "name"
	f.name = MailNet.safe_text(d.get(key), NAME_MAX)
	var keys: Array[String] = ["wood", "stone", "food", "gold"]
	for i in 4:
		var n := _int(d.get(keys[i]), 0)
		if n < 0 or n > (GOLD_MAX if i == EconomyConfig.Res.GOLD else RES_MAX):
			return null
		f.amounts[i] = n
	if d.has("goods"):
		f.goods = _goods(d.get("goods"), GOODS_MAX)
		if f.goods.is_empty():
			return null
	f.production = _range(d.get("production"))
	f.weapons = _range(d.get("weapons"))
	if f.production.x < 0 or f.weapons.x < 0:
		return null
	if d.has("build"):
		f.build = _int(d.get("build"), 0)
		if f.build < BUILD_MIN or f.build > BUILD_MAX:
			return null
	return f


## Towary {towar: sztuki} z odpowiedzi; pusty słownik, gdy cokolwiek jest złe.
static func _goods(v: Variant, max_n: int) -> Dictionary:
	if not v is Dictionary:
		return {}
	var out := {}
	for k: Variant in v as Dictionary:
		var good := int(str(k)) if str(k).is_valid_int() else -1
		var n := _int((v as Dictionary)[k], -1)
		if good < 0 or good >= GoodsConfig.count() or n < 1 or n > max_n:
			return {}
		out[good] = n
	return out


## Zakres [od, do] sztuk; (0, 0) bez pola, (-1, -1) zły.
static func _range(v: Variant) -> Vector2i:
	if v == null:
		return Vector2i.ZERO
	if not v is Array or (v as Array).size() != 2:
		return Vector2i(-1, -1)
	var a := _int((v as Array)[0], -1)
	var b := _int((v as Array)[1], -1)
	if a < 0 or b < a or b > GOODS_MAX:
		return Vector2i(-1, -1)
	return Vector2i(a, b)


## Rodzaj ikony nagrody (FairWheel.icon_texture): surowiec, towar, losowy towar do produkcji, losowa broń,
## przyspieszenie budowy, paczka kilku surowców.
enum Icon { RES, GOOD, PRODUCTION, WEAPONS, BUILD, PACK }
## Waga wartości przy wyborze ikony pola na kole: sztuka złota, towaru, losowego towaru i broni wobec surowca.
const ICON_WEIGHT := {Icon.RES: 1, Icon.GOOD: 50, Icon.PRODUCTION: 40, Icon.WEAPONS: 50, Icon.PACK: 1}
const GOLD_WEIGHT := 20


## Jedna nagroda z ikoną i krótką liczbą, np. (RES, drewno, „400”), (WEAPONS, 0, „5-15”), (BUILD, 0, „-10%”).
class Item:
	extends RefCounted
	var icon: int = Icon.RES
	var sub := 0
	var text := ""

	func _init(kind: int, index: int, label: String) -> void:
		icon = kind
		sub = index
		text = label


## Nagrody pola po kolei: surowce i złoto, stałe towary, losowy towar, broń, przyspieszenie.
static func field_items(f: Field) -> Array[Item]:
	var out: Array[Item] = []
	for i in 4:
		if f.amounts[i] > 0:
			out.append(Item.new(Icon.RES, i, str(f.amounts[i])))
	for good: int in f.goods:
		out.append(Item.new(Icon.GOOD, good, str(int(f.goods[good]))))
	if f.production.y > 0:
		out.append(Item.new(Icon.PRODUCTION, 0, _span(f.production)))
	if f.weapons.y > 0:
		out.append(Item.new(Icon.WEAPONS, 0, _span(f.weapons)))
	if f.build > 0:
		out.append(Item.new(Icon.BUILD, 0, "-%d%%" % f.build))
	return out


## Ikona pola na kole: przyspieszenie, a poza nim nagroda o największej wartości (paczka, gdy dwa i więcej
## surowców razem są warte najwięcej).
static func main_icon(f: Field) -> Item:
	if f.build > 0:
		return Item.new(Icon.BUILD, 0, "")
	var best := Item.new(Icon.PACK, 0, "")
	var best_value := -1
	var res_count := 0
	var res_sum := 0
	var res_top := 0
	for i in 3:
		if f.amounts[i] > 0:
			res_count += 1
			res_sum += f.amounts[i]
			if f.amounts[i] > f.amounts[res_top] or f.amounts[res_top] == 0:
				res_top = i
	if res_count > 0:
		best = Item.new(Icon.PACK, 0, "") if res_count > 1 else Item.new(Icon.RES, res_top, "")
		best_value = res_sum
	var gold := f.amounts[EconomyConfig.Res.GOLD] * GOLD_WEIGHT
	if gold > best_value:
		best = Item.new(Icon.RES, EconomyConfig.Res.GOLD, "")
		best_value = gold
	for good: int in f.goods:
		if int(f.goods[good]) * int(ICON_WEIGHT[Icon.GOOD]) > best_value:
			best = Item.new(Icon.GOOD, good, "")
			best_value = int(f.goods[good]) * int(ICON_WEIGHT[Icon.GOOD])
	for kind: int in [Icon.PRODUCTION, Icon.WEAPONS]:
		var r: Vector2i = f.production if kind == Icon.PRODUCTION else f.weapons
		if r.y > 0 and (r.x + r.y) / 2 * int(ICON_WEIGHT[kind]) > best_value:
			best = Item.new(kind, 0, "")
			best_value = (r.x + r.y) / 2 * int(ICON_WEIGHT[kind])
	return best


static func _span(r: Vector2i) -> String:
	return str(r.x) if r.x == r.y else "%d-%d" % [r.x, r.y]


## Nagrody z wyniku: surowce, złoto i towary w przyznanych ilościach, przyspieszenie w minutach albo w procentach,
## gdy czeka na budowę.
static func result_items(r: Result) -> Array[Item]:
	var out: Array[Item] = []
	for i in 4:
		if r.amounts[i] > 0:
			out.append(Item.new(Icon.RES, i, str(r.amounts[i])))
	for good: int in r.goods:
		out.append(Item.new(Icon.GOOD, good, str(int(r.goods[good]))))
	if r.build_percent > 0:
		out.append(Item.new(Icon.BUILD, 0, ShopNet.build_text(r.build_minutes) if r.build_minutes > 0
				else "-%d%%" % r.build_percent))
	return out


## Czy nagroda któregoś pola może się nie zmieścić (magazyn albo zbrojownia): okno uprzedza przed odbiorem,
## że nadmiar przepada. Złoto nie ma magazynu; o losowym towarze rozstrzyga serwer, więc liczy się każdy towar
## z puli, który jest pełny.
static func overflow_warning(fields: Array[Field], amounts: Array[int], caps: Array[int], goods: Array[int]) -> bool:
	for f in fields:
		if not MailNet.fits_storage(f.amounts, amounts, caps):
			return true
		for good: int in f.goods:
			if good < goods.size() and goods[good] + int(f.goods[good]) > GoodsConfig.ARMORY_CAPACITY:
				return true
		if f.production.y > 0 or f.weapons.y > 0:
			for n in goods:
				if n >= GoodsConfig.ARMORY_CAPACITY:
					return true
	return false


## Komunikat błędu dla gracza.
static func error_text(code: String) -> String:
	return Lang.t(str(ERROR_TEXT.get(code, Lang.t("Nie udało się odebrać daru")))) as String


static func _int(v: Variant, fallback: int) -> int:
	if v is int:
		return v as int
	if v is float and is_finite(v as float) and (v as float) == floorf(v as float):
		return int(v as float)
	return fallback
