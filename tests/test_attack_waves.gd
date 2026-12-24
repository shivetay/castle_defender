extends TestCase
## Fale ataku w drodze przez serwer (#691, ADR 0070): żądanie startu niesie `front` tylko przy rezerwach,
## odpowiedź startu, powtórka i job workera niosą `front` i `squad_limit`, a atakujący, powtórka u obrońcy
## i worker liczą tę samą bitwę z rezerwami. Złe fale odrzucają atak. Bez sieci.

const REPLAY := preload("res://tests/test_replay.gd")
const BOTS := preload("res://tests/test_bot_verify.gd")
const U := UnitTypes.Unit
## Armia z rezerwami: 3 oddziały 1. fali (plan z test_replay) i 2 w rezerwie.
const ARMY := [[U.AXE_WARRIOR, 10], [U.AXE_WARRIOR, 8], [U.RIDER, 5], [U.ARCHER, 6], [U.AXE_WARRIOR, 5]]
const FRONT := 3
const LIMIT := 3


## Atakujący jak REPLAY._attacker, ale z armią z rezerwami i falami w odpowiedzi startu.
static func _attacker(plan: AttackPlan, front: Variant = FRONT, limit: Variant = LIMIT) -> PlayerCastle:
	var castle := REPLAY._castle(REPLAY._map_seed())
	var footprint: Array = []
	var keep: Array = []
	for e: Variant in (castle["grid"] as Dictionary)["buildings"] as Array:
		var a := e as Array
		footprint.append([a[3], a[4], a[5], a[6]])
		if int(a[1]) == BuildingTypes.Kind.KEEP:
			keep = [a[3], a[4], a[5], a[6]]
	var start := AttackStart.parse_response(REPLAY._wire({"id": REPLAY.ATTACK, "map_seed": REPLAY._map_seed(),
			"battle_seed": 4141, "defender_id": REPLAY.DEFENDER, "footprint": footprint, "keep": keep, "intel": {},
			"front": front, "squad_limit": limit}))
	var pc := PlayerCastle.from_start(start, ARMY, 0, 1)
	if pc == null:
		return null
	var launch := AttackLaunch.parse_response(REPLAY._wire({"id": REPLAY.ATTACK, "castle": castle, "defense": {},
			"plan": plan.to_server(), "techs": ["A1"]}))
	return pc if pc.apply_launch(launch) else null


static func _replay_fields(plan: AttackPlan) -> Dictionary:
	return {"id": REPLAY.ATTACK, "map_seed": REPLAY._map_seed(), "battle_seed": 4141,
			"castle": REPLAY._castle(REPLAY._map_seed()), "defense": {}, "army": ARMY, "plan": plan.to_server(),
			"techs": ["A1"], "front": FRONT, "squad_limit": LIMIT, "result": BattleResult.new().to_server(),
			"loot": [0, 0, 0, 0], "finished_at": "2026-12-03T10:15:00.123+00:00"}


func _attackers_on_field(b: Battle) -> int:
	var seen: Dictionary[int, bool] = {}
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER:
			seen[f.squad] = true
	return seen.size()


func test_start_request_sends_front_only_with_reserves() -> bool:
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	assert_eq(AttackStart.request_player("x", ARMY, FRONT).get("front"), FRONT, "gracz: front przy rezerwach")
	assert_true(not AttackStart.request_player("x", ARMY).has("front"), "bez frontu bez pola")
	assert_true(not AttackStart.request_player("x", ARMY, ARMY.size()).has("front"), "bez rezerw bez pola")
	assert_eq(AttackStart.request_bot(1, ARMY, plan, -1, 2).get("front"), 2, "bot: front przy rezerwach")
	assert_true(not AttackStart.request_bot(1, ARMY.slice(0, 2), plan, -1, 2).has("front"), "bot bez rezerw")
	return true


