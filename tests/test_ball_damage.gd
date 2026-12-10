extends TestCase
## Tabela obrażeń kul według materiału (#612, ADR 0076): działa zadają budynkowi procent według materiału celu
## (drewno 100, ziemia 60, kamień 100, mur obniżony z O13 60, Kurtyna ziemna z O15 45, #958), A14 Kule żeliwne ×1,3
## przeciw kamieniowi i murowi obniżonemu. Machin I–III tabela nie dotyczy. Kula w efektach leci łukiem, bucha dymem i wzbija pył (tylko widok).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const MAT := BattleConfig.HitMaterial
const SPAWN := Vector2i(32, 60)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


## Zamek: donżon w pierścieniu palisady poziomu `level`. Zwraca [grid, keep].
func _castle(level: int) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	return [grid, keep]


func _battle(level: int, attacker_techs: Array[String], defender_techs: Array[String]) -> Battle:
	var c := _castle(level)
	var b := Battle.create_squads(c[0], c[1], [[U.MANGONEL, 2], [U.TREBUCHET, 2], [U.AXE_WARRIOR, 6]],
			[[U.ARCHER, 3]], SPAWN, 7)
	b.apply_research(Battle.Side.ATTACKER, _research(attacker_techs))
	b.apply_research(Battle.Side.DEFENDER, _research(defender_techs))
	return b


