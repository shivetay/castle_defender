class_name TrophyNet
extends RefCounted
## Kolekcja trofeów sezonu gracza (#822, ADR 0109): wiersze `kind = trophy` z `public.player_rewards`, a od #877
## (ADR 0114) także trofea zwycięzcy `kind = top_trophy` z miejscem w top 4 sezonu. Przyznaje je
## serwer przy rozliczeniu sezonu, RLS daje graczowi tylko jego wiersze. Gra pobiera listę po połączeniu i co
## REFRESH_S (SupabaseClient), trzyma ją tylko w pamięci (bez kopii w pliku) i pokazuje w zakładce Trofea panelu
## budowy. Wiersze przechodzą przez parse() z granicami jak na serwerze (sezon ≥ 1, liga 0..5, miejsce 1..100).

const LIST_PATH := "/rest/v1/player_rewards?select=kind,season,league,place&kind=in.(trophy,top_trophy)" \
		+ "&order=season.desc&limit=50"
## Rodzaj trofeum zwycięzcy w `player_rewards.kind` (ADR 0114).
const TOP_KIND := "top_trophy"
## Najwyższe miejsce trofeum zwycięzcy (jak `json_int(e -> 9, 1, 100)` w `check_castle_trophies`).
const MAX_PLACE := 100
## Najwięcej trofeów na liście (najnowsze), jak `limit` w LIST_PATH.
const LIST_MAX := 50
## Ponowne pobranie online co 15 minut, jak wieści.
const REFRESH_S := 900
## Nazwy lig (indeks = liga, jak Palette.LEAGUES i `season_results.league`).
const LEAGUE_NAMES: Array[String] = ["Drewniana", "Kamienna", "Żelazna", "Stalowa", "Złota", "Cesarska"]


## Trofea (sezon, liga, miejsce) z wierszy serwera: miejsce 0 to trofeum ligowe, 1..100 trofeum zwycięzcy. Najnowszy
## sezon pierwszy, w sezonie trofeum zwycięzcy przed ligowym, najwyżej LIST_MAX. Zły wiersz (nie słownik, sezon < 1,
## liga spoza 0..5, trofeum zwycięzcy bez miejsca, drugie trofeum tego samego rodzaju w sezonie) jest pomijany.
static func parse(rows: Variant) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if not rows is Array:
		return out
	var seen: Dictionary[Vector2i, bool] = {}
	for row: Variant in rows as Array:
		if not row is Dictionary:
			continue
		var d := row as Dictionary
		var season: Variant = d.get("season")
		var league: Variant = d.get("league")
		if not (season is float or season is int) or not (league is float or league is int):
			continue
		var s := int(season)
		var l := int(league)
		var p := 0
		if d.get("kind") == TOP_KIND:
			var place: Variant = d.get("place")
			if not (place is float or place is int) or float(int(place)) != float(place):
				continue
			p = int(place)
			if p < 1 or p > MAX_PLACE:
				continue
		var key := Vector2i(s, 1 if p > 0 else 0)
		if s < 1 or l < 0 or l >= LEAGUE_NAMES.size() or seen.has(key) or float(s) != float(season):
			continue
		seen[key] = true
		out.append(Vector3i(s, l, p))
	out.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.x > b.x or (a.x == b.x and a.z > b.z))
	if out.size() > LIST_MAX:
		out.resize(LIST_MAX)
	return out


## Nazwa trofeum Sezonu `season` (karta i szczegóły w panelu budowy, #822); `place` > 0: trofeum zwycięzcy (#877).
static func title(season: int, place: int = 0) -> String:
	return (Lang.t("Trofeum zwycięzcy S%d") if place > 0 else Lang.t("Trofeum Sezonu %d")) \
			% SeasonNumbers.shown(season)


## Napis miejsca trofeum zwycięzcy, np. „2. miejsce” (pusty dla trofeum ligowego).
static func place_name(place: int) -> String:
	return Lang.t("%d. miejsce") % place if place > 0 else ""


## Nazwa ligi `league` (pusta poza 0..5).
static func league_name(league: int) -> String:
	return LEAGUE_NAMES[league] if league >= 0 and league < LEAGUE_NAMES.size() else ""
