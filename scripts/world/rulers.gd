class_name Rulers
extends RefCounted
## Władcy zamku (#228). Na start każdy gracz dostaje domyślnego władcę bez żadnych premii, żeby
## wybór postaci nie blokował pierwszej synchronizacji zamku (#23). Każdy władca ma najwyżej jeden perk
## wrodzony (#308, ADR 0002) z osobnej puli, innej niż perki z technologii (RulerPerks). Perk z technologii gracz
## odblokowuje badaniem niezależnie od władcy.
## Władcy sezonowi (#816, ADR 0096, 0112): Wojewoda, Starosta, Komes i Wódz, bez imion i bez płci. Top 4 od Złotej
## dostaje ich w drafcie po sezonie, a gracz wybiera jednego na start kolejnego sezonu (serwer, RulerNet). Identyfikatory
## są takie same jak na serwerze. Liczby perków są tymczasowe (ADR 0096); działają w grze od #872: w bitwie
## (Battle.set_ruler, BuildGrid.ruler obrońcy), w łupie z PvP (BattleResult), w szkoleniu i utrzymaniu armii (Recruitment),
## w produkcji (Economy.rates) i w czasie budowy (BuildQueue). Te same liczby liczy serwer (migracja `*_ruler_innate_perks.sql`).
## Wikingowie (#270, ADR 0192): Jarl i Konung, władcy na jeden zamek. Gracz wybiera ich tylko przy nowym zamku, gdy ma
## ich na serwerze (RulerNet.State.vikings). Perki (#1213) działają w bitwie na klasy jednostek, więc we wszystkich epokach.
## Wikingowie mur stawiają dopiero od epoki III (`forbids`); serwer odrzuca zapis z ostrokołem (migracja `*_viking_perks.sql`).
## Mieszko I i Jan III (#1351, ADR 0238): zakup, wybór i cofnięcie jak u wikingów (`CASTLE_RULERS`), ale z ostrokołem.
## Perki (#1353) działają w bitwie na klasy jednostek, jak u wikingów, w ataku na graczy i zamki-boty.
## Władcy testerów (#1390, ADR 0247): Żelazny Strażnik, Zegarmistrz i Alchemik, prezent od admina za testy, nigdy na
## sprzedaż. Wybór jak u wikingów, a perki działają tylko w zamku: czas budowy, badań i szkolenia oraz żywność. Szybszą
## budowę, badania i żywność liczy też serwer (migracja `*_tester_rulers.sql`).
## Władcy pustyni Saladyn i Al-Mansur (#1405, ADR 0250): wybór i cofnięcie jak u wikingów, z ostrokołem. Wygląd
## jest w DesertLooks. Perki (#1408) działają w bitwie, a serwer tylko podaje władców obu stron.
## Krzyżowcy de Molay i von Jungingen (#1427, ADR 0252): wybór i cofnięcie jak u wikingów, z ostrokołem. Wygląd
## jest w CrusaderLooks. Perki (#1430) działają w bitwie, a serwer tylko podaje władców obu stron.
## Władcy Japonii Nobunaga i Ieyasu (#1451, ADR 0254): wybór i cofnięcie jak u wikingów, z ostrokołem. Wygląd
## jest w JapanLooks. Perki (#1454) działają w bitwie, a serwer tylko podaje władców obu stron.

## Identyfikator domyślnego władcy w profilu gracza.
const DEFAULT := "kasztelan"

const WOJEWODA := "wojewoda"
const STAROSTA := "starosta"
const KOMES := "komes"
const WODZ := "wodz"
## Władcy sezonowi w stałej kolejności draftu (jak `private.season_ruler_ids` na serwerze).
const SEASONAL: Array[String] = [WOJEWODA, STAROSTA, KOMES, WODZ]

const JARL := "jarl"
const KONUNG := "konung"
## Wikingowie w kolejności z katalogu (jak `private.viking_ruler_ids` na serwerze).
const VIKINGS: Array[String] = [JARL, KONUNG]

const MIESZKO := "mieszko"
const JAN := "jan"

const STRAZNIK := "straznik"
const ZEGARMISTRZ := "zegarmistrz"
const ALCHEMIK := "alchemik"
## Władcy testerów w kolejności z katalogu.
const TESTERS: Array[String] = [STRAZNIK, ZEGARMISTRZ, ALCHEMIK]

