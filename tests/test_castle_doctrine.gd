extends TestCase
## Doktryny zamku z S5 Doktryna (#107, ADR 0047): technologia, wybór (pierwszy darmowy, potem 100 zł i blokada 8 h),
## zapis zamku, efekty w bitwie (Rycerska u atakującego, Murów u obrońcy, razem z A7 i Gospodarzem grodu),
## łup i nagrody Kupieckiej, determinizm, ten sam przebieg w powtórce, okno w panelu badań i zgodność liczb
## z migracją serwera.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const D := CastleDoctrine.Doctrine
const R := CastleDoctrine.Result
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const T0 := 1_800_000_000
const MIGRATION := "res://supabase/migrations/20261201235000_castle_doctrine.sql"
const REPLAY := preload("res://tests/test_replay.gd")


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


func _research(codes: Array = ["S5"]) -> Research:
	var r := Research.new()
	for c: String in codes:
		r.done[c] = true
	return r


func _economy(gold: int) -> Economy:
	var e := Economy.new(0)
	e.capacities.fill(1000000)
	e.amounts[EconomyConfig.Res.GOLD] = gold
	return e


## Pole bitwy bez umocnień: cel to Dwór, doktryna obrońcy z siatki.
func _battle(attackers: Array, defenders: Array, seed_value: int = 1, defender_doctrine: int = D.NONE) -> Battle:
	var grid := _grid()
	grid.doctrine = defender_doctrine
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int, squad: int = 1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			return f
	return null


func test_s5_is_plain_age_three_tech() -> bool:
	assert_true(TechTree.has(CastleDoctrine.TECH), "S5 w drzewku")
	assert_eq(TechTree.tech_name("S5"), "Doktryna", "nazwa")
	assert_eq(TechTree.branch("S5"), TechTree.Branch.SPECIAL, "gałąź Specjalne")
	assert_eq(TechTree.age("S5"), 2, "epoka III")
	assert_eq(TechTree.requires("S5"), ["S3"] as Array[String], "wymaga S3")
	assert_true(not TechTree.is_doctrine("S5"), "nie należy do TechTree.DOCTRINES")
	assert_true(not TechTree.is_leveled("S5"), "bez poziomów")
	var r := _research(["S1", "S3"])
	assert_eq(r.cost_of("S5"), [1350, 810, 3240, 0] as Array[int], "koszt z drzewka: Specjalne epoki III (ADR 0125, ADR 0175)")
	assert_eq(ResearchConfig.research_building("S5"), K.SCOUT_HOUSE, "bada Dom zwiadowców")
	assert_eq(CastleDoctrine.count(), 3, "trzy doktryny")
	assert_eq(CastleDoctrine.NAMES, ["Rycerska", "Murów", "Kupiecka"] as Array[String], "nazwy")
	return true


