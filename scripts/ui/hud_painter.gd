class_name HudPainter
extends RefCounted
## Wygląd HUD-u (ADR 0065, #673): rysuje stan Hud zestawem PixelUi w ramkach epoki gracza (Hud.age). Układ (prostokąty), stan i dotyk zostają
## w Hud, więc zmiana wyglądu dotyka tylko tego pliku i PixelUi. Bez stanu; wołany z Hud._draw().


static func paint(hud: Hud) -> void:
	var view := hud.get_viewport_rect().size
	var pressed := hud.pressed_target()
	PixelUi.screen_bar(hud, Rect2(0, 0, view.x, Hud.BAR_H), true, hud.age)
	if hud.economy != null:
		_resources(hud)
	PixelFont.draw_right(hud, hud.content_right, 1, Hud.top_right_text(hud.queue_text, hud.age_text, hud.research_text),
			Palette.INK, true)

	if not hud.goal_text.is_empty() and not hud.overlay and not hud.battle:
		_goal(hud)
	if hud.shows_portrait():
		_portrait(hud, pressed == Hud.Target.PORTRAIT)
	if hud.shows_shield():
		_shield(hud, pressed == Hud.Target.SHIELD)
	if hud.shows_tax():
		PixelIcons.draw_chest(hud, Hud.tax_rect(hud.row_now()),
				pressed == Hud.Target.TAX)
	if hud.shows_gift():
		var gift := Hud.gift_rect(hud.row_now(), hud.shows_tax())
		PixelIcons.draw_gift(hud, gift, pressed == Hud.Target.GIFT)
		if hud.gift == 2:
			PixelUi.alert_dot(hud, gift)
	if hud.shows_scout_news():
		var eye := Hud.scout_news_rect(hud.row_now(), hud.shows_tax(), hud.shows_gift())
		hud.draw_rect(eye, Color(Palette.SHADOW, 0.8))
		PixelIcons.draw_action(hud, eye.position, PixelIcons.ACTION_SCOUT)
		if pressed == Hud.Target.SCOUT_NEWS:
			hud.draw_rect(eye, Color(Palette.SHADOW, PixelUi.DIM_TINT))
	if hud.shows_ad():
		var spent := hud.ad_seal == Hud.AdSeal.SPENT
		PixelIcons.draw_ad_seal(hud, Hud.ad_rect(hud.portrait_now()),
				Hud.ad_glows(Time.get_ticks_msec()), pressed == Hud.Target.AD, spent)
	if hud.overlay:
		pass
	elif hud.is_card_open() and not hud.battle:
		_card(hud, view, pressed)
	else:
		if hud.shows_preview():
			_preview(hud, view, pressed)
		if Hud.shows_settings(hud.building, false, hud.battle):
			PixelUi.framed_icon_button(hud, Hud.settings_rect(view, hud.content_right), Hud.menu_icon(Hud.Target.SETTINGS),
					Hud.column_label(Hud.Target.SETTINGS), hud.age, pressed == Hud.Target.SETTINGS, 0,
					hud.hint_target == Hud.Target.SETTINGS)
		_column(hud, pressed)
	if not hud.overlay:
		_hint(hud, view)
	if hud.shows_shield() and hud.shield_open:
		_shield_tip(hud)

	PixelUi.screen_bar(hud, Rect2(0, view.y - Hud.BAR_H, view.x, Hud.BAR_H), false, hud.age)
	PixelFont.draw_text(hud, Vector2(hud.content_left, view.y - Hud.BAR_H + 2), hud.message, Palette.INK, true)
	PixelFont.draw_right(hud, hud.content_right, view.y - Hud.BAR_H + 2, "%d FPS" % Engine.get_frames_per_second(),
			Palette.WOOD[3])


## Ikona 7×7 dołem na linii bazowej liter, obok liczba. Pełny magazyn świeci kolorem strzechy, a surowiec w oknie
## ×2 za reklamę (#33) kolorem Palette.VALID.
static func _resources(hud: Hud) -> void:
	var amounts := hud.economy.amounts
	var labels := Hud.resource_labels(amounts)
	var xs := Hud.resource_layout(amounts, int(hud.content_left))
	for res in labels.size():
		PixelIcons.draw_resource(hud, Vector2(xs[res], 1 + PixelFont.icon_top(PixelIcons.RES_SIZE)), res)
		var col: Color = Palette.THATCH[2] if hud.economy.is_full(res) else Palette.INK
		# okno ×2 za reklamę (#33): liczba w kolorze „dobrze”, czas w okienku surowca
		if hud.economy.boost_end_ms(res, hud.economy.last_update_ms) > 0 and not hud.economy.is_full(res):
			col = Palette.VALID
		PixelFont.draw_text(hud, Vector2(xs[res] + PixelIcons.RES_SIZE + Hud.ICON_GAP, 1), labels[res], col, true)


