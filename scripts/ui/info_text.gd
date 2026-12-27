class_name InfoText
extends RefCounted
## Treść okienek z informacją (po teście na telefonie: gracz nie wiedział, skąd biorą się surowce
## i gdzie podnieść limit armii). Same linie tekstu liczone z danych gry, bez rysowania (InfoPopup),
## więc da się je testować bez ekranu.

const LOOT_LINE := "Też: łup z Wypraw i nagrody za fale Oblężenia"


## Okienko surowca `res`: zapas i magazyn, produkcja na godzinę z rozbiciem (gród, budynki, badania),
## kiedy magazyn się zapełni, skąd jest pojemność (Dwór i Magazyny) i jak zdobyć więcej.
## Przy żywności `upkeep` to utrzymanie armii (#214): odejmuje się od produkcji, a przy ujemnym
## bilansie okienko mówi, kiedy zapas się skończy i że potem armia zacznie odchodzić. Przy złocie `siege_gold` to
## utrzymanie machin na dobę (#535, SiegeUpkeep.daily_gold), które serwer odejmuje przy zapisie zamku.
static func resource(res: int, grid: BuildGrid, research: Research, amounts: Array[int],
		upkeep: int = 0, siege_gold: int = 0) -> PackedStringArray:
	var out: PackedStringArray = []
	var have := amounts[res] if res < amounts.size() else 0
	var cap := Economy.capacities_for(grid)[res]
	if EconomyConfig.is_capped(res):
		out.append(Lang.t("Zapas: %d z %d (magazyn)") % [have, cap])
	else:
		out.append(Lang.t("Zapas: %d, bez limitu magazynu") % have)
	var army := upkeep if res == EconomyConfig.Res.FOOD else 0
	var rate := Economy.net_rates(grid, research, army)[res]
	out.append(Lang.t("Produkcja: %+d na godzinę") % rate)
	if EconomyConfig.BASE_PER_HOUR[res] > 0:
		out.append(Lang.t("- gród: +%d") % EconomyConfig.BASE_PER_HOUR[res])
	var ruin_loss := 0
	for kind: int in producers(res):
		var n := 0
		var sum := 0
		for id: int in grid.buildings:
			if grid.kinds[id] == kind and grid.levels[id] >= 1:
				var per_level: Array = (EconomyConfig.BUILDING_PRODUCTION[kind] as Array)[1]
				var amount := int(per_level[clampi(grid.levels[id], 1, per_level.size()) - 1])
				n += 1
				sum += amount
				if grid.ruined.has(id):
					@warning_ignore("integer_division")
					ruin_loss += amount - amount * Ruins.PRODUCTION_PERCENT / 100
		if n > 0:
			out.append("- %s ×%d: +%d" % [BuildingLook.own_name(kind), n, sum])
	if ruin_loss > 0:
		out.append(Lang.t("- ruiny po ataku: -%d") % ruin_loss)
	var percent := research.production_percent(res) if research != null else 100
	if percent != 100:
		out.append(Lang.t("- badania: %+d%%") % (percent - 100))
	var perk_bonus := RulerPerks.production_bonus(grid.ruler_perk)
	if perk_bonus > 0:
		out.append(Lang.t("- władca %s: %+d%%") % [RulerPerks.perk_name(grid.ruler_perk), perk_bonus])
	var innate := Rulers.production_bonus(res, grid.ruler)
	if innate > 0:
		out.append("- %s: %+d%%" % [Rulers.ruler_name(grid.ruler), innate])
	if army > 0:
		out.append(Lang.t("- utrzymanie armii: -%d") % army)
	if res == EconomyConfig.Res.GOLD and siege_gold > 0:
		out.append(Lang.t("- utrzymanie machin: -%d na dobę") % siege_gold)
	if rate < 0 and have <= 0:
		out.append(Lang.t("Brak żywności: z głodu odchodzą jednostki"))
	elif rate < 0:
		@warning_ignore("integer_division")
		out.append(Lang.t("Zapas skończy się za %s") % Hud.format_time(have * Economy.MS_PER_HOUR / -rate))
		out.append(Lang.t("Potem z głodu odchodzą jednostki"))
	if EconomyConfig.is_capped(res):
		var room := cap - have
		if room <= 0:
			out.append(Lang.t("Magazyn pełny: produkcja czeka, aż wydasz"))
		elif rate > 0:
			@warning_ignore("integer_division")
			out.append(Lang.t("Magazyn pełny za %s") % Hud.format_time(room * Economy.MS_PER_HOUR / rate))
		out.append(storage_line(grid, res))
		var perk_room := cap - EconomyConfig.CAPACITY[res] - Economy.warehouse_capacity(grid)
		if perk_room > 0:
			out.append(Lang.t("- władca %s: +%d") % [RulerPerks.perk_name(grid.ruler_perk), perk_room])
	var makers: PackedStringArray = []
	for kind: int in producers(res):
		makers.append(BuildingLook.own_name(kind))
	if not makers.is_empty():
		out.append(Lang.t("Więcej daje: %s (postaw albo ulepsz)") % ", ".join(makers))
	out.append(Lang.t(LOOT_LINE))
	return out


