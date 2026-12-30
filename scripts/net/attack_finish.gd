class_name AttackFinish
extends RefCounted
## Kontrakt `finish_attack` (#25): treść żądania z wynikiem bitwy i odpowiedź serwera. Serwer
## (`public.end_attack`) przyjmuje wynik tylko dla własnego ataku w toku, w 10 minut od startu,
## i odrzuca łup ponad niechronione zapasy obrońcy albo ponad capacity ocalałych (UnitTypes.CARRY).
## Ponowienie dla zakończonego ataku zwraca zapisany wynik, więc klient może bezpiecznie powtórzyć żądanie.

const PATH := "/functions/v1/finish_attack"
## Najwięcej id zniszczonych budynków w żądaniu (to samo sprawdza Edge Function). MAX_DESTROYED = 200
const MAX_DESTROYED := 200


## Treść żądania: id ataku ze `start_attack`, wynik (BattleResult.to_server), łup w kolejności
## EconomyConfig.Res i ocaleli w każdym oddziale armii wysłanej przy starcie (Battle.survivors),
## dopełnieni zerami do liczby oddziałów, oraz id zniszczonych budynków obrońcy (#99,
## BattleResult.destroyed_ids). Serwer (`public.record_destroyed`) przyjmuje tylko gotowe budynki
## z kopii zamku, bez wału i palisady, i nie więcej, niż wynika z procentu zniszczeń.
## `quick` (#260, ADR 0082): szybka bitwa opłacona złotem. Serwer zapisuje ją jako wydatek złota, a wyniku bez
## tej flagi, który przyszedł szybciej niż oglądanie w tempie ×4, nie honoruje.
static func request(attack_id: String, result: BattleResult, squads: int, alive: Array[int],
		quick: bool = false) -> Dictionary:
	var survivors: Array[int] = []
	for i in squads:
		survivors.append(maxi(0, alive[i]) if i < alive.size() else 0)
	var loot: Array[int] = []
	for res in EconomyConfig.count():
		loot.append(maxi(0, result.loot[res]) if res < result.loot.size() else 0)
	var destroyed: Array[int] = []
	for id in result.destroyed_ids:
		if id > 0 and destroyed.size() < MAX_DESTROYED:
			destroyed.append(id)
	var body := {"attack_id": attack_id, "result": result.to_server(), "loot": loot, "survivors": survivors,
			"destroyed": destroyed}
	if quick:
		body["quick"] = true
	return body


## Zapytanie o sam status ataku (#431): samo id, bez wyniku. Serwer niczego nie zmienia i odpowiada statusem
## własnego ataku: `verifying` (w toku albo czeka na worker), `finished` (wynik i łup z serwera), `failed`
## albo `abandoned` (porzucony bez weryfikacji). Tak telefon poznaje wynik bitwy przerwanej zamknięciem gry,
## którą rozstrzygnął worker (ADR 0018).
static func status_request(attack_id: String) -> Dictionary:
	return {"attack_id": attack_id}


## Pomiń bez wyniku (ADR 0251): bitwę kończy serwer, a odpowiedź jest jak na sam status. Gdy serwer jej nie policzy
## (tryb bez `enforce`, starsza Edge Function), odpowiedź jest błędem i resztę liczy telefon.
static func skip_request(attack_id: String) -> Dictionary:
	return {"attack_id": attack_id, "quick": true}


## Statusy odpowiedzi (#417, ADR 0023): wynik przyjęty, wynik czeka na weryfikację na serwerze (enforce)
## i weryfikacja się nie udała (bez łupu). `abandoned` tylko w odpowiedzi na sam status (#431).
const FINISHED := "finished"
const VERIFYING := "verifying"
const FAILED := "failed"
const ABANDONED := "abandoned"
## Odpowiedź tylko na Pomiń (ADR 0251) i zarazem kod błędu dla gry: serwer nie policzy bitwy, więc liczy ją telefon.
const LOCAL := "local"


## Odpowiedź serwera: `{"status", "loot", "result"}`. Przy `finished` łup przyjęty przez serwer
## (w kolejności EconomyConfig.Res) i wynik serwera (null, gdy serwer go nie podał); przy `verifying` wynik
## z telefonu i pusty łup (łup przyjdzie po weryfikacji; w odpowiedzi na sam status jawny `"result": null`,
## bo wyniku z telefonu nie ma, #431); przy `failed` i `abandoned` bez łupu i wyniku. Pusty słownik =
## odpowiedź niepełna. `survivors`: ocaleli według serwera, tylko po pominiętej bitwie bez wyniku z telefonu (ADR 0251).
## Sam łup do magazynu dolicza odpowiedź na zapis zamku (`loot_applied`).
static func parse_response(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var status := str(d.get("status", ""))
	var none: Array[int] = []
	match status:
		FAILED, ABANDONED:
			return {"status": status, "loot": none, "result": null}
		VERIFYING:
			if d.has("result") and d["result"] == null:
				return {"status": VERIFYING, "loot": none, "result": null}
			var claimed := DefenseLog.parse_result(d.get("result"))
			if claimed == null:
				return {}
			return {"status": VERIFYING, "loot": none, "result": claimed}
		FINISHED:
			pass
		_:
			return {}
	var raw: Variant = d.get("loot")
	if not raw is Array or (raw as Array).size() != EconomyConfig.count():
		return {}
	var loot: Array[int] = []
	for v: Variant in raw as Array:
		if not (v is int or v is float):
			return {}
		loot.append(maxi(0, int(v)))
	return {"status": FINISHED, "loot": loot, "result": DefenseLog.parse_result(d.get("result")),
			"survivors": _survivors(d.get("result"))}


static func _survivors(raw: Variant) -> Array[int]:
	var out: Array[int] = []
	var list: Variant = (raw as Dictionary).get("survivors") if raw is Dictionary else null
	if not list is Array:
		return out
	for v: Variant in list as Array:
		out.append(maxi(0, int(v)) if v is int or v is float else 0)
	return out


## Ile razy klient wysyła wynik po błędzie sieci, zanim się podda (#240), i przerwa między próbami (s).
const RETRIES := 4
const RETRY_S := 3.0


## Dopisek w oknie wyniku, gdy serwer nie przyjął wyniku (#240): wtedy łupu nie ma. Bez sieci wynik
## czeka w `PendingFinish` i idzie na serwer po połączeniu (#99), więc łup może jeszcze przyjść.
static func error_note(code: String) -> String:
	match code:
		"attack_expired":
			return Lang.t("Atak trwał za długo: bez łupu")
		SupabaseClient.NETWORK_ERROR:
			return Lang.t("Brak gońca: wynik wyślę później")
		ClientVersion.UPDATE_REQUIRED_ERROR:
			# #336: wynik czeka w PendingFinish i wróci na serwer po aktualizacji gry
			return Lang.t("Zaktualizuj grę: wynik wyślę później")
	return Lang.t("Kancelaria odrzuciła wynik: bez łupu")
