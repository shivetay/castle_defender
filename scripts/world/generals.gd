class_name Generals
extends RefCounted
## Generałowie (#31, notatka Władca i generałowie): do MAX generałów, każdy innego rodzaju, rekrutacja
## za złoto w Dworze. Generał zdobywa doświadczenie (PD) w bitwach, a kolejny poziom zdobywa w Dworze
## (Wyszkol): awans zużywa PD i złoto z zamku (decyzja właścicielki z 22.11.2026). Serwer przy zapisie
## zamku sprawdza, czy złoto i PD generałów mają pokrycie (migracja `general_budget`).
## Główne źródło to PvP (decyzja właścicielki z 22.11.2026): boty i fale PvE dają PD i złoto najwyżej
## na jeden awans (do PVE_LEVEL), a wyższe poziomy wymagają PD z bitew PvP i złota z łupów PvP (`pvp_gold`). W MVP są 3 postacie (Plan MVP): Wódz drużyny, Łowczy i Budowniczy
## kopców, wszyscy od epoki I (decyzja właścicielki: w notatce Budowniczy jest od epoki II, ale wtedy
## w epoce I nie byłoby komendanta obrony), poziomy 1–3 i jeden perk dodatkowy na poziomie 3.
## Poziom 4 (od epoki zamku IV) i 5 (od epoki V) doszły w #1264 (ADR 0222): na poziomie 5 generał wybiera drugi perk.
##
## Jeden generał dowodzi atakiem (`attack_kind`, wybór na ekranie planu ataku), a drugi, inny, jest
## komendantem obrony (DefensePlan.commander, ekran Obrona). Generał nie stoi na siatce i nie da się
## go wystawić w bitwie (decyzja właścicielki z 21.11.2026): dowodzi całym atakiem albo całą obroną,
## a jego perki działają na wszystkie oddziały strony (Battle.set_general). Dlatego z puli perków
## dodatkowych odpadają Weteran (aura) i Twardy (życie generała), a Ostrożny działa na całą armię.
##
## Koszty, progi doświadczenia i liczby z perków bez wartości w notatce są TYMCZASOWE (decyzja
## właścicielki z 21.11.2026).
##
## Zwolnienie (#788, ADR 0093): zwykły generał znika na dobre (złoto i PD nie wracają, ponowna rekrutacja
## od poziomu 1), a kupiony w sklepie trafia do rezerwy (`reserve`) z poziomem, PD i perkiem. Rezerwa nie
## dowodzi; przywrócenie na wolne miejsce kosztuje RESTORE_GOLD. Wydatki zwolnionych i przywrócenia liczy
## serwer z różnicy zapisów (migracja `generals_reserve`).

## Unikalni (#826, ADR 0115): BOW_MASTER, FIRE_LORD, GATE_WARDEN, SHIELD_MASTER (UNIQUE).
## Epoka IV (#111, ADR 0201): zwykli MASTER_GUNNER i WAGON_HETMAN, sklepowi CONDOTTIERO i BARBICAN_WARDEN.
## Epoka V (#114, ADR 0221): zwykli FORT_ENGINEER i CAVALRY_COLONEL, sklepowi MERCENARY_CAPTAIN i BASTION_DEFENDER.
## Epoka VI (#117, ADR 0239): zwykli MARSHAL i FORTRESS_COMMANDANT, sklepowi ARTILLERY_GENERAL i GUARD_COLONEL.
enum Kind { CHIEF, HUNTSMAN, MOUND_BUILDER, SEER, CAVALRY_MASTER, RAM_MASTER, MOTTE_WARDEN, MERCENARY_KNIGHT,
		SIEGE_MASTER, CASTELLAN, CROSSBOW_MASTER, COMMANDER, BOW_MASTER, FIRE_LORD, GATE_WARDEN, SHIELD_MASTER,
		MASTER_GUNNER, WAGON_HETMAN, CONDOTTIERO, BARBICAN_WARDEN,
		FORT_ENGINEER, CAVALRY_COLONEL, MERCENARY_CAPTAIN, BASTION_DEFENDER,
		MARSHAL, FORTRESS_COMMANDANT, ARTILLERY_GENERAL, GUARD_COLONEL }
## Perki dodatkowe (poziom 3), do wyboru według tematu generała (KIND_THEME, #1184). Numery dopisujemy na końcu. Okrutny (+10% łupu, −5 morale) czeka, aż serwer będzie
## liczył limit łupu z generałem (także przy zamkach-botach); bez tego odrzuciłby wyższy łup.
enum Perk { NONE = -1, FAST_MARCH, CAREFUL, INSPIRED, TRAP_MASTER, HARDENED, PURSUIT, STURDY_ENGINES, BREACH, SHARP_EYE,
		FULL_QUIVERS, STRONG_HOUSES, WATCHFUL_TOWERS, SONG, COLD_BLOOD, GUNNER, SAPPER, TACTICIAN, HEADQUARTERS }
## Temat perków dodatkowych (#1184, ADR 0178): generałowie o podobnej roli wybierają z tej samej listy.
enum PerkTheme { INFANTRY, RAID, SIEGE, RANGED, DEFENSE, MORALE }
enum Result { OK, FULL, TAKEN, NO_GOLD, UNKNOWN, MAX_LEVEL, NO_XP, NO_PERK_YET, PERK_SET, PERK_LOCKED, NO_MANOR,
	NO_PVP_GOLD, SHOP_ONLY, NOT_RESERVED, REWARD_ONLY, WRONG_THEME, LEVEL_LOCKED }

const R := EconomyConfig.Res

## Specjalizacja generała (#595, ADR 0055): w czym jest najlepszy. Tylko opis i kolor tła portretu,
## przypisać można każdego. Numery dopisujemy na końcu.
enum Spec { ATTACK, DEFENSE, SCOUT, MORALE }

const NAMES: Array[String] = ["Wódz drużyny", "Łowczy", "Budowniczy kopców", "Wieszcz", "Mistrz konnicy",
		"Mistrz taranów", "Strażnik motte", "Rycerz najemny", "Mistrz oblężniczy", "Kasztelan", "Mistrz kuszników",
		"Komtur", "Mistrz łuku", "Mistrz ognia", "Strażnik bramy", "Mistrz tarcz", "Działomistrz", "Hetman taboru",
		"Kondotier", "Starosta barbakanu", "Inżynier fortyfikacji", "Pułkownik jazdy", "Rotmistrz najemny",
		"Obrońca bastionu", "Marszałek", "Komendant twierdzy", "Generał artylerii", "Pułkownik gwardii"]