## Pierwszy wybór darmowy i bez blokady, każda kolejna zmiana 100 zł i blokada 8 h; bez S5 nic.
func test_choose_rules() -> bool:
	var e := _economy(250)
	var c := CastleDoctrine.new()
	assert_eq(c.choose(D.KNIGHTLY, _research([]), e, T0), R.NO_TECH, "bez S5 bez doktryny")
	var r := _research()
	assert_eq(c.choose(7, r, e, T0), R.UNKNOWN, "nieznana doktryna")
	assert_eq(c.price(), 0, "pierwszy wybór darmowy")
	assert_eq(c.choose(D.KNIGHTLY, r, e, T0), R.OK, "pierwszy wybór")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 250, "pierwszy wybór bez złota")
	assert_eq(c.cooldown_left_s(T0), 0, "pierwszy wybór bez blokady")
	assert_eq(c.choose(D.KNIGHTLY, r, e, T0), R.SAME, "ta sama doktryna")
	assert_eq(c.price(), CastleDoctrine.CHANGE_GOLD, "zmiana kosztuje")
	assert_eq(c.choose(D.WALLS, r, e, T0 + 1), R.OK, "zmiana zaraz po pierwszym wyborze")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 150, "100 zł za zmianę")
	assert_eq(c.cooldown_left_s(T0 + 1), CastleDoctrine.CHANGE_COOLDOWN_S, "blokada 8 h od zmiany")
	assert_eq(c.choose(D.MERCHANT, r, e, T0 + 3600), R.COOLDOWN, "w blokadzie")
	assert_eq(c.active, D.WALLS, "w blokadzie bez zmiany")
	assert_eq(c.choose(D.MERCHANT, r, e, T0 + 1 + 8 * 3600), R.OK, "po 8 h")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 50, "znowu 100 zł")
	assert_eq(c.choose(D.KNIGHTLY, r, e, T0 + 1 + 16 * 3600), R.NO_GOLD, "bez 100 zł")
	assert_eq(c.active, D.MERCHANT, "bez złota bez zmiany")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 50, "złoto zostaje")
	for res: int in [R.OK, R.NO_TECH, R.SAME, R.COOLDOWN, R.NO_GOLD]:
		assert_true(PixelFont.text_width(CastleDoctrine.message(res, D.MERCHANT, 8 * 3600)) <= 320 - 24,
				"komunikat %d mieści się" % res)
	return true


## Blokada z serwera: płatna zmiana według zegara serwera, odpowiedź na starszy zapis jej nie skraca.
func test_server_cooldown() -> bool:
	var c := CastleDoctrine.new()
	c.active = D.WALLS
	c.apply_server(0, T0)
	assert_eq(c.changed_s, 0, "pierwszy wybór na serwerze: bez blokady")
	c.apply_server(1, T0)
	assert_eq(c.changed_s, T0, "płatna zmiana: chwila z serwera")
	c.apply_server(1, T0 - 600)
	assert_eq(c.changed_s, T0, "starsza chwila nie skraca blokady")
	var rows := [{"revision": 3, "doctrine_paid": 2, "doctrine_changed_at": "2027-01-15T08:00:00.5+00:00"}]
	var parsed := CastleSync.doctrine_from_rows(REPLAY._wire(rows))
	assert_eq(parsed.size(), 2, "liczba zmian i chwila")
	assert_eq(parsed[0], 2, "płatne zmiany")
	assert_eq(parsed[1], DefenseLog.parse_timestamp("2027-01-15T08:00:00+00:00"), "chwila serwera")
	assert_eq(CastleSync.doctrine_from_rows([{"revision": 3, "doctrine_paid": 0, "doctrine_changed_at": null}]),
			[0, 0] as Array[int], "bez zmian")
	assert_true(CastleSync.doctrine_from_rows([{"revision": 3}]).is_empty(), "stary serwer bez kolumn")
	assert_true(CastleSync.SELECT_PUSH.contains("doctrine_paid") and CastleSync.SELECT_PUSH.contains("doctrine_changed_at"),
			"odpowiedź na zapis niesie stan zmian")
	return true


