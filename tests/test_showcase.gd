extends TestCase
## Nagrody przy nicku u innych (#832, ADR 0108): pole `showcase` w Rankingu, karcie celu i historii obron,
## linia z herbem, odznaką i tytułem przed nickiem (na karcie celu w osobnej linii pod siłą) oraz proporzec
## obrońcy na Donżonie w planie ataku.

const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)
const B := "00000000-0000-0000-0000-0000000000b1"
const ATTACK := "00000000-0000-0000-0000-0000000000a1"
const FULL := {"crest_season": 3, "crest_league": 4, "badge_league": 4, "title_league": 5, "legacy": {"38": 4}}


func test_parse() -> bool:
	var s := Showcase.parse(JSON.parse_string(JSON.stringify(FULL)))
	assert_eq([s.crest_season, s.crest_league], [3, 4], "herb")
	assert_eq([s.badge_kind, s.badge_league], [TreasuryNet.BadgeKind.LEAGUE, 4], "odznaka ligi")
	assert_eq(s.title_league, 5, "tytuł")
	assert_eq(s.legacy, {U.HARCOWNIK: 4} as Dictionary[int, int], "proporzec Harcownika")
	assert_eq(s.banner_league(), 4, "proporzec na Donżonie")
	var pve := Showcase.parse({"badge_kind": "pve_top10", "badge_age": 2})
	assert_eq([pve.badge_kind, pve.badge_age], [TreasuryNet.BadgeKind.PVE_TOP10, 2], "top 10 PvE z epoką")
	assert_eq(Showcase.parse({"badge_kind": "pioneer"}).badge_kind, TreasuryNet.BadgeKind.PIONEER, "Pionier")
	var bad := Showcase.parse({"crest_league": 4, "badge_league": 6, "badge_kind": "pve_top10", "badge_age": 9,
		"title_league": 1.5, "legacy": {"999": 1, "x": 2, "38": -1}})
	assert_eq(bad.crest_league, -1, "herb bez sezonu odpada")
	assert_eq(bad.badge_kind, -1, "zła liga i zła epoka: bez odznaki")
	assert_eq(bad.title_league, -1, "ułamek: bez tytułu")
	assert_true(bad.legacy.is_empty() and bad.banner_league() == -1, "złe proporce odpadają")
	var none := Showcase.parse("x")
	assert_true(none.crest_league < 0 and none.badge_kind < 0 and none.title_league < 0, "nie słownik: pusty pokaz")
	return true


## Kolejność herb, odznaka, tytuł, nick; gdy się nie mieści, znika tytuł, a nick zostaje.
func test_layout() -> bool:
	var s := Showcase.parse(FULL)
	var l := ShowcaseLine.layout(s, "Bolko", 200)
	assert_eq(l["crest_x"], 0, "herb pierwszy")
	assert_eq(l["badge_x"], int(ShowcaseLine.CREST.x) + ShowcaseLine.GAP, "odznaka za herbem")
	assert_eq(l["title"], "Cesarski", "tytuł")
	assert_true(int(l["title_x"]) > int(l["badge_x"]) and int(l["nick_x"]) > int(l["title_x"]), "tytuł przed nickiem")
	assert_eq(l["nick"], "Bolko", "pełny nick")
	var narrow := int(l["title_x"]) + PixelFont.text_width("Bolko") + 2
	var tight := ShowcaseLine.layout(s, "Bolko", narrow)
	assert_eq(tight["title"], "", "tytuł znika")
	assert_eq(tight["nick"], "Bolko", "nick zostaje")
	var plain := ShowcaseLine.layout(Showcase.new(), "Bolko", 200)
	assert_eq([plain["crest_x"], plain["badge_x"], plain["nick_x"]], [-1, -1, 0], "bez nagród jak dotąd")
	return true


