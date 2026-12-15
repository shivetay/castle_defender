extends TestCase
## Dar władcy (#49, ADR 0119): nagroda za codzienne logowanie przez 7 dni z kołem jarmarcznym. Dobę, serię i losowanie
## liczy serwer (`*_login_reward.sql`, Edge Function `login_reward`); telefon czyta odpowiedź z granicami z migracji,
## animuje koło do pola z serwera i pokazuje okno raz na dobę.

const MIGRATION := "res://supabase/migrations/20261226100000_login_reward.sql"
const PGTAP := "res://supabase/tests/database/login_reward_test.sql"
const EDGE := "res://supabase/functions/login_reward/index.ts"
const VIEW := Vector2(320, 180)


static func _status_data(claimed: bool = false) -> Dictionary:
	return {
		"day": 2, "claimed": claimed, "broken": false, "day_key": "2026-12-08", "next_in_s": 3600,
		"fields": [
			{"name": "", "wood": 300},
			{"stone": 300},
			{"gold": 15},
			{"build": 10},
		],
		"slot": 3 if claimed else null,
		"reward": [0, 0, 0, 0] if claimed else null,
		"goods": {} if claimed else null,
		"build_minutes": 0,
		"build_percent": 10 if claimed else 0,
	}


# --- Odpowiedzi serwera -----------------------------------------------------------------------------

func test_parse_status_reads_wheel() -> bool:
	var s := LoginRewardNet.parse_status(_status_data(), 1000)
	assert_true(s != null, "stan czytelny")
	assert_eq(s.day, 2, "dzień serii")
	assert_true(s.can_claim() and s.is_wheel(), "koło do zakręcenia")
	assert_eq(s.fields.size(), 4, "pola koła")
	assert_eq(s.fields[0].amounts, [300, 0, 0, 0] as Array[int], "drewno w polu")
	assert_eq(s.fields[3].build, 10, "przyspieszenie w polu")
	assert_eq(s.day_key, "2026-12-08", "doba serwera")
	assert_eq(s.next_ms(1000), 3600 * 1000, "do następnej doby")
	assert_eq(s.next_ms(1000 + 5000), 3600 * 1000 - 5000, "odliczanie od chwili odpowiedzi")
	return true


func test_parse_status_claimed_today() -> bool:
	var s := LoginRewardNet.parse_status(_status_data(true), 0)
	assert_true(s != null and not s.can_claim(), "odebrany dziś")
	assert_eq(s.result.slot, 3, "pole wyniku")
	assert_eq(s.result.build_percent, 10, "procent z pola koła")
	assert_true(s.result.build_pending, "bez budowy przyspieszenie czeka")
	assert_eq(s.build_pending, 10, "czekające przyspieszenie")
	return true


## Odpowiedź spoza granic migracji telefon odrzuca w całości, zamiast pokazywać zmyślone liczby.
func test_parse_rejects_out_of_bounds() -> bool:
	var bad: Array[Dictionary] = []
	var d := _status_data()
	d["day"] = 8
	bad.append(d)
	d = _status_data()
	d["fields"] = [{"gold": LoginRewardNet.GOLD_MAX + 1}]
	bad.append(d)
	d = _status_data()
	d["fields"] = [{"build": 60}]
	bad.append(d)
	d = _status_data()
	d["fields"] = [{"wood": 1}, {"wood": 1}, {"wood": 1}, {"wood": 1}, {"wood": 1}, {"wood": 1}, {"wood": 1},
			{"wood": 1}, {"wood": 1}]
	bad.append(d)
	d = _status_data()
	d["fields"] = [{"goods": {"999": 5}}]
	bad.append(d)
	d = _status_data()
	d["fields"] = [{"production": [9, 3]}]
	bad.append(d)
	d = _status_data()
	d["fields"] = []
	bad.append(d)
	for i in bad.size():
		assert_true(LoginRewardNet.parse_status(bad[i], 0) == null, "zła odpowiedź %d odrzucona" % i)
	assert_true(LoginRewardNet.parse_status("x", 0) == null, "nie słownik")
	var claimed := _status_data(true)
	claimed["slot"] = 7
	assert_true(LoginRewardNet.parse_status(claimed, 0) == null, "pole wyniku poza kołem")
	return true


