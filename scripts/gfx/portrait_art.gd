class_name PortraitArt
extends RefCounted
## Portrety władców (#228) w okręgu do HUD-u: popiersie 22×22 px zapisane w kodzie jako wzór znaków,
## przycięte do koła z ciemnym obrysem i złotym pierścieniem. Tekstura powstaje raz dla władcy
## i leży w cache. Domyślny Kasztelan ma futrzany kołpak z czerwonym wierzchem, brodę i czerwony
## płaszcz ze złotą zapinką.
## Portrety generałów (#595, ADR 0055) mają ten sam rozmiar, ale srebrny pierścień i tło w kolorze głównej
## specjalizacji (Palette.GENERAL_BACKS), a postać ma obrys i cieniowanie w 3 tonach.

const SIZE := 22

## Legenda wzorów: znak → kolor palety. '.' to tło portretu.
const LEGEND := {
	"a": Palette.ACCENT, "A": Palette.WOOD[1], "m": Palette.WOOD[1], "w": Palette.WOOD[2],
	"s": Palette.SKIN, "S": Palette.WOOD[3], "K": Palette.SHADOW, "k": Palette.WOOD[0],
	"T": Palette.THATCH[2],
}

## Wzory portretów według id władcy (Rulers). Nieznany władca dostaje portret domyślnego. Władcy sezonowi (#816,
## ADR 0096) mają obrys i cieniowanie jak generałowie (seasonal_legend), ale tło i złoty pierścień władcy:
## Wojewoda w hełmie ze złotą opaską i nosalem, w kolczudze i czerwonym płaszczu, z buławą po prawej; Starosta
## w niebieskim kołpaku z piórem i futrzanym otokiem, z wąsem, w zielonym żupanie ze złotym łańcuchem; Komes ze złotą
## opaską na długich włosach, z wąsem, w czerwonym płaszczu spiętym złotą fibulą; Wódz w kapturze z wilczej skóry
## z uszami, z czerwonymi pasami barwy pod oczami i w futrze na ramionach.
const PATTERNS := {
	Rulers.DEFAULT: [
		"......................",
		"......................",
		"..........aa..........",
		"........aaaaaa........",
		".......aaaaaaAa.......",
		"......aaaaaaaaaa......",
		"......mwmwmwmwmw......",
		"......wmwmwmwmwm......",
		".......SssssssS.......",
		".......sKsssKss.......",
		".......ssssssss.......",
		".......sssSssss.......",
		".......kkkssskk.......",
		".......Skkkkkks.......",
		"........kkkkkk........",
		".........kkkk.........",
		".......aaakkaaa.......",
		".....aaaaaTTaaaaa.....",
		"....aaaaaaaaaaaAaa....",
		"...aaaaaaaaaaaaAaaa...",
		"..aaaaaaaaaaaaaaAaaa..",
		"..aaaaaaaaaaaaaaaaaa..",
	],	Rulers.WOJEWODA: [
		"......................",
		"......................",
		".........KKKK.........",
		".......KKLMMmKK.......",
		"......KLMMMMMmmK......",
		"......KLMMMMMMmK......",
		".....KxxxxxxxxxxK.....",
		"......KSsKmmKsSK..KK..",
		"......KsssmmsssK.KxxK.",
		"......KSssssssSK.KxyK.",
		"......KbsbbbbsbK..KK..",
		"......KbbbKKbbbK..Ko..",
		".......KbBBbbbK...Ko..",
		"........KbbbbK....Ko..",
		"....KrrKmMmmMKrrK.Ko..",
		"...KrrKMLMmMLMKrrKso..",
		"..KrrrKMmMmMmMKrrKss..",
		"..KrrrKMmMxMmMKrrRKK..",
		".KrrrrKmMmMmMmKrrRRK..",
		".KrrrrKMmMmMmMKrrRRRK.",
		".KrrrrrKmMmMmKrrrRRRK.",
		".KrrrrrKMmMmMKrrrRRRK.",
	],
	Rulers.STAROSTA: [
		"......................",
		"..............GK......",
		".............GGK......",
		"........KKKKGGK.......",
		".......KvvvvGvvK......",
		"......KvvvvvvVVVK.....",
		"......KfFfFfFfFfK.....",
		"......KSssssssSSK.....",
		"......KsKssssKsK......",
		"......KsssSsssSK......",
		"......KbbbssbbbK......",
		"......KbsKKKKsbK......",
		".......KSssssSK.......",
		"........KSssSK........",
		"....KKccKSssSKccKK....",
		"...KcccxKKKKKKxcccK...",
		"..KccccxccccccxccddK..",
		"..KcccccxccccxcccddK..",
		".KccccccxxxxxxccccddK.",
		".KcccccccccTcccccdddK.",
		".KcccccccccxcccccdddK.",
		".KcccccccccTcccccdddK.",
	],
	Rulers.KOMES: [
		"......................",
		"......................",
		"........KKKKKK........",
		".......KbbBBbbbK......",
		"......KbbbbBBbbbK.....",
		"......KxxyxxxyxxK.....",
		"......KbSssssssbK.....",
		"......KbsKssKssbK.....",
		"......KbsssSsssbK.....",
		"......KbSsssssSbK.....",
		"......KbSbbbbbSbK.....",
		"......KbSsssssSbK.....",
		".......KbSsssSbK......",
		"........KbSSbK........",
		"....KKwwKKssKKwwKK....",
		"...KRrrrwwKKwwwrrRK...",
		"..KRrrrrrwwwwwrrrRRK..",
		"..KRrrrrxYxwwwrrrRRK..",
		".KRRrrrrrxwwwwrrrrRRK.",
		".KRrrrrrrrwwwwrrrrRRK.",
		".KRrrrrrrrwwwwwrrrRRK.",
		".KRrrrrrrrwwwwwrrrRRK.",
	],
	Rulers.WODZ: [
		"......................",
		"........K....K........",
		".......KgK..KgK.......",
		".......KggKKggK.......",
		"......KgGGggGGgK......",
		".....KgGgggggggGK.....",
		".....KgKKgggggKKgK....",
		".....KgSssssssSSgK....",
		".....KgsKsssKssgK.....",
		".....KgrrssSsrrgK.....",
		".....KgSsssssSSgK.....",
		".....KbgSsKKsSSgbK....",
		".....KbgKSssSSKgbK....",
		".....KbxgKKKKKgxbK....",
		"....KgbbggggggggbgK...",
		"...KgGgbGgggGgggbGgK..",
		"..KgGgggGgFFFgGgggGgK.",
		"..KgGggGgFFFFFgGgGggK.",
		".KggGgggFFwwwFFggGgggK",
		".KgGggGgFwwwwwFgGgGggK",
		".KggGgggFwwwwwFggGgggK",
		".KgGggGgFwwwwwFgGgGggK",
	],
	Rulers.JARL: [
		"......................",
		"......................",
		".........KKKK.........",
		".......KKLMMmKK.......",
		"......KLMMLMMMmK......",
		"......KLMMLMMMmK.KKK..",
		".....KLLLLLLLLLMKKLMK.",
		".....KLKKKLMKKKmKLLMK.",
		".....KLKsKLMKsKmKLMMK.",
		".....KMLLLMMLLMmKKLMK.",
		"......KsSsMmsSsK.KKKK.",
		"......KQQQzzQQqK..KoK.",
		"......KQzQKKQQqK..KoK.",
		"......KqQzQQQQqK..KoK.",
		"....KKKKQzQQQqKKKKKoK.",
		"...KrrKQqKqqKQqKrrKoK.",
		"..KrrRKqQKMMKqQKRrrKK.",
		"..KrrRKyxKMmKyxKRrrRK.",
		".KrrrRKQqKmMKQqKRrrrRK",
		".KrrrRKQqKMmKQqKRrrrRK",
		".KrrrrRKKmMmMKKRrrrrRK",
		".KrrrrRKkkkkkkKRrrrrRK",
	],
	Rulers.KONUNG: [
		"......................",
		"......................",
		".........KKKK.........",
		".......KKGGGgKK.......",
		"......KGGgGGGggK......",
		"......KxTxxxxxyK......",
		".....KKxyxrrxyyKK.....",
		".....KGKssssssKgK.....",
		".....KGggssSggSgK.....",
		".....KGsKsssKsSgK.....",
		".....KGssssSssSgK.....",
		".....KGGGGSSGGggK.....",
		".....KGGGGKKGGggK.....",
		"....KKgGGgGGGgGgKK....",
		"...KbBKGGGGgGGgKbBK...",
		"..KBbBbKGGgGGgKBbBbK..",
		".KbBbbBbKGGGgKbBbbBbK.",
		".KBbBbBbbKGgKbBbBbBbK.",
		".KbBbBbbBbKKbBbbBbBbK.",
		".KVKBbBbBKxTKbBbBbKVK.",
		".KVVKKBbKxTyyKbBKKVVK.",
		".KVVvvKKvKyyKvKKvvVVK.",
	],
}

