extends TestCase
## Generałowie (#31): rekrutacja za złoto w Dworze, poziomy 1–3 z doświadczenia i złota, perk
## dodatkowy na poziomie 3, zapis oraz generał w bitwie (perki na całą stronę) z determinizmem.
## Imię, specjalizacja i portret każdego rodzaju (#595).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const G := Generals.Kind
const P := Generals.Perk
const RES := Generals.Result
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)


func _rich() -> Economy:
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100000
	return e


func _general(kind: int, level: int = 1, perk: int = P.NONE) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	g.level = level
	g.perk = perk
	return g


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


## Pole bitwy bez umocnień: cel to Dwór, armie w polu.
func _battle(attackers: Array, defenders: Array = [], seed_value: int = 1) -> Battle:
	var grid := _grid()
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int, squad: int = 1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			return f
	return null


func test_recruit_costs_gold_and_kinds_are_unique() -> bool:
	var gs := Generals.new()
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = Generals.RECRUIT_GOLD - 1
	assert_eq(gs.recruit(G.CHIEF, 0, e), RES.NO_GOLD, "bez złota")
	assert_eq(gs.recruit(G.CHIEF, 0, e, false), RES.NO_MANOR, "bez Dworu")
	e.amounts[EconomyConfig.Res.GOLD] = Generals.RECRUIT_GOLD * 4
	assert_eq(gs.recruit(G.CHIEF, 0, e), RES.OK, "rekrutacja")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], Generals.RECRUIT_GOLD * 3, "złoto zeszło")
	assert_eq(gs.recruit(G.CHIEF, 0, e), RES.TAKEN, "ten sam generał drugi raz")
	assert_eq(gs.get_general(G.CHIEF).level, 1, "zaczyna od poziomu 1")
	assert_eq(gs.recruitable(0), [G.HUNTSMAN, G.MOUND_BUILDER] as Array[int], "do wzięcia w epoce I")
	assert_eq(gs.recruit(G.HUNTSMAN, 0, e), RES.OK, "drugi")
	assert_eq(gs.recruit(G.MOUND_BUILDER, 0, e), RES.OK, "Budowniczy kopców od epoki I (decyzja właścicielki)")
	assert_eq(gs.roster.size(), Generals.MAX, "najwyżej 3")
	assert_eq(gs.recruit(-1, 0, e), RES.UNKNOWN, "nieznany")
	return true


func test_promote_needs_xp_and_gold_up_to_level_3() -> bool:
	var gs := Generals.new()
	var e := _rich()
	gs.recruit(G.CHIEF, 0, e)
	assert_eq(gs.promote(G.CHIEF, 2, e), RES.NO_XP, "bez doświadczenia")
	assert_eq(gs.add_battle_xp(G.CHIEF, true), Generals.XP_BATTLE + Generals.XP_WIN, "wygrana z botem")
	assert_eq(gs.add_battle_xp(G.CHIEF, false), Generals.XP_BATTLE, "przegrana z botem")
	for i in 10:
		gs.add_battle_xp(G.CHIEF, true)
	assert_eq(gs.get_general(G.CHIEF).xp, Generals.LEVEL_XP[2], "boty dają PD najwyżej na pierwszy awans")
	assert_eq(gs.add_battle_xp(G.CHIEF, true, true), Generals.XP_BATTLE + Generals.XP_WIN, "PvP daje dalej")
	assert_eq(gs.add_battle_xp(G.HUNTSMAN, true), 0, "generała, którego nie ma, nic nie dostaje")
	gs.get_general(G.CHIEF).xp = Generals.LEVEL_XP[2]
	var gold := e.amounts[EconomyConfig.Res.GOLD]
	assert_eq(gs.promote(G.CHIEF, 2, e), RES.OK, "awans na 2")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], gold - Generals.LEVEL_GOLD[2], "za złoto")
	assert_eq(gs.get_general(G.CHIEF).xp, 0, "Wyszkol zużywa PD")
	assert_eq(Generals.total_xp(gs.get_general(G.CHIEF)), Generals.LEVEL_XP[2], "zebrane PD liczą też zużyte")
	assert_eq(Generals.total_gold(gs.get_general(G.CHIEF)), Generals.RECRUIT_GOLD + Generals.LEVEL_GOLD[2],
			"złoto na generała: rekrutacja i awans")
	assert_eq(gs.choose_perk(G.CHIEF, P.HARDENED, 0, e), RES.NO_PERK_YET, "perk dopiero na poziomie 3")
	assert_eq(gs.add_battle_xp(G.CHIEF, true), 0, "od poziomu 2 boty nie dają PD")
	assert_eq(gs.promote(G.CHIEF, 2, e), RES.NO_XP, "na 3 trzeba więcej doświadczenia")
	gs.get_general(G.CHIEF).xp = Generals.LEVEL_XP[3]
	var poor := Economy.new(0)
	assert_eq(gs.promote(G.CHIEF, 2, poor), RES.NO_GOLD, "bez złota nie awansuje")
	assert_eq(gs.promote(G.CHIEF, 2, e), RES.NO_PVP_GOLD, "poziom 3 tylko za złoto z PvP")
	gs.add_pvp_gold(Generals.LEVEL_GOLD[3] + 5)
	assert_eq(gs.promote(G.CHIEF, 2, e), RES.OK, "awans na 3")
	assert_eq(gs.pvp_gold, 5, "złoto z PvP zeszło")
	assert_eq(gs.promote(G.CHIEF, 2, e), RES.LEVEL_LOCKED, "poziom 4 dopiero od epoki IV")
	assert_eq(gs.choose_perk(G.CHIEF, P.CAREFUL, 0, e), RES.PERK_LOCKED, "Ostrożny od epoki II")
	assert_eq(gs.choose_perk(G.CHIEF, P.HARDENED, 0, e), RES.OK, "Zaprawieni")
	assert_eq(gs.choose_perk(G.CHIEF, P.HARDENED, 1, e), RES.PERK_SET, "ten sam perk drugi raz")
	assert_eq(Generals.perks_for(G.CHIEF, 0).size(), 1, "w epoce I jeden perk")
	assert_eq(Generals.perks_for(G.CHIEF, 1).size(), 2, "w epoce II dwa")
	for i in 30:
		gs.add_battle_xp(G.CHIEF, true, true)
	assert_eq(gs.get_general(G.CHIEF).xp, Generals.XP_MAX, "doświadczenie ma górną granicę")
	return true


