class_name RulerNet
extends RefCounted
## Władcy gracza z serwera (#871, ADR 0112): kontrakt Edge Function `rulers`. Odblokowania, wybór na sezon i draft
## liczy i zapisuje wyłącznie serwer; klient je pokazuje i wysyła tylko prośbę o wybór albo kolejność w drafcie.
## Odpowiedź jest niezaufana: nieznane identyfikatory władców i liczby spoza zakresu odpadają.
## Draft top 4 ma rodzaj nagrody (#826, ADR 0115): władcy sezonowi (`ruler`) albo unikalni generałowie (`general`,
## warianty to rodzaje Generals.UNIQUE zapisane tekstem, np. "12").
## Władcy ze stylem (wikingowie #1212, ADR 0192; Mieszko I i Jan III #1351, ADR 0238): posiadani władcy na jeden zamek, do
## wyboru tylko bez zamku na serwerze. Pole `vikings` nazywa się jak klucz odpowiedzi, ale niesie ich wszystkich.

const PATH := "/functions/v1/rulers"
const KIND_RULER := "ruler"
const KIND_GENERAL := "general"
## Tytuły listu z serwera do top 4 po sezonie (`private.draft_title`); na nim jest przycisk kolejności.
const DRAFT_TITLE := "Draft władców"
const DRAFT_GENERALS_TITLE := "Draft generałów"
const MAX_SEASON := 100000
## Rozsądna górna granica czasu Unix (rok 2100).
const MAX_TIME_S := 4102444800

const DRAFT_RUNNING := "Draft trwa, wynik przyjdzie w poczcie"
const DRAFT_WON := "Draft: dołącza %s"
const DRAFT_NONE := "Draft: tym razem bez nowego władcy"
const DRAFT_NONE_GENERAL := "Draft: tym razem bez nowego generała"

const ERRORS := {
	"ruler_locked": "Tego władcy jeszcze nie masz",
	"ruler_chosen": "Władca na ten sezon już wybrany",
	"castle_running": "Władcę zmienisz przy nowym zamku",
	"no_season": "Sezon jeszcze się nie zaczął",
	"draft_closed": "Draft już zamknięty",
	"not_in_draft": "Nie jesteś w drafcie",
}
const ERROR_OTHER := "Nie udało się, spróbuj później"
const NO_CONNECTION := "Gońcy nie docierają"


