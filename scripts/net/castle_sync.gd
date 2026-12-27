class_name CastleSync
extends RefCounted
## Synchronizacja zamku (razem z obroną) z serwerem (#23, seed terenu z #166). Logika bez sieci: treści
## żądań, decyzja po odczycie wiersza z serwera i stan rewizji na telefonie. Sieć prowadzi
## `SupabaseClient`.
##
## Wersjonowanie: `castles.revision` podbija wyzwalacz przy każdym zapisie. Telefon pamięta
## rewizję, od której zaczyna się jego stan (`SyncState`, `user://sync.json`), i zapisuje z filtrem
## `revision=eq.<ta rewizja>`. Gdy ktoś zapisał w międzyczasie, zapis nie trafia w żaden wiersz
## i klient czyta zamek od nowa (konflikt).
##
## Konflikt: serwer wygrywa, gdy ma nowszą rewizję niż ta, od której zaczął stan na telefonie.
## To przypadek kopii zapasowej Androida albo drugiego telefonu na tym samym koncie: stary zapis
## z telefonu nie nadpisze nowszego zamku. Wyjątki: „Zacznij od nowa” (świadomie nadpisuje zamek
## na serwerze) i pierwszy zapis gry sprzed #23, która ma już postęp na telefonie.
##
## Po reinstalacji (to samo konto) telefon nie ma zapisu ani stanu rewizji, więc zamek wraca
## z serwera razem z seedem terenu i tożsamością z onboardingu (#228).

const CASTLES_PATH := "/rest/v1/castles"
const PLAYERS_PATH := "/rest/v1/players"
## Reset zamku przy „Zacznij od nowa” (#560, ADR 0050): Edge Function usuwa zamek, a gra zakłada go od nowa.
const RESET_PATH := "/functions/v1/castle_reset"
const SELECT_OWN := "map_seed,save_version,revision,data,siege_unpaid"
## Sezon zamku i początek łańcucha seedów po zerowaniu przez sezon (#813, ADR 0107), z własnego wiersza `players`,
## oraz chwila ostatniego resetu zamku (#987).
const SELECT_SEASON := "castle_season,season_seed,castle_reset_at"
## Odpowiedź na zapis zamku: nowa rewizja i łup PvP, który serwer scalił z zapasami (#274).
## Najwięcej wpisów rozliczenia strat w jednej odpowiedzi (#427): kilka ataków po 8 oddziałów.
const MAX_ARMY_APPLIED := 64
## Doktryna zamku (#107): liczba płatnych zmian i chwila ostatniej zmiany według zegara serwera (blokada 8 h).
## Utrzymanie machin (#535): nieopłacone machiny i złoto odjęte w tym zapisie (jest też w `loot_applied`).
## Zaopatrzenie armii (#1376): towary zużyte w tym zapisie i reszta premii w ms.
const SELECT_PUSH := "revision,loot_applied,goods_applied,army_applied,doctrine_paid,doctrine_changed_at," \
		+ "siege_unpaid,siege_upkeep_charged,supply_applied,supply_left_ms"
## Kod HTTP, którym serwer odrzuca zapis zamku spoza limitów surowców (#274, SQLSTATE PT422 w wyzwalaczu
## `castles_resources`). Telefon przywraca wtedy zamek z serwera, zamiast ponawiać ten sam zapis.
const REJECTED_HTTP := 422
## Kod odmowy w treści odpowiedzi 422, gdy w zamku jest władca spoza wyboru na sezon (#871, `ruler_locked`).
const RULER_LOCKED := "ruler_locked"
## Kod odmowy 422, gdy zamek wikinga ma ostrokół na poziomie 1–10 albo zlecenie na niego (#1213).
const VIKING_PALISADE := "viking_palisade"
## Pole w `castles.data` z tożsamością gracza z onboardingu (#228).
const PROFILE_KEY := "profile"

## Co zrobić po odczycie własnego wiersza zamku.
enum Action {
	## nic (brak seeda, nowszy format na serwerze, brak tożsamości do pierwszego zapisu)
	NOP,
	## zamku na serwerze nie ma: założyć
	INSERT,
	## zapisać stan z telefonu od rewizji serwera
	PUSH,
	## przywrócić zamek z serwera na telefon
	PULL,
}