## Skąd jest pojemność surowca `res`: zapas Dworu i Magazyny razem
## (np. „Pojemność: Dwór 1000, Magazyn ×2: +1250”).
static func storage_line(grid: BuildGrid, res: int) -> String:
	var base := EconomyConfig.CAPACITY[res]
	var n := 0
	for id: int in grid.buildings:
		if grid.kinds[id] == BuildingTypes.Kind.WAREHOUSE and grid.levels[id] >= 1:
			n += 1
	if n == 0:
		return Lang.t("Pojemność: Dwór %d; więcej mieści Magazyn") % base
	var extra := Economy.warehouse_capacity(grid)
	return Lang.t("Pojemność: Dwór %d, Magazyn ×%d: +%d") % [base, n, extra]


## Budynki, które produkują surowiec `res` (EconomyConfig.BUILDING_PRODUCTION), w stałej kolejności.
static func producers(res: int) -> Array[int]:
	var out: Array[int] = []
	for kind: int in EconomyConfig.BUILDING_PRODUCTION:
		if int((EconomyConfig.BUILDING_PRODUCTION[kind] as Array)[0]) == res:
			out.append(kind)
	out.sort()
	return out


## Okienko limitu armii: ile jest, skąd bierze się limit (Dwór, Kwatery i reszta budynków klas, ADR 0168) i jak go podnieść,
## a pod spodem drugi, niezależny limit: utrzymanie w żywności względem produkcji Ży (#214).
static func army(grid: BuildGrid, recruitment: Recruitment, research: Research = null) -> PackedStringArray:
	var out: PackedStringArray = []
	var limit := Recruitment.army_limit(grid)
	var used := recruitment.army_size() + recruitment.training_size()
	# ludzie według klasy (#862, ADR 0121); limit liczy miejsca w oddziałach
	out.append(Lang.t("W armii %s, w szkoleniu %s") % [RecruitmentConfig.men_text(recruitment.army_men()),
			RecruitmentConfig.men_text(recruitment.training_men())])
	out.append(Lang.t("Miejsca: %d z %d") % [used, limit])
	if used >= limit:
		out.append(Lang.t("Limit pełny: nikogo więcej nie wyszkolisz"))
	# polegli, których serwer jeszcze nie odjął, zajmują miejsca do rozliczenia (Recruitment.free_army)
	var unsettled := recruitment.held_size()
	if unsettled > 0:
		out.append(Lang.t("Czeka na rozliczenie strat: %d") % unsettled)
	out.append(Lang.t("Limit to suma:"))
	out.append(Lang.t("- Dwór, %s: +%d") % [Ages.age_name(grid.age()), RecruitmentConfig.manor_army(grid.manor_level())])
	# Kwatery w jednej linii i reszta budynków klas w drugiej, więc okienko nie rośnie z ich liczbą
	var per_barracks := int(RecruitmentConfig.ARMY_PER_LEVEL[BuildingTypes.Kind.BARRACKS])
	var barracks := 0
	var levels := 0
	var others := 0
	var other_levels := 0
	var other_places := 0
	for id: int in grid.buildings:
		if grid.levels[id] < 1 or not RecruitmentConfig.ARMY_PER_LEVEL.has(grid.kinds[id]):
			continue
		var lv := Ages.bonus_level(grid.levels[id])
		if grid.kinds[id] == BuildingTypes.Kind.BARRACKS:
			barracks += 1
			levels += lv
		else:
			others += 1
			other_levels += lv
			other_places += int(RecruitmentConfig.ARMY_PER_LEVEL[grid.kinds[id]]) * lv
	if barracks == 0:
		out.append(Lang.t("- Kwatery: brak"))
	else:
		out.append(Lang.t("- Kwatery ×%d (poziomy razem %d): +%d") % [barracks, levels, per_barracks * levels])
	if others > 0:
		out.append(Lang.t("- Inne budynki wojska ×%d (poziomy razem %d): +%d") % [others, other_levels, other_places])
	var manor := grid.manor_level()
	var manor_gain := RecruitmentConfig.manor_army(BuildConfig.next_level(BuildingTypes.Kind.MANOR, manor)) \
			- RecruitmentConfig.manor_army(manor)
	if manor_gain > 0:
		out.append(Lang.t("Więcej miejsc: przebuduj Dwór (+%d za epokę)") % manor_gain)
		out.append(Lang.t("albo postaw i ulepszaj Kwatery (+%d za poziom)") % per_barracks)
	else:
		out.append(Lang.t("Więcej miejsc: ulepszaj Kwatery (+%d za poziom)") % per_barracks)
	out.append(Lang.t("Drużyna, Strzelnica i Masztalnia: +%d za poziom") %
			int(RecruitmentConfig.ARMY_PER_LEVEL[BuildingTypes.Kind.WARBAND_HOUSE]))
	out.append_array(upkeep(grid, recruitment, research))
	return out


