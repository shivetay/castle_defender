class_name Palette
extends RefCounted
## Paleta epoki I (Gród): 16 kolorów, brązy i zieleń. Cała grafika gry korzysta wyłącznie z palet.
## Rampy (GRASS, WOOD, EARTH...) to nazwane widoki na AGE_I, więc ziemia i drewno dzielą ciemne
## brązy. Kolory UI (napisy, ramka budowy) są osobno w UI i nie liczą się do palety epoki.

const AGE_I: Array[Color] = [
	Color("3b5d2a"), Color("4a7034"), Color("5a8540"), Color("6b9a4c"),  # 0–3 trawa
	Color("3d2a1a"), Color("5c3f25"), Color("7a5634"), Color("a07444"),  # 4–7 drewno i ziemia
	Color("8c6c3c"),  # 8 jasna ziemia i ciemna strzecha
	Color("b08f45"), Color("d1b25e"),  # 9–10 strzecha
	Color("2b4a5e"), Color("365e74"), Color("4d7d8f"),  # 11–13 woda
	Color("1e1a14"),  # 14 cień
	Color("c8432b"),  # 15 akcent (flagi, sztandary)
]

const GRASS: Array[Color] = [AGE_I[0], AGE_I[1], AGE_I[2], AGE_I[3]]
const WOOD: Array[Color] = [AGE_I[4], AGE_I[5], AGE_I[6], AGE_I[7]]
const EARTH: Array[Color] = [AGE_I[4], AGE_I[5], AGE_I[6], AGE_I[8]]
const THATCH: Array[Color] = [AGE_I[8], AGE_I[9], AGE_I[10]]
const WATER: Array[Color] = [AGE_I[11], AGE_I[12], AGE_I[13]]
const SHADOW: Color = AGE_I[14]
const ACCENT: Color = AGE_I[15]

## Paleta epoki II (Zamek drewniano-ziemny, #34): 16 kolorów. Trawa, drewno, ziemia i cień są
## wspólne z epoką I (zamek się nie zmienia, tylko rośnie), strzechę zastępuje gont, dochodzi kamień
## podmurówki, a sztandar pana na kopcu jest błękitny. Woda zostaje z AGE_I (teren się nie zmienia).
const AGE_II: Array[Color] = [
	AGE_I[0], AGE_I[1], AGE_I[2], AGE_I[3],  # 0–3 trawa
	AGE_I[4], AGE_I[5], AGE_I[6], AGE_I[7],  # 4–7 drewno i ziemia
	AGE_I[8],  # 8 jasna ziemia
	Color("5b4a3c"), Color("75614d"), Color("917b62"),  # 9–11 gont
	Color("6f6c66"), Color("9a958a"), Color("c2bcae"),  # 12–14 kamień i wapno
	Color("2f5f8f"),  # 15 sztandar epoki II
]
const SHINGLE: Array[Color] = [AGE_II[9], AGE_II[10], AGE_II[11]]
const STONE: Array[Color] = [AGE_II[12], AGE_II[13], AGE_II[14]]
const AGE_II_ACCENT: Color = AGE_II[15]

