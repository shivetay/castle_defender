class_name ErrorReports
extends RefCounted
## Kolejka raportów błędów z gry (#500, ADR 0048), bez sieci i bez wątków: zbiera ją `ErrorLogger`, a wysyła
## `SupabaseClient` przez Edge Function `client_errors`. Ten sam błąd w sesji (rodzaj, komunikat i stos) zwiększa
## licznik zamiast dokładać wpis. Kolejka ma najwyżej QUEUE_MAX wpisów, nadmiar wypycha najstarsze. Paczka do wysłania
## ma najwyżej BATCH_MAX wpisów; bez sieci wraca na początek kolejki (`restore`).
## Kolejka jest tylko w pamięci. Komunikaty i stosy w treści żądania (`request`) przechodzą przez `scrub`: JWT, e-maile, długie
## ciągi hex/base64 i ścieżki absolutne zmieniają się w `[…]`. Serwer przycina je i czyści jeszcze raz.

## Granice z migracji `*_client_errors.sql`.
const QUEUE_MAX := 50
const BATCH_MAX := 20
const MESSAGE_MAX := 300
const STACK_MAX := 1500
const COUNT_MAX := 10000
## Ile klatek stosu bierzemy z jednego śladu skryptu.
const FRAMES_MAX := 12
## Wysyłka co tyle sekund w trakcie gry (i od razu przy wyjściu).
const SEND_INTERVAL_S := 60
const PATH := "/functions/v1/client_errors"
const REDACTED := "[…]"
## Rodzaje z `Logger.ErrorType` (bez ostrzeżeń) i ich nazwy w bazie.
const KINDS := {
	Logger.ERROR_TYPE_ERROR: "error",
	Logger.ERROR_TYPE_SCRIPT: "script",
	Logger.ERROR_TYPE_SHADER: "shader",
}
## Wzorce do wycięcia, od najbardziej konkretnych: JWT, e-mail, ścieżka absolutna (bez `res://` i `user://`),
## długi ciąg hex albo base64.
const SCRUB_PATTERNS: Array[String] = [
	"eyJ[A-Za-z0-9_-]{4,}\\.[A-Za-z0-9_-]{4,}(\\.[A-Za-z0-9_-]+)?",
	"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}",
	"(?<![A-Za-z:/])(?:[A-Za-z]:\\\\|/)(?:[^\\s:'\"()]+[/\\\\])+[^\\s:'\"()]*",
	"[A-Za-z0-9+/_=-]{32,}",
]


class Entry:
	extends RefCounted
	var kind := ""
	var message := ""
	var stack := ""
	var count := 1

	func key() -> String:
		return "%s\n%s\n%s" % [kind, message, stack]


var _entries: Array[Entry] = []
var _index: Dictionary[String, Entry] = {}
static var _scrubbers: Array[RegEx] = []


func size() -> int:
	return _entries.size()


func entries() -> Array[Entry]:
	return _entries.duplicate()


func clear() -> void:
	_entries.clear()
	_index.clear()


## Dodaje błąd rodzaju `error_type` (Logger.ErrorType). Ostrzeżenia i puste komunikaty pomija (false).
## Komunikat i stos przycina od razu, żeby kolejka nie rosła w pamięci; czyszczenie robi `request`.
func add(error_type: int, message: String, stack: String = "", count: int = 1) -> bool:
	var kind: String = KINDS.get(error_type, "")
	var msg := message.strip_edges().left(MESSAGE_MAX)
	if kind.is_empty() or msg.is_empty():
		return false
	var e := Entry.new()
	e.kind = kind
	e.message = msg
	e.stack = stack.strip_edges().left(STACK_MAX)
	e.count = clampi(count, 1, COUNT_MAX)
	_merge(e, false)
	return true


