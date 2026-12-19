class_name TutorialHints
extends RefCounted
## Mini-samouczek UI (#251): przy pierwszych celach TutorialGoals (Postaw Koszary, Wyszkol 90 żołnierzy)
## podświetla element, w który trzeba teraz dotknąć: Buduj → zakładka Wojsko → kafelek Koszar →
## Postaw → mapa → Buduj w podglądzie (#509) → Gotowe, potem Wojsko → Chłop → Szkol. Krok wynika wyłącznie z bieżącego celu i stanu
## interfejsu (Ui), więc nie trzeba go zapisywać, a po spełnieniu celu wskazanie samo przechodzi dalej.
## Cel pierwszej Wyprawy (#57, ADR 0142) prowadzi przez Stróżę na mapie → Wyprawa na karcie → karta 1. zamku-bota
## (albo Kampania i jego kafelek) → Planuj → Dalej w Składzie wyprawy → Atakuj w planie ataku.
## Dalsze cele mają tylko tekst na pasku celu (#185). Nic niczego nie blokuje: to tylko podpowiedź.
##
## Gracz może wyłączyć samouczek (okno TutorialPrompt po onboardingu albo Ustawienia). Wybór i to, że
## samouczek został ukończony, trzyma profil gracza (PlayerProfile.read_tutorial), więc Zacznij od nowa
## nie pokazuje samouczka komuś, kto już raz przeszedł 5 fal.

## Krok wskazania: który element podświetlić.
enum Step {
	NONE,
	HUD_BUILD,
	BUILD_TAB,
	BUILD_TILE,
	BUILD_PLACE,
	MAP,
	HUD_DONE,
	HUD_ARMY,
	CARD_CLOSE,
	RECRUIT_TILE,
	RECRUIT_TRAIN,
	RECRUIT_CLOSE,
	WAIT_BUILD,
	WAIT_TRAIN,
	## Buduj w podglądzie budowy (#509): po dotknięciu mapy zlecenie idzie dopiero z tego przycisku.
	HUD_CONFIRM,
	## Pierwsza Wyprawa (#57): Stróża na mapie, Wyprawa na jej karcie, wybór celu, Skład wyprawy i Atakuj.
	MAP_WATCH,
	CARD_EXPEDITION,
	TARGET_CARD,
	TARGET_PLAN,
	TARGET_BOTS,
	LIST_TAB,
	LIST_TILE,
	LIST_PLAN,
	ARMY_TAB,
	ARMY_ROW,
	ARMY_NEXT,
	PLAN_ATTACK,
}
## Gdzie leży podświetlany element.
enum Where { NONE, HUD, BUILD_PANEL, RECRUIT_PANEL, MAP, TARGET_PICKER, BOT_PICKER, ARMY_PICKER, ATTACK_PANEL }
## Stan samouczka w profilu: jeszcze nie zapytano, włączony, wyłączony przez gracza, ukończony.
enum State { ASK, ON, OFF, DONE }

const BARRACKS := BuildingTypes.Kind.BARRACKS
const PEASANT := UnitTypes.Unit.PEASANT
## Cele z GOALS, które mają wskazania (indeksy): Postaw Koszary, Wyszkol 90 żołnierzy.
const GOAL_BARRACKS := 0
const GOAL_ARMY := 1
## Zamek-bot pierwszej Wyprawy: pierwszy z kampanii.
const FIRST_BOT := 0
## Zakładka Wojsko w panelu budowy.
const ARMY_CATEGORY := 3
## Puls ramki: pół okresu w ms.
const PULSE_MS := 400

## Podpowiedzi zamiast tekstu celu w krokach, w których nie ma przycisku do podświetlenia.
const MAP_TIP := "Dotknij wolnego pola na mapie"
const WAIT_BUILD_TIP := "Kwatery się budują, poczekaj"
const WAIT_TRAIN_TIP := "Żołnierze się szkolą, poczekaj"
const WATCH_TIP := "Dotknij Stróży na mapie"


