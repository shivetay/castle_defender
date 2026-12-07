class_name TrophyNet
extends RefCounted
## Kolekcja trofeów sezonu gracza (#822, ADR 0109): wiersze `kind = trophy` z `public.player_rewards`. Przyznaje je
## serwer przy rozliczeniu sezonu, RLS daje graczowi tylko jego wiersze. Gra pobiera listę po połączeniu i co
## REFRESH_S (SupabaseClient), trzyma ją tylko w pamięci (bez kopii w pliku) i pokazuje w zakładce Trofea panelu
## budowy. Wiersze przechodzą przez parse() z granicami jak na serwerze (sezon ≥ 1, liga 0..5).

const LIST_PATH := "/rest/v1/player_rewards?select=season,league&kind=eq.trophy&order=season.desc&limit=50"
## Najwięcej trofeów na liście (najnowsze), jak `limit` w LIST_PATH.
const LIST_MAX := 50
## Ponowne pobranie online co 15 minut, jak wieści.
const REFRESH_S := 900
## Nazwy lig (indeks = liga, jak Palette.LEAGUES i `season_results.league`).
const LEAGUE_NAMES: Array[String] = ["Drewniana", "Kamienna", "Żelazna", "Stalowa", "Złota", "Cesarska"]


## Trofea (sezon, liga) z wierszy serwera, najnowszy sezon pierwszy, najwyżej LIST_MAX. Zły wiersz (nie słownik,
## sezon < 1, liga spoza 0..5, powtórzony sezon) jest pomijany.
static func parse(rows: Variant) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not rows is Array:
		return out
	var seen: Dictionary[int, bool] = {}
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
		if s < 1 or l < 0 or l >= LEAGUE_NAMES.size() or seen.has(s) or float(s) != float(season):
			continue
		seen[s] = true
		out.append(Vector2i(s, l))
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x > b.x)
	if out.size() > LIST_MAX:
		out.resize(LIST_MAX)
	return out


## Nazwa ligi `league` (pusta poza 0..5).
static func league_name(league: int) -> String:
	return LEAGUE_NAMES[league] if league >= 0 and league < LEAGUE_NAMES.size() else ""