## Pasek celu samouczka (#185): „Cel:” w kolorze strzechy, opis przycięty do szerokości paska.
static func _goal(hud: Hud) -> void:
	var r := Hud.goal_rect(hud.content_left, hud.content_right, Hud.uses_icons(hud.building, hud.battle))
	PixelUi.dim(hud, r, PixelUi.DIM)
	PixelFont.draw_text(hud, r.position + Vector2(2, 1), Lang.t(Hud.GOAL_PREFIX), Palette.THATCH[2], true)
	var prefix_w := PixelFont.text_width(Lang.t(Hud.GOAL_PREFIX))
	PixelFont.draw_text(hud, r.position + Vector2(3 + prefix_w + 2, 1),
			ResearchPanel.fit_text(hud.goal_text, int(r.size.x) - prefix_w - 8), Palette.INK, true)


## Portret władcy (#228), przyciemniony pod palcem, ze zwojem nowej poczty (#411).
static func _portrait(hud: Hud, active: bool) -> void:
	var pr := hud.portrait_now()
	var tex := PortraitSets.portrait_texture(hud.ruler_id, hud.portrait_set, hud.portrait_variant)
	hud.draw_texture(tex, pr.position)
	if active:
		hud.draw_texture(tex, pr.position, Color(Palette.SHADOW, PixelUi.DIM_TINT))
	if hud.mail_news:
		PixelIcons.draw_scroll(hud, Hud.mail_badge_pos(pr))


## Tarcza ochrony przed atakiem (#1234) jak za portretem władcy: zestaw portretu, a bez niego barwy epoki. Pod palcem
## schodzi o 1 px.
static func _shield(hud: Hud, active: bool) -> void:
	var r := Hud.shield_rect(hud.portrait_now())
	if active:
		r.position.y += 1
	PortraitSets.draw_shield(hud, r, hud.portrait_set, hud.age)


## Dymek tarczy (#1234): tytuł i czas do końca ochrony.
static func _shield_tip(hud: Hud) -> void:
	var lines := hud.shield_lines()
	var r := Hud.shield_tip_rect(hud.portrait_now(), lines)
	PixelUi.frame(hud, r, hud.age)
	for i in lines.size():
		PixelFont.draw_text(hud, r.position + Hud.SHIELD_TIP_PAD + Vector2(0, i * PixelFont.LINE), lines[i],
				Palette.THATCH[2] if i == 0 else Palette.INK, true)


## Kolumna przycisków trybu przy prawej krawędzi: z ikonami przy oglądaniu zamku, z napisami w budowie
## i w bitwie; plakietka zleceń przy Kolejce i kropka nowych ataków przy Obronie. W bitwie medalion generała strony
## gracza stoi w lewym górnym rogu (#597).
static func _column(hud: Hud, pressed: int) -> void:
	var targets := Hud.column_targets(hud.building, hud.battle, hud.shows_segment(), hud.shows_age_switch(), hud.skip_shown,
			hud.shows_rotate())
	var icons := Hud.uses_icons(hud.building, hud.battle)
	if hud.shows_battle_portrait():
		GeneralCard.draw_medal(hud, Hud.battle_portrait_rect(hud.content_left), hud.battle_general)
	if hud.shows_battle_squads():
		_battle_squads(hud)
	if hud.shows_battle_portrait() and not hud.battle_shout.is_empty():
		_shout(hud)
	for i in targets.size():
		var t := targets[i]
		var r := Hud.mode_column_rect(hud.content_right, i, icons)
		var label := hud.speed_label if t == Hud.Target.SPEED else Hud.column_label(t)
		if t == Hud.Target.LENGTH:
			label = Hud.segment_label(t, hud.segment_length, hud.segment_vertical)
		if t == Hud.Target.ORIENT:
			label = hud.orient_label()
		if t == Hud.Target.AGE:
			label = Hud.age_label(hud.build_age)
		if t == Hud.Target.QUEUE:
			label = Hud.queue_label(hud.queue_count)
		if t == Hud.Target.SKIP:
			label = Hud.skip_label(hud.skip_confirm)
		if icons:
			PixelUi.framed_icon_button(hud, r, Hud.menu_icon(t), label, hud.age, pressed == t,
					hud.queue_count if t == Hud.Target.QUEUE else 0, hud.hint_target == t)
		else:
			PixelUi.framed_button(hud, r, label, hud.age, pressed == t, t == Hud.Target.SKIP and not hud.skip_enabled)
		if t == Hud.Target.DEFENCE and hud.defence_alert:
			PixelUi.alert_dot(hud, r)


