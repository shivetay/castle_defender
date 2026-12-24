extends TestCase
## Wygląd Mieszka I i Jana III (#1352, ADR 0238): dwa portrety na władcę i wybór między nimi (RulerLook, Skarbiec, pokaz),
## tarcze 18 i 19, ozdoby 5 i 6, wybór do nowego zamku i hasło w Wiki.

const VIEW := Vector2(320, 180)
const MIGRATION := "res://supabase/migrations/20270619100000_polish_rulers.sql"
const PORTRAITS_SQL := "res://supabase/migrations/20270620100000_ruler_portraits.sql"
const EDGE := "res://supabase/functions/showcase/index.ts"
const OURS: Array[String] = [Rulers.MIESZKO, Rulers.JAN]
const SETS: Array[int] = [PortraitSets.MIESZKO_SET, PortraitSets.JAN_SET]
const ORNAMENTS: Array[int] = [PortraitOrnaments.Kind.SWORDS, PortraitOrnaments.Kind.WINGS]


## Stan Skarbca posiadacza portretów `owned` (domyślnie wszystkie), który pokazuje drugie portrety z `shown`.
func _state(shown: Variant = null, owned: Array = [4, 5, 6, 7]) -> TreasuryNet.State:
	var showcase := {"portrait_set": 18}
	if shown != null:
		showcase["ruler_portraits"] = shown
	return TreasuryNet.parse_state({"portrait_sets": [18], "portrait_ornaments": [5], "ruler_portraits": owned,
			"picks": {"portrait_set": 18}, "showcase": showcase})


func _look(ruler: String, s: TreasuryNet.State, online: bool = true) -> RulerLook:
	var look := RulerLook.new()
	look.ruler = ruler
	look.open(s, online)
	return look


## Wszystkie kolory z Palette: stałe-kolory i tablice kolorów.
func _palette() -> Dictionary:
	var out := {}
	var consts := (Palette as Script).get_script_constant_map()
	for v: Variant in consts.values():
		if v is Color:
			out[(v as Color).to_rgba32()] = true
		elif v is Array:
			for c: Variant in v as Array:
				if c is Color:
					out[(c as Color).to_rgba32()] = true
	return out


func _assert_palette(img: Image, colors: Dictionary, what: String) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				assert_true(colors.has(c.to_rgba32()), "%s: kolor z palety (%d, %d)" % [what, x, y])


## Id i nazwy dekoracji jak w katalogu na serwerze, w kolejności władców.
func test_ids_match_server() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	for i in OURS.size():
		var at := Rulers.CASTLE_RULERS.find(OURS[i])
		assert_eq(PortraitSets.VIKING_FIRST + at, SETS[i], "%s: zestaw według kolejności" % OURS[i])
		assert_eq(PortraitOrnaments.RULER[at], ORNAMENTS[i], "%s: ozdoba według kolejności" % OURS[i])
		assert_true(sql.contains("('portrait_set', %d, 'Zestawy portretu', 'Słowianie', '%s'" % [SETS[i],
				PortraitSets.POLISH_NAMES[i]]), "%s: zestaw jak w katalogu" % OURS[i])
		assert_true(sql.contains("('portrait_ornament', %d, 'Ozdoby pod portretem', 'Słowianie', '%s'" % [ORNAMENTS[i],
				PortraitOrnaments.NAMES[ORNAMENTS[i]]]), "%s: ozdoba jak w katalogu" % OURS[i])
	assert_eq(PortraitOrnaments.RULER.size(), Rulers.CASTLE_RULERS.size(), "każdy władca na jeden zamek ma ozdobę")
	var portraits := FileAccess.get_file_as_string(PORTRAITS_SQL)
	for id in OURS:
		for v in PortraitArt.variants(id):
			assert_true(portraits.contains("('ruler_portrait', %d, 'Portrety władców', 'Słowianie', '%s " % [
					Rulers.portrait_item(id, v), Rulers.NAMES[id]]), "%s %d: numer portretu jak w katalogu" % [id, v])
	assert_eq(Rulers.portrait_item(Rulers.DEFAULT, 1), -1, "Kasztelan bez numeru")
	assert_true(FileAccess.get_file_as_string(EDGE).contains(
			"ruler_portrait: new Set([\"action\", \"slot\", \"portrait\"])"), "Edge Function")
	return true


