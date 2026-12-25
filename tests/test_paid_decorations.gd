extends TestCase
## Dekoracje za pieniądze (#1069, ADR 0241): katalog jak w migracji, rysunki, kontrakt z serwerem, flaga na Dworze
## i zakładka „Flaga”.

const MIGRATION := "res://supabase/migrations/20270626100000_paid_decorations.sql"
const AREA := Rect2(Vector2(37, 40), RulerLook.AREA)


func _name(kind: String, item: int) -> String:
	var o := BillingNet.decoration_offer(kind, item)
	return o.name if o != null else ""


## Ten sam zbiór id i te same nazwy (PL i EN) co w `cosmetic_items`: inaczej gracz kupiłby coś innego, niż widzi.
func test_names_match_migration() -> bool:
	Lang.load_translations()
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var row := RegEx.create_from_string("\\('(portrait_set|portrait_ornament|castle_flag)', (\\d+), '[^']*', '[^']*', '((?:[^']|'')*)', '((?:[^']|'')*)', '\\{cash,admin\\}', true\\)")
	var seen: Dictionary[String, int] = {}
	for m in row.search_all(sql):
		var kind := m.get_string(1)
		var item := m.get_string(2).to_int()
		seen[kind] = seen.get(kind, 0) + 1
		Lang.locale = "pl"
		assert_eq(_name(kind, item), m.get_string(3).replace("''", "'"), "%s:%d nazwa" % [kind, item])
		Lang.locale = "en"
		assert_eq(_name(kind, item), m.get_string(4).replace("''", "'"), "%s:%d nazwa po angielsku" % [kind, item])
		Lang.locale = "pl"
	assert_eq([seen["portrait_set"], seen["portrait_ornament"], seen["castle_flag"]],
			[PaidBanners.COUNT, PaidOrnaments.COUNT, CastleFlags.TOTAL], "wszystkie elementy z migracji")
	for kind in DecorShop.KINDS:
		assert_eq(_name(kind, 255), "", "nieznany element %s" % kind)
	assert_true(sql.contains("'deco_banner'") and sql.contains("'deco_ornament'") and sql.contains("'deco_flag'"), "produkty")
	return true


## Rysunki: niepuste, powtarzalne i każdy inny w swoim rodzaju.
func test_drawings() -> bool:
	var seen: Dictionary[String, bool] = {}
	for id in CastleFlags.TOTAL:
		var img := CastleFlags.image(id)
		assert_eq(img.get_size(), CastleFlags.SIZE, "rozmiar flagi %d" % id)
		# Monako i Indonezja mają w rzeczywistości ten sam wzór, różnią się proporcjami
		assert_true(not seen.has(img.get_data().hex_encode()) or CastleFlags.name_of(id) == "Monako",
				"flaga %d (%s) jest inna niż pozostałe" % [id, CastleFlags.name_of(id)])
		seen[img.get_data().hex_encode()] = true
	assert_eq(CastleFlags.image(7).get_data(), CastleFlags.image(7).get_data(), "flaga powtarzalna")
	seen.clear()
	for i in PaidBanners.COUNT:
		var img := PortraitSets.shield_image(PortraitSets.PAID_FIRST + i, DecorShop.SET_IMAGE, 0)
		assert_true(not seen.has(img.get_data().hex_encode()), "chorągiew %d inna" % i)
		seen[img.get_data().hex_encode()] = true
	for i in PaidOrnaments.COUNT:
		var id := PortraitOrnaments.PAID_FIRST + i
		var img := PortraitOrnaments.image(id, PortraitOrnaments.TILE, PortraitSets.NONE, 0)
		assert_true(not img.is_invisible() and not seen.has(img.get_data().hex_encode()), "ozdoba %d inna" % i)
		seen[img.get_data().hex_encode()] = true
		assert_eq(img.get_data(), PortraitOrnaments.image(id, PortraitOrnaments.TILE, PortraitSets.NONE, 5).get_data(),
				"ozdoba %d powtarzalna, bez wpływu epoki" % i)
	return true


