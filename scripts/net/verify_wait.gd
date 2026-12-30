class_name VerifyWait
extends RefCounted
## Ataki, których wynik czeka na weryfikację na serwerze (#417, ADR 0023). W trybie `enforce` serwer
## (`public.end_attack`) przyjmuje wynik ze statusem `verifying` i bez łupu, a wynik i łup daje dopiero worker
## weryfikacji. Gra pyta o nie ponownym, idempotentnym `finish_attack` z tą samą treścią: po 5, 10, 20 i 30 s,
## potem co 60 s, gdy gra jest otwarta, oraz przy starcie i po powrocie z tła. Wpis znika po `finished`,
## `failed`, odmowie serwera albo najpóźniej po 24 h.
## Lista leży w osobnym pliku i, inaczej niż `PendingFinish`, nie blokuje nowych ataków. Ma tylko treść
## `finish_attack` (id ataku, wynik i łup z telefonu, ocaleli, zniszczone budynki), numer zamku-bota, liczbę
## poległych do okna wyniku i harmonogram prób (bez danych o graczu). Wszystkie funkcje biorą czas jawnie.
## Wpis przerwany (#431, ADR 0018): atak z planem zatwierdzonym na serwerze trafia tu przed bitwą z samym id
## (AttackFinish.status_request), bez wyniku z telefonu. Zwykły koniec bitwy go usuwa (`settle`), a wynik idzie
## przez PendingFinish jak dotąd. Gdy gra zgaśnie w trakcie bitwy, odpytanie o sam status mówi, co z atakiem
## zrobił serwer: wynik workera, nieudana weryfikacja albo porzucenie bez weryfikacji (tryb off).

const PATH := "user://attack_verify.json"
const VERSION := 1
## Najwięcej ataków czekających na weryfikację; przy kolejnym znika najstarszy.
const MAX_ENTRIES := 8
## Po tylu sekundach od dodania wpis znika bez próby (24 h).
const TTL_S := 86400
## Przerwy między kolejnymi próbami (s); potem LATE_DELAY_S.
const DELAYS: Array[int] = [5, 10, 20, 30]
const LATE_DELAY_S := 60
## Pominięta bitwa (ADR 0251): gracz czeka na wynik, więc pierwsze próby idą co SKIP_DELAY_S, potem jak zwykle.
const SKIP_DELAY_S := 2
const SKIP_TRIES := 10
## Najdłużej tyle sekund od Pomiń nie da się zacząć nowego ataku: poległych zna na razie tylko serwer.
const SKIP_BLOCK_S := 120

## Dopisek w oknie wyniku, gdy wynik czeka na weryfikację (łup z telefonu jako oczekujący).
const PENDING_NOTE := "Kronikarz spisuje bitwę: łup w drodze"
## Linia odblokowania w oknie wyprawy, gdy pierwsza wygrana z botem czeka na serwer.
const BOT_PENDING_NOTE := "Negocjujemy warunki kapitulacji..."
## Pasek komunikatu: serwer potwierdził wynik z telefonu.
const CONFIRMED_MESSAGE := "Kronikarz potwierdził: łup w skarbcu"
## Pasek komunikatu przed nazwą zamku odblokowanego po potwierdzeniu pierwszej wygranej z botem.
const CAPITULATION_PREFIX := "Kapitulacja podpisana: "
## Dopisek w oknie wyniku (i w pasku), gdy serwer policzył bitwę inaczej niż telefon.
const CORRECTED_NOTE := "Kronikarz poprawił przebieg bitwy"
## Pasek komunikatu, gdy weryfikacja się nie udała (bez łupu).
const LOST_MESSAGE := "Kronika zaginęła: bez łupu"
## Dopisek w oknie wyniku przerwanej bitwy, którą rozstrzygnął serwer (#431).
const RESOLVED_NOTE := "Kronikarz dokończył bitwę pod Twoją nieobecność"
## Pasek komunikatu, gdy zasłona po Pomiń zeszła przed wynikiem (ADR 0251); okno wyniku otworzy się samo.
const SKIP_PENDING_MESSAGE := "Kronikarz kończy bitwę: wynik za chwilę"
## Pasek komunikatu, gdy gracz chce zacząć atak przed wynikiem pominiętej bitwy.
const SKIP_BLOCK_MESSAGE := "Poczekaj na wynik poprzedniej bitwy"
## Pasek komunikatu, gdy serwer nie policzył pominiętej bitwy: strat też nie ma.
const SKIP_LOST_MESSAGE := "Kronika zaginęła: armia wraca bez łupu"
## Pasek komunikatu, gdy przerwana bitwa przepadła bez weryfikacji (#431, tryb off).
const ABANDONED_MESSAGE := "Bitwa przerwana: bez łupu"

