extends TestCase
## VerifyJob (#303): ten sam job → ten sam wynik/checksum; zgodność z bitwą atakującego jak
## `test_replay.gd`; zły job → błąd, nie crash. Bez sieci.

const REPLAY := preload("res://tests/test_replay.gd")
const U := UnitTypes.Unit
const K := BuildingTypes.Kind
## Artyleria epoki VI (#1089): po oddziale każdego działa i piechota, plan z Bombardowaniem oraz badania, które ją zmieniają.
const ARTILLERY_ARMY := [[U.HOWITZER, 2], [U.ROCKETS, 3], [U.TWELVE_POUNDER, 2], [U.HORSE_ARTILLERY, 2], [U.FUSILIER, 6]]
const ARTILLERY_TECHS := ["A14", "A16", "A17", "A18", "A20", "A37"]
const ARTILLERY_SEED := 5
const ARTILLERY_BATTLE_SEED := 1089
## Inżynieria epoki VI (#1090): Minierzy bez rozkazu przy zamkniętym murze, Pontonier przy Taranie i piechota.
const ENGINEER_ARMY := [[U.POWDER_MINER, 6], [U.RAM, 1], [U.PONTONEER, 1], [U.FUSILIER, 6]]
const ENGINEER_TECHS := ["A14", "A16", "A32", "A33", "A34"]
const ENGINEER_BATTLE_SEED := 1090


## Job w kształcie odpowiedzi `attack_replay` (+ sim_version projektu), przez JSON jak z workera.
func _job(plan: AttackPlan, techs: Array, result: BattleResult = null) -> Dictionary:
	var r := result if result != null else BattleResult.new()
	var raw := {
		"id": REPLAY.ATTACK,
		"map_seed": REPLAY._map_seed(),
		"battle_seed": 4141,
		"castle": REPLAY._castle(REPLAY._map_seed()),
		"defense": {},
		"army": REPLAY.ARMY,
		"plan": plan.to_server(),
		"techs": techs,
		"result": r.to_server(),
		"loot": [10, 20, 0, 0],
		"finished_at": "2026-11-21T10:15:00.123+00:00",
		"sim_version": VerifyJob.project_sim_version(),
	}
	return REPLAY._wire(raw) as Dictionary


## Zamek epoki VI: donżon i dwie chaty drwali za zamkniętym murem. Zwraca [siatka, id chaty
## do Bombardowania].
## Z `flooded` mur ma dookoła dwa rzędy Fosy zalewowej (poza drogą, gdzie fosa nie stoi) i bramę od zachodu.
static func _walled_grid(flooded: bool = false) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(ARTILLERY_SEED))
	grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, 26)
	var keep := grid.place(grid.keep_spot(WorldSeed.KEEP_MAX_RING), K.KEEP, 26)
	var ring := grid.buildings[keep].grow(4)
	if flooded:
		grid.place(Rect2i(ring.position + Vector2i(0, 4), Vector2i(BuildingTypes.size_of(K.GATE).y, BuildingTypes.size_of(K.GATE).x)), K.GATE, 21)
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			if x == ring.position.x or x == ring.end.x - 1 or y == ring.position.y or y == ring.end.y - 1:
				grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	# mur nie stoi na drodze, więc w te przerwy idzie brama (wchodzi też w sąsiedni odcinek muru)
	var gate := BuildingTypes.size_of(K.GATE)
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var rim := x == ring.position.x or x == ring.end.x - 1 or y == ring.position.y or y == ring.end.y - 1
			if rim and grid.building_at(Vector2i(x, y)) == 0:
				var flat := y == ring.position.y or y == ring.end.y - 1
				grid.place(Rect2i(Vector2i(x, y), gate if flat else Vector2i(gate.y, gate.x)), K.GATE, 21)
	if flooded:
		var moat := ring.grow(2)
		for y in range(moat.position.y, moat.end.y):
			for x in range(moat.position.x, moat.end.x):
				if not ring.has_point(Vector2i(x, y)):
					grid.place(Rect2i(x, y, 1, 1), K.WATER_MOAT, 11)
	var hut := BuildingTypes.size_of(K.LUMBER_HUT)
	var target := grid.place(Rect2i(ring.position + Vector2i.ONE, hut), K.LUMBER_HUT, 1)
	grid.place(Rect2i(Vector2i(ring.end.x - 1 - hut.x, ring.position.y + 1), hut), K.LUMBER_HUT, 1)
	return [grid, target]