## Stałe imiona (#595, ADR 0055): w epokach I–III i u unikalnych neutralne, od epoki IV słowiańskie albo frankijskie
## (ADR 0201). Gracz ich nie zmienia, a w zapisie zostaje tylko rodzaj, więc imię nie trafia na serwer.
const GIVEN_NAMES: Array[String] = ["Aren", "Borr", "Cael", "Dain", "Evar", "Fenn", "Garr", "Hale", "Iven", "Joren",
		"Kael", "Lorn", "Maren", "Nolt", "Osric", "Piran", "Radomir", "Zbyszko", "Odo", "Mirosz",
		"Dobromir", "Jarosz", "Lotar", "Wacław", "Stanimir", "Bogusz", "Arnulf", "Gerard"]
## Krótkie nazwy na przyciskach (do ok. 60 px).
const SHORT_NAMES: Array[String] = ["Wódz", "Łowczy", "Budown.", "Wieszcz", "M. konn.", "M. tar.", "Strażnik",
		"Rycerz", "M. obl.", "Kasztel.", "M. kusz.", "Komtur", "M. łuku", "M. ognia", "Str. br.", "M. tarcz",
		"Działom.", "Hetman", "Kondot.", "Starosta", "Inżynier", "Pułkown.", "Rotmistrz", "Obr. bast.",
		"Marszał.", "Komend.", "Gen. art.", "Płk gw."]
## Specjalizacje rodzajów (Spec), pierwsza jest główna (tło portretu). Łowczy dostanie zwiad z bonusem (#768).
const SPECS: Array[Array] = [[Spec.ATTACK], [Spec.ATTACK], [Spec.DEFENSE], [Spec.MORALE], [Spec.ATTACK],
		[Spec.ATTACK], [Spec.DEFENSE], [Spec.ATTACK], [Spec.ATTACK], [Spec.DEFENSE], [Spec.ATTACK, Spec.DEFENSE],
		[Spec.ATTACK], [Spec.ATTACK], [Spec.ATTACK], [Spec.DEFENSE], [Spec.ATTACK, Spec.DEFENSE], [Spec.ATTACK, Spec.DEFENSE],
		[Spec.ATTACK], [Spec.ATTACK], [Spec.DEFENSE], [Spec.ATTACK, Spec.DEFENSE], [Spec.ATTACK], [Spec.ATTACK],
		[Spec.DEFENSE], [Spec.ATTACK], [Spec.DEFENSE], [Spec.ATTACK], [Spec.ATTACK]]
const SPEC_NAMES: Array[String] = ["atak", "obrona", "zwiad", "morale"]
## Perk główny (poziom 1).
const MAIN_PERKS: Array[String] = ["Piechota +10% obrażeń, +10 morale", "Oskrzydlenie 20% szybciej",
		"Wał, ostrokół, kopiec +15% wytrz.", "+15 morale, straty morale -20%",
		"Szarża konnicy +15% obrażeń", "Taran +20% w bramy, Kot osłania o 20%",
		"Baszta przy kopcu, kopiec +15%", "Ciężka piechota +10% życia",
		"Artyleria +20% w umocnienia", "Umocnienia +10%, morale min. 50", "Kusze +15% obrażeń",
		"Ciężka piech. +10% życia, +10 morale", "Łucznik i oszczepnik +15% obrażeń",
		"Żagwiarz +25% obrażeń w budynki", "Wrota +25% wytrzymałości", "Tarczownik -20% od strzał",
		"Artyleria i działa +15% zasięgu", "Strzelcy za Wozem +20% obrażeń", "Atak +1 szybk., piechota +5%",
		"Barbakan i Brama +20% wytrz.", "Podkop 30%, Kontrminy 2× szybciej",
		"Jazda epok V i VI +15% obrażeń", "Lekka jazda +20% szybkości", "Bastion i Rawelin +15% wytrz.",
		"Marsz i praca +10%, +10 morale", "Bastiony i forty +15% obrażeń", "Działa polowe i haubice +15%",
		"Gwardia +10%, morale min. 40"]
## Od której epoki generała da się zrekrutować (0 = I).
const KIND_AGE: Array[int] = [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 0, 0, 0, 0, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5]
## Generał ze sklepu (ADR 0055, #598): kupuje się go w Targu (#599), nie werbuje w Dworze. Poza tym działa jak zwykły.
## Od epoki IV dwóch zwykłych i dwóch ze sklepu (ADR 0201).
const SHOP: Array[bool] = [false, false, false, true, false, false, false, true, false, false, false, true, false, false,
		false, false, false, false, true, true, false, false, true, true, false, false, true, true]
## Unikalny generał (#826, ADR 0100, ADR 0115): nagroda główna top 4 Sezonu 2, zdobywa się go w drafcie na stałe. Działa jak
## generał ze sklepu (bez rekrutacji w Dworze, rezerwa), ale nie da się go kupić. Serwer przepuszcza go tylko zdobytego
## (`public.player_generals`); gra dopisuje zdobytych z odpowiedzi `rulers` (`add_unique`).
const UNIQUE: Array[bool] = [false, false, false, false, false, false, false, false, false, false, false, false, true,
		true, true, true, false, false, false, false, false, false, false, false, false, false, false, false]

const PERK_NAMES: Array[String] = ["Szybki marsz", "Ostrożny", "Natchniony", "Mistrz pułapek", "Zaprawieni", "Pościg",
		"Solidne machiny", "Wyłom", "Celne oko", "Zapas strzał", "Mocne domy", "Czujne wieże", "Pieśń", "Zimna krew",
		"Artylerzysta", "Saper", "Taktyk", "Sztab"]