func test_parse_claim_and_build() -> bool:
	var r := LoginRewardNet.parse_claim({"day": 1, "slot": 0, "fields": 1, "reward": [200, 200, 0, 10], "goods": {},
			"build_percent": null, "build_minutes": 0, "build_pending": false})
	assert_true(r != null, "wynik dnia 1")
	assert_eq(r.amounts, [200, 200, 0, 10] as Array[int], "pakiet dnia 1")
	assert_eq(_items(LoginRewardNet.result_items(r)), ["0.0:200", "0.1:200", "0.3:10"], "ikony nagrody")
	var arrows := LoginRewardNet.parse_claim({"day": 4, "slot": 0, "fields": 1, "reward": [0, 0, 0, 0],
			"goods": {"11": 30}})
	assert_eq(arrows.goods, {11: 30}, "amunicja ×3 mieści się w granicy")
	assert_true(LoginRewardNet.parse_claim({"day": 4, "slot": 0, "fields": 1, "reward": [0, 0, 0, 0],
			"goods": {"11": LoginRewardNet.AMMO_MAX + 1}}) == null, "towar ponad granicę")
	assert_true(LoginRewardNet.parse_claim({"day": 2, "slot": 2, "fields": 2, "reward": [0, 0, 0, 0]}) == null,
			"pole poza kołem")
	assert_true(LoginRewardNet.parse_claim({"day": 1, "slot": 0, "fields": 1, "reward": [0, 0, 0, 101]}) == null,
			"złoto ponad granicę")
	var build := LoginRewardNet.parse_claim({"day": 6, "slot": 1, "fields": 5, "reward": [0, 0, 0, 0],
			"build_percent": 10, "build_minutes": 14, "build_pending": false})
	assert_eq(build.build_minutes, 14, "minuty od razu")
	assert_eq(_items(LoginRewardNet.result_items(build)), ["4.0:%s" % ShopNet.build_text(14)], "minuty przy klepsydrze")
	var pending := LoginRewardNet.parse_claim({"day": 6, "slot": 1, "fields": 5, "reward": [0, 0, 0, 0],
			"build_percent": 10, "build_minutes": 0, "build_pending": true})
	assert_true(pending.build_pending, "czeka na budowę")
	assert_eq(_items(LoginRewardNet.result_items(pending)), ["4.0:-10%"], "procent czeka na budowę")
	assert_eq(LoginRewardNet.parse_build({"build_minutes": 30, "build_percent": 10}), 30, "minuty przyspieszenia")
	assert_eq(LoginRewardNet.parse_build({"build_minutes": 0}), -1, "zero minut to błąd")
	assert_eq(LoginRewardNet.parse_build(null), -1, "brak odpowiedzi")
	return true


## Ikony z ilościami: „ikona.podindeks:liczba” (LoginRewardNet.Icon).
static func _items(items: Array[LoginRewardNet.Item]) -> Array[String]:
	var out: Array[String] = []
	for item in items:
		out.append("%d.%d:%s" % [item.icon, item.sub, item.text])
	return out


## Pole to ikony z liczbami zamiast tekstu; nazwa paczki z panelu admina ma limit długości.
func test_field_items() -> bool:
	var f := LoginRewardNet.parse_field({"name": "Paczka Myśliwego", "goods": {"0": 10}, "wood": 400})
	assert_eq(_items(LoginRewardNet.field_items(f)), ["0.0:400", "1.0:10"], "paczka: drewno i towar")
	var p := LoginRewardNet.parse_field({"production": [5, 15]})
	assert_eq(_items(LoginRewardNet.field_items(p)), ["2.0:5-15"], "zakres towaru")
	var w := LoginRewardNet.parse_field({"weapons": [20, 20], "build": 10})
	assert_eq(_items(LoginRewardNet.field_items(w)), ["3.0:20", "4.0:-10%"], "broń i przyspieszenie")
	var long := LoginRewardNet.parse_field({"name": "x".repeat(60), "gold": 5})
	assert_true(long.name.length() <= LoginRewardNet.NAME_MAX, "nazwa przycięta")
	return true