## Paleta epoki III (zamek murowany, #104, ADR 0022): 16 kolorów. Trawa, ciemne brązy drewna i ziemi
## oraz cień są wspólne z epokami I–II (teren się nie zmienia), dochodzi rampa wapienia (mury), ciemnoczerwona
## dachówka i ciemna czerwień proporców. Jasne drewno i jasna ziemia zostają w AGE_I.
const AGE_III: Array[Color] = [
	AGE_I[0], AGE_I[1], AGE_I[2], AGE_I[3],  # 0–3 trawa
	AGE_I[4], AGE_I[5], AGE_I[6],  # 4–6 drewno i ziemia (ciemne odcienie)
	AGE_I[14],  # 7 cień
	Color("8a857a"), Color("aaa496"), Color("c9c2b2"), Color("e3dccb"),  # 8–11 wapień
	Color("4e2420"), Color("6c3029"), Color("8a4231"),  # 12–14 dachówka
	Color("a3162e"),  # 15 proporce epoki III
]
const LIMESTONE: Array[Color] = [AGE_III[8], AGE_III[9], AGE_III[10], AGE_III[11]]
const ROOF_TILE_RED: Array[Color] = [AGE_III[12], AGE_III[13], AGE_III[14]]
const AGE_III_ACCENT: Color = AGE_III[15]
## Paleta epoki IV (zamek późnogotycki, #607, ADR 0060): 16 kolorów. Trawa, ciemne brązy drewna i ziemi
## oraz cień są wspólne z epokami I–III (teren się nie zmienia), dochodzi chłodny szary kamień (niższe,
## grubsze mury), łupkowe dachy i ceglana czerwień proporców.
const AGE_IV: Array[Color] = [
	AGE_I[0], AGE_I[1], AGE_I[2], AGE_I[3],  # 0–3 trawa
	AGE_I[4], AGE_I[5], AGE_I[6],  # 4–6 drewno i ziemia (ciemne odcienie)
	AGE_I[14],  # 7 cień
	Color("626a72"), Color("80888f"), Color("a0a6ab"), Color("c3c7c9"),  # 8–11 szary kamień
	Color("2c3340"), Color("3f4857"), Color("56606f"),  # 12–14 łupek
	Color("b5402a"),  # 15 proporce epoki IV (cegła)
]
const GREY_STONE: Array[Color] = [AGE_IV[8], AGE_IV[9], AGE_IV[10], AGE_IV[11]]
const SLATE: Array[Color] = [AGE_IV[12], AGE_IV[13], AGE_IV[14]]
const AGE_IV_ACCENT: Color = AGE_IV[15]
## Paleta epoki V (twierdza bastionowa, #956, ADR 0126): 16 kolorów. Trawa, ciemne brązy drewna i ziemi oraz cień
## są wspólne z epokami I–IV (teren się nie zmienia), dochodzi darń na okładzinach wałów, ceglana czerwień kurtyn,
## jasny piaskowiec narożników bastionów i fiolet proporców.
const AGE_V: Array[Color] = [
	AGE_I[0], AGE_I[1], AGE_I[2], AGE_I[3],  # 0–3 trawa
	AGE_I[4], AGE_I[5], AGE_I[6],  # 4–6 drewno i ziemia (ciemne odcienie)
	AGE_I[14],  # 7 cień
	Color("4d5f2e"), Color("62763a"),  # 8–9 darń
	Color("6a2c22"), Color("8b3b2b"), Color("a8503a"),  # 10–12 cegła kurtyn
	Color("c9a874"), Color("e2cc9c"),  # 13–14 piaskowiec
	Color("5b3a8c"),  # 15 proporce epoki V
]
const TURF: Array[Color] = [AGE_V[8], AGE_V[9]]
const BRICK_RED: Array[Color] = [AGE_V[10], AGE_V[11], AGE_V[12]]
const SANDSTONE: Array[Color] = [AGE_V[13], AGE_V[14]]
const AGE_V_ACCENT: Color = AGE_V[15]
## Paleta epoki VI (system fortów XVIII wieku, #1084, ADR 0182): 16 kolorów. Trawa, ciemne brązy drewna i ziemi oraz
## cień są wspólne z epokami I–V, cegła i piaskowiec zostają z epoki V. Dochodzi świeższa darń, ciepły wapień narożników
## i gzymsów, łupek z granatowym odcieniem i granat proporców.
const AGE_VI: Array[Color] = [
	AGE_I[0], AGE_I[1], AGE_I[2], AGE_I[3],  # 0–3 trawa
	AGE_I[4], AGE_I[5], AGE_I[6],  # 4–6 drewno i ziemia (ciemne odcienie)
	AGE_I[14],  # 7 cień
	Color("587038"), Color("708a48"),  # 8–9 darń
	Color("b3a88f"), Color("ddd3ba"),  # 10–11 ciepły wapień
	Color("2a303c"),  # 12 łupek
	AGE_V[11],  # 13 cegła
	AGE_V[13],  # 14 piaskowiec
	Color("1f2f5c"),  # 15 proporce epoki VI
]
const WARM_LIMESTONE: Array[Color] = [AGE_VI[10], AGE_VI[11]]
const SLATE_NAVY: Color = AGE_VI[12]
const AGE_VI_ACCENT: Color = AGE_VI[15]
## Kolor proporców każdej epoki (indeks = epoka) w UI (ramki, tarcze, wynik bitwy). Proporce na budynkach i ich
## łopotanie biorą kolory z BUILDING_FLAGS (#667, ADR 0071).
const FLAG_ACCENTS: Array[Color] = [ACCENT, AGE_II_ACCENT, AGE_III_ACCENT, AGE_IV_ACCENT, AGE_V_ACCENT, AGE_VI_ACCENT]

