class_name BuildingArt
extends RefCounted
## Rysuje budynki epoki I w rzucie z góry: widać dachy, pomosty, korony murów i blanki, a wysokość
## oddaje cień rzucany na południowy wschód (BuildingTextures.shadow). Obraz ma dokładnie rozmiar
## kratek budynku (8 px na kratkę) i rysuje się w rect.position * 8, więc nic nie zasłania sąsiadów.
## Światło pada z lewej góry: połacie od północy i zachodu są jasne, od południa i wschodu ciemne.
## Od #667 (ADR 0067) domy epoki I mają mroczniejsze rampy (Palette.BUILDING), dach według rodzaju, pas fasady
## 2 px z drzwiami i świecącymi oknami, szczyt nad drzwiami i własny rekwizyt; prymitywy są w HouseKit.
## Podwórze z ubitej ziemi to osobna warstwa pod cieniem (yard_image, BuildingTextures.ground).
##
## Wał i palisada to odcinki 1×1 z autotilingiem: środek plus ramię do każdego sąsiada z maski
## N/E/S/W (16 wariantów). Ramiona dochodzą do krawędzi kratki, więc sąsiednie odcinki
## łączą się bez dziur.
@warning_ignore_start("integer_division")

const CELL := 8
## Krycie cienia rzucanego na trawę (#150).
const SHADOW_ALPHA := 0.3


## Rozmiar obrazu. `vertical` obraca obrys budynku (brama w pionowej linii palisady).
## `cells`: obrys w kratkach (BuildGrid.cells_of), np. stary rozmiar budynku ze starszego zapisu (#340);
## zero oznacza rozmiar rodzaju (BuildingTypes.size_of).
static func image_size(kind: int, vertical: bool = false, cells: Vector2i = Vector2i.ZERO) -> Vector2i:
	var s := footprint(kind, cells) * CELL
	return Vector2i(s.y, s.x) if vertical else s


## Obrys rysunku w kratkach: `cells`, gdy podany, a bez niego rozmiar rodzaju. Umocnienia i brama
## zawsze mają rozmiar rodzaju (ich rysunek łączy się z sąsiadami).
static func footprint(kind: int, cells: Vector2i = Vector2i.ZERO) -> Vector2i:
	if cells.x <= 0 or cells.y <= 0 or BuildingTypes.is_wall_line(kind) or kind == BuildingTypes.Kind.GATE:
		return BuildingTypes.size_of(kind)
	return cells


## Przybudówka przy murze (#149): strona, po której stoi wał albo palisada. Budynek przy murze ma dach
## jednospadowy z kalenicą przy murze, a korpus dochodzi do krawędzi kratek od strony muru.
enum Lean { NONE, NORTH, EAST, SOUTH, WEST }


## Czy rodzaj rysuje się jako przybudówka, gdy przylega do muru: chata drwala i warsztaty (Dwór,
## donżon, wieża, brama, pole lnu, umocnienia i budynki z #35 mają własny kształt).
static func can_lean(kind: int) -> bool:
	return not (BuildingTypes.is_wall_line(kind) or kind in [
			BuildingTypes.Kind.GATE, BuildingTypes.Kind.TOWER, BuildingTypes.Kind.ROUND_TOWER, BuildingTypes.Kind.MANOR,
			BuildingTypes.Kind.KEEP,
			BuildingTypes.Kind.FLAX_FIELD, BuildingTypes.Kind.WATCHTOWER] or has_own_art(kind))


## Pozostałe budynki MVP (#35), rysowane w MvpBuildingArt, budynki epoki II z #102 (AgeIiBuildingArt)
## i wytwórcy epoki III z #462–#465 i #470, Szpital (#642) oraz Fosa wodna z #446 i Baszta okrągła z #444 (AgeIiiBuildingArt).
## Kapliczka i Kaplica (#391) oraz Częstokół (#390) też rysują się w AgeIiBuildingArt, a Rusznikarnia (#620) i Prochownia (#616)
## w AgeIvBuildingArt. Odlewnia dział (#960), Bastion (#959) i Rawelin (#1256) rysują się w AgeVBuildingArt, a obrona epoki VI (#1085)
## w AgeViBuildingArt. Śluza (#1273): SluiceArt, a Barbakan (#615): BarbicanArt. Fałszywe stanowisko (#448): _draw_decoy.
static func has_own_art(kind: int) -> bool:
	return AgeViBuildingArt.KINDS.has(kind) or kind in [BuildingTypes.Kind.DRY_MOAT, BuildingTypes.Kind.WATER_MOAT, BuildingTypes.Kind.MOUND, BuildingTypes.Kind.FARM,
			BuildingTypes.Kind.WELL, BuildingTypes.Kind.QUARRY, BuildingTypes.Kind.SIGNAL_TOWER,
			BuildingTypes.Kind.MILL, BuildingTypes.Kind.MARKET, BuildingTypes.Kind.CHARCOAL_BURNER,
			BuildingTypes.Kind.ORE_MINE, BuildingTypes.Kind.FORGE, BuildingTypes.Kind.ARMORER,
			BuildingTypes.Kind.CROSSBOW_WORKSHOP, BuildingTypes.Kind.ROUND_TOWER, BuildingTypes.Kind.CHAPEL,
			BuildingTypes.Kind.GUNSMITH, BuildingTypes.Kind.POWDER_HOUSE, BuildingTypes.Kind.SALTPETRE_WORKS, BuildingTypes.Kind.NOTICE_BOARD,
			BuildingTypes.Kind.STAKES, BuildingTypes.Kind.TROPHY, BuildingTypes.Kind.FOUNDRY, BuildingTypes.Kind.BASTION,
			BuildingTypes.Kind.RAVELIN, BuildingTypes.Kind.COVERED_WAY,
			BuildingTypes.Kind.DECOY_TOWER, BuildingTypes.Kind.HERBALIST, BuildingTypes.Kind.HOSPITAL,
			BuildingTypes.Kind.SLUICE, BuildingTypes.Kind.BARBICAN]


## Strona przybudówki z kierunku do muru (BuildGrid.wall_side).
static func lean_from(dir: Vector2i) -> int:
	match dir:
		Vector2i.UP:
			return Lean.NORTH
		Vector2i.RIGHT:
			return Lean.EAST
		Vector2i.DOWN:
			return Lean.SOUTH
		Vector2i.LEFT:
			return Lean.WEST
	return Lean.NONE


## Kierunek od przybudówki do muru, do którego przylega (odwrotność lean_from).
static func lean_dir(lean: int) -> Vector2i:
	match lean:
		Lean.NORTH:
			return Vector2i.UP
		Lean.EAST:
			return Vector2i.RIGHT
		Lean.SOUTH:
			return Vector2i.DOWN
		Lean.WEST:
			return Vector2i.LEFT
	return Vector2i.ZERO


## Najszersza szpara między przybudówką a licem muru, którą zakrywa okap (#830). Szersza znaczy, że w tym
## miejscu muru nie ma (koniec odcinka, wyłom), więc okap się tam nie wysuwa.
const EAVE_MAX := 3


## Okap przybudówki nad pasem trawy między kratką budynku a licem muru (#830). Mur stoi na środku swojej kratki
## i ma grubość zależną od epoki, a przybudówka dochodzi do krawędzi swojej, więc bez okapu zostawała szpara
## 0–3 px. Korpus zostaje na swoich kratkach (#511); okap tylko przesuwa krawędź dachu (obrys albo podmurówkę)
## do lica muru, a w szparze powtarza piksel spod krawędzi.
## `building`: tekstura przybudówki z `lean`, `wall`: tekstura kratki muru przy jej `index`-tej kratce boku
## (licząc od zachodu albo od północy). Obraz ma kratkę muru i jeden rząd budynku przy murze: 8×9 przy murze
## od północy lub południa, 9×8 od wschodu lub zachodu; leży w eave_origin. Null, gdy nie ma czego dorysować.
static func eave_image(building: Image, wall: Image, lean: int, index: int) -> Image:
	var dir := lean_dir(lean)
	if dir == Vector2i.ZERO:
		return null
	var horizontal := dir.y != 0
	var img := Image.create(CELL if horizontal else CELL + 1, CELL + 1 if horizontal else CELL, false, Image.FORMAT_RGBA8)
	var drawn := false
	for t in CELL:
		var edge := building.get_pixelv(_eave_building_px(building.get_size(), dir, index, t, 0))
		var inner := building.get_pixelv(_eave_building_px(building.get_size(), dir, index, t, 1))
		if edge.a < 0.5 or inner.a < 0.5:
			continue
		var gap := -1
		for j in range(1, CELL + 1):
			if wall.get_pixelv(_eave_wall_px(dir, t, j)).a >= 0.5:
				gap = j - 1
				break
		if gap <= 0 or gap > EAVE_MAX:
			continue
		img.set_pixelv(_eave_px(dir, t, 0), inner)
		for j in range(1, gap):
			img.set_pixelv(_eave_px(dir, t, j), inner)
		img.set_pixelv(_eave_px(dir, t, gap), edge)
		drawn = true
	return img if drawn else null


## Lewy górny róg obrazu eave_image względem lewego górnego rogu budynku o rozmiarze `size` (w pikselach).
static func eave_origin(size: Vector2i, lean: int, index: int) -> Vector2i:
	match lean_dir(lean):
		Vector2i.DOWN:
			return Vector2i(index * CELL, size.y - 1)
		Vector2i.UP:
			return Vector2i(index * CELL, -CELL)
		Vector2i.RIGHT:
			return Vector2i(size.x - 1, index * CELL)
	return Vector2i(-CELL, index * CELL)


## Piksel budynku `depth` rzędów w głąb od krawędzi przy murze, `t`-ty wzdłuż `index`-tej kratki boku.
static func _eave_building_px(size: Vector2i, dir: Vector2i, index: int, t: int, depth: int) -> Vector2i:
	var along := index * CELL + t
	match dir:
		Vector2i.DOWN:
			return Vector2i(along, size.y - 1 - depth)
		Vector2i.UP:
			return Vector2i(along, depth)
		Vector2i.RIGHT:
			return Vector2i(size.x - 1 - depth, along)
	return Vector2i(depth, along)


## Piksel kratki muru `j` pikseli (1–8) od krawędzi wspólnej z budynkiem.
static func _eave_wall_px(dir: Vector2i, t: int, j: int) -> Vector2i:
	match dir:
		Vector2i.DOWN:
			return Vector2i(t, j - 1)
		Vector2i.UP:
			return Vector2i(t, CELL - j)
		Vector2i.RIGHT:
			return Vector2i(j - 1, t)
	return Vector2i(CELL - j, t)


## Piksel obrazu okapu: `j` = 0 to krawędź budynku, 1.. kolejne piksele w stronę muru.
static func _eave_px(dir: Vector2i, t: int, j: int) -> Vector2i:
	match dir:
		Vector2i.DOWN:
			return Vector2i(t, j)
		Vector2i.UP:
			return Vector2i(t, CELL - j)
		Vector2i.RIGHT:
			return Vector2i(j, t)
	return Vector2i(CELL - j, t)


## Najwyższy poziom, który ma własny układ rysunku (poza Dworem): III.5. Poziomy epoki IV mają układ III.5, ale
## w materiałach epoki IV (#667, ADR 0071): chłodny kamień, łupek i ceglane proporce; jeden rysunek na całą epokę.
const LAST_DRAWN_LEVEL := 15
## Najwyższy poziom z rysunkiem budynku poza Dworem: IV.5. Budynki na poziomach epok V i VI (21–30) wyglądają jak na
## IV.5 (#956, ADR 0126, ADR 0182), dopóki nie dostaną własnych rysunków; Dwory V i VI i Kurtyna ziemna (#958) mają własne.
const LAST_ART_LEVEL := 20


## `style` i `snowy`: budynki władcy (VikingBuildingArt, #1215, DesertBuildingArt, #1410, CrusaderBuildingArt, #1432,
## i JapanBuildingArt, #1456) i dachy wikingów pod śniegiem; bez stylu `snowy` nic nie zmienia. Kolory pustyni dokłada dopiero BuildingTextures (DesertBuildingArt.paint).
static func make_image(kind: int, level: int, state: int, mask: int = 0, vertical: bool = false,
		lean: int = Lean.NONE, cells: Vector2i = Vector2i.ZERO,
		style: VikingBuildingArt.Style = VikingBuildingArt.Style.NONE, snowy: bool = false) -> Image:
	if level <= 0 or not BuildConfig.is_gold_building(kind):
		return _make_image(kind, level, state, mask, vertical, lean, cells, style, snowy)
	# budynek złota (#1036, ADR 0148) ma 3 poziomy na epokę: rysunek z poziomu tej samej epoki w skali 5 poziomów
	# (w epoce I co drugi: 1, 3, 5), a w rogu tyle sztab złota, ile poziomów epoki, bo poziomy epok II–V nie różnią się
	# rysunkiem bryły; epoki V i VI mają bryłę IV.5 (LAST_ART_LEVEL), więc ich sztaby są wyższe o rząd na epokę
	var local := BuildConfig.level_local(kind, level)
	var bar: Array[String] = ["Gg", "OO"]
	for i in BuildConfig.level_age(kind, level) - 3:
		bar.push_front("Gg")
	var img := _make_image(kind, Ages.total_level(BuildConfig.level_age(kind, level), local * 2 - 1), state, mask,
			vertical, lean, cells, style, snowy)
	if state != BuildingTypes.State.RUBBLE:
		for i in local:
			HouseKit.stamp(img, Vector2i(1 + 3 * i, img.get_height() - 1 - bar.size()), bar)
	return img


