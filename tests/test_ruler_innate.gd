extends TestCase
## Perki wrodzone władców sezonowych (#872, ADR 0096): Wojewoda w szkoleniu i utrzymaniu, Starosta w produkcji i morale
## obrony, Komes w pułapkach i czasie budowy gospodarki, Wódz w morale ataku i łupie z PvP. Władcy przychodzą z serwera
## (start, launch, powtórka, job workera), a ta sama bitwa z tymi samymi władcami daje zawsze ten sam przebieg.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const P := RulerPerks.Perk
const R := EconomyConfig.Res
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const REPLAY := preload("res://tests/test_replay.gd")


## Pole bitwy bez umocnień: cel to Dwór; władca obrońcy z siatki.
func _battle(defender_ruler: String = "", seed_value: int = 1) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.ruler = defender_ruler
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, [[U.AXE_WARRIOR, 4]], [[U.AXE_WARRIOR, 4]], SPAWN, seed_value)


func test_numbers() -> bool:
	assert_eq(Rulers.attack_morale(Rulers.WODZ), 10, "Wódz +10 morale ataku")
	assert_eq(Rulers.attack_morale(Rulers.STAROSTA), 0, "inni bez morale ataku")
	assert_eq(Rulers.defense_morale(Rulers.STAROSTA), -10, "Starosta -10 morale obrony")
	assert_eq(Rulers.defense_morale(Rulers.WODZ), 0, "Wódz w obronie bez zmian")
	assert_eq(Rulers.trap_damage(25, Rulers.KOMES), 30, "Komes: pułapki 120%")
	assert_eq(Rulers.trap_damage(7, Rulers.KOMES), 8, "w dół")
	assert_eq(Rulers.trap_damage(25, Rulers.DEFAULT), 25, "Kasztelan bez zmian")
	assert_eq(Rulers.pvp_loot(69, Rulers.WODZ), 62, "Wódz: łup 90% w dół")
	assert_eq(Rulers.train_ms(10000, Rulers.WOJEWODA), 8000, "Wojewoda: szkolenie 80%")
	assert_eq(Rulers.train_ms(10000, Rulers.KOMES), 10000, "inni bez zmian")
	assert_eq(Rulers.upkeep(10, Rulers.WOJEWODA), 12, "Wojewoda: utrzymanie 115% w górę")
	assert_eq(Rulers.upkeep(20, Rulers.WOJEWODA), 23, "równe bez zaokrąglenia")
	assert_eq(Rulers.upkeep(0, Rulers.WOJEWODA), 0, "zero zostaje zerem")
	assert_eq(Rulers.production_bonus(R.WOOD, Rulers.STAROSTA), 15, "Starosta: drewno")
	assert_eq(Rulers.production_bonus(R.STONE, Rulers.STAROSTA), 15, "Starosta: kamień")
	assert_eq(Rulers.production_bonus(R.FOOD, Rulers.STAROSTA), 0, "żywność bez premii")
	assert_eq(Rulers.innate_id("wodz"), Rulers.WODZ, "znany władca z serwera")
	assert_eq(Rulers.innate_id("kasztelan"), "", "Kasztelan bez perka")
	assert_eq(Rulers.innate_id("krol"), "", "nieznany odpada")
	assert_eq(Rulers.innate_id(3), "", "nie napis odpada")
	assert_eq(Rulers.innate_id(null), "", "brak władcy")
	return true


func test_battle_morale() -> bool:
	var plain := _battle()
	var start := plain.squad_morale(SIDE.ATTACKER, 1)
	var wodz := _battle()
	wodz.set_ruler(SIDE.ATTACKER, Rulers.WODZ)
	assert_eq(wodz.squad_morale(SIDE.ATTACKER, 1), start + 10, "Wódz: +10 morale ataku na start")
	wodz.set_ruler(SIDE.ATTACKER, Rulers.WODZ)
	assert_eq(wodz.squad_morale(SIDE.ATTACKER, 1), start + 10, "drugie wywołanie nic nie zmienia")
	var defender := _battle()
	defender.set_ruler(SIDE.DEFENDER, Rulers.WODZ)
	assert_eq(defender.ruler_of(SIDE.DEFENDER), "", "obrońca nie z set_ruler, tylko z siatki")
	var unknown := _battle()
	unknown.set_ruler(SIDE.ATTACKER, "krol")
	assert_true(unknown.rulers.is_empty(), "nieznany władca odpada")
	var starosta := _battle(Rulers.STAROSTA)
	assert_eq(starosta.ruler_of(SIDE.DEFENDER), Rulers.STAROSTA, "władca obrońcy z siatki")
	assert_eq(starosta.squad_morale(SIDE.DEFENDER, 1), plain.squad_morale(SIDE.DEFENDER, 1) - 10,
			"Starosta: -10 morale załogi")
	var wodz_defends := _battle(Rulers.WODZ)
	assert_eq(wodz_defends.squad_morale(SIDE.DEFENDER, 1), plain.squad_morale(SIDE.DEFENDER, 1), "Wódz w obronie bez zmian")
	return true