## Rząd oddziałów strony gracza obok generała: na polu ramka w kolorze strony i jasna liczba żywych, rezerwa,
## która nie weszła, szara z plusem, a rozbity oddział szary z zerem.
static func _battle_squads(hud: Hud) -> void:
	var rects := Hud.squad_rects(hud.content_left, hud.content_right, hud.shows_battle_portrait(), hud.battle_squads)
	for i in rects.size():
		var sq := hud.battle_squads[i]
		var r := rects[i]
		var field := sq.z == Battle.SquadState.FIELD
		var text_col := Palette.INK if field else Palette.LOCKED[1]
		if sq.z == Battle.SquadState.BROKEN:
			text_col = Palette.LOCKED[0]
		hud.draw_rect(r, Color(Palette.SHADOW, 0.75))
		var badge := Rect2(r.position + Vector2.ONE, Vector2(Hud.SQUAD_BADGE, Hud.SQUAD_BADGE))
		hud.draw_rect(badge, BattleView.side_color(hud.battle_side) if field else Palette.LOCKED[0])
		hud.draw_rect(badge.grow(-1), Palette.SHADOW)
		if PixelIcons.unit_region(sq.x).has_area():
			PixelIcons.draw_unit(hud, badge.position + Vector2.ONE, sq.x, hud.battle_ruler)
		else:
			# jednostka bez ikony: pierwsza litera nazwy, jak plakietka oddziału na polu (BattleView)
			PixelFont.draw_centered(hud, badge, Lang.short(UnitTypes.SHORT_NAMES[sq.x]).left(1), Palette.INK)
		PixelFont.draw_text(hud, Vector2(badge.end.x + 2, r.position.y + 1), Hud.squad_text(sq), text_col)


## Okrzyk generała: dymek w ramce epoki z ogonkiem do medalionu.
static func _shout(hud: Hud) -> void:
	var medal := Hud.battle_portrait_rect(hud.content_left)
	var chips := Hud.squad_rects(hud.content_left, hud.content_right, true, hud.battle_squads)
	var r := Hud.shout_rect(medal, chips, hud.battle_shout)
	PixelUi.speech_bubble(hud, r, floorf(medal.get_center().x), hud.age)
	PixelFont.draw_text(hud, r.position + Hud.SHIELD_TIP_PAD, hud.battle_shout, Palette.INK, true)


## Strzałki wokół ramki podglądu oraz Buduj i Anuluj (#509) przy lewej krawędzi (#661).
static func _preview(hud: Hud, view: Vector2, pressed: int) -> void:
	for t in Hud.PREVIEW_TARGETS:
		var r := Hud.preview_rect(t, view, hud.content_left, hud.content_right, hud.preview_frame)
		if t == Hud.Target.CONFIRM or t == Hud.Target.DISCARD:
			PixelUi.framed_button(hud, r, Lang.t(Hud.CONFIRM_LABEL) if t == Hud.Target.CONFIRM else Lang.t(Hud.DISCARD_LABEL), hud.age,
					pressed == t, false)
		else:
			PixelUi.framed_arrow_button(hud, r, Hud.arrow_dir(t), hud.age, pressed == t)