## Stan interfejsu potrzebny do wyboru kroku (ustawia go main.gd co klatkę, a testy ręcznie).
class Ui:
	extends RefCounted
	## Otwarty ekran na całą mapę: panel budowy, ekran Wojsko albo inny (wtedy bez wskazań).
	var build_open := false
	var recruit_open := false
	var other_open := false
	var build_category := 0
	var build_selected := 0
	## Tryb stawiania na mapie i wybrany budynek.
	var building := false
	var selected_kind := 0
	## Otwarty podgląd budowy z Buduj (#509).
	var preview_open := false
	## Otwarta karta budynku (od #770 bez Szkol: wskazanie prowadzi przez Zamknij do Wojska).
	var card_open := false
	## Ekran Wojsko: jednostki w bieżącym trybie i wybrana.
	var recruit_units: Array[int] = []
	var recruit_selected := -1
	## Czy w zamku stoi (albo czeka w kolejce) Koszary.
	var barracks_placed := false
	## Ludzie w armii i w szkoleniu (#862, Recruitment.army_men i training_men).
	var army := 0
	var training := 0
	## Pierwsza Wyprawa (#57): otwarta karta Stróży, ekran celów (zamek-bot na każdej karcie albo -1 dla gracza)
	## i wybrana karta, lista Kampanii (wybrany zamek i zakładka epoki), Skład wyprawy i plan ataku.
	var watch_card_open := false
	var targets_open := false
	var target_bots: Array[int] = []
	var target_selected := 0
	var bots_open := false
	var bots_selected := 0
	var bots_tab := 0
	var army_open := false
	## Skład wyprawy: zakładka (0 = 1. fala) i czy Dalej jest aktywne (1. fala nie jest pusta).
	var army_tab := 0
	var army_ready := true
	var plan_open := false

	func expedition_open() -> bool:
		return targets_open or bots_open or army_open or plan_open


## Czy samouczek (cele i wskazania) jest widoczny: włączony albo jeszcze nie zapytany, przed końcem fal.
static func active(state: int, cleared: int) -> bool:
	return (state == State.ON or state == State.ASK) and cleared < PveWaves.COUNT


## Napis przełącznika w Ustawieniach: „wł.” tylko wtedy, gdy samouczek naprawdę prowadzi (włączony albo
## przed pytaniem). Ukończony (DONE) pokazuje „wył.”; włączenie go z Ustawień to świadoma decyzja gracza
## i zapisuje ON, więc po Zacznij od nowa samouczek znowu prowadzi (review #289).
static func settings_on(state: int) -> bool:
	return state == State.ON or state == State.ASK


## Czy po wczytaniu gry zapytać gracza o samouczek (okno TutorialPrompt).
static func should_ask(state: int, cleared: int) -> bool:
	return state == State.ASK and cleared < PveWaves.COUNT


## Krok wskazania dla celu `goal` (indeks w TutorialGoals.GOALS albo -1) i stanu interfejsu.
static func step(goal: int, ui: Ui) -> int:
	if ui.other_open:
		return Step.NONE
	if goal == TutorialGoals.GOAL_FIRST_BOT:
		return _first_bot_step(ui)
	if ui.expedition_open():
		return Step.NONE
	match goal:
		GOAL_BARRACKS:
			return _barracks_step(ui)
		GOAL_ARMY:
			return _army_step(ui)
	return Step.NONE


## Droga do ataku na 1. zamek-bota (#57), od ekranu najbliższego startowi bitwy.
static func _first_bot_step(ui: Ui) -> int:
	if ui.plan_open:
		return Step.PLAN_ATTACK
	if ui.army_open:
		if ui.army_ready:
			return Step.ARMY_NEXT
		return Step.ARMY_ROW if ui.army_tab == 0 else Step.ARMY_TAB  # pusta 1. fala: najpierw oddział do niej
	if ui.bots_open:
		if ui.bots_tab != BotRoster.age_of(FIRST_BOT):
			return Step.LIST_TAB
		return Step.LIST_PLAN if ui.bots_selected == FIRST_BOT else Step.LIST_TILE
	if ui.targets_open:
		var card := ui.target_bots.find(FIRST_BOT)
		if card < 0:
			return Step.TARGET_BOTS  # bez karty zamku-bota (sami gracze): przez Kampanię
		return Step.TARGET_PLAN if ui.target_selected == card else Step.TARGET_CARD
	if ui.build_open or ui.recruit_open:
		return Step.NONE
	if ui.building:
		return Step.HUD_DONE
	if ui.card_open:
		return Step.CARD_EXPEDITION if ui.watch_card_open else Step.CARD_CLOSE
	return Step.MAP_WATCH


