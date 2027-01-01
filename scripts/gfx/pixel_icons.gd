class_name PixelIcons
extends RefCounted
## Ikony surowców, towarów i klas jednostek zapisane w kodzie jako wzory znaków (bez plików graficznych).
## Surowce mają 7×7 z obrysem WOOD[0] (#488), w kolejności EconomyConfig.Res: drewno (dwa bale),
## kamień, żywność (jabłko), złoto (moneta). Towary, klasy i jednostki mają 5×5 z cieniowaniem:
## jasna strona u góry z lewej, ciemna u dołu z prawej, stal w szarościach STONE.
## Klasy (#87) w kolejności RecruitmentConfig.UnitClass: lekka (topór), ciężka (tarcza z umbem),
## strzelecka (łuk ze strzałą), szybka (podkowa), specjalna (płomień).
## Jednostki (#309) mają własne ikony (UNITS), żeby jednostki tej samej klasy (Chłop, Topornik,
## Oszczepnik, Włócznik) dało się odróżnić. Ikona klasy zostaje dla zwiadu, który zna tylko klasę.
## Atlas wszystkich ikon powstaje raz, przy pierwszym użyciu, i jest trzymany w cache.

const SIZE := 5
## Rozmiar ikon surowców (w tekście i na pasku surowców).
const RES_SIZE := 7

## Legenda wzorów: znak → kolor palety. '.' to przezroczystość.
const LEGEND := {
	"k": Palette.WOOD[0], "m": Palette.WOOD[1], "w": Palette.WOOD[2], "l": Palette.WOOD[3],
	"s": Palette.WATER[0], "S": Palette.WATER[1], "L": Palette.WATER[2],
	"a": Palette.ACCENT, "g": Palette.GRASS[3], "G": Palette.GRASS[1],
	"t": Palette.THATCH[1], "T": Palette.THATCH[2], "y": Palette.THATCH[0],
	"e": Palette.STONE[0], "E": Palette.STONE[1], "f": Palette.STONE[2],
	"r": Palette.ROOF_TILE_RED[1], "R": Palette.ROOF_TILE_RED[2],
	"i": Palette.INK, "x": Palette.SHADOW, "o": Palette.TRAP, "v": Palette.AGE_V_ACCENT,
	"n": Palette.AGE_VI_ACCENT,
}

## Pułapki 6×6 na mapie planu (#673) w kolejności TrapConfig: wilczy dół (kołki w jamie), kolczatka
## (dwie kolczatki), zrzucane kłody (stos bali), płonące strzały (strzała z ogniem), wrząca smoła (kocioł
## z parą). Mieszczą się w kratce 8×8 w ramce 1 px.
const TRAP_SIZE := 6
const TRAPS: Array = [
	["l.l.l.", "l.l.l.", "kkkkkk", "kxxxxk", "kxxxxk", ".kkkk."],
	["f...f.", ".E.E..", "..f...", ".E.E.f", "f...E.", "....f."],
	["kmmmmw", "llllll", "kmmmmw", "llllll", "kmmmmw", "llllll"],
	["....oT", "...aoa", "..l.a.", ".l....", "l.....", "......"],
	["t..t..", ".t..t.", "kxxxxk", "kmmmmk", ".kmmk.", "..kk.."],
]

const RESOURCES: Array = [
	["kkkkkk.", "Twwwwmk", "lmmmmmk", "kkkkkkk", ".Twwwwk", ".lmmmmk", ".kkkkkk"],
	["...kkk.", ".kkfEEk", "kfEEEek", "kEEEeek", "kEEeeek", ".keeeek", "..kkkk."],
	["...mg..", ".kkmkk.", "kaiaaak", "kaaaaak", "kaaaaRk", ".kaaRk.", "..kkk.."],
	["..kkk..", ".kTTtk.", "kTiTttk", "kTTttyk", "kTttyyk", ".ktyyk.", "..kkk.."],
]

const CLASSES: Array = [
	[".fEm.", "fEEm.", ".Eew.", "...w.", "...k."],
	[".lww.", "lwwwm", "wwfem", "wwwmk", ".mkk."],
	["..lt.", ".l.t.", "fwmmt", ".w.t.", "..mt."],
	["fE.Ee", "f...e", "f...e", "fE.Ee", ".Eee."],
	["..a..", ".aa.a", ".aTa.", "aTTta", ".rar."],
]

## Ikony jednostek 5×5 w kolejności UnitTypes.Unit (#309): topornik (topór), oszczepnik (dwa
## oszczepy), łucznik (łuk ze strzałą), tarczownik (tarcza z umbem), podpalacz (płomień), tropiciel
## (ślady stóp), jeździec (podkowa), włócznik (włócznia z grotem), drużynnik (hełm z nosalem),
## strzelec z łukiem refleksyjnym (łuk z wygiętymi końcami), kopijnik (kopia z proporcem), taran
## (belka z okuciem na kołach), kopacz (łopata), chłop (widły), zwiadowca (oko), wóz (wóz z workiem),
## pawężnik (prostokątna pawęż z pasem, #466), halabardnik (drzewce z toporem i szpicem, #466)
## kusznik (kusza z łęczyskiem w poprzek łoża, #467), puklerznik (okrągły puklerz z umbem i miecz, #468),
## cieśla (młotek), drabiniarz (drabina) i kot (daszek z mokrych skór na kołach), #105, a artyleria (#105 PR (b)):
## balista (łuk na łożu z bełtem), perriera (ramię z procą), mangonela (ramię z łyżką na ramie) i trebusz
## (wysokie ramię z przeciwwagą), wieża oblężnicza (wysoka wieża z mostkiem na kołach) i górnik (kilof), #105 PR (c),
## pikinier (długa pika przez napierśnik) i hakownik (pozioma lufa z hakiem i kolbą), #622, drab (żelazny topór
## nad głową i krok w biegu), #623, ogniomistrz (garnek z prochem i smołą w płomieniu), #625, a działa (#626):
## taraśnica (krótka lufa na lekkim łożu), kolubryna (długa lufa na łożu z kołami) i bombarda (gruba lufa z wylotem
## na ciężkim łożu), oraz wóz bojowy (wysoka ściana z desek ze strzelnicą i lufą nad burtą, na kołach), #627, rycerz
## konny (garnczkowy hełm ze szparą i czerwonym pióropuszem), #469, harcownik (oszczep wbity w podkowę), #817, hajduk
## (szabla skrzyżowana z rusznicą, fioletowa rękojeść i dłonie epoki V), #961, gwardzista (partyzana z bocznymi
## ostrzami obok kirysu z fioletowym pasem epoki V), #962, muszkieter (kapelusz z fioletowym piórem epoki V nad
## poziomym muszkietem), #963, strzelec wyborowy (celownik z fioletowym środkiem epoki V), #964, cyrulik (biały krzyż
## na zielonym tle), #470, oraz piechota epoki VI z granatem mundurów (#1087): fizylier (czako nad karabinem z bagnetem),
## woltyżer (zielony pióropusz i ukośny karabin) i grenadier (bermyca i granat z lontem). Artyleria epoki VI (#1089):
## działo 12-funtowe (gruba lufa na wielkim kole), haubica (krótka lufa w górę), artyleria konna (głowa konia przed
## działem) i rakieta (głowica na kiju, iskry pod nią). Strzelec konny (#624): kusza nad podkową. Husarz (#1254): skrzydło
## z piór za jeźdźcem, kopia z proporcem i nogi konia. Rajtar (#965): dwa pistolety z fioletowym zamkiem epoki V
## nad podkową. Dragon (#1255): fioletowe pióro epoki V nad muszkietem i podkową; pieszy Dragon ma osobną ikonę
## (DISMOUNTED_DRAGOON). Artyleria epoki V (#1260): moździerz (krótka, gruba lufa pionowo na drewnianym łożu, fioletowa
## obręcz epoki V) i kartauna (najgrubsza lufa z fioletową obręczą na łożu i dwóch kołach).
## Saper (#1261): skrzyżowane kilof i łopata z fioletowym uchwytem. Petardier (#1262): petarda z tlącym się
## lontem i fioletową obręczą na desce. Jazda epoki VI (#1088): ułan (granatowa rogatywka i lanca z proporcem nad podkową)
## i kirasjer (hełm z czerwoną kitą nad stalowym kirysem z granatowymi rękawami). Dobosz (#1091): dwie pałeczki nad bębnem
## z granatowym kadłubem. Inżynieria epoki VI (#1090): minier (beczka prochu z granatową obręczą i tlącym się lontem)
## i pontonier (pomost z desek na dwóch granatowych łodziach nad wodą).
const UNITS: Array = [
	[".fEm.", "fEEm.", ".Eem.", "...w.", "...k."],
	["..f.f", ".l.l.", "l.l..", ".m...", "m...."],
	["..lt.", ".l.t.", "fwmmt", ".w.t.", "..mt."],
	[".lww.", "lwwwm", "wwfem", "wwwmk", ".mkk."],
	["..a..", ".aa.a", ".aTa.", "aTTta", ".rar."],
	["ii...", "ii.ii", "...ii", "ii...", "ii..."],
	["fE.Ee", "f...e", "f...e", "fE.Ee", ".Eee."],
	["..f..", ".fEe.", "..l..", "..w..", "..m.."],
	[".fEE.", "fEEEe", "fEeEe", "E.e.e", "E...e"],
	["Tt.t.", "..Tt.", "mwwlf", "..ty.", "ty.y."],
	["....f", "aaal.", "rRw..", ".w...", "m...."],
	[".....", "lwwwf", "mmmme", ".k.k.", "....."],
	["..l..", "..w..", ".fEe.", ".Eee.", "..e.."],
	["f.E.e", "f.E.e", "fEEEe", "..l..", "..m.."],
	[".....", ".iii.", "iLkLi", ".iii.", "....."],
	[".Tt..", "ltyww", "wwwwm", ".k.k.", "....."],
	["lwawm", "lwawm", "laaam", "wwamk", ".mmk."],
	["..f..", "fElE.", "Eew..", "..w..", "..m.."],
	["fEwEe", "f.l.e", ".iwi.", "..w..", "..k.."],
	["...f.", ".l.E.", "lfmE.", ".mkkk", "...w."],
	[".fEe.", ".fEEe", "..l..", "..w..", "..m.."],
	["l...m", "lwwwm", "l...m", "lwwwm", "l...m"],
	[".....", "..T..", ".Tty.", "lwwwm", "k.k.k"],
	["l...m", ".lfw.", "lwfwm", "..f..", ".k.k."],
	["....E", "...l.", "..w..", ".lwm.", "k...k"],
	["Ee...", ".l...", "..w..", "lwwwm", "k...k"],
	["E....", ".l...", "..wf.", "lwwEm", "k...k"],
	[".lwm.", ".lwmE", ".lwm.", ".lwm.", ".k.k."],
	["fEEe.", "...l.", "..w..", ".w...", "m...."],
	["....f", "...l.", "fEwEe", ".mEe.", "m.e.."],
	[".....", "fEEww", "..fmm", "....m", "....."],
	["fEE..", "fEm..", "..m..", ".em..", "e..m."],
	["..a..", ".aTa.", ".kxk.", "kxxxk", ".kkk."],
	[".....", ".eEEf", "lwmm.", "k.k..", "....."],
	[".....", "eEEEf", ".lwm.", ".k.k.", "....."],
	[".eEe.", "eiiie", "eEEEe", "kmmmk", "k...k"],
	["fEEe.", "lwwwm", "lwfwm", "lwwwm", "k...k"],
	["..r..", ".fEe.", "fiiie", "fEEEe", ".Eee."],
	["...f.", "..l..", "fl.Ee", "f...e", ".Eee."],
	["f...E", ".f.E.", "..v..", ".m.l.", "k...v"],
	["fEf..", ".E...", ".wfEe", ".wEve", ".m.e."],
	["...v.", ".iiv.", "iiiii", "fEEEw", "...wm"],
	[".EvE.", "E...E", "v.v.v", "E...E", ".EvE."],
	["GgiGG", "ggigG", "iiiii", "GgigG", "GGiGG"],
	[".nnn.", ".nfn.", ".iii.", "fEEEw", "...wm"],
	["g...f", "nn.E.", "nnE..", ".wmn.", "w..n."],
	["iii..", "iii.a", "nfn.m", "...Ee", "...ee"],
	["EEEEf", "eeeen", ".kkk.", ".kwkm", ".kkk."],
	["...Ef", "..EEE", ".nEe.", ".kwk.", "mkkk."],
	["T....", "TTt..", "y.eEf", "y.nkm", "y..k."],
	["...nf", "..nEn", "..w..", "aw...", "raa.."],
	["..k..", ".fif.", ".fGf.", "fEkif", "fEkif"],
	["fEwEe", "f.w.e", "..k..", "fE.Ee", ".Eee."],
	["fe..r", "ff.l.", "fElv.", "fEEe.", ".k.k."],
	["fEv.v", "..wfE", "..k..", "fE.Ee", ".Eee."],
	["v....", "fEEEw", "...wm", "fE.Ee", ".Eee."],
	[".iii.", "fEEEe", ".vvv.", "lEEem", "wmmmk"],
	["EEvEf", "EEvEi", "eevee", "lwwmm", "kk.kk"],
	["fEE.v", "..wv.", ".wlw.", "w..wE", "..eEE"],
	["...oi", ".fEi.", "fEEe.", "vvvvv", "wllwm"],
	["nnn.f", ".n.rl", "iiinl", "fE.Ee", ".Eee."],
	["..rr.", ".fEr.", "nfEEn", "nEEen", ".eEe."],
	["l...l", ".l.l.", "iiiii", "nTnTn", "wwwww"],
	["...oT", "..f..", ".lwm.", ".nnn.", ".lwm."],
	["lwlwl", "mmmmm", ".n.n.", "LSLSL", "....."],
]

