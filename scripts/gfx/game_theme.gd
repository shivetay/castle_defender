class_name GameTheme
extends RefCounted
## Motyw sezonowy z panelu admina (#729, ADR 0143). Motywy są w kodzie gry, panel tylko wybiera i planuje: motyw `X`
## to flaga `event.theme.X` w `feature_flags` (okno czasu serwera jak każda flaga), a jego ustawienia leżą w `metadata`:
## przełączniki części (`title`, `terrain`, `buildings`, `snowfall`, `festive`, `icon`, domyślnie włączone) i baner
## na ekranie startowym (`banner_pl`, `banner_en`). `normal` nie ma flagi: działa, gdy żaden znany motyw nie jest
## aktywny. Przy kilku aktywnych wygrywa później rozpoczęty (bez początku = najwcześniej), przy remisie pierwszy
## po kluczu. Treść z panelu jest niezaufana: zły przełącznik jest włączony, zły baner daje tekst domyślny.
## Motyw wybiera się raz przy starcie gry z cache flag (`current`); tylko warstwa wizualna, bez wpływu na symulację.
## Wyjątek: ikonę gry na telefonie (`icon`, ADR 0155) LauncherIcon wybiera przy wyjściu do tła z flag w tej chwili.

const NORMAL := "normal"
const WINTER := "winter"
## Motywy wbudowane w grę, które panel może włączyć (`normal` nie ma flagi).
const KNOWN: Array[String] = [WINTER]
const FLAG_PREFIX := "event.theme."
enum Part { TITLE, TERRAIN, BUILDINGS, SNOWFALL, FESTIVE, ICON }
## Klucze przełączników w `metadata` (indeks = Part).
const PART_KEYS: Array[String] = ["title", "terrain", "buildings", "snowfall", "festive", "icon"]
## Najdłuższy baner (znaki); ten sam limit sprawdza baza (`*_theme_flags.sql`).
const BANNER_MAX := 36
const FESTIVE_BANNER := "Wesołych Świąt!"

## Motyw tego uruchomienia gry, wybrany przy starcie (main.gd).
static var current := GameTheme.new()

var id := NORMAL
var _parts: Array[bool] = [true, true, true, true, true, true]
var _banner_pl := ""
var _banner_en := ""


func is_normal() -> bool:
	return id == NORMAL


## Czy motyw zmienia część `part` (zwykły nie zmienia żadnej).
func has(part: Part) -> bool:
	return id != NORMAL and _parts[part]


func winter_title() -> bool:
	return id == WINTER and has(Part.TITLE)


## Świąteczny ekran startowy: spokojny gród, Mikołaj, choinka i baner (ADR 0143 punkt 4).
func festive_title() -> bool:
	return winter_title() and has(Part.FESTIVE)


## Zimowa ikona gry na ekranie telefonu (ADR 0155).
func winter_icon() -> bool:
	return id == WINTER and has(Part.ICON)


## Baner w bieżącym języku: tekst z panelu albo domyślny.
func banner() -> String:
	var text := _banner_pl if Lang.locale == "pl" else _banner_en
	return text if not text.is_empty() else Lang.t(FESTIVE_BANNER)


## Klucz ustawień do cache grafiki: te same ustawienia dają ten sam klucz.
func key() -> String:
	var bits := ""
	for on in _parts:
		bits += "1" if on else "0"
	return "%s|%s|%s|%s" % [id, bits, _banner_pl, _banner_en]


static func flag_key(theme_id: String) -> String:
	return FLAG_PREFIX + theme_id


## Aktywny motyw według flag w chwili `server_ms`.
static func from_flags(flags: FeatureFlags, server_ms: int, known: Array[String] = KNOWN) -> GameTheme:
	var best := ""
	var best_start := 0
	var ids := known.duplicate()
	ids.sort()
	for theme_id: String in ids:
		var k := flag_key(theme_id)
		if not flags.keys().has(k) or not flags.is_active_at(k, server_ms):
			continue
		var start := flags.starts_ms(k)
		if best.is_empty() or start > best_start:
			best = theme_id
			best_start = start
	if best.is_empty():
		return GameTheme.new()
	return with_metadata(best, flags.metadata(flag_key(best)))


## Motyw `theme_id` z ustawieniami z niezaufanego `meta`.
static func with_metadata(theme_id: String, meta: Variant) -> GameTheme:
	var t := GameTheme.new()
	t.id = theme_id
	if not meta is Dictionary:
		return t
	var d := meta as Dictionary
	for i in PART_KEYS.size():
		var v: Variant = d.get(PART_KEYS[i], true)
		t._parts[i] = v if v is bool else true
	t._banner_pl = _clean_banner(d.get("banner_pl"))
	t._banner_en = _clean_banner(d.get("banner_en"))
	return t


## Czy tekst z panelu nadaje się na baner: napis do BANNER_MAX znaków, same znaki fontu gry, nie pusty.
static func valid_banner(text: Variant) -> bool:
	if not text is String:
		return false
	var s := (text as String).strip_edges()
	if s.is_empty() or s.length() > BANNER_MAX:
		return false
	for ch in s.to_upper():
		if not (PixelFont.GLYPHS.has(ch) or PixelFont.ACCENTED.has(ch)):
			return false
	return true


static func _clean_banner(text: Variant) -> String:
	return (text as String).strip_edges() if valid_banner(text) else ""


## Motyw z cache flag (start gry, zanim połączy się serwer).
static func load_current(path: String = FeatureFlags.PATH) -> GameTheme:
	var flags := FeatureFlags.load_from(path)
	return from_flags(flags, flags.server_now_ms(int(Time.get_unix_time_from_system() * 1000.0), Time.get_ticks_msec()))
