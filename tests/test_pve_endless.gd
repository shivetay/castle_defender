extends TestCase
## Fale Oblężenia po samouczku (#753, #491, ADR 0103): skład bazowy epoki rośnie o 20% na falę do 80 wrogów,
## potem fala zaczyna od składu kolejnej epoki; po ostatniej epoce fale stoją na pułapie. Nagroda (#843, ADR 0104):
## zasoby za wrogów razy epoka, towary do produkcji epoki wroga, licznik serwera i 30 s najkrótszej wygranej.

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
			# epoka IV nie ma własnej konnicy, a epoka V do Rajtara (#965): Rycerz konny z epoki III
			assert_true(UnitTypes.age(int(sq[0])) <= age, "fala %d: jednostki do epoki wroga" % (w + 1))
			assert_true(UnitTypes.in_defense(int(sq[0])), "jednostka bojowa")
		if PveWaves.enemy_age(w + 1) == age and PveWaves.size(w) < PveWaves.MAX_ENEMIES:
			assert_true(PveWaves.size(w + 1) > PveWaves.size(w), "fala %d większa niż %d" % [w + 2, w + 1])
		elif PveWaves.enemy_age(w + 1) == age + 1:
			assert_true(PveWaves.size(w + 1) < PveWaves.size(w), "nowa epoka zaczyna od mniejszej fali")
	var open: Array[int] = []
	for a in PveWaves.open_ages():
		open.append(a)
	assert_eq(ages_seen, open, "otwarte epoki po kolei")
	return true


func test_last_age_stays_at_cap() -> bool:
	var far := PveWaves.MAX_WAVE
	var age := PveWaves.open_ages() - 1
	assert_eq(PveWaves.enemy_age(far), age, "ostatnia otwarta epoka")
	assert_eq(PveWaves.squads(far), PveWaves.squads(far - 1), "pułap: ten sam skład")
	assert_true(PveWaves.size(far) <= PveWaves.MAX_ENEMIES and PveWaves.size(far) > PveWaves.MAX_ENEMIES - 10, "blisko 80")
	return true


## Epoka V w falach (#966, ADR 0141): skład V to Hajduk, Muszkieter, Gwardzista, Rajtar (#965) i Dragon (#1255), a towary
## to surowce III–IV i proch. Dopóki przebudowy Dworu na V nie da się zlecić (Ages.OPEN_COUNT), żadna fala nie ma
## jednostek ani towarów epoki V: pułap stoi w epoce IV.
func test_age_five_waves_wait_for_open_age() -> bool:
	var five: Array = PveWaves.AGE_BASES[4]
	assert_eq(five, [[U.HAJDUK, 8], [U.MUSKETEER, 3], [U.GUARDSMAN, 3], [U.REITER, 1], [U.DRAGOON, 1]],
			"skład epoki V")
	assert_true((PveWaves.ENDLESS_GOODS[4] as Array).has(GoodsConfig.Good.POWDER), "towary epoki V z prochem")
	assert_eq(PveWaves.open_ages(), mini(PveWaves.AGE_BASES.size(), Ages.OPEN_COUNT), "fale do epok otwartych")
	if Ages.OPEN_COUNT > 4:
		return true
	for w in range(0, PveWaves.MAX_WAVE + 1, 7):
		assert_true(PveWaves.enemy_age(w) < Ages.OPEN_COUNT, "fala %d: wróg z otwartej epoki" % (w + 1))
		for sq: Array in PveWaves.squads(w):
			assert_true(UnitTypes.age(int(sq[0])) < Ages.OPEN_COUNT, "fala %d: bez jednostek epoki V" % (w + 1))
		assert_true(not PveWaves.goods_reward(w).has(GoodsConfig.Good.POWDER), "fala %d: bez prochu" % (w + 1))
	var far := PveWaves.MAX_WAVE
	assert_eq(_count(far, U.MERCENARY) > 0 and _count(far, U.ARQUEBUSIER) > 0 and _count(far, U.PIKEMAN) > 0
			and _count(far, U.KNIGHT) > 0, true, "pułap: skład epoki IV")
	return true


