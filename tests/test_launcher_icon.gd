extends TestCase
## Zimowa ikona gry na telefonie (ADR 0155): wybór ikony z flag w chwili wyjścia do tła, brak zmiany przy pauzie
## od okienka gry (reklama, zgody, Google, powiadomienia), wywołanie wtyczki DunholdIcon i zgodność nazw aliasów między wtyczką, manifestem, skryptem CI i wydaniem. Nazwy aliasów są
## na stałe: telefon z zimową ikoną ma wyłączony alias Godota, więc APK bez aliasu zimy zostawiłby go bez ikony.

## 2026-12-11T12:00:00Z
const NOON := 1_796_990_400_000
const NORMAL_ALIAS := "com.godot.game.GodotAppLauncher"
const WINTER_ALIAS := "com.shivetay.dunhold.icon.WinterLauncher"
const PLUGIN_DIR := "res://tools/android/icon_plugin/src/main/"
const KOTLIN := PLUGIN_DIR + "java/com/shivetay/dunhold/icon/DunholdIcon.kt"
const ART := PLUGIN_DIR + "res/drawable/dunhold_icon_winter_art.xml"


## Wtyczka na niby: zapisuje, o jaką ikonę prosi gra.
class FakePlugin:
	extends RefCounted
	var asked: Array[String] = []

	func set_icon(icon_name: String) -> String:
		asked.append(icon_name)
		return "changed"

	## Atrapa dla GoogleSignIn i PushNotifications: wywołania wtyczek bez skutku.
	func sign_in(_client_id: String, _nonce: String) -> void:
		pass

	func is_configured() -> bool:
		return true

	func request_permission() -> void:
		pass


func _row(key: String, enabled: bool, ends: Variant = null, meta: Variant = {}) -> Dictionary:
	return {"key": key, "kind": "event", "enabled": enabled, "starts_at": null, "ends_at": ends, "metadata": meta}


func _flags(rows: Array) -> FeatureFlags:
	var f := FeatureFlags.new()
	f.apply(rows, NOON, 0)
	return f


func test_wanted_follows_winter_theme_and_icon_part() -> bool:
	assert_eq(LauncherIcon.wanted(FeatureFlags.new(), NOON), LauncherIcon.NORMAL, "bez flag: zwykła ikona")
	var winter := _flags([_row("event.theme.winter", true)])
	assert_eq(LauncherIcon.wanted(winter, NOON), LauncherIcon.WINTER, "zima: zimowa ikona")
	var no_icon := _flags([_row("event.theme.winter", true, null, {"icon": false})])
	assert_eq(LauncherIcon.wanted(no_icon, NOON), LauncherIcon.NORMAL, "zima bez części icon: zwykła")
	var off := _flags([_row("event.theme.winter", false)])
	assert_eq(LauncherIcon.wanted(off, NOON), LauncherIcon.NORMAL, "wyłączona flaga: zwykła")
	var only_icon := {"title": false, "terrain": false, "buildings": false, "snowfall": false, "festive": false}
	assert_eq(LauncherIcon.wanted(_flags([_row("event.theme.winter", true, null, only_icon)]), NOON),
			LauncherIcon.WINTER, "sama ikona bez reszty motywu")
	return true


## Ikona wraca do zwykłej po końcu okna zimy, liczonym czasem w chwili wyjścia do tła.
func test_wanted_uses_time_of_leaving() -> bool:
	var flags := _flags([_row("event.theme.winter", true, "2026-12-11T13:00:00Z")])
	assert_eq(LauncherIcon.wanted(flags, NOON), LauncherIcon.WINTER, "w oknie: zima")
	assert_eq(LauncherIcon.wanted(flags, NOON + 2 * 3600 * 1000), LauncherIcon.NORMAL, "po oknie: zwykła")
	return true