## Budynki epok II–VI w rzucie z góry (#667, ADR 0071): mroczniejsze rampy materiałów epok tylko dla budynków, w duchu
## Palette.BUILDING. AGE_II, AGE_III i AGE_IV zostają bez zmian, bo biorą z nich ramki HUD-u (ADR 0065). Epoka II
## ma ciemniejszy, ciepły gont i kamień podmurówki, epoka III lekko szary wapień bez bieli (nadal najjaśniejszy
## kamień epok) pod przygaszoną ciemną dachówką, a epoka IV chłodny ciemny kamień pod łupkiem. Rampy mają po 4 tony
## (ciemny → jasny). Proporce epoki III są przygaszone, ale jaśniejsze od dachówki, więc czytelne na dachu. Epoka V
## (#956, ADR 0126) ma piaskowiec narożników, ceglaną czerwień kurtyn i darń okładzin, a dach z łupku epoki IV. Epoka VI
## (#1084, ADR 0182) ma ciepły wapień i świeższą darń, a cegłę i łupek dziedziczy.
const BUILDING_AGES: Array[Color] = [
	Color("3d3029"), Color("54412f"), Color("6b5540"), Color("84704f"),  # 0–3 gont epoki II
	Color("4a4743"), Color("625e58"), Color("7b766d"), Color("968f83"),  # 4–7 kamień podmurówki epoki II
	Color("6e6a63"), Color("8a857b"), Color("a59f92"), Color("bdb6a6"),  # 8–11 wapień epoki III
	Color("3b2124"), Color("53302d"), Color("6b3f37"), Color("824f42"),  # 12–15 ciemna dachówka epoki III
	Color("9a2c36"),  # 16 przygaszony proporzec epoki III
	Color("434850"), Color("595f68"), Color("70767e"), Color("8a9096"),  # 17–20 chłodny kamień epoki IV
	Color("232831"), Color("323945"), Color("434b59"), Color("58616f"),  # 21–24 łupek epoki IV
	Color("6e3530"), Color("8a453a"),  # 25–26 markiza w przygaszonej czerwieni (Targ)
	Color("8a6a35"), Color("a8854a"),  # 27–28 markiza w ochrze
	Color("3e4f5c"), Color("566a78"),  # 29–30 markiza w szarym błękicie
	Color("7f6a4c"), Color("9a8360"), Color("b59c74"), Color("cdb58a"),  # 31–34 piaskowiec epoki V
	Color("4a2420"), Color("62302a"), Color("7a3e33"), Color("924e3f"),  # 35–38 cegła kurtyn epoki V
	Color("3f4a2a"), Color("525f34"), Color("66743f"),  # 39–41 darń epoki V
	Color("6f6655"), Color("8f846e"), Color("b0a48b"), Color("cfc4aa"),  # 42–45 ciepły wapień epoki VI
	Color("47592e"), Color("5c7039"), Color("728747"),  # 46–48 darń epoki VI
	Color("4661b4"),  # 49 jaśniejszy granat proporców epoki VI (czytelny na łupku)
]
const ROOF_GONT: Array[Color] = [BUILDING_AGES[0], BUILDING_AGES[1], BUILDING_AGES[2], BUILDING_AGES[3]]
const STONE_DARK: Array[Color] = [BUILDING_AGES[4], BUILDING_AGES[5], BUILDING_AGES[6], BUILDING_AGES[7]]
const LIMESTONE_DARK: Array[Color] = [BUILDING_AGES[8], BUILDING_AGES[9], BUILDING_AGES[10], BUILDING_AGES[11]]
const ROOF_TILE_DARK: Array[Color] = [BUILDING_AGES[12], BUILDING_AGES[13], BUILDING_AGES[14], BUILDING_AGES[15]]
const STONE_COLD: Array[Color] = [BUILDING_AGES[17], BUILDING_AGES[18], BUILDING_AGES[19], BUILDING_AGES[20]]
const ROOF_SLATE: Array[Color] = [BUILDING_AGES[21], BUILDING_AGES[22], BUILDING_AGES[23], BUILDING_AGES[24]]
## Budowle epoki V (#956, ADR 0126): piaskowiec narożników, cegła kurtyn i darń okładzin, rampy ciemny → jasny.
const SANDSTONE_DARK: Array[Color] = [BUILDING_AGES[31], BUILDING_AGES[32], BUILDING_AGES[33], BUILDING_AGES[34]]
const BRICK_CURTAIN: Array[Color] = [BUILDING_AGES[35], BUILDING_AGES[36], BUILDING_AGES[37], BUILDING_AGES[38]]
const TURF_DARK: Array[Color] = [BUILDING_AGES[39], BUILDING_AGES[40], BUILDING_AGES[41]]
## Budowle epoki VI (#1084, ADR 0182): ciepły wapień i darń, rampy ciemny → jasny.
const WARM_LIMESTONE_DARK: Array[Color] = [BUILDING_AGES[42], BUILDING_AGES[43], BUILDING_AGES[44], BUILDING_AGES[45]]
const TURF_FRESH: Array[Color] = [BUILDING_AGES[46], BUILDING_AGES[47], BUILDING_AGES[48]]
## Cegła epoki IV (#613, ceglany pas na koronie Muru obniżonego): przygaszona czerwień budynków i proporzec epoki IV.
const BRICK: Array[Color] = [BUILDING_AGES[25], BUILDING_AGES[26], AGE_IV_ACCENT]
## Markizy straganów Targu: pary (cień, wierzch) w czerwieni, ochrze i szarym błękicie.
const AWNING: Array[Color] = [BUILDING_AGES[25], BUILDING_AGES[26], BUILDING_AGES[27], BUILDING_AGES[28],
		BUILDING_AGES[29], BUILDING_AGES[30]]
## Proporce na budynkach (indeks = epoka): jak FLAG_ACCENTS, ale epoka III ma przygaszony proporzec, a VI jaśniejszy. FLAG_ACCENTS
## zostaje dla UI (ramki, tarcze rankingu, wynik bitwy).
const BUILDING_FLAGS: Array[Color] = [ACCENT, AGE_II_ACCENT, BUILDING_AGES[16], AGE_IV_ACCENT, AGE_V_ACCENT,
		BUILDING_AGES[49]]