func _first(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _attacker(b: Battle) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER:
			return f
	return null


# --- Tabela ---------------------------------------------------------------------------------------------

func test_every_material_pair() -> bool:
	var want := {
		MAT.WOOD: [100, 100],
		MAT.EARTH: [60, 60],
		MAT.STONE: [100, 130],
		MAT.LOWERED_WALL: [60, 78],
		MAT.EARTH_CURTAIN: [45, 45],
	}
	assert_eq(BattleConfig.BALL_MATERIAL_PERCENT.size(), MAT.size(), "wiersz na każdy materiał")
	for m: int in want:
		var pair: Array = want[m]
		assert_eq(BattleConfig.ball_percent(m as BattleConfig.HitMaterial, false), int(pair[0]), "materiał %d bez A14" % m)
		assert_eq(BattleConfig.ball_percent(m as BattleConfig.HitMaterial, true), int(pair[1]), "materiał %d z A14" % m)
	assert_true(BattleConfig.ball_percent(MAT.LOWERED_WALL, true) < BattleConfig.ball_percent(MAT.STONE, false),
			"mur obniżony z A14 i tak trzyma lepiej niż zwykły kamień")
	return true


func test_material_of_buildings() -> bool:
	assert_eq(BattleConfig.material_of(K.PALISADE, 5, false), MAT.WOOD, "palisada epoki I: drewno")
	assert_eq(BattleConfig.material_of(K.GATE, 16, true), MAT.WOOD, "wrota bramy z drewna")
	assert_eq(BattleConfig.material_of(K.RAMPART, 10, false), MAT.EARTH, "wał przed epoką III: ziemia")
	assert_eq(BattleConfig.material_of(K.RAMPART, 11, false), MAT.STONE, "wał od epoki III: kamień")
	assert_eq(BattleConfig.material_of(K.MOUND, 20, false), MAT.EARTH, "Kopiec: ziemia")
	assert_eq(BattleConfig.material_of(K.DRY_MOAT, 5, false), MAT.EARTH, "suchy rów epoki I: ziemia")
	assert_eq(BattleConfig.material_of(K.DRY_MOAT, 16, true), MAT.EARTH, "suchy rów epoki IV też ziemia")
	assert_eq(BattleConfig.material_of(K.WATER_MOAT, 11, false), MAT.EARTH, "fosa zalewowa: ziemia")
	assert_eq(BattleConfig.material_of(K.PALISADE, 11, false), MAT.STONE, "mur kurtynowy: kamień")
	assert_eq(BattleConfig.material_of(K.PALISADE, 16, false), MAT.STONE, "mur epoki IV bez O13: kamień")
	assert_eq(BattleConfig.material_of(K.PALISADE, 15, true), MAT.STONE, "z O13, ale przed epoką IV: kamień")
	assert_eq(BattleConfig.material_of(K.PALISADE, 16, true), MAT.LOWERED_WALL, "mur epoki IV z O13: obniżony")
	assert_eq(BattleConfig.material_of(K.PALISADE, 21, true, true), MAT.EARTH_CURTAIN, "mur epoki V z O15: kurtyna")
	assert_eq(BattleConfig.material_of(K.PALISADE, 20, true, true), MAT.LOWERED_WALL, "z O15, ale przed epoką V")
	assert_eq(BattleConfig.material_of(K.PALISADE, 21, true, false), MAT.LOWERED_WALL, "mur epoki V bez O15, z O13")
	assert_eq(BattleConfig.material_of(K.PALISADE, 21, false, false), MAT.STONE, "mur epoki V bez O13 i O15")
	assert_eq(BattleConfig.material_of(K.TOWER, 21, true, true), MAT.STONE, "baszta nie jest kurtyną")
	assert_eq(BattleConfig.material_of(K.TOWER, 16, true), MAT.STONE, "baszta nie jest murem obniżonym")
	assert_eq(BattleConfig.material_of(K.ROUND_TOWER, 11, false), MAT.STONE, "basteja: kamień")
	assert_eq(BattleConfig.material_of(K.KEEP, 11, false), MAT.STONE, "donżon od epoki III: kamień")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

func test_battle_reads_o13_and_a14() -> bool:
	assert_true(Battle.battle_tech_codes().has("A14") and Battle.battle_tech_codes().has("O13"), "A14 i O13 w bitwie")
	var plain := _battle(16, [], [])
	var wall := _first(plain, K.PALISADE)
	assert_eq(plain.ball_percent(Battle.Side.ATTACKER, wall), 100, "mur bez O13 i bez A14")
	var lowered := _battle(16, [], ["O13"])
	assert_eq(lowered.ball_percent(Battle.Side.ATTACKER, _first(lowered, K.PALISADE)), 60, "mur obniżony: −40%")
	var iron := _battle(16, ["A14"], ["O13"])
	assert_eq(iron.ball_percent(Battle.Side.ATTACKER, _first(iron, K.PALISADE)), 78, "A14 przeciw murowi obniżonemu")
	assert_eq(iron.ball_percent(Battle.Side.ATTACKER, _first(iron, K.KEEP)), 100, "A14 nie wzmacnia kuli przeciw drewnu (donżon poz. 1)")
	var old := _battle(15, [], ["O13"])
	assert_eq(old.ball_percent(Battle.Side.ATTACKER, _first(old, K.PALISADE)), 100, "O13 nie obniża muru epoki III")
	return true


func test_machines_ignore_the_table() -> bool:
	var b := _battle(16, ["A14"], ["O13"])
	var f := _attacker(b)
	var wall := _first(b, K.PALISADE)
	assert_true(not BattleConfig.BALL_UNITS.has(f.unit), "machina I–III nie strzela kulami")
	assert_eq(b.ball_damage(f, wall, 80), 80, "obrażenia machiny bez zmian")
	return true


func test_same_seed_same_battle_and_machines_unchanged() -> bool:
	var a := _battle(16, ["A14"], ["O13"])
	a.run()
	var again := _battle(16, ["A14"], ["O13"])
	again.run()
	assert_eq(again.checksum(), a.checksum(), "ten sam seed: ta sama bitwa")
	var none := _battle(16, [], [])
	none.run()
	assert_eq(none.checksum(), a.checksum(), "bez dział A14 i O13 nie zmieniają bitwy")
	return true


# --- Efekty ---------------------------------------------------------------------------------------------

func test_ball_shot_adds_smoke_and_delayed_dust() -> bool:
	var fx := BattleEffects.new()
	fx.add_shot(10, Vector2i(0, 0), Vector2i(40, 0), BattleEffects.Missile.BALL)
	assert_eq(fx.items.size(), 3, "kula, dym i pył")
	var ball := fx.items[0]
	var smoke := fx.items[1]
	var dust := fx.items[2]
	assert_eq(ball[0], BattleEffects.Kind.MISSILE, "pocisk")
	assert_eq(ball[7], BattleEffects.Missile.BALL, "kula")
	@warning_ignore("integer_division")
	var mid := 10 + ball[2] / 2
	assert_true(BattleEffects.missile_height(ball, mid) > 0, "kula leci łukiem")
	assert_eq(smoke[0], BattleEffects.Kind.SMOKE, "dym przy wystrzale")
	assert_eq([smoke[1], smoke[3], smoke[4]], [10, 0, 0], "dym od razu przy lufie")
	assert_eq(dust[0], BattleEffects.Kind.DUST, "pył przy trafieniu")
	assert_eq([dust[1], dust[3], dust[4]], [10 + ball[2], 40, 0], "pył po czasie lotu, w miejscu trafienia")
	fx.prune(10 + ball[2])
	assert_eq(fx.items.size(), 2, "kula doleciała, dym i pył jeszcze trwają")
	var arrow := BattleEffects.new()
	arrow.add_shot(10, Vector2i(0, 0), Vector2i(40, 0), BattleEffects.Missile.ARROW)
	assert_eq(arrow.items.size(), 1, "strzała bez dymu i pyłu")
	return true


func test_puff_is_deterministic_and_rises() -> bool:
	var fx := BattleEffects.new()
	fx.add_shot(4, Vector2i(50, 60), Vector2i(90, 60), BattleEffects.Missile.BALL)
	var smoke := fx.items[1]
	var early := BattleEffects.puff_pixels(smoke, 5)
	assert_eq(early.size(), BattleEffects.PUFF_PARTICLES, "cząstki kłębu")
	assert_eq(BattleEffects.puff_pixels(smoke, 5), early, "ten sam tick: te same piksele")
	var late := BattleEffects.puff_pixels(smoke, 4 + BattleEffects.PUFF_TICKS - 1)
	var top_early := 1000
	var top_late := 1000
	for p in early:
		top_early = mini(top_early, p.y)
	for p in late:
		top_late = mini(top_late, p.y)
		assert_eq(p.z, 3, "pod koniec kłąb rośnie")
	assert_true(top_late < top_early, "dym się unosi")
	return true
