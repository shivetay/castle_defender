extends TestCase
## Obrazki kosmetyki dla panelu admina (#1068): tools/cosmetics.json z tools/export_cosmetics.gd.

const Export := preload("res://tools/export_cosmetics.gd")


func test_file_up_to_date() -> bool:
	assert_true(FileAccess.get_file_as_string(Export.OUT).replace("\r\n", "\n") == Export.to_text(),
			"eksport aktualny: godot --headless --path . --script res://tools/export_cosmetics.gd")
	return true


func test_every_item_has_picture() -> bool:
	var data := Export.data()
	var items := data["items"] as Dictionary
	assert_eq(items.size(), PortraitSets.TOTAL + PortraitOrnaments.COUNT + CastleFlags.TOTAL
			+ Rulers.CASTLE_RULERS.size() + 4, "obrazek na element, w tym 4 portrety Mieszka i Jana")
	assert_true((data["colors"] as Dictionary).size() <= Export.CHARS.length(), "każdy kolor ma swój znak")
	for key: String in items:
		var rows := items[key] as Array
		var drawn := false
		for row: String in rows:
			assert_eq(row.length(), (rows[0] as String).length(), "%s: równe wiersze" % key)
			drawn = drawn or row.count(".") < row.length()
		assert_true(drawn, "%s: niepusty obrazek" % key)
	return true