## Karta budynku: tytuł i stan, opis z brakującymi surowcami na czerwono, „Wymaga: …”, rząd przycisków.
static func _card(hud: Hud, view: Vector2, pressed: int) -> void:
	var rects := Hud.card_rects(view, hud.card_pve, hud.card_seal, hud.card_plain,
			hud.card_generals, hud.card_no_demolish, hud.card_veterans, hud.card_scouts, hud.card_show_all)
	var buttons := Hud.card_buttons(hud.card_pve, hud.card_seal, hud.card_plain,
			hud.card_generals, hud.card_no_demolish, hud.card_veterans, hud.card_scouts, hud.card_show_all)
	var width := Hud.card_text_width(rects)
	var lines := Hud.card_lines(hud.card_info, hud.card_needs, width)
	var rows := Hud.card_output_rows(hud.card_output, width)
	var panel := hud.card_panel_now(view)
	PixelUi.panel(hud, panel, hud.age)
	PixelUi.ribbon(hud, panel, hud.card_title, hud.age)
	var status_right := panel.end.x - 5
	if hud.card_help:
		var help := Hud.card_help_rect(panel)
		PixelUi.glyph_button(hud, help, Hud.HELP_LABEL, hud.age, pressed == Hud.Target.CARD + Hud.CardButton.HELP)
		status_right = help.position.x - 3
	PixelFont.draw_right(hud, status_right, panel.position.y + 4, hud.card_status, Palette.THATCH[2], true)
	# ochrona magazynu za reklamę (#638): pieczęć w prawym dolnym rogu karty, a w trakcie ochrony jej czas
	var guard := Hud.card_guard_rect(panel)
	if hud.shows_card_guard():
		PixelIcons.draw_ad_seal(hud, guard, Hud.ad_glows(Time.get_ticks_msec()),
				pressed == Hud.Target.CARD + Hud.CardButton.GUARD, hud.card_guard == AdNet.PvpAd.SPENT)
	elif hud.card_guard == AdNet.PvpAd.ACTIVE and not hud.battle and not hud.card_guard_text.is_empty():
		PixelFont.draw_right(hud, guard.end.x, guard.position.y + (guard.size.y - PixelFont.LINE) / 2, hud.card_guard_text, Palette.VALID, true)
	# podatek Poborcy (#1037): bieżąca stawka wciśnięta, uzbrojona w kolorze proporca, w blokadzie 24 h reszta przygaszona
	if hud.shows_card_tax():
		var tax_rects := Hud.card_tax_rects(panel)
		for i in tax_rects.size():
			var p: int = TaxCollector.PERCENTS[i]
			var label := Hud.tax_label(p)
			if p == hud.card_tax_armed:
				PixelUi.accent_button(hud, tax_rects[i], label, hud.age, pressed == Hud.Target.CARD + Hud.CardButton.TAX_0 + i)
			else:
				PixelUi.framed_button(hud, tax_rects[i], label, hud.age,
						p == hud.card_tax or pressed == Hud.Target.CARD + Hud.CardButton.TAX_0 + i,
						hud.card_tax_locked and p != hud.card_tax)
	_output(hud, panel.position + Vector2(5, 13), rows)
	var needs_from := lines.size() - Hud.card_needs_lines(hud.card_needs, width).size()
	for i in lines.size():
		var at := panel.position + Vector2(5, 13 + (rows.size() + i) * PixelFont.LINE)
		if i >= needs_from:
			PixelFont.draw_text(hud, at, lines[i], Palette.VALID if hud.card_needs_ok else Palette.ACCENT)
		else:
			Hud.draw_highlighted(hud, at, lines[i], Palette.WOOD[3], hud.card_info_missing, Palette.ACCENT)
	# wciśnięta ikona na końcu: jej dymek z nazwą zachodzi na sąsiadów
	var order: Array[int] = []
	for i in rects.size():
		if pressed == Hud.Target.CARD + buttons[i]:
			order.append(i)
		else:
			order.push_front(i)
	for i in order:
		_card_icon(hud, rects[i], buttons[i], pressed == Hud.Target.CARD + buttons[i])


## Ikony przycisków kart bez osobnych stanów (#758): Generałowie (buława), Statystyki (wykres), Oblężenie (drabina
## pod blankami), Wyprawa (proporzec), Ranking (puchar), Sprawdź (lupa), Domknij (kłódka), Kwatera weteranów (hełm),
## Zwiady (oko, jak Zwiad w Wyprawie), Zniszczenia (wyrwa w murze, #711), Pokaż wszystkie (lupa, #1224; nigdy obok Sprawdź, bo Komenda umocnień jest jedna).
const CARD_ICONS := {
	Hud.CardButton.GENERALS: PixelIcons.ACTION_GENERALS,
	Hud.CardButton.STATS: PixelIcons.ACTION_STATS,
	Hud.CardButton.SIEGE: PixelIcons.ACTION_SIEGE,
	Hud.CardButton.ATTACK: PixelIcons.ACTION_EXPEDITION,
	Hud.CardButton.RANKING: PixelIcons.ACTION_RANKING,
	Hud.CardButton.CHECK: PixelIcons.ACTION_CHECK,
	Hud.CardButton.SEAL: PixelIcons.ACTION_SEAL,
	Hud.CardButton.VETERANS: PixelIcons.ACTION_VETERANS,
	Hud.CardButton.SCOUTS: PixelIcons.ACTION_SCOUT,
	Hud.CardButton.SHOW_ALL: PixelIcons.ACTION_CHECK,
	Hud.CardButton.DAMAGE: PixelIcons.ACTION_DAMAGE,
}


