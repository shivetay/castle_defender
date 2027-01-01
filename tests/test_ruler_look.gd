extends TestCase
## Wygląd władcy (#60, ADR 0158): ozdoba pod portretem w pokazie i stanie Skarbca, żądania wyboru, rysunek ozdób
## (PortraitOrnaments), wybór zestawu i ozdoby (RulerLook) na ekranie „Wygląd władcy”, w onboardingu i na ekranie
## „Nowy sezon”, ozdoba w okienku władcy i na karcie celu oraz układ w 320×180.

const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(400, 180)]
const VIEW := Vector2(320, 180)


static func _rgba(colors: Array) -> Array[int]:
	var out: Array[int] = []
	for col: Color in colors:
		out.append(col.to_rgba32())
	return out


## Stan Skarbca: zestawy Drewnianej, Żelaznej i zestaw, którego klient nie zna (200); ozdoby flagi i nieznana
## (9); na pokazie najwyższy zestaw ligowy i flagi.
func _response() -> Dictionary:
	return {
		"crests": [], "badges": [], "title": null, "legacy": [],
		"portrait_sets": [2, 0, 200],
		"portrait_ornaments": [9, 1],
		"picks": {"title_hidden": false, "portrait_hidden": false, "portrait_ornament": 1},
		"legacy_picks": {},
		"showcase": {"portrait_set": 2, "portrait_ornament": 1},
	}


func _state(changes: Dictionary = {}) -> TreasuryNet.State:
	var r := _response()
	r.merge(changes, true)
	return TreasuryNet.parse_state(r)


func _en() -> void:
	Lang.load_translations()
	Lang.locale = "en"


func _pl() -> void:
	Lang.locale = "pl"


# --- Dane i żądania ----------------------------------------------------------------------------

func test_showcase_parse() -> bool:
	assert_eq(Showcase.parse({"portrait_ornament": 2}).portrait_ornament, 2, "ozdoba z pokazu")
	assert_eq(Showcase.parse({"portrait_ornament": 255}).portrait_ornament, 255, "id sklepu w zakresie serwera")
	assert_eq(Showcase.parse({}).portrait_ornament, -1, "brak klucza: bez ozdoby")
	for bad: Variant in [-1, 256, 1.5, "1", null, true]:
		assert_eq(Showcase.parse({"portrait_ornament": bad}).portrait_ornament, -1, "zła wartość %s: bez ozdoby" % str(bad))
	return true


func test_state_parse_and_round_trip() -> bool:
	var s := _state()
	assert_eq(s.portrait_ornaments, [1, 9] as Array[int], "ozdoby rosnąco")
	assert_eq(s.ornament_pick, 1, "wybrana ozdoba")
	var p := _state({"portrait_ornaments": [2, 2, -1, 256, "x", 0.5, 0], "picks": {"portrait_ornament": 300}})
	assert_eq(p.portrait_ornaments, [0, 2] as Array[int], "złe id i powtórki odpadają")
	assert_eq(p.ornament_pick, -1, "wybór poza zakresem: bez ozdoby")
	var round := TreasuryNet.parse_state(TreasuryNet.to_data(s))
	assert_eq(TreasuryNet.to_data(round), TreasuryNet.to_data(s), "to_data i parse_state w obie strony")
	assert_eq([round.portrait_ornaments, round.ornament_pick], [s.portrait_ornaments, 1], "ozdoby i wybór po pliku")
	var r := _response()
	r.erase("portrait_ornaments")
	r["picks"] = {}
	var old := TreasuryNet.parse_state(r)
	assert_true(old.portrait_ornaments.is_empty() and old.ornament_pick == -1, "stara odpowiedź bez pól ozdób")
	return true


## Na pokazie jak w `private.player_showcase`: wybrana, gdy jest w kolekcji; ozdoba nie ma domyślnej.
func test_shown_ornament() -> bool:
	var s := _state()
	assert_eq(s.shown_ornament(), 1, "wybrana posiadana")
	s.ornament_pick = 0
	assert_eq(s.shown_ornament(), -1, "wybór spoza kolekcji: bez ozdoby")
	s.ornament_pick = -1
	assert_eq(s.shown_ornament(), -1, "bez wyboru: bez ozdoby, nie pierwsza z kolekcji")
	return true