const PERK_DESC: Array[String] = ["Wszyscy +1 szybkości", "Wszyscy -15% od strzał", "+10 morale za budynek/machinę",
		"Pułapki +30% (obrona)", "Piechota +8% życia", "+15% obrażeń w strzelców", "Inżynieria +10% życia",
		"+10% obrażeń w umocnienia", "Strzelcy +5% obrażeń", "Strzelcy strzelają 10% szybciej",
		"Domy +10% wytrz. (obrona)", "Baszty +10% obrażeń (obrona)", "+5 morale na start", "30 s bez utraty morale",
		"Artyleria ładuje 20% szybciej", "Podkop i Kontrminy 25% szybciej", "Start z warunkiem: 15 s +10% obrażeń",
		"Oddziały +5% obrażeń"]
## Od której epoki zamku perk da się wybrać (0 = I).
const PERK_AGE: Array[int] = [0, 1, 2, 2, 0, 1, 0, 1, 0, 2, 0, 1, 0, 3, 3, 4, 4, 5]
const THEME_NAMES: Array[String] = ["piechota", "rajd", "oblężenie", "strzelcy", "obrona", "morale"]
## Perki tematu, po jednym na epokę I–VI (#1184, #1265, #117, liczby TYMCZASOWE).
const THEME_PERKS: Array[Array] = [
	[Perk.HARDENED, Perk.CAREFUL, Perk.INSPIRED, Perk.COLD_BLOOD, Perk.TACTICIAN, Perk.HEADQUARTERS],
	[Perk.FAST_MARCH, Perk.PURSUIT, Perk.INSPIRED, Perk.COLD_BLOOD, Perk.TACTICIAN, Perk.HEADQUARTERS],
	[Perk.STURDY_ENGINES, Perk.BREACH, Perk.INSPIRED, Perk.GUNNER, Perk.SAPPER, Perk.HEADQUARTERS],
	[Perk.SHARP_EYE, Perk.CAREFUL, Perk.FULL_QUIVERS, Perk.COLD_BLOOD, Perk.TACTICIAN, Perk.HEADQUARTERS],
	[Perk.STRONG_HOUSES, Perk.WATCHFUL_TOWERS, Perk.TRAP_MASTER, Perk.GUNNER, Perk.SAPPER, Perk.HEADQUARTERS],
	[Perk.SONG, Perk.CAREFUL, Perk.INSPIRED, Perk.COLD_BLOOD, Perk.TACTICIAN, Perk.HEADQUARTERS],
]
## Temat każdego rodzaju (Kind). KONTRAKT z serwerem: `private.general_kind_perks()`.
const KIND_THEME: Array[int] = [
	PerkTheme.INFANTRY, PerkTheme.RAID, PerkTheme.DEFENSE, PerkTheme.MORALE,
	PerkTheme.RAID, PerkTheme.SIEGE, PerkTheme.DEFENSE, PerkTheme.INFANTRY,
	PerkTheme.SIEGE, PerkTheme.DEFENSE, PerkTheme.RANGED, PerkTheme.INFANTRY,
	PerkTheme.RANGED, PerkTheme.SIEGE, PerkTheme.DEFENSE, PerkTheme.INFANTRY,
	PerkTheme.SIEGE, PerkTheme.RANGED, PerkTheme.RAID, PerkTheme.DEFENSE,
	PerkTheme.SIEGE, PerkTheme.RAID, PerkTheme.RAID, PerkTheme.DEFENSE,
	PerkTheme.INFANTRY, PerkTheme.DEFENSE, PerkTheme.SIEGE, PerkTheme.INFANTRY,
]

const MAX := 3
const MAX_LEVEL := 5
## Poziom, od którego generał ma perk dodatkowy.
const PERK_LEVEL := 3
## Poziom, od którego ma drugi perk dodatkowy (#1264): z tego samego tematu, inny niż pierwszy.
const PERK2_LEVEL := 5
## Miejsca na perki dodatkowe: poziom, od którego działa każde z nich.
const SLOT_LEVELS: Array[int] = [PERK_LEVEL, PERK2_LEVEL]
## Rekrutacja w złocie (TYMCZASOWE, obniżone 22.11.2026).
const RECRUIT_GOLD := 50
## Przywrócenie generała ze sklepu z rezerwy na wolne miejsce (#788, TYMCZASOWE; serwer: RESTORE_GOLD).
const RESTORE_GOLD := 50
## Zmiana wybranego perka dodatkowego (#1184, TYMCZASOWE; pierwszy wybór jest darmowy; serwer liczy to samo).
const PERK_CHANGE_GOLD := 50
## Doświadczenie zużywane na awans do poziomu 1..5 (TYMCZASOWE). KONTRAKT z serwerem: `private.general_levels()`.
const LEVEL_XP: Array[int] = [0, 0, 100, 300, 500, 800]
## Złoto za awans na poziom 1..5 (TYMCZASOWE).
const LEVEL_GOLD: Array[int] = [0, 0, 80, 150, 250, 400]
## Od której epoki zamku (0 = I) da się awansować na poziom 1..5 (#1264).
const LEVEL_AGE: Array[int] = [0, 0, 0, 0, 3, 4]
## Najwyższy poziom, na który wystarczą boty i fale PvE; wyżej tylko PD i złoto z PvP.
const PVE_LEVEL := 2
## Doświadczenie za każdą bitwę i dodatkowo za zwycięstwo (TYMCZASOWE).
const XP_BATTLE := 20
const XP_WIN := 20
## Zebrane, jeszcze niewydane PD rosną najwyżej do kosztu najdroższego awansu.
const XP_MAX := 800

