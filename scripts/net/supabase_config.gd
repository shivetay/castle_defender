class_name SupabaseConfig
extends RefCounted
## Adres projektu Supabase i klucz publishable (#22) z pliku `res://config/supabase.json`.
## Pliku nie ma w repo (`.gitignore`, zasada „nie commituj kluczy Supabase”): lokalnie tworzy go
## właścicielka według `config/supabase.example.json`, a przy eksporcie APK workflow zapisuje go
## ze zmiennych repozytorium. Bez pliku albo z nieprawidłowym kluczem gra działa offline.
## Klient przyjmuje wyłącznie klucz publishable; klucz serwera (`sb_secret_…`, JWT z rolą
## `service_role`) i dawne klucze JWT są odrzucane, nawet gdyby trafiły do pliku.

const PATH := "res://config/supabase.json"

var url := ""
var key := ""
## Identyfikator klienta OAuth typu Web z Google Cloud (#292): publiczny, trafia do tokenu ID jako `aud`
## i musi być na liście klientów dostawcy Google w Supabase. Pusty: logowanie Google niedostępne.
var google_web_client_id := ""


static func load_from(path: String = PATH) -> SupabaseConfig:
	if not FileAccess.file_exists(path):
		return SupabaseConfig.new()
	return parse(FileAccess.get_file_as_string(path))


static func parse(text: String) -> SupabaseConfig:
	var c := SupabaseConfig.new()
	var data: Variant = parse_json(text)
	if data is Dictionary:
		var d := data as Dictionary
		c.url = str(d.get("url", "")).strip_edges().trim_suffix("/")
		c.key = str(d.get("publishable_key", "")).strip_edges()
		var client_id := str(d.get("google_web_client_id", "")).strip_edges()
		c.google_web_client_id = client_id if is_google_client_id(client_id) else ""
	return c


## Czy da się połączyć: adres HTTPS i klucz, który wolno mieć w kliencie.
func is_ready() -> bool:
	return url.begins_with("https://") and url.length() > 8 and is_client_key(key)


## Klucz dozwolony w kliencie: tylko publishable (`sb_publishable_…`), tak samo jak w kroku CI.
## Dawnych kluczy JWT nie przyjmujemy, więc klucz `service_role` w tej postaci też nie przejdzie.
static func is_client_key(k: String) -> bool:
	return k.begins_with("sb_publishable_") and k.length() > 15


## Publiczny identyfikator klienta OAuth (`….apps.googleusercontent.com`); sekret klienta
## (`GOCSPX-…`) i inne teksty odpadają, nawet gdyby trafiły do pliku.
static func is_google_client_id(id: String) -> bool:
	return id.ends_with(".apps.googleusercontent.com") and id.length() > 27 and not id.contains(" ")


## JSON bez wpisów w logu przy błędzie (odpowiedzi serwera i pliki nie trafiają do logów); null, gdy zepsuty.
static func parse_json(text: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(text) == OK else null