## Job z artylerią epoki VI (#1089): Haubice bombardują chatę za murem, Rakiety strzelają z rozrzutem z seeda bitwy.
## Ten sam job liczy pack weryfikacji (`verify_pack_fixture.gd`).
static func artillery_job(battle_seed: int = ARTILLERY_BATTLE_SEED) -> Dictionary:
	var made := _walled_grid()
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.BOMBARDMENT, (made[0] as BuildGrid).buildings[made[1] as int].position)
	return _age_six_job(made[0] as BuildGrid, ARTILLERY_ARMY, plan, ARTILLERY_TECHS, battle_seed)


## Job z inżynierią epoki VI (#1090): mina pod murem za Fosą zalewową i most dla Tarana. Liczy go też pack.
static func engineer_job(battle_seed: int = ENGINEER_BATTLE_SEED) -> Dictionary:
	var made := _walled_grid(true)
	var grid := made[0] as BuildGrid
	var plan := AttackPlan.new()
	plan.add(4, AttackPlan.Manoeuvre.FRONTAL, grid.buildings[made[1] as int].position)
	var job := _age_six_job(grid, ENGINEER_ARMY, plan, ENGINEER_TECHS, battle_seed)
	job["side"] = AttackSide.Side.WEST  # z tej strony nie ma drogi, więc nie ma suchego przejścia
	return job


static func _age_six_job(grid: BuildGrid, army: Array, plan: AttackPlan, techs: Array, battle_seed: int) -> Dictionary:
	var rec := Recruitment.new()
	rec.load_data({"squads": [[1, U.ARCHER, 6]]}, grid, 0)
	var save := SaveGame.to_dict(ARTILLERY_SEED, grid, Economy.new(0), BuildQueue.new(), Research.new(), null, rec)
	return REPLAY._wire({
		"id": REPLAY.ATTACK,
		"map_seed": ARTILLERY_SEED,
		"battle_seed": battle_seed,
		"castle": CastleSync.castle_data(save),
		"defense": {},
		"army": army,
		"plan": plan.to_server(),
		"techs": techs,
		"sim_version": VerifyJob.project_sim_version(),
	}) as Dictionary


func _run_to_result(b: Battle) -> Dictionary:
	b.run(BattleConfig.time_limit_ticks())
	var result := BattleResult.of(b)
	var survivors := b.survivors(Battle.Side.ATTACKER)
	while survivors.size() < REPLAY.ARMY.size():
		survivors.append(0)
	return {
		"won": result.won,
		"percent": result.percent,
		"stars": result.stars.duplicate(),
		"destroyed_ids": result.destroyed_ids.duplicate(),
		"survivors": survivors,
		"ticks": b.tick,
		"checksum": b.checksum(),
	}


## Ten sam job dwa razy: identyczny wynik i checksum (determinizm workera).
func test_same_job_same_checksum() -> bool:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var job := _job(plan, ["A7", "A1"])
	var a := VerifyJob.verify(job)
	var b := VerifyJob.verify(job)
	assert_true(not a.has(VerifyJob.ERROR_KEY), "pierwszy przebieg OK")
	assert_true(not b.has(VerifyJob.ERROR_KEY), "drugi przebieg OK")
	assert_eq(a.get("checksum"), b.get("checksum"), "ten sam checksum")
	assert_eq(a.get("won"), b.get("won"), "ta sama wygrana")
	assert_eq(a.get("percent"), b.get("percent"), "ten sam procent")
	assert_eq(a.get("stars"), b.get("stars"), "te same gwiazdki")
	assert_eq(a.get("destroyed_ids"), b.get("destroyed_ids"), "te same zniszczenia")
	assert_eq(a.get("survivors"), b.get("survivors"), "ci sami ocaleli")
	assert_eq(a.get("ticks"), b.get("ticks"), "ten sam czas")
	assert_eq(a.get("fielded"), REPLAY.ARMY.size(), "bez fal cała armia na polu (#691)")
	assert_eq(a.get("sim_version"), VerifyJob.project_sim_version(), "sim_version z projektu")
	return true