## Pieszy Dragon (#1255, ADR 0206): po zsiadnięciu odznaka oddziału pokazuje muszkiet nad butami zamiast podkowy.
const DISMOUNTED_DRAGOON: Array = ["v....", "fEEEw", "...wm", ".i.i.", "ii.ii"]

## Ikony jednostek u wikinga (#1214, ADR 0192, makiety z #1210), jednostki jak w UnitLook.VIKING_NAMES: Karl (siekierka),
## Berserk (głowa niedźwiedzia), Dreng (skrzyżowane oszczepy), Hirdman (okrągła tarcza w dwóch barwach), Wiking (hełm
## z okularami), Huskarl (topór brodaty) i Wareg (dwuostrzowy topór ze złotem).
const VIKING_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.PEASANT: ["f.e..", "fEl..", "fE.l.", "...w.", "....m"],
	UnitTypes.Unit.AXE_WARRIOR: ["w...m", "lwwwm", "wxwxm", ".wkm.", ".f.f."],
	UnitTypes.Unit.JAVELINEER: ["f...f", ".l.l.", "..w..", ".l.l.", "m...m"],
	UnitTypes.Unit.SHIELDBEARER: [".aaf.", "aafff", "aEfEa", "fffaa", ".faa."],
	UnitTypes.Unit.SPEARMAN: [".fEe.", "fEEEe", "ExExe", "fEEEe", ".a.a."],
	UnitTypes.Unit.GAMBESON_WARRIOR: ["fEE..", "fEEl.", "fEEl.", "fE.l.", "...m."],
	UnitTypes.Unit.HALBERDIER: ["f.T.f", "fEtEf", "f.l.f", "..w..", "..m.."],
}
## Ikony jednostek Mieszka I (#1354, ADR 0238, makiety z #270), jak w UnitLook.MIESZKO_NAMES: Woj (biało-czerwona tarcza
## w kształcie migdała), Konny woj (głowa konia), Pancerny (hełm ze złotym czubkiem i kolczugą) i Witeź
## (kopia z proporcem).
const MIESZKO_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.AXE_WARRIOR: ["iiaaa", "iiTaa", "iiaaa", ".iaa.", "..a.."],
	UnitTypes.Unit.RIDER: ["..l.l", ".lwwm", "lwxwm", "ww.wm", "..wwm"],
	UnitTypes.Unit.GAMBESON_WARRIOR: ["..T..", ".fEe.", "tTTTt", "ExExE", "eEeEe"],
	UnitTypes.Unit.LANCER: ["f.aaa", ".laa.", "..l..", "...l.", "....m"],
}
## Ikony jednostek Jana III, jak w UnitLook.JAN_NAMES: Wybraniec (berdysz), Janczar (biały kaftan z czerwonym pasem),
## Drabant (partyzana z szarfą) i Arkebuzer (arkebuz z zamkiem).
const JAN_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.MERCENARY: [".ffw.", "ffEw.", "fE.w.", ".f.w.", "...m."],
	UnitTypes.Unit.MUSKETEER: [".iiT.", ".iif.", "aaaaa", ".i..f", "....f"],
	UnitTypes.Unit.GUARDSMAN: ["..T..", ".TtT.", "a.l.a", ".al..", "..m.."],
	UnitTypes.Unit.REITER: ["E....", ".E.T.", "..Ew.", "..wlm", "...mm"],
}
## Ikony jednostek Saladyna (#1409, ADR 0250, makiety z #1404), jak w UnitLook.SALADYN_NAMES: Beduin (wielbłąd), Mameluk
## (szabla ze złotą rękojeścią), Nabbal (krótki łuk refleksyjny ze strzałą) i Faris (spiczasty hełm z zawojem i kolczugą).
const SALADYN_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.RIDER: ["...lw", ".l.l.", "lllm.", "lwlm.", "l..m."],
	UnitTypes.Unit.GAMBESON_WARRIOR: ["...f.", "..ff.", ".fE..", "TE...", "mT..."],
	UnitTypes.Unit.REFLEX_ARCHER: ["mw...", "..wt.", "lllfE", "..wt.", "mw..."],
	UnitTypes.Unit.LANCER: ["..T..", ".fEe.", "iifii", "ixlxi", "EeEeE"],
}
## Ikony jednostek Al-Mansura, jak w UnitLook.MANSUR_NAMES: Andaluz (ukośny arkebuz ze złotym zamkiem), Spahis (głowa konia
## z zieloną uzdą), Arma (skrzyżowane muszkiety) i Mechazni (partyzana z zieloną chustą).
const MANSUR_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.ARQUEBUSIER: ["....f", "..Ef.", ".TEw.", "ww...", "m...."],
	UnitTypes.Unit.MOUNTED_CROSSBOWMAN: ["..l.l", ".lwwm", "lwxwm", "gG.wm", "..GGm"],
	UnitTypes.Unit.MUSKETEER: ["f...f", ".E.E.", "..T..", ".w.w.", "ww.ww"],
	UnitTypes.Unit.GUARDSMAN: ["..f..", ".fEe.", "ggl..", "gGl..", "..m.."],
}
## Ikony jednostek de Molaya (#1431, ADR 0252, makiety z #1426), jak w UnitLook.MOLAY_NAMES: Giermek (miecz), Turkopol
## (włócznia w podkowie), Serwient (hełm z rondem) i Brat rycerz (biały hełm z czerwonym krzyżem).
const MOLAY_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.AXE_WARRIOR: ["..f..", "..f..", ".TTT.", "..m..", "..T.."],
	UnitTypes.Unit.RIDER: [".EfE.", "EfffE", "E.l.E", "E.l.E", "f.i.f"],
	UnitTypes.Unit.GAMBESON_WARRIOR: [".fEe.", "fEEEe", "fffee", ".m.m.", ".mmm."],
	UnitTypes.Unit.LANCER: ["ffffE", "xxfxx", "faaaE", "ffafE", ".faE."],
}
## Ikony jednostek von Jungingena, jak w UnitLook.JUNGINGEN_NAMES: Knecht (włócznia i tarcza z krzyżem), Półbrat (szara tarcza
## z półkrzyżem), Rycerz zakonny (biała tarcza z czarnym krzyżem) i Zaciężny (długi miecz na ukos).
const JUNGINGEN_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.AXE_WARRIOR: ["f..ii", "fl.xi", ".lxxx", "..lxi", "..lii"],
	UnitTypes.Unit.GAMBESON_WARRIOR: ["eEEEe", "ExxxE", "EExEE", "EExEE", ".EEE."],
	UnitTypes.Unit.KNIGHT: ["iixii", "iixii", "xxxxx", "iixii", ".ixi."],
	UnitTypes.Unit.MERCENARY: ["....f", "T..f.", ".Tf..", ".mT..", "m..T."],
}
## Ikony jednostek Nobunagi (#1455, ADR 0254), jak w UnitLook.NOBUNAGA_NAMES: Ashigaru (słomiany kapelusz i włócznia),
## Samuraj (hełm z rogami), Konny samuraj (czerwona chorągiewka w podkowie) i Teppo (rusznica na ukos z tlącym się lontem).
const NOBUNAGA_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.SPEARMAN: ["..T.f", ".TTtl", "TTttt", ".ll.l", ".aa.l"],
	UnitTypes.Unit.GAMBESON_WARRIOR: ["T...T", ".TaT.", "aaaaa", "x.l.x", "xaaax"],
	UnitTypes.Unit.LANCER: [".EfE.", "EaaaE", "Ealaf", "E.l.E", "f.l.f"],
	UnitTypes.Unit.ARQUEBUSIER: ["....E", "..oE.", "..Ek.", ".kk..", "kk..."],
}
## Ikony jednostek Ieyasu, jak w UnitLook.IEYASU_NAMES: Ashigaru (słomiany kapelusz z przodu), Nagae-yari (dwie bardzo długie
## włócznie), Hatamoto (granatowy hełm z wysokimi rogami) i Teppo (pozioma rusznica z lontem).
const IEYASU_UNITS: Dictionary[int, Array] = {
	UnitTypes.Unit.MERCENARY: ["..T..", ".TtT.", "TtttT", ".lll.", ".sss."],
	UnitTypes.Unit.PIKEMAN: ["f..f.", "l..l.", "l..l.", "lSSlS", "l..l."],
	UnitTypes.Unit.GUARDSMAN: ["T...T", "T.T.T", ".SSS.", "SSSSS", "s.l.s"],
	UnitTypes.Unit.MUSKETEER: [".o...", "EEEEk", ".mmkk", "...kk", "....k"],
}
## Władca → ikony jego jednostek, te same klucze co w UnitLook.RULER_NAMES.
const RULER_UNITS: Dictionary[String, Dictionary] = {
	Rulers.JARL: VIKING_UNITS,
	Rulers.KONUNG: VIKING_UNITS,
	Rulers.MIESZKO: MIESZKO_UNITS,
	Rulers.JAN: JAN_UNITS,
	Rulers.SALADYN: SALADYN_UNITS,
	Rulers.MANSUR: MANSUR_UNITS,
	Rulers.MOLAY: MOLAY_UNITS,
	Rulers.JUNGINGEN: JUNGINGEN_UNITS,
	Rulers.NOBUNAGA: NOBUNAGA_UNITS,
	Rulers.IEYASU: IEYASU_UNITS,
}

