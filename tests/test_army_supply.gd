extends TestCase
## Zaopatrzenie armii (#1376, ADR 0243): zapotrzebowanie, odejmowanie towarów z odpowiedzi serwera, premia do szkolenia,
## zapis i zgodność liczb z migracją `*_army_supply.sql` (pgTAP: `army_supply_test.sql`).

const U := UnitTypes.Unit
const G := GoodsConfig.Good
const T0 := 1_000_000_000
const MIGRATION := "res://supabase/migrations/20270628100000_army_supply.sql"


func _army(units: Dictionary) -> Recruitment:
	var r := Recruitment.new()
	for unit: int in units:
		var left := int(units[unit])
		while left > 0:
			var s := r.squad(r.add_squad(unit))
			s.count = mini(left, 10)
			left -= s.count
	return r


func test_demand() -> bool:
	var r := _army({U.ARCHER: 20, U.RIDER: 10, U.RAM: 2})
	assert_eq(ArmySupply.demand(r, 1), {G.BOW: 10, G.ARROW: 300, G.SADDLE: 5}, "połowa kosztu, bez koni i machin")
	assert_eq(ArmySupply.demand(r, 0), {}, "epoka I nie zużywa")
	assert_eq(ArmySupply.demand(_army({U.AXE_WARRIOR: 1}), 1), {}, "jedna jednostka: w dół do zera")
	assert_eq(ArmySupply.demand(_army({U.BUCKLER_SWORDSMAN: 10}), 3), {G.SWORD: 5, G.IRON_BUCKLER: 5}, "sprzęt epoki IV")
	return true


func test_consume_and_toggle_save() -> bool:
	var goods := Goods.new(T0)
	assert_true(goods.supply, "domyślnie włączone")
	goods.amounts[G.ARROW] = 1000
	goods.amounts[G.BOW] = 3
	goods.consume({G.ARROW: 300, G.BOW: 5})
	assert_eq(goods.amounts[G.ARROW], 700, "odjęte")
	assert_eq(goods.amounts[G.BOW], 0, "nie poniżej zera")
	goods.supply = false
	var back := Goods.new(T0)
	back.load_data(goods.save_data())
	assert_true(not back.supply, "przełącznik w zapisie")
	var old := goods.save_data()
	old.erase("supply")
	back.load_data(old)
	assert_true(back.supply, "stary zapis: włączone")
	assert_eq(Goods.new(T0).save_data().get("supply"), true, "serwer dostaje zgodę")
	return true


func test_training_bonus() -> bool:
	var goods := Goods.new(T0)
	var r := Recruitment.new()
	assert_true(not ArmySupply.active(goods, r, T0), "bez premii")
	r.supplied_until_ms = T0 + 1000
	assert_true(ArmySupply.active(goods, r, T0), "premia trwa")
	assert_true(not ArmySupply.active(goods, r, T0 + 1000), "premia minęła")
	goods.supply = false
	assert_true(not ArmySupply.active(goods, r, T0), "wyłączone wstrzymuje premię")
	assert_eq(ArmySupply.train_ms(20000, true), 18000, "90% czasu")
	assert_eq(ArmySupply.train_ms(33, true), 29, "w dół")
	assert_eq(ArmySupply.train_ms(20000, false), 20000, "bez premii bez zmian")
	assert_true(RecruitPanel.time_upkeep_text(U.TREBUCHET, "", null, true) != RecruitPanel.time_upkeep_text(U.TREBUCHET),
		"panel Wojsko pokazuje krótszy czas")
	return true


func test_bonus_save_is_local() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	var r := Recruitment.new()
	r.supplied_until_ms = T0 + 5000
	var data := r.save_data()
	assert_true(not Recruitment.server_data(data).has("supplied_until_ms"), "na serwer nie idzie")
	var back := Recruitment.new()
	back.load_data(data, grid, T0)
	assert_eq(back.supplied_until_ms, T0 + 5000, "wczytane")
	data["supplied_until_ms"] = T0 * 5
	back.load_data(data, grid, T0)
	assert_eq(back.supplied_until_ms, T0 + ArmySupply.DAY_MS, "najwyżej doba od teraz")
	return true