func test_attack_general_is_not_the_commander() -> bool:
	var gs := Generals.new()
	var e := _rich()
	gs.recruit(G.CHIEF, 0, e)
	gs.recruit(G.MOUND_BUILDER, 0, e)
	assert_eq(gs.set_attack(G.CHIEF, G.CHIEF), -1, "komendant obrony nie dowodzi atakiem")
	assert_eq(gs.set_attack(G.HUNTSMAN), -1, "generała, którego nie ma, nie da się wybrać")
	assert_eq(gs.next_attack(G.MOUND_BUILDER), G.CHIEF, "brak → Wódz")
	assert_eq(gs.next_attack(G.MOUND_BUILDER), -1, "Wódz → brak (Budowniczy jest komendantem)")
	assert_eq(gs.next_attack(), G.CHIEF, "bez komendanta: Wódz")
	assert_eq(gs.next_attack(), G.MOUND_BUILDER, "potem Budowniczy")
	assert_true(gs.attack_general() != gs.get_general(G.MOUND_BUILDER), "do bitwy idzie kopia")
	return true


func test_save_round_trip_and_bad_entries() -> bool:
	var gs := Generals.new()
	var e := _rich()
	gs.recruit(G.HUNTSMAN, 0, e)
	gs.get_general(G.HUNTSMAN).level = 3
	gs.get_general(G.HUNTSMAN).xp = 250
	gs.choose_perk(G.HUNTSMAN, P.FAST_MARCH, 0, e)
	gs.set_attack(G.HUNTSMAN)
	var back := Generals.new()
	assert_eq(back.load_data(JSON.parse_string(JSON.stringify(gs.save_data())) as Dictionary), 0, "nic nie pominięto")
	assert_eq(back.save_data(), gs.save_data(), "ten sam stan po JSON")
	assert_eq(back.attack_kind, G.HUNTSMAN, "generał ataku")
	var raw := {"roster": [{"kind": 0, "level": 9, "xp": 99999, "perk": 1}, {"kind": 0}, {"kind": Generals.count()}, "x",
			{"kind": 2, "level": 2, "perk": 1}], "attack": 1}
	assert_eq(back.load_data(raw), 3, "powtórzony, nieznany i zły wpis pominięte")
	assert_eq(back.get_general(G.CHIEF).level, Generals.MAX_LEVEL, "poziom przycięty do zakresu gry")
	assert_eq(back.get_general(G.CHIEF).xp, Generals.XP_MAX, "doświadczenie przycięte")
	assert_eq(back.get_general(G.MOUND_BUILDER).perk, P.NONE, "perk poniżej poziomu 3 nie wchodzi")
	assert_eq(back.attack_kind, -1, "generał ataku, którego nie ma, przepada")
	return true


func test_save_game_keeps_generals() -> bool:
	var grid := _grid()
	grid.place(grid.manor_spot(64), K.MANOR, 1)
	var e := _rich()
	var gs := Generals.new()
	gs.recruit(G.CHIEF, 0, e)
	gs.recruit(G.HUNTSMAN, 0, e)
	gs.set_attack(G.HUNTSMAN)
	var defense := DefensePlan.new()
	defense.commander = G.CHIEF
	var d := SaveGame.to_dict(1337, grid, e, BuildQueue.new(), null, null, null, 0, null, 0, defense, 0, null, null, gs)
	var s := SaveGame.from_dict(JSON.parse_string(JSON.stringify(d)) as Dictionary, 0)
	assert_eq(s.generals.save_data(), gs.save_data(), "generałowie z zapisu")
	assert_eq(s.defense.commander, G.CHIEF, "komendant obrony")
	var old := d.duplicate(true)
	old["version"] = 10
	old.erase("generals")
	var s10 := SaveGame.from_dict(old, 0)
	assert_true(s10 != null and s10.generals.roster.is_empty(), "zapis sprzed generałów")
	return true


## Kryterium akceptacji #31: generał przypisany do ataku zmienia wynik symulacji.
func test_attack_general_changes_the_battle() -> bool:
	var army := [[U.AXE_WARRIOR, 6], [U.SPEARMAN, 4]]
	var crew := [[U.AXE_WARRIOR, 6], [U.SHIELDBEARER, 4]]
	var plain := _battle(army, crew, 5)
	var led := _battle(army, crew, 5)
	led.set_general(SIDE.ATTACKER, _general(G.CHIEF))
	var n := led.fighters.size()
	plain.run()
	led.run()
	assert_true(plain.checksum() != led.checksum(), "inny przebieg z generałem")
	assert_eq(n, plain.fighters.size(), "generał nie staje na siatce")
	var again := _battle(army, crew, 5)
	again.set_general(SIDE.ATTACKER, _general(G.CHIEF))
	again.run()
	assert_eq(again.checksum(), led.checksum(), "ten sam seed i generał: ten sam przebieg")
	return true


## Kryterium akceptacji #31: komendant obrony zmienia wynik symulacji.
func test_defense_commander_changes_the_battle() -> bool:
	var army := [[U.AXE_WARRIOR, 8]]
	var crew := [[U.AXE_WARRIOR, 6]]
	var plain := _battle(army, crew, 9)
	var led := _battle(army, crew, 9)
	led.set_general(SIDE.DEFENDER, _general(G.CHIEF))
	plain.run()
	led.run()
	assert_true(plain.checksum() != led.checksum(), "inny przebieg z komendantem")
	return true