## Towary 5×5 w kolejności GoodsConfig.Good (pasek zapasu zbrojowni w Wojsku): surowe skóry,
## wyprawiona skóra, kość, ścięgna, pióra, len, zbroja skórzana, przeszywanica, tarcza, mokre skóry,
## włócznia, oszczep, kopia, topór kamienny, cięciwa, łuk, łuk refleksyjny, strzały, siodło,
## uprząż, smoła, koń, węgiel drzewny (grudy) i żelazo (sztaba), #462, miecz i halabarda, #463,
## kolczuga (plecionka z rękawami) i zbroja płytowa (napierśnik z hełmem), #464, kusza (łuczysko na łożu)
## i bełty (dwa krótkie bełty z grotami), #465, oraz hakownica (ukośna lufa na drewnianym łożu z hakiem), #620,
## topór żelazny (szeroki stalowy obuch), pika (długie drzewce z małym grotem), napierśnik (stalowy pancerz
## tułowia bez hełmu) i kule (trzy stalowe kule), #621, proch (beczułka z lontem i iskrą), #616,
## puklerz żelazny (okrągła stalowa tarcza z ciemnym umbem), #534, lina (zwój skręconego lnu), #819, kirys
## (stalowy napierśnik z fioletowym pasem epoki V) i partyzana (drzewce z szerokim grotem i bocznymi ostrzami), #962,
## muszkiet (długa ukośna lufa z wyciorem i fioletowym zamkiem epoki V na drewnianej kolbie), #963, oraz gwintówka
## (pozioma lufa z lunetą i fioletowym zamkiem epoki V nad drewnianą kolbą), #964, zioła (pęk liści przewiązany sznurkiem)
## i opatrunek (zwój lnianego płótna z odwiniętym końcem), #470, a karabin (ukośna lufa z bagnetem i granatowym zamkiem
## epoki VI) i granat (stalowa kula z granatowym pasem i lontem), #1087, oraz pistolet (krótka lufa z fioletowym
## kołem zamka epoki V nad zagiętą kolbą), #965, i bęben (jasna membrana na granatowym kadłubie ze sznurami), #1091.
const GOODS: Array = [
	["l...m", "lllwm", ".lwm.", "lwwwm", "l...m"],
	["lwww.", "lllwm", "wllwm", "wwwwm", ".mmmm"],
	["iE...", "iiE..", "..i..", "..iiE", "...Ei"],
	["Tt...", "..T..", ".t...", "..T..", "...tT"],
	["...if", "..iif", ".iiE.", ".iE..", "w...."],
	["T.t.T", ".g.g.", ".gGg.", "..g..", "..G.."],
	["lw.wm", "lwwwm", ".lkm.", ".lwm.", ".wwm."],
	["TT.Tt", "TTTTt", ".TtT.", ".tTt.", ".TtT."],
	[".lwm.", "lwwwm", "lwfem", "wwwmk", ".mmk."],
	["L...S", "LLLSs", ".LSs.", "LSSSs", "L...s"],
	["...fE", "...Ee", "..l..", ".w...", "m...."],
	["..f.f", ".l.l.", "w.w..", ".t...", "t...."],
	["..f..", "..laa", "..wR.", "..w..", "..m.."],
	[".fEw.", "fEEw.", ".Eew.", "...w.", "...m."],
	[".TTt.", "T...t", "T.T.t", "T...t", ".ttt."],
	["..li.", ".l.i.", "w..i.", ".w.i.", "..mi."],
	[".TTi.", "T..i.", "T..i.", "t..i.", ".tti."],
	["f.f.f", "l.l.l", "w.w.w", "m.m.m", "a.a.a"],
	["l...w", "llwwm", ".lwm.", ".k.k.", ".f.f."],
	["l...m", ".l.m.", "..f..", ".w.m.", "w...m"],
	["..a..", "l.T.m", "lkkkm", "lwwwm", ".wmm."],
	[".lwm.", "liwwm", "lw.wm", "l..wm", "...wm"],
	[".ek..", "kmkk.", ".kkek", "kkmkk", ".kkk."],
	[".....", ".ffEE", "fEEEe", "Eeeek", "....."],
	["....f", "...fe", ".kf..", ".mk..", "w...."],
	["...ef", "..kEf", ".m...", "w....", "....."],
	["fEfEE", "EfEEe", ".EeE.", ".eEe.", ".EeE."],
	[".fEE.", "..e..", "fEEEe", ".fEe.", ".Eee."],
	["fEEEe", ".tlt.", "..w..", "..w..", ".mk.."],
	[".f.f.", ".l.l.", ".w.w.", ".m.m.", "tT.tT"],
	["....f", "...E.", "..E..", ".wme.", "wm..."],
	["fEE..", "fEEe.", ".Eew.", "...w.", "...m."],
	["...fE", "...lf", "..w..", ".w...", "m...."],
	["fE.Ee", "fEEEe", "fEEEe", ".fEe.", "..e.."],
	["fE...", "Ee.fE", "...Ee", ".fE..", ".Ee.."],
	["...a.", ".kmi.", "kwwmk", "kmwmk", ".kkk."],
	[".fEe.", "fEEEe", "EEiEe", "eEEEe", ".eee."],
	[".tTt.", "tTyTt", "Ty.yT", "tTyTt", ".tTt."],
	["f...e", "fEEEe", "fEvEe", ".EEe.", ".eve."],
	["..fE.", ".fEEf", "..wf.", ".w...", "m...."],
	["....f", "..fE.", "..v..", ".wm..", "wmm.."],
	["..ii.", "fEEEv", "...wm", "....m", "....."],
	["g.g.G", ".gGg.", "g.G.G", ".mmm.", "..G.."],
	[".iii.", "ifEfi", "iEiEi", "ifEfe", ".iiii"],
	["....f", "...fE", "..E..", ".nm..", "wmm.."],
	["...a.", "..m..", ".eEe.", "ennne", ".eee."],
	["..i..", ".iTi.", "iTiTi", "lwwwm", ".mmm."],
	[".....", "fEEvw", "...vm", "...wm", "...mm"],
	[".iii.", "wiiiw", "nTnTn", "nnTnn", ".www."],
]

## Ikony 7×7 głównej kolumny HUD-u (#150), w kolejności Hud.column_targets(false): Buduj (młotek),
## Badania (księga), Wojsko (hełm z nosalem), Obrona (tarcza), Kolejka (klepsydra), Ustawienia
## (zębatka, #177). Oblężenie i Atak są na karcie Strażnicy.
const MENU_SIZE := 7
const MENU: Array = [
	[".LLLLL.", ".LLLLL.", "...l...", "...w...", "...w...", "...w...", "...k..."],
	[".......", "TTT.TTT", "TiT.TiT", "TTTkTTT", "TiTkTiT", "TTTkTTT", ".mmmmm."],
	["...a...", "..LLL..", ".LLLLL.", ".LLLLL.", ".LsLsL.", ".L.L.L.", "......."],
	[".mmmmm.", "mwwawwm", "mwwawwm", "mwaaawm", ".mwawm.", "..mwm..", "...m..."],
	["lllllll", ".TTTTT.", "..TTT..", "...T...", "..T.T..", ".TTTTT.", "lllllll"],
	["..i.i..", ".iiiii.", "iii.iii", "ii...ii", "iii.iii", ".iiiii.", "..i.i.."],
]

## Ikony 12×12 kolumny HUD-u w ramkach epok (#673, ADR 0065), w kolejności MENU: Buduj (młotek), Badania
## (otwarta księga), Wojsko (hełm z nosalem), Obrona (tarcza z krzyżem), Kolejka (klepsydra), Ustawienia
## (zębatka). Obrys SHADOW albo WOOD[0], 3–4 tony na materiał, światło z lewej góry.
const HUD_MENU_SIZE := 12
const HUD_MENU: Array = [
	["............", ".xxxxxxxx...", "xffEEEEEex..", "xfEEEEEeeex.", "xEeeeeeeex..", ".xxxxlmxx...",
	 ".....lmk....", ".....lmk....", ".....lmk....", ".....lmk....", "....klmmk...", ".....kkk...."],
	["............", ".kkkk..kkkk.", "kTTTTkkTTTtk", "kTwwTtkTwwtk", "kTTTTtkTTTtk", "kTwwTtkTwwtk",
	 "kTTTTtkTTttk", "kTwwTtkTwttk", "kTTTttkTtttk", "kmmmmmwmmmmk", ".kkkkkkkkkk.", "............"],
	[".....xx.....", "....xfEx....", "...xfiEex...", "..xfEEEeex..", "..xfEEEeex..", ".xfEEEEeeex.",
	 ".xraaaaaarx.", ".xEx.Ee.xEx.", ".xEx.Ee.xex.", ".xx..Ee..xx.", ".....xx.....", "............"],
	[".xxxxxxxxxx.", "xfEEEEEEEEex", "xElwwaawwmex", "xElwwaawwmex", "xEaaaaaaaaex", "xEwwwaawwmex",
	 ".xEwwaawmex.", ".xEwwaawmex.", "..xEwaamex..", "...xEaaex...", "....xeex....", ".....xx....."],
	["kllllllllllk", "kwwwwwwwwwmk", ".xLiLLLLLsx.", ".xLTTTTTtsx.", "..xLTTTtsx..", "...xLTtsx...",
	 "...xL.tsx...", "..xL..t.sx..", ".xL..Tt..sx.", ".xLTTTTttsx.", "kwwwwwwwwwmk", "kkkkkkkkkkkk"],
	["....xffx....", "..x.xEEx.x..", ".xfxfEEexex.", "..xEEeeeex..", "xxfEe..eeexx", "xfEe....eeex",
	 "xEEe....eeex", "xxEee..eeexx", "..xeeeeeex..", ".xexeeeexex.", "..x.xeex.x..", "....xxxx...."],
]

