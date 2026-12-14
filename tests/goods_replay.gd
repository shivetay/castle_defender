extends RefCounted
## Strażnik regresji limitów towarów (docs/LEKCJE.md, L1): ciągi zapisów zamku policzone prawdziwą produkcją gry
## (Goods.update), które serwer ma przyjąć bez `goods_too_fast` i `focus_too_fast`. Z tych danych powstaje test pgTAP
## `supabase/tests/database/goods_replay_test.sql` (tools/make_goods_replay.gd), a test_goods_replay_fixture.gd pilnuje,
## że plik jest aktualny. Zamki biorą się z GoodsConfig: każdy wytwórca ze skupieniem na kilku poziomach, ten sam
## zamek bez jednego z dostawców i zamki ze wszystkimi wytwórcami.

const PATH := "res://supabase/tests/database/goods_replay_test.sql"
## Odstępy między zapisami (ms) i wagi skupienia w każdej części ciągu. 2–30 s to gra na żywo, godzina i 10 godzin
## to powrót po nieobecności.
const PHASES: Array = [
	["even", [3600000, 6000, 30000, 6000]],
	["no_first", [300000, 6000, 30000, 6000]],
	["no_last", [3600000, 6000, 2000, 30000]],
	["random", [6000, 300000, 6000, 36000000, 6000, 30000]],
]
## Gra na żywo nalicza produkcję co sekundę, a po dłuższej przerwie jednym skokiem.
const TICK_MS := 1000
const ONLINE_MAX_MS := 5 * 60 * 1000
## Największe opóźnienie zapisu w sieci: o tyle czas serwera różni się od czasu telefonu.
const MAX_DELAY_MS := 3000
## Oszust: tyle produkcji zgłoszone po CHEAT_AFTER_MS.
const CHEAT_PRODUCTION_MS := 3 * 3600 * 1000
const CHEAT_AFTER_MS := 6000


## Zamki testowe: {name, buildings: [[wytwórca, poziom]]}. Wytwórca GoodsConfig.FOUNDRY_KEY to Odlewnia dział.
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
		out.append({"name": "wszyscy wytwórcy, poziom %d" % level, "buildings": _everyone(level)})
	var foundry := _everyone(25)
	foundry.append([GoodsConfig.FOUNDRY_KEY, 25])
	out.append({"name": "wszyscy wytwórcy z Odlewnią dział", "buildings": foundry})
	var two := _everyone(25)
	two.append_array(_everyone(11))
	out.append({"name": "po dwa budynki na różnych poziomach", "buildings": two})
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
	return {"name": name, "buildings": buildings}


static func _everyone(level: int) -> Array:
	var out: Array = []
	for producer: String in GoodsConfig.PRODUCERS:
		if start_level(producer) <= level:
			out.append([producer, level])
	return out


## Ciąg zapisów zamku: {steps, spend, cheat}. Krok to [ms od poprzedniego zapisu na serwerze, towary, wagi].
## `spend` to uczciwy zapis z pustą zbrojownią, `cheat` to 3 godziny produkcji zgłoszone 6 s po nim
## (pusty, gdy zamek nic nie wytwarza).
static func replay(castle: Dictionary) -> Dictionary:
	var producers := {}
	for building: Array in castle["buildings"] as Array:
		if not producers.has(building[0]):
			producers[building[0]] = [] as Array[int]
		(producers[building[0]] as Array[int]).append(int(building[1]))
	var rng := RandomNumberGenerator.new()
	rng.seed = (castle["name"] as String).hash()
	var goods := Goods.new(0)
	var economy := Economy.new(0)
	var client_ms := 0
	var server_ms := 0
	var steps: Array = []
	for phase: Array in PHASES:
		_set_weights(goods, producers, phase[0] as String, rng)
		for interval: int in phase[1] as Array:
			var tick := TICK_MS if interval <= ONLINE_MAX_MS else interval
			var target := client_ms + interval
			while client_ms < target:
				client_ms = mini(client_ms + tick, target)
				_refill(economy)
				goods.update(client_ms, producers, economy)
			var arrival := maxi(server_ms + 1, client_ms + rng.randi_range(0, MAX_DELAY_MS))
			steps.append(_step(arrival - server_ms, goods))
			server_ms = arrival
	goods.amounts.fill(0)
	var spend := [_step(CHEAT_AFTER_MS, goods)]
	_refill(economy)
	goods.advance(CHEAT_PRODUCTION_MS, producers, economy)
	var cheat: Array = []
	if goods.amounts.max() > 0:
		cheat.append(_step(CHEAT_AFTER_MS, goods))
	return {"steps": steps, "spend": spend, "cheat": cheat}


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
		for i in active.size():
			match phase:
				"no_first":
					goods.set_focus(active[i], 0 if i == 0 else GoodsConfig.FOCUS_MAX)
				"no_last":
					goods.set_focus(active[i], 0 if i == active.size() - 1 else GoodsConfig.FOCUS_MAX)
				"random":
					goods.set_focus(active[i], rng.randi_range(0, GoodsConfig.FOCUS_MAX))


static func _step(ms: int, goods: Goods) -> Array:
	var amounts := {}
	for good in goods.amounts.size():
		if goods.amounts[good] > 0:
			amounts[str(good)] = goods.amounts[good]
	return [ms, amounts, goods.focus.duplicate()]


## Treść pliku testu pgTAP.
static func sql() -> String:
	var list: Array[Dictionary] = []
	var runs: Array[Dictionary] = []
	for castle in castles():
		var run := replay(castle)
		# brak wejścia zatrzymał cały zamek (np. Kuźnia bez węgla): nie ma czego sprawdzać
		if not (run["cheat"] as Array).is_empty():
			list.append(castle)
			runs.append(run)
	var out := PackedStringArray([_HEADER, "select plan(%d);" % (3 * list.size()), _HELPERS % GoodsConfig.count()])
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
		out.append("select is(pg_temp.replay('%s', '%s'), 'zapis 1 po %d ms: goods_too_fast', '%s: oszust');"
				% [player, _lines(run["cheat"] as Array), CHEAT_AFTER_MS, name])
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
-- Kryteria: uczciwe zapisy w krótkich i długich odstępach bez odmowy, a 3 godziny produkcji po 6 s dalej odrzucone.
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