## Dwa portrety na władcę: 22×22, znaki z legendy, kolory z palety, powtarzalne i różne; inni władcy mają jeden.
func test_two_portraits() -> bool:
	var colors := _palette()
	var seen := {}
	for id in OURS:
		assert_eq(PortraitArt.variants(id), 2, "%s: dwa wyglądy" % id)
		var legend := PortraitArt.ruler_legend(id)
		for rows: Array in [PortraitArt.PATTERNS[id], PortraitArt.VARIANT_PATTERNS[id][0]]:
			assert_eq(rows.size(), PortraitArt.SIZE, "%s: wiersze" % id)
			for row: String in rows:
				assert_eq(row.length(), PortraitArt.SIZE, "%s: szerokość" % id)
				for ch in row:
					assert_true(ch == "." or legend.has(ch), "%s: znak %s w legendzie" % [id, ch])
		for v in 2:
			var img := PortraitArt.ruler_image(id, v)
			assert_eq(img.get_data(), PortraitArt.ruler_image(id, v).get_data(), "%s %d powtarzalny" % [id, v])
			_assert_palette(img, colors, "%s %d" % [id, v])
			seen[img.get_data()] = true
			assert_true(PortraitSets.portrait_texture(id, 18, v) == PortraitSets.portrait_texture(id, 18, v), "tekstura z cache")
		assert_true(PortraitSets.portrait_texture(id, 18, 0) != PortraitSets.portrait_texture(id, 18, 1), "osobne tekstury")
		assert_true(PortraitArt.ruler_texture(id, 0) != PortraitArt.ruler_texture(id, 1), "także bez zestawu")
	assert_eq(seen.size(), 4, "cztery różne portrety")
	for id: String in [Rulers.DEFAULT, Rulers.WODZ, Rulers.JARL, "nieznany"]:
		assert_eq(PortraitArt.variants(id), 1, "%s: jeden wygląd" % id)
		assert_true(PortraitArt.ruler_texture(id, 1) == PortraitArt.ruler_texture(id), "%s: wybór nic nie zmienia" % id)
	for bad: int in [-1, 2, 255]:
		assert_true(PortraitArt.ruler_texture(Rulers.JAN, bad) == PortraitArt.ruler_texture(Rulers.JAN),
				"nieznany wygląd %d: pierwszy" % bad)
	return true


## Tarcze: kształt jak inside(), bez wpływu epoki, dwie różne i symetryczne, kolory z palety, obrys na brzegu, ramka
## z trzech tonów, twarz bez zmian.
func test_shields() -> bool:
	var colors := _palette()
	for size: Vector2i in [Vector2i(RulerPanel.CREST_SIZE), Vector2i(TargetPicker.CREST_SIZE), Vector2i(RankingPanel.CREST_SIZE),
			Vector2i(RulerLook.SET_TILE) - Vector2i(6, 6)]:
		var images: Array[PackedByteArray] = []
		for set_id in SETS:
			var img := PortraitSets.shield_image(set_id, size, 0)
			assert_eq(img.get_data(), PortraitSets.shield_image(set_id, size, 5).get_data(), "ta sama w każdej epoce")
			_assert_palette(img, colors, "tarcza %d %s" % [set_id, size])
			for y in size.y:
				for x in size.x:
					var there := PortraitSets.inside(set_id, x, y, size.x, size.y)
					assert_eq(img.get_pixel(x, y).a > 0.0, there, "tarcza %d %s: kształt (%d, %d)" % [set_id, size, x, y])
					assert_eq(there, PortraitSets.inside(set_id, size.x - 1 - x, y, size.x, size.y), "symetria")
					if there and (x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1):
						assert_eq(img.get_pixel(x, y).to_rgba32(), Palette.SHADOW.to_rgba32(), "obrys przy brzegu")
			images.append(img.get_data())
		assert_true(images[0] != images[1], "%s: różne tarcze" % size)
	var c := (PortraitArt.SIZE - 1) / 2.0
	for i in OURS.size():
		for v in 2:
			var plain := PortraitArt.ruler_image(OURS[i], v)
			var img := PortraitSets.portrait_image(OURS[i], SETS[i], v)
			var ring := {}
			for y in PortraitArt.SIZE:
				for x in PortraitArt.SIZE:
					var d := Vector2(x - c, y - c).length()
					if d > c - 1.5 and d <= c - 0.5:
						ring[img.get_pixel(x, y).to_rgba32()] = true
					elif d < 8.0:
						assert_eq(img.get_pixel(x, y), plain.get_pixel(x, y), "twarz bez zmian")
			assert_eq(ring.size(), 3, "%s: trzy tony ramki" % OURS[i])
	return true