## Katalog z serwera jest niezaufany: zły produkt, nieznany rodzaj i element odpadają, reszta zostaje.
func test_catalog_parse() -> bool:
	var c := BillingNet.parse_catalog({"open": true, "google": true, "decorations": [
		{"kind": "castle_flag", "product_id": "deco_flag", "items": [0, 0, 7, 221, -1, "3"], "owned": [7], "pending": true},
		{"kind": "portrait_set", "product_id": "deco_flag", "items": [20], "owned": []},
		{"kind": "portrait_ornament", "product_id": "deco_ornament", "items": [2, 7], "owned": "x"},
		{"kind": "ruler", "product_id": "deco_ruler", "items": [0]}, 5]})
	var keys: Array[String] = []
	for o in c.decorations:
		keys.append(o.pay_key())
	assert_eq(keys, ["deco_flag:0", "deco_flag:7", "deco_ornament:7"] as Array[String], "tylko dobre elementy, także bez `offers`")
	assert_true(c.decorations[1].owned and not c.decorations[0].owned and c.decorations[0].payment_pending, "stan elementów")
	assert_eq(c.product_ids(), PackedStringArray(["deco_flag", "deco_ornament"]), "produkt raz do zapytania o cenę")
	assert_true(c.priced_decorations(ShopNet.COSMETIC_FLAG).is_empty(), "bez ceny z Google nic do kupienia")
	c.set_prices({"deco_flag": "7,99 zł"})
	assert_eq(c.priced_decorations(ShopNet.COSMETIC_FLAG).size(), 2, "z ceną")
	assert_eq(c.find("deco_flag:7").cosmetic_item, 7, "oferta po kluczu")
	assert_eq(BillingNet.start_request(c.find("deco_flag:7")), {"action": "start", "kind": "castle_flag", "item": 7}, "zgoda na element")
	assert_eq(BillingNet.bought_name("deco_flag:0"), "Husarska", "nazwa po zakupie")
	assert_eq(BillingNet.bought_name("deco_flag"), "dekoracja", "dokończony zakup bez elementu")
	assert_eq(BillingNet.bought_name("gold_50"), "", "złoto bez nazwy")
	for code: String in ["already_owned", "purchase_pending", "pending", "later"]:
		assert_true(BillingNet.text(code, "deco_flag:7") != BillingNet.text(code), "własny tekst %s" % code)
	return true


## Flaga w pokazie i w Skarbcu: wybrana tylko z kolekcji, zapis i odczyt offline, żądanie wyboru.
func test_state_and_showcase() -> bool:
	assert_eq(Showcase.parse({"castle_flag": 7}).castle_flag, 7, "pokaz")
	for bad: Variant in [256, -1, "7", null]:
		assert_eq(Showcase.parse({"castle_flag": bad}).castle_flag, -1, "zły pokaz %s" % str(bad))
	var s := TreasuryNet.parse_state({"castle_flags": [9, 7, 7, 300], "picks": {"castle_flag": 7}})
	assert_eq(s.castle_flags, [7, 9] as Array[int], "kolekcja rosnąco bez powtórzeń")
	assert_eq(s.shown_castle_flag(), 7, "wybrana")
	assert_eq(TreasuryNet.parse_state({"castle_flags": [9], "picks": {"castle_flag": 7}}).shown_castle_flag(), -1, "zwrócona znika")
	var back := TreasuryNet.parse_state(TreasuryNet.to_data(s))
	assert_eq([back.castle_flags, back.castle_flag_pick], [s.castle_flags, 7], "zapis offline")
	assert_eq(TreasuryNet.castle_flag_request(7), {"action": "pick", "slot": "castle_flag", "flag": 7}, "wybór")
	assert_eq(TreasuryNet.castle_flag_request(-1), {"action": "pick", "slot": "castle_flag", "hidden": true}, "bez flagi")
	return true


