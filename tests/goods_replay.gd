extends RefCounted
## Strażnik regresji limitów towarów (docs/LEKCJE.md, L1): ciągi zapisów zamku policzone prawdziwą produkcją gry
## (Goods.update), które serwer ma przyjąć bez `goods_too_fast` i `focus_too_fast`. Z tych danych powstaje test pgTAP
## `supabase/tests/database/goods_replay_test.sql` (tools/make_goods_replay.gd), a test_goods_replay_fixture.gd pilnuje,
## że plik jest aktualny. Zamki biorą się z GoodsConfig: każdy wytwórca ze skupieniem na kilku poziomach, ten sam
## zamek bez jednego z dostawców i zamki ze wszystkimi wytwórcami.

const PATH := "res://supabase/tests/database/goods_replay_test.sql"
## Części ciągu: [wagi skupienia, odstępy między zapisami (ms), czy telefon liczy w tym czasie co sekundę]. 2–30 s to gra
## na żywo, godzina i 10 godzin to powrót po nieobecności. „resume” to powrót z tła: jeden skok także przy krótkiej
## przerwie, więc dalsze ogniwo łańcucha dostaje naraz cały półprodukt (#508).
const PHASES: Array = [
	["even", [3600000, 6000, 30000, 6000], true],
	["only_first", [300000, 6000, 30000], true],
	["only_last", [3600000, 6000, 2000, 30000], true],
	["even", [90000, 240000, 6000], false],
	["random", [6000, 300000, 36000000, 6000, 30000], true],
]
## Po nich przegląd: każdy badany przepis po kolei dostaje całą moc swojego wytwórcy na SWEEP_MS i krótki zapis po niej.
const SWEEP_MS: Array = [3600000, 6000]
## Gra na żywo nalicza produkcję co sekundę (telefon co klatkę), dłuższą przerwę jednym skokiem.
const TICK_MS := 1000
const ONLINE_MAX_MS := 5 * 60 * 1000
## Największe opóźnienie zapisu w sieci: o tyle czas serwera różni się od czasu telefonu.
const MAX_DELAY_MS := 3000
## Po każdej części dwie pary zapisów wokół przyrostu (dowolnego towaru, potem towaru badanego wytwórcy): jeden tuż
## przed nim i drugi EDGE_TICK_MS później, z nowym towarem, więc niskie tempo też daje krótkie zapisy z przyrostem.
const EDGE_TICK_MS := 4000
const EDGE_MAX_MS := 3600 * 1000
## Oszust towarów: tyle produkcji przy pełnym skupieniu (i dwa cykle ponad) zgłoszone po CHEAT_AFTER_MS.
const CHEAT_PRODUCTION_MS := 10 * 60 * 1000
const CHEAT_AFTER_MS := 6000
## Oszust skupienia: pełne skupienie na każdym przepisie naraz przez FOCUS_CHEAT_MS.
const FOCUS_CHEAT_MS := 30 * 60 * 1000


## Zamki testowe: {name, buildings: [[wytwórca, poziom]], target, without}. `target` to badany wytwórca (pusty: wszyscy),
## `without` to pominięty dostawca. Wytwórca GoodsConfig.FOUNDRY_KEY to Odlewnia dział.
static func castles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for producer: String in GoodsConfig.PRODUCERS:
		if not GoodsConfig.has_focus(producer):
			continue
		var full := start_level(producer)
		for recipe in GoodsConfig.recipes_of(producer):
			full = maxi(full, int(GoodsConfig.RECIPES[recipe][1]))
		var levels: Array[int] = []
		for level: int in [start_level(producer), full, GoodsConfig.LEVEL_PERCENT.size()]:
			if not levels.has(level):
				levels.append(level)
		for level in levels:
			out.append(_castle(producer, level, ""))
		for supplier in suppliers(producer, full):
			out.append(_castle(producer, full, supplier))
	for level: int in [6, 11, 16, 25]:
		out.append(_mixed("wszyscy wytwórcy, poziom %d" % level, _everyone(level)))
	var foundry := _everyone(25)
	foundry.append([GoodsConfig.FOUNDRY_KEY, 25])
	out.append(_mixed("wszyscy wytwórcy z Odlewnią dział", foundry))
	var two := _everyone(25)
	two.append_array(_everyone(11))
	out.append(_mixed("po dwa budynki na różnych poziomach", two))
	return out


static func start_level(producer: String) -> int:
	return BuildConfig.start_level(kind_of(producer))


static func kind_of(producer: String) -> int:
	if producer == GoodsConfig.FOUNDRY_KEY:
		return BuildingTypes.Kind.FOUNDRY
	return GoodsConfig.PRODUCER_KINDS.find_key(producer)


