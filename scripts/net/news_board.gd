class_name NewsBoard
extends RefCounted
## Wieści na Tablicy (#707, ADR 0085): krótkie wpisy dla wszystkich graczy (co nowego w grze). Dziś są w kodzie
## (ENTRIES, dopisywane przy wydaniu z notki dla graczy, #450), docelowo przyjdą z panelu admina (#761), więc gra
## czyta je przez parse() z granicami i znakami fontu jak poczta (MailNet). Najwyższe obejrzane id leży w
## `user://news.json`, osobno od zapisu zamku: nie jedzie na serwer, a „Zacznij od nowa” go nie kasuje. Herold przy
## Tablicy czyta, gdy jest wieść o id wyższym niż obejrzane (has_news).

const PATH := "user://news.json"
const VERSION := 1
## Granice jak w poczcie (`*_mail.sql`): tytuł do 24 znaków, treść do 240.
const TITLE_MAX := MailNet.TITLE_MAX
const BODY_MAX := MailNet.BODY_MAX
## Najwięcej wpisów na liście (najnowsze).
const LIST_MAX := 30

## Wieści w grze: id rośnie z każdym wpisem, data RRRR-MM-DD, tytuł do 24 znaków, treść do 240.
## Nowy wpis dostaje następne id; zmiana treści starego wpisu nie budzi herolda.
const ENTRIES: Array[Dictionary] = [
	{"id": 1, "date": "2026-12-04", "title": "Tablica przy Dworze",
		"body": "Przy Dworze stanęła Tablica. Tu przeczytasz wieści o zmianach w grze. Gdy pojawi się nowa, przy Tablicy stanie herold i odczyta ją na głos. Poczta władcy zostaje przy portrecie."},
	{"id": 2, "date": "2026-12-04", "title": "Co nowego",
		"body": "Fosy suche i wodne stawiasz odcinkami po 2 i 3 kratki. Szybka bitwa daje wynik od razu za złoto. Działa w basztach artyleryjskich strzelają w machiny, a w epoce IV jest Wóz bojowy."},
]


## Jedna wieść.
class Entry:
	extends RefCounted
	var id := 0
	## Data RRRR-MM-DD.
	var date := ""
	var title := ""
	var body := ""


## Wieści z gry, najnowsza pierwsza.
static func entries() -> Array[Entry]:
	return parse(ENTRIES)


## Wieści z tablicy słowników (z gry albo, w #761, z serwera), najnowsza (najwyższe id) pierwsza, najwyżej LIST_MAX.
## Zły wiersz (nie słownik, id ≤ 0 albo powtórzone, zła data, pusty tytuł lub treść) jest pomijany.
static func parse(rows: Variant) -> Array[Entry]:
	var out: Array[Entry] = []
	if not rows is Array:
		return out
	var ids: Dictionary[int, bool] = {}
	for r: Variant in rows as Array:
		var e := _entry_from(r)
		if e == null or ids.has(e.id):
			continue
		ids[e.id] = true
		out.append(e)
	out.sort_custom(func(a: Entry, b: Entry) -> bool: return a.id > b.id)
	if out.size() > LIST_MAX:
		out.resize(LIST_MAX)
	return out


static func _entry_from(r: Variant) -> Entry:
	if not r is Dictionary:
		return null
	var d := r as Dictionary
	var id_v: Variant = d.get("id")
	var id := -1
	if id_v is int:
		id = id_v as int
	elif id_v is float and is_finite(id_v as float):
		id = int(id_v as float)
	var date := str(d.get("date", ""))
	if id <= 0 or not is_date(date):
		return null
	var e := Entry.new()
	e.id = id
	e.date = date
	e.title = MailNet.safe_text(d.get("title"), TITLE_MAX)
	e.body = MailNet.safe_text(d.get("body"), BODY_MAX)
	if e.title.is_empty() or e.body.is_empty():
		return null
	return e


## Czy tekst to data RRRR-MM-DD z miesiącem 1–12 i dniem 1–31.
static func is_date(text: String) -> bool:
	var parts := text.split("-")
	if text.length() != 10 or parts.size() != 3:
		return false
	for p in parts:
		if not p.is_valid_int():
			return false
	var month := parts[1].to_int()
	var day := parts[2].to_int()
	return parts[0].length() == 4 and month >= 1 and month <= 12 and day >= 1 and day <= 31


## Data po polsku: „4.12.2026”.
static func date_label(date: String) -> String:
	if not is_date(date):
		return ""
	var parts := date.split("-")
	return "%d.%s.%s" % [parts[2].to_int(), parts[1], parts[0]]


## Najwyższe id na liście albo 0.
static func latest_id(list: Array[Entry]) -> int:
	var top := 0
	for e in list:
		top = maxi(top, e.id)
	return top


## Czy jest wieść nowsza od obejrzanej (herold przy Tablicy).
static func has_news(list: Array[Entry], seen_id: int) -> bool:
	return latest_id(list) > seen_id


## Najwyższe obejrzane id z pliku; brak albo uszkodzony plik to 0 (herold czyta wszystkie).
static func read_seen(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	# JSON.new().parse zwraca kod błędu bez wpisu ERROR w logu (uszkodzony plik to zwykły przypadek)
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return 0
	var parsed: Variant = json.data
	if not parsed is Dictionary:
		return 0
	var v: Variant = (parsed as Dictionary).get("seen_id")
	var id := 0
	if v is int:
		id = v as int
	elif v is float and is_finite(v as float):
		id = int(v as float)
	return maxi(id, 0)


## Zapisuje najwyższe obejrzane id (tylko liczba, bez danych o graczu).
static func write_seen(path: String, seen_id: int) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({"version": VERSION, "seen_id": maxi(seen_id, 0)}))
	f.close()
	return OK
