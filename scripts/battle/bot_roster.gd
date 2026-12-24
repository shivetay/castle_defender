class_name BotRoster
extends RefCounted
## Zamki-boty (#26, #230, #433, #608, #966, #1092): cele Wypraw ze Strażnicy, zanim będzie wielu graczy. 20 zamków na każdą
## epokę (I–VI, razem 120). Zamki 0–19 to epoka I, 20–39 epoka II, 40–59 epoka III, 60–79 epoka IV, 80–99 epoka V, 100–119
## epoka VI. Lista jest
## wspólna dla wszystkich graczy (seed z numeru zamku, nie ze świata gracza) i leży w bazie (`bot_castles`).
## Trudność rośnie z rangą w epoce: poziom budynków, wieże, wał zamiast palisady w co drugim
## z pierwszych 10 zamków, zewnętrzny wał, budynki rekrutacji i załoga z coraz większej liczby klas.
## Epoka II zaczyna od połowy krzywej epoki I (siła konstrukcji `structure_of`), a jej załoga to tło
## z piechoty epoki I i dokładane z rangą jednostki epoki II. Epoka III ma pełną konstrukcję (siła 19)
## z kamienia na poziomach 11–15 (`building_level`), od rangi 10 Fosę wodną przed bramą, a jej załoga to
## tło z garnizonu epoki II i dokładane z rangą jednostki epoki III. Epoka IV (#608) też ma siłę 19,
## poziomy 16–20, Fosę wodną przed bramą w każdym zamku i bez Baszt artyleryjskich (boty nie mają badań
## obrony), a jej załoga to tło z garnizonu epoki III i dokładane z rangą jednostki epoki IV. Epoka V (#966) jak IV
## na poziomach 21–25 (mur to Kurtyna ziemna), z Bastionami na pierścieniu (`bastions_of`) i załogą z tła epoki IV
## i jednostek epoki V. Od V.2 ma Drogę krytą przed fosą z Muszkieterami, a od V.3 Rawelin (#1306).
## Epoka VI (#1092, ADR 0236) ma to wszystko od pierwszego zamku, na poziomach 26–30, a do tego Stok, Kazamaty, Forty
## zewnętrzne i Reduty, które strzelają z dział, bo załoga ma O11 (`defender_techs`).
## Po ataku zamek wraca do pełnego stanu (jest generowany od nowa), więc nowy gracz zawsze ma kogo
## zaatakować. Wszystkie liczby TYMCZASOWE, do balansu.
@warning_ignore_start("integer_division")