# --- Liczby do bitwy (z notatki) ---------------------------------------------------------------------
const FAST_MARCH_SPEED := 1
const CAREFUL_ARROW_PERCENT := 85
const CHIEF_DAMAGE_PERCENT := 110
const CHIEF_MORALE := 10
const HUNTSMAN_FLANK_SPEED_PERCENT := 120
const MOUND_BUILDER_HP_PERCENT := 115
## Wieszcz (#599, TYMCZASOWE): +15 morale strony na start, a straty zabierają 80% zwykłej utraty morale.
const SEER_MORALE := 15
const SEER_MORALE_LOSS_PERCENT := 80
## Generałowie epoki II (#600, TYMCZASOWE): szarża Kopijnika i Rycerza konnego (#469) ×1,15; Taran ×1,2 w bramy, a obrażenia od strzał pod
## Kotem ×0,8 jego zwykłej osłony; baszta przy Kopcu i Kopiec ×1,15 wytrzymałości, kolce fosy ×1,15, strzelcy obrońcy
## na baszcie albo Kopcu ×1,1; ciężka piechota (klasa HEAVY) ×1,1 życia.
const CAVALRY_CHARGE_PERCENT := 115
const RAM_GATE_PERCENT := 120
const RAM_MANTLET_PERCENT := 80
const MOTTE_HP_PERCENT := 115
const MOTTE_SPIKE_PERCENT := 115
const MOTTE_ARCHER_PERCENT := 110
const KNIGHT_HP_PERCENT := 110
## Generałowie epoki III (#789, TYMCZASOWE): artyleria (BattleConfig.ARTILLERY) ×1,2 w umocnienia (wał, palisada, Pomost,
## brama, baszty); Kasztelan jako komendant obrony: te umocnienia ×1,1 wytrzymałości, a morale oddziałów obrońcy nie spada
## poniżej CASTELLAN_MORALE_MIN; Kusznik i Strzelec konny (#624) ×1,15 obrażeń w jednostki i budynki; Komtur: ciężka piechota ×1,1 życia i jej
## oddziały +10 morale.
const SIEGE_MASTER_PERCENT := 120
const CASTELLAN_HP_PERCENT := 110
const CASTELLAN_MORALE_MIN := 50
const CROSSBOW_MASTER_PERCENT := 115
const COMMANDER_HP_PERCENT := 110
const COMMANDER_MORALE := 10
## Perki epoki III (#790, TYMCZASOWE): Natchniony +10 morale całej strony za zniszczony budynek obrońcy (atak, bez odcinków
## wału, palisady i Pomostu) albo zniszczoną machinę wroga (obrona, BattleConfig.TOWER_GUN_PRIORITY); Mistrz pułapek
## ×1,3 obrażeń pułapek obrońcy (Wilczy dół, Kolczatka, Kłody, Wrząca smoła i płonięcie po smole), tylko w obronie.
const INSPIRED_MORALE := 10
const TRAP_MASTER_PERCENT := 130
## Perki tematów (#1184, ADR 0178, TYMCZASOWE). Zaprawieni: lekka i ciężka piechota; Pościg: w klasę strzelecką; Solidne
## machiny: inżynieria i artyleria; Wyłom: wszyscy w umocnienia (Battle.fortification); Celne oko i Zapas strzał: klasa
## strzelecka; Mocne domy: budynki poza umocnieniami i Kopcem; Czujne wieże: strzały i kule baszt oraz strzały donżonu; Zimna krew: początek
## bitwy w sekundach; Artylerzysta: tempo artylerii, a w obronie także dział w basztach.
const HARDENED_HP_PERCENT := 108
const PURSUIT_PERCENT := 115
const STURDY_ENGINES_HP_PERCENT := 110
const BREACH_PERCENT := 110
const SHARP_EYE_PERCENT := 105
const FULL_QUIVERS_RATE_PERCENT := 110
const STRONG_HOUSES_HP_PERCENT := 110
const WATCHFUL_TOWERS_PERCENT := 110
const SONG_MORALE := 5
const COLD_BLOOD_S := 30
const GUNNER_RATE_PERCENT := 120
## Perki epoki V (#1265, ADR 0223, TYMCZASOWE). Saper: Podkop ataku i Kontrminy obrony ×1,25. Taktyk (atak): oddział, który
## rusza po sekundach albo po innym oddziale, ma ×1,1 obrażeń przez TACTICIAN_S sekund od swojego pierwszego trafienia.
const SAPPER_WORK_PERCENT := 125
const TACTICIAN_PERCENT := 110
const TACTICIAN_S := 15
## Perk epoki VI (#117, ADR 0239, TYMCZASOWE). Sztab: jednostki strony, w ataku i w obronie, ×1,05 obrażeń. Strzał i dział
## z budynków nie wzmacnia.
const HEADQUARTERS_PERCENT := 105
## Unikalni generałowie (#826, ADR 0115, TYMCZASOWE): Łucznik, Łucznik refleksyjny i Oszczepnik ×1,15 obrażeń (jednostki
## i budynki); Podpalacz ×1,25 obrażeń w budynki; komendant obrony Strażnik bramy: brama ×1,25 wytrzymałości;
## Tarczownik dostaje od strzał ×0,8.
const BOW_MASTER_PERCENT := 115
const FIRE_LORD_PERCENT := 125
const GATE_WARDEN_HP_PERCENT := 125
const SHIELD_MASTER_ARROW_PERCENT := 80
## Generałowie epoki IV (#111, ADR 0201, TYMCZASOWE): Działomistrz: artyleria strony i działa w basztach komendanta obrony
## +15% zasięgu, co najmniej +1 kratka (gunner_range); Hetman taboru: strzelcy atakującego osłaniani przez Wóz wojenny
## +20% obrażeń; Kondotier: oddziały ataku +1 szybkości, piechota ataku +5% obrażeń; komendant obrony Starosta
## barbakanu: Barbakan i Brama +20% wytrzymałości.
const MASTER_GUNNER_RANGE_PERCENT := 115
const WAGON_HETMAN_PERCENT := 120
const CONDOTTIERO_SPEED := 1
const CONDOTTIERO_INFANTRY_PERCENT := 105
const BARBICAN_WARDEN_HP_PERCENT := 120
## Generałowie epoki V (#114, ADR 0221, TYMCZASOWE): Inżynier fortyfikacji: Podkop atakującego 30% szybciej; Pułkownik jazdy:
## COLONEL_UNITS ataku +15% obrażeń w jednostki i budynki; Rotmistrz najemny: lekka jazda ataku (LIGHT_CAVALRY) +20%
## szybkości; komendant obrony Obrońca bastionu: Bastion i Rawelin +15% wytrzymałości.
const FORT_ENGINEER_MINE_PERCENT := 130
## Kontrminy (O18, #1263) załogi pod komendą Inżyniera fortyfikacji: 2× szybciej.
const FORT_ENGINEER_COUNTERMINE_PERCENT := 200
const CAVALRY_COLONEL_PERCENT := 115
const COLONEL_UNITS: Array[int] = [UnitTypes.Unit.HUSSAR, UnitTypes.Unit.REITER, UnitTypes.Unit.DRAGOON,
		UnitTypes.Unit.UHLAN, UnitTypes.Unit.CUIRASSIER]
