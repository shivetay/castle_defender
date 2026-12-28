class_name SeasonText
extends RefCounted
## Teksty zakładki „Sezon”, odznaki ligi i ekranu „Nowy sezon” (#640, ADR 0111) ze stanu z serwera (SeasonState).
## Bez rysowania, żeby testy sprawdzały każdy wariant i jego szerokość w 8 px foncie.
@warning_ignore_start("integer_division")

const LOADING := "Wczytuję sezon"
const OFFLINE := "Wieści o sezonie czekają na gońca"
const FAILED := "Kancelaria milczy, spróbuj później"
const NONE := "Sezony jeszcze się nie zaczęły"
const BREAK := "Przerwa między sezonami"
const CLOSING := "Sezon się zamyka"
const NEW_SEASON_START := "Zaczynam"
const NEW_SEASON_RESET := "Zamek zaczyna od nowa na nowym terenie."


## Czas w zapisie „12 d 4 h”, „3 h 20 min” albo „5 min” (co najmniej 1 min).
static func duration(seconds: int) -> String:
	var s := maxi(0, seconds)
	if s >= 86400:
		return "%d d %d h" % [s / 86400, (s % 86400) / 3600]
	if s >= 3600:
		return Lang.t("%d h %d min") % [s / 3600, (s % 3600) / 60]
	return Lang.t("%d min") % maxi(1, s / 60)


## Wiersz stanu sezonu w chwili `at_s`: odliczanie do końca albo startu, zamykanie, przerwa.
static func status(state: SeasonState, at_s: int) -> String:
	var left := state.seconds_left(at_s)
	match state.phase(at_s):
		SeasonState.Phase.RUNNING:
			return Lang.t("Koniec za %s") % duration(left)
		SeasonState.Phase.CLOSING:
			return Lang.t(CLOSING)
		SeasonState.Phase.PLANNED:
			if left <= 0:
				return Lang.t("Sezon %d zaraz się zacznie") % SeasonNumbers.shown(state.number)
			if state.last_settled > 0:
				return Lang.t("Przerwa. Sezon %d za %s") % [SeasonNumbers.shown(state.number), duration(left)]
			return Lang.t("Sezon %d za %s") % [SeasonNumbers.shown(state.number), duration(left)]
		SeasonState.Phase.BREAK:
			return Lang.t(BREAK)
	return Lang.t(NONE)


## Tytuł panelu: numer sezonu albo samo „Sezon”.
static func title(state: SeasonState, at_s: int) -> String:
	var p := state.phase(at_s) if state != null else SeasonState.Phase.NONE
	if p == SeasonState.Phase.RUNNING or p == SeasonState.Phase.CLOSING:
		return Lang.t("Sezon %d") % SeasonNumbers.shown(state.number)
	return Lang.t("Sezon")


## Liga i Elo gracza: „Liga Stalowa, Elo 1180”.
static func league_line(state: SeasonState) -> String:
	return Lang.t("Liga %s, Elo %d") % [SeasonLadder.league_name(state.league), state.rating]


## Próg następnej ligi: „Złota od 1250 Elo”; w Cesarskiej pusty napis.
static func next_line(state: SeasonState) -> String:
	var t := state.next_threshold()
	if t < 0:
		return ""
	return Lang.t("%s od %d Elo") % [SeasonLadder.league_name(state.league + 1), t]


## Postępy w sezonie: [tekst, czy spełnione]. Minimum udziału, aktywność z ostatnich dni i wygrane tygodnia.
static func progress(state: SeasonState) -> Array:
	return [
		[Lang.t("Ataki do nagród ligi: %d/%d") % [mini(state.attacks, state.min_attacks), state.min_attacks],
			state.attacks >= state.min_attacks],
		[Lang.t("Ataki w ostatnich %d dniach: %d/%d") % [state.activity_days, mini(state.late_attacks, state.activity_attacks),
			state.activity_attacks], state.late_attacks >= state.activity_attacks],
		[Lang.t("Wygrane w tygodniu %d: %d/%d do skrzynki") % [state.week, mini(state.week_wins, state.week_wins_need),
			state.week_wins_need], state.week_wins >= state.week_wins_need],
	]


# --- Ekran „Nowy sezon” ------------------------------------------------------------------------

static func new_season_title(number: int) -> String:
	return Lang.t("Sezon %d") % SeasonNumbers.shown(number)


## Pierwsza linia: powitanie albo wynik poprzedniego sezonu.
static func new_season_header(state: SeasonState, number: int) -> String:
	if state == null or not state.has_prev:
		return Lang.t("Witaj w Sezonie %d") % SeasonNumbers.shown(number)
	if state.prev_top_place > 0:
		return Lang.t("Sezon %d: %d. miejsce, liga %s") % [SeasonNumbers.shown(state.prev_season), state.prev_top_place,
			SeasonLadder.league_name(state.prev_league)]
	return Lang.t("Sezon %d: liga %s") % [SeasonNumbers.shown(state.prev_season), SeasonLadder.league_name(state.prev_league)]


## Linie pod nagłówkiem: co gracz dostaje na nowy sezon.
static func new_season_lines(state: SeasonState, number: int) -> PackedStringArray:
	var out := PackedStringArray()
	if state == null or not state.has_prev or not state.prev_eligible:
		if state != null and state.has_prev:
			out.append(Lang.t("Bez nagród ligi, za mało ataków (%d/%d)") % [state.prev_attacks, state.min_attacks])
		out.append(Lang.t("Skrzynia powitalna czeka w poczcie"))
	else:
		if state.prev_demoted:
			out.append(Lang.t("Za mało ataków na koniec sezonu: liga niżej"))
		out.append_array(SeasonLadder.earned(state, state.prev_league))
	var end := ""
	if state != null and state.has_season and state.number == number:
		end = Lang.t("Sezon %d trwa do %s") % [SeasonNumbers.shown(number), end_date(state.ends_at)]
	if not end.is_empty():
		out.append(end)
	return out


## Data końca sezonu „12.01” (czas UTC z serwera przeliczony na strefę telefonu).
static func end_date(unix_s: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix_s + bias)
	return "%02d.%02d" % [int(d.get("day", 1)), int(d.get("month", 1))]