## Ikony 12×12 okienek bitwy (#673): miecz (atak) i tarcza (obrona), w stylu HUD_MENU, oraz korona na wstędze
## pierwszego uruchomienia (wybór władcy i nazwy): złota, z obrysem SHADOW i klejnotami na obręczy, oraz list
## z czerwoną woskową pieczęcią na wstędze Poczty.
const BATTLE_SWORD := 0
const BATTLE_SHIELD := 1
const BATTLE_CROWN := 2
const BATTLE_LETTER := 3
const BATTLE: Array = [
	[".........xx.", "........xfix", ".......xfEex", "......xfEex.", ".....xfEex..", ".x..xfEex...",
	 ".xlxfEex....", "..xlwex.....", "..xmlx......", ".xmxxlx.....", "xTx..xx.....", ".x.........."],
	[".xxxxxxxxxx.", "xfEEEEEEEEex", "xElwwaawwmex", "xElwwaawwmex", "xEaaaaaaaaex", "xEwwwaawwmex",
	 ".xEwwaawmex.", ".xEwwaawmex.", "..xEwaamex..", "...xEaaex...", "....xeex....", ".....xx....."],
	["............", ".x...xx...x.", "xTx.xTtx.xtx", "xTx.xTtx.xtx", "xTTxTTTtxTtx", "xTTTTTTTTTtx",
	 "xTTTTTTTTTtx", "xyyyyyyyyyyx", "xTaTTLLTTatx", "xyyyyyyyyyyx", ".xxxxxxxxxx.", "............"],
	["............", "............", "xxxxxxxxxxxx", "xTxyyyyyyxtx", "xTTxyyyyxttx", "xTTTxaaxtttx",
	 "xTTTarratttx", "xTTTxaaxtttx", "xTTTTTttttyx", "xyyyyyyyyyyx", "xxxxxxxxxxxx", "............"],
]

## Ikony 12×12 przycisków akcji (#673), w stylu HUD_MENU, zamiast napisu na przycisku 48×16: Zwiad (oko),
## Planuj (tarcza z mieczem za nią, jak w okienkach bitwy), Wróć (strzała łucznicza grotem w lewo: stalowy grot,
## jasne drzewce w obrysie, czerwone lotki), Kampania (zwój mapy z rolkami po bokach: zielone pola,
## niebieska rzeka i czerwony krzyżyk celu), Statystyki Dworu (#564: trzy słupki wykresu na drewnianej podstawie,
## niebieski, zielony i złoty, rosnące w prawo), Ulepsz na karcie budynku (#770: złota strzała nad kamiennym
## blokiem muru, czyli rozbudowa), Rozbierz (#770: kilof po skosie, stalowy łuk głowy na drewnianym trzonku)
## i Generałowie na karcie Dworu (#770: złota buława hetmańska z żebrami i czerwonym klejnotem; hełm to Wojsko),
## Zamknij na kartach budynków (#770: dwie jasne, heblowane deski zbite na krzyż żelaznym gwoździem, „zabite deskami”),
## a od #758 reszta przycisków kart: Oblężenie (drewniana drabina pod kamiennymi blankami), Wyprawa (czerwony proporzec
## na drzewcu), Ranking (złoty puchar), Sprawdź (lupa w kamiennej oprawie), Domknij (złota kłódka) i Kwatera
## weteranów (kamienny hełm z nosalem i czerwonym pióropuszem). Zniszczenia (#711): kamienny mur z wyrwą.
const ACTION_SCOUT := 0
const ACTION_PLAN := 1
const ACTION_BACK := 2
const ACTION_MAP := 3
const ACTION_STATS := 4
const ACTION_UPGRADE := 5
const ACTION_DEMOLISH := 6
const ACTION_GENERALS := 7
const ACTION_CLOSE := 8
const ACTION_SIEGE := 9
const ACTION_EXPEDITION := 10
const ACTION_RANKING := 11
const ACTION_CHECK := 12
const ACTION_SEAL := 13
const ACTION_VETERANS := 14
const ACTION_DAMAGE := 15
const ACTION: Array = [
	["............", "............", "...xxxxxx...", ".xxiLLLLixx.", "xiiLSSSSsiix", "xiLSSxxSSsix",
	 "xiLSSxiSSsix", "xiisSSSSsiix", ".xxisssssxx.", "...xxxxxx...", "............", "............"],
	[".........xx.", "........xfix", "..xxxxxxxxex", "..xfEaaEexx.", "..xEwaawmx..", ".xxaaaaaax..",
	 ".xxEwaawmx..", "..xxwaamx...", "..xmxaax....", ".xmxxxx.....", "xTx..xx.....", ".x.........."],
	["............", "............", "...x........", "..xfx....xx.", ".xfEexxxxaax", "xfEeeTTTTaax",
	 "xEeeettttaax", ".xEeexxxxaax", "..xex....xx.", "...x........", "............", "............"],
	["............", ".kk......kk.", "kTykkkkkkyTk", "kTyGGTTTLyTk", "kTyGgTTLTyTk", "kTyTTTLTTyTk",
	 "kTyTTLaTayTk", "kTyTLTTaTyTk", "kTyLTTaTayTk", "kTykkkkkkyTk", ".kk......kk.", "............"],
	["............", ".........xx.", "........xTtx", "........xTtx", ".....xx.xTtx", "....xgGxxTtx",
	 "....xgGxxTtx", ".xx.xgGxxTtx", "xLSxxgGxxTtx", "xLSxxgGxxTtx", "xwwwwwwwwwwx", "xxxxxxxxxxxx"],
	[".....xx.....", "....xTtx....", "...xTTtyx...", "..xTTTttyx..", ".xyyyTtyyyx.", "..xxxTtxxx..",
	 "....xTyx....", ".xxxxxxxxxx.", "xfffffffffex", "xEEEExEEEEex", "xEExEEEEEeex", ".xxxxxxxxxx."],
	["....xx......", "...xffx.....", "...xEEfx....", "..xexxEfx...", "...x.xlEfx..", "....xwlxEfx.",
	 "...xwlx.xEfx", "..xwlx..xEEx", ".xwlx..xexx.", "xmwx....x...", "xkmx........", ".xx........."],
	[".....xx.....", "....xiTx....", "...xxTtxx...", "..xTyTtyyx..", ".xTTyTtyTyx.", ".xTTyaatTyx.",
	 ".xTTyaatTyx.", "..xTyTtyyx..", "...xxTyxx...", "....xwmx....", "....xlmx....", "....xkkx...."],
	[".xx......xx.", "xtyx....xTtx", "xTtyx..xTtyx", ".xTyyxxTyyx.", "..xTtyTtyx..", "...xTfEyx...",
	 "...xTEeyx...", "..xTtyTtyx..", ".xTyyxxTyyx.", "xTtyx..xTtyx", ".xxx....xxx.", "............"],
	["xlxm........", "xlwmxfx..xfx", "xl.mxfxxxxfx", "xlwmxfEEEEex", "xl.mxEEeEEex", "xlwmxeeeeeex",
	 "xl.mxfEEeEex", "xlwmxEEEEeex", "xl.mxEeEEeex", "xlwmxeeeeeex", "xl.mxEEEEeex", "xxxxxxxxxxxx"],
	[".xx.........", "xTtx........", ".xlxxxxxx...", ".xlxaaiaax..", ".xlxaaaaaax.", ".xlxaaaaarx.",
	 ".xlxarrrrx..", ".xlxxxxxx...", ".xlx........", ".xmx........", ".xmx........", ".xxx........"],
	["............", "..xxxxxxxx..", "xxxiTTTtyxxx", "xTxTTTTtyxtx", "xTxTTTTtyxtx", ".xxTTTttyxx.",
	 "...xTTtyx...", "....xTyx....", "....xtyx....", "...xxxxxx...", "..xTTTttyx..", "..xxxxxxxx.."],
	["..xxxxx.....", ".xfLLSSx....", "xfLiLSSsx...", "xfLLSSSsx...", "xfSSSSssx...", "xESSSsssx...",
	 ".xEssssxwx..", "..xxxxxlwx..", ".......xlwx.", "........xlwx", ".........xmx", "..........x."],
	["....xxxx....", "...xfEEex...", "..xfx..xex..", "..xEx..xex..", "..xEx..xex..", ".xxxxxxxxxx.",
	 ".xTiTTTttyx.", ".xTTTxxttyx.", ".xTTTxxttyx.", ".xTTttxtyyx.", ".xtttttyyyx.", ".xxxxxxxxxx."],
	[".....xx.....", "....xaax....", "...xxRaxx...", "..xfiEEEex..", ".xfiEEEEeex.", ".xfEEEEEeex.",
	 ".xEEEeEEeex.", ".xxxxEexxxx.", ".xEEx..xeex.", ".xEex..xeex.", "..xx....xx..", "............"],
	["............", "xxx......xxx", "xfx......xfx", "xfxxx....xfx", "xfEex...xxEx", "xxxxxx..xxxx",
	 "xEExEex.xEex", "xEexEexxxEex", "xxxxxxxxxxxx", "xEEexEEexEex", "xEeexEeexeex", "xxxxxxxxxxxx"],
]