static func _barracks_step(ui: Ui) -> int:
	if ui.recruit_open:
		return Step.NONE
	if ui.barracks_placed:
		return Step.HUD_DONE if ui.building else Step.WAIT_BUILD
	if ui.building:
		# inny budynek w trybie stawiania: Gotowe kończy tryb i wraca do ścieżki przez Buduj
		if ui.selected_kind != BARRACKS:
			return Step.HUD_DONE
		return Step.HUD_CONFIRM if ui.preview_open else Step.MAP
	if ui.build_open:
		if ui.build_category != ARMY_CATEGORY:
			return Step.BUILD_TAB
		return Step.BUILD_PLACE if ui.build_selected == BARRACKS else Step.BUILD_TILE
	if ui.card_open:
		return Step.CARD_CLOSE
	return Step.HUD_BUILD


static func _army_step(ui: Ui) -> int:
	var need := missing(ui)
	if ui.recruit_open:
		if need <= 0:
			return Step.NONE
		if not ui.recruit_units.has(PEASANT):
			# Wojsko bez Chłopa (inny tryb ekranu): Zamknij i dalej przez Wojsko w HUD
			return Step.RECRUIT_CLOSE
		return Step.RECRUIT_TRAIN if ui.recruit_selected == PEASANT else Step.RECRUIT_TILE
	if ui.build_open:
		return Step.NONE
	if ui.building:
		return Step.HUD_DONE
	if need <= 0:
		return Step.WAIT_TRAIN
	if ui.card_open:
		return Step.CARD_CLOSE
	return Step.HUD_ARMY


## Ilu żołnierzy (ludzi) brakuje do celu „Wyszkol 90” po doliczeniu tych w szkoleniu.
static func missing(ui: Ui) -> int:
	var need := int((TutorialGoals.GOALS[GOAL_ARMY] as Array)[3])
	return maxi(0, need - ui.army - ui.training)


## Gdzie leży element kroku.
static func where(s: int) -> int:
	match s:
		Step.HUD_BUILD, Step.HUD_DONE, Step.HUD_ARMY, Step.CARD_CLOSE, Step.HUD_CONFIRM:
			return Where.HUD
		Step.BUILD_TAB, Step.BUILD_TILE, Step.BUILD_PLACE:
			return Where.BUILD_PANEL
		Step.RECRUIT_TILE, Step.RECRUIT_TRAIN, Step.RECRUIT_CLOSE:
			return Where.RECRUIT_PANEL
		Step.CARD_EXPEDITION:
			return Where.HUD
		Step.MAP_WATCH:
			return Where.MAP
		Step.TARGET_CARD, Step.TARGET_PLAN, Step.TARGET_BOTS:
			return Where.TARGET_PICKER
		Step.LIST_TAB, Step.LIST_TILE, Step.LIST_PLAN:
			return Where.BOT_PICKER
		Step.ARMY_TAB, Step.ARMY_ROW, Step.ARMY_NEXT:
			return Where.ARMY_PICKER
		Step.PLAN_ATTACK:
			return Where.ATTACK_PANEL
	return Where.NONE


## Cel dotyku do podświetlenia w HUD (Hud.Target, przyciski karty jako CARD + CardButton) albo NONE.
static func hud_target(s: int) -> int:
	match s:
		Step.HUD_BUILD:
			return Hud.Target.BUILD
		Step.HUD_DONE:
			return Hud.Target.DONE
		Step.HUD_CONFIRM:
			return Hud.Target.CONFIRM
		Step.HUD_ARMY:
			return Hud.Target.ARMY
		Step.CARD_CLOSE:
			return Hud.Target.CARD + Hud.CardButton.CLOSE
		Step.CARD_EXPEDITION:
			return Hud.Target.CARD + Hud.CardButton.ATTACK
	return Hud.Target.NONE


## Cel w panelu budowy (BuildPanel.Target, zakładka TAB + i, kafelek TILE + i) albo NONE.
static func build_target(s: int) -> int:
	match s:
		Step.BUILD_TAB:
			return BuildPanel.Target.TAB + ARMY_CATEGORY
		Step.BUILD_TILE:
			return BuildPanel.Target.TILE + BuildingTypes.in_category(ARMY_CATEGORY).find(BARRACKS)
		Step.BUILD_PLACE:
			return BuildPanel.Target.PLACE
	return BuildPanel.Target.NONE