static func _make_image(kind: int, level: int, state: int, mask: int, vertical: bool, lean: int,
		cells: Vector2i, style: VikingBuildingArt.Style, snowy: bool) -> Image:
	var v := vertical and kind == BuildingTypes.Kind.GATE
	var sz := image_size(kind, v, cells)
	var img := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	if level <= 0:
		_draw_site(img, kind, mask, lean)
		return img
	if DesertBuildingArt.draws(style, kind, level, state):
		DesertBuildingArt.draw(img, style, kind, level, v)
		_apply_state(img, kind, state, mask, level)
		return img
	if CrusaderBuildingArt.draws(style, kind, level, state):
		CrusaderBuildingArt.draw(img, style, kind, level, v)
		_apply_state(img, kind, state, mask, level)
		return img
	if JapanBuildingArt.draws(style, kind, level, state):
		JapanBuildingArt.draw(img, style, kind, level, v)
		_apply_state(img, kind, state, mask, level)
		return img
	var look := VikingBuildingArt.look_of(kind, level, state, style, snowy)
	if VikingBuildingArt.draws(look, kind, lean if can_lean(kind) else Lean.NONE):
		VikingBuildingArt.draw(img, look, kind, v)
		_apply_state(img, kind, state, mask, level)
		return img
	if kind == BuildingTypes.Kind.TROPHY:
		# Trofeum sezonu (#822, ADR 0109): poziom rysunku niesie ligę i miejsce zwycięzcy (trophy_level), bez epok
		draw_trophy(img, trophy_league(level), trophy_place(level))
		_apply_state(img, kind, state, mask)
		return img
	if kind == BuildingTypes.Kind.DECOY_TOWER:
		# Fałszywe stanowisko (#448): makieta z desek, ten sam rysunek w każdej epoce
		_draw_decoy(img)
		_apply_state(img, kind, state, mask)
		_outline_and_light(img)
		return img
	if SluiceArt.draws(kind, level):
		# Śluza (#1273): własny rysunek na każdym poziomie 16–30, kanał zwrócony do fosy (maska)
		SluiceArt.draw(img, level, mask)
		_apply_state(img, kind, state, mask, level)
		_outline_and_light(img)
		return img
	if BarbicanArt.draws(kind, level):
		# Barbakan (#615): własny rysunek na każdym poziomie 16–30, przedbramie zwrócone do bramy (maska)
		BarbicanArt.draw(img, level, mask)
		_apply_state(img, kind, state, mask, level)
		_outline_and_light(img)
		return img
	if AgeViBuildingArt.draws(kind, level):
		# obrona epoki VI (#1085): własny rysunek na każdym poziomie 26–30; Stoki łączą się w pas, a Kazamata z murem
		AgeViBuildingArt.draw(img, kind, Ages.local_level(level), mask)
		if look != null:
			VikingBuildingArt.dress(img, look, kind, lean, v)
		_apply_state(img, kind, state, mask, level)
		if has_outline(kind):
			_outline_and_light(img)
		return img
	if AgeVBuildingArt.draws_wall(kind, level) or AgeVBuildingArt.draws(kind, level):
		# budowle epoki V na poziomach epoki VI wyglądają jak na V.5 (#1084, ADR 0182)
		level = mini(level, AgeVBuildingArt.LAST_LEVEL)
	if AgeVBuildingArt.draws_wall(kind, level):
		# Kurtyna ziemna z okładziną (#958): własny rysunek na każdym poziomie 21–25, bez przycięcia do IV.5
		AgeVBuildingArt.draw_earth_curtain(img, Ages.local_level(level), mask, state)
		_apply_state(img, kind, state, mask, level)
		return img
	if kind == BuildingTypes.Kind.BASTION:
		# Bastion (#959): grot z maski (BuildGrid.wall_mask), wyłom w grocie, bez obrysu (łączy się z kurtyną)
		AgeVBuildingArt.draw_bastion(img, Ages.local_level(level), mask, state)
		if look != null:
			VikingBuildingArt.dress(img, look, kind, lean, v)
		var rest := BuildingTypes.State.CRACKED if state == BuildingTypes.State.BREACHED else state
		_apply_state(img, kind, rest, mask, level)
		return img
	if kind == BuildingTypes.Kind.RAVELIN:
		# Rawelin (#1256): grot z maski (BuildGrid.wall_mask, zawsze od Dworu), stoi osobno, więc z obrysem
		AgeVBuildingArt.draw_ravelin(img, Ages.local_level(level), mask)
		if look != null:
			VikingBuildingArt.dress(img, look, kind, lean, v)
		_apply_state(img, kind, state, mask, level)
		_outline_and_light(img)
		return img
	if kind == BuildingTypes.Kind.COVERED_WAY:
		# Droga kryta (#1257): boki z fosą z maski (BuildGrid.wall_mask), bez obrysu (łączy się z fosą i sąsiednimi kratkami)
		AgeVBuildingArt.draw_covered_way(img, Ages.local_level(level), mask)
		_apply_state(img, kind, state, mask, level)
		return img
	if AgeVBuildingArt.draws(kind, level):
		# budowle epoki V (#960): własny rysunek na każdym poziomie 21–25, bez przycięcia do IV.5
		AgeVBuildingArt.draw(img, kind, Ages.local_level(level))
		if look != null:
			VikingBuildingArt.dress(img, look, kind, lean, v)
		_apply_state(img, kind, state, mask, level)
		_outline_and_light(img)
		return img
	# Bank (#1041): Kantor w epoce V (make_image podaje poziom narastający epoki budynku złota), liczony przed przycięciem
	var bank := kind == BuildingTypes.Kind.EXCHANGE and Ages.of_level(level) >= 4
	if kind != BuildingTypes.Kind.MANOR:
		level = mini(level, LAST_ART_LEVEL)
	if AgeIvBuildingArt.draws_wall(kind, level):
		# Mur obniżony i pogrubiony (#613): własny rysunek na każdym poziomie 16–20
		AgeIvBuildingArt.draw_lowered_wall(img, Ages.local_level(level), mask, state)
		_apply_state(img, kind, state, mask, level)
		return img
	if AgeIvBuildingArt.draws(kind, level):
		# budowle epoki IV (#620): własny rysunek na każdym poziomie 16–20, bez przycięcia do III.5
		AgeIvBuildingArt.draw(img, kind, Ages.local_level(level))
		if look != null:
			VikingBuildingArt.dress(img, look, kind, lean, v)
		_apply_state(img, kind, state, mask, level)
		_outline_and_light(img)
		return img
	# epoka materiałów (#667, ADR 0071) liczy się przed przycięciem: w epoce IV układ III.5 w materiałach epoki IV
	var age := Ages.of_level(level)
	var state_level := level
	if kind != BuildingTypes.Kind.MANOR:
		level = mini(level, LAST_DRAWN_LEVEL)
	var lv := clampi(level, 1, BuildingTypes.MAX_LEVEL)
	# epoka II (#34) i III (#104): budynek z poziomu 5 epoki I, a na nim znaki epoki (Dwór ma własny rysunek)
	var ln := lean if can_lean(kind) else Lean.NONE
	# przy murze z prawej: rysunek jak przy murze z lewej, odbity w poziomie
	var mirror := ln == Lean.EAST
	if mirror:
		ln = Lean.WEST
	if AgeIiiBuildingArt.draws(kind, level):
		# kamienne budowle epoki III (#103, ADR 0026): własny rysunek na każdym poziomie 11–15
		AgeIiiBuildingArt.draw(img, kind, Ages.local_level(level), mask, v, state, age)
		if look != null:
			VikingBuildingArt.dress(img, look, kind, lean, v)
		_apply_state(img, kind, state, mask, state_level)
		if has_outline(kind):
			_outline_and_light(img)
		return img
	match kind:
		BuildingTypes.Kind.RAMPART:
			_draw_rampart(img, lv, mask, state)
		BuildingTypes.Kind.PLATFORM:
			_draw_platform(img, lv, mask, state)
		BuildingTypes.Kind.PALISADE:
			_draw_palisade(img, lv, mask, state)
		BuildingTypes.Kind.GATE:
			_draw_gate(img, lv, v)
		BuildingTypes.Kind.TOWER:
			_draw_tower(img, lv)
		BuildingTypes.Kind.LUMBER_HUT:
			_draw_hut(img, lv, ln, mirror, style, age)
		BuildingTypes.Kind.MANOR:
			if age >= 5:
				_draw_manor_age_vi(img, Ages.local_level(level))
			elif age == 4:
				_draw_manor_age_v(img, Ages.local_level(level))
			elif age >= 1:
				_draw_manor_age(img, Ages.local_level(level), age)
			else:
				_draw_manor(img, lv)
		BuildingTypes.Kind.FLAX_FIELD:
			_draw_flax_field(img, lv)
		BuildingTypes.Kind.KEEP:
			_draw_keep(img, lv)
		BuildingTypes.Kind.WATCHTOWER:
			_draw_watchtower(img)
		BuildingTypes.Kind.DRY_MOAT:
			MvpBuildingArt.draw_dry_moat(img, lv)
		BuildingTypes.Kind.MOUND:
			MvpBuildingArt.draw_mound(img, lv)
		BuildingTypes.Kind.FARM:
			MvpBuildingArt.draw_farm(img, lv)
		BuildingTypes.Kind.WELL:
			MvpBuildingArt.draw_well(img, lv)
		BuildingTypes.Kind.QUARRY:
			MvpBuildingArt.draw_quarry(img, lv)
		BuildingTypes.Kind.SIGNAL_TOWER:
			MvpBuildingArt.draw_signal_tower(img, lv)
		BuildingTypes.Kind.MILL:
			# w epoce III Młyn z poziomu II.5 z proporcem epoki III (#436)
			if age >= 2:
				AgeIiBuildingArt.draw_mill(img, BuildingTypes.MAX_LEVEL, age_flag(age))
			else:
				AgeIiBuildingArt.draw_mill(img, Ages.local_level(level))
		BuildingTypes.Kind.MARKET:
			MvpBuildingArt.draw_market(img, age_flag(age))
		BuildingTypes.Kind.NOTICE_BOARD:
			# epoka rysunku z poziomu z CastleView.display_level (epoka Dworu), #707
			MvpBuildingArt.draw_notice_board(img, age)
		BuildingTypes.Kind.CHAPEL:
			# Kapliczka w epoce I, od poziomu 6 Kaplica (#391); w epoce III Kaplica z poziomu II.5 (z proporcem epoki II)
			if age >= 1:
				AgeIiBuildingArt.draw_chapel(img, Ages.local_level(level) if age == 1 else BuildingTypes.MAX_LEVEL, age_flag(1))
			else:
				AgeIiBuildingArt.draw_wayside_shrine(img, lv)
		BuildingTypes.Kind.TAX_COLLECTOR:
			# Poborca (#372) ma jeden poziom: od razu izba z kominem i drugim oknem (warsztat poziomu 3), nie wiata
			_draw_workshop(img, kind, 3, ln, mirror, look, style, age)
		BuildingTypes.Kind.STAKES:
			# tylko epoka II (poziomy 6–10, BuildConfig.LAST_LEVEL)
			AgeIiBuildingArt.draw_stakes(img, Ages.local_level(level))
		BuildingTypes.Kind.GOLD_FOUNDRY:
			_draw_workshop(img, kind, lv, ln, mirror, look, style, age)
			# Mennica (#1039): poziomy 7+ budynku złota rysują się w epoce III i dalej (make_image), a zamiast pieca
			# i form stoją prasa menniczna i skrzynie monet
			if age >= 2:
				_draw_mint_press(img, _prop_anchor(img.get_size(), shape_of(kind) == Shape.LONG))
		BuildingTypes.Kind.EXCHANGE:
			_draw_workshop(img, kind, lv, ln, mirror, look, style, age)
			# Bank (#1041): zamiast lady kantora kamienny skarbiec z kolumnami i okutymi drzwiami, przed nim skrzynie monet
			if bank:
				_draw_bank_vault(img, _prop_anchor(img.get_size(), shape_of(kind) == Shape.LONG))
		_:
			_draw_workshop(img, kind, lv, ln, mirror, look, style, age)
	if mirror:
		# połacie narysowano już z odwróconym światłem (HouseKit.roof, `flip`), więc po odbiciu jasne są od zachodu
		img.flip_x()
	# Kaplica (#391) i Częstokół (#390) mają znaki epoki we własnym rysunku (proporzec), a ich kratka 1×1
	# nie zmieści podmurówki
	if age > 0 and kind != BuildingTypes.Kind.MANOR and kind != BuildingTypes.Kind.CHAPEL \
			and kind != BuildingTypes.Kind.STAKES:
		_age_ii_marks(img, kind, age)
	if look != null:
		VikingBuildingArt.dress(img, look, kind, lean, v)
	# poziom tylko dla Kaplicy (#391, gruz z kamienia); reszta jak dotąd, bez zmian w gruzie umocnień
	_apply_state(img, kind, state, mask, state_level if kind == BuildingTypes.Kind.CHAPEL else 0)
	if has_outline(kind):
		_outline_and_light(img)
	return img


# --- Trofeum sezonu (#822, ADR 0109) --------------------------------------------------------

## Kamień Sezonu 1 z wyrytą cyfrą „I” na cokole: O obrys, D/M/L kamień (cień, środek, światło z lewej góry),
## c cyfra w jasnym kolorze ligi, b cokół w ciemnym (Palette.LEAGUES, LEAGUE_SHADES).
const TROPHY_ROWS: Array[String] = [
	"..OOOO..",
	".OLLLMO.",
	".OccccO.",
	".OLccDO.",
	".OLccDO.",
	".OccccO.",
	"ObbbbbbO",
	"OOOOOOOO",
]


## Proporzec Kwatery weteranów na Donżonie (#817, ADR 0113): w prawym górnym rogu rysunku Donżonu (każda epoka)
## maszt z ciemnego drewna, a od niego płachta ku środkowi w kolorze ligi `league` z cieniem (Palette.LEAGUES,
## LEAGUE_SHADES). Proporzec epoki II stoi w lewym górnym rogu, więc się nie gryzą. Liga spoza 0..5 nic nie rysuje.
static func draw_veteran_banner(img: Image, league: int) -> void:
	if league < 0 or league >= Palette.LEAGUES.size():
		return
	var mast := img.get_width() - 3
	PixelCanvas.rect(img, Rect2i(mast, 1, 1, 5), Palette.WOOD[0])
	PixelCanvas.rect(img, Rect2i(mast - 4, 1, 4, 2), Palette.LEAGUES[league])
	PixelCanvas.rect(img, Rect2i(mast - 3, 3, 3, 1), Palette.LEAGUE_SHADES[league])
	PixelCanvas.px(img, mast - 4, 2, Palette.LEAGUE_SHADES[league])


## Trofeum zwycięzcy (#877, ADR 0100): ten sam kamień, ale zamiast „I” ciemna tabliczka (p, kolor obrysu) z cyfrą
## miejsca w kolorze ligi (c), a 1. miejsce ma złoty wierzchołek (L i M w wierszu 1 w kolorach Złotej ligi).
const TROPHY_TOP_ROWS: Array[String] = [
	"..OOOO..",
	".OLLLMO.",
	".OpppDO.",
	".OpppDO.",
	".OpppDO.",
	".OpppDO.",
	"ObbbbbbO",
	"OOOOOOOO",
]
## Cyfry miejsc 1..4 na tabliczce (3×4, wiersze 2..5, kolumny 2..4).
const TROPHY_DIGITS: Array = [
	[".#.", "##.", ".#.", ".#."],
	["##.", "..#", ".#.", "###"],
	["###", ".##", "..#", "###"],
	["#.#", "#.#", "###", "..#"],
]
## Liga, której kolory ma złoty wierzchołek 1. miejsca (Złota).
const TROPHY_GOLD := 4
## Miejsca z własnym rysunkiem (cyfra); dalsze miejsca rysują się jak trofeum ligowe.
const TROPHY_PLACES := 4
## Poziomów rysunku na każde miejsce (0 ligowe, 1..TROPHY_PLACES zwycięzcy): po jednym na ligę.
const TROPHY_LEAGUE_LEVELS := 6
## Najwyższy poziom rysunku trofeum (BuildingTextures.art_level).
const TROPHY_MAX_LEVEL := TROPHY_LEAGUE_LEVELS * (TROPHY_PLACES + 1)


## Poziom rysunku trofeum ligi `league` i miejsca `place` (0 ligowe): liga + 1, a miejsce 1..4 dokłada po 6.
static func trophy_level(league: int, place: int = 0) -> int:
	var p := place if place >= 1 and place <= TROPHY_PLACES else 0
	return clampi(league, 0, TROPHY_LEAGUE_LEVELS - 1) + 1 + p * TROPHY_LEAGUE_LEVELS


## Liga trofeum z poziomu rysunku (trophy_level): 0..5.
static func trophy_league(level: int) -> int:
	return posmod(maxi(level, 1) - 1, TROPHY_LEAGUE_LEVELS)


## Miejsce trofeum zwycięzcy z poziomu rysunku (trophy_level): 1..4 albo 0 dla ligowego.
static func trophy_place(level: int) -> int:
	return clampi((maxi(level, 1) - 1) / TROPHY_LEAGUE_LEVELS, 0, TROPHY_PLACES)


## Trofeum w wariancie ligi `league` na obrazie 8×8 (lewy górny róg); `place` 1..4 to trofeum zwycięzcy z cyfrą.
static func draw_trophy(img: Image, league: int, place: int = 0) -> void:
	var l := clampi(league, 0, Palette.LEAGUES.size() - 1)
	var top := place >= 1 and place <= TROPHY_PLACES
	var cols := {"O": Palette.STONE_DARK[0], "D": Palette.STONE_DARK[1], "M": Palette.STONE_DARK[2],
		"L": Palette.STONE_DARK[3], "c": Palette.LEAGUES[l], "b": Palette.LEAGUE_SHADES[l], "p": Palette.STONE_DARK[0]}
	if top and place == 1:
		# złoty wierzchołek: L i M są w TROPHY_TOP_ROWS tylko w wierszu 1
		cols["L"] = Palette.LEAGUES[TROPHY_GOLD]
		cols["M"] = Palette.LEAGUE_SHADES[TROPHY_GOLD]
	var rows := TROPHY_TOP_ROWS if top else TROPHY_ROWS
	for y in rows.size():
		for x in rows[y].length():
			var ch := rows[y][x]
			if top and y >= 2 and y <= 5 and x >= 2 and x <= 4 and (TROPHY_DIGITS[place - 1][y - 2] as String)[x - 2] == "#":
				ch = "c"
			if cols.has(ch):
				img.set_pixel(x, y, cols[ch] as Color)


# --- Materiały epok (#667, ADR 0071) ---------------------------------------------------------

