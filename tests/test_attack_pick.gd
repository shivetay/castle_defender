extends TestCase
## Skład wyprawy (#653, #659, ADR 0063) w najwyżej 4 falach (#691, ADR 0070, ADR 0172): gracz wybiera przed bitwą, które oddziały
## idą do ataku i w której fali. Limity zostają (oddziały epoki na falę, miejsca i utrzymanie dla wszystkich fal), a wynik
## jest w kolejności wejścia, bo oddział bitwy i to i-te id z listy (straty, serwer).

const U := UnitTypes.Unit
const L := AttackPick.Limit


## Limity: 3 oddziały (epoka I), 30 miejsc, 60 Ży/h (30 toporników po 2 Ży/h, ADR 0145).
func _caps() -> Array[int]:
	return [3, 30, 60] as Array[int]


## Repro #653 i #659: 10 toporników, 5 toporników, oszczepnicy, łucznicy i świeża balista.
func _army() -> Recruitment:
	var rec := Recruitment.new()
	rec.add_squad(U.AXE_WARRIOR, 10)
	rec.add_squad(U.JAVELINEER, 10)
	rec.add_squad(U.ARCHER, 10)
	rec.add_squad(U.AXE_WARRIOR, 5)
	rec.add_squad(U.BALLISTA, 1)
	return rec


func test_default_is_first_squads_in_limits() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	assert_eq(pick.resolve(rec, [] as Array[int], _caps()), [1, 2, 3] as Array[int], "pierwsze oddziały w 30 miejscach")
	assert_eq(pick.front(rec, [] as Array[int], _caps()), 3, "wszystkie w 1. fali")
	var wide: Array[int] = [3, 99, 99]
	assert_eq(pick.resolve_waves(rec, [] as Array[int], wide), [[1, 2, 3], [4, 5], [], []], "1. fala do limitu epoki, potem 2.")
	assert_eq(pick.resolve(rec, [] as Array[int], wide), [1, 2, 3, 4, 5] as Array[int], "armia w kolejności wejścia")
	var small: Array[int] = [2, 99, 99]
	assert_eq(pick.resolve_waves(rec, [] as Array[int], small), [[1, 2], [3, 4], [5], []], "każda fala do limitu epoki")
	assert_eq(pick.sizes(rec, [] as Array[int], small), [2, 2, 1] as Array[int], "wielkości od 3 fal")
	assert_eq(pick.sizes(rec, [] as Array[int], wide), [] as Array[int], "dwie fale bez wielkości")
	var one: Array[int] = [1, 99, 99]
	assert_eq(pick.resolve_waves(rec, [] as Array[int], one), [[1], [2], [3], [4]], "najwyżej 4 fale")
	return true


## Kryterium #653 i #659: gracz może wysłać drugi oddział toporników i balistę zamiast innych.
func test_player_choice_sends_later_squads() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([[5, 4, 1], []], rec.attack_ids())
	var ids := pick.resolve(rec, [] as Array[int], _caps())
	assert_eq(ids, [5, 4, 1] as Array[int], "wybrane, w kolejności dotknięć")
	assert_eq(AttackPick.squads_of(rec, ids), [[U.BALLISTA, 1], [U.AXE_WARRIOR, 5], [U.AXE_WARRIOR, 10]],
			"armia do bitwy i na serwer")
	return true