## Zakładka „Flaga”: strony, wybór wysyła jedno żądanie, kafelki w treści i bez nakładania.
func test_flags_tab() -> bool:
	var f := RulerFlags.new()
	f.open(TreasuryNet.parse_state({}), true)
	assert_true(f.items().is_empty(), "bez kolekcji bez kafelków")
	f.open(TreasuryNet.parse_state({"castle_flags": range(0, 221), "picks": {"castle_flag": 220}}), true)
	assert_eq(f.items().size(), 222, "bez flagi i wszystkie flagi")
	assert_eq(f.page, f.pages() - 1, "otwiera się na stronie z wybraną")
	var seen: Dictionary[int, bool] = {}
	for i in f.pages():
		for id in f.page_items():
			seen[id] = true
		f.tap(RulerFlags.Target.MORE)
	assert_eq(seen.size(), 222, "strony pokazują każdą flagę")
	f.page = 0
	for i in RulerFlags.per_page():
		var r := RulerFlags.tile_rect(AREA, i)
		assert_true(AREA.encloses(r) and r.size.x >= 12 and r.size.y >= 12, "kafelek %d w treści" % i)
		assert_eq(f.target_at(r.get_center(), AREA), i if i < RulerFlags.per_page() - 1 else RulerFlags.Target.MORE, "cel %d" % i)
	assert_true(RulerFlags.preview_rect(AREA).end.x <= RulerFlags.tile_rect(AREA, 0).position.x, "podgląd obok kafelków")
	assert_eq(f.tap(1), TreasuryNet.castle_flag_request(0), "wybór flagi")
	assert_true(f.busy and f.tap(2).is_empty(), "do odpowiedzi bez drugiego żądania")
	f.set_state(null, SupabaseClient.NETWORK_ERROR)
	assert_true(not f.busy and f.focus == 220 and not f.notice.is_empty(), "błąd cofa podgląd")
	f.page = 0
	assert_true(f.tap(1).is_empty() and f.focus == 0, "offline tylko podgląd")
	Lang.load_translations()
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		var box := RulerFlags.text_rect(AREA)
		for id in CastleFlags.TOTAL:
			var lines := PixelFont.wrap(Lang.t(CastleFlags.name_of(id)), int(box.size.x))
			assert_true(lines.size() * PixelFont.LINE <= box.size.y, "%s: nazwa flagi %d mieści się" % [locale, id])
	Lang.locale = "pl"
	return true


func test_flag_on_manor() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	assert_eq(CastleFlagView.spot_of(grid), LeaguePennant.NO_SPOT, "bez Dworu")
	var bot := BotCastle.generate(7)
	var id := LeaguePennant.manor_of(bot.grid, {}, {})
	assert_true(id >= 0, "bot ma Dwór")
	var flag := CastleFlagView.spot_of(bot.grid)
	var pennant := LeaguePennant.spot_of(bot.grid)
	assert_true(flag.x >= pennant.x + 1, "maszt flagi na prawo od masztu proporca")
	assert_eq(CastleFlagView.spot_of(bot.grid, {}, {id: true}), LeaguePennant.NO_SPOT, "Dwór we mgle")
	assert_eq(CastleFlagView.spot_of(bot.grid, {id: BuildingTypes.State.RUBBLE}), LeaguePennant.NO_SPOT, "gruzy")
	assert_eq(CastleFlagView.anchor(Vector2i(16, 0), 16).y, 0, "nie wychodzi nad mapę")
	var width := 0
	for s in CastleFlagView.STRIPS:
		assert_eq(s.x, width, "paski bez przerw")
		width += s.y
	assert_eq(width, CastleFlags.SIZE.x, "paski pokrywają flagę")
	for frame in CastleFlagView.FRAMES:
		assert_eq(CastleFlagView.drop(0, frame), 0, "maszt stoi")
	var p := AttackPlanner.new()
	p.textures = BuildingTextures.new()
	p.open(bot, AttackPlan.new(), [], [], 0, null, -1, -1, 7)
	assert_eq(p.castle_flag, 7, "flaga celu")
	p.open(bot, AttackPlan.new(), [], [], 0)
	assert_eq(p.castle_flag, -1, "bot bez flagi")
	p.free()
	return true
