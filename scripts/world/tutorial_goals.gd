class_name TutorialGoals
extends RefCounted
## Prowadzenie gracza do 5 fal samouczka (#185): krótka lista celów w kolejności, w jakiej są potrzebne.
## Kolejny cel to pierwszy niespełniony z tych, które dotyczą fali, przed którą stoi gracz (i wcześniejszych);
## gdy wszystkie są spełnione, celem jest Oblężenie. Po 5. fali prowadzenie się kończy.
##
## Pierwsze 10 minut (#57, ADR 0142) to najkrótsza droga przez całą grę: wojsko z Kwater, pierwszy łańcuch
## produkcji (A39, Drzewcarz, Toporniki), zadanie obrony na ekranie Obrona i fala 1, a po niej pierwsza Wyprawa
## na zamek-bota. Dalej ścieżka wynika z obrony, z którą fale się wygrywa (PveWaves.EXPECTED_DEFENCE): łucznicy
## z Chaty myśliwego, Cięciwiarza, Łukmistrza, Strzałmistrza i Strzelnicy oraz brama z palisadą (fala 4)
## i oszczepnicy (fala 5). Nic nie blokuje Oblężenia ani Wyprawy: cele tylko podpowiadają. Stan liczy się z gry
## (zdobyte zamki-boty potwierdza serwer), więc nie trzeba go zapisywać.

## Rodzaje sprawdzeń celu (tylko w kodzie, nie trafiają do zapisu).
enum Check { BUILT, RESEARCHED, ARMY, UNIT, WALLS, DEFENCE, BOTS }