## Zamki na epokę.
const COUNT_PER_AGE := 20
## Epoki z zamkami-botami (I–VI).
const AGES := 6
const COUNT := COUNT_PER_AGE * AGES
## Od tej siły konstrukcji zamek ma zewnętrzny pierścień wału przed palisadą.
const OUTER_WALL_FROM := 10
## Najwyższa siła konstrukcji (ostatni zamek epoki I).
const MAX_STRUCTURE := COUNT_PER_AGE - 1
## Siła konstrukcji pierwszego zamku epoki II: połowa krzywej epoki I.
const AGE_II_STRUCTURE_FROM := 11
## Tło załogi epoki II: garnizon zamku epoki I o tej randze (bez jednostek specjalnych).
const AGE_II_BASE_RANK := 10
## Tło załogi epoki III: garnizon zamku epoki II o tej randze (#433).
const AGE_III_BASE_RANK := 10
## Tło załogi epoki IV: garnizon zamku epoki III o tej randze (#608).
const AGE_IV_BASE_RANK := 10
## Tło załogi epoki V: garnizon zamku epoki IV o tej randze (#966).
const AGE_V_BASE_RANK := 10
## Tło załogi epoki VI: garnizon zamku epoki V o tej randze (#1092).
const AGE_VI_BASE_RANK := 10
## Od tej rangi zamek epoki III ma Fosę wodną w przejściu zewnętrznego wału przed bramą (#433).
const WATER_MOAT_FROM_RANK := 10
## Od tej rangi zamek epoki V ma Drogę krytą przed fosą (V.2) i Rawelin przed kurtyną (V.3) (#1306, ADR 0211).
const COVERED_WAY_FROM_RANK := 4
const RAVELIN_FROM_RANK := 8
## Badania załogi zamków epoki VI (#1092): O11 daje działo Reducie. Boty nie mają Prochowni, więc działa Bastionów, Kazamat,
## Rawelinu i Fortów milczą.
const AGE_VI_TECHS: Array[String] = ["O11"]
const ROMAN: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const NAMES: Array[String] = [
	# epoka I
	"Gródek", "Bobrowa Wola", "Lisi Jar", "Kamienny Bród", "Wilcze Doły",
	"Sokola Góra", "Mszany Gród", "Zbójecki Gród", "Bielsko Stare", "Czarny Las",
	"Dębowe Wzgórze", "Jastrzębiec", "Krucza Skała", "Niedźwiedzi Kąt", "Orle Gniazdo",
	"Żelazny Bród", "Wronia Wieża", "Turzy Róg", "Smocza Jama", "Gród Pięciu Wież",
	# epoka II
	"Brzozowy Gród", "Kozi Gród", "Sowia Góra", "Głęboki Rów", "Jelenia Struga",
	"Grodzisko Nowe", "Mglisty Bród", "Bursztynowa Wola", "Kamienica", "Ognisty Wał",
	"Rogaty Gród", "Srebrny Potok", "Dzicza Skała", "Strażnica Graniczna", "Książęcy Gród",
	"Wysoki Wał", "Gród nad Wisłą", "Biały Gród", "Złota Brama", "Stołeczny Gród",
	# epoka III
	"Kamienny Gród", "Biała Baszta", "Zamek nad Przełomem", "Orla Warownia", "Wapienna Skała",
	"Rycerski Zamek", "Smolna Brama", "Szara Warownia", "Zamek Kasztelański", "Wysoka Baszta",
	"Kruczy Zamek", "Mur Graniczny", "Żelazna Brama", "Zamek na Skale", "Królewska Baszta",
	"Stara Warownia", "Gniazdo Rycerzy", "Zamek Trzech Wież", "Kamienna Korona", "Twierdza Królewska",
	# epoka IV
	"Ceglany Zamek", "Prochowa Baszta", "Szaniec Graniczny", "Rondel nad Rzeką", "Zamek Hetmański",
	"Twierdza Nadbrzeżna", "Działowa Góra", "Kamienny Bastion", "Warownia Starosty", "Zamek na Wyspie",
	"Czarna Bombarda", "Wały Królewskie", "Twierdza Pogranicza", "Bastion Wschodni", "Zamek Wojewody",
	"Ognista Brama", "Żelazny Bastion", "Twierdza Hetmańska", "Gwiaździsta Twierdza", "Twierdza Koronna",
	# epoka V
	"Ziemny Szaniec", "Reduta Graniczna", "Fort na Mokradłach", "Szaniec Hajducki", "Gwiaździsty Fort",
	"Twierdza Bastionowa", "Fort Muszkieterów", "Reduta Wschodnia", "Cytadela nad Rzeką", "Fort Saperów",
	"Twierdza Gwardii", "Kurtynowa Warownia", "Fort Strzelców", "Cytadela Hetmańska", "Reduta Królewska",
	"Twierdza Prochowa", "Fort Pięciu Bastionów", "Cytadela Graniczna", "Twierdza Marszałkowska", "Cytadela Koronna",
	# epoka VI
	"Zielony Stok", "Luneta Północna", "Bateria nad Groblą", "Fort Woltyżerów", "Kamienna Kazamata",
	"Luneta Leśna", "Fort Fizylierów", "Bateria Haubic", "Cztery Reduty", "Fort Grenadierów",
	"Wapienna Twierdza", "Luneta Ułańska", "Bateria Wschodnia", "Fort Kirasjerów", "Twierdza Dwunastu Dział",
	"Granatowy Sztandar", "Pierścień Fortów", "Cytadela Sztabowa", "Twierdza Cesarska", "Wielka Cytadela",
]

const K := BuildingTypes.Kind
const U := UnitTypes.Unit


## Seed zamku `i`: ten sam dla każdego gracza.
static func seed_of(i: int) -> int:
	return PixelCanvas.hash2(i, 26, 0xb07c) & 0x7fffffff


## Epoka zamku `i` (0 = I).
static func age_of(i: int) -> int:
	return clampi(i, 0, COUNT - 1) / COUNT_PER_AGE