## Rewizja zamku na serwerze, od której zaczyna się stan na telefonie. Leży osobno od zapisu
## zamku (`user://sync.json`), żeby „Zacznij od nowa” jej nie skasowało, a reinstalacja tak.
class SyncState:
	extends RefCounted
	const PATH := "user://sync.json"
	## Konto, do którego należy rewizja (inne konto = brak stanu).
	var player_id := ""
	## -1: telefon jeszcze nie zsynchronizował zamku z tym kontem.
	var revision := -1
	## „Zacznij od nowa”: najbliższy zapis nadpisuje zamek na serwerze bez względu na rewizję.
	var force_push := false
	## Zamek z serwera ma wrócić na telefon, ale jeszcze nie leży w zapisie lokalnym (np. zapis się nie
	## udał). Dopóki tak jest, telefon tylko przywraca, nigdy nie nadpisuje serwera starym zamkiem.
	var restore_pending := false
	## Ostatni nick wysłany do `players.nickname` (żeby nie wysyłać go przy każdym zapisie).
	var nickname := ""
	## Sezon, z którego jest zamek na telefonie (#813); -1: nieznany (zamek sprzed sezonów albo przed pierwszym
	## założeniem zamku na tym telefonie).
	var season := -1
	## Serwer usunął zamek („Zacznij od nowa”), a gra jeszcze nie zaczęła nowego (#1212): gracz mógł ją zamknąć na wyborze
	## władcy. Dopóki tak jest, stary zamek z telefonu nie idzie na serwer.
	var restart_pending := false

	func to_dict() -> Dictionary:
		return {"player_id": player_id, "revision": revision, "force_push": force_push,
				"restore_pending": restore_pending, "nickname": nickname, "season": season,
				"restart_pending": restart_pending}

	## Sezon zamku na telefonie dla konta `user_id`; stan innego konta liczy się jak brak stanu.
	func season_for(user_id: String) -> int:
		return season if player_id == user_id else -1

	## Czy na konto `user_id` czeka nieskończone przywrócenie zamku.
	func restore_pending_for(user_id: String) -> bool:
		return restore_pending and player_id == user_id

	## Czy konto `user_id` ma już usunięty zamek i czeka na start od nowa.
	func restart_pending_for(user_id: String) -> bool:
		return restart_pending and player_id == user_id

	## Rewizja dla konta `user_id`; stan innego konta liczy się jak brak stanu.
	func revision_for(user_id: String) -> int:
		return revision if player_id == user_id else -1

	static func from_dict(d: Dictionary) -> SyncState:
		var s := SyncState.new()
		s.player_id = str(d.get("player_id", ""))
		s.revision = maxi(-1, int(d.get("revision", -1)))
		s.force_push = bool(d.get("force_push", false))
		s.restore_pending = bool(d.get("restore_pending", false))
		s.nickname = str(d.get("nickname", ""))
		s.season = maxi(-1, int(d.get("season", -1)))
		s.restart_pending = bool(d.get("restart_pending", false))
		return s

	func save(path: String = PATH) -> Error:
		return SaveGame.write(path, to_dict())

	static func load_from(path: String = PATH) -> SyncState:
		return from_dict(SaveGame.read(path))


## Czy `map_seed` mieści się w zakresie kolumny `castles.map_seed` (1..2^31-1).
static func is_valid_map_seed(map_seed: int) -> bool:
	return map_seed >= 1 and map_seed <= WorldSeed.MAX_SEED


## Treść INSERT: seed terenu tylko przy założeniu zamku.
static func insert_body(player_id: String, map_seed: int, save_version: int, data: Dictionary) -> Dictionary:
	return {
		"player_id": player_id,
		"map_seed": map_seed,
		"save_version": save_version,
		"data": data,
	}


## Treść UPDATE: bez `map_seed` i bez `revision` (te ustala serwer / są niedostępne). `pay_siege` (#1327): prośba
## o opłatę nieopłaconych machin; bez niej pola nie ma, więc zwykły zapis przechodzi też na serwerze bez tej kolumny.
static func update_body(save_version: int, data: Dictionary, pay_siege: bool = false) -> Dictionary:
	var body := {"save_version": save_version, "data": data}
	if pay_siege:
		body["siege_pay"] = true
	return body


## Ścieżka REST do własnego wiersza zamku (filtr po `player_id`).
static func own_path(player_id: String) -> String:
	return "%s?player_id=eq.%s" % [CASTLES_PATH, player_id]


