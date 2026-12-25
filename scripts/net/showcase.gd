class_name Showcase
extends RefCounted
## Nagrody na pokaz innego gracza (#641, ADR 0108; Skarbiec #832): pole `showcase` w odpowiedziach `ranking`,
## `find_targets` i `defense_history` oraz w stanie Skarbca. Serwer liczy je z kolekcji i wyborów gracza,
## a `_shared/showcase.ts` przepuszcza tylko znane klucze; tu te same granice, bo klient nie ufa odpowiedzi.
## Brak klucza albo zła wartość: bez tej nagrody (-1).

const AGE_MAX := Ages.COUNT - 1
const SEASON_MAX := 100000
const LEGACY_MAX := 16
## Najwyższe id zestawu portretu, jak w `_shared/showcase.ts` (0..5 ligowe, wyższe na sklep).
const PORTRAIT_SET_MAX := 255
## Najwyższe id ozdoby pod portretem, jak w `_shared/showcase.ts` (#60, ADR 0158).
const PORTRAIT_ORNAMENT_MAX := 255
## Najwyższe id tytułu gracza, jak w `_shared/showcase.ts` (#1292, ADR 0208).
const PLAYER_TITLE_MAX := 255
## Najwyższy numer portretu władcy i limit listy, jak w `_shared/showcase.ts` (#1352, ADR 0238).
const RULER_PORTRAIT_MAX := 255
const RULER_PORTRAITS_MAX := 8
## Najwyższe id flagi zamku, jak w `_shared/showcase.ts` (#1069, ADR 0241).
const CASTLE_FLAG_MAX := 255

## Herb: sezon (od 1) i liga (0 Drewniana..5 Cesarska); liga -1: bez herbu.
var crest_season := 0
var crest_league := -1
## Odznaka (TreasuryNet.BadgeKind): ligi z `badge_league`, „Pionier” albo top 10 PvE z epoką `badge_age`; -1: bez.
var badge_kind := -1
var badge_league := -1
var badge_age := -1
## Tytuł „Złoty”/„Cesarski” z ligi; -1: bez albo ukryty.
var title_league := -1
## Proporzec ligi na Dworze (ADR 0157): liga z ostatniego sezonu z minimum udziału; -1: bez.
var pennant_league := -1
## Proporzec Kwatery weteranów: jednostka dziedzictwa → liga wariantu.
var legacy: Dictionary[int, int] = {}
## Zestaw portretu władcy (#60, ADR 0157); -1: bez zestawu. Id, którego klient nie zna (PortraitSets.valid),
## rysuje się jak bez zestawu.
var portrait_set := -1
## Ozdoba pod portretem (#60, ADR 0158); -1: bez ozdoby (brak klucza). Id, którego klient nie zna
## (PortraitOrnaments.valid), się nie rysuje.
var portrait_ornament := -1
## Tytuł gracza pod imieniem władcy (#1292, ADR 0208); -1: bez tytułu (brak klucza). Id, którego klient nie zna
## (PlayerTitles.valid), się nie pokazuje.
var player_title := -1
## Drugie portrety władców na pokazie (#1352, ADR 0238, Rulers.portrait_item); pusto: pierwsze.
var ruler_portraits: Array[int] = []
## Flaga na Dworze (#1069, ADR 0241); -1: bez flagi (brak klucza). Id, którego klient nie zna (CastleFlags.valid),
## się nie rysuje.
var castle_flag := -1


## Portret władcy `ruler` na pokazie (PortraitArt.variants); 0: pierwszy.
func variant(ruler: String) -> int:
	return 1 if PortraitArt.variants(ruler) > 1 and ruler_portraits.has(Rulers.portrait_item(ruler, 1)) else 0


static func _league(v: Variant) -> int:
	if not (v is int or v is float):
		return -1
	var f := float(v)
	return int(f) if is_finite(f) and f == floorf(f) and f >= 0.0 and f <= SeasonState.TOP_LEAGUE else -1


static func _whole(v: Variant, lo: int, hi: int) -> int:
	if not (v is int or v is float):
		return lo - 1
	var f := float(v)
	return int(f) if is_finite(f) and f == floorf(f) and f >= lo and f <= hi else lo - 1


## Pokaz z pola `showcase`; zawsze obiekt (pusty, gdy pole złe albo go nie ma).
static func parse(raw: Variant) -> Showcase:
	var s := Showcase.new()
	if not raw is Dictionary:
		return s
	var d := raw as Dictionary
	var season := _whole(d.get("crest_season"), 1, SEASON_MAX)
	var crest := _league(d.get("crest_league"))
	if season >= 1 and crest >= 0:
		s.crest_season = season
		s.crest_league = crest
	s.badge_league = _league(d.get("badge_league"))
	if s.badge_league >= 0:
		s.badge_kind = TreasuryNet.BadgeKind.LEAGUE
	else:
		var kind := TreasuryNet.BADGE_KINDS.find(str(d.get("badge_kind", "")))
		if kind == TreasuryNet.BadgeKind.PIONEER:
			s.badge_kind = kind
		elif kind == TreasuryNet.BadgeKind.PVE_TOP10:
			s.badge_age = _whole(d.get("badge_age"), 0, AGE_MAX)
			if s.badge_age >= 0:
				s.badge_kind = kind
	s.title_league = _league(d.get("title_league"))
	s.pennant_league = _league(d.get("pennant_league"))
	s.portrait_set = _whole(d.get("portrait_set"), 0, PORTRAIT_SET_MAX)
	s.portrait_ornament = _whole(d.get("portrait_ornament"), 0, PORTRAIT_ORNAMENT_MAX)
	s.player_title = _whole(d.get("player_title"), 0, PLAYER_TITLE_MAX)
	s.castle_flag = _whole(d.get("castle_flag"), 0, CASTLE_FLAG_MAX)
	if d.get("ruler_portraits") is Array:
		for v: Variant in (d.get("ruler_portraits") as Array).slice(0, RULER_PORTRAITS_MAX):
			var portrait := _whole(v, 0, RULER_PORTRAIT_MAX)
			if portrait >= 0:
				s.ruler_portraits.append(portrait)
	if d.get("legacy") is Dictionary:
		var lg := d.get("legacy") as Dictionary
		for key: Variant in lg.keys():
			if s.legacy.size() >= LEGACY_MAX:
				break
			var unit := str(key).to_int() if str(key).is_valid_int() else -1
			var league := _league(lg[key])
			if UnitTypes.LEGACY.has(unit) and league >= 0:
				s.legacy[unit] = league
	return s


## Liga proporca Kwatery weteranów na Donżonie: pierwsza jednostka dziedzictwa w kolejności UnitTypes.LEGACY,
## jak na własnym zamku (LegacyUnits.first_unit); -1 bez proporca.
func banner_league() -> int:
	for unit in UnitTypes.LEGACY:
		if legacy.has(unit):
			return legacy[unit]
	return -1