## Ranga zamku w jego epoce (0–19): trudność w epoce.
static func rank_of(i: int) -> int:
	return clampi(i, 0, COUNT - 1) % COUNT_PER_AGE


## Pierwszy zamek epoki `age`.
static func first_of_age(age: int) -> int:
	return clampi(age, 0, AGES - 1) * COUNT_PER_AGE


## „5. Lisi Jar”: ranga w epoce i nazwa.
static func title(i: int) -> String:
	return "%d. %s" % [rank_of(i) + 1, Lang.t(NAMES[clampi(i, 0, COUNT - 1)])]


static func age_name(age: int) -> String:
	return ROMAN[clampi(age, 0, ROMAN.size() - 1)]


## Siła konstrukcji zamku `i` (0–19): poziom budynków, wieże, wały i budynki rekrutacji. W epoce I
## to ranga, w epoce II od połowy krzywej: 11 + ranga/2, najwyżej 19. W epokach III–VI zawsze 19 (#433, #608, #966, #1092).
static func structure_of(i: int) -> int:
	match age_of(i):
		0:
			return rank_of(i)
		1:
			return mini(AGE_II_STRUCTURE_FROM + rank_of(i) / 2, MAX_STRUCTURE)
	return MAX_STRUCTURE


## Poziom budynków zamku `i` (narastająco): w epokach I–II z siły konstrukcji (`level_of`, 1–5),
## w epoce III 11 + ranga/4, czyli 11–15 (kamień, ADR 0026), w epoce IV 16 + ranga/4, czyli 16–20 (#608), w epoce V
## 21 + ranga/4, czyli 21–25 (#966), w epoce VI 26 + ranga/4, czyli 26–30 (#1092).
static func building_level(i: int) -> int:
	if age_of(i) < 2:
		return level_of(structure_of(i))
	return Ages.total_level(age_of(i), 1 + rank_of(i) / 4)


## Czy zamek `i` ma Fosę wodną przed bramą (epoka III od rangi WATER_MOAT_FROM_RANK, epoki IV–VI każdy zamek).
static func has_water_moat(i: int) -> bool:
	return age_of(i) >= 3 or (age_of(i) == 2 and rank_of(i) >= WATER_MOAT_FROM_RANK)


## Bastiony na wewnętrznym pierścieniu zamku `i` (#966): tyle, ile limit gracza przy poziomie zamku
## (BuildConfig.count_limit: 2 na V.1, 6 od V.5), przed epoką V żadnego. Układ: BotCastle.generate.
static func bastions_of(i: int) -> int:
	return maxi(0, BuildConfig.count_limit(K.BASTION, building_level(i)))


## Czy zamek `i` ma Drogę krytą przed fosą (#1306): epoka V od rangi COVERED_WAY_FROM_RANK, epoka VI każdy zamek.
static func has_covered_way(i: int) -> bool:
	return has_age_six_works(i) or (age_of(i) == 4 and rank_of(i) >= COVERED_WAY_FROM_RANK)


## Czy zamek `i` ma Rawelin (#1306): epoka V od rangi RAVELIN_FROM_RANK, epoka VI każdy zamek.
static func has_ravelin(i: int) -> bool:
	return has_age_six_works(i) or (age_of(i) == 4 and rank_of(i) >= RAVELIN_FROM_RANK)


## Czy zamek `i` ma dzieła epoki VI (#1092): Stok, Kazamaty, Forty zewnętrzne i Reduty.
static func has_age_six_works(i: int) -> bool:
	return age_of(i) >= 5


## Badania załogi zamku `i`, które działają w bitwie (BotBattle.create); przed epoką VI żadne.
static func defender_techs(i: int) -> Array[String]:
	var out: Array[String] = []
	if has_age_six_works(i):
		out.assign(AGE_VI_TECHS)
	return out


## Umocnienie wewnętrznego pierścienia przy sile `s`: 1, 3, 5, 7 i 9 to grody na wale ziemnym, reszta
## ma palisadę (od siły 10 z zewnętrznym wałem). Siła 0 zostaje najłatwiejsza. TYMCZASOWE.
static func inner_wall_of(s: int) -> int:
	return K.RAMPART if s < OUTER_WALL_FROM and s % 2 == 1 else K.PALISADE


