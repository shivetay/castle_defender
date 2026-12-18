class_name CastleDoctrine
extends RefCounted
## Doktryna zamku z technologii S5 Doktryna (#107, ADR 0047). Po zbadaniu S5 zamek ma naraz jedną
## aktywną doktrynę:
## - Rycerska: konnica (klasa FAST) atakującego ×1,20 szybkości i ×1,20 obrażeń, razem z A7 Strzemię;
## - Murów: odcinki linii murów (wał, palisada / mur kurtynowy, pomost strzelecki), baszty i strażnice
##   obrońcy ×1,15 wytrzymałości, razem z Gospodarzem grodu; brama bez premii. Działa w każdej obronie;
## - Kupiecka: +15% łupu z każdego surowca z ataku na gracza (jak Łupieżca, razem z nim) i +10% złota
##   z nagród za zamki-boty i fale PvE.
## Pierwszy wybór jest darmowy. Każda kolejna zmiana kosztuje CHANGE_GOLD złota, a po niej następna jest
## możliwa dopiero po CHANGE_COOLDOWN_H godzinach; pierwszy wybór blokady nie uruchamia.
## To nie jest żadna z `TechTree.DOCTRINES` (technologie z samą premią procentową i poziomami).
##
## Źródłem prawdy jest serwer (migracja `*_castle_doctrine.sql`, wyzwalacz `castles_check_doctrine`):
## przyjmuje doktrynę tylko z zbadanym S5, pobiera opłatę z budżetu złota i pilnuje blokady według
## swojego zegara (`castles.doctrine_changed_at`, `castles.doctrine_paid`). Telefon odejmuje opłatę
## od razu i liczy blokadę od chwili z serwera (CastleSync.doctrine_from_rows), a bez niej od własnego
## szacunku. Liczby pilnuje test `tests/test_castle_doctrine.gd` po znacznikach w migracji.
##
## W zapisie zamku: `doctrine` (numer doktryny, brak pola w starym zapisie to NONE) i `doctrine_at`
## (chwila ostatniej płatnej zmiany w unix s, 0 bez blokady; serwer jej nie czyta).

enum Doctrine { NONE = -1, KNIGHTLY, WALLS, MERCHANT }
## Wynik próby wyboru doktryny.
enum Result { OK, NO_TECH, UNKNOWN, SAME, COOLDOWN, NO_GOLD }

## Technologia, która odblokowuje doktryny.
const TECH := "S5"
const NAMES: Array[String] = ["Rycerska", "Murów", "Kupiecka"]
## Skróty na kafelku S5 w drzewku badań (pełna nazwa nie mieści się na kafelku).
const SHORT_NAMES: Array[String] = ["Ryc", "Mur", "Kup"]
const EFFECTS: Array[String] = [
	"konnica ataku +20% szybkości i obrażeń",
	"wytrzymałość murów, baszt i strażnic +15%",
	"łup PvP +15%, złoto z botów i fal +10%",
]
## Rycerska: szybkość i obrażenia konnicy atakującego w procentach.
const KNIGHTLY_SPEED_PERCENT := 120
const KNIGHTLY_DAMAGE_PERCENT := 120
## Murów: wytrzymałość umocnień obrońcy w procentach.
const WALLS_HP_PERCENT := 115
## Kupiecka: łup z ataku na gracza i złoto z nagród za boty i fale PvE w procentach.
const MERCHANT_LOOT_PERCENT := 115
const MERCHANT_GOLD_PERCENT := 110
## Cena każdej zmiany po pierwszym wyborze (złoto) i blokada po zmianie.
const CHANGE_GOLD := 100
const CHANGE_COOLDOWN_H := 8
const CHANGE_COOLDOWN_S := CHANGE_COOLDOWN_H * 3600

## Aktywna doktryna (Doctrine).
var active: int = Doctrine.NONE
## Chwila ostatniej płatnej zmiany (unix s), od której liczy się blokada; 0: bez blokady.
var changed_s := 0


static func count() -> int:
	return NAMES.size()


static func is_known(d: int) -> bool:
	return d >= 0 and d < count()


static func doctrine_name(d: int) -> String:
	return Lang.t(NAMES[d]) if is_known(d) else ""


static func effect(d: int) -> String:
	return EFFECTS[d] if is_known(d) else ""


## Doktryna z zapisu: znany numer przy zbadanym S5, inaczej NONE (jak `private.castle_doctrine`).
static func from_save(v: Variant, research: Research) -> int:
	if research == null or not research.is_done(TECH):
		return Doctrine.NONE
	var d := Generals._int_of(v, Doctrine.NONE)
	return d if is_known(d) else Doctrine.NONE


