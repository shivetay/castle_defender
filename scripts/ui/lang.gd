class_name Lang
## Tłumaczenie napisów (#64): kluczem jest polski tekst, a angielski leży w `res://localization/strings.csv`
## (import Godota do `strings.en.translation`, ładowany przez Lang.load_translations). Po polsku zwraca tekst bez zmian; brak tłumaczenia EN daje polski,
## nigdy surowy klucz. Język ustawia GameLanguage.apply przy starcie gry (zmiana działa po restarcie).

## Przedrostek klucza skrótu (kafelki, kolejka): skrót PL bywa taki sam jak pełna nazwa albo inny napis
## („Kamień” to surowiec i skrót Kamieniołomu), a po angielsku jest inny.
const SHORT_PREFIX := "skrót:"

## Tłumaczenie EN z importu `localization/strings.csv`.
const EN_PATH := "res://localization/strings.en.translation"

## Bieżący język: kod z GameLanguage.CODES. Domyślnie polski, więc testy i gra bez wyboru widzą PL.
static var locale := "pl"
static var _en: Translation


## Wczytuje tłumaczenie EN do TranslationServer (raz). Bez pliku gra zostaje po polsku.
static func load_translations() -> void:
	if _en != null:
		return
	_en = load(EN_PATH) as Translation
	if _en == null:
		push_warning("Brak tłumaczenia EN")
		return
	TranslationServer.add_translation(_en)


## Napis w bieżącym języku.
static func t(pl: String) -> String:
	if locale == "pl" or pl.is_empty():
		return pl
	var core := pl.strip_edges()
	if core != pl:
		# spacje na brzegach („Łup z ataku: ”) zostają, a klucz w CSV jest bez nich
		var at := pl.find(core)
		return pl.left(at) + t(core) + pl.substr(at + core.length())
	var out := String(TranslationServer.translate(pl))
	return out if not out.is_empty() else pl


## Skrót w bieżącym języku; bez osobnego skrótu EN tłumaczy jak pełną nazwę.
static func short(pl: String) -> String:
	if locale == "pl" or pl.is_empty():
		return pl
	var key := SHORT_PREFIX + pl
	var out := String(TranslationServer.translate(key))
	return out if out != key and not out.is_empty() else t(pl)


## Czy napis ma tłumaczenie EN w pliku (testy kompletności).
static func has_en(key: String) -> bool:
	load_translations()
	return _en != null and not String(_en.get_message(key)).is_empty()