func test_has_look() -> bool:
	assert_true(_state().has_look(), "zestaw i ozdoba")
	assert_true(not _state({"portrait_sets": [200], "portrait_ornaments": [200]}).has_look(), "tylko nieznane id: nic")
	assert_true(_state({"portrait_sets": [6], "portrait_ornaments": []}).has_look(), "sam zestaw ze sklepu")
	assert_true(_state({"portrait_sets": [], "portrait_ornaments": [2]}).has_look(), "sama ozdoba")
	assert_true(_state({"portrait_sets": [5], "portrait_ornaments": []}).has_look(), "sam zestaw")
	var flag_only := _state({"portrait_sets": [], "portrait_ornaments": [], "castle_flags": [3]})
	assert_eq(flag_only.castle_flags, [3] as Array[int], "flaga w kolekcji")
	assert_true(not flag_only.has_look(), "sama flaga: krok wyglądu byłby pusty")
	assert_true(not TreasuryNet.State.new().has_look(), "pusta kolekcja")
	return true


## Treść żądań jak w Edge Function `showcase` (#1074): ozdoba albo `hidden`, nigdy bez obu.
func test_requests() -> bool:
	assert_eq(TreasuryNet.ornament_request(2), {"action": "pick", "slot": "ornament", "ornament": 2}, "ozdoba")
	assert_eq(TreasuryNet.ornament_request(-1), {"action": "pick", "slot": "ornament", "hidden": true}, "bez ozdoby")
	return true


# --- Rysunek ozdób -----------------------------------------------------------------------------

## Ozdoba: powtarzalna, kolory tylko z palety, obrys SHADOW przy brzegu, rodzaje różne; nieznane id puste.
func test_ornament_images() -> bool:
	var sizes: Array[Vector2i] = [PortraitOrnaments.LARGE, PortraitOrnaments.TILE, PortraitOrnaments.CARD]
	for size in sizes:
		var datas: Array[PackedByteArray] = []
		for id in PortraitOrnaments.COUNT:
			for set_id: int in [-1, 0, 5]:
				for age in Ages.COUNT:
					var img := PortraitOrnaments.image(id, size, set_id, age)
					assert_eq(img.get_size(), size, "rozmiar")
					assert_eq(img.get_data(), PortraitOrnaments.image(id, size, set_id, age).get_data(),
							"ozdoba %d powtarzalna" % id)
					var cloth := PortraitOrnaments.cloth(set_id, age)
					var allowed := _rgba([Palette.SHADOW, Palette.GOLD[0], Palette.GOLD[1], Palette.WOOD[0], Palette.WOOD[1],
							Palette.WOOD[2], Palette.WOOD[3], Palette.THATCH[0], Palette.THATCH[1], Palette.THATCH[2],
							cloth[0], cloth[1], Palette.INK, Palette.STONE[2]] + Palette.GREY_STONE
							+ (Palette.DECO.values() if PortraitOrnaments.is_paid(id) else [])
							+ (TesterLooks.GLOW + [Palette.VALID, Palette.FIRE[4], Palette.GENERAL_METAL[2]] if id >= PortraitOrnaments.TESTER_FIRST else [])
							+ (JapanLooks.FIELDS[0] + JapanLooks.FIELDS[1] if id >= PortraitOrnaments.JAPAN_FIRST else []))
					var opaque := 0
					for y in size.y:
						for x in size.x:
							var col := img.get_pixel(x, y)
							if col.a == 0.0:
								continue
							opaque += 1
							assert_true(allowed.has(col.to_rgba32()), "ozdoba %d: kolor z palety (%d, %d)" % [id, x, y])
							if x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1:
								assert_eq(col.to_rgba32(), Palette.SHADOW.to_rgba32(), "ozdoba %d: przy brzegu obrys" % id)
					assert_true(opaque > size.x, "ozdoba %d widoczna" % id)
			datas.append(PortraitOrnaments.image(id, size, 3, 1).get_data())
		assert_true(datas[0] != datas[1] and datas[1] != datas[2] and datas[0] != datas[2], "rodzaje różne")
	var flag_a := PortraitOrnaments.image(PortraitOrnaments.Kind.FLAGS, PortraitOrnaments.TILE, 1, 1).get_data()
	var flag_b := PortraitOrnaments.image(PortraitOrnaments.Kind.FLAGS, PortraitOrnaments.TILE, 4, 1).get_data()
	assert_true(flag_a != flag_b, "płat flag w kolorze ligi zestawu")
	for bad: int in [-1, PortraitOrnaments.COUNT, 200]:
		var img := PortraitOrnaments.image(bad, PortraitOrnaments.TILE, 0, 0)
		assert_true(img.is_invisible(), "nieznane id %d: nic" % bad)
	assert_true(PortraitOrnaments.texture(0, PortraitOrnaments.TILE, 2, 1)
			== PortraitOrnaments.texture(0, PortraitOrnaments.TILE, 4, 3), "rogi bez płatu: jedna tekstura z cache")
	return true