## Legenda wzorów generałów: obrys, skóra, metal (m, M, L), broda (b, B), siwizna (g, G), futro (f, F),
## płaszcz zielony (c, C, d), czerwony (r, R), tunika (w, W), drewno (o ciemne, O jasne), cięciwa (x)
## i niebieska szata (v, V).
const GENERAL_LEGEND := {
	"K": Palette.SHADOW, "s": Palette.SKIN, "S": Palette.WOOD[3],
	"m": Palette.GENERAL_METAL[0], "M": Palette.GENERAL_METAL[1], "L": Palette.GENERAL_METAL[2],
	"b": Palette.WOOD[1], "B": Palette.WOOD[2], "g": Palette.GREY_HAIR[0], "G": Palette.GREY_HAIR[1],
	"f": Palette.WOOD[2], "F": Palette.THATCH[0], "h": Palette.WOOD[1],
	"c": Palette.GRASS[1], "C": Palette.GRASS[2], "d": Palette.GRASS[0],
	"r": Palette.ACCENT, "R": Palette.ROOF_TILE_RED[0],
	"w": Palette.WOOD[2], "W": Palette.WOOD[3], "o": Palette.WOOD[1], "O": Palette.WOOD[3], "x": Palette.THATCH[2],
	"v": Palette.WATER[0], "V": Palette.WATER[1],
}

