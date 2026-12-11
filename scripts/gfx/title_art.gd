class_name TitleArt
extends RefCounted
## Grafika ekranu tytułowego (#360): oblężenie grodu burzową nocą, w całości z kodu i z palety
## Palette.TITLE. Statyczne warstwy (niebo z gwiazdami, trzy pasy chmur w zwykłej wersji i w świetle
## błyskawicy, scena z górami, lasem, skałą i zamkiem, logo) oraz krótkie klatki płomieni powstają
## raz dla rozmiaru ekranu w make_layers(). Co klatkę paint() tylko rozkłada je w całych pikselach
## według czasu: chmury płyną (paralaksa), co kilka sekund bije piorun, płoną koksowniki przy bramie,
## pochodnie i pożary na murach, lecą płonące pociski, unoszą się iskry i dym, okna migoczą.
## Wszystko jest deterministyczne: ten sam rozmiar i ten sam czas dają ten sam obraz (hash2).
## Motyw zimy (#729, ADR 0142): oblężenie w śniegu, bez piorunów, z padającym śniegiem. Z dodatkami świątecznymi
## spokojny gród nocą pod księżycem: bez oblegających i pożarów, z choinką, lampkami na murze, saniami Mikołaja
## i banerem z panelu admina w miejscu podtytułu.

const GAME_NAME := "Dunholm"
const SUBTITLE := "Obroń swój gród"
## Skala logo (cała liczba) i jego górna krawędź.
const LOGO_SCALE := 3
const LOGO_Y := 10
const SUBTITLE_Y := 40
## Scena jest rysowana dla wysokości 180 px; na wyższym ekranie przesuwa się w dół, a niebo rośnie.
const BASE_H := 180
const SEED := 360
## Macierz Bayera 4×4 do płynnych przejść nieba i postrzępionych brzegów chmur.
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## Podstawa zamku nad dolną krawędzią sceny 180 px.
const CASTLE_BASE := 122

## Pasy chmur mają stałą szerokość i zawijają się w poziomie, więc przewijają się bez szwu.
const CLOUD_W := 384
const CLOUD_LAYERS := 3
## Prędkość pasów chmur w px/s: dalekie najwolniej, bliskie najszybciej.
const CLOUD_SPEED: Array[int] = [3, 6, 11]

## Burza: w każdym okresie STORM_MS najwyżej jeden piorun (w co trzecim okresie cisza).
const STORM_MS := 5000
const BOLTS := 3
enum Flash { NONE, LIT, BOLT }

## Płomienie: liczba klatek i czas jednej klatki.
const FLAME_FRAMES := 6
const FLAME_MS := 90
## Rozmiary płomieni: koksownik, pochodnia, pożar na murze.
const BRAZIER_FLAME := Vector2i(11, 17)
const TORCH_FLAME := Vector2i(5, 8)
const BLAZE_FLAME := Vector2i(14, 20)

## Pociski: SHOTS torów (tor 0 to katapulta, reszta zza ekranu), każdy co SHOT_MS wystrzeliwuje
## jeden płonący kamień lecący SHOT_FLIGHT_MS,
## po trafieniu przez IMPACT_MS rozprysk iskier.
const SHOTS := 3
const SHOT_MS := 5400
const SHOT_FLIGHT_MS := 1700
const IMPACT_MS := 420
const NO_SHOT := Vector2i(-9999, -9999)

## Oblegający u stóp skały: sylwetka żołnierza (stopy w dolnym środku), dwie klatki kroku.
const SOLDIER := Vector2i(7, 16)
const SOLDIER_FRAMES := 2
const SOLDIER_MS := 320
enum Trooper { SPEAR, TORCH, BANNER }
const TROOPERS := 3

## Katapulta oblegających w lewym dolnym rogu: rama, koła i ramię w ARM_FRAMES pozycjach od
## naciągniętego (0) do uderzenia o poprzeczkę (ostatnia). Tor pocisku 0 startuje z jej łyżki.
const CATAPULT := Vector2i(36, 28)
const ARM_ANGLES: Array[float] = [190.0, 158.0, 124.0, 92.0, 62.0]
const ARM_FRAMES := 5
const ARM_LEN := 14
## Ramię wyrzuca w ostatnich SWING_MS przed startem pocisku, stoi w górze HOLD_MS, potem
## wraca powoli (RELOAD_MS) i czeka naciągnięte z płonącym kamieniem w łyżce.
const SWING_MS := 260
const HOLD_MS := 500
const RELOAD_MS := 1800

## Sanie Mikołaja z 4 reniferami (motyw zimy ze świętami): przelatują od prawej do lewej co SLEIGH_MS,
## lot trwa SLEIGH_FLIGHT_MS, obok księżyca.
const SLEIGH := Vector2i(52, 12)
const SLEIGH_MS := 8000
const SLEIGH_FLIGHT_MS := 4600
## Księżyc: promień i środek nad prawą częścią ekranu, obok logo.
const MOON_R := 11
const MOON_DX := 108
const MOON_Y := 30
## Lampki na murze i choince zmieniają kolor co LIGHTS_MS.
const LIGHTS_MS := 400
## Choinka przed bramą (szerokość, wysokość z pniem).
const TREE := Vector2i(15, 22)
## Padający śnieg: jeden płatek na FLAKE_AREA px² ekranu, kołysze się w rytmie FLAKE_SWAY.
const FLAKE_AREA := 360
const FLAKE_SWAY: Array[int] = [0, 1, 1, 0]
## Zwis girlandy na murze w kolejnych kolumnach (dwa łuki na 8 px).
const GARLAND_SAG: Array[int] = [0, 1, 1, 2, 2, 1, 1, 0]


static func _bayer(x: int, y: int) -> int:
	return BAYER[(y & 3) * 4 + (x & 3)]


static func _oy(size: Vector2i) -> int:
	return maxi(size.y - BASE_H, 0)


static func _base(size: Vector2i) -> Vector2i:
	return Vector2i(size.x >> 1, _oy(size) + CASTLE_BASE)


## Zwykły motyw zamiast null (wywołania bez motywu).
static func _theme(theme: GameTheme) -> GameTheme:
	return theme if theme != null else GameTheme.new()


# --- Miejsca na scenie (wspólne dla warstw i animacji) --------------------------------------------

## Dolne środki płomieni koksowników, po obu stronach schodów przed bramą.
static func braziers(size: Vector2i) -> Array[Vector2i]:
	var b := _base(size)
	return [b + Vector2i(-19, -6), b + Vector2i(19, -6)] as Array[Vector2i]


## Uchwyty pochodni na murze i wieżach (dolny środek płomienia).
static func torches(size: Vector2i) -> Array[Vector2i]:
	var b := _base(size)
	return [b + Vector2i(-36, -10), b + Vector2i(36, -10), b + Vector2i(-50, -27), b + Vector2i(50, -27)] as Array[Vector2i]


## Pożary od pocisków oblegających: na murze z lewej, na prawej wieży i na dachu donżonu.
static func blazes(size: Vector2i) -> Array[Vector2i]:
	var b := _base(size)
	return [b + Vector2i(-40, -19), b + Vector2i(50, -43), b + Vector2i(9, -45)] as Array[Vector2i]


## Okna z ciepłym, migoczącym światłem.
static func windows(size: Vector2i) -> Array[Rect2i]:
	var b := _base(size)
	var out: Array[Rect2i] = []
	for i in 3:
		var x := b.x - 15 + (i + 1) * 30 / 4 - 1
		for j in 2:
			out.append(Rect2i(x, b.y - 38 + 4 + j * 9, 2, 3))
	for sx: int in [-50, 50]:
		out.append(Rect2i(b.x + sx - 1, b.y - 34, 2, 3))
	return out


## Strażnicy z włóczniami na murze (środek sylwetki), między wieżyczkami i donżonem.
static func guards(size: Vector2i) -> Array[int]:
	var cx := size.x >> 1
	return [cx - 19, cx + 17, cx + 38] as Array[int]


