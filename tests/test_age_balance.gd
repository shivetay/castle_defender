extends TestCase
## Balans epok (#262, ADR 0009): każda kolejna epoka płynnie wynika z poprzedniej. Pełna armia epoki II
## zdobywa zamek epoki I na maksimum, a pełna armia epoki I nie zdobywa zamku tuż po przejściu (II.1).
## Pojedynki idą w symulacji bitwy ze stałym seedem, więc wynik jest zawsze ten sam.
## Koszty i czasy: krzywa przez 15 poziomów nie spada na przejściach I.5 → II.1 i II.5 → III.1, a każdy
## koszt mieści się w magazynie, który da się mieć przy Dworze danego poziomu.

const K := BuildingTypes.Kind
## Ile Magazynów potrzeba na przebudowę Dworu na kolejną epokę (ADR 0123): 4 w epoce I, 5 w epokach II i III.
const MANOR_WAREHOUSES := 5
const U := UnitTypes.Unit
## Zamek z pełnym układem epoki I (zewnętrzny wał, 4 wieże, budynki rekrutacji): ostatni bot epoki I.
const LAYOUT_BOT := BotRoster.COUNT_PER_AGE - 1
const SEED := 262
## Dwór II.5: ostatni poziom epoki II (epoka III to #104, test_age_three).
const AGE_II_TOP := 10


## Pełna armia w oddziałach po SQUAD_SIZE z rodzajów `units` (po kolei, w kółko) do limitu `limit`.
func _army(units: Array[int], limit: int) -> Array:
	var out: Array = []
	var left := limit
	var i := 0
	while left > 0:
		var n := mini(left, RecruitmentConfig.SQUAD_SIZE)
		out.append([units[i % units.size()], n])
		left -= n
		i += 1
	return out


## Limit armii przy samym Dworze na poziomie `manor` (bez Koszar).
func _limit_at(manor: int) -> int:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(SEED)))
	grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, manor)
	return Recruitment.army_limit(grid)


func _age_i_army(limit: int) -> Array:
	return _army([U.AXE_WARRIOR, U.ARCHER, U.SHIELDBEARER, U.RIDER, U.JAVELINEER], limit)


func _age_ii_army(limit: int) -> Array:
	return _army([U.SPEARMAN, U.GAMBESON_WARRIOR, U.REFLEX_ARCHER, U.LANCER], limit)


## Zamek z układu LAYOUT_BOT ze wszystkimi budynkami z poziomami na poziomie `level`.
func _castle(level: int) -> BotCastle:
	var bot := BotRoster.generate(LAYOUT_BOT)
	for id: int in bot.grid.levels:
		if BuildingTypes.has_levels(bot.grid.kinds[id]):
			bot.grid.levels[id] = level
	return bot


func _duel(bot: BotCastle, attackers: Array, defenders: Array) -> BattleResult:
	var b := Battle.create_squads(bot.grid, bot.objective, attackers, defenders, bot.spawn, SEED)
	b.run()
	return BattleResult.of(b)


func test_full_age_ii_army_takes_max_age_i_castle() -> bool:
	assert_eq(_limit_at(AGE_II_TOP), 90, "limit przy Dworze II.5")
	var bot := _castle(Ages.LEVELS_PER_AGE)
	var r := _duel(bot, _age_ii_army(_limit_at(AGE_II_TOP)), _age_i_army(_limit_at(Ages.LEVELS_PER_AGE)))
	print("    epoka II → zamek I.5: wygrana %s, zniszczenia %d%%" % [r.won, r.percent])
	assert_true(r.won, "armia epoki II zdobywa zamek epoki I na maksimum")
	return true


func test_full_age_i_army_loses_to_age_ii_castle() -> bool:
	assert_eq(_limit_at(Ages.LEVELS_PER_AGE), 50, "limit przy Dworze 5")
	var level := Ages.total_level(1, 1)
	var bot := _castle(level)
	var r := _duel(bot, _age_i_army(_limit_at(Ages.LEVELS_PER_AGE)), _age_i_army(_limit_at(level)))
	print("    epoka I → zamek II.1: wygrana %s, zniszczenia %d%%" % [r.won, r.percent])
	assert_true(not r.won, "armia epoki I nie zdobywa zamku epoki II.1")
	return true


## Czy pełna armia z rodzajów `units` (Dwór i po jednym budynku każdej klasy) bez badań zdobywa zamek `i`.
func _full_army_takes(i: int, units: Array[int]) -> bool:
	var level := BotRoster.building_level(i)
	var limit := _limit_at(level)
	for kind: int in RecruitmentConfig.ARMY_PER_LEVEL:
		limit += int(RecruitmentConfig.ARMY_PER_LEVEL[kind]) * Ages.bonus_level(level)
	var b := BotBattle.create(BotRoster.generate(i), _army(units, limit), SEED, AttackPlan.new(), Research.new(), null, -1)
	b.run()
	return BattleResult.of(b).won