func test_chief_boosts_whole_side() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 2], [U.ARCHER, 2]], [[U.AXE_WARRIOR, 1]])
	var axe := _first(b, SIDE.ATTACKER, 1)
	var archer := _first(b, SIDE.ATTACKER, 2)
	var enemy := _first(b, SIDE.DEFENDER)
	var before := b.unit_damage(axe, enemy)
	var archer_before := b.unit_damage(archer, enemy)
	b.set_general(SIDE.ATTACKER, _general(G.CHIEF))
	assert_eq(b.unit_damage(axe, enemy), before * Generals.CHIEF_DAMAGE_PERCENT / 100, "piechota +10%")
	assert_eq(b.unit_damage(archer, enemy), archer_before, "strzelcy bez premii Wodza")
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), BattleConfig.MORALE_START + Generals.CHIEF_MORALE, "oddział 1: +10 morale")
	assert_eq(b.squad_morale(SIDE.ATTACKER, 2), BattleConfig.MORALE_START + Generals.CHIEF_MORALE, "oddział 2: +10 morale")
	assert_eq(b.squad_morale(SIDE.DEFENDER, 1), BattleConfig.MORALE_START, "wróg bez premii")
	b.set_general(SIDE.ATTACKER, _general(G.CHIEF))
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), BattleConfig.MORALE_START + Generals.CHIEF_MORALE, "jeden generał na stronę")
	return true


## Wieszcz (#599): +15 morale całej strony na start, poległy zabiera 80% zwykłej straty morale (co najmniej 1),
## a ten sam seed z Wieszczem daje ten sam przebieg (inny niż bez niego).
func test_seer_morale_and_determinism() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 4], [U.ARCHER, 2]], [[U.AXE_WARRIOR, 1]])
	var plain_loss := b.loss_morale(SIDE.ATTACKER, 1)
	b.set_general(SIDE.ATTACKER, _general(G.SEER))
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), BattleConfig.MORALE_START + Generals.SEER_MORALE, "oddział 1: +15 morale")
	assert_eq(b.squad_morale(SIDE.ATTACKER, 2), BattleConfig.MORALE_START + Generals.SEER_MORALE, "oddział 2: +15 morale")
	assert_eq(b.squad_morale(SIDE.DEFENDER, 1), BattleConfig.MORALE_START, "wróg bez premii")
	assert_eq(b.loss_morale(SIDE.ATTACKER, 1), maxi(1, plain_loss * Generals.SEER_MORALE_LOSS_PERCENT / 100),
			"strata morale 80%")
	var army := [[U.AXE_WARRIOR, 6], [U.ARCHER, 3]]
	var crew := [[U.AXE_WARRIOR, 5]]
	var plain := _battle(army, crew, 11)
	var led := _battle(army, crew, 11)
	var again := _battle(army, crew, 11)
	led.set_general(SIDE.ATTACKER, _general(G.SEER))
	again.set_general(SIDE.ATTACKER, _general(G.SEER))
	plain.run()
	led.run()
	again.run()
	assert_true(plain.checksum() != led.checksum(), "inny przebieg z Wieszczem")
	assert_eq(again.checksum(), led.checksum(), "ten sam seed i Wieszcz: ten sam przebieg")
	return true


func test_extra_perks() -> bool:
	assert_true(not _general(G.HUNTSMAN, 2, P.FAST_MARCH).has_perk(P.FAST_MARCH), "perk działa od poziomu 3")
	# Szybki marsz: +1 szybkości całej armii
	var b := _battle([[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]])
	var axe := _first(b, SIDE.ATTACKER)
	var slow := b.step_of(axe)
	b.set_general(SIDE.ATTACKER, _general(G.HUNTSMAN, 3, P.FAST_MARCH))
	assert_eq(b.step_of(axe), slow + Generals.FAST_MARCH_SPEED * BattleConfig.SPEED_SUB_PER_TICK, "Szybki marsz")
	assert_eq(b.step_of(_first(b, SIDE.DEFENDER)), UnitTypes.speed(U.ARCHER) * BattleConfig.SPEED_SUB_PER_TICK,
			"wróg bez premii")
	# Ostrożny: −15% od strzał dla całej armii
	var c := _battle([[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]])
	var target := _first(c, SIDE.ATTACKER)
	var archer := _first(c, SIDE.DEFENDER)
	var arrow := c.unit_damage(archer, target)
	var melee := c.unit_damage(target, archer)
	c.set_general(SIDE.ATTACKER, _general(G.BOW_MASTER, 3, P.CAREFUL))
	assert_eq(c.unit_damage(archer, target), arrow * Generals.CAREFUL_ARROW_PERCENT / 100, "Ostrożny")
	assert_eq(c.unit_damage(target, archer), melee, "w zwarciu bez zmian")
	return true


func test_huntsman_speeds_up_flanking() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 2], [U.AXE_WARRIOR, 2]])
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FLANK)
	b.set_plan(p)
	var flank := _first(b, SIDE.ATTACKER, 1)
	var front := _first(b, SIDE.ATTACKER, 2)
	var base := b.step_of(flank)
	b.set_general(SIDE.ATTACKER, _general(G.HUNTSMAN))
	assert_eq(b.step_of(flank), base * Generals.HUNTSMAN_FLANK_SPEED_PERCENT / 100, "Oskrzydlenie 20% szybciej")
	assert_eq(b.step_of(front), base, "inne manewry bez zmian")
	return true


func test_mound_builder_strengthens_fortifications() -> bool:
	var grid := _grid()
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	var pal := grid.place(Rect2i(ring.position.x, ring.position.y, 1, 1), K.PALISADE, 1)
	var b := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	var base := b.structures[pal].max_hp
	var research := Research.new()
	research.done["O2"] = true
	b.apply_research(SIDE.DEFENDER, research)
	var o2 := b.structures[pal].max_hp
	b.set_general(SIDE.DEFENDER, _general(G.MOUND_BUILDER))
	assert_eq(b.structures[pal].max_hp, o2 * Generals.MOUND_BUILDER_HP_PERCENT / 100, "O2, potem +15%")
	b.apply_research(SIDE.DEFENDER, research)
	assert_eq(b.structures[pal].max_hp, o2 * Generals.MOUND_BUILDER_HP_PERCENT / 100, "bez podwójnej premii")
	var a := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	a.set_general(SIDE.ATTACKER, _general(G.MOUND_BUILDER))
	assert_eq(a.structures[pal].max_hp, base, "w ataku Budowniczy nie wzmacnia cudzych murów")
	return true


