extends TestCase
## Perki wikingów (#1213, ADR 0192): Jarl (lekka piechota w ataku +1 szybkości, własne mury i brama -10% wytrzymałości),
## Konung (ciężka piechota -15% obrażeń od strzał, własna klasa strzelecka -10% obrażeń) i brak ostrokołu przed epoką III
## w budowie, uszczelnianiu i samouczku. Ta sama bitwa z tym samym wikingiem daje zawsze ten sam przebieg.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := BuildQueue.Result
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const REPLAY := preload("res://tests/test_replay.gd")
const PALISADE_SQL := "res://supabase/migrations/20270506110000_viking_perks.sql"


## Dwór III.1 z kawałkiem umocnień nad nim; władca obrońcy z siatki.
func _battle(defender_ruler: String = "", attackers: Array = [[U.AXE_WARRIOR, 4]], defenders: Array = [[U.AXE_WARRIOR, 4]],
		seed_value: int = 1) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.ruler = defender_ruler
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 11)
	var y := grid.buildings[objective].position.y - 4
	var x := grid.buildings[objective].position.x
	var i := 0
	for kind: int in [K.RAMPART, K.PALISADE, K.GATE, K.TOWER, K.MOUND]:
		var id := grid.place(Rect2i(Vector2i(x + i, y), Vector2i.ONE), kind, 11)
		assert_true(id != 0, "umocnienie %d stoi" % kind)
		i += 1
	grid.place(Rect2i(x + i, y, 1, 1), K.RAMPART, 11)
	assert_true(grid.place(Rect2i(x + i, y, 1, 1), K.PLATFORM, 11) != 0, "Pomost stoi na wale")
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _hp_of(b: Battle, kind: int) -> int:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id].max_hp
	return -1


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


func test_jarl_speed_only_for_light_attackers() -> bool:
	var army: Array = [[U.AXE_WARRIOR, 1], [U.SHIELDBEARER, 1], [U.ARCHER, 1], [U.RIDER, 1]]
	var plain := _battle("", army)
	var jarl := _battle("", army)
	jarl.set_ruler(SIDE.ATTACKER, Rulers.JARL)
	for i in plain.fighters.size():
		var f := jarl.fighters[i]
		var light := f.side == SIDE.ATTACKER and f.unit == U.AXE_WARRIOR
		assert_eq(jarl.step_of(f), plain.step_of(plain.fighters[i]) + (BattleConfig.SPEED_SUB_PER_TICK if light else 0),
				"%s strony %d" % [UnitTypes.unit_name(f.unit), f.side])
	var home := _battle(Rulers.JARL)
	assert_eq(home.step_of(_first(home, SIDE.DEFENDER)), plain.step_of(_first(_battle(), SIDE.DEFENDER)),
			"Jarl w obronie bez premii szybkości")
	return true


func test_jarl_walls_are_weaker() -> bool:
	var plain := _battle()
	var jarl := _battle(Rulers.JARL)
	for kind: int in [K.RAMPART, K.PALISADE, K.PLATFORM, K.GATE]:
		assert_eq(_hp_of(jarl, kind), _hp_of(plain, kind) * 9 / 10, "%s -10%%" % BuildingTypes.NAMES[kind])
	for kind: int in [K.TOWER, K.MOUND, K.MANOR]:
		assert_eq(_hp_of(jarl, kind), _hp_of(plain, kind), "%s bez zmian" % BuildingTypes.NAMES[kind])
	var attacker := _battle()
	attacker.set_ruler(SIDE.ATTACKER, Rulers.JARL)
	assert_eq(_hp_of(attacker, K.RAMPART), _hp_of(plain, K.RAMPART), "Jarl w ataku nie osłabia cudzych murów")
	# komendant liczy swoją premię od osłabionej wytrzymałości i jej nie kasuje
	var g := Generals.General.new()
	g.kind = Generals.Kind.CASTELLAN
	jarl.set_general(SIDE.DEFENDER, g)
	assert_eq(_hp_of(jarl, K.GATE), _hp_of(plain, K.GATE) * 9 / 10 * 11 / 10, "Kasztelan-komendant na osłabionej bramie")
	return true


## Strzał w ciężką piechotę Konunga: 85%, w ataku i w obronie; wręcz i w inne klasy bez zmian.
func test_konung_heavy_takes_less_from_shots() -> bool:
	for konung_side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		for c: Array in [[U.MUSKETEER, U.GAMBESON_WARRIOR, 85], [U.AXE_WARRIOR, U.GAMBESON_WARRIOR, 100],
				[U.MUSKETEER, U.AXE_WARRIOR, 100]]:
			var damage: Array[int] = []
			for ruler: String in ["", Rulers.KONUNG]:
				var home: String = ruler if konung_side == SIDE.DEFENDER else ""
				var shooter: Array = [[int(c[0]), 1]]
				var target: Array = [[int(c[1]), 1]]
				var b := _battle(home, target if konung_side == SIDE.ATTACKER else shooter,
						shooter if konung_side == SIDE.ATTACKER else target)
				if konung_side == SIDE.ATTACKER:
					b.set_ruler(SIDE.ATTACKER, ruler)
				var other: int = SIDE.DEFENDER if konung_side == SIDE.ATTACKER else SIDE.ATTACKER
				damage.append(b.unit_damage(_first(b, other), _first(b, konung_side)))
			assert_eq(damage[1], damage[0] * int(c[2]) / 100, "%s w %s, strona %d" % [UnitTypes.unit_name(int(c[0])),
					UnitTypes.unit_name(int(c[1])), konung_side])
	return true