func test_player_battle_with_reserves_matches_replay_and_worker() -> bool:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var pc := _attacker(plan)
	assert_true(pc != null, "atakujący z falami")
	assert_eq(pc.waves, Vector2i(FRONT, LIMIT), "fale z odpowiedzi startu")
	var live := pc.create_battle()
	assert_eq(_attackers_on_field(live), LIMIT, "na starcie tylko 1. fala")
	var expected := REPLAY._trace(live)
	var replay := BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire(_replay_fields(plan))))
	assert_true(replay != null, "powtórka z falami")
	assert_eq(REPLAY._trace(replay.create_battle()), expected, "powtórka jak bitwa atakującego")
	var job := REPLAY._wire(_replay_fields(plan)) as Dictionary
	job["sim_version"] = VerifyJob.project_sim_version()
	var got := VerifyJob.verify(job)
	assert_true(not got.has(VerifyJob.ERROR_KEY), "worker OK: %s" % got)
	assert_eq(got.get("checksum"), expected[-1], "worker jak atakujący")
	assert_eq((got.get("survivors") as Array).size(), ARMY.size(), "ocaleli dla całej armii")
	return true


func test_bad_waves_reject_attack() -> bool:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	assert_true(_attacker(plan, 2, 2) == null, "2. fala ponad limit")
	assert_true(_attacker(plan, 4, 3) == null, "1. fala ponad limit")
	assert_true(_attacker(plan, "3", 3) == null, "front nie liczba")
	assert_true(_attacker(plan, FRONT, null) == null, "front bez limitu")
	var wide := REPLAY._plan(REPLAY._keep_cell())
	wide.add(4, AttackPlan.Manoeuvre.FRONTAL)
	assert_true(_attacker(wide) != null, "plan z rozkazem rezerwy (ADR 0176)")
	wide.order_for(4).start = AttackPlan.Start.AFTER_SQUAD
	wide.order_for(4).start_value = 1
	assert_true(_attacker(wide) == null, "rezerwa czeka na oddział 1. fali")
	var raw := _replay_fields(plan)
	raw["front"] = 1
	assert_true(BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire(raw))) == null,
			"powtórka z falami ponad limit")
	var job := REPLAY._wire(raw) as Dictionary
	assert_true(VerifyJob.verify(job).has(VerifyJob.ERROR_KEY), "worker odrzuca złe fale")
	return true


func test_old_attack_without_front_is_unchanged() -> bool:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var old := REPLAY._attacker(plan, ["A1"])
	assert_eq(old.waves, Vector2i.ZERO, "stary serwer: bez fal")
	var raw := _replay_fields(plan)
	raw.erase("front")
	raw.erase("squad_limit")
	raw["army"] = REPLAY.ARMY
	var replay := BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire(raw)))
	assert_eq(REPLAY._trace(replay.create_battle()), REPLAY._trace(old.create_battle()), "przebieg bez zmian")
	return true


func test_bot_battle_with_reserves_matches_worker() -> bool:
	var bot := BotRoster.generate(BOTS.BOT)
	var plan := BOTS._plan(bot)
	var army := BOTS.ARMY + [[U.ARCHER, 6], [U.AXE_WARRIOR, 4]]
	var start := AttackStart.parse_response(REPLAY._wire({"id": BOTS.ATTACK, "bot_idx": BOTS.BOT,
			"map_seed": BotRoster.seed_of(BOTS.BOT), "battle_seed": BOTS.SEED, "plan": plan.to_server(),
			"techs": [], "general": null, "ruler_perk": -1, "front": 3, "squad_limit": 3}))
	assert_eq(start.get("front"), 3.0, "odpowiedź startu niesie front")
	var b := BotBattle.from_start(bot, army, start)
	assert_true(b != null, "bitwa z botem z falami")
	assert_eq(b.front, 3, "1. fala z serwera")
	b.run(BattleConfig.time_limit_ticks())
	var job := BOTS._job(plan, [])
	job["army"] = army
	job["front"] = 3
	job["squad_limit"] = 3
	job["general"] = null
	var got := VerifyJob.verify(job)
	assert_true(not got.has(VerifyJob.ERROR_KEY), "worker OK: %s" % got)
	assert_eq(got.get("checksum"), b.checksum(), "worker jak telefon")
	assert_eq(got.get("fielded"), b.fielded(army.size()), "oddziały na polu")
	var bad := start.duplicate(true)
	bad["front"] = 1
	assert_true(BotBattle.from_start(bot, army, bad) == null, "2. fala ponad limit")
	var local := BotBattle.create(bot, army, 1, plan, Research.new(), null, RulerPerks.Perk.NONE,
			CastleDoctrine.Doctrine.NONE, Vector2i(3, 3))
	assert_eq(local.front, 3, "bitwa bez serwera też z falami")
	return true