## Stan władców gracza z odpowiedzi `state`.
class State:
	extends RefCounted
	## Zegar serwera w chwili odpowiedzi i czas na telefonie (ms, Time.get_ticks_msec) w chwili jej przyjęcia.
	var now_s := 0
	var received_ms := 0
	## Odblokowani władcy sezonowi (Rulers.SEASONAL) i sezon draftu, z którego każdy przyszedł.
	var unlocked: Dictionary[String, int] = {}
	## Unikalni generałowie z draftu (Generals.UNIQUE) i sezon, z którego każdy przyszedł (#826).
	var generals: Dictionary[int, int] = {}
	## Władcy do wyboru w trwającym sezonie (odblokowani przed jego startem).
	var usable: Array[String] = []
	## Sezon zamku na serwerze, 0 = brak.
	var season := 0
	## Wybór na sezon; pusty, gdy gracz jeszcze nie wybrał.
	var chosen := ""
	## Posiadani władcy ze stylem (Rulers.CASTLE_RULERS), także bez sezonu.
	var vikings: Array[String] = []
	## Władca wybrany do obecnego zamku (władca ze stylem, a po cofnięciu Kasztelan); pusty: obowiązuje wybór na sezon.
	var castle := ""
	## Czy gracz nie ma zamku na serwerze (władcę ze stylem można wybrać).
	var new_castle := false
	## Draft, w którym gracz jest (ostatni rozliczony sezon, miejsce w top 4).
	var has_draft := false
	var draft_kind := KIND_RULER
	var draft_season := 0
	var draft_place := 0
	var draft_closes_at := 0
	var draft_resolved := false
	var draft_prefs: Array[String] = []

	## Zegar serwera teraz: czas z odpowiedzi plus to, co upłynęło na telefonie od jej przyjścia.
	func server_now(ticks_ms: int) -> int:
		return now_s + maxi(0, ticks_ms - received_ms) / 1000

	## Czy gracz może jeszcze wybrać władcę na sezon: sezon jest, wyboru nie ma, a jest kogo wybrać poza Kasztelanem.
	## W trakcie zamku władcy ze stylem wybór na sezon czeka (`castle_running`).
	func can_choose() -> bool:
		return season > 0 and chosen.is_empty() and not usable.is_empty() and (new_castle or castle.is_empty())

	## Władcy ze stylem do wyboru do nowego zamku; pusto w trakcie zamku.
	func viking_choices() -> Array[String]:
		var none: Array[String] = []
		return vikings if new_castle else none

	## Władca, którego gracz ma bez władcy ze stylem: wybór na sezon albo Kasztelan.
	func base_ruler() -> String:
		return chosen if Rulers.is_known(chosen) else Rulers.DEFAULT

	## Władcy na ekranie po „Zacznij od nowa”: ten, którego gracz ma i tak, a za nim władcy ze stylem.
	func new_castle_choices() -> Array[String]:
		var out: Array[String] = [base_ruler()]
		out.append_array(viking_choices())
		return out

	## Czy wybór `id` do nowego zamku trzeba wysłać na serwer. Zostanie przy swoim władcy nie zużywa wyboru na sezon.
	func needs_choice(id: String) -> bool:
		return id != castle and (id != base_ruler() or not castle.is_empty())

	## Serwer potwierdził, że zamku już nie ma (reset, start sezonu), a ten stan może być sprzed tej chwili.
	func castle_gone() -> void:
		if not new_castle:
			new_castle = true
			castle = ""

	## Władcy do wyboru po kolei: Kasztelan, a za nim odblokowani przed startem sezonu. Władców ze stylem tu na razie nie ma
	## (decyzja właścicielki, #1212): wybiera się ich po „Zacznij od nowa” (`new_castle_choices`), a władców testerów także
	## na starcie sezonu (`season_start_choices`).
	func choices() -> Array[String]:
		var out: Array[String] = [Rulers.DEFAULT]
		for id in Rulers.SEASONAL:
			if usable.has(id):
				out.append(id)
		return out

	## Władcy testerów do wyboru do nowego zamku na starcie sezonu (#1390); pusto w trakcie zamku.
	func tester_choices() -> Array[String]:
		var out: Array[String] = []
		out.assign(viking_choices().filter(Rulers.is_tester))
		return out

	## Władcy na ekranie „Nowy sezon”: odblokowani na sezon (gdy wyboru jeszcze nie było), a za nimi władcy testerów,
	## bo sezon zeruje zamek, a admin mógł ich przyznać wcześniej (#1390).
	func season_start_choices() -> Array[String]:
		var out: Array[String] = [base_ruler()]
		if can_choose():
			out = choices()
		out.append_array(tester_choices())
		return out

	## Czy kolejność w drafcie da się jeszcze zmienić w chwili `at_s` (zegar serwera).
	func draft_open(at_s: int) -> bool:
		return has_draft and not draft_resolved and at_s < draft_closes_at

	## Sezon draftu, z którego gracz ma wariant `id` rodzaju draftu; 0, gdy go nie ma.
	func won_in(id: String) -> int:
		if draft_kind == KIND_GENERAL:
			return generals.get(int(id), 0) if id.is_valid_int() else 0
		return unlocked.get(id, 0)

	## Kolejność w oknie draftu: zapisane preferencje, potem reszta w stałej kolejności, bez posiadanych wariantów.
	func draft_order() -> Array[String]:
		var out: Array[String] = []
		for id: String in draft_prefs + RulerNet.variants(draft_kind):
			if won_in(id) == 0 and not out.has(id):
				out.append(id)
		return out

	## Wariant z draftu sezonu `season_number`; pusty, gdy gracz nic z niego nie dostał.
	func draft_win(season_number: int) -> String:
		for id in RulerNet.variants(draft_kind):
			if won_in(id) == season_number:
				return id
		return ""

	## Linia o drafcie poprzedniego sezonu na ekranie „Nowy sezon”; pusta, gdy gracz w nim nie był.
	func draft_line(prev_season: int) -> String:
		if not has_draft or draft_season != prev_season:
			return ""
		if not draft_resolved:
			return Lang.t(DRAFT_RUNNING)
		var won := draft_win(draft_season)
		if won.is_empty():
			return Lang.t(DRAFT_NONE_GENERAL) if draft_kind == KIND_GENERAL else Lang.t(DRAFT_NONE)
		return Lang.t(DRAFT_WON) % RulerNet.variant_name(draft_kind, won)

	## Władca zamku według serwera: wybrany do tego zamku, a bez niego wybór na sezon albo Kasztelan.
	func locked_fix() -> String:
		return base_ruler() if castle.is_empty() else castle