## Cel na ekranie Wojsko (RecruitPanel.Target, kafelek TILE + i) albo NONE.
static func recruit_target(s: int, ui: Ui) -> int:
	match s:
		Step.RECRUIT_TILE:
			return RecruitPanel.Target.TILE + ui.recruit_units.find(PEASANT)
		Step.RECRUIT_TRAIN:
			return RecruitPanel.Target.TRAIN
		Step.RECRUIT_CLOSE:
			return RecruitPanel.Target.CLOSE
	return RecruitPanel.Target.NONE


## Cel na ekranie celów Wyprawy (TargetPicker.Target: karta CARD + i, Planuj, Kampania) albo NONE.
static func target_picker_target(s: int, ui: Ui) -> int:
	match s:
		Step.TARGET_CARD:
			return TargetPicker.Target.CARD + ui.target_bots.find(FIRST_BOT)
		Step.TARGET_PLAN:
			return TargetPicker.Target.PLAN
		Step.TARGET_BOTS:
			return TargetPicker.Target.BOTS
	return TargetPicker.Target.NONE


## Cel na liście Kampanii (BotPicker.Target: zakładka TAB + epoka, kafelek TILE + i, Planuj) albo NONE.
static func bot_picker_target(s: int) -> int:
	match s:
		Step.LIST_TAB:
			return BotPicker.Target.TAB + BotRoster.age_of(FIRST_BOT)
		Step.LIST_TILE:
			return BotPicker.Target.TILE + FIRST_BOT - BotRoster.first_of_age(BotRoster.age_of(FIRST_BOT))
		Step.LIST_PLAN:
			return BotPicker.Target.PLAN
	return BotPicker.Target.NONE


## Cel w Składzie wyprawy (ArmyPicker.Target: zakładka 1. fali, pierwszy kafelek, Dalej) albo NONE.
static func army_picker_target(s: int) -> int:
	match s:
		Step.ARMY_TAB:
			return ArmyPicker.Target.TAB
		Step.ARMY_ROW:
			return ArmyPicker.Target.ROW
		Step.ARMY_NEXT:
			return ArmyPicker.Target.NEXT
	return ArmyPicker.Target.NONE


## Atakuj w planie ataku albo NONE.
static func attack_panel_target(s: int) -> int:
	return AttackPanel.Target.ATTACK if s == Step.PLAN_ATTACK else AttackPanel.Target.NONE


## Tekst zamiast celu na pasku, gdy krok nie ma przycisku do podświetlenia (mapa, czekanie);
## pusty: zostaje tekst celu.
static func tip(s: int) -> String:
	match s:
		Step.MAP:
			return Lang.t(MAP_TIP)
		Step.WAIT_BUILD:
			return Lang.t(WAIT_BUILD_TIP)
		Step.WAIT_TRAIN:
			return Lang.t(WAIT_TRAIN_TIP)
		Step.MAP_WATCH:
			return Lang.t(WATCH_TIP)
	return ""


## Pulsująca ramka wokół celu dotyku: stała ramka 1 px tuż za przyciskiem i druga, o piksel dalej,
## co drugie pół okresu. Kolory z palety, całe piksele.
static func draw_frame(ci: CanvasItem, r: Rect2, ms: int) -> void:
	@warning_ignore("integer_division")
	var on := (ms / PULSE_MS) % 2 == 0
	_outline(ci, r.grow(1), Palette.THATCH[2])
	if on:
		_outline(ci, r.grow(2), Palette.ACCENT)


static func _outline(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), col)
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), col)
	ci.draw_rect(Rect2(r.position, Vector2(1, r.size.y)), col)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - 1, 0), Vector2(1, r.size.y)), col)


## Stan samouczka jako tekst w profilu i z powrotem (nieznany tekst: jeszcze nie zapytano).
const STATE_NAMES: Array[String] = ["", "on", "off", "done"]


static func state_name(state: int) -> String:
	return STATE_NAMES[clampi(state, 0, STATE_NAMES.size() - 1)]


static func state_from(name: String) -> int:
	var i := STATE_NAMES.find(name)
	return i if i > 0 else State.ASK