## 3 i 4 fale (ADR 0172): żądanie niesie wielkości, a telefon, powtórka i worker liczą tę samą bitwę.
func test_wave_sizes_reach_battle_replay_and_worker() -> bool:
	var sizes: Array[int] = [1, 2, 2]
	assert_eq(AttackStart.request_player("x", ARMY, 1, "", sizes).get("waves"), sizes, "gracz: wielkości fal")
	assert_true(not AttackStart.request_player("x", ARMY, 1).has("waves"), "dwie fale bez wielkości")
	assert_eq(AttackStart.request_bot(1, ARMY, null, -1, 1, sizes).get("waves"), sizes, "bot: wielkości fal")
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	var raw := _replay_fields(plan)
	raw["front"] = 1
	raw["squad_limit"] = 2
	raw["waves"] = sizes
	var replay := BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire(raw)))
	assert_true(replay != null, "powtórka z 3 falami")
	var b := replay.create_battle()
	assert_eq(b.wave_of(ARMY.size()), 3, "ostatni oddział w 3. fali")
	var job := REPLAY._wire(raw) as Dictionary
	job["sim_version"] = VerifyJob.project_sim_version()
	var got := VerifyJob.verify(job)
	assert_true(not got.has(VerifyJob.ERROR_KEY), "worker OK: %s" % got)
	assert_eq(got.get("checksum"), REPLAY._trace(b)[-1], "worker jak powtórka")
	var start := {"id": "a", "map_seed": 5, "battle_seed": 1, "bot_idx": 1, "front": 1, "squad_limit": 2, "waves": sizes}
	assert_eq(AttackStart.parse_response(start).get("waves"), sizes, "odpowiedź startu niesie wielkości")
	raw["waves"] = [1, 1, 1]
	assert_true(BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire(raw))) == null, "zła suma fal")
	return true


## Rozkazy rezerw (ADR 0176): telefon, powtórka i worker liczą tę samą bitwę, inną niż bez nich.
func test_reserve_orders_reach_replay_and_worker() -> bool:
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	var sums: Array = []
	for own: bool in [false, true]:
		if own:
			for sq in range(2, ARMY.size() + 1):
				var o := plan.add(sq, AttackPlan.default_manoeuvre(int(ARMY[sq - 1][0])))
				o.waypoints.append(Vector2i(20, 40))
				o.start = AttackPlan.Start.AFTER_SECONDS
				o.start_value = 10
		var raw := _replay_fields(plan)
		raw["front"] = 1
		raw["squad_limit"] = 2
		raw["waves"] = [1, 2, 2]
		var replay := BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire(raw)))
		assert_true(replay != null, "powtórka, rozkazy rezerw: %s" % own)
		var sum: Variant = REPLAY._trace(replay.create_battle())[-1]
		var job := REPLAY._wire(raw) as Dictionary
		job["sim_version"] = VerifyJob.project_sim_version()
		var got := VerifyJob.verify(job)
		assert_true(not got.has(VerifyJob.ERROR_KEY), "worker OK: %s" % got)
		assert_eq(got.get("checksum"), sum, "worker jak powtórka")
		sums.append(sum)
	assert_true(sums[0] != sums[1], "rozkazy rezerw zmieniają bitwę")
	return true


func _function_body(sql: String, name: String) -> String:
	var from := sql.find("function " + name)
	return sql.substr(from, sql.find("$$;", from) - from)


## Migracja rozkazów rezerw (ADR 0176): check_plan różni się od poprzedniego tylko limitem rozmiaru, więc strażniki
## zakresów z innych testów dalej go pilnują, a oba wejścia serwera przyjmują rozkaz dla każdego oddziału armii.
func test_wave_orders_migration() -> bool:
	var sql := FileAccess.get_file_as_string("res://supabase/migrations/20270301100000_attack_wave_orders.sql")
	var old := FileAccess.get_file_as_string("res://supabase/migrations/20261206120000_cavalry_hunt.sql")
	var body := _function_body(sql, "private.check_plan(")
	assert_true(body.length() > 500, "check_plan jest w migracji")
	assert_eq(body, _function_body(old, "private.check_plan(").replace("> 8192", "> 16384"), "zmiana tylko w rozmiarze")
	assert_true(sql.contains("WAVE_ORDERS_SIM_VERSION = 2402") and sql.contains("< 2402"), "wersja symulacji")
	for f: String in ["launch_attack", "start_attack"]:
		var fn := FileAccess.get_file_as_string("res://supabase/functions/%s/index.ts" % f)
		assert_true(fn.contains("MAX_WAVES = %d;" % BattleConfig.ATTACK_WAVES)
				and fn.contains("b.plan.length > MAX_WAVES * MAX_ORDERS"), "%s: plan do 4 × 9 rozkazów" % f)
	return true


