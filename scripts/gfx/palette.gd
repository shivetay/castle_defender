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
## Kolor proporców każdej epoki (indeks = epoka), do rysunku i łopotania flag (BuildingTextures.flags).
const FLAG_ACCENTS: Array[Color] = [ACCENT, AGE_II_ACCENT, AGE_III_ACCENT, AGE_IV_ACCENT]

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

## Pora dnia (#36): mnożnik koloru świata (CanvasModulate), nie kolor do rysowania. Noc, świt,
## dzień i zmierzch. Noc jest jasna na tyle, żeby budynki i jednostki dało się rozpoznać na telefonie.
const DAYLIGHT: Array[Color] = [Color("aab0d8"), Color("ecd0b6"), Color("ffffff"), Color("ecc2a0")]
const NIGHT_TINT: Color = DAYLIGHT[0]
const DAWN_TINT: Color = DAYLIGHT[1]
const DAY_TINT: Color = DAYLIGHT[2]
const DUSK_TINT: Color = DAYLIGHT[3]

## Kolory interfejsu, wspólne dla wszystkich epok.
const UI: Array[Color] = [Color("f2e8cf"), Color("9bd06a"), Color("7fb0e0"), Color("dca67c"), Color("6e6b66"),
		Color("8f8b84"), Color("e08a3c")]
const INK: Color = UI[0]
const VALID: Color = UI[1]
## Skóra na portretach władców (#228); cień skóry to WOOD[3].
const SKIN: Color = UI[3]
## Szare, puste miejsce na władcę, który dojdzie później (onboarding #228): tło i sylwetka.
const LOCKED: Array[Color] = [UI[4], UI[5]]
## Strony bitwy (#15): obrońca niebieski z UI, atakujący czerwony jak sztandary.
const SIDE_DEFENDER: Color = UI[2]
const SIDE_ATTACKER: Color = ACCENT
## Pułapki na mapie planu (#673): pomarańcz, żeby nie myliły się z czerwonym zablokowanym miejscem.
const TRAP: Color = UI[6]

## Kolory marek na ikonach logowania i społeczności (#657): litera „G” Google (niebieski, czerwony,
## żółty, zielony) i „blurple” Discorda. Tylko do BrandIcons, nie do świata gry.
const BRAND: Array[Color] = [Color("4285f4"), Color("ea4335"), Color("fbbc05"), Color("34a853"), Color("5865f2")]
const GOOGLE_COLORS: Array[Color] = [BRAND[0], BRAND[1], BRAND[2], BRAND[3]]
const DISCORD_BLURPLE: Color = BRAND[4]