## Ozdoba pod tarczą: wyśrodkowana, dolne końce LARGE_DROP/CARD_DROP px pod tarczą; na karcie celu w ramce i nad
## nazwą zamku.
func test_ornament_placement() -> bool:
	var box := RulerPanel.box_rect(VIEW, 1, 0, false, true)
	var crest := RulerPanel.crest_rect(box)
	var r := PortraitOrnaments.rect_under(crest, PortraitOrnaments.LARGE, PortraitOrnaments.LARGE_DROP)
	assert_eq(r.end.y, crest.end.y + PortraitOrnaments.LARGE_DROP, "okienko władcy: dolne końce pod tarczą")
	assert_eq(r.get_center().x, crest.get_center().x, "okienko władcy: na środku tarczy")
	assert_true(r.position.y > crest.position.y, "górne końce przy dolnej części tarczy")
	assert_true(r.size.x > crest.size.x, "górne końce wystają po bokach tarczy")
	for card: Rect2 in TargetPicker.card_rects(Hud.CORNER_INSET, VIEW.x - Hud.CORNER_INSET):
		var c := TargetPicker.crest_rect(card)
		var o := PortraitOrnaments.rect_under(c, PortraitOrnaments.CARD, PortraitOrnaments.CARD_DROP)
		assert_true(card.grow(-PixelUi.PANEL_BORDER).encloses(o), "karta celu: ozdoba w ramce karty")
		assert_true(o.end.y < card.position.y + TargetPicker.CASTLE_Y + PixelFont.CAP_TOP,
				"karta celu: ozdoba nad nazwą zamku")
		assert_true(o.size.x > c.size.x, "karta celu: końce wystają po bokach tarczy")
	return true


# --- Okienko władcy ----------------------------------------------------------------------------

func test_ruler_panel_ornament() -> bool:
	for view in VIEWS:
		for head: int in [1, 2, 3]:
			for perk: int in [0, 2]:
				for action: bool in [false, true]:
					var box := RulerPanel.box_rect(view, head, perk, action, true)
					var plain := RulerPanel.box_rect(view, head, perk, action)
					assert_eq(box.size.y, plain.size.y + RulerPanel.ORNAMENT_SPACE, "miejsce na ozdobę")
					assert_true(Hud.backdrop_rect(view).encloses(box), "okienko z ozdobą nad dolnym paskiem")
					assert_true(PixelUi.ribbon_rect(box, "Kasztelan", true).position.y >= 0, "wstęga w ekranie")
					var orn := PortraitOrnaments.rect_under(RulerPanel.crest_rect(box), PortraitOrnaments.LARGE,
							PortraitOrnaments.LARGE_DROP)
					assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(orn), "ozdoba w okienku")
					assert_true(RulerPanel.text_top(box, true) + PixelFont.CAP_TOP > orn.end.y, "linie pod ozdobą")
					var last: float = RulerPanel.text_top(box, true) + head * RulerPanel.LINE_H
					if perk > 0:
						last = RulerPanel.perk_top(box, head, true) + perk * RulerPanel.LINE_H
					if action:
						assert_true(last <= RulerPanel.action_rect(box).position.y, "linie nad przyciskiem")
					assert_true(last <= box.end.y - PixelUi.PANEL_BORDER - 2, "linie nad dolną ramką")
					for b: Rect2 in [RulerPanel.mail_rect(box), RulerPanel.close_rect(box), RulerPanel.treasury_rect(box)]:
						assert_true(not b.intersects(orn), "przyciski obok ozdoby")
	var panel := RulerPanel.new()
	var looks := [0]
	panel.look_pressed.connect(func() -> void: looks[0] += 1)
	panel.portrait_ornament = 0
	panel.open(Rulers.DEFAULT, "Gracz", Research.new(), 1)
	assert_true(panel.has_ornament(), "znana ozdoba")
	var crest := RulerPanel.crest_rect(panel.box_for(VIEW))
	assert_true(crest.size.x >= 12 and crest.size.y >= 12, "duży portret to cel dotyku")
	assert_eq(panel.target_at(crest.get_center(), VIEW), RulerPanel.Target.LOOK, "dotknięcie dużego portretu")
	panel.activate(RulerPanel.Target.LOOK)
	assert_true(looks[0] == 1 and not panel.visible, "otwiera ekran „Wygląd władcy”")
	panel.portrait_ornament = PortraitOrnaments.COUNT
	assert_true(not panel.has_ornament(), "nieznana ozdoba: bez miejsca")
	panel.free()
	return true


