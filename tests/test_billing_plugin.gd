extends TestCase
## Wtyczka płatności Google Play (#892, ADR 0116, pkt 12): pliki wydania są w repo i włączone w eksporcie,
## a bez Androida (komputer, testy) klient płatności nic nie robi i nie wywala gry.

const ADDON := "res://addons/GodotGooglePlayBilling/"


func test_release_files_and_license_are_in_repo() -> bool:
	for file: String in ["LICENSE", "plugin.cfg", "bin/debug/GodotGooglePlayBilling-debug.aar",
			"bin/release/GodotGooglePlayBilling-release.aar"]:
		assert_true(FileAccess.file_exists(ADDON + file), "jest %s" % file)
	var project := FileAccess.get_file_as_string("res://project.godot")
	assert_true(project.contains('"%splugin.cfg"' % ADDON), "wtyczka edytora włączona")
	return true


func test_client_without_android_does_nothing() -> bool:
	var client := BillingClient.new()
	client.start_connection()
	client.query_product_details(PackedStringArray(["brak_produktu"]), BillingClient.ProductType.INAPP)
	assert_true(not client.is_ready(), "bez wtyczki klient nie jest gotowy")
	assert_true(client.purchase("brak_produktu").is_empty(), "bez wtyczki zakup nie rusza")
	client.free()
	return true