## Wzory portretów według rodzaju generała (Generals.Kind): Aren w spiczastym hełmie z nosalem i kolczudze,
## Borr w futrzanym kapturze z łukiem po lewej, łysy Cael z siwą brodą i łopatą po prawej, Dain (Wieszcz ze sklepu,
## #599) w wieńcu z liści, z długimi siwymi włosami, w niebieskiej szacie i z kosturem po prawej.
## Epoka II (#600): Evar w hełmie z czerwonym pióropuszem i w czerwonym płaszczu na kolczudze, rudobrody Fenn
## w skórzanym kapturze i kaftanie z rzemieniami, Garr w hełmie garnczkowym i niebieskiej opończy, Hale w hełmie z nosalem,
## w kolczudze i zielonym płaszczu.
## Epoka III (#789): Iven w skórzanej czapce, z brodą, w kaftanie z rzemieniami i z drewnianym młotem po prawej, siwy Joren
## z siwą brodą w czerwonym płaszczu na kolczudze, Kael w kapalinie z kuszą po lewej, Lorn (Komtur ze sklepu) w hełmie
## garnczkowym z krzyżem na wizurze i w jasnym płaszczu z czarnym krzyżem.
## Unikalni (#826, ADR 0115, złoty pierścień i złote akcenty z seasonal_legend): Maren w zielonym kapeluszu ze złotym
## piórem, z kołczanem za prawym ramieniem; Nolt w skórzanej czapce, z wąsem i z płonącą pochodnią; Osric w hełmie
## z nosalem i złotą opaską, z brodą i złotym kluczem bramy na kolczudze; Piran w hełmie z czerwonym grzebieniem,
## z okrągłą tarczą ze złotym umbem po lewej i w czerwonym płaszczu.
## Epoka IV (#111, ADR 0201): Radomir w czarnym kapeluszu z rondem, z wąsami, w skórzanym kaftanie i z tlącą się
## lontownicą po prawej; Zbyszko w futrzanym kołpaku z piórem, z sumiastymi wąsami, w czerwonym żupanie i z buławą; Odo
## (Kondotier ze sklepu) w morionie z grzebieniem, z rudą brodą, w napierśniku na kaftanie w czerwono-niebieskie pasy;
## Mirosz (Starosta barbakanu ze sklepu) w kapalinie, z siwą brodą, w niebieskiej opończy z kluczem bramy.
const GENERAL_PATTERNS := {
	Generals.Kind.CHIEF: [
		"......................",
		"......................",
		"..........KK..........",
		".........KLMK.........",
		"........KLMMmK........",
		".......KLLMMMmK.......",
		"......KLMMMMMMmK......",
		"......KmmmmmmmmK......",
		"......KSsKmmKsSK......",
		"......KsssmmsssK......",
		"......KSssssssSK......",
		"......KbsbbbbsbK......",
		"......KbbbKKbbbK......",
		".......KbBBbbbK.......",
		"........KbbbbK........",
		"....KMLMMKbbKMMLMK....",
		"...KMLMmMMKKMMmMLMK...",
		"..KrrMmMmMmMmMmMmrrK..",
		"..KrrrMmMmMmMmMmrrRK..",
		".KrrrrMmMmMmMmMmrrRRK.",
		".KrrrrrMmMmMmMmrrrRRK.",
		".KrrrrrrMmMmMmrrrrRRK.",
	],
	Generals.Kind.HUNTSMAN: [
		"......................",
		"......................",
		"........KKKKKK........",
		".......KfFFFFfK.......",
		".....KKfFFfFFFfK......",
		"....OxKfFFFFFFfK......",
		"....OxKfSssssSfK......",
		"...O.xKfsKssKsfK......",
		"..KO.xKfssssssfK......",
		"..KO.xKfsssSssfK......",
		"..KO.xKfShhhhSfK......",
		"..KO.xKfShKKhSfK......",
		"...O.xKfShhhhSfK......",
		"....Ox.KfShhSfK.......",
		"....OxKfffKKfffK......",
		"....KKcffffffffcCK....",
		"...KCCcccffffcccCCK...",
		"..KCCccccxccccccccK...",
		"..KCcccccxccccccccdK..",
		".KCCccccccxcccccccddK.",
		".KCcccccccxcccccccddK.",
		".KCccccccccxccccccddK.",
	],
	Generals.Kind.MOUND_BUILDER: [
		"......................",
		"......................",
		"......................",
		".........KKKK.........",
		"........KsLssK........",
		".......KsLsssSK.OO....",
		"......KssssssSSK.OK...",
		"......KGsssssSGK.OK...",
		"......KGsKssKsGK.OK...",
		"......KgsssSsssK.OK...",
		"......KSGGssGGSK.OK...",
		"......KGGGKKGGGK.OK...",
		"......KgGGGGGGgKKKK...",
		".......KgGGGGgKKMLK...",
		"........KgGGgK.KmMK...",
		"....KwwwwKggKwwKmMK...",
		"...KWwwwwwKKwwwwKKK...",
		"..KWwwwwwwwwwwwwwwdK..",
		"..KWwwwwwwwwwwwwwwdK..",
		".KWwwwwwwwwwwwwwwwwdK.",
		".KWwwwwwwwwwwwwwwwwdK.",
		".KWwwwwwwwwwwwwwwwwdK.",
	],
	Generals.Kind.SEER: [
		"......................",
		"......................",
		"..........KKK..xx.....",
		"........KKgggKxFFx....",
		".......KcCcCcCcKFx....",
		"......KCcCcCcCcCKO....",
		"......KgsKssKsgK.O....",
		"......KgssssssgK.O....",
		"......KgSsssssgK.O....",
		"......KgGGssGGgK.O....",
		"......KgGGKKGGgK.O....",
		"......KgGGGGGGgK.O....",
		".......KgGGGGgK.KOK...",
		"........KGGGGK.KsOK...",
		"....KvvKKGGKKvKKsOK...",
		"...KVVvvvKKvvvVKKOK...",
		"..KVVvvvvvvvvvvvVKOK..",
		"..KVVvvvvvxvvvvvvVvK..",
		"..KVVvvvvvxvvvvvvvVvK.",
		".KVVvvvvvvxvvvvvvvvVvK",
		".KVVvvvvvvxvvvvvvvvVvK",
		".KVVvvvvvvxvvvvvvvvVvK",
	],
	Generals.Kind.CAVALRY_MASTER: [
		"......................",
		"...........KK.........",
		"..........KrRK........",
		"..........KrRrK.......",
		".........KrRrRK.......",
		"........KLMKRK........",
		".......KLMMMmK........",
		"......KLMMMMMmK.......",
		"......KmmmmmmmmK......",
		"......KmSsKsKsmK......",
		"......KmsssssssK......",
		"......KmSssSssmK......",
		"......KmbbbbbbmK......",
		"......KmbbKKbbmK......",
		".......KbbbbbbK.......",
		"....KrrrKbbbbKrrrK....",
		"...KrRrrKMMMMKrrRrK...",
		"..KrRrrrKmMmMKrrrRrK..",
		"..KrRrrrKMmMmKrrrRrK..",
		".KrRrrrrKmMmMKrrrrRrK.",
		".KrRrrrrKMmMmKrrrrRrK.",
		".KrRrrrrKmMmMKrrrrRrK.",
	],
	Generals.Kind.RAM_MASTER: [
		"......................",
		"......................",
		"........KKKKKK........",
		".......KhwwwwhK.......",
		"......KhwwWWwwhK......",
		"......KhwWWWWwwhK.....",
		"......KhwwwwwwwhK.....",
		"......KhSssssSShK.....",
		"......KhsKssKsShK.....",
		"......KhssssssShK.....",
		"......KhsssSsssSK.....",
		"......KhSbbbbbShK.....",
		"......KhbbKKbbbhK.....",
		".......KhbbbbbhK......",
		"....KwwwKhbbhKwwwK....",
		"...KWwwwwwKKwwwwwWK...",
		"..KWwwFwwwwwwwwFwwwK..",
		"..KWwwwFwwwwwwFwwwdK..",
		".KWwwwwwFwwwwFwwwwwdK.",
		".KWwwwwwwFwwFwwwwwwdK.",
		".KWwwwwwwwFFwwwwwwwdK.",
		".KWwwwwwwwFFwwwwwwwdK.",
	],
	Generals.Kind.MOTTE_WARDEN: [
		"......................",
		"......................",
		"......KKKKKKKKKK......",
		"......KLLMMMMMmK......",
		"......KLMMMMMMmK......",
		"......KLMMMMMMmK......",
		"......KKKKKKKKKK......",
		"......KLMKMMKMmK......",
		"......KLMMMMMMmK......",
		"......KLMMKKMMmK......",
		"......KLMMKKMMmK......",
		"......KLMMMMMMmK......",
		".......KmmmmmmK.......",
		"........KbbbbK........",
		"....KVVVKKbbKKVVVK....",
		"...KVvvvvVKKVvvvvVK...",
		"..KVvvvvvvxxvvvvvvVK..",
		"..KVvvvvvxxxxvvvvvVK..",
		".KVVvvvvvvxxvvvvvvvVK.",
		".KVVvvvvvvxxvvvvvvvVK.",
		".KVVvvvvvvvvvvvvvvvVK.",
		".KVVvvvvvvvvvvvvvvvVK.",
	],
	Generals.Kind.MERCENARY_KNIGHT: [
		"......................",
		"......................",
		"..........KK..........",
		".........KLMK.........",
		"........KLMMmK........",
		".......KLLMMMmK.......",
		"......KLMMMMMMmK......",
		"......KmmmmmmmmK......",
		"......KmSsKmKsSK......",
		"......KmsssmsssK......",
		"......KmSssssSmK......",
		"......KmBsbbbsBK......",
		"......KmBBKKBBmK......",
		".......KmBBBBmK.......",
		"........KmmmmK........",
		"....KccKMmmmmMKccK....",
		"...KCccKMmMmMmKccCK...",
		"..KCCccKmMmMmMKcccdK..",
		"..KCcccKMmMmMmKcccdK..",
		".KCCcccKmMmMmMKccccdK.",
		".KCccccKMmMmMmKccccdK.",
		".KCccccKmMmMmMKccccdK.",
	],
	Generals.Kind.SIEGE_MASTER: [
		"......................",
		"......................",
		"........KKKKKK........",
		".......KhwwwwhK.......",
		"......KhwWWWwwhK......",
		"......KhhhhhhhhK......",
		"......KsSssssSsK......",
		"......KsKssssKsK...KK.",
		"......KssssSsssK..KOOK",
		"......KsbbbbbbsK..KOoK",
		"......KbbBKKBbbK...KK.",
		".......KbbbbbbK....Ko.",
		"........KbbbbK.....Ko.",
		".........KssK......Ko.",
		"....KwwwwKssKwwwwK.Ko.",
		"...KWwwwwwKKwwwwwWKKo.",
		"..KWwwhwwwwwwwwhwwwKo.",
		"..KWwwwhwwwwwwhwwwwKo.",
		".KWwwwwwhwwwwhwwwwwwK.",
		".KWwwwwwwhwwhwwwwwwwK.",
		".KWwwwwwwwhhwwwwwwwwK.",
		".KWwwwwwwwhhwwwwwwwwK.",
	],
	Generals.Kind.CASTELLAN: [
		"......................",
		"......................",
		"........KKKKKK........",
		".......KGGGGgGK.......",
		"......KGGGGGGggK......",
		"......KGgSsssSgK......",
		"......KGsssssssK......",
		"......KgsKssKssK......",
		"......KgsssSsssK......",
		"......KgGGGGGGgK......",
		"......KgGGKKGGgK......",
		".......KGGGGGGK.......",
		"........KgGGgK........",
		".........KMMK.........",
		"....KrrrKMmMmKrrrK....",
		"...KrRrrKmMmMKrrRrK...",
		"..KrRrrrrxMmMKrrrRrK..",
		"..KrRrrrKMmMmKrrrRrK..",
		".KrRrrrrKmMmMKrrrrRrK.",
		".KrRrrrrKMmMmKrrrrRrK.",
		".KrRrrrrKmMmMKrrrrRrK.",
		".KrRrrrrKMmMmKrrrrRrK.",
	],
	Generals.Kind.CROSSBOW_MASTER: [
		"......................",
		"......................",
		"........KKKKKK........",
		".......KLMMMMmK.......",
		"......KLMMMMMMmK......",
		"....KKLMMMMMMMMmKK....",
		"....KmmmmmmmmmmmmK....",
		"......KsSssssSsK......",
		"......KsKssssKsK......",
		"......KssssSsssK......",
		"......KSsssssssK......",
		"......KsSsKKsSsK......",
		".......KssssssK.......",
		"KK......KssssK........",
		"KoK.KMMMKmmKMMMK......",
		".KoKMmMmMmMmMmMmK.....",
		"..KoKmMmMmMmMmMmMK....",
		".KxKoKmMmMmMmMmMmK....",
		".KxKKoKmMmMmMmMmMmK...",
		"KxK..KoKmMmMmMmMmMK...",
		"KK....KoKmMmMmMmMmK...",
		".......KKMmMmMmMmMK...",
	],
	Generals.Kind.COMMANDER: [
		"......................",
		"......................",
		"........KKKKKK........",
		".......KLMMMMmK.......",
		"......KLMMMMMMmK......",
		"......KLMMMMMMmK......",
		"......KLMMMMMMmK......",
		"......KKKKKKKKKK......",
		"......KLMMMKMMmK......",
		"......KLMMKKKMmK......",
		"......KLMMMKMMmK......",
		"......KLMMMKMMmK......",
		"......KLMMMMMMmK......",
		".......KmmmmmmK.......",
		"....KGGGKMmmMKGGGK....",
		"...KGGGGKmMmMKGGGgK...",
		"..KGGGGGGGKGGGGGGgK...",
		"..KGGGGGGGKGGGGGGGgK..",
		".KGGGGKKKKKKKKGGGGgK..",
		".KGGGGGGGGKGGGGGGGGgK.",
		".KGGGGGGGGKGGGGGGGGgK.",
		".KGGGGGGGGKGGGGGGGGgK.",
	],
	Generals.Kind.BOW_MASTER: [
		"......................",
		"......................",
		"...........yY.........",
		"........KKKYyKK.......",
		".......KccccYcK.......",
		"......KCccccccdK......",
		".....KKCCCCCCCdKK.....",
		"......KbSssssSbK..xr..",
		"......KbsKssKsbK.xrK..",
		"......KbssssSsbK.xOK..",
		"......KbsssSssbK.KOK..",
		".......KSsKKsSK.KOK...",
		"........KSssSK.KOK....",
		"....KCccKKKKccKOKK....",
		"...KCccccccccoOKCdK...",
		"..KCCccccccoOcccCdK...",
		"..KCcccccoOccccccdK...",
		".KCCccccoOcccccccddK..",
		".KCcccyoOccccccccddK..",
		".KCccccccccccccccddK..",
		".KCccccccccccccccddK..",
		".KCccccccccccccccddK..",
	],
	Generals.Kind.FIRE_LORD: [
		"......................",
		"......................",
		"......................",
		".........KKKK.........",
		".......KKwwwwKK.......",
		"......KwwWwwwwwK......",
		"......KWWWWWWWWK..r...",
		"......KSsssssssK.rRr..",
		"......KssKssKsSKrYyR..",
		"......KsssssSssKrYyR..",
		"......KsbsssbsSK.RyK..",
		"......KsbbbbbbsK.KoK..",
		".......KSsKKsSK..KoK..",
		"........KSssSK..KsK...",
		"....KwwwKKKKwwwKssK...",
		"...KWwwwwwwwwwwwKoK...",
		"..KWwwwKwwwwKwwwKoK...",
		"..KWwwwwKwwKwwwwwwdK..",
		".KWwwwwwwKKwwwwwwwwdK.",
		".KWwwwwwwwwwwwwwwwwdK.",
		".KWwwwwwwbwwwwwwwwwdK.",
		".KWwwwwwwwwwwwwwwwwdK.",
	],
	Generals.Kind.GATE_WARDEN: [
		"......................",
		"......................",
		"..........KK..........",
		"........KKMLKK........",
		".......KLMMMMmK.......",
		"......KLMMMMMMmK......",
		"......KyYyyyyYyK......",
		"......KSsKmKsSsK......",
		"......KsssmsssSK......",
		"......KssssmsssK......",
		"......KBsssssBBK......",
		"......KBBBKKBBBK......",
		".......KBBBBBBK.......",
		"........KBBBBK........",
		"....KMLMKKKKKMLMK.....",
		"...KMLMmKTTTKmMLMK....",
		"..KMmMmKTKmKyKMmMmK...",
		"..KvmMmKyKmKyKmMmVK...",
		".KvvMmMmKyyyKmMmVVVK..",
		".KvvvMmMmKTKMmMmVVVK..",
		".KvvvvMmMKyTKMmVVVVK..",
		".KvvvvvMmKyKmMVVVVVK..",
	],
	Generals.Kind.SHIELD_MASTER: [
		"......................",
		"......................",
		"..........RR..........",
		".........KrrK.........",
		"........KMrrMK........",
		".......KLMMMMmK.......",
		"......KLMMMMMMmK......",
		"......KmmmmmmmmK......",
		"......KSsKssKsSK......",
		"......KssssSsssK......",
		"...KKKKsssssssSK......",
		"..KvVVvKSsKKsSK.......",
		"..KvVVVvKSssSK........",
		"..KVVyYVvKssK.........",
		"..KVyTyVvKKKMLMK......",
		"..KVVyYVvMmMMMmMLK....",
		"..KvVVVvKMmMmMmMmrK...",
		"...KvVvKrMmMmMmMmrRK..",
		"...KKKKrrMmMmMmMrrRRK.",
		".KrrrrrrrrMmMmMrrrrRK.",
		".KrrrrrrrrrMmMrrrrrRK.",
		".KrrrrrrrrrrMrrrrrrRK.",
	],
	Generals.Kind.MASTER_GUNNER: [
		"......................",
		"......................",
		"........KKKKKK....rR..",
		".......KhhhhhhK...rRr.",
		"......KhhhhhhhhK...Kr.",
		"....KKhhhhhhhhhhKK.Ko.",
		"....KKKKKKKKKKKKKK.Ko.",
		"......KsSssssSsK...Ko.",
		"......KsKssssKsK...Ko.",
		"......KssssSsssK...Ko.",
		"......KsbbbbbbsK...Ko.",
		"......KbbsKKsbbK...Ko.",
		".......KssssssK....Ko.",
		"........KssssK.....Ko.",
		"....KwwwwKssKwwwwK.Ko.",
		"...KWwwwwwKKwwwwwWKKo.",
		"..KWwwwKwwwwwwKwwwwKo.",
		"..KWwwwwKwwwwKwwwwwKo.",
		".KWwwwwwwKwwKwwwwwwwK.",
		".KWwoowwwwKKwwwwoowwK.",
		".KWwoowwwwwwwwwwoowwK.",
		".KWwwwwwwwwwwwwwwwwwK.",
	],
	Generals.Kind.WAGON_HETMAN: [
		"..........x...........",
		".........xK...........",
		"........KFFFFK........",
		".......KFfFfFfK.......",
		"......KfFfFfFfFK......",
		"......KFFFFFFFFK......",
		"......KsSssssSsK......",
		"......KsKssssKsK...KK.",
		"......KssssSsssK..KLMK",
		"....KbbbbsssbbbbK.KMmK",
		".......KsKKKKsK....KK.",
		".......KssssssK....Ko.",
		"........KssssK.....Ko.",
		"....KRrrrKssKrrrRK.Ko.",
		"...KRrrrrrKKrrrrrRKKo.",
		"..KRrrrrrrKxrrrrrrrKo.",
		"..KRrrrrrrrrrrrrrrrKo.",
		".KRrrrrrrrKxrrrrrrrrK.",
		".KRrrrrrrrrrrrrrrrrrK.",
		".KRrrrrrrrKxrrrrrrrrK.",
		".KRrrrrrrrrrrrrrrrrrK.",
		".KRrrrrrrrrrrrrrrrrrK.",
	],
	Generals.Kind.CONDOTTIERO: [
		"......................",
		"..........KK..........",
		".........KLMK.........",
		"........KLMMmK........",
		"......KKLMMMMmKK......",
		"...KKLLMMMMMMMMmmKK...",
		"....KKKmmmmmmmmKKK....",
		"......KsSssssSsK......",
		"......KsKssssKsK......",
		"......KssssSsssK......",
		"......KsBBBBBBsK......",
		"......KBBBKKBBBK......",
		".......KBBBBBBK.......",
		"........KBBBBK........",
		"....KrvrKMMMMKrvrK....",
		"...KrvrvKLMMmKvrvrK...",
		"..KrvrvrKLMMmKrvrvrK..",
		"..KrvrvrKLMMmKrvrvrK..",
		".KrvrvrvKKLmKKvrvrvrK.",
		".KrvrvrvrKKKKrvrvrvrK.",
		".KrvrvrvrvrvrvrvrvrvK.",
		".KrvrvrvrvrvrvrvrvrvK.",
	],
	Generals.Kind.BARBICAN_WARDEN: [
		"......................",
		"......................",
		"........KKKKKK........",
		".......KLMMMMmK.......",
		"....KKKLMMMMMMmKKK....",
		"....KmmmmmmmmmmmmK....",
		"......KsSssssSsK......",
		"......KsKssssKsK......",
		"......KssssSsssK......",
		"......KgGGGGGGgK......",
		"......KGGGKKGGGK......",
		".......KGGGGGGK.......",
		"........KgGGgK........",
		".....KKKLMMMMmKKK.....",
		"....KvVKLMMMMmKVvK....",
		"...KvVVKKmmmmKKVVvK...",
		"..KvVVVVKKKKKKVVVVvK..",
		"..KvVVVVVVKLKVVVVVvK..",
		".KvVVVVVVKLKLKVVVVVvK.",
		".KvVVVVVVVKLKVVVVVVvK.",
		".KvVVVVVVVKLKVVVVVVvK.",
		".KvVVVVVVVKLLKVVVVVvK.",
	],
}

