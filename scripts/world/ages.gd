class_name Ages
extends RefCounted
## Epoki, przejście między nimi (#34) i rok na pasku. Rok nie płynie sam: wynika z epoki Dworu,
## czyli z rozwoju zamku.
##
## Poziomy budynków liczą się narastająco przez epoki: poziomy 1–5 to epoka I, 6–10 to epoka II,
## 11–15 to epoka III, 16–20 to epoka IV, 21–25 to epoka V,
## 26–30 to epoka VI (na ekranie „poziom 1/5, epoka II”, ADR 0022, ADR 0060, ADR 0126, ADR 0182). Budynek wchodzi do epoki II dopiero z poziomu 5, bo kolejny
## poziom po 5 to 6, czyli poziom 1 epoki II. Tak nic nie ginie przy przejściu: zamek, budynki i ich
## poziomy zostają, a premie rosną dalej z poziomem (`bonus_level`, #262).
## Dwór ma jeden poziom na epokę (ADR 0123): stoi zawsze na ostatnim poziomie swojej epoki (5, 10, 15, 20, 25, 30), więc
## budynki rosną w epoce do 5, a poziom następnej epoki blokuje dopiero Dwór. Epoka zamku to epoka Dworu:
## przebudowa Dworu z 5 na 10 jest przejściem I → II, z 10 na 15 przejściem II → III, z 15 na 20 przejściem
## III → IV, z 20 na 25 przejściem IV → V, a z 25 na 30 przejściem V → VI; każda wymaga technologii kluczowych z TRANSITION_TECHS.

const NAMES: Array[String] = ["Epoka I", "Epoka II", "Epoka III", "Epoka IV", "Epoka V", "Epoka VI"]
## Liczba epok w grze: I–IV, a epoki V (#956, ADR 0126) i VI (#1084, ADR 0182) jako szkielet.
const COUNT := 6
## Poziomy budynku w jednej epoce.
const LEVELS_PER_AGE := 5
## Najwyższy poziom narastająco (poziom 5 ostatniej epoki).
const MAX_TOTAL_LEVEL := LEVELS_PER_AGE * COUNT
## Epoki otwarte dla gracza: I–IV. Epoka V jest zamknięta do 06.01.2027 (decyzja właścicielki), a VI w budowie (#1084),
## więc przebudowy Dworu na V nie da się zlecić, choć gracz ma już O14. Otwarcie epoki podnosi OPEN_COUNT razem z migracją,
## która podnosi `private.open_ages`: serwer odrzuca Dwór zamkniętej epoki (ADR 0182), a fale po samouczku dochodzą do nowej
## epoki (PveWaves.open_ages, ADR 0141).
const OPEN_COUNT := 4
## Najwyższy poziom Dworu, który gracz może zbudować: koniec ostatniej otwartej epoki (20).
const MAX_OPEN_LEVEL := LEVELS_PER_AGE * OPEN_COUNT
## Rok na pasku dla każdej epoki: pierwszy rok epoki (ADR 0123). Epoka II to zamek drewniano-ziemny (od 1050),
## epoka III zamek murowany (od 1230, ADR 0022), epoka IV zamek późnogotycki (od 1430, ADR 0060), epoka V twierdza
## bastionowa (od 1580, ADR 0126), epoka VI system fortów (od 1730, ADR 0182).
const YEARS: Array[int] = [550, 1050, 1230, 1430, 1580, 1730]
## Technologie kluczowe (★) wymagane do przejścia z epoki `i` do `i + 1`. I → II (decyzja właścicielki,
## #34): po jednej z Obrony i Ataku i dwie z Gospodarki: O1 Sypanie kopców, G1 Karczowanie lasu, A7 Strzemię
## i G30 Kopalnia złota (#1036, ADR 0148). G30 sprawdza się tylko przy przejściu, którego zamek jeszcze nie zrobił:
## zamek już w epoce II nie traci jej bez G30 (serwer: `private.locked_new_building`). II → III (ADR 0022): G6 Zaprawa wapienna
## i G31 Złotnictwo (#1038, ADR 0148, tak samo tylko przy przejściu, którego zamek jeszcze nie zrobił). III → IV (ADR 0060): A12 Proch
## strzelniczy i G32 Mennica (#1039, ADR 0148, też tylko przy przejściu, którego zamek jeszcze nie zrobił).
## IV → V (ADR 0126): O14 Szkoła włoska i G33 Bankowość (#1040, ADR 0148, też tylko przy przejściu, którego zamek jeszcze
## nie zrobił). V → VI (ADR 0182): O19 System fortów zewnętrznych i G15 Bank i weksle (też tylko przy przejściu, którego
## zamek jeszcze nie zrobił).
const TRANSITION_TECHS: Array = [["O1", "G1", "A7", "G30"], ["G6", "G31"], ["A12", "G32"], ["O14", "G33"], ["O19", "G15"]]