func test_save_round_trip() -> bool:
	var grid := _grid()
	grid.place(grid.manor_spot(64), K.MANOR, 11)
	var c := CastleDoctrine.new()
	c.active = D.MERCHANT
	c.changed_s = T0
	var d := SaveGame.to_dict(1337, grid, Economy.new(0), BuildQueue.new(), _research(), null, null, 0, null, 0,
			null, 0, null, null, null, null, c)
	assert_eq(int(d["doctrine"]), D.MERCHANT, "numer doktryny w zapisie")
	var s := SaveGame.from_dict(REPLAY._wire(d) as Dictionary, 0)
	assert_eq(s.doctrine.active, D.MERCHANT, "doktryna wraca z zapisu")
	assert_eq(s.doctrine.changed_s, T0, "chwila zmiany wraca")
	assert_eq(s.grid.doctrine, D.MERCHANT, "siatka zna doktrynę")
	var no_s5 := SaveGame.to_dict(1337, grid, Economy.new(0), BuildQueue.new(), _research([]), null, null, 0, null,
			0, null, 0, null, null, null, null, c)
	assert_eq(SaveGame.from_dict(REPLAY._wire(no_s5) as Dictionary, 0).grid.doctrine, D.NONE, "bez S5 bez doktryny")
	var old := SaveGame.to_dict(1337, grid, Economy.new(0), BuildQueue.new(), _research())
	assert_true(not old.has("doctrine"), "bez stanu doktryny pole nie powstaje")
	var o := SaveGame.from_dict(REPLAY._wire(old) as Dictionary, 0)
	assert_eq(o.doctrine.active, D.NONE, "stary zapis bez pola: brak doktryny")
	assert_eq(o.grid.doctrine, D.NONE, "stary zapis: siatka bez doktryny")
	d["doctrine"] = 9
	assert_eq(SaveGame.from_dict(REPLAY._wire(d) as Dictionary, 0).grid.doctrine, D.NONE, "zły numer odpada")
	return true


## Rycerska: konnica atakującego ×1,20 szybkości (razem z A7 ×1,25) i ×1,20 obrażeń; reszta bez zmian.
func test_knightly_boosts_attacking_cavalry() -> bool:
	var army := [[U.RIDER, 1], [U.AXE_WARRIOR, 1]]
	var plain := _battle(army, [[U.RIDER, 1]])
	var b := _battle(army, [[U.RIDER, 1]])
	var a7 := _research(["A7"])
	for x: Battle in [plain, b]:
		x.apply_research(SIDE.ATTACKER, a7)
		x.apply_research(SIDE.DEFENDER, a7)
	b.set_doctrine(SIDE.ATTACKER, D.KNIGHTLY)
	assert_eq(b.doctrine(SIDE.ATTACKER), D.KNIGHTLY, "doktryna atakującego")
	var rider := _first(b, SIDE.ATTACKER, 1)
	var axe := _first(b, SIDE.ATTACKER, 2)
	var enemy := _first(b, SIDE.DEFENDER)
	var base := UnitTypes.speed(U.RIDER) * BattleConfig.SPEED_SUB_PER_TICK
	var with_a7 := base * BattleConfig.A7_CAVALRY_SPEED_PERCENT / 100
	assert_eq(plain.step_of(_first(plain, SIDE.ATTACKER, 1)), with_a7, "A7 bez doktryny")
	assert_eq(b.step_of(rider), with_a7 * CastleDoctrine.KNIGHTLY_SPEED_PERCENT / 100, "A7 × Rycerska")
	assert_eq(b.step_of(axe), plain.step_of(_first(plain, SIDE.ATTACKER, 2)), "piechota bez premii")
	assert_eq(b.step_of(enemy), plain.step_of(_first(plain, SIDE.DEFENDER)), "konnica obrońcy bez premii")
	var p_rider := _first(plain, SIDE.ATTACKER, 1)
	var p_enemy := _first(plain, SIDE.DEFENDER)
	assert_eq(b.unit_damage(rider, enemy), plain.unit_damage(p_rider, p_enemy) * CastleDoctrine.KNIGHTLY_DAMAGE_PERCENT / 100,
			"obrażenia konnicy +20%")
	assert_eq(b.unit_damage(enemy, rider), plain.unit_damage(p_enemy, p_rider), "obrońca bez premii")
	assert_eq(b.unit_damage(axe, enemy), plain.unit_damage(_first(plain, SIDE.ATTACKER, 2), p_enemy), "piechota bez premii")
	b.set_doctrine(SIDE.ATTACKER, D.MERCHANT)
	assert_eq(b.doctrine(SIDE.ATTACKER), D.KNIGHTLY, "jedna doktryna na bitwę")
	var d := _battle(army, army)
	d.set_doctrine(SIDE.DEFENDER, D.KNIGHTLY)
	assert_true(d.doctrines.is_empty(), "doktryna obrońcy idzie tylko z siatki zamku")
	var k := _battle(army, [[U.RIDER, 1]], 1, D.KNIGHTLY)
	assert_eq(k.step_of(_first(k, SIDE.DEFENDER)), _battle(army, [[U.RIDER, 1]]).step_of(_first(_battle(army,
			[[U.RIDER, 1]]), SIDE.DEFENDER)), "Rycerska w obronie nic nie daje")
	return true