## Puste miejsce na ekranie wyboru władcy: szara sylwetka głowy i ramion.
const LOCKED_PATTERN: Array[String] = [
	"......................",
	"......................",
	"......................",
	"......................",
	".........xxxx.........",
	"........xxxxxx........",
	".......xxxxxxxx.......",
	".......xxxxxxxx.......",
	".......xxxxxxxx.......",
	".......xxxxxxxx.......",
	"........xxxxxx........",
	".........xxxx.........",
	"..........xx..........",
	".......xxxxxxxx.......",
	".....xxxxxxxxxxxx.....",
	"....xxxxxxxxxxxxxx....",
	"...xxxxxxxxxxxxxxxx...",
	"...xxxxxxxxxxxxxxxx...",
	"..xxxxxxxxxxxxxxxxxx..",
	"..xxxxxxxxxxxxxxxxxx..",
	"..xxxxxxxxxxxxxxxxxx..",
	"..xxxxxxxxxxxxxxxxxx..",
]
## Legenda władców sezonowych: legenda generałów i dwa odcienie złota (y ciemne, Y jasne, T łańcuch).
static var seasonal_legend: Dictionary = _seasonal_legend()
## Legenda wikingów (#1212): legenda władców sezonowych, rude warkocze, skóra i morski płaszcz.
static var viking_legend: Dictionary = _viking_legend()