## Epoka poziomu narastającego (0 = epoka I). Plac budowy (poziom 0) liczy się jako epoka I.
static func of_level(level: int) -> int:
	if level < 1:
		return 0
	@warning_ignore("integer_division")
	return clampi((level - 1) / LEVELS_PER_AGE, 0, COUNT - 1)


## Poziom w obrębie epoki, 1–5 (0 dla placu budowy).
static func local_level(level: int) -> int:
	if level < 1:
		return 0
	return clampi(level, 1, MAX_TOTAL_LEVEL) - of_level(level) * LEVELS_PER_AGE


## Poziom narastający z epoki i poziomu w niej (odwrotność of_level/local_level).
static func total_level(age: int, local: int) -> int:
	return clampi(age, 0, COUNT - 1) * LEVELS_PER_AGE + clampi(local, 1, LEVELS_PER_AGE)


## Poziom, od którego liczą się premie budynku (produkcja, limity, wytrzymałość): poziomy epok II i III
## dokładają własne premie (#262, ADR 0009, ADR 0022), więc to poziom narastająco, najwyżej MAX_TOTAL_LEVEL.
## Serwer (private.castle_buildings) obcina poziom tak samo, więc limity armii zgadzają się z nim.
static func bonus_level(level: int) -> int:
	return clampi(level, 0, MAX_TOTAL_LEVEL)


## Czy budowa poziomu `level` przenosi budynek do nowej epoki (poziom 1 epoki II itd.).
static func is_age_step(level: int) -> bool:
	return level > LEVELS_PER_AGE and local_level(level) == 1


## Ostatni poziom epoki poziomu `level` (5, 10, 15, 20, 25, 30): poziom Dworu w tej epoce (ADR 0123). Plac budowy
## (poziom 0) liczy się jako epoka I.
static func age_end(level: int) -> int:
	return total_level(of_level(level), LEVELS_PER_AGE)


## Technologie wymagane do przejścia z epoki `age` do następnej (pusta lista poza zakresem).
static func transition_techs(age: int) -> Array[String]:
	var out: Array[String] = []
	if age >= 0 and age < TRANSITION_TECHS.size():
		out.assign(TRANSITION_TECHS[age] as Array)
	return out


## Czego brakuje do przejścia z epoki zamku do następnej: technologii kluczowych (Dwór stoi zawsze
## na ostatnim poziomie epoki, ADR 0123). Pusta lista znaczy, że przebudowę Dworu można zlecić.
## Napisy po polsku, do karty Dworu.
static func transition_missing(manor_level: int, research: Research) -> PackedStringArray:
	var out: PackedStringArray = []
	var age := of_level(manor_level)
	if age >= COUNT - 1:
		out.append(Lang.t("Ostatnia epoka"))
		return out
	if age >= OPEN_COUNT - 1:
		out.append(locked_text(age + 1))
		return out
	for code in transition_techs(age):
		if research == null or not research.is_done(code):
			out.append("%s %s" % [code, TechTree.tech_name(code)])
	return out


## Napis zamkniętej epoki `age`, np. „Epoka V wkrótce” na karcie Dworu IV.
static func locked_text(age: int) -> String:
	return Lang.t("%s wkrótce") % age_name(age)


## Czy przebudowę Dworu na następną epokę można zlecić.
static func can_advance(manor_level: int, research: Research) -> bool:
	return transition_missing(manor_level, research).is_empty()


## Rok epoki `age` na pasku (pierwszy rok epoki).
static func year(age: int) -> int:
	return YEARS[clampi(age, 0, YEARS.size() - 1)]


## Napis epoki, np. „Epoka II”.
static func age_name(age: int) -> String:
	return Lang.t(NAMES[clampi(age, 0, NAMES.size() - 1)])


## Napis na pasku, np. „Epoka I · 550 r.”.
static func label(age: int) -> String:
	return "%s · %d r." % [age_name(age), year(age)]


## Napis na pasku dla poziomu Dworu liczonego narastająco.
static func label_for_manor(manor_total_level: int) -> String:
	return label(of_level(manor_total_level))


## Krótki poziom do kolejki i list, np. „3” w epoce I, „II.2” w epoce II i „III.1” w epoce III.
static func short_level(level: int) -> String:
	if of_level(level) == 0:
		return str(maxi(level, 0))
	return "%s.%d" % [TechTree.AGE_NUMERALS[of_level(level)], local_level(level)]


## Stan poziomu na karcie budynku, np. „poziom 3/5” albo „poziom 1/5, epoka II”.
static func level_status(level: int) -> String:
	var text := Lang.t("poziom %d/%d") % [local_level(level), LEVELS_PER_AGE]
	if of_level(level) > 0:
		text += Lang.t(", epoka %s") % TechTree.AGE_NUMERALS[of_level(level)]
	return text