const SALADYN := "saladyn"
const MANSUR := "mansur"
## Władcy pustyni w kolejności z katalogu.
const DESERT: Array[String] = [SALADYN, MANSUR]

const MOLAY := "molay"
const JUNGINGEN := "jungingen"
## Krzyżowcy w kolejności z katalogu.
const CRUSADERS: Array[String] = [MOLAY, JUNGINGEN]

const NOBUNAGA := "nobunaga"
const IEYASU := "ieyasu"
## Władcy Japonii w kolejności z katalogu.
const JAPAN: Array[String] = [NOBUNAGA, IEYASU]

## Władcy ze stylem na jeden zamek w kolejności z katalogu (jak `private.castle_ruler_ids` na serwerze).
const CASTLE_RULERS: Array[String] = [JARL, KONUNG, MIESZKO, JAN, STRAZNIK, ZEGARMISTRZ, ALCHEMIK, SALADYN, MANSUR,
		MOLAY, JUNGINGEN, NOBUNAGA, IEYASU]

## Nazwy władców w UI.
const NAMES := {
	DEFAULT: "Kasztelan",
	WOJEWODA: "Wojewoda",
	STAROSTA: "Starosta",
	KOMES: "Komes",
	WODZ: "Wódz",
	JARL: "Jarl",
	KONUNG: "Konung",
	MIESZKO: "Mieszko I",
	JAN: "Jan III",
	STRAZNIK: "Żelazny Strażnik",
	ZEGARMISTRZ: "Zegarmistrz",
	ALCHEMIK: "Alchemik",
	SALADYN: "Saladyn",
	MANSUR: "Al-Mansur",
	MOLAY: "de Molay",
	JUNGINGEN: "von Jungingen",
	NOBUNAGA: "Nobunaga",
	IEYASU: "Ieyasu",
}

## Perk wrodzony władcy (#308): plus i minus jedną linią albo pusty napis. Domyślny władca nie ma żadnego.
const INNATE := {
	DEFAULT: "",
	WOJEWODA: "Szkolenie -20% czasu, żywność armii +15%",
	STAROSTA: "Drewno i kamień +15%, morale obrony -10",
	KOMES: "Pułapki +20%, budowa gospodarcza +10% czasu",
	WODZ: "Morale ataku +10 na start, łup z PvP -10%",
	JARL: "Lekka w ataku +1 szybkości, mury i brama -10%",
	KONUNG: "Ciężka -15% od strzał, strzelcy -10% obrażeń",
	MIESZKO: "Piechota w obronie bije +10%, morale ataku -5",
	JAN: "Konnica ataku -10% od strzał, ciężka bije -10%",
	STRAZNIK: "Budowa -5% czasu, szkolenie +5% czasu",
	ZEGARMISTRZ: "Badania -5% czasu, szkolenie +5% czasu",
	ALCHEMIK: "Żywność +5%, budowa gospodarcza +5% czasu",
	SALADYN: "Morale atakujących go -10, ciężka bije -10%",
	MANSUR: "Strzelcy ataku biją +10%, konnica bije -10%",
	MOLAY: "Konnica ataku bije +10%, strzelcy biją -10%",
	JUNGINGEN: "Mury i brama +10%, lekka bije -10%",
	NOBUNAGA: "Strzelcy obrony biją +10%, konnica bije -10%",
	IEYASU: "Morale załogi wroga -10, lekka bije -10%",
}