## Odczyt sezonu zamku z własnego wiersza `players` (#813), gdy serwer nie ma zamku.
static func season_path(player_id: String) -> String:
	return "%s?id=eq.%s&select=%s" % [PLAYERS_PATH, player_id, SELECT_SEASON]


## Liczba z pola wiersza albo 0, gdy pola nie ma albo jest null.
static func row_int(row: Dictionary, key: String) -> int:
	var value: Variant = row.get(key)
	return int(value) if value is int or value is float else 0


## Sezon zamku z wiersza `players` (0: zamek sprzed sezonów).
static func castle_season(row: Dictionary) -> int:
	return maxi(0, row_int(row, "castle_season"))


## Zerowanie przez sezon (#813, ADR 0107): `[numer sezonu, początek łańcucha seedów]`, gdy serwer wyzerował zamek
## w sezonie innym niż ten, z którego jest zamek na telefonie (`local_season`); pusta tablica, gdy nie.
## Nowy zamek dostaje seed z `WorldSeed.first_playable(początek)`, a serwer przyjmie tylko seed z tego łańcucha.
static func season_reset(row: Dictionary, local_season: int) -> PackedInt64Array:
	var season := castle_season(row)
	var first := row_int(row, "season_seed")
	if season <= 0 or not is_valid_map_seed(first) or season == local_season:
		return PackedInt64Array()
	return PackedInt64Array([season, first])


## Reset zamku, o którym telefon nie wie (#987): telefon miał już zamek na serwerze (`local_revision` ≥ 0, bez
## „Zacznij od nowa” offline), serwer go nie ma, a wiersz `players` ma ustawione `castle_reset_at`. Wtedy reset
## przeszedł, tylko odpowiedź nie doszła, i stary zamek z telefonu nie może wrócić na serwer jako nowy.
static func reset_unseen(row: Dictionary, local_revision: int, force_push: bool) -> bool:
	return local_revision >= 0 and not force_push and row.get("castle_reset_at") is String


## Odczyt własnego zamku: seed, wersja formatu, rewizja i dane (do przywrócenia).
static func read_path(player_id: String) -> String:
	return own_path(player_id) + "&select=" + SELECT_OWN


## Zapis z kontrolą wersji: trafia w wiersz tylko wtedy, gdy rewizja na serwerze to `base_revision`.
## Odpowiedź (`Prefer: return=representation`) to nowa rewizja z `loot_applied` albo pusta tablica przy konflikcie.
static func push_path(player_id: String, base_revision: int) -> String:
	return "%s&revision=eq.%d&select=%s" % [own_path(player_id), base_revision, SELECT_PUSH]


## Założenie zamku (POST) z tą samą odpowiedzią co zapis.
static func insert_path() -> String:
	return "%s?select=%s" % [CASTLES_PATH, SELECT_PUSH]


static func nickname_path(player_id: String) -> String:
	return "%s?id=eq.%s" % [PLAYERS_PATH, player_id]


## Pierwszy wiersz z odpowiedzi GET albo pusty słownik.
static func first_row(rows: Variant) -> Dictionary:
	if not rows is Array or (rows as Array).is_empty():
		return {}
	var row: Variant = (rows as Array)[0]
	return row as Dictionary if row is Dictionary else {}


## Odczyt `map_seed` z odpowiedzi GET (tablica wierszy) albo 0, gdy brak / zły wiersz.
static func map_seed_from_rows(rows: Variant) -> int:
	var value := int(first_row(rows).get("map_seed", 0))
	return value if is_valid_map_seed(value) else 0


## Rewizja z wiersza albo -1, gdy jej nie ma (np. pusta odpowiedź zapisu = konflikt).
static func revision_from_rows(rows: Variant) -> int:
	var row := first_row(rows)
	var value: Variant = row.get("revision")
	return int(value) if value is int or value is float else -1


## Polegli, których serwer odjął przy tym zapisie (#427, `castles.army_applied`):
## [[id ataku, oddział, odjęci], ...]
## dla Recruitment.settle_losses. Pusta lista, gdy odpowiedź jej nie ma albo jest zła.
static func army_from_rows(rows: Variant) -> Array:
	var raw: Variant = first_row(rows).get("army_applied")
	if not raw is Array or (raw as Array).size() > MAX_ARMY_APPLIED:
		return []
	var out: Array = []
	for entry: Variant in raw as Array:
		if not entry is Array or (entry as Array).size() != 3:
			return []
		var e := entry as Array
		if not e[0] is String or (e[0] as String).is_empty() or not _whole(e[1]) or not _whole(e[2]) \
				or int(e[1]) <= 0 or int(e[2]) < 0 or int(e[2]) > RecruitmentConfig.SQUAD_SIZE:
			return []
		out.append([e[0] as String, int(e[1]), int(e[2])])
	return out


