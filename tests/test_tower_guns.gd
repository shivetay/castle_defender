extends TestCase
## Działa obrońcy w Basztach artyleryjskich (#629, ADR 0081): Baszta okrągła od poziomu 16 z O11 obrońcy i żywą
## Prochownią strzela obok strzał kulą: 40 obrażeń, zasięg 10 kratek, przeładowanie 5 s. Najpierw bije najbliższą
## machinę atakującego w zasięgu, bez niej najbliższego atakującego; inni atakujący w obszarze 3×3 wokół celu dostają
## 50%. Kot i Wóz bojowy osłaniają przed kulą. Prochu nie zużywa.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek: donżon w pierścieniu muru poziomu `level`, w rogu Baszta okrągła tego poziomu, a z `powder` Prochownia.
func _battle(level: int, techs: Array[String], powder: bool, attackers: Array = [[U.AXE_WARRIOR, 6]],
		seed_value: int = 629) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	grid.place(Rect2i(ring.position + Vector2i(1, 1), Vector2i(2, 2)), K.ROUND_TOWER, level)
	if powder:
		assert_true(grid.place_kind(_free_cell(grid, K.POWDER_HOUSE), K.POWDER_HOUSE, 16) != 0, "Prochownia stoi")
	var b := Battle.create_squads(grid, keep, attackers, [[U.ARCHER, 3]], SPAWN, seed_value)
	b.apply_research(SIDE.DEFENDER, _research(techs))
	return b


