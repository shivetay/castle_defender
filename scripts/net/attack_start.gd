class_name AttackStart
extends RefCounted
## Odpowiedź `start_attack` (#166 / #25): seed terenu obrońcy osobno od seeda bitwy.
## Atakujący buduje teren z `map_seed` (`terrain_map`), a bitwę losuje z `battle_seed`.
## Serwer (#25, `public.begin_attack`) blokuje cel na czas ataku, sprawdza tarczę i limit startów.
## Przy ataku na gracza (#28, pełne ukrycie obrony) zwraca tylko zarys budynków (`footprint`), donżon
## (`keep`) i to, co odsłonił zwiad (`intel`); kopie zamku i obrony daje AttackLaunch po zatwierdzeniu planu.
## Wynik wysyła `AttackFinish`.

const PATH := "/functions/v1/start_attack"
## Odmowa: zamek-bot powyżej postępu kampanii na serwerze (#386, ADR 0015).
const BOT_LOCKED := "bot_locked"
## Namiot medyka (#642) zajęty przez nierozliczony atak albo nieznany serwerowi: atak nie rusza.
const TENT_NOT_OWNED := "tent_not_owned"
## Wozy wyprawy (#1377) zajęte przez nierozliczony atak albo nieznane serwerowi: atak nie rusza.
const WAGONS_NOT_OWNED := "wagons_not_owned"
## Odmowa: za dużo startów ataku w ciągu 10 minut.
const RATE_LIMITED := "rate_limited"
## Odmowy Odwetu (#41, ADR 0105): atak za stary, cudzy albo napastnik z innej epoki; atak już pomszczony;
## Odwet w ostatnich 24 h. Te same kody daje karta Odwetu z `find_targets`.
const REVENGE_NOT_FOUND := "revenge_not_found"
const REVENGE_TAKEN := "revenge_taken"
const REVENGE_COOLDOWN := "revenge_cooldown"
## Odmowa: od godziny przed końcem sezonu do rozliczenia nie zaczyna się atak na gracza (#639, ADR 0106).
const SEASON_CLOSING := "season_closing"
## Odmowa: zamek gracza albo celu czeka na zerowanie na start sezonu (#813, ADR 0107).
const SEASON_RESET_PENDING := "season_reset_pending"


## Treść żądania ataku na zamek-bota (`bot_idx` 0..BotRoster.COUNT-1). Z planem (#413, ADR 0016) serwer
## od razu go zatwierdza: zapisuje plan, generała (`general`, rodzaj 0..2), wersję symulacji i badania,
## poziom generała i perk władcy z zamku na serwerze, a odpowiedź je oddaje (BotBattle.from_start).
## Wtedy worker weryfikacji może policzyć tę bitwę jeszcze raz.
## Armia z rezerwami (#691, ADR 0070) idzie w kolejności wejścia z `front` (liczba oddziałów 1. fali); bez rezerw
## (`front` 0 albo cała armia) pola nie ma, więc żądanie przejdzie też przez starszy serwer. Przy 3 i 4 falach
## (ADR 0172) idą też wielkości wszystkich fal `sizes` w polu `waves`.
static func request_bot(bot_idx: int, army: Array = [], plan: AttackPlan = null, general: int = -1,
		front: int = 0, sizes: Array[int] = [], tent: bool = false, wagons: int = 0) -> Dictionary:
	var d := {"bot_idx": bot_idx, "army": army}
	_add_waves(d, army, front, sizes)
	_add_tent(d, tent)
	_add_wagons(d, wagons)
	if plan != null:
		d["plan"] = plan.to_server()
		d["sim_version"] = VerifyJob.project_sim_version()
		if general >= 0 and general < Generals.count():
			d["general"] = general
	return d


## Treść żądania ataku na gracza (`defender_id` = uuid konta), z `front` i `sizes` jak w request_bot. Odwet (#41, ADR 0105):
## `revenge_of` to id ataku tego gracza na mój zamek; serwer sprawdza, że to ten napastnik, i omija jego tarczę.
static func request_player(defender_id: String, army: Array = [], front: int = 0, revenge_of: String = "",
		sizes: Array[int] = [], tent: bool = false, wagons: int = 0) -> Dictionary:
	var d := {"defender_id": defender_id, "army": army}
	_add_waves(d, army, front, sizes)
	_add_tent(d, tent)
	_add_wagons(d, wagons)
	if not revenge_of.is_empty():
		d["revenge_of"] = revenge_of
	return d


## Pole `front` (#691) tylko przy rezerwach: 1. fala krótsza niż armia; `waves` (ADR 0172) tylko od 3 fal.
static func _add_waves(d: Dictionary, army: Array, front: int, sizes: Array[int]) -> void:
	if front > 0 and front < army.size():
		d["front"] = front
		if not sizes.is_empty():
			d["waves"] = sizes