## Murów: wał, palisada, pomost, baszta i strażnica obrońcy ×1,15, razem z Gospodarzem grodu; brama i donżon bez premii.
func test_walls_strengthen_defences() -> bool:
	var grid := _grid()
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(3)
	var x0 := ring.position.x
	var y0 := ring.position.y
	var pal := grid.place(Rect2i(x0, y0, 1, 1), K.PALISADE, 1)
	var ram := grid.place(Rect2i(x0 + 1, y0, 1, 1), K.RAMPART, 1)
	var tower := grid.place(Rect2i(x0 + 3, y0, 1, 1), K.TOWER, 1)
	var gate := grid.place(Rect2i(x0 + 5, y0, 1, 1), K.GATE, 1)
	var watch := grid.place(Rect2i(x0 + 7, y0, 2, 2), K.WATCHTOWER, 1)
	var ids: Array[int] = [keep, pal, ram, tower, gate, watch]
	for id in ids:
		assert_true(id > 0, "budynek %d stoi" % id)
	var plain := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	grid.doctrine = D.WALLS
	var b := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	assert_eq(b.doctrine(SIDE.DEFENDER), D.WALLS, "doktryna obrońcy z siatki")
	for id: int in [pal, ram, tower, watch]:
		assert_eq(b.structures[id].max_hp, plain.structures[id].max_hp * CastleDoctrine.WALLS_HP_PERCENT / 100,
				"budynek %d +15%%" % id)
		assert_eq(b.structures[id].hp, b.structures[id].max_hp, "pełne życie na start")
	for id: int in [keep, gate]:
		assert_eq(b.structures[id].max_hp, plain.structures[id].max_hp, "budynek %d bez premii" % id)
	assert_true(CastleDoctrine.walls_bonus(K.PLATFORM), "pomost strzelecki to odcinek muru")
	grid.ruler_perk = RulerPerks.Perk.STEWARD
	var both := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	var steward := plain.structures[tower].max_hp * RulerPerks.STEWARD_HP_PERCENT / 100
	assert_eq(both.structures[tower].max_hp, steward * CastleDoctrine.WALLS_HP_PERCENT / 100, "razem z Gospodarzem")
	assert_eq(both.structures[gate].max_hp, plain.structures[gate].max_hp * RulerPerks.STEWARD_HP_PERCENT / 100,
			"brama tylko z Gospodarzem")
	both.apply_research(SIDE.DEFENDER, _research(["O2"]))
	var o2 := plain.structures[pal].max_hp * RulerPerks.STEWARD_HP_PERCENT / 100 \
			* CastleDoctrine.WALLS_HP_PERCENT / 100 * BattleConfig.O2_PALISADE_HP_PERCENT / 100
	assert_eq(both.structures[pal].max_hp, o2, "O2 na wzmocnioną palisadę, bez podwójnej premii")
	grid.ruler_perk = RulerPerks.Perk.NONE
	grid.doctrine = D.KNIGHTLY
	var knightly := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	assert_eq(knightly.structures[tower].max_hp, plain.structures[tower].max_hp, "inna doktryna: bez premii")
	return true


