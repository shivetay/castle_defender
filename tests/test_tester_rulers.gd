extends TestCase
## Władcy testerów (#1390, ADR 0247): Żelazny Strażnik, Zegarmistrz i Alchemik. Identyfikatory, nazwy i liczby jak
## na serwerze, wybór tylko do nowego zamku, perki poza bitwą, wygląd i akcenty budynków. Hasło w Wiki: `test_wiki.gd`.

const MIGRATION := "res://supabase/migrations/20270703100000_tester_rulers.sql"
const EDGE := "res://supabase/functions/rulers/index.ts"
const R := EconomyConfig.Res
const K := BuildingTypes.Kind


## Wszystkie kolory z Palette.
func _palette() -> Dictionary:
	var out := {}
	for v: Variant in (Palette as Script).get_script_constant_map().values():
		for c: Variant in (v as Array if v is Array else [v]):
			if c is Color:
				out[(c as Color).to_rgba32()] = true
	return out


func _assert_palette(img: Image, colors: Dictionary, what: String) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				assert_true(colors.has(c.to_rgba32()), "%s: kolor z palety (%d, %d)" % [what, x, y])


func test_match_server() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_eq(Rulers.CASTLE_RULERS.slice(4, 7), Rulers.TESTERS, "za Polakami w katalogu")
	assert_true(sql.contains("array['%s']" % "', '".join(Rulers.CASTLE_RULERS.slice(0, 7))), "kolejność w migracji")
	var edge := FileAccess.get_file_as_string(EDGE)
	for i in Rulers.TESTERS.size():
		var id := Rulers.TESTERS[i]
		var at := Rulers.CASTLE_RULERS.find(id)
		var set_id := PortraitSets.TESTER_FIRST + i
		var ornament := PortraitOrnaments.TESTER_FIRST + i
		assert_eq([PortraitSets.RULER[at], PortraitOrnaments.RULER[at]], [set_id, ornament], "%s: dekoracje" % id)
		assert_true(sql.contains("(%d, 'portrait_set', %d), (%d, 'portrait_ornament', %d)" % [at, set_id, at, ornament]),
				"%s: dekoracje z władcą" % id)
		assert_true(sql.contains("('ruler', %d, 'Władcy', 'Testerzy', '%s'" % [at, Rulers.NAMES[id]]), "%s: katalog" % id)
		assert_true(sql.contains("('portrait_set', %d, 'Zestawy portretu', 'Testerzy', '%s'" % [set_id,
				TesterLooks.SET_NAMES[i]]), "%s: zestaw" % id)
		assert_true(sql.contains("('portrait_ornament', %d, 'Ozdoby pod portretem', 'Testerzy', '%s'" % [ornament,
				TesterLooks.ORNAMENT_NAMES[i]]), "%s: ozdoba" % id)
		assert_true(edge.contains("\"%s\"" % id), "%s: Edge Function" % id)
	assert_true(sql.contains("= 'straznik' then %d else 100" % Rulers.STRAZNIK_BUILD_PERCENT), "budowa Strażnika")
	assert_true(sql.contains("= 'zegarmistrz' then %d else 100" % Rulers.ZEGARMISTRZ_RESEARCH_PERCENT), "badania Zegarmistrza")
	assert_eq(sql.count("= 'alchemik' then %d else 0" % Rulers.ALCHEMIK_FOOD_BONUS), 2, "żywność Alchemika w obu funkcjach")
	return true


func test_kind_of_ruler() -> bool:
	for id in Rulers.TESTERS:
		assert_true(Rulers.is_known(id) and Rulers.is_castle_ruler(id) and Rulers.is_tester(id), "%s znany" % id)
		assert_true(not Rulers.is_viking(id) and not Rulers.is_seasonal(id), "%s osobno" % id)
		assert_eq(Rulers.innate_id(id), id, "%s ma perk" % id)
		assert_eq([Rulers.portrait_item(id, 0), PortraitArt.variants(id)], [-1, 1], "%s: jeden portret bez numeru" % id)
		assert_true(not Rulers.forbids(id, K.PALISADE, 1), "%s stawia ostrokół" % id)
	assert_true(not Rulers.is_tester(Rulers.JAN) and not Rulers.is_tester(""), "inni nie")
	return true


