class_name Snowfall
extends RefCounted
## Padający śnieg motywu zimy (#729, ADR 0142): płatki w ekranie liczone z hasha i czasu, bez stanu, więc ten sam
## rozmiar i czas dają te same płatki. Każdy płatek opada w swoim tempie, kołysze się, dryfuje w lewo i zawija się
## w ekranie. Rysują go zimowy ekran startowy (TitleArt) i widok zamku (SnowfallView), zawsze w całych pikselach.

const SEED := 729
## Jeden płatek na AREA px² ekranu.
const AREA := 360
## Kołysanie w poprzek (px) w kolejnych krokach po SWAY_MS.
const SWAY: Array[int] = [0, 1, 1, 0]
const SWAY_MS := 500


static func count(size: Vector2i) -> int:
	return size.x * size.y / AREA


## Lewy górny róg płatka `k` w chwili `time_ms` (ms) na ekranie `size`.
static func flake_at(size: Vector2i, k: int, time_ms: int) -> Vector2i:
	var speed := 9 + PixelCanvas.hash2(k, 120, SEED) % 14
	var h := size.y + 4
	var y := (PixelCanvas.hash2(k, 121, SEED) % h + time_ms * speed / 1000) % h - 2
	var sway := SWAY[(time_ms / SWAY_MS + PixelCanvas.hash2(k, 122, SEED)) % SWAY.size()]
	var drift := time_ms * (1 + k % 3) / 1000
	return Vector2i(posmod(PixelCanvas.hash2(k, 123, SEED) % maxi(size.x, 1) + sway - drift, maxi(size.x, 1)), y)


## Co siódmy płatek jest bliżej: 2 px zamiast 1.
static func flake_size(k: int) -> Vector2i:
	return Vector2i(2 if k % 7 == 0 else 1, 1)


static func color(k: int) -> Color:
	return Palette.SNOW[3] if k % 7 == 0 or k % 3 == 0 else Palette.SNOW[2]


## Rysuje wszystkie płatki chwili `time_ms`: `fill` dostaje prostokąt i kolor.
static func paint(fill: Callable, size: Vector2i, time_ms: int) -> void:
	for k in count(size):
		fill.call(Rect2i(flake_at(size, k, time_ms), flake_size(k)), color(k))