## Kupiecka: +15% łupu z gracza (razem z Łupieżcą), +10% złota z zamku-bota i z fali PvE.
func test_merchant_loot_and_rewards() -> bool:
	var plain := BattleResult.new()
	plain.won = true
	plain.percent = 60
	plain.compute_player_loot([1000, 1000, 1000, 100])
	assert_eq(plain.loot, [60, 60, 60, 6] as Array[int], "zwykły łup")
	var merchant := BattleResult.new()
	merchant.won = true
	merchant.percent = 60
	merchant.compute_player_loot([1000, 1000, 1000, 100], RulerPerks.Perk.NONE, D.MERCHANT)
	assert_eq(merchant.loot, [69, 69, 69, 6] as Array[int], "Kupiecka: 115% w dół")
	var both := BattleResult.new()
	both.won = true
	both.percent = 60
	both.compute_player_loot([1000, 1000, 1000, 100], RulerPerks.Perk.LOOTER, D.MERCHANT)
	assert_eq(both.loot, [79, 79, 79, 6] as Array[int], "Łupieżca × Kupiecka: 60 → 69 → 79")
	var walls := BattleResult.new()
	walls.won = true
	walls.percent = 60
	walls.compute_player_loot([1000, 1000, 1000, 100], RulerPerks.Perk.NONE, D.WALLS)
	assert_eq(walls.loot, plain.loot, "inna doktryna bez premii")
	var bot := BattleResult.new()
	bot.won = true
	bot.percent = 100
	bot.compute_loot(39, false)
	var bot_m := BattleResult.new()
	bot_m.won = true
	bot_m.percent = 100
	bot_m.compute_loot(39, false, D.MERCHANT)
	var gold := EconomyConfig.Res.GOLD
	assert_eq(bot_m.loot[gold], bot.loot[gold] * CastleDoctrine.MERCHANT_GOLD_PERCENT / 100, "bot: złoto +10%")
	assert_eq(bot_m.loot[EconomyConfig.Res.WOOD], bot.loot[EconomyConfig.Res.WOOD], "bot: drewno bez premii")
	assert_eq(PveWaves.reward(4, D.MERCHANT), [500, 300, 500, 55] as Array[int], "fala PvE: złoto +10%")
	assert_eq(PveWaves.reward(1, D.MERCHANT)[gold], 16, "15 zł → 16 w dół")
	assert_eq(PveWaves.reward(4), PveWaves.REWARDS[4] as Array, "bez doktryny bez zmian")
	return true


## Ten sam seed i ta sama doktryna dają ten sam przebieg, a Rycerska i Murów go zmieniają.
func test_doctrine_changes_battle_deterministically() -> bool:
	var army := [[U.RIDER, 5], [U.AXE_WARRIOR, 6]]
	var crew := [[U.AXE_WARRIOR, 6], [U.SPEARMAN, 4]]
	var plain := _battle(army, crew, 5)
	var led := _battle(army, crew, 5)
	led.set_doctrine(SIDE.ATTACKER, D.KNIGHTLY)
	plain.run()
	led.run()
	assert_true(plain.checksum() != led.checksum(), "Rycerska zmienia przebieg")
	var again := _battle(army, crew, 5)
	again.set_doctrine(SIDE.ATTACKER, D.KNIGHTLY)
	again.run()
	assert_eq(again.checksum(), led.checksum(), "ten sam seed i doktryna: ten sam przebieg")
	var merchant := _battle(army, crew, 5)
	merchant.set_doctrine(SIDE.ATTACKER, D.MERCHANT)
	merchant.run()
	assert_eq(merchant.checksum(), plain.checksum(), "Kupiecka nie zmienia bitwy")
	return true


