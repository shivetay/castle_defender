class_name TreasuryNet
extends RefCounted
## Skarbiec (#832): kolekcja nagród sezonowych gracza i jego wybór, którą pokazuje innym (Edge Function `showcase`).
## Akcja `state` daje herby, odznaki (ligi, „Pionier”, top 10 PvE), tytuł, który obowiązuje, jednostki dziedzictwa,
## zestawy portretu i ozdoby pod portretem (#60), wybory i pokaz; `pick` zmienia jeden wybór i odpowiada nowym stanem. Serwer odrzuca nagrodę spoza kolekcji.
## Trofea i władców gra ma z innych źródeł (TrophyNet, RulerNet). Ostatni stan i ostatni obejrzany sezon leżą
## w CACHE_PATH, żeby kolekcja była widoczna offline (ADR 0108: prawdą jest serwer). Odpowiedź przechodzi przez
## parse_state() z granicami jak w funkcji.

const PATH := "/functions/v1/showcase"
const CACHE_PATH := "user://treasury.json"
const VERSION := 1
## Co ile klient odświeża stan Skarbca (liga proporca na Dworze, ADR 0157).
const REFRESH_S := 900

## Miejsca wyboru (`slot` w żądaniu `pick`).
const SLOT_CREST := "crest"
const SLOT_BADGE := "badge"
const SLOT_TITLE := "title"
const SLOT_PENNANT := "pennant"
const SLOT_PORTRAIT := "portrait"
const SLOT_ORNAMENT := "ornament"
## Tytuł gracza (#1292, ADR 0208); `title` to dalej ukrycie tytułu ligi.
const SLOT_PLAYER_TITLE := "player_title"
## Portret Mieszka I i Jana III (#1352, ADR 0238).
const SLOT_RULER_PORTRAIT := "ruler_portrait"
## Flaga zamku (#1069, ADR 0241).
const SLOT_CASTLE_FLAG := "castle_flag"

## Rodzaje odznak (indeks = Badge.kind): odznaka ligi, „Pionier”, top 10 PvE epoki.
enum BadgeKind { LEAGUE, PIONEER, PVE_TOP10 }
const BADGE_KINDS: Array[String] = ["league_badge", "pioneer", "pve_top10"]

## Granice jak w funkcji `showcase`.
const SEASON_MAX := 100000
const AGE_MAX := Ages.COUNT - 1
const LIST_MAX := 256
const UNIT_MAX := 255


## Odznaka w kolekcji: rodzaj (BadgeKind), sezon i liga (odznaka ligi) albo epoka (top 10 PvE).
class Badge:
	extends RefCounted
	var kind := BadgeKind.LEAGUE
	var season := 0
	var league := -1
	var age := -1

	func _init(k: int, s: int, l: int = -1, a: int = -1) -> void:
		kind = k
		season = s
		league = l
		age = a


