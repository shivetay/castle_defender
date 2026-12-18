extends TestCase
## Zabudowa bez zaufanej edycji lokalnej (#274, etap 4). Serwer (`*_building_sanity.sql`) odrzuca zapis
## zamku z budynkiem wyżej niż Dwór, z epoką II bez technologii przejścia i z zabudową, której jeden
## budowniczy nie zdążyłby zbudować. Liczby czasu i reguły poziomów muszą być te same co w grze.

const MIGRATION := "res://supabase/migrations/20261124120000_building_sanity.sql"
## Czasy budowy poziomów 1–15 (ciągła krzywa, #262, #104) ma najnowsza wersja `private.build_time_ms`.
const BALANCE_MIGRATION := "res://supabase/migrations/20270501100000_age_six_balance.sql"
## Najnowsza tabela czasu poziomu 1 i lista umocnień w `private.build_time_ms` (od #1085 z obroną epoki VI) i `REQUIRED_TECH`.
const MILL_MIGRATION := "res://supabase/migrations/20270501130000_saltpetre_works.sql"
## Najnowsze tabele Dworu i umocnień w `private.build_time_ms` (ADR 0123: jeden poziom na epokę; epoka V, ADR 0126;
## czasy ADR 0145, od #1085 w migracji obrony epoki VI).
const MANOR_MIGRATION := "res://supabase/migrations/20270501130000_saltpetre_works.sql"
## `private.locked_new_building` z przejściami epok (#1041: Bank z G15, Kantor z G33, Mennica z G32, G30–G33 przy nowych
## przejściach I → II, II → III, III → IV i IV → V).
const TECH_MIGRATION := "res://supabase/migrations/20270501130000_saltpetre_works.sql"
## Targ (#408): bez poziomów, jeden na zamek, nie przenosi się.
const MARKET_MIGRATION := "res://supabase/migrations/20261127190000_market.sql"
## Tablica (#707): jak Targ; najnowsza wersja `private.castle_buildings_problem`.
const NOTICE_BOARD_MIGRATION := "res://supabase/migrations/20261205140000_notice_board.sql"
const K := BuildingTypes.Kind


func _sql() -> String:
	return FileAccess.get_file_as_string(MIGRATION)


func _balance_sql() -> String:
	return FileAccess.get_file_as_string(BALANCE_MIGRATION)


## Czasy poziomu 1 wszystkich rodzajów. Targ (#408) nie ma czasu budowy, więc ma w tablicy 0 (przed Węglarzem
## i Kopalnią rudy, #462), a Tablica (#707) przed Warsztatem oblężniczym (#662). Rodzaje bez czasu na końcu nie wchodzą
## do tablicy: serwer daje dla nich 0 (`coalesce`).
func _base_times() -> Array[int]:
	var out: Array[int] = []
	for kind in K.size():
		out.append(int(BuildConfig.BASE_TIME_S.get(kind, 0)))
	while not out.is_empty() and out.back() == 0:
		out.pop_back()
	return out