## Ikona pola na kole: przyspieszenie, inaczej nagroda warta najwięcej, paczka dla kilku surowców.
func test_main_icon() -> bool:
	var cases := [
		[{"wood": 300}, "0.0"],
		[{"gold": 15}, "0.3"],
		[{"wood": 250, "stone": 250}, "5.0"],
		[{"build": 10, "gold": 50}, "4.0"],
		[{"goods": {"5": 10}, "food": 400}, "1.5"],
		[{"weapons": [5, 5], "wood": 200}, "3.0"],
		[{"gold": 50, "wood": 300, "stone": 300}, "0.3"],
		[{"wood": 1000, "stone": 1000, "food": 1000, "gold": 20}, "5.0"],
		[{"production": [5, 15]}, "2.0"],
	]
	for c: Array in cases:
		var item := LoginRewardNet.main_icon(LoginRewardNet.parse_field(c[0]))
		assert_eq("%d.%d" % [item.icon, item.sub], c[1], "ikona pola %s" % str(c[0]))
	return true


## Ostrzeżenie przed odbiorem: surowiec ponad magazyn albo towar przy pełnej zbrojowni.
func test_overflow_warning() -> bool:
	var s := LoginRewardNet.parse_status(_status_data(), 0)
	var caps: Array[int] = [1000, 1000, 1000, 0]
	var goods_none: Array[int] = []
	goods_none.resize(GoodsConfig.count())
	assert_true(not LoginRewardNet.overflow_warning(s.fields, [0, 0, 0, 0] as Array[int], caps, goods_none),
			"puste zapasy mieszczą")
	assert_true(LoginRewardNet.overflow_warning(s.fields, [800, 0, 0, 0] as Array[int], caps, goods_none),
			"drewno ponad magazyn")
	var p := LoginRewardNet.parse_status({"day": 3, "claimed": false, "broken": false,
			"fields": [{"production": [5, 15]}]}, 0)
	var full := goods_none.duplicate()
	full[0] = GoodsConfig.ARMORY_CAPACITY
	assert_true(LoginRewardNet.overflow_warning(p.fields, [0, 0, 0, 0] as Array[int], caps, full),
			"pełna zbrojownia przy losowym towarze")
	assert_true(not LoginRewardNet.overflow_warning(p.fields, [0, 0, 0, 0] as Array[int], caps, goods_none),
			"wolna zbrojownia")
	return true


# --- Okno -------------------------------------------------------------------------------------------

## Klatki koła: wielokrotność liczby pól, środek każdego pola dokładnie pod wskaźnikiem.
func test_wheel_frames() -> bool:
	for count in range(2, LoginRewardNet.MAX_FIELDS + 1):
		var n := FairWheel.frames(count)
		assert_true(n >= FairWheel.MIN_FRAMES and n % count == 0 and (n / count) % 2 == 0, "%d klatek dla %d pól" % [n, count])
		for slot in count:
			var f := FairWheel.target_frame(slot, count)
			assert_true(f >= 0 and f < n, "klatka w obrocie")
			assert_eq(FairWheel.pointer_sector(f, count), slot, "pole %d/%d pod wskaźnikiem" % [slot + 1, count])
		for i in count:
			assert_true(FairWheel.paint(i, count) != FairWheel.paint((i + 1) % count, count), "sąsiednie pola różne")
	return true


