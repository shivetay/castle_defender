class_name PlayerTitles
extends RefCounted
## Tytuły gracza (#1292, ADR 0208): kosmetyka pod imieniem władcy, bez wpływu na statystyki. Id jak w katalogu
## `cosmetic_items` (rodzaj `player_title`): 0..5 ligowe (id = liga, przyznaje rozliczenie sezonu razem z tytułami
## niższych lig), 100+ specjalne (od admina; Pionier także za Sezon 1). To co innego niż tytuł ligi „Złoty”/„Cesarski”
## przed nickiem (ADR 0108, Showcase.title_league).

## Bez tytułu (brak klucza w pokazie, wiersz „Bez tytułu” na liście).
const NONE := -1
## Pierwsze id tytułów specjalnych.
const SPECIAL_FIRST := 100

## Tytuły ligowe, indeks = liga (0 Drewniana..5 Cesarska).
const LEAGUE_NAMES: Array[String] = [
	"Pan Palisady", "Kamieniarz Grodu", "Żelazna Brama", "Postrach Oblężeń", "Złoty Kasztelan", "Władca Twierdz",
]
## Tytuły specjalne, indeks = id - SPECIAL_FIRST: Wielki Tester, Pionier, Kronikarz.
const SPECIAL_NAMES: Array[String] = ["Wielki Tester", "Pionier", "Kronikarz"]
## Warunek tytułu ligowego na szarym wierszu niezdobytego tytułu.
const LEAGUE_CONDITION := "Sezon w lidze %s"


## Czy klient zna tytuł `id` (umie podać nazwę).
static func valid(id: int) -> bool:
	return (id >= 0 and id < LEAGUE_NAMES.size()) \
			or (id >= SPECIAL_FIRST and id < SPECIAL_FIRST + SPECIAL_NAMES.size())


static func is_league(id: int) -> bool:
	return id >= 0 and id < LEAGUE_NAMES.size()


## Nazwa tytułu w języku gracza; pusta dla nieznanego id.
static func title_name(id: int) -> String:
	if is_league(id):
		return Lang.t(LEAGUE_NAMES[id])
	if valid(id):
		return Lang.t(SPECIAL_NAMES[id - SPECIAL_FIRST])
	return ""


## Warunek zdobycia tytułu ligowego; pusty dla specjalnych (tych nie widać przed nadaniem).
static func condition(id: int) -> String:
	if not is_league(id):
		return ""
	return Lang.t(LEAGUE_CONDITION) % Lang.t(SeasonLadder.NAMES_GEN[id])


## Lista wierszy zakładki „Tytuły”: [id, posiadany]. Najpierw „Bez tytułu” (NONE), potem posiadane znane tytuły
## rosnąco, na końcu niezdobyte ligowe. Specjalnych, których gracz nie ma, nie widać.
static func rows(owned: Array[int]) -> Array[Vector2i]:
	var out: Array[Vector2i] = [Vector2i(NONE, 1)]
	for id in owned:
		if valid(id):
			out.append(Vector2i(id, 1))
	for id in LEAGUE_NAMES.size():
		if not owned.has(id):
			out.append(Vector2i(id, 0))
	return out
