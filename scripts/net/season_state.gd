class_name SeasonState
extends RefCounted
## Liga i sezon w grze (#640): kontrakt Edge Function `season` (`public.season_me`). Ligę, liczniki, wynik
## poprzedniego sezonu i uprawnienia liczy wyłącznie serwer; klient je tylko pokazuje. Odpowiedź jest niezaufana:
## liczby są przycinane, a niepełna część odpowiedzi znika (np. sezon bez progów lig to brak sezonu).
## Czasy są w sekundach Unix z zegara serwera; odliczanie idzie od `now_s` z odpowiedzi plus czas, który upłynął
## na telefonie od jej przyjścia (`server_now`), więc przestawiony zegar telefonu go nie zmienia.

const PATH := "/functions/v1/season"
## Co tyle sekund klient odświeża stan, gdy jest w sieci (ADR 0111: 10 minut).
const REFRESH_S := 600
const LEAGUE_COUNT := 6
const TOP_LEAGUE := LEAGUE_COUNT - 1
## Od godziny przed końcem serwer nie zaczyna ataków na graczy (`attacks_season_closing`).
const CLOSING_S := 3600
const MAX_COUNT := 99999
const MAX_RATING := 99999
## Rozsądna górna granica czasu Unix (rok 2100), żeby nonsens z serwera nie przepełnił odliczania.
const MAX_TIME_S := 4102444800

enum Phase {
	## Żaden sezon się jeszcze nie zaczął i żaden nie jest zaplanowany.
	NONE,
	## Sezon zaplanowany (pierwszy albo po przerwie), jeszcze się nie zaczął.
	PLANNED,
	## Sezon trwa.
	RUNNING,
	## Ostatnia godzina sezonu albo czekanie na rozliczenie: ataki na graczy zablokowane.
	CLOSING,
	## Przerwa między sezonami bez zaplanowanego następnego.
	BREAK,
}

## Zegar serwera w chwili odpowiedzi.
var now_s := 0
## Numer ostatniego rozliczonego sezonu, 0 = żaden.
var last_settled := 0

## Otwarty sezon (trwający albo zaplanowany).
var has_season := false
var number := 0
var starts_at := 0
var ends_at := 0
var running := false
## Progi Elo lig Kamienna..Cesarska (Drewniana poniżej pierwszego), rosnąco.
var league_min := PackedInt32Array()
var min_attacks := 0
var activity_attacks := 0
var activity_days := 1
var week_wins_need := 0
## Procent paczek 2 i 3 skrzyni na nowy sezon dla lig Drewniana..Cesarska; pusta tablica = brak w odpowiedzi.
var chest_mult := PackedInt32Array()
## Najniższa liga z darmowym generałem i z miejscem w kolejce (LEAGUE_COUNT = nikt).
var general_league := LEAGUE_COUNT
var slot_league := LEAGUE_COUNT
var slot_days := 0

## Własny stan w trwającym sezonie.
var has_me := false
var rating := 0
## Liga bieżąca bez spadku za aktywność (0 Drewniana..5 Cesarska).
var league := 0
var attacks := 0
var late_attacks := 0
var week := 0
var week_wins := 0

## Własny wynik z ostatniego rozliczonego sezonu.
var has_prev := false
var prev_season := 0
## Liga po spadku za aktywność.
var prev_league := 0
var prev_eligible := false
var prev_attacks := 0
var prev_demoted := false
## Miejsce w top 4, 0 = poza.
var prev_top_place := 0

## Uprawnienia w otwartym sezonie (`season_perks`).
var has_perks := false
var welcome := false
var perk_league := 0
var perk_chest_mult := 0
var free_general := false
## Koniec miejsca w kolejce za ligę, 0 = brak.
var extra_slot_until := 0

## Numery anulowanych sezonów: gracz ich nie widzi (SeasonNumbers).
var cancelled := PackedInt32Array()

## Czas na telefonie (ms od startu, Time.get_ticks_msec) w chwili przyjęcia odpowiedzi.
var received_ms := 0


static func request() -> Dictionary:
	return {}


## Stan z odpowiedzi `season` albo null, gdy odpowiedź się nie nadaje (brak zegara serwera).
static func parse_response(data: Variant, ticks_ms: int = 0) -> SeasonState:
	if not data is Dictionary:
		return null
	var d := data as Dictionary
	var now := _int(d.get("now"), 1, MAX_TIME_S, -1)
	if now < 0:
		return null
	var s := SeasonState.new()
	s.now_s = now
	s.received_ms = ticks_ms
	s.last_settled = _int(d.get("last_settled"), 0, MAX_COUNT, 0)
	s.cancelled = SeasonNumbers.clean(d.get("cancelled"))
	s._read_season(d.get("season"))
	s._read_me(d.get("me"))
	s._read_prev(d.get("prev"))
	s._read_perks(d.get("perks"))
	return s