## Ogniska obozu oblegających daleko na równinie, po obu stronach skały.
static func camp_fires(size: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var y := _oy(size) + 127
	var cx := size.x >> 1
	for i in 5:
		var d := 74 + i * 19 + PixelCanvas.hash2(i, 41, SEED) % 7
		out.append(Vector2i(cx - d, y + PixelCanvas.hash2(i, 42, SEED) % 3))
		out.append(Vector2i(cx + d + 3, y + PixelCanvas.hash2(i, 43, SEED) % 3))
	return out


## Oblegający u stóp skały, z obu stron schodów, z dala od przycisków na środku: [stopy, rodzaj,
## zwrot] (x = 1 patrzy w prawo, na zamek). Dwa szeregi, tylny wyżej i przesunięty.
static func attackers(size: Vector2i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var cx := size.x >> 1
	var h := size.y
	for side: int in [-1, 1]:
		for row in 3:
			for i in 8 - row:
				var dx := 56 + row * 4 + i * 8 + PixelCanvas.hash2(i, row * 2 + side + 100, SEED) % 3
				var y := h - 1 - row * 7 - PixelCanvas.hash2(i, row + 104, SEED) % 2
				var kind := Trooper.SPEAR
				if row == 1 and i == 2:
					kind = Trooper.BANNER
				elif PixelCanvas.hash2(i, row * 3 + side + 107, SEED) % 5 == 0:
					kind = Trooper.TORCH
				var foot_x := cx - dx - 4 if side < 0 else cx + dx + 3
				out.append(Vector3i(foot_x, y, kind * 2 + (1 if side < 0 else 0)))
	# tylny szereg rysuje się pierwszy, więc przedni go zasłania
	out.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	return out


## Lewy górny róg obrazu katapulty: lewy dolny róg ekranu, za lewym oddziałem.
static func catapult_at(size: Vector2i) -> Vector2i:
	return Vector2i(maxi((size.x >> 1) - 160, 2), size.y - 1 - CATAPULT.y)


## Oś ramienia w obrazie katapulty.
static func _arm_pivot() -> Vector2i:
	return Vector2i(17, CATAPULT.y - 11)


## Łyżka na końcu ramienia w klatce `frame`, w obrazie katapulty.
static func _arm_tip(frame: int) -> Vector2i:
	var a := deg_to_rad(ARM_ANGLES[frame])
	return _arm_pivot() + Vector2i(roundi(cos(a) * float(ARM_LEN)), -roundi(sin(a) * float(ARM_LEN)))


## Klatka ramienia katapulty w chwili `time_ms` i czy w łyżce leży płonący kamień.
static func catapult_frame(time_ms: int) -> int:
	var o := _shot_local(0, time_ms) % SHOT_MS
	if o >= SHOT_MS - SWING_MS:
		return mini((o - (SHOT_MS - SWING_MS)) * ARM_FRAMES / SWING_MS, ARM_FRAMES - 1)
	if o < HOLD_MS:
		return ARM_FRAMES - 1
	if o < HOLD_MS + RELOAD_MS:
		return ARM_FRAMES - 1 - (o - HOLD_MS) * ARM_FRAMES / RELOAD_MS
	return 0


static func catapult_loaded(time_ms: int) -> bool:
	var o := _shot_local(0, time_ms) % SHOT_MS
	return o >= HOLD_MS + RELOAD_MS + 200


## Środek księżyca (świąteczne niebo).
static func moon_center(size: Vector2i) -> Vector2i:
	return Vector2i((size.x >> 1) + MOON_DX, MOON_Y)


## Dolny środek choinki: przed murem, z lewej od koksownika, nad przyciskiem „Graj”.
static func tree_at(size: Vector2i) -> Vector2i:
	return _base(size) + Vector2i(-36, 8)


## Lampki: na girlandzie wzdłuż muru co 4 px i na choince.
static func fairy_lights(size: Vector2i) -> Array[Vector2i]:
	var b := _base(size)
	var out: Array[Vector2i] = []
	for i in range(2, 90, 4):
		out.append(Vector2i(b.x - 45 + i, b.y - 15 + GARLAND_SAG[i % GARLAND_SAG.size()]))
	var t := tree_at(size)
	var spots: Array[Vector2i] = [Vector2i(-1, -14), Vector2i(1, -11), Vector2i(-2, -9), Vector2i(2, -7),
			Vector2i(-3, -5), Vector2i(0, -6), Vector2i(4, -4), Vector2i(-5, -4)]
	for d: Vector2i in spots:
		out.append(t + d)
	return out


## Lewy górny róg sań w chwili `time_ms` albo NO_SHOT, gdy sanie nie lecą.
static func sleigh_at(size: Vector2i, time_ms: int) -> Vector2i:
	var o := time_ms % SLEIGH_MS
	if o >= SLEIGH_FLIGHT_MS:
		return NO_SHOT
	var u := float(o) / float(SLEIGH_FLIGHT_MS)
	var x := roundi(lerpf(float(size.x), float(-SLEIGH.x), u))
	return Vector2i(x, moon_center(size).y - 8 + roundi(sin(u * TAU * 1.5) * 3.0))


## Liczba płatków padającego śniegu na ekranie `size`.
static func flake_count(size: Vector2i) -> int:
	return size.x * size.y / FLAKE_AREA


## Płatek `k` w chwili `time_ms`: opada w swoim tempie, kołysze się i dryfuje w lewo, zawija się w ekranie.
static func flake_at(size: Vector2i, k: int, time_ms: int) -> Vector2i:
	var speed := 9 + PixelCanvas.hash2(k, 120, SEED) % 14
	var h := size.y + 4
	var y := (PixelCanvas.hash2(k, 121, SEED) % h + time_ms * speed / 1000) % h - 2
	var sway := FLAKE_SWAY[(time_ms / 500 + PixelCanvas.hash2(k, 122, SEED)) % FLAKE_SWAY.size()]
	var drift := time_ms * (1 + k % 3) / 1000
	return Vector2i(posmod(PixelCanvas.hash2(k, 123, SEED) % size.x + sway - drift, size.x), y)


# --- Warstwy (raz dla rozmiaru ekranu) ------------------------------------------------------------

## Wszystkie obrazy ekranu dla rozmiaru `size` i motywu `theme`, pod kluczami, których używa paint().
## Zima nie ma piorunów, a święta chmur, oblegających i pożarów, za to mają sanie.
static func make_layers(size: Vector2i, theme: GameTheme = null) -> Dictionary:
	var t := _theme(theme)
	var winter := t.winter_title()
	var festive := t.festive_title()
	var layers := {}
	layers["sky"] = _make_winter_sky(size) if festive else _make_sky(size)
	if not festive:
		var cloud_h := _oy(size) + 112
		for i in CLOUD_LAYERS:
			var pair := _make_clouds(i, cloud_h, _oy(size))
			layers["cloud%d" % i] = pair[0]
			if not winter:
				layers["cloud%d_lit" % i] = pair[1]
	if not winter:
		for i in BOLTS:
			layers["bolt%d" % i] = _make_bolt(70 + i * 8, i)
	layers["scene"] = _make_scene(size, winter, festive)
	layers["logo"] = _make_logo(size, t)
	if festive:
		layers["sleigh"] = make_sleigh()
	else:
		for f in ARM_FRAMES:
			layers["catapult%d" % f] = make_catapult(f)
		for f in SOLDIER_FRAMES:
			for kind in TROOPERS:
				for right in 2:
					layers["soldier%d_%d_%d" % [kind, right, f]] = make_soldier(kind, right == 1, f)
	for f in FLAME_FRAMES:
		layers["brazier%d" % f] = make_flame(BRAZIER_FLAME, f, 1)
		layers["torch%d" % f] = make_flame(TORCH_FLAME, f, 2)
		if not festive:
			layers["blaze%d" % f] = make_flame(BLAZE_FLAME, f, 3)
	return layers


## Pierwsza klatka jako jeden obraz (testy, zrzuty).
static func make_image(size: Vector2i, theme: GameTheme = null) -> Image:
	return make_frame(size, 0, make_layers(size, theme), theme)


## Klatka w chwili `time_ms` złożona do jednego obrazu, tą samą drogą co rysowanie na ekranie.
static func make_frame(size: Vector2i, time_ms: int, layers: Dictionary, theme: GameTheme = null) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	paint(ImageSink.new(img, layers), size, time_ms, theme)
	return img


## Prostokąt logo na ekranie o szerokości `width`, razem z obrysem i cieniem.
static func logo_rect(width: int) -> Rect2i:
	var w := (PixelFont.text_width(GAME_NAME) + 1) * LOGO_SCALE + 2
	return Rect2i(((width - w) >> 1), LOGO_Y, w, (PixelFont.LINE + 1) * LOGO_SCALE + 2)


## Niebo od czerni u góry do łuny pożarów nad horyzontem, z rzadkimi gwiazdami w górnej części.
static func _make_sky(size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var bands := Palette.TITLE_SKY
	var horizon := _oy(size) + 118
	for y in size.y:
		var t := clampf(float(y) / float(maxi(horizon, 1)), 0.0, 1.0)
		t = t * t * float(bands.size() - 1)
		var i := mini(int(t), bands.size() - 2)
		var level := int((t - float(i)) * 16.0)
		for x in size.x:
			img.set_pixel(x, y, bands[i + 1] if level > _bayer(x, y) else bands[i])
	for k in size.x / 6:
		var p := Vector2i(PixelCanvas.hash2(k, 51, SEED) % size.x, PixelCanvas.hash2(k, 52, SEED) % maxi(horizon / 2, 1))
		img.set_pixel(p.x, p.y, Palette.TITLE_CLOUD[2] if k % 3 else Palette.TITLE_CLOUD_LIT[1])
	return img


## Świąteczne niebo: od granatu do mroźnej poświaty nad horyzontem, gęste gwiazdy i księżyc z plamami.
static func _make_winter_sky(size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var bands := Palette.WINTER_SKY
	var horizon := _oy(size) + 118
	for y in size.y:
		var t := clampf(float(y) / float(maxi(horizon, 1)), 0.0, 1.0)
		t = t * t * float(bands.size() - 1)
		var i := mini(int(t), bands.size() - 2)
		var level := int((t - float(i)) * 16.0)
		for x in size.x:
			img.set_pixel(x, y, bands[i + 1] if level > _bayer(x, y) else bands[i])
	for k in size.x / 3:
		var p := Vector2i(PixelCanvas.hash2(k, 53, SEED) % size.x, PixelCanvas.hash2(k, 54, SEED) % maxi(horizon * 2 / 3, 1))
		img.set_pixel(p.x, p.y, Palette.SNOW[3] if k % 4 == 0 else (Palette.GOLD[1] if k % 11 == 0 else Palette.SNOW[1]))
	var m := moon_center(size)
	for dy in range(-MOON_R, MOON_R + 1):
		for dx in range(-MOON_R, MOON_R + 1):
			var d2 := dx * dx + dy * dy
			if d2 > MOON_R * MOON_R:
				continue
			var spot := PixelCanvas.hash2((dx + 20) / 3, (dy + 20) / 3, SEED + 17) % 6 == 0
			var shade := dx > MOON_R / 2 and d2 > (MOON_R - 3) * (MOON_R - 3)
			PixelCanvas.px(img, m.x + dx, m.y + dy, Palette.MOON[0] if spot or shade else Palette.MOON[1])
	return img


## Pas chmur `layer` (0 daleki, 2 bliski) w dwóch wersjach: [zwykła, w świetle błyskawicy].
## Chmury to sumy elips z płaskim spodem i postrzępionym brzegiem (Bayer). Brzeg u góry jaśniejszy,
## spód ciemny, a w bliskim pasie spód świeci łuną pożarów od dołu.
static func _make_clouds(layer: int, height: int, oy: int) -> Array[Image]:
	var w := CLOUD_W
	var mask := PackedByteArray()
	mask.resize(w * height)
	var counts: Array[int] = [20, 14, 10]
	var y_top: Array[int] = [4, 18, 46]
	var y_span: Array[int] = [36, 46, 44]
	var rx_min: Array[int] = [12, 18, 24]
	var ry_min: Array[int] = [3, 5, 7]
	for k in counts[layer]:
		var c := Vector2i(PixelCanvas.hash2(k, 60 + layer, SEED) % w,
				oy + y_top[layer] + PixelCanvas.hash2(k, 63 + layer, SEED) % y_span[layer])
		var rx := rx_min[layer] + PixelCanvas.hash2(k, 66 + layer, SEED) % (rx_min[layer] + 4)
		var ry := ry_min[layer] + PixelCanvas.hash2(k, 69 + layer, SEED) % (ry_min[layer] + 3)
		_cloud_blob(mask, w, height, c, rx, ry, ry * 2 / 5)
		# kłęby na wierzchu: mniejsze, przesunięte w górę
		for j in 2:
			var bx := c.x + (PixelCanvas.hash2(k, 72 + j, SEED) % rx) - rx / 2
			var br := rx / 2 + PixelCanvas.hash2(k, 74 + j, SEED) % maxi(rx / 3, 1)
			_cloud_blob(mask, w, height, Vector2i(bx, c.y - ry / 2), br, ry * 3 / 4 + 1, 0)
	var ramps: Array = [Palette.TITLE_CLOUD, Palette.TITLE_CLOUD_LIT]
	var out: Array[Image] = []
	for v in 2:
		var ramp: Array[Color] = ramps[v]
		var under: Color = ramp[0]
		if layer == 0 and v == 0:
			under = Palette.TITLE_SKY[1]
		elif layer == 2 and v == 0:
			under = Palette.TITLE_SKY[4]
		var img := Image.create(w, height, false, Image.FORMAT_RGBA8)
		for y in height:
			for x in w:
				if mask[y * w + x] == 0:
					continue
				var above := y < 2 or mask[(y - 2) * w + x] == 0
				var below := y >= height - 2 or mask[(y + 2) * w + x] == 0
				var col: Color = ramp[1]
				if above and (y < 1 or mask[(y - 1) * w + x] == 0 or (x + y) % 2 == 0):
					col = ramp[2]
				elif below:
					col = under if (y >= height - 1 or mask[(y + 1) * w + x] == 0) else ramp[0]
				img.set_pixel(x, y, col)
		out.append(img)
	return out


## Elipsa o promieniach rx, ry ucięta płasko `flat` px pod środkiem, z brzegiem postrzępionym
## Bayerem, zawinięta w poziomie.
static func _cloud_blob(mask: PackedByteArray, w: int, height: int, c: Vector2i, rx: int, ry: int, flat: int) -> void:
	for dy in range(-ry, flat + 1):
		var y := c.y + dy
		if y < 0 or y >= height:
			continue
		for dx in range(-rx, rx + 1):
			var e := float(dx * dx) / float(rx * rx) + float(dy * dy) / float(ry * ry)
			if e < 1.0 - float(_bayer(dx, y)) * 0.025:
				mask[y * w + posmod(c.x + dx, w)] = 1


## Piorun: łamana z góry na dół z jedną odnogą, rdzeń jasny, po bokach poświata.
static func _make_bolt(h: int, variant: int) -> Image:
	var w := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var x := w / 2
	var dir := 0
	var branch_at := h / 3 + PixelCanvas.hash2(variant, 71, SEED) % (h / 4)
	var bx := -1
	var bdir := 1 if variant % 2 == 0 else -1
	for y in h:
		if y % 4 == 0:
			dir = PixelCanvas.hash2(y / 4, variant, SEED + 7) % 3 - 1
			if x <= 4:
				dir = 1
			elif x >= w - 5:
				dir = -1
		x += dir
		_bolt_px(img, x, y)
		if y == branch_at:
			bx = x
		if bx >= 0 and y > branch_at and y < branch_at + h / 3:
			if y % 2 == 0:
				bx = clampi(bx + bdir, 2, w - 3)
			_bolt_px(img, bx, y)
	return img


static func _bolt_px(img: Image, x: int, y: int) -> void:
	PixelCanvas.px(img, x - 1, y, Palette.TITLE_BOLT[0])
	PixelCanvas.px(img, x + 1, y, Palette.TITLE_BOLT[0])
	PixelCanvas.px(img, x, y, Palette.TITLE_BOLT[1])


## Klatka `frame` płomienia o rozmiarze `size` (dolny środek to podstawa). Kształt zwęża się ku
## górze, kołysze się coraz mocniej z wysokością, a języki u góry się rwą. Środek biały i żółty,
## brzegi pomarańczowe i czerwone, nad czubkiem odrywa się iskra.
static func make_flame(size: Vector2i, frame: int, variant: int) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var phase := float(frame) * TAU / float(FLAME_FRAMES)
	var cx := float(size.x - 1) * 0.5
	var body := size.y - 2
	for row in body:
		var t := float(row) / float(body)
		var half := float(size.x) * 0.5 * pow(1.0 - t, 0.75)
		half *= 0.85 + 0.15 * sin(phase * 2.0 + float(row) * 0.7 + float(variant))
		var sway := sin(phase + float(row) * 0.45 + float(variant) * 1.3) * t * float(size.x) * 0.22
		var mid := cx + sway
		var y := size.y - 1 - row
		for x in size.x:
			var d := absf(float(x) - mid) / maxf(half, 0.5)
			if d > 1.0:
				continue
			if t > 0.55 and PixelCanvas.hash2(x, row + frame * 13, SEED + variant) % 4 == 0:
				continue
			var col: Color = Palette.FIRE[1]
			if d < 0.35 and t < 0.45:
				col = Palette.FIRE[4]
			elif d < 0.6 and t < 0.7:
				col = Palette.FIRE[3]
			elif d < 0.85:
				col = Palette.FIRE[2]
			img.set_pixel(x, y, col)
	# iskra nad czubkiem
	var spark_x := clampi(int(cx) + PixelCanvas.hash2(frame, variant, SEED + 5) % 3 - 1, 0, size.x - 1)
	img.set_pixel(spark_x, (frame * 2) % 3, Palette.FIRE[2] if frame % 2 == 0 else Palette.FIRE[1])
	return img


## Katapulta zwrócona w prawo, na zamek: belka podstawy na dwóch kołach, rama w kształcie A
## z poprzeczką, o którą uderza ramię, i ramię z łyżką w klatce `frame`.
static func make_catapult(frame: int) -> Image:
	var img := Image.create(CATAPULT.x, CATAPULT.y, false, Image.FORMAT_RGBA8)
	var h := CATAPULT.y
	var st := Palette.TITLE_STONE
	var pivot := _arm_pivot()
	var tip := _arm_tip(frame)
	# rama A z poprzeczką
	_line(img, Vector2i(12, h - 9), Vector2i(20, h - 23), Palette.WOOD[0])
	_line(img, Vector2i(13, h - 9), Vector2i(21, h - 23), Palette.WOOD[0])
	_line(img, Vector2i(29, h - 9), Vector2i(22, h - 23), Palette.WOOD[0])
	_line(img, Vector2i(28, h - 9), Vector2i(21, h - 23), Palette.WOOD[0])
	PixelCanvas.rect(img, Rect2i(18, h - 24, 7, 2), Palette.WOOD[1])
	PixelCanvas.px(img, 24, h - 24, st[4])
	# podstawa, oś i lina skrętna
	PixelCanvas.rect(img, Rect2i(1, h - 10, 34, 4), Palette.WOOD[1])
	PixelCanvas.rect(img, Rect2i(1, h - 10, 34, 1), Palette.WOOD[2])
	PixelCanvas.rect(img, Rect2i(1, h - 7, 34, 1), Palette.WOOD[0])
	PixelCanvas.rect(img, Rect2i(32, h - 10, 3, 4), st[3])
	PixelCanvas.rect(img, Rect2i(pivot.x - 2, pivot.y - 1, 5, 3), Palette.TITLE_RIDGE[1])
	PixelCanvas.px(img, pivot.x, pivot.y, st[2])
	# ramię z łyżką
	_line(img, pivot + Vector2i(0, 1), tip + Vector2i(0, 1), Palette.WOOD[1])
	_line(img, pivot, tip, Palette.WOOD[3])
	PixelCanvas.rect(img, Rect2i(tip.x - 2, tip.y - 1, 4, 2), Palette.WOOD[0])
	PixelCanvas.px(img, tip.x + 1, tip.y - 1, st[3])
	# koła
	for wx: int in [8, 27]:
		var c := Vector2i(wx, h - 5)
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var d := dx * dx + dy * dy
				if d <= 17 and d >= 9:
					PixelCanvas.px(img, c.x + dx, c.y + dy, st[3] if dx > 0 and dy < 0 else Palette.WOOD[0])
				elif d <= 1 and (dx == 0 or dy == 0):
					PixelCanvas.px(img, c.x + dx, c.y + dy, Palette.WOOD[1] if d == 1 else st[2])
	return img


## Odcinek 1 px w całych pikselach (DDA), do ramy i ramienia katapulty.
static func _line(img: Image, a: Vector2i, b: Vector2i, col: Color) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in steps + 1:
		var t := float(i) / float(maxi(steps, 1))
		PixelCanvas.px(img, roundi(lerpf(float(a.x), float(b.x), t)), roundi(lerpf(float(a.y), float(b.y), t)), col)


## Sanie Mikołaja zwrócone w lewo: 4 renifery na lejcach (pierwszy z czerwonym nosem), czerwone sanie
## na złotych płozach, Mikołaj w czerwonym kubraku z białą brodą i worek z prezentami.
static func make_sleigh() -> Image:
	var img := Image.create(SLEIGH.x, SLEIGH.y, false, Image.FORMAT_RGBA8)
	PixelCanvas.rect(img, Rect2i(2, 5, 38, 1), Palette.GOLD[0])  # lejce
	for i in 4:
		var ox := i * 8
		PixelCanvas.rect(img, Rect2i(ox + 2, 5, 5, 2), Palette.WOOD[2])
		PixelCanvas.rect(img, Rect2i(ox + 2, 7, 5, 1), Palette.WOOD[1])
		PixelCanvas.rect(img, Rect2i(ox, 3, 2, 2), Palette.WOOD[2])
		PixelCanvas.px(img, ox + 2, 4, Palette.WOOD[2])
		PixelCanvas.px(img, ox, 4, Palette.FESTIVE_RED[2] if i == 0 else Palette.WOOD[0])
		PixelCanvas.px(img, ox + 1, 2, Palette.WOOD[3])
		PixelCanvas.px(img, ox, 1, Palette.WOOD[3])
		PixelCanvas.px(img, ox + 2, 1, Palette.WOOD[3])
		PixelCanvas.px(img, ox + 7, 5, Palette.SNOW[2])
		# nogi w skoku: przednie wyciągnięte w przód, tylne w tył
		PixelCanvas.px(img, ox + 2, 8, Palette.WOOD[1])
		PixelCanvas.px(img, ox + 1, 9, Palette.WOOD[1])
		PixelCanvas.px(img, ox + 6, 8, Palette.WOOD[1])
		PixelCanvas.px(img, ox + 7, 9, Palette.WOOD[1])
	# sanie
	PixelCanvas.rect(img, Rect2i(38, 6, 13, 3), Palette.FESTIVE_RED[1])
	PixelCanvas.rect(img, Rect2i(38, 6, 13, 1), Palette.GOLD[1])
	PixelCanvas.rect(img, Rect2i(38, 8, 13, 1), Palette.FESTIVE_RED[0])
	PixelCanvas.px(img, 37, 5, Palette.FESTIVE_RED[1])
	PixelCanvas.px(img, 36, 4, Palette.GOLD[1])
	PixelCanvas.rect(img, Rect2i(37, 10, 15, 1), Palette.GOLD[0])
	PixelCanvas.px(img, 36, 9, Palette.GOLD[0])
	PixelCanvas.px(img, 40, 9, Palette.GOLD[0])
	PixelCanvas.px(img, 48, 9, Palette.GOLD[0])
	# Mikołaj
	PixelCanvas.rect(img, Rect2i(42, 0, 3, 2), Palette.FESTIVE_RED[1])
	PixelCanvas.px(img, 45, 1, Palette.SNOW[3])
	PixelCanvas.rect(img, Rect2i(41, 2, 4, 1), Palette.SNOW[3])
	PixelCanvas.px(img, 41, 3, Palette.SKIN)
	PixelCanvas.rect(img, Rect2i(41, 4, 2, 2), Palette.SNOW[3])
	PixelCanvas.rect(img, Rect2i(43, 3, 3, 3), Palette.FESTIVE_RED[2])
	PixelCanvas.px(img, 40, 4, Palette.FESTIVE_RED[1])
	# worek
	PixelCanvas.rect(img, Rect2i(47, 2, 4, 4), Palette.WOOD[2])
	PixelCanvas.px(img, 48, 1, Palette.WOOD[1])
	return img


## Żołnierz oblegających: hełm, zbroja z obrysem w świetle ognia od strony zamku, tarcza z dala
## od zamku, włócznia, drzewce pochodni albo drzewce sztandaru (płomień i płat dokłada paint()). Klatki różnią się krokiem.
static func make_soldier(kind: int, facing_right: bool, frame: int) -> Image:
	var img := Image.create(SOLDIER.x, SOLDIER.y, false, Image.FORMAT_RGBA8)
	var st := Palette.TITLE_STONE
	var ink := Palette.TITLE_RIDGE[1]
	var bob := frame % 2
	# rysunek zwrócony w prawo; na końcu lustro
	if kind == Trooper.SPEAR:
		PixelCanvas.rect(img, Rect2i(5, 1, 1, 12), Palette.WOOD[1])
		PixelCanvas.px(img, 5, 0, st[2])
		PixelCanvas.px(img, 5, 1, st[4])
	elif kind == Trooper.TORCH:
		PixelCanvas.rect(img, Rect2i(5, 5 + bob, 1, 5), Palette.WOOD[1])
	else:
		PixelCanvas.rect(img, Rect2i(5, 0, 1, 13), Palette.WOOD[0])
	PixelCanvas.rect(img, Rect2i(2, 3 + bob, 3, 3), st[2])
	PixelCanvas.rect(img, Rect2i(2, 3 + bob, 3, 1), st[3])
	PixelCanvas.rect(img, Rect2i(2, 5 + bob, 3, 1), ink)
	PixelCanvas.px(img, 4, 3 + bob, st[4])
	PixelCanvas.px(img, 4, 4 + bob, st[4])
	PixelCanvas.rect(img, Rect2i(1, 6 + bob, 4, 4), st[1])
	for y in range(6 + bob, 10 + bob):
		PixelCanvas.px(img, 4, y, st[4] if y % 2 == 0 else st[3])
	PixelCanvas.px(img, 5, 8 + bob, st[1])
	PixelCanvas.rect(img, Rect2i(0, 6 + bob, 2, 5), Palette.ROOF_TILE[1])
	PixelCanvas.px(img, 0, 6 + bob, Palette.ROOF_TILE[0])
	PixelCanvas.rect(img, Rect2i(0, 10 + bob, 2, 1), Palette.ROOF_TILE[0])
	if frame == 0:
		PixelCanvas.rect(img, Rect2i(1, 10, 1, 6), ink)
		PixelCanvas.rect(img, Rect2i(4, 10, 1, 6), ink)
		PixelCanvas.px(img, 4, 11, st[3])
	else:
		PixelCanvas.rect(img, Rect2i(2, 11, 1, 5), ink)
		PixelCanvas.rect(img, Rect2i(3, 11, 1, 5), ink)
		PixelCanvas.px(img, 3, 12, st[3])
	if not facing_right:
		img.flip_x()
	return img


## Scena od gór po pierwszy plan; niebo zostaje przezroczyste, bo pod nim płyną chmury.
## Zimą (`winter`) wszystko w śniegu, w święta (`festive`) bez pożarów, za to z girlandą i choinką.
static func _make_scene(size: Vector2i, winter: bool = false, festive: bool = false) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var oy := _oy(size)
	var b := _base(size)
	var rim := Palette.WINTER_SKY[3] if festive else Palette.TITLE_SKY[4]
	var cap := Palette.SNOW[0] if winter else Color.TRANSPARENT
	_ridge(img, oy, 72, 94, 108, 1, Palette.TITLE_RIDGE[0], rim, cap)
	_ridge(img, oy, 96, 108, 120, 2, Palette.TITLE_RIDGE[1], Palette.TITLE_RIDGE[0], cap)
	_far_pines(img, oy + 128, winter)
	_ground(img, oy + 136, winter)
	_mid_pines(img, oy + 142, b.x, winter)
	_cliff(img, b.x, b.y, winter)
	_castle(img, size, winter)
	_stairs(img, b.x, b.y, winter)
	for p: Vector2i in braziers(size):
		_brazier(img, p)
	for p: Vector2i in torches(size):
		PixelCanvas.rect(img, Rect2i(p.x, p.y, 1, 4), Palette.WOOD[1])
	if not festive:
		for p: Vector2i in blazes(size):
			_scorch(img, p)
	for p: Vector2i in braziers(size):
		_firelight(img, p + Vector2i(0, -4), 30)
	if not festive:
		for p: Vector2i in blazes(size):
			_firelight(img, p + Vector2i(0, -3), 16)
	for p: Vector2i in torches(size):
		_firelight(img, p, 7)
	if festive:
		_garland(img, b)
		_xmas_tree(img, tree_at(size))
	_near_pines(img, winter)
	_bushes(img, winter)
	return img


## Girlanda z jedliny na murze, w łukach (lampki dokłada paint()).
static func _garland(img: Image, b: Vector2i) -> void:
	for i in 90:
		var y := b.y - 15 + GARLAND_SAG[i % GARLAND_SAG.size()]
		PixelCanvas.px(img, b.x - 45 + i, y, Palette.FIR[1])
		PixelCanvas.px(img, b.x - 45 + i, y - 1, Palette.FIR[0])


## Choinka w trzech piętrach z ośnieżonymi końcami gałęzi, gwiazdą na czubku i pniem; `at` to dolny środek.
static func _xmas_tree(img: Image, at: Vector2i) -> void:
	PixelCanvas.rect(img, Rect2i(at.x - 1, at.y - 3, 3, 3), Palette.WOOD[0])
	var body := TREE.y - 3
	var top := at.y - 3 - body
	for r in body - 2:
		var local := r % 6
		var half := mini(1 + (r / 6) * 2 + local * 2 / 3, TREE.x / 2)
		var y := top + 2 + r
		for x in range(at.x - half, at.x + half + 1):
			var col: Color = Palette.FIR[1] if x < at.x else Palette.FIR[0]
			if x == at.x - half or (local == 5 and x < at.x):
				col = Palette.FIR[2]
			if local == 5 and absi(x - at.x) == half:
				col = Palette.SNOW[3]
			PixelCanvas.px(img, x, y, col)
	PixelCanvas.px(img, at.x, top, Palette.GOLD[1])
	PixelCanvas.rect(img, Rect2i(at.x - 1, top + 1, 3, 1), Palette.GOLD[1])
	PixelCanvas.px(img, at.x, top + 2, Palette.GOLD[0])


## Pasmo gór: łamana przez szczyty (min..max) i doliny (valley), jednolita sylwetka z jaśniejszą
## granią (łuna albo dalsze pasmo).
static func _ridge(img: Image, oy: int, top_min: int, top_max: int, valley: int, layer: int,
		fill: Color, rim: Color, cap: Color = Color.TRANSPARENT) -> void:
	var w := img.get_width()
	var ridge := PackedInt32Array()
	ridge.resize(w + 1)
	var x := -24 - PixelCanvas.hash2(layer, 0, SEED) % 20
	var y := valley
	var k := 0
	while x <= w:
		var peak := k % 2 == 0
		var nx := x + 14 + PixelCanvas.hash2(k, layer, SEED) % 26
		var ny := (top_min + PixelCanvas.hash2(k, layer + 5, SEED) % maxi(top_max - top_min, 1)) if peak \
				else (valley - PixelCanvas.hash2(k, layer + 9, SEED) % 8)
		for xi in range(maxi(x, 0), mini(nx, w + 1)):
			ridge[xi] = oy + y + (ny - y) * (xi - x) / maxi(nx - x, 1)
		x = nx
		y = ny
		k += 1
	for xi in w:
		for yi in range(maxi(ridge[xi], 0), img.get_height()):
			var col := rim if yi == ridge[xi] and xi % 3 != 0 else fill
			# zimą śnieg na grani: pas 3 px, dolny rząd w szachownicę
			var under := yi - ridge[xi]
			if cap.a > 0.0 and (under < 2 or (under == 2 and (xi + yi) % 2 == 0)):
				col = cap
			img.set_pixel(xi, yi, col)


## Rząd małych sosen w sylwetce na linii `base`.
static func _far_pines(img: Image, base: int, winter: bool = false) -> void:
	var w := img.get_width()
	var x := -4
	var i := 0
	var dark := Palette.TITLE_FOREST[0]
	while x < w + 4:
		var h := 8 + PixelCanvas.hash2(i, 7, SEED) % 10
		_pine(img, x, base + PixelCanvas.hash2(i, 8, SEED) % 3, h, dark, dark,
				Palette.SNOW[0] if winter else Palette.TITLE_FOREST[1])
		x += 4 + PixelCanvas.hash2(i, 9, SEED) % 5
		i += 1
	PixelCanvas.rect(img, Rect2i(0, base, w, img.get_height() - base), Palette.SNOW[0] if winter else dark)


static func _ground(img: Image, top: int, winter: bool = false) -> void:
	# zimą śnieg w nocnym cieniu: szachownica cienia śniegu i mroźnej poświaty nieba
	var a := Palette.SNOW[0] if winter else Palette.TITLE_RIDGE[1]
	var b := Palette.WINTER_SKY[3] if winter else Palette.TITLE_FOREST[0]
	for y in range(top, img.get_height()):
		for x in img.get_width():
			img.set_pixel(x, y, PixelCanvas.dither(x, y, a, b))


## Średnie sosny po obu stronach skały (bez środka, gdzie stoi zamek).
static func _mid_pines(img: Image, base: int, cx: int, winter: bool = false) -> void:
	var w := img.get_width()
	var x := 0
	var i := 0
	while x < w:
		if absi(x - cx) > 64:
			var h := 16 + PixelCanvas.hash2(i, 11, SEED) % 12
			_pine(img, x, base + PixelCanvas.hash2(i, 12, SEED) % 4, h, Palette.TITLE_RIDGE[1],
					Palette.TITLE_FOREST[0], Palette.SNOW[2] if winter else Palette.TITLE_FOREST[1], winter)
		x += 7 + PixelCanvas.hash2(i, 13, SEED) % 6
		i += 1


## Sosna z pięter: każde piętro szersze od poprzedniego, lewa strona w cieniu, końce gałęzi jaśniejsze.
## Zimą (`snow`) na wierzchu każdego piętra leży śnieg w kolorze `light`.
static func _pine(img: Image, cx: int, base: int, h: int, dark: Color, mid: Color, light: Color,
		snow: bool = false) -> void:
	var top := base - h
	PixelCanvas.rect(img, Rect2i(cx, base - 2, 1, 3), Palette.WOOD[0])
	for r in h - 2:
		var target := 1 + r * (h / 4) / maxi(h - 3, 1)
		var half := maxi(1, target - 2 + (r % 5))
		var y := top + r
		for x in range(cx - half, cx + half + 1):
			var col := dark if x < cx else mid
			if r % 5 == 4 and (x == cx - half or x == cx + half):
				col = light
			elif snow and r % 5 == 0 and (x + r) % 3 != 0:
				col = light
			PixelCanvas.px(img, x, y, col)


# --- Skała i zamek ------------------------------------------------------------------------------

## Skała pod zamkiem rozszerza się w dół, z pionowymi pęknięciami, mchem na górze i zaciekami mchu.
static func _cliff(img: Image, cx: int, top: int, winter: bool = false) -> void:
	var h := img.get_height()
	var st := Palette.TITLE_STONE
	var deep := Palette.TITLE_RIDGE[1]
	for y in range(top, h):
		var d := y - top
		var half := 54 + d * 3 / 2 + (PixelCanvas.hash2(d >> 1, 1, SEED) % 4) - 2
		for x in range(cx - half, cx + half):
			var col: Color = st[0]
			var seam := PixelCanvas.hash2(x / 3, (d + (x & 7)) / 7, SEED + 1) % 5
			if x % 3 == 0 and seam < 2:
				col = deep  # pionowe żyły skały
			elif x % 3 == 1 and seam == 4 and x < cx:
				col = st[1]
			if x - cx > half / 3 and (x + y) % 2 == 0:
				col = deep  # prawa strona w cieniu
			if x - cx > half * 2 / 3 or (x - cx + half) < 2 or (cx + half - x) < 2:
				col = deep
			if d < 3 or (d < 3 + PixelCanvas.hash2(x >> 1, 4, SEED) % 9 and PixelCanvas.hash2(x >> 1, 5, SEED) % 3 == 0):
				if winter:
					col = Palette.SNOW[3] if d == 0 else Palette.SNOW[2]
				else:
					col = Palette.TITLE_FOREST[2] if d == 0 else Palette.TITLE_FOREST[1]
			PixelCanvas.px(img, x, y, col)


## Zamek z kamienia nocą: mur z blankami i strażą, dwie wieże boczne, dwie wieżyczki na murze
## i donżon z wysokim dachem. Flaga na prawej wieży spłonęła; okna i bramę rysuje się ciemne,
## a ich światło dokłada paint().
static func _castle(img: Image, size: Vector2i, winter: bool = false) -> void:
	var b := _base(size)
	var cx := b.x
	var base := b.y
	# donżon za murem
	_stone(img, Rect2i(cx - 15, base - 38, 30, 38))
	_cone_roof(img, cx, base - 38, 18, 22, winter)
	_flag(img, Vector2i(cx, base - 38 - 22 - 9))
	# mur ze strażą za blankami
	_stone(img, Rect2i(cx - 46, base - 18, 92, 18))
	for gx: int in guards(size):
		_guard(img, gx, base - 18)
	_battlements(img, cx - 46, 92, base - 18, winter)
	# wieżyczki na murze
	for sx: int in [-28, 28]:
		_stone(img, Rect2i(cx + sx - 5, base - 26, 10, 8))
		_cone_roof(img, cx + sx, base - 26, 7, 10, winter)
	# wieże boczne
	for sx: int in [-50, 50]:
		var r := Rect2i(cx + sx - 7, base - 40, 14, 40)
		_stone(img, r)
		PixelCanvas.rect(img, Rect2i(r.position.x - 1, r.position.y, r.size.x + 2, 2),
				Palette.SNOW[2] if winter else Palette.TITLE_STONE[0])
		_battlements(img, r.position.x - 1, r.size.x + 2, r.position.y, winter)
		if sx < 0:
			_flag(img, Vector2i(cx + sx, r.position.y - 3 - 12))
	for w: Rect2i in windows(size):
		PixelCanvas.rect(img, w.grow(1), Palette.SHADOW)
	# brama z kratą, za nią czerń
	PixelCanvas.rect(img, Rect2i(cx - 6, base - 13, 12, 13), Palette.SHADOW)
	PixelCanvas.rect(img, Rect2i(cx - 4, base - 15, 8, 2), Palette.SHADOW)
	for x in range(cx - 5, cx + 5):
		PixelCanvas.rect(img, Rect2i(x, base - 12 + (1 if absi(x - cx) > 3 else 0), 1, 12),
				Palette.WOOD[1] if (x - cx) % 3 == 0 else Palette.WOOD[0])
	for y in range(base - 10, base, 3):
		PixelCanvas.rect(img, Rect2i(cx - 5, y, 10, 1), Palette.WOOD[1])


## Ściana z kamienia: cegły w rzędach po 3 px z przesunięciem, lewa krawędź jaśniejsza, prawa w cieniu.
static func _stone(img: Image, r: Rect2i) -> void:
	var st := Palette.TITLE_STONE
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var row := (y - r.position.y) / 3
			var col: Color = st[1]
			if (y - r.position.y) % 3 == 2 or (x + row * 3) % 7 == 0:
				col = st[0]  # spoiny
			elif PixelCanvas.hash2(x >> 1, y / 3, SEED + 3) % 5 == 0:
				col = st[2]
			if x < r.position.x + 2:
				col = st[2]
			elif x >= r.end.x - 2:
				col = st[0]
			PixelCanvas.px(img, x, y, col)


static func _battlements(img: Image, x0: int, w: int, top: int, winter: bool = false) -> void:
	for x in range(x0, x0 + w):
		if ((x - x0) >> 1) % 2 == 0:
			PixelCanvas.rect(img, Rect2i(x, top - 3, 1, 3), Palette.TITLE_STONE[2] if x == x0 else Palette.TITLE_STONE[1])
			if winter:
				PixelCanvas.px(img, x, top - 3, Palette.SNOW[3])


## Strażnik za blankami: hełm, tułów i włócznia z grotem, ciemna sylwetka.
static func _guard(img: Image, x: int, top: int) -> void:
	var ink := Palette.TITLE_RIDGE[1]
	PixelCanvas.rect(img, Rect2i(x - 1, top - 9, 3, 2), ink)
	PixelCanvas.rect(img, Rect2i(x - 1, top - 7, 3, 7), ink)
	PixelCanvas.rect(img, Rect2i(x + 2, top - 14, 1, 13), Palette.WOOD[0])
	PixelCanvas.px(img, x + 2, top - 15, Palette.TITLE_STONE[2])


## Stożkowy dach z dachówki nad ścianą szerokości 2×half; okap wystaje o 1 px. Zimą górne 2/5 dachu
## pod śniegiem (jaśniejszy z lewej, od światła), z postrzępionym brzegiem.
static func _cone_roof(img: Image, cx: int, base: int, half: int, h: int, winter: bool = false) -> void:
	for i in h:
		var y := base - h + i
		var span := 1 + (half + 1) * i / maxi(h - 1, 1)
		for x in range(cx - span, cx + span):
			var col: Color = Palette.ROOF_TILE[1] if x < cx - span / 3 else Palette.ROOF_TILE[0]
			if (i % 3) == 2 and (x + i) % 2 == 0:
				col = Palette.TITLE_RIDGE[1] if col == Palette.ROOF_TILE[0] else Palette.ROOF_TILE[0]
			if winter and i < h * 2 / 5 + (x + i) % 2:
				col = Palette.SNOW[3] if i < 2 else (Palette.SNOW[2] if x < cx - span / 3 else Palette.SNOW[1])
			PixelCanvas.px(img, x, y, col)
	PixelCanvas.rect(img, Rect2i(cx - half - 2, base - 1, 2 * half + 4, 1), Palette.TITLE_RIDGE[1])


static func _flag(img: Image, at: Vector2i) -> void:
	PixelCanvas.rect(img, Rect2i(at.x, at.y, 1, 12), Palette.WOOD[0])
	PixelCanvas.rect(img, Rect2i(at.x + 1, at.y, 7, 2), Palette.ACCENT)
	PixelCanvas.rect(img, Rect2i(at.x + 1, at.y + 2, 5, 2), Palette.ACCENT)
	PixelCanvas.rect(img, Rect2i(at.x + 6, at.y + 2, 2, 1), Palette.ACCENT)


## Schody od bramy w dół skały, rozszerzające się ku dołowi.
static func _stairs(img: Image, cx: int, top: int, winter: bool = false) -> void:
	for y in range(top, img.get_height()):
		var half := 5 + (y - top) / 6
		var col: Color = Palette.TITLE_STONE[0] if (y - top) % 3 == 0 else Palette.TITLE_STONE[1]
		if winter and (y - top) % 3 == 1:
			col = Palette.SNOW[1]  # śnieg na stopniach
		PixelCanvas.rect(img, Rect2i(cx - half, y, 2 * half, 1), col)
		PixelCanvas.px(img, cx - half, y, Palette.TITLE_RIDGE[1])
		PixelCanvas.px(img, cx + half - 1, y, Palette.TITLE_RIDGE[1])


## Koksownik: żelazny kosz z żarem na trzech nogach; `at` to dolny środek płomienia.
static func _brazier(img: Image, at: Vector2i) -> void:
	var ink := Palette.TITLE_RIDGE[1]
	PixelCanvas.rect(img, Rect2i(at.x - 5, at.y, 11, 1), Palette.TITLE_STONE[2])
	PixelCanvas.rect(img, Rect2i(at.x - 4, at.y + 1, 9, 2), Palette.TITLE_STONE[0])
	PixelCanvas.rect(img, Rect2i(at.x - 3, at.y + 3, 7, 1), ink)
	PixelCanvas.rect(img, Rect2i(at.x - 3, at.y - 1, 7, 1), Palette.FIRE[0])
	PixelCanvas.rect(img, Rect2i(at.x, at.y + 4, 1, 7), ink)
	PixelCanvas.rect(img, Rect2i(at.x - 3, at.y + 4, 1, 6), ink)
	PixelCanvas.rect(img, Rect2i(at.x + 3, at.y + 4, 1, 6), ink)
	PixelCanvas.rect(img, Rect2i(at.x - 4, at.y + 10, 9, 1), ink)


## Okopcenie po pożarze: kamień i dachówka wokół ognia ciemnieją o stopień, w szachownicę.
static func _scorch(img: Image, at: Vector2i) -> void:
	for y in range(at.y - 6, at.y + 6):
		for x in range(at.x - 9, at.x + 10):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var c := img.get_pixel(x, y)
			if c.a == 0.0 or (x + y) % 2 != 0 or absi(x - at.x) + absi(y - at.y) * 2 > 12:
				continue
			if c == Palette.TITLE_STONE[1] or c == Palette.TITLE_STONE[2]:
				img.set_pixel(x, y, Palette.TITLE_STONE[0])
			elif c == Palette.ROOF_TILE[1]:
				img.set_pixel(x, y, Palette.ROOF_TILE[0])


## Ciepłe światło ognia na kamieniu w promieniu `r`: bliżej pełne, dalej w szachownicę.
static func _firelight(img: Image, at: Vector2i, r: int) -> void:
	var st := Palette.TITLE_STONE
	for y in range(at.y - r, at.y + r + 1):
		for x in range(at.x - r, at.x + r + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var d2 := (x - at.x) * (x - at.x) + (y - at.y) * (y - at.y)
			if d2 > r * r:
				continue
			if d2 > r * r / 4 and _bayer(x, y) < (d2 * 16) / (r * r):
				continue
			var c := img.get_pixel(x, y)
			if c == st[2] or (c == st[1] and d2 < r * r / 9):
				img.set_pixel(x, y, st[4])
			elif c == st[1]:
				img.set_pixel(x, y, st[3])
			elif c == st[0]:
				img.set_pixel(x, y, st[1])


# --- Pierwszy plan -------------------------------------------------------------------------------

## Duże sosny przy lewej i prawej krawędzi, prawie czarne.
static func _near_pines(img: Image, winter: bool = false) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var spots: Array[Vector2i] = [Vector2i(10, 46), Vector2i(30, 58), Vector2i(52, 40), Vector2i(72, 30)]
	var f := Palette.TITLE_FOREST
	for i in spots.size():
		var s := spots[i]
		var jitter := PixelCanvas.hash2(i, 21, SEED) % 6
		var light := Palette.SNOW[1] if winter else f[1]
		_pine(img, s.x + jitter, h - 4, s.y, Palette.TITLE_RIDGE[1], f[0], light, winter)
		_pine(img, w - s.x - jitter, h - 4, s.y - jitter, Palette.TITLE_RIDGE[1], f[0], light, winter)


## Krzaki na samym dole ekranu.
static func _bushes(img: Image, winter: bool = false) -> void:
	var h := img.get_height()
	var top := Palette.SNOW[3] if winter else Palette.TITLE_FOREST[1]
	for x in img.get_width():
		var bump := 3 + (PixelCanvas.hash2(x >> 3, 31, SEED) % 4) - absi((x & 7) - 4) / 2
		for y in range(h - maxi(bump, 1), h):
			img.set_pixel(x, y, top if y == h - bump else Palette.TITLE_RIDGE[1])


## Logo i podtytuł na przezroczystym tle. Logo w skali LOGO_SCALE, jasne u góry, rozżarzone u dołu,
## z obrysem 1 px i cieniem. Zimą logo jest oszronione, a w święta zamiast podtytułu stoi złoty baner z panelu.
static func _make_logo(size: Vector2i, theme: GameTheme = null) -> Image:
	var t := _theme(theme)
	var winter := t.winter_title()
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var text_w := PixelFont.text_width(GAME_NAME)
	var small := Image.create(text_w + 1, PixelFont.LINE + 1, false, Image.FORMAT_RGBA8)
	PixelFont.render(small, Vector2i(1, 1), GAME_NAME, Palette.FESTIVE_RED[0] if winter else Palette.ROOF_TILE[0])
	PixelFont.render(small, Vector2i.ZERO, GAME_NAME, Palette.INK)
	var hi := Palette.SNOW[2] if winter else Palette.FIRE[3]
	var lo := Palette.SNOW[1] if winter else Palette.FIRE[2]
	for y in range(PixelFont.CAP_TOP + 2, PixelFont.LINE):
		for x in text_w:
			if small.get_pixel(x, y) == Palette.INK:
				small.set_pixel(x, y, hi if y < PixelFont.CAP_TOP + 4 else lo)
	var r := logo_rect(size.x)
	var o := r.position + Vector2i(1, 1)
	var s := LOGO_SCALE
	for pass_i in 2:
		for y in small.get_height():
			for x in small.get_width():
				var col := small.get_pixel(x, y)
				if col.a == 0.0:
					continue
				var cell := Rect2i(o.x + x * s, o.y + y * s, s, s)
				if pass_i == 0:
					PixelCanvas.rect(img, cell.grow(1), Palette.SHADOW)
				else:
					PixelCanvas.rect(img, cell, col)
	var festive := t.festive_title()
	var subtitle := t.banner() if festive else Lang.t(SUBTITLE)
	var sub_w := PixelFont.text_width(subtitle)
	var sub := Vector2i((size.x - sub_w) >> 1, SUBTITLE_Y)
	PixelFont.render(img, sub + Vector2i(1, 1), subtitle, Palette.FESTIVE_RED[0] if festive else Palette.SHADOW)
	PixelFont.render(img, sub, subtitle, Palette.GOLD[1] if festive else Palette.INK)
	return img


# --- Animacja (co klatkę) ------------------------------------------------------------------------

## Przesunięcie pasa chmur `layer` w chwili `time_ms` (całe piksele, 0..CLOUD_W-1).
static func cloud_offset(layer: int, time_ms: int) -> int:
	return (time_ms * CLOUD_SPEED[layer] / 1000) % CLOUD_W


## Stan burzy w chwili `time_ms`: brak, chmury w świetle albo piorun (podwójne mignięcie).
static func flash(time_ms: int) -> Flash:
	var e := time_ms / STORM_MS
	if PixelCanvas.hash2(e, 1, SEED) % 3 == 0:
		return Flash.NONE
	var o := time_ms % STORM_MS - PixelCanvas.hash2(e, 2, SEED) % (STORM_MS - 600)
	if o < 0 or o >= 420:
		return Flash.NONE
	if o < 90 or (o >= 170 and o < 250):
		return Flash.BOLT
	if o < 130 or (o >= 170 and o < 320):
		return Flash.LIT
	return Flash.NONE


## Lewy górny róg pioruna w okresie burzy chwili `time_ms`: z boku zamku, spod chmur.
static func bolt_at(size: Vector2i, time_ms: int) -> Vector2i:
	var e := time_ms / STORM_MS
	var cx := size.x >> 1
	var spread := maxi(size.x / 2 - 90, 1)
	var dx := 50 + PixelCanvas.hash2(e, 3, SEED) % spread
	var x := cx + dx if PixelCanvas.hash2(e, 4, SEED) % 2 == 0 else cx - dx - 28
	return Vector2i(x, _oy(size) + 26 + PixelCanvas.hash2(e, 5, SEED) % 10)


static func _bolt_variant(time_ms: int) -> int:
	return PixelCanvas.hash2(time_ms / STORM_MS, 6, SEED) % BOLTS


## Cel i start pocisku toru `k` w jego cyklu `cycle`.
static func _shot_path(size: Vector2i, k: int, cycle: int) -> Array[Vector2i]:
	var targets := blazes(size)
	var target := targets[PixelCanvas.hash2(cycle, k + 80, SEED) % targets.size()] + Vector2i(0, -2)
	var from_left := PixelCanvas.hash2(cycle, k + 83, SEED) % 2 == 0
	var start := Vector2i(-12 if from_left else size.x + 12, _oy(size) + 74 + PixelCanvas.hash2(cycle, k + 86, SEED) % 24)
	if k == 0:
		start = catapult_at(size) + _arm_tip(ARM_FRAMES - 1)
	return [start, target] as Array[Vector2i]


static func _shot_local(k: int, time_ms: int) -> int:
	return time_ms + k * SHOT_MS / SHOTS + 900


## Pozycja pocisku toru `k` w chwili `time_ms` po łuku do pożaru albo NO_SHOT, gdy tor czeka.
static func shot_position(size: Vector2i, k: int, time_ms: int) -> Vector2i:
	var local := _shot_local(k, time_ms)
	var o := local % SHOT_MS
	if o >= SHOT_FLIGHT_MS:
		return NO_SHOT
	return _shot_point(size, k, local / SHOT_MS, float(o) / float(SHOT_FLIGHT_MS))


static func _shot_point(size: Vector2i, k: int, cycle: int, u: float) -> Vector2i:
	var path := _shot_path(size, k, cycle)
	var apex := 46.0 + float(PixelCanvas.hash2(cycle, k + 89, SEED) % 20)
	var p := Vector2(path[0]).lerp(Vector2(path[1]), u) - Vector2(0.0, apex * 4.0 * u * (1.0 - u))
	return Vector2i(roundi(p.x), roundi(p.y))


## Klatka płomienia dla ognia `i` w chwili `time_ms`; ognie nie migoczą równo.
static func flame_frame(i: int, time_ms: int) -> int:
	return (time_ms / FLAME_MS + PixelCanvas.hash2(i, 90, SEED) % FLAME_FRAMES) % FLAME_FRAMES


## Rysuje klatkę ekranu w chwili `time_ms` w motywie `theme` do `sink` (obraz albo CanvasItem); warstwy
## muszą pochodzić z make_layers() dla tego samego motywu.
static func paint(sink: Sink, size: Vector2i, time_ms: int, theme: GameTheme = null) -> void:
	var t := _theme(theme)
	var winter := t.winter_title()
	var festive := t.festive_title()
	sink.blit("sky", Vector2i.ZERO)
	if festive:
		_paint_sleigh(sink, size, time_ms)
	else:
		var storm := Flash.NONE if winter else flash(time_ms)
		for layer in CLOUD_LAYERS:
			var key := "cloud%d%s" % [layer, "_lit" if storm != Flash.NONE else ""]
			var x := -cloud_offset(layer, time_ms)
			while x < size.x:
				sink.blit(key, Vector2i(x, 0))
				x += CLOUD_W
		if storm == Flash.BOLT:
			sink.blit("bolt%d" % _bolt_variant(time_ms), bolt_at(size, time_ms))
	sink.blit("scene", Vector2i.ZERO)
	if not festive:
		_paint_camp_fires(sink, size, time_ms)
	_paint_windows(sink, size, time_ms)
	if not festive:
		_paint_smoke(sink, size, time_ms)
	var fire_i := 0
	for p: Vector2i in torches(size):
		sink.blit("torch%d" % flame_frame(fire_i, time_ms), p - Vector2i(TORCH_FLAME.x / 2, TORCH_FLAME.y))
		fire_i += 1
	if not festive:
		for p: Vector2i in blazes(size):
			sink.blit("blaze%d" % flame_frame(fire_i, time_ms), p - Vector2i(BLAZE_FLAME.x / 2, BLAZE_FLAME.y))
			fire_i += 1
	for p: Vector2i in braziers(size):
		sink.blit("brazier%d" % flame_frame(fire_i, time_ms), p - Vector2i(BRAZIER_FLAME.x / 2, BRAZIER_FLAME.y))
		fire_i += 1
	if festive:
		_paint_lights(sink, size, time_ms)
	else:
		_paint_attackers(sink, size, time_ms, fire_i)
		_paint_catapult(sink, size, time_ms)
		_paint_embers(sink, size, time_ms)
		_paint_shots(sink, size, time_ms)
	if winter and t.has(GameTheme.Part.SNOWFALL):
		_paint_snowfall(sink, size, time_ms)
	sink.blit("logo", Vector2i.ZERO)


## Sanie Mikołaja na niebie z warkoczem złotych iskier za nimi.
static func _paint_sleigh(sink: Sink, size: Vector2i, time_ms: int) -> void:
	var at := sleigh_at(size, time_ms)
	if at == NO_SHOT:
		return
	for j in 8:
		var sx := at.x + SLEIGH.x + 1 + j * 3
		var sy := at.y + 7 + PixelCanvas.hash2(j, time_ms / 120, SEED + 14) % 5 - 2
		if PixelCanvas.hash2(j, time_ms / 90, SEED + 15) % 3 != 0:
			sink.fill(Rect2i(sx, sy, 1, 1), Palette.GOLD[1] if j < 4 else Palette.GOLD[0])
	sink.blit("sleigh", at)


## Lampki na girlandzie i choince: każda w swoim kolorze, kolory przechodzą co LIGHTS_MS.
static func _paint_lights(sink: Sink, size: Vector2i, time_ms: int) -> void:
	var lights := fairy_lights(size)
	var n := Palette.FAIRY_LIGHTS.size()
	for i in lights.size():
		sink.fill(Rect2i(lights[i], Vector2i.ONE), Palette.FAIRY_LIGHTS[(i + time_ms / LIGHTS_MS) % n])


## Padający śnieg: płatki 1 px, co siódmy bliższy (2 px).
static func _paint_snowfall(sink: Sink, size: Vector2i, time_ms: int) -> void:
	for k in flake_count(size):
		var p := flake_at(size, k, time_ms)
		var near := k % 7 == 0
		sink.fill(Rect2i(p, Vector2i(2 if near else 1, 1)), Palette.SNOW[3] if near or k % 3 == 0 else Palette.SNOW[2])


## Oblegający przestępują z nogi na nogę (każdy we własnym rytmie), niosący pochodnie mają płomień.
static func _paint_attackers(sink: Sink, size: Vector2i, time_ms: int, fire_from: int) -> void:
	var troops := attackers(size)
	for i in troops.size():
		var a := troops[i]
		var kind := a.z / 2
		var right := a.z % 2
		var frame := (time_ms / SOLDIER_MS + PixelCanvas.hash2(i, 110, SEED) % 2) % SOLDIER_FRAMES
		var at := Vector2i(a.x - SOLDIER.x / 2, a.y - SOLDIER.y)
		sink.blit("soldier%d_%d_%d" % [kind, right, frame], at)
		var hand_x := at.x + (5 if right == 1 else SOLDIER.x - 6)
		if kind == Trooper.TORCH:
			sink.blit("torch%d" % flame_frame(fire_from + i, time_ms),
					Vector2i(hand_x - TORCH_FLAME.x / 2, at.y + 5 + frame - TORCH_FLAME.y))
		elif kind == Trooper.BANNER:
			_paint_banner(sink, Vector2i(hand_x, at.y - 9), right == 1, time_ms / 200 + i)


## Katapulta w bieżącej klatce ramienia; naciągnięta ma w łyżce płonący kamień.
static func _paint_catapult(sink: Sink, size: Vector2i, time_ms: int) -> void:
	var at := catapult_at(size)
	var frame := catapult_frame(time_ms)
	sink.blit("catapult%d" % frame, at)
	if frame == 0 and catapult_loaded(time_ms):
		var tip := at + _arm_tip(0)
		sink.blit("torch%d" % flame_frame(40, time_ms), tip - Vector2i(TORCH_FLAME.x / 2, TORCH_FLAME.y + 1))
		sink.fill(Rect2i(tip.x - 1, tip.y - 2, 2, 2), Palette.FIRE[2])
		sink.fill(Rect2i(tip.x - 1, tip.y - 2, 1, 1), Palette.FIRE[4])


## Sztandar oblegających na drzewcu (`top` to czubek drzewca), płat łopocze w trzech klatkach
## w stronę zamku.
static func _paint_banner(sink: Sink, top: Vector2i, toward_right: bool, tick: int) -> void:
	sink.fill(Rect2i(top.x, top.y, 1, 9), Palette.WOOD[0])
	sink.fill(Rect2i(top.x - 1, top.y, 3, 1), Palette.TITLE_STONE[2])
	var dir := 1 if toward_right else -1
	var wave := tick % 3
	for col in 6:
		var x := top.x + dir * (col + 1)
		var dip := (1 if (col + wave) % 3 == 0 else 0) + col / 4
		var tail := 0 if col < 4 else (col - 3)
		var c: Color = Palette.ROOF_TILE[1] if (col + wave) % 3 != 1 else Palette.ACCENT
		sink.fill(Rect2i(x, top.y + 1 + dip, 1, 5 - tail), c)
	sink.fill(Rect2i(top.x + dir * 2, top.y + 3, 1, 1), Palette.FIRE[3])


## Dalekie ogniska obozu: punkty 1×1 albo 1×2 w kolorze żaru, każdy migocze po swojemu.
static func _paint_camp_fires(sink: Sink, size: Vector2i, time_ms: int) -> void:
	var fires := camp_fires(size)
	for i in fires.size():
		var tick := PixelCanvas.hash2(i, time_ms / 140, SEED + 11) % 4
		var col: Color = Palette.FIRE[2] if tick < 2 else (Palette.FIRE[3] if tick == 2 else Palette.FIRE[1])
		sink.fill(Rect2i(fires[i], Vector2i(1, 1 + tick % 2)), col)


static func _paint_windows(sink: Sink, size: Vector2i, time_ms: int) -> void:
	var ws := windows(size)
	for i in ws.size():
		var tick := PixelCanvas.hash2(i, time_ms / 130, SEED + 12) % 5
		var col: Color = Palette.FIRE[1] if tick == 0 else (Palette.FIRE[3] if tick == 4 else Palette.FIRE[2])
		sink.fill(ws[i], col)
		sink.fill(Rect2i(ws[i].position.x, ws[i].end.y - 1, 2, 1), Palette.FIRE[3])


## Dym z pożarów: kłęby rosną, wznoszą się i znoszą w lewo z wiatrem.
static func _paint_smoke(sink: Sink, size: Vector2i, time_ms: int) -> void:
	var life := 2600
	var spots := blazes(size)
	for i in spots.size():
		for j in 5:
			var age := (time_ms + j * life / 5 + i * 337) % life
			var s := 3 + age * 3 / life
			var p := spots[i] + Vector2i(-age * 9 / 1000 - (j % 2), -BLAZE_FLAME.y + 4 - age * 15 / 1000)
			sink.fill(Rect2i(p.x - s / 2, p.y - s / 2 + 1, s, maxi(s - 2, 1)), Palette.TITLE_SMOKE)
			sink.fill(Rect2i(p.x - s / 2 + 1, p.y - s / 2, maxi(s - 2, 1), s), Palette.TITLE_SMOKE)


## Iskry z koksowników i pożarów: wznoszą się i chwieją, stygną od żółci do czerwieni.
static func _paint_embers(sink: Sink, size: Vector2i, time_ms: int) -> void:
	var sources: Array[Vector2i] = []
	sources.append_array(braziers(size))
	sources.append_array(blazes(size))
	var life := 1500
	for i in sources.size():
		for j in 5:
			var local := time_ms + j * life / 5 + i * 211
			var cycle := local / life
			var age := local % life
			var drift := PixelCanvas.hash2(cycle, i * 7 + j, SEED + 13) % 9 - 4
			var wobble := ((age / 160 + j) % 4) / 2 - 1 + (1 if (age / 160 + j) % 4 == 3 else 0)
			var p := sources[i] + Vector2i(drift * age / life + wobble, -10 - age * 26 / 1000)
			var col: Color = Palette.FIRE[3] if age < life / 3 else (Palette.FIRE[2] if age < life * 2 / 3 else Palette.FIRE[1])
			sink.fill(Rect2i(p, Vector2i.ONE), col)


## Płonące pociski z warkoczem ognia i dymu, a po trafieniu rozprysk iskier wokół pożaru.
static func _paint_shots(sink: Sink, size: Vector2i, time_ms: int) -> void:
	for k in SHOTS:
		var local := _shot_local(k, time_ms)
		var cycle := local / SHOT_MS
		var o := local % SHOT_MS
		if o < SHOT_FLIGHT_MS:
			var u := float(o) / float(SHOT_FLIGHT_MS)
			for t in range(6, 0, -1):
				var q := _shot_point(size, k, cycle, u - float(t) * 0.022)
				if u - float(t) * 0.022 < 0.0:
					continue
				var col: Color = Palette.TITLE_SMOKE if t > 4 else (Palette.FIRE[1] if t > 2 else Palette.FIRE[2])
				var s := 1 if t > 3 else 2
				sink.fill(Rect2i(q, Vector2i(s, s)), col)
			var p := shot_position(size, k, time_ms)
			sink.fill(Rect2i(p - Vector2i(1, 0), Vector2i(3, 1)), Palette.FIRE[2])
			sink.fill(Rect2i(p - Vector2i(0, 1), Vector2i(1, 3)), Palette.FIRE[2])
			sink.fill(Rect2i(p, Vector2i.ONE), Palette.FIRE[4])
		elif o < SHOT_FLIGHT_MS + IMPACT_MS:
			var age := o - SHOT_FLIGHT_MS
			var c := _shot_path(size, k, cycle)[1]
			var r := 2 + age * 9 / IMPACT_MS
			var col: Color = Palette.FIRE[3] if age < IMPACT_MS / 3 else (Palette.FIRE[2] if age < IMPACT_MS * 2 / 3 else Palette.FIRE[1])
			var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1),
					Vector2i(-1, -1), Vector2i(2, -1), Vector2i(-2, -1), Vector2i(1, 1)]
			for d: Vector2i in dirs:
				sink.fill(Rect2i(c + d * r / 2 + Vector2i(0, age * 6 / IMPACT_MS), Vector2i.ONE), col)


## Cel rysowania klatki: obraz (testy) albo CanvasItem (ekran). blit kładzie warstwę po kluczu,
## fill wypełnia prostokąt kolorem z palety.
class Sink extends RefCounted:
	func blit(_key: String, _at: Vector2i) -> void:
		pass

	func fill(_r: Rect2i, _col: Color) -> void:
		pass


class ImageSink extends Sink:
	var target: Image
	var layers: Dictionary

	func _init(img: Image, by_key: Dictionary) -> void:
		target = img
		layers = by_key

	func blit(key: String, at: Vector2i) -> void:
		var src := layers[key] as Image
		target.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), at)

	func fill(r: Rect2i, col: Color) -> void:
		PixelCanvas.rect(target, r, col)
