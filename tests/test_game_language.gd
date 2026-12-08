extends TestCase
## Wybór języka (#64): telefon po polsku → PL, każdy inny język → EN; wybór z Ustawień wraca po restarcie.

const PATH := "user://test_language_profile.json"


func _clean() -> void:
	PlayerProfile.delete(PATH)


func test_default_from_phone() -> bool:
	assert_eq(GameLanguage.default_for("pl"), GameLanguage.PL, "polski telefon")
	for code: String in ["en", "de", "uk", "cs", "", "PL_x"]:
		assert_eq(GameLanguage.default_for(code), GameLanguage.EN, "telefon „%s” → angielski" % code)
	return true


func test_saved_choice_wins_over_phone() -> bool:
	_clean()
	assert_eq(GameLanguage.load_index("pl", PATH), GameLanguage.PL, "bez pliku: z telefonu (pl)")
	assert_eq(GameLanguage.load_index("de", PATH), GameLanguage.EN, "bez pliku: z telefonu (de)")
	GameLanguage.save_index(GameLanguage.PL, PATH)
	assert_eq(GameLanguage.load_index("de", PATH), GameLanguage.PL, "wybór gracza przed telefonem")
	GameLanguage.save_index(GameLanguage.EN, PATH)
	assert_eq(GameLanguage.load_index("pl", PATH), GameLanguage.EN, "angielski z Ustawień na polskim telefonie")
	_clean()
	return true


func test_broken_file_falls_back_to_phone() -> bool:
	_clean()
	SaveGame.write(PATH, {"version": PlayerProfile.VERSION, "language": 7})
	assert_eq(GameLanguage.load_index("pl", PATH), GameLanguage.PL, "zły indeks: z telefonu")
	SaveGame.write(PATH, {"version": PlayerProfile.VERSION, "language": "en"})
	assert_eq(GameLanguage.load_index("pl", PATH), GameLanguage.PL, "zły typ: z telefonu")
	_clean()
	return true


## Język należy do telefonu, nie do konta (#501): zostaje po utracie konta, jak dźwięk.
func test_language_survives_account_reset() -> bool:
	_clean()
	GameLanguage.save_index(GameLanguage.EN, PATH)
	PlayerProfile.reset_account(PATH)
	assert_eq(GameLanguage.load_index("pl", PATH), GameLanguage.EN, "wybór zostaje")
	_clean()
	return true


func test_apply_sets_locale() -> bool:
	var before := TranslationServer.get_locale()
	GameLanguage.apply(GameLanguage.EN)
	assert_eq(TranslationServer.get_locale(), "en", "locale angielski")
	assert_eq(Lang.locale, "en", "napisy po angielsku")
	GameLanguage.apply(GameLanguage.PL)
	assert_eq(TranslationServer.get_locale(), "pl", "locale polski")
	assert_eq(Lang.locale, "pl", "napisy po polsku")
	TranslationServer.set_locale(before)
	return true


func test_settings_button_reports_choice() -> bool:
	var m := SettingsPanel.new()
	m.language = GameLanguage.EN
	assert_eq(m.label(SettingsPanel.Target.LANGUAGE), "Język: English", "start z telefonu nie po polsku")
	var got: Array[int] = []
	m.language_changed.connect(func(i: int) -> void: got.append(i))
	m.activate(SettingsPanel.Target.LANGUAGE)
	m.activate(SettingsPanel.Target.LANGUAGE)
	assert_eq(got, [GameLanguage.PL, GameLanguage.EN] as Array[int], "sygnał przy każdym przełączeniu")
	assert_eq(m.hint, SettingsPanel.RESTART_HINTS[GameLanguage.EN], "angielski: restart po angielsku")
	m.free()
	return true