## Liczby z migracji fal i Edge Function są te same co w grze (znaczniki w komentarzach SQL).
func test_server_constants_match_game() -> bool:
	var sql := FileAccess.get_file_as_string("res://supabase/migrations/20261203210000_attack_waves.sql")
	assert_true(not sql.is_empty(), "migracja jest")
	var four_sql := FileAccess.get_file_as_string("res://supabase/migrations/20270223100000_attack_four_waves.sql")
	assert_true(four_sql.contains("ATTACK_WAVES = %d" % BattleConfig.ATTACK_WAVES), "pułap fal")
	assert_true(four_sql.contains("(array%s)" % str(AttackPlan.MAX_SQUADS_BY_AGE)), "limity epok w begin_attack z falami")
	assert_true(four_sql.contains("not between 3 and %d" % BattleConfig.ATTACK_WAVES), "pułap fal w begin_attack")
	assert_true(four_sql.contains("WAVE_SIZES_SIM_VERSION = 2101") and four_sql.contains("sim_version < 2101"),
			"wersja symulacji z wielkościami fal")
	var squads_sql := FileAccess.get_file_as_string("res://supabase/migrations/20270222110000_attack_squads_per_wave.sql")
	assert_true(squads_sql.contains("MAX_SQUADS_BY_AGE = %s" % str(AttackPlan.MAX_SQUADS_BY_AGE)), "limity epok")
	assert_true(squads_sql.contains("(array%s)" % str(AttackPlan.MAX_SQUADS_BY_AGE)), "limity epok w begin_attack")
	var army_sql := FileAccess.get_file_as_string("res://supabase/migrations/20270617100000_age_six_army.sql")
	assert_true(army_sql.contains("attacker_squad_limit between 1 and %d)" % AttackPlan.MAX_SQUADS), "zakres limitu z U12 (#794)")
	# wersja symulacji z rezerwami: pierwsze wydanie po 0.10.0 (starszy pack liczyłby całą armię naraz)
	assert_true(sql.contains("WAVES_SIM_VERSION = 1001") and sql.contains("sim_version < 1001"), "wersja symulacji")
	assert_true(VerifyJob.project_sim_version() >= 1000, "gra nie starsza niż 0.10.0")
	var fn := FileAccess.get_file_as_string("res://supabase/functions/start_attack/index.ts")
	assert_true(fn.contains("\"front\"") and fn.contains("p_front: front"), "start_attack przyjmuje front")
	assert_true(fn.contains("MAX_WAVES = %d;" % BattleConfig.ATTACK_WAVES) and fn.contains("MAX_ORDERS = %d;" % AttackPlan.MAX_SQUADS)
			and fn.contains("MAX_ENTRIES = %d;" % AttackPlan.MAX_WAVE_ENTRIES)
			and fn.contains("army.length > MAX_WAVES * MAX_ENTRIES"), "Edge Function: armia do 4 × 13 wpisów, z pomocnikami (#1343)")
	assert_true(fn.contains("p_waves: waves") and fn.contains("payload.waves = row.waves"), "start_attack: wielkości fal")
	var finish := FileAccess.get_file_as_string("res://supabase/functions/finish_attack/index.ts")
	assert_true(finish.contains("survivors.length > %d" % AttackReplay.MAX_SQUADS), "finish_attack: ocaleli całej armii")
	var replay := FileAccess.get_file_as_string("res://supabase/functions/attack_replay/index.ts")
	assert_true(replay.contains("squad_limit: row.squad_limit") and replay.contains("waves: row.waves"),
			"powtórka oddaje fale")
	return true