class State:
	extends RefCounted
	## Herby: (sezon, liga), od najnowszego.
	var crests: Array[Vector2i] = []
	var badges: Array[Badge] = []
	## Tytuł, który obowiązuje (sezon, liga); x = 0: brak.
	var title := Vector2i.ZERO
	## Jednostki dziedzictwa: (sezon, jednostka, liga), od najnowszego.
	var legacy: Array[Vector3i] = []
	## Wybory: sezon herbu (0 = domyślny), odznaka (rodzaj -1 = domyślna) i ukrycie tytułu.
	var crest_pick := 0
	var badge_pick_kind := -1
	var badge_pick_season := 0
	var title_hidden := false
	## Wybrany wariant proporca: jednostka → sezon.
	var legacy_picks: Dictionary[int, int] = {}
	## Zestawy portretu w kolekcji (#60, ADR 0157): id rosnąco, bez powtórzeń.
	var portrait_sets: Array[int] = []
	## Wybrany zestaw portretu (-1: domyślny) i świadomy wygląd bez zestawu.
	var portrait_pick := -1
	var portrait_hidden := false
	## Ozdoby pod portretem w kolekcji (#60, ADR 0158): id rosnąco, bez powtórzeń.
	var portrait_ornaments: Array[int] = []
	## Wybrana ozdoba (-1: bez ozdoby; ozdoba nie ma domyślnej).
	var ornament_pick := -1
	## Tytuły gracza w kolekcji (#1292, ADR 0208): id rosnąco, bez powtórzeń.
	var player_titles: Array[int] = []
	## Wybrany tytuł gracza (-1: bez tytułu; tytuł nie ma domyślnego).
	var player_title_pick := -1
	## Posiadane portrety władców (#1352, Rulers.portrait_item); który z nich widać, mówi `showcase`.
	var ruler_portraits: Array[int] = []
	## Flagi zamku w kolekcji (#1069, ADR 0241): id rosnąco, bez powtórzeń.
	var castle_flags: Array[int] = []
	## Wybrana flaga (-1: bez flagi; flaga nie ma domyślnej).
	var castle_flag_pick := -1
	## Pokaz, który widzą inni (klucze jak w `_shared/showcase.ts`).
	var showcase: Dictionary = {}
	## `showcase` jak u rywali: który portret władcy widać (#1352).
	var shown := Showcase.new()

	## Herb na pokazie: indeks w `crests` (wybrany, inaczej najnowszy); -1 bez herbów.
	func shown_crest() -> int:
		for i in crests.size():
			if crests[i].x == crest_pick:
				return i
		return 0 if not crests.is_empty() else -1

	## Odznaka na pokazie: indeks w `badges` (wybrana, inaczej najnowsza odznaka ligi); -1 bez odznaki.
	func shown_badge() -> int:
		for i in badges.size():
			if badges[i].kind == badge_pick_kind and badges[i].season == badge_pick_season:
				return i
		for i in badges.size():
			if badges[i].kind == BadgeKind.LEAGUE:
				return i
		return -1

	## Wariant proporca jednostki na pokazie: indeks w `legacy` (wybrany, inaczej najwyższa liga); -1 bez jednostki.
	func shown_legacy(unit: int) -> int:
		var best := -1
		for i in legacy.size():
			var v := legacy[i]
			if v.y != unit:
				continue
			if legacy_picks.get(unit, 0) == v.x:
				return i
			if best < 0 or v.z > legacy[best].z:
				best = i
		return best

	## Zestaw portretu na pokazie, jak w `private.player_showcase`: bez zestawu, gdy ukryty; wybrany, gdy jest
	## w kolekcji; inaczej najwyższy ligowy (0..PortraitSets.COUNT-1); -1: bez zestawu.
	func shown_portrait() -> int:
		if portrait_hidden:
			return -1
		if portrait_pick >= 0 and portrait_sets.has(portrait_pick):
			return portrait_pick
		var best := -1
		for s in portrait_sets:
			if s < PortraitSets.COUNT:
				best = maxi(best, s)
		return best

	## Portret władcy `ruler`, który widzą rywale (#1352); 0: pierwszy.
	func variant(ruler: String) -> int:
		return shown.variant(ruler)


	## Ozdoba pod portretem na pokazie, jak w `private.player_showcase`: wybrana, gdy jest w kolekcji; -1: bez.
	func shown_ornament() -> int:
		return ornament_pick if ornament_pick >= 0 and portrait_ornaments.has(ornament_pick) else -1

	## Tytuł gracza na pokazie, jak w `private.player_showcase`: wybrany, gdy jest w kolekcji; -1: bez.
	func shown_player_title() -> int:
		return player_title_pick if player_title_pick >= 0 and player_titles.has(player_title_pick) else -1

	## Flaga zamku na pokazie, jak w `private.player_showcase`: wybrana, gdy jest w kolekcji; -1: bez.
	func shown_castle_flag() -> int:
		return castle_flag_pick if castle_flag_pick >= 0 and castle_flags.has(castle_flag_pick) else -1

	## Czy gracz ma coś do wyboru na ekranie „Wygląd władcy” (ADR 0158): zestaw albo ozdobę, którą klient umie
	## narysować. Flaga zamku się nie liczy: krok „Wygląd” w onboardingu i na ekranie „Nowy sezon” pokazuje tylko
	## zestawy i ozdoby (RulerLook), więc z samą flagą byłby pusty. Flagę wybiera się w zakładce „Flaga”.
	func has_look() -> bool:
		for s in portrait_sets:
			if PortraitSets.valid(s):
				return true
		for o in portrait_ornaments:
			if PortraitOrnaments.valid(o):
				return true
		return false

	## Najnowszy sezon w kolekcji (0: pusta); do kropki nowej nagrody przy Skarbcu.
	func newest_season() -> int:
		var s := title.x
		for c in crests:
			s = maxi(s, c.x)
		for b in badges:
			s = maxi(s, b.season)
		for v in legacy:
			s = maxi(s, v.x)
		return s