## Pole `tent` (#642) tylko z namiotem medyka: bez niego żądanie przejdzie też przez starszy serwer. Samo „tak”: czy
## namiot jest wolny, sprawdza serwer w swojej kopii zamku.
static func _add_tent(d: Dictionary, tent: bool) -> void:
	if tent:
		d["tent"] = true


## Pole `wagons` (#1377) tylko z wozami, jak `tent`: limit epoki i wolne wozy sprawdza serwer w swojej kopii zamku.
static func _add_wagons(d: Dictionary, wagons: int) -> void:
	if wagons > 0:
		d["wagons"] = wagons


## Czy wartość nadaje się na seed terenu albo bitwy (0..2^31-1; 0 tylko dla botów w bazie).
static func is_seed(value: int) -> bool:
	return value >= 0 and value <= WorldSeed.MAX_SEED


## Parsuje JSON odpowiedzi `start_attack`. Pusty słownik = odrzucona / niepełna odpowiedź.
## Wymaga `map_seed` ≥ 1 (teren gracza albo bota po first_playable) i osobnego `battle_seed`.
static func parse_response(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var map_seed := int(d.get("map_seed", 0))
	var battle_seed := int(d.get("battle_seed", -1))
	if map_seed < 1 or map_seed > WorldSeed.MAX_SEED:
		return {}
	if battle_seed < 0 or battle_seed > WorldSeed.MAX_SEED:
		return {}
	var out := {
		"map_seed": map_seed,
		"battle_seed": battle_seed,
		"id": str(d.get("id", "")),
	}
	# JSON null z Edge ma klucz, ale int(null)→0 / str(null) psują cel — tylko realne typy.
	var bot: Variant = d.get("bot_idx")
	if bot is int or bot is float:
		var idx := int(bot)
		if idx >= 0 and idx < BotRoster.COUNT:
			out["bot_idx"] = idx
			# #413: plan, badania, generał i perk zatwierdzone przez serwer (surowe; sprawdza BotBattle)
			if d.has("plan"):
				out["plan"] = d.get("plan")
				out["techs"] = AttackLaunch.parse_techs(d.get("techs"))
				out["general"] = d.get("general")
				out["ruler_perk"] = d.get("ruler_perk")
				out["doctrine"] = d.get("doctrine")  # doktryna zamku atakującego (#107)
				out["attacker_ruler"] = d.get("attacker_ruler")  # władca sezonowy (#872; surowy, sprawdza Rulers.innate_id)
				out["side"] = d.get("side")  # strona startu (#601; surowa, sprawdza AttackPlan.from_server)
				# #427: straty armii odejmie serwer (bez pola: starszy serwer, telefon odejmuje sam)
				out["server_losses"] = d.get("server_losses") == true
		# fale ataku zapisane na serwerze (#691; surowe, sprawdza AttackPlan.waves_from)
		if d.has("front"):
			out["front"] = d.get("front")
			out["squad_limit"] = d.get("squad_limit")
			out["waves"] = d.get("waves")
	var defender: Variant = d.get("defender_id")
	if defender is String and not (defender as String).is_empty():
		out["defender_id"] = defender as String
		# #28: plan dostaje zarys, donżon i odsłonięte przez zwiad; pełną obronę daje AttackLaunch
		out["footprint"] = TargetSearch.parse_footprint(d.get("footprint", []))
		var keep := TargetSearch.parse_footprint([d.get("keep")])
		if keep.is_empty():
			return {}  # bez donżonu nie ma celu ataku
		out["keep"] = keep[0]
		out["intel"] = ScoutIntel.from_server(d.get("intel"))
		if d.has("front"):
			out["front"] = d.get("front")  # fale ataku (#691), sprawdza PlayerCastle.from_start
			out["squad_limit"] = d.get("squad_limit")
			out["waves"] = d.get("waves")
	return out


## Czy po odmowie startu wyprawy na zamek-bota bitwa się nie zaczyna (#1226, ADR 0016). Lokalna wygrana
## odblokowałaby zamek tylko na telefonie i następny start dostałby `bot_locked`. Inne błędy: bitwa bez serwera.
static func stops_bot_battle(error: String) -> bool:
	return error == BOT_LOCKED or error == RATE_LIMITED or error == TENT_NOT_OWNED or error == WAGONS_NOT_OWNED


## Postęp kampanii z odmowy `bot_locked` (`{"error": "bot_locked", "bots_beaten": N}`): N w zakresie
## 0..BotRoster.COUNT albo -1, gdy odpowiedź go nie niesie.
static func locked_progress(data: Variant) -> int:
	if not data is Dictionary or (data as Dictionary).get("error") != BOT_LOCKED:
		return -1
	var raw: Variant = (data as Dictionary).get("bots_beaten")
	if not (raw is int or raw is float) or float(raw) != floorf(float(raw)):
		return -1
	var n := int(raw)
	return n if n >= 0 and n <= BotRoster.COUNT else -1


## Teren zamku-celu z seeda obrońcy. `first_playable` jest idempotentne dla już grywalnego
## seeda gracza i potrzebne dla surowego seeda z `bot_castles` (jak `BotCastle.generate`).
static func terrain_map(map_seed: int) -> TerrainMap:
	return TerrainMap.generate(WorldSeed.first_playable(map_seed))


## Odmowa `start_attack` mówi, że gracza-celu już nie ma na liście (poza zasięgiem doboru, bez zamku albo
## z nieczytelną obroną): jego karta szarzeje (TargetPicker.mark_gone). Odmowa zwiadu karty nie rusza, bo
## `begin_scout` daje `target_out_of_range` także na tarczę, dobę i zajęty cel (ADR 0162).
static func target_gone(code: String) -> bool:
	return code in ["target_out_of_range", "target_not_found", "defense_invalid"]


## Komunikat dla gracza po odmowie `start_attack` (#240), kod z SupabaseClient.edge_error. Teksty
## mieszczą się w pasku komunikatu (font 8 px, 320 px).
static func error_message(code: String) -> String:
	match code:
		"target_busy":
			return Lang.t("Ten zamek ktoś teraz atakuje. Wybierz inny cel")
		"target_shielded":
			return Lang.t("Zamek jest pod tarczą. Wybierz inny cel")
		"target_recent":
			return Lang.t("Ten zamek zaatakujesz znowu dopiero po dobie")
		"target_out_of_range", "target_not_found", "defense_invalid":
			return Lang.t("Ten cel jest już niedostępny. Szukaj jeszcze raz")
		RATE_LIMITED:
			return Lang.t("Za dużo ataków naraz. Poczekaj chwilę")
		"army_not_owned", "attacker_no_castle", "attacker_not_found":
			return Lang.t("Kancelaria nie zna jeszcze Twojej armii. Spróbuj za chwilę")
		TENT_NOT_OWNED:
			return Lang.t("Namiot jeszcze nie wrócił. Ruszysz bez niego")
		WAGONS_NOT_OWNED:
			return Lang.t("Wozy jeszcze nie wróciły. Ruszysz bez nich")
		"army_over_limit":
			return Lang.t("Armia ponad limit miejsc. Ulepsz Dwór albo Kwatery")
		"castle_invalid":
			return Lang.t("Kancelaria nie przyjęła wieści o zamku. Spróbuj za chwilę")
		"army_over_upkeep":
			return Lang.t("Armia zje więcej, niż daje żywność. Postaw Rybaka")
		"army_siege_unpaid":
			return Lang.t("Machina bez opłaty w złocie nie idzie. Odznacz ją")
		"bad_army":
			return Lang.t("Kancelaria nie uznała tej armii. Sprawdź oddziały")
		"attack_expired":
			return Lang.t("Plan trwał za długo: wybierz cel jeszcze raz")
		"not_launched":
			return Lang.t("Kancelaria nie zatwierdziła planu. Spróbuj jeszcze raz")
		"unsupported_version":
			return Lang.t("Ta wersja nie może atakować. Zaktualizuj grę")
		"side_hidden", "bad_side":
			return Lang.t("Zwiad nie odsłonił tej strony. Zmień obóz")
		BOT_LOCKED:
			return Lang.t("Najpierw zdobądź poprzedni zamek i poślij gońca")
		REVENGE_NOT_FOUND:
			return Lang.t("Tego ataku nie da się już pomścić")
		REVENGE_TAKEN:
			return Lang.t("Ten atak już pomściłeś")
		REVENGE_COOLDOWN:
			return Lang.t("Odwet tylko raz na dobę")
		SEASON_CLOSING:
			return Lang.t("Sezon się kończy. Ataki na graczy w nowym sezonie")
		SEASON_RESET_PENDING:
			return Lang.t("Nowy sezon się zaczyna. Spróbuj za minutę")
		SupabaseClient.NETWORK_ERROR:
			return Lang.t("Goniec nie dotarł. Spróbuj później")
	# SupabaseClient.SERVER_ERROR (5xx, #561), REJECTED_ERROR i nieznane kody
	return Lang.t("Kancelaria nie przyjęła ataku. Spróbuj później")
