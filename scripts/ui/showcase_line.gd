class_name ShowcaseLine
extends RefCounted
## Linia z nickiem i nagrodami na pokaz (#832, ADR 0108): mały herb, odznaka 7×8 i tytuł w kolorze ligi przed nickiem.
## Ten sam wygląd w Rankingu, w raporcie obrony i w podglądzie „Inni widzą” Skarbca. Gdy linia się nie mieści, znika
## tytuł, a nick zostaje (przycięty, gdy trzeba). Na karcie celu nagrody mają osobną linię, bez nicku (pusty `nick`).
## Bez celów dotyku.

## Mały herb: 2 px nad linią tekstu, 3 px pod nią (linia 8 px).
const CREST := Vector2(9, 11)
const CREST_RISE := 2
const GAP := 2
const TITLE_GAP := 3


## Układ linii szerokiej na `width` px: x herbu i odznaki (-1: bez), tytuł (pusty: bez) z x, nick przycięty i jego x.
static func layout(sc: Showcase, nick: String, width: int) -> Dictionary:
	var x := 0
	var out := {"crest_x": -1, "badge_x": -1, "title": "", "title_x": -1}
	if sc != null and sc.crest_league >= 0:
		out["crest_x"] = x
		x += int(CREST.x) + GAP
	if sc != null and sc.badge_kind >= 0:
		out["badge_x"] = x
		x += PixelIcons.LEAGUE_BADGE_SIZE.x + GAP
	if sc != null and sc.title_league >= 0:
		var word := TreasuryPanel.title_word(sc.title_league)
		var w := PixelFont.text_width(word) + TITLE_GAP
		if x + w + PixelFont.text_width(nick) <= width:
			out["title"] = word
			out["title_x"] = x
			x += w
	out["nick"] = TargetPicker.fit(nick, maxi(0, width - x))
	out["nick_x"] = x
	return out


## Rysuje linię od `at` (górny lewy róg tekstu) na `width` px; nick w kolorze `color`. `rise`: o ile herb wystaje
## nad linię (mniej, gdy tuż nad nią jest inny tekst).
static func draw(ci: CanvasItem, at: Vector2, sc: Showcase, nick: String, width: int, color: Color,
		rise: int = CREST_RISE) -> void:
	var l := layout(sc, nick, width)
	var crest_x := int(l["crest_x"])
	if crest_x >= 0:
		PixelUi.season_crest(ci, Rect2(at + Vector2(crest_x, -rise), CREST), sc.crest_league,
				SeasonNumbers.shown(sc.crest_season), PixelUi.theme_age)
	var badge_x := int(l["badge_x"])
	if badge_x >= 0:
		PixelIcons.draw_badge(ci, at + Vector2(badge_x, 0), sc.badge_kind, sc.badge_league)
	var title := str(l["title"])
	if not title.is_empty():
		PixelFont.draw_text(ci, at + Vector2(int(l["title_x"]), 0), title, Palette.LEAGUES[sc.title_league])
	PixelFont.draw_text(ci, at + Vector2(int(l["nick_x"]), 0), str(l["nick"]), color)