func test_komes_traps() -> bool:
	assert_eq(_battle().trap_damage(25), 25, "bez Komesa bez zmian")
	assert_eq(_battle(Rulers.KOMES).trap_damage(25), 30, "Komes w obronie: pułapki 120%")
	var attacker := _battle()
	attacker.set_ruler(SIDE.ATTACKER, Rulers.KOMES)
	assert_eq(attacker.trap_damage(25), 25, "Komes w ataku nie wzmacnia pułapek obrońcy")
	return true


## Ten sam seed i ci sami władcy dają ten sam przebieg; inny władca daje inny.
func test_battle_deterministic() -> bool:
	var traces: Array = []
	for i in 2:
		var b := _battle(Rulers.STAROSTA, 9)
		b.set_ruler(SIDE.ATTACKER, Rulers.WODZ)
		traces.append(REPLAY._trace(b))
	assert_eq(traces[0], traces[1], "ten sam seed i władcy: ten sam przebieg")
	assert_true(REPLAY._trace(_battle("", 9)) != traces[0], "bez władców inny przebieg")
	return true


func test_wodz_cuts_pvp_loot() -> bool:
	var looter := BattleResult.new()
	looter.won = true
	looter.percent = 60
	looter.compute_player_loot([1000, 1000, 1000, 100], P.LOOTER, CastleDoctrine.Doctrine.NONE, Rulers.WODZ)
	assert_eq(looter.loot, [62, 62, 62, 5] as Array[int], "Łupieżca 115%, potem Wódz 90%, w dół")
	var wodz := BattleResult.new()
	wodz.won = true
	wodz.percent = 60
	wodz.compute_player_loot([1000, 1000, 1000, 100], P.NONE, CastleDoctrine.Doctrine.NONE, Rulers.WODZ)
	assert_eq(wodz.loot, [54, 54, 54, 5] as Array[int], "Wódz: 90% łupu")
	return true


func test_starosta_production() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var plain := Economy.rates(grid)
	grid.ruler = Rulers.STAROSTA
	var with := Economy.rates(grid)
	assert_eq(with[R.WOOD], plain[R.WOOD] * 115 / 100, "drewno +15%")
	assert_eq(with[R.STONE], plain[R.STONE] * 115 / 100, "kamień +15%")
	assert_eq(with[R.FOOD], plain[R.FOOD], "żywność bez zmian")
	var research := Research.new()
	research.done["G1"] = true
	grid.ruler = ""
	var g1 := Economy.rates(grid, research)
	grid.ruler = Rulers.STAROSTA
	assert_eq(Economy.rates(grid, research)[R.WOOD], plain[R.WOOD] * (research.production_percent(R.WOOD) + 15) / 100,
			"punkty dodają się do badań")
	assert_true(Economy.rates(grid, research)[R.WOOD] > g1[R.WOOD], "więcej niż z samym G1")
	return true


func test_wojewoda_army() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var rec := Recruitment.new()
	rec.load_data({"squads": [[1, U.AXE_WARRIOR, 7]]}, grid, 0)
	var plain := rec.army_upkeep()
	assert_true(plain > 0, "armia je")
	rec.ruler = Rulers.WOJEWODA
	assert_eq(rec.army_upkeep(), Rulers.upkeep(plain, Rulers.WOJEWODA), "Wojewoda: utrzymanie +15%")
	assert_eq(rec.upkeep_used(), Rulers.upkeep(plain, Rulers.WOJEWODA), "limit liczy to samo")
	var army := [[U.AXE_WARRIOR, 7]]
	grid.ruler = Rulers.WOJEWODA
	var food := Recruitment.upkeep_limit(grid, null)
	assert_eq(Recruitment.fit_attack(army, grid, null).size(), 1 if Rulers.upkeep(plain, Rulers.WOJEWODA) <= food else 0,
			"atak w limicie żywności z utrzymaniem Wojewody")
	return true


