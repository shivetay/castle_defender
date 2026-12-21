extends TestCase
## Nagrody za fale po samouczku (#843, ADR 0104): liczby w migracji i w Edge Function jak w grze (PveWaves),
## w komentarzu (znaczniki) i w kodzie SQL.

const MIGRATION := "res://supabase/migrations/20261212110000_pve_endless_rewards.sql"
const FUNCTION := "res://supabase/functions/pve_wave/index.ts"
## Najnowsze `private.pve_endless_wave` i `private.pve_wave_goods`: składy, epoki otwarte i towary po epokach
## (#966: proch w epoce V, fale tylko do Ages.OPEN_COUNT).
const AGES_MIGRATION := "res://supabase/migrations/20270501100000_age_six_balance.sql"
## Najnowsze składy fal w `private.pve_endless_wave` (#1255: Dragon w epokach V i VI).
const WAVES_MIGRATION := "res://supabase/migrations/20270516100000_dragoon.sql"


static func _list(a: Array) -> String:
	var parts: Array[String] = []
	for x: Variant in a:
		parts.append(_list(x as Array) if x is Array else str(x))
	return "[" + ", ".join(parts) + "]"


## Liczby jednostek składów bazowych epok, np. [[8, 3, 3, 1], ...].
static func _base_counts() -> Array:
	var out: Array = []
	for base: Array in PveWaves.AGE_BASES:
		var counts: Array = []
		for sq: Array in base:
			counts.append(int(sq[1]))
		out.append(counts)
	return out


func test_matches_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var ages_sql := FileAccess.get_file_as_string(AGES_MIGRATION)
	var waves_sql := FileAccess.get_file_as_string(WAVES_MIGRATION)
	var bases := _list(_base_counts())
	assert_true(waves_sql.contains("AGE_BASES = " + bases) and waves_sql.contains("v_bases jsonb := '%s'" % bases),
			"składy bazowe")
	assert_true(sql.contains("GROWTH_PERCENT = %d" % PveWaves.GROWTH_PERCENT)
			and sql.contains("(100 + %d * p_k) + 99) / 100" % PveWaves.GROWTH_PERCENT), "wzrost")
	assert_true(sql.contains("MAX_ENEMIES = %d" % PveWaves.MAX_ENEMIES) and sql.contains("v_last + 1) <= %d" % PveWaves.MAX_ENEMIES),
			"pułap wrogów")
	var res := PveWaves.ENDLESS_RES_PER_ENEMY
	assert_true(sql.contains("ENDLESS_RES_PER_ENEMY = " + _list(res)), "nagroda za wroga w komentarzu")
	assert_true(sql.contains("array[%d * w[2] * (w[1] + 1), %d * w[2] * (w[1] + 1), %d * w[2] * (w[1] + 1), %d]"
			% [res[0], res[1], res[2], res[3]]), "nagroda za wroga w funkcji")
	var goods := _list(PveWaves.ENDLESS_GOODS)
	assert_true(ages_sql.contains("ENDLESS_GOODS = " + goods) and ages_sql.contains("'%s'::jsonb -> w[1]" % goods),
			"towary epok")
	assert_true(ages_sql.contains("as $$\n  select %d\n$$;" % Ages.OPEN_COUNT)
			and waves_sql.contains("v_ages integer := least(jsonb_array_length(v_bases), private.open_ages());"),
			"fale tylko przez epoki otwarte, jak PveWaves.open_ages")
	assert_true(sql.contains("GOODS_PER_ENEMIES = %d" % PveWaves.GOODS_PER_ENEMIES)
			and sql.contains("w[2] / %d" % PveWaves.GOODS_PER_ENEMIES), "towar na wrogów")
	assert_true(sql.contains("ENDLESS_DAILY_REWARDS = %d" % PveWaves.ENDLESS_DAILY_REWARDS)
			and sql.contains("interval '24 hours') >= %d then" % PveWaves.ENDLESS_DAILY_REWARDS)
			and sql.contains("interval '24 hours') < %d then" % PveWaves.ENDLESS_DAILY_REWARDS), "limit dzienny")
	assert_true(sql.contains("ENDLESS_MIN_S = %d" % PveWaves.ENDLESS_MIN_S)
			and sql.contains("interval '%d seconds'" % PveWaves.ENDLESS_MIN_S), "najkrótsza wygrana")
	assert_true(sql.contains("PveWaves.MAX_WAVE = %d" % PveWaves.MAX_WAVE) and sql.contains("p_wave > %d" % PveWaves.MAX_WAVE)
			and sql.contains("wave between 0 and %d" % PveWaves.MAX_WAVE), "najwyższa fala")
	assert_true(sql.contains("PveWaves.COUNT = %d" % PveWaves.COUNT) and sql.contains("r.wave >= %d" % PveWaves.COUNT),
			"fale samouczka")
	assert_true(sql.contains("least(v_cur + g.n, %d)" % GoodsConfig.ARMORY_CAPACITY), "pojemność zbrojowni")
	assert_true(sql.contains("alter table private.pve_endless_progress enable row level security"), "RLS licznika")
	var fn := FileAccess.get_file_as_string(FUNCTION)
	assert_true(fn.contains("const MAX_WAVE = %d;" % PveWaves.MAX_WAVE), "Edge Function zna najwyższą falę")
	assert_true(fn.contains("wave_daily_limit: 429") and fn.contains("reward_wave: row.reward_wave"),
			"Edge Function: limit dzienny i licznik w odpowiedzi")
	return true


## Wzór w SQL liczy to samo co gra: kilka fal policzonych ręcznie z tych samych liczb.
func test_reference_waves() -> bool:
	assert_eq(PveWaves.reward(PveWaves.COUNT), [200, 120, 200, 0] as Array[int], "fala 6 (pgTAP: ta sama liczba)")
	assert_eq(PveWaves.reward(PveWaves.COUNT + 21), [300, 180, 300, 0] as Array[int], "fala 27 (pgTAP)")
	assert_eq(PveWaves.size(PveWaves.MAX_WAVE), 80, "pułap ostatniej otwartej epoki (pgTAP)")
	assert_eq(PveWaves.enemy_age(PveWaves.MAX_WAVE), 3, "pułap w epoce IV, póki epoka V zamknięta (pgTAP)")
	assert_eq(PveWaves.reward(PveWaves.MAX_WAVE), [3200, 1920, 3200, 0] as Array[int], "nagroda na pułapie (pgTAP)")
	return true