func test_perk_numbers() -> bool:
	assert_eq([Rulers.build_ms(1000, K.MANOR, Rulers.STRAZNIK), Rulers.build_ms(1000, K.LUMBER_HUT, Rulers.STRAZNIK)],
			[950, 950], "Strażnik: każda budowa")
	assert_eq([Rulers.build_ms(1000, K.LUMBER_HUT, Rulers.ALCHEMIK), Rulers.build_ms(1000, K.MANOR, Rulers.ALCHEMIK)],
			[1050, 1000], "Alchemik: tylko Gospodarka")
	assert_eq(Rulers.build_ms(1000, K.LUMBER_HUT, Rulers.KOMES), 1100, "Komes bez zmian")
	assert_eq([Rulers.train_ms(1000, Rulers.STRAZNIK), Rulers.train_ms(1000, Rulers.ZEGARMISTRZ),
			Rulers.train_ms(1000, Rulers.ALCHEMIK)], [1050, 1050, 1000], "szkolenie")
	assert_eq([Rulers.research_ms(1001, Rulers.ZEGARMISTRZ), Rulers.research_ms(1001, Rulers.STRAZNIK)], [950, 1001],
			"badania w dół do pełnych ms")
	assert_eq([Rulers.production_bonus(R.FOOD, Rulers.ALCHEMIK), Rulers.production_bonus(R.WOOD, Rulers.ALCHEMIK),
			Rulers.production_bonus(R.FOOD, Rulers.STRAZNIK)], [5, 0, 0], "żywność")
	return true


## Budowa Strażnika mieści się w limicie serwera (`private.build_time_cut` zaokrągla skrócenie w górę) przy każdej uldze.
func test_build_within_server_limit() -> bool:
	for cut in range(0, 30):
		var server := 100 - (100 - cut) * Rulers.STRAZNIK_BUILD_PERCENT / 100
		for base: int in [60000, 3600000, 86400000]:
			var game := Rulers.build_ms(base * (100 - cut) / 100, K.MANOR, Rulers.STRAZNIK)
			assert_true(game >= base * (100 - server) / 100, "ulga %d%%, %d ms" % [cut, base])
	return true


## Zegarmistrz skraca badania z miejsca wpisanego przez main; bez niego czas jest zwykły.
func test_research_time() -> bool:
	var r := Research.new()
	var plain := r.time_of("G1")
	r.ruler = Rulers.ZEGARMISTRZ
	assert_eq(r.time_of("G1"), plain * 95 / 100, "95% czasu")
	var body := FileAccess.get_file_as_string("res://scripts/main.gd").get_slice("func _sync_ruler", 1).get_slice("\nfunc ", 0)
	assert_true(body.contains("research.ruler = id"), "main ustawia władcę badań")
	return true


## Bitwa nie zna ich perków.
func test_nothing_in_battle() -> bool:
	for id in Rulers.TESTERS:
		assert_eq([Rulers.attack_morale(id), Rulers.defense_morale(id), Rulers.trap_damage(100, id), Rulers.pvp_loot(100, id),
				Rulers.upkeep(100, id), Rulers.wall_hp(100, K.GATE, id)], [0, 0, 100, 100, 100, 100], "%s poza bitwą" % id)
		for unit in UnitTypes.count():
			assert_eq([Rulers.attack_speed(unit, id), Rulers.arrow_damage(100, unit, id, true),
					Rulers.dealt_damage(100, unit, id, true, true)], [0, 100, 100], "%s: jednostka %d" % [id, unit])
	return true


func test_choice() -> bool:
	var s := RulerNet.parse_state({"now": 1_800_000_000, "vikings": Rulers.TESTERS, "castle": null, "new_castle": true})
	assert_eq(s.new_castle_choices(), [Rulers.DEFAULT] + Rulers.TESTERS, "wybór do nowego zamku")
	assert_eq(s.choices(), [Rulers.DEFAULT] as Array[String], "na starcie sezonu ich nie ma")
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id in Rulers.TESTERS:
			assert_true(PixelFont.text_width(Rulers.perk_text(id)) <= NewSeasonPanel.text_width(), "%s: perk %s" % [locale, id])
			assert_true(locale == "pl" or Rulers.perk_text(id) != str(Rulers.INNATE[id]), "%s po angielsku" % id)
		for i in TesterLooks.COUNT:
			assert_eq(RulerLook.set_title(PortraitSets.TESTER_FIRST + i), Lang.t(TesterLooks.SET_NAMES[i]), "nazwa zestawu")
	Lang.locale = was
	return true