## Co zrobić z odpowiedzią na próbę.
## WAIT: dalej czeka (verifying, brak sieci), CONFIRMED: wynik serwera zgodny z telefonem,
## CORRECTED: serwer policzył inaczej, LOST: weryfikacja się nie udała, DROPPED: serwer odrzucił wynik,
## RESOLVED: przerwaną bitwę rozstrzygnął serwer, ABANDONED: przerwana bitwa przepadła bez weryfikacji (#431).
enum Outcome { WAIT, CONFIRMED, CORRECTED, LOST, DROPPED, RESOLVED, ABANDONED }


## Jeden atak w weryfikacji.
class Entry:
	extends RefCounted
	## Treść `finish_attack` z bitwy (AttackFinish.request); jej wynik i łup to wynik z telefonu.
	var body: Dictionary = {}
	## Wyprawa na zamek-bota (odblokowanie kampanii po potwierdzeniu).
	var bot := false
	## Numer zamku-bota albo -1 (atak na gracza albo wynik bez znanego zamku).
	var bot_idx := -1
	## Polegli atakującego w ludziach (#862) do okna wyniku po poprawce serwera.
	var fallen := 0
	## Ranni w ludziach (#862), którzy wrócili do oddziałów (#108), do tego samego okna; plik sprzed #108 bez pola: 0.
	var healed := 0
	## Czy z armią pojechał namiot medyka (#642), do tego samego okna; plik sprzed #642 bez pola: nie.
	var tent := false
	## Ile wozów pojechało z armią (#1377), do tego samego okna; plik sprzed #1377 bez pola: 0.
	var wagons := 0
	## Czas dodania (s, Unix).
	var added_unix := 0
	## Ile prób już poszło.
	var tries := 0
	## Najwcześniejszy czas kolejnej próby (s, Unix).
	var next_unix := 0
	## Bitwa przerwana (#431): treść to samo id (pytanie o status), bez wyniku z telefonu.
	var interrupted := false
	## Kiedy gracz pominął bitwę (s, Unix), a jej wynik liczy serwer (ADR 0251); 0: bitwa niepominięta.
	var skipped_unix := 0
	## Generał ataku pominiętej bitwy (PD po wyniku serwera); -1: bez generała.
	var general := -1
	## Oddziały i armia pominiętej bitwy do policzenia poległych w oknie wyniku. Tylko w pamięci: po ponownym starcie
	## gry okno pokazuje wynik bez poległych, jak przy przerwanej bitwie.
	var ids: Array[int] = []
	var army: Array = []

	func attack_id() -> String:
		return str(body.get("attack_id", ""))

	func expired(now_unix: int) -> bool:
		return now_unix - added_unix >= TTL_S

	## Wynik z telefonu z łupem wysłanym serwerowi.
	func claimed() -> BattleResult:
		var r := DefenseLog.parse_result(body.get("result"))
		if r == null:
			return null
		r.loot = DefenseLog.parse_loot(body.get("loot"))
		return r

	func to_dict() -> Dictionary:
		return {"body": body.duplicate(true), "bot": bot, "bot_idx": bot_idx, "fallen": fallen, "healed": healed,
				"tent": tent, "wagons": wagons, "added_unix": added_unix, "tries": tries, "next_unix": next_unix,
				"interrupted": interrupted, "skipped_unix": skipped_unix, "general": general}


## Od najstarszego.
var entries: Array[Entry] = []


## Przerwa przed kolejną próbą po `tries` próbach: 5, 10, 20, 30 s, potem co 60 s.
static func next_delay(tries: int) -> int:
	var i := maxi(0, tries)
	return DELAYS[i] if i < DELAYS.size() else LATE_DELAY_S


