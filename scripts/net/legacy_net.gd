class_name LegacyNet
extends RefCounted
## Odblokowane jednostki dziedzictwa gracza (#817, ADR 0113): wiersze `kind = legacy_unit` z `public.player_rewards`.
## Przyznaje je serwer przy rozliczeniu sezonu, RLS daje graczowi tylko jego wiersze. Gra pobiera je po połączeniu
## i co REFRESH_S (SupabaseClient), trzyma tylko w pamięci (bez kopii w pliku) w jednym LegacyUnits, z którego
## korzystają rekrutacja, karta Donżonu (Kwatera weteranów) i proporzec na Donżonie. Bez sieci odblokowań nie ma, a
## błąd odczytu zostawia te z ostatniego udanego pobrania tego konta (na starcie żadnych). Wiersze przechodzą przez fill() z granicami jak na serwerze (jednostka z
## UnitTypes.LEGACY, liga 0..5).

const LIST_PATH := "/rest/v1/player_rewards?select=unit,league&kind=eq.legacy_unit&limit=50"
## Ponowne pobranie online co 15 minut, jak trofea.
const REFRESH_S := 900


## Wypełnia `into` wierszami serwera: najpierw czyści stare wpisy, potem dla każdej jednostki zostaje najlepsza liga.
## Zły wiersz (nie słownik, jednostka spoza UnitTypes.LEGACY, liga spoza 0..5, liczba z ułamkiem) jest pomijany.
static func fill(into: LegacyUnits, rows: Variant) -> void:
	into.unlocked.clear()
	if not rows is Array:
		return
	for row: Variant in rows as Array:
		if not row is Dictionary:
			continue
		var d := row as Dictionary
		var unit: Variant = d.get("unit")
		var league: Variant = d.get("league")
		if not (unit is float or unit is int) or not (league is float or league is int):
			continue
		var u := int(unit)
		var l := int(league)
		if float(u) != float(unit) or float(l) != float(league) or l < 0 or l >= TrophyNet.LEAGUE_NAMES.size():
			continue
		into.unlock(u, l)