func test_commander_choice_skips_attack_general() -> bool:
	var gs := Generals.new()
	var e := _rich()
	var plan := DefensePlan.new()
	assert_eq(DefensePanel.next_commander(plan, gs), "Najpierw zwerbuj generała w Dworze", "bez generałów")
	gs.recruit(G.CHIEF, 0, e)
	gs.recruit(G.HUNTSMAN, 0, e)
	gs.set_attack(G.HUNTSMAN)
	assert_eq(DefensePanel.next_commander(plan, gs), "Komendant: Aren, Wódz drużyny, poz. 1", "Wódz z imieniem (#595)")
	assert_eq(DefensePanel.next_commander(plan, gs), "Komendant: brak", "Łowczy dowodzi atakiem, więc znów brak")
	var view := Vector2(320, 180)
	var b := Hud.content_bounds(view, Rect2())
	assert_eq(DefensePanel.target_at(AttackPanel.portrait_rect(b.x).get_center(), view, b.x, b.y, 3, 0),
			DefensePanel.Target.COMMANDER, "okrąg komendanta w lewym górnym rogu (#597)")
	assert_eq(AttackPanel.target_at(AttackPanel.portrait_rect(b.x).get_center(), view, b.x, b.y, 3),
			AttackPanel.Target.GENERAL, "okrąg generała ataku")
	return true


## Karta komendanta na ekranie Obrona (#597): okrąg otwiera dymek premii, Zmień przełącza komendanta i zostawia
## dymek otwarty, Zasięg stoi pod kartą, a dymek mieści się na ekranie.
func test_defense_commander_card_and_bubble() -> bool:
	var gs := Generals.new()
	var e := _rich()
	gs.recruit(G.MOUND_BUILDER, 0, e)
	var plan := DefensePlan.new()
	var panel := DefensePanel.new()
	panel.plan = plan
	panel.generals = gs
	assert_eq(GeneralCard.lines(gs, DefensePanel.commander_of(plan), DefensePanel.NO_COMMANDER),
			[DefensePanel.NO_COMMANDER] as Array[String], "bez komendanta")
	panel.activate(DefensePanel.Target.COMMANDER)
	assert_true(panel.bubble, "okrąg otwiera dymek")
	panel.activate(DefensePanel.Target.CHANGE)
	assert_eq(plan.commander, G.MOUND_BUILDER, "Zmień wybiera komendanta")
	assert_true(panel.bubble, "dymek zostaje otwarty")
	assert_eq(GeneralCard.lines(gs, plan.commander, DefensePanel.NO_COMMANDER)[0], "Cael, Budowniczy kopców, poz. 1",
			"premie komendanta")
	panel.free()
	var view := Vector2(320, 180)
	var b := Hud.content_bounds(view, Rect2())
	var card := AttackPanel.card_rect(b.x)
	var reach := DefensePanel.reach_rect(b.x)
	assert_true(reach.position.y >= card.end.y, "Zasięg pod kartą")
	assert_eq(DefensePanel.target_at(DefensePanel.strength_pos(b.x) + Vector2(2, 2), view, b.x, b.y, 3, 0),
			DefensePanel.Target.PANEL, "siła obrony na karcie nic nie robi")
	var box := DefensePanel.bubble_rect(b.x, plan, gs)
	assert_true(Rect2(Vector2.ZERO, view).encloses(box), "dymek na ekranie")
	assert_true(box.end.x < Hud.column_rect(b.y, 0).position.x, "dymek obok kolumny przycisków")
	return true


const REPLAY := preload("res://tests/test_replay.gd")


## Kopia zamku obrońcy z generałami (Wódz drużyny, poziom 2) i obrona z Wodzem jako komendantem.
static func _defender_castle() -> Dictionary:
	var castle := REPLAY._castle(REPLAY._map_seed())
	castle["generals"] = {"roster": [{"kind": G.CHIEF, "level": 2, "xp": 120, "perk": -1}], "attack": -1}
	return castle


## Bitwa atakującego na graczu i powtórka obrońcy z tych samych danych z serwera, z generałami obu stron.
func _pvp(general: Variant, defense: Dictionary) -> Array:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var castle := _defender_castle()
	var footprint: Array = []
	var keep: Array = []
	for e: Variant in (castle["grid"] as Dictionary)["buildings"] as Array:
		var a := e as Array
		footprint.append([a[3], a[4], a[5], a[6]])
		if int(a[1]) == K.KEEP:
			keep = [a[3], a[4], a[5], a[6]]
	var start := AttackStart.parse_response({"id": REPLAY.ATTACK, "map_seed": REPLAY._map_seed(), "battle_seed": 4141,
			"defender_id": REPLAY.DEFENDER, "footprint": footprint, "keep": keep, "intel": {}})
	var pc := PlayerCastle.from_start(start, REPLAY.ARMY, 0, 1)
	var launch := AttackLaunch.parse_response(REPLAY._wire({"id": REPLAY.ATTACK, "castle": castle, "defense": defense,
			"plan": plan.to_server(), "techs": ["A1"], "general": general}))
	assert_true(pc.apply_launch(launch), "kopia z launch_attack")
	var live := pc.create_battle()
	var trace := REPLAY._trace(live)
	var result := pc.result_of(live)
	var replay := BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire({"id": REPLAY.ATTACK,
			"map_seed": REPLAY._map_seed(), "battle_seed": 4141, "castle": castle, "defense": defense, "army": REPLAY.ARMY,
			"plan": plan.to_server(), "techs": ["A1"], "general": general, "result": result.to_server(),
			"loot": [0, 0, 0, 0], "finished_at": "2026-11-21T10:15:00+00:00"})))
	assert_true(replay != null, "powtórka z odpowiedzi")
	return [live, trace, replay.create_battle()]