## Towary z nagród fal, które serwer dopisał przy tym zapisie (#843, `castles.goods_applied`, ADR 0104):
## {towar: liczba > 0}. Pusty słownik, gdy odpowiedź ich nie ma albo jest zła (zły towar, ujemna liczba).
static func goods_from_rows(rows: Variant) -> Dictionary:
	return _goods(first_row(rows).get("goods_applied"))


## Towary, które armia zużyła przy tym zapisie (#1376, `castles.supply_applied`), {towar: liczba > 0}.
static func supply_from_rows(rows: Variant) -> Dictionary:
	return _goods(first_row(rows).get("supply_applied"))


## Ile ms premii za zaopatrzenie zostało według serwera (#1376); 0, gdy odpowiedź jej nie ma albo jest zła.
static func supply_left_from_rows(rows: Variant) -> int:
	var v: Variant = first_row(rows).get("supply_left_ms")
	return clampi(int(v), 0, ArmySupply.DAY_MS) if _whole(v) else 0


## {towar: liczba > 0} z obiektu JSON {"numer": liczba}; zły wpis odrzuca całość.
static func _goods(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var out := {}
	for key: Variant in raw as Dictionary:
		var v: Variant = (raw as Dictionary)[key]
		if not key is String or not (key as String).is_valid_int() or not _whole(v):
			return {}
		var good := (key as String).to_int()
		if good < 0 or good >= GoodsConfig.count() or int(v) < 0 or int(v) > GoodsConfig.ARMORY_CAPACITY:
			return {}
		if int(v) > 0:
			out[good] = int(v)
	return out


static func _whole(v: Variant) -> bool:
	return v is int or (v is float and float(v) == floorf(float(v)))


## Stan zmian doktryny zamku po tym zapisie (#107, `castles.doctrine_paid` i `doctrine_changed_at`):
## [płatne zmiany, chwila ostatniej zmiany w unix s albo 0] albo pusta tablica, gdy odpowiedź ich nie ma.
static func doctrine_from_rows(rows: Variant) -> Array[int]:
	var row := first_row(rows)
	var paid: Variant = row.get("doctrine_paid")
	if not _whole(paid) or int(paid) < 0:
		return []
	var at: Variant = row.get("doctrine_changed_at")
	var at_s := DefenseLog.parse_timestamp(at as String) if at is String else 0
	return [int(paid), maxi(0, at_s)]


## Złoto odjęte za utrzymanie machin w tym zapisie (#535, `castles.siege_upkeep_charged`); 0, gdy odpowiedź go nie
## ma albo jest zły.
static func siege_charged_from_rows(rows: Variant) -> int:
	var v: Variant = first_row(rows).get("siege_upkeep_charged")
	return maxi(0, int(v)) if _whole(v) else 0


## Łup PvP, który serwer scalił z zapasami przy tym zapisie (#274, `castles.loot_applied`), w kolejności
## EconomyConfig.Res: dodatni u atakującego, ujemny u obrońcy. Zera, gdy odpowiedź go nie ma albo jest zła.
static func loot_from_rows(rows: Variant) -> Array[int]:
	var out: Array[int] = []
	out.resize(EconomyConfig.count())
	out.fill(0)
	var raw: Variant = first_row(rows).get("loot_applied")
	if not raw is Array or (raw as Array).size() != EconomyConfig.count():
		return out
	for res in EconomyConfig.count():
		var v: Variant = (raw as Array)[res]
		if not (v is int or v is float):
			out.fill(0)
			return out
		out[res] = int(v)
	return out


## Dane zamku wysyłane do `castles.data`: ten sam kształt co lokalny zapis, bez pola world_seed
## (seed stoi w osobnej kolumnie `map_seed`), bez wersji (kolumna `save_version`) i bez lokalnego
## stanu Sprawdź (`seal`). Zwiad (`scout`, #28) idzie na serwer, żeby misja i zwiadowcy w drodze
## przetrwali reinstalację; jego raporty dotyczą na razie tylko zamków-botów. Z tożsamością z onboardingu w `profile`, żeby wróciła po reinstalacji.
static func castle_data(save: Dictionary, identity: PlayerProfile.Identity = null) -> Dictionary:
	var out := save.duplicate(true)
	out.erase("world_seed")
	out.erase("version")
	# Sprawdź z Komendy umocnień (#199) to stan lokalny gracza, serwer go nie potrzebuje
	out.erase("seal")
	# polegli czekający na serwer wracają do oddziałów, bo odejmuje ich serwer (#427, ADR 0019)
	if out.get("recruitment") is Dictionary:
		out["recruitment"] = Recruitment.server_data(out["recruitment"] as Dictionary)
	if identity != null:
		out[PROFILE_KEY] = identity.to_dict()
	return out


## Zapis lokalny (jak `SaveGame.to_dict`) z wiersza serwera albo pusty słownik, gdy wiersz się nie
## nadaje: zły seed, wersja formatu spoza 1..`max_version` albo dane nie są obiektem. Z kolumną `siege_unpaid` (#535)
## nieopłacone machiny trafiają do zapisu wojska.
static func save_from_row(row: Dictionary, max_version: int = SaveGame.FORMAT_VERSION) -> Dictionary:
	var map_seed := int(row.get("map_seed", 0))
	var version := int(row.get("save_version", 0))
	var data: Variant = row.get("data")
	if not is_valid_map_seed(map_seed) or version < 1 or version > max_version or not data is Dictionary:
		return {}
	var save := (data as Dictionary).duplicate(true)
	save.erase(PROFILE_KEY)
	save["version"] = version
	save["world_seed"] = map_seed
	# nieopłacone machiny (#535) stoją w osobnej kolumnie, a lokalnie w zapisie wojska
	if row.get("siege_unpaid") is Dictionary and save.get("recruitment") is Dictionary:
		(save["recruitment"] as Dictionary)["siege_unpaid"] = (row["siege_unpaid"] as Dictionary).duplicate()
	return save


## Tożsamość z wiersza serwera albo null, gdy jej nie ma albo jest niepełna.
static func identity_from_row(row: Dictionary) -> PlayerProfile.Identity:
	var data: Variant = row.get("data")
	if not data is Dictionary:
		return null
	var raw: Variant = (data as Dictionary).get(PROFILE_KEY)
	if not raw is Dictionary:
		return null
	var id := PlayerProfile.Identity.from_dict(raw as Dictionary)
	return id if id.is_complete() else null


## Co zrobić po odczycie własnego wiersza zamku.
## - `local_revision`: rewizja ze `SyncState` (-1: telefon jeszcze nie synchronizował).
## - `local_fresh`: gra wystartowała bez zapisu na telefonie (reinstalacja albo „Zacznij od nowa”).
## - `force_push`: „Zacznij od nowa” ma nadpisać zamek na serwerze.
## - `can_push`: gracz ma tożsamość z onboardingu (bez niej zamek nie idzie na serwer).
static func decide(local_map_seed: int, local_revision: int, local_fresh: bool, force_push: bool,
		can_push: bool, row: Dictionary, format_version: int = SaveGame.FORMAT_VERSION) -> int:
	if row.is_empty():
		return Action.INSERT if can_push and is_valid_map_seed(local_map_seed) else Action.NOP
	# zamek zapisała nowsza wersja gry: tej wersji nie wolno go nadpisać ani wczytać
	if int(row.get("save_version", 0)) > format_version:
		return Action.NOP
	var remote_revision := int(row.get("revision", 0))
	var restorable := not save_from_row(row, format_version).is_empty()
	if force_push:
		return Action.PUSH if can_push else Action.NOP
	# start bez zapisu na telefonie, ale nie z „Zacznij od nowa” (to ustawia force_push): reinstalacja
	# albo utracony zapis, więc zamek wraca z serwera
	if local_fresh and restorable:
		return Action.PULL
	# gra z postępem sprzed #23 (zapis był, rewizji nie) zostaje i idzie na serwer
	if local_revision < 0:
		return Action.PUSH if can_push else Action.NOP
	if remote_revision > local_revision and restorable:
		return Action.PULL
	return Action.PUSH if can_push else Action.NOP
