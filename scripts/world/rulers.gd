class_name Rulers
extends RefCounted
## Władcy zamku (#228). Na start każdy gracz dostaje domyślnego władcę bez żadnych premii, żeby
## wybór postaci nie blokował pierwszej synchronizacji zamku (#23). Każdy władca ma najwyżej jeden perk
## wrodzony (#308, ADR 0002) z osobnej puli, innej niż perki z technologii (RulerPerks). Perk z technologii gracz
## odblokowuje badaniem niezależnie od władcy.
## Władcy sezonowi (#816, ADR 0096, 0112): Wojewoda, Starosta, Komes i Wódz, bez imion i bez płci. Top 4 od Złotej
## dostaje ich w drafcie po sezonie, a gracz wybiera jednego na start kolejnego sezonu (serwer, RulerNet). Identyfikatory
## są takie same jak na serwerze. Liczby perków są tymczasowe (ADR 0096); działają w grze od #872.

## Identyfikator domyślnego władcy w profilu gracza.
const DEFAULT := "kasztelan"

const WOJEWODA := "wojewoda"
const STAROSTA := "starosta"
const KOMES := "komes"
const WODZ := "wodz"
## Władcy sezonowi w stałej kolejności draftu (jak `private.season_ruler_ids` na serwerze).
const SEASONAL: Array[String] = [WOJEWODA, STAROSTA, KOMES, WODZ]

## Nazwy władców w UI.
const NAMES := {
	DEFAULT: "Kasztelan",
	WOJEWODA: "Wojewoda",
	STAROSTA: "Starosta",
	KOMES: "Komes",
	WODZ: "Wódz",
}

## Perk wrodzony władcy (#308): plus i minus jedną linią albo pusty napis. Domyślny władca nie ma żadnego.
const INNATE := {
	DEFAULT: "",
	WOJEWODA: "Szkolenie -20% czasu, żywność armii +15%",
	STAROSTA: "Drewno i kamień +15%, morale obrony -10",
	KOMES: "Pułapki +20%, budowa gospodarcza +10% czasu",
	WODZ: "Morale ataku +10 na start, łup z PvP -10%",
}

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
	return NO_PERKS if innate.is_empty() else innate


static func is_seasonal(id: String) -> bool:
	return SEASONAL.has(id)


static func is_known(id: String) -> bool:
	return NAMES.has(id)


static func ruler_name(id: String) -> String:
	return str(NAMES.get(id, NAMES[DEFAULT]))


## Perk wrodzony władcy; pusty napis dla domyślnego i nieznanego.
static func innate_perk(id: String) -> String:
	return str(INNATE.get(id, ""))