static func state_request() -> Dictionary:
	return {"action": "state"}


## Herb z sezonu `season` (0: domyślny).
static func crest_request(season: int) -> Dictionary:
	var out := {"action": "pick", "slot": SLOT_CREST}
	if season > 0:
		out["season"] = season
	return out


## Odznaka rodzaju `kind` (BadgeKind) z sezonu `season`; `kind` -1: domyślna.
static func badge_request(kind: int, season: int) -> Dictionary:
	var out := {"action": "pick", "slot": SLOT_BADGE}
	if kind >= 0 and kind < BADGE_KINDS.size() and season > 0:
		out["kind"] = BADGE_KINDS[kind]
		out["season"] = season
	return out


static func title_request(hidden: bool) -> Dictionary:
	return {"action": "pick", "slot": SLOT_TITLE, "hidden": hidden}


## Wariant proporca jednostki dziedzictwa z sezonu `season`.
static func pennant_request(season: int) -> Dictionary:
	return {"action": "pick", "slot": SLOT_PENNANT, "season": season}


## Zestaw portretu `set_id`; -1: wygląd bez zestawu.
static func portrait_request(set_id: int) -> Dictionary:
	if set_id < 0:
		return {"action": "pick", "slot": SLOT_PORTRAIT, "hidden": true}
	return {"action": "pick", "slot": SLOT_PORTRAIT, "set": set_id}


## Ozdoba pod portretem `ornament`; -1: bez ozdoby.
static func ornament_request(ornament: int) -> Dictionary:
	if ornament < 0:
		return {"action": "pick", "slot": SLOT_ORNAMENT, "hidden": true}
	return {"action": "pick", "slot": SLOT_ORNAMENT, "ornament": ornament}


## Tytuł gracza `id` (#1292); -1 i id spoza katalogu (PlayerTitles.valid): bez tytułu.
static func player_title_request(id: int) -> Dictionary:
	if not PlayerTitles.valid(id):
		return {"action": "pick", "slot": SLOT_PLAYER_TITLE, "hidden": true}
	return {"action": "pick", "slot": SLOT_PLAYER_TITLE, "title": id}


## Portret `variant` władcy `ruler` (PortraitArt.variants).
static func ruler_portrait_request(ruler: String, variant: int) -> Dictionary:
	return {"action": "pick", "slot": SLOT_RULER_PORTRAIT, "portrait": Rulers.portrait_item(ruler, variant)}


## Flaga zamku `id` (#1069); -1 i id, którego klient nie zna: bez flagi.
static func castle_flag_request(id: int) -> Dictionary:
	if not CastleFlags.valid(id):
		return {"action": "pick", "slot": SLOT_CASTLE_FLAG, "hidden": true}
	return {"action": "pick", "slot": SLOT_CASTLE_FLAG, "flag": id}


static func _int(v: Variant, lo: int, hi: int) -> int:
	if not (v is int or v is float):
		return lo - 1
	var f := float(v)
	if not is_finite(f) or f != floorf(f) or f < lo or f > hi:
		return lo - 1
	return int(f)


static func _list(v: Variant) -> Array:
	if not v is Array:
		return []
	var a := v as Array
	return a.slice(0, LIST_MAX)