func test_komes_build_time() -> bool:
	assert_eq(BuildQueue.time_ms(1000, K.FARM, P.NONE, Rulers.KOMES), 1100, "Gospodarka +10%")
	assert_eq(BuildQueue.time_ms(1000, K.TOWER, P.NONE, Rulers.KOMES), 1000, "umocnienia bez zmian")
	assert_eq(BuildQueue.time_ms(1000, K.FARM, P.BUILDER, Rulers.KOMES), 990, "Budowniczy, potem Komes")
	assert_eq(BuildQueue.time_ms(1000, K.FARM, P.NONE, ""), 1000, "bez władcy bez zmian")
	return true


## Bitwa atakującego na graczu i powtórka obrońcy z władcami z serwera.
func _pvp(attacker_ruler: Variant, defender_ruler: Variant) -> Array:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var castle := REPLAY._castle(REPLAY._map_seed())
	var footprint: Array = []
	var keep: Array = []
	for e: Variant in (castle["grid"] as Dictionary)["buildings"] as Array:
		var a := e as Array
		footprint.append([a[3], a[4], a[5], a[6]])
		if int(a[1]) == K.KEEP:
			keep = [a[3], a[4], a[5], a[6]]
	var start := AttackStart.parse_response({"id": REPLAY.ATTACK, "map_seed": REPLAY._map_seed(), "battle_seed": 4242,
			"defender_id": REPLAY.DEFENDER, "footprint": footprint, "keep": keep, "intel": {}})
	var pc := PlayerCastle.from_start(start, REPLAY.ARMY, 0, 1)
	var launch := AttackLaunch.parse_response(REPLAY._wire({"id": REPLAY.ATTACK, "castle": castle, "defense": {},
			"plan": plan.to_server(), "techs": [], "general": null, "ruler_perk": null,
			"attacker_ruler": attacker_ruler, "defender_ruler": defender_ruler}))
	assert_true(pc.apply_launch(launch), "kopia z launch_attack")
	var live := pc.create_battle()
	var trace := REPLAY._trace(live)
	var replay := BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire({"id": REPLAY.ATTACK,
			"map_seed": REPLAY._map_seed(), "battle_seed": 4242, "castle": castle, "defense": {}, "army": REPLAY.ARMY,
			"plan": plan.to_server(), "techs": [], "general": null, "ruler_perk": null,
			"attacker_ruler": attacker_ruler, "defender_ruler": defender_ruler,
			"result": pc.result_of(live).to_server(), "loot": [0, 0, 0, 0], "finished_at": "2026-11-23T10:15:00+00:00"})))
	assert_true(replay != null, "powtórka z odpowiedzi")
	return [live, trace, replay.create_battle(), pc]


func test_pvp_rulers_match_in_replay() -> bool:
	var led := _pvp("wodz", "komes")
	var live: Battle = led[0]
	assert_eq(live.ruler_of(SIDE.ATTACKER), Rulers.WODZ, "władca atakującego z serwera")
	assert_eq(live.ruler_of(SIDE.DEFENDER), Rulers.KOMES, "władca obrońcy z serwera")
	assert_eq((led[3] as PlayerCastle).attacker_ruler, Rulers.WODZ, "łup liczy Wódz")
	assert_eq(REPLAY._trace(led[2]), led[1], "powtórka z władcami: ten sam przebieg")
	var plain := _pvp(null, null)
	assert_true(plain[1] != led[1], "bez władców inny przebieg")
	assert_true((plain[0] as Battle).rulers.is_empty(), "stary serwer bez władców: bez perków")
	assert_true((_pvp("krol", 5)[0] as Battle).rulers.is_empty(), "nieznani władcy odpadają")
	return true


func test_bot_start_carries_attacker_ruler() -> bool:
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	var parsed := AttackStart.parse_response({"id": "a", "map_seed": BotRoster.seed_of(0), "battle_seed": 5, "bot_idx": 0,
			"plan": plan.to_server(), "techs": [], "general": null, "ruler_perk": null, "attacker_ruler": "wodz"})
	assert_eq(parsed.get("attacker_ruler"), "wodz", "start niesie władcę atakującego")
	var b := BotBattle.from_start(BotRoster.generate(0), [[U.AXE_WARRIOR, 4]], parsed)
	assert_true(b != null, "bitwa z bota")
	assert_eq(b.ruler_of(SIDE.ATTACKER), Rulers.WODZ, "Wódz w bitwie z botem")
	return true