## Pełna armia epoki V zdobywa pierwszy zamek z Drogą krytą i ostatni, z Rawelinem (#1306).
func test_full_age_v_army_takes_bots_with_covered_way() -> bool:
	for i: int in [BotRoster.first_of_age(4) + BotRoster.COVERED_WAY_FROM_RANK, BotRoster.first_of_age(5) - 1]:
		assert_true(_full_army_takes(i, [U.HAJDUK, U.MUSKETEER, U.GUARDSMAN, U.SHARPSHOOTER, U.HUSSAR]), "zamek %d" % (i + 1))
	return true


## Pełna armia epoki VI zdobywa ostatni zamek epoki VI: Kazamaty, Forty, Stok i strzelające Reduty (#1092).
func test_full_age_vi_army_takes_last_bot() -> bool:
	assert_true(_full_army_takes(BotRoster.COUNT - 1, [U.VOLTIGEUR, U.FUSILIER, U.GRENADIER, U.CUIRASSIER, U.UHLAN]),
			"zamek 120")
	return true


func test_duels_are_deterministic() -> bool:
	for level: int in [Ages.LEVELS_PER_AGE, Ages.total_level(1, 1)]:
		var army := _age_ii_army(_limit_at(AGE_II_TOP))
		var bot := _castle(level)
		var a := Battle.create_squads(bot.grid, bot.objective, army, _age_i_army(50), bot.spawn, SEED)
		var b := Battle.create_squads(_castle(level).grid, bot.objective, army, _age_i_army(50), bot.spawn, SEED)
		a.run()
		b.run()
		assert_eq(a.checksum(), b.checksum(), "poziom %d: ten sam seed, ten sam przebieg" % level)
		assert_eq(BattleResult.of(a).percent, BattleResult.of(b).percent, "poziom %d: ten sam wynik" % level)
	return true


## Koszt i czas poziomu n+1 nie są mniejsze niż poziomu n, dla każdego rodzaju i surowca (#262): umocnienia
## w epoce II biorą połowę przyrostu krzywej ponad poziom 5. Dwór ma jeden poziom na epokę (ADR 0123), więc rosną
## jego przebudowy na kolejne epoki (poziomy 10, 15, 20).
func test_cost_and_time_never_drop() -> bool:
	for age in range(2, Ages.COUNT):
		var now := BuildConfig.cost(K.MANOR, Ages.total_level(age - 1, Ages.LEVELS_PER_AGE))
		var next := BuildConfig.cost(K.MANOR, Ages.total_level(age, Ages.LEVELS_PER_AGE))
		for res in now.size():
			assert_true(next[res] >= now[res], "przebudowa Dworu na epokę %d surowiec %d" % [age, res])
	for kind in K.size():
		if kind == K.MANOR:
			continue
		# budynek złota (#1036, ADR 0148) kończy się na 15, a złoto za poziom zaczyna nową epokę od 1. poziomu ×2,5,
		# więc na wejściu w epokę może być niższe niż na 3. poziomie poprzedniej (decyzja właścicielki, #1035)
		var gold_kind := BuildConfig.is_gold_building(kind)
		for level in range(1, BuildConfig.GOLD_LEVELS_PER_AGE * Ages.COUNT if gold_kind else Ages.MAX_TOTAL_LEVEL):
			var now := BuildConfig.cost(kind, level)
			var next := BuildConfig.cost(kind, level + 1)
			for res in now.size():
				if gold_kind and res == EconomyConfig.Res.GOLD and BuildConfig.is_age_step(kind, level + 1):
					continue
				assert_true(next[res] >= now[res], "rodzaj %d poziom %d → %d surowiec %d" % [kind, level, level + 1, res])
			var t_now := BuildConfig.time_ms(kind, level)
			var t_next := BuildConfig.time_ms(kind, level + 1)
			assert_true(t_next >= t_now, "czas rodzaju %d poziom %d → %d" % [kind, level, level + 1])
	return true


## Każdy koszt poziomu mieści się w magazynie osiągalnym przy Dworze tego poziomu (gród plus Magazyn
## najwyżej na poziomie Dworu). Przebudowa Dworu na epokę (ADR 0123) kosztuje sumę pięciu dawnych poziomów, więc
## mieści się dopiero z MANOR_WAREHOUSES Magazynami na poziomie Dworu poprzedniej epoki (decyzja właścicielki).
func test_every_cost_fits_reachable_storage() -> bool:
	for kind in K.size():
		for level in range(1, Ages.MAX_TOTAL_LEVEL + 1):
			var manor := level - Ages.LEVELS_PER_AGE if kind == K.MANOR else level
			var warehouses := MANOR_WAREHOUSES if kind == K.MANOR else 1
			var cap := EconomyConfig.CAPACITY[EconomyConfig.Res.WOOD]
			if manor >= 1:
				cap += warehouses * EconomyConfig.WAREHOUSE_CAPACITY[mini(manor, EconomyConfig.WAREHOUSE_CAPACITY.size()) - 1]
			var c := BuildConfig.cost(kind, level)
			for res in c.size():
				if EconomyConfig.is_capped(res):
					assert_true(c[res] <= cap, "rodzaj %d poziom %d surowiec %d: %d > %d" % [kind, level, res, c[res], cap])
	return true
