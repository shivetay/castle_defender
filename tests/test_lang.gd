extends TestCase
## Tłumaczenia (#64): klucz to polski tekst, EN z `localization/strings.csv`; po polsku bez zmian, brak EN → polski.
## Każda nazwa z danych gry ma tłumaczenie EN, a angielskie skróty mieszczą się tam, gdzie polskie.

const MAIN := preload("res://scripts/main.gd")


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


## Dekoracje za pieniądze (ADR 0241): chorągwie, ozdoby i flagi zamku.
func _paid_names() -> Array[String]:
	var out: Array[String] = []
	for i in PaidBanners.COUNT:
		out.append(PaidBanners.name_of(i))
	for i in PaidOrnaments.COUNT:
		out.append(PaidOrnaments.name_of(i))
	for id in CastleFlags.TOTAL:
		out.append(CastleFlags.name_of(id))
	return out


func _names() -> Array[String]:
	var out: Array[String] = []
	for list: Array in [BuildingTypes.NAMES, BuildingTypes.CATEGORY_NAMES, BuildingTypes.AGE_III_NAMES.values(),
			BuildingTypes.AGE_IV_NAMES.values(), GoodsConfig.NAMES, EconomyConfig.NAMES, Ages.NAMES,
			RecruitmentConfig.CLASS_NAMES, AttackPlan.MANOEUVRE_NAMES, DefensePlan.TASK_NAMES,
			DefensePlan.TOWER_PRIORITY_NAMES, TrapConfig.NAMES, TechTree.BRANCH_NAMES, Generals.NAMES, Generals.PERK_NAMES, Generals.PERK_DESC, Generals.THEME_NAMES,
			Generals.SPEC_NAMES, RulerPerks.NAMES, Rulers.NAMES.values(), CastleDoctrine.NAMES, BattleResult.STAR_NAMES,
			AttackSide.NAMES, SeasonLadder.NAMES, SeasonLadder.NAMES_GEN, BotRoster.NAMES, PortraitSets.SHOP_NAMES,
			PortraitSets.VIKING_NAMES, PortraitSets.POLISH_NAMES, PortraitOrnaments.NAMES, _paid_names(), UnitLook.VIKING_NAMES.values(), UnitLook.MIESZKO_NAMES.values(), UnitLook.JAN_NAMES.values(), UnitLook.SALADYN_NAMES.values(), UnitLook.MANSUR_NAMES.values(),
			UnitLook.MOLAY_NAMES.values(), UnitLook.JUNGINGEN_NAMES.values(), UnitLook.NOBUNAGA_NAMES.values(), UnitLook.IEYASU_NAMES.values(),
			BuildingLook.VIKING_NAMES.values(), BuildingLook.MIESZKO_NAMES.values(), BuildingLook.JAN_NAMES.values(),
			BuildingLook.SHORT_NAMES.values(), BuildingLook.DESERT_NAMES.values(), BuildingLook.CRUSADER_NAMES.values(), BuildingLook.JAPAN_NAMES.values(),
			TutorialGoals.VIKING_UNIT_TEXTS.values(), TutorialGoals.MIESZKO_UNIT_TEXTS.values(),
			TutorialGoals.MOLAY_UNIT_TEXTS.values(), TutorialGoals.JUNGINGEN_UNIT_TEXTS.values()]:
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


## Pliki .gd w `dir` i podkatalogach.
func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


func test_every_literal_has_english() -> bool:
	var re := RegEx.create_from_string("Lang\\.t\\(\"((?:[^\"\\\\]|\\\\.)*)\"\\)")
	var checked := 0
	for path in _scripts("res://scripts"):
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			var key := m.get_string(1).c_unescape()
			assert_true(Lang.has_en(key), "%s: EN dla „%s”" % [path.get_file(), key])
			checked += 1
	assert_true(checked > 100, "znaleziono napisy w Lang.t (%d)" % checked)
	return true


## Napis z gry wpisany w kod bez Lang.t zostaje po polsku, nawet gdy ma wiersz w CSV (np. `return "zablokowana"`).
func test_no_raw_text_in_code() -> bool:
	var literal := RegEx.create_from_string("(?:\\breturn |\\belse |\\bappend\\(\\[?|= |\\(\\[|\\[\\[)\"((?:[^\"\\\\]|\\\\.)*)\"")
	var polish := RegEx.create_from_string("[ąćęłńóśźżĄĆĘŁŃÓŚŹŻ]")
	for path in _scripts("res://scripts"):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			# tylko kod funkcji: stałe tłumaczy miejsce, które je pokazuje
			if not line.begins_with("\t") or line.strip_edges().begins_with("#"):
				continue
			for m in literal.search_all(line):
				var text := m.get_string(1).c_unescape().strip_edges()
				assert_true(text.is_empty() or (not Lang.has_en(text) and polish.search(text) == null),
						"%s: „%s” bez Lang.t" % [path.get_file(), text])
	return true