## Pole `showcase` trafia do wiersza Rankingu, celu i raportu obrony.
func test_rows() -> bool:
	var rows := RankingBoard.parse_response({"kind": "attack", "age": 0, "rows": [{"place": 1, "nickname": "Ala",
		"castle_name": "Gród", "ruler": Rulers.DEFAULT, "points": 1000, "showcase": FULL}]}, RankingBoard.Kind.ATTACK, 0)
	assert_eq(rows[0].showcase.title_league, 5, "Ranking")
	var targets := TargetSearch.parse_response({"targets": [{"player_id": B, "nickname": "Bolko",
		"castle_name": "Wawel", "ruler": Rulers.DEFAULT, "age": 1, "rating": 1000, "map_seed": 4242,
		"footprint": [], "loot": [], "showcase": FULL}]})
	assert_eq(targets[0].showcase.crest_league, 4, "karta celu")
	var reports := DefenseLog.parse_history({"rows": [{"id": ATTACK, "finished_at": "2026-11-21T10:15:00+01:00",
		"has_replay": true, "nickname": "Mieszko", "army": [], "showcase": FULL,
		"result": {"won": true, "percent": 40, "stars": [true, false, false]}}]})
	assert_eq(reports[0].showcase.badge_league, 4, "raport obrony")
	var old := DefenseLog.parse_history({"rows": [{"id": ATTACK, "finished_at": "2026-11-21T10:15:00+01:00",
		"has_replay": true, "nickname": "Mieszko", "army": [],
		"result": {"won": true, "percent": 40, "stars": [true, false, false]}}]})
	assert_eq(old[0].showcase.badge_kind, -1, "bez pola: bez nagród")
	return true


## Szerokość linii z nickiem: w Rankingu do odznaki ligi, w raporcie do przycisku Odwetu.
func test_widths() -> bool:
	var row := RankingBoard.row_from({"place": 1, "nickname": "Ala", "castle_name": "Gród", "points": 1000})
	var w := 280
	var no_league := RankingPanel.name_width(row, w)
	row.league = 3
	assert_eq(RankingPanel.name_width(row, w), no_league - RankingPanel.badge_w(), "odznaka ligi zabiera miejsce")
	var lines := RankingPanel.row_lines(row, w)
	assert_eq(lines[RankingPanel.NAME_LINE][1], "Ala", "linia nicku w row_lines")
	var name_y := (lines[RankingPanel.NAME_LINE][0] as Vector2).y
	assert_true(name_y - ShowcaseLine.CREST_RISE >= 0, "herb w wierszu Rankingu")
	assert_true(name_y - ShowcaseLine.CREST_RISE + ShowcaseLine.CREST.y <= (lines[2][0] as Vector2).y,
			"herb nad nazwą zamku")
	var card := TargetPicker.card_lines(TargetSearch.Target.new(), 100)
	var crest_y := TargetPicker.SHOWCASE_Y - ShowcaseLine.CREST_RISE
	assert_true(crest_y >= (card[1][0] as Vector2).y + PixelFont.LINE, "herb na karcie pod siłą")
	assert_true(crest_y + ShowcaseLine.CREST.y <= (card[2][0] as Vector2).y, "herb nad nazwą zamku")
	var side := int(TargetPicker.card_width(12.0, 348.0)) - TargetPicker.SIDE_X - TargetPicker.PAD
	assert_eq(ShowcaseLine.layout(Showcase.parse(FULL), "", side)["title"], "Cesarski", "tytuł na karcie przy 360 px")
	var detail_y := 1 + PixelFont.LINE
	assert_true(detail_y - ReplayPanel.DETAIL_RISE >= 1 + PixelFont.CAP_TOP + PixelFont.CAP_H, "herb pod cyframi daty")
	assert_true(detail_y - ReplayPanel.DETAIL_RISE + ShowcaseLine.CREST.y <= ReplayPanel.ROW_H, "herb w wierszu raportu")
	var r := Rect2(10, 10, 200, ReplayPanel.ROW_H)
	var rep := DefenseLog.Report.new()
	assert_eq(ReplayPanel.detail_width(r, rep), 194, "bez Odwetu do końca wiersza")
	rep.revenge_s = 0
	assert_eq(ReplayPanel.detail_width(r, rep), 194 - ReplayPanel.REVENGE_W, "z Odwetem do przycisku")
	return true


## Plan ataku: proporzec obrońcy na Donżonie z jego pokazu, bot bez proporca.
func test_planner_banner() -> bool:
	var p := AttackPlanner.new()
	p.textures = BuildingTextures.new()
	var bot := BotCastle.generate(7)
	p.open(bot, AttackPlan.new(), [], [], 0, null, 3)
	assert_eq(p.banner, 3, "proporzec celu")
	p.open(bot, AttackPlan.new(), [], [], 0)
	assert_eq(p.banner, -1, "bot bez proporca")
	p.free()
	return true