## Bitwa atakującego na graczu i powtórka obrońcy: doktryna atakującego z serwera, obrońcy z kopii zamku.
func _pvp(attacker_doctrine: Variant, defender_doctrine: Variant) -> Array:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var castle := REPLAY._castle(REPLAY._map_seed())
	var done: Array = ((castle["research"] as Dictionary)["done"] as Array).duplicate()
	done.append("S5")
	(castle["research"] as Dictionary)["done"] = done
	if defender_doctrine != null:
		castle["doctrine"] = defender_doctrine
	var footprint: Array = []
	var keep: Array = []
	for e: Variant in (castle["grid"] as Dictionary)["buildings"] as Array:
		var a := e as Array
		footprint.append([a[3], a[4], a[5], a[6]])
		if int(a[1]) == K.KEEP:
			keep = [a[3], a[4], a[5], a[6]]
	var start := AttackStart.parse_response({"id": REPLAY.ATTACK, "map_seed": REPLAY._map_seed(), "battle_seed": 4343,
			"defender_id": REPLAY.DEFENDER, "footprint": footprint, "keep": keep, "intel": {}})
	var pc := PlayerCastle.from_start(start, REPLAY.ARMY, 0, 1)
	var launch := AttackLaunch.parse_response(REPLAY._wire({"id": REPLAY.ATTACK, "castle": castle, "defense": {},
			"plan": plan.to_server(), "techs": [], "general": null, "ruler_perk": -1, "doctrine": attacker_doctrine}))
	assert_true(pc.apply_launch(launch), "kopia z launch_attack")
	var live := pc.create_battle()
	var trace := REPLAY._trace(live)
	var replay := BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire({"id": REPLAY.ATTACK,
			"map_seed": REPLAY._map_seed(), "battle_seed": 4343, "castle": castle, "defense": {}, "army": REPLAY.ARMY,
			"plan": plan.to_server(), "techs": [], "general": null, "ruler_perk": -1, "doctrine": attacker_doctrine,
			"result": pc.result_of(live).to_server(), "loot": [0, 0, 0, 0], "finished_at": "2026-12-01T10:15:00+00:00"})))
	assert_true(replay != null, "powtórka z odpowiedzi")
	var job := VerifyJob.verify(REPLAY._wire({"id": REPLAY.ATTACK, "map_seed": REPLAY._map_seed(), "battle_seed": 4343,
			"castle": castle, "defense": {}, "army": REPLAY.ARMY, "plan": plan.to_server(), "techs": [], "general": null,
			"ruler_perk": -1, "doctrine": attacker_doctrine}) as Dictionary)
	return [live, trace, replay.create_battle(), pc, job]


func test_pvp_doctrines_match_in_replay_and_verifier() -> bool:
	var led := _pvp(D.KNIGHTLY, D.WALLS)
	var live: Battle = led[0]
	assert_eq(live.doctrine(SIDE.ATTACKER), D.KNIGHTLY, "doktryna atakującego z serwera")
	assert_eq(live.doctrine(SIDE.DEFENDER), D.WALLS, "doktryna obrońcy z kopii zamku")
	assert_eq(REPLAY._trace(led[2]), led[1], "powtórka z doktrynami: ten sam przebieg")
	assert_eq(int((led[4] as Dictionary).get("checksum", -1)), live.checksum(), "worker liczy ten sam przebieg")
	var plain := _pvp(null, null)
	assert_true(plain[1] != led[1], "bez doktryn inny przebieg")
	assert_true((plain[0] as Battle).doctrines.is_empty(), "stary serwer bez doktryny: bez premii")
	assert_eq((_pvp(2.0, null)[3] as PlayerCastle).attacker_doctrine, D.MERCHANT, "liczba z JSON")
	assert_eq((_pvp(5, null)[3] as PlayerCastle).attacker_doctrine, D.NONE, "nieznana doktryna z serwera odpada")
	return true