## Ekran tytułowy: oblężenie grodu burzową nocą. Granatowe niebo z łuną pożarów nad horyzontem,
## ciężkie chmury (i ich wersja w świetle błyskawicy), sylwetki gór, nocny kamień zamku w świetle
## ognia, ciemna dachówka, ogień od żaru do białego środka, ciemna zieleń lasu i dym.
const TITLE: Array[Color] = [
	Color("0b0a18"), Color("151329"), Color("211c3a"), Color("352649"), Color("4f2c4a"),  # 0–4 niebo, na dole łuna
	Color("1d1a30"), Color("2c2846"), Color("433d63"),  # 5–7 chmury (spód, środek, brzeg)
	Color("6f6f9e"), Color("a9b4e0"),  # 8–9 chmury w świetle błyskawicy
	Color("8ec4f2"), Color("eef6ff"),  # 10–11 błyskawica (poświata, rdzeń)
	Color("100e1e"), Color("0a0914"),  # 12–13 dalekie i bliskie sylwetki gór
	Color("26242f"), Color("3b3846"), Color("565265"),  # 14–16 kamień nocą (cień, środek, światło)
	Color("7a5a52"), Color("a8765a"),  # 17–18 kamień w świetle ognia
	Color("3e1620"), Color("662433"),  # 19–20 dachówka nocą
	Color("5e1408"), Color("b8341a"), Color("ee7422"), Color("fcc24a"), Color("fff2b8"),  # 21–25 ogień
	Color("0d1614"), Color("16241f"), Color("223529"),  # 26–28 las nocą
	Color("2a2236"),  # 29 dym
]
const TITLE_SKY: Array[Color] = [TITLE[0], TITLE[1], TITLE[2], TITLE[3], TITLE[4]]
const TITLE_CLOUD: Array[Color] = [TITLE[5], TITLE[6], TITLE[7]]
const TITLE_CLOUD_LIT: Array[Color] = [TITLE[6], TITLE[8], TITLE[9]]
const TITLE_BOLT: Array[Color] = [TITLE[10], TITLE[11]]
const TITLE_RIDGE: Array[Color] = [TITLE[12], TITLE[13]]
const TITLE_STONE: Array[Color] = [TITLE[14], TITLE[15], TITLE[16], TITLE[17], TITLE[18]]
const ROOF_TILE: Array[Color] = [TITLE[19], TITLE[20]]
## Płomień od żaru (0) do białego środka (4): koksowniki, pochodnie, pożary i pociski.
const FIRE: Array[Color] = [TITLE[21], TITLE[22], TITLE[23], TITLE[24], TITLE[25]]
const TITLE_FOREST: Array[Color] = [TITLE[26], TITLE[27], TITLE[28]]
const TITLE_SMOKE: Color = TITLE[29]

## Motyw zimy i świąt (#729, ADR 0143): śnieg nocą od cienia do bieli, zimowe niebo od granatu do mroźnej poświaty,
## księżyc, świąteczna czerwień (kubrak Mikołaja, bombki), złoto (gwiazda, płozy, iskry), zieleń choinki i niebieskie
## lampki.
const WINTER: Array[Color] = [
	Color("4e5a78"), Color("7c89a8"), Color("b4c1d8"), Color("e8eef8"),  # 0–3 śnieg (cień, środek, światło, biel)
	Color("070b1c"), Color("0e1834"), Color("18284e"), Color("263d68"),  # 4–7 zimowe niebo od góry do horyzontu
	Color("d8d8bc"), Color("f4f1d8"),  # 8–9 księżyc (cień, tarcza)
	Color("6a161c"), Color("ad2a2a"), Color("e2543e"),  # 10–12 świąteczna czerwień
	Color("c8962e"), Color("f4d260"),  # 13–14 złoto
	Color("0f2a1c"), Color("1a4329"), Color("2b6338"),  # 15–17 zieleń choinki
	Color("6ec6f2"),  # 18 niebieska lampka
]
const SNOW: Array[Color] = [WINTER[0], WINTER[1], WINTER[2], WINTER[3]]
const WINTER_SKY: Array[Color] = [WINTER[4], WINTER[5], WINTER[6], WINTER[7]]
const MOON: Array[Color] = [WINTER[8], WINTER[9]]
const FESTIVE_RED: Array[Color] = [WINTER[10], WINTER[11], WINTER[12]]
const GOLD: Array[Color] = [WINTER[13], WINTER[14]]
const FIR: Array[Color] = [WINTER[15], WINTER[16], WINTER[17]]
## Lampki na choince i girlandzie: czerwona, złota, niebieska, biała.
const FAIRY_LIGHTS: Array[Color] = [WINTER[12], WINTER[14], WINTER[18], WINTER[3]]

## Zimowe podłoże zamku (#729, ADR 0143): śnieg zamiast trawy (7 tonów, indeksy jak TERRAIN_GRASS), ubity śnieg
## z błotem na ścieżkach i żwirze (indeksy jak TERRAIN_PATH) i lód zamiast wody (indeksy jak TERRAIN_WATER).
## Tylko dla TerrainRenderer.winterize; śnieg jest szarobłękitny, żeby budynki odcinały się od podłoża.
const WINTER_TERRAIN: Array[Color] = [
	Color("56617c"), Color("67738e"), Color("7a86a0"), Color("8d99b2"), Color("a1acc3"), Color("b6c0d4"),
	Color("ccd4e3"),  # 0–6 śnieg od cienia stoku do iskrzenia
	Color("3b3634"), Color("524a45"), Color("6b6560"), Color("85817d"),  # 7–10 ubity śnieg z błotem
	Color("2f4658"), Color("3f5b70"), Color("557489"), Color("7393a7"), Color("a9c4d4"),  # 11–15 lód
]
const SNOW_GROUND: Array[Color] = [WINTER_TERRAIN[0], WINTER_TERRAIN[1], WINTER_TERRAIN[2], WINTER_TERRAIN[3],
		WINTER_TERRAIN[4], WINTER_TERRAIN[5], WINTER_TERRAIN[6]]