## Znaczniki w komentarzu i tabele w `private.build_time_ms` to liczby z BuildConfig.
func test_server_time_constants_match_game() -> bool:
	var sql := _sql()
	assert_true(not sql.is_empty(), "migracja jest")
	var base := str(_base_times())
	var mill := FileAccess.get_file_as_string(MILL_MIGRATION)
	assert_true(mill.contains("BASE_TIME_S = %s" % base), "czasy poziomu 1 w komentarzu")
	assert_true(mill.contains("coalesce((array%s)[p_kind + 1], 0)" % base), "czasy poziomu 1 w funkcji")
	var balance := _balance_sql()
	assert_true(balance.contains("TIME_MULT = %s" % str(BuildConfig.TIME_MULT)), "krzywa czasu")
	assert_true(balance.contains("(array%s)[p_level]" % str(BuildConfig.TIME_MULT)), "krzywa w funkcji")
	assert_eq(BuildConfig.TIME_MULT.size(), Ages.MAX_TOTAL_LEVEL, "krzywa przez wszystkie poziomy")
	var forts := str(BuildConfig.FORT_KINDS).replace("[", "(").replace("]", ")")
	# lista umocnień od #389 (Pomost strzelecki) w najnowszej wersji `private.build_time_ms`
	assert_true(mill.contains("FORT_KINDS = %s" % str(BuildConfig.FORT_KINDS)), "umocnienia w komentarzu")
	assert_true(balance.contains("FORT_TIME_PERCENT = %d" % BuildConfig.FORT_TIME_PERCENT),
			"połowa czasu w komentarzu")
	# epoka VI (poziomy 26–30, #1084), V (21–25, #956), IV (16–20, #607), III (11–15), potem II (6–10): mnożnik umocnienia z ostatniego
	# poziomu poprzedniej epoki
	var forts_sql := FileAccess.get_file_as_string(MANOR_MIGRATION)
	for age: int in [5, 4, 3, 2, 1]:
		var top_level := age * Ages.LEVELS_PER_AGE
		assert_true(forts_sql.contains("when p_kind in %s and p_level > %d" % [forts, top_level]),
				"umocnienia epoki %d w funkcji" % (age + 1))
		assert_true(forts_sql.contains("then %d + ((array%s)[p_level] - %d) * %d / 100" % [
				BuildConfig.time_mult(K.RAMPART, top_level), str(BuildConfig.TIME_MULT),
				BuildConfig.TIME_MULT[top_level - 1], BuildConfig.FORT_TIME_PERCENT]),
				"umocnienia: połowa przyrostu ponad poziom %d w funkcji" % top_level)
	var manor := FileAccess.get_file_as_string(MANOR_MIGRATION)
	assert_true(manor.contains("MANOR_TIME_S = %s" % str(BuildConfig.MANOR_TIME_S)), "czasy Dworu")
	assert_true(manor.contains("when p_kind = %d then (array%s)" % [K.MANOR, str(BuildConfig.MANOR_TIME_S)]),
			"czasy Dworu w funkcji")
	assert_true(manor.contains("coalesce((array%s)[p_kind + 1], 0)" % base), "czasy innych budynków bez zmian")
	assert_eq(Ages.LEVELS_PER_AGE, 5, "5 poziomów na epokę jak w funkcji")
	assert_true(balance.contains("MAX_TOTAL_LEVEL = %d" % Ages.MAX_TOTAL_LEVEL), "najwyższy poziom")
	assert_true(sql.contains("BUILDERS = %d" % BuildConfig.BUILDERS), "jeden budowniczy")
	assert_true(sql.contains("BUILDER_TIME_PERCENT = %d" % RulerPerks.BUILDER_TIME_PERCENT), "perk Budowniczy")
	return true


## Ten sam wzór co `private.build_time_ms` daje BuildConfig.time_ms dla każdego rodzaju i poziomu.
func test_server_formula_matches_build_config() -> bool:
	var base := _base_times()
	for kind in K.size():
		for level in range(1, Ages.MAX_TOTAL_LEVEL + 1):
			var server := 0
			if kind >= base.size():
				server = 0  # coalesce: rodzaj spoza tablicy (Targ) buduje się od razu
			elif kind == K.MANOR:
				server = BuildConfig.MANOR_TIME_S[level - 1] * 1000
			else:
				var mult := BuildConfig.TIME_MULT[level - 1]
				# jak `case when … p_level > 10 … when … p_level > 5` w `private.build_time_ms`
				if BuildConfig.FORT_KINDS.has(kind) and level > 2 * Ages.LEVELS_PER_AGE:
					@warning_ignore("integer_division")
					mult = 255 + (mult - 420) * BuildConfig.FORT_TIME_PERCENT / 100
				elif BuildConfig.FORT_KINDS.has(kind) and level > Ages.LEVELS_PER_AGE:
					@warning_ignore("integer_division")
					mult = 90 + (mult - 90) * BuildConfig.FORT_TIME_PERCENT / 100
				server = base[kind] * mult * 1000
			assert_eq(server, BuildConfig.time_ms(kind, level), "czas %d poziom %d" % [kind, level])
	return true