func _first(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _squad(b: Battle, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == SIDE.ATTACKER and f.squad == squad:
			out.append(f)
	return out


## Kratka środka baszty przesunięta o `d`.
func _near(s: Battle.Structure, d: Vector2i) -> Vector2i:
	@warning_ignore("integer_division")
	var o := Battle.structure_origin(s.rect) / BattleConfig.SUB
	return o + d


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Strzały dział (SHOT od Battle.FX_GUN) w `ticks` krokach bitwy.
func _gun_shots(b: Battle, ticks: int) -> int:
	b.record_fx = true
	var n := 0
	for i in ticks:
		b.step()
		for e in b.take_fx():
			n += int(e[1] == Battle.Fx.SHOT and e[2] == Battle.FX_GUN)
	return n


# --- Dane -----------------------------------------------------------------------------------------------

func test_config_and_effects() -> bool:
	assert_eq([BattleConfig.TOWER_GUN_ATTACK, BattleConfig.TOWER_GUN_RANGE, BattleConfig.TOWER_GUN_RELOAD_S], [40, 10, 5],
			"40 obrażeń, zasięg 10, przeładowanie 5 s")
	for u: int in BattleConfig.ARTILLERY:
		assert_true(BattleConfig.TOWER_GUN_PRIORITY.has(u), "artyleria %d to machina" % u)
	for u: int in [U.RAM, U.MANTLET, U.SIEGE_TOWER, U.WAR_WAGON]:
		assert_true(BattleConfig.TOWER_GUN_PRIORITY.has(u), "machina %d" % u)
	assert_true(not BattleConfig.TOWER_GUN_PRIORITY.has(U.AXE_WARRIOR), "piechota to nie machina")
	assert_eq(BattleEffects.missile_for(Battle.FX_GUN), BattleEffects.Missile.BALL, "działo strzela kulą")
	assert_true(Battle.FX_GUN != Battle.FX_TOWER, "inny strzelec niż wieża")
	return true


# --- Kiedy strzela --------------------------------------------------------------------------------------

func test_fires_only_with_o11_level_16_and_powder_house() -> bool:
	assert_true(_gun_shots(_battle(16, ["O11"], true), 60 * BattleConfig.TICK_HZ) > 0, "z O11, poz. 16 i Prochownią strzela")
	assert_eq(_gun_shots(_battle(16, ["O11"], false), 60 * BattleConfig.TICK_HZ), 0, "bez Prochowni nie")
	assert_eq(_gun_shots(_battle(16, [], true), 60 * BattleConfig.TICK_HZ), 0, "bez O11 nie")
	assert_eq(_gun_shots(_battle(15, ["O11"], true), 60 * BattleConfig.TICK_HZ), 0, "Basteja III.5 nie")
	return true


func test_destroyed_powder_house_silences_gun() -> bool:
	var b := _battle(16, ["O11"], true)
	var house := _first(b, K.POWDER_HOUSE)
	house.hp = 0
	house.exploded = true
	var tower := _first(b, K.ROUND_TOWER)
	_put(_squad(b, 1)[0], _near(tower, Vector2i(0, 4)))
	assert_eq(b.gun_target(tower), null, "bez żywej Prochowni działo milczy")
	return true


func test_reload_five_seconds() -> bool:
	var b := _battle(16, ["O11"], true)
	var tower := _first(b, K.ROUND_TOWER)
	var axe := _squad(b, 1)[0]
	axe.hp = 100000
	_put(axe, _near(tower, Vector2i(0, 5)))
	b._gun_act(tower)
	assert_eq(tower.gun_cooldown, BattleConfig.TOWER_GUN_RELOAD_S * BattleConfig.TICK_HZ, "przeładowanie 5 s")
	assert_eq(tower.cooldown, 0, "strzały baszty mają osobne przeładowanie")
	return true


# --- Cel ------------------------------------------------------------------------------------------------

func test_machine_first_then_nearest() -> bool:
	var b := _battle(16, ["O11"], true, [[U.AXE_WARRIOR, 1], [U.FIELD_GUN, 1], [U.RAM, 1]])
	var tower := _first(b, K.ROUND_TOWER)
	var axe := _squad(b, 1)[0]
	var gun := _squad(b, 2)[0]
	var ram := _squad(b, 3)[0]
	_put(axe, _near(tower, Vector2i(0, 3)))
	_put(gun, _near(tower, Vector2i(0, 9)))
	_put(ram, _near(tower, Vector2i(6, 0)))
	assert_eq(b.gun_target(tower), ram, "najbliższa machina przed bliższą piechotą")
	_put(ram, _near(tower, Vector2i(0, 15)))
	assert_eq(b.gun_target(tower), gun, "Taran poza zasięgiem: Taraśnica")
	_put(gun, _near(tower, Vector2i(0, 11)))
	assert_eq(b.gun_target(tower), axe, "bez machiny w zasięgu najbliższy atakujący")
	_put(axe, _near(tower, Vector2i(11, 0)))
	assert_eq(b.gun_target(tower), null, "nikogo w zasięgu 10 kratek")
	return true


# --- Obrażenia ------------------------------------------------------------------------------------------

## Strzały i kule baszty z komendantem z perkiem `perk`: [obrażenia strzał, kuli, obszaru kuli, przeładowanie działa].
func _tower_output(perk: int) -> Array[int]:
	var b := _battle(16, ["O11"], true, [[U.AXE_WARRIOR, 2]])
	var g := Generals.General.new()
	g.kind = Generals.Kind.CASTELLAN
	g.level = Generals.PERK_LEVEL
	g.perk = perk
	b.set_general(SIDE.DEFENDER, g)
	var tower := _first(b, K.ROUND_TOWER)
	var axes := _squad(b, 1)
	_put(axes[0], _near(tower, Vector2i(0, 5)))
	_put(axes[1], _near(tower, Vector2i(1, 6)))
	var out: Array[int] = []
	for f in axes:
		f.hp = 100000
	for i in 50:
		tower.cooldown = 0
		b._tower_act(tower)
	out.append(200000 - axes[0].hp - axes[1].hp)
	for f in axes:
		f.hp = 100000
	for i in 50:
		tower.gun_cooldown = 0
		b._gun_act(tower)
	out.append(100000 - mini(axes[0].hp, axes[1].hp))
	out.append(100000 - maxi(axes[0].hp, axes[1].hp))
	out.append(tower.gun_cooldown)
	return out


## Perki komendanta w baszcie (#1184): Czujne wieże wzmacniają strzały, kulę i jej obszar, Artylerzysta tylko tempo działa.
func test_general_perks_in_tower() -> bool:
	var plain := _tower_output(Generals.Perk.NONE)
	var watchful := _tower_output(Generals.Perk.WATCHFUL_TOWERS)
	for i in 3:
		assert_true(plain[i] > 0, "baszta trafia (%d)" % i)
		assert_true(watchful[i] * 100 > plain[i] * 105 and watchful[i] * 100 < plain[i] * 115,
				"Czujne wieże %d: %d → %d" % [i, plain[i], watchful[i]])
	assert_eq(watchful[3], plain[3], "bez zmiany tempa działa")
	var gunner := _tower_output(Generals.Perk.GUNNER)
	assert_eq(gunner.slice(0, 3), plain.slice(0, 3), "Artylerzysta bez zmiany obrażeń")
	assert_eq(gunner[3], plain[3] * 100 / Generals.GUNNER_RATE_PERCENT, "Artylerzysta: działo ładuje szybciej")
	return true


func test_ball_damage_and_area() -> bool:
	var b := _battle(16, ["O11"], true, [[U.AXE_WARRIOR, 3]])
	var tower := _first(b, K.ROUND_TOWER)
	var axes := _squad(b, 1)
	var target := _near(tower, Vector2i(0, 6))
	_put(axes[0], target)
	_put(axes[1], target + Vector2i(1, 0))
	_put(axes[2], target + Vector2i(3, 0))
	for f in axes:
		f.hp = 1000
	b._gun_act(tower)
	var hit := 1000 - axes[0].hp
	var splash := 1000 - axes[1].hp
	assert_true(hit >= 36 and hit <= 44, "cel: 40 ±10%% (było %d)" % hit)
	assert_true(splash >= 18 and splash <= 22, "obok w 3×3: 50%% (było %d)" % splash)
	assert_eq(axes[2].hp, 1000, "poza 3×3 bez obrażeń")
	return true


func test_mantlet_and_war_wagon_cover_from_ball() -> bool:
	var b := _battle(16, ["O11"], true, [[U.RAM, 1], [U.MANTLET, 1]])
	var tower := _first(b, K.ROUND_TOWER)
	var ram := _squad(b, 1)[0]
	var mantlet := _squad(b, 2)[0]
	ram.hp = 1000
	mantlet.hp = 100000
	_put(ram, _near(tower, Vector2i(0, 6)))
	_put(mantlet, _near(tower, Vector2i(0, 9)))
	assert_eq(b.gun_target(tower), ram, "bliższa machina: Taran")
	b._gun_act(tower)
	var bare := 1000 - ram.hp
	var b2 := _battle(16, ["O11"], true, [[U.RAM, 1], [U.MANTLET, 1]])
	var tower2 := _first(b2, K.ROUND_TOWER)
	var ram2 := _squad(b2, 1)[0]
	var mantlet2 := _squad(b2, 2)[0]
	ram2.hp = 1000
	mantlet2.hp = 100000
	_put(ram2, _near(tower2, Vector2i(0, 6)))
	_put(mantlet2, _near(tower2, Vector2i(0, 7)))
	b2._gun_act(tower2)
	var hit2 := 1000 - ram2.hp
	assert_true(bare >= 36 and bare <= 44, "Taran bez Kota: pełna kula (było %d)" % bare)
	assert_true(hit2 <= 18, "Taran za Kotem: 40%% kuli (było %d)" % hit2)
	# Wóz bojowy tuż za zasięgiem działa osłania łucznika w zasięgu: kula 50%
	var b3 := _battle(16, ["O11"], true, [[U.ARCHER, 1], [U.WAR_WAGON, 1]])
	var tower3 := _first(b3, K.ROUND_TOWER)
	var archer := _squad(b3, 1)[0]
	var wagon := _squad(b3, 2)[0]
	archer.hp = 1000
	wagon.hp = 100000
	_put(archer, _near(tower3, Vector2i(0, 9)))
	_put(wagon, _near(tower3, Vector2i(0, 10)))
	assert_eq(b3.gun_target(tower3), archer, "wóz poza zasięgiem, łucznik w zasięgu")
	b3._gun_act(tower3)
	var hit3 := 1000 - archer.hp
	assert_true(hit3 >= 18 and hit3 <= 22, "łucznik za Wozem bojowym: 50%% kuli (było %d)" % hit3)
	return true


# --- Bitwa i determinizm --------------------------------------------------------------------------------

func test_same_seed_same_battle() -> bool:
	var a := _battle(16, ["O11"], true, [[U.AXE_WARRIOR, 6], [U.FIELD_GUN, 2]])
	a.run()
	var again := _battle(16, ["O11"], true, [[U.AXE_WARRIOR, 6], [U.FIELD_GUN, 2]])
	again.run()
	assert_eq(again.checksum(), a.checksum(), "ten sam seed: ta sama bitwa")
	var silent := _battle(16, [], true, [[U.AXE_WARRIOR, 6], [U.FIELD_GUN, 2]])
	silent.run()
	assert_true(silent.checksum() != a.checksum(), "działa zmieniają przebieg bitwy")
	return true