## Wojewoda: czas szkolenia jednostek (bez generałów) w procentach i utrzymanie armii w procentach, w górę.
const WOJEWODA_TRAIN_PERCENT := 80
const WOJEWODA_UPKEEP_PERCENT := 115
## Starosta: punkty procentowe produkcji drewna i kamienia (jak Gospodarny) i morale załogi na start bitwy.
const STAROSTA_PRODUCTION_BONUS := 15
const STAROSTA_DEFENSE_MORALE := -10
## Komes: obrażenia pułapek obrońcy i czas budowy budynków z kategorii Gospodarka, w procentach.
const KOMES_TRAP_PERCENT := 120
const KOMES_BUILD_PERCENT := 110
## Wódz: morale oddziałów atakującego na start bitwy i łup z PvP w procentach (po Łupieżcy, przed doktryną).
const WODZ_ATTACK_MORALE := 10
const WODZ_LOOT_PERCENT := 90
## Jarl, „Nagły najazd” (#1213, TYMCZASOWE): szybkość lekkiej piechoty atakującego i wytrzymałość własnego wału, muru,
## ostrokołu, Pomostu i bramy w procentach.
const JARL_LIGHT_SPEED := 1
const JARL_WALL_HP_PERCENT := 90
## Konung, „Mur tarcz” (#1213, TYMCZASOWE): obrażenia od strzał w ciężką piechotę i obrażenia własnej klasy strzeleckiej
## w procentach, w ataku i w obronie.
const KONUNG_ARROW_PERCENT := 85
const KONUNG_RANGED_PERCENT := 90
## Mieszko I, „Cedynia” (#1353, TYMCZASOWE): obrażenia własnej lekkiej i ciężkiej piechoty w obronie w procentach
## i morale oddziałów ataku na start bitwy.
const MIESZKO_INFANTRY_PERCENT := 110
const MIESZKO_ATTACK_MORALE := -5
## Jan III, „Odsiecz” (#1353, TYMCZASOWE): obrażenia od strzał w konnicę ataku i obrażenia własnej ciężkiej piechoty
## w procentach, w ataku i w obronie.
const JAN_ARROW_PERCENT := 90
const JAN_HEAVY_PERCENT := 90
## Saladyn, „Hattin” (#1408, TYMCZASOWE): morale oddziałów atakujących jego zamek na start bitwy, także fal Oblężenia,
## i obrażenia własnej ciężkiej piechoty w procentach, w ataku i w obronie.
const SALADYN_ENEMY_MORALE := -10
const SALADYN_HEAVY_PERCENT := 90
## Al-Mansur, „Tondibi” (#1408, TYMCZASOWE): obrażenia własnej klasy strzeleckiej w ataku i własnej konnicy w siodle
## w procentach, konnicy w ataku i w obronie.
const MANSUR_RANGED_PERCENT := 110
const MANSUR_CAVALRY_PERCENT := 90
## De Molay, „Montgisard” (#1430, TYMCZASOWE): obrażenia własnej konnicy ataku w siodle i własnej klasy strzeleckiej
## w procentach, strzelców w ataku i w obronie.
const MOLAY_CAVALRY_PERCENT := 110
const MOLAY_RANGED_PERCENT := 90
## Von Jungingen, „Montfort” (#1430, TYMCZASOWE): wytrzymałość własnej linii murów z Pomostem i bramy oraz obrażenia
## własnej lekkiej piechoty w procentach, w ataku i w obronie.
const JUNGINGEN_WALL_HP_PERCENT := 110
const JUNGINGEN_LIGHT_PERCENT := 90
## Nobunaga, „Nagashino” (#1454, ADR 0254, TYMCZASOWE): obrażenia własnej klasy strzeleckiej w obronie i własnej konnicy
## w siodle w procentach, konnicy w ataku i w obronie.
const NOBUNAGA_RANGED_PERCENT := 110
const NOBUNAGA_CAVALRY_PERCENT := 90
## Ieyasu, „Sekigahara” (#1454, TYMCZASOWE): morale załogi atakowanego zamku na start bitwy i obrażenia własnej lekkiej
## piechoty w procentach, w ataku i w obronie.
const IEYASU_GARRISON_MORALE := -10
const IEYASU_LIGHT_PERCENT := 90
## Władcy testerów (#1390): czas budowy Strażnika, czas badań Zegarmistrza i czas szkolenia u obu w procentach.
const STRAZNIK_BUILD_PERCENT := 95
const ZEGARMISTRZ_RESEARCH_PERCENT := 95
const TESTER_TRAIN_PERCENT := 105
## Alchemik: punkty procentowe produkcji żywności i czas budowy budynków z kategorii Gospodarka w procentach.
const ALCHEMIK_FOOD_BONUS := 5
const ALCHEMIK_BUILD_PERCENT := 105
## Pierwsza epoka (0 = I), w której wiking stawia mur.
const VIKING_WALL_AGE := 2