func test_server_response() -> bool:
	var rows := [{"revision": 3, "supply_applied": {"17": 300, "15": 5}, "supply_left_ms": 86400000.0}]
	assert_eq(CastleSync.supply_from_rows(rows), {G.ARROW: 300, G.BOW: 5}, "zużyte towary")
	assert_eq(CastleSync.supply_left_from_rows(rows), ArmySupply.DAY_MS, "reszta premii")
	assert_eq(CastleSync.supply_from_rows([{"supply_applied": {"17": -5}}]), {}, "ujemna odpada")
	assert_eq(CastleSync.supply_from_rows([{"revision": 3}]), {}, "bez pola")
	assert_eq(CastleSync.supply_left_from_rows([{"supply_left_ms": "x"}]), 0, "zła reszta")
	return true


func test_stats_panel() -> bool:
	var goods := Goods.new(T0)
	var r := Recruitment.new()
	assert_eq(StatsPanel.supply_text(goods, r, T0), "bierze ponad 300", "bez premii")
	r.supplied_until_ms = T0 + 3600 * 1000
	assert_true(StatsPanel.supply_text(goods, r, T0).begins_with("szkolenie -10%"), "z premią")
	goods.supply = false
	assert_eq(StatsPanel.supply_text(goods, r, T0), "", "wyłączone")
	var view := Vector2(320, 180)
	var b := Hud.content_bounds(view, Rect2(Vector2.ZERO, view))
	var rect := StatsPanel.supply_rect(b.x)
	assert_true(rect.size.y >= 12 and rect.end.x < b.y - 90, "cel dotyku i miejsce na stan")
	assert_true(rect.end.y <= StatsPanel.list_top(StatsPanel.Tab.ARMORY), "nad listą")
	assert_eq(StatsPanel.target_at(rect.get_center(), view, b.x, b.y, StatsPanel.Tab.ARMORY), StatsPanel.Target.SUPPLY, "dotyk")
	assert_true(StatsPanel.target_at(rect.get_center(), view, b.x, b.y, StatsPanel.Tab.ARMY) != StatsPanel.Target.SUPPLY,
		"tylko w Zbrojowni")
	return true


## Liczby serwera takie same jak w ArmySupply.
func test_server_numbers() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("::bigint) * %d / 100 as n" % ArmySupply.DEMAND_PERCENT), "zapotrzebowanie")
	assert_true(sql.contains("10000000), 0) - %d, 0)" % ArmySupply.RESERVE), "nietykalny zapas")
	assert_true(sql.contains("v_supply := %d;" % ArmySupply.TRAIN_PERCENT), "czas szkolenia")
	assert_true(sql.contains("castle_age(old.data) >= %d then" % ArmySupply.FIRST_AGE), "od epoki II")
	assert_eq(ArmySupply.EXCLUDED, [21] as Array[int], "koń w grze")
	assert_true(sql.contains("c.key <> '21'"), "koń na serwerze")
	assert_true(sql.contains("private.siege_upkeep_rate(s.unit) = 0"), "machiny płacą złotem")
	return true


## Serwer liczy czas z premią jeszcze godzinę po jej końcu, bo zlecenie ma czas z chwili złożenia. Najdłuższa kolejka
## budynku musi się w tej godzinie zmieścić, inaczej uczciwy zapis odpadłby jako `train_too_fast`.
func test_longest_queue_fits_server_grace() -> bool:
	assert_true(FileAccess.get_file_as_string(MIGRATION).contains("old.supplied_until + interval '1 hour'"), "godzina na serwerze")
	for level in range(1, RecruitmentConfig.TRAINING_SLOTS.size() + 1):
		for unit in UnitTypes.count():
			var n := RecruitmentConfig.training_slots(level)
			if UnitTypes.is_support(unit):
				n = mini(n, RecruitmentConfig.MAX_TENTS)
			assert_true(n * RecruitmentConfig.train_ms(unit, level) < 3600 * 1000, "poziom %d, jednostka %d" % [level, unit])
	return true
