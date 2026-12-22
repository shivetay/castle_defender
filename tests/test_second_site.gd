extends TestCase
## U6 Drugi plac budowy (#1250, ADR 0216, epoka III, wymaga U4): dwie budowy naraz, a miejsc czekających tyle co dotąd.
## Serwer (`*_second_site.sql`, pgTAP `second_site_test.sql`) przyjmuje dwie równoległe budowy tylko z U6.

const SEC := 1000
const MIN := 60 * SEC
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
const MIGRATION := "res://supabase/migrations/20270526120000_second_site.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.Res.size():
		e.capacities[res] = 1_000_000_000
		e.amounts[res] = 500_000_000
	e.last_update_ms = T0
	return e


## Wolna kratka dla budynku `kind`, szukana spiralnie od środka.
func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if grid.placement_for(c + Vector2i(dx, dy), kind) != Rect2i():
					return c + Vector2i(dx, dy)
	return Vector2i(-1, -1)


## Zamek epoki III z chatami drwala na poziomie 1, bez zleceń. Zwraca [siatka, id chat].
func _castle(huts: int) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 11)
	var ids: Array[int] = []
	for i in huts:
		ids.append(grid.place_kind(_free_cell(grid, K.LUMBER_HUT), K.LUMBER_HUT, 1))
	return [grid, ids]


## Kolejka z `builders` placami i zleceniami o czasach `minutes`.
func _queue(grid: BuildGrid, ids: Array[int], minutes: Array[int], builders: int) -> BuildQueue:
	var q := BuildQueue.new()
	q.set_builders(builders, T0)
	for i in minutes.size():
		assert_eq(q.order_upgrade(grid, _rich(), ids[i], T0), BuildQueue.Result.OK, "zlecenie %d" % i)
		q.orders[i].duration_ms = minutes[i] * MIN
	return q


func _starts(q: BuildQueue) -> Array[int]:
	var out: Array[int] = []
	for o in q.orders:
		@warning_ignore("integer_division")
		out.append(-1 if o.start_ms < 0 else (o.start_ms - T0) / MIN)
	return out


func test_tech() -> bool:
	assert_eq(TechTree.tech_name("U6"), "Drugi plac budowy", "nazwa")
	assert_eq(TechTree.requires("U6"), ["U4"] as Array[String], "wymaga U4")
	assert_eq(_research(["U1", "U4"]).check("U6", 2), Research.Result.OK, "do zbadania w epoce III")
	assert_eq(_research(["U1", "U4"]).check("U6", 1), Research.Result.WRONG_AGE, "nie w epoce II")
	assert_eq(_research(["U1"]).check("U6", 2), Research.Result.MISSING_REQUIREMENTS, "bez U4 nie")
	assert_eq(ResearchConfig.tech_cost("U6"), [3240, 2430, 10530, 0] as Array[int], "koszt ×3, bez złota")
	assert_eq(ResearchConfig.tech_time_ms("U6"), 36720 * SEC, "10 h 12 min")
	assert_eq(BuildConfig.builders(null), 1, "bez badań jeden plac")
	assert_eq(BuildConfig.builders(_research(["U4"])), 1, "bez U6 jeden plac")
	assert_eq(BuildConfig.builders(_research(["U6"])), 2, "z U6 dwa place")
	return true


func test_two_run_rest_waits() -> bool:
	var c := _castle(4)
	var one := _queue(c[0], c[1], [10, 20, 30], 1)
	assert_eq(_starts(one), [0, -1, -1] as Array[int], "bez U6 trwa jedna")
	assert_eq(one.capacity(), 4, "1 + 3 miejsca")
	c = _castle(4)
	var two := _queue(c[0], c[1], [10, 20, 30], 2)
	assert_eq(_starts(two), [0, 0, -1] as Array[int], "z U6 trwają dwie, trzecia czeka")
	assert_eq(two.capacity(), 5, "2 + 3 miejsca")
	two.extra_slots = 4
	assert_eq(two.capacity(), 9, "z kupionymi miejscami")
	return true


## Zlecenia 10, 25, 30 i 5 minut: trzecie rusza po pierwszym (10), czwarte po drugim (25).
func test_finish_independently_offline() -> bool:
	var c := _castle(4)
	var grid: BuildGrid = c[0]
	var ids: Array[int] = c[1]
	var q := _queue(grid, ids, [10, 25, 30, 5], 2)
	assert_eq(q.remaining_ms(ids[2], T0), 40 * MIN, "trzecie: 10 + 30")
	assert_eq(q.remaining_ms(ids[3], T0), 30 * MIN, "czwarte: 25 + 5")
	assert_eq(q.next_done().building_id, ids[0], "pierwsza skończy się chata 10 min")
	assert_eq(q.longest().building_id, ids[1], "najdłużej potrwa chata 25 min")
	var done := q.update(T0 + 26 * MIN, grid, _rich())
	assert_eq(done.size(), 2, "po 26 minutach skończone dwie")
	assert_eq(_starts(q), [10, 25] as Array[int], "następne ruszyły w chwili zwolnienia placu")
	var rest := q.update(T0 + 60 * MIN, grid, _rich())
	assert_eq([rest[0].building_id, rest[1].building_id], [ids[3], ids[2]], "czwarte (30) przed trzecim (40)")
	return true