const MERCENARY_CAPTAIN_SPEED_PERCENT := 120
const LIGHT_CAVALRY: Array[int] = [UnitTypes.Unit.RIDER, UnitTypes.Unit.HARCOWNIK, UnitTypes.Unit.MOUNTED_CROSSBOWMAN,
		UnitTypes.Unit.REITER, UnitTypes.Unit.DRAGOON, UnitTypes.Unit.UHLAN]
const BASTION_DEFENDER_HP_PERCENT := 115
## Generałowie epoki VI (#117, ADR 0239, TYMCZASOWE): Marszałek: marsz i praca oddziałów ataku (jak Musztra) +10%
## i +10 morale ataku; komendant obrony Komendant twierdzy: strzały i działa COMMANDANT_KINDS +15% obrażeń; Generał artylerii:
## FIELD_ARTILLERY ataku +15% obrażeń; Pułkownik gwardii: GUARD_UNITS ataku +10% obrażeń, a morale ich oddziałów nie spada
## poniżej GUARD_MORALE_MIN.
const MARSHAL_PACE_PERCENT := 110
const MARSHAL_MORALE := 10
const COMMANDANT_PERCENT := 115
const COMMANDANT_KINDS: Array[int] = [BuildingTypes.Kind.BASTION, BuildingTypes.Kind.CASEMATE, BuildingTypes.Kind.REDOUBT,
		BuildingTypes.Kind.LUNETTE]
const ARTILLERY_GENERAL_PERCENT := 115
const FIELD_ARTILLERY: Array[int] = [UnitTypes.Unit.FIELD_GUN, UnitTypes.Unit.TWELVE_POUNDER,
		UnitTypes.Unit.HORSE_ARTILLERY, UnitTypes.Unit.HOWITZER]
const GUARD_COLONEL_PERCENT := 110
const GUARD_MORALE_MIN := 40
const GUARD_UNITS: Array[int] = [UnitTypes.Unit.MUSKETEER, UnitTypes.Unit.FUSILIER, UnitTypes.Unit.GRENADIER]

const MESSAGES: Array[String] = ["", "Masz już 3 generałów", "Ten generał już służy",
		"Brakuje złota", "Nie ma takiego generała", "Najwyższy poziom w tej wersji",
		"Za mało doświadczenia", "Perk dodatkowy od poziomu 3", "Perk już wybrany",
		"Ten perk od późniejszej epoki", "Najpierw zbuduj Dwór", "Brakuje złota z PvP",
		"Tego generała kupisz w Targu", "Tego generała nie ma w rezerwie", "Tego generała zdobywa się w drafcie",
		"Ten perk nie pasuje do tego generała", "Ten poziom jest od późniejszej epoki"]


## Generał gracza: rodzaj, poziom 1..MAX_LEVEL, doświadczenie i perki dodatkowe (Perk.NONE do wyboru). Drugi perk jest
## w zapisie tylko wybrany, więc zapis generała bez niego wygląda jak przed #1264.
class General:
	extends RefCounted
	var kind := 0
	var level := 1
	var xp := 0
	var perk: int = Perk.NONE
	var perk2: int = Perk.NONE

	func has_perk(p: int) -> bool:
		return (perk == p and level >= PERK_LEVEL) or (perk2 == p and level >= PERK2_LEVEL)

	## Perk na miejscu `slot` (0 albo 1).
	func perk_at(slot: int) -> int:
		return perk2 if slot == 1 else perk

	func set_perk(slot: int, p: int) -> void:
		if slot == 1:
			perk2 = p
		else:
			perk = p

	## Wybrane perki, w kolejności miejsc.
	func perks() -> Array[int]:
		var out: Array[int] = []
		for slot in SLOT_LEVELS.size():
			if perk_at(slot) != Perk.NONE:
				out.append(perk_at(slot))
		return out

	## Pierwsze miejsce odblokowane poziomem, ale bez perka; -1, gdy takiego nie ma.
	func empty_slot() -> int:
		for slot in SLOT_LEVELS.size():
			if level >= SLOT_LEVELS[slot] and perk_at(slot) == Perk.NONE:
				return slot
		return -1

	func to_dict() -> Dictionary:
		var d := {"kind": kind, "level": level, "xp": xp, "perk": perk}
		if perk2 != Perk.NONE:
			d["perk2"] = perk2
		return d

	func duplicate_general() -> General:
		return Generals.general_from(to_dict())


## PD za jedną obronę przed graczem: rosnący numer z serwera, komendant z chwili ataku i liczba PD.
class DefenseXp:
	extends RefCounted
	var id := 0
	var general := -1
	var xp := 0


## Generałowie w kolejności rekrutacji.
var roster: Array[General] = []
## Generałowie ze sklepu zdjęci z miejsca (#788): bez limitu, nie dowodzą.
var reserve: Array[General] = []
## Rodzaj generała dowodzącego atakiem albo -1 (bez generała).
var attack_kind := -1
## Złoto z łupów PvP jeszcze niewydane na poziomy ponad PVE_LEVEL (część złota w zamku).
var pvp_gold := 0
## Ile razy gracz zapłacił za zmianę perka (#1184): tylko rośnie, serwer liczy z niego wydatek, gdy między zapisami było
## kilka zmian.
var perk_changes := 0
## Numer ostatniej obrony przed graczem, za którą komendant dostał już PD (ADR 0163, DefenseXp).
var defense_xp_id := 0


static func count() -> int:
	return NAMES.size()


## Zasięg `cells` kratek z Działomistrzem (#111): +MASTER_GUNNER_RANGE_PERCENT% w dół, ale co najmniej +1 kratka.
static func gunner_range(cells: int) -> int:
	@warning_ignore("integer_division")
	return maxi(cells + 1, cells * MASTER_GUNNER_RANGE_PERCENT / 100)


## Czy generał `kind` jest ze sklepu (SHOP).
static func is_shop(kind: int) -> bool:
	return kind >= 0 and kind < count() and SHOP[kind]


## Czy generał `kind` jest unikalny (UNIQUE, nagroda top 4).
static func is_unique(kind: int) -> bool:
	return kind >= 0 and kind < count() and UNIQUE[kind]