## Bitwa z zamkiem-botem z danych serwera (`start_attack` i job workera): doktryna atakującego z odpowiedzi.
func test_bot_battle_takes_doctrine_from_server() -> bool:
	var bot := BotRoster.generate(0)
	var army := [[U.RIDER, 5]]
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	var start := {"bot_idx": 0, "battle_seed": 77, "plan": plan.to_server(), "techs": [], "general": null,
			"ruler_perk": -1, "doctrine": D.KNIGHTLY}
	var b := BotBattle.from_start(bot, army, REPLAY._wire(start) as Dictionary)
	assert_true(b != null, "bitwa z odpowiedzi")
	assert_eq(b.doctrine(SIDE.ATTACKER), D.KNIGHTLY, "doktryna z serwera")
	var local := BotBattle.create(bot, army, 77, plan, Research.new(), null, RulerPerks.Perk.NONE, D.KNIGHTLY)
	assert_eq(local.doctrine(SIDE.ATTACKER), D.KNIGHTLY, "bez sieci doktryna z telefonu")
	b.run()
	local.run()
	assert_eq(b.checksum(), local.checksum(), "ta sama bitwa")
	return true


## Okno doktryn w panelu badań: 3 przyciski obok siebie w miejscu szczegółów, cele dotyku ≥ 12×12, teksty mieszczą się.
func test_picker_fits_screen() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := 320.0 - Hud.CORNER_INSET
	var rects := ResearchPanel.picker_rects(left, right)
	assert_eq(rects.size(), 3, "3 przyciski")
	var row := Hud.row_y(view)
	for i in rects.size():
		var r := rects[i]
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku %d" % i)
		assert_true(r.position.x >= left and r.end.x <= right and r.end.y <= row, "przycisk %d na ekranie" % i)
		if i > 0:
			assert_true(not r.intersects(rects[i - 1]), "przyciski osobno")
		var w := int(r.size.x) - 4
		assert_true(PixelFont.text_width(CastleDoctrine.NAMES[i]) <= w, "nazwa %d mieści się" % i)
		assert_true(PixelFont.wrap(CastleDoctrine.EFFECTS[i], w).size() <= ResearchPanel.PICK_LINES - 2, "efekt %d w 2 liniach" % i)
		assert_eq(ResearchPanel.target_at(r.get_center(), view, left, right, 3, true), ResearchPanel.Target.DOCTRINE + i,
				"dotyk przycisku %d" % i)
		assert_true(ResearchPanel.target_at(r.get_center(), view, left, right, 3, false) < ResearchPanel.Target.DOCTRINE,
				"zamknięte okno nie łapie dotyku")
	var c := CastleDoctrine.new()
	assert_eq(ResearchPanel.pick_status(c, D.WALLS, T0), "Darmowy wybór", "pierwszy wybór")
	c.active = D.KNIGHTLY
	assert_eq(ResearchPanel.pick_status(c, D.KNIGHTLY, T0), "aktywna", "aktywna")
	assert_eq(ResearchPanel.pick_status(c, D.WALLS, T0), "100 Zł", "cena zmiany")
	c.changed_s = T0
	var status := ResearchPanel.pick_status(c, D.WALLS, T0 + 60)
	assert_eq(status, "za 7:59:00", "czas do końca blokady")
	assert_true(PixelFont.text_width(status) <= int(rects[0].size.x) - 4, "blokada mieści się")
	var tiles := ResearchPanel.tile_rects(left, right, 4)
	for short in CastleDoctrine.SHORT_NAMES:
		assert_true(PixelFont.text_width(short) <= int(tiles[0].size.x) - 2, "skrót %s na kafelku" % short)
	var lines := ResearchPanel.detail_lines(_research(["S1", "S3", "S5"]), "S5", 2, 0, int(right - left), [], null, c)
	var found := false
	for l: Array in lines:
		if (l[0] as String).begins_with("Doktryna: Rycerska"):
			found = true
		assert_true(PixelFont.text_width(l[0] as String) <= int(right - left), "linia mieści się")
	assert_true(found, "szczegóły S5 pokazują aktywną doktrynę")
	return true