func test_state_words_in_english() -> bool:
	_en()
	assert_eq(TechTree.age_label(1), "Age II", "epoka technologii")
	assert_eq(AttackPlanner.retreat_text(0), "never", "odwrót")
	assert_eq(RulerPerks.perk_name(-1), "none", "bez perka")
	assert_eq(SeasonLadder.row_text(null, 0), "chest ×1,0, badge, crest, trophy", "drabinka sezonu")
	assert_eq(ResearchPanel.state_text(Research.new(), "A7", 0, 0), "locked", "technologia")
	assert_eq(MAIN.goods_note("+5 Dr"), "+5 Dr, +goods", "nagroda")
	assert_eq(NewsBoard.entries()[0].title, "Board by the Manor", "wieść z kodu")
	var won := DefenseLog.Report.new()
	won.result = BattleResult.new()
	won.result.won = true
	assert_true(DefenseNotice.text([won]).ends_with("(0 repelled, 1 taken)"), DefenseNotice.text([won]))
	_pl()
	return true


## Złoto w grze to ikona („Zł” w PixelFont), nie „zł”: gracz czytałby to jak prawdziwe złotówki.
func test_gold_is_icon_not_currency() -> bool:
	var zl := RegEx.create_from_string("(?<!\\p{L})zł(?!\\p{L})")
	var f := FileAccess.open("res://localization/strings.csv", FileAccess.READ)
	while not f.eof_reached():
		for cell in f.get_csv_line():
			assert_true(zl.search(cell) == null, "CSV: „%s”" % cell)
	var literal := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"")
	for path in _scripts("res://scripts"):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for m in literal.search_all(line):
				assert_true(zl.search(m.get_string()) == null, "%s: %s" % [path.get_file(), m.get_string()])
	_en()
	for text: String in [Lang.t("%d Zł") % 5, Lang.t("+%d Zł") % 5, Lang.t(Hud.SKIP_CONFIRM_LABEL) % 5, Lang.t("Skrzynia: +%d Zł/24 h od zapisu zamku") % 5]:
		assert_true(PixelFont.tokens(text).has(PixelFont.ICON_MARK + str(EconomyConfig.Res.GOLD)), "ikona złota w „%s”" % text)
	_pl()
	return true


## Przecinek w tekście bez cudzysłowu dzieli wiersz na trzy pola i tłumaczenie przepada.
func test_csv_rows_have_two_fields() -> bool:
	var f := FileAccess.open("res://localization/strings.csv", FileAccess.READ)
	var row := 0
	while not f.eof_reached():
		var cells := f.get_csv_line()
		row += 1
		assert_true(cells.size() == 2 or cells == PackedStringArray([""]), "wiersz %d: %s" % [row, ",".join(cells)])
	assert_true(row > 1000, "plik wczytany (%d)" % row)
	return true


func test_panel_texts_have_english() -> bool:
	var texts: Array[String] = []
	for v: Variant in BuildPanel.DESCRIPTIONS.values():
		texts.append(str(v))
	for v: Variant in SettingsPanel.LABELS.values():
		texts.append(str(v))
	texts.append_array(UnitTypes.ROLES)
	texts.append_array([MAIN.CASTLE_REFUSED_TITLE, NewcomerNet.ENDED_TITLE, MAIN.AD_VOUCHER_GRANTED, LoginRewardPanel.REFUSED])
	texts.append_array(CastleDoctrine.EFFECTS)
	texts.append_array(SettingsPanel.NET_NOTES)
	texts.append_array(SeasonLadder.CRESTS)
	texts.append(MAIN.GOODS_REWARD_NOTE)
	for e: Dictionary in NewsBoard.ENTRIES:
		texts.append_array([e["title"], e["body"]])
	for v: Variant in GoodsConfig.PRODUCER_NAMES.values():
		texts.append(str(v))
	for row: Array in TechTree.TECHS:
		texts.append(row[6] as String)
	for list: Array[String] in [AttackPlan.MANOEUVRE_DESC, AttackPlan.UNIT_HINTS, DefensePlan.TASK_DESC, Generals.MAIN_PERKS,
			Generals.PERK_DESC, ResultPanel.UNLOCK_PREFIXES, MAIN.CASTLE_REFUSED_LINES, NewcomerNet.ENDED_LINES]:
		texts.append_array(list)
	for list: Array[String] in [BuildQueue.MESSAGES, Research.MESSAGES, Recruitment.MESSAGES, Scouting.MESSAGES,
			Generals.MESSAGES, RulerPerks.DESC]:
		texts.append_array(list)
	for d: Dictionary in [Rulers.INNATE, AdNet.ERROR_TEXT, BillingNet.TEXT, MailNet.ERROR_TEXT, TaxNet.ERROR_TEXT, LoginRewardNet.ERROR_TEXT, ShopNet.ERROR_TEXT,
			RulerNet.ERRORS, GoogleAuth.MESSAGES, BugReport.MESSAGES, BugReport.CATEGORY_LABELS, PlayerProfile.NAME_ERRORS,
			AttackPick.LIMIT_MESSAGES]:
		for v: Variant in d.values():
			texts.append(str(v))
	for g: Array in TutorialGoals.GOALS:
		texts.append(g[4] as String)
	for s in texts:
		if not s.strip_edges().is_empty():
			assert_true(Lang.has_en(s.strip_edges()), "EN dla „%s”" % s)
	return true