## Klucz portretu generała w cache (id władców to słowa, więc się nie pokrywają).
const GENERAL_KEY := "_general_%d"
## Klucz pustego miejsca w cache (żaden władca nie ma takiego id).
const LOCKED_KEY := "_locked"

static var _cache: Dictionary[String, ImageTexture] = {}


## Obraz portretu: wzór w kole o średnicy SIZE, pierścień i obrys na brzegu, poza kołem przezroczysto.
static func ruler_image(ruler_id: String) -> Image:
	var id := ruler_id if PATTERNS.has(ruler_id) else Rulers.DEFAULT
	return _circle(PATTERNS[id], ruler_legend(id), Palette.WATER[1], Palette.THATCH[1])


## Znaki wzoru władcy `id` i ich kolory.
static func ruler_legend(id: String) -> Dictionary:
	if Rulers.is_viking(id):
		return viking_legend
	return seasonal_legend if Rulers.is_seasonal(id) else LEGEND


static func _seasonal_legend() -> Dictionary:
	var out: Dictionary = GENERAL_LEGEND.duplicate()
	out["y"] = Palette.THATCH[1]
	out["Y"] = Palette.THATCH[0]
	out["T"] = Palette.THATCH[2]
	return out


static func _viking_legend() -> Dictionary:
	var out: Dictionary = _seasonal_legend()
	out["q"] = Palette.ROOF_TILE_RED[2]
	out["Q"] = Palette.AGE_IV_ACCENT
	out["z"] = Palette.TRAP
	out["k"] = Palette.TIMBER[1]
	out["v"] = Palette.WATER[0]
	out["V"] = Palette.AGE_II_ACCENT
	return out


