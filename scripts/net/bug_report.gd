class_name BugReport
extends RefCounted
## Zgłoszenie błędu przez gracza (#452, ADR 0056): kontrakt RPC `public.submit_bug_report` (REST), granice pól z migracji
## `*_bug_reports.sql` i komunikaty dla formularza w Ustawieniach. Klient nie jest zaufany: gracza, nick, epokę, status
## i czas ustawia serwer, który też pilnuje limitu (3 na godzinę, 10 na dobę) i wycina JWT i e-maile z opisu.
## Kontekst to tylko wersja gry, platforma, język UI i tryb gry, bez danych osobowych i seeda.
## Treści zgłoszenia ani odpowiedzi serwera nie logujemy.

const PATH := "/rest/v1/rpc/submit_bug_report"
## DESCRIPTION_MIN i DESCRIPTION_MAX z migracji.
const DESCRIPTION_MIN := 10
const DESCRIPTION_MAX := 500
## Kategorie w kolejności przełączania w formularzu (pierwsza to domyślna „inne”).
const CATEGORIES: Array[String] = ["other", "crash", "ui", "battle", "save"]
const CATEGORY_LABELS := {
	"other": "Inne",
	"crash": "Awaria",
	"ui": "Ekran",
	"battle": "Bitwa",
	"save": "Zapis",
}
## Tryb gry w chwili zgłoszenia.
const MODE_MENU := "menu"
const MODE_BUILD := "build"
const MODE_BATTLE := "battle"
## Języki UI w kolejności SettingsPanel.LANGUAGES.
const LANGUAGE_CODES: Array[String] = ["pl", "en"]

enum Result { OK, TOO_SHORT, OFFLINE, LIMITED, REJECTED }

const MESSAGES := {
	Result.OK: "Dziękujemy, zgłoszenie wysłane",
	Result.TOO_SHORT: "Opisz błąd (co najmniej 10 znaków)",
	Result.OFFLINE: "Bez gońca nie wyślesz zgłoszenia",
	Result.LIMITED: "Limit zgłoszeń, spróbuj później",
	Result.REJECTED: "Kancelaria odrzuciła zgłoszenie",
}


## Opis gotowy do wysłania: bez spacji na brzegach i znaków sterujących (nowe linie na spacje), do DESCRIPTION_MAX.
static func clean_description(text: String) -> String:
	var out := ""
	for ch in text:
		out += " " if ch.unicode_at(0) < 32 or ch.unicode_at(0) == 127 else ch
	return out.strip_edges().left(DESCRIPTION_MAX)


static func is_valid(text: String) -> bool:
	return clean_description(text).length() >= DESCRIPTION_MIN


## Następna kategoria po `category` (przycisk „Rodzaj”); nieznana zaczyna od pierwszej.
static func next_category(category: String) -> String:
	return CATEGORIES[(CATEGORIES.find(category) + 1) % CATEGORIES.size()]


static func category_label(category: String) -> String:
	return Lang.t(str(CATEGORY_LABELS.get(category, CATEGORY_LABELS["other"])))


## Kod języka dla indeksu z SettingsPanel.LANGUAGES.
static func language_code(index: int) -> String:
	return LANGUAGE_CODES[clampi(index, 0, LANGUAGE_CODES.size() - 1)]


## Ciało RPC. Wersja i platforma w formacie serwera (jak w raportach błędów, ErrorReports).
static func request(description: String, category: String, language: String, mode: String,
		version: String = ErrorReports.game_version(), platform: String = ErrorReports.platform()) -> Dictionary:
	return {
		"p_description": clean_description(description),
		"p_category": category if CATEGORIES.has(category) else CATEGORIES[0],
		"p_game_version": version,
		"p_platform": platform,
		"p_language": language if LANGUAGE_CODES.has(language) else LANGUAGE_CODES[0],
		"p_mode": mode if [MODE_MENU, MODE_BUILD, MODE_BATTLE].has(mode) else MODE_BUILD,
	}


## Wynik odpowiedzi RPC: 2xx to OK, brak sieci, 408, 429 i 5xx to OFFLINE, błąd `rate_limited` z PostgREST
## (`{"message": "rate_limited"}`) to LIMITED, reszta to REJECTED.
static func result_of(result: int, code: int, body: String) -> int:
	match SupabaseClient.outcome_of(result, code):
		SupabaseClient.Outcome.OK:
			return Result.OK
		SupabaseClient.Outcome.NETWORK:
			return Result.OFFLINE
	var data: Variant = SupabaseConfig.parse_json(body)
	if data is Dictionary and (data as Dictionary).get("message") == "rate_limited":
		return Result.LIMITED
	return Result.REJECTED


static func message(result: int) -> String:
	return Lang.t(str(MESSAGES.get(result, MESSAGES[Result.REJECTED])))