## Kryterium #31 w PvP: generał ataku z serwera i komendant z kopii obrony wchodzą do bitwy u atakującego
## i w powtórce u obrońcy, a powtórka idzie krok po kroku tak samo.
func test_pvp_generals_match_in_replay() -> bool:
	var defense := {"orders": [], "tower_priority": 0, "traps": [], "commander": G.CHIEF}
	var general := {"kind": G.HUNTSMAN, "level": 3, "perk": P.FAST_MARCH}
	var led := _pvp(general, defense)
	var live: Battle = led[0]
	assert_eq(live.generals[SIDE.ATTACKER].kind, G.HUNTSMAN, "generał ataku z serwera")
	assert_true(live.general_perk(SIDE.ATTACKER, P.FAST_MARCH), "z perkiem z serwera")
	assert_eq(live.generals[SIDE.DEFENDER].level, 2, "komendant z kopii zamku obrońcy")
	assert_eq(REPLAY._trace(led[2]), led[1], "powtórka z generałami: ten sam przebieg")
	var plain := _pvp(null, {})
	assert_true(plain[1] != led[1], "bez generałów inny przebieg")
	assert_true((plain[0] as Battle).generals.is_empty(), "bez generałów nikogo nie ma")
	return true


func test_launch_request_has_general_only_when_chosen() -> bool:
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	assert_true(not AttackLaunch.request("x", plan).has("general"), "bez generała bez klucza (stary serwer)")
	assert_eq(AttackLaunch.request("x", plan, G.HUNTSMAN)["general"], G.HUNTSMAN, "rodzaj generała")
	assert_true(not AttackLaunch.request("x", plan, Generals.count()).has("general"), "nieznany rodzaj nie idzie")
	assert_true(Generals.general_from({"kind": 1.0, "level": 2.5}) != null, "liczby z JSON")
	assert_eq(Generals.general_from({"kind": 1.0, "level": 2.5}).level, 1, "ułamek poziomu: poziom 1 jak na serwerze")
	assert_eq(Generals.general_from(null), null, "null: bez generała")
	return true


## Serwer (`private.checked_generals`, migracja *_general_budget.sql) liczy pokrycie generałów z tymi samymi
## liczbami co gra: koszty, PD za bitwę, złoto startowe i nagrody fal PvE. Poziomy 4 i 5 i granicę PD pilnuje
## test_general_levels.gd.
func test_server_budget_constants_match_game() -> bool:
	var sql := FileAccess.get_file_as_string("res://supabase/migrations/20261122100000_general_budget.sql")
	assert_true(not sql.is_empty(), "migracja jest")
	var pve_gold := 0
	for w in PveWaves.COUNT:
		pve_gold += PveWaves.reward(w)[EconomyConfig.Res.GOLD]
	var xp := Generals.XP_BATTLE + Generals.XP_WIN
	assert_true(sql.contains("v_gold + %d + %d" % [EconomyConfig.START[EconomyConfig.Res.GOLD], pve_gold]),
			"złoto startowe i nagrody fal")
	assert_true(sql.contains("(v_battles + %d) * %d" % [PveWaves.COUNT, xp]), "PD za bitwę i fale")
	assert_true(sql.contains("v_pvp_battles * %d" % xp), "PD z PvP")
	assert_true(sql.contains("v_spent + %d > v_gold" % Generals.RECRUIT_GOLD), "rekrutacja")
	assert_true(sql.contains("v_cost + %d > v_gold or v_xp_cap < %d" % [Generals.LEVEL_GOLD[2], Generals.LEVEL_XP[2]]),
			"awans na 2 z dowolnych bitew")
	assert_eq(Generals.PVE_LEVEL, 2, "boty wystarczają do poziomu 2")
	assert_true(sql.contains("v_pvp_spent + %d > v_pvp_gold" % Generals.LEVEL_GOLD[3]), "awans na 3 za złoto z PvP")
	assert_true(sql.contains("v_pvp_xp_cap < %d" % Generals.LEVEL_XP[3]), "awans na 3 za PD z PvP")
	# zakres perka bierze z katalogu (#596), a katalog pilnuje test_generals_catalog_matches_server
	assert_true(_latest_migration_with("function private.checked_generals").contains(
			"private.json_int(e -> 'perk', 0, private.general_perk_max())"), "perki z katalogu")
	return true


## Każdy rodzaj ma stałe imię, specjalizację i portret 22×22 (#595, ADR 0055).
func test_kinds_have_name_spec_and_portrait() -> bool:
	assert_eq(Generals.GIVEN_NAMES.slice(0, 4), ["Aren", "Borr", "Cael", "Dain"] as Array[String], "imiona z planu")
	assert_eq(Generals.full_name(G.CHIEF), "Aren, Wódz drużyny", "imię przed funkcją")
	assert_eq(Generals.specs(G.CHIEF), [Generals.Spec.ATTACK] as Array[int], "Wódz od ataku")
	assert_eq(Generals.specs(G.HUNTSMAN), [Generals.Spec.ATTACK] as Array[int], "Łowczy od ataku (zwiad w #768)")
	assert_eq(Generals.specs(G.MOUND_BUILDER), [Generals.Spec.DEFENSE] as Array[int], "Budowniczy od obrony")
	assert_eq(Generals.spec_label(G.MOUND_BUILDER), "Obrona", "etykieta specjalizacji")
	for k in Generals.count():
		assert_true(not Generals.GIVEN_NAMES[k].is_empty(), "imię rodzaju %d" % k)
		assert_eq(Generals.GIVEN_NAMES.count(Generals.GIVEN_NAMES[k]), 1, "imię %d jest jedno" % k)
		assert_true(not Generals.specs(k).is_empty(), "specjalizacja rodzaju %d" % k)
		var img := PortraitArt.general_image(k)
		assert_eq(img.get_size(), Vector2i(PortraitArt.SIZE, PortraitArt.SIZE), "portret %d ma 22×22" % k)
		assert_eq(PortraitArt.GENERAL_PATTERNS[k].size(), PortraitArt.SIZE, "wzór %d ma 22 wiersze" % k)
		for row: String in PortraitArt.GENERAL_PATTERNS[k]:
			assert_eq(row.length(), PortraitArt.SIZE, "wiersz wzoru %d ma 22 znaki" % k)
	assert_eq(Generals.label(_general(G.HUNTSMAN, 2)), "Borr, Łowczy, poz. 2", "opis z imieniem")
	return true


