extends TestCase
## Dźwięki interfejsu (#475, ADR 0031): klik i powiadomienie z przełącznikiem w Ustawieniach,
## ograniczenie serii powiadomień, zapis przełącznika w profilu i próbki w assets/sfx/.

const PROFILE_PATH := "user://test_sound_profile.json"


func test_click_respects_switch() -> bool:
	var s := SoundFx.new()
	assert_true(s.play_click() and s.play_click(), "szybkie kliki grają wszystkie")
	assert_eq(s.clicks, 2, "dwa kliki")
	s.enabled = false
	assert_true(not s.play_click(), "wyłączony dźwięk: cisza")
	assert_eq(s.clicks, 2, "bez nowego kliku")
	s.free()
	return true


func test_notify_gap() -> bool:
	var s := SoundFx.new()
	assert_true(s.play_notify(0), "pierwsze powiadomienie od startu gry")
	assert_true(not s.play_notify(SoundFx.NOTIFY_GAP_MS - 1), "seria w krótkim odstępie daje jeden dźwięk")
	assert_true(s.play_notify(SoundFx.NOTIFY_GAP_MS), "po przerwie znowu")
	s.enabled = false
	assert_true(not s.play_notify(10 * SoundFx.NOTIFY_GAP_MS), "wyłączony dźwięk: cisza")
	assert_eq(s.notifies, 2, "dwa powiadomienia")
	s.free()
	return true


## Bez węzła w drzewie (testy, serwer) statyczne wywołania nic nie robią i nie sypią błędami.
func test_static_calls_without_node() -> bool:
	assert_true(SoundFx.current == null, "w testach nie ma węzła dźwięku")
	SoundFx.click()
	SoundFx.notify()
	return true


func test_profile_switch() -> bool:
	PlayerProfile.delete(PROFILE_PATH)
	assert_true(PlayerProfile.read_sound(PROFILE_PATH), "bez profilu dźwięk włączony")
	assert_eq(PlayerProfile.write_sound(PROFILE_PATH, false), OK, "zapis")
	assert_true(not PlayerProfile.read_sound(PROFILE_PATH), "wyłączony po ponownym odczycie (restart gry)")
	PlayerProfile.write_sound(PROFILE_PATH, true)
	assert_true(PlayerProfile.read_sound(PROFILE_PATH), "znowu włączony")
	PlayerProfile.delete(PROFILE_PATH)
	return true


func test_settings_button_toggles() -> bool:
	var m := SettingsPanel.new()
	var got: Array[bool] = []
	m.sound_changed.connect(func(on: bool) -> void: got.append(on))
	assert_eq(m.label(SettingsPanel.Target.SOUND), SettingsPanel.SOUND_ON, "domyślnie wł.")
	m.activate(SettingsPanel.Target.SOUND)
	assert_eq(m.label(SettingsPanel.Target.SOUND), SettingsPanel.SOUND_OFF, "po dotknięciu wył.")
	m.activate(SettingsPanel.Target.SOUND)
	assert_eq(got, [false, true] as Array[bool], "sygnał z nowym stanem")
	m.free()
	return true


## Próbki są krótkie (klik < 0,1 s, powiadomienie < 0,5 s), żeby nie zalegały pod szybkim stukaniem.
func test_samples_short() -> bool:
	var c := load(SoundFx.CLICK_PATH) as AudioStreamWAV
	var n := load(SoundFx.NOTIFY_PATH) as AudioStreamWAV
	assert_true(c != null and n != null, "próbki WAV")
	assert_true(c.get_length() > 0.0 and c.get_length() < 0.1, "klik krótki: %f" % c.get_length())
	assert_true(n.get_length() > 0.0 and n.get_length() < 0.5, "powiadomienie krótkie: %f" % n.get_length())
	return true