## Epoka VI w falach (#1092, ADR 0236): własne jednostki, Działo 12-funtowe i Haubica, a w towarach saletra. Fala mieści się
## w pułapie, a ta sama bitwa artylerii fali z działami Redut obrońcy (zamek 101, O11) liczy się dwa razy tak samo.
func test_age_six_wave_with_artillery() -> bool:
	var six: Array = PveWaves.AGE_BASES[5]
	assert_eq(six, [[U.VOLTIGEUR, 8], [U.FUSILIER, 3], [U.GRENADIER, 3], [U.CUIRASSIER, 1], [U.UHLAN, 1],
			[U.TWELVE_POUNDER, 1], [U.HOWITZER, 1]], "skład epoki VI")
	assert_true((PveWaves.ENDLESS_GOODS[5] as Array).has(GoodsConfig.Good.SALTPETRE), "towary epoki VI z saletrą")
	var top: Array = PveWaves._grown(5, PveWaves._last_step(5))
	var n := 0
	for sq: Array in top:
		n += int(sq[1])
	assert_true(n <= PveWaves.MAX_ENEMIES and n > PveWaves.MAX_ENEMIES - 10, "pułap: blisko 80")
	var bot := BotRoster.generate(BotRoster.first_of_age(5))
	var sums: Array[int] = []
	for attempt in 2:
		var b := Battle.create_squads(bot.grid, bot.objective, six, [[U.GRENADIER, 6], [U.FUSILIER, 4]], bot.spawn, 1092)
		b.apply_research(Battle.Side.DEFENDER, AttackLaunch.research_of(bot.techs))
		assert_true(b.has_tech(Battle.Side.DEFENDER, "O11"), "załoga ma O11")
		b.run()
		assert_true(b.winner != Battle.Winner.NONE, "bitwa się kończy")
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ten sam przebieg")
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
	var top := PveWaves.reward(PveWaves.MAX_WAVE)
	assert_eq(MAIN.wave_end_message(PveWaves.COUNT, true, [] as Array[int], 0),
			"Fala 6 obroniona bez gońca: bez nagrody", "bez serwera")
	for t: String in [MAIN.wave_end_message(PveWaves.MAX_WAVE, true, [] as Array[int], 80),
			MAIN.wave_end_message(PveWaves.MAX_WAVE, true, top, 80),
			MAIN.goods_note(MAIN.WAVE_REWARD_PREFIX + "+%s" % Hud.cost_text(top)),
			MAIN.wave_limited_message(PveWaves.MAX_WAVE, true, PveWaves.ENDLESS_DAILY_REWARDS, 80, 12),
			MAIN.wave_limited_message(PveWaves.MAX_WAVE, false, PveWaves.ENDLESS_DAILY_REWARDS, 80, 12), MAIN.wave_start_message(PveWaves.MAX_WAVE), MAIN.wave_start_message(0)]:
		assert_true(PixelFont.text_width(t) <= Hud.MESSAGE_MAX_WIDTH, "„%s” mieści się w pasku" % t)
	return true


func test_save_keeps_progress_past_tutorial() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	var data := SaveGame.to_dict(1337, grid, Economy.new(0), BuildQueue.new(), Research.new(), Goods.new(0),
			Recruitment.new(), 42)
	assert_eq(SaveGame.from_dict(data, 0).pve_cleared, 42, "fala 43 po odczycie")
	assert_eq(SaveGame.from_dict(data, 0).pve_reward_wave, PveWaves.COUNT, "licznik nagród od fali 6")
	data = SaveGame.to_dict(1337, grid, Economy.new(0), BuildQueue.new(), Research.new(), Goods.new(0),
			Recruitment.new(), 42, null, 0, null, 0, null, null, null, null, null, null, 17)
	assert_eq(SaveGame.from_dict(data, 0).pve_reward_wave, 17, "licznik nagród po odczycie")
	data["pve"] = {"cleared": 1000000}
	assert_eq(SaveGame.from_dict(data, 0).pve_cleared, PveWaves.MAX_WAVE, "obcięte do pułapu zapisu")
	return true


