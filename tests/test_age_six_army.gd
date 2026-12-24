extends TestCase
## Wojsko epoki VI (#794, ADR 0237): U11 Chirurgia polowa (50% rannych), U12 Ordre de bataille (+1 oddział w każdej fali)
## i G17 Intendentura (szkolenie w 70% czasu). Pasek oddziałów z małą strzałką i te same liczby na serwerze.

const MIGRATION := "res://supabase/migrations/20270617100000_age_six_army.sql"
const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)
const AGE_SIX := 5
const RECRUITMENT := preload("res://tests/test_recruitment.gd")
const T0 := 1_000_000


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _axes(n: int) -> Array[int]:
	var out: Array[int] = []
	for i in n:
		out.append(U.AXE_WARRIOR)
	return out


## G17: czas w dół, potem Wojewoda; bez badania nic się nie zmienia.
func test_supply_shortens_training() -> bool:
	var done := _research(["G17"] as Array[String])
	assert_eq(RecruitmentConfig.supplied_ms(100000, _research([])), 100000, "bez badania")
	assert_eq(RecruitmentConfig.supplied_ms(100000, null), 100000, "bez stanu badań")
	assert_eq(RecruitmentConfig.supplied_ms(100000, done), 70000, "70% czasu")
	assert_eq(RecruitmentConfig.supplied_ms(33, done), 23, "w dół do pełnych ms")
	assert_eq(Rulers.train_ms(RecruitmentConfig.supplied_ms(100000, done), Rulers.WOJEWODA), 56000, "z Wojewodą 56%")
	assert_true(RecruitPanel.time_upkeep_text(U.AXE_WARRIOR, "", done) != RecruitPanel.time_upkeep_text(U.AXE_WARRIOR),
			"panel Wojsko pokazuje krótszy czas")
	return true


## Zlecenie bierze czas z chwili złożenia: Intendentura zbadana później go nie zmienia.
func test_order_takes_supplied_time() -> bool:
	var c := RECRUITMENT.new()._castle()
	var research := c["r"] as Research
	research.done.erase("G17")
	var rec := Recruitment.new()
	var before := _order_ms(rec, c)
	assert_eq(before, RecruitmentConfig.train_ms(U.ARCHER, 1), "bez Intendentury")
	research.done["G17"] = true
	@warning_ignore("integer_division")
	assert_eq(_order_ms(rec, c), before * 70 / 100, "nowe zlecenie krótsze")
	assert_eq(rec.orders[0].duration_ms, before, "poprzednie bez zmian")
	return true


func _order_ms(rec: Recruitment, c: Dictionary) -> int:
	assert_eq(rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0),
			Recruitment.Result.OK, "zlecenie przyjęte")
	return rec.orders[-1].duration_ms


## U11: najwyższy procent bez sumowania, namiot dodaje 15 po wygranej.
func test_field_surgery() -> bool:
	var r := _research(["U2", "U11"] as Array[String])
	assert_eq(r.wounded_percent(null), 50, "U2 i U11: 50%, nie 60%")
	assert_eq(r.attack_wounded_percent(true, true, null), 65, "z namiotem po wygranej 65%")
	assert_eq(r.attack_wounded_percent(true, false, null), 50, "po przegranej bez namiotu")
	return true


## U12: +1 w każdej epoce, plan i fale z 9 oddziałami; bez badania 9 dalej za dużo.
func test_order_of_battle() -> bool:
	var done := _research(["U12"] as Array[String])
	assert_eq(AttackPlan.max_squads(AGE_SIX, done), 9, "epoka VI z U12")
	assert_eq(AttackPlan.max_squads(AGE_SIX, done), AttackPlan.MAX_SQUADS, "najwyższy limit")
	assert_eq(AttackPlan.max_squads(AGE_SIX, _research([])), 8, "bez U12")
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	assert_eq(plan.problem(9, AGE_SIX, done, _axes(9)), "", "9 oddziałów z U12")
	assert_true(not plan.problem(9, AGE_SIX, _research([]), _axes(9)).is_empty(), "9 oddziałów bez U12")
	assert_true(not plan.problem(10, AGE_SIX, done, _axes(10)).is_empty(), "10 oddziałów z U12")
	assert_eq(AttackPlan.waves_from(9, 9, 18, null, _axes(18)), Vector2i(9, 9), "dwie fale po 9")
	assert_eq(AttackPlan.waves_from(9, 10, 18, null, _axes(18)), Vector2i(-1, -1), "limit 10 odrzucony")
	return true


## 9 kafelków wypełnia ekran 320 px, a na węższym pasku strzałka pokazuje resztę.
func test_squad_strip_pages() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var n := AttackPlan.MAX_SQUADS
	assert_eq(AttackPanel.squads_shown(b.x, b.y, n), n, "9 kafelków naraz")
	var step := AttackPanel.squad_step(b.x, b.y, n)
	assert_true(AttackPanel.squad_rect(VIEW, b.x, n - 1, step).end.x <= b.y, "ostatni w granicy treści")
	for i in n - 1:
		assert_true(not AttackPanel.squad_rect(VIEW, b.x, i, step).intersects(AttackPanel.squad_rect(VIEW, b.x, i + 1, step)),
				"kafelki %d i %d się nie nakładają" % [i, i + 1])
	var right := b.y - 20.0
	var page := AttackPanel.squads_shown(b.x, right, n)
	assert_true(page < n, "wąski pasek nie mieści 9")
	var arrow := AttackPanel.more_rect(VIEW, right)
	var narrow := AttackPanel.squad_step(b.x, right, n)
	assert_true(AttackPanel.squad_rect(VIEW, b.x, page - 1, narrow).end.x < arrow.position.x, "strzałka za kafelkami")
	assert_true(arrow.size.x >= 12 and arrow.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_eq(AttackPanel.target_at(arrow.get_center(), VIEW, b.x, right, n), AttackPanel.Target.MORE_SQUADS, "strzałka")
	var next := AttackPanel.next_start(n, page, 0)
	assert_eq(AttackPanel.target_at(AttackPanel.squad_rect(VIEW, b.x, 0, narrow).get_center(), VIEW, b.x, right, n, 1, next),
			AttackPanel.Target.SQUAD + next, "pierwszy kafelek drugiej strony")
	assert_eq(AttackPanel.next_start(n, page, next), 0, "po ostatniej stronie znów pierwsza")
	return true


## Serwer: procent szkolenia, limit fali z epoki i U12, zakresy kolumn, bez uprawnień dla klienta.
func test_matches_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("private.tech_done(p_new, '%s') then %d else 100" % [RecruitmentConfig.SUPPLY_TECH,
			RecruitmentConfig.SUPPLY_TRAIN_PERCENT]), "Intendentura w train_plan")
	assert_true(sql.contains("private.tech_done(p_castle, '%s') then %d else 0" % [AttackPlan.SQUADS_TECH,
			AttackPlan.SQUADS_TECH_BONUS]), "Ordre de bataille w limicie fali")
	assert_true(sql.contains("(array%s)" % str(AttackPlan.MAX_SQUADS_BY_AGE)), "limity epok")
	assert_true(sql.contains("attacker_squad_limit between 1 and %d)" % AttackPlan.MAX_SQUADS), "zakres limitu")
	assert_true(sql.contains("attacker_front between 1 and %d)" % AttackPlan.MAX_WAVE_ENTRIES), "zakres 1. fali")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated"), "bez uprawnień dla klienta")
	return true
