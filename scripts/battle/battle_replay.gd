class_name BattleReplay
extends RefCounted
## Powtórka obrony (#29): bitwa na zamku obrońcy policzona jeszcze raz z danych zapisanych na serwerze
## (AttackReplay), a nie nagranie. Cel, załoga, pułapki, plan i badania atakującego budują się tą samą
## drogą co u atakującego (PlayerCastle.apply_launch i create_battle), a symulacja jest deterministyczna,
## więc obrońca widzi dokładnie ten przebieg, który widział atakujący. Wynik i łup w raporcie pochodzą
## z serwera (atakujący nie ustawia ich sam: limity sprawdza `end_attack`).

## Cel z kopii z chwili startu: zamek obrońcy w tamtym stanie, a nie bieżący.
var castle: PlayerCastle
## Wynik z serwera i łup, który zabrał atakujący (EconomyConfig.Res).
var result: BattleResult
var loot: Array[int] = []
## Koniec ataku (unix s).
var at_s := 0
## Czy z atakującym jechał namiot medyka (#642): sam rysunek przy jego starcie.
var tent := false


## Powtórka z odpowiedzi `attack_replay` (po AttackReplay.parse_response) albo null, gdy kopia, plan albo fale
## ataku (#691) są nieczytelne.
static func from_response(d: Dictionary) -> BattleReplay:
	if d.is_empty():
		return null
	var pc := PlayerCastle.new()
	pc.attack_id = str(d.get("id", ""))
	pc.map_seed = int(d.get("map_seed", 0))
	pc.battle_seed = int(d.get("battle_seed", 0))
	pc.army = (d.get("army", []) as Array).duplicate(true)
	pc.waves = AttackPlan.waves_from(d.get("front"), d.get("squad_limit"), pc.army.size(), d.get("waves"),
			AttackPlan.units_of(pc.army))  # rezerwy (#691)
	pc.wave_sizes = AttackPlan.sizes_from(d.get("waves"))
	if pc.army.is_empty() or pc.waves.x < 0 or not pc.apply_launch({"id": pc.attack_id, "castle": d.get("castle"),
			"defense": d.get("defense", {}), "plan": d.get("plan"), "techs": d.get("techs", []),
			"general": d.get("general"), "ruler_perk": d.get("ruler_perk"), "doctrine": d.get("doctrine"),
			"attacker_ruler": d.get("attacker_ruler"), "defender_ruler": d.get("defender_ruler"),
			"side": d.get("side"), "side2": d.get("side2")}):
		return null
	pc.target.grid.decoy_level = 0  # obrońca widzi własne makiety (#448)
	var r := BattleReplay.new()
	r.castle = pc
	r.result = d.get("result") as BattleResult
	r.loot.assign(d.get("loot", []) as Array)
	r.at_s = int(d.get("at_s", 0))
	r.tent = d.get("tent") == true
	return r if r.result != null else null


## Nowa bitwa od początku (każde obejrzenie liczy się od zera).
func create_battle() -> Battle:
	return castle.create_battle()


## Zamek-cel do narysowania mapy powtórki.
func target() -> BotCastle:
	return castle.target