## Kamień budowli epoki `age`: II ciemny kamień podmurówki, III lekko szary wapień, IV chłodny ciemny kamień,
## V piaskowiec narożników (#956), VI ciepły wapień (#1084); w epoce I kamień budynków (MASONRY). Rampy 4 tonów (ciemny → jasny).
static func age_stone(age: int) -> Array[Color]:
	match age:
		1:
			return Palette.STONE_DARK
		2:
			return Palette.LIMESTONE_DARK
		3:
			return Palette.STONE_COLD
		4:
			return Palette.SANDSTONE_DARK
		5:
			return Palette.WARM_LIMESTONE_DARK
	return Palette.MASONRY


## Dach budowli typowych dla epoki `age`: II gont, III ciemna dachówka, IV–VI łupek; w epoce I strzecha.
static func age_roof(age: int) -> Array[Color]:
	match age:
		1:
			return Palette.ROOF_GONT
		2:
			return Palette.ROOF_TILE_DARK
		3, 4, 5:
			return Palette.ROOF_SLATE
	return Palette.ROOF_THATCH


## Faktura dachu epoki (HouseKit.Tex): gont, dachówka albo łupek (IV–VI); w epoce I strzecha.
static func age_roof_tex(age: int) -> int:
	match age:
		1:
			return HouseKit.Tex.SHINGLE
		2:
			return HouseKit.Tex.TILE
		3, 4, 5:
			return HouseKit.Tex.SLATE
	return HouseKit.Tex.THATCH


## Kolor proporców na budynkach epoki `age` (Palette.BUILDING_FLAGS; w epoce III przygaszony, w VI jaśniejszy).
static func age_flag(age: int) -> Color:
	return Palette.BUILDING_FLAGS[clampi(age, 0, Palette.BUILDING_FLAGS.size() - 1)]


# --- Autotiling umocnień -------------------------------------------------------------------

## Kształt odcinka na ziemi (8×8, 1 = umocnienie): środek grubości `t` i ramiona z maski.
static func wall_shape(mask: int, t: int) -> PackedByteArray:
	var f := PackedByteArray()
	f.resize(CELL * CELL)
	var lo := (CELL - t) / 2
	var hi := lo + t
	for y in CELL:
		for x in CELL:
			var in_x := x >= lo and x < hi
			var in_y := y >= lo and y < hi
			var on := in_x and in_y
			on = on or (in_x and y < lo and mask & BuildingTypes.N != 0)
			on = on or (in_x and y >= hi and mask & BuildingTypes.S != 0)
			on = on or (in_y and x >= hi and mask & BuildingTypes.E != 0)
			on = on or (in_y and x < lo and mask & BuildingTypes.W != 0)
			f[y * CELL + x] = 1 if on else 0
	return f


static func _on(f: PackedByteArray, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < CELL and y < CELL and f[y * CELL + x] == 1


## Jak _on, ale poza kratką patrzy na ramię sąsiada: odcinek ciągnie się dalej, gdy maska ma
## sąsiada w tę stronę (ramię sąsiada ma ten sam przekrój).
static func _on_line(f: PackedByteArray, mask: int, t: int, x: int, y: int) -> bool:
	var lo := (CELL - t) / 2
	var hi := lo + t
	if y < 0:
		return mask & BuildingTypes.N != 0 and x >= lo and x < hi
	if y >= CELL:
		return mask & BuildingTypes.S != 0 and x >= lo and x < hi
	if x < 0:
		return mask & BuildingTypes.W != 0 and y >= lo and y < hi
	if x >= CELL:
		return mask & BuildingTypes.E != 0 and y >= lo and y < hi
	return f[y * CELL + x] == 1


## Strona piksela umocnienia względem światła: -1 brzeg od północy albo zachodu (jasny),
## 1 brzeg od południa albo wschodu (w cieniu), 0 środek korony.
static func _edge(f: PackedByteArray, mask: int, t: int, x: int, y: int) -> int:
	if not _on_line(f, mask, t, x, y - 1) or not _on_line(f, mask, t, x - 1, y):
		return -1
	if not _on_line(f, mask, t, x, y + 1) or not _on_line(f, mask, t, x + 1, y):
		return 1
	return 0


## Grubość odcinka umocnienia na ziemi w pikselach. Mur kurtynowy (Palisada od poziomu 11) jest gruby jak wał, a Mur
## obniżony (od poziomu 16, #613) tak samo, jawnie, a nie przez rysunek epoki III. Kurtyna ziemna (od poziomu 21, #958)
## jest szersza.
static func wall_thickness(kind: int, level: int = 0) -> int:
	if AgeVBuildingArt.draws_wall(kind, level):
		return AgeVBuildingArt.WALL_T
	if AgeIvBuildingArt.draws_wall(kind, level):
		return AgeIvBuildingArt.WALL_T
	if kind == BuildingTypes.Kind.RAMPART or kind == BuildingTypes.Kind.PLATFORM or AgeIiiBuildingArt.draws(kind, level):
		return AgeIiiBuildingArt.WALL_T
	return 2


## Czy piksel leży w wyrwie: bloki 2×2 wybrane przez hash2, blok w środku kratki pęka zawsze,
## więc wyrwa jest widoczna w każdym wariancie autotilingu. Wzór zależy tylko od położenia w kratce.
static func _breached(kind: int, x: int, y: int) -> bool:
	var bx := x >> 1
	var by := y >> 1
	return (bx == 2 and by == 2) or (bx == 1 and by == 1) or PixelCanvas.hash2(bx, by, 17 + kind) % 3 == 0


## Piksel wyrwy: połowa pikseli bloku znika (widać ziemię pod spodem), reszta to ciemne szczątki.
static func _breach_pixel(img: Image, kind: int, x: int, y: int) -> void:
	if (x + y) % 2 == 0:
		img.set_pixel(x, y, Color(Palette.SHADOW, 0.0))
	else:
		img.set_pixel(x, y, Palette.YARD[0] if kind == BuildingTypes.Kind.RAMPART else Palette.TIMBER[0])


## Wał ziemny z góry (#667): nasyp z jasnym zboczem od północy i zachodu, ciemnym od południa i wschodu, a pod
## odcinkiem odsłoniętym od południa 1 px ciemnego lica nasypu. Darń z rampy podłoża (Palette.TERRAIN_GRASS), ziemia
## z rampy podwórza (Palette.YARD). Lico i fosa liczą się z kształtu linii z ramionami sąsiadów (_on_line), więc
## 16 wariantów autotilingu łączy się bez szpar. Poziomy: 1 goła ziemia, 2 darń na koronie, 3 z suchą fosą wokół,
## 4 z palikami na koronie, 5 z płotem na koronie.
static func _draw_rampart(img: Image, level: int, mask: int, state: int) -> void:
	var kind := BuildingTypes.Kind.RAMPART
	var t := wall_thickness(kind)
	var f := wall_shape(mask, t)
	for y in CELL:
		for x in CELL:
			if _on(f, x, y):
				continue
			if _on_line(f, mask, t, x, y - 1):
				# lico nasypu od południa
				PixelCanvas.px(img, x, y, Palette.YARD[0] if (x >> 1) % 2 == 0 else Palette.TERRAIN_PATH[1])
			elif level >= 3 and (_on_line(f, mask, t, x, y + 1) or _on_line(f, mask, t, x - 1, y) \
					or _on_line(f, mask, t, x + 1, y) or _on_line(f, mask, t, x, y - 2)):
				PixelCanvas.px(img, x, y, Palette.TERRAIN_PATH[0])  # sucha fosa przy wale (od południa za licem)
	var grass := level >= 2
	for y in CELL:
		for x in CELL:
			if not _on(f, x, y):
				continue
			var e := _edge(f, mask, t, x, y)
			var col: Color
			if e < 0:
				col = Palette.TERRAIN_GRASS[6] if grass else Palette.YARD[2]
			elif e > 0:
				col = Palette.TERRAIN_GRASS[2] if grass else Palette.YARD[0]
			else:
				col = MvpBuildingArt._clump(Palette.TERRAIN_GRASS, 4, x, y, 401, 4) if grass \
						else MvpBuildingArt._clump(Palette.YARD, 1, x, y, 403, 4)
				if level == 4 and (x + y) % 3 == 0:
					col = Palette.TIMBER[3]  # paliki na koronie
				elif level == 5:
					col = Palette.TIMBER[3] if (x + y) % 3 == 0 else Palette.TIMBER[1]  # płot
			PixelCanvas.px(img, x, y, col)
			if state == BuildingTypes.State.BREACHED and _breached(kind, x, y):
				_breach_pixel(img, kind, x, y)


## Pomost strzelecki (#389, ADR 0043) z góry: wał ziemny z maską sąsiadów (nasyp jak wał do poziomu 3), a na
## jego koronie drewniany pomost z desek w poprzek. Rysunek ma 5 poziomów epoki I, a dalej poziom 5 (zostaje
## drewniany). Poziomy: 1 wąski pomost z desek, 2 pomost na całą koronę, 3 słupki w rogach, 4 balustrada
## dookoła, 5 proporzec na słupku.
static func _draw_platform(img: Image, level: int, mask: int, state: int) -> void:
	_draw_rampart(img, mini(level, 3), mask, state)
	var deck := Rect2i(2, 2, 4, 4) if level == 1 else Rect2i(1, 1, 6, 6)
	for y in range(deck.position.y, deck.end.y):
		for x in range(deck.position.x, deck.end.x):
			# deski w poprzek: jasna krawędź od północy, szpara co drugą deskę
			var col := Palette.TIMBER[3] if y == deck.position.y else (Palette.TIMBER[2] if y % 2 == 0 else Palette.TIMBER[1])
			if x == deck.end.x - 1 or y == deck.end.y - 1:
				col = Palette.TIMBER[0]
			PixelCanvas.px(img, x, y, col)
	if level >= 4:
		# balustrada: belka po obwodzie pomostu, jasna od północy i zachodu
		for i in range(deck.position.x, deck.end.x):
			PixelCanvas.px(img, i, deck.position.y, Palette.TIMBER[3])
			PixelCanvas.px(img, i, deck.end.y - 1, Palette.TIMBER[0])
		for i in range(deck.position.y, deck.end.y):
			PixelCanvas.px(img, deck.position.x, i, Palette.TIMBER[3])
			PixelCanvas.px(img, deck.end.x - 1, i, Palette.TIMBER[0])
	if level >= 3:
		for c: Vector2i in [deck.position, Vector2i(deck.end.x - 1, deck.position.y),
				Vector2i(deck.position.x, deck.end.y - 1), deck.end - Vector2i.ONE]:
			PixelCanvas.px(img, c.x, c.y, Palette.EARTH[0])  # wierzch słupka
	if level >= 5:
		PixelCanvas.px(img, deck.end.x - 2, deck.position.y, Palette.ACCENT)
		PixelCanvas.px(img, deck.end.x - 3, deck.position.y, Palette.ACCENT)


## Palisada z góry: wierzchy pali 2 px grubości w ciemnym drewnie budynków (#667), jasna strona od północy
## albo zachodu, a pod odcinkiem odsłoniętym od południa 2 px lic pali (fasada z bali). Lico liczy się z kształtu
## linii z ramionami sąsiadów (_on_line), więc 16 wariantów autotilingu dalej łączy się bez szpar.
## Poziomy: 1 płaskie pale, 2 zaostrzone (jasne szpice), 3 z belką spinającą od wewnątrz,
## 4 na ziemnym podsypaniu, 5 z żelaznymi obręczami.
static func _draw_palisade(img: Image, level: int, mask: int, state: int) -> void:
	var kind := BuildingTypes.Kind.PALISADE
	var t := wall_thickness(kind)
	var f := wall_shape(mask, t)
	if level >= 3:
		for y in CELL:
			for x in CELL:
				if _on(f, x, y):
					continue
				var behind := _on_line(f, mask, t, x, y - 1) or _on_line(f, mask, t, x - 1, y)
				var front := _on_line(f, mask, t, x, y + 1) or _on_line(f, mask, t, x + 1, y)
				# podsypka po obu stronach, od południa pod licem pali
				if level >= 4 and (behind or front or _on_line(f, mask, t, x, y - 3)):
					PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[2], Palette.EARTH[1]))
				if front:
					PixelCanvas.px(img, x, y, Palette.TIMBER[0])  # belka spinająca od północy i zachodu (od południa jest lico)
	for y in CELL:
		for x in CELL:
			var col: Color
			if _on(f, x, y):
				var stake := (x + y) % 2
				if _edge(f, mask, t, x, y) < 0:
					col = Palette.TIMBER[2] if stake == 0 else Palette.TIMBER[1]
					if level >= 2 and stake == 0:
						col = Palette.TIMBER[3]  # szpic
				else:
					col = Palette.TIMBER[1] if stake == 0 else Palette.TIMBER[0]
			elif _on_line(f, mask, t, x, y - 1):
				# lico pali pod koroną: bale na zmianę, na poziomie 5 żelazna obręcz
				col = Palette.TIMBER[1] if x % 2 == 0 else Palette.TIMBER[0]
				if level == 5 and x % 4 == 1:
					col = Palette.MASONRY[1]
			elif _on_line(f, mask, t, x, y - 2):
				col = Palette.TIMBER[0] if x % 2 == 0 else Palette.BUILDING_OUTLINE
			else:
				continue
			PixelCanvas.px(img, x, y, col)
			if state == BuildingTypes.State.BREACHED and _breached(kind, x, y):
				_breach_pixel(img, kind, x, y)


# --- Budynki wielokratkowe -----------------------------------------------------------------

## Punkt bramy we współrzędnych (wzdłuż, w poprzek): brama pozioma rysuje się wprost,
## pionowa z zamienionymi osiami. Strona „w poprzek = 0” jest zawsze od północy albo zachodu,
## więc światło pada tak samo w obu ułożeniach.
static func _gate_px(img: Image, vertical: bool, a: int, b: int, col: Color) -> void:
	if vertical:
		PixelCanvas.px(img, b, a, col)
	else:
		PixelCanvas.px(img, a, b, col)


## Rampa dachu z desek dla prymitywów PixelCanvas (3 tony: ciemny, środek, jasny).
static func _board_roof() -> Array[Color]:
	return [Palette.TIMBER[1], Palette.TIMBER[2], Palette.TIMBER[3]]


static func _gate_rect(vertical: bool, a: int, b: int, la: int, lb: int) -> Rect2i:
	return Rect2i(b, a, lb, la) if vertical else Rect2i(a, b, la, lb)


## Brama drewniana (3×1) w linii palisady, z góry, w ciemnym drewnie budynków (#667). Poziomy: 1 dwa słupy
## i zamknięte skrzydła, 2 z pomostem nad przejazdem, 3 z daszkami na słupach, 4 z izbą bramną pod dachem
## z desek, 5 ze sztandarami na słupach i okuciami na skrzydłach.
## Brama pozioma ma lico od południa jak inne budynki (ADR 0067): czoła słupów i skrzydła wrót z deskami w pionie
## w rzędach FACE_B..FACE_B + 1. Brama pionowa ma lico na czole południowego słupa (gate_front_rows).
const GATE_FACE_B := 5