const TRODDEN_SNOW: Array[Color] = [WINTER_TERRAIN[7], WINTER_TERRAIN[8], WINTER_TERRAIN[9], WINTER_TERRAIN[10]]
const ICE: Array[Color] = [WINTER_TERRAIN[11], WINTER_TERRAIN[12], WINTER_TERRAIN[13], WINTER_TERRAIN[14],
		WINTER_TERRAIN[15]]

## Budynki epoki I w rzucie z góry (#667, ADR 0067): mroczniejsze, mniej nasycone rampy tylko dla budynków.
## Teren (GRASS, EARTH, WATER) i ramki HUD-u (WOOD, THATCH, ADR 0065) zostają przy AGE_I. Obrys jest chłodny,
## prawie czarny, a okna świecą kolorami ognia z ekranu tytułowego (FIRE) w wersji dziennej.
const BUILDING: Array[Color] = [
	Color("1b1620"),  # 0 obrys
	Color("2e2226"), Color("44302b"), Color("5e4334"), Color("7b5b42"),  # 1–4 ciemne drewno (deski wojska)
	Color("524330"), Color("6e5838"), Color("8c7346"), Color("a68d58"),  # 5–8 strzecha
	Color("342e37"), Color("4a4049"), Color("5e5257"), Color("766767"),  # 9–12 ciemny gont (wytwórcy), rozjaśniony pod noc
	Color("5f5650"), Color("7f746a"), Color("a0927f"), Color("c2b39a"),  # 13–16 jasny gont Dworu
	Color("6a6252"), Color("8a806c"),  # 17–18 tynk
	Color("3f3227"), Color("54432f"), Color("6a563c"),  # 19–21 ubita ziemia podwórza
	Color("3b3a45"), Color("57565f"), Color("75737a"), Color("94909a"),  # 22–25 kamień (kominy, palenisko)
	Color("a8765a"), Color("7a5a52"),  # 26–27 skóra (jasna, ciemna)
	FIRE[1], FIRE[2], FIRE[3],  # 28–30 żar i światło okien
]
const BUILDING_OUTLINE: Color = BUILDING[0]
const TIMBER: Array[Color] = [BUILDING[1], BUILDING[2], BUILDING[3], BUILDING[4]]
const ROOF_THATCH: Array[Color] = [BUILDING[5], BUILDING[6], BUILDING[7], BUILDING[8]]
const ROOF_SHINGLE: Array[Color] = [BUILDING[9], BUILDING[10], BUILDING[11], BUILDING[12]]
const ROOF_MANOR: Array[Color] = [BUILDING[13], BUILDING[14], BUILDING[15], BUILDING[16]]
const PLASTER: Array[Color] = [BUILDING[17], BUILDING[18]]
const YARD: Array[Color] = [BUILDING[19], BUILDING[20], BUILDING[21]]
const MASONRY: Array[Color] = [BUILDING[22], BUILDING[23], BUILDING[24], BUILDING[25]]
const HIDE: Array[Color] = [BUILDING[27], BUILDING[26]]
## Okno od dołu (ciemniejszy żar) do góry (jasne światło); [0] to żar paleniska.
const WINDOW_GLOW: Array[Color] = [BUILDING[28], BUILDING[29], BUILDING[30]]

## Podłoże zamku (#667, ADR 0068): ciemniejsza, oliwkowa i chłodniejsza trawa, ciemna ziemia ścieżek
## i chłodna woda. Tylko dla TerrainRenderer i animacji wody; GRASS, EARTH i WATER zostają przy AGE_I,
## bo korzystają z nich ikony, budynki i panele. Kamyki i kamienny most (epoki III–IV) biorą kamień z MASONRY,
## drewniany most drewno z TIMBER.
const TERRAIN: Array[Color] = [
	Color("243020"), Color("2d3a24"), Color("35452a"), Color("3e5030"), Color("485b37"),
	Color("53683f"), Color("62764a"),  # 0–6 trawa od cienia do źdźbła
	Color("2b2119"), Color("3a2d20"), Color("4a3a29"), Color("5b4832"),  # 7–10 ubita ziemia ścieżki
	Color("141f29"), Color("1a2a36"), Color("233846"), Color("2f4a58"), Color("56747c"),  # 11–15 woda
	Color("8c7346"), Color("7a4038"),  # 16–17 stonowane kwiatki
	Color("4a4236"), Color("5a5143"), Color("6b6252"), Color("3a3329"),  # 18–21 żwir drogi epoki II, koleina
	Color("44434d"), Color("54535c"), Color("66646d"), Color("7a7880"),  # 22–25 bruk z kamienia polnego (epoka III)
	Color("4c4f55"), Color("5a5d63"), Color("6c7076"), Color("7e8288"),  # 26–29 kamienne płyty (epoka IV)
]
## Trawa wysokości h: baza [1 + h], ciemny ton [h], jasny [2 + h]; [0] to cień stoku.
const TERRAIN_GRASS: Array[Color] = [TERRAIN[0], TERRAIN[1], TERRAIN[2], TERRAIN[3], TERRAIN[4], TERRAIN[5],
		TERRAIN[6]]