## Wynik VerifyJob zgadza się z bitwą atakującego (fikstura jak `test_replay_matches_attacker_battle`).
func test_matches_attacker_battle() -> bool:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var techs := ["A7", "A1", "G2"]
	var pc := REPLAY._attacker(plan, techs)
	assert_true(pc != null, "atakujący dostaje kopię")
	var live := pc.create_battle()
	var expected := _run_to_result(live)
	assert_true(live.winner != Battle.Winner.NONE, "bitwa się kończy")
	var job := _job(plan, techs, pc.result_of(live))
	# bez claimed result — worker claim może podać same dane bitwy
	job.erase("result")
	job.erase("loot")
	job.erase("finished_at")
	var got := VerifyJob.verify(job)
	assert_true(not got.has(VerifyJob.ERROR_KEY), "verify OK")
	assert_eq(got.get("checksum"), expected.get("checksum"), "checksum jak u atakującego")
	assert_eq(got.get("won"), expected.get("won"), "wygrana")
	assert_eq(got.get("percent"), expected.get("percent"), "procent")
	assert_eq(got.get("stars"), expected.get("stars"), "gwiazdki")
	assert_eq(got.get("destroyed_ids"), expected.get("destroyed_ids"), "zniszczenia")
	assert_eq(got.get("survivors"), expected.get("survivors"), "ocaleli")
	assert_eq(got.get("ticks"), expected.get("ticks"), "ticki")
	# job z deklarowanym wynikiem: ten sam przebieg (result i tak jest nadpisywany)
	var with_result := _job(plan, techs, pc.result_of(live))
	var again := VerifyJob.verify(with_result)
	assert_eq(again.get("checksum"), expected.get("checksum"), "z wynikiem w jobie: ten sam checksum")
	return true


## Job z artylerią epoki VI (#1089), ten sam, który liczy pack: strzela każde działo, Bombardowanie burzy wskazaną chatę
## za murem, a wynik zależy tylko od seeda bitwy.
func test_artillery_job() -> bool:
	var job := artillery_job()
	var got := VerifyJob.verify(job)
	assert_true(not got.has(VerifyJob.ERROR_KEY), "verify OK")
	var other := VerifyJob.verify(artillery_job(ARTILLERY_BATTLE_SEED + 1))
	assert_true(other.get("checksum") != got.get("checksum"), "inny seed bitwy, inny przebieg")
	var replay := BattleReplay.from_response(AttackReplay.parse_response(VerifyJob._normalize(job)))
	var b := replay.create_battle()
	var hut := _walled_grid()[1] as int
	assert_eq(b.structures[hut].kind, K.LUMBER_HUT, "chata z planu jest w kopii zamku")
	assert_true(b.bombard_target(replay.castle.plan.order_for(1), 1) == b.structures[hut], "Bombardowanie wskazuje chatę za murem")
	b = replay.create_battle()
	b.record_fx = true
	b.run(BattleConfig.time_limit_ticks())
	assert_eq(b.checksum(), got.get("checksum"), "ta sama bitwa co w VerifyJob")
	var shooters := {}
	for e in b.take_fx():
		if e[1] == Battle.Fx.SHOT:
			shooters[e[2]] = true
	for u: int in [U.HOWITZER, U.ROCKETS, U.TWELVE_POUNDER, U.HORSE_ARTILLERY]:
		assert_true(shooters.has(u), "%s strzela" % UnitTypes.unit_name(u))
	assert_true((got.get("destroyed_ids") as Array).has(hut), "wskazana chata pada")
	return true


