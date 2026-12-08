class_name HallOfFame
extends RefCounted
## Sala chwały (#877, ADR 0100, 0114): odpowiedź Edge Function `ranking` z `{"kind": "hall"}`. Serwer zwraca top 4
## każdego rozliczonego sezonu (wpis 48 h po zamknięciu, już po wykluczeniach) i rodzaj nagrody głównej otwartego
## sezonu (podium pod skrzynią). Wiersze opisują innych graczy, więc są niezaufane: nick przechodzi przez
## TargetSearch.safe_name, liczby mają granice jak na serwerze, a powtórzone miejsce odpada. Nagrodę główną gra
## pokazuje na podium pod skrzynią w zakładce Chwała (RankingPanel). Gra układa z nich listę
## do panelu: nagłówek sezonu, potem miejsca od 1, a miejsce bez wiersza (nikt nie spełnił progu) jest puste.

## Rodzaj w odpowiedzi `ranking` (żądanie: RankingBoard.request(RankingBoard.Kind.HALL)).
const KIND_KEY := "hall"
## Tyle miejsc ma top 4 w Sali (ADR 0100); miejsce bez wpisu pokazuje się jako puste.
const PLACES := 4
## Granice jak w Edge Function: sezon od 1, miejsce 1..100.
const MAX_PLACE := 100
## Najwięcej sezonów na liście (najnowsze).
const MAX_SEASONS := 50
## Nagroda główna na stopniu podium według `top_reward` (`private.top_reward_kinds`); nieznany rodzaj nie ma skrzyni.
const TOP_REWARD_TEXTS := {"ruler": "Władca z draftu"}
const DELETED_NAME := "Gracz usunięty"
## Font nie ma pauzy, więc łączniki.
const EMPTY_NAME := "- nikt nie spełnił progu -"


## Jedna linia listy: nagłówek sezonu (place 0) albo miejsce w top 4.
class Line:
	extends RefCounted
	var season := 0
	## Miejsce od 1; 0 w nagłówku sezonu.
	var place := 0
	var player_name := ""
	## Liga gracza w tym sezonie (0..5); -1 bez gracza i po usunięciu konta.
	var league := -1
	## Konto usunięte: wpis zostaje bez nicku i herbu.
	var deleted := false
	## Nikt nie spełnił progu: miejsce puste.
	var empty := false
	## Wpis gracza, który ogląda Salę.
	var is_me := false


## Sala z jednej odpowiedzi.
class Board:
	extends RefCounted
	## Nagroda główna top 4 otwartego sezonu na podium; pusta, gdy nie trwa sezon albo rodzaj jest nieznany.
	var top_reward_text := ""
	var lines: Array[Line] = []


## Sala z odpowiedzi `ranking`; odpowiedź innego rodzaju albo bez wierszy daje pustą Salę.
## Sezony od najnowszego, w każdym nagłówek i miejsca 1..max(PLACES, najwyższe miejsce z wierszy).
static func parse_response(data: Variant) -> Board:
	var board := Board.new()
	if not data is Dictionary:
		return board
	var d := data as Dictionary
	if str(d.get("kind", "")) != KIND_KEY:
		return board
	board.top_reward_text = str(TOP_REWARD_TEXTS.get(d.get("top_reward"), ""))
	var rows: Variant = d.get("rows", [])
	if not rows is Array:
		return board
	var by_season: Dictionary[int, Dictionary] = {}
	for raw: Variant in rows as Array:
		if not raw is Dictionary:
			continue
		var e := entry_from(raw as Dictionary)
		if e == null or (by_season.has(e.season) and by_season[e.season].has(e.place)):
			continue
		if not by_season.has(e.season):
			if by_season.size() >= MAX_SEASONS:
				continue
			by_season[e.season] = {}
		by_season[e.season][e.place] = e
	var seasons: Array[int] = []
	seasons.assign(by_season.keys())
	seasons.sort()
	seasons.reverse()
	for s in seasons:
		var header := Line.new()
		header.season = s
		board.lines.append(header)
		var places: Array[int] = []
		places.assign(by_season[s].keys())
		var last := maxi(PLACES, places.max() as int)
		for p in range(1, last + 1):
			if by_season[s].has(p):
				board.lines.append(by_season[s][p] as Line)
			else:
				var gap := Line.new()
				gap.season = s
				gap.place = p
				gap.empty = true
				gap.player_name = Lang.t(EMPTY_NAME)
				board.lines.append(gap)
	return board


## Miejsce z wiersza odpowiedzi albo null przy złym sezonie lub miejscu.
static func entry_from(raw: Dictionary) -> Line:
	var season: Variant = raw.get("season")
	var place: Variant = raw.get("place")
	if not _is_whole(season) or not _is_whole(place):
		return null
	if int(season) < 1 or int(place) < 1 or int(place) > MAX_PLACE:
		return null
	var e := Line.new()
	e.season = int(season)
	e.place = int(place)
	e.deleted = raw.get("deleted") == true
	e.is_me = not e.deleted and raw.get("is_me") == true
	if e.deleted:
		e.player_name = Lang.t(DELETED_NAME)
		return e
	var name := TargetSearch.safe_name(str(raw.get("nickname", "")), PlayerProfile.NAME_MAX)
	e.player_name = name if not name.is_empty() else Lang.t("Gracz")
	var lg: Variant = raw.get("league")
	if _is_whole(lg) and int(lg) >= 0 and int(lg) <= SeasonState.TOP_LEAGUE:
		e.league = int(lg)
	return e


## Komunikat pod Salą: ile razy gracz jest w Sali albo jak do niej trafić.
static func summary(board: Board) -> String:
	var mine := 0
	for l in board.lines:
		if l.is_me:
			mine += 1
	if mine > 0:
		return Lang.t("Twoje wpisy w Sali chwały: %d") % mine
	return Lang.t("Top 4 od Złotej trafia tu 48 h po końcu sezonu")


static func _is_whole(v: Variant) -> bool:
	return v is int or (v is float and float(int(v)) == float(v))