## Portret jest deterministyczny, leży w cache, różni się między rodzajami i od portretu władcy.
func test_general_portrait_is_deterministic_and_cached() -> bool:
	for k in Generals.count():
		assert_eq(PortraitArt.general_image(k).get_data(), PortraitArt.general_image(k).get_data(),
				"ten sam portret %d" % k)
		assert_true(PortraitArt.general_texture(k) == PortraitArt.general_texture(k), "tekstura %d z cache" % k)
		assert_true(PortraitArt.general_image(k).get_data() != PortraitArt.ruler_image(Rulers.DEFAULT).get_data(),
				"portret %d inny niż władcy" % k)
	assert_true(PortraitArt.general_image(G.CHIEF).get_data() != PortraitArt.general_image(G.HUNTSMAN).get_data(),
			"Wódz i Łowczy różnią się")
	assert_true(PortraitArt.general_image(G.CHIEF).get_data() != PortraitArt.general_image(G.MOUND_BUILDER).get_data(),
			"Wódz i Budowniczy różnią się")
	return true


## Portret bierze kolory tylko z Palette: legenda, tło specjalizacji, pierścień i obrys.
func test_general_portrait_uses_palette_only() -> bool:
	var allowed: Array[Color] = [Palette.WOOD[0], Palette.GENERAL_RING]
	allowed.append_array(Palette.GENERAL_BACKS)
	for c: Color in PortraitArt.GENERAL_LEGEND.values():
		allowed.append(c)
	## Unikalni (#826): złoty pierścień i złote akcenty z legendy władców sezonowych.
	var unique_allowed: Array[Color] = allowed.duplicate()
	unique_allowed.append(Palette.THATCH[1])
	for c: Color in PortraitArt.seasonal_legend.values():
		unique_allowed.append(c)
	for k in Generals.count():
		var img := PortraitArt.general_image(k)
		var ok_colors := unique_allowed if Generals.is_unique(k) else allowed
		for y in PortraitArt.SIZE:
			for x in PortraitArt.SIZE:
				var c := img.get_pixel(x, y)
				if c.a == 0.0:
					continue
				assert_true(ok_colors.has(c), "kolor %s portretu %d (%d,%d) z palety" % [c.to_html(), k, x, y])
	assert_eq(PortraitArt.general_image(G.CHIEF).get_pixel(4, 5),
			Palette.GENERAL_BACKS[Generals.Spec.ATTACK], "tło ataku")
	assert_eq(PortraitArt.general_image(G.MOUND_BUILDER).get_pixel(4, 5),
			Palette.GENERAL_BACKS[Generals.Spec.DEFENSE], "tło obrony")
	return true


## Panel Generałowie: wiersz z imieniem, specjalizacją niezwerbowanego i portretem obok tekstu.
func test_panel_rows_show_name_and_spec() -> bool:
	var gs := Generals.new()
	assert_eq(GeneralsPanel.row_title(gs, G.CHIEF), "Aren, Wódz drużyny", "imię w wierszu")
	assert_eq(GeneralsPanel.row_status(gs, G.MOUND_BUILDER, 0), "Specjalizacja: obrona", "specjalizacja")
	gs.roster.append(_general(G.CHIEF))
	gs.set_attack(G.CHIEF)
	assert_eq(GeneralsPanel.row_title(gs, G.CHIEF), "Aren, Wódz drużyny (atak)", "dowodzi atakiem")
	var view := Vector2(320, 180)
	for k in Generals.count():
		var portrait := GeneralsPanel.portrait_rect(k)
		assert_eq(portrait.size, Vector2(PortraitArt.SIZE, PortraitArt.SIZE), "portret 1×")
		assert_true(portrait.end.x < GeneralsPanel.text_left(), "tekst za portretem")
		assert_true(portrait.end.y <= GeneralsPanel.ROW_Y + (k + 1) * GeneralsPanel.ROW_H, "portret w wierszu")
		assert_true(not portrait.intersects(GeneralsPanel.row_button(view, k)), "portret nie pod przyciskiem")
	return true