static func _draw_gate(img: Image, level: int, vertical: bool) -> void:
	var length := 3 * CELL
	var post := 3 if level >= 3 else 2
	var face := not vertical
	# góra skrzydeł: deski w poprzek linii, szpara pośrodku
	var wing_b0 := 3
	for a in range(post, length - post):
		for b in range(wing_b0, wing_b0 + 2):
			var col: Color = Palette.TIMBER[2] if b == wing_b0 else Palette.TIMBER[1]
			if a == length / 2 or a == length / 2 - 1:
				col = Palette.BUILDING_OUTLINE if a == length / 2 else Palette.TIMBER[0]
			_gate_px(img, vertical, a, b, col)
	if level >= 2:
		# pomost nad przejazdem: deski wzdłuż bramy
		var deck_b0 := 1 if face else 2
		for a in range(post, length - post):
			for b in range(deck_b0, deck_b0 + 4):
				var col: Color = Palette.TIMBER[3] if b % 2 == 0 else Palette.TIMBER[2]
				if b == deck_b0 + 3:
					col = Palette.TIMBER[0]
				_gate_px(img, vertical, a, b, col)
	# słupy z góry: kwadrat z jasnym rogiem
	for a0: int in [0, length - post]:
		var b0 := 3 - (post - 2)
		for a in range(a0, a0 + post):
			for b in range(b0, b0 + 2 + (post - 2)):
				var col: Color = Palette.TIMBER[1]
				if a == a0 or b == b0:
					col = Palette.TIMBER[3]
				_gate_px(img, vertical, a, b, col)
		if level == 3:
			var r := _gate_rect(vertical, a0, 1 if face else 2, post, 4)
			PixelCanvas.roof_hip(img, r, _board_roof(), Palette.TIMBER[0])
	if face:
		_gate_face(img, level, length, post)
	else:
		# lico bramy pionowej: czoło południowego słupa
		for a in range(length - 2, length):
			for b in range(3 - (post - 2), 5):
				_gate_px(img, vertical, a, b, Palette.TIMBER[1] if a == length - 2 else Palette.TIMBER[0])
	if level >= 4:
		var roof := _gate_rect(vertical, 1, 0, length - 2, GATE_FACE_B + 1 if face else CELL)
		PixelCanvas.roof_gable(img, roof, not vertical, _board_roof(), Palette.TIMBER[0], 7)
		if face:
			# izba bramna: pas fasady pod okapem z oknami po bokach przejazdu
			HouseKit.facade(img, 2, GATE_FACE_B + 1, length - 4, [] as Array[int], [2, length - 7] as Array[int],
					HouseKit.board_wall())
			PixelCanvas.rect(img, Rect2i(length / 2 - 2, GATE_FACE_B + 1, 4, 2), Palette.BUILDING_OUTLINE)  # przejazd
	if level == 5:
		for a0: int in [0, length - 2]:
			var r := _gate_rect(vertical, a0, 0 if face else 1, 2, 3)
			PixelCanvas.rect(img, r, Palette.ACCENT)
		var okucia_b := GATE_FACE_B + 1 if face else CELL - 1
		for a in range(3, length - 3, 3):
			if face and absi(a - length / 2) <= 2:
				continue
			_gate_px(img, vertical, a, okucia_b, Palette.BUILDING_OUTLINE)


## Lico bramy poziomej od południa (rzędy GATE_FACE_B i GATE_FACE_B + 1): czoła słupów w cieniu (jasna krawędź od
## zachodu) i skrzydła wrót z deskami w pionie, szpara pośrodku. Pod pomostem (poziom 2+) górny rząd to belka w cieniu.
static func _gate_face(img: Image, level: int, length: int, post: int) -> void:
	for b in range(GATE_FACE_B, GATE_FACE_B + 2):
		for a in range(post, length - post):
			var col: Color = Palette.TIMBER[2] if a % 2 == 0 else Palette.TIMBER[1]
			if b == GATE_FACE_B and level >= 2:
				col = Palette.TIMBER[0]
			if a == length / 2:
				col = Palette.BUILDING_OUTLINE
			PixelCanvas.px(img, a, b, col)
		for a0: int in [0, length - post]:
			for a in range(a0, a0 + post):
				PixelCanvas.px(img, a, b, Palette.TIMBER[2] if a == a0 else Palette.TIMBER[0])


## Wieża drewniana (2×2) z góry, w ciemnych deskach wojska (#667). Poziomy: 1 pomost z desek na czterech
## nogach (od południa widać czoło pomostu, przednie nogi i zastrzał), 2 z balustradą, 3 z obudową z bali i wąską fasadą ze strzelnicą od południa, 4 pod dachem
## namiotowym z desek, 5 pod szerszym dachem z flagą. Wieża stoi w linii muru, więc nie ma obrysu z has_outline:
## obrys rysuje sama, a wpusty palisady (CastleView._add_wall_stubs) dochodzą do niego.
static func _draw_tower(img: Image, level: int) -> void:
	var w := img.get_width()
	if level <= 2:
		# nogi wystające spod pomostu na rogach
		for c: Vector2i in [Vector2i(2, 2), Vector2i(w - 4, 2), Vector2i(2, w - 5), Vector2i(w - 4, w - 5)]:
			PixelCanvas.rect(img, Rect2i(c, Vector2i(2, 2)), Palette.TIMBER[0])
		PixelCanvas.deck(img, Rect2i(3, 3, w - 6, w - 7), true, Palette.TIMBER, 3)
		if level == 2:
			PixelCanvas.frame(img, Rect2i(3, 3, w - 6, w - 7), Palette.TIMBER[1])
			for c: Vector2i in [Vector2i(3, 3), Vector2i(w - 4, 3), Vector2i(3, w - 5), Vector2i(w - 4, w - 5)]:
				PixelCanvas.px(img, c.x, c.y, Palette.TIMBER[3])
		# lico od południa: belka czoła pomostu, pod nią przednie nogi i zastrzał między nimi
		var front := w - 4
		PixelCanvas.rect(img, Rect2i(3, front, w - 6, 1), Palette.TIMBER[0])
		for x0: int in [3, w - 5]:
			PixelCanvas.rect(img, Rect2i(x0, front + 1, 2, 2), Palette.TIMBER[1])
			PixelCanvas.px(img, x0, front + 1, Palette.TIMBER[2])
		for x in range(5, w - 5):
			PixelCanvas.px(img, x, front + 1 + (1 if x < w / 2 else 0), Palette.TIMBER[1])
	else:
		# obudowa z bali: pierścień 2 px z czołami bali na rogach, w środku pomost
		var body := Rect2i(1, 1, w - 2, w - 5)
		PixelCanvas.rect(img, body, Palette.TIMBER[1])
		PixelCanvas.rect(img, Rect2i(1, 1, w - 2, 1), Palette.TIMBER[3])
		PixelCanvas.rect(img, Rect2i(1, 1, 1, w - 5), Palette.TIMBER[2])
		PixelCanvas.deck(img, body.grow(-2), true, Palette.TIMBER, 3)
		for c: Vector2i in [Vector2i(1, 1), Vector2i(w - 3, 1), Vector2i(1, body.end.y - 2), Vector2i(w - 3, body.end.y - 2)]:
			HouseKit.stamp(img, c, ["4c", "cb"] as Array[String])
		if level == 3:
			PixelCanvas.rect(img, Rect2i(w / 2 - 1, w / 2 - 2, 2, 2), Palette.BUILDING_OUTLINE)  # właz na pomost
		if level >= 4:
			var inset := 2 if level == 4 else 1
			var roof := Rect2i(inset, inset, w - 2 * inset, body.end.y - inset)
			HouseKit.roof(img, roof, HouseKit.Roof.HIP, Palette.TIMBER, HouseKit.Tex.BOARD, false, 5)
		# wąska fasada z bali od południa, ze strzelnicą
		HouseKit.facade(img, 2, body.end.y, w - 4, [] as Array[int], [] as Array[int], HouseKit.board_wall())
		PixelCanvas.rect(img, Rect2i(w / 2 - 1, body.end.y, 1, 2), Palette.BUILDING_OUTLINE)
		if level == 5:
			PixelCanvas.pennant(img, Vector2i(w / 2, w / 2 - 3), Palette.ACCENT)
	_outline_and_light(img, Palette.BUILDING_OUTLINE)


## Korpus chaty albo warsztatu: zwykle z odstępem od krawędzi, przy murze dochodzi do jego boku.
static func _body(r: Rect2i, lean: int, size: Vector2i) -> Rect2i:
	match lean:
		Lean.WEST:
			return Rect2i(0, r.position.y, r.end.x, r.size.y)
		Lean.NORTH:
			return Rect2i(r.position.x, 0, r.size.x, r.end.y)
		Lean.SOUTH:
			return Rect2i(r.position.x, r.position.y, r.size.x, size.y - r.position.y)
	return r


## Dach jednospadowy przy murze (#149): kalenica od strony muru.
static func _lean_roof(lean: int) -> int:
	match lean:
		Lean.NORTH:
			return HouseKit.Roof.MONO_N
		Lean.SOUTH:
			return HouseKit.Roof.MONO_S
	return HouseKit.Roof.MONO_W


## Materiał dachu według rodzaju (#667, ADR 0067): gospodarka strzecha, wytwórcy ciemny gont w rzędach,
## wojsko i Komenda umocnień ciemne deski, Dwór najjaśniejszy gont.
static func roof_ramp(kind: int) -> Array[Color]:
	if kind == BuildingTypes.Kind.MANOR:
		return Palette.ROOF_MANOR
	match BuildingTypes.category(kind):
		BuildingTypes.Category.ECONOMY:
			return Palette.ROOF_THATCH
		BuildingTypes.Category.PRODUCERS:
			return Palette.ROOF_SHINGLE
	return Palette.TIMBER


static func roof_texture(kind: int) -> int:
	if kind == BuildingTypes.Kind.MANOR:
		return HouseKit.Tex.SHINGLE
	match BuildingTypes.category(kind):
		BuildingTypes.Category.ECONOMY:
			return HouseKit.Tex.THATCH
		BuildingTypes.Category.PRODUCERS:
			return HouseKit.Tex.SHINGLE
	return HouseKit.Tex.BOARD


## Czy budynek to dom ze szczytem nad drzwiami (#667): chaty gospodarki (bez Magazynu), warsztaty i Dwór.
## Wojsko, stajnia, wieże, brama i umocnienia szczytu nie mają.
static func is_house(kind: int) -> bool:
	if kind == BuildingTypes.Kind.MANOR:
		return true
	if kind == BuildingTypes.Kind.WAREHOUSE:
		return false
	var cat := BuildingTypes.category(kind)
	return cat == BuildingTypes.Category.ECONOMY or cat == BuildingTypes.Category.PRODUCERS


## Wiata (poziom 1) z góry: daszek z desek na czterech słupach, przy murze oparty o niego.
static func _shed(img: Image, r: Rect2i, lean: int, size: Vector2i, flip: bool) -> void:
	var body := _body(r, lean, size)
	var shape := HouseKit.Roof.GABLE_EW if lean == Lean.NONE else _lean_roof(lean)
	HouseKit.roof(img, body, shape, Palette.TIMBER, HouseKit.Tex.BOARD, flip, 11)
	# słupy wiaty pod okapem
	for x: int in [body.position.x + 1, body.end.x - 2]:
		PixelCanvas.px(img, x, body.end.y, Palette.TIMBER[0])


## Komin na dachu: w prawej trzeciej części korpusu, tuż pod kalenicą od strony cienia.
static func chimney_at(body: Rect2i) -> Vector2i:
	return Vector2i(body.position.x + body.size.x * 2 / 3, body.position.y + body.size.y / 2 + 1)


## Dom z góry (#667): połacie części bryły `parts` (pary [Rect2i, HouseKit.Roof]) od tyłu do przodu, pod każdą
## pas fasady 2 px węższy o okap (1 px z każdej strony, przy murze bez okapu), a w ostatniej (frontowej) części
## drzwi, okna i szczyt domu (`gable`). `windows`: liczba okien przy drzwiach frontu (0–2); pozostałe części mają
## po jednym oknie, gdy `windows` > 1. `doors`: 1 drzwi, 2 szerokie wrota (Magazyn), więcej to wrota boksów
## w rzędzie (stajnia), bez okien przy nich.
## `style` i `age`: u władców pustyni płaskie dachy bez okapu i szczytu (DesertBuildingArt).
## Zwraca prostokąt frontowej części (dla komina i proporca).
static func _house(img: Image, parts: Array[Array], ramp: Array[Color], tex: int, flip: bool, tex_seed: int,
		wall: Array[Color], gable: bool, windows: int, lean: int = Lean.NONE, doors: int = 1,
		style: VikingBuildingArt.Style = VikingBuildingArt.Style.NONE, age: int = 0) -> Rect2i:
	var flat := DesertBuildingArt.is_desert(style)
	if flat:
		wall = DesertBuildingArt.house_wall(style, age)
	var front: Rect2i = parts[parts.size() - 1][0]
	for n in parts.size():
		var r: Rect2i = parts[n][0]
		if flat:
			DesertBuildingArt.flat_roof(img, r, DesertBuildingArt.wall_ramp(style, age), DesertBuildingArt.roof_ramp(style, age),
					tex_seed + n, flip)
		else:
			HouseKit.roof(img, r, parts[n][1], ramp, tex, flip, tex_seed + n)
		if lean == Lean.SOUTH:
			continue  # przy murze od południa fasada stoi przy murze, z góry jej nie widać
		var fx := r.position.x + (0 if flat or (lean == Lean.WEST and r.position.x == 0) else 1)
		var fw := r.end.x - (0 if flat else 1) - fx
		var win: Array[int] = []
		var door: Array[int] = []
		if n == parts.size() - 1:
			if doors > 2:
				# wrota boksów w rzędzie (stajnia), bez okien
				for d in doors:
					door.append(1 + d * (fw - 3) / (doors - 1))
			else:
				var cx := r.position.x + r.size.x / 2 - 1
				var dx := cx - fx
				# drzwi 2 px albo szerokie wrota 4 px (Magazyn)
				var dl := dx - (1 if doors == 2 else 0)
				var dr := dx + (3 if doors == 2 else 1)
				if dl < 2 and doors == 1 and windows >= 1 and fw >= 4:
					# wąski front (bez szczytu): drzwi z lewej, okno z prawej
					door.append(0)
					win.append(fw - 1)
				else:
					door.append(dl)
					if doors == 2:
						door.append(dx + 1)
					# okna z odstępem co najmniej 1 px od drzwi, symetrycznie po obu stronach
					var left := (dl - 1) / 2
					if windows >= 1 and dl >= 2:
						win.append(left)
					if windows >= 2 and fw - 1 - left >= dr + 2:
						win.append(fw - 1 - left)
		elif windows > 1 and fw >= 3:
			win.append(fw / 2)
		HouseKit.facade(img, fx, r.end.y, fw, door, win, wall)
	if gable and not flat and doors == 1 and lean != Lean.SOUTH:
		var cx := front.position.x + front.size.x / 2 - 1
		var height := mini(4 if front.size.y >= 9 else 3, front.size.y - 3)
		height = mini(height, mini(cx - front.position.x, front.end.x - 3 - cx))
		if height >= 2:
			HouseKit.gable_front(img, cx, front.end.y, height)
	return front


## Chata drwala (2×2), gospodarka pod strzechą (#667). Poziomy: 1 wiata ze stosem bali, 2 chata z pieńkiem
## i siekierą, 3 ze stosem bali z boku, 4 większa z kominem, 5 z drugim stosem i proporcem.
static func _draw_hut(img: Image, level: int, lean: int = Lean.NONE, flip: bool = false,
		style: VikingBuildingArt.Style = VikingBuildingArt.Style.NONE, age: int = 0) -> void:
	var size := img.get_size()
	if level == 1:
		_shed(img, Rect2i(1, 1, 9, 6), lean, size, flip)
		PixelCanvas.log_pile(img, Rect2i(2, 9, 7, 4))
		_stump(img, Vector2i(11, 11))
		return
	var r := Rect2i(1, 2, 9, 8) if level < 4 else Rect2i(1, 1, 10, 9)
	var body := _body(r, lean, size)
	var parts: Array[Array] = [[body, HouseKit.Roof.GABLE_EW if lean == Lean.NONE else _lean_roof(lean)]]
	_house(img, parts, Palette.ROOF_THATCH, HouseKit.Tex.THATCH, flip, 3, HouseKit.house_wall(), lean == Lean.NONE,
			1 if level < 4 else 2, lean, 1, style, age)
	if level >= 4 and DesertBuildingArt.is_desert(style):
		DesertBuildingArt.roof_detail(img, body, BuildingTypes.Kind.LUMBER_HUT, style, age)
	elif level >= 4:
		HouseKit.chimney(img, chimney_at(body))
	_stump(img, Vector2i(12, 12))
	if level >= 3:
		PixelCanvas.log_pile(img, Rect2i(12, 2, 4, 8))
	if level == 5:
		PixelCanvas.log_pile(img, Rect2i(1, 14, 8, 2))
		PixelCanvas.pennant(img, Vector2i(body.position.x + 1, body.position.y), Palette.ACCENT)


## Pieniek z siekierą z góry (3×3): słoje, jasna krawędź od lewej góry i ostrze.
static func _stump(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, [".dd", "dcm", "ccm"] as Array[String])


