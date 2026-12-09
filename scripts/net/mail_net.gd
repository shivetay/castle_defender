class_name MailNet
extends RefCounted
## Poczta władcy (#411, ADR 0025): kontrakt skrzynki (`public.mail_inbox`, REST RPC), oznaczania jako przeczytane
## (`public.mail_mark_read`) i odbioru nagrody (Edge Function `mail_claim`). Wiadomości pisze właścicielka w panelu
## admina, więc treść z serwera jest niezaufana: tekst przechodzi przez znaki fontu (nieznane jako „?”), długości
## i nagrody są przycinane do granic z migracji, a skrzynka ma najwyżej INBOX_MAX wiadomości. Nagrodę dopisuje
## serwer do zamku (`castle_loot_pending` → `loot_applied`), telefon tylko pokazuje stan.

const INBOX_PATH := "/rest/v1/rpc/mail_inbox"
const READ_PATH := "/rest/v1/rpc/mail_mark_read"
const CLAIM_PATH := "/functions/v1/mail_claim"
## Granice z migracji `*_mail.sql`: MAIL_INBOX_MAX = 30, tytuł do 24 znaków, treść do 240,
## MAIL_RES_MAX = 5000, MAIL_GOLD_MAX = 500.
const INBOX_MAX := 30
const TITLE_MAX := 24
const BODY_MAX := 240
const RES_MAX := 5000
const GOLD_MAX := 500
## Wiadomość wygasa najpóźniej po 365 dniach.
const MAX_LEFT_MS := 365 * 24 * 3600 * 1000
## Odświeżanie licznika nowych wiadomości online (jak flagi, ADR 0021).
const REFRESH_S := 900
const UNKNOWN_CHAR := "?"

const NO_CONNECTION := "Poczta wymaga gońców"
const STORAGE_FULL := "Zwolnij miejsce w magazynie"
const ERROR_TEXT := {
	"storage_full": STORAGE_FULL,
	"already_claimed": "Nagroda już odebrana",
	"mail_unavailable": "Wiadomość wygasła",
	"no_reward": "Brak nagrody",
	"no_castle": "Kancelaria nie zna jeszcze zamku",
	"update_required": "Zaktualizuj grę",
	"network": NO_CONNECTION,
}


class Message:
	extends RefCounted
	var id := 0
	## Tytuł i treść do pokazania: wersja EN listu serwera, gdy gra jest po angielsku i serwer ją dał.
	var title := ""
	var body := ""
	## Polski tytuł z serwera: po nim gra rozpoznaje listy serwera (np. draft), niezależnie od języka.
	var key_title := ""
	## Nagroda w kolejności EconomyConfig.Res albo pusta tablica (wiadomość bez nagrody).
	var reward: Array[int] = []
	var read := false
	var claimed := false
	## Ile ms zostało do wygaśnięcia według serwera (od chwili pobrania).
	var left_ms := 0

	func has_reward() -> bool:
		return not reward.is_empty()

	## Nowa: nieprzeczytana albo z nagrodą do odebrania (zwój przy portrecie).
	func is_news() -> bool:
		return not read or (has_reward() and not claimed)


## Wiadomości z odpowiedzi `mail_inbox` w kolejności serwera (najnowsza pierwsza). Zły wiersz jest pomijany.
static func parse_inbox(rows: Variant) -> Array[Message]:
	var out: Array[Message] = []
	if not rows is Array:
		return out
	for raw: Variant in rows as Array:
		if out.size() >= INBOX_MAX:
			break
		if not raw is Dictionary:
			continue
		var m := message_from(raw as Dictionary)
		if m != null:
			out.append(m)
	return out


