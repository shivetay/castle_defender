class_name RulerPerks
extends RefCounted
## Perki władcy z technologii (#308, ADR 0002; epoka III #39, ADR 0054; epoka IV #644, ADR 0203; notatka Władca
## i generałowie). Perka nie wybiera się z listy: odblokowuje go badanie. Perki tworzą 4 linie z poziomami, po jednej
## technologii na poziom (LINES), w gałęzi kategorii perka. Poziom 1 jest w epoce I, poziom 2 w epoce II, poziom 3
## w epoce III, a poziom 4 w epoce IV; każdy wymaga poprzedniego. Pierwsza zbadana (albo badana) technologia
## perkowa wybiera linię na stałe: technologie pozostałych linii są zablokowane we wszystkich epokach
## (Research.Result.RULER_PERK_LOCKED).
##
## Zamiana (#39): S14 Kancelaria władcy (epoka III) odblokowuje dwa silniejsze perki z jednym poziomem
## (SWAP_LINES: A63 Wódz-uzdrowiciel, O29 Pan na zamku). Zbadany perk zamiany zastępuje perk z linii na stałe:
## badania linii zostają, ale nie działają, a wszystkie linie i drugi perk zamiany są zablokowane. Zamiana
## perka z linii kosztuje SWAP_GOLD złota (doliczane do kosztu badania, Research.cost_of); zamek bez perka
## bierze perk zamiany bez opłaty.
##
## Działa najwyższy poziom wybranej linii, nie wyższy niż epoka zamku. Stan perka (Perk) to linia
## z poziomem: CONQUEROR, LOOTER, SIEGER i BREAKER to poziomy 1–4 linii Zdobywcy (każdy dokłada efekt do
## poprzedniego), STEWARD, STEWARD_2, STEWARD_3 i STALWART linii Gospodarza grodu, THRIFTY, BUILDER, MERCHANT
## i SCHOLAR linii Gospodarnego, BELOVED, BELOVED_2, BELOVED_3 i CHARISMA linii Ukochanego władcy, a HEALER i LORD
## to perki zamiany. Numery stanów zna serwer (migracje `*_ruler_perk_research.sql`, `*_ruler_perks_age_three.sql`,
## `*_ruler_perks_age_four.sql`): liczy perk z badań w zapisie zamku tak samo jak from_done. Zamek z technologiami
## z dwóch linii albo dwóch perków zamiany (np. z edycji zapisu) nie ma żadnego perka.
##
## Gdzie działają: Zdobywca, Łupieżca, Oblegający, Pogromca murów i Wódz-uzdrowiciel u atakującego
## (Battle.set_ruler_perk, łup z PvP liczy też `end_attack`), Gospodarz grodu, Ukochany władca i Pan na zamku
## u obrońcy (Battle.create_squads z BuildGrid.ruler_perk), Charyzma po obu stronach, Gospodarny w produkcji
## (Economy.rates), Budowniczy w czasie budowy (BuildQueue), Kupiec w złocie z botów i fal PvE
## (BattleResult.compute_loot, PveWaves.reward, liczy serwer), Uczony w czasie badań (Research.time_of), a tarczę
## Niezłomnego po przegranej obronie daje tylko serwer (`end_attack`). Perk wrodzony władcy (Rulers.innate_perk)
## to osobna pula, która dojdzie z nowymi władcami.

enum Perk { NONE = -1, CONQUEROR, LOOTER, STEWARD, THRIFTY, BUILDER, BELOVED, STEWARD_2, BELOVED_2, SIEGER, STEWARD_3,
		MERCHANT, BELOVED_3, HEALER, LORD, BREAKER, STALWART, SCHOLAR, CHARISMA }

## Nazwa i efekt stanu perka (indeks = Perk).
const NAMES: Array[String] = ["Zdobywca", "Łupieżca", "Gospodarz grodu", "Gospodarny", "Budowniczy",
		"Ukochany władca", "Gospodarz grodu II", "Ukochany władca II", "Oblegający", "Gospodarz grodu III", "Kupiec",
		"Ukochany władca III", "Wódz-uzdrowiciel", "Pan na zamku", "Pogromca murów", "Niezłomny", "Uczony", "Charyzma"]