## Dwór (2×2), siedziba władcy i poziom zamku (#667): najjaśniejszy dach czterospadowy z gontu, szczyt nad
## drzwiami i świecące okna. Poziomy: 1 izba, 2 z kominem, 3 większy z dwoma oknami, 4 z gankiem nad wejściem,
## 5 z flagą epoki i tarczami przy wejściu.
static func _draw_manor(img: Image, level: int) -> void:
	var body := Rect2i(2, 2, 12, 9) if level < 3 else Rect2i(1, 1, 14, 10)
	var parts: Array[Array] = [[body, HouseKit.Roof.HIP]]
	_house(img, parts, Palette.ROOF_MANOR, HouseKit.Tex.SHINGLE, false, 13, [Palette.TIMBER[1], Palette.PLASTER[1]],
			level < 4, 1 if level < 3 else 2)
	if level >= 2:
		HouseKit.chimney(img, Vector2i(body.position.x + 2, body.position.y + 2))
	if level >= 4:
		# ganek: daszek dwuspadowy nad drzwiami, wysunięty przed fasadę, ze szczytem
		var cx := body.position.x + body.size.x / 2 - 1
		var porch := Rect2i(cx - 2, body.end.y - 2, 6, 4)
		HouseKit.roof(img, porch, HouseKit.Roof.GABLE_NS, Palette.ROOF_MANOR, HouseKit.Tex.SHINGLE, false, 14)
		HouseKit.gable_front(img, cx, porch.end.y, 2)
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(body.end.x - 5, body.position.y + 1), Palette.ACCENT)
		for x: int in [body.position.x + 1, body.end.x - 3]:
			PixelCanvas.rect(img, Rect2i(x, body.end.y + 2, 2, 2), Palette.ACCENT)


## Dwór epok II–IV (#34, #81, #104, #607; #667, ADR 0071): czterospadowy dach w materiale epoki (II gont, III ciemna
## dachówka, IV łupek) nad ścianą od frontu (II drewno na kamiennej podmurówce, III 3 rzędy wapienia, IV 4 rzędy
## chłodnego kamienia: niższy, grubszy zamek), z drzwiami, świecącymi oknami i proporcami epoki. Bez podwórza.
## Poziomy w epoce: 1 dwór z kominem i proporcem, 2 dłuższy korpus i drugie okno, 3 ganek pod dachem epoki i tarcze pana
## przy wejściu, 4 wieżyczka w północno-wschodnim rogu i drugi proporzec, 5 druga wieżyczka od zachodu i blanki nad
## frontem. W epoce IV wieżyczki są przysadziste, ze strzelnicą na działa.
static func _draw_manor_age(img: Image, level: int, age: int) -> void:
	var stone := age_stone(age)
	var roof := age_roof(age)
	var tex := age_roof_tex(age)
	var flag := age_flag(age)
	var rows := age + 1  # rzędy ściany od frontu: II 2 (+ podmurówka), III 3, IV 4
	var h := 9 - (rows - 2)
	var body := Rect2i(2, 2, 12, h) if level < 2 else Rect2i(1, 1, 14, h + 1)
	HouseKit.roof(img, body, HouseKit.Roof.HIP, roof, tex, false, 13 + age)
	var fx := body.position.x + 1
	var fw := body.size.x - 2
	if age == 1:
		# drewniana ściana na podmurówce z ciosów
		HouseKit.facade(img, fx, body.end.y, fw, [] as Array[int], [] as Array[int], HouseKit.house_wall())
		HouseKit.stone_front(img, fx, body.end.y + 2, fw, 1, stone, 80)
		PixelCanvas.rect(img, Rect2i(fx, body.end.y + 2, fw, 1), stone[1])
		rows = 3
	else:
		HouseKit.stone_front(img, fx, body.end.y, fw, rows, stone, 80 + age)
	var front_y := body.end.y
	var cx := body.position.x + body.size.x / 2 - 1
	PixelCanvas.rect(img, Rect2i(cx, front_y + rows - 2, 2, 2), Palette.TIMBER[0])  # drzwi
	var windows: Array[int] = [fx + 2]
	if level >= 2:
		windows = [fx + 3, fx + fw - 4]
	for x in windows:
		PixelCanvas.px(img, x, front_y + 1, Palette.WINDOW_GLOW[2])
		if rows > 2:
			PixelCanvas.px(img, x, front_y + 2, Palette.WINDOW_GLOW[1])
	HouseKit.chimney(img, chimney_at(body))
	if level >= 5:
		# blanki nad frontem: co drugi piksel jasny ząb
		for x in range(fx, fx + fw, 2):
			PixelCanvas.px(img, x, front_y, stone[3])
	if level >= 3:
		var porch := Rect2i(cx - 2, front_y - 2, 6, 4)
		HouseKit.roof(img, porch, HouseKit.Roof.GABLE_NS, roof, tex, false, 16 + age)
		for x: int in [fx, fx + fw - 2]:
			PixelCanvas.rect(img, Rect2i(x, front_y + rows - 2, 2, 2), flag)  # tarcze pana
	var ridge_y := body.position.y + body.size.y / 2
	PixelCanvas.pennant(img, Vector2i(body.position.x + 1, ridge_y - 1), flag)
	var tw := 6 if age >= 3 else 5
	if level >= 4:
		# 1 px przerwy od pierwszego proporca, żeby oba łopotały osobno (BuildingTextures.find_flags)
		PixelCanvas.pennant(img, Vector2i(maxi(body.position.x + 5, body.end.x - tw - 5), ridge_y - 1), flag)
		_turret(img, Rect2i(body.end.x - tw, 0, tw, 5), age)
	if level >= 5:
		_turret(img, Rect2i(0, 0, tw, 5), age)


## Dwór epoki V (#956, ADR 0126): niski i szeroki dom pod łupkowym dachem, od frontu ceglana kurtyna z narożnikami
## z jasnego piaskowca. Poziomy w epoce: 1 dwór z kominem i proporcem, 2 dłuższy korpus i drugie okno, 3 darniowa
## okładzina u stóp kurtyny i tarcze pana przy wejściu, 4 bastion w północno-wschodnim rogu (piaskowcowe czoła
## i darń na wale) i drugi proporzec, 5 drugi bastion od zachodu i gzyms z piaskowca nad kurtyną.
static func _draw_manor_age_v(img: Image, level: int) -> void:
	var stone := Palette.SANDSTONE_DARK
	var brick := Palette.BRICK_CURTAIN
	var flag := age_flag(4)
	var body := Rect2i(2, 3, 12, 6) if level < 2 else Rect2i(1, 3, 14, 6)
	HouseKit.roof(img, body, HouseKit.Roof.HIP, Palette.ROOF_SLATE, HouseKit.Tex.SLATE, false, 21)
	var fx := body.position.x
	var fw := body.size.x
	var front_y := body.end.y
	var rows := 3
	# ceglana kurtyna: górny rząd w cieniu okapu, niżej cegła na zakładkę, cokół ciemniejszy
	HouseKit.stone_front(img, fx, front_y, fw, rows, brick, 956)
	# narożniki z piaskowca, 2 px szerokie, jaśniejsze u góry
	for x: int in [fx, fx + 1, fx + fw - 2, fx + fw - 1]:
		for j in rows:
			PixelCanvas.px(img, x, front_y + j, stone[3] if j == 0 else stone[2] if (x + j) % 2 == 0 else stone[1])
	@warning_ignore("integer_division")
	var cx := body.position.x + body.size.x / 2 - 1
	PixelCanvas.rect(img, Rect2i(cx, front_y + 1, 2, 2), Palette.TIMBER[0])  # drzwi
	var windows: Array[int] = [fx + 3]
	if level >= 2:
		windows = [fx + 3, fx + fw - 4]
	for x in windows:
		PixelCanvas.px(img, x, front_y + 1, Palette.WINDOW_GLOW[2])
	HouseKit.chimney(img, chimney_at(body))
	if level >= 3:
		# darniowa okładzina u stóp kurtyny i tarcze pana przy wejściu
		for x in range(fx, fx + fw):
			PixelCanvas.px(img, x, front_y + rows, Palette.TURF_DARK[1] if x % 3 == 0 else Palette.TURF_DARK[2])
		for x: int in [cx - 2, cx + 3]:
			PixelCanvas.px(img, x, front_y + 1, flag)
	if level >= 5:
		# gzyms z piaskowca nad kurtyną: co drugi piksel jasny
		for x in range(fx + 2, fx + fw - 2, 2):
			PixelCanvas.px(img, x, front_y, stone[3])
	@warning_ignore("integer_division")
	var ridge_y := body.position.y + body.size.y / 2
	PixelCanvas.pennant(img, Vector2i(body.position.x + 1, ridge_y - 1), flag)
	if level >= 4:
		PixelCanvas.pennant(img, Vector2i(body.end.x - 8, ridge_y - 1), flag)
		_bastion(img, Rect2i(body.end.x - 6, 0, 6, 5), false, stone, Palette.TURF_DARK)
	if level >= 5:
		_bastion(img, Rect2i(0, 0, 6, 5), true, stone, Palette.TURF_DARK)


## Cytadela, Dwór epoki VI (#1084, ADR 0182): pałac komendanta pod łupkowym dachem na planie krzyża, od frontu gładka
## ściana z ciepłego wapienia z ceglanym pasem i frontonem nad wejściem. Poziomy w epoce: 1 pałac z kominem i proporcem,
## 2 dłuższy korpus i drugie okno, 3 darniowy stok u stóp ściany i tarcze pana przy wejściu, 4 bastion w północno-
## -wschodnim rogu i drugi proporzec, 5 drugi bastion od zachodu i rawelin (trójkątny szaniec) na stoku przed bramą.
static func _draw_manor_age_vi(img: Image, level: int) -> void:
	var stone := age_stone(5)
	var flag := age_flag(5)
	var body := Rect2i(2, 3, 12, 6) if level < 2 else Rect2i(1, 3, 14, 6)
	HouseKit.roof(img, body, HouseKit.Roof.HIP, Palette.ROOF_SLATE, HouseKit.Tex.SLATE, false, 26)
	var fx := body.position.x
	var fw := body.size.x
	var front_y := body.end.y
	var rows := 3
	HouseKit.stone_front(img, fx, front_y, fw, rows, stone, 1084)
	# ceglany pas u dołu ściany między wapiennymi narożnikami
	for x in range(fx + 2, fx + fw - 2):
		PixelCanvas.px(img, x, front_y + rows - 1, Palette.BRICK_CURTAIN[3] if x % 3 == 0 else Palette.BRICK_CURTAIN[2])
	@warning_ignore("integer_division")
	var cx := body.position.x + body.size.x / 2 - 1
	# fronton: ryzalit z dachem dwuspadowym i wapiennym trójkątem nad drzwiami
	HouseKit.roof(img, Rect2i(cx - 2, front_y - 3, 6, 3), HouseKit.Roof.GABLE_NS, Palette.ROOF_SLATE, HouseKit.Tex.SLATE, false, 27)
	PixelCanvas.rect(img, Rect2i(cx, front_y - 1, 2, 1), stone[3])
	PixelCanvas.rect(img, Rect2i(cx - 1, front_y, 4, 1), stone[3])
	PixelCanvas.rect(img, Rect2i(cx, front_y + 1, 2, 2), Palette.TIMBER[0])  # drzwi
	var windows: Array[int] = [fx + 2]
	if level >= 2:
		windows = [fx + 2, fx + fw - 3]
	for x in windows:
		PixelCanvas.px(img, x, front_y + 1, Palette.WINDOW_GLOW[2])
	HouseKit.chimney(img, chimney_at(body))
	if level >= 3:
		# darniowy stok u stóp ściany i tarcze pana przy wejściu
		for x in range(fx, fx + fw):
			PixelCanvas.px(img, x, front_y + rows, Palette.TURF_FRESH[1] if x % 3 == 0 else Palette.TURF_FRESH[2])
		for x: int in [cx - 1, cx + 2]:
			PixelCanvas.px(img, x, front_y + 1, flag)
	@warning_ignore("integer_division")
	var ridge_y := body.position.y + body.size.y / 2
	PixelCanvas.pennant(img, Vector2i(body.position.x + 1, ridge_y - 1), flag)
	if level >= 4:
		PixelCanvas.pennant(img, Vector2i(body.end.x - 8, ridge_y - 1), flag)
		_bastion(img, Rect2i(body.end.x - 6, 0, 6, 5), false, stone, Palette.TURF_FRESH)
	if level >= 5:
		_bastion(img, Rect2i(0, 0, 6, 5), true, stone, Palette.TURF_FRESH)
		# rawelin: wapienne czoła zbiegają się ku południu, w środku darń
		for j in 3:
			for x in range(cx - 2 + j, cx + 4 - j):
				var rim := x == cx - 2 + j or x == cx + 3 - j
				PixelCanvas.px(img, x, front_y + rows + j, stone[2] if rim else Palette.TURF_FRESH[2])


## Bastion Dworu epok V i VI z góry: ostrze ku narożnikowi (ścięte rogi od strony korpusu zostają), czoła z kamienia
## `stone` i darń `turf` na wale w środku. `west`: ostrze w lewym górnym rogu.
static func _bastion(img: Image, r: Rect2i, west: bool, stone: Array[Color], turf: Array[Color]) -> void:
	for j in r.size.y:
		for i in r.size.x:
			var di := i if west else r.size.x - 1 - i
			# ostrze: od narożnika ku korpusowi bastion poszerza się o 1 px na rząd
			if di + j < 2:
				continue
			var x := r.position.x + i
			var y := r.position.y + j
			var rim := di + j == 2 or j == r.size.y - 1 or di == r.size.x - 1
			var col := stone[2] if rim else turf[2] if (x + y) % 3 == 0 else turf[1]
			if rim and j == r.size.y - 1:
				col = stone[0]
			PixelCanvas.px(img, x, y, col)


## Wieżyczka Dworu z góry: kamienny trzon (koło ze ściętymi rogami) i dach namiotowy epoki ze szczytem w kolorze
## proporców; w epoce IV ze strzelnicą na działa od południa.
static func _turret(img: Image, r: Rect2i, age: int) -> void:
	var stone := age_stone(age)
	_ring(img, r, stone[0], stone[2])
	var roof := age_roof(age)
	PixelCanvas.roof_hip(img, r.grow(-1), [roof[1], roof[2], roof[3]], age_flag(age))
	if age >= 3:
		PixelCanvas.px(img, r.end.x - 2, r.end.y - 1, Palette.BUILDING_OUTLINE)


## Znaki epoki (#34, #104; #667, ADR 0071) na budynku z poziomu 5 epoki I: kamienna podmurówka w kamieniu epoki
## (age_stone) pod sylwetką budynków z obrysem (dolny piksel każdej kolumny) i proporzec epoki (age_flag) na wieży.
## Warsztaty epoki I zostają przy dachu według rodzaju. Wał, palisada, brama i fosa łączą się z sąsiadami, więc
## zostają bez zmian.
static func _age_ii_marks(img: Image, kind: int, age: int) -> void:
	if kind == BuildingTypes.Kind.TOWER or kind == BuildingTypes.Kind.KEEP:
		PixelCanvas.pennant(img, Vector2i(2, 1), age_flag(age))
		return
	if not has_outline(kind):
		return
	var stone := age_stone(age)
	for x in img.get_width():
		for y in range(img.get_height() - 1, -1, -1):
			if _opaque(img, x, y):
				PixelCanvas.px(img, x, y, stone[0] if x % 3 == 0 else stone[1])
				break


# --- Wytwórcy (#90) i pozostałe warsztaty ------------------------------------------------------

## Bryła warsztatu w obrysie kratek (#667): każdy wytwórca ma inny kształt dachu, więc sylwetka wypełniona
## jednym kolorem jest rozpoznawalna. Wcięcia są od północy, bo od południa wypełnia je pas fasady.
## PLAIN_*: prosty dwuspadowy, ANNEX_*: z niższą dobudówką pod dachem jednospadowym, L_WEST: w kształcie L
## (wysokie skrzydło od zachodu), T_FRONT: wysokie skrzydło w środku, STEP: dwa dachy schodkowo,
## HEARTH: z kamiennym paleniskiem w rogu, LONG: długi na całą szerokość (rekwizyt pod spodem), HIP: stóg.
enum Shape { PLAIN_EW, PLAIN_NS, HIP, ANNEX_E, ANNEX_W, L_WEST, T_FRONT, STEP, HEARTH, LONG }


