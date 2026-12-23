extends TestCase
## Szukanie wroga po siatce (Battle._enemy_for) daje ten sam cel co przejrzenie wszystkich jednostek po kolei, także
## w środku kroku, gdy jednostki już się przesunęły albo padły, a siatka jest z początku kroku.

const PER_SQUAD := 4


## Wzorzec: najbliższy żywy wróg w zasięgu wzroku po przejrzeniu wszystkich w kolejności jednostek.
func _plain(b: Battle, f: Battle.Fighter) -> Battle.Fighter:
	if UnitTypes.attack(f.unit) <= 0 or BattleConfig.WALL_ONLY.has(f.unit):
		return null
	var extra := BattleConfig.DEFENDER_AGGRO_EXTRA if f.side == Battle.Side.DEFENDER else BattleConfig.AGGRO_EXTRA
	var sight := (b.range_of(f) + extra) * BattleConfig.SUB
	var sniper := BattleConfig.SNIPER_UNITS.has(f.unit)
	var harrier := BattleConfig.SHOOTER_HUNTERS.has(f.unit)  # Strzelec konny (#624) i Ułan (#1088): strzelcy w polu widzenia
	var reach := maxi(1, b.range_of(f)) * BattleConfig.SUB if sniper else sight
	var blind := b.min_range_of(f) * BattleConfig.SUB
	var walls := f.climbed or b.range_of(f) >= BattleConfig.RANGED_MIN_RANGE
	var best: Battle.Fighter = null
	var best_d := 0
	var aimed: Battle.Fighter = null
	var aimed_rank := 0
	var aimed_d := 0
	for o in b.fighters:
		var d := (o.x - f.x) * (o.x - f.x) + (o.y - f.y) * (o.y - f.y)
		if o.side == f.side or not o.alive() or o.aboard != 0 or d > sight * sight or d < blind * blind:
			continue
		if o.wall != 0 and not walls and not b._on_keep(o):
			continue
		if f.unit == UnitTypes.Unit.RIDER and UnitTypes.speed(o.unit) <= BattleConfig.RIDER_IGNORES_SPEED \
				and d > BattleConfig.SUB * BattleConfig.SUB * 2:
			continue
		if (sniper or harrier) and d <= reach * reach:
			var rank := b._sniper_rank(o.unit) if sniper else b._harrier_rank(o.unit)
			if rank >= 0 and (aimed == null or rank < aimed_rank or (rank == aimed_rank and d < aimed_d)):
				aimed = o
				aimed_rank = rank
				aimed_d = d
		if best == null or d < best_d:
			best = o
			best_d = d
	return aimed if aimed != null else best


## Ile jednostek dostaje inny cel niż we wzorcu.
func _wrong(b: Battle) -> int:
	var wrong := 0
	for f in b.fighters:
		if f.alive() and b._enemy_for(f) != _plain(b, f):
			wrong += 1
	return wrong


## Bitwa z wszystkimi rodzajami jednostek po obu stronach, rozrzuconymi po środku mapy.
func _battle(rng: RandomNumberGenerator) -> Battle:
	var bot := BotRoster.generate(BotRoster.first_of_age(1))
	var squads: Array = []
	for unit in UnitTypes.count():
		squads.append([unit, PER_SQUAD])
	var b := Battle.create_squads(bot.grid, bot.objective, squads, squads, bot.spawn, 5)
	for f in b.fighters:
		f.x = rng.randi_range(16 * BattleConfig.SUB, 48 * BattleConfig.SUB)
		f.y = rng.randi_range(16 * BattleConfig.SUB, 48 * BattleConfig.SUB)
	return b


func test_same_target_as_plain_search() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 5:
		assert_eq(_wrong(_battle(rng)), 0, "układ %d" % i)
	return true


func test_same_target_after_moves_and_deaths_in_step() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 5:
		var b := _battle(rng)
		b._near_refresh()
		b._stepping = true
		for f in b.fighters:
			f.x += rng.randi_range(-Battle.NEAR_MARGIN, Battle.NEAR_MARGIN)
			f.y += rng.randi_range(-Battle.NEAR_MARGIN, Battle.NEAR_MARGIN)
			if rng.randi_range(0, 4) == 0:
				f.hp = 0
		assert_eq(_wrong(b), 0, "układ %d" % i)
	return true


func test_jump_in_step_refreshes_search() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var b := _battle(rng)
	b._near_refresh()
	b._stepping = true
	for f in b.fighters:
		if f.id % 3 == 0:
			b._put(f, Vector2i(rng.randi_range(4, 60), rng.randi_range(4, 60)))
	assert_eq(_wrong(b), 0, "po przeskokach")
	return true