## Warianty draftu rodzaju `kind` w stałej kolejności.
static func variants(kind: String) -> Array[String]:
	if kind != KIND_GENERAL:
		return Rulers.SEASONAL.duplicate()
	var out: Array[String] = []
	for k in Generals.count():
		if Generals.is_unique(k):
			out.append(str(k))
	return out


## Imię wariantu do napisów: władca albo generał z imieniem.
static func variant_name(kind: String, id: String) -> String:
	if kind == KIND_GENERAL:
		return Generals.full_name(int(id))
	return Rulers.ruler_name(id)


## Perk wariantu do wiersza draftu.
static func variant_perk(kind: String, id: String) -> String:
	if kind == KIND_GENERAL:
		return Lang.t(Generals.MAIN_PERKS[int(id)])
	return Rulers.perk_text(id)


## Portret wariantu do wiersza draftu.
static func variant_texture(kind: String, id: String) -> ImageTexture:
	if kind == KIND_GENERAL:
		return PortraitArt.general_texture(int(id))
	return PortraitArt.ruler_texture(id)


## Tytuł draftu rodzaju `kind` (list, okno kolejności, przycisk w panelu władcy).
static func draft_title(kind: String) -> String:
	return Lang.t(DRAFT_GENERALS_TITLE) if kind == KIND_GENERAL else Lang.t(DRAFT_TITLE)


static func state_request() -> Dictionary:
	return {"action": "state"}


static func choose_request(ruler: String) -> Dictionary:
	return {"action": "choose", "ruler": ruler}


static func prefs_request(order: Array[String]) -> Dictionary:
	return {"action": "prefs", "prefs": order}


## Stan z odpowiedzi `state` albo null, gdy odpowiedź się nie nadaje (brak zegara serwera).
static func parse_state(data: Variant, ticks_ms: int = 0) -> State:
	if not data is Dictionary:
		return null
	var d := data as Dictionary
	var now := _int(d.get("now"), 1, MAX_TIME_S, -1)
	if now < 0:
		return null
	var s := State.new()
	s.now_s = now
	s.received_ms = ticks_ms
	var raw: Variant = d.get("unlocked")
	if raw is Array:
		for item: Variant in raw as Array:
			if not item is Dictionary:
				continue
			var u := item as Dictionary
			var id := str(u.get("ruler", ""))
			var season := _int(u.get("season"), 1, MAX_SEASON, -1)
			if not Rulers.is_seasonal(id) or season < 0 or s.unlocked.has(id):
				continue
			s.unlocked[id] = season
			if u.get("usable") == true:
				s.usable.append(id)
	raw = d.get("generals")
	if raw is Array:
		for item: Variant in raw as Array:
			if not item is Dictionary:
				continue
			var g := item as Dictionary
			var kind := _int(g.get("kind"), 0, Generals.count() - 1, -1)
			var season := _int(g.get("season"), 1, MAX_SEASON, -1)
			if kind < 0 or not Generals.is_unique(kind) or season < 0 or s.generals.has(kind):
				continue
			s.generals[kind] = season
	s.season = _int(d.get("season"), 1, MAX_SEASON, 0)
	var chosen := str(d.get("chosen")) if d.get("chosen") is String else ""
	s.chosen = chosen if s.season > 0 and Rulers.is_known(chosen) else ""
	raw = d.get("vikings")
	if raw is Array:
		for id in Rulers.CASTLE_RULERS:
			if (raw as Array).has(id):
				s.vikings.append(id)
	var castle_ruler := str(d.get("castle")) if d.get("castle") is String else ""
	s.castle = castle_ruler if Rulers.is_known(castle_ruler) else ""
	s.new_castle = d.get("new_castle") is bool and d["new_castle"]
	_read_draft(s, d.get("draft"))
	return s


