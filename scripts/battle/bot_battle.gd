class_name BotBattle
extends RefCounted
## Bitwa z zamkiem-botem (#413, ADR 0016) liczona jedną drogą u atakującego i na workerze weryfikacji
## (VerifyJob). Online plan, badania, generał i perk władcy atakującego oraz seed bitwy pochodzą
## z odpowiedzi `start_attack` (serwer bierze je z zamku atakującego na serwerze), więc worker odtworzy
## dokładnie tę bitwę. Bez sieci bitwa idzie z planu i badań z telefonu i z lokalnego seeda (bez łupu, #282).


## Bitwa z botem `bot` armią `army` ([rodzaj, liczba]): zamek z BotRoster, plan (kopia: bitwa nie zmienia
## zapisanego planu), badania, generał, perk władcy i doktryna zamku atakującego (#107). Fale ataku `waves`
## (#691, AttackPlan.waves_from; ZERO bez rezerw) i ich wielkości `sizes` przy 3 i 4 falach (ADR 0172) wpuszczają
## rezerwy; null, gdy łamią limity (Battle.set_waves).
## `ruler`: władca atakującego z perkiem (#872, Wódz: morale na start; #1213, wikingowie).
static func create(bot: BotCastle, army: Array, battle_seed: int, plan: AttackPlan, research: Research,
		general: Generals.General, ruler_perk: int, doctrine: int = CastleDoctrine.Doctrine.NONE,
		waves: Vector2i = Vector2i.ZERO, ruler: String = "", sizes: Array[int] = []) -> Battle:
	var b := Battle.create_squads(bot.grid, bot.objective, army, bot.defenders, spawn_of(bot, plan), battle_seed,
			bot.orders)
	if not bot.techs.is_empty():
		b.apply_research(Battle.Side.DEFENDER, AttackLaunch.research_of(bot.techs))  # działa Redut epoki VI (#1092)
	var copy := AttackPlan.from_dict(plan.to_dict())
	copy.side2 = -1  # na zamku-bocie drugiego startu nie ma (#834, ADR 0110)
	b.set_plan(copy)
	b.apply_research(Battle.Side.ATTACKER, research)  # A1 topory i A2 łuki atakującego (#12)
	b.set_general(Battle.Side.ATTACKER, general)  # generał ataku (#31)
	b.set_ruler_perk(Battle.Side.ATTACKER, ruler_perk)  # Zdobywca (#32)
	b.set_ruler(Battle.Side.ATTACKER, ruler)  # Wódz (#872)
	b.set_doctrine(Battle.Side.ATTACKER, doctrine)  # Rycerska (#107)
	if waves.x > 0 and not b.set_waves(waves.x, waves.y, sizes):
		return null
	return b


## Wejście armii na zamek-bota (#601, ADR 0084): ze strony planu (na bocie każda strona jest wolna), a bez wyboru
## wejście bota z drogi. Zamek bota (brama od strony drogi) się nie zmienia.
static func spawn_of(bot: BotCastle, plan: AttackPlan) -> Vector2i:
	return bot.spawn if plan == null or plan.side < 0 else AttackSide.start_cell(bot.grid.terrain, plan.side)


## Bitwa z danych serwera: odpowiedź `start_attack` (AttackStart.parse_response) albo job workera
## w tym samym kształcie. Null, gdy dane dotyczą innego bota, plan nie pasuje do armii i jej fal
## (ADR 0176), fale (`front`, `squad_limit`, `waves`) łamią limity albo strona startu (`side`, #601) jest zła.
static func from_start(bot: BotCastle, army: Array, start: Dictionary) -> Battle:
	if bot == null or army.is_empty() or int(start.get("bot_idx", -1)) != bot.index:
		return null
	var waves := AttackPlan.waves_from(start.get("front"), start.get("squad_limit"), army.size(), start.get("waves"),
			AttackPlan.units_of(army))
	if waves.x < 0:
		return null
	var sizes := AttackPlan.sizes_from(start.get("waves"))
	var plan := AttackPlan.from_server(start.get("plan"), army.size(), start.get("side"), null,
			AttackPlan.wave_list(army.size(), waves.x, sizes))
	if plan == null:
		return null
	var techs: Array[String] = AttackLaunch.parse_techs(start.get("techs"))
	return create(bot, army, int(start.get("battle_seed", 0)), plan, AttackLaunch.research_of(techs),
			Generals.general_from(start.get("general")), PlayerCastle.ruler_perk_from(start.get("ruler_perk")),
			PlayerCastle.doctrine_from(start.get("doctrine")), waves, Rulers.innate_id(start.get("attacker_ruler")),
			sizes)


## Seed bitwy bez sieci (jak przed #413): z seeda zamku i numeru celu.
static func local_seed(bot: BotCastle, target: int) -> int:
	return PixelCanvas.hash2(bot.seed_value, target, 0xa77) & 0x7fffffff
