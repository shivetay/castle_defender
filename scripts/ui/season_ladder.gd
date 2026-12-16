class_name SeasonLadder
extends RefCounted
## Drabinka nagród lig (ADR 0098) do pokazania w zakładce „Sezon” i na ekranie „Nowy sezon” (#640, ADR 0111).
## Tylko informacja: nagrody liczy i wydaje serwer (`season_perks`, `player_rewards`, poczta). Mnożnik skrzyni,
## liga darmowego generała i miejsca w kolejce pochodzą z ustawień sezonu (SeasonState), reszta z ADR 0098.
@warning_ignore_start("integer_division")

## Nazwy lig jak w trofeach (indeks = liga 0..5).
const NAMES: Array[String] = TrophyNet.LEAGUE_NAMES
## Dopełniacz do zdań „do ligi …” i „Złota od …”.
const NAMES_GEN: Array[String] = ["Drewnianej", "Kamiennej", "Żelaznej", "Stalowej", "Złotej", "Cesarskiej"]
## Wzór herbu ligi (ADR 0098). Stalowa „w kratę” (szachownica), żeby wiersz drabinki z Harcownikiem (ADR 0113)
## zmieścił się bez przycinania.
const CRESTS: Array[String] = ["herb", "herb z pasem", "herb w krzyż", "herb w kratę", "herb z koroną",
	"herb z orłem"]
## Od tej ligi Harcownik (Stalowa, Złota i Cesarska w Sezonie 1, ADR 0113, zmienia ADR 0098).
const VETERAN_LEAGUE := 3
## Od tej ligi tytuł „Złoty” / „Cesarski” (ADR 0108).
const TITLE_LEAGUE := 4
## Mnożnik skrzyni, gdy odpowiedź nie ma `chest_mult` (ADR 0098, procent).
const DEFAULT_CHEST: Array[int] = [100, 120, 140, 160, 180, 200]


## Nazwa ligi `league` (0..5); spoza zakresu pusty napis.
static func league_name(league: int) -> String:
	return Lang.t(NAMES[league]) if league >= 0 and league < NAMES.size() else ""


## Procent skrzyni ligi `league` z ustawień sezonu (albo z ADR 0098).
static func chest_percent(state: SeasonState, league: int) -> int:
	var l := clampi(league, 0, SeasonState.TOP_LEAGUE)
	if state != null and state.chest_mult.size() == SeasonState.LEAGUE_COUNT:
		return state.chest_mult[l]
	return DEFAULT_CHEST[l]


## Mnożnik w zapisie „×1,4” z procentu (140).
static func multiplier_text(percent: int) -> String:
	var p := maxi(0, percent)
	return "×%d,%d" % [p / 100, (p % 100) / 10] if p % 10 == 0 else "×%d,%02d" % [p / 100, p % 100]


## Co liga `league` dokłada do drabinki (bez skrzyni), od najważniejszego.
static func extras(state: SeasonState, league: int) -> PackedStringArray:
	var out := PackedStringArray()
	if league == 0:
		out.append(Lang.t("odznaka"))
	out.append(Lang.t(CRESTS[clampi(league, 0, CRESTS.size() - 1)]))
	if league == 0:
		out.append(Lang.t("trofeum"))
	var general := state.general_league if state != null and state.has_season else 2
	var slot := state.slot_league if state != null and state.has_season else 3
	if league == general:
		out.append(Lang.t("darmowy generał"))
	if league == slot:
		out.append(Lang.t("+1 kolejka"))
	if league >= VETERAN_LEAGUE:
		out.append(Lang.t("Harcownik"))
	if league >= TITLE_LEAGUE:
		out.append(Lang.t("tytuł"))
	return out


## Wiersz drabinki w zakładce „Sezon”: skrzynia i to, co liga dokłada.
static func row_text(state: SeasonState, league: int) -> String:
	var parts := PackedStringArray([Lang.t("skrzynia %s") % multiplier_text(chest_percent(state, league))])
	parts.append_array(extras(state, league))
	return ", ".join(parts)


## Próg Elo ligi `league` z ustawień sezonu (Drewniana: 0); -1 bez sezonu.
static func threshold(state: SeasonState, league: int) -> int:
	if state == null or not state.has_season or league <= 0:
		return 0 if league == 0 else -1
	return state.league_min[mini(league, state.league_min.size()) - 1]


## Nagrody za ligę `league` z poprzedniego sezonu na ekranie „Nowy sezon” (sumują się z niższymi, ADR 0098),
## w kolejności drabinki. Mnożnik skrzyni z uprawnień, gdy serwer już je zapisał.
static func earned(state: SeasonState, league: int) -> PackedStringArray:
	var percent := state.perk_chest_mult if state != null and state.has_perks else chest_percent(state, league)
	var out := PackedStringArray([Lang.t("Skrzynia sezonu %s w poczcie") % multiplier_text(percent)])
	out.append(Lang.t("Odznaka i %s ligi %s") % [Lang.t(CRESTS[clampi(league, 0, CRESTS.size() - 1)]), Lang.t(NAMES_GEN[league])])
	out.append(Lang.t("Trofeum sezonu na zamek"))
	var general := state.general_league if state != null and state.has_season else 2
	var slot := state.slot_league if state != null and state.has_season else 3
	if league >= general:
		out.append(Lang.t("Darmowy generał ze sklepu"))
	if league >= slot:
		var days := state.slot_days if state != null and state.has_season else 14
		out.append(Lang.t("+1 miejsce w kolejce na %d dni") % days)
	if league >= TITLE_LEAGUE:
		out.append(Lang.t("Harcownik i tytuł %s") % (Lang.t("Cesarski") if league >= SeasonState.TOP_LEAGUE else Lang.t("Złoty")))
	elif league >= VETERAN_LEAGUE:
		out.append(Lang.t("Harcownik w Kwaterze weteranów"))
	return out