## Stan z zapisu zamku (`doctrine`, `doctrine_at`).
static func load_from(save: Dictionary, research: Research) -> CastleDoctrine:
	var out := CastleDoctrine.new()
	out.active = from_save(save.get("doctrine"), research)
	out.changed_s = maxi(0, Generals._int_of(save.get("doctrine_at"), 0))
	return out


## Wpisuje stan do słownika zapisu.
func save_into(d: Dictionary) -> void:
	d["doctrine"] = active
	d["doctrine_at"] = changed_s


## Cena wyboru innej doktryny: pierwszy wybór darmowy, potem CHANGE_GOLD.
func price() -> int:
	return 0 if active == Doctrine.NONE else CHANGE_GOLD


## Ile sekund zostało do końca blokady zmiany w chwili `now_s` (0: zmiana możliwa).
func cooldown_left_s(now_s: int) -> int:
	if changed_s <= 0:
		return 0
	return maxi(0, changed_s + CHANGE_COOLDOWN_S - now_s)


## Czy doktrynę `target` da się teraz wybrać (bez pobierania opłaty).
func check(target: int, research: Research, economy: Economy, now_s: int) -> Result:
	if research == null or not research.is_done(TECH):
		return Result.NO_TECH
	if not is_known(target):
		return Result.UNKNOWN
	if target == active:
		return Result.SAME
	if active == Doctrine.NONE:
		return Result.OK
	if cooldown_left_s(now_s) > 0:
		return Result.COOLDOWN
	if economy == null or economy.amounts[EconomyConfig.Res.GOLD] < CHANGE_GOLD:
		return Result.NO_GOLD
	return Result.OK


## Wybiera doktrynę `target`: pierwszy wybór za darmo i bez blokady, zmiana za CHANGE_GOLD złota
## z blokadą od `now_s`.
func choose(target: int, research: Research, economy: Economy, now_s: int) -> Result:
	var r := check(target, research, economy, now_s)
	if r != Result.OK:
		return r
	if active != Doctrine.NONE:
		var cost: Array[int] = [0, 0, 0, 0]
		cost[EconomyConfig.Res.GOLD] = CHANGE_GOLD
		if not economy.spend(cost):
			return Result.NO_GOLD
		changed_s = now_s
	active = target
	return Result.OK


## Stan zmian z odpowiedzi na zapis zamku (CastleSync.doctrine_from_rows): `paid` płatnych zmian i chwila
## ostatniej zmiany według zegara serwera (unix s, 0 bez niej). Blokadę daje tylko płatna zmiana, jak
## w wyzwalaczu. Bierze późniejszą z chwil serwera i telefonu: odpowiedź na wcześniejszy zapis nie zdejmie
## blokady świeżej zmiany, a telefon nigdy nie pozwoli na zmianę wcześniej niż serwer.
func apply_server(paid: int, at_s: int) -> void:
	if paid > 0 and at_s > 0:
		changed_s = maxi(changed_s, at_s)


## Komunikat po próbie wyboru.
static func message(r: Result, target: int, left_s: int = 0) -> String:
	match r:
		Result.OK:
			return Lang.t("Doktryna %s") % doctrine_name(target)
		Result.NO_TECH:
			return Lang.t("Najpierw zbadaj %s Doktryna") % TECH
		Result.SAME:
			return Lang.t("Ta doktryna już działa")
		Result.COOLDOWN:
			return Lang.t("Zmiana doktryny za %s") % Hud.format_time(left_s * 1000)
		Result.NO_GOLD:
			return Lang.t("Zmiana doktryny kosztuje %d Zł") % CHANGE_GOLD
	return Lang.t("Nieznana doktryna")


# --- Efekty (bitwa, łup, nagrody) ---------------------------------------------------------------

## Czy budynek `kind` dostaje premię doktryny Murów: odcinek linii murów, baszta, dzieło zewnętrzne (#1085)
## albo strażnica.
static func walls_bonus(kind: int) -> bool:
	return BuildingTypes.is_wall_line(kind) or BuildingTypes.is_tower(kind) \
			or BuildingTypes.is_outwork(kind) or kind == BuildingTypes.Kind.WATCHTOWER


## Łup z ataku na gracza z Kupiecką (dzielenie całkowite jak `end_attack`).
static func pvp_loot(amount: int, d: int) -> int:
	if d != Doctrine.MERCHANT:
		return amount
	@warning_ignore("integer_division")
	return amount * MERCHANT_LOOT_PERCENT / 100


## Złoto z nagrody za zamek-bota albo falę PvE z Kupiecką (dzielenie całkowite jak serwer).
static func reward_gold(amount: int, d: int) -> int:
	if d != Doctrine.MERCHANT:
		return amount
	@warning_ignore("integer_division")
	return amount * MERCHANT_GOLD_PERCENT / 100