## Ikony 12×12 Ustawień (#673), w stylu HUD_MENU (róg z obrysem SHADOW, żeby odcinał się od drewna), w kolejności SETTINGS_*: dźwięk wł. (róg z falami), dźwięk
## wył. (róg z czerwonym krzyżykiem), samouczek (zwój z „?”), powiadomienia (dzwon), konto Google (kształt „G”)
## i Discord (kształt pada), oba w INK bez kolorów marek (paleta), Zacznij od nowa (odwrócona klepsydra), zgłoś
## błąd (zwój z czerwonym „!”), raporty błędów (zwój z wierszami), Wiki (#803: otwarta księga w skórzanej
## oprawie z czerwoną zakładką), Podpowiedzi (#758: dymek z dwiema liniami tekstu i ogonkiem) i Prywatność reklam
## (ADR 0153: niebieska tarcza z dziurką od klucza, światło z lewej).
const SETTINGS_SOUND_ON := 0
const SETTINGS_SOUND_OFF := 1
const SETTINGS_TUTORIAL := 2
const SETTINGS_NOTIFY := 3
const SETTINGS_GOOGLE := 4
const SETTINGS_DISCORD := 5
const SETTINGS_RESET := 6
const SETTINGS_BUG := 7
const SETTINGS_REPORTS := 8
const SETTINGS_WIKI := 9
const SETTINGS_TOOLTIPS := 10
const SETTINGS_PRIVACY := 11
const SETTINGS: Array = [
	["............", "..........i.", "......xxx..i", "xx..xxTTix.i", "xTxxTTTiTxi.", ".xTTTTTTtx.i",
	 "..xxTTtttx.i", "....xxtttx.i", "......xxx.i.", "..........i.", "............", "............"],
	["............", "............", "......xxx...", "xx..xxTTix..", "xTxxTTTiTx..", ".xTTTTTTtx..",
	 "..xxTTtttx..", "....xxtttx..", "......xxxa.a", "..........a.", ".........a.a", "............"],
	["............", ".kkkkkkkkkk.", "kTkTTTTTTTyk", "kTkTkkkkTTyk", ".kkTTTTkTTk.", "..kTTTkkTTk.",
	 "..kTTTkTTTk.", "..kTTTTTTTk.", "..kTTTkTTTk.", ".kkkkkkkkkkk", "kTTTTTTTTTyk", ".kkkkkkkkkk."],
	[".....kk.....", "....kTtk....", "...kTTtyk...", "..kTTttyyk..", "..kTTttyyk..", "..kTttttyk..",
	 ".kTTttttyyk.", ".kTTttttyyk.", "kTTTtttttyyk", "kkkkkkkkkkkk", ".....kyk....", "......k....."],
	["............", "....xxxx....", "..xxiiiixx..", ".xiixxxxiix.", ".xix....xx..", "xiix.xxxxxx.",
	 "xiix.xiiiix.", ".xix.xxxiix.", ".xiixxxxiix.", "..xxiiiixx..", "....xxxx....", "............"],
	["............", "..xx....xx..", ".xiixxxxiix.", ".xiiiiiiiix.", "xiiiiiiiiiix", "xiixxiixxiix",
	 "xiixxiixxiix", "xiiiiiiiiiix", "xiiixiixiiix", ".xiix..xiix.", "..xx....xx..", "............"],
	["kkkkkkkkkkkk", "kwwwwwwwwwmk", ".xLTTTTttsx.", ".xL..Tt..sx.", "..xL..t.sx..", "...xL.tsx...",
	 "...xLTtsx...", "..xLTTTtsx..", ".xLTTTTTtsx.", ".xLiLLLLLsx.", "kwwwwwwwwwmk", "kllllllllllk"],
	["............", ".kkkkkkkkkk.", "kTkTTTTTTTyk", "kTkTTaaTTTyk", ".kkTTaaTTTk.", "..kTTaaTTTk.",
	 "..kTTaaTTTk.", "..kTTTTTTTk.", "..kTTaaTTTk.", ".kkkkkkkkkkk", "kTTTTTTTTTyk", ".kkkkkkkkkk."],
	["............", ".kkkkkkkkkk.", "kTkTTTTTTTyk", "kTkTkkkkkTyk", ".kkTTTTTTTk.", "..kTkkkkkTk.",
	 "..kTTTTTTTk.", "..kTkkkkTTk.", "..kTTTTTTTk.", ".kkkkkkkkkkk", "kTTTTTTTTTyk", ".kkkkkkkkkk."],
	["............", ".kk..a..kk..", "kiikkakkiiik", "kiTiiaiiTiik", "kiiiiaiiiiik", "kiTTiaiTTiik",
	 "kiiiiaiiiiik", "kiTTikiTTiik", "kiiiikiiiiik", "kmmmmkmmmmmk", ".kwwwkwwwwk.", "..kkkkkkkk.."],
	["............", ".kkkkkkkkkk.", "kTTTTTTTTTyk", "kTkkkTkkTTyk", "kTTTTTTTTTyk", "kTkkTkkkkTyk",
	 "kTTTTTTTTyyk", ".kkkkTTykkk.", "....kTyk....", "....kyk.....", "....kk......", "............"],
	[".xxxxxxxxxx.", "xiLLLLSSSssx", "xLLLLxxSSssx", "xLLLxxxxSssx", "xLLLxxxxSssx", "xLLLLxxSSssx",
	 ".xLLLxxSSsx.", ".xLLLxxSSsx.", "..xLLSSSsx..", "...xLSSsx...", "....xSsx....", ".....xx....."],
]

## Flagi języków 10×8 (#673) w kolejności SettingsPanel.LANGUAGES: Polska (biel i czerwień), angielski
## (uproszczony Union Jack z WATER, INK i ACCENT).
const FLAG_W := 10
const FLAG_H := 8
const FLAGS: Array = [
	["xxxxxxxxxx", "xiiiiiiiix", "xiiiiiiiix", "xiiiiiiiix", "xaaaaaaaax", "xaaaaaaaax", "xaaaaaaaax", "xxxxxxxxxx"],
	["xxxxxxxxxx", "xaSSiaiSax", "xSaSiaiaSx", "xiiiiaiiix", "xaaaaaaaax", "xSaSiaiaSx", "xaSSiaiSax", "xxxxxxxxxx"],
]

## Ikony sklepu w Targu 12×12 (#673), w stylu HUD_MENU: obrys SHADOW, 3–4 tony materiału, światło z lewej
## góry, jasny błysk INK. Kolejność jak SHOP_ICON_KEYS; klucz zapisuje panel admina w kolumnie `icon` grup
## i ofert (migracja shop_icons, CHECK na tę samą listę).
const SHOP_ICON_KEYS: Array[String] = ["coins", "purse", "grain_sack", "treasure_chest", "crate", "jug", "flask", "bundle", "log", "stone_block"]
const SHOP_ICONS: Array = [
	# stos monet
	["............", "............", "..xxxxx.....", ".xTiTTtx....", ".xyyyyyx....", ".xTTTttxxxx.",
	 ".xyyyyyxTitx", ".xTTTttxTyyx", ".xyyyyyxTytx", ".xTTttyxtyyx", ".xyyyyyxxxx.", "..xxxxx....."],
	# sakiewka
	["....xx.xx...", "...xlwxwmx..", "....xTtTx...", "...xwlwwmx..", "..xlwwwwwmx.", ".xlwiwwwwmmx",
	 ".xlwwwTwwmmx", ".xwwwwwwwmmx", ".xwwwwwwmmkx", "..xwwmmmmkx.", "...xxxxxxx..", "............"],
	# worek zboża
	[".....xx.....", "....xTtx....", "...xxyyxx...", "...xTTttx...", "..xTiTtttx..", ".xTTTTttttx.",
	 ".xTTwwwttyx.", ".xTTwttwtyx.", ".xTTTwwttyx.", ".xTTtttttyx.", "..xtttttyx..", "...xxxxxx..."],
	# skrzynia skarbu
	["............", "..xxxxxxxx..", ".xlwwTTwwmx.", "xlwwwTTwwwmx", "xTTTTTTTttyx", "xlwwxTtxwwmx",
	 "xwwwxtyxwwmx", "xwwwwxxwwwmx", "xTtwwwwwwtyx", "xmmmmmmmmmkx", "xxxxxxxxxxxx", "............"],
	# skrzynka
	["............", "xxxxxxxxxxxx", "xlllllllllmx", "xlkkkkkkkkmx", "xlwlwwwwkwmx", "xlwwlwwkwwmx",
	 "xlwwwlkwwwmx", "xlwwwklwwwmx", "xlwwkwwlwwmx", "xlkkkkkkkkmx", "xmmmmmmmmmkx", "xxxxxxxxxxxx"],
	# dzban
	["....xxxx....", "...xooRRx...", "....xoRx....", "...xooRRxx..", "..xoooRRRxx.", ".xoiooRRRxRx",
	 ".xoooRRRRxRx", ".xooRRRRRxx.", ".xoRRRRRrx..", "..xRRRRrrx..", "...xxxxxx...", "............"],
	# flakon
	[".....xx.....", "....xwmx....", "....xxxx....", ".....xLx....", "....xLSx....", "...xLiSSx...",
	 "..xLiLSSsx..", ".xLLLSSSssx.", ".xLSSSSSssx.", ".xSSSSSsssx.", "..xSsssssx..", "...xxxxxx..."],
	# tobołek
	["...xx..xx...", "..xRax.xax..", "...xaaxax...", "....xaax....", "..xxRRaaxx..", ".xRRRaaaarx.",
	 "xRRiRaaaaarx", "xRRaaaaaarrx", "xRaaaTaaarrx", "xaaaaaaarrrx", ".xarrrrrrrx.", "..xxxxxxxx.."],
	# kłoda drewna
	["............", "............", "..xxxxxxxx..", ".xlllllllxx.", "xllwwwwwxTTx", "xlwwmwwwxtTx",
	 "xwwwwwmwxyTx", "xwmwwwwwxttx", "xmmmmmmmmxxx", ".xxxxxxxxx..", "............", "............"],
	# blok kamienia
	["............", "............", "...xxxxxxxx.", "..xfffffffex", ".xfffffffeex", "xxxxxxxxxeex",
	 "xfEEEEEEexex", "xEEeEEEEexex", "xEEEEEeEexex", "xEEEEEEEexx.", "xeeeeeeeex..", "xxxxxxxxxx.."],
]

## Wóz z workami 7×7 (#577): pakiet zasobów w sklepie w Targu (worki, skrzynia wozu, dwa koła).
const WAGON: Array = ["..Tt...", ".TTtTt.", "lwwwwwm", "mwwwwwk", ".kkkkk.", "kik.kik", ".k...k."]

static var _atlas: ImageTexture
static var _wagon_atlas: ImageTexture
static var _class_atlas: ImageTexture
static var _menu_atlas: ImageTexture
static var _hud_menu_atlas: ImageTexture
static var _battle_atlas: ImageTexture
static var _goods_atlas: ImageTexture
static var _scroll_atlas: ImageTexture

## Zwój z czerwoną pieczęcią 5×5 (#411): nowe wiadomości w poczcie władcy, przy portrecie i na przycisku Poczta.
const SCROLL: Array = [["lTTTl", ".TTT.", ".TaT.", ".TTT.", "lTTTl"]]
## Skrzynia Poborcy podatkowego (#372) 10×10 obok portretu władcy: drewniane wieko i skrzynia w okuciach,
## złoty zamek pośrodku.
const CHEST_SIZE := 10
const CHEST: Array = [["..........", ".kkkkkkkk.", "kmwwwwwwmk", "kmwwwwwwmk", "kkkkTTkkkk", "klllyTlllk",
		"klllkklllk", "kllllllllk", "kmmmmmmmmk", ".kkkkkkkk."]]
static var _chest_atlas: ImageTexture
## Kufer Skarbca (#832) 10×10 na przycisku w okienku władcy: drewniany kufer z okutym zamkiem, na wieku czerwona
## tarcza herbowa z blaskiem (inna sylwetka niż skrzynia Poborcy CHEST).
const TREASURY_SIZE := 10
const TREASURY: Array = [["...xxxxx..", "...xiaax..", ".kkkxaxkk.", "kwwwwxwwwk", "kllllllllk", "kkkkTTkkkk",
		"kmmmyTmmmk", "kmmmkkmmmk", "kmmmmmmmmk", ".kkkkkkkk."]]