## Ekran „Nowy sezon”: władcy testerów stoją za władcami sezonowymi, a Kasztelan bez wyboru na sezon nic nie wysyła.
func test_season_start() -> bool:
	var data := {"now": 1_800_000_000, "season": 1, "vikings": [Rulers.JAN] + Rulers.TESTERS, "castle": null, "new_castle": true}
	var p := NewSeasonPanel.new()
	var picked: Array[String] = []
	var accepted := [0]
	p.ruler_picked.connect(func(id: String) -> void: picked.append(id))
	p.accepted.connect(func() -> void: accepted[0] += 1)
	p.open(1, null)
	p.wait_for_rulers()
	p._start()
	assert_eq([p.page, accepted[0]], [NewSeasonPanel.Page.RESULTS, 0], "czeka na władców z serwera")
	p.set_rulers(RulerNet.parse_state(data))
	p.rulers_answered()
	assert_true(p.wants_choice(), "jest wybór")
	assert_eq(p.choices(), [Rulers.DEFAULT] + Rulers.TESTERS, "bez Jana")
	p._start()
	assert_eq(p.page, NewSeasonPanel.Page.CHOOSE, "strona wyboru")
	p.selected = Rulers.ZEGARMISTRZ
	p._start()
	assert_eq(picked, [Rulers.ZEGARMISTRZ] as Array[String], "wybór idzie na serwer")
	assert_true(p.needs_server(), "bez sieci ekran zostaje")
	p.rulers_answered()
	assert_true(p.busy, "stan władców nie przerywa wyboru")
	p.choose_done("")
	assert_eq(accepted[0], 1, "sezon się zaczyna")
	p.open(1, null)
	p.set_rulers(RulerNet.parse_state(data))
	p._start()
	p._start()
	assert_eq([picked.size(), accepted[0]], [1, 2], "Kasztelan bez żądania")
	data["new_castle"] = false
	assert_true(RulerNet.parse_state(data).tester_choices().is_empty(), "w trakcie zamku nic")
	p.free()
	var box := NewSeasonPanel.box_rect(Vector2(320, 180)).grow(-PixelUi.PANEL_BORDER)
	for r in NewSeasonPanel.pick_rects(Vector2(320, 180), 1 + Rulers.CASTLE_RULERS.size()):
		assert_true(box.encloses(r), "wszyscy władcy w panelu")
	var body := FileAccess.get_file_as_string("res://scripts/main.gd")
	assert_true(body.get_slice("func _on_season_reset", 1).get_slice("\nfunc ", 0).contains("wait_for_rulers()"), "main czeka")
	assert_true(body.get_slice("func _on_rulers_loaded", 1).get_slice("if not ok", 0).contains("rulers_answered()"), "także po błędzie")
	return true


## Nigdy na sprzedaż: ani dekoracje, ani produkt w sklepie Google.
func test_not_for_sale() -> bool:
	for i in TesterLooks.COUNT:
		for pair: Array in [[ShopNet.COSMETIC_SET, PortraitSets.TESTER_FIRST + i],
				[ShopNet.COSMETIC_ORNAMENT, PortraitOrnaments.TESTER_FIRST + i]]:
			assert_true(not ShopNet.cosmetic_into(ShopNet.Offer.new(), {"cosmetic_kind": pair[0], "cosmetic_item": pair[1]}),
					"%s %d odpada" % pair)
		assert_true(not PortraitSets.is_paid(PortraitSets.TESTER_FIRST + i)
				and not PortraitOrnaments.is_paid(PortraitOrnaments.TESTER_FIRST + i), "nie płatne")
	for id in Rulers.TESTERS:
		for product: String in ["ruler_%s" % id, "ruler_%s_a" % id, "portrait_%s_a" % id]:
			assert_eq(BillingNet.ruler_of(product), "", "%s odpada" % product)
	return true


