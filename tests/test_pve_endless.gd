extends TestCase
## Fale Oblężenia po samouczku (#753, #491, ADR 0103): skład bazowy epoki rośnie o 20% na falę do 80 wrogów,
## potem fala zaczyna od składu kolejnej epoki; po ostatniej epoce fale stoją na pułapie. Bez nagrody i bez serwera.

const U := UnitTypes.Unit
const MAIN := preload("res://scripts/main.gd")


func _count(wave: int, unit: int) -> int:
	for sq: Array in PveWaves.squads(wave):
		if int(sq[0]) == unit:
			return int(sq[1])
	return 0


func test_wave_six_grows_from_wave_five() -> bool:
	var six := PveWaves.COUNT
	assert_true(not PveWaves.is_tutorial(six), "fala 6 jest po samouczku")
	assert_true(PveWaves.is_tutorial(six - 1), "fala 5 jest w samouczku")
	# fala 5: 8 Topornik, 3 Oszczepnik, 3 Łucznik, 1 Jeździec; fala 6: +20% w górę
	assert_eq(_count(six, U.AXE_WARRIOR), 10, "ceil(8 × 1,2)")
	assert_eq(_count(six, U.JAVELINEER), 4, "ceil(3 × 1,2)")
	assert_eq(_count(six, U.ARCHER), 4, "ceil(3 × 1,2)")
	assert_eq(_count(six, U.RIDER), 2, "ceil(1 × 1,2)")
	assert_eq(PveWaves.enemy_age(six), 0, "wróg epoki I")
	assert_eq(PveWaves.scaled(8, 21), 42, "ceil(8 × 5,2)")
	return true


func test_cap_then_next_age() -> bool:
	var last_i := PveWaves.COUNT + 20  # fala 26: k = 21, dokładnie 80 wrogów
	assert_eq(PveWaves.size(last_i), PveWaves.MAX_ENEMIES, "fala 26 na pułapie")
	assert_eq(PveWaves.enemy_age(last_i), 0, "jeszcze epoka I")
	var first_ii := last_i + 1
	assert_eq(PveWaves.enemy_age(first_ii), 1, "fala 27: epoka II")
	assert_eq(PveWaves.size(first_ii), 15, "od nowa z 15 jednostek")
	assert_eq(_count(first_ii, U.SPEARMAN), 8, "8 Włócznik")
	assert_eq(_count(first_ii, U.REFLEX_ARCHER), 3, "3 Strzelec z łukiem refleksyjnym")
	assert_eq(_count(first_ii, U.GAMBESON_WARRIOR), 3, "3 Drużynnik")
	assert_eq(_count(first_ii, U.LANCER), 1, "1 Kopijnik")
	return true


func test_every_endless_wave_is_capped_and_grows_within_age() -> bool:
	var ages_seen: Array[int] = []
	for w in range(PveWaves.COUNT, PveWaves.COUNT + 150):
		var age := PveWaves.enemy_age(w)
		assert_true(PveWaves.size(w) <= PveWaves.MAX_ENEMIES, "fala %d najwyżej 80 wrogów" % (w + 1))
		if not ages_seen.has(age):
			ages_seen.append(age)
		var squads := PveWaves.squads(w)
		assert_eq(UnitTypes.age(int((squads[0] as Array)[0])), age, "fala %d: lekka piechota epoki wroga" % (w + 1))
		for sq: Array in squads:
			# epoka IV nie ma własnej konnicy: Rycerz konny z epoki III
			assert_true(UnitTypes.age(int(sq[0])) <= age, "fala %d: jednostki do epoki wroga" % (w + 1))
			assert_true(UnitTypes.in_defense(int(sq[0])), "jednostka bojowa")
		if PveWaves.enemy_age(w + 1) == age and PveWaves.size(w) < PveWaves.MAX_ENEMIES:
			assert_true(PveWaves.size(w + 1) > PveWaves.size(w), "fala %d większa niż %d" % [w + 2, w + 1])
		elif PveWaves.enemy_age(w + 1) == age + 1:
			assert_true(PveWaves.size(w + 1) < PveWaves.size(w), "nowa epoka zaczyna od mniejszej fali")
	assert_eq(ages_seen, [0, 1, 2, 3] as Array[int], "epoki I–IV po kolei")
	return true


func test_last_age_stays_at_cap() -> bool:
	var far := PveWaves.MAX_WAVE
	var age := PveWaves.AGE_BASES.size() - 1
	assert_eq(PveWaves.enemy_age(far), age, "ostatnia epoka")
	assert_eq(PveWaves.squads(far), PveWaves.squads(far - 1), "pułap: ten sam skład")
	assert_true(PveWaves.size(far) <= PveWaves.MAX_ENEMIES and PveWaves.size(far) > PveWaves.MAX_ENEMIES - 10, "blisko 80")
	assert_eq(_count(far, U.MERCENARY) > 0 and _count(far, U.ARQUEBUSIER) > 0 and _count(far, U.PIKEMAN) > 0
			and _count(far, U.KNIGHT) > 0, true, "skład epoki IV")
	return true


func test_deterministic() -> bool:
	for w: int in [PveWaves.COUNT, 40, 77, 500]:
		assert_eq(PveWaves.squads(w), PveWaves.squads(w), "ten sam skład fali %d" % (w + 1))
		assert_eq(PveWaves.battle_seed(1337, w), PveWaves.battle_seed(1337, w), "ten sam seed fali %d" % (w + 1))
	assert_true(PveWaves.battle_seed(1337, 40) != PveWaves.battle_seed(1337, 41), "inna fala, inny seed")
	return true


func test_labels_and_siege_rules() -> bool:
	assert_eq(PveWaves.label(0), "1/%d" % PveWaves.COUNT, "w samouczku z liczbą fal")
	assert_eq(PveWaves.label(PveWaves.COUNT), "%d" % (PveWaves.COUNT + 1), "po samouczku sam numer")
	assert_eq(MAIN.siege_problem(1, 5), "", "fala po samouczku rusza")
	assert_eq(MAIN.wave_end_message(PveWaves.COUNT, true, [] as Array[int], 0), "Fala 6 obroniona!", "bez nagrody i bez serwera")
	assert_eq(MAIN.wave_end_message(PveWaves.COUNT, true, [] as Array[int], 3),
			"Fala 6 obroniona, %s" % Hud.fallen_text(3, 0), "z poległymi")
	for t: String in [MAIN.wave_end_message(PveWaves.MAX_WAVE, true, [] as Array[int], 80),
			MAIN.wave_end_message(PveWaves.MAX_WAVE, true, [] as Array[int], 0),
			MAIN.wave_start_message(PveWaves.MAX_WAVE), MAIN.wave_start_message(0)]:
		assert_true(PixelFont.text_width(t) <= Hud.MESSAGE_MAX_WIDTH, "„%s” mieści się w pasku" % t)
	return true


func test_save_keeps_progress_past_tutorial() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	var data := SaveGame.to_dict(1337, grid, Economy.new(0), BuildQueue.new(), Research.new(), Goods.new(0),
			Recruitment.new(), 42)
	assert_eq(SaveGame.from_dict(data, 0).pve_cleared, 42, "fala 43 po odczycie")
	data["pve"] = {"cleared": 1000000}
	assert_eq(SaveGame.from_dict(data, 0).pve_cleared, PveWaves.MAX_WAVE, "obcięte do pułapu zapisu")
	return true
