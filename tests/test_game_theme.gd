extends TestCase
## Motywy sezonowe z panelu admina (#729, ADR 0142): wybór motywu z flag `event.theme.*` (okno czasu serwera,
## później rozpoczęty wygrywa, nieznane pomijane), niezaufane `metadata` (przełączniki części, baner PL/EN),
## cache flag przy starcie i migracja z walidacją w bazie.

const PATH := "user://test_game_theme_flags.json"
const MIGRATION := "res://supabase/migrations/20270120100000_theme_flags.sql"
## 2026-12-11T12:00:00Z
const NOON := 1_796_990_400_000
const P := GameTheme.Part


func _row(key: String, enabled: bool, starts: Variant = null, ends: Variant = null, meta: Variant = {}) -> Dictionary:
	return {"key": key, "kind": "event", "enabled": enabled, "starts_at": starts, "ends_at": ends, "metadata": meta}


func _flags(rows: Array) -> FeatureFlags:
	var f := FeatureFlags.new()
	f.apply(rows, NOON, 0)
	return f


func test_normal_without_theme_flags() -> bool:
	var t := GameTheme.from_flags(FeatureFlags.new(), NOON)
	assert_eq(t.id, GameTheme.NORMAL, "bez wiersza: zwykły motyw")
	assert_true(t.is_normal(), "is_normal")
	for part: int in P.values():
		assert_true(not t.has(part), "zwykły motyw nie włącza żadnej części")
	assert_true(not t.winter_title() and not t.festive_title(), "zwykły ekran startowy")
	assert_eq(GameTheme.new().id, GameTheme.NORMAL, "nowy obiekt to zwykły motyw")
	return true


func test_winter_follows_flag_window() -> bool:
	var on := GameTheme.from_flags(_flags([_row("event.theme.winter", true)]), NOON)
	assert_eq(on.id, GameTheme.WINTER, "włączona flaga bez okna: zima")
	assert_true(on.winter_title() and on.festive_title(), "wszystkie części domyślnie włączone")
	var off := GameTheme.from_flags(_flags([_row("event.theme.winter", false)]), NOON)
	assert_eq(off.id, GameTheme.NORMAL, "wyłączona flaga: zwykły")
	var later := GameTheme.from_flags(_flags([_row("event.theme.winter", true, "2026-12-11T13:00:00Z")]), NOON)
	assert_eq(later.id, GameTheme.NORMAL, "okno jeszcze się nie zaczęło")
	var ended := GameTheme.from_flags(_flags([_row("event.theme.winter", true, null, "2026-12-11T11:00:00Z")]), NOON)
	assert_eq(ended.id, GameTheme.NORMAL, "okno już minęło")
	assert_eq(GameTheme.flag_key(GameTheme.WINTER), "event.theme.winter", "klucz flagi")
	return true


func test_later_start_wins_and_unknown_is_skipped() -> bool:
	var known: Array[String] = ["autumn", "winter"]
	var flags := _flags([
		_row("event.theme.autumn", true, "2026-12-01T00:00:00Z"),
		_row("event.theme.winter", true, "2026-12-10T00:00:00Z"),
		_row("event.theme.halloween", true, "2026-12-11T11:00:00Z"),
	])
	assert_eq(GameTheme.from_flags(flags, NOON, known).id, "winter", "później rozpoczęty wygrywa, nieznany pominięty")
	var open := _flags([_row("event.theme.autumn", true), _row("event.theme.winter", true)])
	assert_eq(GameTheme.from_flags(open, NOON, known).id, "autumn", "remis: pierwszy po kluczu")
	var dated := _flags([_row("event.theme.autumn", true, "2026-12-01T00:00:00Z"), _row("event.theme.winter", true)])
	assert_eq(GameTheme.from_flags(dated, NOON, known).id, "autumn", "bez początku = najwcześniej")
	assert_eq(GameTheme.from_flags(_flags([_row("event.theme.halloween", true)]), NOON).id, GameTheme.NORMAL,
			"tylko nieznany motyw: zwykły")
	return true


func test_metadata_parts() -> bool:
	var meta := {"title": true, "terrain": false, "buildings": "tak", "snowfall": false, "festive": false}
	var t := GameTheme.from_flags(_flags([_row("event.theme.winter", true, null, null, meta)]), NOON)
	assert_true(t.has(P.TITLE), "title włączony")
	assert_true(not t.has(P.TERRAIN), "terrain wyłączony")
	assert_true(t.has(P.BUILDINGS), "zły typ: domyślnie włączony")
	assert_true(not t.has(P.SNOWFALL), "snowfall wyłączony")
	assert_true(t.winter_title() and not t.festive_title(), "zima bez świąt na ekranie startowym")
	var no_title := GameTheme.with_metadata(GameTheme.WINTER, {"title": false})
	assert_true(not no_title.winter_title() and not no_title.festive_title(), "bez ekranu startowego nie ma też świąt")
	var junk := GameTheme.from_flags(_flags([_row("event.theme.winter", true, null, null, "x")]), NOON)
	assert_true(junk.festive_title(), "metadata nie jest słownikiem: wszystko domyślne")
	return true