## Animacja rusza z pierwszego pola, robi co najmniej dwa okrążenia i staje na polu z serwera.
func test_spin_lands_on_server_slot() -> bool:
	for count in range(2, LoginRewardNet.MAX_FIELDS + 1):
		var n := FairWheel.frames(count)
		for target in count:
			assert_eq(LoginRewardPanel.spin_frame(LoginRewardPanel.SPIN_MS, target, count),
					FairWheel.target_frame(target, count), "koło %d staje na polu %d" % [count, target])
			assert_eq(LoginRewardPanel.spin_frame(0, target, count), FairWheel.target_frame(0, count), "start z pola 1")
			var prev := LoginRewardPanel.spin_frame(0, target, count)
			var moved := 0
			for t in range(0, LoginRewardPanel.SPIN_MS, 10):
				var f := LoginRewardPanel.spin_frame(t, target, count)
				assert_true(f >= 0 and f < n, "klatka w obrocie")
				moved += posmod(f - prev, n)
				prev = f
			moved += posmod(FairWheel.target_frame(target, count) - prev, n)
			assert_true(moved >= LoginRewardPanel.SPIN_LOOPS * n, "co najmniej dwa okrążenia, zgodnie z zegarem")
	return true


## Koło z kodu: ten sam obraz dla tych samych pól, kolory tylko z palety, przezroczyste rogi, obrót zmienia obraz.
func test_wheel_image() -> bool:
	var s := LoginRewardNet.parse_status(_status_data(), 0)
	var icons := LoginRewardPanel.wheel_icons(s)
	var a := FairWheel.frame_image(icons, 0)
	assert_eq(a.get_data(), FairWheel.frame_image(icons, 0).get_data(), "deterministyczne")
	assert_eq(a.get_size(), Vector2i(FairWheel.SIZE, FairWheel.SIZE), "rozmiar koła")
	assert_eq(a.get_pixel(0, 0).a, 0.0, "róg poza kołem przezroczysty")
	assert_true(a.get_data() != FairWheel.frame_image(icons, 3).get_data(), "inna klatka obrotu")
	var allowed := {}
	for list: Array in [Palette.WOOD, Palette.STONE, Palette.FAIR_PAINT, PixelIcons.LEGEND.values()]:
		for col: Color in list:
			allowed[col.to_rgba32()] = true
	for img: Image in [a, FairWheel.stand_image(), FairWheel.crate_image(), FairWheel.pointer_image()]:
		for y in img.get_height():
			for x in img.get_width():
				var col := img.get_pixel(x, y)
				if col.a > 0.0:
					assert_true(allowed.has(col.to_rgba32()), "kolor z palety w (%d, %d)" % [x, y])
					if not allowed.has(col.to_rgba32()):
						return true
	return true