## Decyzja idzie z flag w tej chwili: odświeżenie z serwera w trakcie sesji zmienia ikonę bez restartu gry.
func test_wanted_sees_flags_refreshed_in_session() -> bool:
	GameTheme.current = GameTheme.new()
	var flags := _flags([])
	assert_eq(LauncherIcon.wanted(flags, NOON), LauncherIcon.NORMAL, "na starcie zwykła")
	flags.apply([_row("event.theme.winter", true)], NOON, 0)
	assert_eq(LauncherIcon.wanted(flags, NOON), LauncherIcon.WINTER, "po odświeżeniu zima, choć motyw sesji zwykły")
	assert_true(GameTheme.current.is_normal(), "motyw sesji się nie zmienia")
	return true


## Pauza od okienka samej gry to nie wyjście z gry: ikona się wtedy nie zmienia.
func test_may_switch_only_when_nothing_covers_game() -> bool:
	assert_true(LauncherIcon.may_switch(false, false, false), "gracz wyszedł z gry")
	assert_true(not LauncherIcon.may_switch(true, false, false), "reklama albo formularz zgód")
	assert_true(not LauncherIcon.may_switch(false, true, false), "logowanie Google")
	assert_true(not LauncherIcon.may_switch(false, false, true), "pytanie o powiadomienia")
	assert_true(not LauncherIcon.may_switch(true, true, true), "wszystko naraz")
	return true


## Logowanie Google czeka od prośby do wyniku z wtyczki, sukcesu albo błędu.
func test_google_sign_in_pending() -> bool:
	var google := GoogleSignIn.new()
	assert_true(not google.pending(), "na start nic")
	google.sign_in("x")
	assert_true(not google.pending(), "bez wtyczki od razu błąd, bez czekania")
	google._plugin = FakePlugin.new()
	google.client_id = "web"
	google.sign_in("x")
	assert_true(google.pending(), "systemowy wybór konta")
	google._on_succeeded("token")
	assert_true(not google.pending(), "po tokenie")
	google.sign_in("x")
	google._on_failed("canceled")
	assert_true(not google.pending(), "po błędzie")
	google.free()
	return true


## Pytanie o zgodę na powiadomienia trwa do odpowiedzi z wtyczki.
func test_push_permission_asking() -> bool:
	var push := PushNotifications.new()
	assert_true(not push.asking(), "na start nic")
	push._plugin = FakePlugin.new()
	push.request_permission()
	assert_true(push.asking(), "systemowe pytanie")
	push._on_permission_result(true)
	assert_true(not push.asking(), "po odpowiedzi")
	push.free()
	return true


func test_apply_calls_plugin() -> bool:
	assert_eq(LauncherIcon.apply(null, FeatureFlags.new(), NOON), "", "bez wtyczki nic")
	var plugin := FakePlugin.new()
	assert_eq(LauncherIcon.apply(plugin, _flags([_row("event.theme.winter", true)]), NOON), "changed", "wynik wtyczki")
	assert_eq(LauncherIcon.apply(plugin, FeatureFlags.new(), NOON), "changed", "drugi raz")
	assert_eq(plugin.asked, [LauncherIcon.WINTER, LauncherIcon.NORMAL] as Array[String], "zima, potem zwykła")
	assert_true(LauncherIcon.plugin() == null, "w testach nie ma wtyczki Androida")
	return true


## Nazwy aliasów i ikon w kodzie Kotlina są takie same jak w grze i w manifeście.
func test_plugin_names_match() -> bool:
	var kt := FileAccess.get_file_as_string(KOTLIN)
	assert_true(kt.contains('NORMAL_ALIAS = "%s"' % NORMAL_ALIAS), "alias Godota w Kotlinie")
	assert_true(kt.contains('WINTER_ALIAS = "%s"' % WINTER_ALIAS), "alias zimy w Kotlinie")
	assert_true(kt.contains('NORMAL = "%s"' % LauncherIcon.NORMAL), "nazwa zwykłej ikony")
	assert_true(kt.contains('WINTER = "%s"' % LauncherIcon.WINTER), "nazwa zimowej ikony")
	assert_true(kt.contains('getPluginName(): String = "%s"' % LauncherIcon.SINGLETON), "nazwa singletonu")
	assert_true(kt.contains("DONT_KILL_APP"), "zmiana bez zamykania aplikacji")
	assert_true(kt.find("winter to PackageManager.COMPONENT_ENABLED_STATE_ENABLED")
			< kt.find("normal to PackageManager.COMPONENT_ENABLED_STATE_DISABLED"), "najpierw włącza zimę")
	assert_true(kt.find("normal to PackageManager.COMPONENT_ENABLED_STATE_DEFAULT")
			< kt.find("winter to PackageManager.COMPONENT_ENABLED_STATE_DEFAULT"), "najpierw włącza zwykłą")
	return true