## Przycisk karty z samą ikoną (#770, #758): Ulepsz (strzała nad murem), Rozbierz (kilof; Anuluj w budowie to strzała
## Wróć, potwierdzenie rozbiórki ma czerwoną ramkę), Zamknij (krzyżyk) i reszta z CARD_ICONS.
## Nazwa w dymku po wciśnięciu.
static func _card_icon(hud: Hud, r: Rect2, button: int, active: bool) -> void:
	var marked := hud.hint_target == Hud.Target.CARD + button
	match button:
		Hud.CardButton.CLOSE:
			PixelUi.close_icon_button(hud, r, Hud.card_label(button), hud.age, active, marked)
		Hud.CardButton.UPGRADE:
			PixelUi.action_button(hud, r, PixelIcons.ACTION_UPGRADE, Hud.card_label(button), hud.age, active,
					not hud.card_can_upgrade, false, marked)
		Hud.CardButton.DEMOLISH:
			var icon := PixelIcons.ACTION_BACK if hud.card_cancel else PixelIcons.ACTION_DEMOLISH
			var label := Lang.t(Hud.CANCEL_LABEL) if hud.card_cancel else Hud.card_label(button)
			if hud.demolish_confirm:
				label = Lang.t(Hud.DEMOLISH_CONFIRM_LABEL)
			PixelUi.action_button(hud, r, icon, label, hud.age, active, not hud.card_middle_enabled, false, marked)
			if hud.demolish_confirm:
				CastleView.draw_frame(hud, Rect2i(r), Palette.ACCENT)
		_:
			var disabled := (button == Hud.CardButton.CHECK and hud.card_check_disabled) \
					or (button == Hud.CardButton.SEAL and hud.card_seal_disabled)
			PixelUi.action_button(hud, r, CARD_ICONS[button] as int, Hud.card_label(button), hud.age, active, disabled,
					false, marked)


## Rząd „Daje:” karty (#673): napis w kolorze strzechy, potem ikony surowców i towarów z napisami.
static func _output(hud: Hud, at: Vector2, rows: Array) -> void:
	if rows.is_empty():
		return
	PixelFont.draw_text(hud, at, Lang.t(Hud.OUTPUT_LABEL), Palette.THATCH[2])
	var indent := PixelFont.text_width(Lang.t(Hud.OUTPUT_LABEL)) + Hud.OUTPUT_GAP
	for r in rows.size():
		var x := at.x + indent
		var y := at.y + r * PixelFont.LINE
		for item: Array in rows[r]:
			var s := Hud.output_icon_size(item)
			var icon_at := Vector2(x, y + PixelFont.icon_top(s))
			if int(item[0]) == Hud.OUTPUT_RES:
				PixelIcons.draw_resource(hud, icon_at, int(item[1]))
			else:
				PixelIcons.draw_good(hud, icon_at, int(item[1]))
			PixelFont.draw_text(hud, Vector2(x + s + Hud.OUTPUT_ICON_GAP, y), item[2] as String, Palette.INK)
			x += Hud.output_item_width(item) + Hud.OUTPUT_GAP


## Ramka mini-samouczka (#251) wokół przycisku do dotknięcia.
static func _hint(hud: Hud, view: Vector2) -> void:
	var hint := Hud.target_rect(hud.hint_target, view, hud.content_left, hud.content_right, hud.building, hud.is_card_open(),
			hud.battle, hud.card_pve, hud.card_seal, hud.card_plain, hud.shows_segment(),
			hud.shows_age_switch(), hud.skip_shown, hud.card_generals, hud.card_no_demolish,
			hud.card_veterans, hud.shows_rotate(), hud.card_scouts, hud.card_show_all)
	if hud.shows_preview() and Hud.PREVIEW_TARGETS.has(hud.hint_target):
		hint = Hud.preview_rect(hud.hint_target, view, hud.content_left, hud.content_right, hud.preview_frame)
	if hint.has_area():
		TutorialHints.draw_frame(hud, hint, Time.get_ticks_msec())