## Miejsca na ekranie wyboru władcy w onboardingu: dostępni władcy po kolei, reszta to puste,
## szare miejsca na postacie, które dojdą z #31 i #32.
const SLOTS := 5
const ROSTER: Array[String] = [DEFAULT]
const NO_PERKS := "Brak premii"
const LOCKED_NAME := "Wkrótce"
const LOCKED_INFO := "Nowi władcy dojdą później"


## Władca na miejscu `slot` albo pusty tekst, gdy to puste miejsce.
static func at_slot(slot: int) -> String:
	return ROSTER[slot] if slot >= 0 and slot < ROSTER.size() else ""


## Perk wrodzony władcy jednym tekstem, np. „Brak premii”.
static func perk_text(id: String) -> String:
	var innate := innate_perk(id)
	return Lang.t(NO_PERKS) if innate.is_empty() else innate


static func is_seasonal(id: String) -> bool:
	return SEASONAL.has(id)


static func is_viking(id: String) -> bool:
	return VIKINGS.has(id)


static func is_tester(id: String) -> bool:
	return TESTERS.has(id)


static func is_desert(id: String) -> bool:
	return DESERT.has(id)


static func is_crusader(id: String) -> bool:
	return CRUSADERS.has(id)


static func is_japan(id: String) -> bool:
	return JAPAN.has(id)


## Czy zamek władcy stoi na pustyni (#1407, #1429): u władców pustyni i u krzyżowców. Styl arabski
## budynków (Kasba, Dom mądrości, płaskie dachy) zależy od is_desert.
static func has_desert(id: String) -> bool:
	return is_desert(id) or is_crusader(id)


## Czy na zielonym terenie zamku władcy kwitną wiśnie (#1453): u władców Japonii. Sam wygląd.
static func has_cherries(id: String) -> bool:
	return is_japan(id)


## Czy władcę wybiera się tylko do nowego zamku i rządzi do jego końca (wikingowie, Mieszko I, Jan III, władcy testerów,
## władcy pustyni, krzyżowcy i władcy Japonii).
static func is_castle_ruler(id: String) -> bool:
	return CASTLE_RULERS.has(id)


## Numer portretu `variant` (PortraitArt.variants) władcy `id` w katalogu serwera (`ruler_portrait`); -1: bez numeru,
## także u władców testerów, pustyni, krzyżowców i Japonii, bo mają po jednym portrecie.
static func portrait_item(id: String, variant: int) -> int:
	var at := CASTLE_RULERS.find(id)
	var single := is_tester(id) or is_desert(id) or is_crusader(id) or is_japan(id)
	return at * 2 + variant if at >= 0 and not single else -1


static func is_known(id: String) -> bool:
	return NAMES.has(id)


static func ruler_name(id: String) -> String:
	return Lang.t(str(NAMES.get(id, NAMES[DEFAULT])))


## Perk wrodzony władcy; pusty napis dla domyślnego i nieznanego.
static func innate_perk(id: String) -> String:
	return str(Lang.t(str(INNATE.get(id, ""))))


## Czy władca ma perk wrodzony, który liczy gra: sezonowy albo na jeden zamek.
static func has_innate(id: String) -> bool:
	return is_seasonal(id) or is_castle_ruler(id)


## Władca z danych (profil, odpowiedź serwera): znany identyfikator albo pusty napis. Kasztelan bez perka też jest pusty.
static func innate_id(v: Variant) -> String:
	var id := str(v) if v is String else ""
	return id if has_innate(id) else ""


## Morale oddziałów atakującego z władcą `id` na start bitwy (Wódz, a Mieszko ujemne).
static func attack_morale(id: String) -> int:
	if id == MIESZKO:
		return MIESZKO_ATTACK_MORALE
	return WODZ_ATTACK_MORALE if id == WODZ else 0


## Morale załogi obrońcy z władcą `id` na start bitwy (Starosta, ujemne).
static func defense_morale(id: String) -> int:
	return STAROSTA_DEFENSE_MORALE if id == STAROSTA else 0


## Morale oddziałów, które atakują zamek władcy `id`, na start bitwy (Saladyn, ujemne).
static func enemy_morale(id: String) -> int:
	return SALADYN_ENEMY_MORALE if id == SALADYN else 0


## Morale załogi zamku, który atakuje władca `id`, na start bitwy (Ieyasu, ujemne; sumuje się z defense_morale).
static func garrison_morale(id: String) -> int:
	return IEYASU_GARRISON_MORALE if id == IEYASU else 0