## Zdejmuje z początku kolejki najwyżej BATCH_MAX wpisów (czyszczenie robi dopiero `request`, żeby paczka po
## `restore` łączyła się z tymi samymi błędami w kolejce).
func take_batch() -> Array[Entry]:
	var n := mini(_entries.size(), BATCH_MAX)
	var out: Array[Entry] = _entries.slice(0, n)
	for e in out:
		_index.erase(e.key())
	_entries = _entries.slice(n)
	return out


## Paczka nie doszła (brak sieci): wraca na początek kolejki, a te same błędy z kolejki dostają jej liczniki.
## Gdy kolejka się przepełni, odpadają najstarsze.
func restore(batch: Array[Entry]) -> void:
	for i in range(batch.size() - 1, -1, -1):
		_merge(batch[i], true)


## Treść żądania do Edge Function `client_errors`, z komunikatami i stosami po `scrub`. Pusta lista `errors`
## (wszystko wycięte) oznacza, że nie ma czego wysłać.
static func request(batch: Array[Entry], version: String, platform: String) -> Dictionary:
	var errors: Array[Dictionary] = []
	for e in batch:
		var message := scrub(e.message).left(MESSAGE_MAX)
		if not message.is_empty():
			errors.append({"kind": e.kind, "message": message, "stack": scrub(e.stack).left(STACK_MAX),
					"count": e.count})
	return {"version": version, "platform": platform, "errors": errors}


## Wersja gry z project.godot w formacie, który przyjmie serwer (`[0-9A-Za-z.+-]`, do 32 znaków).
static func game_version() -> String:
	var v := _only(str(ProjectSettings.get_setting("application/config/version", "")), "[^0-9A-Za-z.+-]")
	return v.left(32) if not v.is_empty() else "0"


## Nazwa platformy (`OS.get_name()`, np. Android) w formacie serwera.
static func platform() -> String:
	var p := _only(OS.get_name(), "[^A-Za-z0-9 ._-]")
	return p.left(32) if not p.is_empty() else "unknown"


## Komunikat z argumentów `Logger._log_error`: opis, a bez niego kod (warunek) błędu.
static func message_of(code: String, rationale: String) -> String:
	return rationale if not rationale.strip_edges().is_empty() else code


## Stos jako linie „plik:linia @ funkcja”: miejsce błędu, potem klatki śladów skryptu (bez zmiennych, bo mogą mieć
## dane gracza).
static func stack_of(function: String, file: String, line: int, backtraces: Array[ScriptBacktrace]) -> String:
	var lines: PackedStringArray = []
	if not file.is_empty():
		lines.append("%s:%d @ %s" % [file, line, function])
	for bt in backtraces:
		if bt == null:
			continue
		for i in mini(bt.get_frame_count(), FRAMES_MAX):
			lines.append("%s:%d @ %s" % [bt.get_frame_file(i), bt.get_frame_line(i), bt.get_frame_function(i)])
	return "\n".join(lines).left(STACK_MAX)


## Wycina z tekstu JWT, e-maile, ścieżki absolutne i długie ciągi hex/base64.
static func scrub(text: String) -> String:
	if _scrubbers.is_empty():
		for p in SCRUB_PATTERNS:
			var r := RegEx.new()
			r.compile(p)
			_scrubbers.append(r)
	var out := text
	for r in _scrubbers:
		out = r.sub(out, REDACTED, true)
	return out.strip_edges()


func _merge(e: Entry, front: bool) -> void:
	var k := e.key()
	var known: Entry = _index.get(k)
	if known != null and not front:
		known.count = mini(known.count + e.count, COUNT_MAX)
		return
	if known != null:
		# wpis z paczki wraca na swoje (starsze) miejsce i przejmuje licznik powtórki z kolejki
		_entries.erase(known)
		e.count = mini(e.count + known.count, COUNT_MAX)
	if front:
		_entries.push_front(e)
	else:
		_entries.append(e)
	_index[k] = e
	while _entries.size() > QUEUE_MAX:
		var old: Entry = _entries.pop_front()
		_index.erase(old.key())


static func _only(text: String, bad: String) -> String:
	var r := RegEx.new()
	r.compile(bad)
	return r.sub(text, "", true)