## Nowy atak w weryfikacji (ten sam atak drugi raz zastępuje swój wpis). Pierwsza próba po next_delay(0).
func add(body: Dictionary, bot: bool, bot_idx: int, fallen: int, now_unix: int, healed: int = 0,
		tent: bool = false, wagons: int = 0) -> void:
	var e := Entry.new()
	e.body = body.duplicate(true)
	e.bot = bot
	e.bot_idx = bot_idx if bot else -1
	e.fallen = maxi(0, fallen)
	e.healed = maxi(0, healed)
	e.tent = tent
	e.wagons = wagons
	e.added_unix = now_unix
	e.next_unix = now_unix + next_delay(0)
	_put(e)


## Atak z planem zatwierdzonym na serwerze tuż przed bitwą (#431): wpis przerwany z samym id. Gdy gra zgaśnie
## w trakcie bitwy, odpytanie powie, jak atak rozstrzygnął serwer. Pusty id nic nie dodaje.
func add_interrupted(attack_id: String, bot: bool, bot_idx: int, now_unix: int, tent: bool = false,
		wagons: int = 0) -> void:
	if attack_id.is_empty():
		return
	var e := Entry.new()
	e.body = AttackFinish.status_request(attack_id)
	e.interrupted = true
	e.tent = tent
	e.wagons = wagons
	e.bot = bot
	e.bot_idx = bot_idx if bot else -1
	e.added_unix = now_unix
	e.next_unix = now_unix + next_delay(0)
	_put(e)


## Spóźniona odpowiedź startu wyprawy (#457): bitwa poszła już lokalnie, ale odpowiedź z planem znaczy, że serwer
## zatwierdził plan (`begin_bot_attack`) i rozstrzygnie porzucony atak sam (ADR 0018). Wtedy wpis przerwany, jak przy
## zgaszonej grze. Zwraca, czy coś dodano (wtedy trzeba zapisać plik).
func add_late_bot(start: Dictionary, error: String, now_unix: int, tent: bool = false,
		wagons: int = 0) -> bool:
	var id := str(start.get("id", ""))
	var bot_idx := int(start.get("bot_idx", -1))
	if not error.is_empty() or id.is_empty() or bot_idx < 0 or start.get("plan") == null:
		return false
	add_interrupted(id, true, bot_idx, now_unix, tent, wagons)
	return find(id) != null


## Gracz pominął bitwę i serwer przyjął ją do policzenia (ADR 0251): od teraz wpis przerwany czeka na wynik, a próby
## idą gęsto. Zwraca wpis; null, gdy go nie ma.
func skip(attack_id: String, general: int, ids: Array[int], army: Array, now_unix: int) -> Entry:
	var e := find(attack_id)
	if e == null:
		return null
	e.skipped_unix = now_unix
	e.general = general
	e.ids = ids.duplicate()
	e.army = army.duplicate(true)
	e.tries = 0
	e.next_unix = now_unix + SKIP_DELAY_S
	return e


## Czy świeżo pominięta bitwa nie ma jeszcze wyniku, więc nowy atak musi poczekać (najwyżej SKIP_BLOCK_S).
func blocks_attack(now_unix: int) -> bool:
	for e in entries:
		if e.skipped_unix > 0 and now_unix - e.skipped_unix < SKIP_BLOCK_S:
			return true
	return false


## Bitwa skończyła się zwyczajnie (#431): wpis przerwany znika, bo wynik idzie przez PendingFinish. Wpisu
## z wynikiem z telefonu nie rusza. Zwraca, czy coś zniknęło (wtedy trzeba zapisać plik).
func settle(attack_id: String) -> bool:
	var e := find(attack_id)
	if e == null or not e.interrupted:
		return false
	remove(attack_id)
	return true


## Ten sam atak drugi raz zastępuje swój wpis; ponad MAX_ENTRIES znika najstarszy.
func _put(e: Entry) -> void:
	remove(e.attack_id())
	entries.append(e)
	while entries.size() > MAX_ENTRIES:
		entries.remove_at(0)


func find(attack_id: String) -> Entry:
	for e in entries:
		if e.attack_id() == attack_id:
			return e
	return null


func remove(attack_id: String) -> void:
	for i in range(entries.size() - 1, -1, -1):
		if entries[i].attack_id() == attack_id:
			entries.remove_at(i)


## Usuwa wpisy starsze niż TTL_S. Zwraca, czy coś zniknęło (wtedy trzeba zapisać plik).
func prune(now_unix: int) -> bool:
	var before := entries.size()
	for i in range(entries.size() - 1, -1, -1):
		if entries[i].expired(now_unix):
			entries.remove_at(i)
	return entries.size() != before


