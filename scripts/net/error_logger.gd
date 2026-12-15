class_name ErrorLogger
extends Logger
## Logger Godota (#500, ADR 0048), podpięty w `main.gd` przez `OS.add_logger()`: błędy skryptów, silnika i shaderów
## trafiają do kolejki `ErrorReports`, a ostrzeżenia i zwykłe komunikaty nie. Godot woła go z dowolnego wątku, więc
## kolejkę chroni Mutex. Wewnątrz loggera nic nie loguje (`print`, `push_error`), bo wróciłoby to do niego samego.
## Gdy `muted` (wysyłka paczki) albo zbieranie jest wyłączone w Ustawieniach, błąd nie trafia do kolejki, więc błąd
## przy wysyłce nie wraca jako kolejny raport.

var _mutex := Mutex.new()
var _reports := ErrorReports.new()
var _enabled := true
## Wysyłka trwa: błędy z tego wątku teraz nie trafiają do kolejki.
var muted := false
## Ten sam wątek już jest w loggerze (Mutex Godota jest rekurencyjny): drugi raz nic nie robimy.
var _inside := false


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
		error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	if muted or not ErrorReports.KINDS.has(error_type):
		return
	_mutex.lock()
	if _enabled and not _inside:
		_inside = true
		_reports.add(error_type, ErrorReports.message_of(code, rationale),
				ErrorReports.stack_of(function, file, line, script_backtraces))
		_inside = false
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


## Przełącznik „Raporty błędów” w Ustawieniach; wyłączenie od razu czyści kolejkę.
func set_enabled(on: bool) -> void:
	_mutex.lock()
	_enabled = on
	if not on:
		_reports.clear()
	_mutex.unlock()


func is_enabled() -> bool:
	_mutex.lock()
	var on := _enabled
	_mutex.unlock()
	return on


func pending() -> int:
	_mutex.lock()
	var n := _reports.size()
	_mutex.unlock()
	return n


func take_batch() -> Array[ErrorReports.Entry]:
	_mutex.lock()
	var batch := _reports.take_batch()
	_mutex.unlock()
	return batch


## Paczka nie doszła: wraca do kolejki, chyba że zbieranie wyłączono w trakcie wysyłki.
func restore(batch: Array[ErrorReports.Entry]) -> void:
	_mutex.lock()
	if _enabled:
		_reports.restore(batch)
	_mutex.unlock()


## Dodaje błąd tak, jak zrobiłby to Godot (miejsce błędu `file:line` jako stos): błędy wtyczki reklam (ADR 0164) i testy.
func record(error_type: int, message: String, file: String = "", line: int = 0) -> void:
	_log_error("f", file, line, message, "", false, error_type, [] as Array[ScriptBacktrace])