## Job z inżynierią epoki VI (#1090), ten sam, który liczy pack: Minier wysadza mur, a Pontonier stawia most.
func test_engineer_job() -> bool:
	var job := engineer_job()
	var got := VerifyJob.verify(job)
	assert_true(not got.has(VerifyJob.ERROR_KEY), "verify OK")
	assert_eq(VerifyJob.verify(engineer_job()), got, "ten sam seed, ten sam wynik")
	var replay := BattleReplay.from_response(AttackReplay.parse_response(VerifyJob._normalize(job)))
	var b := replay.create_battle()
	b.run(BattleConfig.time_limit_ticks())
	assert_eq(b.checksum(), got.get("checksum"), "ta sama bitwa co w VerifyJob")
	assert_true(not b.pontoons.is_empty(), "Pontonier postawił most")
	assert_true(b.fighters.any(func(f: Battle.Fighter) -> bool: return f.unit == U.POWDER_MINER and f.hp <= 0), "Minier zginął")
	assert_true(not (got.get("destroyed_ids") as Array).is_empty(), "mina zburzyła odcinek")
	return true


## Zniekształcony claimed result nie blokuje weryfikacji i nie zmienia checksumu.
func test_poisoned_claimed_result_ignored() -> bool:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var clean := VerifyJob.verify(_job(plan, ["A7"]))
	assert_true(not clean.has(VerifyJob.ERROR_KEY), "czysty job OK")
	var poisoned := _job(plan, ["A7"])
	poisoned["result"] = {"won": true, "percent": 999, "stars": []}
	poisoned["loot"] = "x"
	poisoned["finished_at"] = "nie-data"
	var got := VerifyJob.verify(poisoned)
	assert_true(not got.has(VerifyJob.ERROR_KEY), "zatruty result nie blokuje")
	assert_eq(got.get("checksum"), clean.get("checksum"), "ten sam checksum co bez result")
	return true


## Job z attack_id (także gdy id=null) i bez sim_version: działa, sim_version z projektu.
func test_attack_id_and_project_sim_version() -> bool:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var job := _job(plan, ["A7"])
	job["id"] = null
	job["attack_id"] = REPLAY.ATTACK
	job.erase("sim_version")
	var got := VerifyJob.verify(job)
	assert_true(not got.has(VerifyJob.ERROR_KEY), "verify z attack_id przy id=null")
	assert_eq(got.get("sim_version"), VerifyJob.project_sim_version(), "sim_version z project.godot")
	assert_true(int(got.get("sim_version")) > 0, "wersja projektu niezerowa")
	return true


## sim_version z jobu inna niż pack/projekt → błąd, bez symulacji.
func test_sim_version_mismatch() -> bool:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var job := _job(plan, ["A7"])
	job["sim_version"] = VerifyJob.project_sim_version() + 1
	assert_eq(VerifyJob.verify(job).get(VerifyJob.ERROR_KEY), "sim_version_mismatch", "inna wersja")
	job["sim_version"] = "x"
	assert_eq(VerifyJob.verify(job).get(VerifyJob.ERROR_KEY), "sim_version_mismatch", "nie-liczba")
	return true


## Zły job → słownik z error, bez crasha.
func test_bad_job_returns_error() -> bool:
	assert_eq(VerifyJob.verify({}).get(VerifyJob.ERROR_KEY), "empty_job", "pusty")
	assert_eq(VerifyJob.verify({"id": "x"}).get(VerifyJob.ERROR_KEY), "invalid_job", "bez pól")
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var raw := _job(plan, [])
	raw["army"] = []
	assert_eq(VerifyJob.verify(raw).get(VerifyJob.ERROR_KEY), "invalid_job", "pusta armia")
	raw = _job(plan, [])
	raw["plan"] = []
	assert_eq(VerifyJob.verify(raw).get(VerifyJob.ERROR_KEY), "invalid_castle", "bez planu")
	raw = _job(plan, [])
	raw["castle"] = {"grid": {}}
	assert_eq(VerifyJob.verify(raw).get(VerifyJob.ERROR_KEY), "invalid_castle", "kopia bez donżonu")
	raw = _job(plan, [])
	raw["army"] = [[99, 1]]
	assert_eq(VerifyJob.verify(raw).get(VerifyJob.ERROR_KEY), "invalid_job", "zły rodzaj jednostki")
	return true