# --- Wybór (RulerLook) -------------------------------------------------------------------------

func test_items_and_tap() -> bool:
	var look := RulerLook.new()
	look.open(_state(), true)
	assert_eq(look.set_items(), [-1, 0, 2] as Array[int], "bez zestawu i ligowe, bez nieznanego zestawu")
	assert_eq(look.ornament_items(), [-1, 1, 9] as Array[int], "bez ozdoby i znane ozdoby")
	assert_eq([look.focus_set, look.focus_ornament], [2, 1], "podgląd jak na serwerze")
	assert_eq(look.detail_lines(), PackedStringArray([RulerLook.SET_NAME % "Żelaznej", "Skrzyżowane flagi"]), "opis")
	assert_eq(look.tap(RulerLook.Target.SET + 2), {}, "ten sam zestaw: bez żądania")
	assert_eq(look.tap(RulerLook.Target.SET + 1), TreasuryNet.portrait_request(0), "zestaw: jedno żądanie")
	assert_true(look.busy, "czeka na serwer")
	assert_eq(look.tap(RulerLook.Target.ORNAMENT), {}, "w trakcie bez drugiego żądania")
	assert_eq(look.focus_ornament, 1, "w trakcie podgląd bez zmian")
	look.set_state(null, SupabaseClient.NETWORK_ERROR)
	assert_true(not look.busy and not look.online, "błąd gońca: offline")
	assert_eq(look.focus_set, 2, "podgląd wraca do serwera")
	assert_eq(look.status_line(), TreasuryPanel.ERROR_TEXTS[SupabaseClient.NETWORK_ERROR], "komunikat błędu")
	assert_eq(look.tap(RulerLook.Target.ORNAMENT), {}, "offline bez żądania")
	assert_eq(look.focus_ornament, -1, "offline sam podgląd")
	assert_eq(look.status_line(), TreasuryPanel.OFFLINE_TEXT, "offline: zmiana wymaga gońca")
	look.set_state(_state({"picks": {"portrait_hidden": true, "portrait_ornament": 1}}), "")
	assert_true(look.online and look.status_line().is_empty(), "nowy stan: online")
	assert_eq([look.focus_set, look.focus_ornament], [-1, 1], "wygląd bez zestawu z serwera")
	assert_eq(look.tap(RulerLook.Target.ORNAMENT), TreasuryNet.ornament_request(-1), "bez ozdoby")
	look.set_state(null, "")
	assert_true(look.busy, "pusty błąd bez stanu nic nie zmienia")
	look.set_state(null, "reward_not_owned")
	assert_eq(look.notice, TreasuryPanel.ERROR_TEXTS["reward_not_owned"], "nagroda spoza kolekcji")
	assert_eq(look.tap(RulerLook.Target.SET + 9), {}, "poza kafelkami nic")
	var empty := RulerLook.new()
	empty.open(_state({"portrait_sets": [200], "portrait_ornaments": []}), true)
	assert_true(not empty.has_items() and empty.set_items().is_empty() and empty.ornament_items().is_empty(),
			"bez kolekcji bez kafelków")
	empty.open(null, false)
	assert_true(not empty.has_items(), "bez stanu nic")
	return true