## Panel na więcej rodzajów (#598): zakładki osiągniętych epok I, II, III…, otwarta zakładka epoki zamku,
## a 4 wiersze (3 zwykłych i 1 ze sklepu) mieszczą się nad Zamknij w 320×180 dla epok I i III.
func test_panel_tabs_fit_for_ages_i_and_iii() -> bool:
	var view := Vector2(320, 180)
	var gs := Generals.new()
	for castle_age: int in [0, 2]:
		var tabs := GeneralsPanel.tab_rects(view, GeneralsPanel.tab_ids(gs, castle_age))
		assert_eq(tabs.size(), castle_age + 1, "zakładki epok do %d" % castle_age)
		var p := GeneralsPanel.new()
		p.open(gs, castle_age)
		assert_eq(p.tab, GeneralsPanel.start_tab(castle_age), "otwiera się epoka zamku z generałami")
		assert_true(not Generals.kinds_in_age(p.tab).is_empty(), "zakładka startowa nie jest pusta")
		assert_true(PixelFont.text_width(GeneralsPanel.EMPTY_TAB) <= int(view.x) - 2 * GeneralsPanel.LEFT,
				"napis pustej zakładki mieści się")
		for a in tabs.size():
			assert_true(tabs[a].size.x >= 12 and tabs[a].size.y >= 12, "zakładka %d co najmniej 12×12" % a)
			assert_true(tabs[a].position.x >= Hud.CORNER_INSET and tabs[a].end.x <= view.x - Hud.CORNER_INSET,
					"zakładka %d z dala od krawędzi" % a)
			assert_true(tabs[a].position.y >= 32, "zakładka %d pod tytułem" % a)
			assert_eq(p.target_at(tabs[a].get_center(), view), GeneralsPanel.Target.TAB + a, "dotyk zakładki %d" % a)
			if a > 0:
				assert_true(not tabs[a].intersects(tabs[a - 1]), "zakładki obok siebie")
		p.activate(GeneralsPanel.Target.TAB)
		assert_eq(p.tab, 0, "zakładka I")
		p.free()
	var close := GeneralsPanel.close_rect(view)
	var bottom := Hud.backdrop_rect(view)
	for i in 4:
		var row := Rect2(Vector2(GeneralsPanel.LEFT, GeneralsPanel.ROW_Y + i * GeneralsPanel.ROW_H),
				Vector2(view.x - 2 * GeneralsPanel.LEFT, GeneralsPanel.ROW_H))
		var button := GeneralsPanel.row_button(view, i)
		var portrait := GeneralsPanel.portrait_rect(i)
		assert_true(row.encloses(button) and row.encloses(portrait), "wiersz %d mieści portret i przycisk" % i)
		assert_true(row.position.y >= GeneralsPanel.TAB_Y + GeneralsPanel.TAB_H, "wiersz %d pod zakładkami" % i)
		assert_true(bottom.encloses(row), "wiersz %d nad dolnym paskiem" % i)
		assert_true(not button.intersects(close), "przycisk %d nie na Zamknij" % i)
		assert_true(button.size.y >= 12, "przycisk %d co najmniej 12 px" % i)
		assert_true(button.end.x <= view.x - Hud.CORNER_INSET, "przycisk %d z dala od krawędzi" % i)
		var text := Rect2(Vector2(GeneralsPanel.text_left(), row.position.y),
				Vector2(GeneralsPanel.text_w(view), 3 * PixelFont.LINE))
		assert_true(not text.intersects(button) and not text.intersects(close), "tekst %d obok przycisków" % i)
		assert_true(text.end.y <= row.end.y, "3 linie w wierszu %d" % i)
	assert_true(bottom.encloses(close), "Zamknij nad dolnym paskiem")
	return true


## Wiersze zakładki (#598): rodzaje epoki, generał ze sklepu na końcu z przyciskiem Targ, pełny skład
## daje „Limit 3/3”, a kropka na zakładce znaczy służącego generała z tej epoki.
func test_panel_rows_shop_and_full_roster() -> bool:
	assert_eq(Generals.SHOP.size(), Generals.count(), "znacznik sklepu dla każdego rodzaju")
	assert_eq(Generals.KIND_AGE.size(), Generals.count(), "epoka dla każdego rodzaju")
	var all: Array[int] = []
	for a in 6:
		var kinds := Generals.kinds_in_age(a)
		assert_true(kinds.size() <= 4, "najwyżej 4 wiersze w epoce %d" % a)
		var seen_shop := false
		for k in kinds:
			assert_eq(Generals.KIND_AGE[k], a, "rodzaj %d w swojej epoce" % k)
			assert_true(not seen_shop or Generals.is_shop(k), "generał ze sklepu na końcu")
			seen_shop = seen_shop or Generals.is_shop(k)
		all.append_array(kinds)
	var owner := Generals.new()
	for k in Generals.count():
		owner.add_unique(k)
	all.append_array(GeneralsPanel.tab_kinds(owner, GeneralsPanel.UNIQUE_TAB))
	assert_eq(all.size(), Generals.count(), "każdy rodzaj w jednej zakładce, unikalni w TOP")
	assert_eq(Generals.MESSAGES.size(), Generals.Result.size(), "komunikat dla każdego wyniku")
	assert_eq(GeneralsPanel.button_label(null, true, 0, 0), GeneralsPanel.SHOP_LABEL, "ze sklepu: Targ")
	assert_eq(GeneralsPanel.button_label(null, true, Generals.MAX, 0), GeneralsPanel.SHOP_LABEL, "Targ także przy 3/3")
	assert_eq(GeneralsPanel.button_label(null, false, Generals.MAX, 0), "Limit 3/3", "pełny skład")
	assert_eq(GeneralsPanel.button_label(null, false, 1, 0), "Werbuj %d Zł" % Generals.RECRUIT_GOLD, "werbunek")
	var gs := Generals.new()
	assert_true(not GeneralsPanel.tab_has_general(gs, 0), "bez generałów bez kropki")
	for k in 3:
		gs.roster.append(_general(k))
	assert_true(GeneralsPanel.tab_has_general(gs, 0), "kropka w epoce I")
	assert_true(not GeneralsPanel.tab_has_general(gs, 1), "bez kropki w epoce II")
	assert_eq(GeneralsPanel.row_label(gs, G.CHIEF, 0), GeneralsPanel.TRAIN_LABEL, "zwerbowany: Wyszkol")
	for k in Generals.count():
		assert_true(PixelFont.text_width(GeneralsPanel.row_label(gs, k, 0)) <= int(GeneralsPanel.BUTTON_SIZE.x) - 4,
				"napis przycisku %d mieści się" % k)
	assert_true(PixelFont.text_width("Limit 3/3") <= int(GeneralsPanel.BUTTON_SIZE.x) - 4, "Limit mieści się")
	return true