## Czy generał `kind` nie werbuje się w Dworze i po zdjęciu czeka w rezerwie: ze sklepu albo unikalny.
static func is_kept(kind: int) -> bool:
	return is_shop(kind) or is_unique(kind)


## Rodzaje epoki `age` (KIND_AGE) w kolejności panelu (#598): najpierw zwykli, na końcu ze sklepu. Bez unikalnych
## (mają w panelu własną zakładkę, `unique_owned`).
static func kinds_in_age(age: int) -> Array[int]:
	var out: Array[int] = []
	for shop: bool in [false, true]:
		for k in count():
			if KIND_AGE[k] == age and SHOP[k] == shop and not UNIQUE[k]:
				out.append(k)
	return out


## Imię i funkcja, np. „Aren, Wódz drużyny”.
static func full_name(kind: int) -> String:
	return "%s, %s" % [GIVEN_NAMES[kind], Lang.t(NAMES[kind])]


## Specjalizacje rodzaju `kind` (Spec), główna pierwsza.
static func specs(kind: int) -> Array[int]:
	var out: Array[int] = []
	for s: Variant in SPECS[kind]:
		out.append(int(s))
	return out


## Specjalizacje jako tekst, np. „Atak” albo „Atak, obrona”.
static func spec_label(kind: int) -> String:
	var parts: PackedStringArray = []
	for s in specs(kind):
		parts.append(Lang.t(SPEC_NAMES[s]))
	var text := ", ".join(parts)
	return text.left(1).to_upper() + text.substr(1)


## Generał z danych (zapis, kopia zamku z serwera) albo null przy złym wpisie. Poziom i perk są
## przycinane do zakresów gry, więc obcy zamek nie wstawi do bitwy generała spoza gry.
static func general_from(v: Variant) -> General:
	if not v is Dictionary:
		return null
	var d := v as Dictionary
	var kind := _int_of(d.get("kind"), -1)
	if kind < 0 or kind >= count():
		return null
	var g := General.new()
	g.kind = kind
	g.level = clampi(_int_of(d.get("level"), 1), 1, MAX_LEVEL)
	g.xp = clampi(_int_of(d.get("xp"), 0), 0, XP_MAX)
	var perk := _int_of(d.get("perk"), Perk.NONE)
	g.perk = perk if fits(kind, perk) and g.level >= PERK_LEVEL else Perk.NONE  # perk spoza tematu (sprzed #1184) znika
	var perk2 := _int_of(d.get("perk2"), Perk.NONE)
	g.perk2 = perk2 if fits(kind, perk2) and g.level >= PERK2_LEVEL and perk2 != g.perk else Perk.NONE
	return g


## Liczba całkowita z JSON (int albo float bez części ułamkowej), inaczej `fallback`.
static func _int_of(v: Variant, fallback: int) -> int:
	if v is int:
		return int(v)
	if v is float and float(v) == floorf(float(v)):
		return int(v)
	return fallback


func get_general(kind: int) -> General:
	for g in roster:
		if g.kind == kind:
			return g
	return null


func has_general(kind: int) -> bool:
	return get_general(kind) != null


## Generał ze sklepu albo unikalny `kind` w rezerwie albo null.
func reserved(kind: int) -> General:
	for g in reserve:
		if g.kind == kind:
			return g
	return null


## Czy gracz ma generała `kind`: na miejscu albo w rezerwie.
func owns(kind: int) -> bool:
	return has_general(kind) or reserved(kind) != null


## Rodzaje do rekrutacji w Dworze w epoce `age`, których gracz jeszcze nie ma (bez generałów ze sklepu i unikalnych).
func recruitable(age: int) -> Array[int]:
	var out: Array[int] = []
	for k in count():
		if KIND_AGE[k] <= age and not SHOP[k] and not UNIQUE[k] and not has_general(k):
			out.append(k)
	return out


static func recruit_cost() -> Array[int]:
	var cost: Array[int] = []
	cost.resize(EconomyConfig.count())
	cost.fill(0)
	cost[R.GOLD] = RECRUIT_GOLD
	return cost


## Złoto za awans generała na poziom `level` (koszt w kolejności EconomyConfig.Res).
static func level_cost(level: int) -> Array[int]:
	var cost: Array[int] = []
	cost.resize(EconomyConfig.count())
	cost.fill(0)
	cost[R.GOLD] = LEVEL_GOLD[clampi(level, 0, MAX_LEVEL)]
	return cost


## Czemu nie da się zrekrutować generała `kind` (Result), albo OK. `has_manor`: rekrutacja jest w Dworze.
func recruit_problem(kind: int, age: int, economy: Economy, has_manor: bool = true) -> int:
	if kind < 0 or kind >= count() or KIND_AGE[kind] > age:
		return Result.UNKNOWN
	if SHOP[kind]:
		return Result.SHOP_ONLY
	if UNIQUE[kind]:
		return Result.REWARD_ONLY
	if not has_manor:
		return Result.NO_MANOR
	if has_general(kind):
		return Result.TAKEN
	if roster.size() >= MAX:
		return Result.FULL
	if not economy.can_afford(recruit_cost()):
		return Result.NO_GOLD
	return Result.OK


## Generał ze sklepu kupiony na serwerze (#599, `shop_claim`): dopisany bez opłaty rekrutacji. Cenę zdejmuje serwer
## przy najbliższym zapisie zamku (`loot_applied`), więc złota tu nie ruszamy. Serwer sprawdził już miejsce, złoto
## i epokę; tu tylko pilnujemy, żeby nie dopisać go dwa razy ani ponad MAX. Zwraca Result.
func add_bought(kind: int) -> int:
	if not is_shop(kind):
		return Result.UNKNOWN
	if owns(kind):
		return Result.TAKEN
	if roster.size() >= MAX:
		return Result.FULL
	var g := General.new()
	g.kind = kind
	roster.append(g)
	return Result.OK


## Unikalni generałowie, których gracz ma (na miejscu albo w rezerwie), w kolejności rodzajów.
func unique_owned() -> Array[int]:
	var out: Array[int] = []
	for k in count():
		if UNIQUE[k] and owns(k):
			out.append(k)
	return out