static func shape_of(kind: int) -> int:
	match kind:
		BuildingTypes.Kind.HUNTER:
			return Shape.ANNEX_E
		BuildingTypes.Kind.TANNERY:
			return Shape.PLAIN_NS
		BuildingTypes.Kind.LEATHERWORKER:
			return Shape.L_WEST
		BuildingTypes.Kind.POLEARM, BuildingTypes.Kind.ROPEMAKER:
			return Shape.LONG
		BuildingTypes.Kind.BOWYER:
			return Shape.T_FRONT
		BuildingTypes.Kind.FLETCHER:
			return Shape.ANNEX_W
		BuildingTypes.Kind.SADDLER:
			return Shape.STEP
		BuildingTypes.Kind.TAR_KILN:
			return Shape.HEARTH
		BuildingTypes.Kind.FISHER:
			return Shape.HIP
		BuildingTypes.Kind.SCOUT_HOUSE, BuildingTypes.Kind.SEAL_HOUSE:
			return Shape.PLAIN_NS
		BuildingTypes.Kind.ARCHERY_RANGE:
			return Shape.ANNEX_E
	return Shape.PLAIN_EW


## Części bryły w obrysie `e` (pary [Rect2i, HouseKit.Roof], od tyłu do przodu).
static func _parts(shape: int, e: Rect2i) -> Array[Array]:
	var x := e.position.x
	var y := e.position.y
	var w := e.size.x
	var h := e.size.y
	var R := HouseKit.Roof
	match shape:
		Shape.PLAIN_NS:
			return [[Rect2i(x, y, w - 2, h), R.GABLE_NS]]
		Shape.HIP:
			return [[e, R.HIP]]
		Shape.ANNEX_E:
			return [[Rect2i(x + w - 3, y + 2, 3, h - 2), R.MONO_W], [Rect2i(x, y, w - 3, h), R.GABLE_EW]]
		Shape.ANNEX_W:
			return [[Rect2i(x, y + 4, 4, h - 4), R.MONO_E], [Rect2i(x + 3, y, w - 3, h), R.GABLE_NS]]
		Shape.L_WEST:
			return [[Rect2i(x, y + 3, w, h - 3), R.GABLE_EW], [Rect2i(x, y, 5, h), R.GABLE_NS]]
		Shape.T_FRONT:
			return [[Rect2i(x, y + 3, w, h - 3), R.GABLE_EW], [Rect2i(x + w / 2 - 2, y, 5, h), R.GABLE_NS]]
		Shape.STEP:
			return [[Rect2i(x, y + 3, 5, h - 3), R.GABLE_NS], [Rect2i(x + 4, y, w - 4, h), R.GABLE_EW]]
	return [[e, R.GABLE_EW]]


## Budynki z własnym rysunkiem (has_own_art), które stoją na podwórzu (#667): Studnia i Kamieniołom z ciosami.
## Od #667 (ADR 0071) także Młyn ze stosem worków, Rusznikarnia z hakownicami i Prochownia z beczkami (#616); wytwórcy epoki III przez PRODUCER_KINDS.
const YARD_OWN_ART: Array[int] = [BuildingTypes.Kind.WELL, BuildingTypes.Kind.QUARRY, BuildingTypes.Kind.MILL,
		BuildingTypes.Kind.GUNSMITH, BuildingTypes.Kind.POWDER_HOUSE, BuildingTypes.Kind.SALTPETRE_WORKS]


## Czy budynek ma podwórze z ubitej ziemi (#667): wytwórcy z rekwizytem epoki I i stajnia, od poziomu 1, a z budynków
## MVP Studnia i Kamieniołom (YARD_OWN_ART).
## Dwór, wieże, gospodarka, wojsko poza stajnią i kamienne budowle epoki III podwórza nie mają.
static func has_yard(kind: int, level: int) -> bool:
	if level >= 1 and (kind in YARD_OWN_ART or AgeIiiBuildingArt.PRODUCER_KINDS.has(kind)):
		return true
	if level <= 0 or has_own_art(kind) or AgeIiiBuildingArt.draws(kind, level):
		return false
	return BuildingTypes.category(kind) == BuildingTypes.Category.PRODUCERS or kind == BuildingTypes.Kind.STABLE


## Podwórze budynku (#667) na osobnej warstwie pod cieniem: przednia część kratek, z poszarpanym brzegiem.
## Leży w obrysie kratek, nie rzuca cienia i nie zmienia sylwetki budynku (stany zniszczeń, obrys, cień).
## Pusty obraz, gdy budynek podwórza nie ma.
static func yard_image(kind: int, level: int, cells: Vector2i = Vector2i.ZERO) -> Image:
	var sz := image_size(kind, false, cells)
	var img := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	if has_yard(kind, mini(level, LAST_DRAWN_LEVEL)):
		HouseKit.yard(img, yard_rect(kind, sz), 61 + kind)
	return img


## Prostokąt podwórza w obrazie `sz`: przednia część kratek, a wokół Studni całe kratki.
static func yard_rect(kind: int, sz: Vector2i) -> Rect2i:
	if kind == BuildingTypes.Kind.WELL:
		return Rect2i(Vector2i.ZERO, sz)
	var top := sz.y / 2 - 2
	return Rect2i(0, top, sz.x, sz.y - top)


## Warsztat (2×2; Koszary 3×3, reszta wojska i Magazyn 3×2, #340). Dach i jego faktura według kategorii
## (roof_ramp), bryła według rodzaju (shape_of), przed nią pas fasady z drzwiami i oknami, a w domach szczyt.
## Rekwizyt rodzaju stoi z prawej (w długim warsztacie pod spodem).
## Poziomy: 1 wiata z rekwizytem, 2 izba pod dachem kategorii, 3 większa z kominem i drugim oknem,
## 4 najwyższa z większym rekwizytem, 5 z proporcem w rogu dachu i tarczą przy wejściu.
## `mirrored`: obraz zostanie odbity w poziomie (przybudówka przy murze z prawej).
static func _draw_workshop(img: Image, kind: int, level: int, lean: int = Lean.NONE,
		mirrored: bool = false, look: VikingBuildingArt.Look = null,
		style: VikingBuildingArt.Style = VikingBuildingArt.Style.NONE, age: int = 0) -> void:
	var size := img.get_size()
	# większy budynek (#340): bryła rośnie o nadmiar ponad 2×2, rekwizyt zostaje przy prawej krawędzi
	var extra := size - Vector2i(16, 16)
	var shape := shape_of(kind)
	var long := shape == Shape.LONG
	var prop := _prop_anchor(size, long)
	var big := level >= 4
	if level == 1:
		_shed(img, Rect2i(1, 1, 9 + extra.x, 6 + extra.y), lean, size, mirrored)
		_draw_prop(img, kind, prop, false, size)
		return
	var e := Rect2i(1, 2, 8, 7)
	if level == 3:
		e = Rect2i(1, 1, 9, 8)
	elif big:
		e = Rect2i(1, 1, 9, 9)
	if long:
		e = Rect2i(1, e.position.y, 14, e.size.y - 2)
	e.size += extra
	var stable := kind == BuildingTypes.Kind.STABLE
	if stable:
		e.size.y -= 3  # niższa stajnia, przed nią wybieg
	var parts := _parts(shape, e)
	if lean != Lean.NONE:
		parts = [[_body(e, lean, size), _lean_roof(lean)]]
	var wall := HouseKit.house_wall() if is_house(kind) else HouseKit.board_wall()
	var doors := 1
	if stable:
		doors = 3
	elif kind == BuildingTypes.Kind.WAREHOUSE:
		doors = 2
	var ramp := roof_ramp(kind) if not VikingBuildingArt.has_roof(look) else VikingBuildingArt.house_roof(look, kind)
	var tex := roof_texture(kind) if not VikingBuildingArt.has_roof(look) else VikingBuildingArt.house_tex(look, kind)
	var front := _house(img, parts, ramp, tex, mirrored, 17 + kind, wall,
			is_house(kind) and lean == Lean.NONE, 1 if level < 3 else 2, lean, doors, style, age)
	var body: Rect2i = parts[0][0]
	if shape == Shape.HEARTH and lean == Lean.NONE:
		HouseKit.hearth(img, Rect2i(e.end.x - 5, e.position.y, 5, 5))
	elif level >= 3 and DesertBuildingArt.is_desert(style):
		DesertBuildingArt.roof_detail(img, front, kind, style, age)
	elif level >= 3 and is_house(kind):
		HouseKit.chimney(img, chimney_at(body))
	_draw_prop(img, kind, prop, big, size)
	if extra.y >= CELL and not long:
		# wysoki budynek (Koszary 3×3): drugi rekwizyt pod pierwszym
		_draw_prop(img, kind, prop + Vector2i(0, CELL), big, size)
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(front.position.x + 1, front.position.y), Palette.ACCENT)
		var shield := Vector2i(front.position.x + front.size.x / 2 + 1, front.end.y + 2)
		if not stable and doors == 1 and shield.y + 1 < size.y:
			PixelCanvas.rect(img, Rect2i(shield, Vector2i(2, 2)), Palette.ACCENT)


## Lewy górny róg rekwizytu warsztatu w obrazie `size`: przy prawej krawędzi, a w długim warsztacie (`long`) pod bryłą.
static func _prop_anchor(size: Vector2i, long: bool) -> Vector2i:
	var extra := size - Vector2i(16, 16)
	if long:
		return Vector2i(1, 12 + extra.y)
	return Vector2i(11 + extra.x, 2)


## Mennica (#1039): w miejscu pieca i form Odlewni złota (rekwizyt warsztatu w `at`, 5×13 px) prasa menniczna na kamiennej
## podstawie, ze śrubą i stemplem nad monetą, a przed nią dwie okute skrzynie monet. Wszystkie piksele kryją rysunek pieca.
static func _draw_mint_press(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["kdddk", "kdbdk", "kmbmk", "kmGmk", "lllll"] as Array[String])
	for y: int in [6, 10]:
		HouseKit.stamp(img, at + Vector2i(0, y), ["bbbbb", "bGgGb", "bbbbb"] as Array[String])


## Bank (#1041): w miejscu lady i skrzyń Kantora (rekwizyt warsztatu w `at`, 5×13 px) kamienny skarbiec pod frontonem,
## z kolumnami i okutymi drzwiami ze złotym zamkiem, a przed nim dwie skrzynie pełne monet. Wszystkie piksele kryją rysunek lady.
static func _draw_bank_vault(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["kmmmk", "lnnnl", "lOGOl", "lOgOl", "kkkkk"] as Array[String])
	for y: int in [6, 10]:
		HouseKit.stamp(img, at + Vector2i(0, y), ["lllll", "lGGgl", "lllll"] as Array[String])