## Wytwórcy, których towary zużywa `producer` na poziomie `level`, razem z ich dostawcami (w kolejności PRODUCERS).
static func suppliers(producer: String, level: int) -> Array[String]:
	var needed: Array[String] = [producer]
	var i := 0
	while i < needed.size():
		for recipe in GoodsConfig.recipes_at(needed[i], maxi(level, start_level(needed[i]))):
			for good: int in GoodsConfig.RECIPES[recipe][4] as Dictionary:
				for row: Array in GoodsConfig.RECIPES:
					var other: String = row[0]
					if (row[5] as Dictionary).has(good) and not needed.has(other):
						needed.append(other)
		i += 1
	var out: Array[String] = []
	for other: String in GoodsConfig.PRODUCERS:
		if other != producer and needed.has(other):
			out.append(other)
	return out


static func _castle(producer: String, level: int, without: String) -> Dictionary:
	var buildings: Array = [[producer, level]]
	for supplier in suppliers(producer, level):
		if supplier != without:
			buildings.append([supplier, maxi(level, start_level(supplier))])
	var name := "%s, poziom %d" % [GoodsConfig.PRODUCER_NAMES[producer], level]
	if not without.is_empty():
		name += ", bez: %s" % GoodsConfig.PRODUCER_NAMES[without]
	return {"name": name, "buildings": buildings, "target": producer, "without": without}


static func _mixed(name: String, buildings: Array) -> Dictionary:
	return {"name": name, "buildings": buildings, "target": "", "without": ""}


static func _everyone(level: int) -> Array:
	var out: Array = []
	for producer: String in GoodsConfig.PRODUCERS:
		if start_level(producer) <= level:
			out.append([producer, level])
	return out


## Ciąg zapisów zamku: {steps, spend, cheat, focus_stock, focus_cheat}. Krok to [ms od poprzedniego zapisu na serwerze,
## towary, wagi]. `spend` to uczciwy zapis z pustą zbrojownią, `cheat` to zawyżona produkcja zgłoszona 6 s po nim.
## `focus_cheat` (pusty, gdy badany wytwórca nie robi dwóch towarów) zgłasza pełne skupienie na wszystkich przepisach
## naraz, z wejściami zdjętymi ze zbrojowni `focus_stock`, więc odrzucić go może tylko limit mocy.
static func replay(castle: Dictionary) -> Dictionary:
	var producers := producers_of(castle)
	var rng := RandomNumberGenerator.new()
	rng.seed = (castle["name"] as String).hash()
	var run := {"goods": Goods.new(0), "economy": Economy.new(0), "producers": producers, "rng": rng,
			"client_ms": 0, "server_ms": 0, "saved_ms": 0, "steps": []}
	var goods: Goods = run["goods"]
	var every: Array[int] = []
	for good in GoodsConfig.count():
		every.append(good)
	var target := target_goods(castle)
	for phase: Array in PHASES:
		_set_weights(goods, producers, phase[0] as String, rng)
		_play(run, phase[1] as Array, phase[2] as bool)
		_save_around_growth(run, every)
		if not (castle["target"] as String).is_empty():
			_save_around_growth(run, target)
	for recipe in target_recipes(castle):
		var producer: String = GoodsConfig.RECIPES[recipe][0]
		if not GoodsConfig.has_focus(producer):
			continue
		_set_weights(goods, producers, "even", rng)
		for other in GoodsConfig.recipes_of(producer):
			goods.set_focus(other, GoodsConfig.FOCUS_MAX if other == recipe else 0)
		_play(run, SWEEP_MS, true)
	goods.amounts.fill(0)
	var spend := [_step(CHEAT_AFTER_MS, goods.amounts, goods.focus)]
	var out := {"steps": run["steps"], "spend": spend, "cheat": [_cheat(castle, producers)],
			"focus_stock": {}, "focus_cheat": []}
	_focus_cheat(castle, producers, out)
	return out


static func producers_of(castle: Dictionary) -> Dictionary:
	var producers := {}
	for building: Array in castle["buildings"] as Array:
		if not producers.has(building[0]):
			producers[building[0]] = [] as Array[int]
		(producers[building[0]] as Array[int]).append(int(building[1]))
	return producers


## Przepisy czynne w badanym wytwórcy zamku (dla zamków ze wszystkimi: we wszystkich wytwórcach).
static func target_recipes(castle: Dictionary) -> Array[int]:
	var producers := producers_of(castle)
	var out: Array[int] = []
	for producer: String in GoodsConfig.PRODUCERS:
		if producers.has(producer) and (castle["target"] == "" or castle["target"] == producer):
			out.append_array(GoodsConfig.recipes_at(producer, (producers[producer] as Array[int]).max()))
	return out


