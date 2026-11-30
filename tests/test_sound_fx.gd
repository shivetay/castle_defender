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


## Gwar zamku (#476): w zamku przy włączonym dźwięku cel 1, w bitwie, menu i po wyłączeniu 0.
func test_ambient_target() -> bool:
	var s := SoundFx.new()
	assert_eq(s.ambient_target(), 0.0, "przed wejściem do zamku cisza")
	s.in_castle = true
	assert_eq(s.ambient_target(), 1.0, "w zamku gwar")
	s.enabled = false
	assert_eq(s.ambient_target(), 0.0, "przełącznik Dźwięk wycisza też gwar")
	s.enabled = true
	s.in_castle = false
	assert_eq(s.ambient_target(), 0.0, "bitwa / menu: cisza")
	s.free()
	return true


## Wejście i wyciszenie są płynne: pełne przejście trwa AMBIENT_FADE_S, bez przeskoku.
func test_ambient_fade() -> bool:
	var half := SoundFx.AMBIENT_FADE_S / 2.0
	assert_true(is_equal_approx(SoundFx.step_gain(0.0, 1.0, half), 0.5), "pół czasu: pół głośności")
	assert_eq(SoundFx.step_gain(0.5, 1.0, SoundFx.AMBIENT_FADE_S), 1.0, "nie przekracza celu")
	assert_eq(SoundFx.step_gain(0.25, 0.0, SoundFx.AMBIENT_FADE_S), 0.0, "wycisza do zera")
	var g := 0.0
	for i in 60:
		g = SoundFx.step_gain(g, 1.0, 1.0 / 60.0)
	assert_eq(g, 1.0, "po sekundzie przy 60 FPS pełna głośność")
	return true


## Pętla gwaru: zapętlona do przodu, kilka sekund i nie za długa (miejsce w APK), bez szwu.
func test_ambient_loop() -> bool:
	var a := load(SoundFx.AMBIENT_PATH) as AudioStreamWAV
	assert_true(a != null, "próbka gwaru WAV")
	assert_eq(a.loop_mode, AudioStreamWAV.LOOP_FORWARD, "pętla do przodu")
	assert_true(a.get_length() >= 4.0 and a.get_length() <= 12.0, "długość pętli: %f" % a.get_length())
	var raw := FileAccess.get_file_as_bytes(SoundFx.AMBIENT_PATH)
	assert_true(raw.size() < 512 * 1024, "plik źródłowy poniżej 512 KB: %d" % raw.size())
	# szew: ostatnia próbka PCM16 (koniec pliku) blisko pierwszej (zaraz po 44-bajtowym nagłówku)
	var first := raw.decode_s16(44)
	var last := raw.decode_s16(raw.size() - 2)
	assert_true(absi(first - last) < 2000, "bez skoku na złączeniu pętli: %d" % absi(first - last))
	return true
