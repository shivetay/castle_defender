extends TestCase
## Tłumaczenia (#64): klucz to polski tekst, EN z `localization/strings.csv`; po polsku bez zmian, brak EN → polski.
## Każda nazwa z danych gry ma tłumaczenie EN, a angielskie skróty mieszczą się tam, gdzie polskie.


func _en() -> void:
	Lang.load_translations()
	Lang.locale = "en"


func _pl() -> void:
	Lang.locale = "pl"


func test_polish_is_identity() -> bool:
	_pl()
	assert_eq(Lang.t("Ostrokół"), "Ostrokół", "pełna")
	assert_eq(Lang.short("Kamień"), "Kamień", "skrót")
	assert_eq(BuildingTypes.name_of(BuildingTypes.Kind.PALISADE), "Ostrokół", "nazwa z danych")
	return true


func test_english_names_and_shorts() -> bool:
	_en()
	assert_eq(Lang.t("Ostrokół"), "Stockade", "pełna nazwa")
	assert_eq(Lang.t("Kamień"), "Stone", "surowiec")
	assert_eq(Lang.short("Kamień"), "Quarry", "skrót Kamieniołomu w osobnym kluczu")
	assert_eq(Lang.short("Ostrokół"), "Stockade", "skrót")
	assert_eq(Lang.t("Nie ma takiego napisu"), "Nie ma takiego napisu", "brak EN → polski, nie klucz")
	assert_eq(BuildingTypes.name_of(BuildingTypes.Kind.PALISADE, null, 11), "Curtain wall", "nazwa epoki III")
	assert_eq(BuildingTypes.short_name_of(BuildingTypes.Kind.ROUND_TOWER, 16), "Rondel", "skrót epoki IV")
	assert_eq(UnitTypes.unit_name(UnitTypes.Unit.PEASANT), "Yeoman", "jednostka")
	assert_eq(TechTree.tech_name("O4"), "Abatis", "technologia")
	assert_eq(Ages.age_name(2), "Age III", "epoka")
	_pl()
	return true


func _names() -> Array[String]:
	var out: Array[String] = []
	for list: Array in [BuildingTypes.NAMES, BuildingTypes.CATEGORY_NAMES, BuildingTypes.AGE_III_NAMES.values(),
			BuildingTypes.AGE_IV_NAMES.values(), GoodsConfig.NAMES, EconomyConfig.NAMES, Ages.NAMES,
			RecruitmentConfig.CLASS_NAMES, AttackPlan.MANOEUVRE_NAMES, DefensePlan.TASK_NAMES,
			DefensePlan.TOWER_PRIORITY_NAMES, TrapConfig.NAMES, TechTree.BRANCH_NAMES, Generals.NAMES, Generals.PERK_NAMES,
			Generals.SPEC_NAMES, RulerPerks.NAMES, Rulers.NAMES.values(), CastleDoctrine.NAMES, BattleResult.STAR_NAMES,
			AttackSide.NAMES, SeasonLadder.NAMES, SeasonLadder.NAMES_GEN, BotRoster.NAMES]:
		for s: Variant in list:
			out.append(str(s))
	out.append_array([BuildingTypes.SCOUT_HOUSE_S3_NAME, BuildingTypes.CHAPEL_AGE_II_NAME, BuildingTypes.KEEP_AGE_II_NAME])
	for u in UnitTypes.count():
		out.append(UnitTypes.UNITS[u][0] as String)
	for row: Array in TechTree.TECHS:
		out.append(row[1] as String)
	return out


func _shorts() -> Array[String]:
	var out: Array[String] = []
	for list: Array in [BuildingTypes.SHORT_NAMES, BuildingTypes.AGE_III_SHORT_NAMES.values(),
			BuildingTypes.AGE_IV_SHORT_NAMES.values(), UnitTypes.SHORT_NAMES, TrapConfig.SHORT_NAMES, Generals.SHORT_NAMES,
			CastleDoctrine.SHORT_NAMES]:
		for s: Variant in list:
			out.append(str(s))
	out.append(BuildingTypes.CHAPEL_AGE_II_NAME)
	return out


func test_every_name_has_english() -> bool:
	for s: String in _names():
		assert_true(Lang.has_en(s), "EN dla „%s”" % s)
	for s: String in _shorts():
		assert_true(Lang.has_en(Lang.SHORT_PREFIX + s), "EN skrótu „%s”" % s)
	return true


func test_english_shorts_fit() -> bool:
	var b := Hud.content_bounds(Vector2(320, 180), Rect2())
	var w := BuildPanel.tile_rects(BuildPanel.grid_left(b.x, BuildingTypes.Category.PRODUCERS), b.y, 1)[0].size.x
	_en()
	for kind in BuildingTypes.NAMES.size():
		for level: int in [1, 6, 11, 16]:
			var label := BuildPanel.tile_label(kind, level)
			assert_true(PixelFont.text_width(label) <= w - BuildPanel.LOCK_W - 1, "kafelek „%s” mieści się" % label)
			assert_true(PixelFont.text_width(QueuePanel.row_title(kind, level)) <= QueuePanel.TITLE_W,
					"kolejka „%s” mieści się" % QueuePanel.row_title(kind, level))
	for unit in UnitTypes.count():
		var s := Lang.short(UnitTypes.SHORT_NAMES[unit])
		assert_true(PixelFont.text_width(s) <= QueuePanel.TITLE_W, "jednostka „%s” mieści się" % s)
	_pl()
	return true