## Poziom budynków przy sile `s`: 1 dla sił 0–3, potem co 4 o jeden wyżej, do 5.
static func level_of(s: int) -> int:
	return clampi(1 + s / 4, 1, BuildingTypes.MAX_LEVEL)


## Wieże poza palisadą przy sile `s`: od siły 2, najwyżej 4.
static func towers_of(s: int) -> int:
	return mini(4, (s + 1) / 3)


## Budynki rekrutacji przy sile `s` (#26): Koszary, Strzelnica, Dom drużyny, Stajnia.
static func recruit_buildings(s: int) -> Array[int]:
	var out: Array[int] = []
	if s >= 3:
		out.append(K.BARRACKS)
	if s >= 6:
		out.append(K.ARCHERY_RANGE)
	if s >= 9:
		out.append(K.WARBAND_HOUSE)
	if s >= 12:
		out.append(K.STABLE)
	return out


## Załoga zamku `i`: oddziały [rodzaj, liczba] jak w Battle.create_squads. Zamek 1 to 4 Chłopów,
## kolejne w epoce I dokładają klasy (lekka, strzelecka, ciężka, szybka, specjalna). Epoka II ma tło
## z piechoty epoki I (garnizon rangi AGE_II_BASE_RANK) i z rangą dokłada jednostki epoki II. Epoka III
## ma tło z garnizonu epoki II rangi AGE_III_BASE_RANK i dokłada jednostki epoki III (#433). Epoka IV ma tło
## z garnizonu epoki III rangi AGE_IV_BASE_RANK i dokłada Draba, Hakownika i Pikiniera (#608). Epoka V ma tło
## z garnizonu epoki IV rangi AGE_V_BASE_RANK i dokłada Hajduka, Muszkietera, Gwardzistę i Strzelca wyborowego (#966). Epoka VI ma tło
## z garnizonu epoki V rangi AGE_VI_BASE_RANK i dokłada Woltyżera, Fizyliera, Grenadiera i Kirasjera (#1092).
static func defenders(i: int) -> Array:
	match age_of(i):
		0:
			return _age_one_defenders(rank_of(i))
		1:
			return _age_two_defenders(rank_of(i))
		2:
			return _age_three_defenders(rank_of(i))
		3:
			return _age_four_defenders(rank_of(i))
		4:
			return _age_five_defenders(rank_of(i))
	var out := _age_five_defenders(AGE_VI_BASE_RANK)
	_add_rows(out, rank_of(i), [
		[U.VOLTIGEUR, 0, 4, 14], [U.FUSILIER, 3, 1, 14], [U.GRENADIER, 6, -3, 14], [U.CUIRASSIER, 10, -8, 11],
	])
	return out


## Załoga epoki V przy randze `r`: tło z epoki IV i jednostki epoki V.
static func _age_five_defenders(r: int) -> Array:
	var out := _age_four_defenders(AGE_V_BASE_RANK)
	_add_rows(out, r, [
		[U.HAJDUK, 0, 4, 14], [U.MUSKETEER, 3, 1, 14], [U.GUARDSMAN, 6, -3, 14], [U.SHARPSHOOTER, 10, -8, 11],
	])
	return out


## Załoga epoki IV przy randze `r`: tło z epoki III i jednostki epoki IV.
static func _age_four_defenders(r: int) -> Array:
	var out := _age_three_defenders(AGE_IV_BASE_RANK)
	# Pikinier do 16 (nie 14), żeby załoga rosła też na rangach 18–19: epoka IV ma tylko trzy jednostki obrony
	_add_rows(out, r, [
		[U.MERCENARY, 0, 4, 14], [U.ARQUEBUSIER, 3, 1, 14], [U.PIKEMAN, 6, -3, 16],
	])
	return out


## Załoga epoki III przy randze `r`: tło z epoki II i jednostki epoki III.
static func _age_three_defenders(r: int) -> Array:
	var out := _age_two_defenders(AGE_III_BASE_RANK)
	_add_rows(out, r, [
		[U.BUCKLER_SWORDSMAN, 0, 4, 14], [U.CROSSBOWMAN, 3, 1, 14], [U.HALBERDIER, 6, -3, 14],
		[U.PAVISIER, 10, -8, 11],
	])
	return out