## Wiadomość z wiersza skrzynki albo null (złe id albo pusty tekst).
static func message_from(r: Dictionary) -> Message:
	var id := _int(r.get("id"), -1)
	if id <= 0:
		return null
	var m := Message.new()
	m.id = id
	m.title = safe_text(r.get("title"), TITLE_MAX)
	m.body = safe_text(r.get("body"), BODY_MAX)
	if m.title.is_empty() or m.body.is_empty():
		return null
	m.key_title = m.title
	if Lang.locale != "pl":
		# list serwera po angielsku (`*_mail_english.sql`); list z panelu jest bez wersji EN i zostaje jak jest
		var title_en := safe_text(r.get("title_en"), TITLE_MAX)
		var body_en := safe_text(r.get("body_en"), BODY_MAX)
		if not title_en.is_empty() and not body_en.is_empty():
			m.title = title_en
			m.body = body_en
	m.reward = parse_reward(r.get("reward"))
	m.read = r.get("read_at") != null
	m.claimed = r.get("claimed_at") != null and m.has_reward()
	var exp_ms := ShopNet.iso_ms(r.get("expires_at") as String) if r.get("expires_at") is String else -1
	var now_ms := ShopNet.iso_ms(r.get("server_now") as String) if r.get("server_now") is String else -1
	m.left_ms = clampi(exp_ms - now_ms, 0, MAX_LEFT_MS) if exp_ms >= 0 and now_ms >= 0 else 0
	return m


## Nagroda: 4 liczby 0..granica, co najmniej jedna większa od 0; inaczej pusta tablica.
static func parse_reward(v: Variant) -> Array[int]:
	var out: Array[int] = []
	if not v is Array or (v as Array).size() != EconomyConfig.count():
		return out
	var any := false
	for i in EconomyConfig.count():
		var n := clampi(_int((v as Array)[i], 0), 0, GOLD_MAX if i == EconomyConfig.Res.GOLD else RES_MAX)
		any = any or n > 0
		out.append(n)
	if not any:
		out.clear()
	return out


## Czy w skrzynce jest coś nowego (zwój przy portrecie).
static func has_news(list: Array[Message]) -> bool:
	for m in list:
		if m.is_news():
			return true
	return false


static func find(list: Array[Message], message_id: int) -> Message:
	for m in list:
		if m.id == message_id:
			return m
	return null


static func claim_request(message_id: int) -> Dictionary:
	return {"message_id": message_id}


static func read_request(message_id: int) -> Dictionary:
	return {"p_id": message_id}


## Odpowiedź `mail_claim`: {message_id, reward} albo pusty słownik, gdy zła.
static func parse_claim(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var id := _int(d.get("message_id"), -1)
	var reward := parse_reward(d.get("reward"))
	if id <= 0 or reward.is_empty():
		return {}
	return {"message_id": id, "reward": reward}


## Czy nagroda zmieści się w magazynie według telefonu (rozstrzyga serwer); złoto nie ma magazynu.
static func fits_storage(reward: Array[int], amounts: Array[int], caps: Array[int]) -> bool:
	for i in reward.size():
		if reward[i] > 0 and EconomyConfig.is_capped(i) and i < amounts.size() and i < caps.size() \
				and amounts[i] + reward[i] > caps[i]:
			return false
	return true


## Nagroda jednym tekstem z ikonami surowców, np. „300 Dr 40 Zł”.
static func reward_text(reward: Array[int]) -> String:
	var parts: PackedStringArray = []
	for i in reward.size():
		if reward[i] > 0:
			parts.append("%d %s" % [reward[i], EconomyConfig.SHORT_NAMES[i]])
	return " ".join(parts)


## Tekst błędu odbioru dla gracza.
static func error_text(code: String) -> String:
	return str(Lang.t(str(ERROR_TEXT.get(code, Lang.t("Odbiór nieudany")))))


## Tekst z panelu admina tylko ze znaków fontu: nieznany znak to „?”, znak ikony też (żeby admin nie wstawił ikon
## surowców), pojedyncze spacje, najwyżej `max_len` znaków.
static func safe_text(v: Variant, max_len: int) -> String:
	if not v is String:
		return ""
	var out := ""
	for ch in PlayerProfile.clean_name(v as String):
		var up := ch.to_upper()
		if ch == " " or (ch != PixelFont.ICON_MARK and (PixelFont.GLYPHS.has(up) or PixelFont.ACCENTED.has(up))):
			out += ch
		else:
			out += UNKNOWN_CHAR
	return out.substr(0, max_len).strip_edges()


static func _int(v: Variant, fallback: int) -> int:
	if v is int:
		return v as int
	if v is float and is_finite(v as float):
		return int(v as float)
	return fallback
