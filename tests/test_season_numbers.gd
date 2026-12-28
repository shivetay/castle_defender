extends TestCase
## Numer sezonu dla gracza (LEKCJE, L35): anulowany sezon się nie liczy na żadnym ekranie, a numer z serwera zostaje
## kluczem stanu.

const Main := preload("res://scripts/main.gd")
const PATH := "user://test_season_numbers.json"
const NOW := 1_900_000_000


func _with(cancelled: Array, body: Callable) -> void:
	var before := SeasonNumbers.cancelled
	SeasonNumbers.cancelled = SeasonNumbers.clean(cancelled)
	body.call()
	SeasonNumbers.cancelled = before


func test_shown_skips_cancelled() -> bool:
	_with([], func() -> void: assert_eq(SeasonNumbers.shown(2), 2, "bez anulowanych numer z serwera"))
	_with([1], func() -> void:
		assert_eq(SeasonNumbers.shown(2), 1, "pierwszy prawdziwy sezon")
		assert_eq(SeasonNumbers.shown(3), 2, "następny")
		assert_eq(SeasonNumbers.shown(1), 1, "co najmniej 1"))
	_with([4, 1], func() -> void:
		assert_eq(SeasonNumbers.shown(3), 2, "późniejsze anulowanie nie zmienia wcześniejszych")
		assert_eq(SeasonNumbers.shown(5), 3, "dwa anulowane"))
	return true


func test_clean_drops_nonsense() -> bool:
	assert_eq(SeasonNumbers.clean([3, 1.0, 1, 0, -2, 1.5, "2", null, 1e12]), PackedInt32Array([1, 3]), "tylko numery")
	assert_eq(SeasonNumbers.clean(range(1, 5000)).size(), SeasonNumbers.CANCELLED_MAX, "długa lista ucięta")
	assert_eq(SeasonNumbers.clean({"a": 1}), PackedInt32Array(), "nie lista")
	assert_eq(SeasonNumbers.clean(null), PackedInt32Array(), "stary serwer bez pola")
	return true


func test_cache_survives_restart() -> bool:
	_with([], func() -> void:
		SeasonNumbers.remember(PackedInt32Array([1]), PATH)
		SeasonNumbers.cancelled = PackedInt32Array()
		SeasonNumbers.load_cache(PATH)
		assert_eq(SeasonNumbers.cancelled, PackedInt32Array([1]), "lista z pliku")
		DirAccess.remove_absolute(PATH)
		SeasonNumbers.load_cache(PATH)
		assert_eq(SeasonNumbers.cancelled, PackedInt32Array(), "bez pliku pusta"))
	return true


func test_screens_show_first_real_season() -> bool:
	var state := SeasonState.parse_response({"now": NOW, "last_settled": 2, "cancelled": [1],
		"season": {"number": 3, "starts_at": NOW - 60, "ends_at": NOW + 864000, "running": true,
			"league_min": [900, 1050, 1150, 1250, 1400]},
		"prev": {"season": 2, "league": 4, "eligible": true, "attacks": 12}})
	assert_eq(state.cancelled, PackedInt32Array([1]), "lista w stanie")
	assert_eq(state.number, 3, "stan trzyma numer z serwera")
	_with([1], func() -> void:
		assert_eq(SeasonText.title(state, NOW), "Sezon 2", "zakładka Sezon")
		assert_eq(SeasonText.new_season_title(3), "Sezon 2", "ekran Nowy sezon")
		assert_eq(SeasonText.new_season_header(state, 3), "Sezon 1: liga Złota", "wynik poprzedniego")
		assert_eq(SeasonText.new_season_header(null, 2), "Witaj w Sezonie 1", "powitanie")
		assert_eq(TrophyNet.title(2), "Trofeum Sezonu 1", "trofeum")
		assert_eq(TrophyNet.title(2, 1), "Trofeum zwycięzcy S1", "trofeum zwycięzcy")
		assert_eq(Main.trophy_build_message(2), "Trofeum Sezonu 1: bez kosztu, staje od razu", "budowa trofeum")
		assert_eq(BuildPanel.trophy_label(2), "Sezon 1", "kafelek trofeum")
		var line := HallOfFame.Line.new()
		line.season = 2
		assert_eq((RankingPanel.hall_lines(line, 200)[0] as Array)[1], "Sezon 1", "Sala chwały"))
	return true