func _read_season(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	var r := raw as Dictionary
	var mins := _ints(r.get("league_min"), LEAGUE_COUNT - 1, 0, MAX_RATING)
	var n := _int(r.get("number"), 1, MAX_COUNT, -1)
	var start := _int(r.get("starts_at"), 1, MAX_TIME_S, -1)
	var end := _int(r.get("ends_at"), 1, MAX_TIME_S, -1)
	if mins.is_empty() or n < 0 or start < 0 or end <= start:
		return
	for i in range(1, mins.size()):
		if mins[i] <= mins[i - 1]:
			return
	has_season = true
	number = n
	starts_at = start
	ends_at = end
	running = r.get("running") == true
	league_min = mins
	min_attacks = _int(r.get("min_attacks"), 0, MAX_COUNT, 0)
	activity_attacks = _int(r.get("activity_attacks"), 0, MAX_COUNT, 0)
	activity_days = _int(r.get("activity_days"), 1, 60, 1)
	week_wins_need = _int(r.get("week_wins"), 0, MAX_COUNT, 0)
	chest_mult = _ints(r.get("chest_mult"), LEAGUE_COUNT, 0, 500)
	general_league = _int(r.get("general_league"), 0, LEAGUE_COUNT, LEAGUE_COUNT)
	slot_league = _int(r.get("slot_league"), 0, LEAGUE_COUNT, LEAGUE_COUNT)
	slot_days = _int(r.get("slot_days"), 0, 60, 0)


func _read_me(raw: Variant) -> void:
	if not has_season or not running or not raw is Dictionary:
		return
	var r := raw as Dictionary
	var rt := _int(r.get("rating"), 0, MAX_RATING, -1)
	if rt < 0:
		return
	has_me = true
	rating = rt
	# ligę liczy serwer; bez niej (albo spoza zakresu) liczymy ją z tych samych progów
	league = _int(r.get("league"), 0, TOP_LEAGUE, league_for(league_min, rt))
	attacks = _int(r.get("attacks"), 0, MAX_COUNT, 0)
	late_attacks = _int(r.get("late_attacks"), 0, MAX_COUNT, 0)
	week = _int(r.get("week"), 0, MAX_COUNT, 0)
	week_wins = _int(r.get("week_wins"), 0, MAX_COUNT, 0)


func _read_prev(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	var r := raw as Dictionary
	var season := _int(r.get("season"), 1, MAX_COUNT, -1)
	var lg := _int(r.get("league"), 0, TOP_LEAGUE, -1)
	if season < 0 or lg < 0:
		return
	has_prev = true
	prev_season = season
	prev_league = lg
	prev_eligible = r.get("eligible") == true
	prev_attacks = _int(r.get("attacks"), 0, MAX_COUNT, 0)
	prev_demoted = r.get("demoted") == true
	prev_top_place = _int(r.get("top_place"), 1, 100, 0)


func _read_perks(raw: Variant) -> void:
	if not has_season or not raw is Dictionary:
		return
	var r := raw as Dictionary
	var lg := _int(r.get("league"), 0, TOP_LEAGUE, -1)
	if lg < 0:
		return
	has_perks = true
	welcome = r.get("welcome") == true
	perk_league = 0 if welcome else lg
	perk_chest_mult = _int(r.get("chest_mult"), 0, 500, 0)
	free_general = not welcome and r.get("free_general") == true
	extra_slot_until = 0 if welcome else _int(r.get("extra_slot_until"), 1, MAX_TIME_S, 0)


## Zegar serwera teraz: czas z odpowiedzi plus to, co upłynęło na telefonie od jej przyjścia.
func server_now(ticks_ms: int) -> int:
	return now_s + maxi(0, ticks_ms - received_ms) / 1000


## Faza sezonu w chwili `at_s` (zegar serwera).
func phase(at_s: int) -> int:
	if has_season:
		if running or at_s >= starts_at:
			# po `ends_at` sezon czeka na rozliczenie, a przed startem przetworzonym przez serwer na tick
			if not running and at_s < ends_at:
				return Phase.PLANNED
			return Phase.CLOSING if at_s >= ends_at - CLOSING_S else Phase.RUNNING
		return Phase.PLANNED
	return Phase.BREAK if last_settled > 0 else Phase.NONE


## Sekundy do końca (RUNNING, CLOSING) albo do startu (PLANNED); 0 w pozostałych fazach i po czasie.
func seconds_left(at_s: int) -> int:
	match phase(at_s):
		Phase.RUNNING, Phase.CLOSING:
			return maxi(0, ends_at - at_s)
		Phase.PLANNED:
			return maxi(0, starts_at - at_s)
	return 0


## Liga, której odznakę pokazuje panel władcy w chwili `at_s`; -1 poza trwającym sezonem.
func badge_league(at_s: int) -> int:
	var p := phase(at_s)
	if not has_me or (p != Phase.RUNNING and p != Phase.CLOSING):
		return -1
	return league


## Elo potrzebne do następnej ligi; -1 w Cesarskiej albo bez stanu gracza.
func next_threshold() -> int:
	if not has_me or league >= TOP_LEAGUE:
		return -1
	return league_min[league]


## Liga z Elo według progów (jak `private.season_league`): liczba progów, które Elo osiąga.
static func league_for(mins: PackedInt32Array, elo: int) -> int:
	var n := 0
	for m in mins:
		if elo >= m:
			n += 1
	return mini(n, TOP_LEAGUE)


static func _int(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if v is float and is_equal_approx(v as float, roundf(v as float)):
		v = int(v as float)
	if not v is int or (v as int) < lo or (v as int) > hi:
		return fallback
	return v as int


## Tablica `len` liczb całkowitych z zakresu albo pusta, gdy któraś się nie nadaje.
static func _ints(v: Variant, len: int, lo: int, hi: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not v is Array or (v as Array).size() != len:
		return out
	for x: Variant in v as Array:
		var n := _int(x, lo, hi, -1)
		if n < 0:
			return PackedInt32Array()
		out.append(n)
	return out
