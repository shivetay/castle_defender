class_name TargetList
extends RefCounted
## Budynki bitwy do szukania najbliższego: prostokąty w podjednostkach w płaskich tablicach. Lista się nie zmienia
## (budynków nie przybywa), a zburzone pomija przy szukaniu.

var _items: Array[Battle.Structure] = []
var _x0 := PackedInt32Array()
var _y0 := PackedInt32Array()
var _x1 := PackedInt32Array()
var _y1 := PackedInt32Array()


func add(s: Battle.Structure) -> void:
	_items.append(s)
	_x0.append(s.rect.position.x * BattleConfig.SUB)
	_y0.append(s.rect.position.y * BattleConfig.SUB)
	_x1.append(s.rect.end.x * BattleConfig.SUB - 1)
	_y1.append(s.rect.end.y * BattleConfig.SUB - 1)


## Dodaje budynek, do którego odległość liczy się od jednego punktu `p` (podjednostki), a nie od prostokąta.
func add_point(s: Battle.Structure, p: Vector2i) -> void:
	_items.append(s)
	_x0.append(p.x)
	_y0.append(p.y)
	_x1.append(p.x)
	_y1.append(p.y)


## Stojący budynek, którego najbliższy punkt leży od (`x`, `y`) nie bliżej niż `near` i nie dalej niż `far` podjednostek,
## z nich najbliższy, a przy remisie wcześniejszy na liście. Z `unlit` pomija te, które płoną. Null bez takiego.
func nearest(x: int, y: int, near: int, far: int, unlit: bool = false) -> Battle.Structure:
	var best: Battle.Structure = null
	var limit := far * far
	var least := near * near
	for i in _items.size():
		var dx := _x0[i] - x
		if dx < 0:
			dx = mini(0, _x1[i] - x)
		if dx > far or dx < -far:
			continue
		var dy := _y0[i] - y
		if dy < 0:
			dy = mini(0, _y1[i] - y)
		var d := dx * dx + dy * dy
		if d > limit or d < least or _items[i].hp <= 0 or (unlit and _items[i].burning > 0):
			continue
		best = _items[i]
		limit = d - 1  # dalej liczy się tylko bliższy
	return best
