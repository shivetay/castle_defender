extends TestCase
## Skład wyprawy (#653, #659, ADR 0063): gracz wybiera przed bitwą, które oddziały idą do ataku.
## Limity zostają (oddziały epoki, miejsca, utrzymanie), a wynik jest w kolejności zamku, bo oddział
## bitwy i to i-te id z listy (straty, serwer).

const U := UnitTypes.Unit
const L := AttackPick.Limit


## Limity: 3 oddziały (epoka I), 30 miejsc, 30 Ży/h.
func _caps() -> Array[int]:
	return [3, 30, 30] as Array[int]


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
	assert_eq(pick.resolve(rec, [] as Array[int], _caps()), [1, 2, 3] as Array[int], "jak dotąd: pierwsze 3 oddziały")
	return true


## Kryterium #653 i #659: gracz może wysłać drugi oddział toporników i balistę zamiast innych.
func test_player_choice_sends_later_squads() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([5, 4, 1] as Array[int], rec.attack_ids())
	var ids := pick.resolve(rec, [] as Array[int], _caps())
	assert_eq(ids, [1, 4, 5] as Array[int], "wybrane, w kolejności zamku")
	assert_eq(AttackPick.squads_of(rec, ids), [[U.AXE_WARRIOR, 10], [U.AXE_WARRIOR, 5], [U.BALLISTA, 1]],
			"armia do bitwy i na serwer")
	return true


func test_limits_name_the_reason() -> bool:
	var rec := _army()
	var caps := _caps()
	assert_eq(AttackPick.limit_of(rec, [1, 2, 3] as Array[int], caps), L.OK, "3 oddziały, 30 jednostek")
	assert_eq(AttackPick.limit_of(rec, [1, 2, 3, 4] as Array[int], caps), L.AGE, "4. oddział ponad limit epoki")
	assert_eq(AttackPick.limit_of(rec, [1, 2, 4] as Array[int], [3, 20, 99] as Array[int]), L.ARMY, "25 jednostek na 20 miejsc")
	# balista je 2 Ży/h: 10 + 2 = 12 ponad 11
	assert_eq(AttackPick.limit_of(rec, [1, 5] as Array[int], [3, 30, 11] as Array[int]), L.FOOD, "utrzymanie ponad produkcję")
	assert_eq(AttackPick.limit_of(rec, [] as Array[int], caps), L.OK, "pusty wybór mieści się")
	for limit: int in [L.AGE, L.ARMY, L.FOOD]:
		var text := AttackPick.limit_message(limit)
		assert_true(not text.is_empty() and PixelFont.text_width(text) <= 296, "komunikat %d mieści się w pasku" % limit)
	return true


## Wybór, który przestał się mieścić (np. po rozbiórce), bierze wybrane po kolei, póki się mieszczą.
func test_choice_over_limit_is_trimmed() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([1, 2, 3] as Array[int], rec.attack_ids())
	assert_eq(pick.resolve(rec, [] as Array[int], [2, 30, 30] as Array[int]), [1, 2] as Array[int], "limit epoki 2")
	assert_eq(pick.resolve(rec, [] as Array[int], [3, 15, 30] as Array[int]), [1] as Array[int], "15 miejsc: jeden oddział")
	return true


## Garnizon i polegli wypadają z wyboru, a oddział, którego gracz jeszcze nie widział (świeża balista), dochodzi sam.
func test_choice_skips_missing_and_adds_new_squads() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([1, 4] as Array[int], [1, 2, 3, 4] as Array[int])
	var skip: Array[int] = [4]
	assert_eq(pick.resolve(rec, skip, _caps()), [1, 5] as Array[int], "4 w garnizonie, nowa balista 5 dochodzi")
	rec.apply_losses([1] as Array[int], [0] as Array[int])
	assert_eq(pick.resolve(rec, [] as Array[int], _caps()), [4, 5] as Array[int], "polegli toporników 1")
	return true


## Gdy z wyboru nic nie zostało, wraca skład domyślny.
func test_empty_choice_falls_back_to_default() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([2] as Array[int], rec.attack_ids())
	var skip: Array[int] = [2]
	assert_eq(pick.resolve(rec, skip, _caps()), [1, 3, 4] as Array[int], "domyślny skład bez garnizonu")
	assert_eq(AttackPick.new().resolve(Recruitment.new(), [] as Array[int], _caps()), [] as Array[int], "bez armii pusto")
	return true


## Zwiad nigdy nie idzie do ataku (#648), nawet gdy jest w zapisanym wyborze.
func test_scouts_never_in_choice() -> bool:
	var rec := Recruitment.new()
	var tracker := rec.add_squad(U.TRACKER, 2)
	var axes := rec.add_squad(U.AXE_WARRIOR, 3)
	var pick := AttackPick.new()
	pick.choose([tracker, axes] as Array[int], [tracker, axes] as Array[int])
	assert_eq(pick.resolve(rec, [] as Array[int], _caps()), [axes] as Array[int], "bez Tropicieli")
	return true


func test_save_roundtrip_and_bad_data() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([4, 5] as Array[int], rec.attack_ids())
	var back := AttackPick.from_dict(pick.to_dict())
	assert_eq(back.chosen, pick.chosen, "wybór po zapisie")
	assert_eq(back.offered, pick.offered, "pokazane oddziały po zapisie")
	assert_eq(back.resolve(rec, [] as Array[int], _caps()), pick.resolve(rec, [] as Array[int], _caps()), "ten sam skład")
	var bad := AttackPick.from_dict({"chosen": [-1, "x", 2, 2, 0], "offered": "nie lista"})
	assert_eq(bad.chosen, [2] as Array[int], "złe id i powtórki pominięte")
	assert_eq(bad.offered, [] as Array[int], "zły typ pominięty")
	assert_eq(AttackPick.from_dict({}).chosen, [] as Array[int], "stary zapis: brak wyboru")
	return true


## Ten sam zamek i ten sam wybór dają zawsze ten sam skład.
func test_resolve_is_deterministic() -> bool:
	var rec := _army()
	var pick := AttackPick.new()
	pick.choose([3, 5, 2] as Array[int], rec.attack_ids())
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
	pick.choose([b, c] as Array[int], rec.attack_ids())
	assert_eq(pick.resolve(rec, [] as Array[int], _caps()), [a, c] as Array[int], "10 toporników z oddziału a, nie b")
	var skip: Array[int] = [a]
	assert_eq(pick.resolve(rec, skip, _caps()), [b, c] as Array[int], "a w garnizonie: idzie b")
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