const TERRAIN_PATH: Array[Color] = [TERRAIN[7], TERRAIN[8], TERRAIN[9], TERRAIN[10]]
## Woda od głębi (0) przez pas przy brzegu (2) do refleksu (4).
const TERRAIN_WATER: Array[Color] = [TERRAIN[11], TERRAIN[12], TERRAIN[13], TERRAIN[14], TERRAIN[15]]
const TERRAIN_FLOWER: Array[Color] = [TERRAIN[16], TERRAIN[17]]
## Nawierzchnie dróg według epoki zamku (#667): ziemia (TERRAIN_PATH) w epoce I, potem żwir, bruk i płyty.
## Żwir: ciemny, baza, jasny, a [3] to koleina. Bruk i płyty od cienia (0) do jasnej krawędzi (3);
## fugę biorą z ciemnej ziemi TERRAIN_PATH[0..1].
const TERRAIN_GRAVEL: Array[Color] = [TERRAIN[18], TERRAIN[19], TERRAIN[20], TERRAIN[21]]
const TERRAIN_COBBLE: Array[Color] = [TERRAIN[22], TERRAIN[23], TERRAIN[24], TERRAIN[25]]
const TERRAIN_SLAB: Array[Color] = [TERRAIN[26], TERRAIN[27], TERRAIN[28], TERRAIN[29]]

## Pustynia Saladyna i Al-Mansura (#1407, ADR 0250): piasek (indeksy jak TERRAIN_GRASS), ziemia dróg (jak TERRAIN_PATH),
## woda oazy (jak TERRAIN_WATER), zieleń oazy i palm od cienia do blasku, pień palmy i piaskowiec (jak MASONRY).
## Tylko dla DesertTerrain, siatki budowy i błysków na wodzie.
const DESERT: Array[Color] = [
	Color("5c4530"), Color("725738"), Color("866843"), Color("98784e"), Color("ab8a5c"), Color("bd9c6c"),
	Color("d2b484"),  # 0–6 piasek od cienia wydmy do blasku
	Color("46301f"), Color("5a402b"), Color("6c4f36"), Color("806044"),  # 7–10 ubita ziemia drogi
	Color("14323a"), Color("1b444b"), Color("265e63"), Color("3a7c7c"), Color("78b0a2"),  # 11–15 woda oazy
	Color("2c4426"), Color("44622f"), Color("648243"), Color("86a052"),  # 16–19 zieleń oazy i palm
	Color("6a4630"), Color("8e6444"),  # 20–21 pień palmy
	Color("75603f"), Color("97805a"), Color("b79f74"), Color("d3bd92"),  # 22–25 piaskowiec (kamyki, kamienny most)
]
const DESERT_SAND: Array[Color] = [DESERT[0], DESERT[1], DESERT[2], DESERT[3], DESERT[4], DESERT[5], DESERT[6]]
const DESERT_PATH: Array[Color] = [DESERT[7], DESERT[8], DESERT[9], DESERT[10]]
const DESERT_WATER: Array[Color] = [DESERT[11], DESERT[12], DESERT[13], DESERT[14], DESERT[15]]
const DESERT_GREEN: Array[Color] = [DESERT[16], DESERT[17], DESERT[18], DESERT[19]]
const DESERT_PALM: Array[Color] = [DESERT[20], DESERT[21]]
const DESERT_STONE: Array[Color] = [DESERT[22], DESERT[23], DESERT[24], DESERT[25]]
## Budynki na pustyni (#1410, DesertBuildingArt), rampy ciemny → jasny: glina dachów, jasna glina ścian, czerwona glina kurtyn,
## zielona dachówka i biały mur Al-Mansura oraz pnie palm zamiast bali (jak TIMBER[1..3]).
const DESERT_BUILDING: Array[Color] = [
	DESERT[20], DESERT[21], Color("b2855a"), Color("cfa676"),  # 0–3 glina
	Color("8a6f4c"), Color("b0946a"), Color("d0b88c"), Color("ead9b2"),  # 4–7 jasna glina ścian
	Color("693c28"), Color("885036"), Color("a76a47"), Color("c28a60"),  # 8–11 czerwona glina
	Color("1c3a30"), Color("2a5745"), Color("3c7759"), Color("62a077"),  # 12–15 zielona dachówka
	Color("8f7f66"), Color("bdae90"), Color("ded2b6"), Color("f3ead2"),  # 16–19 biały mur
	Color("5a3d28"), Color("80593a"), Color("a87c50"),  # 20–22 pnie palm
]
const KASBA_CLAY: Array[Color] = [DESERT_BUILDING[0], DESERT_BUILDING[1], DESERT_BUILDING[2], DESERT_BUILDING[3]]
const KASBA_WALL: Array[Color] = [DESERT_BUILDING[4], DESERT_BUILDING[5], DESERT_BUILDING[6], DESERT_BUILDING[7]]
const KASBA_RED_CLAY: Array[Color] = [DESERT_BUILDING[8], DESERT_BUILDING[9], DESERT_BUILDING[10], DESERT_BUILDING[11]]
const KASBA_GREEN_TILE: Array[Color] = [DESERT_BUILDING[12], DESERT_BUILDING[13], DESERT_BUILDING[14], DESERT_BUILDING[15]]
const KASBA_WHITE: Array[Color] = [DESERT_BUILDING[16], DESERT_BUILDING[17], DESERT_BUILDING[18], DESERT_BUILDING[19]]
const PALM_TIMBER: Array[Color] = [DESERT_BUILDING[20], DESERT_BUILDING[21], DESERT_BUILDING[22]]

