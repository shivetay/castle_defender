extends TestCase
## Wytwórcy pracują także po wyłączeniu gry (#508). Goods.advance liczy przepisy w kolejności GoodsConfig.RECIPES
## (wejście przepisu robią tylko wcześniejsze przepisy), więc jedno długie naliczenie liczy cały łańcuch: żelazo
## z Kopalni idzie od razu do Strzałmistrza. Żelazne przepisy Strzałmistrza są ostatnie, więc Kuźnia, Płatnerz
## i Warsztat kuszniczy mają pierwszeństwo do żelaza, na żywo i po nieobecności.

const G := GoodsConfig.Good
const R := EconomyConfig.Res
const HOUR := 3600 * 1000
const MINUTE := 60 * 1000


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


func _levels(levels: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(levels)
	return out


## Zużycie półproduktu `good` w łańcuchu przez 8 h, liczone krokami `step_ms`. Przepis `root` nie ma wejść
## towarów, więc daje równo tempo × czas; `good` to jego wyjście albo wyjście jedynego przepisu, który robi
## `good` z wyjścia `root`. Zużycie = wyprodukowane − zostało, więc nie zależy od podziału między odbiorców.
func _used(producers: Dictionary, start: Dictionary, root: int, good: int, step_ms: int) -> int:
	var g := Goods.new()
	for stock: int in start:
		g.amounts[stock] = int(start[stock])
	var e := _rich()
	@warning_ignore("integer_division")
	for i in 8 * HOUR / step_ms:
		g.advance(step_ms, producers, e)
	var root_cycles := 0
	for level: int in producers[GoodsConfig.RECIPES[root][0]]:
		root_cycles += GoodsConfig.cycles_per_hour(root, level) * 8
	var root_out: Dictionary = GoodsConfig.RECIPES[root][5]
	if root_out.has(good):
		return root_cycles * int(root_out[good]) + int(start.get(good, 0)) - g.amounts[good]
	for row: Array in GoodsConfig.RECIPES:
		var out: Dictionary = row[5]
		var goods_in: Dictionary = row[4]
		if not out.has(good) or goods_in.size() != 1 or not root_out.has(goods_in.keys()[0]):
			continue
		var input: int = goods_in.keys()[0]
		@warning_ignore("integer_division")
		var cycles := (root_cycles * int(root_out[input]) - g.amounts[input]) / int(goods_in[input])
		return cycles * int(out[good]) + int(start.get(good, 0)) - g.amounts[good]
	return -1


## Kryterium #508: 8 h nieobecności, Węglarz + Kopalnie + Strzałmistrz na III.1, start z 0 żelaza.
func test_iron_arrows_after_absence() -> bool:
	var g := Goods.new()
	g.amounts[G.FEATHER] = 1000
	var e := _rich()
	var producers := {"charcoal_burner": _levels([11]), "ore_mine": _levels([11, 11]), "fletcher": _levels([11])}
	g.advance(8 * HOUR, producers, e)
	# węgiel 17/h × 8 h = 136, dwie Kopalnie po 8/h = 128 żelaza
	assert_eq(g.amounts[G.ARROW], GoodsConfig.ARMORY_CAPACITY, "100 cykli żelaznych strzał do limitu zbrojowni")
	assert_eq(g.amounts[G.BOLT], 280, "reszta żelaza (28) na bełty")
	assert_eq(g.amounts[G.IRON], 0, "żelazo z Kopalni zużyte")
	return true


## Gdy żelaza brakuje, Kuźnia, Płatnerz i Warsztat kuszniczy biorą je przed Strzałmistrzem.
func test_fletcher_gets_iron_last() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 20
	g.amounts[G.FEATHER] = 1000
	g.amounts[G.LEATHER] = 1000
	g.amounts[G.BOWSTRING] = 1000
	var producers := {"forge": _levels([11]), "fletcher": _levels([11])}
	g.advance(HOUR, producers, _rich())
	assert_eq(g.amounts[G.SWORD] + g.amounts[G.HALBERD], 16, "Kuźnia: 8 mieczy i 8 halabard")
	assert_eq(g.amounts[G.ARROW] + g.amounts[G.BOLT], 40, "Strzałmistrz: reszta, 4 cykle")
	assert_eq(g.amounts[G.IRON], 0, "całe żelazo zużyte")
	return true


## Kryterium #508: jedno długie naliczenie zużywa nie mniej półproduktu niż liczenie co 10 minut i co minutę,
## dla każdego łańcucha (komentarz w #508: porównujemy zużycie, nie towary, bo podział między przepisy jest różny).
func test_one_jump_uses_not_less_than_small_steps() -> bool:
	var plenty := {G.FEATHER: 1000, G.LEATHER: 1000, G.BOWSTRING: 1000}
	var chains: Array = [
		["skóra", {"hunter": [3], "tannery": [3], "bowstring": [3], "saddler": [2], "bowyer": [3]}, {}, 0, G.LEATHER],
		["cięciwa z lnu", {"flax_field": [2], "bowstring": [3], "bowyer": [3], "crossbow_workshop": [11]},
				{G.IRON: 1000}, 1, G.BOWSTRING],
		["strzały z kości", {"hunter": [5], "fletcher": [5]}, {}, 0, G.BONE],
		["żelazo", {"charcoal_burner": [11, 11], "ore_mine": [11, 11], "forge": [11], "armorer": [11],
				"crossbow_workshop": [11], "fletcher": [11]}, plenty, 20, G.IRON],
		["cały zamek III", {"hunter": [11], "flax_field": [11], "tannery": [11], "bowstring": [11], "bowyer": [11],
				"fletcher": [11], "leatherworker": [11], "saddler": [11], "charcoal_burner": [11, 12],
				"ore_mine": [11, 12, 13], "forge": [11], "armorer": [11], "crossbow_workshop": [11]}, {}, 20, G.IRON],
	]
	for chain: Array in chains:
		var producers := {}
		for producer: String in chain[1]:
			producers[producer] = _levels(chain[1][producer] as Array)
		var jump := _used(producers, chain[2], chain[3], chain[4], 8 * HOUR)
		for step_ms: int in [10 * MINUTE, MINUTE]:
			var steps := _used(producers, chain[2], chain[3], chain[4], step_ms)
			assert_true(jump >= steps, "%s: skok zużywa %d ≥ kroki co %d min %d" % [chain[0], jump, step_ms / MINUTE, steps])
		assert_true(jump > 0, "%s: półprodukt zużyty" % chain[0])
	return true


func test_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		g.amounts[G.FEATHER] = 500
		var e := _rich()
		var producers := {"hunter": _levels([11]), "charcoal_burner": _levels([11]), "ore_mine": _levels([12, 11]),
				"forge": _levels([11]), "fletcher": _levels([13])}
		for step in 5:
			g.advance(3 * HOUR + step * 777, producers, e)
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true