const DESC: Array[String] = ["+10% obrażeń w ataku", "+10% obrażeń, +15% łupu z PvP", "Budynki +10% wytrz.",
		"+10% produkcji", "+10% produkcji, budowa -10% czasu", "+10 morale załogi", "Budynki +15% wytrz.",
		"+15 morale załogi", "Łupieżca, machiny +15% HP", "Budynki +20% wytrz.", "Budowniczy, +10% złota z PvE",
		"+20 morale załogi", "+10% obrażeń, leczenie", "Budynki +15%, +15 morale", "Oblegający, budynki +15% obrażeń",
		"Budynki +20%, tarcza 12 h", "Kupiec, badania -15% czasu", "+20 morale załogi, +10 w ataku"]

## Linie perków: technologie kolejnych poziomów (indeks = poziom - 1) i stany perka tych poziomów.
const LINES: Array = [["A60", "A61", "A62", "A65"], ["O23", "O24", "O28", "O31"], ["G25", "G26", "G27", "G34"],
		["U14", "U15", "U16", "U17"]]
const LINE_PERKS: Array = [[Perk.CONQUEROR, Perk.LOOTER, Perk.SIEGER, Perk.BREAKER],
		[Perk.STEWARD, Perk.STEWARD_2, Perk.STEWARD_3, Perk.STALWART],
		[Perk.THRIFTY, Perk.BUILDER, Perk.MERCHANT, Perk.SCHOLAR],
		[Perk.BELOVED, Perk.BELOVED_2, Perk.BELOVED_3, Perk.CHARISMA]]
const LINE_NAMES: Array[String] = ["Zdobywca", "Gospodarz grodu", "Gospodarny", "Ukochany władca"]

## Perki zamiany (#39): technologie (wymagają SWAP_TECH) i ich stany.
const SWAP_TECH := "S14"
const SWAP_CODES: Array[String] = ["A63", "O29"]
const SWAP_PERKS: Array[int] = [Perk.HEALER, Perk.LORD]
## Opłata w złocie za zamianę perka z linii na perk zamiany (TYMCZASOWA, ADR 0054).
const SWAP_GOLD := 500

## Miejsce na perk z technologii jest jedno (ADR 0054: bez kolejnych miejsc).
const SLOTS := 1

# --- Liczby do bitwy i gospodarki (poziom 2 TYMCZASOWY, ADR 0002) -------------------------------------
const CONQUEROR_DAMAGE_PERCENT := 110
const LOOTER_LOOT_PERCENT := 115
const STEWARD_HP_PERCENT := 110
const STEWARD_2_HP_PERCENT := 115
const THRIFTY_PRODUCTION_BONUS := 10
const BUILDER_TIME_PERCENT := 90
const BELOVED_MORALE := 10
const BELOVED_2_MORALE := 15
# --- Epoka III (#39, TYMCZASOWE, ADR 0054) --------------------------------------------------------------
## Oblegający: machiny (klasa inżynierii) atakującego +15% HP.
const SIEGER_HP_PERCENT := 115
const STEWARD_3_HP_PERCENT := 120
## Kupiec: złoto z łupu z zamku-bota i z nagrody za falę PvE +10%.
const MERCHANT_GOLD_PERCENT := 110
const BELOVED_3_MORALE := 20
## Wódz-uzdrowiciel: co HEALER_EVERY_S sekund bitwy każda żywa jednostka atakującego odzyskuje
## HEALER_HP_PERCENT % pełnej wytrzymałości (co najmniej 1), do pełnej.
const HEALER_EVERY_S := 2
const HEALER_HP_PERCENT := 1
## Pan na zamku: budynki +15% wytrzymałości i +15 morale załogi.
const LORD_HP_PERCENT := 115
const LORD_MORALE := 15
# --- Epoka IV (#644, TYMCZASOWE, ADR 0203) --------------------------------------------------------------
## Pogromca murów: oddziały atakującego zadają budynkom +15% obrażeń (po Zdobywcy).
const BREAKER_BUILDING_PERCENT := 115
## Niezłomny: budynki jak Gospodarz grodu III, a tarcza po przegranej obronie (strata od BattleResult.SHIELD_PERCENT)
## trwa STALWART_SHIELD_HOURS zamiast BattleResult.SHIELD_HOURS. Tarczę daje tylko serwer (`end_attack`).
const STALWART_HP_PERCENT := 120
const STALWART_SHIELD_HOURS := 12
## Uczony: badania zaczęte z perkiem trwają SCHOLAR_RESEARCH_PERCENT % czasu, w dół do pełnych sekund.
const SCHOLAR_RESEARCH_PERCENT := 85
## Charyzma: załoga jak Ukochany władca III, a oddziały atakującego +CHARISMA_ATTACK_MORALE morale na start bitwy.
const CHARISMA_MORALE := 20
const CHARISMA_ATTACK_MORALE := 10