## Układ: treść w panelu i w ekranie, kafelki (rząd SET_ROW zestawów i ORNAMENT_ROW ozdób) w treści, bez nakładania,
## cele ≥ 12×12, podglądy z ozdobami w treści, napisy PL i EN mieszczą się.
func test_layout() -> bool:
	var areas: Array[Rect2] = []
	for view in VIEWS:
		var left := float(Hud.CORNER_INSET)
		var right := view.x - Hud.CORNER_INSET
		var area := RulerLookPanel.area_rect(view, left, right)
		var inner := RulerLookPanel.panel_rect(view, left, right).grow(-PixelUi.PANEL_BORDER - RulerLookPanel.INSET)
		assert_true(inner.encloses(area), "treść w panelu")
		var ribbon := PixelUi.ribbon_rect(RulerLookPanel.panel_rect(view, left, right), RulerLookPanel.TITLE)
		assert_true(area.position.y >= ribbon.end.y, "treść pod wstęgą")
		assert_true(not area.intersects(RulerLookPanel.close_rect(view, right)), "Wróć pod treścią")
		areas.append(area)
	areas.append(OnboardingPanel.look_area(VIEW))
	areas.append(NewSeasonPanel.look_area(VIEW))
	for area in areas:
		assert_eq(area.position, area.position.floor(), "całe piksele")
		assert_eq(area.size, RulerLook.AREA, "rozmiar treści")
		var crest := RulerLook.ruler_crest_rect(area)
		assert_true(area.encloses(PortraitOrnaments.rect_under(crest, PortraitOrnaments.LARGE, PortraitOrnaments.LARGE_DROP)),
				"podgląd okienka władcy z ozdobą w treści")
		var card := RulerLook.card_crest_rect(area)
		var card_orn := PortraitOrnaments.rect_under(card, PortraitOrnaments.CARD, PortraitOrnaments.CARD_DROP)
		assert_true(area.encloses(card) and area.encloses(card_orn), "podgląd karty celu z ozdobą w treści")
		var tiles: Array[Rect2] = []
		for i in RulerLook.SET_ROW:
			tiles.append(RulerLook.set_tile_rect(area, i))
		for i in RulerLook.ORNAMENT_ROW:
			var r := RulerLook.ornament_tile_rect(area, i)
			assert_true(Vector2(PortraitOrnaments.TILE) <= r.grow(-PixelUi.PANEL_BORDER).size, "ozdoba w kafelku")
			tiles.append(r)
		for a in tiles.size():
			var t := tiles[a]
			assert_true(area.encloses(t), "kafelek %d w treści" % a)
			assert_true(t.size.x >= 12 and t.size.y >= 12, "kafelek %d ≥ 12×12" % a)
			assert_true(t.position.x >= RulerLook.column_x(area), "kafelek %d obok podglądu" % a)
			assert_true(not t.intersects(card_orn) and not t.intersects(card), "kafelek %d nad podglądem karty" % a)
			for b in range(a + 1, tiles.size()):
				assert_true(not t.intersects(tiles[b]), "kafelki %d i %d osobno" % [a, b])
		var detail := RulerLook.detail_rect(area)
		assert_true(area.encloses(detail) and not detail.intersects(card_orn), "opis obok podglądu karty")
		assert_true(detail.size.y >= 3 * PixelFont.LINE, "trzy linie opisu")
		for locale: String in ["pl", "en"]:
			if locale == "en":
				_en()
			for id in range(-1, PortraitSets.TOTAL):
				var lines := PixelFont.wrap(RulerLook.set_title(id), int(detail.size.x))
				assert_true(lines.size() <= RulerLook.DETAIL_LINES[0] and not lines[lines.size() - 1].ends_with("..."),
						"%s: „%s” mieści się" % [locale, RulerLook.set_title(id)])

			for id in range(-1, PortraitOrnaments.COUNT):
				assert_true(PixelFont.text_width(RulerLook.ornament_title(id)) <= detail.size.x,
						"%s: „%s” mieści się" % [locale, RulerLook.ornament_title(id)])
			var statuses: Array[String] = [Lang.t(TreasuryPanel.OFFLINE_TEXT), Lang.t(TreasuryPanel.ERROR_TEXT)]
			for v: Variant in TreasuryPanel.ERROR_TEXTS.values():
				statuses.append(Lang.t(str(v)))
			for line in statuses:
				assert_true(PixelFont.wrap(line, int(detail.size.x)).size() <= 2, "%s: „%s” w dwóch liniach" % [locale, line])
			var column := RulerLook.column_rect(area)
			var lines := 0
			for line in RulerLook.EMPTY_LINES:
				lines += PixelFont.wrap(Lang.t(line), int(column.size.x)).size()
			assert_true(lines * PixelFont.LINE + RulerLook.EMPTY_LINES.size() * 2 <= column.size.y, "%s: wyjaśnienie" % locale)
			for label: String in [RulerLook.SET_LABEL, RulerLook.ORNAMENT_LABEL]:
				assert_true(PixelFont.text_width(Lang.t(label)) <= column.size.x, "%s: etykieta" % locale)
			assert_true(PixelFont.text_width(Lang.t(RulerLook.NO_ORNAMENT_TILE)) <= RulerLook.ORNAMENT_TILE.x - 6,
					"%s: bez ozdoby na kafelku" % locale)
			assert_true(PixelFont.text_width(Lang.t(RulerLookPanel.TITLE)) + 12 <= RulerLook.AREA.x, "%s: tytuł" % locale)
			_pl()
	return true