## Własna klasa strzelecka Konunga: 90% w jednostki i w budynki, w ataku i w obronie; Oszczepnik (lekka) bez zmian.
func test_konung_ranged_class_is_weaker() -> bool:
	for c: Array in [[U.MUSKETEER, 90], [U.JAVELINEER, 100], [U.BALLISTA, 100]]:
		var unit := int(c[0])
		var name := UnitTypes.unit_name(unit)
		var plain := _battle("", [[unit, 1]], [[unit, 1]])
		var konung := _battle(Rulers.KONUNG, [[unit, 1]], [[unit, 1]])
		konung.set_ruler(SIDE.ATTACKER, Rulers.KONUNG)
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			var other: int = SIDE.DEFENDER if side == SIDE.ATTACKER else SIDE.ATTACKER
			assert_eq(konung.unit_damage(_first(konung, side), _first(konung, other)),
					plain.unit_damage(_first(plain, side), _first(plain, other)) * int(c[1]) / 100, "%s w jednostkę" % name)
		var gate: Battle.Structure = null
		for id: int in plain.structures:
			if plain.structures[id].kind == K.GATE:
				gate = plain.structures[id]
		assert_eq(konung.structure_hit(_first(konung, SIDE.ATTACKER), gate),
				plain.structure_hit(_first(plain, SIDE.ATTACKER), gate) * int(c[1]) / 100, "%s w bramę" % name)
	return true


## Ten sam seed i wiking po obu stronach: ten sam przebieg, a bez perka inny.
func test_battle_deterministic_with_each_perk() -> bool:
	var army: Array = [[U.AXE_WARRIOR, 4], [U.GAMBESON_WARRIOR, 4], [U.REFLEX_ARCHER, 4]]
	for id in Rulers.VIKINGS:
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			var traces: Array = []
			for i in 2:
				var b := _battle(id if side == SIDE.DEFENDER else "", army, army, 9)
				if side == SIDE.ATTACKER:
					b.set_ruler(side, id)
				assert_eq(b.ruler_of(side), id, "bitwa zna władcę %s" % id)
				traces.append(REPLAY._trace(b))
			assert_eq(traces[0], traces[1], "%s, strona %d: ten sam przebieg" % [id, side])
			assert_true(REPLAY._trace(_battle("", army, army, 9)) != traces[0], "%s, strona %d: perk zmienia bitwę" % [id, side])
	return true


func test_palisade_waits_for_age_three() -> bool:
	for id in Rulers.VIKINGS:
		for level: int in [1, 5, 6, 10]:
			assert_true(Rulers.forbids(id, K.PALISADE, level), "%s bez ostrokołu na poziomie %d" % [id, level])
		assert_true(not Rulers.forbids(id, K.PALISADE, 11), "%s: mur od epoki III" % id)
		assert_true(not Rulers.forbids(id, K.RAMPART, 1), "%s: wał od początku" % id)
	for id: String in ["", Rulers.DEFAULT, Rulers.WODZ]:
		assert_true(not Rulers.forbids(id, K.PALISADE, 1), "„%s” stawia ostrokół" % id)
	assert_eq(BuildConfig.build_ages(K.PALISADE, 10, null, Rulers.JARL), [] as Array[int], "epoki I i II: nic do wyboru")
	assert_eq(BuildConfig.build_ages(K.PALISADE, 16, null, Rulers.JARL), [2, 3] as Array[int], "epoka IV: od III")
	assert_eq(BuildConfig.build_ages(K.PALISADE, 16, null), [0, 1, 2, 3] as Array[int], "inni bez zmian")
	assert_eq(BuildConfig.build_ages(K.RAMPART, 10, null, Rulers.JARL), [0, 1] as Array[int], "wał bez zmian")
	return true


func _grid(manor: int, ruler: String) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.ruler = ruler
	grid.place(grid.manor_spot(64), K.MANOR, manor)
	return grid


func _manor(grid: BuildGrid) -> Rect2i:
	for id: int in grid.kinds:
		if grid.kinds[id] == K.MANOR:
			return grid.buildings[id]
	return Rect2i()