static func count() -> int:
	return NAMES.size()


static func is_known(p: int) -> bool:
	return p >= 0 and p < count()


static func perk_name(p: int) -> String:
	return Lang.t(NAMES[p]) if is_known(p) else Lang.t("brak")


## Linia technologii perkowej `code` (0..LINES.size() - 1) albo -1, gdy to nie technologia linii.
static func line_of(code: String) -> int:
	for line in LINES.size():
		if (LINES[line] as Array).has(code):
			return line
	return -1


## Czy `code` to technologia perka zamiany (A63, O29).
static func is_swap(code: String) -> bool:
	return SWAP_CODES.has(code)


## Wszystkie technologie perkowe: linie i perki zamiany.
static func tech_codes() -> Array[String]:
	var out: Array[String] = []
	for line: Array in LINES:
		for code: String in line:
			out.append(code)
	out.append_array(SWAP_CODES)
	return out


## Linia wybrana przez zbadane technologie `done` i badanie w toku `active`: -1, gdy żadna, a -2, gdy
## więcej niż jedna (zapis spoza gry).
static func chosen_line(done: Dictionary, active: String = "") -> int:
	var found := -1
	for line in LINES.size():
		var used := (LINES[line] as Array).has(active)
		for code: String in LINES[line]:
			used = used or done.has(code)
		if not used:
			continue
		if found != -1:
			return -2
		found = line
	return found


## Perk zamiany zbadany albo badany: indeks w SWAP_CODES, -1, gdy żaden, a -2, gdy oba (zapis spoza gry).
static func chosen_swap(done: Dictionary, active: String = "") -> int:
	var found := -1
	for i in SWAP_CODES.size():
		if not done.has(SWAP_CODES[i]) and active != SWAP_CODES[i]:
			continue
		if found != -1:
			return -2
		found = i
	return found


## Czy technologię `code` blokuje już wybrana inna linia albo perk zamiany (badania `done` i w toku `active`).
## Po perku zamiany wszystkie linie są zablokowane; perk z linii zostawia otwarte perki zamiany (za opłatą).
static func is_locked(code: String, done: Dictionary, active: String = "") -> bool:
	var swap := chosen_swap(done, active)
	if is_swap(code):
		return swap == -2 or (swap >= 0 and SWAP_CODES[swap] != code)
	var line := line_of(code)
	if line < 0:
		return false
	if swap != -1:
		return true
	var chosen := chosen_line(done, active)
	return chosen != -1 and chosen != line


## Opłata w złocie za badanie `code` przy zbadanych `done`: SWAP_GOLD, gdy to perk zamiany, a zamek ma już
## technologię z linii (zamiana perka); inaczej 0.
static func swap_gold(code: String, done: Dictionary) -> int:
	return SWAP_GOLD if is_swap(code) and chosen_line(done) != -1 else 0


## Stan perka ze zbadanych technologii `done` w zamku z epoki `age`. Perk zamiany (od jego epoki) zastępuje
## linię; inaczej najwyższy poziom jednej linii, do którego zbadano wszystkie niższe, nie wyższy niż epoka.
## Tak samo czyta kopię zamku z serwera.
static func from_done(done: Dictionary, age: int) -> int:
	var swap := chosen_swap(done)
	if swap == -2:
		return Perk.NONE
	if swap >= 0:
		return SWAP_PERKS[swap] if TechTree.age(SWAP_CODES[swap]) <= age else Perk.NONE
	var line := chosen_line(done)
	if line < 0:
		return Perk.NONE
	var perk: int = Perk.NONE
	var codes: Array = LINES[line]
	for level in codes.size():
		var code: String = codes[level]
		if not done.has(code) or TechTree.age(code) > age:
			break
		perk = int(LINE_PERKS[line][level])
	return perk


static func from_research(research: Research, age: int) -> int:
	return from_done(research.done, age) if research != null else Perk.NONE


## Linia stanu perka `p` albo -1 (także dla perków zamiany).
static func line_of_perk(p: int) -> int:
	for line in LINE_PERKS.size():
		if (LINE_PERKS[line] as Array).has(p):
			return line
	return -1


# --- Efekty ------------------------------------------------------------------------------------------

## Zdobywca (wszystkie poziomy linii) i Wódz-uzdrowiciel: +10% obrażeń w ataku.
static func has_conqueror(p: int) -> bool:
	return p in [Perk.CONQUEROR, Perk.LOOTER, Perk.SIEGER, Perk.BREAKER, Perk.HEALER]