## Portret generała `kind`: srebrny pierścień, tło według głównej specjalizacji. Unikalny (#826): złoty pierścień
## i legenda ze złotem, jak władcy sezonowi. Nieznany rodzaj: Wódz.
static func general_image(kind: int) -> Image:
	var k := kind if GENERAL_PATTERNS.has(kind) else Generals.Kind.CHIEF
	var back := Palette.GENERAL_BACKS[Generals.specs(k)[0]]
	if Generals.is_unique(k):
		return _circle(GENERAL_PATTERNS[k], seasonal_legend, back, Palette.THATCH[1])
	return _circle(GENERAL_PATTERNS[k], GENERAL_LEGEND, back, Palette.GENERAL_RING)


## Szare puste miejsce na władcę (bez złotego pierścienia).
static func locked_image() -> Image:
	return _circle(LOCKED_PATTERN, {"x": Palette.LOCKED[1]}, Palette.LOCKED[0], Palette.LOCKED[0])


## Wzór w kole: tło `back`, pierścień `ring`, obrys WOOD[0], poza kołem przezroczysto.
static func _circle(rows: Array, legend: Dictionary, back: Color, ring: Color) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var c := (SIZE - 1) / 2.0
	for y in SIZE:
		var row: String = rows[y]
		for x in SIZE:
			var d := Vector2(x - c, y - c).length()
			if d > c + 0.5:
				continue
			var col: Color = back
			if d > c - 0.5:
				col = Palette.WOOD[0]
			elif d > c - 1.5:
				col = ring
			elif legend.has(row[x]):
				col = legend[row[x]]
			img.set_pixel(x, y, col)
	return img


static func ruler_texture(ruler_id: String) -> ImageTexture:
	if not _cache.has(ruler_id):
		_cache[ruler_id] = ImageTexture.create_from_image(ruler_image(ruler_id))
	return _cache[ruler_id]


static func locked_texture() -> ImageTexture:
	if not _cache.has(LOCKED_KEY):
		_cache[LOCKED_KEY] = ImageTexture.create_from_image(locked_image())
	return _cache[LOCKED_KEY]


static func general_texture(kind: int) -> ImageTexture:
	var key := GENERAL_KEY % kind
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(general_image(kind))
	return _cache[key]