## Reguły poziomów serwera to reguły gry: budynek do poziomu Dworu, bez poziomów tylko 1, epoka II
## z technologiami przejścia.
func test_level_rules_match_game() -> bool:
	var sql := _sql()
	assert_true(sql.contains("MANOR = %d" % K.MANOR), "rodzaj Dworu")
	assert_true(sql.contains("KEEP = %d, WATCHTOWER = %d" % [K.KEEP, K.WATCHTOWER]), "rodzaje bez poziomów")
	assert_true(sql.contains("b.kind in (%d, %d)" % [K.KEEP, K.WATCHTOWER]), "bez poziomów w funkcji")
	var market := FileAccess.get_file_as_string(MARKET_MIGRATION)
	assert_true(market.contains("KEEP = %d, WATCHTOWER = %d, MARKET = %d" % [K.KEEP, K.WATCHTOWER, K.MARKET]),
			"rodzaje bez poziomów z Targiem (#408)")
	assert_true(market.contains("b.kind in (%d, %d, %d)" % [K.KEEP, K.WATCHTOWER, K.MARKET]),
			"bez poziomów w funkcji z Targiem")
	var board := FileAccess.get_file_as_string(NOTICE_BOARD_MIGRATION)
	assert_true(board.contains("b.kind in (%d, %d, %d)" % [K.WATCHTOWER, K.MARKET, K.NOTICE_BOARD]),
			"bez poziomów w funkcji z Tablicą (#707)")
	for kind in K.size():
		# Trofeum sezonu (#822) stoi zawsze na poziomie 1 (serwer: `bad_trophy`, test_trophy)
		var flat := kind == K.KEEP or kind == K.WATCHTOWER or kind == K.MARKET or kind == K.NOTICE_BOARD \
				or kind == K.TAX_COLLECTOR or kind == K.TROPHY or kind == K.DECOY_TOWER
		assert_eq(BuildingTypes.has_levels(kind), not flat,
				"tylko donżon, strażnica, Targ, Tablica, Poborca podatkowy, Trofeum sezonu i Fałszywe stanowisko bez poziomów")
		# budynek złota (#1036) ma 3 poziomy na epokę Dworu, więc przy Dworze 3 (epoka I) też do 3
		if kind != K.MANOR:
			# Fałszywe stanowisko (#448) stoi na swoim poziomie startowym 11, do którego rośnie granica Dworu
			assert_eq(BuildConfig.max_level(kind, 3), 1 if flat and kind != K.DECOY_TOWER else 3, "do poziomu Dworu")
	var techs := str(Ages.TRANSITION_TECHS[0]).replace("\"", "")
	assert_eq(techs, "[O1, G1, A7, G30]", "technologie przejścia I → II")
	assert_true(sql.contains("'[\"O1\", \"G1\", \"A7\"]'"), "O1, G1 i A7 w `age_locked`")
	# G30 (#1036, ADR 0148) tylko przy przejściu, którego zamek jeszcze nie zrobił: `private.locked_new_building`
	var tech_sql := FileAccess.get_file_as_string(TECH_MIGRATION)
	assert_true(tech_sql.contains("TRANSITION_TECHS I → II = %s" % JSON.stringify(Ages.transition_techs(0)).replace(",", ", ")),
			"przejście w komentarzu")
	assert_true(tech_sql.contains("n.kind = %d and n.level >= %d" % [K.MANOR, Ages.total_level(1, 1)])
			and tech_sql.contains("@> '[\"G30\"]'::jsonb"), "nowy Dwór epoki II wymaga G30")
	return true


## Nowy budynek wymaga tej samej technologii co w grze (BuildConfig.REQUIRED_TECH, review #279).
func test_required_tech_matches_game() -> bool:
	var keys: Array = BuildConfig.REQUIRED_TECH.keys()
	keys.sort()
	var parts: Array[String] = []
	for kind: int in keys:
		parts.append("\"%d\": \"%s\"" % [kind, BuildConfig.REQUIRED_TECH[kind]])
	var table := "{" + ", ".join(parts) + "}"
	var sql := _sql()
	var mill := FileAccess.get_file_as_string(MILL_MIGRATION)
	assert_true(mill.contains("REQUIRED_TECH = " + table), "tabela w komentarzu")
	assert_true(mill.contains("select ('" + table + "'::jsonb ->> n.kind::text)"), "tabela w funkcji")
	assert_true(sql.contains("TOLERANCE = 5 minut łącznie"), "tolerancja łączna, nie na zapis")
	return true


## Kolejka w zapisie ma pola, z których serwer liczy zlecenie w toku (`queue.orders[0]`).
func test_queue_save_has_server_fields() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var manor := grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, Ages.LEVELS_PER_AGE)
	var tower := grid.place(grid.spot_near(grid.terrain.center(), K.TOWER, grid.terrain.size), K.TOWER, 1)
	var q := BuildQueue.new()
	var e := Economy.new(0)
	e.amounts.assign([5000, 5000, 5000, 0])
	e.capacities.assign([10000, 10000, 10000, 0])
	assert_true(tower != 0, "wieża stoi")
	assert_eq(q.order_upgrade(grid, e, tower, 0), BuildQueue.Result.OK, "Wieża 2 w kolejce")
	var saved: Dictionary = q.save_data()
	var first: Dictionary = (saved["orders"] as Array)[0]
	assert_eq(int(first["building_id"]), tower, "id budynku")
	assert_eq(int(first["level"]), 2, "poziom zlecenia")
	assert_true(_sql().contains("p_castle -> 'queue' -> 'orders' -> 0"), "serwer czyta pierwsze zlecenie")
	return true
