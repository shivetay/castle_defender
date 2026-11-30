class_name GoogleAuth
extends RefCounted
## Logowanie kontem Google (#292, ADR 0032), logika bez sieci. Telefon dostaje z Credential Manager
## (wtyczka Androida DunholdGoogle, `GoogleSignIn`) token ID Google i przekazuje go Supabase Auth:
## - `link_body`: powiązanie z kontem gościa (to samo konto, ten sam zamek);
## - `sign_in_body`: logowanie kontem Google, które jest już powiązane z innym graczem (nowy telefon).
## Nonce: Google dostaje jego SHA-256 (hex), Supabase sam nonce i porównuje skrót z tokenem, więc
## przechwycony token nie przejdzie bez nonce z tego telefonu. Tokenów i odpowiedzi nie logujemy
## (skill `user-data-privacy`); e-maila i imienia z konta Google gra nie czyta.

## Grant tokenu ID w Supabase Auth (GoTrue), także do powiązania (`link_identity` z sesją gościa).
const TOKEN_PATH := "/auth/v1/token?grant_type=id_token"
## Wylogowanie odrzuconej sesji konta Google (tylko tej sesji, nie innych urządzeń).
const LOGOUT_PATH := "/auth/v1/logout?scope=local"
const PROVIDER := "google"
## Kod GoTrue: to konto Google jest już powiązane z innym kontem gry.
const IDENTITY_TAKEN := "identity_already_exists"
## Długość nonce w bajtach (64 znaki hex).
const NONCE_BYTES := 32

## Wynik logowania widoczny dla gracza.
enum Result { LINKED, CANCELED, NO_ACCOUNT, NETWORK, UNAVAILABLE, FAILED }

const MESSAGES := {
	Result.LINKED: "Zamek zapisany na koncie Google",
	Result.CANCELED: "Logowanie anulowane",
	Result.NO_ACCOUNT: "Brak konta Google na telefonie",
	Result.NETWORK: "Brak sieci, spróbuj później",
	Result.UNAVAILABLE: "Logowanie Google niedostępne",
	Result.FAILED: "Nie udało się zalogować, spróbuj później",
}
## Kody błędów z wtyczki Androida (DunholdGoogle.kt).
const PLUGIN_ERRORS := {
	"canceled": Result.CANCELED,
	"no_credential": Result.NO_ACCOUNT,
	"network": Result.NETWORK,
	"unavailable": Result.UNAVAILABLE,
}


## Losowy nonce do jednego logowania: generator kryptograficzny (to nie świat gry, więc bez seeda).
static func new_nonce() -> String:
	return Crypto.new().generate_random_bytes(NONCE_BYTES).hex_encode()


## Skrót nonce, który dostaje Google (trafia do tokenu ID jako `nonce`).
static func hashed_nonce(nonce: String) -> String:
	return nonce.sha256_text()


static func sign_in_body(id_token: String, nonce: String) -> Dictionary:
	return {"provider": PROVIDER, "id_token": id_token, "nonce": nonce}


static func link_body(id_token: String, nonce: String) -> Dictionary:
	var b := sign_in_body(id_token, nonce)
	b["link_identity"] = true
	return b


## Czy Auth odmówił powiązania, bo konto Google ma już inny gracz.
static func identity_taken(code: int, body: String) -> bool:
	if code < 400 or code >= 500:
		return false
	var data: Variant = SupabaseConfig.parse_json(body)
	if not data is Dictionary:
		return false
	var error_code: Variant = (data as Dictionary).get("error_code")
	return error_code is String and (error_code as String) == IDENTITY_TAKEN


static func result_from_plugin(code: String) -> int:
	return int(PLUGIN_ERRORS.get(code, Result.FAILED))


static func message(result: int) -> String:
	return str(MESSAGES.get(result, MESSAGES[Result.FAILED]))