static var _treasury_atlas: ImageTexture
## Dar władcy (#49, ADR 0119) 10×10 przy portrecie: czerwona szkatuła przewiązana złotą wstęgą z kokardą (inna
## sylwetka niż skrzynia Poborcy CHEST i kufer Skarbca TREASURY).
const GIFT_SIZE := 10
const GIFT: Array = [["..TT..TT..", ".T.yTTy.T.", "kkkkTTkkkk", "kRRRTyRRrk", "kkkkTTkkkk", ".kRRTyRrk.",
		".kRRTyRrk.", ".kRRTyRrk.", ".kRRTyRrk.", ".kkkkkkkk."]]
static var _gift_atlas: ImageTexture
## Pieczęć reklamy (#33) 16×16 pod portretem władcy: okrągła pieczęć z czerwonego wosku z wytłoczonym pierścieniem
## i złotym rogiem herolda (herold ogłasza wieści). Druga klatka to błysk: pierścień świeci złotem, gdy reklama czeka.
const AD_SEAL_SIZE := 16
const AD_SEAL: Array = [
	[".....xxxxxx.....", "...xxaaaaaaxx...", "..xTaarrrraaax..", ".xTarraaaarraax.", ".xTyaaaaaaaTrax.",
		"xarTtaaaaaTTarRx", "xaraTTaaaTyTRrRx", "xaratTTtTTyTRrRx", "xaraaytTTtyTRrRx", "xaraaayyyRTTRrRx",
		"xaraaaaaRRRTRrRx", ".xaraaaRRRRRrRx.", ".xaarrRRRRrrRRx.", "..xaaRrrrrRRRx..", "...xxRRRRRRxx...",
		".....xxxxxx....."],
	[".....xxxxxx.....", "...xxaaaaaaxx...", "..xTaaTTTTaaax..", ".xTaTTaaaaTTaax.", ".xTyaaaaaaaTTax.",
		"xaTTtaaaaaTTaTRx", "xaTaTTaaaTyTRTRx", "xaTatTTtTTyTRTRx", "xaTaaytTTtyTRTRx", "xaTaaayyyRTTRTRx",
		"xaTaaaaaRRRTRTRx", ".xaTaaaRRRRRTRx.", ".xaaTTRRRRTTRRx.", "..xaaRTTTTRRRx..", "...xxRRRRRRxx...",
		".....xxxxxx....."],
]
static var _ad_seal_atlas: ImageTexture
## Odznaka ligi (#640, ADR 0111): tarcza 7×8 w kolorach ligi. `o` obrys i `s` cień (Palette.LEAGUE_SHADES),
## `f` wypełnienie (Palette.LEAGUES), `h` blask (INK). Atlas ma 6 odznak obok siebie, indeks = liga.
const LEAGUE_BADGE_SIZE := Vector2i(7, 8)
const LEAGUE_BADGE: Array[String] = ["ooooooo", "ohffffo", "ohfffso", "offffso", "offffso", ".offso.", "..oso..",
	"...o..."]
static var _league_atlas: ImageTexture
## Odznaki spoza lig (#832, ADR 0108) w kształcie odznaki ligi: „Pionier” (zielona tarcza z jasną gwiazdą) i top 10
## PvE (czerwona tarcza ze złotym znakiem). Indeks = TreasuryNet.BadgeKind - 1. `o` obrys, `s` cień, `f` pole,
## `h` blask, `m` znak.
const SPECIAL_BADGES: Array = [
	["ooooooo", "ohffffo", "ohfmfso", "ofmmmso", "offmfso", ".offso.", "..oso..", "...o..."],
	["ooooooo", "ohffffo", "ohmfmso", "ofmmmso", "offmfso", ".offso.", "..oso..", "...o..."],
]
## Kolory odznak spoza lig: [obrys i cień, pole, znak].
const SPECIAL_BADGE_COLORS: Array = [
	[Palette.GRASS[0], Palette.GRASS[2], Palette.INK],
	[Palette.ROOF_TILE_RED[0], Palette.ACCENT, Palette.THATCH[2]],
]
static var _special_badge_atlas: ImageTexture
static var _unit_atlas: ImageTexture
static var _dismounted_atlas: ImageTexture
static var _ruler_atlases: Dictionary[String, ImageTexture] = {}
## Klepsydra 7×7 (#673) przy czasie budowy w tekście (PixelFont.TIME_MARK): drewniane denka, piasek u góry
## i usypany u dołu, strużka w szyjce.
const HOURGLASS: Array = [["kwwwwwk", ".kTTTk.", "..kTk..", "...T...", "..kLk..", ".kLTLk.", "kwwwwwk"]]
## Dar władcy (#49) 7×7: miecz po skosie (losowa broń: stalowa głownia, złoty jelec, drewniana rękojeść) i skrzynka
## z deskami (losowy towar do produkcji). Rysuje je FairWheel na kole i w oknie daru.
const SWORD: Array = [["......f", ".....fE", "....fEe", ".T.fEe.", "..TEe..", ".mkT...", "mk..T.."]]
const CRATE: Array = [["kkkkkkk", "klwwwlk", "kmkkkmk", "kwlwlwk", "kwwlwwk", "kmlwlmk", "kkkkkkk"]]
## Rycerz 7×7 w tytule ekranu Wojsko: popiersie w stalowym hełmie z nosalem, szeroka czerwona tunika ze złotą klamrą.
const KNIGHT: Array = [["..fEe..", ".fEEEe.", ".ExExe.", "..TET..", ".RaaaR.", "RaaTaar", "EaaTaae"]]
## Ikony 7×7 rysowane w tekście, w kolejności PixelFont.MARKS.
const TEXT_MARKS: Array = [HOURGLASS[0], SWORD[0], KNIGHT[0]]
static var _mark_atlas: ImageTexture
## Dwie strzałki 7×7 w przeciwne strony (Losuj w Wyprawie): górna w prawo, dolna w lewo, w kolorze napisów (INK).
const REFRESH: Array = [["....i..", "iiiiii.", "....i..", ".......", "..i....", ".iiiiii", "..i...."]]
static var _refresh_atlas: ImageTexture
## Kłódka 7×7 (#673): zablokowany budynek w panelu budowy, stan nie tylko kolorem. Żelazny kabłąk, mosiężny korpus.
const LOCK: Array = [["..xxx..", ".xE.ex.", ".xE.ex.", "xxxxxxx", "xTTTtyx", "xTtxtyx", "xxxxxxx"]]
static var _lock_atlas: ImageTexture
## Pinezka 5×5 (#860) na karcie oferty w Targu i na zakładce Przypięte: przypięta czerwona, nieprzypięta szary obrys.
const PIN_SIZE := 5
const PIN: Array = [
	[".aaa.", ".aaa.", "xaaax", "..E..", "..E.."],
	[".fff.", ".f.f.", "ffffx", "..e..", "..e.."],
]
static var _pin_atlas: ImageTexture
## Odtwarzanie 7×7 na przycisku reklamy z nagrodą (#33): złoty trójkąt w ciemnym obrysie.
const PLAY_SIZE := 7
const PLAY: Array = [".kk....", ".kTkk..", ".kTTTk.", ".kTTTtk", ".kTttk.", ".ktkk..", ".kk...."]
static var _play_atlas: ImageTexture
static var _trap_atlas: ImageTexture
static var _shop_atlas: ImageTexture
static var _action_atlas: ImageTexture
static var _settings_atlas: ImageTexture
static var _flag_atlas: ImageTexture


## Obraz atlasu: ikony obok siebie, każda w kratce size×size (domyślnie surowce 7×7).
## `size` 0 bierze rozmiar z długości pierwszego wiersza.
static func make_atlas(icons: Array = RESOURCES, size: int = 0) -> Image:
	if size <= 0:
		size = ((icons[0] as Array)[0] as String).length()
	var img := Image.create(size * icons.size(), size, false, Image.FORMAT_RGBA8)
	for i in icons.size():
		var rows: Array = icons[i]
		for y in size:
			var row: String = rows[y]
			for x in size:
				var ch := row[x]
				if ch != ".":
					img.set_pixel(i * size + x, y, LEGEND[ch] as Color)
	return img


static func atlas() -> ImageTexture:
	if _atlas == null:
		_atlas = ImageTexture.create_from_image(make_atlas())
	return _atlas


## Rysuje ikonę surowca `res` (RES_SIZE×RES_SIZE) lewym górnym rogiem w `pos` (całe piksele).
static func draw_resource(ci: CanvasItem, pos: Vector2, res: int) -> void:
	ci.draw_texture_rect_region(atlas(), Rect2(pos.floor(), Vector2(RES_SIZE, RES_SIZE)),
			Rect2(res * RES_SIZE, 0, RES_SIZE, RES_SIZE))


## Rysuje ikonę klasy jednostki `unit_class` (RecruitmentConfig.UnitClass) lewym górnym rogiem w `pos`.
## Fragment atlasu klas dla `unit_class`; pusty dla klasy spoza zakresu (inżynieria,
## UnitTypes.ENGINEERING = -1), która nie ma ikony.
static func class_region(unit_class: int) -> Rect2:
	if unit_class < 0 or unit_class >= CLASSES.size():
		return Rect2()
	return Rect2(unit_class * SIZE, 0, SIZE, SIZE)


## Rysuje ikonę klasy; dla klasy bez ikony nic nie rysuje.
static func draw_class(ci: CanvasItem, pos: Vector2, unit_class: int) -> void:
	var region := class_region(unit_class)
	if not region.has_area():
		return
	if _class_atlas == null:
		_class_atlas = ImageTexture.create_from_image(make_atlas(CLASSES))
	ci.draw_texture_rect_region(_class_atlas, Rect2(pos.floor(), Vector2(SIZE, SIZE)), region)


## Ikona klasy na ciemnym tle SIZE+2 (Wojsko, pasek planu ataku/obrony, odznaka bitwy):
## bez tego brązowa tarcza (WOOD[1]) znika na drewnianym kafelku UI.
static func draw_class_badge(ci: CanvasItem, pos: Vector2, unit_class: int) -> void:
	if not class_region(unit_class).has_area():
		return
	var at := pos.floor()
	ci.draw_rect(Rect2(at - Vector2.ONE, Vector2(SIZE + 2, SIZE + 2)), Palette.SHADOW)
	draw_class(ci, at, unit_class)


## Fragment atlasu jednostek dla `unit` (UnitTypes.Unit); pusty dla jednostki spoza zakresu.
static func unit_region(unit: int) -> Rect2:
	if unit < 0 or unit >= UNITS.size():
		return Rect2()
	return Rect2(unit * SIZE, 0, SIZE, SIZE)