## Rekwizyt rodzaju na ziemi z góry (#667), od lewego górnego rogu `at`, zwykle 5 px szerokości. `big` to wersja
## dla poziomów 4–5 (więcej towaru). Rysunki z map znaków HouseKit.stamp, skupiska co najmniej 2 px.
static func _draw_prop(img: Image, kind: int, at: Vector2i, big: bool, size: Vector2i) -> void:
	match kind:
		BuildingTypes.Kind.HUNTER:
			# futra rozwieszone na żerdzi, pod nimi pieniek do oprawiania
			HouseKit.stamp(img, at, ["bbbbb", "hh.jh", "jh.jj", "j...j"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(0, 6), [".dd.", "dcml", ".cc."] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 10), ["bbbbb", "jh.hh", "jj.hj"] as Array[String])
		BuildingTypes.Kind.TANNERY:
			# rama z rozpiętą skórą i kadź z garbnikiem
			HouseKit.stamp(img, at, ["bbbbb", "bhhjb", "bhjjb", "bjhhb", "bhhjb", "bbbbb"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 8), [".bbb.", "bjjjb", "bjhjb", "bjjjb", ".bbb."] as Array[String])
			else:
				HouseKit.stamp(img, at + Vector2i(0, 8), [".bb.", "bjjb", "bjjb", ".bb."] as Array[String])
		BuildingTypes.Kind.LEATHERWORKER:
			# skórzana zbroja na stojaku, na wyższych poziomach tarcza obita skórą
			HouseKit.stamp(img, at, [".hh..", "jhhhj", "jhhhj", ".jjj.", ".bb.."] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 7), [".jj.", "jhAj", "jAhj", ".jj."] as Array[String])
		BuildingTypes.Kind.POLEARM:
			# drzewca z grotami złożone na kozłach (pod długim warsztatem)
			var length := mini(size.x - 2, 12)
			var pole: Array[String] = ["a" + ".".repeat(length - 2) + "a", "d".repeat(length - 2) + "nm", "c".repeat(length - 2) + "ml"]
			HouseKit.stamp(img, at, pole)
			if big:
				HouseKit.stamp(img, at + Vector2i(1, 2), ["d".repeat(length - 3) + "nm", "c".repeat(length - 3) + "ml"] as Array[String])
		BuildingTypes.Kind.BOWSTRING:
			# cięciwy schnące między dwoma kołkami
			var rows: Array[String] = ["bb.bb"]
			for i in (4 if big else 2):
				rows.append_array(["b444b", "b...b"] as Array[String])
			rows.append("bb.bb")
			HouseKit.stamp(img, at, rows)
		BuildingTypes.Kind.ROPEMAKER:
			# lina skręcana między dwoma słupkami pod długą szopą (#819), obok zwój gotowej liny; wyżej dwie liny naraz
			var strands: Array[String] = ["b343434b"]
			if big:
				strands.append("b434343b")
			var rows: Array[String] = ["b......b"]
			rows.append_array(strands)
			rows.append("a......a")
			HouseKit.stamp(img, at, rows)
			HouseKit.stamp(img, at + Vector2i(9, 0), [".33.", "3443", ".33."] as Array[String])
		BuildingTypes.Kind.BOWYER:
			# stojak z łukami, na wyższych poziomach stos drzewc na łuki
			HouseKit.stamp(img, at, ["aaaaa", "d4.d4", "c4.c4", "c4.c4", "c4.c4", "d4.d4", "aaaaa"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 9), ["dddd", "cccc"] as Array[String])
		BuildingTypes.Kind.FLETCHER:
			# beczka strzał z lotkami i pieniek do strugania
			HouseKit.stamp(img, at, [".bb.", "b44b", "bAAb", ".bb."] as Array[String])
			HouseKit.stamp(img, at + Vector2i(1, 6), [".dd", "dcc"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 9), [".bb.", "bAAb", "b44b", ".bb."] as Array[String])
		BuildingTypes.Kind.SADDLER:
			# siodło z czaprakiem na koźle, na wyższych poziomach drugie
			HouseKit.stamp(img, at, ["a...a", "jhhhj", "hAAAh", "jhhhj", "a...a"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 7), ["a...a", "jhhhj", "jjhjj", "a...a"] as Array[String])
		BuildingTypes.Kind.TAR_KILN:
			# beczki ze smołą (jedna otwarta)
			HouseKit.stamp(img, at + Vector2i(0, 4), [".bb.", "bOOb", "bOab", ".bb."] as Array[String])
			HouseKit.stamp(img, at + Vector2i(1, 8), [".bb.", "bccb", "bccb", ".bb."] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 12), [".bb.", "bccb", ".bb."] as Array[String])
		BuildingTypes.Kind.FISHER:
			# sieć rozpięta na żerdziach, ryby, na wyższych poziomach łódka
			HouseKit.stamp(img, at, ["b.b.b", "44444", "b.b.b", "44444", "b.b.b"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(1, 6), ["Www", ".WW"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 9), [".cc.", "cbbc", "cbbc", "cbbc", ".cc."] as Array[String])
		BuildingTypes.Kind.STABLE:
			# wybieg z płotem i koniem przed stajnią, stóg siana przy szczycie
			var paddock := Rect2i(1, size.y - 6, size.x - 2, 6)
			_fence(img, paddock)
			_draw_horse(img, Vector2i(size.x / 2 - 4, paddock.position.y + 2), Palette.HIDE[1])
			if big:
				_draw_horse(img, Vector2i(size.x / 2 + 3, paddock.position.y + 1), Palette.TIMBER[3])
			HouseKit.stamp(img, at, ["44.", "334", ".33"] as Array[String])
		BuildingTypes.Kind.BARRACKS:
			# słomiany manekin na słupie, na wyższych poziomach z tarczą
			HouseKit.stamp(img, at, [".33.", "3443", "b33b", ".bb."] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 5), ["dcd", "cAc", "dcd"] as Array[String])
		BuildingTypes.Kind.WARBAND_HOUSE:
			# tarcze drużyny w rzędzie (na wyższych poziomach dwa rzędy)
			for row in (2 if big else 1):
				HouseKit.stamp(img, at + Vector2i(0, row * 4), ["dcdc.", "cAcAc", "dcdc."] as Array[String])
		BuildingTypes.Kind.ARCHERY_RANGE:
			# słomiana tarcza strzelnicza z czerwonym środkiem, na wyższych poziomach druga
			HouseKit.stamp(img, at, [".33.", "3AA3", "3AA3", ".33."] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 6), [".33.", "3AA3", "3AA3", ".33."] as Array[String])
		BuildingTypes.Kind.SIEGE_WORKSHOP:
			# rama machiny na czterech kołach z ramieniem wyrzutni (#662), na wyższych poziomach belki i kamienie
			HouseKit.stamp(img, at, ["Oa.aO", "cdddc", ".bdb.", ".bdb.", "cdddc", "Oa.aO"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 8), ["dddd", "cccc", ".kl.", "klmk"] as Array[String])
		BuildingTypes.Kind.TAVERN:
			# stół z dwoma kuflami i beczka miodu przed Karczmą (#525), na wyższych poziomach druga beczka
			HouseKit.stamp(img, at, ["ddddd", "dGdGd", "d4d4d", "aaaaa"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(0, 5), [".bb.", "bccb", "bccb", ".bb."] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(1, 10), [".bb.", "bccb", ".bb."] as Array[String])
		BuildingTypes.Kind.TAX_COLLECTOR:
			# stół poborcy z okutą skrzynią na złoto i stosikami monet (#372), bez poziomów
			HouseKit.stamp(img, at, ["ddddd", "dcGcd", "dbgbd", "ddddd"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(0, 5), ["g.G.g", "G.g.G", "aaaaa"] as Array[String])
		BuildingTypes.Kind.GOLD_MINE:
			# wylot sztolni w kamieniu z obudową z belek (#1036), przed nim taczka z urobkiem i bryłkami złota; na
			# wyższych poziomach druga taczka
			HouseKit.stamp(img, at, ["kdddk", "kdOdk", "mdOdm", "mlllm"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(0, 5), ["bGGgb", "baaab", ".O.O."] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 9), ["bGgGb", "baaab", ".O.O."] as Array[String])
		BuildingTypes.Kind.GOLD_FOUNDRY:
			# murowany piec z żarem i tyglem płynnego złota (#1038), przed nim forma z odlanymi sztabami; na wyższych
			# poziomach druga forma
			HouseKit.stamp(img, at, ["k.G.k", "kmGmk", "kOrOk", "mrgrm", "lllll"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(0, 6), ["ddddd", "dGdGd", "ddddd"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 10), ["ddddd", "dGdGd", "ddddd"] as Array[String])
		BuildingTypes.Kind.EXCHANGE:
			# lada kantora z wagą szalkową i stosikami monet (#1040), przed nią okuta skrzynia na złoto; na wyższych
			# poziomach druga skrzynia
			HouseKit.stamp(img, at, ["..O..", "GOOOg", "G.O.g", "ddddd", "dbbbd"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(0, 6), ["kkkkk", "kGkgk", "kkkkk"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 10), ["kkkkk", "kgkGk", "kkkkk"] as Array[String])
		BuildingTypes.Kind.SCOUT_HOUSE:
			# czatownia na żerdziach: pomost z rogiem sygnałowym, na wyższych poziomach z proporcem
			HouseKit.stamp(img, at, ["ddddd", "dcccd", "dcbcd", "ddddd"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(1, 5), ["444"] as Array[String])
			if big:
				PixelCanvas.pennant(img, at + Vector2i(0, 7), Palette.ACCENT)
		BuildingTypes.Kind.SEAL_HOUSE:
			# stół z planem umocnień: pierścień z luką na czerwono (#199)
			HouseKit.stamp(img, at, ["ddddd", "dqqqd", "dqbAd", "dqqqd", "ddddd"] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 6), ["bbbb", "..AA"] as Array[String])
		BuildingTypes.Kind.WAREHOUSE:
			# skrzynie i worki zboża, na wyższych poziomach druga skrzynia i beczka
			HouseKit.stamp(img, at, ["dddc", "cbbc", "cbbc"] as Array[String])
			HouseKit.stamp(img, at + Vector2i(0, 4), [".qq.", "qqpq", ".pp."] as Array[String])
			if big:
				HouseKit.stamp(img, at + Vector2i(0, 8), ["dddc", "cbbc", "cbbc"] as Array[String])
				HouseKit.stamp(img, at + Vector2i(1, 12), [".bb.", "bccb", ".bb."] as Array[String])


## Płot wybiegu z góry: żerdzie po obwodzie `r` (bez boku od stajni), słupki co 3 px.
static func _fence(img: Image, r: Rect2i) -> void:
	for x in range(r.position.x, r.end.x):
		PixelCanvas.px(img, x, r.end.y - 1, Palette.TIMBER[0] if (x - r.position.x) % 3 == 0 else Palette.TIMBER[2])
	for y in range(r.position.y, r.end.y):
		for x: int in [r.position.x, r.end.x - 1]:
			PixelCanvas.px(img, x, y, Palette.TIMBER[0] if (y - r.position.y) % 3 == 0 else Palette.TIMBER[2])


## Okrąg z góry w prostokącie (koło przybliżone ściętymi rogami): obwódka `rim`, środek `fill`.
static func _ring(img: Image, r: Rect2i, rim: Color, fill: Color) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var ex := x == r.position.x or x == r.end.x - 1
			var ey := y == r.position.y or y == r.end.y - 1
			if ex and ey:
				continue
			PixelCanvas.px(img, x, y, rim if ex or ey else fill)


## Koń z góry, 5×2 px (bokiem, głową na wschód): tułów, ciemna grzywa i ogon.
static func _draw_horse(img: Image, at: Vector2i, coat: Color) -> void:
	PixelCanvas.rect(img, Rect2i(at.x, at.y, 4, 2), coat)
	PixelCanvas.px(img, at.x + 4, at.y, coat)
	PixelCanvas.px(img, at.x + 3, at.y, Palette.TIMBER[0])  # grzywa
	PixelCanvas.px(img, at.x - 1, at.y + 1, Palette.TIMBER[0])  # ogon


## Wieża grodowa (2×2, donżon epoki I, #120) z góry: najwyższa budowla zamku i cel każdego ataku.
## Poziomy: 1 wieża pod dachem namiotowym na ziemnej podmurówce, 2 większa, 3 z gankiem (hurdycją)
## z desek wokół dachu, 4 z wyższym dachem i belkami ganku, 5 z flagą i proporcem. Od południa pod okapem
## lico z bali z drzwiami i dwoma oknami, jak fasady domów (ADR 0067).
static func _draw_keep(img: Image, level: int) -> void:
	var w := img.get_width()
	for y in range(1, w - 1):
		for x in range(1, w - 1):
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[2], Palette.EARTH[1]))
	if level >= 3:
		PixelCanvas.deck(img, Rect2i(2, 2, w - 4, w - 4), false, Palette.TIMBER, 23)
		if level >= 4:
			for c: Vector2i in [Vector2i(2, 2), Vector2i(w - 3, 2), Vector2i(2, w - 3), Vector2i(w - 3, w - 3)]:
				PixelCanvas.px(img, c.x, c.y, Palette.TIMBER[0])
	var roof: Array[int] = [8, 10, 10, 12, 12]
	var rs := roof[level - 1]
	var o := (w - rs) / 2
	HouseKit.roof(img, Rect2i(o, o - 1, rs, rs), HouseKit.Roof.HIP, Palette.TIMBER, HouseKit.Tex.BOARD, false, 23 + level)
	# lico od południa: ściana z bali pod okapem z drzwiami i oknami (ADR 0067)
	HouseKit.facade(img, o + 1, o - 1 + rs, rs - 2, [rs / 2 - 2] as Array[int], [0, rs - 3] as Array[int],
			HouseKit.board_wall())
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w / 2, w / 2 - 2), Palette.ACCENT)
		PixelCanvas.rect(img, Rect2i(2, w / 2, 1, 3), Palette.ACCENT)


## Fałszywe stanowisko (2×2, #448) dla właściciela: fasada baszty zbita z desek, z zębami krenelażu i namalowanymi
## strzelnicami, z tyłu podparta zastrzałami i pusta w środku. Atakujący widzi zamiast niej basztę (CastleView.display_kind).
static func _draw_decoy(img: Image) -> void:
	var w := img.get_width()
	# rama na ziemi i zastrzały, które od tyłu trzymają fasadę
	PixelCanvas.rect(img, Rect2i(2, 2, w - 4, 1), Palette.TIMBER[1])
	for x: int in [3, w - 5]:
		PixelCanvas.rect(img, Rect2i(x, 2, 2, 6), Palette.TIMBER[2])
	for i in 4:
		PixelCanvas.px(img, 6 + i, 3 + i, Palette.TIMBER[3])
		PixelCanvas.px(img, w - 7 - i, 3 + i, Palette.TIMBER[1])
	# fasada: pionowe deski z zębami u góry
	PixelCanvas.deck(img, Rect2i(1, 7, w - 2, w - 8), true, Palette.TIMBER, 31)
	for x in range(1, w - 1, 4):
		PixelCanvas.rect(img, Rect2i(x, 5, 2, 2), Palette.TIMBER[3])
	# poprzeczne listwy i strzelnice namalowane na deskach
	PixelCanvas.rect(img, Rect2i(1, 8, w - 2, 1), Palette.TIMBER[1])
	PixelCanvas.rect(img, Rect2i(1, w - 3, w - 2, 1), Palette.TIMBER[1])
	for x: int in [4, w - 6]:
		PixelCanvas.rect(img, Rect2i(x, 10, 2, 2), Palette.BUILDING_OUTLINE)


## Strażnica (2×2, #177) z góry: pomost z desek z balustradą, czatownia pod daszkiem namiotowym
## z proporcem i licem z desek od południa, kosz z ogniem sygnałowym w rogu i drabina od południa. Ma jeden poziom
## (BuildingTypes.has_levels), więc rysunek od niego nie zależy.
static func _draw_watchtower(img: Image) -> void:
	var w := img.get_width()
	PixelCanvas.deck(img, Rect2i(1, 1, w - 2, w - 3), true, Palette.TIMBER, 29)
	PixelCanvas.frame(img, Rect2i(1, 1, w - 2, w - 3), Palette.TIMBER[1])
	HouseKit.roof(img, Rect2i(4, 3, 8, 8), HouseKit.Roof.HIP, Palette.TIMBER, HouseKit.Tex.BOARD, false, 29)
	# lico czatowni od południa: ściana z desek ze strzelnicą pod okapem
	HouseKit.facade(img, 5, 11, 6, [] as Array[int], [] as Array[int], HouseKit.board_wall())
	PixelCanvas.rect(img, Rect2i(7, 11, 2, 2), Palette.BUILDING_OUTLINE)
	PixelCanvas.pennant(img, Vector2i(8, 5), Palette.ACCENT)
	# kosz z ogniem sygnałowym
	PixelCanvas.rect(img, Rect2i(11, 10, 2, 2), Palette.BUILDING_OUTLINE)
	PixelCanvas.px(img, 11, 10, Palette.ACCENT)
	PixelCanvas.px(img, 12, 11, Palette.WINDOW_GLOW[2])
	# drabina od południa
	for y in range(w - 3, w):
		PixelCanvas.px(img, 7, y, Palette.TIMBER[2])
		PixelCanvas.px(img, 9, y, Palette.TIMBER[2])
		if y % 2 == 0:
			PixelCanvas.px(img, 8, y, Palette.TIMBER[3])


## Pole lnu (3×2, #122, #340): zaorana ziemia z rzędami lnu (#667: bruzdy z ubitej ziemi, len z rampy podłoża, żeby
## pole nie odcinało się od trawy). Poziomy: 1 mała grządka z siewkami, 2 całe pole w zielonych rzędach, 3 len kwitnie
## na szaroniebiesko, 4 snopki na skraju pola, 5 strach na wróble z czerwoną chustą.
static func _draw_flax_field(img: Image, level: int) -> void:
	var size := img.get_size()
	var field := Rect2i(1, 1, size.x - 2, size.y - 2) if level >= 2 else Rect2i(3, 4, 8, 7)
	var crop: Array[Color] = [Palette.TERRAIN_GRASS[3], Palette.TERRAIN_GRASS[5], Palette.TERRAIN_GRASS[6]]
	MvpBuildingArt._field(img, field, crop, 3, 19)
	for y in range(field.position.y, field.end.y, 3):
		for x in range(field.position.x, field.end.x):
			if level == 1 and (x >> 1) % 2 != 0:
				PixelCanvas.px(img, x, y, Palette.YARD[0])  # siewki co kilka pikseli
			elif level >= 3 and PixelCanvas.hash2(x >> 1, y, 21) % 3 == 0:
				PixelCanvas.px(img, x, y, Palette.TERRAIN_WATER[4])  # kwiat lnu
	if level >= 4:
		for sx: int in [2, 5]:
			MvpBuildingArt._sheaf(img, Vector2i(sx, 2))
	if level == 5:
		# strach na wróble z góry: kapelusz ze słomy, ramiona z żerdzi i chusta
		HouseKit.stamp(img, Vector2i(size.x - 7, 4), ["..34.", "bb33b", "..AA.", "..b..", "..a.."] as Array[String])


# --- Plac budowy -----------------------------------------------------------------------------

## Plac budowy (poziom 0) z góry: ubita ziemia na kratkach budynku, belki fundamentu po obwodzie,
## słupy rusztowania w rogach z poprzeczką i stos bali. Umocnienia dostają ziemię na kształcie
## odcinka i rzadkie paliki, więc plac budowy też łączy się z sąsiadami. Przy wale albo palisadzie (`lean`, #940)
## plac nie ma odstępu od strony muru, więc okap (eave_image) dociąga jego belkę do lica muru jak przy gotowym budynku.
static func _draw_site(img: Image, kind: int, mask: int, lean: int = Lean.NONE) -> void:
	if BuildingTypes.is_wall(kind):
		var f := wall_shape(mask, wall_thickness(kind))
		for y in CELL:
			for x in CELL:
				if not _on(f, x, y):
					continue
				PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[2], Palette.EARTH[1]))
				if (x + 2 * y) % 5 == 0:
					PixelCanvas.px(img, x, y, Palette.TIMBER[3])
		return
	var sz := img.get_size()
	var lot := Rect2i(1, 1, sz.x - 2, sz.y - 2)
	var dir := lean_dir(lean)
	lot = lot.grow_individual(int(dir.x < 0), int(dir.y < 0), int(dir.x > 0), int(dir.y > 0))
	for y in range(lot.position.y, lot.end.y):
		for x in range(lot.position.x, lot.end.x):
			var edge := x == lot.position.x or x == lot.end.x - 1 or y == lot.position.y or y == lot.end.y - 1
			var col := PixelCanvas.dither(x, y, Palette.EARTH[2], Palette.EARTH[1])
			if edge:
				col = Palette.TIMBER[2] if (x + y) % 3 != 0 else Palette.TIMBER[1]
			PixelCanvas.px(img, x, y, col)
	# rusztowanie: słupy w rogach placu i poprzeczka wzdłuż północnego boku
	for c: Vector2i in [lot.position + Vector2i(1, 1), Vector2i(lot.end.x - 2, lot.position.y + 1)]:
		PixelCanvas.px(img, c.x, c.y, Palette.TIMBER[3])
	for x in range(lot.position.x + 2, lot.end.x - 2):
		PixelCanvas.px(img, x, lot.position.y + 1, Palette.TIMBER[2])
	if lot.size.x >= 8 and lot.size.y >= 6:
		PixelCanvas.log_pile(img, Rect2i(lot.position.x + 2, lot.end.y - 4, 4, 2))


