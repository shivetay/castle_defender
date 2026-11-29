class_name SoundFx
extends Node
## Dźwięki interfejsu (#475, ADR 0031): klik przycisku i powiadomienie. Próbki to pliki WAV
## z `assets/sfx/` (`tools/make_sfx.py`), wczytane raz i odtwarzane przez dwa odtwarzacze na szynie SFX.
## main.gd tworzy jeden węzeł i woła `SoundFx.click()` / `SoundFx.notify()` z dowolnego miejsca.
## Gdy węzła nie ma (testy logiki), wywołania nic nie robią. Dźwięk nie wpływa na logikę gry ani bitwy.

const BUS := "SFX"
## Próbki wczytywane w `_ready` (bez preload: paczka weryfikatora ma tylko skrypty, bez assets/).
const CLICK_PATH := "res://assets/sfx/click.wav"
const NOTIFY_PATH := "res://assets/sfx/notify.wav"
## Szybkie kliki nakładają się zamiast się ucinać.
const CLICK_POLYPHONY := 4
## Kilka komunikatów w krótkim odstępie (np. dwie budowy w jednej klatce) daje jeden dźwięk.
const NOTIFY_GAP_MS := 600

## Węzeł w drzewie, do którego trafiają statyczne wywołania.
static var current: SoundFx = null

## Przełącznik Dźwięk: wł./wył. w Ustawieniach (profil gracza).
var enabled := true
## Licznik odtworzeń (do testów).
var clicks := 0
var notifies := 0

var _last_notify_ms := -NOTIFY_GAP_MS
var _click: AudioStreamPlayer
var _notify: AudioStreamPlayer


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	var bus := ensure_bus()
	_click = _player(load(CLICK_PATH) as AudioStream, bus, CLICK_POLYPHONY)
	_notify = _player(load(NOTIFY_PATH) as AudioStream, bus, 1)


func _player(stream: AudioStream, bus: String, polyphony: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.max_polyphony = polyphony
	add_child(p)
	return p


## Szyna SFX (do późniejszej regulacji głośności) tworzona w kodzie, bez pliku układu szyn.
static func ensure_bus() -> String:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
	return BUS


## Klik przycisku: każde zadziałanie przycisku (puszczenie palca na tym samym przycisku).
static func click() -> void:
	if current != null:
		current.play_click()


## Powiadomienie: koniec budowy, badania, szkolenia, raport z bitwy, atak na zamek.
static func notify() -> void:
	if current != null:
		current.play_notify(Time.get_ticks_msec())


## Czy zagrać klik. Zwraca true, gdy dźwięk poszedł.
func play_click() -> bool:
	if not enabled:
		return false
	clicks += 1
	if _click != null:
		_click.play()
	return true


## Czy zagrać powiadomienie o czasie `now_ms` (ms od startu gry). Zwraca true, gdy dźwięk poszedł.
func play_notify(now_ms: int) -> bool:
	if not enabled or now_ms - _last_notify_ms < NOTIFY_GAP_MS:
		return false
	_last_notify_ms = now_ms
	notifies += 1
	if _notify != null:
		_notify.play()
	return true