func test_queue_refuses_palisade() -> bool:
	for c: Array in [[1, -1, R.VIKING_WALL], [11, -1, R.VIKING_WALL], [11, 1, R.VIKING_WALL], [11, 2, R.OK]]:
		var grid := _grid(int(c[0]), Rulers.KONUNG)
		var cell := _manor(grid).position - Vector2i(0, 3)
		var e := Economy.new()
		e.amounts = [100000, 100000, 100000, 100000]
		var before := e.amounts.duplicate()
		var q := BuildQueue.new()
		assert_eq(q.order_build(grid, e, cell, K.PALISADE, 0, null, 1, false, int(c[1])), c[2],
				"Dwór %d, epoka budowy %d" % [int(c[0]), int(c[1])])
		assert_eq(e.amounts == before, c[2] != R.OK, "odmowa nic nie kosztuje")
	var q2 := BuildQueue.new()
	assert_eq(q2.message(R.VIKING_WALL), "Wiking: mur od epoki III", "komunikat odmowy")
	assert_true(PixelFont.text_width(q2.message(R.VIKING_WALL)) <= 200, "mieści się na pasku")
	return true


## Domknij w Kasztelanii stawia zwykły odcinek od poziomu 1, więc u wikinga zawsze wał.
func test_gap_is_sealed_with_rampart() -> bool:
	for ruler: String in ["", Rulers.JARL]:
		var grid := _grid(11, ruler)
		var c := _manor(grid).position - Vector2i(0, 3)
		grid.place(Rect2i(c, Vector2i.ONE), K.PALISADE, 11)
		grid.place(Rect2i(c + Vector2i(2, 0), Vector2i.ONE), K.PALISADE, 11)
		assert_eq(grid.wall_kind_for_gap(c + Vector2i(1, 0)), K.PALISADE if ruler.is_empty() else K.RAMPART,
				"luka w murze, władca „%s”" % ruler)
	return true


func test_tutorial_asks_for_rampart() -> bool:
	var goal: Array = []
	for g: Array in TutorialGoals.GOALS:
		if int(g[1]) == TutorialGoals.Check.WALLS:
			goal = g
	var grid := _grid(1, Rulers.JARL)
	assert_eq(TutorialGoals.goal_text(goal, grid), "Postaw 4 odcinki wału przy wrotach", "wiking: wał")
	assert_eq(TutorialGoals.goal_text(goal, _grid(1, "")), "Postaw 4 odcinki ostrokołu przy wrotach", "inni bez zmian")
	var y := _manor(grid).position.y - 3
	for i in 4:
		assert_true(not TutorialGoals.is_met(goal, grid, null, null), "po %d odcinkach jeszcze nie" % i)
		grid.place(Rect2i(Vector2i(_manor(grid).position.x + i, y), Vector2i.ONE), K.RAMPART, 1)
	assert_true(TutorialGoals.is_met(goal, grid, null, null), "4 odcinki wału spełniają cel")
	return true


func test_build_panel_locks_palisade() -> bool:
	var p := BuildPanel.new()
	p.research = Research.new()
	p.manor_level = 6
	p.ruler = Rulers.JARL
	p.select(K.PALISADE)
	assert_true(not p.can_place(), "epoka II: Postaw wyłączone")
	assert_eq(p.title_state(), "Wiking: mur od epoki III", "powód w tytule")
	p.select(K.RAMPART)
	assert_true(p.can_place(), "wał do postawienia")
	p.manor_level = 11
	p.select(K.PALISADE)
	assert_true(p.can_place(), "epoka III: mur do postawienia")
	assert_eq(p.build_age, 2, "od epoki III")
	p.manor_level = 6
	p.ruler = ""
	p.select(K.PALISADE)
	assert_true(p.can_place(), "inny władca stawia ostrokół")
	p.free()
	return true


## Liczby epok i kod odmowy jak w migracji.
func test_server_knows_the_rule() -> bool:
	var sql := FileAccess.get_file_as_string(PALISADE_SQL)
	assert_true(sql.contains("'%s'" % CastleSync.VIKING_PALISADE), "kod odmowy")
	assert_true(sql.contains("kind = %d and" % K.PALISADE), "rodzaj budynku")
	assert_true(sql.contains("between 1 and %d" % (Ages.total_level(Rulers.VIKING_WALL_AGE, 1) - 1)), "poziomy 1–10")
	return true


## Perk, odmowy i zasada w Wiki: plus i minus, mieszczą się i są po angielsku.
func test_texts_fit_in_both_languages() -> bool:
	for id in Rulers.VIKINGS:
		assert_eq(Rulers.innate_perk(id).split(", ").size(), 2, "%s: plus i minus" % id)
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id in Rulers.VIKINGS:
			assert_true(PixelFont.text_width(Rulers.perk_text(id)) <= mini(RulerPanel.TEXT_W, NewSeasonPanel.text_width()),
					"%s %s: perk mieści się" % [locale, id])
		var rule := Lang.t("Wiking nie stawia ostrokołu, tylko wał. Mur ma od epoki III.")
		assert_true(WikiText.viking_entry(Rulers.VIKINGS).body.has(rule), "%s: zasada w Wiki" % locale)
		for text: String in [TutorialGoals.VIKING_WALLS_TEXT, BuildQueue.MESSAGES[R.VIKING_WALL],
				"Wiking nie ma ostrokołu: zamek wraca", "Wiking nie stawia ostrokołu, tylko wał. Mur ma od epoki III."]:
			assert_true(locale == "pl" or Lang.t(text) != text, "„%s” po angielsku" % text)
	Lang.locale = was
	return true
