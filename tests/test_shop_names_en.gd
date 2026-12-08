extends TestCase
## Nazwy Targu po angielsku (#451, ADR 0118): katalogi `shop_catalog` i `ad_catalog` podają `name_en`
## i `group_name_en`, a gra pokazuje nazwę w języku gracza: EN, potem PL, potem nazwę domyślną z danych gry.

const R := EconomyConfig.Res


func _shop_row(extra: Dictionary) -> Dictionary:
	var r := {"group_id": 3, "group_name": "Skarby", "sort_order": 1, "offer_id": 11, "slot": 1, "name": "Złoto",
			"resource": R.GOLD, "amount": 10, "cooldown_minutes": 60, "next_available_at": null,
			"server_now": "2026-12-08T10:00:00+00:00", "kind": ShopNet.Kind.RESOURCE, "bundle": null,
			"build_minutes": null, "group_icon": null, "icon": null, "general": null, "price_gold": null}
	r.merge(extra, true)
	return r


func _ad_row(extra: Dictionary) -> Dictionary:
	var r := {"group_id": 7, "group_name": "Reklamy", "sort_order": 100, "group_icon": null, "offer_id": 21,
			"slot": 1, "name": "Zbiory", "icon": null, "kind": ShopNet.Kind.BOOST, "resource": R.FOOD, "amount": null,
			"bundle": null, "build_minutes": null, "build_percent": null, "boost_minutes": 60, "daily_limit": 6,
			"used_today": 0, "total_today": 0, "total_limit": 15, "day_ends_at": "2026-12-08T23:00:00+00:00",
			"server_now": "2026-12-08T20:00:00+00:00"}
	r.merge(extra, true)
	return r


func _shop(extra: Dictionary) -> ShopNet.Group:
	return ShopNet.parse_catalog([_shop_row(extra)], 0)[0]


func _ad(extra: Dictionary) -> ShopNet.Group:
	return AdNet.parse_catalog([_ad_row(extra)], 0).groups[0]


## Po polsku nazwa EN z katalogu nic nie zmienia.
func test_polish_ignores_english() -> bool:
	var g := _shop({"group_name_en": "Treasures", "name_en": "Gold"})
	assert_eq(g.name, "Skarby", "grupa PL")
	assert_eq(g.offers[0].name, "Złoto", "oferta PL")
	Lang.locale = "pl"
	return true


## Po angielsku grupa i oferta biorą nazwę EN, a bez niej (null, pusty tekst, stary serwer bez kolumny) polską.
func test_english_name_with_fallback() -> bool:
	Lang.locale = "en"
	var g := _shop({"group_name_en": "Treasures", "name_en": "Gold"})
	assert_eq(g.name, "Treasures", "grupa EN")
	assert_eq(g.offers[0].name, "Gold", "oferta EN")
	assert_eq(_shop({"group_name_en": null, "name_en": null}).offers[0].name, "Złoto", "null: PL")
	assert_eq(_shop({"name_en": "   "}).offers[0].name, "Złoto", "same spacje: PL")
	assert_eq(_shop({}).name, "Skarby", "katalog bez kolumny: PL")
	Lang.locale = "pl"
	return true


## Gdy nie ma ani EN, ani PL, karta ma nazwę domyślną z danych gry (przetłumaczoną), a grupa napis zapasowy.
func test_english_default_name() -> bool:
	Lang.load_translations()
	Lang.locale = "en"
	var g := _shop({"group_name": "", "name": "", "name_en": null})
	assert_eq(g.offers[0].name, Lang.t(EconomyConfig.NAMES[R.GOLD]), "nazwa surowca po angielsku")
	assert_eq(g.name, Lang.t("Oferty"), "grupa bez nazw")
	Lang.locale = "pl"
	return true


## Nazwa EN przechodzi przez to samo czyszczenie co polska (znaki fontu, limit długości).
func test_english_name_is_cleaned() -> bool:
	Lang.locale = "en"
	var long := "Very long english offer name"
	var o := _shop({"name_en": long + "☠"}).offers[0]
	assert_eq(o.name, ShopNet.safe_text(long), "jak safe_text")
	assert_true(o.name.length() <= ShopNet.NAME_MAX, "w limicie")
	Lang.locale = "pl"
	return true


## Oferty za reklamę: ta sama reguła w katalogu reklam.
func test_ad_catalog_english() -> bool:
	Lang.locale = "en"
	var g := _ad({"group_name_en": "Ads", "name_en": "Harvest"})
	assert_eq(g.name, "Ads", "grupa reklam EN")
	assert_eq(g.offers[0].name, "Harvest", "oferta reklamy EN")
	assert_eq(_ad({"name_en": null}).offers[0].name, "Zbiory", "bez EN: PL")
	Lang.locale = "pl"
	assert_eq(_ad({"name_en": "Harvest"}).offers[0].name, "Zbiory", "po polsku PL")
	Lang.locale = "pl"
	return true