## [przed falą (0 = pierwsza), rodzaj sprawdzenia, parametr, ilość, tekst]. Parametr: rodzaj budynku,
## kod technologii albo jednostka. Armia i jednostki liczą się w ludziach (#862, ADR 0121): 90 żołnierzy to 6 Chłopów
## (lekka, 15 na miejsce), 60 Toporników to 4 miejsca, 80 Łuczników też 4 miejsca (20 na miejsce). Obrona liczy
## oddziały armii z zadaniem ustawionym na ekranie Obrona, a Wyprawa zamki-boty zdobyte po kolei (bots_beaten).
## Opcjonalny 6. element (review #1017): przed którą falą cel obowiązuje gracza, który zaliczył już falę 1. Cele
## przeniesione do pierwszych 10 minut (#57) nie cofają go: łańcuch Drzewcarza wraca na falę 3, jak przed #57,
## a zadanie obrony (PveWaves.COUNT) już go nie dotyczy.
const GOALS: Array = [
	[0, Check.BUILT, BuildingTypes.Kind.BARRACKS, 1, "Postaw Kwatery (Buduj, Wojsko)"],
	[0, Check.ARMY, 0, 90, "Wyszkol 90 żołnierzy (Wojsko)"],
	[0, Check.RESEARCHED, "A39", 1, "Zbadaj A39 Drzewcarstwo (Badania)", 2],
	[0, Check.BUILT, BuildingTypes.Kind.POLEARM, 1, "Postaw Drzewcarza (Buduj, Wytwórcy)", 2],
	[0, Check.UNIT, UnitTypes.Unit.AXE_WARRIOR, 60, "Wyszkol 60 Toporników", 2],
	[0, Check.DEFENCE, 0, 1, "Daj oddziałowi zadanie (Obrona)", PveWaves.COUNT],
	[1, Check.BOTS, 0, 1, "Zdobądź 1. zamek (Stróża, proporzec Wyprawy)"],
	[1, Check.ARMY, 0, 150, "Wyszkol 150 żołnierzy (Wojsko)"],
	[3, Check.RESEARCHED, "G18", 1, "Zbadaj G18 Łowiectwo (Badania)"],
	[3, Check.BUILT, BuildingTypes.Kind.HUNTER, 1, "Postaw Chatę łowczego"],
	[3, Check.RESEARCHED, "A40", 1, "Zbadaj A40 Cięciwy ze ścięgien"],
	[3, Check.BUILT, BuildingTypes.Kind.BOWSTRING, 1, "Postaw Cięciwiarza"],
	[3, Check.RESEARCHED, "A41", 1, "Zbadaj A41 Łukmistrzostwo"],
	[3, Check.BUILT, BuildingTypes.Kind.BOWYER, 1, "Postaw Łukmistrza"],
	[3, Check.RESEARCHED, "A42", 1, "Zbadaj A42 Strzałmistrzostwo"],
	[3, Check.BUILT, BuildingTypes.Kind.FLETCHER, 1, "Postaw Grotnika"],
	[3, Check.RESEARCHED, "A44", 1, "Zbadaj A44 Ćwiczenia strzeleckie"],
	[3, Check.BUILT, BuildingTypes.Kind.ARCHERY_RANGE, 1, "Postaw Plac łuczniczy"],
	[3, Check.UNIT, UnitTypes.Unit.ARCHER, 80, "Wyszkol 80 Łuczników"],
	[3, Check.BUILT, BuildingTypes.Kind.GATE, 1, "Postaw bramę na drodze do donżonu"],
	[3, Check.WALLS, 0, 4, "Postaw 4 odcinki ostrokołu przy wrotach"],
	[4, Check.UNIT, UnitTypes.Unit.AXE_WARRIOR, 150, "Wyszkol 150 Toporników"],
	[4, Check.UNIT, UnitTypes.Unit.ARCHER, 120, "Wyszkol 120 Łuczników"],
	[4, Check.UNIT, UnitTypes.Unit.JAVELINEER, 90, "Wyszkol 90 Oszczepników"],
]
## Cel pierwszej Wyprawy (indeks w GOALS): jego wskazania prowadzą przez Stróżę do ataku (TutorialHints).
const GOAL_FIRST_BOT := 6
## Cel Check.WALLS u wikinga, który nie ma ostrokołu (ADR 0192).
const VIKING_WALLS_TEXT := "Postaw 4 odcinki wału przy wrotach"
## Cele z jednostką, która ma u władcy inną nazwę (#1214, #1354, UnitLook.RULER_NAMES): tekst celu → tekst u wikinga
## albo u Mieszka. Jednostek Jana samouczek nie zna.
const VIKING_UNIT_TEXTS: Dictionary[String, String] = {
	"Wyszkol 60 Toporników": "Wyszkol 60 Berserków",
	"Wyszkol 150 Toporników": "Wyszkol 150 Berserków",
	"Wyszkol 90 Oszczepników": "Wyszkol 90 Drengów",
}
const MIESZKO_UNIT_TEXTS: Dictionary[String, String] = {
	"Wyszkol 60 Toporników": "Wyszkol 60 Wojów",
	"Wyszkol 150 Toporników": "Wyszkol 150 Wojów",
}
const MOLAY_UNIT_TEXTS: Dictionary[String, String] = {
	"Wyszkol 60 Toporników": "Wyszkol 60 Giermków",
	"Wyszkol 150 Toporników": "Wyszkol 150 Giermków",
}
const JUNGINGEN_UNIT_TEXTS: Dictionary[String, String] = {
	"Wyszkol 60 Toporników": "Wyszkol 60 Knechtów",
	"Wyszkol 150 Toporników": "Wyszkol 150 Knechtów",
}
const RULER_UNIT_TEXTS: Dictionary[String, Dictionary] = {
	Rulers.JARL: VIKING_UNIT_TEXTS,
	Rulers.KONUNG: VIKING_UNIT_TEXTS,
	Rulers.MIESZKO: MIESZKO_UNIT_TEXTS,
	Rulers.MOLAY: MOLAY_UNIT_TEXTS,
	Rulers.JUNGINGEN: JUNGINGEN_UNIT_TEXTS,
}