func test_banner_texts_and_language() -> bool:
	var t := GameTheme.with_metadata(GameTheme.WINTER, {"banner_pl": "Zima w grodzie", "banner_en": "Winter is here"})
	assert_eq(t.banner(), "Zima w grodzie", "PL")
	Lang.load_translations()
	Lang.locale = "en"
	assert_eq(t.banner(), "Winter is here", "EN")
	var plain := GameTheme.with_metadata(GameTheme.WINTER, {})
	assert_eq(plain.banner(), "Merry Christmas!", "domyślny EN")
	Lang.locale = "pl"
	assert_eq(plain.banner(), GameTheme.FESTIVE_BANNER, "domyślny PL")
	return true


func test_untrusted_banner_falls_back() -> bool:
	var too_long := "A".repeat(GameTheme.BANNER_MAX + 1)
	for bad: Variant in [too_long, 12, null, "   ", "Zima\nw grodzie", "Śnieg ☃"]:
		var t := GameTheme.with_metadata(GameTheme.WINTER, {"banner_pl": bad})
		assert_eq(t.banner(), GameTheme.FESTIVE_BANNER, "zły baner %s: domyślny" % str(bad))
	assert_true(GameTheme.valid_banner("A".repeat(GameTheme.BANNER_MAX)), "BANNER_MAX znaków to jeszcze dobrze")
	assert_true(GameTheme.valid_banner("Wesołych Świąt, Dunholm!"), "polskie znaki i interpunkcja z fontu")
	assert_eq(GameTheme.with_metadata(GameTheme.WINTER, {"banner_pl": "  Zima  "}).banner(), "Zima", "bez spacji na brzegach")
	return true


## Najszerszy dozwolony baner mieści się na ekranie 320 px z marginesem.
func test_longest_banner_fits() -> bool:
	var widest := ""
	for ch: String in PixelFont.GLYPHS:
		if widest.is_empty() or PixelFont.glyph_width(ch) > PixelFont.glyph_width(widest):
			widest = ch
	assert_true(PixelFont.text_width(widest.repeat(GameTheme.BANNER_MAX)) <= 320 - 16, "baner mieści się w 320 px")
	return true


func test_key_changes_with_settings() -> bool:
	var a := GameTheme.with_metadata(GameTheme.WINTER, {})
	var b := GameTheme.with_metadata(GameTheme.WINTER, {"festive": false})
	var c := GameTheme.with_metadata(GameTheme.WINTER, {"banner_pl": "Zima"})
	assert_true(a.key() != GameTheme.new().key(), "zima ≠ zwykły")
	assert_true(a.key() != b.key(), "przełącznik zmienia klucz")
	assert_true(a.key() != c.key(), "baner zmienia klucz")
	assert_eq(a.key(), GameTheme.with_metadata(GameTheme.WINTER, {}).key(), "te same ustawienia, ten sam klucz")
	return true


func test_load_current_reads_flag_cache() -> bool:
	var flags := _flags([_row("event.theme.winter", true, null, null, {"festive": false})])
	assert_eq(flags.save(PATH), OK, "zapis cache")
	var t := GameTheme.load_current(PATH)
	assert_eq(t.id, GameTheme.WINTER, "motyw z cache flag")
	assert_true(not t.festive_title(), "ustawienia z cache")
	assert_eq(GameTheme.load_current("user://brak_pliku.json").id, GameTheme.NORMAL, "bez cache: zwykły")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	return true


## Baza pilnuje metadata motywów (ADR 0142): wyzwalacz dla `event.theme.*`, limit banera jak w kliencie i wiersz zimy.
func test_migration_validates_theme_metadata() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("bad_theme_metadata"), "błąd walidacji")
	assert_true(sql.contains("'event.theme.%'"), "wyzwalacz tylko dla motywów")
	assert_true(sql.contains("<= %d" % GameTheme.BANNER_MAX), "limit banera jak w kliencie")
	for k: String in GameTheme.PART_KEYS:
		assert_true(sql.contains("'%s'" % k), "przełącznik %s" % k)
	assert_true(sql.contains("('event.theme.winter', 'event'"), "wiersz startowy zimy")
	return true
