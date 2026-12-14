class_name GoogleSignIn
extends Node
## Logowanie kontem Google na Androidzie (#292, ADR 0032). Opakowuje wtyczkę DunholdGoogle (singleton
## z AAR, addons/dunhold_google), która pokazuje systemowy wybór konta (Credential Manager) i oddaje
## token ID Google. Wtyczki nie ma na komputerze, w testach ani w eksporcie bez AAR, a bez identyfikatora
## klienta Web (`SupabaseConfig.google_web_client_id`) nie da się poprosić o token: wtedy
## `is_available()` jest false i Ustawienia mówią, że logowanie działa w grze na Androidzie.
## Tokenu nie logujemy i nie zapisujemy: od razu idzie do Supabase Auth (`SupabaseClient.link_google`).

## Google oddał token ID (z nonce z `sign_in`).
signal succeeded(id_token: String)
## Logowanie się nie udało: wynik dla gracza (GoogleAuth.Result) i szczegół z wtyczki
## (GoogleAuth.detail_from_plugin, pusty, gdy wtyczki nie ma).
signal failed(result: int, detail: String)

const SINGLETON := "DunholdGoogle"

var client_id := ""
var _plugin: Object
var _pending := false


func _ready() -> void:
	if Engine.has_singleton(SINGLETON):
		_plugin = Engine.get_singleton(SINGLETON)
		_plugin.connect("sign_in_succeeded", _on_succeeded)
		_plugin.connect("sign_in_failed", _on_failed)


func is_available() -> bool:
	return _plugin != null and not client_id.is_empty()


## Prosi Google o token ID; `hashed_nonce` to GoogleAuth.hashed_nonce surowego nonce.
func sign_in(hashed_nonce: String) -> void:
	if not is_available():
		failed.emit(GoogleAuth.Result.UNAVAILABLE, "")
		return
	_pending = true
	_plugin.call("sign_in", client_id, hashed_nonce)


## Czy systemowy wybór konta czeka na gracza (wtedy gra nie zmienia ikony, ADR 0155).
func pending() -> bool:
	return _pending


func _on_succeeded(id_token: String) -> void:
	_pending = false
	succeeded.emit(id_token)


func _on_failed(raw: String) -> void:
	_pending = false
	failed.emit(GoogleAuth.result_from_plugin(raw), GoogleAuth.detail_from_plugin(raw))