## Dekoracje przychodzą tylko z władcą: nie są towarem.
func test_looks_not_for_sale() -> bool:
	for i in OURS.size():
		for pair: Array in [[ShopNet.COSMETIC_SET, SETS[i]], [ShopNet.COSMETIC_ORNAMENT, ORNAMENTS[i]]]:
			assert_true(not ShopNet.cosmetic_into(ShopNet.Offer.new(), {"cosmetic_kind": pair[0], "cosmetic_item": pair[1]}),
					"%s %d odpada" % pair)
	return true


## Portret w pokazie rywala i w stanie Skarbca: brak klucza albo śmieć to pierwszy, plik na telefonie go zachowuje.
func test_parse() -> bool:
	assert_eq([Showcase.parse({"ruler_portraits": [5]}).variant(Rulers.MIESZKO),
			Showcase.parse({"ruler_portraits": [5]}).variant(Rulers.JAN)], [1, 0], "pokaz: osobno na władcę")
	var both := _state([5, 7])
	assert_eq([both.variant(Rulers.MIESZKO), both.variant(Rulers.JAN), both.variant(Rulers.JARL)], [1, 1, 0], "stan")
	var back := TreasuryNet.parse_state(TreasuryNet.to_data(_state([5], [5])))
	assert_eq([back.variant(Rulers.MIESZKO), back.ruler_portraits], [1, [5]], "po pliku")
	for bad: Variant in [null, 5, "5", {}, [], [-1], [256], [5.5], ["5"], [null], [4]]:
		assert_eq(Showcase.parse({"ruler_portraits": bad}).variant(Rulers.MIESZKO), 0, "zła wartość %s" % str(bad))
	assert_eq(TreasuryNet.ruler_portrait_request(Rulers.MIESZKO, 1),
			{"action": "pick", "slot": "ruler_portrait", "portrait": 5}, "żądanie")
	assert_eq(TreasuryNet.ruler_portrait_request(Rulers.JAN, 0),
			{"action": "pick", "slot": "ruler_portrait", "portrait": 6}, "Jan w koronie")
	return true


## Kafelki portretów: tylko gdy gracz ma oba, dotyk wysyła jedno żądanie, błąd cofa podgląd, offline sam podgląd.
func test_pick() -> bool:
	var area := RulerLookPanel.area_rect(VIEW, Hud.CORNER_INSET, VIEW.x - Hud.CORNER_INSET)
	var second := RulerLook.variant_tile_rect(area, 1, 2).get_center()
	for id: String in [Rulers.DEFAULT, Rulers.JARL]:
		var other := _look(id, _state([5, 7]))
		assert_eq([other.variant_tiles(), other.shown_variant()], [0, 0], "%s bez wyboru portretu" % id)
		assert_eq(other.target_at(second, area), RulerLook.Target.NONE, "%s: puste miejsce" % id)
		assert_eq(other.tap(RulerLook.Target.VARIANT + 1), {}, "%s: bez żądania" % id)
	for id in OURS:
		var first := Rulers.portrait_item(id, 0)
		var look := _look(id, _state([first + 1], [first + 1]))
		assert_eq([look.variant_tiles(), look.shown_variant()], [0, 1], "%s: tylko drugi portret, bez wyboru" % id)
		assert_eq(look.tap(RulerLook.Target.VARIANT), {}, "%s: nieposiadanego nie wybierze" % id)
		look = _look(id, _state(null, [first]))
		assert_eq([look.variant_tiles(), look.shown_variant()], [0, 0], "%s: tylko pierwszy" % id)
		look = _look(id, _state())
		assert_eq([look.variant_tiles(), look.focus_variant], [2, 0], "%s: oba, pierwszy zaznaczony" % id)
		assert_eq(look.target_at(second, area), RulerLook.Target.VARIANT + 1, "dotyk drugiego")
		assert_eq(look.tap(RulerLook.Target.VARIANT), {}, "ten sam: bez żądania")
		assert_eq(look.tap(RulerLook.Target.VARIANT + 1), TreasuryNet.ruler_portrait_request(id, 1), "drugi: jedno żądanie")
		assert_true(look.busy and look.focus_variant == 1, "czeka na serwer")
		assert_eq(look.tap(RulerLook.Target.VARIANT), {}, "w trakcie bez drugiego żądania")
		look.set_state(null, "reward_not_owned")
		assert_eq([look.busy, look.focus_variant], [false, 0], "błąd cofa podgląd")
		look.set_state(_state([first + 1]), "")
		assert_eq([look.shown_variant(), look.focus_variant], [1, 1], "wybór z serwera")
		assert_eq(look.tap(RulerLook.Target.VARIANT), TreasuryNet.ruler_portrait_request(id, 0), "powrót do pierwszego")
		assert_eq(look.tap(RulerLook.Target.VARIANT + 2), {}, "poza kafelkami nic")
		look = _look(id, _state(), false)
		assert_eq(look.tap(RulerLook.Target.VARIANT + 1), {}, "offline bez żądania")
		assert_eq(look.focus_variant, 1, "offline sam podgląd")
		assert_eq(_look(id, null).variant_tiles(), 0, "bez stanu bez kafelków")
	return true