## Stan z odpowiedzi funkcji (albo z pliku); null, gdy to nie słownik. Zły wpis odpada, reszta zostaje.
static func parse_state(data: Variant) -> State:
	if not data is Dictionary:
		return null
	var d := data as Dictionary
	var s := State.new()
	for c: Variant in _list(d.get("crests")):
		if c is Array and (c as Array).size() == 2:
			var season := _int((c as Array)[0], 1, SEASON_MAX)
			var league := _int((c as Array)[1], 0, 5)
			if season >= 1 and league >= 0:
				s.crests.append(Vector2i(season, league))
	for item: Variant in _list(d.get("badges")):
		if not item is Dictionary:
			continue
		var b := item as Dictionary
		var kind := BADGE_KINDS.find(str(b.get("kind", "")))
		var season := _int(b.get("season"), 1, SEASON_MAX)
		if kind < 0 or season < 1:
			continue
		if kind == BadgeKind.LEAGUE:
			var league := _int(b.get("league"), 0, 5)
			if league >= 0:
				s.badges.append(Badge.new(kind, season, league))
		elif kind == BadgeKind.PVE_TOP10:
			var age := _int(b.get("age"), 0, AGE_MAX)
			if age >= 0:
				s.badges.append(Badge.new(kind, season, -1, age))
		else:
			s.badges.append(Badge.new(kind, season))
	if d.get("title") is Dictionary:
		var t := d.get("title") as Dictionary
		var season := _int(t.get("season"), 1, SEASON_MAX)
		var league := _int(t.get("league"), 0, 5)
		if season >= 1 and league >= 0:
			s.title = Vector2i(season, league)
	for item: Variant in _list(d.get("legacy")):
		if not item is Dictionary:
			continue
		var v := item as Dictionary
		var season := _int(v.get("season"), 1, SEASON_MAX)
		var unit := _int(v.get("unit"), 0, UNIT_MAX)
		var league := _int(v.get("league"), 0, 5)
		if season >= 1 and unit >= 0 and league >= 0 and UnitTypes.LEGACY.has(unit):
			s.legacy.append(Vector3i(season, unit, league))
	if d.get("picks") is Dictionary:
		var p := d.get("picks") as Dictionary
		s.crest_pick = maxi(0, _int(p.get("crest_season"), 1, SEASON_MAX))
		var kind := BADGE_KINDS.find(str(p.get("badge_kind", "")))
		var season := _int(p.get("badge_season"), 1, SEASON_MAX)
		if kind >= 0 and season >= 1:
			s.badge_pick_kind = kind
			s.badge_pick_season = season
		s.title_hidden = p.get("title_hidden") == true
		s.portrait_hidden = p.get("portrait_hidden") == true
		if not s.portrait_hidden:
			s.portrait_pick = _int(p.get("portrait_set"), 0, Showcase.PORTRAIT_SET_MAX)
		s.ornament_pick = _int(p.get("portrait_ornament"), 0, Showcase.PORTRAIT_ORNAMENT_MAX)
		s.castle_flag_pick = _int(p.get("castle_flag"), 0, Showcase.CASTLE_FLAG_MAX)
		s.player_title_pick = _int(p.get("player_title"), 0, Showcase.PLAYER_TITLE_MAX)
	for v: Variant in _list(d.get("portrait_sets")):
		var set_id := _int(v, 0, Showcase.PORTRAIT_SET_MAX)
		if set_id >= 0 and not s.portrait_sets.has(set_id):
			s.portrait_sets.append(set_id)
	s.portrait_sets.sort()
	for v: Variant in _list(d.get("portrait_ornaments")):
		var ornament := _int(v, 0, Showcase.PORTRAIT_ORNAMENT_MAX)
		if ornament >= 0 and not s.portrait_ornaments.has(ornament):
			s.portrait_ornaments.append(ornament)
	s.portrait_ornaments.sort()
	for v: Variant in _list(d.get("castle_flags")):
		var flag := _int(v, 0, Showcase.CASTLE_FLAG_MAX)
		if flag >= 0 and not s.castle_flags.has(flag):
			s.castle_flags.append(flag)
	s.castle_flags.sort()
	for v: Variant in _list(d.get("ruler_portraits")):
		var portrait := _int(v, 0, Showcase.RULER_PORTRAIT_MAX)
		if portrait >= 0 and not s.ruler_portraits.has(portrait):
			s.ruler_portraits.append(portrait)
	for v: Variant in _list(d.get("player_titles")):
		var title_id := _int(v, 0, Showcase.PLAYER_TITLE_MAX)
		if title_id >= 0 and not s.player_titles.has(title_id):
			s.player_titles.append(title_id)
	s.player_titles.sort()
	if d.get("legacy_picks") is Dictionary:
		var lp := d.get("legacy_picks") as Dictionary
		for key: Variant in lp.keys():
			var unit := str(key).to_int() if str(key).is_valid_int() else -1
			var season := _int(lp[key], 1, SEASON_MAX)
			if UnitTypes.LEGACY.has(unit) and season >= 1:
				s.legacy_picks[unit] = season
	if d.get("showcase") is Dictionary:
		s.showcase = (d.get("showcase") as Dictionary).duplicate(true)
		s.shown = Showcase.parse(s.showcase)
	return s