func test_limits_name_the_reason() -> bool:
	var rec := _army()
	var caps := _caps()
	assert_eq(AttackPick.limit_of(rec, [1, 2, 3] as Array[int], caps), L.OK, "3 oddziały, 30 jednostek")
	assert_eq(AttackPick.limit_of(rec, [1, 2, 3, 4] as Array[int], caps), L.AGE, "4. oddział ponad limit epoki")
	assert_eq(AttackPick.limit_of(rec, [1, 2, 4] as Array[int], [3, 20, 99] as Array[int]), L.ARMY, "25 jednostek na 20 miejsc")
	# toporniki jedzą 2 Ży/h, balista 6 (ADR 0145): 20 + 6 = 26 ponad 25
	assert_eq(AttackPick.limit_of(rec, [1, 5] as Array[int], [3, 30, 25] as Array[int]), L.FOOD, "utrzymanie ponad produkcję")
	assert_eq(AttackPick.limit_of(rec, [] as Array[int], caps), L.OK, "pusty wybór mieści się")
	var wide: Array[int] = [2, 99, 99]
	assert_eq(AttackPick.waves_limit(rec, [[1, 2], [3, 4]], wide), L.OK, "dwie fale po limicie epoki")
	assert_eq(AttackPick.waves_limit(rec, [[1], [2, 3, 4]], wide), L.AGE, "2. fala ponad limit epoki")
	assert_eq(AttackPick.waves_limit(rec, [[1, 2], [3]], [2, 25, 99] as Array[int]), L.ARMY, "miejsca dla obu fal")
	assert_eq(AttackPick.waves_limit(rec, [[1], [5]], [2, 99, 25] as Array[int]), L.FOOD, "utrzymanie dla obu fal")
	for limit: int in [L.AGE, L.ARMY, L.FOOD]:
		var text := AttackPick.limit_message(limit)
		assert_true(not text.is_empty() and PixelFont.text_width(text) <= 296, "komunikat %d mieści się w pasku" % limit)
	return true


## Wybór, który przestał się mieścić (np. po rozbiórce), bierze wybrane po kolei, póki się mieszczą.
func test_choice_over_limit_is_trimmed() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([[1, 2, 3], []], rec.attack_ids())
	assert_eq(pick.resolve(rec, [] as Array[int], [2, 30, 60] as Array[int]), [1, 2] as Array[int], "limit epoki 2")
	assert_eq(pick.resolve(rec, [] as Array[int], [3, 15, 60] as Array[int]), [1] as Array[int], "15 miejsc: jeden oddział")
	return true


## Garnizon i polegli wypadają z wyboru, a oddział, którego gracz jeszcze nie widział (świeża balista), dochodzi sam.
func test_choice_skips_missing_and_adds_new_squads() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([[1, 4], []], [1, 2, 3, 4] as Array[int])
	var skip: Array[int] = [4]
	assert_eq(pick.resolve_waves(rec, skip, _caps()), [[1], [5], [], []], "4 w garnizonie, nowa balista 5 na koniec 2. fali")
	assert_eq(pick.resolve(rec, skip, _caps()), [1, 5] as Array[int], "armia: 1. fala, potem 2.")
	assert_eq(pick.front(rec, skip, _caps()), 1, "w 1. fali jeden oddział")
	rec.apply_losses([1] as Array[int], [0] as Array[int])
	assert_eq(pick.resolve_waves(rec, [] as Array[int], _caps()), [[4], [5], [], []], "polegli toporników 1")
	var full := AttackPick.new()
	full.choose([[1, 2], [3]], [1, 2, 3, 4] as Array[int])
	assert_eq(full.resolve_waves(_army(), [] as Array[int], [2, 99, 99] as Array[int]), [[1, 2], [3, 5], [], []],
			"nowy oddział do fali, w której się mieści")
	assert_eq(full.resolve_waves(_army(), [] as Array[int], [1, 99, 99] as Array[int]), [[1], [3], [5], []],
			"fale przycięte do limitu epoki, nowy oddział w następnej fali")
	return true


## Gdy z wyboru nic nie zostało, wraca skład domyślny.
func test_empty_choice_falls_back_to_default() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([[2], []], rec.attack_ids())
	var skip: Array[int] = [2]
	assert_eq(pick.resolve(rec, skip, _caps()), [1, 3, 4, 5] as Array[int], "domyślny skład bez garnizonu, balista w 2. fali")
	var second := AttackPick.new()
	second.choose([[2], [4, 1]], rec.attack_ids())
	assert_eq(second.resolve_waves(rec, skip, _caps()), [[4, 1], [], [], []], "sama 2. fala staje się 1.")
	var gap := AttackPick.new()
	gap.choose([[1], [2], [3], [4]], rec.attack_ids())
	assert_eq(gap.resolve_waves(rec, skip, [3, 99, 99] as Array[int]), [[1], [3], [4], []], "pusta fala w środku znika")
	assert_eq(AttackPick.new().resolve(Recruitment.new(), [] as Array[int], _caps()), [] as Array[int], "bez armii pusto")
	return true