func test_english_buttons_fit() -> bool:
	var checks: Array = [
		[Hud.BUTTON_SIZE.x, Hud.CARD_LABELS + [Hud.STATS_LABEL,
				Hud.CANCEL_LABEL, Hud.SKIP_LABEL, Hud.DEMOLISH_CONFIRM_LABEL, Hud.CONFIRM_LABEL, Hud.DISCARD_LABEL,
				Hud.HORIZONTAL_LABEL, Hud.VERTICAL_LABEL, Hud.CHANGE_LABEL, Hud.DONE_LABEL] + Hud.LENGTH_LABELS],
		[Hud.BUTTON_SIZE.x, [BuildPanel.PLACE_LABEL, BuildPanel.CLOSE_LABEL, ResearchPanel.START_LABEL,
				ResearchPanel.LEVEL_UP_LABEL, ResearchPanel.QUEUE_LABEL, ResearchPanel.CANCEL_LABEL, ResearchPanel.PICK_LABEL]],
		[Hud.BUTTON_SIZE.x, [QueuePanel.AD_LABEL, ScoutPanel.MORE_LABEL]],
		[QueuePanel.CONFIRM_BUTTON.x, [QueuePanel.YES_LABEL, QueuePanel.NO_LABEL]],
		[QueuePanel.ACTION_SIZE.x, QueuePanel.ACTION_LABELS],
		[QueuePanel.CONFIRM_SIZE.x, [QueuePanel.CONFIRM_TITLE]],
		[RecruitPanel.BUTTON_SIZE.x, [RecruitPanel.TRAIN_LABEL, RecruitPanel.INFO_LABEL, RecruitPanel.COST_LABEL,
				RecruitPanel.PROD_LABEL, RecruitPanel.STOCK_LABEL, RecruitPanel.NEW_SQUAD_LABEL]],
		[RecruitPanel.SQUAD_W, [RecruitPanel.MERGE_LABEL, RecruitPanel.SPLIT_LABEL]],
		[Hud.BUTTON_SIZE.x, AttackPanel.LABELS + DefensePanel.LABELS + DefensePanel.TRAP_LABELS + [AttackPanel.MORE_LABEL]],
		[GeneralsPanel.BUTTON_SIZE.x, [GeneralsPanel.CLOSE_LABEL, GeneralsPanel.BACK_LABEL, GeneralsPanel.DONE_LABEL,
				GeneralsPanel.TRAIN_LABEL, GeneralsPanel.PERK_CHANGE_LABEL, GeneralsPanel.SHOP_LABEL, GeneralsPanel.DISMISS_LABEL, GeneralsPanel.RESERVE_LABEL]],
		[ReplayPanel.REVENGE_W, [ReplayPanel.REVENGE_LABEL]],
		[ReplayPanel.BUTTON.x, [ReplayPanel.CLOSE_LABEL]],
		[ResultPanel.BUTTON.x, [ResultPanel.CLOSE_LABEL, ResultPanel.DEFENSE_LABEL]],
		[SiegePrompt.BUTTON.x, [SiegePrompt.START_LABEL, SiegePrompt.BACK_LABEL]],
		[AttackWarning.BUTTON.x, [AttackWarning.ATTACK_LABEL, AttackWarning.BACK_LABEL]],
		[DefenseNotice.BUTTON.x, [DefenseNotice.HISTORY_LABEL]],
		[LoginRewardPanel.MAIN_W, [LoginRewardPanel.SPIN_LABEL, LoginRewardPanel.TAKE_LABEL, LoginRewardPanel.TAKEN_LABEL]],
		[Hud.BUTTON_SIZE.x, [LoginRewardPanel.CLOSE_LABEL]],
		[SettingsPanel.CONFIRM_BUTTON.x, [SettingsPanel.LABELS[SettingsPanel.Target.CONFIRM_YES],
				SettingsPanel.LABELS[SettingsPanel.Target.CONFIRM_NO], SettingsPanel.TUTORIAL_YES, SettingsPanel.ACCOUNT_SWITCH_YES]],
	]
	_en()
	for c: Array in checks:
		for s: Variant in c[1]:
			var label := Lang.t(str(s))
			assert_true(PixelFont.text_width(label) <= int(c[0]) - 4, "przycisk „%s” mieści się" % label)
	assert_true(PixelFont.text_width(Lang.t(Hud.SKIP_CONFIRM_LABEL) % 999) <= int(Hud.BUTTON_SIZE.x) - 4, "pominięcie mieści się")
	_pl()
	return true