## Kafelki portretów leżą pod ozdobą podglądu, w lewej kolumnie, na każdym ekranie z wyborem wyglądu.
func test_layout() -> bool:
	for area: Rect2 in [RulerLookPanel.area_rect(VIEW, Hud.CORNER_INSET, VIEW.x - Hud.CORNER_INSET),
			OnboardingPanel.look_area(VIEW), NewSeasonPanel.look_area(VIEW)]:
		var ornament := PortraitOrnaments.rect_under(RulerLook.ruler_crest_rect(area), PortraitOrnaments.LARGE,
				PortraitOrnaments.LARGE_DROP)
		var tiles: Array[Rect2] = [RulerLook.variant_tile_rect(area, 0, 2), RulerLook.variant_tile_rect(area, 1, 2)]
		for r in tiles:
			assert_eq(r.position, r.position.floor(), "całe piksele")
			assert_true(area.encloses(r) and r.end.x <= RulerLook.column_x(area), "w lewej kolumnie")
			assert_true(not r.intersects(ornament), "pod ozdobą")
			assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku")
		assert_true(not tiles[0].intersects(tiles[1]), "osobno")
	return true


## Wybór do nowego zamku: obaj w rzędzie z portretem i perkiem, a rząd ze wszystkimi władcami mieści się w panelu.
func test_new_castle_row() -> bool:
	var s := RulerNet.parse_state({"now": 1_800_000_000, "vikings": Rulers.CASTLE_RULERS, "castle": null, "new_castle": true})
	var choices := s.new_castle_choices()
	assert_eq(choices.slice(-2), OURS, "obaj na końcu rzędu")
	var box := NewSeasonPanel.box_rect(VIEW).grow(-PixelUi.PANEL_BORDER)
	for r in NewSeasonPanel.pick_rects(VIEW, choices.size()):
		assert_true(box.encloses(r), "portret w panelu")
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id in OURS:
			for text: String in [Rulers.ruler_name(id), Rulers.perk_text(id), SeasonRulerPanel.choose_hint(id)]:
				assert_true(not text.is_empty() and PixelFont.text_width(text) <= NewSeasonPanel.text_width(), "%s: „%s”" % [locale, text])
	Lang.locale = was
	return true


## Wiki: hasło tylko dla posiadacza, tylko z jego władcami; samo nie dodaje hasła o wikingach.
func test_wiki_only_for_owner() -> bool:
	var section: int = WikiText.Section.CLASSES
	var base := WikiText.entries(section).size()
	var entries := WikiText.entries(section, [Rulers.JAN] as Array[String])
	assert_eq(entries.size(), base + 1, "posiadacz ma jedno hasło więcej")
	assert_eq(entries[base].title, "Mieszko I i Jan III", "hasło")
	var text := "\n".join(entries[base].body)
	assert_true(text.contains("Jan III: ") and not text.contains("Mieszko I: "), "tylko posiadani")
	assert_eq(WikiText.entries(section, [Rulers.JARL, Rulers.JAN] as Array[String]).size(), base + 2, "z Jarlem dwa hasła")
	for e in WikiText.entries(section, [Rulers.JARL] as Array[String]):
		assert_true(not (e.title + "\n".join(e.body)).contains("Mieszko"), "%s: bez wzmianki dla innych" % e.title)
	return true