func test_endless_reward() -> bool:
	var six := PveWaves.COUNT
	assert_eq(PveWaves.reward(six), [200, 120, 200, 0] as Array[int], "20 wrogów epoki I: 10/6/10 za wroga, bez złota")
	assert_eq(PveWaves.reward(six + 20), [800, 480, 800, 0] as Array[int], "80 wrogów epoki I")
	assert_eq(PveWaves.reward(six + 21), [300, 180, 300, 0] as Array[int], "15 wrogów epoki II, razy 2")
	assert_eq(PveWaves.reward(six, CastleDoctrine.Doctrine.MERCHANT, RulerPerks.Perk.MERCHANT), PveWaves.reward(six),
			"doktryna i perk zmieniają tylko złoto, a go nie ma")
	var G := GoodsConfig.Good
	assert_eq(PveWaves.goods_reward(six), {G.RAW_HIDE: 4, G.BONE: 4, G.SINEW: 4, G.FEATHER: 4, G.FLAX: 4},
			"po 1 na 5 wrogów, towary epoki I")
	var iii := six
	while PveWaves.enemy_age(iii) < 2:
		iii += 1
	assert_eq(PveWaves.goods_reward(iii), {G.FLAX: 3, G.RAW_HIDE: 3, G.CHARCOAL: 3, G.IRON: 3}, "epoka III: węgiel i żelazo")
	assert_true(PveWaves.goods_reward(0).is_empty(), "samouczek bez towarów")
	return true


## Licznik serwera (ADR 0104): nagroda z kolejnej nagradzanej fali, nie wyżej niż sama fala.
func test_reward_wave_and_wait() -> bool:
	assert_eq(MAIN.reward_wave_of(2, 5), 2, "samouczek: ta sama fala")
	assert_eq(MAIN.reward_wave_of(30, 7), 7, "gracz przed licznikiem: nagroda z licznika")
	assert_eq(MAIN.reward_wave_of(6, 9), 6, "nie wyżej niż sama fala")
	var won := {"wave_id": "w", "won": true}
	assert_eq(MAIN.wave_wait_ms(won, PveWaves.COUNT, 1000, 2000), MAIN.ENDLESS_WAVE_MIN_MS - 1000, "czeka do 30,5 s")
	assert_eq(MAIN.wave_wait_ms(won, PveWaves.COUNT, 1000, 40000), 0, "po 30,5 s od razu")
	assert_eq(MAIN.wave_wait_ms({"wave_id": "w", "won": false}, PveWaves.COUNT, 1000, 2000), 0, "przegrana od razu")
	assert_eq(MAIN.wave_wait_ms(won, 0, 1000, 2000), 0, "zwykła fala samouczka od razu")
	return true


func test_goods_from_server() -> bool:
	assert_eq(CastleSync.goods_from_rows([{"goods_applied": {"0": 4, "23": 3, "5": 0}}]), {0: 4, 23: 3}, "towary")
	assert_true(CastleSync.goods_from_rows([{"goods_applied": {}}]).is_empty(), "pusto")
	assert_true(CastleSync.goods_from_rows([{"goods_applied": {"999": 4}}]).is_empty(), "zły towar")
	assert_true(CastleSync.goods_from_rows([{"goods_applied": {"0": -4}}]).is_empty(), "ujemna liczba")
	assert_true(CastleSync.goods_from_rows([{}]).is_empty(), "bez pola")
	assert_true(CastleSync.SELECT_PUSH.contains("goods_applied"), "zapis prosi o towary")
	var parsed := WaveReport.parse_finish({"status": "won", "wave": 9, "reward": [200, 120, 200, 0], "reward_wave": 7})
	assert_eq(parsed["reward_wave"], 7, "licznik serwera z odpowiedzi")
	assert_eq(WaveReport.parse_finish({"status": "won", "reward": [1, 2, 3, 4]})["reward_wave"], -1, "samouczek bez licznika")
	assert_eq(MAIN.goods_note(""), "+towary", "sam dopisek")
	return true
