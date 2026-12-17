class_name RankingBoard
extends RefCounted
## Ranking PvP (#27) i PvE (#242): kontrakt Edge Function `ranking` i wiersze tabeli. Punkty liczy
## wyłącznie serwer: PvP to Elo po każdej bitwie PvP (migracja `*_pvp_ranking.sql`), osobno za atak
## i za obronę, a PvE to punkty za wygrane z zamkami-botami (migracja `*_pve_ranking.sql`). Każda tabela
## jest jednej epoki, wybranej zakładką (ADR 0177), i ma graczy, którzy są w niej teraz. Serwer zwraca 20
## najlepszych i w epoce gracza jego własny wiersz, gdy jest niżej.
## Wiersze opisują innych graczy, więc są niezaufane: nazwy przechodzą przez te same reguły co
## w onboardingu (TargetSearch.safe_name), liczby są przycinane, a nieznany władca daje domyślny portret.

const PATH := "/functions/v1/ranking"
## HALL to Sala chwały (#877): ta sama Edge Function, ale odpowiedź czyta HallOfFame.
enum Kind { ATTACK, DEFENSE, PVE, HALL }
## Rodzaj rankingu w żądaniu i odpowiedzi, w kolejności Kind.
const KIND_KEYS: Array[String] = ["attack", "defense", "pve", HallOfFame.KIND_KEY]
## Tyle najlepszych pokazuje tabela (RANKING_TOP w migracji), plus własny wiersz.
const TOP := 20
const MAX_ROWS := TOP + 1
const MAX_POINTS := 99999
const MAX_PLACE := 99999


## Jeden wiersz tabeli.
class Row:
	extends RefCounted
	## Miejsce od 1; remis daje to samo miejsce.
	var place := 0
	var player_name := ""
	var castle_name := ""
	var ruler := Rulers.DEFAULT
	var points := 0
	## Wiersz gracza, który ogląda tabelę.
	var is_me := false
	## Liga bieżąca w trwającym sezonie (#640, 0 Drewniana..5 Cesarska); -1 poza sezonem i w PvE.
	var league := -1
	## Nagrody na pokaz przy nicku (#832, ADR 0108).
	var showcase := Showcase.new()


## Żądanie tabeli rodzaju `kind` epoki `age` (0 = epoka I); Sala chwały jest wspólna, więc bez epoki.
static func request(kind: int, age: int) -> Dictionary:
	var body := {"kind": KIND_KEYS[clampi(kind, 0, KIND_KEYS.size() - 1)]}
	if kind != Kind.HALL:
		body["age"] = clampi(age, 0, Ages.COUNT - 1)
	return body


## Wiersz z odpowiedzi albo null, gdy się nie nadaje (złe miejsce albo nazwa zamku).
static func row_from(raw: Dictionary) -> Row:
	var place: Variant = raw.get("place")
	if not _is_number(place) or int(place) < 1:
		return null
	var castle := TargetSearch.safe_name(str(raw.get("castle_name", "")), PlayerProfile.CASTLE_MAX)
	if castle.is_empty():
		return null
	var r := Row.new()
	r.place = mini(int(place), MAX_PLACE)
	var name := TargetSearch.safe_name(str(raw.get("nickname", "")), PlayerProfile.NAME_MAX)
	r.player_name = name if not name.is_empty() else Lang.t("Gracz")
	r.castle_name = castle
	var ruler := str(raw.get("ruler", ""))
	r.ruler = ruler if Rulers.is_known(ruler) else Rulers.DEFAULT
	var points: Variant = raw.get("points")
	r.points = clampi(int(points) if _is_number(points) else 0, 0, MAX_POINTS)
	r.is_me = raw.get("is_me") == true
	var lg: Variant = raw.get("league")
	if _is_number(lg) and int(lg) >= 0 and int(lg) <= SeasonState.TOP_LEAGUE:
		r.league = int(lg)
	r.showcase = Showcase.parse(raw.get("showcase"))
	return r


## Wiersze odpowiedzi `ranking` dla rodzaju `kind` i epoki `age`; odpowiedź na inną tabelę daje pustą listę.
## Najwyżej MAX_ROWS wierszy, miejsca nie maleją, a „to Ty” jest najwyżej raz.
static func parse_response(data: Variant, kind: int, age: int) -> Array[Row]:
	var out: Array[Row] = []
	if not data is Dictionary:
		return out
	var d := data as Dictionary
	if str(d.get("kind", "")) != KIND_KEYS[clampi(kind, 0, KIND_KEYS.size() - 1)]:
		return out
	var got_age: Variant = d.get("age")
	if not _is_number(got_age) or int(got_age) != age:
		return out
	var rows: Variant = d.get("rows", [])
	if not rows is Array:
		return out
	var me_seen := false
	for raw: Variant in rows as Array:
		if out.size() >= MAX_ROWS:
			break
		if not raw is Dictionary:
			continue
		var r := row_from(raw as Dictionary)
		if r == null or (not out.is_empty() and r.place < out[-1].place):
			continue
		if r.is_me:
			if me_seen:
				r.is_me = false
			me_seen = true
		out.append(r)
	return out


## Własny wiersz albo null (gracz nie ma jeszcze bitew w tej roli albo wygranej z botem).
static func my_row(rows: Array[Row]) -> Row:
	for r in rows:
		if r.is_me:
			return r
	return null


## Komunikat pod tabelą epoki `age`: miejsce gracza albo zachęta do pierwszej bitwy, a w cudzej epoce przypomnienie,
## w której jest jego zamek (`player_age`).
static func summary(rows: Array[Row], kind: int, age: int, player_age: int) -> String:
	var me := my_row(rows)
	if me != null:
		return Lang.t("Twoje miejsce: %d., punkty: %d") % [me.place, me.points]
	if age != player_age:
		return Lang.t("Twój zamek jest w epoce %s") % BotRoster.age_name(player_age)
	if kind == Kind.ATTACK:
		return Lang.t("Zaatakuj gracza, żeby wejść do rankingu")
	if kind == Kind.PVE:
		return Lang.t("Zdobądź zamek-bota, żeby wejść do rankingu")
	return Lang.t("Wejdziesz po pierwszym ataku na Twój zamek")


static func _is_number(v: Variant) -> bool:
	return v is int or v is float
