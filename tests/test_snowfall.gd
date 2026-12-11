extends TestCase
## Padający śnieg (#729, ADR 0143): płatki z hasha, ten sam czas daje te same płatki, opadają i zostają przy ekranie.
## Wspólny dla zimowego ekranu startowego (TitleArt) i widoku zamku (SnowfallView).

const VIEW := Vector2i(320, 180)


func test_flakes_fall_and_stay_on_screen() -> bool:
	var n := Snowfall.count(VIEW)
	assert_true(n > 40, "dość płatków")
	var moved := 0
	for k in n:
		var p := Snowfall.flake_at(VIEW, k, 1000)
		assert_true(Rect2i(Vector2i(-2, -2), VIEW + Vector2i(4, 4)).has_point(p), "płatek przy ekranie")
		assert_eq(p, Snowfall.flake_at(VIEW, k, 1000), "deterministycznie")
		if Snowfall.flake_at(VIEW, k, 1300).y > p.y:
			moved += 1
	assert_true(moved > n / 2, "płatki opadają")
	assert_true(Snowfall.count(Vector2i(640, 360)) > n, "większy ekran, więcej płatków")
	return true


func test_flake_colors_from_palette() -> bool:
	for k in 50:
		assert_true(Palette.SNOW.has(Snowfall.color(k)), "kolor płatka %d z palety" % k)
		assert_true(Snowfall.flake_size(k).x in [1, 2] and Snowfall.flake_size(k).y == 1, "płatek 1 albo 2 px")
	return true