## Najstarszy wpis, którego próba już wypada; null, gdy nic nie czeka. Wygasłe znikają po drodze.
func due(now_unix: int) -> Entry:
	prune(now_unix)
	for e in entries:
		if e.next_unix <= now_unix:
			return e
	return null


## Próba poszła i wynik dalej czeka (verifying albo brak sieci): następna po next_delay(tries).
func retry_later(e: Entry, now_unix: int) -> void:
	e.tries += 1
	if e.skipped_unix == 0:
		e.next_unix = now_unix + next_delay(e.tries)
	else:
		e.next_unix = now_unix + (SKIP_DELAY_S if e.tries < SKIP_TRIES else next_delay(e.tries - SKIP_TRIES))


## Start gry albo powrót z tła: każdy wpis może iść od razu (po jednym naraz).
func wake(now_unix: int) -> void:
	for e in entries:
		e.next_unix = mini(e.next_unix, now_unix)


## Co zrobić z odpowiedzią `finish_attack` (`finish` z AttackFinish.parse_response, `error` z SupabaseClient).
static func outcome(e: Entry, finish: Dictionary, error: String) -> int:
	if error == SupabaseClient.NETWORK_ERROR or error == ClientVersion.UPDATE_REQUIRED_ERROR:
		return Outcome.WAIT
	if not error.is_empty() or finish.is_empty():
		return Outcome.DROPPED
	match str(finish.get("status", "")):
		AttackFinish.VERIFYING:
			return Outcome.WAIT
		AttackFinish.FAILED:
			return Outcome.LOST
		AttackFinish.ABANDONED:
			return Outcome.ABANDONED
		AttackFinish.FINISHED:
			if e.interrupted:
				return Outcome.RESOLVED
			var server := finish.get("result") as BattleResult
			var loot := finish.get("loot", [] as Array[int]) as Array[int]
			return Outcome.CONFIRMED if same(e.claimed(), server, loot) else Outcome.CORRECTED
	return Outcome.DROPPED


## Czy wynik serwera zgadza się z wynikiem telefonu: wygrana, procent, gwiazdki i łup. Serwer bez wyniku
## w odpowiedzi (starsza Edge Function) porównuje sam łup.
static func same(claimed: BattleResult, server: BattleResult, server_loot: Array[int]) -> bool:
	if claimed == null:
		return false
	if server != null and (server.won != claimed.won or server.percent != claimed.percent
			or server.stars != claimed.stars):
		return false
	return DefenseLog.parse_loot(server_loot) == claimed.loot


## Czy potwierdzona wygrana (`won` według serwera) odblokowuje kolejny zamek-bot przy `beaten` zdobytych.
static func unlocks(e: Entry, won: bool, beaten: int) -> bool:
	return e.bot and unlocks_bot(e.bot_idx, won, beaten)


## Ta sama reguła dla numeru zamku-bota (też zaległy wynik wyprawy z PendingFinish): tylko wygrana z kolejnym
## zamkiem kampanii, więc drugie odblokowanie tego samego zamku nic nie daje. `bot_idx` -1: nieznany zamek.
static func unlocks_bot(bot_idx: int, won: bool, beaten: int) -> bool:
	return bot_idx >= 0 and won and bot_idx == beaten and beaten < BotRoster.COUNT


## Pasek komunikatu po potwierdzeniu: przy pierwszej wygranej z botem nazwa odblokowanego zamku
## (bez „Odblokowany:” z BotPicker.unlock_text), a gdy to był ostatni zamek, sam komunikat potwierdzenia.
static func confirmed_message(e: Entry, won: bool, beaten: int) -> String:
	return bot_message(e.bot_idx if e.bot else -1, won, beaten)


## Komunikat potwierdzenia dla numeru zamku-bota (`bot_idx` -1: atak na gracza albo nieznany zamek).
static func bot_message(bot_idx: int, won: bool, beaten: int) -> String:
	if unlocks_bot(bot_idx, won, beaten) and beaten + 1 < BotRoster.COUNT:
		return Lang.t(CAPITULATION_PREFIX) + BotRoster.title(beaten + 1)
	return Lang.t(CONFIRMED_MESSAGE)


func to_dict() -> Dictionary:
	var out: Array = []
	for e in entries:
		out.append(e.to_dict())
	return {"version": VERSION, "entries": out}