## Rysuje ikonę jednostki `unit` lewym górnym rogiem w `pos`; dla jednostki bez ikony nic nie rysuje. `ruler`: władca
## strony, do której należy oddział; władca ze stylem ma własne ikony (RULER_UNITS).
static func draw_unit(ci: CanvasItem, pos: Vector2, unit: int, ruler: String = "") -> void:
	if UnitLook.is_restyled(unit, ruler):
		var icons := RULER_UNITS[ruler]
		if not _ruler_atlases.has(ruler):
			_ruler_atlases[ruler] = ImageTexture.create_from_image(make_atlas(icons.values()))
		ci.draw_texture_rect_region(_ruler_atlases[ruler], Rect2(pos.floor(), Vector2(SIZE, SIZE)),
				Rect2(icons.keys().find(unit) * SIZE, 0, SIZE, SIZE))
		return
	var region := unit_region(unit)
	if not region.has_area():
		return
	if _unit_atlas == null:
		_unit_atlas = ImageTexture.create_from_image(make_atlas(UNITS))
	ci.draw_texture_rect_region(_unit_atlas, Rect2(pos.floor(), Vector2(SIZE, SIZE)), region)


## Rysuje ikonę pieszego Dragona (DISMOUNTED_DRAGOON, #1255) lewym górnym rogiem w `pos`.
static func draw_dismounted(ci: CanvasItem, pos: Vector2) -> void:
	if _dismounted_atlas == null:
		_dismounted_atlas = ImageTexture.create_from_image(make_atlas([DISMOUNTED_DRAGOON]))
	ci.draw_texture_rect_region(_dismounted_atlas, Rect2(pos.floor(), Vector2(SIZE, SIZE)), Rect2(0, 0, SIZE, SIZE))


## Ikona jednostki na ciemnym tle SIZE+2, jak draw_class_badge.
static func draw_unit_badge(ci: CanvasItem, pos: Vector2, unit: int, ruler: String = "") -> void:
	if not unit_region(unit).has_area():
		return
	var at := pos.floor()
	ci.draw_rect(Rect2(at - Vector2.ONE, Vector2(SIZE + 2, SIZE + 2)), Palette.SHADOW)
	draw_unit(ci, at, unit, ruler)


## Rysuje ikonę `i` z MENU lewym górnym rogiem w `pos`.
static func draw_menu(ci: CanvasItem, pos: Vector2, i: int) -> void:
	if _menu_atlas == null:
		_menu_atlas = ImageTexture.create_from_image(make_atlas(MENU, MENU_SIZE))
	ci.draw_texture_rect_region(_menu_atlas, Rect2(pos.floor(), Vector2(MENU_SIZE, MENU_SIZE)),
			Rect2(i * MENU_SIZE, 0, MENU_SIZE, MENU_SIZE))


## Rysuje ikonę `i` z HUD_MENU (12×12) lewym górnym rogiem w `pos`.
static func draw_hud_menu(ci: CanvasItem, pos: Vector2, i: int) -> void:
	if _hud_menu_atlas == null:
		_hud_menu_atlas = ImageTexture.create_from_image(make_atlas(HUD_MENU, HUD_MENU_SIZE))
	ci.draw_texture_rect_region(_hud_menu_atlas, Rect2(pos.floor(), Vector2(HUD_MENU_SIZE, HUD_MENU_SIZE)),
			Rect2(i * HUD_MENU_SIZE, 0, HUD_MENU_SIZE, HUD_MENU_SIZE))


## Rysuje ikonę `i` z BATTLE (12×12, BATTLE_SWORD albo BATTLE_SHIELD) lewym górnym rogiem w `pos`;
## `modulate` przygasza ją (np. niespełniony cel w raporcie, #673).
static func draw_battle(ci: CanvasItem, pos: Vector2, i: int, modulate: Color = Color.WHITE) -> void:
	if _battle_atlas == null:
		_battle_atlas = ImageTexture.create_from_image(make_atlas(BATTLE, HUD_MENU_SIZE))
	ci.draw_texture_rect_region(_battle_atlas, Rect2(pos.floor(), Vector2(HUD_MENU_SIZE, HUD_MENU_SIZE)),
			Rect2(i * HUD_MENU_SIZE, 0, HUD_MENU_SIZE, HUD_MENU_SIZE), modulate)


## Rysuje ikonę `i` z ACTION (12×12, ACTION_*) lewym górnym rogiem w `pos`; `modulate` przygasza ją na
## nieaktywnym przycisku.
static func draw_action(ci: CanvasItem, pos: Vector2, i: int, modulate: Color = Color.WHITE) -> void:
	if _action_atlas == null:
		_action_atlas = ImageTexture.create_from_image(make_atlas(ACTION, HUD_MENU_SIZE))
	ci.draw_texture_rect_region(_action_atlas, Rect2(pos.floor(), Vector2(HUD_MENU_SIZE, HUD_MENU_SIZE)),
			Rect2(i * HUD_MENU_SIZE, 0, HUD_MENU_SIZE, HUD_MENU_SIZE), modulate)


## Rysuje ikonę `i` z SETTINGS (12×12, SETTINGS_*) lewym górnym rogiem w `pos`.
static func draw_settings(ci: CanvasItem, pos: Vector2, i: int) -> void:
	if _settings_atlas == null:
		_settings_atlas = ImageTexture.create_from_image(make_atlas(SETTINGS, HUD_MENU_SIZE))
	ci.draw_texture_rect_region(_settings_atlas, Rect2(pos.floor(), Vector2(HUD_MENU_SIZE, HUD_MENU_SIZE)),
			Rect2(i * HUD_MENU_SIZE, 0, HUD_MENU_SIZE, HUD_MENU_SIZE))


## Rysuje flagę języka `i` (FLAG_W×FLAG_H) lewym górnym rogiem w `pos`; `modulate` przygasza niewybraną.
static func draw_flag(ci: CanvasItem, pos: Vector2, i: int, modulate: Color = Color.WHITE) -> void:
	if _flag_atlas == null:
		_flag_atlas = ImageTexture.create_from_image(_make_flag_atlas())
	ci.draw_texture_rect_region(_flag_atlas, Rect2(pos.floor(), Vector2(FLAG_W, FLAG_H)),
			Rect2(i * FLAG_W, 0, FLAG_W, FLAG_H), modulate)


## Atlas flag: make_atlas zakłada kwadratowe kratki, a flaga ma FLAG_W×FLAG_H.
static func _make_flag_atlas() -> Image:
	var img := Image.create(FLAG_W * FLAGS.size(), FLAG_H, false, Image.FORMAT_RGBA8)
	for i in FLAGS.size():
		var rows: Array = FLAGS[i]
		for y in FLAG_H:
			var row: String = rows[y]
			for x in FLAG_W:
				var ch := row[x]
				if ch != ".":
					img.set_pixel(i * FLAG_W + x, y, LEGEND[ch] as Color)
	return img


## Indeks ikony sklepu o kluczu `key` albo -1 (pusty albo nieznany klucz: karta rysuje ikonę domyślną).
static func shop_icon_index(key: String) -> int:
	return SHOP_ICON_KEYS.find(key)


## Zestaw ikon sklepu dla panelu admina (#673, ADR 0066): rozmiar, klucze w kolejności, kolory użytych znaków
## (#rrggbb z Palette) i wzory. `tools/export_shop_icons.gd` zapisuje go do `tools/shop_icons.json`, który panel
## kopiuje; test_shop_icons pilnuje, że plik jest aktualny.
static func shop_icons_export() -> Dictionary:
	var colors := {}
	var icons := {}
	for i in SHOP_ICONS.size():
		var rows: Array = SHOP_ICONS[i]
		for row: String in rows:
			for ch in row:
				if ch != ".":
					colors[ch] = "#" + (LEGEND[ch] as Color).to_html(false)
		icons[SHOP_ICON_KEYS[i]] = rows.duplicate()
	var sorted := {}
	var chars := colors.keys()
	chars.sort()
	for ch: String in chars:
		sorted[ch] = colors[ch]
	return {"size": HUD_MENU_SIZE, "keys": SHOP_ICON_KEYS.duplicate(), "colors": sorted, "icons": icons}


## Puste wiersze pod rysunkiem ikony sklepu `i`: o tyle niżej staje na półce.
static func shop_icon_drop(i: int) -> int:
	var rows := SHOP_ICONS[i] as Array
	var n := 0
	while n < rows.size() and (rows[-1 - n] as String).count(".") == HUD_MENU_SIZE:
		n += 1
	return n


## Rysuje ikonę sklepu `i` (SHOP_ICONS, 12×12) lewym górnym rogiem w `pos`.
static func draw_shop(ci: CanvasItem, pos: Vector2, i: int) -> void:
	if i < 0 or i >= SHOP_ICONS.size():
		return
	if _shop_atlas == null:
		_shop_atlas = ImageTexture.create_from_image(make_atlas(SHOP_ICONS, HUD_MENU_SIZE))
	ci.draw_texture_rect_region(_shop_atlas, Rect2(pos.floor(), Vector2(HUD_MENU_SIZE, HUD_MENU_SIZE)),
			Rect2(i * HUD_MENU_SIZE, 0, HUD_MENU_SIZE, HUD_MENU_SIZE))


## Rysuje wóz z workami (WAGON, MENU_SIZE×MENU_SIZE) lewym górnym rogiem w `pos`.
static func draw_wagon(ci: CanvasItem, pos: Vector2) -> void:
	if _wagon_atlas == null:
		_wagon_atlas = ImageTexture.create_from_image(make_atlas([WAGON], MENU_SIZE))
	ci.draw_texture_rect_region(_wagon_atlas, Rect2(pos.floor(), Vector2(MENU_SIZE, MENU_SIZE)),
			Rect2(0, 0, MENU_SIZE, MENU_SIZE))


## Rysuje ikonę towaru `good` (GoodsConfig.Good) lewym górnym rogiem w `pos`.
static func draw_good(ci: CanvasItem, pos: Vector2, good: int) -> void:
	if good < 0 or good >= GOODS.size():
		return
	if _goods_atlas == null:
		_goods_atlas = ImageTexture.create_from_image(make_atlas(GOODS))
	ci.draw_texture_rect_region(_goods_atlas, Rect2(pos.floor(), Vector2(SIZE, SIZE)),
			Rect2(good * SIZE, 0, SIZE, SIZE))


## Atlas odznak lig: liga `l` w kolumnie l × LEAGUE_BADGE_SIZE.x.
static func make_league_atlas() -> Image:
	var w := LEAGUE_BADGE_SIZE.x
	var img := Image.create(w * Palette.LEAGUES.size(), LEAGUE_BADGE_SIZE.y, false, Image.FORMAT_RGBA8)
	for l in Palette.LEAGUES.size():
		for y in LEAGUE_BADGE.size():
			var row := LEAGUE_BADGE[y]
			for x in row.length():
				var col := Color(0, 0, 0, 0)
				match row[x]:
					"o", "s":
						col = Palette.LEAGUE_SHADES[l]
					"f":
						col = Palette.LEAGUES[l]
					"h":
						col = Palette.INK
					_:
						continue
				img.set_pixel(l * w + x, y, col)
	return img


