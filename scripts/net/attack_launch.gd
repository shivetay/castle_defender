class_name AttackLaunch
extends RefCounted
## Zatwierdzenie planu ataku na gracza (#28, Edge Function `launch_attack`). Plan widział tylko zarys
## zamku i to, co odsłonił zwiad; dopiero po zatwierdzeniu serwer oddaje pełne kopie zamku (`castle`)
## i obrony (`defense`) obrońcy z chwili startu, z których klient liczy bitwę. Serwer przyjmuje wynik
## (`finish_attack`) tylko po zatwierdzeniu. Ponowienie dla tego samego ataku zwraca to samo.
## Powtórka (#29): żądanie niesie plan ataku, a odpowiedź oddaje plan zapisany na serwerze (`plan`,
## surowy, sprawdza go PlayerCastle.apply_launch) i badania atakującego działające w bitwie (`techs`)
## z jego zamku na serwerze. Bitwa liczy się z nich, tak jak powtórka u obrońcy.
## Generał ataku (#31): żądanie niesie tylko rodzaj wybranego generała (`general`, bez niego klucza nie ma,
## więc stary serwer nie odrzuci żądania), a serwer bierze jego poziom i perk z zamku atakującego na
## serwerze i oddaje go w odpowiedzi (`general`: {kind, level, perk} albo null).
## Perk władcy atakującego (#32): żądanie go nie niesie; serwer bierze go z zamku atakującego na serwerze
## i oddaje w odpowiedzi (`ruler_perk`: numer RulerPerks.Perk albo -1). Tak samo doktrynę zamku (#107,
## `doctrine`: numer CastleDoctrine.Doctrine albo -1). Władców sezonowych (#872) serwer zapisuje w ataku przy starcie
## i oddaje jako `attacker_ruler` i `defender_ruler` (Rulers.has_innate albo null; nieznany to brak władcy).
## Wersja symulacji (#354, ADR 0008): żądanie niesie `sim_version` z project.godot, a worker weryfikacji
## liczy atak packiem tej wersji. Wersję bez packa serwer odrzuca kodem `unsupported_version`.
## Strony startu: `side` (fale 1 i 3, ADR 0232) i `side2` (fale 2 i 4, #834) idą tylko, gdy gracz je wybrał; serwer
## przyjmuje je tylko na stronach odsłoniętych zwiadem (inaczej `side_hidden`) i oddaje zapisane w odpowiedzi
## (`side`, `side2` albo null).

const PATH := "/functions/v1/launch_attack"
## Badania atakującego, które serwer podaje do bitwy (`launch_attack`), i te z nich, które mają poziomy (ADR 0244).
const TECHS: Array[String] = ["A1", "A2", "A7", "A67", "A68"]
const LEVELED_TECHS: Array[String] = ["A1", "A2", "A67", "A68"]


static func request(attack_id: String, plan: AttackPlan, general: int = -1) -> Dictionary:
	var d := {"attack_id": attack_id, "plan": plan.to_server() if plan != null else [],
			"sim_version": VerifyJob.project_sim_version()}
	if general >= 0 and general < Generals.count():
		d["general"] = general
	if plan != null:
		plan.put_sides(d)
	return d


## Badania z odpowiedzi serwera: tylko kody, które działają w bitwie po stronie atakującego (TECHS),
## i poziomy jako „A1:3” (LEVELED_TECHS, 2..najwyższy poziom), bez powtórek.
static func parse_techs(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if not raw is Array:
		return out
	for v: Variant in raw as Array:
		var code := str(v) if v is String else ""
		if (code in TECHS or _level_token(code) > 0) and not out.has(code):
			out.append(code)
	return out


## Poziom z wpisu „A1:3” albo 0, gdy to nie jest poprawny poziom technologii ataku.
static func _level_token(token: String) -> int:
	var parts := token.split(":")
	if parts.size() != 2 or not parts[0] in LEVELED_TECHS or not parts[1].is_valid_int():
		return 0
	var n := int(parts[1])
	return n if n >= 2 and n <= TechTree.max_level_any(parts[0]) else 0


## Badania atakującego jako Research z samymi zbadanymi kodami i poziomami (do Battle.apply_research).
static func research_of(techs: Array[String]) -> Research:
	var r := Research.new()
	for code in techs:
		if TechTree.has(code):
			r.done[code] = true
	for token in techs:
		var n := _level_token(token)
		var code := token.split(":")[0]
		if n > 0 and r.is_done(code):
			r.levels[code] = maxi(n, r.level(code))
	return r


## Parsuje JSON odpowiedzi. Pusty słownik = odrzucona / niepełna odpowiedź (kopia zamku musi być obiektem).
## `side` (#601) przechodzi bez zmian (null u starego serwera); sprawdza go AttackPlan.from_server w apply_launch.
static func parse_response(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var castle: Variant = d.get("castle")
	var defense: Variant = d.get("defense")
	if not castle is Dictionary or (castle as Dictionary).is_empty():
		return {}
	return {"id": str(d.get("id", "")), "castle": castle as Dictionary,
			"defense": defense as Dictionary if defense is Dictionary else {},
			"plan": d.get("plan"), "techs": parse_techs(d.get("techs")), "general": d.get("general"),
			"ruler_perk": d.get("ruler_perk"), "doctrine": d.get("doctrine"), "server_losses": d.get("server_losses") == true,
			"attacker_ruler": d.get("attacker_ruler"), "defender_ruler": d.get("defender_ruler"),
			"side": d.get("side"), "side2": d.get("side2")}