## Kwiat wiśni na terenie władców Japonii (#1453), od cienia do światła.
const CHERRY: Array[Color] = [Color("8e4c68"), Color("c87a98"), Color("e6a6bc"), Color("f6d2de")]

## Pora dnia (#36): mnożnik koloru świata (CanvasModulate), nie kolor do rysowania. Noc, świt,
## dzień i zmierzch. Noc jest jasna na tyle, żeby budynki i jednostki dało się rozpoznać na telefonie.
const DAYLIGHT: Array[Color] = [Color("aab0d8"), Color("ecd0b6"), Color("ffffff"), Color("ecc2a0")]
const NIGHT_TINT: Color = DAYLIGHT[0]
const DAWN_TINT: Color = DAYLIGHT[1]
const DAY_TINT: Color = DAYLIGHT[2]
const DUSK_TINT: Color = DAYLIGHT[3]
## Zima (#729): mnożnik pory dnia na chłodniejsze światło (mniej czerwieni, pełny błękit).
const WINTER_TINT: Color = Color("dce6ff")

## Kolory interfejsu, wspólne dla wszystkich epok.
const UI: Array[Color] = [Color("f2e8cf"), Color("9bd06a"), Color("7fb0e0"), Color("dca67c"), Color("6e6b66"),
		Color("8f8b84"), Color("e08a3c")]
const INK: Color = UI[0]
const VALID: Color = UI[1]
## Skóra na portretach władców (#228); cień skóry to WOOD[3].
const SKIN: Color = UI[3]
## Portrety generałów (#595, ADR 0055): metal hełmów i kolczug (ciemny, średni, jasny), siwizna (ciemna, jasna)
## i ciemne tła według specjalizacji (atak, obrona, zwiad, morale; indeks = Generals.Spec). Srebrny pierścień
## generała odróżnia go od władcy (złoty pierścień).
const PORTRAIT: Array[Color] = [Color("4a4f57"), Color("7d848c"), Color("b4bac0"), Color("8a8780"), Color("d6d2c8"),
		Color("4f1f1c"), Color("1e3247"), Color("26402a"), Color("3d2c4a")]
const GENERAL_METAL: Array[Color] = [PORTRAIT[0], PORTRAIT[1], PORTRAIT[2]]
const GREY_HAIR: Array[Color] = [PORTRAIT[3], PORTRAIT[4]]
const GENERAL_BACKS: Array[Color] = [PORTRAIT[5], PORTRAIT[6], PORTRAIT[7], PORTRAIT[8]]
const GENERAL_RING: Color = PORTRAIT[2]
## Szare, puste miejsce na władcę, który dojdzie później (onboarding #228): tło i sylwetka.
const LOCKED: Array[Color] = [UI[4], UI[5]]
## Strony bitwy (#15): obrońca niebieski z UI, atakujący czerwony jak sztandary.
const SIDE_DEFENDER: Color = UI[2]
const SIDE_ATTACKER: Color = ACCENT
## Zasięg strzału na jasnym podłożu (śnieg, piasek pustyni): jasne kolory giną, więc dostają ciemne odpowiedniki.
const LIGHT_GROUND_REACH := {INK: SHADOW, SIDE_DEFENDER: WATER[0], FIRE[2]: ACCENT}
## Pułapki na mapie planu (#673): pomarańcz, żeby nie myliły się z czerwonym zablokowanym miejscem.
const TRAP: Color = UI[6]

## Kolory lig (#822, ADR 0108, ADR 0109; indeks = liga 0 Drewniana..5 Cesarska): jasny ton (LEAGUES) i ciemny
## (LEAGUE_SHADES). Drewno, kamień, ciemne żelazo, stal z błękitem, złoto z rampy strzechy i purpura Cesarskiej,
## jedyna nowa barwa (IMPERIAL: ciemna, jasna).
const IMPERIAL: Array[Color] = [Color("5a2a6e"), Color("a46ac4")]
## Fałszywe pułapki i fałszywy ślad w planie obrony (#448): purpura, żeby nie myliły się z prawdziwymi (TRAP, INK).
const DECOY: Color = IMPERIAL[1]
const LEAGUES: Array[Color] = [WOOD[3], STONE[2], PORTRAIT[2], UI[2], THATCH[2], IMPERIAL[1]]
const LEAGUE_SHADES: Array[Color] = [WOOD[1], STONE[0], PORTRAIT[0], AWNING[4], THATCH[1], IMPERIAL[0]]
## Barwy zestawów portretu ze sklepu (#1069, ADR 0159; indeks = kształt PortraitSets.shop_shape): jasny ton
## (SHOP_SET_TINCTURES) i ciemny (SHOP_SET_TINCTURE_SHADES), z palet epok i żaden ligowy: czerwień, błękit, zieleń,
## czerń, piaskowa. Biel pola dzielonego to INK z krawędzią STONE[2].
const SHOP_SET_TINCTURES: Array[Color] = [ROOF_TILE_RED[2], WATER[2], GRASS[2], SLATE[1], SANDSTONE[1]]
const SHOP_SET_TINCTURE_SHADES: Array[Color] = [ROOF_TILE_RED[0], WATER[0], GRASS[0], SLATE[0], SANDSTONE[0]]
## Pole herbu gracza według sezonu (#832, ADR 0108): 6 kolorów cyklicznie od Sezonu 1 (czerwień), z palet epok,
## żeby godło ligi (Palette.LEAGUES) odcinało się od pola: czerwień, błękit, zieleń, purpura, łupek, brąz.
const SEASON_CRESTS: Array[Color] = [ROOF_TILE_RED[1], WATER[1], GRASS[1], IMPERIAL[0], SLATE[1], WOOD[1]]