## Załoga epoki II przy randze `r`: tło z epoki I i jednostki epoki II.
static func _age_two_defenders(r: int) -> Array:
	var out := _age_one_defenders(AGE_II_BASE_RANK)
	_add_rows(out, r, [
		[U.SPEARMAN, 0, 4, 14], [U.GAMBESON_WARRIOR, 3, 1, 14], [U.REFLEX_ARCHER, 6, -3, 14],
		[U.LANCER, 10, -8, 11],
	])
	return out


## Dokłada do `out` oddziały z wierszy [jednostka, od rangi, przesunięcie, najwięcej] przy randze `r`:
## liczba = min(r + przesunięcie, najwięcej).
static func _add_rows(out: Array, r: int, rows: Array) -> void:
	for row: Array in rows:
		if r >= int(row[1]):
			out.append([int(row[0]), mini(r + int(row[2]), int(row[3]))])


## Załoga epoki I przy randze `r` (zamki 1–15 jak przed #230; od rangi 15 rosną Tarczownicy i Jeźdźcy).
static func _age_one_defenders(r: int) -> Array:
	var out: Array = [[U.PEASANT, mini(4 + r, 12)]]
	_add_rows(out, r, [
		[U.AXE_WARRIOR, 1, 2, 12], [U.ARCHER, 2, 1, 12], [U.JAVELINEER, 4, -2, 10],
		[U.SHIELDBEARER, 7, -5, 14], [U.RIDER, 10, -8, 11], [U.FIRE_RAISER, 13, -11, 3],
	])
	return out


## Liczba obrońców zamku `i`.
static func defender_count(i: int) -> int:
	var n := 0
	for d: Array in defenders(i):
		n += int(d[1])
	return n


static func generate(i: int) -> BotCastle:
	var bot := BotCastle.generate(seed_of(i), structure_of(i), building_level(i), has_water_moat(i), bastions_of(i),
			has_covered_way(i), has_ravelin(i), has_age_six_works(i))
	bot.index = i
	bot.techs = defender_techs(i)
	bot.defenders = defenders(i)
	bot.man_covered_way(U.MUSKETEER)
	return bot


## Najwyższy dostępny zamek, gdy gracz zdobył `beaten` zamków po kolei.
static func last_unlocked(beaten: int) -> int:
	return clampi(beaten, 0, COUNT - 1)


static func is_unlocked(i: int, beaten: int) -> bool:
	return i >= 0 and i <= last_unlocked(beaten)


## Najwyższy zamek, który gracz w epoce `player_age` widzi i może wybrać (#562, ADR 0052): odblokowany
## i nie z wyższej epoki niż gracza.
static func last_visible(beaten: int, player_age: int) -> int:
	return mini(last_unlocked(beaten), first_of_age(player_age) + COUNT_PER_AGE - 1)


## Czy kampania czeka na przejście do następnej epoki: następny cel jest z epoki wyższej niż gracza.
static func waits_for_age(beaten: int, player_age: int) -> bool:
	return beaten >= 0 and beaten < COUNT and age_of(beaten) > player_age


## Komunikat, gdy kampania czeka na epokę, np. „Kolejne zamki od epoki II”; inaczej pusty.
static func wait_text(beaten: int, player_age: int) -> String:
	if not waits_for_age(beaten, player_age):
		return ""
	return Lang.t("Kolejne zamki od epoki %s") % age_name(age_of(beaten))


static func is_beaten(i: int, beaten: int) -> bool:
	return i < beaten


## Cel Wyprawy przy postępie `beaten`: `target`, gdy jest odblokowany, inaczej najwyższy odblokowany
## zamek (np. po wyrównaniu licznika z serwerem, #386).
static func unlocked_target(target: int, beaten: int) -> int:
	return target if is_unlocked(target, beaten) else last_unlocked(beaten)


## Krótki opis załogi, np. „5 Chłop, 2 Topornik, 1 Łucznik”, od najliczniejszych.
static func defenders_text(i: int) -> String:
	var parts: Array[String] = []
	for d: Array in defenders(i):
		parts.append("%d %s" % [int(d[1]), Lang.short(UnitTypes.SHORT_NAMES[int(d[0])])])
	return ", ".join(parts)