## Alias zimy: wyłączony na start, wskazuje aktywność gry, ma zimową ikonę, bez nowych uprawnień.
func test_manifest_declares_winter_alias() -> bool:
	var xml := FileAccess.get_file_as_string(PLUGIN_DIR + "AndroidManifest.xml")
	var start := xml.find("<activity-alias")
	assert_true(start >= 0, "alias jest")
	var tag := xml.substr(start, xml.find(">", start) - start)
	assert_true(tag.contains('android:name="%s"' % WINTER_ALIAS), "nazwa aliasu")
	assert_true(tag.contains('android:targetActivity="com.godot.game.GodotApp"'), "cel: aktywność gry")
	assert_true(tag.contains('android:enabled="false"'), "domyślnie wyłączony")
	assert_true(tag.contains('android:exported="true"'), "launcher go widzi")
	assert_true(tag.contains('android:icon="@drawable/dunhold_icon_winter"'), "zimowa ikona")
	assert_true(xml.contains("android.intent.category.LAUNCHER"), "ikona na ekranie telefonu")
	assert_true(xml.contains('android:value="com.shivetay.dunhold.icon.DunholdIcon"'), "rejestracja wtyczki")
	assert_true(not xml.contains("uses-permission"), "bez uprawnień")
	return true


## Zimowa ikona to wektor 32x32 z prostokątów (bez PNG): tło na całą siatkę i ścieżki w jej granicach.
func test_winter_art_is_vector_grid() -> bool:
	var xml := FileAccess.get_file_as_string(ART)
	assert_true(xml.contains('android:viewportWidth="32"') and xml.contains('android:viewportHeight="32"'), "siatka 32")
	assert_true(xml.contains('android:pathData="M0 0h32v32h-32z"'), "tło na całą siatkę")
	var rect := RegEx.create_from_string("M(\\d+) (\\d+)h(\\d+)v(\\d+)h-(\\d+)z")
	var count := 0
	for m: RegExMatch in rect.search_all(xml):
		var x := int(m.get_string(1))
		var y := int(m.get_string(2))
		var w := int(m.get_string(3))
		assert_true(x + w <= 32 and y + int(m.get_string(4)) <= 32 and int(m.get_string(5)) == w, "prostokąt w siatce")
		count += 1
	assert_true(count > 100, "rysunek z wielu pikseli")
	assert_true(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(PLUGIN_DIR + "res/mipmap")),
			"bez mipmap PNG")
	return true


## Każde wydanie ma AAR ikony i sprawdza scalony manifest; skrypt sprawdzający zna nazwę aliasu.
func test_release_requires_icon_plugin() -> bool:
	var release := FileAccess.get_file_as_string("res://.github/workflows/release.yml")
	assert_eq(release.count("bash .github/scripts/build_icon_plugin.sh"), 2, "AAR w APK i AAB")
	assert_eq(release.count("bash .github/scripts/check_launcher_icons.sh"), 2, "sprawdzenie w APK i AAB")
	var check := FileAccess.get_file_as_string("res://.github/scripts/check_launcher_icons.sh")
	assert_true(check.contains("WINTER='%s'" % WINTER_ALIAS), "skrypt zna alias zimy")
	var plugins := FileAccess.get_file_as_string("res://.github/workflows/push-plugin.yml")
	assert_true(plugins.contains("bash .github/scripts/build_icon_plugin.sh"), "AAR budowany przy zmianach wtyczek")
	var project := FileAccess.get_file_as_string("res://project.godot")
	assert_true(project.contains('"res://addons/dunhold_icon/plugin.cfg"'), "wtyczka edytora włączona")
	return true