## Katalog generałów na serwerze (#596) zgodny z grą: rodzaj → epoka i sklep (KIND_AGE, SHOP), perk → epoka
## (PERK_AGE), a Edge Functions mają zakres Generals.count() - 1.
func test_generals_catalog_matches_server() -> bool:
	var sql := _latest_migration_with("function private.generals_catalog()")
	assert_true(not sql.is_empty(), "migracja katalogu")
	var kinds: Array[String] = []
	for k in Generals.count():
		kinds.append("(%d, %d, %s)" % [k, Generals.KIND_AGE[k], "true" if Generals.SHOP[k] else "false"])
	assert_true(sql.contains("  values %s\n" % ", ".join(kinds)), "katalog rodzajów: %s" % ", ".join(kinds))
	var perks: Array[String] = []
	for p in Generals.PERK_AGE.size():
		perks.append("(%d, %d)" % [p, Generals.PERK_AGE[p]])
	var perk_sql := _latest_migration_with("function private.general_perks_catalog()")
	assert_true(perk_sql.contains("  values %s\n" % ", ".join(perks)), "katalog perków: %s" % ", ".join(perks))
	assert_eq(Generals.PERK_AGE.size(), Generals.PERK_NAMES.size(), "epoka dla każdego perka")
	var fits: Array[String] = []
	for k in Generals.count():
		fits.append("(%d, '{%s}'::integer[])" % [k, ", ".join((Generals.THEME_PERKS[Generals.KIND_THEME[k]] as Array).map(str))])
	var fit_sql := _latest_migration_with("function private.general_kind_perks()")
	assert_true(fit_sql.contains("  values %s\n" % ", ".join(fits)), "perki rodzajów: %s" % ", ".join(fits))
	assert_eq(Generals.PERK_CHANGE_GOLD, Generals.RESTORE_GOLD, "serwer liczy obie opłaty jednym licznikiem po 50 zł")
	var ts := FileAccess.get_file_as_string("res://supabase/functions/_shared/generals.ts")
	assert_true(ts.contains("export const MAX_GENERAL = %d;" % (Generals.count() - 1)), "MAX_GENERAL w Edge Functions")
	for f: String in ["launch_attack", "start_attack"]:
		var src := FileAccess.get_file_as_string("res://supabase/functions/%s/index.ts" % f)
		assert_true(src.contains("from \"../_shared/generals.ts\""), "%s bierze MAX_GENERAL ze wspólnego pliku" % f)
		assert_true(not src.contains("const MAX_GENERAL"), "%s bez własnej stałej" % f)
	return true


## Treść najnowszej migracji (po nazwie pliku), która zawiera `needle`.
func _latest_migration_with(needle: String) -> String:
	var files := Array(DirAccess.get_files_at("res://supabase/migrations"))
	files.sort()
	files.reverse()
	for f: String in files:
		if f.ends_with(".sql"):
			var text := FileAccess.get_file_as_string("res://supabase/migrations/" + f)
			if text.contains(needle):
				return text
	return ""


## Licznik złota z łupów PvP w wierszu generała (#1158): tylko przed poziomem 3, ucięty do wymogu, mieści się po PL i EN.
func test_panel_pvp_gold_counter() -> bool:
	var gs := Generals.new()
	gs.roster.append(_general(G.CHIEF))
	gs.roster.append(_general(G.MOUND_BUILDER, 2))
	gs.get_general(G.MOUND_BUILDER).xp = 300
	gs.get_general(G.CHIEF).xp = 40
	assert_eq(gs.pvp_gold_need(G.CHIEF), 0, "awans na 2 bez złota z PvP")
	assert_eq(GeneralsPanel.row_status(gs, G.CHIEF, 0), "Poz. 1 · PD 40/100 · 80 Zł", "poziom 1 bez licznika")
	assert_eq(gs.pvp_gold_need(G.MOUND_BUILDER), 150, "awans na 3: 150 złota z PvP")
	assert_eq(GeneralsPanel.row_status(gs, G.MOUND_BUILDER, 0), "Poz. 2 · PD 300/300 · 150 Zł · łup PvP 0/150",
			"poziom 2 z licznikiem")
	gs.add_pvp_gold(40)
	assert_eq(GeneralsPanel.row_status(gs, G.MOUND_BUILDER, 0), "Poz. 2 · PD 300/300 · 150 Zł · łup PvP 40/150", "40 z łupów")
	gs.add_pvp_gold(9000)
	assert_eq(GeneralsPanel.row_status(gs, G.MOUND_BUILDER, 0), "Poz. 2 · PD 300/300 · 150 Zł · łup PvP 150/150",
			"licznik ucięty do wymogu")
	var w := GeneralsPanel.text_w(Vector2(320, 180))
	assert_true(PixelFont.text_width(GeneralsPanel.row_status(gs, G.MOUND_BUILDER, 0)) <= w, "PL mieści się")
	Lang.load_translations()
	Lang.locale = "en"
	assert_true(PixelFont.text_width(GeneralsPanel.row_status(gs, G.MOUND_BUILDER, 0)) <= w,
			"EN mieści się: %s" % GeneralsPanel.row_status(gs, G.MOUND_BUILDER, 0))
	Lang.locale = "pl"
	gs.get_general(G.MOUND_BUILDER).level = 3
	assert_eq(gs.pvp_gold_need(G.MOUND_BUILDER), Generals.LEVEL_GOLD[4], "poziom 4 też za złoto z PvP")
	gs.get_general(G.MOUND_BUILDER).level = Generals.MAX_LEVEL
	assert_eq(gs.pvp_gold_need(G.MOUND_BUILDER), 0, "najwyższy poziom bez wymogu")
	return true


## Komunikat Wyszkol bez złota z PvP podaje licznik (#1158); inne wyniki jak dotąd.
func test_promote_message_pvp_gold() -> bool:
	var gs := Generals.new()
	gs.roster.append(_general(G.MOUND_BUILDER, 2))
	gs.add_pvp_gold(40)
	assert_eq(GeneralsPanel.promote_message(gs, G.MOUND_BUILDER, Generals.Result.NO_PVP_GOLD),
			"Brakuje złota z łupów PvP: 40/150 Zł", "licznik w komunikacie")
	assert_eq(GeneralsPanel.promote_message(gs, G.MOUND_BUILDER, Generals.Result.NO_XP),
			Generals.MESSAGES[Generals.Result.NO_XP], "inne wyniki bez zmian")
	return true
