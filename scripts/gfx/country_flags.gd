class_name CountryFlags
extends RefCounted
## Płaty flag 195 państw (#1069, ADR 0241) 13×9 px z krótkich przepisów, w uproszczeniu do pikseli. Kolejność to
## kolejność id w katalogu `cosmetic_items` (CastleFlags.COUNTRY_FIRST). Barwy z Palette.COUNTRY_FLAGS.
## Przepis to warstwy po spacji, `rodzaj:argumenty`: f pole, h pasy poziome, v pionowe, x krzyż, t trójkąt przy drzewcu,
## c kanton, r prostokąt, o koło, p piksel, i godło z BITS, d i D skosy, X krzyż ukośny, L Q F H T K q w kliny, b ramka,
## z ząbki, R promienie, N Nepal, U Wielka Brytania, u kanton brytyjski.
@warning_ignore_start("integer_division")

const W := 13
const H := 9
const COUNT := 195
const BITS: Dictionary[String, Array] = {
	"star": ["..#..", "#####", ".###.", ".#.#."], "moon": [".##", "##.", "#..", "##.", ".##"],
	"moons": [".#", "#.", "#.", ".#"], "moonl": [".##", "#..", "#..", "#..", ".##"], "moonu": ["#...#", "##.##", ".###."],
	"eagle": ["#.#.#", "#####", ".###.", "#.#.#", "..#.."], "eagle3": ["#.#", "###", ".#."],
	"tree": ["..#..", ".###.", "#####", ".###.", "..#.."], "leaf": ["..#..", "#.#.#", "#####", ".###.", "..#.."],
	"sun": ["#.#.#", ".###.", "#####", ".###.", "#.#.#"], "halfsun": ["#.#.#", ".###."],
	"crest": ["###", "###", ".#."], "shield": ["#####", "#####", "#####", "#####", ".###."],
	"cross": [".#.", "###", ".#."], "temple": ["..#..", "#.#.#", "#####", "#####"], "trident": ["#.#", "###", ".#."],
	"dragon": ["...##", ".##.#", "#.##.", "##..#"], "bird": ["#...", ".#.#", "..##", ".##."], "wreath": ["#.#", "#.#", ".#."],
	"island": ["...##", "#####", ".###."], "tri3": [".#.", "###"], "hexa": ["###", "#.#", "###"], "hat": [".#.", "###"],
	"crown": ["#.#", "###"], "pent": ["..#..", "##.##", ".#.#.", "#...#"], "peak": ["..#..", ".###.", ".#.#.", "##.##"],
	"peaks": [".....", ".....", "..#..", ".###."], "lion": ["#..#.", "####.", ".###.", ".#.#."],
}
## Państwa: nazwa jak w katalogu i przepis.
const ITEMS: Array[Array] = [
	["Afganistan", "v:krg i:crest,5,3,w"],
	["Albania", "f:r i:eagle,4,2,k"],
	["Algieria", "v:gw i:moon,5,2,r p:8,4,r"],
	["Andora", "v:byr i:crest,5,3,m"],
	["Angola", "h:rk i:moon,4,2,y p:7,3,y p:8,5,y"],
	["Antigua i Barbuda", "f:r w:k,l,w i:sun,4,1,y"],
	["Arabia Saudyjska", "f:d r:3,2,7,1,w p:4,3,w p:6,3,w p:8,3,w r:3,6,7,1,w"],
	["Argentyna", "h:lwl o:6,4,1,y"],
	["Armenia", "h:rbo"],
	["Australia", "f:n u:0 i:cross,2,6,w p:9,1,w p:11,3,w p:7,4,w p:9,6,w p:10,4,w"],
	["Austria", "h:rwr"],
	["Azerbejdżan", "h:lrg i:moon,5,2,w p:8,4,w"],
	["Bahamy", "h:lyl t:k,6"],
	["Bahrajn", "z:w,r,4"],
	["Bangladesz", "f:d o:5,4,2,r"],
	["Barbados", "v:nyn i:trident,5,3,k"],
	["Belgia", "v:kyr"],
	["Belize", "h:rnnnnnnnr o:6,4,2,w p:6,4,g"],
	["Benin", "h:yr r:0,0,5,9,g"],
	["Bhutan", "f:y L:o i:dragon,4,2,w"],
	["Białoruś", "h:rrrrrrggg r:0,0,1,9,w p:0,1,r p:0,3,r p:0,5,r p:0,7,r"],
	["Boliwia", "h:ryg o:6,4,1,m"],
	["Bośnia i Hercegowina", "f:n Q:y p:1,2,w p:4,4,w p:7,6,w p:10,8,w"],
	["Botswana", "h:lllwkwlll"],
	["Brazylia", "f:g q:y o:6,4,2,n p:5,4,w p:6,4,w p:7,5,w"],
	["Brunei", "f:y D:w,2 D:k,1 i:crest,5,3,r"],
	["Bułgaria", "h:wgr"],
	["Burkina Faso", "h:rg i:star,4,2,y"],
	["Burundi", "f:r F:g X:w,1 o:6,4,2,w p:6,3,r p:5,5,r p:7,5,r"],
	["Chile", "h:wr c:b,5,4 o:2,2,1,w"],
	["Chiny", "f:r i:star,1,1,y p:7,0,y p:8,2,y p:8,4,y p:7,6,y"],
	["Chorwacja", "h:rwb r:5,2,3,4,w p:5,2,r p:7,2,r p:6,3,r p:5,4,r p:7,4,r p:6,5,r"],
	["Cypr", "f:w i:island,4,2,o p:5,6,g p:6,7,g p:7,6,g"],
	["Czad", "v:nyr"],
	["Czarnogóra", "f:r b:y i:eagle,4,2,y"],
	["Czechy", "h:wr t:b,7"],
	["Dania", "f:r x:4,1,w"],
	["Demokratyczna Republika Konga", "f:l d:y,3 d:r,1 o:2,2,1,y"],
	["Dominika", "f:g x:6,3,w x:6,1,k o:6,4,2,r p:6,4,g"],
	["Dominikana", "h:br r:7,0,6,4,r r:0,5,6,4,r r:7,5,6,4,b r:0,0,6,4,b x:6,1,w"],
	["Dżibuti", "h:lg t:w,6 p:2,4,r p:1,4,r"],
	["Egipt", "h:rwk i:eagle3,5,3,y"],
	["Ekwador", "h:yyyybbrrr i:crest,5,3,t"],
	["Erytrea", "h:gl T:r p:3,3,y p:2,4,y p:4,4,y p:3,5,y"],
	["Estonia", "h:bkw"],
	["Eswatini", "h:lymmmmmyl r:3,4,7,1,k p:5,4,w p:7,4,w"],
	["Etiopia", "h:gyr o:6,4,2,b p:6,3,y p:5,4,y p:7,4,y p:6,5,y"],
	["Fidżi", "f:l u:0 i:crest,8,3,w p:9,4,r"],
	["Filipiny", "h:br t:w,6 p:1,4,y p:0,1,y p:0,7,y"],
	["Finlandia", "f:w x:4,2,b"],
	["Francja", "v:bwr"],
	["Gabon", "h:gyb"],
	["Gambia", "h:rrrwbwggg"],
	["Ghana", "h:ryg i:star,4,2,k"],
	["Grecja", "h:bwbwbwbwb c:b,5,5 r:0,2,5,1,w r:2,0,1,5,w"],
	["Grenada", "f:y D:g,0 H:g b:r o:6,4,1,r p:6,4,y"],
	["Gruzja", "f:w x:6,1,r p:3,2,r p:9,2,r p:3,6,r p:9,6,r"],
	["Gujana", "f:g t:w,13 t:y,12 t:k,7 t:r,6"],
	["Gwatemala", "v:lwl i:wreath,5,3,g"],
	["Gwinea", "v:ryg"],
	["Gwinea Bissau", "h:yg r:0,0,5,9,r i:star,0,2,k"],
	["Gwinea Równikowa", "h:gwr t:b,4 i:crest,6,3,g"],
	["Haiti", "h:nr r:4,3,5,3,w p:6,4,g"],
	["Hiszpania", "h:rryyyyyrr i:crest,3,3,m"],
	["Holandia", "h:rwb"],
	["Honduras", "h:lwl p:4,3,l p:8,3,l p:6,4,l p:4,5,l p:8,5,l"],
	["Indie", "h:owg o:6,4,1,n p:6,4,w"],
	["Indonezja", "h:rw"],
	["Irak", "h:rwk p:4,4,g p:6,4,g p:7,4,g p:8,4,g p:6,3,g"],
	["Iran", "h:gwr i:wreath,5,3,r"],
	["Irlandia", "v:gwo"],
	["Islandia", "f:b x:4,3,w x:4,1,r"],
	["Izrael", "h:wbwwwwwbw i:hexa,5,3,b"],
	["Jamajka", "f:k F:g X:y,1"],
	["Japonia", "f:w o:6,4,2,r"],
	["Jemen", "h:rwk"],
	["Jordania", "h:kwg t:r,7 p:2,4,w"],
	["Kambodża", "h:bbrrrrrbb i:temple,4,2,w"],
	["Kamerun", "v:gry o:6,4,1,y"],
	["Kanada", "v:rwr i:leaf,4,2,r"],
	["Katar", "z:w,m,4"],
	["Kazachstan", "f:l i:sun,4,2,y r:0,0,1,9,y"],
	["Kenia", "h:kkwrrrwgg o:6,4,2,r r:6,2,1,5,w"],
	["Kirgistan", "f:r o:6,4,2,y p:6,4,r"],
	["Kiribati", "h:rrrrrwbwb i:halfsun,4,2,y p:6,1,y"],
	["Kolumbia", "h:yybr"],
	["Komory", "h:yywwrrrbb t:g,7 i:moon,1,2,w"],
	["Kongo", "f:g L:r d:y,3"],
	["Korea Południowa", "f:w o:6,4,2,r r:4,5,5,1,b r:5,6,3,1,b p:2,1,k p:10,1,k p:2,7,k p:10,7,k"],
	["Korea Północna", "h:bwrrrrrwb o:4,4,2,w i:cross,3,3,r"],
	["Kostaryka", "h:bwrrrwb"],
	["Kuba", "h:bwbwb t:r,7 p:2,4,w p:1,4,w"],
	["Kuwejt", "h:gwr K:k"],
	["Laos", "h:rrbbbbbrr o:6,4,1,w"],
	["Lesotho", "h:bbbwwwggg i:hat,5,3,k"],
	["Liban", "h:rrwwwwwrr i:tree,4,2,g"],
	["Liberia", "h:rwrwrwrwr c:n,5,5 o:2,2,1,w"],
	["Libia", "h:rrkkkkkgg i:moon,5,2,w p:8,4,w"],
	["Liechtenstein", "h:nr i:crown,2,1,y"],
	["Litwa", "h:ygr"],
	["Luksemburg", "h:rwl"],
	["Łotwa", "h:mmmmwmmmm"],
	["Macedonia Północna", "f:r X:y,1 x:6,1,y o:6,4,2,r o:6,4,1,y"],
	["Madagaskar", "h:rg r:0,0,4,9,w"],
	["Malawi", "h:krg i:halfsun,4,1,r"],
	["Malediwy", "f:r r:3,2,7,5,g i:moonl,5,2,w"],
	["Malezja", "h:rwrwrwrwr c:n,7,5 i:moon,1,0,y p:5,2,y"],
	["Mali", "v:gyr"],
	["Malta", "v:wr i:cross,1,1,s"],
	["Maroko", "f:r i:pent,4,2,d"],
	["Mauretania", "h:rgggggggr i:moonu,4,3,y p:6,2,y"],
	["Mauritius", "h:rryybbbgg"],
	["Meksyk", "v:gwr i:eagle3,5,3,t"],
	["Mikronezja", "f:l p:6,1,w p:6,7,w p:3,4,w p:9,4,w"],
	["Mjanma", "h:ygr i:star,4,2,w"],
	["Mołdawia", "v:byr i:eagle3,5,3,t"],
	["Monako", "h:rw"],
	["Mongolia", "v:rbr r:1,2,1,5,y r:3,4,1,3,y p:2,5,y p:2,1,y"],
	["Mozambik", "h:gggwkwyyy t:r,7 o:2,4,1,y"],
	["Namibia", "f:n L:g d:w,3 d:r,1 o:2,2,1,y"],
	["Nauru", "h:nnnnynnnn o:3,6,1,w"],
	["Nepal", "f:. N:n,r p:2,2,w p:2,6,w p:3,6,w"],
	["Niemcy", "h:kry"],
	["Niger", "h:owg o:6,4,1,o"],
	["Nigeria", "v:gwg"],
	["Nikaragua", "h:bwb i:tri3,5,3,g"],
	["Norwegia", "f:r x:4,3,w x:4,1,n"],
	["Nowa Zelandia", "f:n u:0 o:9,1,0,r o:11,3,0,r o:8,4,0,r o:9,7,0,r"],
	["Oman", "h:wrg r:0,0,4,9,r p:1,1,w p:2,2,w"],
	["Pakistan", "f:d r:0,0,3,9,w i:moon,5,2,w p:9,2,w"],
	["Palau", "f:l o:5,4,2,y"],
	["Palestyna", "h:kwg t:r,6"],
	["Panama", "f:w r:7,0,6,4,r r:0,5,6,4,b r:0,4,13,1,w o:3,1,1,b o:9,6,1,r"],
	["Papua-Nowa Gwinea", "f:k Q:r i:bird,7,1,y p:2,3,w p:3,5,w p:1,5,w p:2,7,w"],
	["Paragwaj", "h:rwb o:6,4,1,g p:6,4,y"],
	["Peru", "v:rwr i:crest,5,3,g"],
	["Polska", "h:wr"],
	["Portugalia", "f:r r:0,0,5,9,g o:5,4,2,y i:crest,4,3,w p:5,4,b"],
	["Republika Południowej Afryki", "h:rrrwgwbbb t:g,9 t:y,6 t:k,5 r:4,4,9,1,g"],
	["Republika Środkowoafrykańska", "h:bbwwggyyy r:6,0,1,9,r p:2,0,y p:2,1,y"],
	["Republika Zielonego Przylądka", "h:bbbbbwrwb p:4,3,y p:6,5,y p:2,5,y p:4,7,y p:3,4,y p:5,4,y"],
	["Rosja", "h:wbr"],
	["Rumunia", "v:byr"],
	["Rwanda", "h:lllllyygg i:cross,9,1,y"],
	["Saint Kitts i Nevis", "f:g L:r d:y,5 d:k,3 p:4,5,w p:8,3,w"],
	["Saint Lucia", "f:l i:peak,4,2,w i:peaks,4,3,y p:6,3,k"],
	["Saint Vincent i Grenadyny", "v:byg p:5,3,g p:7,3,g p:6,5,g"],
	["Salwador", "h:nwn i:wreath,5,3,g p:6,3,y"],
	["Samoa", "f:r c:n,6,5 p:3,0,w p:1,2,w p:5,1,w p:3,4,w"],
	["San Marino", "h:wl i:crest,5,3,y p:6,3,g"],
	["Senegal", "v:gyr o:6,4,1,g"],
	["Serbia", "h:rbw i:crest,3,3,r p:4,3,w p:4,2,y"],
	["Seszele", "R:nyrwg"],
	["Sierra Leone", "h:gwb"],
	["Singapur", "h:rw i:moons,1,0,w p:4,1,w p:4,3,w p:6,2,w"],
	["Słowacja", "h:wbr i:shield,2,2,r p:3,3,w p:2,4,w p:3,4,w p:4,4,w p:3,5,w"],
	["Słowenia", "h:wbr i:crest,2,1,n p:3,2,w"],
	["Somalia", "f:l i:star,4,2,w"],
	["Sri Lanka", "f:y r:1,1,2,7,g r:3,1,2,7,o r:6,1,6,7,m i:lion,7,2,y"],
	["Stany Zjednoczone", "h:rwrwrwrwr c:n,6,5 p:1,1,w p:3,1,w p:5,1,w p:2,2,w p:4,2,w p:1,3,w p:3,3,w p:5,3,w"],
	["Sudan", "h:rwk t:g,5"],
	["Sudan Południowy", "h:kkwrrrwgg t:b,7 p:2,4,y p:1,4,y"],
	["Surinam", "h:ggwrrrwgg o:6,4,1,y"],
	["Syria", "h:gwk p:3,4,r p:6,4,r p:9,4,r"],
	["Szwajcaria", "f:r r:5,1,3,7,w r:3,3,7,3,w"],
	["Szwecja", "f:b x:4,1,y"],
	["Tadżykistan", "h:rrwwwwwgg i:crown,4,3,y"],
	["Tajlandia", "h:rwwbbbwwr"],
	["Tanzania", "f:g L:l d:y,5 d:k,3"],
	["Timor Wschodni", "f:r t:y,8 t:k,6 p:1,4,w p:2,4,w"],
	["Togo", "h:gygyg c:r,5,5 i:cross,1,1,w"],
	["Tonga", "f:r c:w,6,5 i:cross,1,1,r"],
	["Trynidad i Tobago", "f:r D:w,3 D:k,1"],
	["Tunezja", "f:r o:6,4,3,w i:moon,4,2,r p:7,4,r"],
	["Turcja", "f:r i:moon,3,2,w p:7,4,w p:8,4,w"],
	["Turkmenistan", "f:g r:1,0,3,9,m p:2,1,w p:2,4,w p:2,7,w i:moons,6,1,w p:9,2,w"],
	["Tuvalu", "f:l u:0 p:11,1,y p:9,3,y p:11,4,y p:7,6,y p:9,6,y p:10,7,y"],
	["Uganda", "h:kkyrrkkyr o:6,4,1,w p:6,4,r"],
	["Ukraina", "h:by"],
	["Urugwaj", "h:wbwbwbwbw c:w,5,5 i:cross,1,1,y"],
	["Uzbekistan", "h:lllrwrggg i:moons,1,0,w p:5,0,w p:5,2,w p:7,1,w"],
	["Vanuatu", "h:rrrrygggg t:y,8 t:k,6 r:7,4,6,1,y p:2,4,y"],
	["Watykan", "v:yw i:cross,8,2,s r:9,5,1,2,y"],
	["Wenezuela", "h:ybr p:4,4,w p:5,3,w p:6,3,w p:7,3,w p:8,4,w"],
	["Węgry", "h:rwg"],
	["Wielka Brytania", "U:0"],
	["Wietnam", "f:r i:star,4,2,y"],
	["Włochy", "v:gwr"],
	["Wybrzeże Kości Słoniowej", "v:owg"],
	["Wyspy Marshalla", "f:n d:o,3 d:w,1 i:cross,1,0,w"],
	["Wyspy Salomona", "f:b L:g d:y,1 p:1,1,w p:4,1,w p:1,3,w p:4,3,w p:3,2,w"],
	["Wyspy Świętego Tomasza i Książęca", "h:gyg t:r,4 p:6,4,k p:9,4,k"],
	["Zambia", "f:g r:10,3,1,6,r r:11,3,1,6,k r:12,3,1,6,o r:9,1,4,1,o"],
	["Zimbabwe", "h:gyrkkkryg t:w,6 p:1,4,r p:2,4,y"],
	["Zjednoczone Emiraty Arabskie", "h:gwk r:0,0,4,9,r"],
]