## Portrety, tarcze i ozdoby: wzory 22×22 ze znaków legendy, kolory z palety, różne, powtarzalne i symetryczne w kształcie.
func test_looks() -> bool:
	var colors := _palette()
	var legend := PortraitArt.tester_legend
	var seen := {}
	for i in TesterLooks.COUNT:
		var id := Rulers.TESTERS[i]
		var rows: Array = PortraitArt.PATTERNS[id]
		assert_eq(rows.size(), PortraitArt.SIZE, "%s: wiersze" % id)
		for row: String in rows:
			assert_eq(row.length(), PortraitArt.SIZE, "%s: szerokość" % id)
			for ch in row:
				assert_true(ch == "." or legend.has(ch), "%s: znak %s" % [id, ch])
		var set_id := PortraitSets.TESTER_FIRST + i
		var images: Array[Image] = [PortraitSets.portrait_image(id, set_id)]
		for size: Vector2i in [Vector2i(RulerPanel.CREST_SIZE), Vector2i(TargetPicker.CREST_SIZE),
				Vector2i(RankingPanel.CREST_SIZE), Vector2i(RulerLook.SET_TILE) - Vector2i(6, 6)]:
			var img := PortraitSets.shield_image(set_id, size, 0)
			assert_eq(img.get_data(), PortraitSets.shield_image(set_id, size, 5).get_data(), "ta sama w każdej epoce")
			for y in size.y:
				for x in size.x:
					var there := PortraitSets.inside(set_id, x, y, size.x, size.y)
					assert_eq(img.get_pixel(x, y).a > 0.0, there, "tarcza %d %s: kształt (%d, %d)" % [i, size, x, y])
					assert_eq(there, PortraitSets.inside(set_id, size.x - 1 - x, y, size.x, size.y), "symetria")
			images.append(img)
		for size: Vector2i in [PortraitOrnaments.LARGE, PortraitOrnaments.TILE, PortraitOrnaments.CARD]:
			images.append(PortraitOrnaments.image(PortraitOrnaments.TESTER_FIRST + i, size, PortraitSets.NONE, 0))
		for img in images:
			assert_true(not img.is_invisible(), "%s: niepusty" % id)
			_assert_palette(img, colors, id)
			var hex := img.get_data().hex_encode()
			assert_true(not seen.has(hex), "%s: różne" % id)
			seen[hex] = true
	return true


## Akcenty budynków: ten sam obrys, świecące okna i proporce, zębatka tylko na trzech budynkach; jeden cache na trójkę.
func test_building_accents() -> bool:
	var plain := BuildingTextures.new()
	var tex := plain.styled(Rulers.STRAZNIK)
	assert_true(tex != plain and tex == plain.styled(Rulers.ALCHEMIK), "jeden styl na trzech")
	for kind: int in [K.MANOR, K.KEEP, K.BARRACKS, K.FORGE, K.PALISADE]:
		for level: int in [1, 5, 15, 25]:
			var a := plain.draw_building(kind, level).get_image()
			var b := tex.draw_building(kind, level).get_image()
			assert_eq(a.get_size(), b.get_size(), "rozmiar")
			var gears := 0
			for y in a.get_height():
				for x in a.get_width():
					var was := a.get_pixel(x, y)
					var now := b.get_pixel(x, y)
					assert_eq(was.a, now.a, "rodzaj %d poziom %d: obrys (%d, %d)" % [kind, level, x, y])
					if was != now and now != TesterLooks.GLOW[0]:
						gears += 1
					assert_true(not Palette.BUILDING_FLAGS.has(now) and not Palette.WINDOW_GLOW.has(now), "bez zwykłych świateł")
			assert_true((gears > 0) == TesterLooks.GEAR_KINDS.has(kind), "rodzaj %d: zębatka" % kind)
	var flags := tex.flags(K.MANOR, 15)
	assert_eq(flags.size(), plain.flags(K.MANOR, 15).size(), "te same proporce")
	assert_true(not flags.is_empty(), "Dwór ma proporzec")
	for f: Vector4i in flags:
		assert_eq(BuildingTextures.flag_color(f.w), TesterLooks.GLOW[0], "łopocze na błękitno")
	assert_eq(BuildingTextures.flag_color(2), Palette.BUILDING_FLAGS[2], "zwykły proporzec bez zmian")
	return true