## Okno mieści się w 320×180: koło ze stojakiem i ikony nad liniami informacji, przyciski co najmniej 12×12,
## osobno i z dala od krawędzi.
func test_panel_layout_fits() -> bool:
	var box := LoginRewardPanel.box_rect(VIEW)
	var inner := box.grow(-PixelUi.PANEL_BORDER)
	assert_true(box.position.x >= 0 and box.end.x <= VIEW.x and box.end.y <= VIEW.y, "panel na ekranie")
	for i in LoginRewardNet.DAYS:
		var r := LoginRewardPanel.day_rect(VIEW, i)
		assert_true(r.position.x > box.position.x and r.end.x < box.end.x, "dzień %d w panelu" % (i + 1))
		assert_eq(r.position, r.position.floor(), "całe piksele")
	var day_end := LoginRewardPanel.day_rect(VIEW, 0).end.y
	var wr := LoginRewardPanel.wheel_rect(VIEW)
	var pointer := Rect2(LoginRewardPanel.pointer_pos(VIEW), Vector2(FairWheel.POINTER_SIZE, FairWheel.POINTER_SIZE))
	var info := LoginRewardPanel.info_y(VIEW)
	var crate := LoginRewardPanel.crate_rect(VIEW)
	for r: Rect2 in [wr, pointer, LoginRewardPanel.stand_rect(VIEW), crate]:
		assert_eq(r.position, r.position.floor(), "całe piksele")
		assert_true(inner.encloses(r), "%s w panelu" % str(r))
		assert_true(r.position.y > day_end and r.end.y <= info, "%s między dniami a informacją" % str(r))
		assert_true(absf(r.get_center().x - VIEW.x / 2) <= 1, "%s na środku w poziomie" % str(r))
	assert_true(pointer.end.y > wr.position.y, "wskaźnik zachodzi na obręcz")
	for count in [2, 6, 7, 8]:
		var sides := LoginRewardPanel.side_counts(count)
		assert_true(sides.x + sides.y == count and sides.x - sides.y >= 0 and sides.x - sides.y <= 1,
				"pola po równo na boki (%d)" % count)
		for i in count:
			var row := LoginRewardPanel.prize_row(VIEW, i, count)
			assert_eq(row.position, row.position.floor(), "całe piksele")
			assert_true(inner.encloses(row) and not row.intersects(wr), "pole %d/%d obok koła" % [i, count])
			assert_true(row.position.y >= wr.position.y and row.end.y <= wr.end.y, "pole %d/%d przy kole" % [i, count])
			assert_true((row.position.x > wr.end.x) == (i < sides.x), "pierwsze pola po prawej")
			var sw := LoginRewardPanel.swatch_rect(VIEW, i, count)
			assert_true(row.encloses(sw), "znaczek w wierszu")
			var gap := sw.position.x - wr.end.x if i < sides.x else wr.position.x - sw.end.x
			assert_eq(gap, float(LoginRewardPanel.SIDE_GAP), "znaczek %d/%d przy kole, symetrycznie" % [i, count])
			for j in i:
				assert_true(not row.intersects(LoginRewardPanel.prize_row(VIEW, j, count)), "wiersze osobno")
	var long_items: Array[LoginRewardNet.Item] = []
	for k in 4:
		long_items.append(LoginRewardNet.Item.new(LoginRewardNet.Icon.RES, 0, "1000"))
	var room := LoginRewardPanel.prize_row(VIEW, 0, 8).size.x
	var fit := LoginRewardPanel.fit_items(long_items, room)
	assert_true(fit < 4 and LoginRewardPanel.line_width("", long_items.slice(0, fit)) <= room, "długi wiersz przycięty")
	assert_true(LoginRewardPanel.prize_row(VIEW, 7, 8).position.y < LoginRewardPanel.prize_row(VIEW, 4, 8).position.y,
			"lewa kolumna od ostatniego pola, jak na kole")
	var crate_y := LoginRewardPanel.crate_lines_y(VIEW)
	assert_true(crate_y >= crate.end.y and crate_y + 2 * LoginRewardPanel.LINE_H <= info, "nagroda pod skrzynką")
	assert_true(info + 2 * LoginRewardPanel.LINE_H <= inner.end.y, "dwie linie informacji w panelu")
	var main := LoginRewardPanel.button_rect(VIEW, LoginRewardPanel.Btn.MAIN)
	var close := LoginRewardPanel.button_rect(VIEW, LoginRewardPanel.Btn.CLOSE)
	for r: Rect2 in [main, close]:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku 12×12")
		assert_true(r.position.x >= 8 and r.end.x <= VIEW.x - 8 and r.end.y <= VIEW.y, "z dala od krawędzi")
	assert_true(not main.intersects(close), "przyciski osobno")
	for label: String in [LoginRewardPanel.SPIN_LABEL, LoginRewardPanel.TAKE_LABEL, LoginRewardPanel.TAKEN_LABEL]:
		assert_true(PixelFont.text_width(Lang.t(label)) <= int(main.size.x) - 4, "„%s” mieści się" % label)
	for text: String in [LoginRewardPanel.WARNING, LoginRewardPanel.BROKEN, LoginRewardPanel.OVERFLOW]:
		assert_true(PixelFont.text_width(Lang.t(text)) <= LoginRewardPanel.text_width(), "„%s” mieści się" % text)
	for text: String in [LoginRewardPanel.SPINNING, LoginRewardPanel.DAY_PACK, LoginRewardPanel.WON,
			LoginRewardPanel.TODAY]:
		assert_true(PixelFont.text_width(Lang.t(text)) <= LoginRewardPanel.text_width(), "„%s” mieści się" % text)
	assert_eq(LoginRewardPanel.button_at(VIEW, main.get_center()), LoginRewardPanel.Btn.MAIN, "dotyk Zakręć")
	assert_eq(LoginRewardPanel.button_at(VIEW, Vector2(1, 1)), -1, "dotyk obok")
	return true


