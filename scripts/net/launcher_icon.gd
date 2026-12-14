class_name LauncherIcon
extends RefCounted
## Ikona gry na ekranie telefonu w motywie sezonowym (ADR 0155). Zimowa ikona jest wtedy, gdy aktywny jest motyw
## zimy z włączoną częścią `icon` (GameTheme.winter_icon), inaczej zwykła. Przełącza ją wtyczka Androida DunholdIcon
## (singleton z AAR, addons/dunhold_icon), której nie ma na komputerze ani w testach: wtedy nic się nie dzieje.
## Gra woła `apply` tylko przy wyjściu do tła (main.gd), nie przy starcie, bo Android potrafi zamknąć aplikację przy
## zmianie komponentu. Decyzja idzie z flag w tej chwili (sesja mogła je odświeżyć z serwera), nie z
## GameTheme.current, który wybrano przy starcie. Ikona zmienia się więc po wyjściu z gry, także z powrotem po zimie.
## Pauza od okienka samej gry (reklama z nagrodą, formularz zgód reklam, logowanie Google, pytanie o powiadomienia)
## to nie wyjście: wyłączenie aliasu potrafi wtedy zamknąć aplikację i zgubić nagrodę albo wynik (`may_switch`).
## Linki zewnętrzne (sklep, Discord) zmianę dopuszczają: gracz wychodzi z gry, a zapis idzie przy każdej pauzie.

const SINGLETON := "DunholdIcon"
## Nazwy ikon we wtyczce (`set_icon`).
const NORMAL := "normal"
const WINTER := "winter"


## Czy przy tej pauzie wolno zmienić ikonę: żadne okienko gry nie zasłania jej teraz i nie czeka na wynik.
static func may_switch(ad_covers: bool, sign_in_pending: bool, permission_asking: bool) -> bool:
	return not (ad_covers or sign_in_pending or permission_asking)


## Ikona, jakiej chcą flagi w chwili `server_ms`.
static func wanted(flags: FeatureFlags, server_ms: int) -> String:
	return WINTER if GameTheme.from_flags(flags, server_ms).winter_icon() else NORMAL


## Ustawia ikonę z flag; wynik wtyczki (`changed`, `unchanged`, `unavailable`, `error`) albo pusty bez wtyczki.
static func apply(plugin: Object, flags: FeatureFlags, server_ms: int) -> String:
	if plugin == null:
		return ""
	return str(plugin.call("set_icon", wanted(flags, server_ms)))


## Wtyczka DunholdIcon albo null (komputer, testy, eksport bez AAR).
static func plugin() -> Object:
	return Engine.get_singleton(SINGLETON) if Engine.has_singleton(SINGLETON) else null