## Obrażenia pułapki `dmg` obrońcy z władcą `id` (Komes +20%, w dół).
static func trap_damage(dmg: int, id: String) -> int:
	if id != KOMES:
		return dmg
	@warning_ignore("integer_division")
	return dmg * KOMES_TRAP_PERCENT / 100


## Łup z PvP atakującego z władcą `id` (Wódz -10%, w dół), jak `end_attack`.
static func pvp_loot(amount: int, id: String) -> int:
	if id != WODZ:
		return amount
	@warning_ignore("integer_division")
	return amount * WODZ_LOOT_PERCENT / 100


## Czas szkolenia jednostki `duration_ms` z władcą `id` (Wojewoda -20%, Strażnik i Zegarmistrz +5%, w dół do pełnych ms),
## Wojewoda jak `private.train_plan`. Serwer nie sprawdza wolniejszego szkolenia, więc +5% liczy tylko telefon.
static func train_ms(duration_ms: int, id: String) -> int:
	var percent := 100
	match id:
		WOJEWODA:
			percent = WOJEWODA_TRAIN_PERCENT
		STRAZNIK, ZEGARMISTRZ:
			percent = TESTER_TRAIN_PERCENT
	@warning_ignore("integer_division")
	return duration_ms * percent / 100


## Czas badania `duration_ms` z władcą `id` (Zegarmistrz -5%, w dół do pełnych ms), jak `private.research_cut`.
static func research_ms(duration_ms: int, id: String) -> int:
	if id != ZEGARMISTRZ:
		return duration_ms
	@warning_ignore("integer_division")
	return duration_ms * ZEGARMISTRZ_RESEARCH_PERCENT / 100


## Utrzymanie armii `food` Ży/h z władcą `id` (Wojewoda +15%, w górę), jak `begin_attack`.
static func upkeep(food: int, id: String) -> int:
	if id != WOJEWODA or food <= 0:
		return food
	@warning_ignore("integer_division")
	return (food * WOJEWODA_UPKEEP_PERCENT + 99) / 100


## Punkty procentowe produkcji surowca `res` z władcą `id` (Starosta: drewno i kamień, Alchemik: żywność), jak `private.production_max`.
static func production_bonus(res: int, id: String) -> int:
	if id == STAROSTA and (res == EconomyConfig.Res.WOOD or res == EconomyConfig.Res.STONE):
		return STAROSTA_PRODUCTION_BONUS
	if id == ALCHEMIK and res == EconomyConfig.Res.FOOD:
		return ALCHEMIK_FOOD_BONUS
	return 0


## Czas budowy `duration_ms` budynku `kind` z władcą `id` (Strażnik -5%, a Gospodarka u Komesa +10%
## i u Alchemika +5%, w dół do pełnych ms). Strażnika zna `private.build_time_cut`, a wolniejszej budowy serwer nie
## sprawdza, więc liczy ją tylko telefon.
static func build_ms(duration_ms: int, kind: int, id: String) -> int:
	var percent := 100
	match id:
		STRAZNIK:
			percent = STRAZNIK_BUILD_PERCENT
		KOMES when BuildingTypes.category(kind) == BuildingTypes.Category.ECONOMY:
			percent = KOMES_BUILD_PERCENT
		ALCHEMIK when BuildingTypes.category(kind) == BuildingTypes.Category.ECONOMY:
			percent = ALCHEMIK_BUILD_PERCENT
	@warning_ignore("integer_division")
	return duration_ms * percent / 100


## Dodatkowa szybkość jednostki `unit` atakującego z władcą `id` (Jarl: lekka piechota).
static func attack_speed(unit: int, id: String) -> int:
	return JARL_LIGHT_SPEED if id == JARL and UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.LIGHT else 0


## Wytrzymałość `hp` budowli `kind` obrońcy z władcą `id` (linia murów z Pomostem i brama: Jarl -10%, von Jungingen
## +10%, w dół).
static func wall_hp(hp: int, kind: int, id: String) -> int:
	if id != JARL and id != JUNGINGEN or not (BuildingTypes.is_wall_line(kind) or kind == BuildingTypes.Kind.GATE):
		return hp
	@warning_ignore("integer_division")
	return hp * (JARL_WALL_HP_PERCENT if id == JARL else JUNGINGEN_WALL_HP_PERCENT) / 100