## Draft gracza z odpowiedzi; bez pełnych danych (sezon, miejsce, termin) gracza w drafcie nie ma.
static func _read_draft(s: State, raw: Variant) -> void:
	if not raw is Dictionary:
		return
	var r := raw as Dictionary
	var season := _int(r.get("season"), 1, MAX_SEASON, -1)
	var place := _int(r.get("place"), 1, 100, -1)
	var closes := _int(r.get("closes_at"), 1, MAX_TIME_S, -1)
	var kind := str(r.get("kind"))
	if kind not in [KIND_RULER, KIND_GENERAL] or season < 0 or place < 0 or closes < 0:
		return
	s.has_draft = true
	s.draft_kind = kind
	s.draft_season = season
	s.draft_place = place
	s.draft_closes_at = closes
	s.draft_resolved = r.get("resolved") == true
	s.draft_prefs = parse_prefs({"prefs": r.get("prefs")}, kind)


## Wybrany władca z odpowiedzi `choose`; pusty, gdy odpowiedź się nie nadaje.
static func parse_choose(data: Variant) -> String:
	if not data is Dictionary:
		return ""
	var id := str((data as Dictionary).get("ruler", ""))
	return id if Rulers.is_known(id) else ""


## Kolejność draftu rodzaju `kind` z odpowiedzi `prefs`; pusta, gdy odpowiedź się nie nadaje.
static func parse_prefs(data: Variant, kind: String) -> Array[String]:
	var out: Array[String] = []
	if not data is Dictionary or not (data as Dictionary).get("prefs") is Array:
		return out
	var allowed := variants(kind)
	for v: Variant in (data as Dictionary).get("prefs") as Array:
		var id := str(v) if v is String else ""
		if allowed.has(id) and not out.has(id):
			out.append(id)
	return out


## Kolejność `order` z władcą na miejscu `i` przesuniętym o jedno wyżej (pierwszy zostaje).
static func move_up(order: Array[String], i: int) -> Array[String]:
	var out: Array[String] = order.duplicate()
	if i <= 0 or i >= out.size():
		return out
	var id: String = out[i]
	out[i] = out[i - 1]
	out[i - 1] = id
	return out


## Tekst błędu dla gracza z kodu odpowiedzi.
static func error_text(code: String) -> String:
	if code == SupabaseClient.NETWORK_ERROR:
		return Lang.t(NO_CONNECTION)
	return str(Lang.t(str(ERRORS.get(code, Lang.t(ERROR_OTHER)))))


## Czy list to zaproszenie do draftu (tytuł ustala serwer).
static func is_draft_letter(m: MailNet.Message) -> bool:
	return m != null and (m.key_title == DRAFT_TITLE or m.key_title == DRAFT_GENERALS_TITLE)


static func _int(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if v is float and is_equal_approx(v as float, roundf(v as float)):
		v = int(v as float)
	if not v is int or (v as int) < lo or (v as int) > hi:
		return fallback
	return v as int