static func target_goods(castle: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for recipe in target_recipes(castle):
		for good: int in GoodsConfig.RECIPES[recipe][5] as Dictionary:
			if not out.has(good):
				out.append(good)
	return out


## Gra przez kolejne odstępy `intervals` i zapisuje po każdym.
static func _play(run: Dictionary, intervals: Array, ticked: bool) -> void:
	for interval: int in intervals:
		var until: int = run["client_ms"] + interval
		var tick := TICK_MS if ticked and interval <= ONLINE_MAX_MS else interval
		while int(run["client_ms"]) < until:
			_advance(run, mini(int(run["client_ms"]) + tick, until))
		_save(run, run["client_ms"], (run["goods"] as Goods).amounts)


static func _advance(run: Dictionary, to_ms: int) -> void:
	var goods: Goods = run["goods"]
	var economy: Economy = run["economy"]
	_refill(economy)
	goods.update(to_ms, run["producers"], economy)
	run["client_ms"] = to_ms


## Zapis stanu `amounts` z chwili `at_ms` telefonu.
static func _save(run: Dictionary, at_ms: int, amounts: Array) -> void:
	var rng: RandomNumberGenerator = run["rng"]
	var server_ms: int = run["server_ms"]
	var arrival := maxi(server_ms + 1, at_ms + rng.randi_range(0, MAX_DELAY_MS))
	(run["steps"] as Array).append(_step(arrival - server_ms, amounts, (run["goods"] as Goods).focus))
	run["server_ms"] = arrival
	run["saved_ms"] = at_ms


## Gra do przyrostu któregoś z towarów `watched` i zapisuje parę wokół niego (nic, gdy w EDGE_MAX_MS nie przybywa:
## brak wejścia albo pełna zbrojownia).
static func _save_around_growth(run: Dictionary, watched: Array[int]) -> void:
	var goods: Goods = run["goods"]
	if watched.all(func(good: int) -> bool: return goods.is_full(good)):
		return
	var limit: int = run["client_ms"] + EDGE_MAX_MS
	while int(run["client_ms"]) < limit:
		var before_ms: int = run["client_ms"]
		var before := goods.amounts.duplicate()
		_advance(run, before_ms + EDGE_TICK_MS)
		var grew := watched.any(func(good: int) -> bool: return goods.amounts[good] > before[good])
		if grew and before_ms > int(run["saved_ms"]):
			_save(run, before_ms, before)
			_save(run, run["client_ms"], goods.amounts)
			return


## Cykle na godzinę przepisu przy całej mocy każdego budynku skupionej na nim.
static func _full_per_hour(recipe: int, producers: Dictionary) -> int:
	var goods := Goods.new(0)
	goods.focus.fill(0)
	goods.set_focus(recipe, GoodsConfig.FOCUS_MAX)
	return goods.cycles_per_hour(recipe, producers)


## Towar, którego serwer przyjmie najmniej, zgłoszony ponad ten limit: produkcja CHEAT_PRODUCTION_MS wszystkich
## przepisów towaru przy pełnym skupieniu i dwa cykle ponad.
static func _cheat(castle: Dictionary, producers: Dictionary) -> Array:
	var rates := {}
	var cycle := {}
	for recipe in target_recipes(castle):
		var outputs: Dictionary = GoodsConfig.RECIPES[recipe][5]
		var factor := GoodsConfig.output_factor(recipe, producers)
		for good: int in outputs:
			rates[good] = int(rates.get(good, 0)) + _full_per_hour(recipe, producers) * int(outputs[good]) * factor
			cycle[good] = int(cycle.get(good, 0)) + int(outputs[good]) * factor
	var cheapest: int = rates.keys()[0]
	for good: int in rates:
		if int(rates[good]) < int(rates[cheapest]):
			cheapest = good
	var goods := Goods.new(0)
	@warning_ignore("integer_division")
	goods.amounts[cheapest] = int(rates[cheapest]) * CHEAT_PRODUCTION_MS / Goods.MS_PER_HOUR + 2 * int(cycle[cheapest]) + 1
	return _step(CHEAT_AFTER_MS, goods.amounts, goods.focus)


static func _focus_cheat(castle: Dictionary, producers: Dictionary, out: Dictionary) -> void:
	if castle["target"] == "" or castle["without"] != "":
		return
	var stock := Goods.new(0)
	var claim := Goods.new(0)
	var spent := {}
	var claimed: Array[int] = []
	for recipe in target_recipes(castle):
		var inputs: Dictionary = GoodsConfig.RECIPES[recipe][4]
		var outputs: Dictionary = GoodsConfig.RECIPES[recipe][5]
		for good: int in outputs:
			var per_cycle := int(outputs[good]) * GoodsConfig.output_factor(recipe, producers)
			@warning_ignore("integer_division")
			var cycles := mini(_full_per_hour(recipe, producers) * FOCUS_CHEAT_MS / Goods.MS_PER_HOUR,
					GoodsConfig.capacity(good) / per_cycle)
			# wejścia schodzą ze zbrojowni za każdy przepis towaru, więc nie zależy to od tego, któremu serwer go przypisze
			for input: int in inputs:
				spent[input] = int(spent.get(input, 0)) + cycles * int(inputs[input])
			if not claimed.has(good):
				claimed.append(good)
				claim.amounts[good] = cycles * per_cycle
	if claimed.size() < 2:
		return
	for input: int in spent:
		stock.amounts[input] = GoodsConfig.capacity(input)
		# wejście, które budynek sam robi (proch na granaty), oszust zgłasza razem z jego pełną produkcją
		claim.amounts[input] = clampi(GoodsConfig.capacity(input) - int(spent[input]) + claim.amounts[input], 0,
				GoodsConfig.capacity(input))
	out["focus_stock"] = _step(0, stock.amounts, stock.focus)[1]
	out["focus_cheat"] = [_step(FOCUS_CHEAT_MS, claim.amounts, claim.focus)]


## Surowce nie ograniczają produkcji: ich bilans serwera sprawdzają inne testy.
static func _refill(economy: Economy) -> void:
	for res in economy.amounts.size():
		economy.amounts[res] = 1000000000


static func _set_weights(goods: Goods, producers: Dictionary, phase: String, rng: RandomNumberGenerator) -> void:
	for producer: String in GoodsConfig.PRODUCERS:
		if not producers.has(producer) or not GoodsConfig.has_focus(producer):
			continue
		goods.reset_focus(producer)
		var active := GoodsConfig.recipes_at(producer, (producers[producer] as Array[int]).max())
		var only: int = {"only_first": 0, "only_last": active.size() - 1}.get(phase, -1)
		for i in active.size():
			if only >= 0:
				goods.set_focus(active[i], GoodsConfig.FOCUS_MAX if i == only else 0)
			elif phase == "random":
				goods.set_focus(active[i], rng.randi_range(0, GoodsConfig.FOCUS_MAX))


static func _step(ms: int, amounts: Array, focus: Array[int]) -> Array:
	var sparse := {}
	for good in amounts.size():
		if int(amounts[good]) > 0:
			sparse[str(good)] = amounts[good]
	return [ms, sparse, focus.duplicate()]


static var _cache := {}


## replay() liczony raz na zamek: test_goods_replay_fixture.gd czyta te same ciągi co sql().
static func cached(castle: Dictionary) -> Dictionary:
	if not _cache.has(castle["name"]):
		_cache[castle["name"]] = replay(castle)
	return _cache[castle["name"]]


## Treść pliku testu pgTAP.
static func sql() -> String:
	var list := castles()
	var runs: Array[Dictionary] = []
	var plan := 0
	for castle in list:
		var run := cached(castle)
		runs.append(run)
		plan += 3 if (run["focus_cheat"] as Array).is_empty() else 4
	var out := PackedStringArray([_HEADER, "select plan(%d);" % plan, _HELPERS % GoodsConfig.count()])
	for i in list.size():
		var castle := list[i]
		var run := runs[i]
		var name: String = castle["name"]
		var player := "00000000-0000-0000-0000-%012d" % (157000000 + i)
		out.append("\n-- %s" % name)
		out.append("select pg_temp.new_castle('%s', '%s');" % [player, JSON.stringify(_grid(castle["buildings"] as Array))])
		out.append("select is(pg_temp.replay('%s', '%s'), 'ok', '%s: uczciwe zapisy');"
				% [player, _lines(run["steps"] as Array), name])
		out.append("select is(pg_temp.replay('%s', '%s'), 'ok', '%s: pusta zbrojownia');"
				% [player, _lines(run["spend"] as Array), name])
		out.append("select is(pg_temp.replay('%s', '%s'), 'zapis 1 po %d ms: goods_too_fast', '%s: oszust towarów');"
				% [player, _lines(run["cheat"] as Array), CHEAT_AFTER_MS, name])
		if not (run["focus_cheat"] as Array).is_empty():
			out.append("select pg_temp.stock('%s', '%s');" % [player, JSON.stringify(run["focus_stock"])])
			out.append("select is(pg_temp.replay('%s', '%s'), 'zapis 1 po %d ms: focus_too_fast', '%s: oszust skupienia');"
					% [player, _lines(run["focus_cheat"] as Array), FOCUS_CHEAT_MS, name])
	out.append("\nselect * from finish();\nrollback;\n")
	return "\n".join(out)


## Zabudowa zapisu: [id, rodzaj, poziom, x, y, w, h].
static func _grid(buildings: Array) -> Array:
	var out: Array = []
	for i in buildings.size():
		var building: Array = buildings[i]
		var kind := kind_of(building[0] as String)
		var size := BuildingTypes.size_of(kind)
		@warning_ignore("integer_division")
		out.append([i + 1, kind, int(building[1]), 4 * (i % 12), 4 * (i / 12), size.x, size.y])
	return out


static func _lines(steps: Array) -> String:
	var lines := PackedStringArray()
	for step: Array in steps:
		lines.append(JSON.stringify(step))
	return "[\n%s\n]" % ",\n".join(lines)


const _HEADER := """-- WYGENEROWANE przez tools/make_goods_replay.gd z tests/goods_replay.gd. Nie edytuj ręcznie:
--   godot --headless --path . --script res://tools/make_goods_replay.gd
-- Ciągi zapisów zamku policzone produkcją gry (Goods.update) przechodzą przez wyzwalacze serwera (docs/LEKCJE.md, L1).
-- Kryteria: uczciwe zapisy w krótkich i długich odstępach bez odmowy, a zawyżona produkcja i pełne skupienie na
-- wszystkich przepisach naraz dalej odrzucone.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
"""

## %d: liczba towarów (GoodsConfig.count()).
const _HELPERS := """
-- bilans surowców ma własny test (`economy_growth_test.sql`)
alter table public.castles disable trigger castles_resources;

create function pg_temp.data(p_grid jsonb, p_amounts jsonb, p_focus jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', p_grid),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('focus', p_focus, 'amounts',
      (select jsonb_agg(coalesce((p_amounts ->> g::text)::integer, 0) order by g) from generate_series(0, %d - 1) g)))
$$;
grant execute on function pg_temp.data(jsonb, jsonb, jsonb) to authenticated;

-- Nowy gracz z zamkiem zapisanym przez serwer (bez wyzwalaczy): pusta zbrojownia, zerowe kredyty.
create function pg_temp.new_castle(p_player uuid, p_grid jsonb) returns void language plpgsql as $$
begin
  insert into auth.users (id) values (p_player);
  perform set_config('session_replication_role', 'replica', true);
  insert into public.castles (player_id, map_seed, save_version, data)
    values (p_player, 157, 12, pg_temp.data(p_grid, '{}', '[]'));
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

-- Zbrojownia zapisana przez serwer (bez wyzwalaczy) z zerowymi kredytami: stan przed zapisem oszusta skupienia.
create function pg_temp.stock(p_player uuid, p_amounts jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.data(data -> 'grid' -> 'buildings', p_amounts, '[]'),
    goods_credit = '[]', focus_credit = '{}' where player_id = p_player;
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

-- Kolejne zapisy gracza (PATCH) w odstępach zegara serwera. Zwraca 'ok' albo pierwszą odmowę.
create function pg_temp.replay(p_player uuid, p_steps jsonb) returns text language plpgsql as $$
declare
  s jsonb;
  i integer := 0;
  v_rows integer;
  v_error text;
begin
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_player, 'role', 'authenticated')::text, true);
  for s in select e.v from jsonb_array_elements(p_steps) with ordinality as e(v, ord) order by e.ord loop
    i := i + 1;
    perform set_config('session_replication_role', 'replica', true);
    update public.castles set updated_at = now() - (s ->> 0)::bigint * interval '1 millisecond'
      where player_id = p_player;
    perform set_config('session_replication_role', 'origin', true);
    set local role authenticated;
    begin
      update public.castles set data = pg_temp.data(data -> 'grid' -> 'buildings', s -> 1, s -> 2)
        where player_id = p_player;
      get diagnostics v_rows = row_count;
      v_error := case when v_rows = 1 then null else 'brak zapisu' end;
    exception when sqlstate 'PT422' then
      v_error := sqlerrm;
    end;
    reset role;
    if v_error is not null then
      return format('zapis %%s po %%s ms: %%s', i, s ->> 0, v_error);
    end if;
  end loop;
  return 'ok';
end;
$$;"""