## Czy budynek dostaje obrys i światło (#150). Umocnienia, brama i baszty (is_tower) łączą się z sąsiednimi
## odcinkami muru, więc obrys rysowałby kreskę na styku: one go nie mają. Fosa sucha (#35) i wodna (#446) też nie,
## bo sąsiednie odcinki fosy tworzą jeden rów. Częstokół (#390) też nie: sąsiednie kratki to jeden pas zasieków, jak
## Stok (#1085) i Droga kryta (#1257).
static func has_outline(kind: int) -> bool:
	return not (BuildingTypes.is_wall_line(kind) or kind == BuildingTypes.Kind.GATE or BuildingTypes.is_tower(kind)
			or BuildingTypes.is_moat(kind) or kind in [BuildingTypes.Kind.STAKES, BuildingTypes.Kind.GLACIS,
			BuildingTypes.Kind.COVERED_WAY])


## Obrys i światło z lewej góry (#150): przezroczysty piksel przy sylwetce dostaje kolor `outline`
## (od #667 wszystkie budynki: Palette.BUILDING_OUTLINE),
## a piksel sylwetki odsłonięty od lewej albo od góry rozjaśnia się o stopień w swojej rampie.
## Działa na kopii kanału alfa, więc obrys nie liczy się jako sylwetka przy rozjaśnianiu.
static func _outline_and_light(img: Image, outline: Color = Palette.BUILDING_OUTLINE) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var solid := PackedByteArray()
	solid.resize(w * h)
	for i in w * h:
		solid[i] = 1 if data[i * 4 + 3] == 255 else 0
	var lighter := _lighter_map()
	for y in h:
		for x in w:
			var i := y * w + x
			if solid[i] == 1:
				var open_left := x == 0 or solid[i - 1] == 0
				var open_top := y == 0 or solid[i - w] == 0
				if open_left or open_top:
					var col := img.get_pixel(x, y)
					var up: Color = lighter.get(col.to_rgba32(), col)
					if up != col:
						img.set_pixel(x, y, up)
			elif (x > 0 and solid[i - 1] == 1) or (x < w - 1 and solid[i + 1] == 1) \
					or (y > 0 and solid[i - w] == 1) or (y < h - 1 and solid[i + w] == 1):
				img.set_pixel(x, y, outline)


## Kolor o stopień jaśniejszy w rampie palety (trawa, drewno, ziemia, strzecha, woda).
static func _lighter_map() -> Dictionary:
	var pairs: Array[Array] = [
		[Palette.GRASS[0], Palette.GRASS[1]], [Palette.GRASS[1], Palette.GRASS[2]], [Palette.GRASS[2], Palette.GRASS[3]],
		[Palette.WOOD[0], Palette.WOOD[1]], [Palette.WOOD[1], Palette.WOOD[2]], [Palette.WOOD[2], Palette.WOOD[3]],
		[Palette.THATCH[0], Palette.THATCH[1]], [Palette.THATCH[1], Palette.THATCH[2]],
		[Palette.WATER[0], Palette.WATER[1]], [Palette.WATER[1], Palette.WATER[2]],
		[Palette.SHINGLE[0], Palette.SHINGLE[1]], [Palette.SHINGLE[1], Palette.SHINGLE[2]],
		[Palette.STONE[0], Palette.STONE[1]], [Palette.STONE[1], Palette.STONE[2]],
		[Palette.LIMESTONE[0], Palette.LIMESTONE[1]], [Palette.LIMESTONE[1], Palette.LIMESTONE[2]],
		[Palette.LIMESTONE[2], Palette.LIMESTONE[3]],
		[Palette.ROOF_TILE_RED[0], Palette.ROOF_TILE_RED[1]], [Palette.ROOF_TILE_RED[1], Palette.ROOF_TILE_RED[2]],
		[Palette.GREY_STONE[0], Palette.GREY_STONE[1]], [Palette.GREY_STONE[1], Palette.GREY_STONE[2]],
		[Palette.GREY_STONE[2], Palette.GREY_STONE[3]],
		[Palette.SLATE[0], Palette.SLATE[1]], [Palette.SLATE[1], Palette.SLATE[2]],
		[Palette.SHADOW, Palette.WOOD[0]],
		[Palette.BUILDING_OUTLINE, Palette.TIMBER[0]],
		[Palette.PLASTER[0], Palette.PLASTER[1]], [Palette.HIDE[0], Palette.HIDE[1]],
	]
	for ramp: Array[Color] in [Palette.TIMBER, Palette.ROOF_THATCH, Palette.ROOF_SHINGLE, Palette.ROOF_MANOR, Palette.MASONRY,
			Palette.YARD, Palette.TERRAIN_GRASS, Palette.ROOF_GONT, Palette.STONE_DARK, Palette.LIMESTONE_DARK,
			Palette.ROOF_TILE_DARK, Palette.STONE_COLD, Palette.ROOF_SLATE]:
		for i in ramp.size() - 1:
			pairs.append([ramp[i], ramp[i + 1]])
	var out := {}
	for pr in pairs:
		out[(pr[0] as Color).to_rgba32()] = pr[1]
	return out


## Cień rzucany na trawę (#150): sylwetka przesunięta o `offset` w prawo i w dół (światło z lewej
## góry), w kolorze cienia z przezroczystością. Budynek rysuje się na nim, więc widać tylko pasek
## po prawej i u dołu.
static func shadow_image(img: Image, offset: Vector2i) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	# natywne kopiowanie przez maskę sylwetki (szybkie przy setkach wariantów w warm_up)
	var solid := Image.create(w, h, false, Image.FORMAT_RGBA8)
	solid.fill(Color(Palette.SHADOW, SHADOW_ALPHA))
	var out := Image.create(w + offset.x, h + offset.y, false, Image.FORMAT_RGBA8)
	out.blit_rect_mask(solid, img, Rect2i(Vector2i.ZERO, img.get_size()), offset)
	return out


## Przesunięcie cienia na południowy wschód: im wyższa budowla, tym dłuższy cień. Niskie odcinki
## muru, pola, studnia i kamieniołom rzucają krótki cień, wieże i donżon najdłuższy, a fosa żadnego.
static func shadow_offset(kind: int) -> Vector2i:
	if BuildingTypes.is_moat(kind) or kind in [BuildingTypes.Kind.STAKES, BuildingTypes.Kind.GLACIS,
			BuildingTypes.Kind.COVERED_WAY]:
		# rów nie rzuca cienia (#35, #446), niskie pale Częstokołu (#390) mają własny, a Stok (#1085) i Droga kryta (#1257)
		# schodzą do ziemi
		return Vector2i.ZERO
	if BuildingTypes.is_wall_line(kind) or kind in [BuildingTypes.Kind.FLAX_FIELD, BuildingTypes.Kind.FARM,
			BuildingTypes.Kind.WELL, BuildingTypes.Kind.QUARRY, BuildingTypes.Kind.MARKET,
			BuildingTypes.Kind.NOTICE_BOARD, BuildingTypes.Kind.BASTION, BuildingTypes.Kind.REDOUBT,
			BuildingTypes.Kind.LUNETTE, BuildingTypes.Kind.RAVELIN]:
		return Vector2i(1, 1)
	if BuildingTypes.is_tower(kind) or kind in [BuildingTypes.Kind.KEEP, BuildingTypes.Kind.WATCHTOWER,
			BuildingTypes.Kind.SIGNAL_TOWER]:
		return Vector2i(3, 3)
	return Vector2i(2, 2)


# --- Stan ---------------------------------------------------------------------------------

## Cztery stany zniszczeń. Pęknięcia: ciemne rysy z hash2. Wyrwa: pęknięcia plus wyłom
## w sylwetce (w umocnieniach rysuje go już _wall_heights). Gruz: zostaje rumowisko na kratkach
## budynku, z kamienia budowli epoki III (`level` 11–15, ADR 0026). Wzór jest deterministyczny, więc ten sam
## stan zawsze wygląda tak samo.
static func _apply_state(img: Image, kind: int, state: int, mask: int, level: int = 0) -> void:
	# Węglarz (#462) rysuje się w AgeIiiBuildingArt, ale jest z drewna: gruz z belek, nie z wapienia
	var stone := AgeIiiBuildingArt.draws(kind, level) and kind != BuildingTypes.Kind.CHARCOAL_BURNER
	# murowana Kaplica (#391) od poziomu 6
	stone = stone or (kind == BuildingTypes.Kind.CHAPEL and Ages.of_level(level) >= 1) or kind == BuildingTypes.Kind.CASEMATE \
			or kind == BuildingTypes.Kind.SLUICE or kind == BuildingTypes.Kind.BARBICAN or kind == BuildingTypes.Kind.HEADQUARTERS \
			or kind == BuildingTypes.Kind.CASEMATE_STORE
	match state:
		BuildingTypes.State.CRACKED:
			_draw_cracks(img, kind)
		BuildingTypes.State.BREACHED:
			if not BuildingTypes.is_wall(kind):
				_carve_breach(img, kind)
			_draw_cracks(img, kind)
		BuildingTypes.State.RUBBLE:
			# Pomost strzelecki (#389) leży w linii wału, więc jego gruz też łączy się z sąsiadami
			if BuildingTypes.is_wall_line(kind):
				_wall_rubble(img, kind, mask, level)
			else:
				_building_rubble(img, kind, stone, Ages.of_level(level))


static func _opaque(img: Image, x: int, y: int) -> bool:
	return img.get_pixel(x, y).a == 1.0


## Górny nieprzezroczysty piksel kolumny albo -1 dla pustej kolumny.
static func _column_top(img: Image, x: int) -> int:
	for y in img.get_height():
		if _opaque(img, x, y):
			return y
	return -1


## Rysy: z punktów wybranych przez hash2 spośród pikseli budynku, co krok o piksel w dół i w bok
## albo prosto. Malują tylko istniejące piksele budynku, więc nie wychodzą poza jego sylwetkę.
static func _draw_cracks(img: Image, kind: int) -> void:
	var sz := img.get_size()
	var solid: Array[Vector2i] = []
	for y in sz.y:
		for x in sz.x:
			if _opaque(img, x, y):
				solid.append(Vector2i(x, y))
	if solid.is_empty():
		return
	var wall := BuildingTypes.is_wall(kind)
	var count := 2 if wall else 3
	var length := 3 if wall else 6
	for n in count:
		# punkty startu rozłożone po całej sylwetce, żeby rysy się nie nakładały
		var p := solid[(PixelCanvas.hash2(n, 7, 51 + kind) % maxi(1, solid.size() / count) + n * solid.size() / count) % solid.size()]
		for step in length:
			if p.x >= 0 and p.y >= 0 and p.x < sz.x and p.y < sz.y and _opaque(img, p.x, p.y):
				img.set_pixel(p.x, p.y, Palette.SHADOW)
			p += Vector2i(PixelCanvas.hash2(n, step, 53 + kind) % 3 - 1, 1)


## Dwa wyłomy od północnej krawędzi budynku (zapadnięty dach, wyrwa w pomoście): kolumny ścięte
## o 4–6 px z postrzępionym dnem i ciemną krawędzią przełomu. Wyłomy leżą w środkowej części
## sylwetki i nie ścinają więcej niż połowy kolumny (w niskich co najmniej piksel).
static func _carve_breach(img: Image, kind: int) -> void:
	var sz := img.get_size()
	var tops := PackedInt32Array()
	var bottoms := PackedInt32Array()
	for x in sz.x:
		var top := _column_top(img, x)
		tops.append(top)
		var bottom := top
		if top >= 0:
			for y in range(sz.y - 1, top - 1, -1):
				if _opaque(img, x, y):
					bottom = y
					break
		bottoms.append(bottom)
	var span := _opaque_span(tops)
	var inner := maxi(1, (span.y - span.x + 1) / 2)
	for n in 2:
		var w := 3 + PixelCanvas.hash2(n, 0, 41 + kind) % 2
		var start := clampi(span.x + inner / 2 - 1 + PixelCanvas.hash2(n, 1, 41 + kind) % inner, 0, sz.x - w)
		var depth := 4 + PixelCanvas.hash2(n, 2, 41 + kind) % 3
		for x in range(start, start + w):
			if tops[x] < 0:
				continue
			var d := mini(depth - PixelCanvas.hash2(x, n, 43 + kind) % 2, maxi(1, (bottoms[x] - tops[x] + 1) / 2))
			for y in range(tops[x], tops[x] + d):
				img.set_pixel(x, y, Color(Palette.SHADOW, 0.0))
			var edge := tops[x] + d
			if d > 0 and edge < sz.y and _opaque(img, x, edge):
				img.set_pixel(x, edge, Palette.SHADOW)


## Barwy gruzu: kamień epoki `age` (age_stone) z ziemią dla kamiennych budowli (`stone`), ziemia dla wału, drewno z ziemią
## dla reszty.
static func _rubble_color(kind: int, x: int, y: int, stone: bool = false, age: int = 2) -> Color:
	var h := PixelCanvas.hash2(x, y, 73 + kind)
	if stone:
		var ramp := age_stone(maxi(age, 1))
		var rocks: Array[Color] = [ramp[0], ramp[1], ramp[2], Palette.YARD[1], Palette.BUILDING_OUTLINE]
		return rocks[h % rocks.size()]
	if kind == BuildingTypes.Kind.RAMPART:
		var earth: Array[Color] = [Palette.YARD[0], Palette.YARD[1], Palette.YARD[2]]
		return earth[h % earth.size()]
	var debris: Array[Color] = [Palette.TIMBER[0], Palette.TIMBER[1], Palette.TIMBER[2], Palette.EARTH[1], Palette.BUILDING_OUTLINE]
	return debris[h % debris.size()]


## Gruz umocnienia: rumowisko dokładnie na kształcie odcinka, więc też się łączy z sąsiadami.
## Z palisady zostają leżące pale, z kamiennego odcinka epoki III (`level` 11–15) ciosy.
static func _wall_rubble(img: Image, kind: int, mask: int, level: int = 0) -> void:
	# Węglarz (#462) rysuje się w AgeIiiBuildingArt, ale jest z drewna: gruz z belek, nie z wapienia
	var stone := AgeIiiBuildingArt.draws(kind, level) and kind != BuildingTypes.Kind.CHARCOAL_BURNER
	var f := wall_shape(mask, wall_thickness(kind, level))
	img.fill(Color(Palette.SHADOW, 0.0))
	for y in CELL:
		for x in CELL:
			if not _on(f, x, y):
				continue
			var col := _rubble_color(kind, x, y, stone, Ages.of_level(level))
			if kind == BuildingTypes.Kind.PALISADE and not stone and PixelCanvas.hash2(x, y, 79 + kind) % 4 == 1:
				col = Palette.TIMBER[1]
			PixelCanvas.px(img, x, y, col)


## Pierwsza i ostatnia niepusta kolumna (x, y) według wierzchów kolumn.
static func _opaque_span(tops: PackedInt32Array) -> Vector2i:
	var span := Vector2i(-1, -1)
	for x in tops.size():
		if tops[x] >= 0:
			if span.x < 0:
				span.x = x
			span.y = x
	return span


## Gruz budynku wielokratkowego z góry: rumowisko na zajmowanej części kratek (gęstsze w środku,
## na skraju rozrzucone szczątki) i kilka osmalonych belek leżących w poprzek. `stone`: rumowisko z wapienia.
static func _building_rubble(img: Image, kind: int, stone: bool = false, age: int = 2) -> void:
	var used := img.get_used_rect()
	img.fill(Color(Palette.SHADOW, 0.0))
	if not used.has_area():
		return
	var c := used.get_center()
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var far := absi(x - int(c.x)) * 2 > used.size.x - 3 or absi(y - int(c.y)) * 2 > used.size.y - 3
			if far and PixelCanvas.hash2(x, y, 71 + kind) % 3 != 0:
				continue
			img.set_pixel(x, y, _rubble_color(kind, x, y, stone, age))
	for n in 3:
		var y := used.position.y + 1 + PixelCanvas.hash2(n, 3, 77 + kind) % maxi(1, used.size.y - 2)
		var x0 := used.position.x + PixelCanvas.hash2(n, 4, 77 + kind) % maxi(1, used.size.x / 2)
		var length := 3 + PixelCanvas.hash2(n, 5, 77 + kind) % 4
		for i in length:
			PixelCanvas.px(img, x0 + i, y, Palette.TIMBER[0] if i == length - 1 else Palette.TIMBER[1])