## Obrażenia `dmg` od strzału w jednostkę `unit` strony z władcą `id`: Konung: ciężka piechota -15%, Jan: konnica
## w ataku -10% (`riding_attack`: jednostka ataku na koniu, więc nie Dragon, który zsiadł), w dół.
static func arrow_damage(dmg: int, unit: int, id: String, riding_attack: bool) -> int:
	if id == JAN and riding_attack:
		@warning_ignore("integer_division")
		return dmg * JAN_ARROW_PERCENT / 100
	if id != KONUNG or UnitTypes.unit_class(unit) != RecruitmentConfig.UnitClass.HEAVY:
		return dmg
	@warning_ignore("integer_division")
	return dmg * KONUNG_ARROW_PERCENT / 100


## Obrażenia `dmg` zadane przez jednostkę `unit` strony z władcą `id`, w dół: Konung i de Molay: klasa strzelecka -10%,
## Jan i Saladyn: ciężka piechota -10%, von Jungingen i Ieyasu: lekka piechota -10%, Mieszko: lekka i ciężka piechota
## w obronie (`defends`) +10%, Al-Mansur i Nobunaga: konnica -10%, gdy jedzie w siodle (`mounted`: Dragon, który zsiadł, bije bez minusa).
## Premie strzelców Al-Mansura i Nobunagi oraz konnicy de Molaya liczy strike_percent.
static func dealt_damage(dmg: int, unit: int, id: String, defends: bool, mounted: bool) -> int:
	var percent := 100
	match UnitTypes.unit_class(unit):
		RecruitmentConfig.UnitClass.RANGED when id == KONUNG:
			percent = KONUNG_RANGED_PERCENT
		RecruitmentConfig.UnitClass.RANGED when id == MOLAY:
			percent = MOLAY_RANGED_PERCENT
		RecruitmentConfig.UnitClass.FAST when id == MANSUR and mounted:
			percent = MANSUR_CAVALRY_PERCENT
		RecruitmentConfig.UnitClass.FAST when id == NOBUNAGA and mounted:
			percent = NOBUNAGA_CAVALRY_PERCENT
		RecruitmentConfig.UnitClass.HEAVY when id == JAN:
			percent = JAN_HEAVY_PERCENT
		RecruitmentConfig.UnitClass.HEAVY when id == SALADYN:
			percent = SALADYN_HEAVY_PERCENT
		RecruitmentConfig.UnitClass.LIGHT when id == JUNGINGEN:
			percent = JUNGINGEN_LIGHT_PERCENT
		RecruitmentConfig.UnitClass.LIGHT when id == IEYASU:
			percent = IEYASU_LIGHT_PERCENT
		RecruitmentConfig.UnitClass.LIGHT, RecruitmentConfig.UnitClass.HEAVY when id == MIESZKO and defends:
			percent = MIESZKO_INFANTRY_PERCENT
	@warning_ignore("integer_division")
	return dmg * percent / 100


## Procent trafienia jednostki `unit` strony z władcą `id`: Al-Mansur, klasa strzelecka w ataku +10%, Nobunaga, klasa strzelecka
## w obronie +10%, de Molay, konnica w ataku +10%, gdy jedzie w siodle (`mounted`: Dragon, który zsiadł, bije bez premii). Bitwa liczy go razem
## z rozrzutem (Battle._strike), bo osobno +10% znikałoby w zaokrągleniu przy słabych strzałach (łucznik 7).
static func strike_percent(unit: int, id: String, defends: bool, mounted: bool) -> int:
	if id == MOLAY and not defends and mounted and UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.FAST:
		return MOLAY_CAVALRY_PERCENT
	if id == MANSUR and not defends and UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.RANGED:
		return MANSUR_RANGED_PERCENT
	if id == NOBUNAGA and defends and UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.RANGED:
		return NOBUNAGA_RANGED_PERCENT
	return 100


## Czy władca `id` nie stawia budynku `kind` na poziomie `level`: wiking nie ma ostrokołu, mur dopiero od epoki III.
static func forbids(id: String, kind: int, level: int) -> bool:
	return is_viking(id) and kind == BuildingTypes.Kind.PALISADE and Ages.of_level(level) < VIKING_WALL_AGE