## Stan z powrotem w kształcie odpowiedzi (do pliku): parse_state(to_data(s)) daje to samo.
static func to_data(s: State) -> Dictionary:
	var crests: Array = []
	for c in s.crests:
		crests.append([c.x, c.y])
	var badges: Array = []
	for b in s.badges:
		var e := {"kind": BADGE_KINDS[b.kind], "season": b.season}
		if b.kind == BadgeKind.LEAGUE:
			e["league"] = b.league
		elif b.kind == BadgeKind.PVE_TOP10:
			e["age"] = b.age
		badges.append(e)
	var legacy: Array = []
	for v in s.legacy:
		legacy.append({"season": v.x, "unit": v.y, "league": v.z})
	var picks := {"title_hidden": s.title_hidden, "portrait_hidden": s.portrait_hidden}
	if s.portrait_pick >= 0:
		picks["portrait_set"] = s.portrait_pick
	if s.ornament_pick >= 0:
		picks["portrait_ornament"] = s.ornament_pick
	if s.player_title_pick >= 0:
		picks["player_title"] = s.player_title_pick
	if s.castle_flag_pick >= 0:
		picks["castle_flag"] = s.castle_flag_pick
	if s.crest_pick > 0:
		picks["crest_season"] = s.crest_pick
	if s.badge_pick_kind >= 0:
		picks["badge_kind"] = BADGE_KINDS[s.badge_pick_kind]
		picks["badge_season"] = s.badge_pick_season
	var legacy_picks := {}
	for unit: int in s.legacy_picks:
		legacy_picks[str(unit)] = s.legacy_picks[unit]
	return {"crests": crests, "badges": badges,
		"title": {"season": s.title.x, "league": s.title.y} if s.title.x > 0 else null, "legacy": legacy,
		"portrait_sets": s.portrait_sets.duplicate(), "portrait_ornaments": s.portrait_ornaments.duplicate(),
		"player_titles": s.player_titles.duplicate(), "ruler_portraits": s.ruler_portraits.duplicate(),
		"castle_flags": s.castle_flags.duplicate(), "picks": picks,
		"legacy_picks": legacy_picks, "showcase": s.showcase.duplicate(true)}


## Plik Skarbca konta `user` (id z sesji): ostatni stan i ostatni obejrzany sezon. Inne konto albo zły plik: pusty.
static func read_cache(path: String, user: String) -> Dictionary:
	if user.is_empty() or not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var d := json.data as Dictionary
	if str(d.get("user", "")) != user:
		return {}
	return d


## Stan z pliku konta `user`; null, gdy go nie ma.
static func cached_state(path: String, user: String) -> State:
	return parse_state(read_cache(path, user).get("state"))


## Ostatni obejrzany sezon z pliku konta `user` (0: żaden).
static func seen_season(path: String, user: String) -> int:
	return maxi(0, _int(read_cache(path, user).get("seen"), 0, SEASON_MAX))


## Zapis pliku: stan (null zostawia poprzedni) i ostatni obejrzany sezon.
static func write_cache(path: String, user: String, state: State, seen: int) -> Error:
	if user.is_empty():
		return ERR_UNAUTHORIZED
	var old := read_cache(path, user)
	var out := {"version": VERSION, "user": user, "seen": maxi(0, seen)}
	if state != null:
		out["state"] = to_data(state)
	elif old.has("state"):
		out["state"] = old["state"]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(out))
	f.close()
	return OK