## Komunikat po wygranej 5. fali: koniec samouczka z nagrodą (i poległymi z rannymi, #108), jak inne fale
## (review #189).
static func done_message(reward: Array[int], fallen: int, healed: int = 0) -> String:
	if reward.is_empty():  # ostatnia fala poza serwerem (#288): bez nagrody
		if fallen > 0:
			return Lang.t("Koniec samouczka, %s. Bez nagrody") % Hud.fallen_text(fallen, healed)
		return Lang.t("Samouczek ukończony bez gońca: bez nagrody")
	if fallen > 0:
		return Lang.t("Koniec samouczka, %s. +%s") % [Hud.fallen_text(fallen, healed), Hud.cost_text(reward)]
	return Lang.t("Samouczek ukończony! +%s") % Hud.cost_text(reward)


## Indeks bieżącego celu w GOALS albo -1, gdy celem jest Oblężenie (albo samouczek jest skończony).
## `defense` i `bots_beaten`: ustawienia obrony i zdobyte zamki-boty (cele Obrona i Wyprawa, #57).
static func current(cleared: int, grid: BuildGrid, research: Research, recruitment: Recruitment,
		defense: DefensePlan = null, bots_beaten: int = 0) -> int:
	if cleared >= PveWaves.COUNT:
		return -1
	for i in GOALS.size():
		var g: Array = GOALS[i]
		if wave_of(g, cleared) > cleared:
			continue
		if not is_met(g, grid, research, recruitment, defense, bots_beaten):
			return i
	return -1


## Przed którą falą (0 = pierwsza) cel `g` obowiązuje gracza, który zaliczył `cleared` fal.
static func wave_of(g: Array, cleared: int) -> int:
	return int(g[5]) if cleared >= 1 and g.size() > 5 else int(g[0])


## Tekst celu na pasku HUD; pusty, gdy samouczek się skończył.
static func text(cleared: int, grid: BuildGrid, research: Research, recruitment: Recruitment,
		defense: DefensePlan = null, bots_beaten: int = 0) -> String:
	if cleared >= PveWaves.COUNT:
		return ""
	var i := current(cleared, grid, research, recruitment, defense, bots_beaten)
	if i < 0:
		return Lang.t("Stróża: Oblężenie, fala %d z %d") % [cleared + 1, PveWaves.COUNT]
	return goal_text(GOALS[i] as Array, grid)


## Tekst celu `g` w zamku `grid`: wiking stawia wał zamiast ostrokołu (#1213), a władcy ze stylem
## mają własne nazwy jednostek (#1214, #1354).
static func goal_text(g: Array, grid: BuildGrid) -> String:
	var text := g[4] as String
	if Rulers.is_viking(grid.ruler) and int(g[1]) == Check.WALLS:
		return Lang.t(VIKING_WALLS_TEXT)
	var texts := RULER_UNIT_TEXTS.get(grid.ruler, {}) as Dictionary
	return Lang.t(texts.get(text, text) as String)


static func is_met(g: Array, grid: BuildGrid, research: Research, recruitment: Recruitment,
		defense: DefensePlan = null, bots_beaten: int = 0) -> bool:
	var need := int(g[3])
	match int(g[1]):
		Check.BUILT:
			return grid.has_built(int(g[2]))
		Check.RESEARCHED:
			return research != null and research.is_done(g[2] as String)
		Check.ARMY:
			return recruitment.army_men() >= need
		Check.UNIT:
			return recruitment.men_of(int(g[2])) >= need
		Check.WALLS:
			var n := 0
			for id: int in grid.kinds:
				if BuildingTypes.is_wall(grid.kinds[id]) and grid.levels[id] >= 1:
					n += 1
			return n >= need
		Check.DEFENCE:
			return defense != null and ordered_squads(defense, recruitment) >= need
		Check.BOTS:
			return bots_beaten >= need
	return true


## Ile oddziałów armii ma zadanie ustawione na ekranie Obrona (zadania rozwiązanych oddziałów się nie liczą).
static func ordered_squads(defense: DefensePlan, recruitment: Recruitment) -> int:
	var n := 0
	for id: int in defense.orders:
		if recruitment.squad(id) != null:
			n += 1
	return n