## Koło jarmarczne Daru władcy (#49, ADR 0119): wyblakła farba pól (czerwień, ochra, błękit, zieleń), łuszcząca się
## do drewna (WOOD), na zmianę w kolejności pól.
const FAIR_PAINT: Array[Color] = [Color("a5584a"), Color("c49a58"), Color("5e7c92"), Color("6c8a58")]

## Mgła wojny w planie ataku (#828): jasne, dzienne chmury od cienia pod kłębem (0) do błysku na wierzchu (4).
## Lekko chłodne i przygaszone, żeby odcinały się od ciemnej trawy, ale nie świeciły jak tekst UI.
const FOG_CLOUD: Array[Color] = [Color("5e6577"), Color("858c9c"), Color("aab0bc"), Color("cacdd4"), Color("e6e7e4")]

## Kolory marek na ikonach logowania i społeczności (#657): litera „G” Google (niebieski, czerwony,
## żółty, zielony) i „blurple” Discorda. Tylko do BrandIcons, nie do świata gry.
const BRAND: Array[Color] = [Color("4285f4"), Color("ea4335"), Color("fbbc05"), Color("34a853"), Color("5865f2")]
const GOOGLE_COLORS: Array[Color] = [BRAND[0], BRAND[1], BRAND[2], BRAND[3]]
const DISCORD_BLURPLE: Color = BRAND[4]

## Barwy władców pustyni (#1406, ADR 0250) [ciemna, jasna]: szafran Saladyna i zieleń Al-Mansura.
const SAFFRON: Array[Color] = [Color("9a5f1a"), Color("dc9a2c")]
const MANSUR_GREEN: Array[Color] = [Color("1d5a3c"), Color("2f8a58")]

## Barwy płatnych dekoracji (#1069, ADR 0241; PaidBanners, PaidOrnaments, CastleFlags) pod krótkimi nazwami: same kolory
## z palet powyżej. DECO_SHADES podaje ciemniejszy ton na cień obręczy i szpary desek okrągłych tarcz.
const DECO: Dictionary[String, Color] = {
	"red": ROOF_TILE_RED[2], "dred": ROOF_TILE_RED[0], "crimson": FESTIVE_RED[1], "dcrimson": FESTIVE_RED[0],
	"blue": WATER[2], "dblue": WATER[0], "navy": WINTER_SKY[1], "dnavy": WINTER_SKY[0],
	"green": FIR[2], "dgreen": FIR[0], "lime": GRASS[2], "black": SLATE[0], "coal": SHADOW,
	"gold": GOLD[1], "dgold": GOLD[0], "white": INK, "grey": GREY_STONE[2], "dgrey": GREY_STONE[0],
	"steel": GREY_STONE[3], "ice": SNOW[3], "dice": SNOW[1], "orange": FIRE[2], "flame": FIRE[1],
	"yellow": FIRE[4], "sand": SANDSTONE[1], "dsand": SANDSTONE[0], "wood": WOOD[2], "dwood": WOOD[0],
	"lwood": WOOD[3], "straw": THATCH[2], "purple": IMPERIAL[0], "violet": IMPERIAL[1], "brick": BRICK_RED[1],
}
const DECO_SHADES: Dictionary[String, String] = {
	"crimson": "dcrimson", "dcrimson": "coal", "white": "steel", "blue": "dblue", "navy": "dnavy", "grey": "dgrey",
	"dgrey": "black", "black": "coal", "steel": "dgrey", "gold": "dgold", "green": "dgreen", "dgreen": "coal",
}
## Barwy flag państw (#1069, CountryFlags): biel, czerń, czerwień, bordo, pomarańcz, żółć, zieleń, ciemna zieleń, błękit,
## niebieski, granat, brąz, szarość. Tylko do tych flag.
const COUNTRY_FLAGS: Dictionary[String, Color] = {"w": Color("f4f1e6"), "k": Color("1c1b20"), "r": Color("c8283a"), "m": Color("7c1f34"),
	"o": Color("e8822c"), "y": Color("f4c83a"), "g": Color("2f8f4a"), "d": Color("1c5c3c"), "l": Color("6cb4e4"),
	"b": Color("2c5cb4"), "n": Color("1e2c64"), "t": Color("8a5a34"), "s": Color("9aa0a8")}