## Serwer nie przyjął zamku (LEKCJE, L8): odbiór jest wyłączony, a okno mówi dlaczego (PL i EN w szerokości okna).
func test_refused_castle_disables_claim() -> bool:
	var panel := LoginRewardPanel.new()
	panel.open(LoginRewardNet.parse_status(_status_data(), 0), true, false)
	assert_true(panel.main_enabled(), "dar do odebrania")
	panel.set_refused(true)
	assert_true(not panel.main_enabled(), "bez zamku na serwerze nie ma odbioru")
	var room := LoginRewardPanel.WIDTH - 2 * PixelUi.PANEL_BORDER
	for locale: String in ["pl", "en"]:
		GameLanguage.apply(GameLanguage.CODES.find(locale))
		assert_true(PixelFont.text_width(Lang.t(LoginRewardPanel.REFUSED)) <= room, "mieści się: " + locale)
	GameLanguage.apply(GameLanguage.CODES.find("pl"))
	panel.free()
	return true


## Linie informacji: ostrzeżenie o serii, raz przerwana seria, pełny magazyn przed odbiorem, przyspieszenie czeka;
## wiersz wyniku zamiast pierwszej linii; napis wyniku: wygrana z nazwą paczki, dzisiejszy dar, paczka dnia.
func test_info_lines() -> bool:
	var s := LoginRewardNet.parse_status(_status_data(), 0)
	var lines := LoginRewardPanel.info_lines(s, false, false, "", 0, false)
	assert_eq(lines[0][0], Lang.t(LoginRewardPanel.WARNING), "ostrzeżenie o serii")
	s.broken = true
	lines = LoginRewardPanel.info_lines(s, false, true, "", 0, false)
	assert_eq(lines[0][0], Lang.t(LoginRewardPanel.BROKEN), "przerwana seria")
	assert_eq(lines[1][0], Lang.t(LoginRewardPanel.OVERFLOW), "nadmiar przepadnie")
	var done := LoginRewardNet.parse_status(_status_data(true), 0)
	lines = LoginRewardPanel.info_lines(s, true, false, "", 0, true)
	assert_eq(lines.size(), 1, "wiersz wyniku zamiast pierwszej linii")
	assert_eq(lines[0][0], Lang.t(LoginRewardPanel.SPINNING), "koło się kręci")
	assert_eq(LoginRewardPanel.result_title(done, true), Lang.t(LoginRewardPanel.WON), "wygrana")
	assert_eq(LoginRewardPanel.result_title(done, false), Lang.t(LoginRewardPanel.TODAY), "dzisiejszy dar")
	lines = LoginRewardPanel.info_lines(done, false, false, "", 0, false)
	assert_eq(lines[1][0], Lang.t(LoginRewardPanel.PENDING) % 10, "przyspieszenie czeka")
	done.fields[3].name = "Kołowrót"
	assert_eq(LoginRewardPanel.result_title(done, true), Lang.t(LoginRewardPanel.WON) + ": Kołowrót",
			"nazwa paczki przy wygranej")
	var one := LoginRewardNet.parse_status({"day": 1, "claimed": false, "broken": false,
			"fields": [{"wood": 200, "stone": 200, "gold": 10}]}, 0)
	assert_eq(LoginRewardPanel.result_title(one, false), Lang.t(LoginRewardPanel.DAY_PACK), "paczka dnia")
	return true