## Unikalny generał zdobyty w drafcie (#826, odpowiedź `rulers`): dopisany od poziomu 1 bez opłaty, na wolne miejsce,
## a przy pełnym składzie do rezerwy. Serwer przyjmuje go tylko zdobytego. Zwraca Result (TAKEN, gdy już jest).
func add_unique(kind: int) -> int:
	if not is_unique(kind):
		return Result.UNKNOWN
	if owns(kind):
		return Result.TAKEN
	var g := General.new()
	g.kind = kind
	if roster.size() >= MAX:
		reserve.append(g)
	else:
		roster.append(g)
	return Result.OK


## Czemu generała ze sklepu `kind` nie da się teraz kupić za `price_gold` (Result: TAKEN, FULL, NO_GOLD), albo OK.
## Rozstrzyga i tak serwer.
func buy_problem(kind: int, price_gold: int, economy: Economy) -> int:
	if owns(kind):
		return Result.TAKEN
	if roster.size() >= MAX:
		return Result.FULL
	if economy.amounts[R.GOLD] < price_gold:
		return Result.NO_GOLD
	return Result.OK


func recruit(kind: int, age: int, economy: Economy, has_manor: bool = true) -> int:
	var problem := recruit_problem(kind, age, economy, has_manor)
	if problem != Result.OK:
		return problem
	economy.spend(recruit_cost())
	var g := General.new()
	g.kind = kind
	roster.append(g)
	return Result.OK


## Zwolnienie generała `kind` z miejsca (#788): zwykły znika na dobre, kupiony w sklepie i unikalny (#826) idą do rezerwy.
## Zdejmuje go z dowództwa ataku (komendanta obrony zdejmuje main.gd). Zwraca Result.
func dismiss(kind: int) -> int:
	var g := get_general(kind)
	if g == null:
		return Result.UNKNOWN
	roster.erase(g)
	if is_kept(kind):
		reserve.append(g)
	if attack_kind == kind:
		attack_kind = -1
	return Result.OK


static func restore_cost() -> Array[int]:
	var cost: Array[int] = []
	cost.resize(EconomyConfig.count())
	cost.fill(0)
	cost[R.GOLD] = RESTORE_GOLD
	return cost


## Czemu generała `kind` nie da się przywrócić z rezerwy (Result: NOT_RESERVED, FULL, NO_GOLD), albo OK.
func restore_problem(kind: int, economy: Economy) -> int:
	if reserved(kind) == null:
		return Result.NOT_RESERVED
	if roster.size() >= MAX:
		return Result.FULL
	if not economy.can_afford(restore_cost()):
		return Result.NO_GOLD
	return Result.OK


## Przywrócenie z rezerwy na wolne miejsce za RESTORE_GOLD, z poziomem, PD i perkiem.
func restore(kind: int, economy: Economy) -> int:
	var problem := restore_problem(kind, economy)
	if problem != Result.OK:
		return problem
	var g := reserved(kind)
	economy.spend(restore_cost())
	reserve.erase(g)
	roster.append(g)
	return Result.OK


## Czy generał z poziomu `level` może szkolić się dalej w zamku epoki `age` (LEVEL_AGE).
static func next_level_open(level: int, age: int) -> bool:
	return level < MAX_LEVEL and LEVEL_AGE[level + 1] <= age


## Czemu generał `kind` nie może awansować w zamku epoki `age`, albo OK.
func promote_problem(kind: int, age: int, economy: Economy) -> int:
	var g := get_general(kind)
	if g == null:
		return Result.UNKNOWN
	if g.level >= MAX_LEVEL:
		return Result.MAX_LEVEL
	if not next_level_open(g.level, age):
		return Result.LEVEL_LOCKED
	if g.xp < LEVEL_XP[g.level + 1]:
		return Result.NO_XP
	if not economy.can_afford(level_cost(g.level + 1)):
		return Result.NO_GOLD
	if pvp_gold < pvp_gold_need(kind):
		return Result.NO_PVP_GOLD
	return Result.OK


func promote(kind: int, age: int, economy: Economy) -> int:
	var problem := promote_problem(kind, age, economy)
	if problem != Result.OK:
		return problem
	var g := get_general(kind)
	economy.spend(level_cost(g.level + 1))
	pvp_gold -= pvp_gold_need(kind)
	g.xp -= LEVEL_XP[g.level + 1]
	g.level += 1
	return Result.OK


## Wszystkie PD, które generał zebrał: niewydane i zużyte na awanse (tak liczy je serwer).
static func total_xp(g: General) -> int:
	var spent := 0
	for l in range(2, g.level + 1):
		spent += LEVEL_XP[l]
	return g.xp + spent


## Całe złoto wydane na generała: rekrutacja i awanse (tak liczy je serwer).
static func total_gold(g: General) -> int:
	var spent := RECRUIT_GOLD
	for l in range(2, g.level + 1):
		spent += LEVEL_GOLD[l]
	return spent


## Morale, które generał `g` daje wszystkim oddziałom strony na start bitwy: Wódz, Wieszcz i perk Pieśń (#1184).
static func start_morale(g: General) -> int:
	var out := SONG_MORALE if g.has_perk(Perk.SONG) else 0
	if g.kind == Kind.CHIEF:
		out += CHIEF_MORALE
	if g.kind == Kind.SEER:
		out += SEER_MORALE
	return out


## Czy perk `perk` jest w temacie generała `kind` (bez względu na epokę).
static func fits(kind: int, perk: int) -> bool:
	return kind >= 0 and kind < count() and (THEME_PERKS[KIND_THEME[kind]] as Array).has(perk)


## Perki dodatkowe generała `kind` do wyboru w zamku epoki `age`, od najstarszej epoki (#1184).
static func perks_for(kind: int, age: int) -> Array[int]:
	var out: Array[int] = []
	for p: int in THEME_PERKS[KIND_THEME[kind]]:
		if PERK_AGE[p] <= age:
			out.append(p)
	return out


static func perk_change_cost() -> Array[int]:
	var cost: Array[int] = []
	cost.resize(EconomyConfig.count())
	cost.fill(0)
	cost[R.GOLD] = PERK_CHANGE_GOLD
	return cost