## Rysuje odznakę ligi `league` (0..5) lewym górnym rogiem w `pos`; inna liga nic nie rysuje.
static func draw_league_badge(ci: CanvasItem, pos: Vector2, league: int) -> void:
	if league < 0 or league >= Palette.LEAGUES.size():
		return
	if _league_atlas == null:
		_league_atlas = ImageTexture.create_from_image(make_league_atlas())
	var size := Vector2(LEAGUE_BADGE_SIZE)
	ci.draw_texture_rect_region(_league_atlas, Rect2(pos.floor(), size),
			Rect2(league * LEAGUE_BADGE_SIZE.x, 0, size.x, size.y))


static func make_special_badge_atlas() -> Image:
	var w := LEAGUE_BADGE_SIZE.x
	var img := Image.create(w * SPECIAL_BADGES.size(), LEAGUE_BADGE_SIZE.y, false, Image.FORMAT_RGBA8)
	for i in SPECIAL_BADGES.size():
		var rows: Array = SPECIAL_BADGES[i]
		var cols: Array = SPECIAL_BADGE_COLORS[i]
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				var col := Color(0, 0, 0, 0)
				match row[x]:
					"o", "s":
						col = cols[0]
					"f":
						col = cols[1]
					"m":
						col = cols[2]
					"h":
						col = Palette.INK
					_:
						continue
				img.set_pixel(i * w + x, y, col)
	return img


## Rysuje odznakę z kolekcji (#832) lewym górnym rogiem w `pos`: odznakę ligi `league` dla TreasuryNet.BadgeKind.LEAGUE,
## inaczej „Pioniera” albo top 10 PvE. Nieznany rodzaj nic nie rysuje.
static func draw_badge(ci: CanvasItem, pos: Vector2, kind: int, league: int = -1) -> void:
	if kind == TreasuryNet.BadgeKind.LEAGUE:
		draw_league_badge(ci, pos, league)
		return
	var i := kind - 1
	if i < 0 or i >= SPECIAL_BADGES.size():
		return
	if _special_badge_atlas == null:
		_special_badge_atlas = ImageTexture.create_from_image(make_special_badge_atlas())
	var size := Vector2(LEAGUE_BADGE_SIZE)
	ci.draw_texture_rect_region(_special_badge_atlas, Rect2(pos.floor(), size), Rect2(i * LEAGUE_BADGE_SIZE.x, 0,
			size.x, size.y))


## Rysuje kufer Skarbca (TREASURY) na środku prostokąta `r` (#832).
static func draw_treasury(ci: CanvasItem, r: Rect2) -> void:
	if _treasury_atlas == null:
		_treasury_atlas = ImageTexture.create_from_image(make_atlas(TREASURY))
	var at := (r.position + (r.size - Vector2(TREASURY_SIZE, TREASURY_SIZE)) / 2).floor()
	ci.draw_texture_rect_region(_treasury_atlas, Rect2(at, Vector2(TREASURY_SIZE, TREASURY_SIZE)),
			Rect2(0, 0, TREASURY_SIZE, TREASURY_SIZE))


## Rysuje zwój poczty (SCROLL) lewym górnym rogiem w `pos` na ciemnym tle SIZE+2, żeby był widoczny na każdym tle.
static func draw_scroll(ci: CanvasItem, pos: Vector2) -> void:
	if _scroll_atlas == null:
		_scroll_atlas = ImageTexture.create_from_image(make_atlas(SCROLL))
	var at := pos.floor()
	ci.draw_rect(Rect2(at - Vector2.ONE, Vector2(SIZE + 2, SIZE + 2)), Palette.SHADOW)
	ci.draw_texture_rect_region(_scroll_atlas, Rect2(at, Vector2(SIZE, SIZE)), Rect2(0, 0, SIZE, SIZE))


## Rysuje skrzynię Poborcy (CHEST) na środku prostokąta `r` z ciemnym tłem na cały `r`, żeby była widoczna na każdym
## tle mapy; `active` przyciemnia ją pod palcem.
static func draw_chest(ci: CanvasItem, r: Rect2, active: bool = false) -> void:
	if _chest_atlas == null:
		_chest_atlas = ImageTexture.create_from_image(make_atlas(CHEST))
	ci.draw_rect(r, Color(Palette.SHADOW, 0.8))
	var at := (r.position + (r.size - Vector2(CHEST_SIZE, CHEST_SIZE)) / 2).floor()
	var src := Rect2(0, 0, CHEST_SIZE, CHEST_SIZE)
	ci.draw_texture_rect_region(_chest_atlas, Rect2(at, Vector2(CHEST_SIZE, CHEST_SIZE)), src)
	if active:
		ci.draw_texture_rect_region(_chest_atlas, Rect2(at, Vector2(CHEST_SIZE, CHEST_SIZE)), src,
				Color(Palette.SHADOW, PixelUi.DIM_TINT))


## Rysuje Dar władcy (GIFT) na środku prostokąta `r` z ciemnym tłem na cały `r`, jak skrzynię Poborcy;
## `active` przyciemnia go pod palcem.
static func draw_gift(ci: CanvasItem, r: Rect2, active: bool = false) -> void:
	if _gift_atlas == null:
		_gift_atlas = ImageTexture.create_from_image(make_atlas(GIFT))
	ci.draw_rect(r, Color(Palette.SHADOW, 0.8))
	var at := (r.position + (r.size - Vector2(GIFT_SIZE, GIFT_SIZE)) / 2).floor()
	var src := Rect2(0, 0, GIFT_SIZE, GIFT_SIZE)
	ci.draw_texture_rect_region(_gift_atlas, Rect2(at, Vector2(GIFT_SIZE, GIFT_SIZE)), src)
	if active:
		ci.draw_texture_rect_region(_gift_atlas, Rect2(at, Vector2(GIFT_SIZE, GIFT_SIZE)), src,
				Color(Palette.SHADOW, PixelUi.DIM_TINT))


## Rysuje pieczęć reklamy (AD_SEAL) w kwadracie `r` AD_SEAL_SIZE×AD_SEAL_SIZE, bez tła (jest okrągła): `glow` to klatka
## z błyszczącym pierścieniem, `active` przyciemnia ją pod palcem, a `spent` (limit doby wyczerpany) mocniej.
static func draw_ad_seal(ci: CanvasItem, r: Rect2, glow: bool, active: bool = false, spent: bool = false) -> void:
	if _ad_seal_atlas == null:
		_ad_seal_atlas = ImageTexture.create_from_image(make_atlas(AD_SEAL))
	var dst := Rect2(r.position.floor(), Vector2(AD_SEAL_SIZE, AD_SEAL_SIZE))
	var src := Rect2((AD_SEAL_SIZE if glow and not spent else 0), 0, AD_SEAL_SIZE, AD_SEAL_SIZE)
	ci.draw_texture_rect_region(_ad_seal_atlas, dst, src)
	if spent:
		ci.draw_texture_rect_region(_ad_seal_atlas, dst, src, Color(Palette.SHADOW, PixelUi.DIM_LIGHT))
	if active:
		ci.draw_texture_rect_region(_ad_seal_atlas, dst, src, Color(Palette.SHADOW, PixelUi.DIM_TINT))


## Rysuje ikonę `i` z TEXT_MARKS (RES_SIZE×RES_SIZE) lewym górnym rogiem w `pos`.
## Ikona pułapki `kind` 6×6 (#673) z lewym górnym rogiem w `pos`.
static func draw_trap(ci: CanvasItem, pos: Vector2, kind: int) -> void:
	if kind < 0 or kind >= TRAPS.size():
		return
	if _trap_atlas == null:
		_trap_atlas = ImageTexture.create_from_image(make_atlas(TRAPS, TRAP_SIZE))
	ci.draw_texture_rect_region(_trap_atlas, Rect2(pos.floor(), Vector2(TRAP_SIZE, TRAP_SIZE)),
			Rect2(kind * TRAP_SIZE, 0, TRAP_SIZE, TRAP_SIZE))


static func draw_mark(ci: CanvasItem, pos: Vector2, i: int) -> void:
	if _mark_atlas == null:
		_mark_atlas = ImageTexture.create_from_image(make_atlas(TEXT_MARKS, RES_SIZE))
	ci.draw_texture_rect_region(_mark_atlas, Rect2(pos.floor(), Vector2(RES_SIZE, RES_SIZE)),
			Rect2(i * RES_SIZE, 0, RES_SIZE, RES_SIZE))


## Rysuje dwie strzałki Losuj (REFRESH, RES_SIZE×RES_SIZE) lewym górnym rogiem w `pos`.
static func draw_refresh(ci: CanvasItem, pos: Vector2, modulate: Color = Color.WHITE) -> void:
	if _refresh_atlas == null:
		_refresh_atlas = ImageTexture.create_from_image(make_atlas(REFRESH, RES_SIZE))
	ci.draw_texture_rect_region(_refresh_atlas, Rect2(pos.floor(), Vector2(RES_SIZE, RES_SIZE)),
			Rect2(0, 0, RES_SIZE, RES_SIZE), modulate)


## Rysuje pinezkę (PIN, PIN_SIZE×PIN_SIZE) lewym górnym rogiem w `pos`: przypiętą (`on`) albo szary obrys.
static func draw_pin(ci: CanvasItem, pos: Vector2, on: bool) -> void:
	if _pin_atlas == null:
		_pin_atlas = ImageTexture.create_from_image(make_atlas(PIN, PIN_SIZE))
	ci.draw_texture_rect_region(_pin_atlas, Rect2(pos.floor(), Vector2(PIN_SIZE, PIN_SIZE)),
			Rect2((0 if on else 1) * PIN_SIZE, 0, PIN_SIZE, PIN_SIZE))


## Rysuje ikonę odtwarzania (PLAY, PLAY_SIZE×PLAY_SIZE) lewym górnym rogiem w `pos`.
static func draw_play(ci: CanvasItem, pos: Vector2) -> void:
	if _play_atlas == null:
		_play_atlas = ImageTexture.create_from_image(make_atlas([PLAY], PLAY_SIZE))
	ci.draw_texture_rect_region(_play_atlas, Rect2(pos.floor(), Vector2(PLAY_SIZE, PLAY_SIZE)),
			Rect2(0, 0, PLAY_SIZE, PLAY_SIZE))


## Rysuje kłódkę (LOCK, RES_SIZE×RES_SIZE) lewym górnym rogiem w `pos`.
static func draw_lock(ci: CanvasItem, pos: Vector2) -> void:
	if _lock_atlas == null:
		_lock_atlas = ImageTexture.create_from_image(make_atlas(LOCK, RES_SIZE))
	ci.draw_texture_rect_region(_lock_atlas, Rect2(pos.floor(), Vector2(RES_SIZE, RES_SIZE)),
			Rect2(0, 0, RES_SIZE, RES_SIZE))