## Zestawy ze sklepu (#1069): w kafelkach i opisie z nazwą z katalogu; gdy zestawów jest więcej niż mieści rząd,
## strony po SET_ROW - 1 i strzałka na ostatnim miejscu, która przełącza stronę bez żądania.
func test_set_pages() -> bool:
	var look := RulerLook.new()
	look.open(_state({"portrait_sets": [0, 6, 11]}), true)
	assert_eq(look.set_items(), [-1, 0, 6, 11] as Array[int], "zestawy ze sklepu w kafelkach")
	assert_eq(look.set_pages(), 1, "mieści się w rzędzie")
	assert_eq(RulerLook.set_title(6), "Jaskółczy ogon, czerwień", "nazwa z katalogu")
	assert_eq(look.tap(RulerLook.Target.SET + 3), TreasuryNet.portrait_request(11), "wybór zestawu ze sklepu")
	var all: Array[int] = []
	for id in PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT:
		all.append(id)
	var many := RulerLook.new()
	many.open(_state({"portrait_sets": all, "picks": {"portrait_set": 15}}), true)
	var per := RulerLook.SET_ROW - 1
	assert_eq(many.set_items().size(), 1 + all.size(), "wszystkie zestawy")
	assert_eq(many.set_pages(), ceili((1.0 + all.size()) / per), "strony")
	assert_eq(many.focus_set, 15, "wybrany zestaw")
	assert_true(many.page_sets().has(15), "strona z wybranym zestawem")
	var area := Rect2(Vector2(10, 20), RulerLook.AREA)
	assert_eq(many.target_at(RulerLook.set_tile_rect(area, RulerLook.SET_ROW - 1).get_center(), area),
			RulerLook.Target.MORE, "strzałka na ostatnim miejscu")
	var seen: Array[int] = []
	for p in many.set_pages():
		many.set_page = p
		assert_true(many.page_sets().size() <= per, "strona %d mieści się przed strzałką" % p)
		seen.append_array(many.page_sets())
	assert_eq(seen, many.set_items(), "każdy zestaw na jednej stronie")
	many.set_page = many.set_pages() - 1
	assert_eq(many.tap(RulerLook.Target.MORE), {}, "strzałka bez żądania")
	assert_eq(many.set_page, 0, "po ostatniej pierwsza")
	assert_eq(many.tap(RulerLook.Target.SET + 2), TreasuryNet.portrait_request(1), "kafelek ze strony")
	assert_eq(many.tap(RulerLook.Target.MORE), {}, "w trakcie wyboru strona też się zmienia")
	assert_eq(many.set_page, 1, "druga strona")
	return true


# --- Ekrany ------------------------------------------------------------------------------------


func test_panel() -> bool:
	var p := RulerLookPanel.new()
	var picks: Array = []
	var closed := [0]
	p.pick_requested.connect(func(body: Dictionary) -> void: picks.append(body))
	p.closed.connect(func() -> void: closed[0] += 1)
	p.open(_state(), true, Rulers.DEFAULT)
	var area := RulerLookPanel.area_rect(VIEW, p.content_left, p.content_right)
	var tile := RulerLook.ornament_tile_rect(area, 0)
	assert_eq(p.target_at(tile.get_center(), VIEW), RulerLook.Target.ORNAMENT, "dotyk kafelka ozdoby")
	assert_eq(p.target_at(RulerLookPanel.close_rect(VIEW, p.content_right).get_center(), VIEW), RulerLookPanel.Target.CLOSE,
			"Wróć")
	p.activate(RulerLook.Target.ORNAMENT)
	assert_eq(picks, [TreasuryNet.ornament_request(-1)], "wybór wysłany")
	p.set_state(_state({"picks": {"portrait_ornament": -1}}), "")
	assert_true(not p.look.busy and p.look.focus_ornament == -1, "odpowiedź serwera")
	p.activate(RulerLookPanel.Target.CLOSE)
	assert_true(closed[0] == 1 and not p.visible, "zamknięty")
	p.open(null, false, Rulers.DEFAULT)
	assert_eq(p.target_at(tile.get_center(), VIEW), RulerLook.Target.NONE, "bez stanu bez kafelków")
	p.free()
	return true


