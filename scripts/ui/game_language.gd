class_name GameLanguage
## Język gry (#64): telefon po polsku → polski, każdy inny język telefonu → angielski. Wybór z Ustawień
## leży w profilu gracza (PlayerProfile, pole `language`, poza zapisem zamku) i ma pierwszeństwo
## przed telefonem. Na serwer idzie tylko z tokenem push (`push_tokens.lang`, ADR 0169).
## Napisy są jeszcze po polsku; tłumaczenia przyjdą z kluczami ze słownika (#400).

## Indeksy jak w SettingsPanel.LANGUAGES i BugReport.LANGUAGE_CODES.
const PL := 0
const EN := 1
const CODES: Array[String] = ["pl", "en"]


## Język z kodu języka telefonu (OS.get_locale_language()).
static func default_for(os_language: String) -> int:
	return PL if os_language == "pl" else EN


## Język wybrany w Ustawieniach, a bez wyboru (albo przy złym wpisie) język z telefonu.
static func load_index(os_language: String, path: String = PlayerProfile.PATH) -> int:
	var saved := PlayerProfile.read_language(path)
	if saved >= 0 and saved < CODES.size():
		return saved
	return default_for(os_language)


static func save_index(index: int, path: String = PlayerProfile.PATH) -> void:
	if PlayerProfile.write_language(path, clampi(index, 0, CODES.size() - 1)) != OK:
		push_warning("Nie zapisano wyboru języka")


## Ustawia język napisów (Lang) i TranslationServer. Wołane raz przy starcie gry.
static func apply(index: int) -> void:
	var code := CODES[clampi(index, 0, CODES.size() - 1)]
	Lang.load_translations()
	TranslationServer.set_locale(code)
	Lang.locale = code