static func name_of(i: int) -> String:
	return ITEMS[i][0]


## Płat flagi państwa `i` w×h px (przezroczysty tam, gdzie flaga nie sięga).
static func image(i: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var g := _grid(ITEMS[i][1])
	for y in H:
		for x in W:
			if g[y][x] != ".":
				img.set_pixel(x, y, Palette.COUNTRY_FLAGS[g[y][x]])
	return img


static func _n(p: PackedStringArray, i: int) -> int:
	return int(p[i])


static func _px(g: Array[PackedStringArray], x: int, y: int, c: String) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		g[y][x] = c


## Barwy (klucze Palette.COUNTRY_FLAGS) pikseli płata z przepisu `spec`.
static func _grid(spec: String) -> Array[PackedStringArray]:
	var g: Array[PackedStringArray] = []
	for y in H:
		var row := PackedStringArray()
		row.resize(W)
		row.fill("w")
		g.append(row)
	for op in spec.split(" "):
		var kind := op.get_slice(":", 0)
		var arg := op.get_slice(":", 1)
		var p := arg.split(",")
		for y in H:
			for x in W:
				var up := y * 12.0 / 8.0
				var on := false
				var col := p[0]
				match kind:
					"f": on = true
					"h":
						on = true
						col = arg[y * arg.length() / H]
					"v":
						on = true
						col = arg[0 if x < 4 else (1 if x < 9 else 2)] if arg.length() == 3 else arg[x * arg.length() / W]
					"x":
						var cx := _n(p, 0)
						var half := (_n(p, 1) - 1) / 2
						col = p[2]
						on = (x >= cx - half and x <= cx - half + _n(p, 1) - 1) or (y >= 4 - half and y <= 4 - half + _n(p, 1) - 1)
					"t": on = x < _n(p, 1) * (1.0 - absf(y - 4) / 4.6)
					"c":
						col = p[0]
						on = x < _n(p, 1) and y < _n(p, 2)
					"r":
						col = p[4]
						on = x >= _n(p, 0) and y >= _n(p, 1) and x < _n(p, 0) + _n(p, 2) and y < _n(p, 1) + _n(p, 3)
					"o":
						col = p[3]
						var d := (x - _n(p, 0)) ** 2 + (y - _n(p, 1)) ** 2
						on = d <= [0, 1, 5, 10][_n(p, 2)]
					"p":
						col = p[2]
						on = x == _n(p, 0) and y == _n(p, 1)
					"d": on = absf(x - (12.0 - up)) <= _n(p, 1) * 0.75
					"D": on = absf(x - up) <= _n(p, 1) * 0.75 if _n(p, 1) > 0 else x < up and x < 12.0 - up or x > up and x > 12.0 - up
					"X": on = absf(x - (12.0 - up)) <= 0.8 or absf(x - up) <= 0.8
					"L": on = x > 12.0 - up
					"Q": on = x > up
					"F": on = (x < up and x < 12.0 - up) or (x > up and x > 12.0 - up)
					"H": on = (x < up and x < 12.0 - up) or (x > up and x > 12.0 - up)
					"T": on = x < 13.0 * (1.0 - absf(y - 4) / 4.5)
					"K": on = x < 3 - absi(y - 4) + 1 and x < 3
					"q": on = absf(x - 6) / 6.0 + absf(y - 4) / 4.0 <= 1.0
					"b": on = x == 0 or y == 0 or x == W - 1 or y == H - 1
					"w":
						# klin od góry do środka dołu: pasy z góry na dół
						on = absf(x - 6) <= 6.0 * (1.0 - y / 8.6)
						col = p[0] if y < 3 else (p[1] if y < 6 else p[2])
					"z":
						on = true
						col = p[0] if x < _n(p, 2) + (1 if y % 2 == 0 else 0) else p[1]
					"R":
						on = true
						col = arg[clampi(int(atan2(8.5 - y, x + 0.5) / (PI / 2.0) * 5.0), 0, 4)]
						col = arg[4 - arg.find(col)]
					"N":
						var edge: int = [2, 4, 6, 8, 3, 5, 7, 9, 9][y]
						on = x < edge
						col = p[1] if x > 0 and x < edge - 1 and y > 0 and y < 8 else p[0]
					"U":
						on = true
						col = "n"
						if absf(x - (12.0 - up)) <= 1.0 or absf(x - up) <= 1.0:
							col = "w"
						if absf(x - (12.0 - up)) <= 0.4 or absf(x - up) <= 0.4:
							col = "r"
						if absi(x - 6) <= 1 or absi(y - 4) <= 1:
							col = "w"
						if x == 6 or y == 4:
							col = "r"
					"u":
						on = x < 6 and y < 5
						col = "r" if x == 2 or y == 2 else ("w" if (x + y) % 2 == 0 else "n")
				if on:
					g[y][x] = col
		if kind == "i":
			var rows: Array = BITS[p[0]]
			for y in rows.size():
				for x in (rows[y] as String).length():
					if rows[y][x] == "#":
						_px(g, _n(p, 1) + x, _n(p, 2) + y, p[3])
	return g