## Czy generał `kind` może zmienić któryś perk w epoce `age`: ma już perk i jest inny do wyboru.
func can_change_perk(kind: int, age: int) -> bool:
	var g := get_general(kind)
	if g == null or g.level < PERK_LEVEL or g.perk == Perk.NONE:
		return false
	return perks_for(kind, age).any(func(p: int) -> bool: return not g.perks().has(p))


## Wybór perka dodatkowego generała `kind` na miejsce `slot` (od poziomu SLOT_LEVELS): pierwszy wybór na miejsce za darmo,
## zmiana za PERK_CHANGE_GOLD. Ten sam perk nie zajmie obu miejsc.
func choose_perk(kind: int, perk: int, age: int, economy: Economy, slot: int = 0) -> int:
	var g := get_general(kind)
	if g == null or perk < 0 or perk >= PERK_NAMES.size():
		return Result.UNKNOWN
	if g.level < SLOT_LEVELS[slot]:
		return Result.NO_PERK_YET
	if g.perks().has(perk):
		return Result.PERK_SET
	if not fits(kind, perk):
		return Result.WRONG_THEME
	if PERK_AGE[perk] > age:
		return Result.PERK_LOCKED
	if g.perk_at(slot) != Perk.NONE:
		if not economy.can_afford(perk_change_cost()):
			return Result.NO_GOLD
		economy.spend(perk_change_cost())
		perk_changes += 1
	g.set_perk(slot, perk)
	return Result.OK


## Doświadczenie po bitwie dla generała `kind` (brak generała: nic). Zwraca, ile przybyło.
## Bitwa z botem albo fala PvE (`pvp` false) daje PD tylko do pierwszego awansu: generałowi poziomu 1
## najwyżej tyle, ile kosztuje poziom PVE_LEVEL, a od niego nic. PvP daje PD zawsze.
func add_battle_xp(kind: int, won: bool, pvp: bool = false) -> int:
	var g := get_general(kind)
	if g == null:
		return 0
	var cap := XP_MAX if pvp else (LEVEL_XP[PVE_LEVEL] if g.level < PVE_LEVEL else 0)
	return _add_xp(g, XP_BATTLE + (XP_WIN if won else 0), cap)


## PD z obron przed graczami (ADR 0163), które przyznał serwer: każda obrona raz, po jej numerze, dla generała,
## który wtedy dowodził. Obrona generała, którego już nie ma, przepada. Zwraca, ile PD przybyło łącznie.
func add_defense_xp(rows: Array[DefenseXp]) -> int:
	var total := 0
	for row in rows:
		if row.id <= defense_xp_id:
			continue
		defense_xp_id = row.id
		var g := get_general(row.general)
		if g != null:
			total += _add_xp(g, row.xp, XP_MAX)
	return total


static func _add_xp(g: General, amount: int, cap: int) -> int:
	var before := g.xp
	g.xp = maxi(before, mini(cap, before + amount))
	return g.xp - before


## Złoto z łupów PvP, którego wymaga następny awans generała `kind` (#1158): koszt poziomu ponad PVE_LEVEL,
## 0 bez generała, na najwyższym poziomie i przy awansie, który PvP nie wymaga.
func pvp_gold_need(kind: int) -> int:
	var g := get_general(kind)
	if g == null or g.level >= MAX_LEVEL or g.level + 1 <= PVE_LEVEL:
		return 0
	return LEVEL_GOLD[g.level + 1]


## Złoto z łupu PvP (z odpowiedzi serwera) do puli na poziomy ponad PVE_LEVEL.
func add_pvp_gold(amount: int) -> void:
	pvp_gold = clampi(pvp_gold + maxi(0, amount), 0, 10000000)


## Ustawia generała ataku (-1: bez generała). Komendant obrony (`commander`) nie może dowodzić też
## atakiem, a generał, którego gracz nie ma, nie zostaje wybrany. Zwraca ustawiony rodzaj.
func set_attack(kind: int, commander: int = -1) -> int:
	attack_kind = kind if kind >= 0 and has_general(kind) and kind != commander else -1
	return attack_kind


## Generał ataku do bitwy (kopia) albo null.
func attack_general() -> General:
	var g := get_general(attack_kind)
	return g.duplicate_general() if g != null else null


## Kolejny generał ataku przy przełączaniu na ekranie planu: brak → generałowie po kolei (bez komendanta).
func next_attack(commander: int = -1) -> int:
	var options: Array[int] = [-1]
	for g in roster:
		if g.kind != commander:
			options.append(g.kind)
	var i := options.find(attack_kind)
	return set_attack(options[(i + 1) % options.size()], commander)


## Krótki opis generała, np. „Aren, Wódz drużyny, poz. 2”.
static func label(g: General) -> String:
	return Lang.t("%s, poz. %d") % [full_name(g.kind), g.level] if g != null else Lang.t("brak")


func save_data() -> Dictionary:
	var list: Array = []
	for g in roster:
		list.append(g.to_dict())
	var d := {"roster": list, "attack": attack_kind, "pvp_gold": pvp_gold}
	if not reserve.is_empty():
		var kept: Array = []
		for g in reserve:
			kept.append(g.to_dict())
		d["reserve"] = kept
	if perk_changes > 0:
		d["perk_changes"] = perk_changes
	return d


## Odczyt zapisu (także z kopii zamku innego gracza). Złe wpisy i powtórzone rodzaje są pomijane,
## a w rezerwie także generałowie spoza sklepu; zwraca, ile pominięto.
func load_data(d: Dictionary) -> int:
	roster.clear()
	reserve.clear()
	attack_kind = -1
	var skipped := 0
	var raw: Variant = d.get("roster", [])
	if raw is Array:
		for e: Variant in raw as Array:
			var g := general_from(e)
			if g == null or has_general(g.kind) or roster.size() >= MAX:
				skipped += 1
				continue
			roster.append(g)
	var raw_reserve: Variant = d.get("reserve", [])
	if raw_reserve is Array:
		for e: Variant in raw_reserve as Array:
			var g := general_from(e)
			if g == null or not is_kept(g.kind) or owns(g.kind):
				skipped += 1
				continue
			reserve.append(g)
	set_attack(_int_of(d.get("attack"), -1))
	pvp_gold = clampi(_int_of(d.get("pvp_gold"), 0), 0, 10000000)
	perk_changes = clampi(_int_of(d.get("perk_changes"), 0), 0, 1000000)
	return skipped