func test_same_result_in_steps_and_at_once() -> bool:
	var a := _castle(4)
	var b := _castle(4)
	var qa := _queue(a[0], a[1], [10, 25, 30, 5], 2)
	var qb := _queue(b[0], b[1], [10, 25, 30, 5], 2)
	var ea := _rich()
	var eb := _rich()
	qa.update(T0 + 60 * MIN, a[0], ea)
	for m in 61:
		qb.update(T0 + m * MIN, b[0], eb)
	assert_eq((a[0] as BuildGrid).levels, (b[0] as BuildGrid).levels, "te same poziomy")
	assert_eq(ea.amounts, eb.amounts, "ta sama produkcja")
	return true


## U6 kończy się w trakcie nieobecności: czekające zlecenie rusza w tej chwili.
func test_second_site_opens_when_researched() -> bool:
	var c := _castle(3)
	var grid: BuildGrid = c[0]
	var q := _queue(grid, c[1], [60, 60, 60], 1)
	var r := _research(["U1", "U4"])
	r.jobs = [Research.Job.new("U6", T0, 15 * MIN, [] as Array[int])]
	q.update(T0 + 20 * MIN, grid, _rich(), r)
	assert_eq(_starts(q), [0, 15, -1] as Array[int], "drugi plac od końca badania")
	return true


func test_cancel_starts_next() -> bool:
	var c := _castle(3)
	var ids: Array[int] = c[1]
	var q := _queue(c[0], ids, [10, 20, 30], 2)
	q.cancel(c[0], _rich(), ids[1], T0 + 5 * MIN)
	assert_eq(_starts(q), [0, 5] as Array[int], "wolny plac bierze następne, trwające bez zmian")
	return true


func test_speed_up_takes_longest() -> bool:
	var c := _castle(3)
	var ids: Array[int] = c[1]
	var q := _queue(c[0], ids, [10, 20, 90], 2)
	assert_true(q.speed_up(15 * MIN, T0), "skrócenie działa")
	assert_eq(q.remaining_ms(ids[1], T0), 5 * MIN, "krótsza o 15 min ta, której zostało więcej")
	assert_eq(q.remaining_ms(ids[0], T0), 10 * MIN, "druga bez zmian")
	return true


func test_progress_of_both() -> bool:
	var c := _castle(3)
	var ids: Array[int] = c[1]
	var q := _queue(c[0], ids, [10, 20, 30], 2)
	var now := T0 + 5 * MIN
	assert_eq([q.progress_permille(ids[0], now), q.progress_permille(ids[1], now), q.progress_permille(ids[2], now)],
			[500, 250, 0], "pasek obu trwających")
	var rows := QueuePanel.building_rows(q, now)
	assert_eq([rows[0].waiting, rows[1].waiting, rows[2].waiting], [false, false, true], "dwa trwające wiersze w Kolejce")
	assert_eq([rows[1].progress, rows[2].progress], [250, -1], "postęp drugiego wiersza")
	return true


func test_save_round_trip() -> bool:
	var c := _castle(4)
	var grid: BuildGrid = c[0]
	var q := _queue(grid, c[1], [10, 25, 30, 5], 2)
	q.update(T0 + 12 * MIN, grid, _rich())
	var loaded := BuildQueue.new()
	loaded.set_builders(2, T0)
	assert_eq(loaded.load_data(q.save_data(), grid, T0 + 12 * MIN), 0, "nic nie pominięte")
	assert_eq(_starts(loaded), _starts(q), "początki obu budów")
	return true


func test_server_rules_match() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains('"U6": [2, ["U4"]]'), "drzewko serwera")
	assert_true(sql.contains('"U6": [3240, 2430, 10530, 0, 36720000]'), "koszt i czas")
	assert_true(sql.contains("private.tech_done(p_castle, '%s') then %d else %d end"
			% [BuildConfig.SECOND_SITE_TECH, BuildConfig.MAX_BUILDERS, BuildConfig.BUILDERS]), "place jak BuildConfig.builders")
	assert_true(sql.contains("> private.builders(p_castle) + %d + private.queue_extra_slots(p_castle)" % BuildConfig.MAX_WAITING),
			"limit zleceń jak BuildQueue.capacity")
	return true