## Łupieżca (poziomy 2–4 linii Zdobywcy): +15% łupu z PvP.
static func has_looter(p: int) -> bool:
	return p in [Perk.LOOTER, Perk.SIEGER, Perk.BREAKER]


## Obrażenia oddziałów atakującego w budynki w procentach (Pogromca murów).
static func building_damage_percent(p: int) -> int:
	return BREAKER_BUILDING_PERCENT if p == Perk.BREAKER else 100


## Wytrzymałość budynków obrońcy w procentach (Gospodarz grodu, Pan na zamku).
static func steward_hp_percent(p: int) -> int:
	match p:
		Perk.STEWARD:
			return STEWARD_HP_PERCENT
		Perk.STEWARD_2:
			return STEWARD_2_HP_PERCENT
		Perk.STEWARD_3:
			return STEWARD_3_HP_PERCENT
		Perk.STALWART:
			return STALWART_HP_PERCENT
		Perk.LORD:
			return LORD_HP_PERCENT
	return 100


## Morale załogi obrońcy na start (Ukochany władca, Charyzma, Pan na zamku).
static func beloved_morale(p: int) -> int:
	match p:
		Perk.BELOVED:
			return BELOVED_MORALE
		Perk.BELOVED_2:
			return BELOVED_2_MORALE
		Perk.BELOVED_3:
			return BELOVED_3_MORALE
		Perk.CHARISMA:
			return CHARISMA_MORALE
		Perk.LORD:
			return LORD_MORALE
	return 0


## Morale oddziałów atakującego na start bitwy (Charyzma).
static func attack_morale(p: int) -> int:
	return CHARISMA_ATTACK_MORALE if p == Perk.CHARISMA else 0


## Wytrzymałość jednostki `unit` atakującego w procentach (Oblegający i Pogromca murów: machiny, klasa inżynierii).
static func attacker_hp_percent(unit: int, p: int) -> int:
	if (p == Perk.SIEGER or p == Perk.BREAKER) and UnitTypes.unit_class(unit) == UnitTypes.ENGINEERING:
		return SIEGER_HP_PERCENT
	return 100


## Czy atakujący leczy oddziały w bitwie (Wódz-uzdrowiciel).
static func heals(p: int) -> bool:
	return p == Perk.HEALER


## Ile wytrzymałości odzyskuje jednostka z pełną wytrzymałością `max_hp` przy jednym leczeniu.
static func heal_amount(max_hp: int) -> int:
	@warning_ignore("integer_division")
	return maxi(1, max_hp * HEALER_HP_PERCENT / 100)


## Premia do produkcji każdego surowca w punktach procentowych (Economy.rates): Gospodarny na wszystkich poziomach.
static func production_bonus(p: int) -> int:
	return THRIFTY_PRODUCTION_BONUS if p in [Perk.THRIFTY, Perk.BUILDER, Perk.MERCHANT, Perk.SCHOLAR] else 0


## Czas budowy w procentach (BuildQueue): Budowniczy (poziomy 2–4) skraca go o 10%, w dół do pełnych ms.
static func build_time_ms(duration_ms: int, p: int) -> int:
	if p not in [Perk.BUILDER, Perk.MERCHANT, Perk.SCHOLAR]:
		return duration_ms
	@warning_ignore("integer_division")
	return duration_ms * BUILDER_TIME_PERCENT / 100


## Łup z PvP z Łupieżcą (+15%, w dół), liczony tak samo jak limit w `end_attack`.
static func pvp_loot(amount: int, p: int) -> int:
	if not has_looter(p):
		return amount
	@warning_ignore("integer_division")
	return amount * LOOTER_LOOT_PERCENT / 100


## Złoto z łupu z zamku-bota albo z nagrody za falę PvE z Kupcem i Uczonym (+10%, w dół), jak `end_attack` i `end_wave`.
static func reward_gold(amount: int, p: int) -> int:
	if p != Perk.MERCHANT and p != Perk.SCHOLAR:
		return amount
	@warning_ignore("integer_division")
	return amount * MERCHANT_GOLD_PERCENT / 100


## Czas badania z Uczonym (-15%, w dół do pełnych sekund), jak serwer (`private.research_scholar_ms`).
static func research_time_ms(duration_ms: int, p: int) -> int:
	if p != Perk.SCHOLAR:
		return duration_ms
	@warning_ignore("integer_division")
	return duration_ms * SCHOLAR_RESEARCH_PERCENT / 100 / 1000 * 1000