## Okno: Zakręć tylko online, z darem do odbioru; po odpowiedzi koło rusza i przycisk gaśnie.
func test_panel_flow() -> bool:
	var panel := LoginRewardPanel.new()
	var s := LoginRewardNet.parse_status(_status_data(), 0)
	panel.open(s, false, false)
	assert_true(not panel.main_enabled(), "offline bez odbioru")
	panel.open(s, true, false)
	assert_true(panel.main_enabled(), "online do odbioru")
	assert_eq(panel.main_label(), Lang.t(LoginRewardPanel.SPIN_LABEL), "koło: Zakręć")
	panel.claim_done(null, "already_claimed")
	assert_eq(panel.error, LoginRewardNet.error_text("already_claimed"), "błąd w oknie")
	var r := LoginRewardNet.parse_claim({"day": 2, "slot": 2, "fields": 4, "reward": [0, 0, 0, 15]})
	panel.claim_done(r, "")
	assert_true(not panel.main_enabled(), "po odbiorze bez drugiego")
	assert_eq(panel.main_label(), Lang.t(LoginRewardPanel.TAKEN_LABEL), "Odebrane")
	var t := Time.get_ticks_msec()
	assert_true(panel.spinning(t), "koło się kręci")
	assert_eq(panel.pointer_slot(t + LoginRewardPanel.SPIN_MS), 2, "staje na polu z serwera")
	var one := LoginRewardNet.parse_status({"day": 1, "claimed": false, "broken": false,
			"fields": [{"wood": 200, "stone": 200, "gold": 10}]}, 0)
	panel.open(one, true, false)
	assert_eq(panel.main_label(), Lang.t(LoginRewardPanel.TAKE_LABEL), "paczka dnia: Odbierz")
	panel.free()
	return true


## Dar przy portrecie: cel 12×12 za skrzynią Poborcy albo w jej miejscu.
func test_hud_gift_target() -> bool:
	var portrait := Hud.portrait_rect(8.0, false)
	var alone := Hud.gift_rect(portrait, false)
	var after := Hud.gift_rect(portrait, true)
	assert_eq(alone, Hud.tax_rect(portrait), "bez skrzyni w jej miejscu")
	assert_true(not after.intersects(Hud.tax_rect(portrait)), "obok skrzyni")
	for r: Rect2 in [alone, after]:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku 12×12")
		assert_eq(r.position, r.position.floor(), "całe piksele")
		assert_true(r.end.x < VIEW.x / 2, "przy portrecie, nie przy prawej krawędzi")
	assert_true(PixelIcons.GIFT_SIZE <= int(alone.size.x), "ikona mieści się w celu")
	return true


func test_profile_gift_day() -> bool:
	var path := "user://test_login_reward_profile.json"
	PlayerProfile.delete(path)
	assert_eq(PlayerProfile.read_gift_day(path), "", "bez pola")
	assert_eq(PlayerProfile.write_gift_day(path, "2026-12-08"), OK, "zapis")
	assert_eq(PlayerProfile.read_gift_day(path), "2026-12-08", "odczyt")
	assert_true(not PlayerProfile.DEVICE_KEYS.has("gift_day"), "pole konta, kasowane z resetem konta")
	PlayerProfile.delete(path)
	return true


# --- Sieć -------------------------------------------------------------------------------------------

