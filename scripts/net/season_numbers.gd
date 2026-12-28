class_name SeasonNumbers
extends RefCounted
## Numer sezonu dla gracza (LEKCJE, L35): anulowany sezon zużywa numer na serwerze, a gracz go nie widzi, więc pierwszy
## prawdziwy sezon to „Sezon 1”, nawet gdy serwer nadał mu numer 2. Numer z serwera zostaje kluczem w żądaniach, zapisie
## zamku i porównaniach; shown() wołasz tylko tam, gdzie numer trafia do napisu albo koloru.
## Lista anulowanych przychodzi z `season` (SeasonState.cancelled) i zostaje w pliku, żeby numery zgadzały się offline.

const CACHE_PATH := "user://season_numbers.json"
## Najwięcej numerów na liście, jak w Edge Function `season`.
const CANCELLED_MAX := 1000

## Numery anulowanych sezonów, rosnąco i bez powtórek.
static var cancelled := PackedInt32Array()


## Numer do pokazania dla numeru `season` z serwera: bez anulowanych sezonów przed nim, co najmniej 1.
## Anulowany sezon sam nie ma numeru dla gracza: nie daje wyników ani nagród, więc nigdzie się nie pokazuje.
static func shown(season: int) -> int:
	var before := 0
	for n in cancelled:
		if n < season:
			before += 1
	return maxi(1, season - before)


## Zapamiętuje listę z serwera; plik zmienia się tylko razem z listą.
static func remember(numbers: PackedInt32Array, path: String = CACHE_PATH) -> void:
	if numbers == cancelled:
		return
	cancelled = numbers
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Nie udało się zapisać numerów sezonów: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"cancelled": Array(numbers)}))
	f.close()


## Lista z pliku przy starcie gry; brak albo zły plik: pusta.
static func load_cache(path: String = CACHE_PATH) -> void:
	cancelled = PackedInt32Array()
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
		cancelled = clean((json.data as Dictionary).get("cancelled"))


## Lista z odpowiedzi serwera albo pliku: całe numery w zakresie, rosnąco i bez powtórek, z najwyżej
## CANCELLED_MAX pierwszych pozycji; reszta wypada.
static func clean(raw: Variant) -> PackedInt32Array:
	var out := PackedInt32Array()
	if raw is Array:
		for v: Variant in (raw as Array).slice(0, CANCELLED_MAX):
			if (v is int or v is float) and float(v) == floorf(float(v)) and float(v) >= 1.0 \
					and float(v) <= SeasonState.MAX_COUNT and not out.has(int(v)):
				out.append(int(v))
	out.sort()
	return out