## Linie utrzymania armii (#214): zużycie względem produkcji żywności, stan i jak podnieść limit.
static func upkeep(grid: BuildGrid, recruitment: Recruitment, research: Research = null) -> PackedStringArray:
	var out: PackedStringArray = []
	var used := recruitment.upkeep_used()
	var limit := Recruitment.upkeep_limit(grid, research)
	out.append(Lang.t("Utrzymanie: %d z %d Ży/h produkcji") % [used, limit])
	# jedzenie i dezercja zależą tylko od wyszkolonej armii; szkoleni tylko rezerwują limit
	if recruitment.army_upkeep() > limit:
		out.append(Lang.t("Za mało żywności: nie wyszkolisz nikogo, armia"))
		out.append(Lang.t("je zapas, a gdy go zabraknie, odchodzi"))
	elif used > limit:
		out.append(Lang.t("Za mało żywności: nikogo więcej nie wyszkolisz"))
	elif used >= limit:
		out.append(Lang.t("Utrzymanie pełne: nikogo więcej nie wyszkolisz"))
	out.append(Lang.t("Jednostka je %d Ży/h, konna %d, taran %d") % [UnitTypes.upkeep(UnitTypes.Unit.AXE_WARRIOR),
			UnitTypes.upkeep(UnitTypes.Unit.RIDER), UnitTypes.upkeep(UnitTypes.Unit.RAM)])
	var names: PackedStringArray = []
	for kind in producers(EconomyConfig.Res.FOOD):
		names.append(BuildingLook.own_name(kind))
	out.append(Lang.t("Więcej: postaw i ulepszaj %s") % ", ".join(names))
	return out
