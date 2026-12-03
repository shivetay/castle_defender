extends TestCase
## Ikony sklepu (#673, ADR 0066): zestaw 12×12 w PixelIcons, ta sama lista kluczy co CHECK w migracji
## shop_icons, aktualny eksport dla panelu admina, odczyt ikon z katalogu i miejsce na karcie i wstędze.

const MIGRATION := "res://supabase/migrations/20261203170000_shop_icons.sql"
const EXPORT := "res://tools/shop_icons.json"


func test_icon_patterns() -> bool:
	assert_eq(PixelIcons.SHOP_ICONS.size(), PixelIcons.SHOP_ICON_KEYS.size(), "ikona na każdy klucz")
	assert_eq(PixelIcons.SHOP_ICONS.size(), 10, "zestaw 10 ikon")
	for i in PixelIcons.SHOP_ICONS.size():
		var rows: Array = PixelIcons.SHOP_ICONS[i]
		assert_eq(rows.size(), PixelIcons.HUD_MENU_SIZE, "%s: 12 wierszy" % PixelIcons.SHOP_ICON_KEYS[i])
		var outline := false
		for row: String in rows:
			assert_eq(row.length(), PixelIcons.HUD_MENU_SIZE, "%s: wiersz 12 px" % PixelIcons.SHOP_ICON_KEYS[i])
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "%s: znak %s w legendzie" % [PixelIcons.SHOP_ICON_KEYS[i], ch])
			outline = outline or row.contains("x")
		assert_true(outline, "%s: obrys SHADOW" % PixelIcons.SHOP_ICON_KEYS[i])
	for key: String in PixelIcons.SHOP_ICON_KEYS:
		assert_true(key == key.to_lower() and not key.contains(" "), "klucz %s małymi literami" % key)
	return true


## Lista kluczy w CHECK migracji (po znaczniku SHOP_ICON_KEYS) jest ta sama co w grze, dla grup i ofert.
func test_migration_keys_match() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	var body := sql.substr(sql.find("-- SHOP_ICON_KEYS"))
	for table: String in ["shop_groups_icon", "shop_offers_icon"]:
		var start := body.find("constraint %s check" % table)
		assert_true(start >= 0, "CHECK %s" % table)
		var inside := body.substr(body.find("icon in (", start) + 9)
		inside = inside.substr(0, inside.find(")"))
		var keys: Array[String] = []
		for part in inside.split(","):
			keys.append(part.strip_edges().trim_prefix("'").trim_suffix("'"))
		assert_eq(keys, PixelIcons.SHOP_ICON_KEYS, "%s: te same klucze co gra" % table)
	return true


## tools/shop_icons.json (kopia dla panelu admina) zgadza się z wzorami w grze.
func test_admin_export_up_to_date() -> bool:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXPORT))
	assert_true(saved is Dictionary, "eksport to JSON")
	# przez JSON w obie strony, bo liczby z pliku są float
	var now: Variant = JSON.parse_string(JSON.stringify(PixelIcons.shop_icons_export()))
	assert_eq(JSON.stringify(saved, "", true), JSON.stringify(now, "", true),
			"eksport aktualny: godot --headless --path . --script res://tools/export_shop_icons.gd")
	return true


func test_catalog_icons() -> bool:
	var rows := [
		{"group_id": 1, "group_name": "Skarby", "group_icon": "treasure_chest", "offer_id": 10, "slot": 1, "name": "Złoto",
			"resource": 3, "amount": 10, "kind": 0, "icon": "coins"},
		{"group_id": 1, "group_name": "Skarby", "group_icon": "treasure_chest", "offer_id": 11, "slot": 2, "name": "Drewno",
			"resource": 0, "amount": 100, "kind": 0, "icon": null},
		{"group_id": 2, "group_name": "Nowe", "group_icon": "dragon", "offer_id": 12, "slot": 1, "name": "Kamień",
			"resource": 1, "amount": 100, "kind": 0, "icon": 3},
	]
	var gs := ShopNet.parse_catalog(rows, 0)
	assert_eq(gs.size(), 2, "dwie grupy")
	assert_eq(gs[0].icon, PixelIcons.shop_icon_index("treasure_chest"), "ikona grupy")
	assert_eq(gs[0].offers[0].icon, PixelIcons.shop_icon_index("coins"), "ikona oferty")
	assert_eq(gs[0].offers[1].icon, -1, "bez ikony: domyślna")
	assert_eq(gs[1].icon, -1, "nieznany klucz grupy pominięty")
	assert_eq(gs[1].offers[0].icon, -1, "ikona nie tekstem pominięta")
	assert_eq(ShopNet.parse_catalog([{"group_id": 3, "offer_id": 13, "resource": 0, "amount": 5, "kind": 0}], 0)[0].icon,
			-1, "stary serwer bez kolumn ikon")
	return true


func test_icons_fit_card_and_ribbon() -> bool:
	var view := Vector2(320, 180)
	var card := ShopPanel.card_rect(view, 0, 2)
	var at := ShopPanel.shop_icon_pos(card)
	var icon := Rect2(at, Vector2(PixelIcons.HUD_MENU_SIZE, PixelIcons.HUD_MENU_SIZE))
	assert_eq(at, at.floor(), "ikona w całych pikselach")
	assert_true(card.grow(-PixelUi.PANEL_BORDER).encloses(icon), "ikona w ramce karty")
	assert_true(icon.end.y <= ShopPanel.button_rect(card).position.y, "ikona nad przyciskiem")
	var o := ShopNet.Offer.new()
	o.icon = 0
	assert_true(ShopPanel.CARD_PAD + ShopPanel.name_width(o) + 2 <= icon.position.x - card.position.x, "nazwa obok ikony")
	assert_true(PixelFont.text_width("Drewno") <= ShopPanel.name_width(o), "krótka nazwa mieści się obok ikony")
	var row := ShopPanel.row_rect(view, 1)
	var with_icon := PixelUi.ribbon_rect(row, "Wozy kupców", false, -1, 0)
	assert_eq(with_icon.size.x, PixelUi.ribbon_rect(row, "Wozy kupców").size.x + PixelUi.RIBBON_ICON_W, "miejsce na ikonę")
	assert_true(with_icon.position.y - 1 >= ShopPanel.row_rect(view, 0).end.y, "ikona wstęgi pod poprzednim rzędem")
	return true