## Zwiad nigdy nie idzie do ataku (#648), nawet gdy jest w zapisanym wyborze.
func test_scouts_never_in_choice() -> bool:
	var rec := Recruitment.new()
	var tracker := rec.add_squad(U.TRACKER, 2)
	var axes := rec.add_squad(U.AXE_WARRIOR, 3)
	var pick := AttackPick.new()
	pick.choose([[tracker], [axes]], [tracker, axes] as Array[int])
	assert_eq(pick.resolve(rec, [] as Array[int], _caps()), [axes] as Array[int], "bez Tropicieli")
	return true


func test_save_roundtrip_and_bad_data() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([[4], [5, 1]], rec.attack_ids())
	var back := AttackPick.from_dict(JSON.parse_string(JSON.stringify(pick.to_dict())))
	assert_eq(back.waves, pick.waves, "fale po zapisie")
	assert_eq(pick.to_dict()["chosen"], [4], "starsza wersja gry czyta 1. falę")
	assert_eq(back.offered, pick.offered, "pokazane oddziały po zapisie")
	assert_eq(back.resolve(rec, [] as Array[int], _caps()), pick.resolve(rec, [] as Array[int], _caps()), "ten sam skład")
	var bad := AttackPick.from_dict({"chosen": [-1, "x", 2, 2, 0], "offered": "nie lista"})
	assert_eq(bad.waves, [[2], [], [], []], "stary zapis: chosen to 1. fala, złe id i powtórki pominięte")
	assert_eq(bad.offered, [] as Array[int], "zły typ pominięty")
	assert_eq(AttackPick.from_dict({}).has_choice(), false, "stary zapis: brak wyboru")
	assert_eq(AttackPick.from_dict({"waves": [[1, 2], [2, 3, "x"]]}).waves, [[1, 2], [3], [], []], "zapis z dwiema falami, oddział tylko w jednej fali")
	pick.choose([[4], [5], [1], [2]], rec.attack_ids())
	assert_eq(AttackPick.from_dict(JSON.parse_string(JSON.stringify(pick.to_dict()))).waves, [[4], [5], [1], [2]], "cztery fale po zapisie")
	assert_eq(AttackPick.from_dict({"waves": "zły", "chosen": [3]}).waves, [[3], [], [], []], "złe fale: chosen")
	return true


## Ten sam zamek i ten sam wybór dają zawsze ten sam skład.
func test_resolve_is_deterministic() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([[3, 5], [2]], rec.attack_ids())
	var a := pick.resolve(rec, [] as Array[int], _caps())
	for i in 5:
		assert_eq(pick.resolve(rec, [] as Array[int], _caps()), a, "powtórka %d" % i)
	return true


## Z dwóch takich samych oddziałów idzie wcześniejszy, jak przypisuje serwer (straty w tym samym oddziale).
func test_identical_squads_take_earliest() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.AXE_WARRIOR, 10)
	var c := rec.add_squad(U.AXE_WARRIOR, 5)
	var pick := AttackPick.new()
	pick.choose([[c], [b]], rec.attack_ids())
	assert_eq(pick.resolve(rec, [] as Array[int], _caps()), [c, a] as Array[int], "10 toporników z oddziału a, nie b")
	var skip: Array[int] = [a]
	assert_eq(pick.resolve(rec, skip, _caps()), [c, b] as Array[int], "a w garnizonie: idzie b")
	var both := AttackPick.new()
	both.choose([[b], [a]], rec.attack_ids())
	assert_eq(both.resolve(rec, [] as Array[int], _caps()), [a, b] as Array[int], "takie same: po kolei od najwcześniejszego")
	assert_eq(AttackPick.squads_of(rec, [a, c] as Array[int]), AttackPick.squads_of(rec, [b, c] as Array[int]),
			"ta sama armia")
	return true


## Limity zamku: oddziały epoki, miejsca w armii i produkcja żywności, te same co sprawdza serwer.
func test_caps_from_castle() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var research := Research.new()
	var caps := AttackPick.caps(grid, research)
	assert_eq(caps, [AttackPlan.max_squads(grid.age()), Recruitment.army_limit(grid),
			Recruitment.upkeep_limit(grid, research)] as Array[int], "trzy limity")
	return true