func test_onboarding_look_step() -> bool:
	var S := OnboardingPanel.Screen
	var T := OnboardingPanel.Target
	var p := OnboardingPanel.new()
	var picks: Array = []
	p.look_pick_requested.connect(func(body: Dictionary) -> void: picks.append(body))
	p.open()
	p.select_slot(0)
	assert_true(p.choose() and p.screen == S.NAMES, "bez kolekcji od razu nazwy")
	p.open()
	p.look.open(_state(), true)
	p.select_slot(0)
	assert_true(p.choose() and p.screen == S.LOOK, "z kolekcją krok „Wygląd”")
	assert_eq(p.look.ruler, Rulers.DEFAULT, "podgląd z wybranym władcą")
	var tile := RulerLook.set_tile_rect(OnboardingPanel.look_area(VIEW), 0)
	assert_eq(p.target_for(tile.get_center(), VIEW), T.LOOK + RulerLook.Target.SET, "dotyk kafelka")
	p.activate(T.LOOK + RulerLook.Target.SET)
	assert_eq(picks, [TreasuryNet.portrait_request(-1)], "wybór wysłany")
	assert_eq(p.target_for(OnboardingPanel.next_rect(VIEW).get_center(), VIEW), T.NEXT, "Dalej")
	p.activate(T.NEXT)
	assert_eq(p.screen, S.NAMES, "Dalej do nazw")
	var box := OnboardingPanel.look_box_rect(VIEW)
	var next := OnboardingPanel.next_rect(VIEW)
	assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(OnboardingPanel.look_area(VIEW)), "treść w okienku")
	assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(next), "Dalej w okienku")
	assert_true(not next.intersects(OnboardingPanel.look_area(VIEW)), "Dalej pod treścią")
	assert_true(next.size.x >= 12 and next.size.y >= 12 and next.end.y <= VIEW.y - 16, "Dalej ≥ 12×12, z dala od krawędzi")
	assert_true(box.position.y - PixelUi.RIBBON_RISE >= 0 and box.end.y <= VIEW.y, "okienko w ekranie")
	p.free()
	return true


func test_new_season_look_page() -> bool:
	var P := NewSeasonPanel.Page
	var p := NewSeasonPanel.new()
	var accepted := [0]
	p.accepted.connect(func() -> void: accepted[0] += 1)
	p.open(2, null)
	assert_eq(p.start_label(), SeasonText.NEW_SEASON_START, "bez kolekcji od razu Zaczynam")
	p.look.open(_state(), true)
	assert_eq(p.start_label(), NewSeasonPanel.NEXT, "z kolekcją Dalej")
	p._start()
	assert_true(p.page == P.LOOK and accepted[0] == 0, "strona „Wygląd”")
	assert_eq(p.look.ruler, Rulers.DEFAULT, "bez wyboru władcy Kasztelan")
	assert_eq(p.start_label(), SeasonText.NEW_SEASON_START, "na wyglądzie Zaczynam")
	p._start()
	assert_true(accepted[0] == 1 and not p.visible, "Zaczynam zaczyna sezon")
	p.open(3, null)
	p.page = P.CHOOSE
	p.selected = Rulers.SEASONAL[0]
	assert_eq(p.start_label(), NewSeasonPanel.NEXT, "po władcy jeszcze wygląd")
	p.choose_done("")
	assert_true(p.page == P.LOOK and p.look.ruler == Rulers.SEASONAL[0], "po wyborze władcy wygląd z nowym władcą")
	var area := NewSeasonPanel.look_area(VIEW)
	var box := NewSeasonPanel.box_rect(VIEW)
	assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(area), "treść w panelu")
	assert_true(area.end.y <= NewSeasonPanel.start_rect(VIEW).position.y, "nad Zaczynam")
	p.free()
	return true