## Lista ze słownika pliku; zły wpis odpada (nie idzie na serwer), a dobre zostają.
static func from_dict(d: Dictionary) -> VerifyWait:
	var w := VerifyWait.new()
	if not (d.get("version", 0) is int or d.get("version", 0) is float) or int(d.get("version", 0)) != VERSION:
		return w
	var raw: Variant = d.get("entries")
	if not raw is Array:
		return w
	for item: Variant in raw as Array:
		var e := _entry(item)
		if e != null and w.find(e.attack_id()) == null and w.entries.size() < MAX_ENTRIES:
			w.entries.append(e)
	return w


## Zapis do pliku; błąd tylko zwraca (gra działa dalej, lista czeka w pamięci).
func write(path: String = PATH) -> Error:
	return SaveGame.write(path, to_dict())


## Odczyt jak przy zapisie gry: plik główny, a gdy go nie ma albo jest zły, pełny .tmp i kopia .bak.
static func read(path: String = PATH) -> VerifyWait:
	for candidate: String in [path, path + ".tmp", path + ".bak"]:
		var data := SaveGame.read(candidate)
		if not data.is_empty():
			return from_dict(data)
	return VerifyWait.new()


static func clear(path: String = PATH) -> void:
	SaveGame.delete(path)


static func _entry(raw: Variant) -> Entry:
	if not raw is Dictionary:
		return null
	var d := raw as Dictionary
	var body: Variant = d.get("body")
	# plik sprzed #431 nie ma pola: wpis z wynikiem z telefonu
	var interrupted: Variant = d.get("interrupted", false)
	if not interrupted is bool or not body is Dictionary:
		return null
	if interrupted as bool:
		if not _status_body(body as Dictionary):
			return null
	elif not PendingFinish.valid_body(body as Dictionary):
		return null
	var bot: Variant = d.get("bot", false)
	var nums: Array[String] = ["bot_idx", "fallen", "added_unix", "tries", "next_unix"]
	for key in nums:
		var v: Variant = d.get(key)
		if not (v is int or (v is float and float(v) == floorf(float(v)))):
			return null
	if not bot is bool:
		return null
	var b := body as Dictionary
	var e := Entry.new()
	e.bot = bot as bool
	e.interrupted = interrupted as bool
	e.tent = d.get("tent", false) is bool and bool(d.get("tent", false))
	e.wagons = PendingFinish.wagons_from(d.get("wagons", 0))
	if e.interrupted:
		e.body = AttackFinish.status_request(str(b["attack_id"]))
	else:
		# po JSON-ie liczby są floatami: treść wraca z liczb całkowitych i bez nieznanych pól
		e.body = {"attack_id": str(b["attack_id"]), "result": DefenseLog.parse_result(b["result"]).to_server(),
				"loot": _ints(b["loot"]), "survivors": _ints(b["survivors"])}
		if not e.bot:
			e.body["destroyed"] = _ints(b.get("destroyed", []))  # zamek-bot powstaje z seeda, ruin nie ma (#99)
		if b.get("quick") is bool and bool(b["quick"]):
			e.body["quick"] = true  # ADR 0251: po niej serwer poznaje pominiętą bitwę, którą liczy sam
	e.bot_idx = clampi(int(d["bot_idx"]), -1, BotRoster.COUNT) if e.bot else -1
	e.fallen = maxi(0, int(d["fallen"]))
	var h: Variant = d.get("healed", 0)
	e.healed = maxi(0, int(h)) if h is int or h is float else 0
	e.skipped_unix = _int(d.get("skipped_unix"), 0) if e.interrupted else 0
	e.general = _int(d.get("general"), -1)
	e.added_unix = int(d["added_unix"])
	e.tries = maxi(0, int(d["tries"]))
	e.next_unix = int(d["next_unix"])
	return e


## Treść wpisu przerwanego: dokładnie niepuste id ataku (bez wyniku, który poszedłby na serwer).
static func _status_body(b: Dictionary) -> bool:
	var id: Variant = b.get("attack_id")
	return b.size() == 1 and id is String and not (id as String).is_empty()


static func _int(v: Variant, fallback: int) -> int:
	return int(v) if v is int or v is float else fallback


static func _ints(raw: Variant) -> Array[int]:
	var out: Array[int] = []
	for v: Variant in raw as Array:
		out.append(int(v))
	return out