## Online: stan po połączeniu, potem co REFRESH_S; po odbiorze od razu od nowa; błędy z kodem.
func test_client_flow() -> bool:
	var session_path := "user://test_gift_session.json"
	SupabaseSession.clear(session_path)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), session_path, "user://test_gift_sync.json")
	net.flags_path = "user://test_gift_flags.json"
	net.fake_transport = true
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000000049", "is_anonymous": true},
	}))
	var loaded: Array = []
	net.login_reward_loaded.connect(func(s: LoginRewardNet.Status, ok: bool) -> void: loaded.append([s, ok]))
	var claimed: Array = []
	net.login_reward_claimed.connect(func(r: LoginRewardNet.Result, e: String) -> void: claimed.append([r, e]))
	var built: Array = []
	net.login_reward_built.connect(func(m: int, e: String) -> void: built.append([m, e]))
	net.gift_requests.clear()
	net._process(0.0)
	assert_eq(net.gift_requests.size(), 1, "po połączeniu jedno pobranie stanu")
	assert_eq(net.gift_requests[0]["body"], "{\"action\":\"status\"}", "akcja status")
	net.handle_login_reward(LoginRewardNet.Action.STATUS, HTTPRequest.RESULT_SUCCESS, 200,
			JSON.stringify(_status_data()))
	assert_true(loaded[0][1] and (loaded[0][0] as LoginRewardNet.Status).day == 2, "stan dotarł")
	net._process(0.0)
	assert_eq(net.gift_requests.size(), 1, "świeży stan: bez ponownego pobrania")
	assert_true(net.claim_login_reward(), "odbiór wysłany")
	assert_eq(net.gift_requests[1]["body"], "{\"action\":\"claim\"}", "akcja claim")
	assert_true(not net.claim_login_reward(), "drugi odbiór czeka na pierwszy")
	net.handle_login_reward(LoginRewardNet.Action.CLAIM, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify(
			{"day": 2, "slot": 1, "fields": 4, "reward": [0, 300, 0, 0], "goods": {}, "build_percent": null,
			"build_minutes": 0, "build_pending": false}))
	assert_eq(claimed[0][1], "", "odbiór bez błędu")
	assert_eq((claimed[0][0] as LoginRewardNet.Result).slot, 1, "pole z serwera")
	net._process(0.0)
	assert_eq(net.gift_requests.size(), 3, "po odbiorze stan od nowa")
	net.handle_login_reward(LoginRewardNet.Action.STATUS, HTTPRequest.RESULT_SUCCESS, 200, "{\"day\": 0}")
	assert_true(loaded[1][0] == null and not loaded[1][1], "zły stan odrzucony")
	assert_true(net.claim_login_reward(), "drugi odbiór wysłany")
	net.handle_login_reward(LoginRewardNet.Action.CLAIM, HTTPRequest.RESULT_SUCCESS, 409,
			JSON.stringify({"error": "already_claimed"}))
	assert_eq(claimed[1][1], "already_claimed", "już odebrany")
	assert_true(net.apply_login_reward_build(), "przyspieszenie wysłane")
	assert_eq(net.gift_requests.back()["body"], "{\"action\":\"build\"}", "akcja build")
	net.handle_login_reward(LoginRewardNet.Action.BUILD, HTTPRequest.RESULT_SUCCESS, 200,
			JSON.stringify({"build_minutes": 30, "build_percent": 10}))
	assert_eq(built[0], [30, ""], "minuty przyspieszenia")
	assert_true(net.apply_login_reward_build(), "drugie przyspieszenie")
	net.handle_login_reward(LoginRewardNet.Action.BUILD, HTTPRequest.RESULT_SUCCESS, 409,
			JSON.stringify({"error": "no_build"}))
	assert_eq(built[1], [0, "no_build"], "bez budowy na serwerze")
	net.free()
	SupabaseSession.clear(session_path)
	SaveGame.delete("user://test_gift_sync.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_gift_flags.json"))
	return true


# --- Serwer -----------------------------------------------------------------------------------------

## Losowanie, doba i odbiór są na serwerze, tylko dla service_role; granice telefonu zgadzają się z migracją.
func test_server_contract() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP")
	for fn: String in ["login_reward_status", "login_reward_claim", "login_reward_build"]:
		assert_true(sql.contains("grant execute on function public.%s(uuid) to service_role;" % fn), "%s dla serwera" % fn)
		assert_true(not sql.contains("function public.%s(uuid) to authenticated" % fn), "%s nie dla klienta" % fn)
	assert_true(sql.contains("Europe/Warsaw"), "doba według Warszawy")
	assert_true(sql.contains("for update"), "blokada przed podwójnym odbiorem")
	assert_true(sql.contains("sum(l.reward[4]) from public.login_reward_claims l"),
			"złoto daru w pokryciu złota władcy")
	var edge := FileAccess.get_file_as_string(EDGE)
	assert_true(edge.contains("admin.rpc(RPC[action]!, { p_player: playerId })"), "gracz z tokenu")
	assert_true(edge.contains("const ALLOWED_KEYS = new Set([\"action\"]);"), "tylko akcja od klienta")
	for action: String in LoginRewardNet.ACTION_NAMES.slice(1):
		assert_true(edge.contains("%s: \"login_reward_%s\"" % [action, action]), "akcja %s" % action)
	return true