## Liczby serwera (`*_castle_doctrine.sql`) te same co w grze: znaczniki w komentarzu i wzory w funkcjach.
func test_server_constants_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("KNIGHTLY = %d, WALLS = %d, MERCHANT = %d" % [D.KNIGHTLY, D.WALLS, D.MERCHANT]), "numery")
	assert_true(sql.contains("DOCTRINE_TECH = \"%s\"" % CastleDoctrine.TECH), "technologia")
	assert_true(sql.contains("private.json_int(p_data -> 'doctrine', 0, %d)" % (CastleDoctrine.count() - 1)), "zakres numeru")
	assert_true(sql.contains("@> '[\"%s\"]'::jsonb" % CastleDoctrine.TECH), "S5 w badaniach")
	assert_true(sql.contains("KNIGHTLY_SPEED_PERCENT = %d" % CastleDoctrine.KNIGHTLY_SPEED_PERCENT), "szybkość Rycerskiej")
	assert_true(sql.contains("KNIGHTLY_DAMAGE_PERCENT = %d" % CastleDoctrine.KNIGHTLY_DAMAGE_PERCENT), "obrażenia Rycerskiej")
	assert_true(sql.contains("WALLS_HP_PERCENT = %d" % CastleDoctrine.WALLS_HP_PERCENT), "Murów")
	var loot := CastleDoctrine.MERCHANT_LOOT_PERCENT
	var gold := CastleDoctrine.MERCHANT_GOLD_PERCENT
	assert_true(sql.contains("MERCHANT_LOOT_PERCENT = %d" % loot), "łup Kupieckiej w komentarzu")
	assert_true(sql.contains("MERCHANT_GOLD_PERCENT = %d" % gold), "złoto Kupieckiej w komentarzu")
	var m := D.MERCHANT
	assert_true(sql.contains(("if a.attacker_doctrine = %d and a.defender_id is not null then\n      v_cap := v_cap * %d / 100;"
			+ "\n    elsif a.attacker_doctrine = %d and i = 3 then\n      v_cap := v_cap * %d / 100;") % [m, loot, m, gold]),
			"łup i złoto z bota w end_attack")
	assert_true(sql.contains(("if a.attacker_doctrine = %d and a.defender_id is not null then\n      v_loot[i + 1] := "
			+ "v_loot[i + 1] * %d / 100;\n    elsif a.attacker_doctrine = %d and i = 3 then\n      v_loot[i + 1] := "
			+ "v_loot[i + 1] * %d / 100;") % [m, loot, m, gold]), "łup i złoto z bota w attack_loot")
	assert_true(sql.contains("private.castle_doctrine((select c.data from public.castles c where c.player_id = p_player)) = %d" % m),
			"Kupiecka w end_wave")
	assert_true(sql.contains("v_reward[4] := v_reward[4] * %d / 100;" % gold), "złoto z fali w end_wave")
	var change := CastleDoctrine.CHANGE_GOLD
	assert_true(sql.contains("CHANGE_GOLD = %d" % change), "cena zmiany w komentarzu")
	assert_true(sql.contains("CHANGE_COOLDOWN_H = %d" % CastleDoctrine.CHANGE_COOLDOWN_H), "blokada w komentarzu")
	assert_true(sql.contains("interval '%d hours'" % CastleDoctrine.CHANGE_COOLDOWN_H), "blokada w wyzwalaczu")
	assert_true(sql.contains(">= %d then" % change), "pokrycie zmiany w wyzwalaczu")
	assert_true(sql.contains("%d * greatest(new.doctrine_paid - old.doctrine_paid, 0)" % change), "wydatek w bilansie")
	assert_true(sql.contains("- %d * coalesce((select c.doctrine_paid" % change), "zmiany w budżecie złota")
	# fale PvE i boty: te same skarbce i nagrody co w grze
	assert_true(sql.contains(str(PveWaves.REWARDS)), "nagrody fal")
	assert_true(sql.contains("GOLD_BASE = %d, GOLD_STEP = %d" % [BattleResult.GOLD_BASE, BattleResult.GOLD_STEP]), "skarbiec bota")
	return true
